extends Node

## Signals
signal game_state_changed(new_state: int)
signal game_paused(is_paused: bool)
signal game_over_triggered(won: bool)
signal kills_changed(total_kills: int)
signal score_changed(new_score: int)

## Enums
enum GameState { PLAYING, PAUSED, GAME_OVER }

## @export vars
@export_group("Hitstop")
@export var hitstop_enabled: bool = true
@export var hit_hitstop_duration: float = 0.03
@export var kill_hitstop_duration: float = 0.06
@export var hitstop_time_scale: float = 0.05

## Public vars
var state: GameState = GameState.PLAYING
var total_kills: int = 0
var score: int = 0

## Private vars
var _hitstop_end_time: int = 0

## Lifecycle methods
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.enemy_hit.connect(_on_enemy_hit)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if state == GameState.PLAYING:
			pause_game()
		elif state == GameState.PAUSED:
			resume_game()


func _physics_process(_delta: float) -> void:
	if Input.is_key_pressed(KEY_R):
		restart_scene()


## Public methods
func pause_game() -> void:
	state = GameState.PAUSED
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	game_state_changed.emit(state)
	game_paused.emit(true)


func resume_game() -> void:
	state = GameState.PLAYING
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	game_state_changed.emit(state)
	game_paused.emit(false)


func restart_scene() -> void:
	state = GameState.PLAYING
	total_kills = 0
	score = 0
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().reload_current_scene()


func trigger_game_over(won: bool) -> void:
	if state == GameState.GAME_OVER:
		return
	state = GameState.GAME_OVER
	Engine.time_scale = 1.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	game_state_changed.emit(state)
	game_over_triggered.emit(won)


func apply_hitstop(duration: float, scale: float = -1.0) -> void:
	if not hitstop_enabled:
		return
	if scale < 0.0:
		scale = hitstop_time_scale

	var end_time := Time.get_ticks_msec() + int(duration * 1000.0)
	if end_time <= _hitstop_end_time:
		return

	_hitstop_end_time = end_time
	Engine.time_scale = scale


func add_score(points: int) -> void:
	score += points
	score_changed.emit(score)


## Private methods
func _process(_delta: float) -> void:
	if _hitstop_end_time > 0 and Time.get_ticks_msec() >= _hitstop_end_time:
		Engine.time_scale = 1.0
		_hitstop_end_time = 0


func _on_enemy_hit(_enemy: Node3D, _damage: int, _hit_position: Vector3) -> void:
	apply_hitstop(hit_hitstop_duration)


func _on_enemy_killed(_enemy: Node3D, data: EnemyData, _death_position: Vector3) -> void:
	total_kills += 1
	kills_changed.emit(total_kills)
	add_score(data.max_health)
	apply_hitstop(kill_hitstop_duration)
