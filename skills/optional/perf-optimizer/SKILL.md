---
name: perf-optimizer
description: Profiles and optimizes game and application performance (Godot 4 Mono / C# .NET 8 and Web/JS) using a strict Measure-First and Lossless-First protocol. Executes zero-visual-loss (Tier A) optimizations autonomously and never applies visual-degrading (Tier B) trade-offs without explicit user approval. Use whenever diagnosing low FPS, frame-time spikes, C# GC stutters, high draw calls, VRAM pressure, or optimizing rendering and simulation loops.
---
# perf-optimizer

Optimizes frame time, 1% lows, draw calls, memory/VRAM, and CPU/GC overhead through disciplined profiling and a strict Lossless-First policy: exhaust zero-visual-loss engineering fixes (Tier A) before ever proposing visual trade-offs (Tier B) for user sign-off.

## When to Use

- Investigating low FPS, frame-time spikes, micro-stutters, or sluggish UI/simulation ticks.
- Eliminating C# / .NET 8 garbage collection allocations in hot paths (`_Process`, `_PhysicsProcess`).
- Reducing GPU draw calls, shader/material overhead, or VRAM usage in Godot 4 (3D or 2D).
- Optimizing browser-based JS/HTML simulation loops, DOM updates, or large state ticks.
- Auditing a scene, script, or render pipeline before a release or milestone.

## Steps

### 1. Measure First and Classify the Bottleneck

- Never optimize blindly. Capture baseline metrics before editing: average FPS, frame time in ms (plus 1% low / spike behavior), draw calls, primitive count, VRAM usage, and per-frame managed allocations.
- Identify the primary bottleneck category:
  - CPU Main Thread (heavy per-frame loops, O(N^2) scans, physics, C# to native bridge churn).
  - C# GC Spikes (allocations inside `_Process` / `_PhysicsProcess` such as LINQ, closures, string concatenation, boxing, or transient collections).
  - GPU / Draw Calls / Overdraw (unbatched meshes, excessive unique materials, heavy shadow casters, transparent overdraw).
  - VRAM / Memory (uncompressed 4K textures, duplicated resources, leaked nodes or scenes).
- Target stable pacing over peak FPS: aim for `<= 16.6 ms` at 60 FPS with minimal frame-time variance and peak VRAM safely under hardware limits (`<= 5.5-6.0 GB` on an 8 GB GPU).

### 2. Apply Tier A Optimizations Autonomously (Lossless Only)

- Tier A changes must preserve visual quality identically from the user's perspective. Prioritize from highest architectural impact down:
  - **Eliminate redundant work:** spatial partitioning or chunk streaming, ticking non-critical systems (AI, weather, distant logic, HUD telemetry) at 5-10 Hz instead of every frame, and early-out visibility/distance checks.
  - **Godot 4 GPU batching and memory:** convert repeated static geometry (trees, poles, fences, props) to `MultiMeshInstance3D`, enable frustum/occlusion culling, pack PBR maps into ORM channels, and use high-quality VRAM compression (BPTC/Basis).
  - **C# .NET 8 hot paths:** remove LINQ, lambdas, and boxing from `_Process`/`_PhysicsProcess`; cache `GetNode` references in `_Ready`; reuse buffers via `ObjectPool`, arrays, or `Span<T>`; batch C# to native API calls outside tight inner loops.
  - **Web / JS loops:** throttle DOM reflows, batch state diffs, avoid recreating objects/arrays per animation frame, and memoize expensive derived calculations.

### 3. Gate Tier B Optimizations Behind User Approval (Visual Trade-Offs)

- **Hard rule:** Never silently degrade visuals to inflate FPS. Any change that noticeably alters appearance belongs to Tier B:
  - Lowering texture resolution or mip bias.
  - Aggressive LOD pop-in or shortening visible draw distance.
  - Disabling or simplifying shadows, lighting, reflections, or post-processing on visible objects.
  - Reducing foliage, prop density, or particle counts.
- If Tier A optimizations are insufficient to hit the target budget, pause and present each Tier B option concisely: exact visual trade-off, estimated gain (ms or MB VRAM), and ask the user whether to apply it.

### 4. Verify Before vs After and Guard Against Regressions

- Re-measure the exact same scene or benchmark after changes and report concrete `Before -> After` numbers.
- Run automated tests (`dotnet test`, regression suites, or smoke tests) to confirm simulation and physics behavior did not change.
- Compare visual output (e.g., via screenshots) when touching rendering, materials, or culling to verify zero unintended visual degradation.
- Revert any micro-optimization that yields less than ~3-5% measurable gain while significantly increasing code complexity.

## Gotchas

- **Optimizing average FPS while ignoring spikes:** Fixing a single 40 ms GC stutter improves perceived smoothness far more than raising average FPS from 75 to 85.
- **Hidden visual regressions:** Disabling shadow casting or shortening `visibility_range_end` on mid-range objects is a Tier B visual change, not Tier A; always ask first if it is visible to the user.
- **Premature micro-tuning:** Replacing clean code in a cold initialization path (`_Ready`) wastes complexity for zero runtime frame gain; focus strictly on hot paths and measured bottlenecks.
