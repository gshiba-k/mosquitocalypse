extends ColorRect

## Lifecycle methods
func _ready() -> void:
	EventBus.player_hit.connect(_on_player_hit)


## Private methods
func _on_player_hit(_damage: int, _source_position: Vector3) -> void:
	modulate.a = 0.4
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
