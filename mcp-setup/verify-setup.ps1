param(
    [switch]$SkipHandshake
)

$ErrorActionPreference = 'Continue'
try {
    $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $OutputEncoding
} catch {}

$setupDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $setupDir

$passed = 0
$warned = 0
$failed = 0

function Report-Check {
    param(
        [ValidateSet('PASS', 'WARN', 'FAIL')]
        [string]$State,
        [string]$Title,
        [string]$Detail = ''
    )
    switch ($State) {
        'PASS' { $script:passed++; $color = 'Green' }
        'WARN' { $script:warned++; $color = 'Yellow' }
        'FAIL' { $script:failed++; $color = 'Red' }
    }
    Write-Host ("  [{0}] {1}" -f $State, $Title) -ForegroundColor $color
    if ($Detail) {
        Write-Host ("         {0}" -f $Detail) -ForegroundColor Gray
    }
}

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  Local MCP Agent Kit -- Setup Verification' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

# 1. Node.js >= 22 (22.12+ recommended for desktop-commander + native global WebCrypto)
$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
if ($nodeCmd) {
    $nodeVerRaw = ([string](& node -v 2>$null | Select-Object -First 1)).Trim()
    $major = 0; $minor = 0
    if ($nodeVerRaw -match '^v(\d+)\.(\d+)') {
        $major = [int]$Matches[1]
        $minor = [int]$Matches[2]
    }
    if ($major -gt 22 -or ($major -eq 22 -and $minor -ge 12)) {
        Report-Check 'PASS' "Node.js $nodeVerRaw"
    } elseif ($major -eq 22) {
        Report-Check 'WARN' "Node.js $nodeVerRaw (22.12+ LTS recommended)" 'Upgrade Node.js to 22.12+ LTS: winget install OpenJS.NodeJS.LTS'
    } else {
        Report-Check 'FAIL' "Node.js '$nodeVerRaw' is too old (requires Node.js 22+ LTS)" 'Install Node.js 22+ LTS (https://nodejs.org or: winget install OpenJS.NodeJS.LTS)'
    }
} else {
    Report-Check 'FAIL' 'Node.js not found on PATH' 'Install Node.js 22+ LTS: winget install OpenJS.NodeJS.LTS'
}

# 2. Local npm dependencies
$gwPath = Join-Path $repoRoot 'node_modules\supergateway\dist\index.js'
$dcPath = Join-Path $repoRoot 'node_modules\@wonderwhy-er\desktop-commander\dist\index.js'
if ((Test-Path -LiteralPath $gwPath) -and (Test-Path -LiteralPath $dcPath)) {
    Report-Check 'PASS' 'Local npm dependencies installed (supergateway + desktop-commander)'
} else {
    Report-Check 'FAIL' 'Local npm dependencies missing' 'Run: .\Start-Local-MCP.cmd install  (or: npm install)'
}

