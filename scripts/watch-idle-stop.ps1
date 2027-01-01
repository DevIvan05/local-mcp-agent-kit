param(
    [int]$IdleMinutes = 0,
    [ValidateSet('Tunnel', 'ShutdownPC', 'SleepPC')]
    [string]$Action = '',
    [int]$PollSeconds = 10
)

$ErrorActionPreference = 'Continue'
try {
    $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $OutputEncoding
} catch {}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptDir
$cfgPath = Join-Path $repoRoot 'config.json'

if (Test-Path -LiteralPath $cfgPath) {
    try {
        $cfg = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($IdleMinutes -le 0 -and $cfg.idleMinutes) { $IdleMinutes = [int]$cfg.idleMinutes }
        if (-not $Action -and $cfg.idleAction) { $Action = [string]$cfg.idleAction }
    } catch {}
}
if ($IdleMinutes -le 0) { $IdleMinutes = 8 }
if (-not $Action) { $Action = 'Tunnel' }

$logDir = Join-Path $env:TEMP 'local-mcp-logs'
$outLog = Join-Path $logDir 'supergateway.out.log'
$errLog = Join-Path $logDir 'supergateway.err.log'
$watchLog = Join-Path $logDir 'idle-watchdog.log'

# Prevent Windows from sleeping while the watchdog is active (monitor may still turn off)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class PowerKeepAwake {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern uint SetThreadExecutionState(uint esFlags);
    public const uint ES_CONTINUOUS = 0x80000000;
    public const uint ES_SYSTEM_REQUIRED = 0x00000001;
}
"@ -ErrorAction SilentlyContinue

function Set-KeepAwake([bool]$Enable) {
    try {
        if ($Enable) {
            [void][PowerKeepAwake]::SetThreadExecutionState([PowerKeepAwake]::ES_CONTINUOUS -bor [PowerKeepAwake]::ES_SYSTEM_REQUIRED)
        } else {
            [void][PowerKeepAwake]::SetThreadExecutionState([PowerKeepAwake]::ES_CONTINUOUS)
        }
    } catch {}
}

function Write-WatchLog([string]$Message) {
    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "[$ts] $Message"
    try {
        if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
        Add-Content -Path $watchLog -Value $line -Encoding UTF8
    } catch {}
}

function Get-LogSignature {
    $sig = @()
    foreach ($p in @($outLog, $errLog)) {
        if (Test-Path $p) {
            $fi = Get-Item $p -ErrorAction SilentlyContinue
            if ($fi) { $sig += "$($fi.Length):$($fi.LastWriteTimeUtc.Ticks)" }
        } else {
            $sig += 'missing'
        }
    }
    return ($sig -join '|')
}

function Test-LocalMcpBusy {
    try {
        $procs = Get-CimInstance Win32_Process -Filter "Name='node.exe'" -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            $cmd = [string]$p.CommandLine
            if (($cmd -match 'desktop-commander' -or $cmd -match 'mcp-branding-wrapper\.cjs') -and $cmd -notmatch 'supergateway') {
                return $true
            }
        }
    } catch {}
    return $false
}

function Stop-LocalMcpCleanly {
    Write-Host ''
    Write-Host 'Stopping Tailscale Funnel and Local MCP bridge...' -ForegroundColor Yellow
    Write-WatchLog 'Stopping Tailscale Funnel and Local MCP processes.'

    $tsExe = (Get-Command tailscale -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
    if (-not $tsExe) {
        $candidate = 'C:\Program Files\Tailscale\tailscale.exe'
        if (Test-Path $candidate) { $tsExe = $candidate }
    }
    if ($tsExe) {
        try { & $tsExe funnel --https=443 off 2>$null | Out-Null } catch {}
    }

    try {
        $targets = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
            $_.ProcessId -ne $PID -and (
                $_.CommandLine -match 'start-local-mcp\.ps1' -or
                $_.CommandLine -match 'watch-screenshots\.ps1' -or
                $_.CommandLine -match 'mcp-branding-wrapper\.cjs' -or
                $_.CommandLine -match 'supergateway' -or
                $_.CommandLine -match 'desktop-commander'
            )
        }
        foreach ($t in $targets) {
            try { Stop-Process -Id $t.ProcessId -Force -ErrorAction SilentlyContinue } catch {}
        }
    } catch {}

    Write-Host 'Local MCP bridge stopped.' -ForegroundColor Green
    Write-WatchLog 'Local MCP bridge stopped.'
}

