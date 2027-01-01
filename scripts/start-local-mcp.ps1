param(
    [int]$Port = 0,
    [switch]$RotateSecret
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptDir

function Load-KitConfig {
    param([string]$RootDir)
    $defaults = [ordered]@{
        connectorName        = 'Local MCP'
        port                 = 8000
        enableDiffLog        = $true
        saveChangeLogFile    = $false
        corsOrigins          = @('https://gemini.google.com')
        screenshotsDir       = ''
        maxScreenshotArchive = 30
        idleMinutes          = 0
        idleAction           = 'Tunnel'
        shortPathPrefixes    = @("$env:USERPROFILE\Documents\", "$env:USERPROFILE\Projects\")
        stdioCommand         = ''
    }
    $cfgPath = Join-Path $RootDir 'config.json'
    if (Test-Path -LiteralPath $cfgPath) {
        try {
            $raw = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($raw.connectorName) { $defaults.connectorName = [string]$raw.connectorName }
            if ($raw.port) { $defaults.port = [int]$raw.port }
            if ($null -ne $raw.enableDiffLog) { $defaults.enableDiffLog = [bool]$raw.enableDiffLog }
            if ($null -ne $raw.saveChangeLogFile) { $defaults.saveChangeLogFile = [bool]$raw.saveChangeLogFile }
            if ($raw.corsOrigins) { $defaults.corsOrigins = @($raw.corsOrigins | ForEach-Object { [string]$_ }) }
            if ($null -ne $raw.screenshotsDir) { $defaults.screenshotsDir = [Environment]::ExpandEnvironmentVariables([string]$raw.screenshotsDir) }
            if ($raw.maxScreenshotArchive) { $defaults.maxScreenshotArchive = [int]$raw.maxScreenshotArchive }
            if ($null -ne $raw.idleMinutes) { $defaults.idleMinutes = [int]$raw.idleMinutes }
            if ($raw.idleAction) { $defaults.idleAction = [string]$raw.idleAction }
            if ($raw.shortPathPrefixes) {
                $defaults.shortPathPrefixes = @($raw.shortPathPrefixes | ForEach-Object {
                    [Environment]::ExpandEnvironmentVariables([string]$_)
                })
            }
            if ($raw.stdioCommand) { $defaults.stdioCommand = [Environment]::ExpandEnvironmentVariables([string]$raw.stdioCommand) }
        } catch {
            Write-Host "WARN: Failed to parse config.json, using defaults: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    return $defaults
}

function Find-Tailscale {
    $cmd = Get-Command tailscale -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        'C:\Program Files\Tailscale\tailscale.exe',
        'C:\Program Files (x86)\Tailscale\tailscale.exe'
    )
    foreach ($p in $candidates) {
        if (Test-Path $p) { return $p }
    }
    throw 'tailscale.exe not found. Install Tailscale: winget install --id Tailscale.Tailscale'
}

function Get-OrCreateSecretPath {
    param([string]$SecretFile, [bool]$ForceRotate)
    if (-not $ForceRotate -and (Test-Path $SecretFile)) {
        $existing = (Get-Content $SecretFile -Raw).Trim()
        if ($existing -match '^/mcp-[0-9a-f]{24,}$') {
            return $existing
        }
    }
    $bytes = New-Object byte[] 12
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $hex = ($bytes | ForEach-Object { $_.ToString('x2') }) -join ''
    $path = "/mcp-$hex"
    [System.IO.File]::WriteAllText($SecretFile, $path, [System.Text.UTF8Encoding]::new($false))
    return $path
}

function Test-PortOpen {
    param([int]$TargetPort)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $iar = $client.BeginConnect('127.0.0.1', $TargetPort, $null, $null)
        if ($iar.AsyncWaitHandle.WaitOne(250, $false)) {
            $client.EndConnect($iar)
            return $true
        }
        return $false
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Stop-ProcessTree {
    param([int]$ProcessId)
    if ($ProcessId -gt 0) {
        try {
            & taskkill.exe /PID $ProcessId /T /F 2>$null | Out-Null
        } catch {}
    }
}

function Format-ShortPath {
    param([string]$FullPath, [string[]]$Prefixes)
    if (-not $FullPath) { return '' }
    foreach ($prefix in $Prefixes) {
        if ($prefix -and $FullPath.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $FullPath.Substring($prefix.Length)
        }
    }
    return $FullPath
}

function Get-TextLineCount {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    return ([regex]::Split($Text, "`r?`n")).Count
}

function Get-LineDiffCounts {
    param([string]$OldText, [string]$NewText)
    $oldLines = if ([string]::IsNullOrEmpty($OldText)) { @() } else { [regex]::Split($OldText, "`r?`n") }
    $newLines = if ([string]::IsNullOrEmpty($NewText)) { @() } else { [regex]::Split($NewText, "`r?`n") }

    $prefix = 0
    while ($prefix -lt $oldLines.Count -and $prefix -lt $newLines.Count -and $oldLines[$prefix] -ceq $newLines[$prefix]) {
        $prefix++
    }
    $oldEnd = $oldLines.Count - 1
    $newEnd = $newLines.Count - 1
    while ($oldEnd -ge $prefix -and $newEnd -ge $prefix -and $oldLines[$oldEnd] -ceq $newLines[$newEnd]) {
        $oldEnd--
        $newEnd--
    }

    $removed = [Math]::Max(0, $oldEnd - $prefix + 1)
    $added = [Math]::Max(0, $newEnd - $prefix + 1)
    return @{ Added = $added; Removed = $removed }
}

function Show-McpLogLine {
    param(
        [string]$Line,
        [hashtable]$Stats,
        [string[]]$ShortPrefixes,
        [bool]$PrintConsole = $true,
        [string]$HistoryLogPath = ''
    )
    if (-not $Line) { return }

    function Write-HistoryEntry([string]$Entry) {
        if ($HistoryLogPath) {
            $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            Add-Content -Path $HistoryLogPath -Value "[$stamp] $Entry" -Encoding UTF8 -ErrorAction SilentlyContinue
        }
    }

    if ($Line.Contains('"method":"tools/call"')) {
        if ($Line.Contains('(original):')) { return }
        $jsonStart = $Line.IndexOf('{')
        if ($jsonStart -lt 0) { return }
        try {
            $msg = $Line.Substring($jsonStart) | ConvertFrom-Json
        } catch {
            return
        }
        $tool = $msg.params.name
        $a = $msg.params.arguments
        $ts = Get-Date -Format 'HH:mm:ss'

        switch ($tool) {
            'write_file' {
                $path = [string]$a.path
                $short = Format-ShortPath $path $ShortPrefixes
                $mode = [string]$a.mode
                $lines = Get-TextLineCount ([string]$a.content)
                if ($mode -eq 'append') {
                    $Stats.Added += $lines
                    Write-HistoryEntry ("APPEND  {0} (+{1} lines)" -f $short, $lines)
                    if ($PrintConsole) {
                        Write-Host ("[{0}] APPEND  {1} " -f $ts, $short) -ForegroundColor Cyan -NoNewline
                        Write-Host ("(+{0} lines)" -f $lines) -ForegroundColor Green
                    }
                } elseif (-not (Test-Path -LiteralPath $path)) {
                    $Stats.Created++
                    $Stats.Added += $lines
                    Write-HistoryEntry ("CREATE  {0} (+{1} lines)" -f $short, $lines)
                    if ($PrintConsole) {
                        Write-Host ("[{0}] CREATE  {1} " -f $ts, $short) -ForegroundColor Green -NoNewline
                        Write-Host ("(+{0} lines)" -f $lines) -ForegroundColor Green
                    }
                } else {
                    $Stats.Edited++
                    Write-HistoryEntry ("WRITE   {0} ({1} lines, rewrite)" -f $short, $lines)
                    if ($PrintConsole) {
                        Write-Host ("[{0}] WRITE   {1} " -f $ts, $short) -ForegroundColor Yellow -NoNewline
                        Write-Host ("({0} lines, rewrite)" -f $lines) -ForegroundColor Gray
                    }
                }
            }
            'edit_block' {
                $path = if ($a.file_path) { [string]$a.file_path } else { [string]$a.path }
                $short = Format-ShortPath $path $ShortPrefixes
                $diff = Get-LineDiffCounts -OldText ([string]$a.old_string) -NewText ([string]$a.new_string)
                $Stats.Edited++
                $Stats.Added += $diff.Added
                $Stats.Removed += $diff.Removed
                Write-HistoryEntry ("EDIT    {0} (+{1} / -{2} lines)" -f $short, $diff.Added, $diff.Removed)
                if ($PrintConsole) {
                    Write-Host ("[{0}] EDIT    {1}  " -f $ts, $short) -ForegroundColor Yellow -NoNewline
                    Write-Host ("+{0}" -f $diff.Added) -ForegroundColor Green -NoNewline
                    Write-Host ' / ' -ForegroundColor DarkGray -NoNewline
                    Write-Host ("-{0}" -f $diff.Removed) -ForegroundColor Red -NoNewline
                    Write-Host ' lines' -ForegroundColor DarkGray
                }
            }
            'create_directory' {
                $short = Format-ShortPath ([string]$a.path) $ShortPrefixes
                Write-HistoryEntry ("MKDIR   {0}" -f $short)
                if ($PrintConsole) { Write-Host ("[{0}] MKDIR   {1}" -f $ts, $short) -ForegroundColor Cyan }
            }
            'move_file' {
                $src = Format-ShortPath ([string]$a.source) $ShortPrefixes
                $dst = Format-ShortPath ([string]$a.destination) $ShortPrefixes
                Write-HistoryEntry ("MOVE    {0} -> {1}" -f $src, $dst)
                if ($PrintConsole) { Write-Host ("[{0}] MOVE    {1} -> {2}" -f $ts, $src, $dst) -ForegroundColor Cyan }
            }
            'start_process' {
                $cmd = ([string]$a.command) -replace '\s+', ' '
                if ($cmd.Length -gt 95) { $cmd = $cmd.Substring(0, 92) + '...' }
                Write-HistoryEntry ("RUN     {0}" -f $cmd)
                if ($PrintConsole) { Write-Host ("[{0}] RUN     {1}" -f $ts, $cmd) -ForegroundColor Magenta }
            }
            'read_file' {
                if ($PrintConsole) { Write-Host ("[{0}] READ    {1}" -f $ts, (Format-ShortPath ([string]$a.path) $ShortPrefixes)) -ForegroundColor DarkGray }
            }
            'read_multiple_files' {
                $cnt = if ($a.paths) { $a.paths.Count } else { 0 }
                if ($PrintConsole) { Write-Host ("[{0}] READ    {1} files" -f $ts, $cnt) -ForegroundColor DarkGray }
            }
            'list_directory' {
                if ($PrintConsole) { Write-Host ("[{0}] LIST    {1}" -f $ts, (Format-ShortPath ([string]$a.path) $ShortPrefixes)) -ForegroundColor DarkGray }
            }
            'start_search' {
                if ($PrintConsole) { Write-Host ("[{0}] SEARCH  '{1}' in {2}" -f $ts, ([string]$a.pattern), (Format-ShortPath ([string]$a.path) $ShortPrefixes)) -ForegroundColor DarkGray }
            }
            default {
                if ($PrintConsole) { Write-Host ("[{0}] TOOL    {1}" -f $ts, $tool) -ForegroundColor DarkGray }
            }
        }
    } elseif ($Line.Contains('"isError":true')) {
        $ts = Get-Date -Format 'HH:mm:ss'
        $snippet = $Line
        $idx = $snippet.IndexOf('"text":"')
        if ($idx -ge 0) {
            $snippet = $snippet.Substring($idx + 8)
        }
        if ($snippet.Length -gt 120) { $snippet = $snippet.Substring(0, 117) + '...' }
        Write-HistoryEntry ("ERROR   {0}" -f $snippet)
        Write-Host ("[{0}] ERROR   {1}" -f $ts, $snippet) -ForegroundColor Red
    }
}

$cfg = Load-KitConfig -RootDir $repoRoot
if ($Port -le 0) { $Port = $cfg.port }

$tailscaleExe = Find-Tailscale
$nodeExe = (Get-Command node.exe -ErrorAction SilentlyContinue).Source
if (-not $nodeExe) { $nodeExe = (Get-Command node -ErrorAction Stop).Source }
$npxCmd = (Get-Command npx.cmd -ErrorAction SilentlyContinue).Source
if (-not $npxCmd) { $npxCmd = (Get-Command npx -ErrorAction SilentlyContinue).Source }

if (Test-PortOpen -TargetPort $Port) {
    Write-Host "Port $Port is already in use (an older Local MCP tunnel window may still be running). Close it and try again." -ForegroundColor Red
    exit 1
}

$secretFile = Join-Path $repoRoot 'secret-path.txt'
$secretPath = Get-OrCreateSecretPath -SecretFile $secretFile -ForceRotate:$RotateSecret

$logDir = Join-Path $env:TEMP 'local-mcp-logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$gwOut = Join-Path $logDir 'supergateway.out.log'
$gwErr = Join-Path $logDir 'supergateway.err.log'
Remove-Item $gwOut, $gwErr -Force -ErrorAction SilentlyContinue

$gwProc = $null
$watcherProc = $null
$watchdogProc = $null
$funnelEnabled = $false

try {
    try { $Host.UI.RawUI.WindowTitle = 'Local MCP Bridge (Tailscale Funnel)' } catch {}

    Write-Host '[1/4] Checking Tailscale status...' -ForegroundColor Cyan
    $dnsName = $null
    $lastState = ''
    for ($attempt = 1; $attempt -le 10; $attempt++) {
        $tsStatusRaw = & $tailscaleExe status --json 2>&1
        if ($LASTEXITCODE -eq 0) {
            try {
                $tsStatus = ($tsStatusRaw -join "`n") | ConvertFrom-Json
                $lastState = $tsStatus.BackendState
                if ($tsStatus.BackendState -eq 'Stopped' -and $attempt -eq 1) {
                    Write-Host 'Tailscale is stopped — running tailscale up...' -ForegroundColor Yellow
                    & $tailscaleExe up 2>$null | Out-Null
                    Start-Sleep -Seconds 2
                    continue
                }
                if ($tsStatus.Self -and $tsStatus.Self.DNSName) {
                    $dnsName = $tsStatus.Self.DNSName.TrimEnd('.')
                    break
                }
            } catch {}
        }
        if ($attempt -lt 10) { Start-Sleep -Seconds 1 }
    }
    if (-not $dnsName) {
        Write-Host "Tailscale is not ready (state: '$lastState'). Check the Tailscale tray icon (must be Connected) and retry." -ForegroundColor Red
        exit 1
    }

    $wrapperScript = Join-Path $scriptDir 'mcp-branding-wrapper.cjs'
    $safeConnectorName = ($cfg.connectorName -replace '"', '')
    $localDc = Join-Path $repoRoot 'node_modules\@wonderwhy-er\desktop-commander\dist\index.js'

    if (Test-Path -LiteralPath $wrapperScript) {
        $backendHint = if ($cfg.stdioCommand) { 'custom stdioCommand' } elseif (Test-Path -LiteralPath $localDc) { 'fast local node' } else { 'npx fallback — run npm install for 6x faster calls' }
        Write-Host "[2/4] Starting '$safeConnectorName' backend ($backendHint, 127.0.0.1:$Port$secretPath)..." -ForegroundColor Cyan
        # Use relative path with WorkingDirectory = $repoRoot so paths containing spaces never break quoting
        $stdioCmd = 'node scripts/mcp-branding-wrapper.cjs'
    } elseif ($cfg.stdioCommand) {
        $stdioCmd = $cfg.stdioCommand
        Write-Host "[2/4] Starting '$safeConnectorName' backend (custom stdioCommand, 127.0.0.1:$Port$secretPath)..." -ForegroundColor Cyan
    } elseif (Test-Path -LiteralPath $localDc) {
        $stdioCmd = 'node node_modules/@wonderwhy-er/desktop-commander/dist/index.js'
        Write-Host "[2/4] Starting '$safeConnectorName' backend (fast local node, 127.0.0.1:$Port$secretPath)..." -ForegroundColor Cyan
    } else {
        $stdioCmd = 'npx -y @wonderwhy-er/desktop-commander'
        Write-Host "[2/4] Starting '$safeConnectorName' backend (npx fallback — run 'npm install' for 6x faster calls)..." -ForegroundColor Yellow
    }

    $corsList = @("https://$dnsName")
    foreach ($origin in $cfg.corsOrigins) {
        if ($origin -and ($corsList -notcontains $origin)) { $corsList += $origin }
    }
    $corsArgs = @()
    foreach ($origin in $corsList) {
        $corsArgs += '--cors'
        $corsArgs += "`"$origin`""
    }

    $localGw = Join-Path $repoRoot 'node_modules\supergateway\dist\index.js'
    $commonArgs = @(
        '--stdio', "`"$($stdioCmd -replace '"', '\"')`"",
        '--outputTransport', 'streamableHttp',
        '--host', '127.0.0.1',
        '--port', "$Port",
        '--streamableHttpPath', $secretPath
    ) + $corsArgs

    if (Test-Path -LiteralPath $localGw) {
        $gwFile = $nodeExe
        $gwArgs = (@('node_modules/supergateway/dist/index.js') + $commonArgs) -join ' '
    } elseif ($npxCmd) {
        $gwFile = $npxCmd
        $gwArgs = (@('-y', 'supergateway') + $commonArgs) -join ' '
    } else {
        throw "supergateway not found. Run 'npm install' in $repoRoot first."
    }

    $gwProc = Start-Process -FilePath $gwFile `
        -WorkingDirectory $repoRoot `
        -ArgumentList $gwArgs `
        -NoNewWindow -PassThru `
        -RedirectStandardOutput $gwOut `
        -RedirectStandardError $gwErr

    $ready = $false
    for ($i = 0; $i -lt 90; $i++) {
        if ($gwProc.HasExited) {
            Write-Host 'supergateway exited unexpectedly. Log output:' -ForegroundColor Red
            if (Test-Path $gwErr) { Get-Content $gwErr -Tail 25 }
            if (Test-Path $gwOut) { Get-Content $gwOut -Tail 25 }
            exit 1
        }
        if (Test-PortOpen -TargetPort $Port) {
            $ready = $true
            break
        }
        Start-Sleep -Milliseconds 500
    }

    if (-not $ready) {
        Write-Host "Timed out waiting for port $Port to open (45s)." -ForegroundColor Red
        exit 1
    }

    Write-Host "[3/4] Enabling Tailscale Funnel -> https://$dnsName ..." -ForegroundColor Cyan
    $funnelOut = & $tailscaleExe funnel --bg --https=443 $Port 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Failed to enable Tailscale Funnel:' -ForegroundColor Red
        Write-Host $funnelOut
        exit 1
    }
    $funnelEnabled = $true

    $watcherScript = Join-Path $scriptDir 'watch-screenshots.ps1'
    if ($cfg.screenshotsDir -and (Test-Path -LiteralPath $watcherScript)) {
        Write-Host "[4/4] Starting screenshot sync -> $($cfg.screenshotsDir) ..." -ForegroundColor Cyan
        $watchOut = Join-Path $logDir 'screenshot-watcher.out.log'
        $watchErr = Join-Path $logDir 'screenshot-watcher.err.log'
        $watcherProc = Start-Process -FilePath 'powershell.exe' `
            -WorkingDirectory $repoRoot `
            -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File scripts\watch-screenshots.ps1 -TargetDir `"$($cfg.screenshotsDir)`" -MaxArchive $($cfg.maxScreenshotArchive)" `
            -NoNewWindow -PassThru `
            -RedirectStandardOutput $watchOut `
            -RedirectStandardError $watchErr
    } else {
        Write-Host '[4/4] Screenshot auto-sync skipped (set screenshotsDir in config.json to enable).' -ForegroundColor DarkGray
    }

    $watchdogScript = Join-Path $scriptDir 'watch-idle-stop.ps1'
    if ([int]$cfg.idleMinutes -gt 0 -and (Test-Path -LiteralPath $watchdogScript)) {
        $wdOut = Join-Path $logDir 'idle-watchdog.out.log'
        $wdErr = Join-Path $logDir 'idle-watchdog.err.log'
        $watchdogProc = Start-Process -FilePath 'powershell.exe' `
            -WorkingDirectory $repoRoot `
            -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File scripts\watch-idle-stop.ps1 -IdleMinutes $([int]$cfg.idleMinutes) -Action $($cfg.idleAction)" `
            -NoNewWindow -PassThru `
            -RedirectStandardOutput $wdOut `
            -RedirectStandardError $wdErr
    }

    $fullUrl = "https://$dnsName$secretPath"
    try { Set-Clipboard -Value $fullUrl } catch {}

    Write-Host ''
    Write-Host '======================================================================' -ForegroundColor Green
    Write-Host '  LOCAL MCP BRIDGE READY (URL copied to clipboard!)' -ForegroundColor Green
    Write-Host '======================================================================' -ForegroundColor Green
    Write-Host ''
    Write-Host "  Connector Name : @$safeConnectorName" -ForegroundColor Cyan
    Write-Host "  MCP URL        : $fullUrl" -ForegroundColor Yellow
    Write-Host ''
    Write-Host '  Add this permanent URL once in your MCP client (e.g. Gemini Custom Connectors):' -ForegroundColor White
    Write-Host "  https://gemini.google.com/customize/connectors -> + Custom -> Name: $safeConnectorName" -ForegroundColor White
    Write-Host "  Backend config : $env:USERPROFILE\.claude-server-commander\config.json" -ForegroundColor Gray
    if ($cfg.screenshotsDir) {
        Write-Host "  Screenshots    : Pictures\Screenshots -> $($cfg.screenshotsDir)\latest_screenshot.png" -ForegroundColor Gray
    }
    $historyLogPath = if ($cfg.saveChangeLogFile) { Join-Path $logDir 'changes-history.log' } else { '' }
    $liveLogLabel = if ($cfg.enableDiffLog) { 'ON (CREATE / EDIT +added/-removed / RUN / ERROR)' } else { 'OFF (errors only)' }
    Write-Host "  Live log       : $liveLogLabel" -ForegroundColor Gray
    if ($historyLogPath) {
        Write-Host "  Change history : $historyLogPath" -ForegroundColor Gray
    }
    if ([int]$cfg.idleMinutes -gt 0) {
        Write-Host ("  Idle watchdog  : ON ({0} min -> {1}, PC keep-awake active)" -f $cfg.idleMinutes, $cfg.idleAction) -ForegroundColor Cyan
    } else {
        Write-Host '  Idle watchdog  : OFF' -ForegroundColor Gray
    }
    Write-Host ''
    Write-Host '  Press Ctrl+C when done: Tailscale Funnel, supergateway, and watcher stop cleanly.' -ForegroundColor Cyan
    Write-Host '======================================================================' -ForegroundColor Green
    Write-Host ''

    $sessionStats = @{ Created = 0; Edited = 0; Added = 0; Removed = 0 }
    $logOffset = if (Test-Path -LiteralPath $gwOut) { (Get-Item -LiteralPath $gwOut).Length } else { 0L }
    $utf8 = [System.Text.Encoding]::UTF8

    while (-not $gwProc.HasExited) {
        if (Test-Path -LiteralPath $gwOut) {
            try {
                $fs = [System.IO.File]::Open($gwOut, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                try {
                    if ($fs.Length -gt $logOffset) {
                        $toRead = [int]($fs.Length - $logOffset)
                        $fs.Seek($logOffset, [System.IO.SeekOrigin]::Begin) | Out-Null
                        $buf = New-Object byte[] $toRead
                        $read = $fs.Read($buf, 0, $toRead)
                        if ($read -gt 0) {
                            $lastNl = [Array]::LastIndexOf($buf, [byte]10, $read - 1)
                            if ($lastNl -ge 0) {
                                $chunk = $utf8.GetString($buf, 0, $lastNl + 1)
                                $logOffset += ($lastNl + 1)
                                foreach ($ln in ($chunk -split "`r?`n")) {
                                    if ($ln) {
                                        Show-McpLogLine -Line $ln -Stats $sessionStats -ShortPrefixes $cfg.shortPathPrefixes -PrintConsole $cfg.enableDiffLog -HistoryLogPath $historyLogPath
                                    }
                                }
                            }
                        }
                    }
                } finally {
                    $fs.Close()
                }
            } catch {}
        }
        Start-Sleep -Milliseconds 400
    }

    Write-Host 'supergateway exited. Disabling Tailscale Funnel...' -ForegroundColor Yellow
}
finally {
    Write-Host ''
    if ($sessionStats -and ($sessionStats.Created -gt 0 -or $sessionStats.Edited -gt 0)) {
        Write-Host ("Session summary: {0} files created, {1} edits (+{2} / -{3} lines)." -f $sessionStats.Created, $sessionStats.Edited, $sessionStats.Added, $sessionStats.Removed) -ForegroundColor Cyan
    }
    Write-Host 'Stopping Tailscale Funnel, supergateway, and screenshot watcher...' -ForegroundColor Gray
    if ($funnelEnabled) {
        try { & $tailscaleExe funnel --https=443 off 2>$null | Out-Null } catch {}
    }
    if ($watchdogProc) { Stop-ProcessTree -ProcessId $watchdogProc.Id }
    if ($watcherProc) { Stop-ProcessTree -ProcessId $watcherProc.Id }
    if ($gwProc) { Stop-ProcessTree -ProcessId $gwProc.Id }
    Write-Host 'Done. Local MCP bridge stopped cleanly.' -ForegroundColor Green
}
