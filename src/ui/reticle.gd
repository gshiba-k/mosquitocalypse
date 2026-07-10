class_name Reticle
extends Node2D

## @export vars
@export var dot_radius: float = 3.0
@export var tick_length: float = 8.0
@export var tick_gap: float = 6.0
@export var line_width: float = 2.0
@export var color_default: Color = Color(1.0, 1.0, 1.0, 0.7)
@export var color_locked: Color = Color(1.0, 0.7, 0.2, 0.9)

## Public vars
var target_locked: bool = false
var swing_indicator: int = 0

## Lifecycle methods
func _ready() -> void:
	add_to_group("reticle")  ## lets TimeStopOverlay hide this during marking
	_reposition()
	get_viewport().size_changed.connect(_reposition)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var color: Color = color_locked if target_locked else color_default
	draw_circle(Vector2.ZERO, dot_radius, color)
	match swing_indicator:
		0:
			draw_line(Vector2(-tick_gap - tick_length, 0.0), Vector2(-tick_gap, 0.0), color, line_width, true)
			draw_line(Vector2(tick_gap, 0.0), Vector2(tick_gap + tick_length, 0.0), color, line_width, true)
		1:
			draw_line(Vector2(0.0, -tick_gap), Vector2(0.0, -tick_gap - tick_length), color, line_width, true)
		2:
			var dir := Vector2(1.0, 1.0).normalized()
			draw_line(dir * tick_gap, dir * (tick_gap + tick_length), color, line_width, true)
			draw_line(-dir * tick_gap, -dir * (tick_gap + tick_length), color, line_width, true)


## Private methods
func _reposition() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	position = vp_size / 2.0
