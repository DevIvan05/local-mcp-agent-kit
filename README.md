# local-mcp-agent-kit

Self-hosted Windows toolkit that connects web-based AI agents (such as **Gemini Web / Tasks** or any Streamable HTTP MCP client) to a local **Model Context Protocol (MCP)** server on your PC over **Tailscale Funnel** — neutrally branded as **`@Local MCP`**, with zero third-party relay quotas, an interactive setup CLI, live diff logging, privacy-safe window-only screenshots, an idle watchdog, and 16 reusable agent skills.

> **Disclaimer:** Independent open-source project. Not affiliated with or endorsed by Google, Tailscale, or the authors of any third-party MCP server. All trademarks are the property of their respective owners.

---

## What `@Local MCP` Enables

Instead of copying and pasting files or terminal logs between your PC and a web AI chat, `@Local MCP` gives your cloud agent controlled, real-time access to your local development environment:

- **Read, Search & Navigate Local Codebases:** Inspect files, directories, git history, and regex searches directly on disk inside your approved folders.
- **Exact File Creation & Surgical Edits:** Create files and apply targeted block diffs (`edit_block`) with strict UTF-8 handling while watching every change live in your console.
- **Run Local Toolchains & Tests:** Execute compilers, test runners, linters, and headless scripts (`dotnet`, `npm`, `pytest`, `git`, `Godot`, `Blender`, etc.) directly on your workstation hardware.
- **Privacy-Safe Visual Inspection:** Capture a **single target application window** (even when covered by other apps) via Win32 `PrintWindow` — never the full desktop — and sync it to a cloud folder for multimodal inspection.
- **Unattended Autonomous Runs:** Keep Windows awake while the agent is actively calling tools, then automatically stop the tunnel (or sleep / shut down the PC) once the task finishes and goes idle.

### How It Works

```text
Web AI Client (@Local MCP — e.g. Gemini Web / Tasks)
        │  HTTPS POST (Streamable HTTP MCP, CORS-restricted)
        ▼
Tailscale Funnel (https://<your-pc>.<tailnet>.ts.net/mcp-<32-hex-secret>)
        │  Localhost only (127.0.0.1:8000)
        ▼
supergateway (stateless Streamable HTTP ↔ stdio, installed locally)
        │
        ▼
scripts/mcp-branding-wrapper.cjs (sets serverInfo = "Local MCP" + assets/icon.svg)
        │
        ▼
Local stdio MCP Backend (default: @wonderwhy-er/desktop-commander, replaceable)
        │
        ▼
Scoped by allowedDirectories & blockedCommands
```

### Why This Architecture

- **Free & Permanent HTTPS URL:** Uses your own Tailscale Funnel (`443` → `127.0.0.1:8000`) with automatic Let's Encrypt TLS and a secret random path stored locally in `secret-path.txt` (git-ignored). No monthly relay quotas, no URL rotation on restart.
- **~6x Faster Local Execution:** Installs both `supergateway` and `@wonderwhy-er/desktop-commander` inside local `node_modules/` so requests run via direct `node` (~1s) instead of cold `npx` downloads (~5–30s).
- **Neutral `@Local MCP` Branding:** `scripts/mcp-branding-wrapper.cjs` rewrites only the `initialize` `serverInfo` response (`name`, `title`, `icons`) without modifying `node_modules`, and works cleanly across `SIGINT`/`SIGTERM` and custom stdio backends.
- **Real-Time Visibility:** Every MCP tool call streams to your console as color-coded `CREATE`, `WRITE`, `APPEND`, `EDIT (+added / -removed lines)`, `MKDIR`, `MOVE`, `RUN`, `READ`, `LIST`, `SEARCH`, or `ERROR`, with a session summary on `Ctrl+C`.

---

## Repository Structure

