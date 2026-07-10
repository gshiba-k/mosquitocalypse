# Sandal Weapon + Melee Auto-Aim — Implementation Brief

## Scope

Four deliverables that together produce the player's first weapon and core combat interaction:

1. **WeaponData resource** — `src/resources/weapon_data.gd` + `data/weapons/sandal.tres`
2. **MeleeDetector** — ShapeCast3D node added to player scene for auto-aim + damage queries
3. **SandalWeapon** — `src/weapons/sandal_weapon.gd` + CanvasLayer subtree added to player scene
4. **Input actions** — `attack_primary` (LMB) and `attack_alt` (RMB) added to project.godot

---

## Files to Create

| File | Purpose |
|---|---|
| `src/resources/weapon_data.gd` | WeaponData resource class (Data layer) |
| `data/weapons/sandal.tres` | Sandal stat values (WeaponData instance) |
| `src/weapons/sandal_weapon.gd` | Weapon script — state machine, auto-aim, damage, animation, bob (System layer) |

## Files to Modify

| File | Change |
|---|---|
| `src/player/player.tscn` | Add MeleeDetector (ShapeCast3D) under Head + SandalWeapon (CanvasLayer) subtree under Player |
| `project.godot` | Add `attack_primary` and `attack_alt` input actions |

## Files NOT Modified

| File | Why |
|---|---|
| `src/player/player.gd` | Weapon handles its own input and processing — no player script changes needed |
| `src/components/*.gd` | Combat components unchanged — ShapeCast3D bypasses HitboxComponent/HurtboxComponent for player melee (D-022) |

---

## 1. WeaponData Resource

### Script (`src/resources/weapon_data.gd`)

```gdscript
class_name WeaponData
extends Resource
```

**Exports:**

```gdscript
@export var display_name: StringName = &""
@export var damage: int = 10
@export var attack_speed: float = 2.5
@export var swing_arc_degrees: float = 60.0
```

- `attack_speed` — swings per second. Cooldown between attacks = `1.0 / attack_speed`
- `swing_arc_degrees` — total arc width for the dot-product damage filter (D-023). Half-angle = `swing_arc_degrees / 2.0`

No logic — pure data container.

### Data File (`data/weapons/sandal.tres`)

Create as a WeaponData resource with these starting values:

| Field | Value | Rationale |
|---|---|---|
| `display_name` | `"Sandal"` | |
| `damage` | `10` | Kills basic mosquito in 1 hit (mosquito HP = 10) |
| `attack_speed` | `3.0` | Fast — sandal is the fastest weapon. Cooldown ≈ 0.33s |
| `swing_arc_degrees` | `60.0` | Per D-023: 60° total arc, tunable |

---

## 2. Scene Tree Additions to `src/player/player.tscn`

```
Player (CharacterBody3D)                          # existing
├── CollisionShape3D (CapsuleShape3D)             # existing
├── Head (Node3D)                                 # existing
│   ├── Camera3D                                  # existing
│   └── MeleeDetector (ShapeCast3D)               # NEW
└── SandalWeapon (CanvasLayer)                    # NEW — script: sandal_weapon.gd
    └── WeaponPivot (Node2D)                      # NEW — bob offset applied here
        └── WeaponSprite (AnimatedSprite2D)        # NEW — SpriteFrames with animations
```

### MeleeDetector (ShapeCast3D)

Child of Head. Handles both auto-aim target scanning and damage-frame hit queries.

| Property | Value | Notes |
|---|---|---|
| Shape | SphereShape3D, radius = 3.5 | Detection range. Global per D-024 — same for all weapons |
| `target_position` | `Vector3.ZERO` | Overlap mode — no sweep, pure "what's inside this sphere" |
| `collision_mask` | Layer 3 (enemies) | Detects enemy CharacterBody3D |
| `collide_with_bodies` | `true` | |
| `collide_with_areas` | `false` | |
| `max_results` | 32 | Plenty for horde density |
| `enabled` | `false` | Script calls `force_shapecast_update()` manually — no auto-queries |

