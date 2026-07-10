extends Node

## Combat
signal enemy_hit(enemy: Node3D, damage: int, hit_position: Vector3)
signal enemy_killed(enemy: Node3D, enemy_data: EnemyData, death_position: Vector3)
signal player_hit(damage: int, source_position: Vector3)
signal enemy_parried(enemy: Node3D, parry_position: Vector3)

## Time control
signal time_stop_changed(factor: float)

## Waves
signal wave_started(wave_number: int, total_waves: int)
signal wave_cleared(wave_number: int)
signal all_waves_cleared
