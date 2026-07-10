# Player HurtboxComponent Wiring — Implementation Brief

## Scope

Wire the player to receive damage from enemies. Instance the existing HurtboxComponent on the player, gate damage during Time-Stop invulnerability (D-037), emit `EventBus.player_hit` on hit, apply directional knockback, and connect death to a game over sequence with on-screen text + R to restart.

No new components. No modifications to HurtboxComponent or HealthComponent scripts.

## Files to Create/Modify

- `src/player/player.tscn` — add HurtboxComponent instance + GameOverOverlay nodes
- `src/player/player.gd` — hurtbox wiring, knockback, death handler, invulnerability toggle (~25 lines added)
- `src/player/game_over_overlay.gd` — **new file**, game over display (~10 lines)

## Step-by-Step

### 1. Add HurtboxComponent to player.tscn

Instance `src/components/hurtbox_component.tscn` as a child of the Player root node, directly after HealthComponent.

Configure the instanced HurtboxComponent (Area3D):
- **transform:** `Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.9, 0)` — same y-offset as the player's physics CollisionShape3D, centering the capsule on the player body
- **collision_layer:** `0` — hurtboxes are passive receivers, not on any layer
- **collision_mask:** `16` — bit 5 (enemy attacks)
- **monitoring:** `true` (default from .tscn)
- **monitorable:** `true` (default from .tscn)
- **health_component_path:** `NodePath("../HealthComponent")`

Configure the child CollisionShape3D (currently has no shape assigned):
- **shape:** new `CapsuleShape3D` with `radius = 0.5`, `height = 1.8`
- Slightly larger radius than the player's physics capsule (r=0.4) for generous hit detection

### 2. Add GameOverOverlay to player.tscn

Add after the DamageOverlay node:

```
GameOverOverlay (CanvasLayer)
    layer = 25
    process_mode = ALWAYS

└── GameOverContainer (CenterContainer)
        anchors_preset = 15 (full rect)
        anchor_right = 1.0
        anchor_bottom = 1.0
        grow_horizontal = 2
        grow_vertical = 2
        visible = false
        mouse_filter = 2 (IGNORE)
        script = game_over_overlay.gd

    └── VBox (VBoxContainer, alignment = CENTER)

        ├── GameOverLabel (Label)
        │       text = "GAME OVER"
        │       horizontal_alignment = CENTER
        │       theme_override_font_sizes/font_size = 64
        │       theme_override_colors/font_color = Color(0.9, 0.15, 0.15)

        └── RestartLabel (Label)
                text = "Press R to restart"
                horizontal_alignment = CENTER
                theme_override_font_sizes/font_size = 24
                theme_override_colors/font_color = Color(0.8, 0.8, 0.8)
```

### 3. Create src/player/game_over_overlay.gd

```gdscript
extends CenterContainer

## Lifecycle methods
func _ready() -> void:
	visible = false
	GameManager.game_over_triggered.connect(_on_game_over)


## Private methods
func _on_game_over(_won: bool) -> void:
	visible = true
```

R-key restart is already handled by GameManager (`process_mode = ALWAYS`, checks `KEY_R` in `_physics_process`). On scene reload, this node re-instantiates hidden.

### 4. Modify src/player/player.gd

#### 4a. Add exports

After the `@export_group("Dash")` block, add:

```gdscript
@export_group("Knockback")
@export var hit_knockback_force: float = 8.0
@export var knockback_decay: float = 10.0
```

#### 4b. Add private var

In the private vars section:

```gdscript
var _knockback_velocity: Vector3 = Vector3.ZERO
```

#### 4c. Add @onready reference

```gdscript
@onready var _hurtbox_shape: CollisionShape3D = $HurtboxComponent/CollisionShape3D
```

#### 4d. Connect signals in _ready()

Append to end of `_ready()`:

```gdscript
$HurtboxComponent.hurt_received.connect(_on_hurt_received)
$HealthComponent.died.connect(_on_player_died)
```

#### 4e. Add knockback to _physics_process()

After the time-stop velocity scaling block (`if _ts_phase != TimeStopPhase.NONE: velocity *= _time_stop_factor`) and BEFORE `move_and_slide()`, add:

```gdscript
velocity += _knockback_velocity
_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * knockback_decay)
```

#### 4f. Add _on_hurt_received handler

New private method:

