class_name HealthComponent
extends Node3D

## Signals
signal health_changed(current: int, max_hp: int)
signal died

## @export vars
@export var max_health: int = 100

## Private vars
var _current_health: int
var _is_dead: bool = false

## Lifecycle methods
func _ready() -> void:
	_current_health = max_health

## Public methods
func take_damage(amount: int) -> void:
	if _is_dead:
		return
	_current_health = maxi(_current_health - amount, 0)
	health_changed.emit(_current_health, max_health)
	if _current_health == 0:
		_is_dead = true
		died.emit()


func heal(amount: int) -> void:
	if _is_dead:
		return
	_current_health = mini(_current_health + amount, max_health)
	health_changed.emit(_current_health, max_health)


func reset(new_max: int) -> void:
	max_health = new_max
	_current_health = max_health
	_is_dead = false


func get_current_health() -> int:
	return _current_health


func get_max_health() -> int:
	return max_health


func is_dead() -> bool:
	return _is_dead
