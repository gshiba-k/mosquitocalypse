class_name WaveSpawner
extends Node3D

## Per-scene wave progression: a state machine that spawns escalating waves of
## enemies, tracks how many are alive, and advances when a wave is cleared.
## System layer — reads Data (WaveData/SpawnEntry), emits signals; never owns UI.

## Signals
signal state_changed(new_state: int)

## Enums
enum SpawnerState { PRE_GAME, SPAWNING, WAVE_ACTIVE, WAVE_CLEAR, ALL_CLEAR, GAME_OVER }

## Constants
const SPAWN_POSITION_ATTEMPTS: int = 20

## @export vars
@export_group("Waves")
@export var waves: Array[WaveData] = []

@export_group("Timing")
@export var start_delay: float = 3.0
@export var delay_between_waves: float = 4.0
@export var spawn_interval: float = 0.3

@export_group("Spawn Area")
@export var arena_min: Vector3 = Vector3(-22.0, 0.0, -22.0)
@export var arena_max: Vector3 = Vector3(22.0, 0.0, 22.0)
@export var ground_height: float = 0.0
@export var spawn_height: float = 3.0
@export var min_spawn_distance: float = 15.0
@export var spawn_separation: float = 2.0

## Private vars
var _state: SpawnerState = SpawnerState.PRE_GAME
var _current_wave: int = 0
var _enemies_remaining: int = 0
var _spawn_queue: Array[PackedScene] = []
var _spawn_timer: float = 0.0
var _state_timer: float = 0.0
var _player: Node3D = null
var _recent_spawn_positions: Array[Vector3] = []

## Lifecycle methods
func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_state_timer = start_delay
	GameManager.game_state_changed.connect(_on_game_state_changed)


func _physics_process(delta: float) -> void:
	match _state:
		SpawnerState.PRE_GAME:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_start_next_wave()

		SpawnerState.SPAWNING:
			_spawn_timer -= delta
			if _spawn_timer <= 0.0 and _spawn_queue.size() > 0:
				_spawn_next_enemy()
				_spawn_timer = spawn_interval
			if _spawn_queue.size() == 0:
				_state = SpawnerState.WAVE_ACTIVE
				state_changed.emit(_state)

		SpawnerState.WAVE_ACTIVE:
			pass  # waiting for _on_enemy_died to trigger wave clear

		SpawnerState.WAVE_CLEAR:
			_state_timer -= delta
			if _state_timer <= 0.0:
				if _current_wave >= waves.size():
					_state = SpawnerState.ALL_CLEAR
					state_changed.emit(_state)
					EventBus.all_waves_cleared.emit()
				else:
					_start_next_wave()

		SpawnerState.ALL_CLEAR:
			pass

		SpawnerState.GAME_OVER:
			pass


## Private methods
func _start_next_wave() -> void:
	var wave: WaveData = waves[_current_wave]

	_spawn_queue.clear()
	_recent_spawn_positions.clear()
	for entry: SpawnEntry in wave.entries:
		if entry.enemy_scene == null:
			push_warning("WaveSpawner: null enemy_scene in wave %d, skipping" % (_current_wave + 1))
			continue
		for i: int in entry.count:
			_spawn_queue.append(entry.enemy_scene)

	_spawn_queue.shuffle()

	_enemies_remaining = _spawn_queue.size()
	_spawn_timer = 0.0

	if _enemies_remaining == 0:
		_current_wave += 1
		_wave_cleared()
		return

	_state = SpawnerState.SPAWNING
	state_changed.emit(_state)
	EventBus.wave_started.emit(_current_wave + 1, waves.size())


func _spawn_next_enemy() -> void:
	var scene := _spawn_queue.pop_front() as PackedScene
	var enemy := scene.instantiate() as Node3D
	get_tree().current_scene.add_child(enemy)

	enemy.global_position = _get_spawn_position()
	_recent_spawn_positions.append(enemy.global_position)

	# EnemyData is pre-set on each enemy scene — the spawner does not assign it.
	if enemy.has_signal("enemy_died"):
		enemy.connect(&"enemy_died", _on_enemy_died)


func _on_enemy_died(_data: EnemyData) -> void:
	_enemies_remaining -= 1
	if _enemies_remaining <= 0 and _state == SpawnerState.WAVE_ACTIVE:
		_wave_cleared()


func _wave_cleared() -> void:
	EventBus.wave_cleared.emit(_current_wave + 1)
	_current_wave += 1
	_state = SpawnerState.WAVE_CLEAR
	_state_timer = delay_between_waves
	state_changed.emit(_state)


func _on_game_state_changed(new_state: int) -> void:
	if new_state == GameManager.GameState.GAME_OVER:
		_state = SpawnerState.GAME_OVER
		state_changed.emit(_state)
		# Remaining enemies stay alive — they don't despawn.


func _get_spawn_position() -> Vector3:
	var player_pos := _player.global_position if _player != null else Vector3.ZERO

	for _attempt: int in SPAWN_POSITION_ATTEMPTS:
		var pos := Vector3(
			randf_range(arena_min.x, arena_max.x),
			ground_height + spawn_height,
			randf_range(arena_min.z, arena_max.z)
		)

		var flat_dist := Vector2(pos.x - player_pos.x, pos.z - player_pos.z).length()
		if flat_dist < min_spawn_distance:
			continue

		var too_close := false
		for other_pos: Vector3 in _recent_spawn_positions:
			if pos.distance_to(other_pos) < spawn_separation:
				too_close = true
				break
		if too_close:
			continue

		return pos

	# Fallback after max attempts: accept any position (never infinite loop).
	return Vector3(
		randf_range(arena_min.x, arena_max.x),
		ground_height + spawn_height,
		randf_range(arena_min.z, arena_max.z)
	)
