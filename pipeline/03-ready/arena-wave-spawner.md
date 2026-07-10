# Arena + Wave Spawner — Implementation Brief

## Scope

Four deliverables that produce the MVP game structure — escalating waves of enemies in the existing arena:

1. **SpawnEntry + WaveData resources** — data-driven wave composition
2. **WaveSpawner** — `src/systems/wave_spawner.gd` (state machine, spawn queue, enemy tracking)
3. **EventBus wave signals** — wave_started, wave_cleared, all_waves_cleared
4. **world.tscn update** — remove manual mosquitoes, add WaveSpawner with 10 wave definitions

---

## Files to Create

| File | Layer | Purpose |
|---|---|---|
| `src/resources/spawn_entry.gd` | Data | Enemy scene + count per entry |
| `src/resources/wave_data.gd` | Data | Array of SpawnEntry = one wave |
| `src/systems/wave_spawner.gd` | System | Wave progression, spawning, enemy tracking |

## Files to Modify

| File | Change |
|---|---|
| `world.tscn` | Remove Mosquito1/2/3 nodes, add WaveSpawner node with wave data |
| `src/autoloads/event_bus.gd` | Add wave signals |

---

## 1. SpawnEntry Resource (`src/resources/spawn_entry.gd`)

```gdscript
class_name SpawnEntry
extends Resource
```

**@export vars:**

```gdscript
@export var enemy_scene: PackedScene
@export var count: int = 1
```

Pure data. No logic. Inspector-editable — drag an enemy .tscn and set a count. If `enemy_scene` is null (enemy not built yet), the spawner skips it gracefully.

---

## 2. WaveData Resource (`src/resources/wave_data.gd`)

```gdscript
class_name WaveData
extends Resource
```

**@export vars:**

```gdscript
@export var entries: Array[SpawnEntry] = []
```

One WaveData = one wave. Contains an array of SpawnEntry specifying which enemies and how many. The spawner shuffles the entries at spawn time so enemy types are interleaved.

These can be created inline in the WaveSpawner's inspector (sub-resources) or as separate .tres files. Inline is faster for MVP.

---

## 3. EventBus Additions (`src/autoloads/event_bus.gd`)

Add these signals to the existing EventBus:

```gdscript
## Waves
signal wave_started(wave_number: int, total_waves: int)
signal wave_cleared(wave_number: int)
signal all_waves_cleared
```

HUD connects to these for wave number display, "Wave Clear" announcements, and victory state.

---

## 4. WaveSpawner (`src/systems/wave_spawner.gd`)

### Scene Tree (addition to `world.tscn`)

```
World (Node3D)
├── Player (instance)        # existing
├── World (geometry)         # existing (CSGBox3D arena)
└── WaveSpawner (Node3D)     # NEW — script: wave_spawner.gd
```

WaveSpawner is a child of the root World node. Not an autoload — it's per-scene.

### Script

```gdscript
class_name WaveSpawner
extends Node3D
```

### Enums

```gdscript
enum SpawnerState { PRE_GAME, SPAWNING, WAVE_ACTIVE, WAVE_CLEAR, ALL_CLEAR, GAME_OVER }
```

### Signals

```gdscript
signal state_changed(new_state: int)
```

Local signal for direct connections. Wave progression also emits on EventBus (see §3).

### @export vars

All tuning values inspector-editable for real-time tweaking.

```gdscript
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
```

| Export | Default | Purpose |
|---|---|---|
| `waves` | [] | Array of WaveData — the full wave table |
| `start_delay` | 3.0 | Seconds before Wave 1 starts (player looks around) |
| `delay_between_waves` | 4.0 | Breathing room between waves |
| `spawn_interval` | 0.3 | Seconds between individual enemy spawns (staggered entrance) |
| `arena_min` | (-22, 0, -22) | Spawn area minimum corner (inset from walls at ±28) |
| `arena_max` | (22, 0, 22) | Spawn area maximum corner |
| `ground_height` | 0.0 | Floor Y for spawn calculation |
| `spawn_height` | 3.0 | Y offset above ground — fliers are near hover height, grounded enemies fall via gravity |
| `min_spawn_distance` | 15.0 | Enemies never spawn closer than this to the player |
| `spawn_separation` | 2.0 | Minimum distance between spawn positions in the same wave |

### Private vars

