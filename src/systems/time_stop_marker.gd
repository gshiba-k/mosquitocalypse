class_name TimeStopMarker
extends RefCounted

## Screen-space marking helper for the Time-Stop Slash. Owns the virtual cursor
## and an ordered, per-mark list (placement order) so the execution phase can
## consume marks one at a time. Enemy refs are validated with is_instance_valid()
## before every use so a freed enemy never dangles.

## Constants
const SLASH_MIN_LENGTH: float = 30.0
const SLASH_MAX_LENGTH: float = 200.0
const SLASH_SIZE_REFERENCE: float = 1.0  ## world-units used to gauge on-screen size

## Public vars
var reticle_pos: Vector2 = Vector2.ZERO

## Private vars
var _inside: Dictionary = {}  # instance_id (int) -> bool, hysteresis state
var _order: Array = []        # [{ "enemy": Node3D, "angle": float, "consumed": bool }] placement order

## Public methods
func reset(center: Vector2) -> void:
	_inside.clear()
	_order.clear()
	reticle_pos = center


func update_reticle(relative: Vector2, sensitivity: float, rect: Rect2) -> void:
	reticle_pos = (reticle_pos + relative * sensitivity).clamp(rect.position, rect.end)


func process_marking(camera: Camera3D, enemies: Array, enter_r: float, exit_r: float) -> void:
	for enemy: Node3D in enemies:
		if not is_instance_valid(enemy):
			continue
		if camera.is_position_behind(enemy.global_position):
			continue
		var sp: Vector2 = camera.unproject_position(enemy.global_position)
		var d: float = reticle_pos.distance_to(sp)
		var id: int = enemy.get_instance_id()

		if not _inside.has(id):
			if d < enter_r:
				_inside[id] = true
				_add_mark(enemy)
		elif _inside[id]:
			if d > exit_r:
				_inside[id] = false
		elif d < enter_r:
			_inside[id] = true
			_add_mark(enemy)


func get_ordered_marks() -> Array:
	return _order


func get_mark_draw_data(camera: Camera3D, index: int) -> Dictionary:
	if index < 0 or index >= _order.size():
		return {}
	var rec: Dictionary = _order[index]
	var enemy = rec["enemy"]
	if not is_instance_valid(enemy):
		return {}
	if camera.is_position_behind(enemy.global_position):
		return { "enemy": enemy, "pos": Vector2.ZERO, "angle": rec["angle"], "length": SLASH_MIN_LENGTH, "visible": false }
	return {
		"enemy": enemy,
		"pos": camera.unproject_position(enemy.global_position),
		"angle": rec["angle"],
		"length": _screen_size(camera, enemy),
		"visible": true,
	}


func consume(index: int) -> void:
	if index >= 0 and index < _order.size():
		_order[index]["consumed"] = true


func get_pending_slash_draw_data(camera: Camera3D) -> Array:
	var data: Array = []
	for rec: Dictionary in _order:
		if rec["consumed"]:
			continue
		var enemy = rec["enemy"]
		if not is_instance_valid(enemy):
			continue
		if camera.is_position_behind(enemy.global_position):
			continue
		data.append({
			"pos": camera.unproject_position(enemy.global_position),
			"angle": rec["angle"],
			"length": _screen_size(camera, enemy),
		})
	return data


func clear() -> void:
	_inside.clear()
	_order.clear()


## Private methods
func _add_mark(enemy: Node3D) -> void:
	_order.append({ "enemy": enemy, "angle": _random_angle(), "consumed": false })


func _random_angle() -> float:
	return randf_range(-PI, PI)


func _screen_size(camera: Camera3D, enemy: Node3D) -> float:
	var top: Vector3 = enemy.global_position + Vector3.UP * SLASH_SIZE_REFERENCE
	if camera.is_position_behind(top):
		return SLASH_MIN_LENGTH
	var a: Vector2 = camera.unproject_position(enemy.global_position)
	var b: Vector2 = camera.unproject_position(top)
	return clampf(a.distance_to(b) * 2.0, SLASH_MIN_LENGTH, SLASH_MAX_LENGTH)
