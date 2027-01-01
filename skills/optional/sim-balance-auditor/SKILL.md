---
name: sim-balance-auditor
description: Audits and tunes game balance, economy curves, progression pacing, and state-transition graphs for simulation, strategy, and management games using quantitative Python modeling. Use whenever the user asks to audit game balance, check progression or economy math, find exploits or soft-locks, tune difficulty, benchmark, or pricing curves, verify ending/branch reachability, or stress-test a simulator's formulas.
---
# sim-balance-auditor

Performs rigorous, simulation-backed game balance audits by mapping core loops, stress-testing formulas with Python (deterministic sweeps and Monte Carlo runs), detecting exploits or soft-locks, and verifying concrete parameter fixes.

## When to Use

- Auditing economy loops (sources, sinks, ROI, payback time, inflation, or resource starvation).
- Stress-testing progression tiers, unlock pacing, tech trees, or benchmark thresholds.
- Detecting dominant strategies, trap options (strictly dominated upgrades), or runaway snowballs.
- Verifying state-transition graphs, flags, and ending reachability in multi-ending or narrative simulators.
- Tuning difficulty curves, AI opponent scaling, or RNG variance before shipping a build or updating a GDD.

## Steps

### 1. Map the System and Core Invariants

- Extract the game's actual formulas, cost tables, rates, cooldowns, and state rules directly from code, config files, or GDD documents before proposing changes.
- Identify all primary resources (sources vs sinks), progression gates, and win/loss or ending conditions.
- State the target design invariants explicitly: expected early/mid/late pacing, target payback periods, viable strategy diversity, and acceptable failure recovery margins.

### 2. Model and Stress-Test Quantitatively in Python

- Never evaluate complex balance purely by intuition; write a focused Python simulation script to measure real trajectories across time or turns.
- Simulate at least three player archetypes:
  - Min-max / exploit-seeking (exposes runaway snowballs, infinite resource loops, and dominant strategies).
  - Intended / balanced (verifies pacing, tension, and milestone timing).
  - Suboptimal / unlucky (exposes death spirals, early cliffs, and unrecoverable soft-locks).
- Use deterministic parameter sweeps for exact thresholds and Monte Carlo runs (500-2,000 seeds) whenever RNG, drop rates, or probabilistic events affect outcomes.
- For multi-ending or branching sims, run a graph/reachability check to confirm every ending has at least one valid, non-contradictory path and no dead-end state traps the player unintentionally.

### 3. Diagnose Failure Modes

- **Dominant strategies:** flag any tactic, build, or tier that outperforms all alternatives across every phase.
- **Dead or trap content:** flag options with negative ROI, redundant roles, or unlock timing that arrives after they are already obsolete.
- **Pacing cliffs and dead zones:** flag sudden exponential cost walls or long intervals with zero meaningful player choices.
- **Soft-locks and death spirals:** flag conditions where debt, upkeep, or missed flags make recovery mathematically impossible without signaling a game over.

### 4. Propose and Re-Verify Concrete Parameter Fixes

- Present tuning recommendations as exact `Current -> Proposed` parameter changes paired with the expected player-experience impact.
- Re-run the simulation script with the proposed values to confirm the issue is resolved and no adjacent stage or strategy breaks.
- Keep recommendations minimal and surgical: tune root levers (base rates, scaling exponents, sink ratios) rather than stacking ad-hoc band-aid exceptions.

## Gotchas

- **Optimizing only for the happy path:** A curve that feels smooth for an optimal player often causes silent soft-locks for a casual player; always test suboptimal play and worst-case RNG.
- **Unverified spreadsheet math:** Static per-turn ROI calculations miss compounding effects, bottlenecks, and slot/capacity constraints; simulate the full coupled loop over time.
- **Breaking downstream stages:** Lowering an early-game cost to fix a cliff often accelerates mid-game snowballing; always re-verify the full run from start to finish after any tweak.
- **Losing GDD or code fidelity:** Keep exact variable names, tier labels, and formulas aligned with the source project so proposed numbers can be applied directly without translation errors.