```gdscript
var _state: SpawnerState = SpawnerState.PRE_GAME
var _current_wave: int = 0
var _enemies_remaining: int = 0
var _spawn_queue: Array[PackedScene] = []
var _spawn_timer: float = 0.0
var _state_timer: float = 0.0
var _player: Node3D = null
var _recent_spawn_positions: Array[Vector3] = []
```

### Lifecycle — `_ready()`

```
_player = get_tree().get_first_node_in_group("player")
_state_timer = start_delay

GameManager.game_state_changed.connect(_on_game_state_changed)
```

### Lifecycle — `_physics_process(delta)`

```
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
```

---

## 5. Wave Lifecycle Methods

### `_start_next_wave() -> void`

Begins spawning the next wave.

```
1. Get wave data:
   var wave: WaveData = waves[_current_wave]

2. Populate spawn queue:
   _spawn_queue.clear()
   _recent_spawn_positions.clear()
   for entry: SpawnEntry in wave.entries:
       if entry.enemy_scene == null:
           push_warning("WaveSpawner: null enemy_scene in wave %d, skipping" % (_current_wave + 1))
           continue
       for i: int in entry.count:
           _spawn_queue.append(entry.enemy_scene)

3. Shuffle queue (interleave enemy types):
   _spawn_queue.shuffle()

4. Set counters:
   _enemies_remaining = _spawn_queue.size()
   _spawn_timer = 0.0  # spawn first enemy immediately

5. Handle empty wave (all scenes null):
   if _enemies_remaining == 0:
       _current_wave += 1
       _wave_cleared()
       return

6. Transition:
   _state = SpawnerState.SPAWNING
   state_changed.emit(_state)
   EventBus.wave_started.emit(_current_wave + 1, waves.size())  # 1-indexed for display
```

Null enemy scenes are skipped with a warning — waves with croc/boomer entries work before those enemies are built (the entries are simply ignored).

### `_spawn_next_enemy() -> void`

Instantiates one enemy from the queue.

```
1. Pop scene from queue:
   var scene: PackedScene = _spawn_queue.pop_front()

2. Instantiate:
   var enemy: Node3D = scene.instantiate()

3. Add to scene tree:
   get_tree().current_scene.add_child(enemy)

4. Position:
   enemy.global_position = _get_spawn_position()
   _recent_spawn_positions.append(enemy.global_position)

5. Set enemy data (if not already set in scene):
   # EnemyData is exported on each enemy scene — set in the .tscn, not by the spawner.
   # The spawner does NOT set enemy_data. Each enemy scene has its own default.

6. Connect death signal:
   if enemy.has_signal("enemy_died"):
       enemy.enemy_died.connect(_on_enemy_died)
```

The spawner uses `has_signal` to avoid crashing on non-EnemyBase nodes. Each enemy scene should have its `enemy_data` export pre-set (in the .tscn or as a default on the script).

### `_on_enemy_died(_data: EnemyData) -> void`

```
_enemies_remaining -= 1
if _enemies_remaining <= 0 and _state == SpawnerState.WAVE_ACTIVE:
    _wave_cleared()
```

Connected per-enemy. When an enemy is freed (queue_free), Godot disconnects the signal automatically.

### `_wave_cleared() -> void`

```
EventBus.wave_cleared.emit(_current_wave + 1)  # 1-indexed
_current_wave += 1
_state = SpawnerState.WAVE_CLEAR
_state_timer = delay_between_waves
state_changed.emit(_state)
```

### `_on_game_state_changed(new_state: int) -> void`

```
if new_state == GameManager.GameState.GAME_OVER:
    _state = SpawnerState.GAME_OVER
    state_changed.emit(_state)
    # Remaining enemies stay alive — they don't despawn
```

---

## 6. Spawn Positioning

### `_get_spawn_position() -> Vector3`

Generates a random position within the arena, away from the player and other recent spawns.

```
var player_pos := _player.global_position if _player != null else Vector3.ZERO

for _attempt: int in 20:
    var pos := Vector3(
        randf_range(arena_min.x, arena_max.x),
        ground_height + spawn_height,
        randf_range(arena_min.z, arena_max.z)
    )

    # Check minimum distance from player
    var flat_dist := Vector2(pos.x - player_pos.x, pos.z - player_pos.z).length()
    if flat_dist < min_spawn_distance:
        continue

    # Check separation from other recent spawns
    var too_close := false
    for other_pos: Vector3 in _recent_spawn_positions:
        if pos.distance_to(other_pos) < spawn_separation:
            too_close = true
            break
    if too_close:
        continue

    return pos

# Fallback: return best attempt (far from player, ignore separation)
return Vector3(
    randf_range(arena_min.x, arena_max.x),
    ground_height + spawn_height,
    randf_range(arena_min.z, arena_max.z)
)
```

