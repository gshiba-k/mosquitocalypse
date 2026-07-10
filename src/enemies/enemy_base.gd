class_name EnemyBase
extends CharacterBody3D

## Signals
signal enemy_died(data: EnemyData)

## Constants
const HIT_EFFECT: PackedScene = preload("res://src/effects/hit_effect.tscn")
const DEATH_EFFECT: PackedScene = preload("res://src/effects/death_effect.tscn")
const FLASH_COLOR: Color = Color(10.0, 10.0, 10.0, 1.0)
const FLASH_DURATION: float = 0.08

## @export vars
@export var enemy_data: EnemyData

## Private vars
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _player: Node3D = null
var _flash_tween: Tween = null
var _scale_tween: Tween = null
var _knockback_velocity: Vector3 = Vector3.ZERO
var _time_factor: float = 1.0
var _hover_offset: float = 0.0
var _buff_speed_mult: float = 1.0
var _buff_attack_mult: float = 1.0
var _buff_timer: float = 0.0

## Lifecycle methods
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_setup_from_data()
	$HealthComponent.died.connect(_on_health_died)
	$HealthComponent.health_changed.connect(_on_health_changed)

	EventBus.time_stop_changed.connect(_on_time_stop_changed)
	var ts := get_tree().get_first_node_in_group("time_stop")
	if ts != null and ts.has_method("get_current_factor"):
		_time_factor = ts.get_current_factor()


## Public methods
func apply_knockback(direction: Vector3, force: float) -> void:
	_knockback_velocity = direction * force


func apply_buff(speed_mult: float, attack_mult: float, refresh_time: float) -> void:
	_buff_speed_mult = speed_mult
	_buff_attack_mult = attack_mult
	_buff_timer = refresh_time


func get_speed_multiplier() -> float:
	return _buff_speed_mult


func get_attack_speed_multiplier() -> float:
	return _buff_attack_mult


## Protected methods
func _setup_from_data() -> void:
	if enemy_data == null:
		return
	$HealthComponent.reset(enemy_data.max_health)


func _on_time_stop_changed(factor: float) -> void:
	_time_factor = factor


func _on_health_changed(_current: int, _max_hp: int) -> void:
	_flash_damage()
	_scale_punch()
	_spawn_effect(HIT_EFFECT)
	if enemy_data != null and enemy_data.hurt_sound != null:
		AudioManager.play_sfx(enemy_data.hurt_sound)


func _on_health_died() -> void:
	enemy_died.emit(enemy_data)
	EventBus.enemy_killed.emit(self, enemy_data, global_position)
	if enemy_data != null and enemy_data.death_sound != null:
		AudioManager.play_sfx(enemy_data.death_sound)
	_die()


func _die() -> void:
	set_physics_process(false)
	_spawn_effect(DEATH_EFFECT)
	get_tree().create_timer(0.3).timeout.connect(queue_free)


func _get_direction_to_player() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	return (_player.global_position - global_position).normalized()


func _get_distance_to_player() -> float:
	if _player == null:
		return INF
	return global_position.distance_to(_player.global_position)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta


func _apply_hover(delta: float, base_y: float, variance: float, lerp_speed: float = 5.0) -> void:
	_hover_offset += delta
	var target_y := base_y + sin(_hover_offset * 2.0) * variance
	velocity.y = (target_y - global_position.y) * lerp_speed


func _seek_player_horizontal(speed: float) -> void:
	var direction := _get_direction_to_player()
	direction.y = 0.0
	if direction != Vector3.ZERO:
		direction = direction.normalized()
	velocity.x = direction.x * speed * get_speed_multiplier()
	velocity.z = direction.z * speed * get_speed_multiplier()


func _compute_separation(radius: float, force: float) -> Vector3:
	var sep := Vector3.ZERO
	for other: Node3D in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		var dist := global_position.distance_to(other.global_position)
		if dist < radius and dist > 0.01:
			var away := (global_position - other.global_position).normalized()
			sep += away * (1.0 - dist / radius)
	return sep * force


func _face_player() -> void:
	if _player == null:
		return
	var look_target := _player.global_position
	look_target.y = global_position.y
	if look_target.distance_to(global_position) > 0.01:
		look_at(look_target)


func _tick_buff(delta: float) -> void:
	if _buff_timer > 0.0:
		_buff_timer -= delta
		if _buff_timer <= 0.0:
			_buff_speed_mult = 1.0
			_buff_attack_mult = 1.0


func _flash_damage() -> void:
	var sprite := get_node_or_null("Sprite3D")
	if sprite == null:
		return
	if _flash_tween != null:
		_flash_tween.kill()

	if sprite is AnimatedSprite3D:
		var anim_sprite := sprite as AnimatedSprite3D
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(&"hurt"):
			anim_sprite.play(&"hurt")

	sprite.modulate = FLASH_COLOR
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, FLASH_DURATION)

	if sprite is AnimatedSprite3D:
		_flash_tween.tween_callback((sprite as AnimatedSprite3D).play.bind(&"idle"))


func _scale_punch() -> void:
	var sprite := get_node_or_null("Sprite3D")
	if sprite == null:
		return
	if _scale_tween != null:
		_scale_tween.kill()
	sprite.scale = Vector3(1.3, 1.3, 1.3)
	_scale_tween = create_tween()
	var tw := _scale_tween.tween_property(sprite, "scale", Vector3.ONE, 0.15)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_effect(scene: PackedScene) -> void:
	var effect := scene.instantiate()
	get_tree().current_scene.add_child(effect)
	effect.global_position = global_position
	if _player != null:
		var away := global_position - _player.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			effect.look_at(global_position + away.normalized())
