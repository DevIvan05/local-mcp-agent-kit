# Agent Skills (`@Local MCP`)

Ready-to-use, sanitized agent skills designed for `@Local MCP` workflows on Windows. Each skill lives in its own folder with a standalone `SKILL.md` that you can import into Gemini Tasks, Claude/MCP clients, or any skill-compatible agent.

Skills are split into **Recommended** (universal core workflow skills useful in every repository) and **Optional** (specialized engineering, performance, 3D, Godot, and game-design skills).

## How to Use These Skills

1. **Import into Gemini Tasks / MCP clients:** Upload or attach the `SKILL.md` files you need (start with the 6 files inside `skills/recommended/`), or reference them in your agent's skill/instruction library.
2. **Combine them cleanly:**
   - Start complex local coding tasks with **`@Local MCP /goal`** (triggers `goal-mode` + `local-dev-guard`).
   - Need to craft a thorough prompt for a fresh chat? Ask to *write a prompt* (triggers `prompt-architect`).
   - Need visual verification of an app window or render? Ask the agent to capture or inspect it (triggers `pc-screenshot`).
   - Wrapping up a long session? Ask for a handoff snapshot (triggers `slice-handoff`).
3. **Add Optional skills only when needed:** Keeping your active skill set focused on your stack avoids unnecessary context bloat and accidental trigger overlap.

## Recommended Skills (`skills/recommended/`)

Start by installing these 6 core skills for reliable, verified `@Local MCP` sessions:

| Skill | Purpose |
| :--- | :--- |
| [`local-dev-guard`](./recommended/local-dev-guard/SKILL.md) | Safety guardrails for `@Local MCP` sessions: UTF-8 encoding on Windows, sequential writes, git branch safety, and post-edit verification. |
| [`goal-mode`](./recommended/goal-mode/SKILL.md) | Autonomous `/goal` execute-verify-fix loop with Definition of Done, Integration Seam Check, Polish Pass, and clean step-limit checkpointing. |
| [`swarm-mode`](./recommended/swarm-mode/SKILL.md) | Multi-agent `/swarm` orchestration with shared interface contracts, read-only parallel workers for local repos, and an anti-rubber-stamp Verifier. |
| [`prompt-architect`](./recommended/prompt-architect/SKILL.md) | Designs high-effort, anti-shortcut `@Local MCP /goal` and `/goal /swarm` prompts with numeric contracts, verification loops, and anti-monolith scope checks. |
| [`pc-screenshot`](./recommended/pc-screenshot/SKILL.md) | Privacy-safe window-only screenshots via `scripts/take-window-screenshot.ps1` and synced visual inspection of local app windows or renders. |
| [`slice-handoff`](./recommended/slice-handoff/SKILL.md) | Lossless 6-section engineering handoff snapshot so a fresh chat resumes immediately with full git, contract, and test continuity. |

## Optional Skills (`skills/optional/`)

Add only the specialized domain skills that match your stack:

### General Engineering & UI

| Skill | Purpose |
| :--- | :--- |
| [`perf-optimizer`](./optional/perf-optimizer/SKILL.md) | Measure-First, Lossless-First performance profiling (Tier A zero-visual-loss vs Tier B user-approved trade-offs) for .NET/Godot and Web/JS. |
| [`save-schema-guard`](./optional/save-schema-guard/SKILL.md) | Atomic `.tmp -> .bak -> replace` persistence, `SchemaVersion`, chained `vN -> vN+1` migrations, and legacy fixture tests in C# and JS. |
| [`tactical-ui-graphics`](./optional/tactical-ui-graphics/SKILL.md) | Crisp, scalable 2D HUDs, dashboards, data-dense tactical screens, centralized Godot Themes, and multi-resolution UI audits. |

### 3D, Godot 4 & Game Design

| Skill | Purpose |
| :--- | :--- |
| [`blender-godot-pipeline`](./optional/blender-godot-pipeline/SKILL.md) | CAD-precision Blender Python (`bpy`/`bmesh`) modeling, Bevel + Weighted Normals, PBR/ORM baking, automated `mesh_audit`, and clean `.glb` export to Godot 4. |
| [`godot-csharp-release-qa`](./optional/godot-csharp-release-qa/SKILL.md) | Godot 4 Mono (.NET 8 C#) release build/test gate, `export_presets.cfg` `.pck` filter audit, standalone `.exe` smoke launch, and renderer parity checks. |
| [`godot-lighting-atmosphere`](./optional/godot-lighting-atmosphere/SKILL.md) | Godot 4 Forward+ 3D lighting: AgX tonemapping, temperature-contrasted sky/sun, Aerial Perspective + `FogVolume`, GI/ReflectionProbes, and multi-time-of-day checks. |
| [`godot-shaders-vfx`](./optional/godot-shaders-vfx/SKILL.md) | Godot 4 `.gdshader` authoring, headless compilation verification, `GPUParticles3D` Heightfield/SDF collisions, and overdraw discipline. |
| [`world-environment-builder`](./optional/world-environment-builder/SKILL.md) | Layered 3D terrain pipelines, clearance masks, grounded buildings, and deterministic chunked `MultiMeshInstance3D` world streaming in Godot 4. |
| [`sim-balance-auditor`](./optional/sim-balance-auditor/SKILL.md) | Quantitative Python & Monte Carlo audits for game economy loops, exploits, soft-locks, difficulty curves, and progression pacing. |
| [`narrative-case-architect`](./optional/narrative-case-architect/SKILL.md) | Branching narrative clue graphs (Rule of Three), formal state-flag/ending matrices, and programmatic reachability audits. |

## Conventions for Public Skills

1. **Use the neutral connector name `@Local MCP`** instead of hardcoding third-party tool names or personal machine URLs.
2. **Never hardcode personal paths** (such as `C:\Users\<name>\...` or `https://<node>.ts.net/...`). Use placeholders like `<KIT_ROOT>`, `<PROJECT_ROOT>`, or `<SCREENSHOTS_DIR>`.
3. **Keep secrets out of skill files** (no tokens, emails, private repo URLs, or Tailscale hostnames).

## Folder Structure

```text
skills/
├── README.md
├── recommended/
│   └── <skill-name>/SKILL.md
└── optional/
    └── <skill-name>/SKILL.md
```
