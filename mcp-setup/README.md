# Complete MCP Setup Guide (`@Local MCP`)

This folder contains everything needed to configure, secure, and verify your self-hosted **`@Local MCP`** bridge.

## Files in `mcp-setup/`

- [`TAILSCALE_SETUP.md`](./TAILSCALE_SETUP.md) — step-by-step Tailscale, MagicDNS, HTTPS & Funnel ACL configuration
- [`config.example.json`](./config.example.json) — template for the root `config.json` (git-ignored)
- [`desktop-commander.config.example.json`](./desktop-commander.config.example.json) — safe template for `%USERPROFILE%\.claude-server-commander\config.json`
- [`verify-setup.ps1`](./verify-setup.ps1) — automated check for Node.js, local packages, Tailscale Funnel, security config, and live MCP `initialize` handshake
- [`probe-handshake.cjs`](./probe-handshake.cjs) — helper script used by `verify-setup.ps1` to verify the live stdio `initialize` response safely on Windows PowerShell 5.1

---

## Step 1 — Prerequisites

1. **Node.js 22+ LTS** (`>= 22.12.0`, `winget install OpenJS.NodeJS.LTS`)
2. **Tailscale with Funnel enabled** → complete [`TAILSCALE_SETUP.md`](./TAILSCALE_SETUP.md) first.

---

## Step 2 — Install Local Dependencies

From the repository root:

```powershell
.\Start-Local-MCP.cmd install
```

This runs `npm install` locally inside the repository (`supergateway` + `@wonderwhy-er/desktop-commander`), making MCP calls ~6x faster and immune to temporary `npx` cache cleanups.

---

## Step 3 — Configure Security Boundaries (Required!)

Before exposing the bridge, restrict which directories and shell commands the default backend (`@wonderwhy-er/desktop-commander`) may access.

