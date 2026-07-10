class_name TimeStopSystem
extends Node

## The Time-Stop Slash brain (System layer). Owns the state machine, Flow
## drain, per-entity time-factor broadcast, edge-pan calc and the execution
## choreography Tween. Emits signals only — never references the overlay or a
## Manager. The overlay (Manager layer) reads this and touches GameManager.

## Signals
signal marking_started
signal marking_ended
signal execution_started
signal execution_finished
signal stylize_amount_changed(amount: float)
signal invulnerability_changed(active: bool)
signal look_pan_requested(delta: Vector2)
signal mark_consumed(pos: Vector2, angle: float, length: float)

## Enums
enum State { INACTIVE, MARKING, EXECUTING }

## @export vars
@export_group("Time")
@export var slow_factor: float = 0.05
@export var freeze_factor: float = 0.0
@export var entry_ramp_dur: float = 0.08
@export var exit_ramp_dur: float = 0.20

@export_group("Flow")
@export var activation_flow_cost: float = 5.0
@export var drain_rate: float = 40.0
@export var execution_flow_gain_scale: float = 0.1

@export_group("Marking")
@export var reticle_sensitivity: float = 0.8
@export var brush_enter_radius: float = 60.0
@export var brush_exit_radius: float = 100.0

@export_group("Edge Pan")
@export var edge_margin: float = 0.12
@export var pan_speed: float = 0.9

@export_group("Execution")
@export var per_mark_damage: int = 5
@export var marking_stylize_amount: float = 0.35  ## mild desaturation held during channeling
@export var stylize_in_dur: float = 0.1
@export var hold_dur: float = 0.15
@export var stylize_out_dur: float = 0.15
@export var slice_interval: float = 0.04    ## delay between consecutive mark slices
@export var max_flurry_dur: float = 0.6      ## caps total flurry time for large mark counts

@export_group("Node Paths")
@export var camera_path: NodePath
@export var flow_component_path: NodePath

## Private vars
var _state: State = State.INACTIVE
var _current_factor: float = 1.0
var _marker: TimeStopMarker = TimeStopMarker.new()
var _tween: Tween = null

## @onready vars
@onready var _camera: Camera3D = get_node_or_null(camera_path) as Camera3D
@onready var _flow: FlowComponent = get_node_or_null(flow_component_path) as FlowComponent

## Lifecycle methods
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("time_stop")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("time_stop"):
		match _state:
			State.INACTIVE:
				_try_activate()
			State.MARKING:
				_start_execution()
			State.EXECUTING:
				pass
		get_viewport().set_input_as_handled()
		return

	if _state == State.MARKING and event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_marker.update_reticle(mm.relative, reticle_sensitivity, get_viewport().get_visible_rect())
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _state != State.MARKING:
		return

	# Drain returns false the moment Flow hits empty -> auto-execute.
	if _flow == null or not _flow.drain(drain_rate * delta):
		_start_execution()
		return

	_marker.process_marking(
		_camera, get_tree().get_nodes_in_group("enemies"), brush_enter_radius, brush_exit_radius
	)
	_update_edge_pan(delta)


## Public methods (read-only, for the Manager-layer overlay)
func get_current_factor() -> float:
	return _current_factor


func get_reticle_pos() -> Vector2:
	return _marker.reticle_pos


func get_slash_draw_data() -> Array:
	if _camera == null:
		return []
	return _marker.get_pending_slash_draw_data(_camera)


func is_marking() -> bool:
	return _state == State.MARKING


## Private methods
func _try_activate() -> void:
	if _flow == null or not _flow.try_spend(activation_flow_cost):
		return
	_state = State.MARKING
	_marker.reset(get_viewport().get_visible_rect().get_center())
	marking_started.emit()
	invulnerability_changed.emit(true)
	# Entry ramp: drop time to slow_factor and ease the mild stylize in, together.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_method(_broadcast_factor, _current_factor, slow_factor, entry_ramp_dur)
	_tween.tween_method(_set_stylize, 0.0, marking_stylize_amount, entry_ramp_dur)


func _start_execution() -> void:
	_state = State.EXECUTING
	execution_started.emit()
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var count: int = _marker.get_ordered_marks().size()
	_tween = create_tween()
	_tween.tween_callback(_broadcast_factor.bind(freeze_factor))          # hard freeze
	_tween.tween_method(_set_stylize, marking_stylize_amount, 1.0, stylize_in_dur)  # deepen

	# Flurry: consume each mark in placement order, staggered, one damage tick each.
	if count > 0:
		if _flow != null:
			_tween.tween_callback(_flow.set_kill_gain_scale.bind(execution_flow_gain_scale))
		var interval: float = slice_interval
		if count > 1:
			interval = minf(slice_interval, max_flurry_dur / float(count - 1))
		for i: int in count:
			_tween.tween_callback(_consume_mark.bind(i))
			if i < count - 1:
				_tween.tween_interval(interval)
		if _flow != null:
			_tween.tween_callback(_flow.set_kill_gain_scale.bind(1.0))

	_tween.tween_interval(hold_dur)                                       # dramatic hold
	_tween.tween_method(_set_stylize, 1.0, 0.0, stylize_out_dur)          # stylize out
	_tween.tween_method(_broadcast_factor, freeze_factor, 1.0, exit_ramp_dur)  # ease time back
	_tween.tween_callback(_finish)


func _consume_mark(index: int) -> void:
	var data: Dictionary = _marker.get_mark_draw_data(_camera, index)
	_marker.consume(index)
	if data.is_empty():
		return
	var enemy = data["enemy"]
	if is_instance_valid(enemy):
		var hc := enemy.get_node_or_null("HealthComponent") as HealthComponent
		if hc != null:
			hc.take_damage(per_mark_damage)
	if data.get("visible", false):
		mark_consumed.emit(data["pos"], data["angle"], data["length"])


func _finish() -> void:
	_state = State.INACTIVE
	_marker.clear()
	execution_finished.emit()
	invulnerability_changed.emit(false)
	marking_ended.emit()


func _update_edge_pan(delta: float) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pos: Vector2 = _marker.reticle_pos
	var margin: Vector2 = size * edge_margin
	if margin.x <= 0.0 or margin.y <= 0.0:
		return

	var yaw: float = 0.0
	if pos.x < margin.x:
		yaw = (margin.x - pos.x) / margin.x
	elif pos.x > size.x - margin.x:
		yaw = -(pos.x - (size.x - margin.x)) / margin.x

	var pitch: float = 0.0
	if pos.y < margin.y:
		pitch = (margin.y - pos.y) / margin.y
	elif pos.y > size.y - margin.y:
		pitch = -(pos.y - (size.y - margin.y)) / margin.y

	if yaw != 0.0 or pitch != 0.0:
		look_pan_requested.emit(Vector2(yaw, pitch) * pan_speed * delta)


func _broadcast_factor(f: float) -> void:
	_current_factor = f
	EventBus.time_stop_changed.emit(f)


func _set_stylize(a: float) -> void:
	stylize_amount_changed.emit(a)
