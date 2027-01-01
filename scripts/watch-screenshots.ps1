param(
    [string]$TargetDir = '',
    [ValidateRange(1, 1000)]
    [int]$MaxArchive = 30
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
        if (-not $TargetDir -and $cfg.screenshotsDir) {
            $TargetDir = [Environment]::ExpandEnvironmentVariables(([string]$cfg.screenshotsDir).Trim().Trim('"'))
        }
        if (-not $PSBoundParameters.ContainsKey('MaxArchive') -and $cfg.maxScreenshotArchive -and [int]$cfg.maxScreenshotArchive -ge 1) {
            $MaxArchive = [int]$cfg.maxScreenshotArchive
        }
    } catch {}
}

if (-not $TargetDir) {
    Write-Host 'INFO: screenshotsDir is not set (pass -TargetDir or set screenshotsDir in config.json).'
    exit 0
}
if ($TargetDir.Length -gt 3) { $TargetDir = $TargetDir.TrimEnd('\', '/') }

$logDir = Join-Path $env:TEMP 'local-mcp-logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir 'screenshot-watcher.log'

function Write-WatchLog {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -Path $logFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
}

function Get-CandidateSourceDirs {
    $cands = @()
    $myPics = [Environment]::GetFolderPath('MyPictures')
    if ($myPics) { $cands += (Join-Path $myPics 'Screenshots') }
    foreach ($odVar in @($env:OneDrive, $env:OneDriveConsumer, $env:OneDriveCommercial, (Join-Path $env:USERPROFILE 'OneDrive'))) {
        if ($odVar) { $cands += (Join-Path $odVar 'Pictures\Screenshots') }
    }
    return @($cands | Select-Object -Unique)
}

function Ensure-TargetDir {
    if (-not (Test-Path -LiteralPath $TargetDir)) {
        try { New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null } catch {}
    }
    return (Test-Path -LiteralPath $TargetDir)
}

[void](Ensure-TargetDir)

$candidateDirs = Get-CandidateSourceDirs
$sourceDirs = @($candidateDirs | Where-Object { Test-Path -LiteralPath $_ })
if ($sourceDirs.Count -eq 0 -and $candidateDirs.Count -gt 0) {
    try {
        New-Item -ItemType Directory -Path $candidateDirs[0] -Force | Out-Null
        $sourceDirs = @($candidateDirs[0])
    } catch {}
}

$seen = @{}
foreach ($dir in $sourceDirs) {
    Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue | ForEach-Object {
        $seen[$_.FullName] = $_.LastWriteTimeUtc
    }
}

Write-WatchLog ("START: watching [{0}] -> {1} (archive limit: {2})" -f ($sourceDirs -join '; '), $TargetDir, $MaxArchive)

function Wait-FileReady {
    param([string]$Path, [int]$TimeoutMs = 4000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
        try {
            if (Test-Path -LiteralPath $Path) {
                $info = Get-Item -LiteralPath $Path -ErrorAction Stop
                if ($info.Length -gt 0) {
                    $fs = [System.IO.File]::Open($Path, 'Open', 'Read', 'Read')
                    $fs.Close()
                    return $true
                }
            }
        } catch {}
        Start-Sleep -Milliseconds 150
    }
    return $false
}

function Copy-WithRetry {
    param([string]$Source, [string]$Dest)
    for ($i = 0; $i -lt 5; $i++) {
        try {
            Copy-Item -LiteralPath $Source -Destination $Dest -Force -ErrorAction Stop
            return $true
        } catch {
            Start-Sleep -Milliseconds 250
        }
    }
    return $false
}

function Trim-Archive {
    param([string]$Dir, [int]$Keep)
    $files = @(Get-ChildItem -LiteralPath $Dir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'latest_screenshot.png' -and $_.Extension -match '^\.(png|jpg|jpeg|webp)$' } |
        Sort-Object LastWriteTimeUtc -Descending)
    if ($files.Count -gt $Keep) {
        $files | Select-Object -Skip $Keep | ForEach-Object {
            Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
        }
    }
}

# Reliable 1-second polling loop (avoids FileSystemWatcher buffer drops and Snipping Tool rename races)
while ($true) {
    $activeDirs = @($candidateDirs | Where-Object { Test-Path -LiteralPath $_ })
    foreach ($dir in $activeDirs) {
        $items = @(Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -match '^\.(png|jpg|jpeg|webp)$' })
        foreach ($item in $items) {
            $full = $item.FullName
            $mtime = $item.LastWriteTimeUtc
            if (-not $seen.ContainsKey($full) -or $seen[$full] -lt $mtime) {
                if (Wait-FileReady -Path $full) {
                    $freshInfo = Get-Item -LiteralPath $full -ErrorAction SilentlyContinue
                    if (-not $freshInfo) { continue }
                    $seen[$full] = $freshInfo.LastWriteTimeUtc
                    if (-not (Ensure-TargetDir)) { continue }

                    $ext = $freshInfo.Extension.ToLowerInvariant()
                    $latestPath = Join-Path $TargetDir 'latest_screenshot.png'
                    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
                    $archivePath = Join-Path $TargetDir ("shot_{0}{1}" -f $stamp, $ext)

                    $ok1 = Copy-WithRetry -Source $full -Dest $latestPath
                    $ok2 = Copy-WithRetry -Source $full -Dest $archivePath
                    if ($ok1 -and $ok2) {
                        Trim-Archive -Dir $TargetDir -Keep $MaxArchive
                        $kb = [Math]::Round($freshInfo.Length / 1KB, 1)
                        Write-WatchLog ("SYNC: {0} ({1} KB) -> latest_screenshot.png + {2}" -f $freshInfo.Name, $kb, (Split-Path $archivePath -Leaf))
                    } else {
                        Write-WatchLog ("ERR: failed to copy {0}" -f $full)
                    }
                }
            }
        }
    }
    Start-Sleep -Milliseconds 1000
}
