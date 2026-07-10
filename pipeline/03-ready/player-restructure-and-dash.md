# Player Controller Restructure + Directional Dash — Implementation Brief

## Scope

Two changes shipped as one unit:

1. **Restructure** — Move the prototype `Player.gd` from root into `src/player/` as a proper scene (`player.tscn` + `player.gd`). Replace ConvexPolygonShape3D with CapsuleShape3D. Read gravity from ProjectSettings. Follow GDScript file organization. Update `world.tscn` to instance the new scene.
2. **Directional Dash** — Shift + WASD burst of speed. Ground + air. Flow cost stubbed. No cooldown, no i-frames. Anti-spam via `is_action_just_pressed`.

---

## Files to Create

- `src/player/player.gd` — Player controller script (replaces root `Player.gd`)
- `src/player/player.tscn` — Player scene

## Files to Modify

- `world.tscn` — Remove inline Player node, replace with instance of `src/player/player.tscn`
- `project.godot` — Add input actions: `move_forward`, `move_back`, `move_left`, `move_right`, `dash`

## Files to Delete

- `Player.gd` — Superseded by `src/player/player.gd`

---

## Target Scene Tree (`src/player/player.tscn`)

```
Player (CharacterBody3D)
├── CollisionShape3D (CapsuleShape3D)
└── Head (Node3D)
    └── Camera3D
```

### Node Configuration

**Player (CharacterBody3D)**
- `collision_layer` = 2 (player)
- `collision_mask` = 1 (world geometry)
- Script: `src/player/player.gd`

**CollisionShape3D**
- Shape: `CapsuleShape3D` (height = 1.8, radius = 0.4)
- Transform: position = (0, 0.9, 0) — centers capsule on a player whose origin is at feet

**Head (Node3D)**
- Transform: position = (0, 1.6, 0) — eye height
- Handles yaw rotation (Y-axis) from mouse X input

**Camera3D**
- Transform: position = (0, 0, 0) — sits at Head's origin
- `current` = true
- Handles pitch rotation (X-axis) from mouse Y input

---

## Input Actions (add to `project.godot`)

| Action | Key | Notes |
|---|---|---|
| `move_forward` | W | Replaces default "up" |
| `move_back` | S | Replaces default "down" |
| `move_left` | A | Replaces default "left" |
| `move_right` | D | Replaces default "right" |
| `jump` | Space | Already exists — verify |
| `dash` | Shift (left) | New |

The script must use these action names, not the old `"left"/"right"/"up"/"down"` defaults.

Scene restart (R key) stays as a raw `Input.is_key_pressed(KEY_R)` check — it's debug functionality that will move to GameManager later.

---

## Script Structure (`src/player/player.gd`)

Follow the GDScript file organization from `Agent Files/CLAUDE.md` exactly.

### class_name / extends

```gdscript
class_name Player
extends CharacterBody3D
```

### Signals

```gdscript
signal dashed(direction: Vector3)
```

Emitted when a dash executes. Other systems (audio, VFX, Flow cost) will connect to this.

### Constants

None — all tuning values are exports.

### @export vars

```gdscript
@export_group("Movement")
@export var speed: float = 5.0
@export var jump_velocity: float = 4.5

@export_group("Camera")
@export var mouse_sensitivity: float = 0.002
@export var pitch_min_degrees: float = -80.0
@export var pitch_max_degrees: float = 80.0

@export_group("Head Bob")
@export var bob_frequency: float = 2.0
@export var bob_amplitude: float = 0.08

@export_group("Dash")
@export var dash_speed: float = 15.0
@export var dash_duration: float = 0.15
```

### Private vars

```gdscript
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _bob_time: float = 0.0
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_velocity: Vector3 = Vector3.ZERO
```

### @onready vars

```gdscript
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
```

### Lifecycle — `_ready()`

```gdscript
func _ready() -> void:
    Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
```

### Lifecycle — `_unhandled_input()`

Mouse look — same structure as prototype, using exports for sensitivity and clamp values:

```
On InputEventMouseMotion:
    _head.rotate_y(-event.relative.x * mouse_sensitivity)
    _camera.rotate_x(-event.relative.y * mouse_sensitivity)
    Clamp _camera.rotation.x to [deg_to_rad(pitch_min_degrees), deg_to_rad(pitch_max_degrees)]
```

### Lifecycle — `_physics_process(delta)`

Order of operations:

```
1. Debug restart check (R key → reload scene, early return)

2. Gravity
   if not is_on_floor():
       velocity.y -= _gravity * delta

3. Jump
   if jump just pressed AND is_on_floor():
       velocity.y = jump_velocity

4. Dash input check
   if dash just pressed AND NOT _is_dashing:
       call _start_dash()

5. Horizontal movement
   if _is_dashing:
       velocity.x = _dash_velocity.x
       velocity.z = _dash_velocity.z
       _dash_timer -= delta
       if _dash_timer <= 0.0:
           _is_dashing = false
   else:
       get movement input vector (move_left/move_right/move_forward/move_back)
       transform to world direction via _head.transform.basis
       apply to velocity.x / velocity.z (instant, no acceleration)
       if no input: velocity.x = 0, velocity.z = 0

6. Head bob
   _bob_time += delta * velocity.length() * float(is_on_floor())
   _camera.transform.origin = _calculate_head_bob(_bob_time)

7. move_and_slide()
```