```gdscript
func _on_hurt_received(damage: int, hitbox: Area3D) -> void:
	var knockback_dir := (global_position - hitbox.global_position)
	knockback_dir.y = 0.0
	if knockback_dir.length_squared() > 0.001:
		knockback_dir = knockback_dir.normalized()
	else:
		knockback_dir = -_head.transform.basis.z
	_knockback_velocity = knockback_dir * hit_knockback_force
	EventBus.player_hit.emit(damage, hitbox.global_position)
```

The knockback direction is horizontal only, pointing from the attacker toward the player. Fallback pushes backward if positions overlap.

`EventBus.player_hit` triggers all downstream systems automatically: FlowComponent combo reset, DamageFlash red screen, CameraShaker trauma, hurt sound.

#### 4g. Add _on_player_died handler

New private method:

```gdscript
func _on_player_died() -> void:
	set_physics_process(false)
	is_attack_locked = true
	GameManager.trigger_game_over(false)
```

`set_physics_process(false)` stops movement, dash, and input handling. `is_attack_locked = true` prevents the weapon from firing. GameManager sets the GAME_OVER state, releases the mouse cursor, and emits `game_over_triggered` which shows the overlay.

#### 4h. Extend _on_invulnerability_changed

Change from:

```gdscript
func _on_invulnerability_changed(active: bool) -> void:
	is_invulnerable = active
```

To:

```gdscript
func _on_invulnerability_changed(active: bool) -> void:
	is_invulnerable = active
	_hurtbox_shape.disabled = active
```

When `active = true` (Time-Stop), the collision shape is disabled at the physics level — no `area_entered` events fire, no damage is routed, no signals emitted. When Time-Stop ends, the shape re-enables and new attacks register normally. During Time-Stop, enemies are frozen (`time_factor = 0`) so no hitboxes will be active anyway — this is a safety gate.

## Signal Flow

```
Enemy HitboxComponent (layer 5) overlaps Player HurtboxComponent (mask 5)
└── HurtboxComponent._on_area_entered
    ├── HealthComponent.take_damage(damage)
    │   ├── health_changed → HUD HP bar updates
    │   └── (if HP = 0) died → player._on_player_died
    │       ├── set_physics_process(false)
    │       ├── is_attack_locked = true
    │       └── GameManager.trigger_game_over(false)
    │           └── game_over_triggered → GameOverOverlay visible = true
    └── hurt_received → player._on_hurt_received
        ├── Apply knockback velocity (away from source, horizontal)
        └── EventBus.player_hit.emit(damage, source_position)
            ├── FlowComponent → reset combo streak
            ├── DamageFlash → red screen tween (0.4 → 0.0 over 0.2s)
            ├── CameraShaker → add_trauma(0.4)
            └── Player → play hurt_sound
```

On the killing blow: `died` fires first (inside `take_damage`), then `hurt_received` fires. The knockback velocity gets set but `_physics_process` is already disabled, so the player doesn't move. The EventBus signal still fires — the death hit still produces a red flash, camera shake, and hurt sound, which is correct feedback.

## Acceptance Criteria

- [ ] Player takes damage from mosquito sting attacks
- [ ] HealthComponent HP decreases, HUD HP bar updates
- [ ] Red damage flash triggers on hit
- [ ] Camera shake triggers on hit
- [ ] Hurt sound plays on hit
- [ ] Flow combo resets on hit
- [ ] Player is pushed away from the attacking enemy on hit (knockback)
- [ ] Knockback decays smoothly over time (not instant stop)
- [ ] `hit_knockback_force` and `knockback_decay` are tunable in the inspector
- [ ] During Time-Stop, player takes zero damage (hurtbox collision shape disabled)
- [ ] After Time-Stop ends, damage works normally again
- [ ] When HP reaches 0: player freezes, "GAME OVER" text appears centered on screen
- [ ] R key restarts the scene from game over state
- [ ] No modifications to HurtboxComponent or HealthComponent scripts
- [ ] One new file only: `src/player/game_over_overlay.gd` (~10 lines)
- [ ] Type hints on all new parameters, return types, and variables

## Open Questions

**I-frames (post-hit invincibility):** Without i-frames, multiple simultaneous enemy stings deal damage in a single frame. With 5+ mosquitoes in melee range, this can spike damage unfairly. Standard in melee action games (typically 0.3–0.5s). Not in scope here — separate design decision if playtesting reveals damage spikes.

## References

- Decision: D-037 (hard invulnerability block during Time-Stop)
- Existing briefs: `pipeline/03-ready/hit-feedback-system.md` (downstream systems), `pipeline/03-ready/flow-system.md` (combo reset)
- Pattern reference: `src/enemies/enemy_base.gd` lines 22, 42–43, 80–81 (knockback velocity + lerp decay)
