# Hit Feedback System — Implementation Brief

## Scope

Seven deliverables that make combat feel impactful:

1. **EventBus** — `src/autoloads/event_bus.gd` (planned autoload, first implementation)
2. **GameManager** — `src/autoloads/game_manager.gd` (planned autoload: game state, pause, restart, hitstop, kill tracking)
3. **CameraShaker** — `src/player/camera_shaker.gd` (trauma-based screen shake)
4. **Hit VFX** — `src/effects/hit_effect.tscn` (placeholder hit particles)
5. **Death VFX** — `src/effects/death_effect.tscn` (placeholder death splat)
6. **Player damage overlay** — CanvasLayer + ColorRect on player (red flash, ready but untriggered)
7. **Modifications** to weapon, enemies, player scene to wire everything together

---

## Signal Flow

```
Weapon._deal_damage() hits an enemy
├── Direct: enemy.apply_knockback(direction, force)
├── Direct: health.take_damage(damage)
│   └── HealthComponent emits health_changed
│       └── EnemyBase._on_health_changed
│           ├── Damage flash (Sprite3D modulate tween)
│           └── Spawn hit_effect.tscn
├── Broadcast: EventBus.enemy_hit.emit(enemy, damage, position)
│   ├── CameraShaker → add trauma (small)
│   └── GameManager → apply hitstop (short)
└── Local: attack_hit.emit(target, damage) [existing]

HealthComponent emits died (on lethal damage)
└── EnemyBase._on_health_died
    ├── Broadcast: EventBus.enemy_killed.emit(enemy, data, position)
    │   ├── CameraShaker → add trauma (large)
    │   ├── GameManager → apply hitstop (long, overrides hit hitstop)
    │   └── GameManager → increment kill count + score
    ├── Spawn death_effect.tscn
    └── Local: enemy_died.emit(data) [existing]

Player takes damage (future — player has no HurtboxComponent yet)
└── EventBus.player_hit.emit(damage, source_position) [nothing emits this yet]
    ├── CameraShaker → add trauma (medium)
    └── DamageFlash → red screen flash
```

---

## Files to Create

| File | Layer | Purpose |
|---|---|---|
| `src/autoloads/event_bus.gd` | Manager | Global signal hub — combat events (expandable) |
| `src/autoloads/game_manager.gd` | Manager | Game state, pause, restart, hitstop, kill/score tracking |
| `src/player/camera_shaker.gd` | — | Trauma-based screen shake on ShakeHolder node |
| `src/effects/hit_effect.tscn` | — | Placeholder hit particles (GPUParticles3D, auto-cleanup) |
| `src/effects/death_effect.tscn` | — | Placeholder death splat particles (GPUParticles3D, auto-cleanup) |
| `src/effects/vfx_effect.gd` | — | Shared script for one-shot VFX scenes (emit + queue_free) |

## Files to Modify

| File | Change |
|---|---|
| `project.godot` | Register EventBus + GameManager autoloads, add `pause` input action |
| `src/player/player.tscn` | Insert ShakeHolder between Head and Camera3D, add DamageOverlay CanvasLayer |
| `src/player/player.gd` | Update camera @onready path (line 36), remove R-key restart (lines 55-57) |
| `src/resources/weapon_data.gd` | Add `knockback_force` export |
| `data/weapons/sandal.tres` | Set `knockback_force = 5.0` |
| `src/weapons/sandal_weapon.gd` | Add EventBus emit + knockback in `_deal_damage()`, update `camera_path` inspector value |
| `src/enemies/enemy_base.gd` | Add knockback, damage flash, VFX spawning, EventBus.enemy_killed emit |

---

## 1. EventBus (`src/autoloads/event_bus.gd`)

The planned global signal relay from `Agent Files/CLAUDE.md`. This is a minimal first implementation — future briefs add signals as needed.

```gdscript
extends Node
```

No `class_name` — accessed by autoload name `EventBus`.

**Signals:**

```gdscript
## Combat
signal enemy_hit(enemy: Node3D, damage: int, hit_position: Vector3)
signal enemy_killed(enemy: Node3D, enemy_data: EnemyData, death_position: Vector3)
signal player_hit(damage: int, source_position: Vector3)
```

No logic. No lifecycle methods. Pure signal hub. ~8 lines total.

---

## 2. GameManager (`src/autoloads/game_manager.gd`)