**Player distance:** enemies never spawn within `min_spawn_distance` (15m) of the player. On a 44×44m play area, this leaves plenty of valid spawn space.

**Spawn separation:** enemies in the same wave don't spawn on top of each other. The `_recent_spawn_positions` array is cleared at the start of each wave.

**Spawn height:** all enemies spawn 3m above ground. Fliers (mosquito) are near their hover height and adjust naturally. Grounded enemies (croc) fall via gravity to the ground. This avoids a "pop in at ground level" look for fliers.

**Fallback:** after 20 attempts, accept any position. This prevents infinite loops in small arenas or when the player is in the center.

---

## 7. Wave Compositions (10 waves)

MVP escalation: mosquito-only intro → introduce croc → introduce boomer → mixed → climax.

| Wave | Mosquito | Croc | Boomer | Total | Design Intent |
|---|---|---|---|---|---|
| 1 | 3 | — | — | 3 | Tutorial. Learn to swing. |
| 2 | 5 | — | — | 5 | Slightly more pressure. |
| 3 | 8 | — | — | 8 | Crowd management. Build Flow. |
| 4 | 4 | 1 | — | 5 | **Introduce Croc.** Teaches dodge/punish. |
| 5 | 6 | 2 | — | 8 | Mixed combat. Croc charges through mosquito clusters. |
| 6 | 5 | 1 | 1 | 7 | **Introduce Boomer.** Priority targeting. |
| 7 | 8 | 2 | 1 | 11 | All types. Combo management. |
| 8 | 10 | 3 | 2 | 15 | Heavy pressure. Time-Stop becomes critical. |
| 9 | 12 | 4 | 2 | 18 | Peak intensity. Full horde. |
| 10 | 15 | 5 | 3 | 23 | **Climax wave.** Placeholder for boss. |

**Wave 10 note:** No boss exists yet. Wave 10 is a large swarm — the "Mosquito Lord's advance guard." When the boss brief is implemented, wave 10 should be replaced or followed by a boss encounter.

**Croc/Boomer entries before those enemies exist:** SpawnEntry with a null `enemy_scene` is skipped with a warning. Waves 4-10 function as mosquito-only waves until croc/boomer scenes are built and assigned to the SpawnEntry resources. No crashes, no workarounds needed.

### Implementation

Create the wave data as inline sub-resources on the WaveSpawner node in `world.tscn`. Each WaveData contains SpawnEntry elements with the enemy scene and count.

Set enemy_scene references:
- Mosquito → `res://src/enemies/mosquito/mosquito.tscn`
- Croc → `res://src/enemies/croc_mosquito/croc_mosquito.tscn` (null until built)
- Boomer → `res://src/enemies/boomer_mosquito/boomer_mosquito.tscn` (null until built)

---

## 8. world.tscn Modifications

### Remove manual enemies

Delete these nodes:
- `Mosquito1`
- `Mosquito2`
- `Mosquito3`

All enemies are now spawned by WaveSpawner. No manual placement.

### Add WaveSpawner

Add as a child of the root World node:

```
World (Node3D)
├── Player (instance)
├── World (geometry — unchanged)
└── WaveSpawner (Node3D)     # NEW
```

**WaveSpawner node configuration:**
- Script: `src/systems/wave_spawner.gd`
- `waves`: 10 WaveData sub-resources (compositions from §7)
- `arena_min`: Vector3(-22, 0, -22)
- `arena_max`: Vector3(22, 0, 22)
- Other exports at defaults (tunable in inspector)

---

## 9. Game Flow

### Full session flow

