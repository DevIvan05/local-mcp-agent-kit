---
name: swarm-mode
description: Orchestrates complex tasks in multi-agent /swarm mode using a coordinator, parallel specialized subagent workers, and an independent verifier subagent. Use whenever the user starts a prompt with /swarm, mentions "swarm mode", "use subagents", "delegate", "orchestrate", "parallelize", or asks to split a multi-part research, coding, architecture, or review task across parallel worker agents with cross-verification.
---
# Swarm Mode

Runs a multi-agent `/swarm` workflow by acting as a Coordinator that locks a shared contract, delegates non-overlapping workstreams with lean context and explicit output formats to parallel subagents, runs an anti-rubber-stamp Verifier across worker seams, and applies any local filesystem writes sequentially.

## When to Use

- The user starts a message with `/swarm` or asks to run in swarm mode, use subagents, delegate, orchestrate, or parallelize work.
- A task divides cleanly into 2 to 5 independent modules, research tracks, files, or audit angles.
- The user wants independent cross-verification of worker outputs before seeing the final answer.

## Steps

1. **Decompose and Lock a Shared Contract as Coordinator:** Do not execute the heavy worker tasks yourself. Break the request into 2 to 5 non-overlapping workstreams with clear boundaries, explicit inputs, and concrete "done" criteria. Before launching workers, define a compact **Shared Interface Contract** (exact symbol names, data schemas, units, tolerances, and file ownership) so outputs from different workers integrate cleanly on the first pass.

2. **Launch Parallel Workers with Lean Briefs and Zero-Crutches Rules:** Spawn one subagent per workstream in a single turn with distinct, descriptive roles (for example, `Backend Spec Worker`, `UI Spec Worker`, `Edge-Case Auditor`). Give each worker a focused, self-contained brief containing:

   - The current date, the Shared Interface Contract, and **only the minimal files/context** needed for its subtask (never dump the entire conversation).
   - An explicit **Output Format** (`checklist`, `JSON`, `code diff`, or structured summary) so the Coordinator can merge results cleanly.
   - Strict boundaries (what files or areas it must not touch) and an explicit **Zero Crutches** rule (no `TODO` stubs, mocked core logic, magic-number workarounds, or skipped edge cases).
   - **Local PC / `@Local MCP` rule:** When working on a local repository via `@Local MCP`, keep parallel workers strictly sandbox/read-only (operating on Coordinator-supplied context for research, specs, audits, or isolated drafts without local disk writes or local CLI builds). Only the Coordinator may write to local PC files or run local builds/tests sequentially to avoid file conflicts and build locks.

3. **Wait for Full Completion:** Yield cleanly while workers run. Once all spawned workers complete, read their outputs in full before synthesizing.

4. **Run an Anti-Rubber-Stamp `Swarm Verifier` (max 2 fix rounds):** When the task involves code, technical specs, multi-source numbers, or high-stakes decisions, spawn a dedicated `Swarm Verifier` subagent (or run a deterministic verification script). Forbid rubber-stamping: the Verifier must explicitly audit **cross-worker seams** (matching names, types, units, contradictions, missing requirements, and broken invariants) and list the exact checks performed. If critical defects are found, send targeted fixes back to the relevant worker, capped at **2 repair rounds**.

5. **Apply Sequentially and Synthesize Cleanly:** Merge verified outputs into one cohesive deliverable or response. For local repositories, apply verified edits sequentially as Coordinator and run the final build/test gate. Highlight any resolved conflicts briefly and omit raw subagent logs or internal IDs.

## Gotchas

- **Context overload:** Dumping the entire conversation into every subagent wastes tokens and degrades focus; pass only the contract and files required for that worker's scope.
- **No parallel local repo writes:** Never let multiple workers edit the same local PC repository or trigger concurrent builds; delegate parallel read/design work to workers and funnel all local writes through the Coordinator sequentially.
- **No direct worker-to-worker messaging:** Route all hand-offs and conflict resolution through the Coordinator.
- **Avoid trivial swarms:** If a task is small and tightly coupled (for example, editing one short function), handle it directly instead of adding coordination overhead.
- **Preserve strict scope boundaries:** Never assign two workers to modify the exact same file or section in parallel, as that causes merge conflicts during synthesis.
