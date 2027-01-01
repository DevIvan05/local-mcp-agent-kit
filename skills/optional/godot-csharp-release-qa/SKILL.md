---
name: godot-csharp-release-qa
description: Release engineering and QA gate for Godot 4 Mono (.NET 8 C#) games targeting Windows and itch.io builds. Use whenever preparing a release candidate, debugging Godot export presets or missing .pck resources (shaders, JSON, localization), validating standalone .exe smoke runs, checking forward_plus vs gl_compatibility parity, or completing pre-commit release checklists and docs sync.
---
# godot-csharp-release-qa

Enforces a deterministic release and export verification pipeline for Godot 4 Mono (.NET 8 C#) projects so exported Windows/itch.io builds match editor behavior with zero missing assets, stale binaries, or unverified regressions.

## When to Use

- Preparing a release candidate, milestone build, or itch.io Windows package for a Godot 4 Mono game.
- Troubleshooting `--export-release` / `--export-pack` failures, missing `.gdshader` or data files in `.pck`, or standalone `.exe` startup crashes.
- Verifying renderer parity (`forward_plus` vs `gl_compatibility`) and headless regression suites before shipping.
- Completing final pre-commit release QA (screenshot audit, changelog/state docs sync, clean git status).

## Steps

### 1. Run Clean Release Build and Test Gate

- Build in Release configuration (`dotnet build -c Release`) and require `0` errors and `0` warnings (or document any explicitly waived baseline warnings).
- Run the full automated test suite (`dotnet test -c Release`) and all headless Godot regression scripts; record exact `PASS/FAIL` counts rather than summarizing as "tests pass".

### 2. Audit Export Presets and Package Completeness

- Inspect `export_presets.cfg` before running the exporter:
  - Verify `include_filter` explicitly covers non-scene runtime files required by the game (such as `*.gdshader`, `*.json`, `*.csv`, `*.tres`, `*.cfg`, and audio/data folders) so Godot does not silently omit them from `.pck`.
  - Confirm version metadata and export target paths match the current release candidate.
- After exporting, verify file timestamps and sizes of both the `.exe` and `.pck` (never allow an aborted export step to leave a stale executable from an earlier date in the output folder).

### 3. Execute Standalone Smoke Launch and Renderer Parity Check

- Launch the exported standalone executable outside the Godot editor from its distribution directory and capture stdout/stderr logs.
- Verify clean startup, zero `SCRIPT ERROR`, zero missing-resource errors, and clean exit (`EXIT=0`).
- When both `forward_plus` and `gl_compatibility` are supported, test both explicitly; if one renderer exits non-zero or crashes on quit, report the exact exit code and treat it as a release blocker until resolved or formally scoped out.

### 4. Close Visual Audit and Release Documentation

- Inspect captured release screenshots (main menu, core gameplay, modals, save/load, edge resolutions) before approving the build.
- Sync release documentation (`CHANGELOG.md`, `PROJECT_STATE.md`, task/roadmap trackers) to the exact verified build state and confirm `git status` contains no stray temporary logs or local scratch files before committing.

## Gotchas

- **Silent missing shaders/data in `.pck`:** Godot only auto-packs resources statically referenced by scenes; dynamically loaded `.gdshader` or `.json` files vanish in exported builds unless included in `export_presets.cfg`.
- **Stale `.exe` false positives:** If an export script fails mid-way, an older `.exe` left in the build folder may still launch and mask broken packaging; always clean or timestamp-check the output directory.
- **Editor-only success:** Passing inside the Godot editor does not guarantee a working standalone build due to `res://` vs `user://` path differences and case sensitivity; always smoke-test the exported binary.
