class_name SandalWeapon
extends CanvasLayer

## Enums
enum WeaponState { IDLE, SWINGING }
enum SwingDirection { HORIZONTAL, OVERHEAD, DIAGONAL }
enum BobPreset { CLASSIC, FIGURE_8, BOUNCY, MINIMAL }

## Constants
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

## Signals
signal attack_hit(target: Node3D, damage: int)
signal attack_missed

## @export vars
@export var weapon_data: WeaponData

@export_group("Node References")
@export var camera_path: NodePath
@export var melee_detector_path: NodePath

@export_group("Detection")
@export var detection_range: float = 3.5

@export_group("Display")
@export var screen_position_x: float = 0.75
@export var screen_position_y: float = 0.85
@export var weapon_scale: float = 3.0:
	set(value):
		weapon_scale = value
		if is_instance_valid(_weapon_sprite):
			_weapon_sprite.scale = Vector2(weapon_scale, weapon_scale)

@export_group("Weapon Bob")
@export var bob_preset: BobPreset = BobPreset.BOUNCY

## Constants
const RECOIL_STRENGTH: float = 15.0
const RECOIL_DECAY: float = 12.0

## Private vars
var _state: WeaponState = WeaponState.IDLE
var _cooldown_timer: float = 0.0
var _current_target: CharacterBody3D = null
var _swing_direction: SwingDirection = SwingDirection.HORIZONTAL
var _bob_time: float = 0.0
var _base_pivot_position: Vector2 = Vector2.ZERO
var _recoil_offset: Vector2 = Vector2.ZERO

## @onready vars
@onready var _camera: Camera3D = get_node(camera_path)
@onready var _melee_detector: ShapeCast3D = get_node(melee_detector_path)
@onready var _weapon_pivot: Node2D = $WeaponPivot
@onready var _weapon_sprite: AnimatedSprite2D = $WeaponPivot/WeaponSprite
@onready var _reticle: Node2D = $Reticle


## Lifecycle methods
func _ready() -> void:
	(_melee_detector.shape as SphereShape3D).radius = detection_range
	_position_weapon_display()
	get_viewport().size_changed.connect(_position_weapon_display)
	_weapon_sprite.frame_changed.connect(_on_frame_changed)
	_weapon_sprite.animation_finished.connect(_on_animation_finished)
	_weapon_sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	_update_auto_aim()
	if _is_attack_locked():
		return
	if Input.is_action_just_pressed("attack_primary"):
		_try_attack()
	if Input.is_action_just_pressed("attack_alt"):
		_alt_fire_stub()


func _process(delta: float) -> void:
	var parent := get_parent()
	var speed: float = 0.0
	if parent is CharacterBody3D:
		speed = (parent as CharacterBody3D).velocity.length()
	if _state == WeaponState.IDLE:
		_update_weapon_bob(delta, speed)
	else:
		_bob_time = 0.0
	_recoil_offset = _recoil_offset.lerp(Vector2.ZERO, RECOIL_DECAY * delta)
	_weapon_pivot.position += _recoil_offset


## Private methods
func _is_attack_locked() -> bool:
	# Decoupled read of the player's lock flag (no type reference) — set during Time-Stop.
	var parent := get_parent()
	return parent != null and parent.get(&"is_attack_locked") == true


func _update_auto_aim() -> void:
	_melee_detector.force_shapecast_update()
	var best_target: CharacterBody3D = null
	var best_score: float = -INF
	for i: int in _melee_detector.get_collision_count():
		var collider: Object = _melee_detector.get_collider(i)
		if collider is not CharacterBody3D:
			continue
		var body := collider as CharacterBody3D
		var dir_to: Vector3 = (body.global_position - _camera.global_position).normalized()
		var forward: Vector3 = -_camera.global_transform.basis.z
		var dot: float = forward.dot(dir_to)
		if dot <= 0.0:
			continue
		var distance: float = _camera.global_position.distance_to(body.global_position)
		var score: float = dot - (distance * 0.01)
		if score > best_score:
			best_score = score
			best_target = body
	_current_target = best_target
	_swing_direction = _classify_swing_direction()
	_reticle.set(&"target_locked", _current_target != null)
	_reticle.set(&"swing_indicator", int(_swing_direction))


