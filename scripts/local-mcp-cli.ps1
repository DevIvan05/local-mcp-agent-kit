param(
    [Parameter(Position = 0)]
    [string]$Command = 'setup',
    [Parameter(Position = 1)]
    [string]$Arg1 = '',
    [Parameter(Position = 2)]
    [string]$Arg2 = ''
)

$ErrorActionPreference = 'Stop'
try {
    $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $OutputEncoding
} catch {}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptDir
$cfgPath = Join-Path $repoRoot 'config.json'
$exampleCfgPath = Join-Path $repoRoot 'mcp-setup\config.example.json'
if (-not (Test-Path -LiteralPath $exampleCfgPath)) {
    $exampleCfgPath = Join-Path $repoRoot 'config.example.json'
}
$verifyScript = Join-Path $repoRoot 'mcp-setup\verify-setup.ps1'
$secretFile = Join-Path $repoRoot 'secret-path.txt'
$startupDir = [Environment]::GetFolderPath('Startup')
$startupLnk = Join-Path $startupDir 'Local-MCP-Bridge.lnk'

function Format-IdleActionLabel([string]$Act) {
    switch ($Act) {
        'Tunnel'     { return 'Stop Tunnel only (keep PC on)' }
        'ShutdownPC' { return 'Stop Tunnel + Shutdown PC' }
        'SleepPC'    { return 'Stop Tunnel + Sleep PC' }
        default      { return $Act }
    }
}

