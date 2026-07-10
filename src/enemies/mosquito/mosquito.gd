class_name Mosquito
extends EnemyBase

## Enums
enum State { IDLE, CHASE, WINDUP, LUNGING, STUNNED, DEAD }

## Constants
const DEATH_SPIRAL_DURATION: float = 0.8
const DEATH_FALL_DISTANCE: float = 3.0
const DEATH_SPIN_SPEED: float = 20.0
const DEATH_SPIRAL_RADIUS: float = 0.5

## @export vars
@export_group("Flight")
@export var hover_height: float = 2.0
@export var hover_variance: float = 0.3
@export var idle_drift_speed: float = 0.5
@export var idle_drift_radius: float = 2.0

@export_group("Detection")
@export var detection_range: float = 20.0
@export var always_aggro: bool = true

@export_group("Attack")
@export var windup_time: float = 0.5
@export var lunge_speed: float = 10.0
@export var lunge_duration: float = 0.3
@export var stun_duration: float = 0.8

@export_group("Separation")
@export var separation_radius: float = 2.0
@export var separation_force: float = 3.0

@export_group("Jitter")
@export var jitter_strength: float = 1.5
@export var jitter_frequency: float = 12.0

## Private vars
var _state: State = State.IDLE
var _attack_timer: float = 0.0
var _state_timer: float = 0.0
var _lunge_target: Vector3 = Vector3.ZERO
var _idle_drift_target: Vector3 = Vector3.ZERO
var _jitter_offset: float = 0.0
var _death_time: float = 0.0
var _death_origin: Vector3 = Vector3.ZERO

## @onready vars
@onready var _sprite: AnimatedSprite3D = $Sprite3D
@onready var _hitbox: HitboxComponent = $HitboxComponent
@onready var _ambient_audio: AudioStreamPlayer3D = $AmbientAudio

## Lifecycle methods
func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	if always_aggro:
		_state = State.CHASE
	_jitter_offset = randf() * TAU
	if enemy_data != null and enemy_data.ambient_sound != null:
		_ambient_audio.stream = enemy_data.ambient_sound
		_ambient_audio.play()


func _physics_process(delta: float) -> void:
	_tick_buff(delta)
	if _attack_timer > 0.0:
		_attack_timer -= delta * _time_factor

	match _state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.WINDUP:
			_process_windup(delta)
		State.LUNGING:
			_process_lunging(delta)
			velocity += _knockback_velocity
			_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
			velocity *= _time_factor
			move_and_slide()
			return
		State.STUNNED:
			_process_stunned(delta)
		State.DEAD:
			_process_death_spiral(delta)
			return

	var jitter := _compute_jitter(delta)
	velocity.x += jitter.x
	velocity.z += jitter.z

	var sep := _compute_separation(separation_radius, separation_force)
	velocity.x += sep.x
	velocity.z += sep.z

	velocity += _knockback_velocity
	_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
	velocity *= _time_factor
	move_and_slide()


## Protected methods
func _setup_from_data() -> void:
	super._setup_from_data()
	if enemy_data == null:
		return
	_hitbox.damage = enemy_data.damage


func _on_health_changed(current: int, max_hp: int) -> void:
	super._on_health_changed(current, max_hp)
	if _state == State.WINDUP or _state == State.LUNGING:
		_enter_stunned()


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


## Private methods
func _process_death_spiral(delta: float) -> void:
	_death_time += delta * _time_factor
	var t := _death_time / DEATH_SPIRAL_DURATION
	if t >= 1.0:
		queue_free()
		return

	var radius := DEATH_SPIRAL_RADIUS * (1.0 - t)
	var angle := _death_time * DEATH_SPIN_SPEED
	global_position.x = _death_origin.x + cos(angle) * radius
	global_position.z = _death_origin.z + sin(angle) * radius
	global_position.y = _death_origin.y - DEATH_FALL_DISTANCE * t * t

	if t > 0.4:
		_sprite.modulate.a = 1.0 - (t - 0.4) / 0.6


func _process_idle(delta: float) -> void:
	_apply_hover(delta, hover_height, hover_variance, 1.5)
	_apply_idle_drift(delta)

	if _player != null and _get_distance_to_player() < detection_range:
		_state = State.CHASE