The planned game orchestration autoload from `Agent Files/CLAUDE.md`. Full MVP implementation: game state machine, pause, scene restart (moved from player.gd), hitstop, kill tracking, and score.

```gdscript
extends Node
```

No `class_name` — accessed by autoload name `GameManager`.

### Signals

```gdscript
signal game_state_changed(new_state: int)
signal game_paused(is_paused: bool)
signal game_over_triggered(won: bool)
signal kills_changed(total_kills: int)
signal score_changed(new_score: int)
```

### Enums

```gdscript
enum GameState { PLAYING, PAUSED, GAME_OVER }
```

### @export vars

```gdscript
@export_group("Hitstop")
@export var hitstop_enabled: bool = true
@export var hit_hitstop_duration: float = 0.03
@export var kill_hitstop_duration: float = 0.06
@export var hitstop_time_scale: float = 0.05
```

### Public vars

```gdscript
var state: GameState = GameState.PLAYING
var total_kills: int = 0
var score: int = 0
```

### Private vars

```gdscript
var _hitstop_end_time: float = 0.0
```

### Lifecycle — `_ready()`

```
process_mode = Node.PROCESS_MODE_ALWAYS
EventBus.enemy_hit.connect(_on_enemy_hit)
EventBus.enemy_killed.connect(_on_enemy_killed)
```

`PROCESS_MODE_ALWAYS` ensures GameManager runs during pause AND during hitstop (low time_scale).

### Lifecycle — `_unhandled_input(event)`

```
if event.is_action_pressed("pause"):
    if state == GameState.PLAYING:
        pause_game()
    elif state == GameState.PAUSED:
        resume_game()
```

### Lifecycle — `_physics_process(delta)`

```
# Debug restart (moved from player.gd)
if Input.is_key_pressed(KEY_R):
    restart_scene()
```

### Public Methods

**`pause_game() -> void`**

```
state = GameState.PAUSED
get_tree().paused = true
Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
game_state_changed.emit(state)
game_paused.emit(true)
```

**`resume_game() -> void`**

```
state = GameState.PLAYING
get_tree().paused = false
Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
game_state_changed.emit(state)
game_paused.emit(false)
```

**`restart_scene() -> void`**

```
state = GameState.PLAYING
total_kills = 0
score = 0
Engine.time_scale = 1.0
get_tree().paused = false
Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
get_tree().reload_current_scene()
```

Cleans up all managed state before reloading. Resets `Engine.time_scale` in case a hitstop was active.

**`trigger_game_over(won: bool) -> void`**

```
if state == GameState.GAME_OVER: return
state = GameState.GAME_OVER
Engine.time_scale = 1.0
Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
game_state_changed.emit(state)
game_over_triggered.emit(won)
```

Nothing triggers this yet — it's ready for when the player can die (future HurtboxComponent + health tracking).

**`apply_hitstop(duration: float, scale: float = -1.0) -> void`**

```
if not hitstop_enabled: return
if scale < 0.0:
    scale = hitstop_time_scale

# If a longer hitstop is already active, keep it
var end_time := Time.get_ticks_msec() / 1000.0 + duration
if end_time <= _hitstop_end_time: return

_hitstop_end_time = end_time
Engine.time_scale = scale
get_tree().create_timer(duration, true, false, true).timeout.connect(_end_hitstop)
```

Uses `ignore_time_scale = true` on the timer so the hitstop counts real seconds, not scaled ones. Overlapping hitstops: a longer duration overrides a shorter one. The timer callback checks `_hitstop_end_time` before restoring, so an earlier timer that fires doesn't cut short a later override.

**`add_score(points: int) -> void`**

```
score += points
score_changed.emit(score)
```

### Private Methods

**`_end_hitstop() -> void`**

```
var now := Time.get_ticks_msec() / 1000.0
if now < _hitstop_end_time:
    return  # a longer hitstop was started after this timer, let it finish
Engine.time_scale = 1.0
```

**`_on_enemy_hit(_enemy: Node3D, _damage: int, _hit_position: Vector3) -> void`**

```
apply_hitstop(hit_hitstop_duration)
```

**`_on_enemy_killed(_enemy: Node3D, data: EnemyData, _death_position: Vector3) -> void`**

```
total_kills += 1
kills_changed.emit(total_kills)
add_score(data.max_health)  # score proportional to enemy HP (simple, tunable)
apply_hitstop(kill_hitstop_duration)
```

