param(
    [string]$ProcessName = '',
    [string]$WindowTitle = '',
    [string]$Name = 'window',
    [string]$OutputDir = '',
    [int]$MaxArchive = 30,
    [switch]$RestoreMinimized,
    [switch]$List
)

# Captures ONLY the specified window (Win32 PrintWindow + PW_RENDERFULLCONTENT).
# Works even when other apps overlap the target window. NEVER captures the full screen.

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptDir
$cfgPath = Join-Path $repoRoot 'config.json'

if (-not $OutputDir -and (Test-Path -LiteralPath $cfgPath)) {
    try {
        $cfg = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.screenshotsDir) { $OutputDir = [Environment]::ExpandEnvironmentVariables([string]$cfg.screenshotsDir) }
        if ($cfg.maxScreenshotArchive) { $MaxArchive = [int]$cfg.maxScreenshotArchive }
    } catch {}
}
if (-not $OutputDir) {
    $OutputDir = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'LocalMCP_Screenshots'
}

Add-Type -AssemblyName System.Drawing

Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class WinCap {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int cmd);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdc, uint flags);
    [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr hWnd, int attr, out RECT rect, int size);
}
"@

[WinCap]::SetProcessDPIAware() | Out-Null

$windows = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle })

if ($List) {
    $windows | Select-Object ProcessName, MainWindowTitle | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
    exit 0
}

if (-not $ProcessName -and -not $WindowTitle) {
    Write-Host 'ERR: specify -ProcessName <partial process name> and/or -WindowTitle <partial title>. Use -List to inspect open windows.'
    exit 2
}

$matches = @($windows | Where-Object {
    (-not $ProcessName -or $_.ProcessName -like "*$ProcessName*") -and
    (-not $WindowTitle -or $_.MainWindowTitle -like "*$WindowTitle*")
})

if ($matches.Count -eq 0) {
    Write-Host "ERR: target window not found (ProcessName='*$ProcessName*', WindowTitle='*$WindowTitle*'). Fullscreen capture is disabled."
    Write-Host 'Available windows:'
    $windows | Select-Object ProcessName, MainWindowTitle | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
    exit 1
}

$target = $matches | Select-Object -First 1
$hwnd = $target.MainWindowHandle
if ($matches.Count -gt 1) {
    Write-Host ("INFO: matched {0} windows, using first: [{1}] {2}" -f $matches.Count, $target.ProcessName, $target.MainWindowTitle)
}

$reMinimize = $false
if ([WinCap]::IsIconic($hwnd)) {
    if ($RestoreMinimized) {
        [WinCap]::ShowWindow($hwnd, 4) | Out-Null   # SW_SHOWNOACTIVATE
        Start-Sleep -Milliseconds 600
        $reMinimize = $true
    } else {
        Write-Host "ERR: window [$($target.ProcessName)] is minimized. Unminimize it (it may stay behind other windows) or pass -RestoreMinimized."
        exit 1
    }
}

$rect = New-Object WinCap+RECT
[WinCap]::GetWindowRect($hwnd, [ref]$rect) | Out-Null
$w = $rect.Right - $rect.Left
$h = $rect.Bottom - $rect.Top
if ($w -lt 50 -or $h -lt 50) {
    Write-Host "ERR: invalid window bounds ($w x $h)."
    exit 1
}

$bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $gfx.GetHdc()
$ok = [WinCap]::PrintWindow($hwnd, $hdc, 2)   # PW_RENDERFULLCONTENT
$gfx.ReleaseHdc($hdc)
$gfx.Dispose()

if ($reMinimize) { [WinCap]::ShowWindow($hwnd, 6) | Out-Null }   # SW_MINIMIZE

if (-not $ok) {
    $bmp.Dispose()
    Write-Host 'ERR: PrintWindow failed to render the target window.'
    exit 1
}

# Trim invisible Windows 10/11 DWM drop-shadow borders
$frame = New-Object WinCap+RECT
$hr = [WinCap]::DwmGetWindowAttribute($hwnd, 9, [ref]$frame, [System.Runtime.InteropServices.Marshal]::SizeOf($frame))
$final = $bmp
if ($hr -eq 0) {
    $cx = [Math]::Max(0, $frame.Left - $rect.Left)
    $cy = [Math]::Max(0, $frame.Top - $rect.Top)
    $cw = [Math]::Min($w - $cx, $frame.Right - $frame.Left)
    $ch = [Math]::Min($h - $cy, $frame.Bottom - $frame.Top)
    if ($cw -gt 50 -and $ch -gt 50) {
        $final = $bmp.Clone((New-Object System.Drawing.Rectangle($cx, $cy, $cw, $ch)), $bmp.PixelFormat)
    }
}

# Detect near-black frames (common with exclusive GPU/Vulkan windows)
$dark = 0; $total = 0
$stepX = [Math]::Max(1, [int]($final.Width / 40))
$stepY = [Math]::Max(1, [int]($final.Height / 40))
for ($y = 0; $y -lt $final.Height; $y += $stepY) {
    for ($x = 0; $x -lt $final.Width; $x += $stepX) {
        $p = $final.GetPixel($x, $y)
        $total++
        if (($p.R + $p.G + $p.B) -lt 12) { $dark++ }
    }
}
$darkRatio = if ($total -gt 0) { $dark / $total } else { 1 }

if (-not (Test-Path $OutputDir)) { New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null }
$safeName = ($Name -replace '[^a-zA-Z0-9_\-]', '_'); if (-not $safeName) { $safeName = 'window' }
$stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
$latestPath = Join-Path $OutputDir 'latest_screenshot.png'
$archivePath = Join-Path $OutputDir ("{0}_{1}.png" -f $safeName, $stamp)

$final.Save($latestPath, [System.Drawing.Imaging.ImageFormat]::Png)
Copy-Item -LiteralPath $latestPath -Destination $archivePath -Force
$fw = $final.Width; $fh = $final.Height
if ($final -ne $bmp) { $final.Dispose() }
$bmp.Dispose()

$archiveFiles = Get-ChildItem -Path $OutputDir -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -ne 'latest_screenshot.png' -and $_.Extension -match '^\.(png|jpg|jpeg|webp)$' } |
    Sort-Object LastWriteTimeUtc -Descending
if ($archiveFiles.Count -gt $MaxArchive) {
    $archiveFiles | Select-Object -Skip $MaxArchive | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
}

$kb = [Math]::Round((Get-Item -LiteralPath $latestPath).Length / 1KB, 1)
Write-Host ("OK: [{0}] '{1}' ({2}x{3}, {4} KB)" -f $target.ProcessName, $target.MainWindowTitle, $fw, $fh, $kb)
Write-Host ("LATEST: {0}" -f $latestPath)
Write-Host ("ARCHIVE: {0}" -f $archivePath)
if ($darkRatio -gt 0.97) {
    Write-Host 'WARN: captured frame is nearly all-black (GPU surface blocked PrintWindow). Prefer in-app viewport capture.'
    exit 3
}
