class_name Player
extends CharacterBody3D

## Signals
signal dashed(direction: Vector3)

## Enums
enum TimeStopPhase { NONE, CHANNELING, CASTING }

## @export vars
@export_group("Movement")
@export var speed: float = 5.0
@export var jump_velocity: float = 6.7

@export_group("Camera")
@export var mouse_sensitivity: float = 0.002
@export var pitch_min_degrees: float = -80.0
@export var pitch_max_degrees: float = 80.0

@export_group("Head Bob")
@export var bob_frequency: float = 2.0
@export var bob_amplitude: float = 0.08
@export var bob_forward_amplitude: float = 0.04
@export var bob_recovery_speed: float = 8.0

@export_group("Dash")
@export var dash_speed: float = 15.0
@export var dash_duration: float = 0.15
@export var dash_flow_cost: float = 10.0

@export_group("Knockback")
@export var hit_knockback_force: float = 8.0
@export var knockback_decay: float = 10.0

@export_group("Audio")
@export var step_sound: AudioStream
@export var jump_sound: AudioStream
@export var hurt_sound: AudioStream

## Public vars
var is_invulnerable: bool = false
var is_attack_locked: bool = false

## Private vars
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _bob_time: float = 0.0
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_velocity: Vector3 = Vector3.ZERO
var _last_step_index: int = 0
var _ts_phase: TimeStopPhase = TimeStopPhase.NONE
var _time_stop_factor: float = 1.0
var _knockback_velocity: Vector3 = Vector3.ZERO

## @onready vars
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/ShakeHolder/Camera3D
@onready var _flow_component: FlowComponent = get_node_or_null("FlowComponent") as FlowComponent
@onready var _hurtbox_shape: CollisionShape3D = $HurtboxComponent/CollisionShape3D

## Lifecycle methods
func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	EventBus.player_hit.connect(_on_player_hit)

	var ts := get_node_or_null("TimeStopSystem")
	if ts != null:
		ts.invulnerability_changed.connect(_on_invulnerability_changed)
		ts.look_pan_requested.connect(_on_time_stop_pan)
		ts.marking_started.connect(_on_ts_marking_started)
		ts.execution_started.connect(_on_ts_execution_started)
		ts.marking_ended.connect(_on_ts_marking_ended)
	EventBus.time_stop_changed.connect(_on_time_stop_factor_changed)

	$HurtboxComponent.hurt_received.connect(_on_hurt_received)
	$HealthComponent.died.connect(_on_player_died)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_head.rotate_y(-event.relative.x * mouse_sensitivity)
		_camera.rotate_x(-event.relative.y * mouse_sensitivity)
		_camera.rotation.x = clampf(
			_camera.rotation.x,
			deg_to_rad(pitch_min_degrees),
			deg_to_rad(pitch_max_degrees)
		)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor() and _ts_phase == TimeStopPhase.NONE:
		velocity.y = jump_velocity
		AudioManager.play_sfx(jump_sound)

	if Input.is_action_just_pressed("dash") and not _is_dashing and _ts_phase == TimeStopPhase.NONE:
		_start_dash()

	if _is_dashing:
		velocity.x = _dash_velocity.x
		velocity.z = _dash_velocity.z
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			_is_dashing = false
	else:
		var input_dir: Vector2 = Input.get_vector(
			"move_left", "move_right", "move_forward", "move_back"
		)
		var direction: Vector3 = (
			_head.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
		).normalized()
		if direction:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0

	if _ts_phase != TimeStopPhase.NONE:
		velocity *= _time_stop_factor

	velocity += _knockback_velocity
	_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * knockback_decay)

	var _is_walking: bool = is_on_floor() and velocity.length() > 0.1
	var bob_target: Vector3
	if _is_walking:
		_bob_time += delta * velocity.length()
		var step_index := int(_bob_time * bob_frequency / PI)
		if step_index != _last_step_index:
			_last_step_index = step_index
			AudioManager.play_sfx(step_sound)
		bob_target = _calculate_head_bob(_bob_time)
	else:
		bob_target = Vector3.ZERO
	_camera.transform.origin = _camera.transform.origin.lerp(
		bob_target, delta * bob_recovery_speed
	)

	move_and_slide()


## Private methods
func _start_dash() -> void:
	if not _can_spend_flow(dash_flow_cost):
		return
	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3
	if input_dir == Vector2.ZERO:
		direction = -_head.transform.basis.z
	else:
		direction = (
			_head.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
		).normalized()
	direction.y = 0.0
	direction = direction.normalized()
	_dash_velocity = direction * dash_speed
	_dash_timer = dash_duration
	_is_dashing = true
	dashed.emit(direction)


func _can_spend_flow(amount: float) -> bool:
	if _flow_component == null:
		return true
	return _flow_component.try_spend(amount)


func _on_player_hit(_damage: int, _source_position: Vector3) -> void:
	AudioManager.play_sfx(hurt_sound)


func _on_hurt_received(damage: int, hitbox: Area3D) -> void:
	var knockback_dir := (global_position - hitbox.global_position)
	knockback_dir.y = 0.0
	if knockback_dir.length_squared() > 0.001:
		knockback_dir = knockback_dir.normalized()
	else:
		knockback_dir = -_head.transform.basis.z
	_knockback_velocity = knockback_dir * hit_knockback_force
	EventBus.player_hit.emit(damage, hitbox.global_position)


func _on_player_died() -> void:
	set_physics_process(false)
	is_attack_locked = true
	GameManager.trigger_game_over(false)


func _on_invulnerability_changed(active: bool) -> void:
	is_invulnerable = active
	_hurtbox_shape.disabled = active


func _on_ts_marking_started() -> void:
	_ts_phase = TimeStopPhase.CHANNELING
	is_attack_locked = true


func _on_ts_execution_started() -> void:
	_ts_phase = TimeStopPhase.CASTING
	is_attack_locked = true


func _on_ts_marking_ended() -> void:
	_ts_phase = TimeStopPhase.NONE
	is_attack_locked = false


func _on_time_stop_factor_changed(factor: float) -> void:
	_time_stop_factor = factor


func _on_time_stop_pan(d: Vector2) -> void:
	_head.rotate_y(d.x)
	_camera.rotate_x(d.y)
	_camera.rotation.x = clampf(
		_camera.rotation.x,
		deg_to_rad(pitch_min_degrees),
		deg_to_rad(pitch_max_degrees)
	)


func _calculate_head_bob(time: float) -> Vector3:
	var pos := Vector3.ZERO
	pos.y = sin(time * bob_frequency) * bob_amplitude
	pos.x = cos(time * bob_frequency / 2.0) * bob_amplitude
	pos.z = cos(time * bob_frequency) * bob_forward_amplitude
	return pos
