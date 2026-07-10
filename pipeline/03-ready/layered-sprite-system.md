# Layered Sprite System — Implementation Brief

## Scope

Replace the single `Sprite3D` node convention on all enemies with a `SpriteRoot` container holding separate body and wing sprites. Full layered implementation for the mosquito (art exists). Scene structure prep for croc and boomer (SpriteRoot + BodySprite, no wings until art arrives).

## Files to Create/Modify

**New (2):**
- `data/enemies/mosquito_body_frames.tres` — SpriteFrames for body
- `data/enemies/mosquito_wing_frames.tres` — SpriteFrames for wings

**Modified (7):**
- `src/enemies/enemy_base.gd` — refactor `_flash_damage`, `_scale_punch`, add `_get_body_sprite`
- `src/enemies/mosquito/mosquito.tscn` — SpriteRoot + WingSprite + BodySprite
- `src/enemies/mosquito/mosquito.gd` — layered sprite refs, wing speed per state, death spiral
- `src/enemies/croc_mosquito/croc_mosquito.tscn` — SpriteRoot + BodySprite
- `src/enemies/croc_mosquito/croc_mosquito.gd` — update sprite reference
- `src/enemies/boomer_mosquito/boomer_mosquito.tscn` — SpriteRoot + BodySprite
- `src/enemies/boomer_mosquito/boomer_mosquito.gd` — update sprite reference

## Step-by-Step

### 1. Create mosquito SpriteFrames resources

**`data/enemies/mosquito_body_frames.tres`** (SpriteFrames):

| Animation | Frames | Loop | FPS |
|---|---|---|---|
| `idle` | `assets/sprites/player/weapons/mosquito/mosquitos_idle_1.png`, `mosquitos_idle_2.png` | Yes | 4 |
| `attack` | `assets/sprites/player/weapons/mosquito/mosquitos_attack_1.png`, `mosquitos_attack_2.png`, `mosquitos_attack_3.png` | No | 8 |
| `hurt` | `assets/sprites/enemies/Mosquito/mosquitohurt2d.png` | No | 1 |

Hurt is a single frame — same visual for damage flash and death.

**`data/enemies/mosquito_wing_frames.tres`** (SpriteFrames):

| Animation | Frames | Loop | FPS |
|---|---|---|---|
| `flap` | `assets/sprites/player/weapons/mosquito/mosquitos_0000s_0000_wings_1.png`, `mosquitos_0000s_0001_wings_1.png` | Yes | 12 |

### 2. Modify enemy_base.gd

#### 2a. Replace sprite lookup vars

Remove any existing `_sprite` @onready if present (there is none in base — subclasses have their own). Add:

```gdscript
## @onready vars
@onready var _sprite_root: Node3D = get_node_or_null("SpriteRoot")
```

#### 2b. Add helper method

```gdscript
func _get_body_sprite() -> Node3D:
	if _sprite_root != null:
		return _sprite_root.get_node_or_null("BodySprite")
	return get_node_or_null("Sprite3D")
```

#### 2c. Replace _flash_damage (lines 154–171)

Replace entirely:

```gdscript
func _flash_damage() -> void:
	var sprites: Array[Node] = []
	if _sprite_root != null:
		sprites = _sprite_root.get_children()
	else:
		var legacy := get_node_or_null("Sprite3D")
		if legacy != null:
			sprites = [legacy]
	if sprites.is_empty():
		return
	if _flash_tween != null:
		_flash_tween.kill()

	var body := _get_body_sprite()
	if body is AnimatedSprite3D:
		var ab := body as AnimatedSprite3D
		if ab.sprite_frames != null and ab.sprite_frames.has_animation(&"hurt"):
			ab.play(&"hurt")

	_flash_tween = create_tween()
	for s: Node in sprites:
		if s is Sprite3D or s is AnimatedSprite3D:
			s.modulate = FLASH_COLOR
			_flash_tween.parallel().tween_property(s, "modulate", Color.WHITE, FLASH_DURATION)

	if body is AnimatedSprite3D:
		var ab := body as AnimatedSprite3D
		if ab.sprite_frames != null and ab.sprite_frames.has_animation(&"idle"):
			_flash_tween.tween_callback(ab.play.bind(&"idle"))
```

Key changes vs current:
- Iterates ALL sprite children for modulate flash (wings + body)
- Uses `parallel()` so all sprites flash simultaneously
- "hurt"/"idle" animation swap targets BodySprite only
- Legacy fallback if SpriteRoot doesn't exist

#### 2d. Replace _scale_punch (lines 174–183)

Replace entirely:

```gdscript
func _scale_punch() -> void:
	var target: Node3D = _sprite_root
	if target == null:
		target = get_node_or_null("Sprite3D") as Node3D
	if target == null:
		return
	if _scale_tween != null:
		_scale_tween.kill()
	target.scale = Vector3(1.3, 1.3, 1.3)
	_scale_tween = create_tween()
	var tw := _scale_tween.tween_property(target, "scale", Vector3.ONE, 0.15)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
```

