class_name SpawnEntry
extends Resource

## One enemy type + how many of it to spawn in a wave. Pure data, no logic.
## If enemy_scene is null (enemy not built yet), the WaveSpawner skips it.

## @export vars
@export var enemy_scene: PackedScene
@export var count: int = 1