```
Scene loads
└── WaveSpawner._ready() → state = PRE_GAME, timer = start_delay

3 seconds pass (start_delay)
└── PRE_GAME → SPAWNING
    └── EventBus.wave_started(1, 10)
    └── Enemies spawn one by one at spawn_interval (0.3s)
    └── Queue empty → WAVE_ACTIVE

Player kills all enemies
└── _enemies_remaining hits 0
    └── EventBus.wave_cleared(1)
    └── WAVE_ACTIVE → WAVE_CLEAR, timer = delay_between_waves

4 seconds pass (delay_between_waves)
└── WAVE_CLEAR → SPAWNING (wave 2)
    └── EventBus.wave_started(2, 10)

... repeat for waves 2-10 ...

All wave 10 enemies killed
└── WAVE_CLEAR → ALL_CLEAR
    └── EventBus.all_waves_cleared

Player presses R at any time
└── GameManager.restart_scene() → full reset

Player dies (future)
└── GameManager → GAME_OVER
    └── WaveSpawner → GAME_OVER (stops spawning, enemies stay alive)
```

### What happens at ALL_CLEAR

The spawner stops. The player sits in an empty arena. Options for the developer:
1. Auto-restart after delay
2. Show victory screen (HUD brief)
3. Loop waves with increased difficulty (post-MVP)

For MVP, the spawner just emits `all_waves_cleared` and stops. GameManager can react (call `trigger_game_over(true)`) or not — the player always has R to restart.

### What happens on GAME_OVER

