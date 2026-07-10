# Basic Mosquito Enemy — Implementation Brief

## Scope

Four deliverables that together produce the first hittable, killable enemy in the game:

1. **EnemyData resource** — `src/resources/enemy_data.gd` + `data/enemies/mosquito.tres`
2. **Enemy base class** — `src/enemies/enemy_base.gd` (shared by all future enemy types)
3. **Basic Mosquito** — `src/enemies/mosquito/mosquito.gd` + `src/enemies/mosquito/mosquito.tscn`
4. **world.tscn update** — Place one or more mosquito instances for testing

---

## Files to Create

| File | Purpose |
|---|---|
| `src/resources/enemy_data.gd` | EnemyData resource class definition |
| `data/enemies/mosquito.tres` | Mosquito stat values (EnemyData instance) |
| `src/enemies/enemy_base.gd` | Shared base class for all enemies |
| `src/enemies/mosquito/mosquito.gd` | Mosquito-specific behavior (states, flight, sting) |
| `src/enemies/mosquito/mosquito.tscn` | Mosquito scene |

## Files to Modify

| File | Change |
|---|---|
| `world.tscn` | Add mosquito instance(s) for testing |

## Files NOT Modified

| File | Why |
|---|---|
| `project.godot` | No new input actions or autoloads needed |
| `src/player/player.gd` | Player must be in the `"player"` group — set in `player.tscn` node properties, not in code. If not already set by the player brief, add the player node to group `"player"` in `world.tscn` or `player.tscn`. |

---

## 1. EnemyData Resource

### Script (`src/resources/enemy_data.gd`)

```gdscript
class_name EnemyData
extends Resource
```

**Exports:**

```gdscript
@export var display_name: StringName = &""
@export var max_health: int = 10
@export var move_speed: float = 3.0
@export var damage: int = 5
@export var attack_range: float = 1.5
@export var attack_cooldown: float = 1.0
```

No logic — pure data container. No `_init` override needed; default values cover inspector creation.

### Data File (`data/enemies/mosquito.tres`)

Create as an EnemyData resource with these starting values (all tunable):

| Field | Value | Rationale |
|---|---|---|
| `display_name` | `"Mosquito"` | |
| `max_health` | `10` | Dies in 1-2 hits from sandal |
| `move_speed` | `4.0` | Slightly slower than player walk (5.0) |
| `damage` | `5` | Light chip damage per sting |
| `attack_range` | `1.8` | Slightly outside player melee range to force closing distance |
| `attack_cooldown` | `2.0` | Generous gap between stings for MVP |

---

## 2. Enemy Base Class

### Script (`src/enemies/enemy_base.gd`)

```gdscript
class_name EnemyBase
extends CharacterBody3D
```

Not a scene — just a script. Each enemy type creates its own `.tscn` that uses a script extending EnemyBase.

**Signals:**

```gdscript
signal enemy_died(enemy_data: EnemyData)
```

Emitted on death. Wave spawner, Flow system, and scoring will connect to this.

**Exports:**

```gdscript
@export var enemy_data: EnemyData
```

Set per-instance to the appropriate `.tres` file.

**Private vars:**

```gdscript
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _player: Node3D = null
```

**Lifecycle — `_ready()`:**

```
_player = get_tree().get_first_node_in_group("player")
_setup_from_data()
```

Finds player via group `"player"` — never by type. If no player exists (editor testing), `_player` stays null and AI idles.

**Protected methods (overridden by subclasses):**

`_setup_from_data() -> void`

```
Called in _ready() after _player is resolved.
Base implementation: configures HealthComponent max_health from enemy_data.max_health.
Subclasses override to do additional setup (hitbox damage, etc).
```

Finding the HealthComponent: use `$HealthComponent` — the base class expects this node name in the scene tree. This is a known-name convention, not a type reference on the parent.

`_on_health_died() -> void`

```
Called when HealthComponent.died fires.
Base implementation:
    emit enemy_died(enemy_data)
    _die()
```

`_die() -> void`

```
Base implementation:
    set _physics_process to false (stop AI)
    start a brief death delay (Timer or tween, ~0.3s)
    queue_free() after delay
Subclasses override to add death animation/VFX before calling super._die().
```

**Lifecycle — connecting signals:**

In `_ready()`, after `_setup_from_data()`:

```
$HealthComponent.died.connect(_on_health_died)
```

**Utility:**

