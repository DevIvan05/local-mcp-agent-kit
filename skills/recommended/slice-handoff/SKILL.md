---
name: slice-handoff
description: Produces a lossless engineering handoff snapshot at the end of a vertical slice or work session so the next clean chat starts immediately with full continuity. Use whenever the user finishes a milestone or slice, asks for a handoff, session wrap-up, status snapshot, or wants to package verified state and next-step context for a fresh chat.
---
# slice-handoff

Captures a complete, lossless engineering snapshot of a finished or paused vertical slice so the next clean chat resumes at full speed without losing exact paths, contracts, test counts, or architectural decisions.

## When to Use

- Completing a vertical slice, feature, refactor, or debugging session before opening a fresh chat.
- When the user asks for a handoff, status snapshot, or context package for a fresh session.
- Pausing complex multi-step work with remaining blockers or deferred backlog items.

## Steps

### 1. Verify Live State Before Writing

- Never rely on memory or earlier chat claims alone: check live `git status`, current branch, latest commit hash, and actual test/build output if `@Local MCP` is active.
- Distinguish strictly between what is **verified passing**, what is **coded but unverified**, and what is **deferred or blocked**.

### 2. Build the Lossless Handoff Block

Include these six compact, zero-fluff sections without compressing away exact identifiers or numbers:

1. **Repository & Git State:** exact repo path, active branch, commit status (clean vs uncommitted files).
2. **Completed & Verified:** exact files added/modified and concrete verification results (e.g., build 0 errors, `X/Y` unit/regression tests PASS, screenshots audited).
3. **Locked Contracts & Decisions:** exact symbol names, schemas, numeric tolerances, terminology rules, or architectural invariants established in this slice that the next chat must preserve verbatim.
4. **Open Blockers & Deferred Backlog:** unresolved bugs, missing exports/audits, and items intentionally deferred so the next chat neither drops blockers nor re-implements rejected scope.
5. **Exact Next Slice Scope:** 1 to 3 concrete objectives for the next vertical slice with clear acceptance criteria.
6. **Ready-to-Paste Next-Chat Starter:** a compact, self-contained context block (compatible with `@Local MCP /goal`) that can be pasted directly into a fresh chat.

### 3. Self-Audit for Continuity Traps

- Confirm zero placeholder tokens (`TBD`, `XX`) for facts that can be read live.
- Confirm no rejected or superseded approaches are mixed into active contracts.

## Gotchas

- **Over-compressing details:** Summarizing "updated save system" instead of listing exact schema version, migration path, and class names forces the next chat to waste turns re-reading the codebase.
- **Unverified claims:** Never mark tests or builds as PASS in a handoff unless they actually ran after the final edit.
- **Mixing deferred items with blockers:** Clearly separate intentional backlog items from mandatory pre-commit blockers so the next session prioritizes accurately.
