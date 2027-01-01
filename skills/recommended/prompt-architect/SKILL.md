---
name: prompt-architect
description: Designs high-effort, anti-shortcut prompts (/goal or /goal /swarm) for execution in another chat or autonomous coding agent. Use ONLY when the user explicitly asks to write, create, plan, audit, or package a prompt (for example, "write a prompt for", "create a prompt", "package this into a prompt", or "audit this prompt"). Do NOT trigger when the user wants direct execution of a task, code writing, or normal planning without requesting a prompt.
---
# Prompt Architect

Transforms a rough task idea into a battle-tested, self-contained execution prompt engineered to eliminate shortcuts, enforce hard contracts, and close the verification loop.

## When to Use

- The user explicitly asks for a prompt to paste into a new chat or autonomous coding agent.
- The user asks to audit, strengthen, or rewrite an existing prompt so the executing model works at maximum rigor.
- Never activate when the user wants you to execute the task directly in the current conversation.

## Steps

### 1. Select the Execution Mode, Opening Invocation, and Slice Scope

Start every generated prompt with `@Local MCP` at the very beginning (for example, `@Local MCP /goal` or `@Local MCP /goal /swarm`) so the receiving chat immediately invokes Local MCP. Match the execution mode header to the file-ownership structure of the target task:

- Use `@Local MCP /goal` when work touches shared local files, sequential refactors, or tightly coupled state where parallel edits would cause merge conflicts.
- Use `@Local MCP /goal /swarm` only when the task splits cleanly into 2 to 5 genuinely independent modules (with zero cross-worker dependencies) plus an independent verifier agent. Assign strict per-worker ownership so no two workers touch the same module.
- **Local `/swarm` execution split (critical):** When generating a `@Local MCP /goal /swarm` prompt for a local PC repository, never assign subagent workers to write local PC files or run local binaries (`dotnet`, `npm`, `pytest`, `Blender`, `Godot`). Specify explicitly that:
  - Parallel subagent workers operate strictly without Local MCP (read-only/sandbox only): parallel research, architecture specs, audits, or authoring complete self-contained scripts/modules against a pre-locked Shared Interface Contract.
  - The Coordinator creates or locks any shared base modules first, then sequentially writes verified worker outputs to the local repository via `@Local MCP` and runs all local CLI builds, exports, tests, and screenshots.
- **Anti-Monolith Scope Check:** If a single `/goal` prompt bundles 3 or more heavy cross-domain subsystems (for example, 3D asset modeling + core logic refactor + UI/networking + visual Polish Pass), either recommend splitting it into 2 focused vertical slices so each finishes cleanly in one turn, or include an explicit **Anti-Rush Checkpoint** clause instructing the agent never to rush or insert crutches near step limits and instead pause cleanly after green tests with exact remaining steps for continuation.
- Omit `@Local MCP` only if the user explicitly asks for a purely cloud-only prompt with no local machine access.

### 2. Ground Context and Read-Before-Write

Open the prompt with a concrete environment block so the executing agent never guesses paths, tools, or branch state:

- Include exact repository paths, target git branch setup, and required CLI binaries (if known from conversation context).
- Require the executing agent to read existing architecture docs and target source files before writing any code.

### 3. Define Domain-Specific Anti-Shortcuts ("Without Crutches")

Vague quality adjectives ("high quality", "production-ready", "clean") do not stop lazy output. Explicitly ban the top 3 to 5 failure modes for the specific domain:

- **3D / Blender / Game Art:** Ban untextured primitives, non-exportable procedural shader nodes (require UV unwrapping and packed PBR image maps for glTF/GLB), unapplied negative scales or flipped normals, and UI/label crutches where physical geometry belongs. Specify 3-level detailing (silhouette, structural geometry, micro-bevels/fasteners) and triangle budgets.
- **Game Engines / Physics / UX:** Ban overlapping hitboxes, magic-number offsets, and teleportation workarounds where real colliders or kinematics belong.
- **Software / Backend / Frontend:** Ban mocked or stubbed core logic, silent error swallowing, hardcoded secrets, and unverified API assumptions.

### 4. Lock a Numeric Engineering Contract

Replace subjective words ("aligned", "fast", "accurate") with a single source of truth:

- Specify exact coordinates, tolerances, dimensions, naming conventions, data schemas, or shared calibration manifests connecting producer and consumer components.
- Separate domain logic from engine/UI bindings so core behavior stays unit-testable.

### 5. Build a Closed Verification Loop and Mandatory Polish Pass

Models produce significantly higher quality when the prompt forces objective self-verification:

- Require automated checks: build with 0 warnings/0 errors, unit/integration tests, and domain-specific audit scripts (such as re-importing exported assets, reachability checks, or schema validators).
- For visual or UI work, require headless renders or window screenshots and explicit visual inspection of every capture before sign-off.
- Require at least one dedicated **Polish Pass** after the first verification run to fix visual, ergonomic, or structural defects instead of stopping at the first passing build.
- In `/swarm` prompts, include an independent Verifier worker forbidden from rubber-stamping results.

### 6. Close with a Binary Definition of Done

End the prompt with a concise checklist where every item evaluates strictly to pass or fail (build status, test pass rate, contract tolerances, visual inspection completed, docs updated).

### 7. Self-Audit Before Outputting

Before presenting the final prompt, silently check it for hidden technical traps (export pipeline limitations, coordinate mismatches, missing test cases, cross-worker dependencies, oversized monolith scope, or assigning local disk writes to `/swarm` subagents). Output one clean, copy-paste-ready fenced markdown block in the user's language with no filler commentary.

## Gotchas

- **Over-triggering:** Never load or apply this skill when the user asks to actually perform a task; it is strictly for authoring prompts on request.
- **Blocked local `/swarm` workers:** Assigning local PC file writes or CLI builds directly to parallel subagent workers conflicts with Local MCP safety rules; always keep workers sandbox-only and funnel local writes/runs through the Coordinator.
- **Oversized monolith prompts:** Cramming 3+ heavy subsystems into one `/goal` prompt causes step-limit cutoffs right before visual checks and Polish Pass; split into vertical slices or include an explicit Anti-Rush Checkpoint clause.
- **Session leakage:** Ground paths and constants from the active project when relevant, but never carry over unrelated constraints from older projects.
- **Empty hype:** Replace generic lines like "try your hardest" with concrete verification gates and explicit failure-mode bans.