Score = enemy max_health is a placeholder formula. Easy to swap for a per-enemy score field on EnemyData later.

### Estimated size: ~110 lines

---

## 3. CameraShaker (`src/player/camera_shaker.gd`)

Script attached to the ShakeHolder Node3D inserted between Head and Camera3D. Uses the trauma model (GDC: "Juicing Your Cameras With Math").

```gdscript
extends Node3D
```

### Constants

None — all tuning is via exports.

### @export vars

```gdscript
@export_group("Trauma")
@export var trauma_decay_rate: float = 3.0

@export_group("Shake Intensity")
@export var max_offset_position: float = 0.03
@export var max_offset_rotation_deg: float = 2.0

@export_group("Shake Behavior")
@export var shake_noise_speed: float = 25.0

@export_group("Trauma Amounts")
@export var hit_trauma: float = 0.15
@export var kill_trauma: float = 0.3
@export var player_damage_trauma: float = 0.4
```

### Private vars

```gdscript
var _trauma: float = 0.0
var _noise_timer: float = 0.0
var _shake_offset_target: Vector3 = Vector3.ZERO
var _shake_rotation_target: Vector3 = Vector3.ZERO
```

### Lifecycle — `_ready()`

```
EventBus.enemy_hit.connect(_on_enemy_hit)
EventBus.enemy_killed.connect(_on_enemy_killed)
EventBus.player_hit.connect(_on_player_hit)
```

### Lifecycle — `_process(delta)`

The shake runs in `_process()` (visual, frame-rate quality). During hitstop, delta is near-zero (time_scale = 0.05), so the shake naturally holds — the impact frame freezes with the shake offset applied. This is desired.

```
1. If _trauma <= 0.0:
       Reset position and rotation to Vector3.ZERO (snap, no lerp — clean exit)
       return

2. Decay trauma:
   _trauma = maxf(_trauma - trauma_decay_rate * delta, 0.0)

3. Calculate intensity (quadratic — small hits gentle, big hits dramatic):
   var intensity := _trauma * _trauma

4. Generate new random target at controlled frequency:
   _noise_timer += delta
   if _noise_timer >= 1.0 / shake_noise_speed:
       _noise_timer = 0.0
       _shake_offset_target = Vector3(
           randf_range(-1.0, 1.0) * max_offset_position,
           randf_range(-1.0, 1.0) * max_offset_position,
           0.0
       )
       var max_rot_rad := deg_to_rad(max_offset_rotation_deg)
       _shake_rotation_target = Vector3(
           randf_range(-1.0, 1.0) * max_rot_rad,
           randf_range(-1.0, 1.0) * max_rot_rad,
           0.0
       )

5. Apply offset scaled by intensity:
   position = _shake_offset_target * intensity
   rotation = _shake_rotation_target * intensity
```

Random targets update at `shake_noise_speed` Hz (default 25), not every frame. This prevents framerate-dependent jitter while keeping the shake punchy.

### Public Methods

**`add_trauma(amount: float) -> void`**

```
_trauma = minf(_trauma + amount, 1.0)
```

### Private Methods

**`_on_enemy_hit(_enemy: Node3D, _damage: int, _hit_position: Vector3) -> void`**

```
add_trauma(hit_trauma)
```

**`_on_enemy_killed(_enemy: Node3D, _data: EnemyData, _death_position: Vector3) -> void`**

```
add_trauma(kill_trauma)
```

**`_on_player_hit(_damage: int, _source_position: Vector3) -> void`**

```
add_trauma(player_damage_trauma)
```

### Estimated size: ~70 lines

---

## 4. Scene Tree Changes to `src/player/player.tscn`

### Insert ShakeHolder

Move Camera3D from being a direct child of Head to being a child of a new ShakeHolder node:

**Before:**
```
Head (Node3D)
├── Camera3D
└── MeleeDetector (ShapeCast3D)
```

**After:**
```
Head (Node3D)
├── ShakeHolder (Node3D)         ← NEW — script: camera_shaker.gd
│   └── Camera3D                 ← MOVED from Head child to ShakeHolder child
└── MeleeDetector (ShapeCast3D)  ← stays under Head (unchanged)
```

**ShakeHolder (Node3D):**
- Script: `src/player/camera_shaker.gd`
- Transform: identity (position 0,0,0 — same as Head)
- The shake offsets ShakeHolder's transform; Camera3D inherits the offset via scene tree hierarchy
- Camera3D's own pitch rotation is unaffected (it's additive)
- MeleeDetector stays under Head (not ShakeHolder) so auto-aim is unaffected by shake

