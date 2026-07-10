extends CanvasLayer

## Manager-layer coordinator for the Time-Stop Slash. Listens to the System's
## signals; toggles overlay visibility, drives the stylize shader, suppresses
## GameManager hitstop during execution, and hides the gameplay reticle while
## marking. Being a Manager it MAY read the System and touch GameManager.

## Constants
const SLASH_COLOR: Color = Color(0.95, 0.1, 0.1, 0.95)
const SLASH_CORE_COLOR: Color = Color(1.0, 0.95, 0.9, 0.95)
const SLASH_THICKNESS: float = 4.0   ## max width at the belly; tapers to points at both tips
const SLASH_CORE_WIDTH: float = 1.5  ## bright center line (the "cut")
const SLASH_ANIM_DUR: float = 0.15   ## per-mark consume streak-and-fade time
const SLASH_STREAK_SCALE: float = 1.4  ## slash extends to this ×length as it fades
const RETICLE_COLOR: Color = Color(1.0, 0.85, 0.2, 0.9)
const RETICLE_RADIUS: float = 4.0
const RETICLE_RING_RADIUS: float = 14.0

## @export vars
@export var time_stop_system_path: NodePath
@export var snapshot_duration: float = 0.15  ## flash-snapshot fade time on activation
@export var snapshot_color: Color = Color(1.0, 1.0, 1.0, 0.85)

## Private vars
var _system: TimeStopSystem = null
var _flash_tween: Tween = null
var _active_slashes: Array = []  # [{ "pos": Vector2, "angle": float, "length": float, "t": float }]

## @onready vars
@onready var _slash_layer: Control = $SlashLayer
@onready var _stylize: ColorRect = $Stylize
@onready var _flash: ColorRect = $Flash

## Lifecycle methods
func _ready() -> void:
	_slash_layer.hide()
	_stylize.hide()
	_flash.hide()
	_slash_layer.draw.connect(_on_slash_draw)

	_system = get_node_or_null(time_stop_system_path) as TimeStopSystem
	if _system == null:
		return
	_system.marking_started.connect(_on_marking_started)
	_system.marking_ended.connect(_on_marking_ended)
	_system.execution_started.connect(_on_execution_started)
	_system.execution_finished.connect(_on_execution_finished)
	_system.stylize_amount_changed.connect(_on_stylize_amount_changed)
	_system.mark_consumed.connect(_on_mark_consumed)


func _process(_delta: float) -> void:
	if _slash_layer.visible:
		_slash_layer.queue_redraw()


## Private methods
func _on_marking_started() -> void:
	_slash_layer.show()
	_stylize.show()
	_set_gameplay_reticle_visible(false)
	_play_snapshot_flash()


func _on_marking_ended() -> void:
	_slash_layer.hide()
	_stylize.hide()
	_active_slashes.clear()
	_set_gameplay_reticle_visible(true)


func _on_mark_consumed(pos: Vector2, angle: float, length: float) -> void:
	var rec: Dictionary = { "pos": pos, "angle": angle, "length": length, "t": 0.0 }
	_active_slashes.append(rec)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: rec["t"] = v, 0.0, 1.0, SLASH_ANIM_DUR)
	tw.tween_callback(func() -> void: _active_slashes.erase(rec))


func _on_execution_started() -> void:
	GameManager.hitstop_enabled = false


func _on_execution_finished() -> void:
	GameManager.hitstop_enabled = true


func _play_snapshot_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.color = snapshot_color
	_flash.show()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, snapshot_duration)
	_flash_tween.tween_callback(_flash.hide)


func _on_stylize_amount_changed(a: float) -> void:
	if _stylize.material != null:
		(_stylize.material as ShaderMaterial).set_shader_parameter("amount", a)


func _on_slash_draw() -> void:
	if _system == null:
		return

	# Pending (un-consumed) marks: static blade slashes.
	for entry: Dictionary in _system.get_slash_draw_data():
		_draw_slash(entry["pos"], entry["angle"], float(entry["length"]), SLASH_COLOR, SLASH_CORE_COLOR)

	# Consumed marks: white-hot streak that extends and fades over its tween.
	for rec: Dictionary in _active_slashes:
		var t: float = rec["t"]
		var fade: float = 1.0 - t
		var body_col: Color = SLASH_CORE_COLOR.lerp(SLASH_COLOR, t)  # white-hot -> red
		body_col.a = fade
		var core_col := Color(1.0, 1.0, 1.0, fade)
		var length: float = float(rec["length"]) * lerpf(1.0, SLASH_STREAK_SCALE, t)
		_draw_slash(rec["pos"], rec["angle"], length, body_col, core_col)

	if _system.is_marking():
		var rp: Vector2 = _system.get_reticle_pos()
		_slash_layer.draw_circle(rp, RETICLE_RADIUS, RETICLE_COLOR)
		_slash_layer.draw_arc(rp, RETICLE_RING_RADIUS, 0.0, TAU, 24, RETICLE_COLOR, 1.5, true)


func _draw_slash(pos: Vector2, angle: float, length: float, body_color: Color, core_color: Color) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-dir.y, dir.x) * (SLASH_THICKNESS * 0.5)
	var tip_a := pos - dir * (length * 0.5)
	var tip_b := pos + dir * (length * 0.5)
	# Tapered lens (points at both tips, widest at the belly) reads as a blade slash.
	var body := PackedVector2Array([tip_a, pos + perp, tip_b, pos - perp])
	_slash_layer.draw_colored_polygon(body, body_color)
	_slash_layer.draw_line(tip_a, tip_b, core_color, SLASH_CORE_WIDTH, true)


func _set_gameplay_reticle_visible(visible_state: bool) -> void:
	var reticle := get_tree().get_first_node_in_group("reticle")
	if reticle != null and reticle is CanvasItem:
		(reticle as CanvasItem).visible = visible_state