**Why layer 3 (CharacterBody3D) instead of HurtboxComponent:** HurtboxComponents have `collision_layer = 0` per the combat-components brief. ShapeCast3D filters by collision mask and cannot detect nodes on layer 0. Detecting the enemy body on layer 3 is reliable — every enemy has a CharacterBody3D. Damage is routed to HealthComponent via known-name convention (`$HealthComponent`), already established in `enemy_base.gd`.

### SandalWeapon (CanvasLayer)

Child of Player. Script: `src/weapons/sandal_weapon.gd`.

| Property | Value |
|---|---|
| `layer` | 10 (renders above default CanvasLayer) |

### WeaponPivot (Node2D)

Child of SandalWeapon. Position set to bottom-center of viewport at runtime. Weapon bob offset is applied to this node's position — keeps the bob math separate from the sprite's local transform.

### WeaponSprite (AnimatedSprite2D)

Child of WeaponPivot. Position `(0, 0)` relative to pivot.

| Property | Value |
|---|---|
| `sprite_frames` | New SpriteFrames resource (see §3) |
| `centered` | `true` |
| `scale` | Tuned at runtime for ~35% screen coverage at idle (D-025) |

---

## 3. SpriteFrames Resource (Placeholder Animations)

Create a SpriteFrames resource assigned to WeaponSprite with these named animations. All use placeholder colored rectangle images — art is swapped later per D-020 and D-026.

| Animation | Frames | FPS | Looping | Notes |
|---|---|---|---|---|
| `idle` | 1 | — | No | Static weapon at rest |
| `swing_horizontal` | 4 | 12 | No | Horizontal swing |
| `swing_overhead` | 4 | 12 | No | Overhead swing |
| `swing_diagonal` | 4 | 12 | No | Diagonal swing |

### Frame Breakdown (all swing animations)

| Frame Index | Phase | Notes |
|---|---|---|
| 0 | Wind-up | Weapon pulls back/up. No damage |
| 1 | Early swing | Weapon moving through arc. No damage |
| 2 | **Active hit** | Maximum arc extent. **DAMAGE FRAME** — triggers ShapeCast3D query |
| 3 | Follow-through | Weapon decelerating. No damage |

At 12 FPS, each frame lasts ~83ms. Total swing animation ≈ 333ms. With sandal's `attack_speed = 3.0` (cooldown = 333ms), the cooldown matches the animation length — the next attack can fire immediately after the swing finishes.

### Placeholder Frame Generation

The implementer should create simple colored rectangle images for each frame. Suggestions:

- **idle:** Light brown rectangle (sandal shape), ~64×128 pixels
- **swing frames:** Same rectangle rotated/offset per frame to suggest the swing direction
- Horizontal: rectangle sweeps left-to-right
- Overhead: rectangle sweeps top-to-bottom
- Diagonal: rectangle sweeps top-left-to-bottom-right

Exact art doesn't matter — these are replaced by developer art. The frames just need to be visually distinct so swing direction is testable.

---

## 4. Input Actions (add to `project.godot`)

| Action | Binding | Notes |
|---|---|---|
| `attack_primary` | Mouse Button 1 (LMB) | Primary melee swing |
| `attack_alt` | Mouse Button 2 (RMB) | Alt-fire (boomerang stub) |

---

## 5. Weapon Script (`src/weapons/sandal_weapon.gd`)

```gdscript
class_name SandalWeapon
extends CanvasLayer
```

### Enums

```gdscript
enum WeaponState { IDLE, SWINGING }
enum SwingDirection { HORIZONTAL, OVERHEAD, DIAGONAL }
enum BobPreset { CLASSIC, FIGURE_8, BOUNCY, MINIMAL }
```

### Constants

