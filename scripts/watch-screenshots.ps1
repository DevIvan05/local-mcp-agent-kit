param(
    [string]$TargetDir = '',
    [int]$MaxArchive = 30
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptDir
$cfgPath = Join-Path $repoRoot 'config.json'

if (-not $TargetDir -and (Test-Path -LiteralPath $cfgPath)) {
    try {
        $cfg = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.screenshotsDir) { $TargetDir = [Environment]::ExpandEnvironmentVariables([string]$cfg.screenshotsDir) }
        if ($cfg.maxScreenshotArchive) { $MaxArchive = [int]$cfg.maxScreenshotArchive }
    } catch {}
}

if (-not $TargetDir) {
    Write-Host 'INFO: screenshotsDir is not set (pass -TargetDir or set screenshotsDir in config.json).'
    exit 0
}

$logDir = Join-Path $env:TEMP 'local-mcp-logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir 'screenshot-watcher.log'

function Write-WatchLog {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -Path $logFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    Write-Host $line
}

if (-not (Test-Path $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}

$sourceDirs = @(
    (Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Screenshots'),
    (Join-Path $env:USERPROFILE 'OneDrive\Pictures\Screenshots')
) | Select-Object -Unique | Where-Object { Test-Path $_ }

if (-not $sourceDirs -or $sourceDirs.Count -eq 0) {
    Write-WatchLog 'WARN: No Pictures\Screenshots folder found.'
    exit 1
}

$seen = @{}
foreach ($dir in $sourceDirs) {
    Get-ChildItem -Path $dir -File -ErrorAction SilentlyContinue | ForEach-Object {
        $seen[$_.FullName] = $_.LastWriteTimeUtc
    }
}

Write-WatchLog ("START: watching [{0}] -> {1} (archive limit: {2})" -f ($sourceDirs -join '; '), $TargetDir, $MaxArchive)

function Wait-FileReady {
    param([string]$Path, [int]$TimeoutMs = 4000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
        try {
            if (Test-Path $Path) {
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
    $files = Get-ChildItem -Path $Dir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'latest_screenshot.png' -and $_.Extension -match '^\.(png|jpg|jpeg|webp)$' } |
        Sort-Object LastWriteTimeUtc -Descending
    if ($files.Count -gt $Keep) {
        $files | Select-Object -Skip $Keep | ForEach-Object {
            Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
        }
    }
}

# Reliable 1-second polling loop (avoids FileSystemWatcher buffer drops and Snipping Tool rename races)
while ($true) {
    foreach ($dir in $sourceDirs) {
        $items = Get-ChildItem -Path $dir -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Extension -match '^\.(png|jpg|jpeg|webp)$' }
        foreach ($item in $items) {
            $full = $item.FullName
            $mtime = $item.LastWriteTimeUtc
            if (-not $seen.ContainsKey($full) -or $seen[$full] -lt $mtime) {
                if (Wait-FileReady -Path $full) {
                    $seen[$full] = (Get-Item -LiteralPath $full -ErrorAction SilentlyContinue).LastWriteTimeUtc
                    $ext = $item.Extension.ToLowerInvariant()
                    $latestPath = Join-Path $TargetDir 'latest_screenshot.png'
                    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
                    $archivePath = Join-Path $TargetDir ("shot_{0}{1}" -f $stamp, $ext)

                    $ok1 = Copy-WithRetry -Source $full -Dest $latestPath
                    $ok2 = Copy-WithRetry -Source $full -Dest $archivePath
                    if ($ok1 -and $ok2) {
                        Trim-Archive -Dir $TargetDir -Keep $MaxArchive
                        $kb = [Math]::Round($item.Length / 1KB, 1)
                        Write-WatchLog ("SYNC: {0} ({1} KB) -> latest_screenshot.png + {2}" -f $item.Name, $kb, (Split-Path $archivePath -Leaf))
                    } else {
                        Write-WatchLog ("ERR: failed to copy {0}" -f $full)
                    }
                }
            }
        }
    }
    Start-Sleep -Milliseconds 1000
}
