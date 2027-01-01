---
name: tactical-ui-graphics
description: Designs and audits crisp, scalable 2D interfaces, HUDs, diegetic/engineering displays, and data-dense tactical screens in Godot 4 and Web UI. Use whenever building or fixing Control layouts, Godot Themes, StyleBoxes, NinePatchRects, font sharpness, UI scaling across resolutions, keyboard focus navigation, or visual hierarchy for data-dense interfaces.
---
# tactical-ui-graphics

Delivers razor-sharp, readable, and resolution-resilient 2D interfaces, HUDs, and tactical/engineering displays by enforcing proper Godot 4 scaling, centralized Theme architecture, strict visual hierarchy, and overflow/state verification.

## When to Use

- Designing or polishing HUDs, tactical C2 maps/panels, engineering displays, or simulator dashboards.
- Fixing blurry text, clipped buttons, broken nine-slice borders, or overlapping panels across aspect ratios.
- Refactoring ad-hoc `Theme Overrides` into clean `.tres` `Theme` resources and `Theme Type Variations`.
- Auditing readability, contrast, semantic color coding, and keyboard/controller focus navigation.

## Steps

### 1. Lock Crisp Scaling and Responsive Layout

- Configure Godot 4 display scaling cleanly: use `Stretch -> Mode = canvas_items` and `Aspect = expand` so text and vector UI render sharply at native DPI instead of stretching pixels.
- Anchor HUD root `Control` nodes to `Full Rect` with `MarginContainer` safe padding; never position core panels with fragile hardcoded pixel coordinates.
- For UI-heavy or tactical screens, use container breakpoints (e.g., switching box orientation or collapsing side panels on viewport resize thresholds) rather than letting uniform scaling waste 4K space or crush narrow windows.

### 2. Centralize Themes and Eliminate Stale Overrides

- Assign one shared `.tres` `Theme` at the common ancestor `Control` and use `Theme Type Variations` (for example, `WarningButton`, `AlertPanel`, `MutedLabel`) for semantic variants.
- Avoid scattering local `Theme Overrides` on individual nodes, which silently break hover, pressed, disabled, and focus states when themes change.
- For framed panels and custom buttons, use `StyleBoxFlat` or `NinePatchRect` / `StyleBoxTexture` with explicit corner patch margins separated from content margins so corners never stretch.

### 3. Enforce Data-Dense Visual Hierarchy and Typography

- Separate critical alerts from routine telemetry through contrast, typography weight, and disciplined semantic color coding (normal, caution/warning, critical/alarm, inactive/disabled) without decorative neon clutter.
- Verify crisp font rendering on high-DPI displays (proper font antialiasing / MSDF where scaled dynamically) and keep tabular/numeric readouts monospaced so live numbers never jitter horizontally.
- Support localization expansion (longer strings in German, French, Slavic languages, etc.): set `Autowrap Mode = Word Smart`, size containers for multi-line growth or `ScrollContainer`, and keep labels as live text rather than baking words into textures.
- Wire full focus navigation (`Focus Mode`, `Focus Next/Previous`, `Focus Neighbor`) with a clearly visible focus `StyleBox` for menus and dialogs.

### 4. Run Multi-Resolution and State Verification

- Test every UI screen in at least two window sizes (standard 16:9 such as 1080p plus a narrow or non-standard window) to confirm zero clipping or overlap.
- Stress-test buttons and panels with the longest actual localized string in the project.
- Verify all five interactive states (`normal`, `hover`, `pressed`, `disabled`, `focus`) visually via screenshots before sign-off.

## Gotchas

- **Stale local hover/normal overrides:** Fixing a shared `.tres` Theme has no effect if a single `normal` or `hover` override remains set on a child `Button`; audit and clear stray overrides first.
- **Jittering live telemetry:** Using a proportional font for rapidly changing speed, pressure, or coordinate counters causes constant horizontal text wobble; use monospace or tabular numerals.
- **Baking text into art:** Hardcoding labels into panel PNGs breaks localization and scales poorly; always separate clean nine-slice art from live `Label` / `RichTextLabel` nodes.