`_get_direction_to_player() -> Vector3`

```
if _player == null: return Vector3.ZERO
return (_player.global_position - global_position).normalized()
```

`_get_distance_to_player() -> float`

```
if _player == null: return INF
return global_position.distance_to(_player.global_position)
```

---

## 3. Basic Mosquito

### Scene Tree (`src/enemies/mosquito/mosquito.tscn`)

```
Mosquito (CharacterBody3D)                  # script: mosquito.gd (extends EnemyBase)
├── CollisionShape3D (SphereShape3D)        # r=0.4, physics body for world collision
├── Sprite3D                                # billboard, placeholder visual
├── HealthComponent                         # instance of health_component.tscn
├── HurtboxComponent                        # instance of hurtbox_component.tscn
│   └── CollisionShape3D (SphereShape3D)    # r=0.5, slightly larger than body
└── HitboxComponent                         # instance of hitbox_component.tscn
    └── CollisionShape3D (SphereShape3D)    # r=0.6, sting lunge range
```

### Node Configuration

**Mosquito (CharacterBody3D):**
- Script: `src/enemies/mosquito/mosquito.gd`
- `collision_layer` = 3 (enemies)
- `collision_mask` = 1 (world geometry)

**CollisionShape3D:**
- Shape: SphereShape3D, radius = 0.4
- Position: (0, 0, 0) — mosquito origin is center of body (flier, not grounded)

**Sprite3D:**
- `billboard` = `BILLBOARD_ENABLED`
- `texture_filter` = `TEXTURE_FILTER_NEAREST`
- `shaded` = false
- Placeholder texture: Godot icon (`res://icon.svg`) scaled down, or a simple colored placeholder. The Implementation agent can use any visible placeholder — art is swapped later (D-020).
- `pixel_size` = tune so sprite appears small-dog-sized (~0.8-1.0m wide)

**HealthComponent:**
- Instance of `src/components/health_component.tscn`
- `max_health` left at default — overridden by `_setup_from_data()` at runtime from EnemyData

**HurtboxComponent:**
- Instance of `src/components/hurtbox_component.tscn`
- `health_component_path` = `../HealthComponent`
- CollisionShape3D: SphereShape3D, radius = 0.5
- `collision_layer` = 0
- `collision_mask` = 4 (player attacks)
- `monitoring` = true, `monitorable` = true

**HitboxComponent:**
- Instance of `src/components/hitbox_component.tscn`
- `damage` left at default — overridden by `_setup_from_data()` at runtime from EnemyData
- CollisionShape3D: SphereShape3D, radius = 0.6, `disabled` = true
- `collision_layer` = 5 (enemy attacks)
- `collision_mask` = 0
- `monitoring` = false, `monitorable` = true

### Script (`src/enemies/mosquito/mosquito.gd`)

```gdscript
class_name Mosquito
extends EnemyBase
```

**Enums:**

```gdscript
enum State { IDLE, CHASE, ATTACK, DEAD }
```

**Exports:**

```gdscript
@export_group("Flight")
@export var hover_height: float = 2.0
@export var hover_variance: float = 0.3
@export var idle_drift_speed: float = 0.5
@export var idle_drift_radius: float = 2.0

@export_group("Detection")
@export var detection_range: float = 20.0
```

**Private vars:**

```gdscript
var _state: State = State.IDLE
var _attack_timer: float = 0.0
var _hover_offset: float = 0.0
var _idle_drift_target: Vector3 = Vector3.ZERO
```

**@onready vars:**

```gdscript
@onready var _sprite: Sprite3D = $Sprite3D
@onready var _hitbox: HitboxComponent = $HitboxComponent
```

### State Machine (enum + match)

Transitions are handled in `_physics_process()`:

```
match _state:
    State.IDLE:
        _process_idle(delta)
    State.CHASE:
        _process_chase(delta)
    State.ATTACK:
        _process_attack(delta)
    State.DEAD:
        pass  # no processing
```

### State: IDLE

**Behavior:** Hovers in place with slight random drift. Waiting to detect the player.

```
_process_idle(delta):
    Apply hover (see Flight section below)
    Apply slow random drift toward _idle_drift_target
    When close to drift target or timer expires, pick a new random drift target within idle_drift_radius

    Transition check:
        if _player != null AND _get_distance_to_player() < detection_range:
            → CHASE
```

### State: CHASE

