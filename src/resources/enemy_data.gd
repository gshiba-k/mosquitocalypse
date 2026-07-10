class_name EnemyData
extends Resource

## @export vars
@export var display_name: StringName = &""
@export var max_health: int = 10
@export var move_speed: float = 3.0
@export var damage: int = 5
@export var attack_range: float = 1.5
@export var attack_cooldown: float = 1.0
@export_group("Audio")
@export var hurt_sound: AudioStream
@export var death_sound: AudioStream
@export var attack_sound: AudioStream
@export var ambient_sound: AudioStream