Targets `SpriteRoot` — transform propagation scales all children automatically. No iteration needed.

### 3. Update mosquito.tscn

Remove the existing `Sprite3D` (AnimatedSprite3D) node. Replace with:

```
SpriteRoot (Node3D)
├── WingSprite (AnimatedSprite3D)
│       billboard = 1 (BILLBOARD_ENABLED)
│       texture_filter = 0 (NEAREST)
│       pixel_size = 0.007
│       sorting_offset = 0.01
│       sprite_frames = mosquito_wing_frames.tres
│       animation = &"flap"
│       autoplay = &"flap"
│       transform: position.y = 0.3 (wings near top of body — tune visually)
│
└── BodySprite (AnimatedSprite3D)
        billboard = 1 (BILLBOARD_ENABLED)
        texture_filter = 0 (NEAREST)
        pixel_size = 0.007
        sorting_offset = 0.0
        sprite_frames = mosquito_body_frames.tres
        animation = &"idle"
        autoplay = &"idle"
```

Wing child is listed FIRST (drawn behind due to sorting_offset). Body is listed second.

The SpriteRoot itself has no transform offset — positioned at enemy origin like the old Sprite3D.

### 4. Update mosquito.gd

#### 4a. Replace @onready sprite ref

Change:
```gdscript
@onready var _sprite: AnimatedSprite3D = $Sprite3D
```

To:
```gdscript
@onready var _body_sprite: AnimatedSprite3D = $SpriteRoot/BodySprite
@onready var _wing_sprite: AnimatedSprite3D = $SpriteRoot/WingSprite
```

#### 4b. Add wing speed exports

After the Jitter export group:

```gdscript
@export_group("Wing Flap")
@export var wing_idle_speed: float = 0.5
@export var wing_chase_speed: float = 1.5
@export var wing_attack_speed: float = 2.0
```

#### 4c. Set wing speed in state handlers

In `_process_idle`:
```gdscript
_wing_sprite.speed_scale = wing_idle_speed
```

In `_process_chase`:
```gdscript
_wing_sprite.speed_scale = wing_chase_speed
```

In `_process_attack`:
```gdscript
_wing_sprite.speed_scale = wing_attack_speed
```

One line each, at the top of the method.

#### 4d. Play body attack animation during sting

In `_execute_sting()`, after `_hitbox.activate()`:
```gdscript
_body_sprite.play(&"attack")
```

Add a callback to return to idle when the attack timer-based deactivate fires. Append after the existing `create_timer` line:

```gdscript
get_tree().create_timer(STING_DURATION).timeout.connect(func() -> void:
	_body_sprite.play(&"idle")
)
```

Or merge with the existing timer callback (the one that calls `_hitbox.deactivate`). Implementation agent's call — both work.

#### 4e. Update _die()

Change from:
```gdscript
func _die() -> void:
	_state = State.DEAD
	_hitbox.deactivate()
	_ambient_audio.stop()
	_spawn_effect(DEATH_EFFECT)
	_sprite.play(&"hurt")
	if _flash_tween != null:
		_flash_tween.kill()
	_sprite.modulate = Color.WHITE
	_death_origin = global_position
	_death_time = 0.0
	$CollisionShape3D.disabled = true
```

To:
```gdscript
func _die() -> void:
	_state = State.DEAD
	_hitbox.deactivate()
	_ambient_audio.stop()
	_spawn_effect(DEATH_EFFECT)
	_body_sprite.play(&"hurt")
	_wing_sprite.stop()
	if _flash_tween != null:
		_flash_tween.kill()
	_body_sprite.modulate = Color.WHITE
	_wing_sprite.modulate = Color.WHITE
	_death_origin = global_position
	_death_time = 0.0
	$CollisionShape3D.disabled = true
```

Changes: `_sprite` → `_body_sprite` everywhere, added `_wing_sprite.stop()`, reset both modulates.

#### 4f. Update death spiral fade

In `_process_death_spiral`, change:
```gdscript
if t > 0.4:
	_sprite.modulate.a = 1.0 - (t - 0.4) / 0.6
```

To:
```gdscript
if t > 0.4:
	var alpha := 1.0 - (t - 0.4) / 0.6
	_body_sprite.modulate.a = alpha
	_wing_sprite.modulate.a = alpha
```

### 5. Update croc_mosquito.tscn

Remove existing `Sprite3D` (Sprite3D) node. Replace with:

```
SpriteRoot (Node3D)
└── BodySprite (Sprite3D)
        billboard = 1 (BILLBOARD_ENABLED)
        texture_filter = 0 (NEAREST)
```

No WingSprite — added when croc art arrives. No SpriteFrames — the runtime placeholder generation still applies.

### 6. Update croc_mosquito.gd

#### 6a. Replace @onready sprite ref

Change:
```gdscript
@onready var _sprite: Sprite3D = $Sprite3D
```