**Behavior:** Flies directly toward the player. No pathfinding — straight line.

```
_process_chase(delta):
    Apply hover
    Move toward player at enemy_data.move_speed:
        direction = _get_direction_to_player()
        Zero out Y component (horizontal movement only — hover handles altitude)
        velocity.x = direction.x * enemy_data.move_speed
        velocity.z = direction.z * enemy_data.move_speed

    Transition checks:
        if _get_distance_to_player() <= enemy_data.attack_range:
            → ATTACK
        if _player == null OR _get_distance_to_player() > detection_range * 1.5:
            → IDLE (with hysteresis — lose-detection range larger than gain-detection)
```

### State: ATTACK

**Behavior:** In sting range. Activates hitbox briefly, then waits for cooldown.

```
_process_attack(delta):
    Apply hover
    Face player (horizontal only)

    _attack_timer -= delta
    if _attack_timer <= 0.0:
        Execute sting:
            _hitbox.activate()
            Start a brief timer (~0.2s) for hitbox active duration
            After active duration: _hitbox.deactivate()
            _attack_timer = enemy_data.attack_cooldown

    Transition checks:
        if _get_distance_to_player() > enemy_data.attack_range * 1.3:
            → CHASE (with hysteresis)
```

The sting active window (hitbox enabled duration) should be a small constant (~0.2s) or a private var — not worth exporting. The hitbox activates, lingers briefly, deactivates. This is the damage window.

Use a `Timer` node or `get_tree().create_timer()` for the hitbox active duration. `get_tree().create_timer()` is simpler and doesn't require a scene tree node.

### State: DEAD

**Behavior:** Set by `_die()` override. No processing.

```
_die() -> void:
    _state = State.DEAD
    _hitbox.deactivate()
    super._die()
```

### Flight / Hover System

The mosquito is airborne. It doesn't use gravity-based ground movement. Instead:

```
_apply_hover(delta):
    _hover_offset += delta  # drives sine wave
    var target_y := hover_height + sin(_hover_offset * 2.0) * hover_variance

    Adjust target_y to be relative to ground:
        Cast a RayCast downward from current position (or use a fixed target_y from world origin if ground detection isn't needed for MVP)

    For MVP simplicity: target_y is absolute world Y coordinate, not relative to terrain.

    velocity.y = (target_y - global_position.y) * 5.0
    (Lerp toward target height via velocity — smooth, not instant)
```

**Gravity interaction:** The mosquito does NOT apply standard gravity. It maintains altitude via `_apply_hover()`. The `_gravity` var from EnemyBase is unused by fliers — it exists for future grounded enemies (Crocodile Mosquito).

Override the base class behavior: do NOT call the gravity section in `_physics_process`. The mosquito manages its own Y velocity entirely through hover.

### `_setup_from_data()` Override

```
_setup_from_data():
    if enemy_data == null: return
    $HealthComponent.max_health = enemy_data.max_health
    (reinitialize health to match — call a method or set _current_health)
    _hitbox.damage = enemy_data.damage
```

Note: HealthComponent initializes `_current_health = max_health` in its `_ready()`. If `_setup_from_data()` runs in the parent's `_ready()`, and HealthComponent's `_ready()` runs before the parent's (Godot processes children first), then setting `max_health` after HealthComponent's `_ready()` won't update `_current_health`. 

**Solution:** After setting `max_health`, also call `$HealthComponent.heal($HealthComponent.get_max_health())` to sync current health. Or add a `reset(new_max: int)` method to HealthComponent — implementer's call on which is cleaner. If adding `reset()`, add it to the HealthComponent, not as a mosquito-specific hack.

---

## 4. world.tscn Update

- Add 2-3 Mosquito instances (from `src/enemies/mosquito/mosquito.tscn`) at different positions in the test arena
- Set each instance's `enemy_data` export to `data/enemies/mosquito.tres`
- Position them at hover_height Y, spread around the arena so the player can approach them
- Ensure the Player node is in group `"player"` (if not already set from the player restructure brief)

---

## Dependencies

This brief assumes these are already implemented:

| System | Brief | What's Used |
|---|---|---|
| Player controller | `pipeline/03-ready/player-restructure-and-dash.md` | Player in group `"player"`, CharacterBody3D at known position |
| HealthComponent | `pipeline/03-ready/combat-components.md` | `max_health`, `take_damage()`, `died` signal |
| HitboxComponent | `pipeline/03-ready/combat-components.md` | `damage`, `activate()`, `deactivate()`, `register_hit()` |
| HurtboxComponent | `pipeline/03-ready/combat-components.md` | `health_component_path`, auto-routes damage on overlap |

