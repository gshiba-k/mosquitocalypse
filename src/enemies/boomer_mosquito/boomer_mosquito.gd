class_name BoomerMosquito
extends EnemyBase

## Enums
enum State { IDLE, REPOSITION, EXPLODING }

## Constants
const BUFF_CLOUD_SCENE: PackedScene = preload("res://src/enemies/boomer_mosquito/buff_cloud.tscn")

## @export vars
@export_group("Flight")
@export var hover_height: float = 2.5
@export var hover_variance: float = 0.4
@export var idle_drift_speed: float = 0.8
@export var idle_drift_radius: float = 3.0

@export_group("Detection")
@export var detection_range: float = 20.0

@export_group("Separation")
@export var separation_radius: float = 2.5
@export var separation_force: float = 2.0

@export_group("Clustering")
@export var cluster_standoff: float = 3.0

@export_group("Buff")
@export var buff_radius: float = 6.0
@export var speed_buff_mult: float = 1.5
@export var attack_buff_mult: float = 1.5
@export var buff_refresh_time: float = 0.2

@export_group("Death")
@export var explode_fuse: float = 2.0
@export var cloud_duration: float = 8.0

## Private vars
var _state: State = State.IDLE
var _fuse_timer: float = 0.0
var _idle_drift_target: Vector3 = Vector3.ZERO

## @onready vars
@onready var _sprite: Sprite3D = $Sprite3D

## Lifecycle methods
func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	if _sprite.texture == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(1.0, 0.5, 0.0))
		_sprite.texture = ImageTexture.create_from_image(img)
		_sprite.pixel_size = 0.15


func _physics_process(delta: float) -> void:
	_tick_buff(delta)

	match _state:
		State.IDLE:
			_process_idle(delta)
		State.REPOSITION:
			_process_reposition(delta)
		State.EXPLODING:
			_process_exploding(delta)
			return

	var sep := _compute_separation(separation_radius, separation_force)
	velocity.x += sep.x
	velocity.z += sep.z

	velocity += _knockback_velocity
	_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
	velocity *= _time_factor
	move_and_slide()


## Protected methods
func _on_health_died() -> void:
	enemy_died.emit(enemy_data)
	EventBus.enemy_killed.emit(self, enemy_data, global_position)
	if enemy_data != null and enemy_data.death_sound != null:
		AudioManager.play_sfx(enemy_data.death_sound)
	_enter_exploding()


func _die() -> void:
	pass


## Private methods
func _process_idle(delta: float) -> void:
	_apply_hover(delta, hover_height, hover_variance)
	_apply_idle_drift(delta)

	if _has_nearby_allies():
		_state = State.REPOSITION


func _process_reposition(delta: float) -> void:
	_apply_hover(delta, hover_height, hover_variance)

	var centroid := _compute_ally_centroid()
	if centroid == Vector3.ZERO:
		_state = State.IDLE
		return

	var to_centroid := centroid - global_position
	to_centroid.y = 0.0
	var dist := to_centroid.length()

	if dist > cluster_standoff:
		var dir := to_centroid.normalized()
		velocity.x = dir.x * enemy_data.move_speed * get_speed_multiplier()
		velocity.z = dir.z * enemy_data.move_speed * get_speed_multiplier()
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not _has_nearby_allies():
		_state = State.IDLE


func _enter_exploding() -> void:
	_state = State.EXPLODING
	_fuse_timer = explode_fuse
	_spawn_effect(DEATH_EFFECT)


func _process_exploding(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, delta * 3.0)
	velocity.z = lerpf(velocity.z, 0.0, delta * 3.0)

	velocity += _knockback_velocity
	_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
	_apply_gravity(delta)
	velocity *= _time_factor
	move_and_slide()

	var pulse := 1.0 + sin(_fuse_timer * 10.0) * 0.15
	_sprite.scale = Vector3(pulse, pulse, pulse)

	_fuse_timer -= delta * _time_factor
	if _fuse_timer <= 0.0:
		_spawn_buff_cloud()
		queue_free()


func _spawn_buff_cloud() -> void:
	var cloud := BUFF_CLOUD_SCENE.instantiate()
	get_tree().current_scene.add_child(cloud)
	cloud.global_position = global_position
	cloud.configure(
		buff_radius, speed_buff_mult, attack_buff_mult, buff_refresh_time, cloud_duration
	)


func _has_nearby_allies() -> bool:
	for other: Node3D in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		if global_position.distance_to(other.global_position) < detection_range:
			return true
	return false


func _compute_ally_centroid() -> Vector3:
	var sum := Vector3.ZERO
	var count: int = 0
	for other: Node3D in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		if global_position.distance_to(other.global_position) < detection_range:
			sum += other.global_position
			count += 1
	if count == 0:
		return Vector3.ZERO
	return sum / float(count)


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
