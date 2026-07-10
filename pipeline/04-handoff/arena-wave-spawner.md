# Arena + Wave Spawner — Handoff

**Brief:** `pipeline/03-ready/arena-wave-spawner.md`
**Status:** Implemented — needs in-editor runtime test (Godot MCP not available in this session).

## What Was Built

Data-driven escalating waves in the existing arena. A per-scene `WaveSpawner` runs a 6-state machine that expands `WaveData`/`SpawnEntry` resources into a shuffled spawn queue, staggers enemy spawns, tracks living enemies, and advances wave-to-wave. The three manually-placed mosquitoes are gone; all enemies now come from the spawner. 10 waves are configured inline in `world.tscn` (mosquito-only intro → croc → boomer → climax). Croc/Boomer entries carry their counts but have a null `enemy_scene`, so they're skipped with a warning until those scenes exist — no crashes.

## Files Created/Modified

### Created
- `src/resources/spawn_entry.gd` — **Data** (Resource). `enemy_scene: PackedScene`, `count: int = 1`. Pure data (7 lines).
- `src/resources/wave_data.gd` — **Data** (Resource). `entries: Array[SpawnEntry]` (7 lines).
- `src/systems/wave_spawner.gd` — **System** (Node3D, ~200 lines). 6-state machine, spawn queue expand+shuffle, staggered spawning, per-enemy death tracking, retry-with-fallback spawn positioning, GAME_OVER handling.

### Modified
- `src/autoloads/event_bus.gd` — added `wave_started(wave_number, total_waves)`, `wave_cleared(wave_number)`, `all_waves_cleared` (1-indexed emissions).
- `world.tscn` — removed `Mosquito1/2/3`; added `WaveSpawner` node under root with 10 inline `WaveData` sub-resources (22 `SpawnEntry` sub-resources total) matching the §7 composition table; `arena_min/max` set to ±22, other exports at defaults. Arena geometry unchanged.

## Wave Compositions (as configured)

| Wave | Mosquito | Croc* | Boomer* | Total (live) |
|---|---|---|---|---|
| 1 | 3 | — | — | 3 |
| 2 | 5 | — | — | 5 |
| 3 | 8 | — | — | 8 |
| 4 | 4 | 1 | — | 4 |
| 5 | 6 | 2 | — | 6 |
| 6 | 5 | 1 | 1 | 5 |
| 7 | 8 | 2 | 1 | 8 |
| 8 | 10 | 3 | 2 | 10 |
| 9 | 12 | 4 | 2 | 12 |
| 10 | 15 | 5 | 3 | 15 |

*Croc/Boomer `SpawnEntry` counts are stored but their `enemy_scene` is null → skipped with `push_warning`. "Total (live)" is what actually spawns today (mosquitoes only). Once croc/boomer scenes exist, assign them to the corresponding SpawnEntry sub-resources and the full totals apply.

## How to Test

1. Run `world.tscn`. After `start_delay` (3s) Wave 1 spawns 3 mosquitoes one-by-one (0.3s apart), never within 15m of you.
2. Kill them all → "wave_cleared", 4s breather, Wave 2 (5). Continue up the ladder.
3. From Wave 4 on, watch the Output panel for `WaveSpawner: null enemy_scene in wave N, skipping` (croc/boomer placeholders). Only the mosquito counts spawn.
4. After Wave 10 is cleared → `all_waves_cleared`, spawner stops, empty arena. Press **R** to restart (full reset, back to PRE_GAME).
5. Confirm spawns are spread out (no stacking) and stay inside the arena bounds.
6. Optional: connect a debug print to `EventBus.wave_started/wave_cleared/all_waves_cleared` (or `WaveSpawner.state_changed`) to watch progression — HUD will consume these later.

## Known Limitations
- **Not runtime-tested** — no Godot MCP in this session; verified by static review + live IDE diagnostics. Needs a play-test, and a first-load check that the inline `Array[SpawnEntry]`/`Array[WaveData]` sub-resources parse (they follow Godot 4 typed-array-of-global-class syntax).
- **Waves 4–10 are effectively mosquito-only** until croc/boomer scenes are built and wired into their SpawnEntry sub-resources.
- **Wave 10 is a swarm placeholder**, not the boss — replace/follow with a boss encounter when that brief lands.
- **ALL_CLEAR just stops** (no victory screen) and **GAME_OVER leaves enemies alive** — both per brief; HUD/flow decisions deferred.
- No difficulty scaling, spawn VFX, or wave countdown (all out of scope per brief).

## Integration Notes
- **No spawner-side Time-Stop work needed** — spawned enemies self-register in `"enemies"` and connect to `EventBus.time_stop_changed` in their own `_ready` (EnemyBase), so mid-effect spawns join at the current factor for free.
- **HUD brief** should listen to the three EventBus wave signals (1-indexed) for wave display / clear banners / victory, and can use `WaveSpawner.state_changed` for finer state.
- **Enemy authoring:** any new enemy scene must (a) emit `enemy_died` (inherited from EnemyBase — spawner guards with `has_signal`), (b) have its `enemy_data` export pre-set in the .tscn (spawner does NOT assign it), (c) honor `_time_factor`. Then assign the scene to the relevant SpawnEntry sub-resources in `world.tscn`.
- **New autoloads:** none. **Player lookup:** via `"player"` group.
- **Spawned mosquito behavior (D-044):** mosquitoes now always aggro — `mosquito.gd` gained `@export var always_aggro: bool = true` (starts in CHASE, never de-aggros). Every spawned mosquito engages immediately regardless of spawn distance. Toggle off per-scene for a passive variant.

## For the Manager (tracking updates on deploy)
- Mark "Arena / Waves" and "Wave Spawner" systems as Done; update SYSTEMS.md + PROJECT_STATE.md.
- Croc/Boomer brief remains the unblock for full wave composition (assign scenes to existing SpawnEntry sub-resources — no spawner changes needed).
