# Weapon System + Melee Auto-Aim + Reticle — Handoff

## What Was Built

Complete first-person weapon system with melee auto-aim, reticle with swing preview, weapon bob, and fly swatter art. The player left-clicks to swing; a 60° forward cone deals damage to all enemies inside it. Auto-aim selects the best target by dot-product scoring. Swing direction is determined by camera pitch (player's look angle), previewed in real-time by directional tick marks on the reticle. The reticle dot turns orange when a target is in auto-aim range.

Key post-brief additions (developer-approved):
- **Camera-pitch swing direction** — replaced target-based classification with player-driven look-angle control
- **Reticle with directional tick marks** — previews swing type before the player clicks
- **External SpriteFrames resource** — editable in Godot's animation panel (add/remove frames, adjust timing)
- **Configurable damage frame** — `damage_frame` on WeaponData, not hardcoded
- **Direct weapon scale** — `weapon_scale` export with live setter for inspector tuning

## Files Created/Modified

### Created
- `src/resources/weapon_data.gd` — WeaponData resource: display_name, damage, attack_speed, swing_arc_degrees, damage_frame (9 lines)
- `data/weapons/swatter.tres` — Fly Swatter stats: 10 damage, 3.0 attack_speed, 60° arc, damage_frame 3
- `data/weapons/swatter_frames.tres` — External SpriteFrames resource (editable in Godot editor): idle (1 frame), swing_horizontal (4 frames with real art), swing_overhead/swing_diagonal (placeholder copies of horizontal)
- `data/weapons/sandal.tres` — Sandal stats (preserved for future use)
- `src/weapons/sandal_weapon.gd` — Weapon state machine, auto-aim, damage, animation, bob (215 lines)
- `src/ui/reticle.gd` — Center dot + directional tick marks, color shift on target lock (42 lines)
- `assets/sprites/weapons/sandal/` — 13 placeholder PNGs (tan/blue/red/green colored rectangles, superseded by swatter art)

### Modified
- `src/player/player.tscn` — MeleeDetector (ShapeCast3D under Head), SandalWeapon (CanvasLayer with WeaponPivot/WeaponSprite/Reticle), external SpriteFrames and WeaponData resources, weapon_scale = 0.8
- `project.godot` — Added `attack_primary` (LMB) and `attack_alt` (RMB) input actions

### Not Modified
- `src/player/player.gd` — Weapon handles its own input and processing
- `src/components/*.gd` — ShapeCast3D bypasses hitbox/hurtbox for player melee (D-022)

## How to Test

1. Open the project in Godot and run `world.tscn` (F5)
2. **Reticle:** White center dot with horizontal tick marks (── · ──) at screen center
3. **Target lock:** Walk toward a mosquito — dot turns orange when in auto-aim range (~3.5m)
4. **Swing preview:** Tilt camera up → vertical tick (overhead). Down → diagonal ticks. Level → horizontal ticks
5. **Weapon display:** Fly swatter art at bottom-right of screen (weapon_scale = 0.8)
6. **Weapon bob:** Walk with WASD — weapon bobs. Stand still — stationary
7. **Attack:** Left-click to swing. Animation plays matching the reticle's swing preview
8. **Damage:** On damage frame (frame 3 = impact), all enemies within 60° forward cone take 10 damage. Mosquitoes die in 1 hit
9. **Cooldown:** Rapid clicking caps at ~3 swings per second
10. **Alt-fire:** Right-click logs warning: "SandalWeapon: Boomerang throw not yet implemented"
11. **Viewport resize:** Weapon and reticle reposition correctly

## How to Edit Animations

1. Open `data/weapons/swatter_frames.tres` in the Godot editor (or select WeaponSprite → click SpriteFrames in inspector)
2. The **SpriteFrames panel** opens at the bottom
3. Drag PNGs from the FileSystem dock to add frames
4. Click the clock icon on individual frames to adjust per-frame duration multipliers
5. Change FPS per animation
6. Add overhead/diagonal art when ready (currently using horizontal frames as placeholders)
7. Set `damage_frame` in `data/weapons/swatter.tres` to match which frame should deal damage

## Design Decisions Made During Implementation

### Camera-Pitch Swing Direction
The original brief derived swing direction from the auto-aim target's elevation. Changed to camera pitch (player's look angle) for player agency. Thresholds:

| Camera pitch | Swing |
|---|---|
| Up > 15° | OVERHEAD |
| Down > 20° | DIAGONAL |
| Middle band | HORIZONTAL |

The horizontal band is the widest. Supports Flow State pillar — player develops muscle memory for look-swing-dash rhythm.

### Reticle Design
- Center dot: white default, orange on target lock
- Directional tick marks preview swing type: horizontal dashes (──), vertical tick above (|), diagonal ticks (\\)
- Lives on SandalWeapon's CanvasLayer (layer 10) — consider moving to shared HUD layer later

## Known Limitations

- Swing overhead and diagonal animations use horizontal frames as placeholders — need real art
- No hit VFX, screen shake, or audio feedback — Hit Feedback brief
- No Flow integration — kills don't build Flow yet
- Alt-fire (boomerang) is a stub only — separate projectile brief
- Weapon bob pixel values tuned for ~1152×648 viewport
- Reticle has no outline/shadow — may be hard to see against bright backgrounds

## Integration Notes

- **Signals for other systems:**
  - `SandalWeapon.attack_hit(target: Node3D, damage: int)` — fires per enemy hit; connect for Flow, scoring, hit VFX
  - `SandalWeapon.attack_missed` — fires on whiff; connect for whiff SFX
- **Reticle** (`src/ui/reticle.gd`) exports: `dot_radius`, `tick_length`, `tick_gap`, `line_width`, `color_default`, `color_locked`
- **Weapon tuning** in inspector:
  - `weapon_scale` — direct sprite scale (setter updates live)
  - `screen_position_x` / `screen_position_y` — weapon screen position (0–1 range)
  - `bob_preset` — CLASSIC, FIGURE_8, BOUNCY, MINIMAL
  - `detection_range` — auto-aim sphere radius
- **WeaponData** (`data/weapons/swatter.tres`) — balance tuning: damage, attack_speed, swing_arc_degrees, damage_frame
- **SpriteFrames** (`data/weapons/swatter_frames.tres`) — animation editing: add frames, adjust FPS, per-frame duration
- **Damage routing** uses `body.get_node_or_null("HealthComponent")` — all damageable entities must have a child named `HealthComponent`
- **No weapon switching** — SandalWeapon is the only weapon. WeaponManager brief will add switching
