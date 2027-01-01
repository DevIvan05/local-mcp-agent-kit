# Complete MCP Setup Guide (`@Local MCP`)

This folder contains everything needed to configure, secure, and verify your self-hosted **`@Local MCP`** bridge.

## Files in `mcp-setup/`

- [`TAILSCALE_SETUP.md`](./TAILSCALE_SETUP.md) — step-by-step Tailscale, MagicDNS, HTTPS & Funnel ACL configuration
- [`config.example.json`](./config.example.json) — template for the root `config.json` (git-ignored)
- [`desktop-commander.config.example.json`](./desktop-commander.config.example.json) — safe template for `%USERPROFILE%\.claude-server-commander\config.json`
- [`verify-setup.ps1`](./verify-setup.ps1) — automated check for Node.js, local packages, Tailscale Funnel, security config, and live MCP `initialize` handshake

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
3. Edit `allowedDirectories` to list **only** your active project folders.
4. **NEVER** add `local-mcp-agent-kit` (or a parent folder like `Documents\` that contains it) to `allowedDirectories`, because `local-mcp-agent-kit` stores your private `secret-path.txt` and `config.json`.
5. Keep destructive commands in `blockedCommands`.

---

## Step 4 — Configure via Interactive CLI

Double-click **`Setup-Local-MCP.cmd`** in the repository root (or run `.\Start-Local-MCP.cmd setup`):

Inside the menu you can configure:
- **`[1]` Connector name** — default `@Local MCP` (sent automatically in MCP `initialize` via `scripts/mcp-branding-wrapper.cjs`)
- **`[2]` Local port** — default `8000`
- **`[3]` Auto-start with PC** — creates/removes a minimized Windows Startup shortcut (no admin rights required)
- **`[4]` Live diff console log** — real-time `CREATE / EDIT (+added / -removed) / RUN / ERROR` output
- **`[5]` Save change log file** — persists file-change history to `%TEMP%\local-mcp-logs\changes-history.log`
- **`[6]` Screenshots sync dir** — optional folder (e.g. Google Drive `G:\My Drive\Agent_Screenshots`) to sync `Pictures\Screenshots` as `latest_screenshot.png`
- **`[7]` Idle watchdog** — default timeout and action (`Stop Tunnel only`, `Shutdown PC`, or `Sleep PC`)
- **`[V]` Verify setup** — runs `mcp-setup\verify-setup.ps1`

Press **`[S]`** to save `config.json` (git-ignored) or **`[R]`** to save and start the bridge immediately.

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

## Step 6 — Start & Connect in Gemini Web / Tasks

1. Double-click **`Start-Local-MCP.cmd`** in the repository root.
2. On first run it generates a permanent private path in `secret-path.txt` (git-ignored) and copies your full URL to the clipboard:
   ```text
   https://<your-pc>.<tailnet>.ts.net/mcp-<24-hex-chars>
   ```
3. Open [Gemini Custom Connectors](https://gemini.google.com/customize/connectors) → **`+ Custom`**.
4. Paste the copied **MCP URL**.
5. Leave the optional OAuth fields blank and click **Next**.
6. Gemini will automatically detect **`Local MCP`** from `serverInfo` — click **Save**.
7. Invoke your local PC from any chat or task via **`@Local MCP`**.

*(Note: Gemini Web may still display a default puzzle icon for unverified custom connectors even though `serverInfo.icons` is provided per MCP SEP-973. You can customize `assets/icon.svg` for clients that render MCP server icons.)*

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
```

---

## Window-Only Screenshots (Privacy-Safe)

Let your agent capture a specific app window without ever recording your full screen:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\take-window-screenshot.ps1 -List
powershell -ExecutionPolicy Bypass -File .\scripts\take-window-screenshot.ps1 -ProcessName "Godot" -Name "preview"
```
