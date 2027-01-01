---
name: godot-lighting-atmosphere
description: Configures realistic 3D lighting, shadows, AgX tonemapping, layered fog, global illumination, and dynamic weather/time-of-day atmosphere in Godot 4 (Forward+). Use whenever setting up or improving WorldEnvironment, DirectionalLight3D, sky shaders, Volumetric Fog, FogVolume, SDFGI, VoxelGI, ReflectionProbe, SSAO, or day/dusk/night readability.
---
# godot-lighting-atmosphere

Transforms flat default Godot 4 lighting into cohesive, atmospheric 3D scenes by replacing work-light defaults with AgX tonemapping, temperature-contrasted sky/sun lighting, layered aerial and volumetric fog, and multi-time-of-day visual verification.

## When to Use

- Replacing Godot's default Linear tonemapper and flat preview lighting with production lighting.
- Tuning `WorldEnvironment`, `DirectionalLight3D`, sky shaders, shadow cascades, and contact shadows.
- Setting up aerial perspective fog, localized `Volumetric Fog` (`FogVolume`), or `Glow/Bloom`.
- Balancing `SDFGI`, `VoxelGI`, `SSAO`, or `ReflectionProbe` for exterior scenes and interiors/cabins.
- Designing or debugging dynamic time-of-day (day, dusk, night) and weather transitions.

## Steps

### 1. Replace Default Work Lights and Linear Tonemapping

- Switch `Environment.tonemap_mode` from `Linear` to `AgX` so bright highlights (snow, sunlit metal, headlights) roll off smoothly instead of clipping into flat patches; recalibrate `tonemap_exposure` and contrast immediately after switching.
- Avoid a flat midday overhead sun (`60 deg` zenith) and plain grey sky: angle `DirectionalLight3D` lower for strong form-defining shadows and give the sun a realistic color temperature.
- Set `Ambient Light -> Source = Sky` so shadow sides naturally pick up cool sky tones against warm direct sunlight.

### 2. Layer Atmospheric Depth Without Turning the Scene Into Soup

- **Distant haze:** Enable standard `Fog` with `Aerial Perspective = 1.0` and `Sky Affect = 0.0` so far terrain fades smoothly into the sky color without dulling the sky dome itself.
- **Localized volumetric rays:** Enable `Volumetric Fog` with global base `density = 0` (or very low) and place `FogVolume` nodes with `height_falloff` where light shafts, low ground mist, or headlight beams should catch the air.
- **Controlled Glow/Bloom:** Set glow threshold high enough that only true emissive sources (headlights, signals, windows, instrument lamps) bloom, never sunlit snow or bright walls.

### 3. Ground Objects with GI, Shadows, and Reflections

- Tune `DirectionalLight3D` shadow cascades, `shadow_bias`, and `shadow_normal_bias` to eliminate shadow acne and peter-panning without degrading shadow crispness.
- Enable `SSAO` subtly for contact shadows where objects meet the ground or interior surfaces.
- Pair exterior `SDFGI` (or `VoxelGI`) with interior `ReflectionProbe` nodes so enclosed spaces (cockpits, rooms, buildings) have accurate metallic reflections and readable dark interiors.

### 4. Verify Across Lighting Regimes

- Calibrate switches and relative ratios rather than copying magic numbers blindly across different scenes.
- Visually inspect screenshots across at least 2-3 lighting states (bright day, dusk/overcast, night) before sign-off: confirm bright surfaces retain shading detail, dark shadows are not crushed pitch-black, and interior instruments remain legible at night.

## Gotchas

- **Leaving Linear tonemapper active:** No amount of light tweaking fixes clipped highlights under `Linear`; always switch to `AgX` first, then tune light energy.
- **Global dense Volumetric Fog:** Raising global volumetric density washes out distant readability and wastes GPU time; prefer aerial fog plus targeted `FogVolume` layers.
- **Silent quality downgrades:** Never silently disable shadows, GI, or fog for FPS; follow `perf-optimizer` Tier B rules and ask the user before making visual trade-offs.
