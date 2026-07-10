class_name BuffAura
extends Area3D

## @export vars
@export var speed_buff_mult: float = 1.5
@export var attack_buff_mult: float = 1.5
@export var buff_refresh_time: float = 0.2
@export var buff_radius: float = 6.0
@export var ignored_body: NodePath

## Private vars
var _ignored: Node3D = null

## Lifecycle methods
func _ready() -> void:
	if ignored_body:
		_ignored = get_node(ignored_body) as Node3D
	_update_shape()


func _physics_process(_delta: float) -> void:
	for body: Node3D in get_overlapping_bodies():
		if body == _ignored:
			continue
		if body is EnemyBase:
			(body as EnemyBase).apply_buff(speed_buff_mult, attack_buff_mult, buff_refresh_time)


## Public methods
func update_radius(new_radius: float) -> void:
	buff_radius = new_radius
	_update_shape()


## Private methods
func _update_shape() -> void:
	var col: CollisionShape3D = $CollisionShape3D
	var sphere := SphereShape3D.new()
	sphere.radius = buff_radius
	col.shape = sphere
