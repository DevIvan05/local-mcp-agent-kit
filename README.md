# local-mcp-agent-kit

Self-hosted Windows toolkit that connects web-based AI agents (such as **Gemini Web / Tasks** or any Streamable HTTP MCP client) to a local **Model Context Protocol (MCP)** server on your PC via **Tailscale Funnel** — branded neutrally as **`@Local MCP`**, with zero third-party relay quotas, live diff logging, privacy-safe window-only screenshots, an idle watchdog, and a folder for reusable agent skills.

> **Disclaimer:** Independent open-source project. Not affiliated with or endorsed by Google, Tailscale, or the authors of any third-party MCP server.

---

## Repository Structure

```text
local-mcp-agent-kit/
├── Start-Local-MCP.cmd     # Direct launcher (also accepts CLI commands)
├── Setup-Local-MCP.cmd     # Opens interactive CLI settings menu
├── mcp-setup/              # Complete setup guides (MCP + Tailscale), config templates & verifier
├── scripts/                # Bridge, CLI, branding wrapper, watchdog & window-only screenshot scripts
├── assets/                 # Customizable SVG connector icon (assets/icon.svg)
└── skills/                 # Reusable agent skills built for @Local MCP
```

---

## Quick Start

1. **Set up Tailscale & Funnel** → follow **[`mcp-setup/TAILSCALE_SETUP.md`](./mcp-setup/TAILSCALE_SETUP.md)**
2. **Clone, install & verify:**
   ```powershell
   git clone https://github.com/DevIvan05/local-mcp-agent-kit.git
   cd local-mcp-agent-kit
   .\Start-Local-MCP.cmd install
   .\Start-Local-MCP.cmd setup
   .\Start-Local-MCP.cmd verify
   ```
3. **Configure backend security boundaries** (`allowedDirectories` / `blockedCommands`) → see **[`mcp-setup/README.md`](./mcp-setup/README.md)**
4. **Launch:** double-click **`Start-Local-MCP.cmd`** — your permanent MCP URL is copied to the clipboard. Add it once to your MCP client as **`@Local MCP`**.

---

## Key Features

- **Clean Launchers + Full CLI:** Double-click `Start-Local-MCP.cmd` to start the bridge or `Setup-Local-MCP.cmd` to open the settings CLI (or pass commands directly: `.\Start-Local-MCP.cmd verify | status | autostart on|off | logs on|off | changelog on|off | watchdog shutdown 10 | rotate-secret`).
- **Automatic `@Local MCP` Branding:** Transparent `scripts/mcp-branding-wrapper.cjs` rewrites MCP `initialize` `serverInfo` (`Local MCP` + `assets/icon.svg`) without touching `node_modules`.
- **Fast Local Execution:** Installs `supergateway` and `@wonderwhy-er/desktop-commander` locally in `node_modules` (~6x faster than `npx` cold starts).
- **Live Activity & Diff Console:** Shows color-coded `CREATE`, `APPEND`, `EDIT (+added / -removed lines)`, `RUN`, `READ`, `SEARCH`, and `ERROR` events, plus optional persistent `changes-history.log`.
- **Idle Watchdog + Keep-Awake:** Prevents Windows sleep while your agent is working (`SetThreadExecutionState`), then cleanly stops the tunnel (or shuts down / sleeps the PC) after `N` minutes of inactivity.
- **Window-Only Screenshots:** `scripts/take-window-screenshot.ps1` uses Win32 `PrintWindow` to capture only a target window even behind other apps — fullscreen capture is disabled.

---

## Included Skills (`skills/`)

16 ready-to-import `SKILL.md` files for **Gemini Tasks** and skill-compatible MCP agents, organized into **Recommended** (universal core) and **Optional** (specialized engineering, 3D, Godot 4 & game design) — full catalog in [`skills/README.md`](./skills/README.md):

### Recommended (`skills/recommended/`)
| Skill | Purpose |
| :--- | :--- |
| [`local-dev-guard`](./skills/recommended/local-dev-guard/SKILL.md) | Windows UTF-8 safety, sequential local writes, git branch safety, and post-edit verification. |
| [`goal-mode`](./skills/recommended/goal-mode/SKILL.md) | Autonomous `/goal` verify-and-fix loop with Definition of Done, Integration Seam Check, Polish Pass, and clean checkpoints. |
| [`swarm-mode`](./skills/recommended/swarm-mode/SKILL.md) | Multi-agent `/swarm` orchestration with shared interface contracts, read-only local repo workers, and cross-seam Verifier. |
| [`prompt-architect`](./skills/recommended/prompt-architect/SKILL.md) | Designs high-effort, anti-shortcut `@Local MCP /goal` and `/goal /swarm` prompts with numeric contracts and scope checks. |
| [`pc-screenshot`](./skills/recommended/pc-screenshot/SKILL.md) | Privacy-safe window-only screenshots (`take-window-screenshot.ps1`) and synced pixel inspection. |
| [`slice-handoff`](./skills/recommended/slice-handoff/SKILL.md) | Lossless 6-section handoff snapshot so a fresh chat resumes immediately with full context. |

### Optional (`skills/optional/`)
10 specialized domain skills: [`perf-optimizer`](./skills/optional/perf-optimizer/SKILL.md), [`save-schema-guard`](./skills/optional/save-schema-guard/SKILL.md), [`tactical-ui-graphics`](./skills/optional/tactical-ui-graphics/SKILL.md), [`blender-godot-pipeline`](./skills/optional/blender-godot-pipeline/SKILL.md), [`godot-csharp-release-qa`](./skills/optional/godot-csharp-release-qa/SKILL.md), [`godot-lighting-atmosphere`](./skills/optional/godot-lighting-atmosphere/SKILL.md), [`godot-shaders-vfx`](./skills/optional/godot-shaders-vfx/SKILL.md), [`world-environment-builder`](./skills/optional/world-environment-builder/SKILL.md), [`sim-balance-auditor`](./skills/optional/sim-balance-auditor/SKILL.md), and [`narrative-case-architect`](./skills/optional/narrative-case-architect/SKILL.md).

---

## Documentation

- **Full MCP Setup & CLI Reference:** [`mcp-setup/README.md`](./mcp-setup/README.md)
- **Tailscale & Funnel Guide:** [`mcp-setup/TAILSCALE_SETUP.md`](./mcp-setup/TAILSCALE_SETUP.md)
- **Security Policy & Checklist:** [`SECURITY.md`](./SECURITY.md)
- **Agent Skills:** [`skills/README.md`](./skills/README.md)

---

## Credits & License

Built on [Desktop Commander MCP](https://github.com/wonderwhy-er/DesktopCommanderMCP), [supergateway](https://github.com/supercorp-ai/supergateway), and [Tailscale Funnel](https://tailscale.com/kb/1223/funnel). Licensed under **[MIT](./LICENSE)**.