```gdscript
const DAMAGE_FRAME: int = 2

const BOB_PARAMS: Dictionary = {
    BobPreset.CLASSIC:  { "freq": 2.0, "amp_x": 3.0, "amp_y": 4.0 },
    BobPreset.FIGURE_8: { "freq": 2.0, "amp_x": 6.0, "amp_y": 4.0 },
    BobPreset.BOUNCY:   { "freq": 3.0, "amp_x": 5.0, "amp_y": 8.0 },
    BobPreset.MINIMAL:  { "freq": 1.5, "amp_x": 1.5, "amp_y": 2.0 },
}

const SWING_ANIM_NAMES: Dictionary = {
    SwingDirection.HORIZONTAL: &"swing_horizontal",
    SwingDirection.OVERHEAD:   &"swing_overhead",
    SwingDirection.DIAGONAL:   &"swing_diagonal",
}
```

### Signals

```gdscript
signal attack_hit(target: Node3D, damage: int)
signal attack_missed
```

Emitted during damage dealing. External systems (audio, VFX, Flow, scoring) connect to these. `attack_hit` fires once per enemy hit. `attack_missed` fires if the damage frame hits zero enemies.

### @export vars

```gdscript
@export var weapon_data: WeaponData

@export_group("Node References")
@export var camera_path: NodePath
@export var melee_detector_path: NodePath

@export_group("Detection")
@export var detection_range: float = 3.5

@export_group("Display")
@export var screen_coverage_idle: float = 0.35
@export var screen_coverage_swing: float = 0.50

@export_group("Weapon Bob")
@export var bob_preset: BobPreset = BobPreset.BOUNCY
```

- `camera_path` — set in inspector to `../Head/Camera3D`
- `melee_detector_path` — set in inspector to `../Head/MeleeDetector`
- `detection_range` — global per D-024. Updates the ShapeCast3D's sphere radius in `_ready()`

### Private vars

```gdscript
var _state: WeaponState = WeaponState.IDLE
var _cooldown_timer: float = 0.0
var _current_target: CharacterBody3D = null
var _swing_direction: SwingDirection = SwingDirection.HORIZONTAL
var _bob_time: float = 0.0
var _base_pivot_position: Vector2 = Vector2.ZERO
```

### @onready vars

```gdscript
@onready var _camera: Camera3D = get_node(camera_path)
@onready var _melee_detector: ShapeCast3D = get_node(melee_detector_path)
@onready var _weapon_pivot: Node2D = $WeaponPivot
@onready var _weapon_sprite: AnimatedSprite2D = $WeaponPivot/WeaponSprite
```

### Lifecycle — `_ready()`

```
1. Configure MeleeDetector sphere radius from detection_range:
   (_melee_detector.shape as SphereShape3D).radius = detection_range

2. Position weapon at bottom-center of viewport:
   _position_weapon_display()
   get_viewport().size_changed.connect(_position_weapon_display)

3. Connect AnimatedSprite2D signals:
   _weapon_sprite.frame_changed.connect(_on_frame_changed)
   _weapon_sprite.animation_finished.connect(_on_animation_finished)

4. Play idle:
   _weapon_sprite.play(&"idle")
```

### Lifecycle — `_physics_process(delta)`

Order of operations:

```
1. Cooldown tick:
   if _cooldown_timer > 0.0:
       _cooldown_timer -= delta

2. Auto-aim scan:
   _update_auto_aim()

3. Attack input:
   if Input.is_action_just_pressed("attack_primary"):
       _try_attack()

4. Alt-fire input:
   if Input.is_action_just_pressed("attack_alt"):
       _alt_fire_stub()
```

### Lifecycle — `_process(delta)`

Weapon bob runs in `_process()` (visual-only, frame-rate independent bob is fine):

```
1. Get player velocity for bob intensity:
   var parent := get_parent()
   var speed: float = 0.0
   if parent is CharacterBody3D:
       speed = (parent as CharacterBody3D).velocity.length()

2. Update bob (only during IDLE):
   if _state == WeaponState.IDLE:
       _update_weapon_bob(delta, speed)
   else:
       _bob_time = 0.0
```

