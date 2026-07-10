class_name CrocMosquito
extends EnemyBase

## Enums
enum State { IDLE, CHASE, CHARGE_WINDUP, CHARGING, ATTACK, RECOVERY, DEAD }

## Constants
const BITE_DURATION: float = 0.2
const BITE_RECOVERY: float = 0.3

## @export vars
@export_group("Detection")
@export var detection_range: float = 20.0

@export_group("Charge")
@export var charge_trigger_range: float = 10.0
@export var charge_windup_time: float = 0.7
@export var charge_speed: float = 12.0
@export var charge_duration: float = 1.0
@export var charge_cooldown: float = 4.0
@export var charge_turn_speed: float = 0.5
@export var charge_damage: int = 22
@export var recovery_time: float = 1.5
@export var wall_bonk_recovery: float = 2.5

@export_group("Separation")
@export var separation_radius: float = 2.0
@export var separation_force: float = 3.0

## Private vars
var _state: State = State.IDLE
var _attack_timer: float = 0.0
var _charge_cooldown_timer: float = 0.0
var _state_timer: float = 0.0
var _charge_dir: Vector3 = Vector3.ZERO

## @onready vars
@onready var _sprite: Sprite3D = $Sprite3D
@onready var _hitbox: HitboxComponent = $HitboxComponent

## Lifecycle methods
func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	if _sprite.texture == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.2, 0.5, 0.1))
		_sprite.texture = ImageTexture.create_from_image(img)
		_sprite.pixel_size = 0.25


func _physics_process(delta: float) -> void:
	_tick_buff(delta)

	if _charge_cooldown_timer > 0.0:
		_charge_cooldown_timer -= delta * _time_factor
	if _attack_timer > 0.0:
		_attack_timer -= delta * _time_factor

	match _state:
		State.IDLE:
			_process_idle()
		State.CHASE:
			_process_chase()
		State.CHARGE_WINDUP:
			_process_charge_windup(delta)
		State.CHARGING:
			_process_charging(delta)
		State.ATTACK:
			_process_attack(delta)
		State.RECOVERY:
			_process_recovery(delta)
		State.DEAD:
			return

	if _state != State.CHARGING:
		var sep := _compute_separation(separation_radius, separation_force)
		velocity.x += sep.x
		velocity.z += sep.z

	velocity += _knockback_velocity
	_knockback_velocity = _knockback_velocity.lerp(Vector3.ZERO, delta * 10.0)
	_apply_gravity(delta)
	velocity *= _time_factor
	move_and_slide()

	if _state == State.CHARGING:
		_check_wall_bonk()


## Protected methods
func _setup_from_data() -> void:
	super._setup_from_data()
	if enemy_data == null:
		return
	_hitbox.damage = enemy_data.damage


func _die() -> void:
	_state = State.DEAD
	_hitbox.deactivate()
	super._die()


## Private methods
func _process_idle() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _player != null and _get_distance_to_player() < detection_range:
		_state = State.CHASE


func _process_chase() -> void:
	_seek_player_horizontal(enemy_data.move_speed)
	_face_player()

	var dist := _get_distance_to_player()
	if dist <= charge_trigger_range and _charge_cooldown_timer <= 0.0:
		_enter_charge_windup()
	elif dist <= enemy_data.attack_range and _attack_timer <= 0.0:
		_enter_attack()
	elif _player == null or dist > detection_range * 1.5:
		_state = State.IDLE


func _enter_charge_windup() -> void:
	_state = State.CHARGE_WINDUP
	_state_timer = charge_windup_time
	velocity.x = 0.0
	velocity.z = 0.0


func _process_charge_windup(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_face_player()

	_state_timer -= delta * _time_factor
	var flash_t := fmod(_state_timer * 8.0, 1.0)
	_sprite.modulate = Color.WHITE.lerp(Color.RED, flash_t * 0.5)

	if _state_timer <= 0.0:
		_sprite.modulate = Color.WHITE
		_charge_dir = _get_direction_to_player()
		_charge_dir.y = 0.0
		if _charge_dir != Vector3.ZERO:
			_charge_dir = _charge_dir.normalized()
		_enter_charging()


func _enter_charging() -> void:
	_state = State.CHARGING
	_state_timer = charge_duration
	_hitbox.damage = charge_damage
	_hitbox.activate()


func _process_charging(delta: float) -> void:
	velocity.x = _charge_dir.x * charge_speed * get_speed_multiplier()
	velocity.z = _charge_dir.z * charge_speed * get_speed_multiplier()

	if charge_turn_speed > 0.0 and _player != null:
		var desired := _get_direction_to_player()
		desired.y = 0.0
		if desired != Vector3.ZERO:
			desired = desired.normalized()
			_charge_dir = _charge_dir.lerp(desired, charge_turn_speed * delta).normalized()

	_face_player()
	_state_timer -= delta * _time_factor
	if _state_timer <= 0.0:
		_enter_recovery(recovery_time)


func _check_wall_bonk() -> void:
	for i: int in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var normal := collision.get_normal()
		if absf(normal.y) < 0.5:
			_enter_recovery(wall_bonk_recovery)
			return


func _enter_recovery(duration: float) -> void:
	_state = State.RECOVERY
	_hitbox.deactivate()
	_hitbox.damage = enemy_data.damage
	_charge_cooldown_timer = charge_cooldown
	_state_timer = duration
	velocity.x = 0.0
	velocity.z = 0.0


func _process_recovery(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_state_timer -= delta * _time_factor
	if _state_timer <= 0.0:
		_state = State.CHASE


func _enter_attack() -> void:
	_state = State.ATTACK
	_state_timer = BITE_DURATION + BITE_RECOVERY
	_face_player()
	velocity.x = 0.0
	velocity.z = 0.0
	_hitbox.damage = enemy_data.damage
	_hitbox.activate()
	get_tree().create_timer(BITE_DURATION).timeout.connect(_hitbox.deactivate)
	_attack_timer = enemy_data.attack_cooldown / get_attack_speed_multiplier()
	if enemy_data != null and enemy_data.attack_sound != null:
		AudioManager.play_sfx(enemy_data.attack_sound)


func _process_attack(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_face_player()
	_state_timer -= delta * _time_factor
	if _state_timer <= 0.0 or _get_distance_to_player() > enemy_data.attack_range * 1.3:
		_state = State.CHASE
