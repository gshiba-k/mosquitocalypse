class_name WeaponData
extends Resource

## @export vars
@export var display_name: StringName = &""
@export var damage: int = 10
@export var attack_speed: float = 2.5
@export var swing_arc_degrees: float = 60.0
@export var damage_frame: int = 2
@export var knockback_force: float = 5.0
@export_group("Audio")
@export var swing_sound: AudioStream
@export var impact_sound: AudioStream