---

## 6. Auto-Aim System

### `_update_auto_aim() -> void`

Called every `_physics_process`. Maintains `_current_target` and `_swing_direction`.

```
1. Query ShapeCast3D:
   _melee_detector.force_shapecast_update()

2. Score all colliders:
   var best_target: CharacterBody3D = null
   var best_score: float = -INF

   for i in _melee_detector.get_collision_count():
       var collider = _melee_detector.get_collider(i)
       if collider is not CharacterBody3D: continue

       # Must be in front hemisphere
       var dir_to := (collider.global_position - _camera.global_position).normalized()
       var forward := -_camera.global_transform.basis.z
       var dot := forward.dot(dir_to)
       if dot <= 0.0: continue

       # Score: higher dot = closer to crosshair center
       # Slight distance bias as tiebreaker (closer wins)
       var distance := _camera.global_position.distance_to(collider.global_position)
       var score := dot - (distance * 0.01)

       if score > best_score:
           best_score = score
           best_target = collider

3. Update target:
   _current_target = best_target

4. Classify swing direction from target position:
   if _current_target != null:
       _swing_direction = _classify_target_direction(_current_target)
   else:
       _swing_direction = SwingDirection.HORIZONTAL  # default whiff
```

### `_classify_target_direction(target: CharacterBody3D) -> SwingDirection`

Determines which swing animation to play based on the target's position relative to the camera.

```
var to_target := target.global_position - _camera.global_position
var forward_flat := Vector3(-_camera.global_transform.basis.z.x, 0.0, -_camera.global_transform.basis.z.z).normalized()
var to_target_flat := Vector3(to_target.x, 0.0, to_target.z).normalized()

# Vertical angle: positive = above camera, negative = below
var vertical_angle_deg := rad_to_deg(asin(clampf(to_target.normalized().y, -1.0, 1.0)))

if vertical_angle_deg > 25.0:
    return SwingDirection.OVERHEAD
elif vertical_angle_deg < -15.0:
    return SwingDirection.DIAGONAL
else:
    return SwingDirection.HORIZONTAL
```

Thresholds (25° above, -15° below) are starting values — tunable through playtesting. Most flying mosquitoes at hover height (2.0m) will be slightly above player eye level (1.6m), producing a mix of HORIZONTAL and OVERHEAD swings.

---

## 7. Attack Flow

### `_try_attack() -> void`

```
if _state != WeaponState.IDLE: return
if _cooldown_timer > 0.0: return

# Select animation from current auto-aim state
var anim_name: StringName = SWING_ANIM_NAMES[_swing_direction]

# Play swing
_weapon_sprite.play(anim_name)
_state = WeaponState.SWINGING
_cooldown_timer = 1.0 / weapon_data.attack_speed
```

### `_on_frame_changed() -> void`

Connected to `AnimatedSprite2D.frame_changed`. Fires on every frame change during animation playback.

```
if _state != WeaponState.SWINGING: return

if _weapon_sprite.frame == DAMAGE_FRAME:
    _deal_damage()
```

### `_deal_damage() -> void`

The core melee hit resolution. Runs once per attack on the damage frame.

```
1. Fresh ShapeCast3D query for current positions:
   _melee_detector.force_shapecast_update()

2. Calculate arc filter threshold:
   var half_angle_rad := deg_to_rad(weapon_data.swing_arc_degrees / 2.0)
   var threshold := cos(half_angle_rad)
   var forward := -_camera.global_transform.basis.z

3. Check all colliders against arc:
   var hit_count: int = 0

   for i in _melee_detector.get_collision_count():
       var collider = _melee_detector.get_collider(i)
       if collider is not CharacterBody3D: continue

       var dir_to := (collider.global_position - _camera.global_position).normalized()
       var dot := forward.dot(dir_to)

       if dot >= threshold:
           # Enemy is within the swing arc — deal damage
           var health := collider.get_node_or_null("HealthComponent") as HealthComponent
           if health != null and not health.is_dead():
               health.take_damage(weapon_data.damage)
               hit_count += 1
               attack_hit.emit(collider, weapon_data.damage)

4. If nothing was hit:
   if hit_count == 0:
       attack_missed.emit()
```

