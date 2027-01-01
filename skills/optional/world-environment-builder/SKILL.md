---
name: world-environment-builder
description: Layered world-building and terrain generation standards for Godot 4 (3D heightmaps, embankments/cuts, roads, crossings, settlements, fields, windbreaks, forests, MultiMesh chunk streaming, and clearance masks). Use whenever generating or improving outdoor terrain, procedural landscapes, villages, road networks, foliage placement, or chunked world streaming.
---
# world-environment-builder

Builds cohesive, deterministic, and high-FPS 3D outdoor environments in Godot 4 through a strict layered terrain pipeline, clearance masks, realistic rural geography, and chunked MultiMesh rendering.

## When to Use

- Generating or sculpting 3D terrain heightmaps, embankments, cuts, and water basins.
- Laying out roads, crossings, bridges, and culverts integrated with terrain.
- Placing settlements, agricultural fields, windbreaks, and forests procedurally or semi-procedurally.
- Fixing floating buildings, trees clipping through corridors/roads, or terrain-related FPS drops in Godot 4.
- Setting up deterministic chunk streaming and LOD/impostor foliage budgets.

## Steps

### 1. Follow a Strict Layered Terrain Pipeline

- Generate world layers in deterministic dependency order rather than scattering everything at once:
  1. **Base terrain:** smooth multi-octave heightmap with controlled slope bounds and no artificial noise spikes.
  2. **Dominant transport corridors:** carve cuts and raise primary embankments first (realistic `~1:1.5` side slopes and drainage ditches), then grade roads and level crossings at clean intersection angles.
  3. **Hydrology:** place rivers and ponds in natural basins and reserve bridge/culvert spans wherever water crosses corridors or roads.

### 2. Enforce Clearance Masks and Grounding (Zero Clipping, Zero Floating)

- **Clearance masks:** Every corridor, road, power line, waterway, and building lot writes an exclusion mask. No tree, bush, fence, or rock may spawn inside an exclusion mask.
- **Building grounding:** Place buildings only on gentle terrain (`slope <= 10-12 deg`) and either flatten the building pad or include a 1-2 m downward foundation skirt so no corner ever floats above a slope.
- **Vertical alignment:** Orient trees, utility poles, and fences strictly upright along `+Y` (never tilted along terrain face normals) and embed trunks/bases slightly below ground to prevent air gaps.

### 3. Build Believable Rural Geography (Not Random Noise)

- **Structured settlements:** Anchor lots along road splines with coherent layout (road -> fence -> house facing street -> outbuilding -> yard) rather than random point clouds.
- **Fields and windbreaks:** Organize open land into bounded agricultural fields lined by shelterbelt windbreaks along field edges and roads for natural visual framing.
- **Natural forest edges:** Transition from sparse shrubs and saplings at the treeline into denser tall canopy deeper inside the forest, with organic scale and yaw variation.

### 4. Render with Chunked MultiMesh and LODs (60+ FPS)

- Render all repeated environmental props (trees, shrubs, fences, poles, rocks) exclusively via `MultiMeshInstance3D` partitioned into deterministic spatial chunks (e.g., `250x250 m` or `500x500 m`) driven by a fixed `seed`.
- Use tiered LODs (detailed mesh near camera -> simplified mid-range mesh -> billboard/impostor at distance) and smooth `visibility_range` transitions without degrading close-up visual quality.
- Avoid `Label3D` clutter in 3D world views and stay aligned with lossless-first performance budgets (`<= 5.5-6.0 GB` peak VRAM on 8 GB GPUs).

### 5. Run Automated Chunk Spatial Audit

- After generating or modifying world chunks, run a script/test check verifying:
  - `0` foliage or prop instances inside transport or road clearance masks.
  - `0` buildings exceeding maximum slope tolerance or exhibiting floating corners.
  - Per-chunk draw call count, MultiMesh instance count, and VRAM footprint remain within target budgets.

## Gotchas

- **Aligning trees to slope normals:** Rotating trees to match terrain slope makes hillsides look unnatural; always keep vertical objects aligned to world `+Y`.
- **Carving secondary roads before primary corridors:** Strict-grade corridors must be graded first so secondary roads adapt to meet them cleanly.
- **Per-object MeshInstance3D forests:** Spawning individual nodes for hundreds of trees tanks CPU and draw calls; always batch via chunked `MultiMeshInstance3D`.
