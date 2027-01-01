param(
    [int]$IdleMinutes = 0,
    [ValidateSet('', 'Tunnel', 'ShutdownPC', 'SleepPC')]
    [string]$Action = '',
    [ValidateRange(1, 3600)]
    [int]$PollSeconds = 10,
    [int]$BridgePid = 0,
    [int]$GatewayPid = 0,
    [switch]$Quiet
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
        if ($IdleMinutes -le 0 -and $null -ne $cfg.PSObject.Properties['idleMinutes'] -and $null -ne $cfg.idleMinutes -and [int]$cfg.idleMinutes -gt 0) {
            $IdleMinutes = [int]$cfg.idleMinutes
        }
        if (-not $Action -and $null -ne $cfg.PSObject.Properties['idleAction'] -and $cfg.idleAction) {
            $actVal = ([string]$cfg.idleAction).Trim()
            if ($actVal -in @('Tunnel', 'ShutdownPC', 'SleepPC')) { $Action = $actVal }
        }
    } catch {}
}
if ($IdleMinutes -le 0) { $IdleMinutes = 8 }
if (-not $Action) { $Action = 'Tunnel' }

$logDir = Join-Path $env:TEMP 'local-mcp-logs'
$outLog = Join-Path $logDir 'supergateway.out.log'
$errLog = Join-Path $logDir 'supergateway.err.log'
$watchLog = Join-Path $logDir 'idle-watchdog.log'
$sentinelFile = Join-Path $logDir 'watchdog-stopping.flag'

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
        if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
        Add-Content -Path $watchLog -Value $line -Encoding UTF8
    } catch {}
}

function Get-LogSignature {
    $sig = @()
    foreach ($p in @($outLog, $errLog)) {
        if (Test-Path -LiteralPath $p) {
            $fi = Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
            if ($fi) { $sig += "$($fi.Length):$($fi.LastWriteTimeUtc.Ticks)" }
        } else {
            $sig += 'missing'
        }
    }
    return ($sig -join '|')
}

function Get-DescendantPids {
    param([int[]]$RootPids, $AllProcs)
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    $queue = New-Object 'System.Collections.Generic.Queue[int]'
    foreach ($r in $RootPids) {
        if ($r -gt 0 -and $set.Add($r)) { $queue.Enqueue($r) }
    }
    while ($queue.Count -gt 0) {
        $curr = $queue.Dequeue()
        foreach ($p in $AllProcs) {
            if ([int]$p.ParentProcessId -eq $curr) {
                $cid = [int]$p.ProcessId
                if ($cid -ne $PID -and $set.Add($cid)) { $queue.Enqueue($cid) }
            }
        }
    }
    return ,$set
}