func _classify_swing_direction() -> SwingDirection:
	return SwingDirection.HORIZONTAL


func _try_attack() -> void:
	if _state != WeaponState.IDLE:
		return
	if _cooldown_timer > 0.0:
		return
	var anim_name: StringName = SWING_ANIM_NAMES[_swing_direction]
	_weapon_sprite.play(anim_name)
	_state = WeaponState.SWINGING
	_cooldown_timer = 1.0 / weapon_data.attack_speed
	if weapon_data.swing_sound != null:
		AudioManager.play_sfx(weapon_data.swing_sound)


func _on_frame_changed() -> void:
	if _state != WeaponState.SWINGING:
		return
	if _weapon_sprite.frame == weapon_data.damage_frame:
		_deal_damage()


func _deal_damage() -> void:
	if _current_target == null:
		attack_missed.emit()
		return

	var health := _current_target.get_node_or_null("HealthComponent") as HealthComponent
	if health == null or health.is_dead():
		attack_missed.emit()
		return

	health.take_damage(weapon_data.damage)
	attack_hit.emit(_current_target, weapon_data.damage)
	EventBus.enemy_hit.emit(
		_current_target, weapon_data.damage, _current_target.global_position
	)
	if _current_target.has_method("apply_knockback"):
		var kb_dir := (_current_target.global_position - _camera.global_position)
		kb_dir.y = 0.0
		if kb_dir != Vector3.ZERO:
			kb_dir = kb_dir.normalized()
		_current_target.apply_knockback(kb_dir, weapon_data.knockback_force)

	_recoil_offset = Vector2(0.0, RECOIL_STRENGTH)
	if weapon_data.impact_sound != null:
		AudioManager.play_sfx(weapon_data.impact_sound)


func _on_animation_finished() -> void:
	if _state == WeaponState.SWINGING:
		_state = WeaponState.IDLE
		_weapon_sprite.play(&"idle")


func _update_weapon_bob(delta: float, speed: float) -> void:
	var params: Dictionary = BOB_PARAMS[bob_preset]
	var freq: float = params["freq"]
	var amp_x: float = params["amp_x"]
	var amp_y: float = params["amp_y"]
	var intensity := clampf(speed / 5.0, 0.0, 1.0)
	_bob_time += delta * freq * intensity
	var bob_offset := Vector2.ZERO
	match bob_preset:
		BobPreset.CLASSIC:
			bob_offset.x = sin(_bob_time) * amp_x * intensity
			bob_offset.y = abs(sin(_bob_time)) * amp_y * intensity
		BobPreset.FIGURE_8:
			bob_offset.x = sin(_bob_time) * amp_x * intensity
			bob_offset.y = sin(_bob_time * 2.0) * amp_y * intensity
		BobPreset.BOUNCY:
			bob_offset.x = sin(_bob_time) * amp_x * intensity
			bob_offset.y = abs(sin(_bob_time * 1.5)) * amp_y * intensity * 1.5
		BobPreset.MINIMAL:
			bob_offset.x = sin(_bob_time * 0.7) * amp_x * intensity
			bob_offset.y = sin(_bob_time * 1.4) * amp_y * 0.5 * intensity
	_weapon_pivot.position = _base_pivot_position + bob_offset


func _position_weapon_display() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	_base_pivot_position = Vector2(vp_size.x * screen_position_x, vp_size.y * screen_position_y)
	_weapon_pivot.position = _base_pivot_position
	_weapon_sprite.scale = Vector2(weapon_scale, weapon_scale)


func _alt_fire_stub() -> void:
	if _state != WeaponState.IDLE:
		return
	if _cooldown_timer > 0.0:
		return
	push_warning("SandalWeapon: Boomerang throw not yet implemented")
