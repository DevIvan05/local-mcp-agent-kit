---
name: blender-godot-pipeline
description: Standards and verification pipeline for creating high-precision 3D assets in Blender (bpy/bmesh) and exporting them cleanly to Godot 4. Use whenever writing, reviewing, or debugging Blender Python scripts, procedural 3D models, hard-surface assets, Weighted Normals shading, PBR materials, texture baking, or glTF/GLB exports targeting Godot 4.
---
# blender-godot-pipeline

Enforces CAD-level geometric accuracy, clean hard-surface shading (Bevel + Weighted Normals), physically grounded PBR materials, automated mesh auditing, and lossless glTF 2.0 export to Godot 4.

## When to Use

- Writing or refactoring procedural 3D asset scripts in Blender (`bpy`, `bmesh`).
- Improving visual quality, proportions, shading, or realism of 3D models.
- Setting up PBR materials, ORM channel packing, or High-Poly to Low-Poly baking.
- Exporting `.glb` or `.gltf` assets for Godot 4 or troubleshooting import/shading artifacts.
- Auditing existing Blender scripts for geometric errors, Z-fighting, or VRAM budget compliance.

## Steps

### 1. Enforce CAD-Level Geometric Precision

- Define all key dimensions in meters (`1 BU = 1 m`) inside a single top-level `SPECS` dictionary so every sub-part derives its coordinates from shared anchor points rather than hardcoded offsets.
- Apply all transforms (`Scale = (1, 1, 1)`) after mesh construction so modifiers, bevels, and Godot physics/collisions behave predictably.
- Place `Origin` intentionally: at the pivot axis for moving parts (doors, levers, wheels) or at the bottom-center for static props and structures.
- Maintain a 1-2 mm clearance gap between overlapping surface panels (placards, trim, decals) to prevent Z-fighting at medium and far camera distances.
- Clean geometry at the end of mesh generation: run `bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0001)`, recalculate outward normals (`recalc_face_normals`), and remove interior unseen faces.

### 2. Apply Hard-Surface Shading and Silhouette Discipline

- Never leave razor-sharp 90-degree edges on hard-surface objects; add a `Bevel` (2-3 segments, 2-8 mm width scaled to object size) so edges catch specular highlights naturally.
- Use `Bevel` (1-2 segments) combined with the `WeightedNormal` modifier (`keep_sharp=True`) on flat technical surfaces to achieve high-poly reflection quality without inflating triangle counts.
- Structure detail across three tiers: Primary (exact silhouette and real-world proportions first), Secondary (real geometry for structural features like ribs, handles, seals, and frames), and Tertiary (micro-wear like scratches, rust, and grime driven by PBR textures rather than dense geometry).

### 3. Build Physically Grounded PBR Materials and Baking

- Prioritize Roughness variation over flat color: blend subtle noise, edge wear (via `Bevel` or `Ambient Occlusion` + `ColorRamp`), and crevice dirt so reflections break up realistically.
- Keep Base Color (Albedo) within physically plausible bounds (`0.03` to `0.85` linear luminance) to avoid crushing shadows or blowing out highlights in Godot's tone mapper.
- For hero assets, bake High-Poly detail onto a clean Low-Poly mesh using OpenGL (`Y+`) Normal Maps, Ambient Occlusion, and Curvature maps.
- Maintain consistent Texel Density across UV islands and set bake padding (`margin`) to 8-16 px to avoid mipmap seam bleeding.

### 4. Run Automated Mesh Audit and Multi-Angle Visual Verification

- Include a `mesh_audit(obj, expected_dims=None, max_tris=None)` check at the end of every generation script that prints a summary and raises an assertion error if: bounding box deviates from `SPECS` beyond tolerance (default 2 mm), any `non-manifold` edges or zero-area degenerate faces or unapplied non-unit scale exist, or triangle count exceeds the target budget.
- Verify geometry visually from multiple angles before signing off: render or capture `Front`, `Side`, `Top`, `3/4`, and a `Wireframe` overlay pass under neutral HDRI or MatCap lighting (using `pc-screenshot` when running locally in Blender) to catch floating parts, back-face holes, or shading pinches.

### 5. Export Cleanly to Godot 4

- Export as binary glTF 2.0 (`.glb`) with `export_apply=True` (apply modifiers), `+Y Up` orientation, and embedded or cleanly linked textures.
- Pack textures into ORM format (`R = Occlusion`, `G = Roughness`, `B = Metallic`) to minimize VRAM footprint and shader texture samplers.
- Size textures to fit an 8 GB VRAM budget: `2K` for hero/first-person assets (cockpits, panels, key vehicles), `1K` or `512` for secondary and background props.
- Use Godot naming suffixes where appropriate (`-colonly` for simplified collision meshes, `-noimp` for helper empties/guides).

## Gotchas

- **Encoding on Windows local runs:** Always write Blender Python scripts in strict UTF-8 (`encoding='utf-8'`) and run sequentially when editing shared local directories.
- **DirectX vs OpenGL Normal Maps:** Godot 4 expects OpenGL (`Y+`) normal maps; flipped green channels invert bevel highlights.
- **Modifiers before transform apply:** Applying `Bevel` or `WeightedNormal` while object scale is non-uniform stretches bevel widths unevenly across axes; always apply scale first.
- **Blind single-view checks:** Never declare a procedural model finished based on code inspection or a single viewport angle; always run `mesh_audit` and inspect multiple angles.