If the Implementation agent builds this before combat components exist, it should implement the components first.

---

## What This Brief Does NOT Add

| Future System | Relationship | Why Not Now |
|---|---|---|
| Wave spawner | Will instantiate mosquito scenes and connect `enemy_died` | Separate brief |
| EventBus.enemy_killed | Global signal for scoring/Flow | Will be added when EventBus is specced |
| Death VFX / particles | Visual feedback on kill | Hit feedback brief |
| Sound effects | Buzzing, sting sound, death splat | Audio brief |
| Knockback on hit | Mosquito pushed back when struck | Future — requires velocity impulse system |
| EnemyData variations | Different stat presets per difficulty | Post-MVP tuning |

---

## Acceptance Criteria

### EnemyData Resource
- [ ] `src/resources/enemy_data.gd` exists with `class_name EnemyData extends Resource`
- [ ] Exports: `display_name`, `max_health`, `move_speed`, `damage`, `attack_range`, `attack_cooldown` — all typed
- [ ] `data/enemies/mosquito.tres` exists as an EnemyData resource with tuned starting values

### Enemy Base Class
- [ ] `src/enemies/enemy_base.gd` exists with `class_name EnemyBase extends CharacterBody3D`
- [ ] `enemy_data` export (EnemyData)
- [ ] `enemy_died` signal emitted on death with the EnemyData reference
- [ ] Finds player via `get_tree().get_first_node_in_group("player")` — never by type
- [ ] Gracefully handles missing player (AI idles, no crash)
- [ ] `_gravity` reads from ProjectSettings
- [ ] `_die()` stops processing, delays, then `queue_free()`
- [ ] `_setup_from_data()` called in `_ready()` to configure components from EnemyData
- [ ] `_get_direction_to_player()` and `_get_distance_to_player()` utility methods
- [ ] No reference to Player class by type anywhere

### Basic Mosquito
- [ ] `src/enemies/mosquito/mosquito.tscn` exists with scene tree matching spec
- [ ] `src/enemies/mosquito/mosquito.gd` exists with `class_name Mosquito extends EnemyBase`
- [ ] CharacterBody3D: collision_layer=3, collision_mask=1
- [ ] Sprite3D: billboard enabled, texture_filter nearest, visible placeholder
- [ ] HurtboxComponent: collision_mask=4 (player attacks), health_component_path set
- [ ] HitboxComponent: collision_layer=5 (enemy attacks), disabled by default
- [ ] State machine: IDLE, CHASE, ATTACK, DEAD states via enum + match
- [ ] IDLE: hovers with slight drift, transitions to CHASE when player in detection range
- [ ] CHASE: flies directly toward player at move_speed, transitions to ATTACK at attack range
- [ ] ATTACK: activates hitbox briefly, waits cooldown, transitions to CHASE if player moves away
- [ ] DEAD: stops processing, deactivates hitbox
- [ ] Hover system: maintains altitude via velocity.y lerp, sine-wave variance
- [ ] Does NOT apply standard gravity (flier)
- [ ] Detection hysteresis: lose-detection range > gain-detection range (prevents flicker)
- [ ] `_setup_from_data()` configures HealthComponent and HitboxComponent from EnemyData

### Integration
- [ ] Mosquito instances placed in world.tscn with enemy_data set to mosquito.tres
- [ ] Player node is in group "player"
- [ ] Mosquito detects player, chases, and attempts sting attack
- [ ] Mosquito takes damage when player's attack hitbox overlaps its hurtbox
- [ ] Mosquito dies and queue_frees when HP reaches 0
- [ ] All scripts under 400 lines, all type hints present
- [ ] No new autoloads

## References

- Architecture: `Agent Files/CLAUDE.md` §Component Pattern, §Physics Layers, §Resource Pattern, §3D-Specific Rules
- GDD: `docs/gdd.md` §6 Enemies (Mosquito = basic/imp archetype)
- Decisions: D-002 (billboarded sprites), D-003 (enemy archetypes), D-018 (enemies fear player), D-020 (placeholder art)
- Combat components: `pipeline/03-ready/combat-components.md`
- Player controller: `pipeline/03-ready/player-restructure-and-dash.md`