# 3. Tailscale binary & connection
$tsExe = (Get-Command tailscale -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
if (-not $tsExe -and (Test-Path -LiteralPath 'C:\Program Files\Tailscale\tailscale.exe')) {
    $tsExe = 'C:\Program Files\Tailscale\tailscale.exe'
}
if (-not $tsExe -and (Test-Path -LiteralPath 'C:\Program Files (x86)\Tailscale\tailscale.exe')) {
    $tsExe = 'C:\Program Files (x86)\Tailscale\tailscale.exe'
}

if (-not $tsExe) {
    Report-Check 'FAIL' 'Tailscale not installed' 'Run: winget install --id Tailscale.Tailscale  (see mcp-setup\TAILSCALE_SETUP.md)'
} else {
    $tsRaw = & $tsExe status --json 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $tsRaw) {
        Report-Check 'FAIL' 'Tailscale service is not responding' 'Start Tailscale from Start Menu and sign in.'
    } else {
        try {
            $ts = ($tsRaw -join "`n") | ConvertFrom-Json
            if ($ts.BackendState -eq 'Running') {
                Report-Check 'PASS' 'Tailscale connected (state: Running)'
            } else {
                Report-Check 'FAIL' "Tailscale is not Running (state: $($ts.BackendState))" 'Run: tailscale up  (or sign in via Tailscale tray icon)'
            }

            $dnsName = if ($ts.Self -and $ts.Self.DNSName) { $ts.Self.DNSName.TrimEnd('.') } else { '' }
            if ($dnsName -and $ts.MagicDNSSuffix) {
                Report-Check 'PASS' "MagicDNS enabled ($dnsName)"
            } else {
                Report-Check 'FAIL' 'MagicDNS is not enabled' 'Enable MagicDNS at https://login.tailscale.com/admin/dns'
            }

            $caps = @()
            if ($ts.Self -and $ts.Self.Capabilities) { $caps = @($ts.Self.Capabilities) }

            $hasHttps = ($caps -contains 'https') -or (($caps | Where-Object { $_ -match '/cap/https' }).Count -gt 0)
            if ($hasHttps) {
                Report-Check 'PASS' 'Tailscale HTTPS Certificates enabled'
            } else {
                Report-Check 'FAIL' 'Tailscale HTTPS Certificates disabled' 'Enable HTTPS Certificates at https://login.tailscale.com/admin/dns'
            }

            $hasFunnel = ($caps -contains 'funnel') -or (($caps | Where-Object { $_ -match 'funnel' }).Count -gt 0)
            if ($hasFunnel) {
                Report-Check 'PASS' 'Tailscale Funnel capability enabled on this node'
            } else {
                Report-Check 'FAIL' 'Tailscale Funnel is NOT allowed by ACL policy' 'Run "tailscale funnel --bg 8000" for 1-click enable, or add nodeAttrs ["funnel"] under Access controls -> JSON editor (see mcp-setup\TAILSCALE_SETUP.md)'
            }
        } catch {
            Report-Check 'FAIL' 'Could not parse tailscale status --json' $_.Exception.Message
        }
    }
}

# 4. Kit config.json
$kitCfgPath = Join-Path $repoRoot 'config.json'
$expectedName = 'Local MCP'
$hasCustomStdio = $false
if (Test-Path -LiteralPath $kitCfgPath) {
    try {
        $kitCfg = Get-Content -LiteralPath $kitCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($kitCfg.connectorName) { $expectedName = ([string]$kitCfg.connectorName).Trim().TrimStart('@') }
        if ($kitCfg.stdioCommand -and -not [string]::IsNullOrWhiteSpace([string]$kitCfg.stdioCommand)) { $hasCustomStdio = $true }
        $cfgIssues = @()
        if ($null -ne $kitCfg.PSObject.Properties['port'] -and ([int]$kitCfg.port -lt 1024 -or [int]$kitCfg.port -gt 65535)) {
            $cfgIssues += "invalid port=$($kitCfg.port)"
        }
        if ($null -ne $kitCfg.PSObject.Properties['idleAction'] -and $kitCfg.idleAction -and ($kitCfg.idleAction -notin @('Tunnel', 'ShutdownPC', 'SleepPC'))) {
            $cfgIssues += "invalid idleAction=$($kitCfg.idleAction)"
        }
        if ($null -ne $kitCfg.PSObject.Properties['corsOrigins'] -and $kitCfg.corsOrigins) {
            foreach ($o in @($kitCfg.corsOrigins)) {
                $os = ([string]$o).Trim().TrimEnd('/')
                if ($os -and $os -notmatch '^https?://[a-zA-Z0-9._-]+(:\d{1,5})?$') { $cfgIssues += "invalid corsOrigin='$os'" }
            }
        }
        if ($cfgIssues.Count -gt 0) {
            Report-Check 'FAIL' "Kit config.json has invalid settings: $($cfgIssues -join '; ')" 'Fix config.json or re-save via Setup-Local-MCP.cmd'
        } else {
            Report-Check 'PASS' "Kit config.json valid (connector: @$expectedName, port: $($kitCfg.port))"
        }
    } catch {
        Report-Check 'FAIL' 'Kit config.json has invalid JSON' $_.Exception.Message
    }
} else {
    Report-Check 'WARN' 'Kit config.json not created yet (using defaults)' 'Run: Setup-Local-MCP.cmd (or .\Start-Local-MCP.cmd setup)'
}

