class_name FlowComponent
extends Node3D

## Signals
signal flow_changed(current: float, max_flow: float)
signal flow_full
signal flow_empty
signal combo_changed(streak: int, multiplier: float)

## Constants
const COMBO_TIERS: Array[Dictionary] = [
	{ "min_streak": 1,  "multiplier": 1.0 },
	{ "min_streak": 3,  "multiplier": 1.5 },
	{ "min_streak": 5,  "multiplier": 2.0 },
	{ "min_streak": 10, "multiplier": 3.0 },
]

## @export vars
@export_group("Flow Pool")
@export var max_flow: float = 100.0

@export_group("Gain")
@export var base_gain_per_kill: float = 15.0

@export_group("Decay")
@export var decay_rate: float = 8.0
@export var decay_delay: float = 5.0

@export_group("Combo")
@export var combo_window: float = 3.0

@export_group("Parry")
@export var parry_flow_gain: float = 20.0
@export var parry_combo_bonus: int = 2

@export_group("HP Regen")
@export var regen_rate: float = 5.0
@export var health_component_path: NodePath

## Private vars
var _current_flow: float = 0.0
var _decay_timer: float = 0.0
var _combo_streak: int = 0
var _combo_timer: float = 0.0
var _combo_multiplier: float = 1.0
var _was_full: bool = false
var _was_empty: bool = true
var _regen_accumulator: float = 0.0
var _health: HealthComponent = null
var _kill_gain_scale: float = 1.0

## Lifecycle methods
func _ready() -> void:
	if health_component_path != NodePath(""):
		_health = get_node_or_null(health_component_path) as HealthComponent

	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_hit.connect(_on_player_hit)
	EventBus.enemy_parried.connect(_on_enemy_parried)


func _unhandled_input(event: InputEvent) -> void:
	# Debug (debug builds only): key 5 fills Flow to max for testing.
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_5:
			add_flow(max_flow)


func _physics_process(delta: float) -> void:
	# Combo timer
	if _combo_streak > 0 and _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_reset_combo()

	# Decay
	if _decay_timer > 0.0:
		_decay_timer -= delta
	elif _current_flow > 0.0:
		var old_flow := _current_flow
		_current_flow = maxf(_current_flow - decay_rate * delta, 0.0)
		if _current_flow != old_flow:
			_emit_flow_changed()

	# HP regen at max Flow
	if _current_flow >= max_flow and _health != null and not _health.is_dead():
		_regen_accumulator += regen_rate * delta
		if _regen_accumulator >= 1.0:
			var heal_amount: int = int(_regen_accumulator)
			_health.heal(heal_amount)
			_regen_accumulator -= float(heal_amount)
	else:
		_regen_accumulator = 0.0


## Public methods
func add_flow(amount: float) -> void:
	_current_flow = minf(_current_flow + amount, max_flow)
	_decay_timer = decay_delay
	_emit_flow_changed()


func try_spend(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if _current_flow < amount:
		return false
	_current_flow -= amount
	_emit_flow_changed()
	return true


func set_kill_gain_scale(new_scale: float) -> void:
	_kill_gain_scale = new_scale


func drain(amount: float) -> bool:
	if _current_flow <= 0.0:
		return false
	_current_flow = maxf(_current_flow - amount, 0.0)
	_emit_flow_changed()
	return _current_flow > 0.0


func get_current_flow() -> float:
	return _current_flow


func get_max_flow() -> float:
	return max_flow


func get_combo_streak() -> int:
	return _combo_streak


func get_combo_multiplier() -> float:
	return _combo_multiplier


func get_flow_ratio() -> float:
	return _current_flow / max_flow if max_flow > 0.0 else 0.0


## Private methods
func _on_enemy_killed(_enemy: Node3D, _enemy_data: EnemyData, _death_position: Vector3) -> void:
	_combo_streak += 1
	_combo_timer = combo_window

	var new_multiplier := _calculate_combo_multiplier()
	_combo_multiplier = new_multiplier

	var gain := base_gain_per_kill * _combo_multiplier * _kill_gain_scale
	add_flow(gain)

	combo_changed.emit(_combo_streak, _combo_multiplier)


func _on_player_hit(_damage: int, _source_position: Vector3) -> void:
	_reset_combo()


func _on_enemy_parried(_enemy: Node3D, _position: Vector3) -> void:
	_combo_streak += parry_combo_bonus
	_combo_timer = combo_window
	_combo_multiplier = _calculate_combo_multiplier()
	add_flow(parry_flow_gain * _combo_multiplier)
	combo_changed.emit(_combo_streak, _combo_multiplier)


func _calculate_combo_multiplier() -> float:
	for i in range(COMBO_TIERS.size() - 1, -1, -1):
		if _combo_streak >= COMBO_TIERS[i]["min_streak"]:
			return COMBO_TIERS[i]["multiplier"]
	return 1.0


func _reset_combo() -> void:
	if _combo_streak == 0:
		return
	_combo_streak = 0
	_combo_timer = 0.0
	_combo_multiplier = 1.0
	combo_changed.emit(_combo_streak, _combo_multiplier)


func _emit_flow_changed() -> void:
	flow_changed.emit(_current_flow, max_flow)

	var is_full := _current_flow >= max_flow
	if is_full and not _was_full:
		flow_full.emit()
	_was_full = is_full

	var is_empty := _current_flow <= 0.0
	if is_empty and not _was_empty:
		flow_empty.emit()
	_was_empty = is_empty
