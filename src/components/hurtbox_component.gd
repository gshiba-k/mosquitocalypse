class_name HurtboxComponent
extends Area3D

## Signals
signal hurt_received(damage: int, hitbox: Area3D)

## @export vars
@export var health_component_path: NodePath

## Private vars
var _health: HealthComponent = null

## Lifecycle methods
func _ready() -> void:
	if health_component_path:
		_health = get_node(health_component_path) as HealthComponent
	area_entered.connect(_on_area_entered)

## Private methods
func _on_area_entered(area: Area3D) -> void:
	if area is not HitboxComponent:
		return
	var hitbox := area as HitboxComponent
	if not hitbox.register_hit(self):
		return
	if _health:
		_health.take_damage(hitbox.damage)
	hurt_received.emit(hitbox.damage, hitbox)
