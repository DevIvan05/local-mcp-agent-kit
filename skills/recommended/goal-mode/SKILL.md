---
name: goal-mode
description: Runs tasks autonomously until concrete verification criteria (Definition of Done) are satisfied without pausing for intermediate check-ins. Use whenever the user starts a prompt with /goal, mentions "goal mode", or specifies a target outcome with acceptance criteria to iterate on until verified.
---
# Goal Mode

Runs an autonomous `/goal` execution loop by locking in concrete verification criteria, building clean root-cause solutions wired into existing systems on the first pass, iterating through execute-verify-fix cycles, running a final Polish Pass, and checkpointing cleanly instead of rushing when step budgets run low.

## When to Use

- The user starts a message with `/goal` or asks to work autonomously until a target outcome is verified.
- The task has verifiable acceptance criteria (passing tests, audit scripts, schema checks, invariant checks, or explicit rubric items).
- The user does not want intermediate progress pauses or unnecessary clarifying questions on non-blocking details.

## Steps

1. **Lock in the Definition of Done (DoD):** Extract every explicit requirement and turn it into a concrete, testable task checklist. If the user did not supply a mechanical check, define one appropriate to the deliverable (for example, unit tests, syntax/lint audit, data verification, or visual render check).

2. **Build Right-First-Time with Zero Crutches:** Read existing source files and contracts first, then implement the clean, production-grade solution on the first pass (doing it properly once is faster and cheaper than patching symptoms across multiple rounds). Strictly avoid shortcuts:

   - Plug into existing single-source-of-truth systems (clocks, event buses, controllers, persistence services, UI hubs) rather than inventing parallel duplicate state.
   - No `TODO` stubs, partial placeholders, or hardcoded workarounds.
   - No magic-number offsets or eye-balled alignment where exact specs or contracts exist.
   - No silent error swallowing (`catch {}`), ignored compiler warnings, or weakening tests to mask a bug instead of fixing the root cause.
   - **Test-limit transparency:** If you ever increase a test's step limit, timeout, or tolerance, you MUST explicitly explain the old vs new value and the root cause in your final report so it is never mistaken for masking a regression.
   - Execute autonomously without mid-way pauses; pause only on a hard blocker (missing required file, conflicting critical specs, or a confirmation-gated external action).

3. **Run the verify-and-fix loop (up to 5 iterations):** After each build or edit step, run the verification check. If any criterion fails, diagnose the root cause, fix it properly, update the checklist, and re-run verification. Never mark a step complete based on assumption alone.

4. **Run Integration Seam Check and Mandatory Polish Pass (1 focused quality pass):** Do not stop the moment isolated unit tests first turn green on a barely-passing draft. Perform one disciplined critical review of your own output:

   - **Integration Seam Check:** Trace the live end-to-end chain (`input/event -> core logic -> controller -> UI/output -> persistence -> reload`). Confirm zero orphaned methods, unwired signals, or dead paths that only execute in unit tests, and verify at least one end-to-end integration test covers the seam with adjacent systems.
   - **Code and logic:** Check edge cases, remove dead or temporary code, and tighten rough architectural seams.
   - **Visuals or UI:** Inspect rendered screenshots for alignment flaws, artifacts, or readability issues.
   - If this pass finds real defects, fix them and re-run the final verification check so the delivered state is verified green. If no defects remain, proceed directly to delivery.

5. **Anti-Rush Checkpoint on Step Limits (Never Hack to Finish):** If you approach a turn or step limit and lack enough budget to finish the current stage, visual verification, or Polish Pass cleanly:

   - **Never** rush, insert a temporary crutch, weaken tests, or skip build/visual checks just to claim completion in the current turn.
   - Stop cleanly at the last verified green state without starting a half-finished heavy build or render.
   - Output a crisp **Checkpoint** listing: (a) what is already verified PASS, and (b) the exact remaining steps queued next so the user can resume seamlessly (or offer a `slice-handoff` if a fresh chat is cleaner).

6. **Escalate cleanly if blocked:** If a check still fails after 5 iterations or hits an external constraint, stop looping and report the exact passing items, the remaining failing check, root cause, and the minimal decision needed from the user.

7. **Deliver final verified output:** Once all DoD items, the Integration Seam Check, and the Polish Pass are green, present the final deliverable or summary directly, noting briefly which checks passed.

## Gotchas

- **Green unit tests, broken app:** Passing isolated unit tests proves nothing if a new feature is never wired into app bootstrap, persistence, UI, or existing buses; always verify the live integration seam.
- **Vague goals cause premature stops:** Always translate subjective goals ("make it good") into concrete checks (completeness, zero errors, valid calculations, clean render) before starting.
- **Last-step panic hacks:** Running out of steps is never an excuse for crutches or skipped checks; always leave a clean Checkpoint for the user's next turn.
- **Avoid infinite loops and scope creep:** Cap automated repair rounds at 5 iterations, and keep the Polish Pass strictly to 1 focused pass fixing real defects within the agreed scope.
- **Combining with Swarm:** If the user writes both `/goal` and `/swarm`, run the Swarm worker-verifier split inside the Goal verification loop until all acceptance criteria pass.