function Test-LocalMcpBusy {
    try {
        $allProcs = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
        $rootNorm = $repoRoot.TrimEnd('\')
        $gwPids = @()
        if ($GatewayPid -gt 0) {
            $gwPids += $GatewayPid
        } else {
            foreach ($p in $allProcs) {
                $cmd = [string]$p.CommandLine
                if ($cmd -match 'supergateway' -and ($cmd.IndexOf($rootNorm, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or $cmd -match 'mcp-branding-wrapper\.cjs')) {
                    $gwPids += [int]$p.ProcessId
                }
            }
        }

        if ($gwPids.Count -gt 0) {
            $desc = Get-DescendantPids -RootPids $gwPids -AllProcs $allProcs
            foreach ($p in $allProcs) {
                $id = [int]$p.ProcessId
                if ($id -ne $PID -and ($gwPids -notcontains $id) -and $desc.Contains($id)) {
                    return $true
                }
            }
            return $false
        }

        foreach ($p in $allProcs) {
            $cmd = [string]$p.CommandLine
            if ($p.ProcessId -ne $PID -and $cmd.IndexOf($rootNorm, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -and
                $cmd -match 'mcp-branding-wrapper\.cjs|desktop-commander' -and $cmd -notmatch 'supergateway') {
                return $true
            }
        }
    } catch {}
    return $false
}

function Stop-LocalMcpCleanly {
    if (-not $Quiet) {
        Write-Host ''
        Write-Host 'Stopping Tailscale Funnel and Local MCP bridge...' -ForegroundColor Yellow
    }
    Write-WatchLog 'Stopping Tailscale Funnel and Local MCP processes.'

    try {
        if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
        [System.IO.File]::WriteAllText($sentinelFile, "$PID", [System.Text.UTF8Encoding]::new($false))
    } catch {}

    $tsExe = (Get-Command tailscale -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1)
    if (-not $tsExe) {
        foreach ($candidate in @('C:\Program Files\Tailscale\tailscale.exe', 'C:\Program Files (x86)\Tailscale\tailscale.exe')) {
            if (Test-Path -LiteralPath $candidate) { $tsExe = $candidate; break }
        }
    }
    if ($tsExe) {
        try { & $tsExe funnel --https=443 off 2>$null | Out-Null } catch {}
    }

    try {
        $allProcs = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
        $rootNorm = $repoRoot.TrimEnd('\')
        $leafTargets = New-Object 'System.Collections.Generic.HashSet[int]'

        if ($GatewayPid -gt 0 -and $GatewayPid -ne $PID) { [void]$leafTargets.Add($GatewayPid) }

        foreach ($p in $allProcs) {
            $id = [int]$p.ProcessId
            if ($id -eq $PID -or $id -eq $BridgePid) { continue }
            $cmd = [string]$p.CommandLine
            $isBridgeSubproc = ($cmd -match 'watch-screenshots\.ps1') -or
                               ($cmd -match 'mcp-branding-wrapper\.cjs') -or
                               ($cmd -match 'supergateway' -and ($cmd.IndexOf($rootNorm, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -or $cmd -match 'mcp-branding-wrapper\.cjs'))
            if ($isBridgeSubproc) { [void]$leafTargets.Add($id) }
        }

        # Stop gateway and screenshot watcher trees first (never /T on BridgePid, which is our own parent!)
        foreach ($id in $leafTargets) {
            try { & taskkill.exe /PID $id /T /F 2>$null | Out-Null } catch {}
        }

        # Give start-local-mcp.ps1 up to 5s to finish its finally block cleanly (sentinel prevents it killing us)
        if ($BridgePid -gt 0 -and $BridgePid -ne $PID) {
            for ($w = 0; $w -lt 10; $w++) {
                if (-not (Get-Process -Id $BridgePid -ErrorAction SilentlyContinue)) { break }
                Start-Sleep -Milliseconds 500
            }
            if (Get-Process -Id $BridgePid -ErrorAction SilentlyContinue) {
                # Single-process stop WITHOUT /T so this watchdog survives to execute ShutdownPC / SleepPC
                try { Stop-Process -Id $BridgePid -Force -ErrorAction SilentlyContinue } catch {}
            }
        }
    } catch {}

    if (-not $Quiet) { Write-Host 'Local MCP bridge stopped.' -ForegroundColor Green }
    Write-WatchLog 'Local MCP bridge stopped.'
}

$idleLimit = [TimeSpan]::FromMinutes($IdleMinutes)
$lastActivity = Get-Date
$lastSig = Get-LogSignature

if (-not $Quiet) {
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  Local MCP Idle Watchdog' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host "  Idle timeout : $IdleMinutes min"
    Write-Host "  Action       : $Action"
    Write-Host '  Keep-awake   : ENABLED (PC will not sleep while watching)' -ForegroundColor Green
    Write-Host "  MCP log      : $outLog"
    Write-Host '  Stop watching: Ctrl+C'
    Write-Host '============================================================' -ForegroundColor Cyan
}
Write-WatchLog "Started watchdog: IdleMinutes=$IdleMinutes, Action=$Action, KeepAwake=True, Quiet=$Quiet, BridgePid=$BridgePid, GatewayPid=$GatewayPid"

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

        if (-not $Quiet) {
            $idleStr = "{0:00}:{1:00}" -f [int][Math]::Floor($idle.TotalMinutes), $idle.Seconds
            $remStr  = "{0:00}:{1:00}" -f [int][Math]::Floor($remaining.TotalMinutes), $remaining.Seconds
            $tsNow   = $now.ToString('HH:mm:ss')

            try {
                $Host.UI.RawUI.WindowTitle = "Local MCP Watchdog [$Action] | Idle $idleStr / $($IdleMinutes):00 | $statusText"
            } catch {}

            $line = "`r[$tsNow] $statusText | Idle: $idleStr / $($IdleMinutes):00 | Remaining: $remStr   "
            Write-Host -NoNewline $line -ForegroundColor $(if ($busy) { 'Green' } elseif ($remaining.TotalMinutes -lt 1) { 'Yellow' } else { 'Gray' })
        }

        if ($idle -ge $idleLimit) {
            $tsNow = $now.ToString('HH:mm:ss')
            if (-not $Quiet) {
                Write-Host ''
                Write-Host "[$tsNow] No @Local MCP activity for $IdleMinutes min. Executing action: $Action" -ForegroundColor Yellow
            }
            Write-WatchLog "Idle threshold reached ($IdleMinutes min). Executing action: $Action"

            Stop-LocalMcpCleanly
            Set-KeepAwake $false

            if ($Action -eq 'ShutdownPC') {
                if (-not $Quiet) { Write-Host 'Shutting down PC in 30 seconds (cancel with: shutdown /a)...' -ForegroundColor Red }
                Write-WatchLog 'Issuing shutdown /s /t 30'
                & shutdown.exe /s /t 30 /c "Local MCP idle for $IdleMinutes min. Shutting down PC in 30s."
            } elseif ($Action -eq 'SleepPC') {
                if (-not $Quiet) { Write-Host 'Putting PC to sleep...' -ForegroundColor Yellow }
                Write-WatchLog 'Suspending PC (Application.SetSuspendState Suspend)'
                Add-Type -AssemblyName System.Windows.Forms
                $ok = [System.Windows.Forms.Application]::SetSuspendState([System.Windows.Forms.PowerState]::Suspend, $false, $false)
                if (-not $ok) {
                    Write-WatchLog 'WARN: SetSuspendState returned False (system may have blocked sleep).'
                }
            }
            break
        }

        Start-Sleep -Seconds $PollSeconds
    }
} finally {
    Set-KeepAwake $false
    Remove-Item -LiteralPath $sentinelFile -Force -ErrorAction SilentlyContinue
}