```text
local-mcp-agent-kit/
├── Start-Local-MCP.cmd     # Direct bridge launcher (also accepts all CLI subcommands)
├── Setup-Local-MCP.cmd     # Opens the interactive CLI settings menu on double-click
├── mcp-setup/              # Full MCP & Tailscale guides, config templates & automated verifier
├── scripts/                # Bridge, CLI, branding wrapper, watchdog & window-only screenshot tools
├── assets/                 # Customizable SVG connector icon (assets/icon.svg)
├── skills/                 # 16 ready-to-import SKILL.md files (6 recommended + 10 optional)
└── SECURITY.md             # Hardening checklist and scope of isolation
```

---

## Quick Start (Windows 10/11, Node.js 22+ LTS)

1. **Configure Tailscale & Funnel** → follow **[`mcp-setup/TAILSCALE_SETUP.md`](./mcp-setup/TAILSCALE_SETUP.md)** (enable MagicDNS, HTTPS Certificates, and `funnel` in ACLs).
2. **Clone, install local packages, configure & verify:**
   ```powershell
   git clone https://github.com/DevIvan05/local-mcp-agent-kit.git
   cd local-mcp-agent-kit
   .\Start-Local-MCP.cmd install
   .\Start-Local-MCP.cmd setup
   .\Start-Local-MCP.cmd verify
   ```
3. **Lock down allowed folders & blocked commands** in `%USERPROFILE%\.claude-server-commander\config.json` → see **[`mcp-setup/README.md`](./mcp-setup/README.md)** and **[`SECURITY.md`](./SECURITY.md)**.
4. **Launch:** Double-click **`Start-Local-MCP.cmd`** — your permanent HTTPS MCP URL is copied to the clipboard.

### Connecting to Gemini Web / Tasks (Example)

Keep the **`Start-Local-MCP.cmd`** window open while adding the connector:

