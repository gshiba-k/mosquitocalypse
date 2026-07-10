extends MeshInstance3D

const FLASH_DURATION: float = 0.06
const FLASH_SIZE: float = 0.4

func _ready() -> void:
	scale = Vector3(FLASH_SIZE, FLASH_SIZE, FLASH_SIZE)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ZERO, FLASH_DURATION)
	tween.tween_callback(queue_free)