func _process_chase(delta: float) -> void:
	var base_y := hover_height
	if _player != null:
		base_y = _player.global_position.y + hover_height
	_apply_hover(delta, base_y, hover_variance, 1.5)
	_seek_player_horizontal(enemy_data.move_speed)

	if _get_distance_to_player() <= enemy_data.attack_range and _attack_timer <= 0.0:
		_enter_windup()
	elif not always_aggro:
		if _player == null or _get_distance_to_player() > detection_range * 1.5:
			_state = State.IDLE


func _enter_windup() -> void:
	_state = State.WINDUP
	_state_timer = windup_time
	velocity.x = 0.0
	velocity.z = 0.0


func _process_windup(delta: float) -> void:
	var base_y := hover_height
	if _player != null:
		base_y = _player.global_position.y + hover_height
	_apply_hover(delta, base_y, hover_variance, 1.5)
	_face_player()

	velocity.x = 0.0
	velocity.z = 0.0

	_state_timer -= delta * _time_factor
	var flash_t := fmod(_state_timer * 8.0, 1.0)
	_sprite.modulate = Color.WHITE.lerp(Color.RED, flash_t * 0.5)

	if _state_timer <= 0.0:
		_sprite.modulate = Color.WHITE
		_enter_lunging()


func _enter_lunging() -> void:
	_state = State.LUNGING
	_state_timer = lunge_duration
	if _player != null:
		_lunge_target = _player.global_position + Vector3.UP * 0.9
	else:
		_lunge_target = global_position - global_transform.basis.z * 2.0
	_hitbox.damage = enemy_data.damage
	_hitbox.activate()
	if enemy_data != null and enemy_data.attack_sound != null:
		AudioManager.play_sfx(enemy_data.attack_sound)


func _process_lunging(delta: float) -> void:
	var dir := (_lunge_target - global_position)
	if dir.length_squared() > 0.01:
		dir = dir.normalized()
	velocity = dir * lunge_speed * get_speed_multiplier()

	_state_timer -= delta * _time_factor
	if _state_timer <= 0.0:
		_end_lunge()


func _end_lunge() -> void:
	_state = State.CHASE
	_hitbox.deactivate()
	_attack_timer = enemy_data.attack_cooldown / get_attack_speed_multiplier()


func _enter_stunned() -> void:
	_state = State.STUNNED
	_state_timer = stun_duration
	_hitbox.deactivate()
	_sprite.modulate = Color.WHITE
	velocity.x = 0.0
	velocity.z = 0.0
	EventBus.enemy_parried.emit(self, global_position)


func _process_stunned(delta: float) -> void:
	var base_y := hover_height
	if _player != null:
		base_y = _player.global_position.y + hover_height
	_apply_hover(delta, base_y, hover_variance, 1.5)

	velocity.x = 0.0
	velocity.z = 0.0

	_state_timer -= delta * _time_factor
	if _state_timer <= 0.0:
		_state = State.CHASE
		_attack_timer = enemy_data.attack_cooldown / get_attack_speed_multiplier()


func _apply_idle_drift(_delta: float) -> void:
	if _idle_drift_target == Vector3.ZERO or global_position.distance_to(_idle_drift_target) < 0.5:
		_pick_new_drift_target()
	var drift_dir := (_idle_drift_target - global_position)
	drift_dir.y = 0.0
	if drift_dir != Vector3.ZERO:
		drift_dir = drift_dir.normalized()
	velocity.x = drift_dir.x * idle_drift_speed
	velocity.z = drift_dir.z * idle_drift_speed


func _pick_new_drift_target() -> void:
	var angle := randf() * TAU
	_idle_drift_target = global_position + Vector3(
		cos(angle) * idle_drift_radius,
		0.0,
		sin(angle) * idle_drift_radius
	)


func _compute_jitter(delta: float) -> Vector3:
	_jitter_offset += delta * jitter_frequency
	var right := global_transform.basis.x
	var lateral := sin(_jitter_offset * 1.7) * jitter_strength
	var vertical := cos(_jitter_offset * 1.3) * jitter_strength * 0.5
	return right * lateral + Vector3.UP * vertical
