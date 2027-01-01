---
name: narrative-case-architect
description: Designs and audits branching narrative systems, detective/investigation clue graphs, multi-department case pipelines, state-flag contracts, and multi-ending reachability for simulation and story-driven games. Use whenever authoring or auditing GDD narrative structures, investigation mechanics, clue chains, faction/conspiracy networks, campaign dilemmas, or verifying that all planned endings are reachable without dead ends.
---
# narrative-case-architect

Applies graph theory and strict state-flag contracts to detective, campaign, and multi-ending game design so investigations never soft-lock, conspiracy threads connect cleanly across cases, and every planned ending is verifiably reachable.

## When to Use

- Designing or expanding GDDs for investigation, espionage, tactical campaign, or multi-ending sandbox games.
- Structuring clue chains, cross-case evidence linking, suspect networks, or multi-department investigative workflows.
- Auditing branching narratives, dilemmas, or state flags for dead ends, soft-locks, or contradictory ending prerequisites.
- Translating narrative design into clean data schemas (JSON/Scriptable/Resource graphs) ready for engine implementation.

## Steps

### 1. Build a Redundant Clue Graph (Rule of Three)

- Model every case or campaign arc as a directed graph: `Lead -> Action/Department -> Evidence -> Deduction -> Unlock`.
- Apply the **Rule of Three** to every critical bottleneck: ensure at least 2-3 independent paths (for example, field investigation, forensics/analytics, cyber/surveillance, or informant tips) can uncover any mandatory conclusion so a single missed lead or failed operation never deadlocks progression.
- Distinguish clearly between **hard evidence** (proven, actionable in raids/prosecution), **circumstantial links** (cross-case patterns), and **disinformation/red herrings** (explicitly flagged so players can debunk them).

### 2. Lock a Formal State-Flag and Ending Matrix

- Maintain a single explicit table of narrative/campaign flags (`flag_id`, type/values, which events set it, which branches or endings read it, and mutually exclusive flag pairs).
- For every planned ending, define exact boolean/threshold entry conditions and verify that:
  - Every ending has at least one valid, non-contradictory path from campaign start.
  - Failure or suboptimal play leads to a meaningful consequence or alternate ending rather than an unplanned soft-lock.
  - Post-campaign sandbox state cleanly isolates one-shot campaign flags from ongoing repeatable world systems.

### 3. Validate Reachability Programmatically

- For non-trivial branching graphs (3+ endings or multi-act campaigns with interdependent flags), run a lightweight Python graph/reachability check over the flag and ending matrix to prove:
  - `0` unreachable endings or orphaned branches.
  - `0` contradictory prerequisites (e.g., requiring two mutually exclusive flags simultaneously).
  - Cross-case evidence chains resolve to valid suspect/network IDs.

### 4. Preserve Full GDD Fidelity

- When refining or expanding narrative GDDs, preserve all established characters, factions, departments, ending hooks, and terminology verbatim without silently compressing or dropping plot threads.
- Keep narrative documents structured for both creative clarity and direct engineering handoff (clear IDs, trigger conditions, and UI/cutscene hooks).

## Gotchas

- **Single-point-of-failure clues:** Requiring one exact action in one department to advance the main plot creates frustrating dead ends if the player prioritizes other departments; always provide fallback leads or escalating crisis triggers.
- **Implicit flag soup:** Describing conditions vaguely in prose ("if the player angered a faction earlier") leads to implementation bugs; always assign a concrete `flag_id` and threshold.
- **Broken post-campaign sandbox:** Leaving campaign-only locks or antagonist timers active after an ending breaks sandbox continuation; design an explicit `campaign_resolved` state transition.