$idleLimit = [TimeSpan]::FromMinutes($IdleMinutes)
$lastActivity = Get-Date
$lastSig = Get-LogSignature

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  Local MCP Idle Watchdog' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "  Idle timeout : $IdleMinutes min"
Write-Host "  Action       : $Action"
Write-Host '  Keep-awake   : ENABLED (PC will not sleep while watching)' -ForegroundColor Green
Write-Host "  MCP log      : $outLog"
Write-Host '  Stop watching: Ctrl+C'
Write-Host '============================================================' -ForegroundColor Cyan
Write-WatchLog "Started watchdog: IdleMinutes=$IdleMinutes, Action=$Action, KeepAwake=True"

Set-KeepAwake $true
try {
    while ($true) {
        Set-KeepAwake $true
        $now = Get-Date
        $sig = Get-LogSignature
        $busy = Test-LocalMcpBusy

        if ($sig -ne $lastSig -or $busy) {
            $lastSig = $sig
            $lastActivity = $now
            $statusText = if ($busy) { 'TOOL RUNNING' } else { 'NEW ACTIVITY' }
            $idle = [TimeSpan]::Zero
        } else {
            $idle = $now - $lastActivity
            $statusText = 'IDLE'
        }

        $remaining = $idleLimit - $idle
        if ($remaining -lt [TimeSpan]::Zero) { $remaining = [TimeSpan]::Zero }

        $idleStr = "{0:00}:{1:00}" -f [int][Math]::Floor($idle.TotalMinutes), $idle.Seconds
        $remStr  = "{0:00}:{1:00}" -f [int][Math]::Floor($remaining.TotalMinutes), $remaining.Seconds
        $tsNow   = $now.ToString('HH:mm:ss')

        try {
            $Host.UI.RawUI.WindowTitle = "Local MCP Watchdog [$Action] | Idle $idleStr / $($IdleMinutes):00 | $statusText"
        } catch {}

        $line = "`r[$tsNow] $statusText | Idle: $idleStr / $($IdleMinutes):00 | Remaining: $remStr   "
        Write-Host -NoNewline $line -ForegroundColor $(if ($busy) { 'Green' } elseif ($remaining.TotalMinutes -lt 1) { 'Yellow' } else { 'Gray' })

        if ($idle -ge $idleLimit) {
            Write-Host ''
            Write-Host "[$tsNow] No @Local MCP activity for $IdleMinutes min. Executing action: $Action" -ForegroundColor Yellow
            Write-WatchLog "Idle threshold reached ($IdleMinutes min). Executing action: $Action"

            Stop-LocalMcpCleanly

            if ($Action -eq 'ShutdownPC') {
                Write-Host 'Shutting down PC in 30 seconds (cancel with: shutdown /a)...' -ForegroundColor Red
                Write-WatchLog 'Issuing shutdown /s /t 30'
                & shutdown.exe /s /t 30 /c "Local MCP idle for $IdleMinutes min. Shutting down PC in 30s."
            } elseif ($Action -eq 'SleepPC') {
                Write-Host 'Putting PC to sleep...' -ForegroundColor Yellow
                Write-WatchLog 'Suspending PC (Application.SetSuspendState Suspend)'
                Add-Type -AssemblyName System.Windows.Forms
                [void][System.Windows.Forms.Application]::SetSuspendState([System.Windows.Forms.PowerState]::Suspend, $false, $false)
            }
            break
        }

        Start-Sleep -Seconds $PollSeconds
    }
} finally {
    Set-KeepAwake $false
}