**Damage arc geometry:** Single forward cone centered on camera forward for ALL swing directions (60° total per D-023). Animation direction is cosmetic — it visually matches the target but doesn't change the damage area. This keeps combat arcade-simple per D-007.

**No deduplication needed:** ShapeCast3D runs exactly once per attack on the damage frame. Each enemy appears in the results at most once. No blacklist dictionary required.

### `_on_animation_finished() -> void`

Connected to `AnimatedSprite2D.animation_finished`.

```
if _state == WeaponState.SWINGING:
    _state = WeaponState.IDLE
    _weapon_sprite.play(&"idle")
```

The weapon returns to IDLE when the swing animation finishes. The cooldown timer runs independently — even after returning to IDLE, the next attack won't fire until `_cooldown_timer <= 0.0`.

---

## 8. Weapon Bob

### `_update_weapon_bob(delta: float, speed: float) -> void`

Applies a position offset to WeaponPivot based on player movement speed. Only runs during IDLE state.

```
var params: Dictionary = BOB_PARAMS[bob_preset]
var freq: float = params["freq"]
var amp_x: float = params["amp_x"]
var amp_y: float = params["amp_y"]

# Bob intensity scales with movement speed (0 when still, full at ~5.0)
var intensity := clampf(speed / 5.0, 0.0, 1.0)

_bob_time += delta * freq * intensity

var offset := Vector2.ZERO

match bob_preset:
    BobPreset.CLASSIC:
        # Simple sine wave (Doom-style)
        offset.x = sin(_bob_time) * amp_x * intensity
        offset.y = abs(sin(_bob_time)) * amp_y * intensity

    BobPreset.FIGURE_8:
        # Lissajous figure-8 (Quake-style)
        offset.x = sin(_bob_time) * amp_x * intensity
        offset.y = sin(_bob_time * 2.0) * amp_y * intensity

    BobPreset.BOUNCY:
        # Exaggerated bounce (Pizza Tower-style)
        offset.x = sin(_bob_time) * amp_x * intensity
        offset.y = abs(sin(_bob_time * 1.5)) * amp_y * intensity * 1.5

    BobPreset.MINIMAL:
        # Subtle sway (modern FPS-style)
        offset.x = sin(_bob_time * 0.7) * amp_x * intensity
        offset.y = sin(_bob_time * 1.4) * amp_y * 0.5 * intensity

_weapon_pivot.position = _base_pivot_position + offset
```

When the player is stationary (`speed ≈ 0`), `intensity` drops to zero and the weapon sits at `_base_pivot_position` with no bob.

---

## 9. Weapon Display Positioning

### `_position_weapon_display() -> void`

Called in `_ready()` and on viewport resize. Sets the weapon's resting position at bottom-center of the screen with ~35% coverage (D-025).

```
var vp_size := get_viewport().get_visible_rect().size

# Bottom-center: horizontally centered, vertically at ~70% down
_base_pivot_position = Vector2(vp_size.x / 2.0, vp_size.y * 0.75)
_weapon_pivot.position = _base_pivot_position

# Scale sprite for target screen coverage
# Idle coverage: ~35% of screen height
var target_height := vp_size.y * screen_coverage_idle
var sprite_texture := _weapon_sprite.sprite_frames.get_frame_texture(&"idle", 0)
if sprite_texture:
    var texture_height := float(sprite_texture.get_height())
    if texture_height > 0.0:
        var target_scale := target_height / texture_height
        _weapon_sprite.scale = Vector2(target_scale, target_scale)
```