Spawning stops. Remaining enemies stay alive (they don't despawn). The player can press R to restart (GameManager handles this regardless of spawner state).

---

## 10. Time-Stop Compatibility

Per D-035, enemies must honor `_time_factor`. All enemy scenes built from EnemyBase already have this (the Time-Stop system broadcasts `EventBus.time_stop_changed`). Spawned enemies join the `"enemies"` group in their `_ready()` (mosquito.gd line 42: `add_to_group("enemies")`).

The spawner does NOT need any Time-Stop awareness — it spawns scenes, and each scene is self-contained.

If Time-Stop is active when a new wave starts, newly spawned enemies immediately receive the current time factor via `EventBus.time_stop_changed`. The enemy's `_ready()` should connect to this signal (already handled in EnemyBase per the time-stop brief).

---

## Dependencies

| System | File | What's Used |
|---|---|---|
| EventBus | `src/autoloads/event_bus.gd` | Wave signals, enemy_killed (for Flow — not used by spawner directly) |
| GameManager | `src/autoloads/game_manager.gd` | `game_state_changed` signal, `GameState.GAME_OVER` |
| Mosquito | `src/enemies/mosquito/mosquito.tscn` | Spawned as PackedScene |
| EnemyBase | `src/enemies/enemy_base.gd` | `enemy_died` signal for tracking |
| world.tscn | root scene | Arena geometry, player instance |

**Optional (gracefully absent):**
| System | What happens without it |
|---|---|
| Croc Mosquito scene | Croc SpawnEntries skipped with warning |
| Boomer Mosquito scene | Boomer SpawnEntries skipped with warning |

---

## What This Brief Does NOT Add

| Future System | Relationship | Why Not Now |
|---|---|---|
| Boss encounter | Would replace or follow wave 10 | Boss brief — no boss entity exists |
| Wave HUD display | Listens to EventBus wave signals | HUD brief |
| Difficulty scaling | Increase stats per wave (HP, speed, damage) | Post-MVP tuning |
| Dynamic wave generation | Procedural wave composition based on player performance | Post-MVP |
| Multiple arenas | Different arena scenes with different wave sets | Room-based levels (post-MVP) |
| Enemy spawn VFX | Visual effect at spawn position | Art/VFX pass |
| Wave-start countdown | "Wave 3 in 3... 2... 1..." | HUD brief |
| Victory screen | Display on all_waves_cleared | HUD brief |
| Arena geometry rework | Better layout for croc charges, cover positions | Level design pass |

---

## Acceptance Criteria

### SpawnEntry Resource
- [ ] `src/resources/spawn_entry.gd` exists with `class_name SpawnEntry extends Resource`
- [ ] Exports: `enemy_scene` (PackedScene), `count` (int, default 1) — all typed

### WaveData Resource
- [ ] `src/resources/wave_data.gd` exists with `class_name WaveData extends Resource`
- [ ] Export: `entries` (Array[SpawnEntry], default empty)

### EventBus
- [ ] `wave_started(wave_number: int, total_waves: int)` signal added
- [ ] `wave_cleared(wave_number: int)` signal added
- [ ] `all_waves_cleared` signal added
- [ ] Wave numbers are 1-indexed in signal emissions (for display)

### WaveSpawner Script
- [ ] `src/systems/wave_spawner.gd` exists with `class_name WaveSpawner extends Node3D`
- [ ] All type hints present, follows GDScript file organization
- [ ] Script under 400 lines

### Exports (inspector-editable)
- [ ] `waves: Array[WaveData]`
- [ ] `start_delay: float` — default 3.0
- [ ] `delay_between_waves: float` — default 4.0
- [ ] `spawn_interval: float` — default 0.3
- [ ] `arena_min: Vector3` — default (-22, 0, -22)
- [ ] `arena_max: Vector3` — default (22, 0, 22)
- [ ] `ground_height: float` — default 0.0
- [ ] `spawn_height: float` — default 3.0
- [ ] `min_spawn_distance: float` — default 15.0
- [ ] `spawn_separation: float` — default 2.0

### State Machine
- [ ] 6 states: PRE_GAME, SPAWNING, WAVE_ACTIVE, WAVE_CLEAR, ALL_CLEAR, GAME_OVER
- [ ] PRE_GAME → SPAWNING after `start_delay`
- [ ] SPAWNING → WAVE_ACTIVE when spawn queue is empty
- [ ] WAVE_ACTIVE → WAVE_CLEAR when `_enemies_remaining` reaches 0
- [ ] WAVE_CLEAR → SPAWNING (next wave) after `delay_between_waves`
- [ ] WAVE_CLEAR → ALL_CLEAR after the final wave
- [ ] GameManager GAME_OVER → GAME_OVER (stops spawning, enemies stay alive)
- [ ] `state_changed` local signal emits on every transition

### Spawning
- [ ] Enemies instantiated from SpawnEntry.enemy_scene PackedScene
- [ ] Added to `get_tree().current_scene` as children
- [ ] Spawn queue shuffled (interleaves enemy types)
- [ ] Individual enemies spawn at `spawn_interval` rate (staggered, not all at once)
- [ ] Null enemy_scene entries skipped with `push_warning` (no crash)
- [ ] Empty waves (all null scenes) advance immediately

### Spawn Positioning
- [ ] Random X/Z within `arena_min` — `arena_max` bounds
- [ ] Y = `ground_height + spawn_height`
- [ ] Minimum `min_spawn_distance` from player (flat distance check)
- [ ] Minimum `spawn_separation` between spawn positions in the same wave
- [ ] 20-attempt retry with fallback (never infinite loop)
- [ ] `_recent_spawn_positions` cleared at wave start

### Enemy Tracking
- [ ] `_enemies_remaining` incremented per valid spawn
- [ ] Connected to each spawned enemy's `enemy_died` signal
- [ ] Decremented on enemy death
- [ ] Wave clears when `_enemies_remaining` reaches 0 during WAVE_ACTIVE
- [ ] `has_signal("enemy_died")` check before connecting (graceful for non-EnemyBase scenes)

### EventBus Emissions
- [ ] `EventBus.wave_started` emits when SPAWNING begins (1-indexed wave number + total)
- [ ] `EventBus.wave_cleared` emits when all enemies in a wave are dead
- [ ] `EventBus.all_waves_cleared` emits after the final wave is cleared

### world.tscn
- [ ] Mosquito1, Mosquito2, Mosquito3 nodes removed
- [ ] WaveSpawner node added as child of root
- [ ] 10 WaveData resources configured with compositions from §7
- [ ] Mosquito SpawnEntries reference `res://src/enemies/mosquito/mosquito.tscn`
- [ ] Croc/Boomer SpawnEntries have null enemy_scene (set when those scenes exist)
- [ ] Arena geometry unchanged

### General
- [ ] No new autoloads
- [ ] Player lookup via `"player"` group (not by type)
- [ ] All scripts under 400 lines
- [ ] GameManager game_state_changed connected for GAME_OVER handling
- [ ] Compatible with Time-Stop (no spawner-side changes needed)

## References

- Architecture: `Agent Files/CLAUDE.md` §Three Layers, §Signal vs Direct Call
- GDD: `docs/gdd.md` §9 (Game Structure — MVP arena with escalating waves)
- Decisions: D-003 (5 enemy types, 3 for MVP), D-014 (room-based target, arena MVP), D-029 (croc charge), D-031 (boomer fuse)
- Enemies: `src/enemies/mosquito/mosquito.tscn`, future croc/boomer scenes
- GameManager: `src/autoloads/game_manager.gd` — game state, restart
- EventBus: `src/autoloads/event_bus.gd` — signal relay
