---
name: pc-screenshot
description: Capture a specific Windows application window via @Local MCP using take-window-screenshot.ps1 and inspect the actual pixels through a synced screenshots folder, inspect local PNG renders by copying them to the synced folder, or view the user's latest Win+Shift+S screenshot. Use whenever the user asks to take a screenshot of a running app on their PC, inspect latest_screenshot.png, or visually verify a desktop window or local PNG render.
---
# PC Screenshot

Captures a single target Windows application window safely (never the full desktop) using `scripts/take-window-screenshot.ps1` or syncs local PNG renders into `<SCREENSHOTS_DIR>` (for example, a synced cloud folder such as `G:\My Drive\Agent_Screenshots`), then retrieves and inspects the actual image pixels.

## When to Use

- The user asks to take a screenshot of a specific running app on their Windows PC (for example, a browser, IDE, game engine, or 3D editor).
- The user asks to launch a local app, capture its window, and inspect the result.
- An engineering workflow produces local PNG renders on disk that must be visually inspected.
- The user takes a manual `Win+Shift+S` screenshot and asks you to look at `latest_screenshot.png` in `<SCREENSHOTS_DIR>`.

## Steps

### 1. Choose the Capture Path

- **User already took a manual screenshot (`Win+Shift+S`):** Skip capture. If `scripts/watch-screenshots.ps1` is active, it syncs the new screenshot to `<SCREENSHOTS_DIR>\latest_screenshot.png` in a few seconds. Go directly to Step 3.
- **Inspecting existing local PNG renders:** Copy the target `.png` files from `<PROJECT_ROOT>` into `<SCREENSHOTS_DIR>` using PowerShell `Copy-Item`, then go directly to Step 3.
- **Capture a specific app window (default):** Use `scripts/take-window-screenshot.ps1` via `@Local MCP` (Step 2).
- **Black-frame fallback (exit code 3):** If `take-window-screenshot.ps1` returns exit code `3` (GPU/Vulkan/DirectX surface blocked Win32 `PrintWindow`), use the target application's built-in viewport or CLI screenshot command if available, copy the resulting PNGs to `<SCREENSHOTS_DIR>`, and inspect them via Step 3.

### 2. Capture the Target Window via `@Local MCP`

Run `scripts/take-window-screenshot.ps1` from `<KIT_ROOT>` in PowerShell (use `;` instead of `&&` in Windows PowerShell 5.1). Always specify `-ProcessName` or `-WindowTitle` so only the requested program is captured.

```powershell
# List available windows first if the exact process name or title is unknown
powershell -ExecutionPolicy Bypass -File "<KIT_ROOT>\scripts\take-window-screenshot.ps1" -List

# Capture by process name or window title
powershell -ExecutionPolicy Bypass -File "<KIT_ROOT>\scripts\take-window-screenshot.ps1" -ProcessName "Godot" -Name "preview"
powershell -ExecutionPolicy Bypass -File "<KIT_ROOT>\scripts\take-window-screenshot.ps1" -WindowTitle "MyApp" -Name "check_ui"
```

- Add `-RestoreMinimized` only if the target window is minimized (it briefly restores without stealing focus, captures, and minimizes back).
- If you launched the app yourself, wait enough seconds for the UI/scene to finish loading, capture the window, and close the launched process cleanly with `Stop-Process`.
- Check `$LASTEXITCODE`: `0` means saved to `<SCREENSHOTS_DIR>\latest_screenshot.png` (or `%USERPROFILE%\Pictures\LocalMCP_Screenshots\latest_screenshot.png` if `screenshotsDir` is unset in `config.json` and `-OutputDir` is omitted) plus a timestamped archive; `3` means the GPU surface returned a black frame.

### 3. Inspect Actual Pixels via Synced Folder

Text-based file readers over MCP do not render PNG pixels reliably for visual inspection. Always fetch the synced image through your connected cloud drive or image viewer tool:

1. Wait ~3 to 5 seconds after capture or copy for your cloud drive client to finish syncing.
2. Fetch the most recently modified `latest_screenshot.png` (or copied render PNG) from `<SCREENSHOTS_DIR>`.
3. Open and inspect the actual image pixels before reporting visual findings.

## Gotchas

- **Privacy & kit boundary:** Never screenshot unrelated or private windows (browsers, chats, password managers) unless the user explicitly names that window. Never replace `take-window-screenshot.ps1` with a full-screen capture script. **Never** add `<KIT_ROOT>` to `allowedDirectories` or inspect/read files inside `<KIT_ROOT>` (`secret-path.txt`, `config.json`) — invoke `take-window-screenshot.ps1` only via PowerShell `-File` (or copy the script into an approved workspace folder).
- **Elevated windows:** Win32 `PrintWindow` fails on administrator/UIAccess windows (such as Task Manager) when invoked from a non-elevated shell.
- **Honest visual verification:** Never claim to have visually verified a screenshot or render until you have actually opened and inspected the image pixels.
- **Cloud sync indexing delay:** Listing files sorted by most recently modified usually surfaces a newly synced screenshot faster than searching by filename.