function Normalize-DirectoryInput([string]$RawPath) {
    if ([string]::IsNullOrWhiteSpace($RawPath)) { return '' }
    $p = $RawPath.Trim().Trim('"').Trim()
    if ($p.Contains('"')) { return '' }
    if ($p.Length -gt 3) { $p = $p.TrimEnd('\', '/') }
    return $p
}

function Get-DefaultConfig {
    if (Test-Path -LiteralPath $exampleCfgPath) {
        try {
            $raw = Get-Content -LiteralPath $exampleCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
            return [ordered]@{
                connectorName        = if ($null -ne $raw.PSObject.Properties['connectorName'] -and $raw.connectorName) { ([string]$raw.connectorName).Trim().TrimStart('@') } else { 'Local MCP' }
                port                 = if ($null -ne $raw.PSObject.Properties['port'] -and $null -ne $raw.port) { [int]$raw.port } else { 8000 }
                enableDiffLog        = if ($null -ne $raw.PSObject.Properties['enableDiffLog'] -and $null -ne $raw.enableDiffLog) { [bool]$raw.enableDiffLog } else { $true }
                saveChangeLogFile    = if ($null -ne $raw.PSObject.Properties['saveChangeLogFile'] -and $null -ne $raw.saveChangeLogFile) { [bool]$raw.saveChangeLogFile } else { $false }
                corsOrigins          = if ($null -ne $raw.PSObject.Properties['corsOrigins'] -and $null -ne $raw.corsOrigins) { @($raw.corsOrigins | Where-Object { $_ } | ForEach-Object { [string]$_ }) } else { @('https://gemini.google.com') }
                screenshotsDir       = if ($null -ne $raw.PSObject.Properties['screenshotsDir'] -and $null -ne $raw.screenshotsDir) { [string]$raw.screenshotsDir } else { '' }
                maxScreenshotArchive = if ($null -ne $raw.PSObject.Properties['maxScreenshotArchive'] -and $null -ne $raw.maxScreenshotArchive) { [int]$raw.maxScreenshotArchive } else { 30 }
                idleMinutes          = if ($null -ne $raw.PSObject.Properties['idleMinutes'] -and $null -ne $raw.idleMinutes) { [int]$raw.idleMinutes } else { 0 }
                idleAction           = if ($null -ne $raw.PSObject.Properties['idleAction'] -and $raw.idleAction) { [string]$raw.idleAction } else { 'Tunnel' }
                shortPathPrefixes    = if ($null -ne $raw.PSObject.Properties['shortPathPrefixes'] -and $null -ne $raw.shortPathPrefixes) { @($raw.shortPathPrefixes | Where-Object { $_ } | ForEach-Object { [string]$_ }) } else { @('%USERPROFILE%\Documents\', '%USERPROFILE%\Projects\') }
                stdioCommand         = if ($null -ne $raw.PSObject.Properties['stdioCommand'] -and $null -ne $raw.stdioCommand) { [string]$raw.stdioCommand } else { '' }
            }
        } catch {}
    }
    return [ordered]@{
        connectorName        = 'Local MCP'
        port                 = 8000
        enableDiffLog        = $true
        saveChangeLogFile    = $false
        corsOrigins          = @('https://gemini.google.com')
        screenshotsDir       = ''
        maxScreenshotArchive = 30
        idleMinutes          = 0
        idleAction           = 'Tunnel'
        shortPathPrefixes    = @('%USERPROFILE%\Documents\', '%USERPROFILE%\Projects\')
        stdioCommand         = ''
    }
}

function Load-Config {
    $cfg = Get-DefaultConfig
    if (Test-Path -LiteralPath $cfgPath) {
        try {
            $raw = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($key in @($cfg.Keys)) {
                if ($null -ne $raw.PSObject.Properties[$key] -and $null -ne $raw.$key) {
                    $val = $raw.$key
                    if ($key -in @('corsOrigins', 'shortPathPrefixes')) {
                        $cfg[$key] = @($val | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
                    } elseif ($key -eq 'connectorName') {
                        $cleanName = ([string]$val).Trim().TrimStart('@')
                        if ($cleanName) { $cfg[$key] = $cleanName }
                    } else {
                        $cfg[$key] = $val
                    }
                }
            }
        } catch {
            Write-Host 'WARN: config.json could not be parsed; loaded defaults.' -ForegroundColor Yellow
        }
    }
    return $cfg
}

function Save-Config([System.Collections.IDictionary]$Cfg) {
    $json = $Cfg | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($cfgPath, $json + "`r`n", [System.Text.UTF8Encoding]::new($false))
}

function Test-AutoStartEnabled {
    return (Test-Path -LiteralPath $startupLnk)
}

function Set-AutoStart([bool]$Enable) {
    if ($Enable) {
        $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        if (-not (Test-Path -LiteralPath $psExe)) { $psExe = 'powershell.exe' }
        $wsh = New-Object -ComObject WScript.Shell
        $sc = $wsh.CreateShortcut($startupLnk)
        $sc.TargetPath = $psExe
        $sc.Arguments = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$scriptDir\start-local-mcp.ps1`""
        $sc.WorkingDirectory = $repoRoot
        $sc.WindowStyle = 7  # Minimized window on Windows logon
        $sc.Description = 'Local MCP Bridge (Tailscale Funnel)'
        $sc.Save()
        Write-Host "Auto-start with Windows: ENABLED ($startupLnk)" -ForegroundColor Green
    } else {
        if (Test-Path -LiteralPath $startupLnk) {
            Remove-Item -LiteralPath $startupLnk -Force
        }
        Write-Host 'Auto-start with Windows: DISABLED' -ForegroundColor Yellow
    }
}

function New-SecretPathNow {
    $bytes = New-Object byte[] 16
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $hex = ($bytes | ForEach-Object { $_.ToString('x2') }) -join ''
    $path = "/mcp-$hex"
    [System.IO.File]::WriteAllText($secretFile, $path, [System.Text.UTF8Encoding]::new($false))
    Write-Host "New secret path generated: $path (saved in secret-path.txt)" -ForegroundColor Green
    Write-Host 'Restart Local MCP and update the URL in your MCP client.' -ForegroundColor Yellow
}

function Run-NpmInstall {
    $npmCmd = Get-Command npm.cmd -ErrorAction SilentlyContinue
    if (-not $npmCmd) { $npmCmd = Get-Command npm -ErrorAction SilentlyContinue }
    if (-not $npmCmd) {
        Write-Host 'npm not found on PATH. Install Node.js 22+ LTS first: winget install OpenJS.NodeJS.LTS' -ForegroundColor Red
        return 1
    }
    Push-Location -LiteralPath $repoRoot
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $npmCmd.Source install --no-audit --no-fund
        return $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
        Pop-Location
    }
}

function Show-Status {
    $cfg = Load-Config
    $autoStart = Test-AutoStartEnabled
    $depsOk = (Test-Path -LiteralPath (Join-Path $repoRoot 'node_modules\supergateway\dist\index.js')) -and
              (Test-Path -LiteralPath (Join-Path $repoRoot 'node_modules\@wonderwhy-er\desktop-commander\dist\index.js'))
    $running = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
        $_.CommandLine -match 'start-local-mcp\.ps1'
    })
    $tsExe = (Get-Command tailscale -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
    if (-not $tsExe) {
        foreach ($cand in @('C:\Program Files\Tailscale\tailscale.exe', 'C:\Program Files (x86)\Tailscale\tailscale.exe')) {
            if (Test-Path -LiteralPath $cand) { $tsExe = $cand; break }
        }
    }
    $tsState = 'Not installed'
    $dnsName = ''
    if ($tsExe) {
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $raw = & $tsExe status --json 2>$null
            if ($LASTEXITCODE -eq 0 -and $raw) {
                $obj = ($raw -join "`n") | ConvertFrom-Json
                $tsState = [string]$obj.BackendState
                if ($obj.Self -and $obj.Self.DNSName) { $dnsName = $obj.Self.DNSName.TrimEnd('.') }
            }
        } catch {
            $tsState = 'Unavailable'
        } finally {
            $ErrorActionPreference = $prevEap
        }
    }

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  Local MCP Agent Kit -- Status' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ("  Bridge running        : {0}" -f $(if ($running.Count -gt 0) { "YES (PID $($running[0].ProcessId))" } else { 'NO' })) -ForegroundColor $(if ($running.Count -gt 0) { 'Green' } else { 'Gray' })
    Write-Host ("  Tailscale             : {0}{1}" -f $tsState, $(if ($dnsName) { " ($dnsName)" } else { '' }))
    Write-Host ("  Local dependencies    : {0}" -f $(if ($depsOk) { 'INSTALLED' } else { 'MISSING (run: .\Start-Local-MCP.cmd install)' })) -ForegroundColor $(if ($depsOk) { 'Green' } else { 'Yellow' })
    Write-Host ("  Config file           : {0}" -f $(if (Test-Path -LiteralPath $cfgPath) { $cfgPath } else { 'Using defaults (not saved yet)' }))
    Write-Host ("  Connector name        : @{0}" -f $cfg.connectorName)
    Write-Host ("  Local port            : {0}" -f $cfg.port)
    Write-Host ("  Auto-start with PC    : {0}" -f $(if ($autoStart) { 'ON' } else { 'OFF' })) -ForegroundColor $(if ($autoStart) { 'Green' } else { 'Gray' })
    Write-Host ("  Live diff console log : {0}" -f $(if ($cfg.enableDiffLog) { 'ON' } else { 'OFF' }))
    Write-Host ("  Save change log file  : {0}" -f $(if ($cfg.saveChangeLogFile) { 'ON (%TEMP%\local-mcp-logs\changes-history.log)' } else { 'OFF' }))
    Write-Host ("  Screenshots auto-sync : {0}" -f $(if ($cfg.screenshotsDir) { $cfg.screenshotsDir } else { 'OFF' }))
    $wdSummary = if ([int]$cfg.idleMinutes -gt 0) { "ON ($($cfg.idleMinutes) min -> $(Format-IdleActionLabel $cfg.idleAction))" } else { 'OFF' }
    Write-Host ("  Idle watchdog         : {0}" -f $wdSummary) -ForegroundColor $(if ([int]$cfg.idleMinutes -gt 0) { 'Green' } else { 'Gray' })
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ''
}

function Show-Help {
    Write-Host ''
    Write-Host 'Local MCP Agent Kit CLI' -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'Usage:' -ForegroundColor White
    Write-Host '  .\Start-Local-MCP.cmd                              Start the Local MCP bridge directly'
    Write-Host '  .\Start-Local-MCP.cmd setup                        Interactive settings menu'
    Write-Host '  .\Start-Local-MCP.cmd verify                       Verify Node, Tailscale, Funnel, security & handshake'
    Write-Host '  .\Start-Local-MCP.cmd status                       Show current configuration & runtime status'
    Write-Host '  .\Start-Local-MCP.cmd autostart <on|off>           Start bridge minimized on Windows logon'
    Write-Host '  .\Start-Local-MCP.cmd logs <on|off>                Toggle live CREATE/EDIT diff log in console'
    Write-Host '  .\Start-Local-MCP.cmd changelog <on|off>           Toggle persistent changes-history.log file'
    Write-Host '  .\Start-Local-MCP.cmd watchdog [tunnel|shutdown|sleep] [minutes]'
    Write-Host '  .\Start-Local-MCP.cmd install                      Run npm install in kit folder'
    Write-Host '  .\Start-Local-MCP.cmd rotate-secret                Generate a new random secret MCP path'
    Write-Host '  .\Start-Local-MCP.cmd help                         Show this help'
    Write-Host ''
}

function Run-InteractiveSetup {
    $cfg = Load-Config
    $dirty = $false

    while ($true) {
        $autoStart = Test-AutoStartEnabled
        $depsOk = (Test-Path -LiteralPath (Join-Path $repoRoot 'node_modules\supergateway\dist\index.js')) -and
                  (Test-Path -LiteralPath (Join-Path $repoRoot 'node_modules\@wonderwhy-er\desktop-commander\dist\index.js'))

        Clear-Host
        Write-Host '============================================================' -ForegroundColor Cyan
        Write-Host '  Local MCP Agent Kit -- Interactive Setup CLI' -ForegroundColor Cyan
        Write-Host '============================================================' -ForegroundColor Cyan
        Write-Host ("  [1] Connector name        : @{0}" -f $cfg.connectorName)
        Write-Host ("  [2] Local port            : {0}" -f $cfg.port)
        Write-Host ("  [3] Auto-start with PC    : [{0}]" -f $(if ($autoStart) { 'ON ' } else { 'OFF' })) -ForegroundColor $(if ($autoStart) { 'Green' } else { 'Gray' })
        Write-Host ("  [4] Live diff console log : [{0}]" -f $(if ($cfg.enableDiffLog) { 'ON ' } else { 'OFF' })) -ForegroundColor $(if ($cfg.enableDiffLog) { 'Green' } else { 'Gray' })
        Write-Host ("  [5] Save change log file  : [{0}]" -f $(if ($cfg.saveChangeLogFile) { 'ON ' } else { 'OFF' })) -ForegroundColor $(if ($cfg.saveChangeLogFile) { 'Green' } else { 'Gray' })
        Write-Host ("  [6] Screenshots sync dir  : {0}" -f $(if ($cfg.screenshotsDir) { $cfg.screenshotsDir } else { '[OFF]' }))
        $wdMenuLabel = if ([int]$cfg.idleMinutes -gt 0) { "[ON ] $($cfg.idleMinutes) min -> $(Format-IdleActionLabel $cfg.idleAction)" } else { '[OFF] (enter 0 to disable, or 1-240 min)' }
        Write-Host ("  [7] Idle watchdog         : {0}" -f $wdMenuLabel) -ForegroundColor $(if ([int]$cfg.idleMinutes -gt 0) { 'Green' } else { 'Gray' })
        Write-Host ("  [8] npm dependencies      : {0}" -f $(if ($depsOk) { 'Installed (reinstall/update)' } else { 'NOT INSTALLED (run npm install)' })) -ForegroundColor $(if ($depsOk) { 'Gray' } else { 'Yellow' })
        Write-Host '  [9] Rotate secret URL path'
        Write-Host '  [V] Verify setup (Node, Tailscale, Funnel, Security, MCP handshake)' -ForegroundColor Cyan
        Write-Host '------------------------------------------------------------' -ForegroundColor DarkGray
        Write-Host ("  [S] Save config.json{0}" -f $(if ($dirty) { ' *unsaved changes*' } else { '' })) -ForegroundColor Yellow
        Write-Host '  [R] Save & Start Local MCP Bridge now' -ForegroundColor Green
        Write-Host '  [Q] Quit' -ForegroundColor Gray
        Write-Host '============================================================' -ForegroundColor Cyan

        $choice = (Read-Host 'Select option').Trim().ToUpperInvariant()

        switch ($choice) {
            '1' {
                $val = (Read-Host "Connector name without @ (current: $($cfg.connectorName))").Trim().TrimStart('@').Replace('"', '')
                if ($val) { $cfg.connectorName = $val; $dirty = $true }
            }
            '2' {
                $val = (Read-Host "Local port 1024-65535 (current: $($cfg.port))").Trim()
                $parsed = 0
                if ([int]::TryParse($val, [ref]$parsed) -and $parsed -ge 1024 -and $parsed -le 65535) {
                    $cfg.port = $parsed; $dirty = $true
                }
            }
            '3' {
                Set-AutoStart (-not $autoStart)
                Start-Sleep -Milliseconds 900
            }
            '4' {
                $cfg.enableDiffLog = -not [bool]$cfg.enableDiffLog
                $dirty = $true
            }
            '5' {
                $cfg.saveChangeLogFile = -not [bool]$cfg.saveChangeLogFile
                $dirty = $true
            }
            '6' {
                Write-Host 'Enter folder path for screenshot sync (e.g. G:\My Drive\Agent_Screenshots), or type OFF to disable:' -ForegroundColor Gray
                $val = (Read-Host "Screenshots dir (current: $($cfg.screenshotsDir))").Trim()
                if ($val -ieq 'OFF' -or $val -eq '-') {
                    $cfg.screenshotsDir = ''; $dirty = $true
                } elseif ($val) {
                    $cleanDir = Normalize-DirectoryInput $val
                    if ($cleanDir) {
                        $cfg.screenshotsDir = $cleanDir; $dirty = $true
                    } else {
                        Write-Host 'Invalid path (embedded quotes are not allowed).' -ForegroundColor Red
                        Start-Sleep -Milliseconds 1200
                    }
                }
            }
            '7' {
                $curWd = if ([int]$cfg.idleMinutes -gt 0) { "$($cfg.idleMinutes) min" } else { 'OFF' }
                Write-Host 'Enter idle timeout in minutes (1-240) to auto-run watchdog with the bridge, or 0 / OFF to disable:' -ForegroundColor Gray
                $minsRaw = (Read-Host "Idle minutes (current: $curWd)").Trim()
                if ($minsRaw -eq '0' -or $minsRaw -ieq 'OFF' -or $minsRaw -eq '-') {
                    $cfg.idleMinutes = 0
                    $dirty = $true
                } else {
                    $mins = 0
                    if ([int]::TryParse($minsRaw, [ref]$mins) -and $mins -ge 1 -and $mins -le 240) {
                        $cfg.idleMinutes = $mins; $dirty = $true
                        Write-Host 'Choose action on idle: [1] Stop Tunnel only  [2] Shutdown PC  [3] Sleep PC' -ForegroundColor Gray
                        $actRaw = (Read-Host "Idle action [1/2/3 or Tunnel/ShutdownPC/SleepPC] (current: $($cfg.idleAction))").Trim()
                        switch ($actRaw.ToLowerInvariant()) {
                            '1'          { $cfg.idleAction = 'Tunnel';     $dirty = $true }
                            'tunnel'     { $cfg.idleAction = 'Tunnel';     $dirty = $true }
                            '2'          { $cfg.idleAction = 'ShutdownPC'; $dirty = $true }
                            'shutdown'   { $cfg.idleAction = 'ShutdownPC'; $dirty = $true }
                            'shutdownpc' { $cfg.idleAction = 'ShutdownPC'; $dirty = $true }
                            '3'          { $cfg.idleAction = 'SleepPC';    $dirty = $true }
                            'sleep'      { $cfg.idleAction = 'SleepPC';    $dirty = $true }
                            'sleeppc'    { $cfg.idleAction = 'SleepPC';    $dirty = $true }
                        }
                    }
                }
            }
            '8' {
                Write-Host 'Running npm install...' -ForegroundColor Cyan
                $rc = Run-NpmInstall
                if ($rc -ne 0) { Write-Host "npm install exited with code $rc." -ForegroundColor Red }
                Read-Host 'Press Enter to continue'
            }
            '9' {
                $confirm = (Read-Host 'Generate a new secret URL path? You will need to update it in your MCP client (y/N)').Trim()
                if ($confirm -ieq 'y') {
                    New-SecretPathNow
                    Read-Host 'Press Enter to continue'
                }
            }
            'V' {
                if (Test-Path -LiteralPath $verifyScript) {
                    & $verifyScript
                } else {
                    Write-Host "Verify script not found: $verifyScript" -ForegroundColor Red
                }
                Read-Host 'Press Enter to continue'
            }
            'S' {
                Save-Config $cfg
                $dirty = $false
                Write-Host "Saved to $cfgPath" -ForegroundColor Green
                Start-Sleep -Milliseconds 900
            }
            'R' {
                Save-Config $cfg
                $dirty = $false
                & (Join-Path $scriptDir 'start-local-mcp.ps1')
                exit $LASTEXITCODE
            }
            'Q' {
                if ($dirty) {
                    $savePrompt = (Read-Host 'Save changes to config.json before exit? (Y/n)').Trim()
                    if ($savePrompt -ne 'n' -and $savePrompt -ne 'N') {
                        Save-Config $cfg
                        Write-Host "Saved to $cfgPath" -ForegroundColor Green
                    }
                }
                return
            }
        }
    }
}

switch ($Command.ToLowerInvariant()) {
    'setup' { Run-InteractiveSetup }
    'config' { Run-InteractiveSetup }
    'start' {
        & (Join-Path $scriptDir 'start-local-mcp.ps1')
        exit $LASTEXITCODE
    }
    'verify' {
        & $verifyScript
        exit $LASTEXITCODE
    }
    'status' { Show-Status }
    'autostart' {
        if ($Arg1 -ieq 'on' -or $Arg1 -ieq 'true' -or $Arg1 -eq '1') {
            Set-AutoStart $true
        } elseif ($Arg1 -ieq 'off' -or $Arg1 -ieq 'false' -or $Arg1 -eq '0') {
            Set-AutoStart $false
        } else {
            Write-Host "Usage: .\Start-Local-MCP.cmd autostart <on|off> (currently: $(if (Test-AutoStartEnabled) {'ON'} else {'OFF'}))"
            exit 2
        }
    }
    'logs' {
        $cfg = Load-Config
        if ($Arg1 -ieq 'on' -or $Arg1 -ieq 'true' -or $Arg1 -eq '1') {
            $cfg.enableDiffLog = $true; Save-Config $cfg
            Write-Host 'Live diff console log: ON' -ForegroundColor Green
        } elseif ($Arg1 -ieq 'off' -or $Arg1 -ieq 'false' -or $Arg1 -eq '0') {
            $cfg.enableDiffLog = $false; Save-Config $cfg
            Write-Host 'Live diff console log: OFF (errors only)' -ForegroundColor Yellow
        } else {
            Write-Host "Usage: .\Start-Local-MCP.cmd logs <on|off> (currently: $(if ($cfg.enableDiffLog) {'ON'} else {'OFF'}))"
            exit 2
        }
    }
    'changelog' {
        $cfg = Load-Config
        if ($Arg1 -ieq 'on' -or $Arg1 -ieq 'true' -or $Arg1 -eq '1') {
            $cfg.saveChangeLogFile = $true; Save-Config $cfg
            Write-Host 'Persistent change log file: ON (%TEMP%\local-mcp-logs\changes-history.log)' -ForegroundColor Green
        } elseif ($Arg1 -ieq 'off' -or $Arg1 -ieq 'false' -or $Arg1 -eq '0') {
            $cfg.saveChangeLogFile = $false; Save-Config $cfg
            Write-Host 'Persistent change log file: OFF' -ForegroundColor Yellow
        } else {
            Write-Host "Usage: .\Start-Local-MCP.cmd changelog <on|off> (currently: $(if ($cfg.saveChangeLogFile) {'ON'} else {'OFF'}))"
            exit 2
        }
    }
    'watchdog' {
        $actionMap = @{ 'tunnel' = 'Tunnel'; 'shutdown' = 'ShutdownPC'; 'shutdownpc' = 'ShutdownPC'; 'sleep' = 'SleepPC'; 'sleeppc' = 'SleepPC' }
        $wdArgs = @{}
        $parsedNum = 0
        if ($Arg1) {
            if ($actionMap.ContainsKey($Arg1.ToLowerInvariant())) {
                $wdArgs['Action'] = $actionMap[$Arg1.ToLowerInvariant()]
            } elseif ([int]::TryParse($Arg1, [ref]$parsedNum) -and -not $Arg2) {
                if ($parsedNum -ge 1 -and $parsedNum -le 1440) {
                    $wdArgs['IdleMinutes'] = $parsedNum
                } else {
                    Write-Host "Invalid idle minutes '$Arg1' (expected 1-1440)." -ForegroundColor Red
                    exit 2
                }
            } else {
                Write-Host "Invalid watchdog action '$Arg1'. Usage: .\Start-Local-MCP.cmd watchdog [tunnel|shutdown|sleep] [minutes]" -ForegroundColor Red
                exit 2
            }
        }
        if ($Arg2) {
            $mins = 0
            if ([int]::TryParse($Arg2, [ref]$mins) -and $mins -ge 1 -and $mins -le 1440) {
                $wdArgs['IdleMinutes'] = $mins
            } else {
                Write-Host "Invalid idle minutes '$Arg2' (expected 1-1440)." -ForegroundColor Red
                exit 2
            }
        }
        & (Join-Path $scriptDir 'watch-idle-stop.ps1') @wdArgs
        exit $LASTEXITCODE
    }
    'install' {
        $rc = Run-NpmInstall
        exit $rc
    }
    'rotate-secret' { New-SecretPathNow }
    'help' { Show-Help }
    default {
        Write-Host "Unknown command: $Command" -ForegroundColor Red
        Show-Help
        exit 2
    }
}