To:
```gdscript
@onready var _body_sprite: Sprite3D = $SpriteRoot/BodySprite
```

#### 6b. Update all _sprite references

Replace `_sprite` → `_body_sprite` throughout the file:

- `_ready()`: `_sprite.texture`, `_sprite.pixel_size` → `_body_sprite.texture`, `_body_sprite.pixel_size`
- `_process_charge_windup()`: `_sprite.modulate` → `_body_sprite.modulate` (two occurrences — the lerp flash and the reset to WHITE)

### 7. Update boomer_mosquito.tscn

Remove existing `Sprite3D` (Sprite3D) node. Replace with:

```
SpriteRoot (Node3D)
└── BodySprite (Sprite3D)
        billboard = 1 (BILLBOARD_ENABLED)
        texture_filter = 0 (NEAREST)
```

No WingSprite — added when boomer art arrives.

### 8. Update boomer_mosquito.gd

#### 8a. Replace @onready sprite ref

Change:
```gdscript
@onready var _sprite: Sprite3D = $Sprite3D
```

To:
```gdscript
@onready var _body_sprite: Sprite3D = $SpriteRoot/BodySprite
```

#### 8b. Update all _sprite references

Replace `_sprite` → `_body_sprite` throughout the file:

- `_ready()`: `_sprite.texture`, `_sprite.pixel_size` → `_body_sprite.texture`, `_body_sprite.pixel_size`
- `_process_exploding()`: `_sprite.scale` → `_body_sprite.scale`

**Note for boomer:** The exploding pulse currently scales `_sprite` directly. With SpriteRoot, the `_scale_punch` in enemy_base uses SpriteRoot, but this custom pulse effect targets BodySprite specifically (not via enemy_base). This is correct — the pulse is boomer-specific behavior. If boomer later gets wings, the pulse should apply to `_sprite_root` instead so both pulse together. But for now (no wings), targeting BodySprite is fine.

## Signal Flow

No new signals. Existing flow unchanged:

```
Enemy hit → HealthComponent.health_changed
└── enemy_base._on_health_changed
    ├── _flash_damage() → modulate ALL SpriteRoot children, play "hurt" on BodySprite
    └── _scale_punch() → scale SpriteRoot (propagates to all children)

Enemy killed → HealthComponent.died
└── enemy_base._on_health_died → _die()
    └── (per-enemy override)
        ├── BodySprite.play("hurt")
        ├── WingSprite.stop()
        └── Both fade together during death animation
```

## Acceptance Criteria

### Mosquito (full layered)
- [ ] Wings and body are separate AnimatedSprite3D nodes under SpriteRoot
- [ ] Wings flap continuously on a loop (`autoplay = "flap"`)
- [ ] Wings render behind the body (no flickering at any camera angle)
- [ ] Wings positioned near the top of the body (Y offset, tunable in inspector)
- [ ] Wing flap speed changes by state: slow idle, fast chase, faster attack
- [ ] Wings stop on death (`.stop()`)
- [ ] Body plays "idle" by default, "attack" during sting, "hurt" on damage/death
- [ ] Damage flash modulates BOTH body and wings white simultaneously
- [ ] Scale punch scales BOTH body and wings (via SpriteRoot transform)
- [ ] Death spiral fades BOTH body and wings together
- [ ] pixel_size and texture_filter match across body and wings

### Croc + Boomer (scene prep)
- [ ] SpriteRoot + BodySprite structure in place
- [ ] Placeholder runtime texture generation works on BodySprite
- [ ] Charge windup flash (croc) works on BodySprite
- [ ] Exploding pulse (boomer) works on BodySprite
- [ ] No WingSprite nodes yet — ready to add when art arrives

### enemy_base.gd
- [ ] `_flash_damage` affects all SpriteRoot children
- [ ] `_scale_punch` targets SpriteRoot (transform propagation)
- [ ] Legacy `Sprite3D` fallback works if SpriteRoot is absent
- [ ] No new autoloads, no new signals

## Open Questions

**Art file location:** New mosquito sprites are in `assets/sprites/player/weapons/mosquito/` — likely belongs in `assets/sprites/enemies/mosquito/`. Not blocking for this brief; can reorganize later.

**Hurt frame style consistency:** The hurt frame (`mosquitohurt2d.png`) is from the old non-layered art. If it looks inconsistent with the new body sprites, a new hurt frame in the layered style may be needed. The system supports swapping the frame in the SpriteFrames resource without code changes.

**Boomer wing-pulse interaction:** When boomer gets wings, decide whether the fuse pulse should scale BodySprite only or SpriteRoot (both). Currently targets BodySprite directly.

## References

- Spec: `pipeline/02-specs/layered-sprite-system.md`
- Art: `assets/sprites/player/weapons/mosquito/` (body + wing frames), `assets/sprites/enemies/Mosquito/mosquitohurt2d.png` (hurt)
- Pattern reference: enemy_base.gd `_flash_damage` (lines 154–171), `_scale_punch` (lines 174–183)