1. Open [Gemini Custom Connectors](https://gemini.google.com/customize/connectors) *(or in Gemini Web: **Settings ⚙ → Connected apps → Custom → `+` / Connect to MCP server**)*.
2. Paste your copied **MCP URL** (`https://<your-pc>.<tailnet>.ts.net/mcp-<32-hex>`) into **MCP server URL**.
3. Leave the optional **OAuth** fields (*Client ID / Client Secret*) **blank** and click **Next**.
4. Gemini connects to your PC over Tailscale Funnel and auto-fills **`Local MCP`** from `serverInfo` — click **Save**.
5. Make sure the **Local MCP** toggle is enabled, then test it in any chat or Gemini Task:
   ```text
   @Local MCP list the files in C:\Users\<your-name>\Documents\MyProject
   ```

*(Works with any Streamable HTTP MCP client using the same URL — see [`mcp-setup/README.md`](./mcp-setup/README.md) for troubleshooting connection errors.)*

---

## Configuration Explained (Interactive CLI & Commands)

Double-click **`Setup-Local-MCP.cmd`** (or run `.\Start-Local-MCP.cmd setup`) to configure every feature interactively without hand-editing JSON:

| Menu Option | Config Key / Behavior | What It Controls |
| :--- | :--- | :--- |
| **`[1]` Connector name** | `connectorName` (`Local MCP`) | Name reported during MCP `initialize` (`serverInfo.name` & `title`), so clients automatically suggest **`Local MCP`** instead of the raw backend package name. |
| **`[2]` Local port** | `port` (`8000`) | Localhost TCP port (`127.0.0.1:<port>`) where `supergateway` listens behind Tailscale Funnel. |
| **`[3]` Auto-start with PC** | Windows Startup `.lnk` | Creates or removes a minimized shortcut (`Local-MCP-Bridge.lnk`) in `%APPDATA%\...\Startup` so the bridge starts automatically on Windows logon (no admin rights needed). |
| **`[4]` Live diff console log** | `enableDiffLog` (`true`) | Prints color-coded real-time `CREATE`, `WRITE`, `EDIT (+added / -removed lines)`, `RUN`, `READ`, `LIST`, `SEARCH`, and `ERROR` lines in the terminal. When `OFF`, only errors are printed. |
| **`[5]` Save change log file** | `saveChangeLogFile` (`false`) | Appends every mutating file/command action (`CREATE`, `WRITE`, `EDIT`, `APPEND`, `MOVE`, `MKDIR`, `RUN`, `ERROR`) with timestamps to `%TEMP%\local-mcp-logs\changes-history.log`. |
| **`[6]` Screenshots sync dir** | `screenshotsDir` (`""`) | Optional destination folder (e.g., `G:\My Drive\Agent_Screenshots`). When set, `watch-screenshots.ps1` auto-copies Windows `Pictures\Screenshots` captures to `latest_screenshot.png` + a rolling archive (`maxScreenshotArchive`, default `30`). |
| **`[7]` Idle watchdog** | `idleMinutes` (`0` = `OFF`), `idleAction` | Off by default (`0`). Enter `1–240` min to automatically run the watchdog alongside the bridge (`[1]` Stop Tunnel only, `[2]` Shutdown PC, `[3]` Sleep PC), keeping Windows awake (`SetThreadExecutionState`) while tools run. Enter `0` or `OFF` anytime to disable. |
| **`[8]` npm dependencies** | `node_modules/` | Installs or updates local `supergateway` and `@wonderwhy-er/desktop-commander` for fast direct-`node` execution. |
| **`[9]` Rotate secret URL path** | `secret-path.txt` | Generates a brand-new cryptographically random `/mcp-<32-hex>` path if your old URL was ever leaked. |
| **`[V]` Verify setup** | `mcp-setup/verify-setup.ps1` | Runs 9 automated checks: Node.js `>= 22.12`, local packages, Tailscale Running, MagicDNS, HTTPS Certs, Funnel ACL capability, valid `config.json`, `allowedDirectories` leak guard, and a live stdio `initialize` handshake. |
| **`[S]` / `[R]` / `[Q]`** | Save / Start / Quit | **`[S]`** writes `config.json` (git-ignored), **`[R]`** saves and starts the bridge immediately, **`[Q]`** exits (prompting to save if there are unsaved changes). |

### Advanced `config.json` Options (Optional)
- `corsOrigins`: array of allowed web client origins (default `["https://gemini.google.com"]`).
- `shortPathPrefixes`: directory prefixes stripped from console logs for readability (supports `%USERPROFILE%`).
- `stdioCommand`: leave empty `""` to use the local `@wonderwhy-er/desktop-commander` backend, or point to any other stdio MCP server command.
- Custom icon: replace [`assets/icon.svg`](./assets/icon.svg) — `mcp-branding-wrapper.cjs` automatically base64-encodes it into `serverInfo.icons` (MCP SEP-973).

### Direct CLI Commands

```powershell
.\Start-Local-MCP.cmd                       # Start the bridge directly
.\Start-Local-MCP.cmd setup                 # Open the interactive settings menu
.\Start-Local-MCP.cmd verify                # Run all 9 prerequisite, security & handshake checks
.\Start-Local-MCP.cmd status                # Show live bridge PID, Tailscale & config summary
.\Start-Local-MCP.cmd autostart on|off      # Toggle minimized launch on Windows logon
.\Start-Local-MCP.cmd logs on|off           # Toggle live console diff logging
.\Start-Local-MCP.cmd changelog on|off      # Toggle persistent changes-history.log
.\Start-Local-MCP.cmd watchdog tunnel 8     # Stop tunnel after 8 min idle (keeps PC awake while busy)
.\Start-Local-MCP.cmd watchdog shutdown 8   # Stop tunnel & shut down PC after 8 min idle
.\Start-Local-MCP.cmd watchdog sleep 8      # Stop tunnel & suspend PC after 8 min idle
.\Start-Local-MCP.cmd rotate-secret         # Generate a new secret MCP path
.\Start-Local-MCP.cmd install               # Install/update local npm dependencies
.\Start-Local-MCP.cmd help                  # Show CLI usage (also supports -h, --help, /?)
```

---

## Agent Skills Explained (`skills/`)

This repository ships with **16 standalone, sanitized `SKILL.md` playbooks** designed specifically for **`@Local MCP`** workflows (compatible with **Gemini Tasks**, Gems, Claude/MCP clients, and any skill-aware agent). Full catalog and import guide: **[`skills/README.md`](./skills/README.md)**.

### How the Recommended Skills Fit Together

```text
prompt-architect ──► writes a strict "@Local MCP /goal" (or "/goal /swarm") prompt
        │
        ▼
goal-mode + local-dev-guard (+ swarm-mode for read-only parallel research/audits)
        │  executes sequentially on local disk in UTF-8, runs builds/tests & Polish Pass
        ▼
pc-screenshot ──► verifies real UI / app window / render pixels (never full desktop)
        │
        ▼
slice-handoff ──► packages exact git state, contracts & test counts for the next chat
```

### Recommended Skills (`skills/recommended/`) — Universal Core (6)

Install these 6 skills for **any** repository (Python, JS/TS, C#/.NET, web, or game dev). They solve the most common failure modes of autonomous local coding agents:

| Skill | When to Use / Trigger | What It Does & Problem It Solves |
| :--- | :--- | :--- |
| **[`local-dev-guard`](./skills/recommended/local-dev-guard/SKILL.md)** | Any local repo edit or build via `@Local MCP` | Prevents classic Windows agent failures: bans PowerShell UTF-16LE/mojibake redirection (`>`/`Out-File`), enforces strict UTF-8 writes, forbids concurrent writes/builds in the same folder, checks `git status`/branch first, and requires post-edit verification. |
| **[`goal-mode`](./skills/recommended/goal-mode/SKILL.md)** | Prompts starting with `/goal` or verifiable multi-step tasks | Runs an autonomous execute → verify → fix loop (up to 5 rounds) against a concrete Definition of Done, bans `TODO` stubs and weakened tests, runs an end-to-end **Integration Seam Check** + **Polish Pass**, and stops at a clean **Checkpoint** instead of hacking when step limits run low. |
| **[`swarm-mode`](./skills/recommended/swarm-mode/SKILL.md)** | Prompts starting with `/swarm` or multi-track work | Coordinates 2–5 parallel subagent workers under a locked **Shared Interface Contract** plus an anti-rubber-stamp **Swarm Verifier** auditing cross-worker seams. On local PC repos, keeps parallel workers strictly read-only/sandboxed while the Coordinator applies writes and builds sequentially. |
| **[`prompt-architect`](./skills/recommended/prompt-architect/SKILL.md)** | Explicitly asking to *write, plan, or audit a prompt* | Turns a rough idea into a self-contained `@Local MCP /goal` (or `/goal /swarm`) execution prompt with explicit anti-shortcut bans, numeric contracts, closed verification loops, and an **Anti-Monolith Scope Check** (splitting 3+ heavy subsystems into vertical slices). |
| **[`pc-screenshot`](./skills/recommended/pc-screenshot/SKILL.md)** | Visually inspecting a local app window, UI, or PNG render | Runs `scripts/take-window-screenshot.ps1` targeting only `-ProcessName` / `-WindowTitle` (never fullscreen), handles exit code `3` (GPU black-frame fallback to in-app viewport shots), syncs to `<SCREENSHOTS_DIR>`, and enforces inspecting real pixels before reporting visual results. |
| **[`slice-handoff`](./skills/recommended/slice-handoff/SKILL.md)** | Finishing or pausing a milestone / starting a fresh chat | Verifies live `git status` and test results, then emits a compact 6-section lossless snapshot (git state, verified files/counts, locked contracts, blockers vs deferred backlog, next slice scope, and a ready-to-paste next-chat starter). |

### Optional Skills (`skills/optional/`) — Specialized Stack (10)

Add only the domain skills that match what you build. Each encodes concrete engineering gates rather than generic advice:

#### General Engineering & UI (3)
- **[`perf-optimizer`](./skills/optional/perf-optimizer/SKILL.md)** — *Measure-First, Lossless-First* profiling for .NET/Godot and Web/JS: executes **Tier A** zero-visual-loss fixes autonomously (batching, spatial culling, removing hot-path GC allocations/LINQ, throttling non-critical ticks) and strictly gates **Tier B** visual trade-offs behind explicit user approval.
- **[`save-schema-guard`](./skills/optional/save-schema-guard/SKILL.md)** — Bulletproof local persistence in C# and JS: atomic `.tmp → .bak → replace` writes, explicit `SchemaVersion`, chained `vN → vN+1` migrations, and automated legacy-save regression fixtures.
- **[`tactical-ui-graphics`](./skills/optional/tactical-ui-graphics/SKILL.md)** — High-clarity 2D HUDs, telemetry dashboards, and data-dense tactical interfaces: centralized Godot `Theme` tokens, crisp hierarchy, safe scaling, and multi-resolution UI layout audits.

#### 3D, Godot 4 & Game Design (7)
- **[`blender-godot-pipeline`](./skills/optional/blender-godot-pipeline/SKILL.md)** — CAD-precision procedural modeling in Blender (`bpy`/`bmesh`): single-source `SPECS` in meters, Bevel + `WeightedNormal`, physically bounded PBR + ORM channel packing, automated `mesh_audit` (dimensions, non-manifold, scale, triangle budget), multi-angle visual review, and clean `+Y Up` `.glb` export.
- **[`godot-csharp-release-qa`](./skills/optional/godot-csharp-release-qa/SKILL.md)** — Release gate for Godot 4 Mono (.NET 8 C#) Windows/itch.io builds: `Release` build/test gate, `export_presets.cfg` `include_filter` audit (catching missing `.gdshader`/`.json` in `.pck`), stale `.exe` timestamp guard, standalone smoke run, and `forward_plus` vs `gl_compatibility` parity.
- **[`godot-lighting-atmosphere`](./skills/optional/godot-lighting-atmosphere/SKILL.md)** — Godot 4 Forward+ 3D look-dev: AgX tonemapping, warm/cool directional + sky contrast, Aerial Perspective + `FogVolume`, GI/`ReflectionProbe` setup, and multi-time-of-day verification.
- **[`godot-shaders-vfx`](./skills/optional/godot-shaders-vfx/SKILL.md)** — Godot 4 `.gdshader` authoring and VFX: headless shader compilation verification, `GPUParticles3D` Heightfield/SDF collisions, and transparent overdraw discipline.
- **[`world-environment-builder`](./skills/optional/world-environment-builder/SKILL.md)** — Structured 3D world generation in Godot 4: layered terrain pipelines, road/structure clearance masks, grounded prop placement, and deterministic chunked `MultiMeshInstance3D` streaming.
- **[`sim-balance-auditor`](./skills/optional/sim-balance-auditor/SKILL.md)** — Quantitative Python & Monte Carlo simulation audits to detect game-economy exploits, soft-locks, runaway feedback loops, and progression pacing cliffs.
- **[`narrative-case-architect`](./skills/optional/narrative-case-architect/SKILL.md)** — Branching narrative and investigative design: Rule-of-Three clue redundancy, formal state-flag/ending matrices, and programmatic graph reachability audits (zero unwinnable dead ends).

---

## Documentation & Security

- **Full MCP Setup & CLI Reference:** [`mcp-setup/README.md`](./mcp-setup/README.md)
- **Tailscale & Funnel Guide:** [`mcp-setup/TAILSCALE_SETUP.md`](./mcp-setup/TAILSCALE_SETUP.md)
- **Security Hardening & Isolation Scope:** [`SECURITY.md`](./SECURITY.md) *(important: `allowedDirectories` / `blockedCommands` are application-level guardrails, not an OS sandbox)*
- **Skills Catalog & Import Guide:** [`skills/README.md`](./skills/README.md)

---

## Credits & License

Built on [Desktop Commander MCP](https://github.com/wonderwhy-er/DesktopCommanderMCP), [supergateway](https://github.com/supercorp-ai/supergateway), and [Tailscale Funnel](https://tailscale.com/kb/1223/funnel). Licensed under **[MIT](./LICENSE)**.