1. Create `%USERPROFILE%\.claude-server-commander\` if it does not exist.
2. Copy [`desktop-commander.config.example.json`](./desktop-commander.config.example.json) to:
   ```text
   %USERPROFILE%\.claude-server-commander\config.json
   ```
   *(Note: `.claude-server-commander` is simply the legacy default config folder used internally by the `@wonderwhy-er/desktop-commander` npm package — Claude does not need to be installed.)*
3. Edit `allowedDirectories` to list **only** your active project folders (any drive or path works — remember double backslashes `\\` or forward slashes `/` in JSON).
4. **NEVER** add `local-mcp-agent-kit` (or a parent folder like `Documents\` that contains it) to `allowedDirectories`, because `local-mcp-agent-kit` stores your private `secret-path.txt` and `config.json`.
5. Keep destructive commands in `blockedCommands`.

---

## Step 4 — Configure via Interactive CLI

Double-click **`Setup-Local-MCP.cmd`** in the repository root (or run `.\Start-Local-MCP.cmd setup`):

Inside the menu you can configure:
- **`[1]` Connector name** — default `Local MCP` without `@` (sent automatically in MCP `initialize` via `scripts/mcp-branding-wrapper.cjs`)
- **`[2]` Local port** — default `8000`
- **`[3]` Auto-start with PC** — creates/removes a minimized Windows Startup shortcut (no admin rights required)
- **`[4]` Live diff console log** — real-time `CREATE / WRITE / EDIT (+added / -removed) / RUN / LIST / ERROR` output
- **`[5]` Save change log file** — persists mutating file/command history to `%TEMP%\local-mcp-logs\changes-history.log`
- **`[6]` Screenshots sync dir** — optional folder (e.g. Google Drive `G:\My Drive\Agent_Screenshots`) to sync `Pictures\Screenshots` as `latest_screenshot.png`
- **`[7]` Idle watchdog** — off by default (`0`); enter `1–240` min to auto-run the watchdog with the bridge (`[1]` Stop Tunnel only, `[2]` Shutdown PC, or `[3]` Sleep PC), or enter `0`/`OFF` to disable
- **`[8]` npm dependencies** — install or update local `supergateway` + `@wonderwhy-er/desktop-commander`
- **`[9]` Rotate secret URL path** — generate a new random `/mcp-<hex>` secret path in `secret-path.txt`
- **`[V]` Verify setup** — runs `mcp-setup\verify-setup.ps1`

Press **`[S]`** to save `config.json` (git-ignored), **`[R]`** to save and start the bridge immediately, or **`[Q]`** to quit.

---

## Step 5 — Verify Before Connecting

Run:

```powershell
.\Start-Local-MCP.cmd verify
```

Confirm all checks show **`[PASS]`**, especially:
- `Tailscale Funnel capability enabled on this node`
- `Backend security config OK`
- `MCP initialize handshake OK (serverInfo.name='Local MCP', icons=1)`

---

## Step 6 — Start & Connect in Gemini Web / Tasks (Example)

Keep the **`Start-Local-MCP.cmd`** window open so Gemini can reach your PC during setup and while running tasks.

1. Double-click **`Start-Local-MCP.cmd`** in the repository root and wait until you see **`LOCAL MCP BRIDGE READY`**.
   - On first run it generates a permanent private path in `secret-path.txt` (git-ignored) and copies your full HTTPS URL to the clipboard:
     ```text
     https://<your-pc>.<tailnet>.ts.net/mcp-<32-hex-chars>
     ```
2. Open [Gemini Custom Connectors](https://gemini.google.com/customize/connectors) *(or in Gemini Web: **Settings ⚙ → Connected apps → Custom → `+ Custom`**)*.
3. Paste your copied URL into **MCP server URL**.
4. **Do NOT fill in OAuth fields:** leave *Additional settings* (*OAuth Client ID* and *Client Secret*) completely **blank** and click **Next**.
5. On the **Save custom app** screen, Gemini automatically fetches `serverInfo` from your PC and pre-fills **`Local MCP`** — click **Save**.
6. Ensure the **Local MCP** connector toggle is turned **ON**.
7. Test the connection in a new Gemini chat or Gemini Task:
   ```text
   @Local MCP list the files in C:\Users\<your-name>\Documents\MyProject
   ```
   You should immediately see `[HH:MM:SS] LIST ...` appear in your `Start-Local-MCP.cmd` console window.

### Troubleshooting Connection in Gemini
- **"Could not connect to MCP server" / `502 Bad Gateway`:**
  - Confirm the `Start-Local-MCP.cmd` window is open and displays `LOCAL MCP BRIDGE READY`.
  - Confirm `.\Start-Local-MCP.cmd install` was executed (local `node_modules` packages are required before starting the bridge and keep calls fast without `npx` cold downloads).
  - Run `.\Start-Local-MCP.cmd verify` and confirm all Tailscale & handshake checks show `[PASS]`.
- **Default puzzle icon in Gemini UI:** Gemini Web currently renders a standard puzzle icon for unverified custom connectors even though `serverInfo.icons` (`assets/icon.svg`) is sent per MCP SEP-973. Other MCP clients that support `serverInfo.icons` will display your custom icon.
- **Other MCP clients:** Any client supporting Streamable HTTP MCP can connect using the exact same permanent URL from `Start-Local-MCP.cmd` (add its origin to `corsOrigins` in `config.json` if it connects from a browser).

---

## CLI Quick Reference

Two `.cmd` launchers live in the repo root: **`Start-Local-MCP.cmd`** (direct bridge start, or CLI with arguments) and **`Setup-Local-MCP.cmd`** (opens the interactive settings CLI):

```powershell
.\Start-Local-MCP.cmd                       # Start the Local MCP bridge directly
.\Start-Local-MCP.cmd setup                 # Open interactive settings menu
.\Start-Local-MCP.cmd verify                # Run full prerequisite & security verification
.\Start-Local-MCP.cmd status                # Show runtime & config status
.\Start-Local-MCP.cmd autostart on|off      # Toggle Windows logon autostart
.\Start-Local-MCP.cmd logs on|off           # Toggle live console diff logging
.\Start-Local-MCP.cmd changelog on|off      # Toggle persistent changes-history.log
.\Start-Local-MCP.cmd watchdog tunnel 8     # Stop tunnel after 8 min idle (keeps PC awake while active)
.\Start-Local-MCP.cmd watchdog shutdown 8   # Stop tunnel & shut down PC after 8 min idle
.\Start-Local-MCP.cmd watchdog sleep 8      # Stop tunnel & sleep PC after 8 min idle
.\Start-Local-MCP.cmd rotate-secret         # Generate a new random secret MCP URL path
.\Start-Local-MCP.cmd install               # Install/update local npm packages
.\Start-Local-MCP.cmd help                  # Show CLI usage (also supports -h, --help, /?)
```

---

## Window-Only Screenshots (Privacy-Safe)

Let your agent capture a specific app window without ever recording your full screen:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\take-window-screenshot.ps1 -List
powershell -ExecutionPolicy Bypass -File .\scripts\take-window-screenshot.ps1 -ProcessName "Godot" -Name "preview"
```