The sprite scales uniformly to fill the target screen percentage. Placeholder frames should be authored at a reasonable base resolution (e.g., 64×128 pixels) — the scale math handles the rest.

---

## 10. Alt-Fire Stub

### `_alt_fire_stub() -> void`

Placeholder for the sandal's boomerang throw. Implements the input binding so the entry point exists for the future boomerang brief.

```
if _state != WeaponState.IDLE: return
if _cooldown_timer > 0.0: return

push_warning("SandalWeapon: Boomerang throw not yet implemented")
```

The boomerang projectile system is a separate future brief. This stub ensures:
- The `attack_alt` input action is wired up
- The weapon script has the method signature ready
- State/cooldown guards are in place

---

## Dependencies

This brief assumes these are already implemented:

| System | Brief | What's Used |
|---|---|---|
| Player controller | `pipeline/03-ready/player-restructure-and-dash.md` | CharacterBody3D, Head/Camera3D, `velocity` property |
| HealthComponent | `pipeline/03-ready/combat-components.md` | `take_damage()`, `is_dead()` |
| Basic Mosquito | `pipeline/03-ready/basic-mosquito-enemy.md` | CharacterBody3D on layer 3, HealthComponent child |

If the Implementation agent builds this before enemies exist, the auto-aim and damage code will function but find no targets. The weapon animation and bob work independently.

---

## What This Brief Does NOT Add

| Future System | Relationship | Why Not Now |
|---|---|---|
| Boomerang projectile | Will replace `_alt_fire_stub()` | Separate projectile brief |
| Weapon switching / WeaponManager | Will manage active weapon, weapon wheel | Only one weapon exists |
| `weapon_base.gd` | Common base class for all weapons | YAGNI — extract when second weapon is added |
| Crosshair / target highlight UI | Would read `_current_target` for visual feedback | HUD brief |
| Hit VFX / screen shake / audio | Would connect to `attack_hit` / `attack_missed` signals | Hit feedback brief |
| Flow integration | Would connect kills from `attack_hit` to Flow building | Flow system brief |
| Persistent Area3D detection zone | For UI features (target indicators, crosshair color) | Upgrade path per D-022 — add later without rewriting |

---

## Acceptance Criteria

### WeaponData Resource
- [ ] `src/resources/weapon_data.gd` exists with `class_name WeaponData extends Resource`
- [ ] Exports: `display_name` (StringName), `damage` (int), `attack_speed` (float), `swing_arc_degrees` (float) — all typed
- [ ] `data/weapons/sandal.tres` exists as a WeaponData resource with values from §1

### Input Actions
- [ ] `attack_primary` mapped to Mouse Button 1 (LMB) in project.godot
- [ ] `attack_alt` mapped to Mouse Button 2 (RMB) in project.godot

### Scene Tree
- [ ] MeleeDetector (ShapeCast3D) added as child of Head in `player.tscn`
- [ ] MeleeDetector: SphereShape3D, `target_position = Vector3.ZERO`, `collision_mask = layer 3`, `collide_with_bodies = true`, `collide_with_areas = false`, `max_results = 32`, `enabled = false`
- [ ] SandalWeapon (CanvasLayer, layer 10) added as child of Player in `player.tscn`
- [ ] WeaponPivot (Node2D) as child of SandalWeapon
- [ ] WeaponSprite (AnimatedSprite2D) as child of WeaponPivot with SpriteFrames resource

### SpriteFrames
- [ ] Four named animations: `idle`, `swing_horizontal`, `swing_overhead`, `swing_diagonal`
- [ ] Swing animations: 4 frames each at 12 FPS, not looping
- [ ] `idle`: 1 frame, not looping
- [ ] Placeholder colored rectangle frames — visually distinct per swing direction

