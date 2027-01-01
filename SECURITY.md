# Security Policy & Hardening Guide

`local-mcp-agent-kit` exposes a local Model Context Protocol (MCP) server on your machine via Tailscale Funnel. Follow these rules before launching the bridge.

## Mandatory Hardening Checklist

1. **Keep `secret-path.txt` and `config.json` private:**
   - Both files are git-ignored by default. Never commit them, paste your full MCP URL in public issues, or share screenshots containing your `/mcp-<hex>` path.
   - If your URL is ever exposed, rotate it immediately:
     ```powershell
     .\Start-Local-MCP.cmd rotate-secret
     ```
2. **Restrict `allowedDirectories` in your MCP backend:**
   - Edit `%USERPROFILE%\.claude-server-commander\config.json` (see `mcp-setup/desktop-commander.config.example.json`).
   - List **only** explicit working project directories.
   - **Never** include `local-mcp-agent-kit` (or a parent folder like `Documents\` that contains it) in `allowedDirectories`.
3. **Maintain `blockedCommands`:**
   - Keep destructive shell commands (`format`, `diskpart`, `shutdown`, `reg delete`, recursive deletes, etc.) blocked.
4. **Restrict CORS origins:**
   - Only include web origins you actively use in `config.json -> corsOrigins` (default: `["https://gemini.google.com"]`).
5. **Run the automated security check:**
   ```powershell
   .\Start-Local-MCP.cmd verify
   ```
   The verifier fails loudly if `local-mcp-agent-kit` is accidentally exposed inside `allowedDirectories`.
6. **Minimize exposure window:**
   - Press `Ctrl+C` in the bridge window when finished, or run the idle watchdog (`.\Start-Local-MCP.cmd watchdog tunnel 8` / `watchdog shutdown 8`) so Tailscale Funnel turns off automatically when your agent finishes.
7. **Privacy-safe screenshots:**
   - `scripts/take-window-screenshot.ps1` captures **only** the explicitly targeted window via Win32 `PrintWindow` and never falls back to fullscreen capture.

## Important: Scope of Isolation

`allowedDirectories` and `blockedCommands` in the default MCP backend (`@wonderwhy-er/desktop-commander`) are **application-level guardrails, not an OS-level security sandbox**. Because the backend can execute local processes (e.g., PowerShell, Python, Node.js), a shell command or script invoked by an agent can still access files outside `allowedDirectories` under your Windows user account.

- Use this kit only with trusted prompts and models on your own workstation.
- If you require strict OS-level isolation for untrusted code or autonomous agents, run the bridge inside a dedicated **Windows Sandbox, virtual machine (VM), or container**.

## Reporting a Vulnerability

If you discover a security issue in any script in this repository, please open a private security advisory on GitHub rather than posting exploit details publicly.
