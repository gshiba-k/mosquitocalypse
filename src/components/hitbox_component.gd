class_name HitboxComponent
extends Area3D

## Signals
signal hit_landed(hurtbox: Area3D)

## @export vars
@export var damage: int = 10

## Private vars
var _hit_targets: Dictionary = {}

## @onready vars
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D

## Public methods
func activate() -> void:
	_collision_shape.disabled = false


func deactivate() -> void:
	_collision_shape.disabled = true
	_hit_targets.clear()


func register_hit(hurtbox: Area3D) -> bool:
	if _hit_targets.has(hurtbox):
		return false
	_hit_targets[hurtbox] = true
	hit_landed.emit(hurtbox)
	return true