### Weapon Script
- [ ] `src/weapons/sandal_weapon.gd` exists with `class_name SandalWeapon extends CanvasLayer`
- [ ] All type hints present, follows GDScript file organization
- [ ] `weapon_data` export (WeaponData), `camera_path` and `melee_detector_path` exports (NodePath)
- [ ] `detection_range` export, applied to ShapeCast3D sphere radius in `_ready()`
- [ ] Script is under 400 lines

### Auto-Aim
- [ ] Every `_physics_process`: calls `force_shapecast_update()`, scores colliders by dot-product to camera forward
- [ ] Picks highest-scoring enemy as `_current_target` (highest dot wins, distance tiebreak)
- [ ] Enemies behind the camera (dot ≤ 0) are excluded
- [ ] Target position classified as OVERHEAD / HORIZONTAL / DIAGONAL for animation selection
- [ ] No target → defaults to HORIZONTAL (whiff animation)

### Attack
- [ ] LMB (`attack_primary`) triggers attack when state is IDLE and cooldown expired
- [ ] Correct swing animation plays based on `_swing_direction`
- [ ] On frame 2 (DAMAGE_FRAME): ShapeCast3D re-queries, dot-product arc filter at `swing_arc_degrees`, all enemies in cone take damage
- [ ] Damage routed via `collider.get_node_or_null("HealthComponent").take_damage(weapon_data.damage)`
- [ ] Dead enemies (HealthComponent.is_dead()) are skipped
- [ ] `attack_hit` signal emits per enemy hit, `attack_missed` emits on whiff
- [ ] Animation finishing returns state to IDLE, plays idle animation
- [ ] Cooldown timer prevents next attack until `1.0 / attack_speed` seconds elapsed

### Damage Arc
- [ ] Single forward cone centered on camera forward for all swing directions (D-023: 60° total)
- [ ] Animation direction is cosmetic — does not change damage geometry
- [ ] Dot-product threshold = `cos(deg_to_rad(swing_arc_degrees / 2.0))`

### Weapon Bob
- [ ] Four presets selectable via `bob_preset` export: CLASSIC, FIGURE_8, BOUNCY, MINIMAL
- [ ] Bob intensity scales with player movement speed (0 when still, full at walk speed)
- [ ] Bob runs only during IDLE state, resets to zero during SWINGING
- [ ] Offset applied to WeaponPivot position, not directly to sprite

### Weapon Display
- [ ] Weapon positioned at bottom-center of viewport (~75% down, horizontally centered)
- [ ] Sprite scales for ~35% screen height coverage at idle (D-025)
- [ ] Handles viewport resize (reconnects positioning on `size_changed`)

### Alt-Fire Stub
- [ ] RMB (`attack_alt`) calls `_alt_fire_stub()` with state/cooldown guards
- [ ] Stub logs a warning — does NOT implement the boomerang projectile
- [ ] Entry point ready for future boomerang brief

### General
- [ ] No new autoloads
- [ ] No modifications to player.gd
- [ ] No modifications to combat component scripts
- [ ] Weapon does not reference Player class by type (uses `get_parent()` + `is CharacterBody3D` for velocity)
- [ ] NodePath exports used for Camera3D and ShapeCast3D references
- [ ] All scripts under 400 lines

## References

- Architecture: `Agent Files/CLAUDE.md` §Architecture Rules, §Component Pattern, §Physics Layers, §Auto-Aim System
- GDD: `docs/gdd.md` §3 (Melee Auto-Aim), §4 (Weapons — Sandal)
- Research: `pipeline/01-research/melee-autoaim-and-weapon-display.md` (Option A/C analysis, weapon display approaches)
- Decisions: D-007 (auto-aim, no precision zone), D-021 (CanvasLayer display), D-022 (ShapeCast3D detection), D-023 (60° arc), D-024 (global range), D-025 (screen coverage), D-026 (individual frames), D-027 (bob presets)
- Dependencies: `pipeline/03-ready/player-restructure-and-dash.md`, `pipeline/03-ready/combat-components.md`, `pipeline/03-ready/basic-mosquito-enemy.md`
