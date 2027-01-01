---
name: local-dev-guard
description: Safety and reliability guardrails for executing local Windows software development tasks (Python, JS/TS, .NET/C#, Godot, Blender, etc.) via @Local MCP. Use whenever modifying local repository files, running local shell/build commands, or editing code on Windows through Local MCP to enforce strict UTF-8 encoding, sequential file writes, allowed directory checks, git branch safety, and post-edit smoke verification.
---
# local-dev-guard

Protects local Windows development repositories during `@Local MCP` sessions by enforcing strict UTF-8 file writes, sequential execution on shared directories, git branch awareness, and mandatory post-edit build/smoke verification.

## When to Use

- Reading, creating, editing, or refactoring files in a local PC repository via `@Local MCP`.
- Running local CLI builds, test suites, scripts, or headless engine checks on Windows.
- Any local coding session where encoding corruption, parallel write conflicts, or unintended git state changes could break the workspace.

## Steps

### 1. Pre-Flight Environment and Git Check

- Verify the target repository path stays strictly inside configured `allowedDirectories` and avoid `blockedCommands`.
- Before editing files, check `git status` and `git branch --show-current` so changes land on the intended branch and do not overwrite unexpected uncommitted work.

### 2. Enforce Sequential Execution on Shared Local Directories

- Always execute local file edits and builds **sequentially** (e.g., via `goal-mode`), never dispatching parallel `/swarm` workers that write into the same local directory or trigger concurrent builds/locks.
- Wait for each write or build command to complete before issuing the next dependent step.

### 3. Enforce Strict UTF-8 Encoding on Windows

- **Never** use PowerShell `Out-File`, `Set-Content` without explicit UTF-8, or shell redirection (`>`, `>>`) to write source code, JSON, Markdown, or files containing non-ASCII text.
- Write and edit files using Local MCP's native `write_file` / `edit_block` tools or Python scripts with explicit `encoding='utf-8'` (and `newline='\n'` where appropriate).
- If a script outputs non-ASCII text to stdout/stderr on Windows, set UTF-8 console encoding (`PYTHONUTF8=1` or `sys.stdout.reconfigure(encoding='utf-8')`) before reading output.

### 4. Run Post-Edit Verification

- After modifying code or config files, run the fastest relevant verification command (unit tests, compiler/linter check, headless run, or syntax validation) before reporting success.
- Check `git diff --stat` to confirm only intended files were touched and no stray temporary files or corrupted characters were introduced.

## Gotchas

- **Silent encoding mojibake:** Windows PowerShell 5.1 defaults `>` and `Out-File` to UTF-16LE or legacy system codepages, which silently breaks JSON, source files, and localization parsers; always use native file tools or Python UTF-8.
- **Parallel build/file locks:** Running two builds concurrently in the same directory causes locked build artifacts and false failures.
- **Destructive git commands:** Never run `git reset --hard`, `git clean -fd`, or force-push on a local repo without explicit user confirmation.