### Private methods

**`_start_dash() -> void`**

```
1. Get movement input vector
2. If input vector is zero: use -_head.transform.basis.z (forward) as direction
   Else: transform input via _head.transform.basis → direction (same as normal movement)
3. Normalize direction, zero out Y component, re-normalize
   (dash is always horizontal — no vertical dash even if looking up/down)
4. _dash_velocity = direction * dash_speed
5. _dash_timer = dash_duration
6. _is_dashing = true
7. Check _can_spend_flow(dash_flow_cost) — stub, see below
8. Emit dashed.emit(direction)
```

**`_can_spend_flow(amount: float) -> bool`**

Stub method. Returns `true` always. The Flow system brief will replace this with a real check when FlowComponent is wired up. Keep the call site in `_start_dash()` so the wiring point is obvious.

```gdscript
func _can_spend_flow(_amount: float) -> bool:
    return true
```

**`_calculate_head_bob(time: float) -> Vector3`**

Preserved from prototype. Returns a `Vector3` position offset for the camera:

```gdscript
func _calculate_head_bob(time: float) -> Vector3:
    var pos := Vector3.ZERO
    pos.y = sin(time * bob_frequency) * bob_amplitude
    pos.x = cos(time * bob_frequency / 2.0) * bob_amplitude
    return pos
```

---

## Updating `world.tscn`

1. Remove the entire inline Player node subtree (CharacterBody3D + MeshInstance3D + CollisionShape3D + Head + Camera3D)
2. Add an instanced scene node pointing to `res://src/player/player.tscn`
3. Set the instance's transform to the same position as the old Player node: `Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -1.89, 10.53, -13.54)` (or a cleaner test position — implementer's call)
4. Verify the world environment, lighting, and CSG geometry remain untouched

---

## What This Brief Does NOT Add

These will be added by future briefs. The scene tree and script must not block them:

| Future System | What It Adds to Player | Why Not Now |
|---|---|---|
| Sandal weapon | `CanvasLayer` → `AnimatedSprite2D` child under Player (D-021) | Separate weapon brief |
| Melee auto-aim | `ShapeCast3D` child under Head/Camera (D-022) | Separate melee brief |
| FlowComponent | `FlowComponent` child node, replaces `_can_spend_flow` stub | Separate Flow brief |
| HurtboxComponent | `Area3D` child for receiving enemy damage | Separate components brief |

None of these require structural changes to what's built here — they attach as children or connect via signals.

---

## Acceptance Criteria

- [ ] `src/player/player.gd` exists with `class_name Player`, all type hints, follows GDScript file organization
- [ ] `src/player/player.tscn` exists with the scene tree specified above
- [ ] `Player.gd` at project root is deleted
- [ ] `world.tscn` instances `player.tscn` instead of defining the player inline
- [ ] Player collision shape is CapsuleShape3D (height=1.8, radius=0.4), not ConvexPolygonShape3D
- [ ] Player collision_layer = 2, collision_mask = 1
- [ ] Gravity reads from `ProjectSettings.get_setting("physics/3d/default_gravity")`
- [ ] WASD movement works using `move_forward`/`move_back`/`move_left`/`move_right` input actions
- [ ] Mouse look works (yaw on Head, pitch on Camera, clamped to exports)
- [ ] Jump works on ground
- [ ] Head bob works while moving on ground
- [ ] Tap Shift + WASD direction → player dashes in that direction
- [ ] Tap Shift with no WASD → player dashes forward (camera facing)
- [ ] Dash works in the air
- [ ] Holding Shift does NOT repeat the dash (anti-spam — `is_action_just_pressed`)
- [ ] Dash is always horizontal (no vertical component even when looking up/down)
- [ ] Gravity applies during dash (no float)
- [ ] Camera look works during dash
- [ ] `_can_spend_flow()` stub exists and returns `true`
- [ ] `dashed` signal emits with the dash direction vector
- [ ] R key still restarts the scene
- [ ] Script is under 400 lines
- [ ] No hardcoded gravity anywhere
- [ ] No new autoloads introduced

## References

- Spec: None (brief is self-contained for this scope)
- Decisions: D-008 (directional dash), D-019 (dash — reposition, Flow cost, anti-spam)
- Research: `pipeline/01-research/melee-autoaim-and-weapon-display.md` (context only — no melee in this brief)
- Architecture: `Agent Files/CLAUDE.md` §Architecture Rules, §GDScript File Organization
