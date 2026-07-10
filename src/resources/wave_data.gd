class_name WaveData
extends Resource

## One wave = a list of SpawnEntry. The WaveSpawner shuffles the expanded
## spawn queue at spawn time so enemy types are interleaved.

## @export vars
@export var entries: Array[SpawnEntry] = []
