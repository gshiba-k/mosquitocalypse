class_name BuffCloud
extends Node3D

## @onready vars
@onready var _aura: BuffAura = $BuffAura
@onready var _life_timer: Timer = $LifeTimer

## Lifecycle methods
func _ready() -> void:
	_life_timer.timeout.connect(_on_life_timer_timeout)


## Public methods
func configure(radius: float, speed_mult: float, attack_mult: float, refresh_time: float, duration: float) -> void:
	_aura.speed_buff_mult = speed_mult
	_aura.attack_buff_mult = attack_mult
	_aura.buff_refresh_time = refresh_time
	_aura.update_radius(radius)
	_life_timer.wait_time = duration
	_life_timer.start()


## Private methods
func _on_life_timer_timeout() -> void:
	queue_free()