### Add DamageOverlay

Add as a direct child of Player:

```
Player (CharacterBody3D)
├── ...
├── SandalWeapon (CanvasLayer)     ← existing, layer 10
└── DamageOverlay (CanvasLayer)    ← NEW, layer 20
    └── DamageFlash (ColorRect)    ← NEW
```

**DamageOverlay (CanvasLayer):**
- `layer` = 20 (renders above weapon sprite)

**DamageFlash (ColorRect):**
- Anchors: full rect (fill viewport)
- Color: `Color(0.8, 0.0, 0.0, 0.0)` (transparent red — alpha 0 = invisible)
- `mouse_filter` = `MOUSE_FILTER_IGNORE` (don't capture input)

**DamageFlash script** (inline or tiny separate file):

```gdscript
extends ColorRect

func _ready() -> void:
    EventBus.player_hit.connect(_on_player_hit)

func _on_player_hit(_damage: int, _source_position: Vector3) -> void:
    modulate.a = 0.4
    var tween := create_tween()
    tween.tween_property(self, "modulate:a", 0.0, 0.2)
```

~8 lines. Can be a separate script file at `src/player/damage_flash.gd` or embedded. Implementer's call. Nothing emits `player_hit` yet — this is ready infrastructure.

---

## 5. VFX Scenes

### Shared Script (`src/effects/vfx_effect.gd`)

Tiny script reused by both hit and death effects. Starts particles on ready, self-destructs when done.

```gdscript
extends GPUParticles3D

func _ready() -> void:
    emitting = true
    finished.connect(queue_free)
```

### Hit Effect (`src/effects/hit_effect.tscn`)

```
HitEffect (GPUParticles3D)     ← script: vfx_effect.gd
```

| Property | Value | Notes |
|---|---|---|
| `emitting` | `false` | Started by script in _ready |
| `one_shot` | `true` | Single burst |
| `amount` | 6 | Small burst |
| `lifetime` | 0.15 | Brief flash |
| `explosiveness` | 1.0 | All particles emit at once |
| `visibility_aabb` | large enough to not cull | e.g. AABB(-2,-2,-2, 4,4,4) |

**Draw pass 1:** QuadMesh or SphereMesh, small (0.02m), white unshaded material.

**ParticleProcessMaterial:**

| Property | Value |
|---|---|
| `direction` | Vector3(0, 1, 0) |
| `spread` | 180.0 (radial burst) |
| `initial_velocity_min` | 2.0 |
| `initial_velocity_max` | 5.0 |
| `gravity` | Vector3(0, 0, 0) |
| `scale_min` | 0.5 |
| `scale_max` | 1.5 |
| `color` | Color.WHITE |

### Death Effect (`src/effects/death_effect.tscn`)

```
DeathEffect (GPUParticles3D)    ← script: vfx_effect.gd
```

| Property | Value | Notes |
|---|---|---|
| `emitting` | `false` | Started by script in _ready |
| `one_shot` | `true` | |
| `amount` | 12 | Larger burst |
| `lifetime` | 0.3 | Longer splat |
| `explosiveness` | 0.9 | Slight stagger for splat feel |
| `visibility_aabb` | large | |

**Draw pass 1:** QuadMesh or SphereMesh, small (0.03m), red-tinted unshaded material.

**ParticleProcessMaterial:**

| Property | Value |
|---|---|
| `direction` | Vector3(0, 1, 0) |
| `spread` | 180.0 |
| `initial_velocity_min` | 3.0 |
| `initial_velocity_max` | 8.0 |
| `gravity` | Vector3(0, -8, 0) (particles arc downward) |
| `scale_min` | 0.8 |
| `scale_max` | 2.0 |
| `color` | Color(0.85, 0.15, 0.1, 1.0) (cartoony red) |

Both scenes use placeholder meshes/materials — developer provides final art later. The `finished` signal + `queue_free` in `vfx_effect.gd` handles automatic cleanup.

---

## 6. Modifications to `src/player/player.gd`

Two changes:

### Change 1: Update camera path (line 36)

```
Before: @onready var _camera: Camera3D = $Head/Camera3D
After:  @onready var _camera: Camera3D = $Head/ShakeHolder/Camera3D
```

### Change 2: Remove R-key restart (lines 55-57)

Remove from `_physics_process()`:
```gdscript
if Input.is_key_pressed(KEY_R):
    get_tree().reload_current_scene()
    return
```

This logic moves to GameManager. The player script no longer handles scene restart.

---

## 7. Modification to `src/resources/weapon_data.gd`

Add one export:

```gdscript
@export var knockback_force: float = 5.0
```

Full file after change:

```gdscript
class_name WeaponData
extends Resource

## @export vars
@export var display_name: StringName = &""
@export var damage: int = 10
@export var attack_speed: float = 2.5
@export var swing_arc_degrees: float = 60.0
@export var knockback_force: float = 5.0
```

Update `data/weapons/sandal.tres` to set `knockback_force = 5.0` (light push — sandal is fast, not heavy).

---

## 8. Modifications to `src/weapons/sandal_weapon.gd`

### Change 1: Update camera_path inspector value

In `player.tscn`, update the SandalWeapon node's `camera_path` export from `../Head/Camera3D` to `../Head/ShakeHolder/Camera3D`. No code change — inspector/scene property only.

`melee_detector_path` stays as `../Head/MeleeDetector` (MeleeDetector is still directly under Head).

### Change 2: Add EventBus emit + knockback in `_deal_damage()`

Replace the hit loop body (inside the `if dot >= threshold:` block, lines 160-164) with:

```gdscript
if dot >= threshold:
    var health := collider.get_node_or_null("HealthComponent") as HealthComponent
    if health != null and not health.is_dead():
        health.take_damage(weapon_data.damage)
        hit_count += 1
        attack_hit.emit(collider, weapon_data.damage)
        EventBus.enemy_hit.emit(collider, weapon_data.damage, collider.global_position)
        if collider.has_method("apply_knockback"):
            var kb_dir := dir_to
            kb_dir.y = 0.0
            if kb_dir != Vector3.ZERO:
                kb_dir = kb_dir.normalized()
            (collider as Node3D).apply_knockback(kb_dir, weapon_data.knockback_force)
```

Changes from current code:
- Added `EventBus.enemy_hit.emit(...)` line after `attack_hit.emit`
- Added knockback block (4 lines): computes horizontal direction from player to enemy, calls `apply_knockback` via duck-typing (`has_method` — no type reference to EnemyBase)

Knockback direction is always horizontal (y zeroed) regardless of whether the swing was overhead/diagonal. This keeps enemies grounded/at hover height rather than launching them vertically.

---

## 9. Modifications to `src/enemies/enemy_base.gd`

This is the largest modification — adds knockback, damage flash, VFX spawning, and EventBus integration to the shared enemy base class. Current file is 48 lines; expected ~95 lines after changes.

### New Constants

```gdscript
const HIT_EFFECT: PackedScene = preload("res://src/effects/hit_effect.tscn")
const DEATH_EFFECT: PackedScene = preload("res://src/effects/death_effect.tscn")
const FLASH_COLOR: Color = Color(3.0, 3.0, 3.0, 1.0)
const FLASH_DURATION: float = 0.1
```

`FLASH_COLOR` uses 3.0 multiplier — modulate multiplies with texture color, so values > 1.0 create a bright white flash. The exact brightness is tunable.

### New Private vars

```gdscript
var _flash_tween: Tween = null
var _knockback_velocity: Vector3 = Vector3.ZERO
```

### Modified `_ready()`

Add `health_changed` connection:

```gdscript
func _ready() -> void:
    _player = get_tree().get_first_node_in_group("player")
    _setup_from_data()
    $HealthComponent.died.connect(_on_health_died)
    $HealthComponent.health_changed.connect(_on_health_changed)
```

### New: `_on_health_changed`

```gdscript
func _on_health_changed(_current: int, _max_hp: int) -> void:
    _flash_damage()
    _spawn_effect(HIT_EFFECT)
```

Fires on every `take_damage()` call. Enemies don't heal in MVP, so this is safe. On the killing blow, both `health_changed` AND `died` fire — the hit flash plays, then death VFX spawns. Both effects stacking on a kill is intentional (extra emphasis).

### Modified `_on_health_died()`

Add EventBus broadcast:

```gdscript
func _on_health_died() -> void:
    enemy_died.emit(enemy_data)
    EventBus.enemy_killed.emit(self, enemy_data, global_position)
    _die()
```

### Modified `_die()`

Add death VFX:

```gdscript
func _die() -> void:
    set_physics_process(false)
    _spawn_effect(DEATH_EFFECT)
    get_tree().create_timer(0.3).timeout.connect(queue_free)
```

### New: `apply_knockback(direction: Vector3, force: float) -> void`

```gdscript
func apply_knockback(direction: Vector3, force: float) -> void:
    _knockback_velocity = direction * force
```

Stores knockback as a velocity vector. The subclass applies it in `_physics_process()`. This is a one-shot impulse — the knockback velocity is consumed by `move_and_slide()` in the next physics frame.

**How subclasses use it:** In `_physics_process()`, the subclass adds `_knockback_velocity` to its calculated velocity before `move_and_slide()`, then decays it:

```gdscript
# In subclass _physics_process (after calculating velocity from state machine):
velocity += _knockback_velocity
_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
move_and_slide()
```

The `lerp` decay means knockback fades over ~200ms rather than cutting off instantly. The decay rate (10.0) is fast enough to not disrupt enemy AI significantly.

**Why on EnemyBase, not in `_physics_process` directly:** EnemyBase does not override `_physics_process` — each enemy type has its own. The base class provides the storage and public method; the subclass applies the velocity. This avoids EnemyBase managing physics that differ per enemy type (flying vs grounded).

### New: `_flash_damage() -> void`

```gdscript
func _flash_damage() -> void:
    var sprite := get_node_or_null("Sprite3D")
    if sprite == null:
        return
    if _flash_tween != null:
        _flash_tween.kill()
    sprite.modulate = FLASH_COLOR
    _flash_tween = create_tween()
    _flash_tween.tween_property(sprite, "modulate", Color.WHITE, FLASH_DURATION)
```

Uses known-name convention for "Sprite3D" (established by mosquito scene tree). `get_node_or_null` handles enemies with different visual node names — they override this method. Kills any existing tween first so rapid hits restart the flash cleanly.

### New: `_spawn_effect(scene: PackedScene) -> void`

```gdscript
func _spawn_effect(scene: PackedScene) -> void:
    var effect := scene.instantiate()
    get_tree().current_scene.add_child(effect)
    effect.global_position = global_position
```

Adds the effect to the current scene (not as a child of the enemy), so it outlives `queue_free`. Sets `global_position` AFTER `add_child` (required for global transforms to work).

---

## 10. Modification to `src/enemies/mosquito/mosquito.gd`

Add knockback velocity application in `_physics_process()`. Insert just before `move_and_slide()` (current line 66):

```gdscript
# Before move_and_slide():
velocity += _knockback_velocity
_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
move_and_slide()
```

This is 2 new lines replacing the existing `move_and_slide()` call. The knockback applies to all states (IDLE, CHASE, ATTACK) — getting hit always pushes the mosquito regardless of what it's doing.

---

## 11. Input Actions (add to `project.godot`)

| Action | Binding | Notes |
|---|---|---|
| `pause` | Escape | New — toggles pause via GameManager |

The `attack_primary` and `attack_alt` actions already exist.

---

## 12. Autoload Registration (`project.godot`)

Add to the `[autoload]` section:

```ini
[autoload]

EventBus="*res://src/autoloads/event_bus.gd"
GameManager="*res://src/autoloads/game_manager.gd"
```

**Load order matters:** EventBus must be listed before GameManager (GameManager connects to EventBus signals in `_ready()`). Godot loads autoloads in the order they appear in project.godot.

---

## Dependencies

This brief assumes these are already implemented:

| System | File | What's Used |
|---|---|---|
| Player controller | `src/player/player.gd` | Camera3D path, `_physics_process` R-key removal |
| Player scene | `src/player/player.tscn` | Head/Camera3D hierarchy, SandalWeapon node |
| Sandal weapon | `src/weapons/sandal_weapon.gd` | `_deal_damage()`, `attack_hit`/`attack_missed` signals |
| WeaponData | `src/resources/weapon_data.gd` | Export vars for knockback_force addition |
| HealthComponent | `src/components/health_component.gd` | `health_changed`, `died` signals |
| EnemyBase | `src/enemies/enemy_base.gd` | `_die()`, `_on_health_died()`, `_ready()` |
| Mosquito | `src/enemies/mosquito/mosquito.gd` | `_physics_process()`, `$Sprite3D` |

---

## What This Brief Does NOT Add

| Future System | Relationship | Why Not Now |
|---|---|---|
| Player HurtboxComponent | Would emit `EventBus.player_hit` on damage | Player can't take damage yet — separate brief |
| Audio (SFX) | Would connect to EventBus for hit/kill/whiff sounds | Separate audio brief — call sites are documented above |
| Pause menu UI | Would listen to `GameManager.game_paused` | HUD brief |
| Game over screen | Would listen to `GameManager.game_over_triggered` | HUD brief |
| Wave management | Would live on GameManager, track waves/spawning | Wave spawner brief |
| Score display | Would listen to `GameManager.score_changed` | HUD brief |
| Flow integration | Would connect kills to Flow building | Flow system brief |
| Polish VFX (impact sprites, smear frames) | Would replace placeholder particles | Art pass |
| Knockback per enemy type | Some enemies resist knockback (Croc Mosquito is heavy) | Future enemy briefs can override `apply_knockback` |
| Damage numbers | Floating damage text | Post-MVP |
| EventBus signals beyond combat | Flow, level, item, UI events | Added by future briefs as needed |

---

## Acceptance Criteria

### EventBus
- [ ] `src/autoloads/event_bus.gd` exists, extends Node, no class_name
- [ ] Signals: `enemy_hit(enemy, damage, hit_position)`, `enemy_killed(enemy, enemy_data, death_position)`, `player_hit(damage, source_position)` — all typed
- [ ] Registered in project.godot as autoload named "EventBus"
- [ ] Listed BEFORE GameManager in autoload order

### GameManager
- [ ] `src/autoloads/game_manager.gd` exists, extends Node, no class_name
- [ ] `process_mode = PROCESS_MODE_ALWAYS` set in `_ready()`
- [ ] Registered in project.godot as autoload named "GameManager"

#### Game State
- [ ] `GameState` enum: PLAYING, PAUSED, GAME_OVER
- [ ] `state` public var, starts at PLAYING
- [ ] `game_state_changed` signal emits on every state transition

#### Pause
- [ ] `pause` input action mapped to Escape in project.godot
- [ ] Escape toggles between PLAYING ↔ PAUSED
- [ ] `pause_game()` sets `get_tree().paused = true`, releases mouse
- [ ] `resume_game()` sets `get_tree().paused = false`, captures mouse
- [ ] `game_paused` signal emits with is_paused bool
- [ ] Cannot pause during GAME_OVER

#### Restart
- [ ] R key in `_physics_process` calls `restart_scene()`
- [ ] `restart_scene()` resets kills, score, time_scale, paused state before reloading
- [ ] R-key check REMOVED from `src/player/player.gd` (lines 55-57)

#### Hitstop
- [ ] `apply_hitstop(duration, scale)` sets Engine.time_scale, uses `create_timer` with `ignore_time_scale = true`
- [ ] Longer hitstop overrides shorter one (does not stack or cut short)
- [ ] `_end_hitstop()` checks `_hitstop_end_time` before restoring time_scale
- [ ] `hitstop_enabled` export allows disabling (accessibility)
- [ ] Tunable via exports: `hit_hitstop_duration`, `kill_hitstop_duration`, `hitstop_time_scale`
- [ ] Listens to `EventBus.enemy_hit` → short hitstop
- [ ] Listens to `EventBus.enemy_killed` → longer hitstop (overrides hit hitstop in same frame)

#### Kill Tracking & Score
- [ ] `total_kills` increments on `EventBus.enemy_killed`
- [ ] `kills_changed` signal emits with new total
- [ ] `score` increments on kill (placeholder formula: enemy max_health)
- [ ] `score_changed` signal emits with new score
- [ ] `add_score(points)` public method for future scoring systems

#### Game Over
- [ ] `trigger_game_over(won)` sets state, restores time_scale, releases mouse
- [ ] `game_over_triggered` signal emits with won bool
- [ ] Nothing triggers game over yet (ready for future player death)

### CameraShaker
- [ ] `src/player/camera_shaker.gd` exists, extends Node3D
- [ ] ShakeHolder (Node3D) inserted between Head and Camera3D in `player.tscn`
- [ ] Camera3D is a child of ShakeHolder (not a direct child of Head)
- [ ] MeleeDetector stays under Head (not under ShakeHolder)
- [ ] `player.gd` line 36 updated: `$Head/Camera3D` → `$Head/ShakeHolder/Camera3D`
- [ ] SandalWeapon `camera_path` inspector value updated to `../Head/ShakeHolder/Camera3D`
- [ ] Trauma model: `add_trauma(amount)` adds to `_trauma` (capped at 1.0), decays at `trauma_decay_rate/sec`
- [ ] Shake intensity = trauma² (quadratic)
- [ ] Random offset generated at `shake_noise_speed` Hz (not per-frame)
- [ ] Position offset: up to `max_offset_position` meters
- [ ] Rotation offset: up to `max_offset_rotation_deg` degrees
- [ ] All parameters are exports (tunable in inspector)
- [ ] Listens to EventBus: enemy_hit → hit_trauma, enemy_killed → kill_trauma, player_hit → player_damage_trauma
- [ ] Shake holds during hitstop (uses scaled delta from `_process`)
- [ ] Resets to Vector3.ZERO when trauma reaches 0

### Hit VFX
- [ ] `src/effects/hit_effect.tscn` exists with GPUParticles3D root
- [ ] `src/effects/vfx_effect.gd` exists: starts emitting in `_ready()`, `finished` → `queue_free()`
- [ ] One-shot, 6 particles, 0.15s lifetime, white, radial burst
- [ ] Spawned by EnemyBase on `health_changed` (every damage event)

### Death VFX
- [ ] `src/effects/death_effect.tscn` exists with GPUParticles3D root
- [ ] Reuses `vfx_effect.gd`
- [ ] One-shot, 12 particles, 0.3s lifetime, reddish, radial burst with gravity
- [ ] Spawned by EnemyBase in `_die()` (every death)
- [ ] Added to scene root (outlives the enemy's queue_free)

### Damage Flash (Enemy)
- [ ] EnemyBase sets `$Sprite3D.modulate` to FLASH_COLOR on `health_changed`
- [ ] Tween restores modulate to `Color.WHITE` over FLASH_DURATION (0.1s)
- [ ] Rapid hits restart the flash (existing tween killed before creating new one)
- [ ] `get_node_or_null("Sprite3D")` — graceful if visual node has different name

### Player Damage Flash
- [ ] DamageOverlay (CanvasLayer, layer 20) added to player scene
- [ ] DamageFlash (ColorRect) fills viewport, red, alpha 0 (invisible by default)
- [ ] `mouse_filter = IGNORE`
- [ ] Listens to `EventBus.player_hit` → tween alpha from 0.4 to 0.0 over 0.2s
- [ ] Currently untriggered (nothing emits `player_hit` yet)

### Knockback
- [ ] `apply_knockback(direction, force)` public method on EnemyBase
- [ ] Stores knockback as `_knockback_velocity` vector
- [ ] Mosquito.gd adds `_knockback_velocity` to velocity before `move_and_slide()`
- [ ] Knockback decays via lerp toward Vector3.ZERO at rate 10.0
- [ ] Direction is always horizontal (Y zeroed by caller in sandal_weapon.gd)
- [ ] `knockback_force` export added to WeaponData
- [ ] `data/weapons/sandal.tres` sets knockback_force = 5.0
- [ ] sandal_weapon.gd applies knockback via `has_method` duck-typing (no EnemyBase type reference)

### WeaponData
- [ ] `knockback_force: float` export added to `src/resources/weapon_data.gd`
- [ ] Default value: 5.0

### General
- [ ] No autoloads beyond EventBus and GameManager (both planned in CLAUDE.md)
- [ ] R-key restart removed from player.gd, moved to GameManager
- [ ] All scripts under 400 lines
- [ ] All type hints present
- [ ] No modifications to HealthComponent, HitboxComponent, or HurtboxComponent
- [ ] Placeholder VFX only — developer provides final art

## References

- Architecture: `Agent Files/CLAUDE.md` §Autoload Rules, §Signal vs Direct Call, §Three Layers
- GDD: `docs/gdd.md` §3 (Combat Feel Targets)
- Decisions: D-007 (no precision zone), D-017 (cartoony art), D-022 (ShapeCast3D melee)
- GDC Reference: "Juicing Your Cameras With Math" — trauma model for screen shake
- Game references: ULTRAKILL (hitstop), Hades (hitstop + shake), Doom (screen feedback), Celeste (freeze frames)
- Dependencies: All files listed in §Dependencies table
- Sandal weapon brief: `pipeline/03-ready/sandal-weapon-and-melee-autoaim.md`
- Combat components brief: `pipeline/03-ready/combat-components.md`