# 5. Backend security config (~/.claude-server-commander/config.json)
$dcCfgPath = Join-Path $env:USERPROFILE '.claude-server-commander\config.json'
if (Test-Path -LiteralPath $dcCfgPath) {
    try {
        $dcCfg = Get-Content -LiteralPath $dcCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $dirs = @($dcCfg.allowedDirectories | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
        $blocked = @($dcCfg.blockedCommands | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
        if ($dirs.Count -eq 0) {
            Report-Check 'WARN' 'Backend allowedDirectories is empty (unrestricted filesystem!)' "Edit $dcCfgPath using mcp-setup\desktop-commander.config.example.json"
        } else {
            $kitNorm = [System.IO.Path]::GetFullPath($repoRoot.Replace('/', '\')).TrimEnd('\')
            $exposesKit = $false
            $unrestrictedRoot = $false
            foreach ($d in $dirs) {
                $rawDir = ([string]$d).Trim()
                if ($rawDir -in @('/', '\', '*')) {
                    $unrestrictedRoot = $true
                    $exposesKit = $true
                    continue
                }
                if ($rawDir -match '^~([\\/]|$)') {
                    $rawDir = $env:USERPROFILE + $rawDir.Substring(1)
                }
                $rawDir = [Environment]::ExpandEnvironmentVariables($rawDir).Replace('/', '\')
                if (-not $rawDir) { continue }
                try {
                    $dn = [System.IO.Path]::GetFullPath($rawDir).TrimEnd('\')
                } catch {
                    $dn = $rawDir.TrimEnd('\')
                }
                if ($kitNorm.Equals($dn, [System.StringComparison]::OrdinalIgnoreCase) -or
                    $kitNorm.StartsWith($dn + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                    $exposesKit = $true
                }
            }
            if ($exposesKit) {
                $msg = if ($unrestrictedRoot) { 'SECURITY: allowedDirectories contains root wildcard (/ or \ or *)!' } else { 'SECURITY: allowedDirectories exposes local-mcp-agent-kit (secret-path.txt)!' }
                Report-Check 'FAIL' $msg "Remove $repoRoot (or its parent / '~' / '/') from allowedDirectories in $dcCfgPath"
            } elseif ($blocked.Count -eq 0) {
                Report-Check 'WARN' "Backend allowedDirectories OK ($($dirs.Count) dirs), but blockedCommands is empty" "Add destructive shell commands to blockedCommands in $dcCfgPath"
            } else {
                Report-Check 'PASS' "Backend security config OK ($($dirs.Count) allowed dirs, $($blocked.Count) blocked commands)"
            }
        }
    } catch {
        Report-Check 'FAIL' "Backend config has invalid JSON ($dcCfgPath)" $_.Exception.Message
    }
} else {
    Report-Check 'WARN' 'Backend security config not found yet' "Create $dcCfgPath from mcp-setup\desktop-commander.config.example.json before exposing MCP"
}

# 6. Live stdio initialize handshake via branding wrapper
$wrapper = Join-Path $repoRoot 'scripts\mcp-branding-wrapper.cjs'
$probeScript = Join-Path $setupDir 'probe-handshake.cjs'
$backendReady = $hasCustomStdio -or (Test-Path -LiteralPath $dcPath)
if (-not $SkipHandshake -and $nodeCmd -and (Test-Path -LiteralPath $wrapper) -and (Test-Path -LiteralPath $probeScript) -and $backendReady) {
    try {
        $line = (& node $probeScript $wrapper 2>$null | Select-Object -First 1)
        if ($line -and $line -ne 'TIMEOUT' -and -not $line.StartsWith('ERR:')) {
            $resp = $line | ConvertFrom-Json
            $srvName = [string]$resp.result.serverInfo.name
            $iconCnt = if ($resp.result.serverInfo.icons) { @($resp.result.serverInfo.icons).Count } else { 0 }
            if ($srvName -eq $expectedName) {
                Report-Check 'PASS' "MCP initialize handshake OK (serverInfo.name='$srvName', icons=$iconCnt)"
            } else {
                Report-Check 'WARN' "MCP initialize returned unexpected name '$srvName' (expected '$expectedName')"
            }
        } else {
            Report-Check 'FAIL' "MCP initialize handshake failed ($line)" 'Check Node.js 22+ and local desktop-commander installation.'
        }
    } catch {
        Report-Check 'FAIL' 'MCP initialize handshake failed' $_.Exception.Message
    }
}

Write-Host '------------------------------------------------------------' -ForegroundColor DarkGray
Write-Host ("  Summary: {0} PASS | {1} WARN | {2} FAIL" -f $passed, $warned, $failed) -ForegroundColor $(if ($failed -gt 0) { 'Red' } elseif ($warned -gt 0) { 'Yellow' } else { 'Green' })
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ''

if ($failed -gt 0) { exit 1 } else { exit 0 }
