extends CenterContainer

## Lifecycle methods
func _ready() -> void:
	visible = false
	GameManager.game_over_triggered.connect(_on_game_over)


## Private methods
func _on_game_over(_won: bool) -> void:
	visible = true
