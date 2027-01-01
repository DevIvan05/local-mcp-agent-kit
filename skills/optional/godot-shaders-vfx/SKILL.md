---
name: godot-shaders-vfx
description: Writes, debugs, and optimizes Godot 4 GDShader (.gdshader) files and GPUParticles3D visual effects. Use whenever creating or fixing custom 3D/2D shaders (snow accumulation, frosted or wet glass, wind vertex animation, emissive instruments, water, fog), setting up GPUParticles3D (snowfall, exhaust smoke, steam, sparks), or troubleshooting GDShader compilation errors and particle collisions.
---
# godot-shaders-vfx

Authors clean, dialect-accurate Godot 4 `.gdshader` code and GPU-accelerated particle effects (`GPUParticles3D`) with mandatory engine compilation verification and overdraw discipline.

## When to Use

- Writing or refactoring custom `.gdshader` files (`spatial`, `canvas_item`, `particles`, `sky`, `fog`).
- Building environmental shaders: world-normal snow/frost accumulation, wet/frosted glass with wiper masks, vertex-driven foliage wind, or subtle instrument/CRT effects.
- Setting up `GPUParticles3D` for weather (snow, rain), exhaust smoke, steam, or sparks.
- Debugging GDShader compilation errors, broken PBR normals, particle clipping through roofs, or choppy particles under slow-motion/time scaling.

## Steps

### 1. Enforce Strict Godot 4 GDShader Dialect

- Declare the exact `shader_type` (`spatial`, `canvas_item`, `particles`, `sky`, or `fog`) and required `render_mode` flags on line 1.
- Use Godot 4 `uniform` hints accurately (`source_color`, `hint_range(min, max)`, `filter_linear_mipmap`, `repeat_enable`) instead of Unity ShaderLab or raw GLSL syntax.
- Define visual effects with concrete layered parameters (color core/edge, roughness transition, world-normal threshold, noise scale, mask inputs) rather than generic boilerplate.
- Keep fragment shaders lean: prefer smoothstep/mix math over dynamic `if` branching, and move low-frequency deformations (wind sway, ripples) to `vertex()` when visually identical.

### 2. Build Performant GPUParticles3D with Accurate Collisions

- Default to `GPUParticles3D` (not `CPUParticles3D`) for high-count environmental effects like snowfall, smoke, steam, and sparks.
- Prevent precipitation or smoke from clipping through roofs and interiors:
  - Use **Heightfield collision** (`GPUParticlesCollisionHeightField3D`) following the camera for wide exterior terrain, roofs, and canopies.
  - Use **Baked SDF collision** (`GPUParticlesCollisionSDF3D`) for complex enclosed interiors.
- Use soft-particle depth fade for smoke and steam so billboards never slice harshly against solid geometry.
- If the project modifies `Engine.TimeScale` (slow-motion or fast-forward), disable particle `interpolate` and set `fixed_fps = 0` so particle translation and rotation remain smooth.

### 3. Verify Compilation and Visual Output

- Never assume a `.gdshader` is valid from code review alone: run a headless Godot check or inspect engine logs to confirm `0` shader compilation errors or warnings.
- Inspect the live rendered result via screenshots (including motion or interaction states like wipers, wind, or lighting shifts).
- Guard against excessive transparent alpha-overdraw on overlapping smoke/snow quads; keep shader complexity aligned with lossless-first performance targets.

## Gotchas

- **Hallucinated GLSL/Unity builtins:** Godot 4 GDShader has specific builtins (`INV_VIEW_MATRIX`, `WORLD_NORMAL`, `TIME`, `CAMERA_POSITION_WORLD`); verify exact Godot 4.x names before writing.
- **Overriding baked PBR unnecessarily:** For Blender-authored assets exported via `.glb`, keep baked ORM/Normal maps intact and layer procedural effects (snow, wetness) additively rather than discarding PBR textures.
- **Hard-clipped smoke cards:** Translucent smoke/steam without depth-based soft fade creates ugly intersecting lines against solid geometry and walls.
