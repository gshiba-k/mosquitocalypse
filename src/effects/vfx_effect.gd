extends GPUParticles3D

## Lifecycle methods
func _ready() -> void:
	emitting = true
	finished.connect(queue_free)
