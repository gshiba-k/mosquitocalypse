extends Node3D

## @export vars
@export_group("Trauma")
@export var trauma_decay_rate: float = 3.0

@export_group("Shake Intensity")
@export var max_offset_position: float = 0.03
@export var max_offset_rotation_deg: float = 2.0

@export_group("Shake Behavior")
@export var shake_noise_speed: float = 25.0

@export_group("Trauma Amounts")
@export var hit_trauma: float = 0.3
@export var kill_trauma: float = 0.5
@export var player_damage_trauma: float = 0.4

@export_group("Punch")
@export var punch_strength: float = 0.04
@export var punch_decay: float = 15.0

## Private vars
var _trauma: float = 0.0
var _noise_timer: float = 0.0
var _shake_offset_target: Vector3 = Vector3.ZERO
var _shake_rotation_target: Vector3 = Vector3.ZERO
var _punch_offset: Vector3 = Vector3.ZERO

## Lifecycle methods
func _ready() -> void:
	EventBus.enemy_hit.connect(_on_enemy_hit)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_hit.connect(_on_player_hit)


func _process(delta: float) -> void:
	var has_punch := _punch_offset.length_squared() > 0.0001

	if _trauma <= 0.0 and not has_punch:
		position = Vector3.ZERO
		rotation = Vector3.ZERO
		return

	_trauma = maxf(_trauma - trauma_decay_rate * delta, 0.0)

	var intensity := _trauma * _trauma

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

	_punch_offset = _punch_offset.lerp(Vector3.ZERO, punch_decay * delta)

	position = _shake_offset_target * intensity + _punch_offset
	rotation = _shake_rotation_target * intensity


## Public methods
func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func punch(strength: float) -> void:
	_punch_offset.z = -strength


## Private methods
func _on_enemy_hit(_enemy: Node3D, _damage: int, _hit_position: Vector3) -> void:
	add_trauma(hit_trauma)
	punch(punch_strength)


func _on_enemy_killed(_enemy: Node3D, _data: EnemyData, _death_position: Vector3) -> void:
	add_trauma(kill_trauma)


func _on_player_hit(_damage: int, _source_position: Vector3) -> void:
	add_trauma(player_damage_trauma)
