# Flow System + FlowComponent — Implementation Brief

## Scope

Three deliverables that implement the core resource mechanic rewarding aggressive play:

1. **FlowComponent** — `src/components/flow_component.gd` + `src/components/flow_component.tscn` (flow pool, decay, combo tracking, HP regen)
2. **Player scene additions** — FlowComponent + HealthComponent instances on the player
3. **Player script wiring** — replace `_can_spend_flow` stub, gate dash on Flow cost

---

## Design Summary

```
Kill enemy → EventBus.enemy_killed
└── FlowComponent._on_enemy_killed
    ├── Increment combo streak, reset combo timer
    ├── Calculate gain: base_gain_per_kill × combo_multiplier
    ├── Add to _current_flow (capped at max_flow)
    ├── Reset decay timer
    └── Emit flow_changed, possibly flow_full

No kills for combo_window seconds → combo streak resets to 0

No kills for decay_delay seconds → Flow decays at decay_rate/sec
└── If Flow hits 0 → emit flow_empty

Player takes damage → EventBus.player_hit
└── FlowComponent._on_player_hit
    └── Reset combo streak to 0 (Flow bar unchanged)

Flow at max → passive HP regen on player's HealthComponent

Dash/ability → try_spend(cost) → deduct from Flow if sufficient
Time-Stop Slash (future) → drain(amount) → continuous depletion
```

---

## Files to Create

| File | Layer | Purpose |
|---|---|---|
| `src/components/flow_component.gd` | System | Flow pool, decay, combo, spending, HP regen |
| `src/components/flow_component.tscn` | System | Scene wrapper (Node3D root, script attached) |

## Files to Modify

| File | Change |
|---|---|
| `src/player/player.tscn` | Add FlowComponent instance + HealthComponent instance as children of Player |
| `src/player/player.gd` | Add `dash_flow_cost` export, `_flow_component` @onready, replace `_can_spend_flow` stub, restructure `_start_dash` to gate on Flow |

---

## 1. FlowComponent (`src/components/flow_component.gd`)

### Scene Tree (`src/components/flow_component.tscn`)

```
FlowComponent (Node3D)
```

Single node. No children. Same pattern as HealthComponent.

### Script

```gdscript
class_name FlowComponent
extends Node3D
```

### Signals

```gdscript
signal flow_changed(current: float, max_flow: float)
signal flow_full
signal flow_empty
signal combo_changed(streak: int, multiplier: float)
```

Local signals — not relayed through EventBus. HUD and other systems connect directly to FlowComponent via player group lookup.

- `flow_changed` — emits on every gain, spend, drain, or decay tick that changes the value
- `flow_full` — emits once when `_current_flow` reaches `max_flow`
- `flow_empty` — emits once when `_current_flow` reaches 0 from above 0
- `combo_changed` — emits when streak count or multiplier tier changes

### Constants

```gdscript
const COMBO_TIERS: Array[Dictionary] = [
    { "min_streak": 1,  "multiplier": 1.0 },
    { "min_streak": 3,  "multiplier": 1.5 },
    { "min_streak": 5,  "multiplier": 2.0 },
    { "min_streak": 10, "multiplier": 3.0 },
]
```

Searched in reverse to find the highest matching tier. These are fixed tiers — the combo "levels up" at clear breakpoints. Easy for the player to read and for HUD to display ("×1.5!", "×2!", "×3!").

### @export vars

All tuning values are exports — editable in the inspector for real-time tweaking.

```gdscript
@export_group("Flow Pool")
@export var max_flow: float = 100.0

@export_group("Gain")
@export var base_gain_per_kill: float = 15.0

@export_group("Decay")
@export var decay_rate: float = 8.0
@export var decay_delay: float = 5.0

@export_group("Combo")
@export var combo_window: float = 3.0

@export_group("HP Regen")
@export var regen_rate: float = 5.0
@export var health_component_path: NodePath
```

| Export | Default | Purpose |
|---|---|---|
| `max_flow` | 100.0 | Pool cap. Single shared pool for all abilities |
| `base_gain_per_kill` | 15.0 | Flow gained per kill at ×1.0 multiplier. ~7 base kills to fill |
| `decay_rate` | 8.0 | Flow/second lost. Full bar empties in ~12.5s of inactivity |
| `decay_delay` | 5.0 | Seconds after last Flow gain before decay begins |
| `combo_window` | 3.0 | Seconds between kills before combo streak resets |
| `regen_rate` | 5.0 | HP/second healed while at max Flow |
| `health_component_path` | — | NodePath to sibling HealthComponent for HP regen. Set to `../HealthComponent` in player scene |

### Private vars

```gdscript
var _current_flow: float = 0.0
var _decay_timer: float = 0.0
var _combo_streak: int = 0
var _combo_timer: float = 0.0
var _combo_multiplier: float = 1.0
var _was_full: bool = false
var _was_empty: bool = true
var _regen_accumulator: float = 0.0
var _health: HealthComponent = null
```

### Lifecycle — `_ready()`

```
if health_component_path != NodePath(""):
    _health = get_node_or_null(health_component_path) as HealthComponent

EventBus.enemy_killed.connect(_on_enemy_killed)
EventBus.player_hit.connect(_on_player_hit)
```

EventBus is a hard dependency. If EventBus is not deployed yet, this will error. Implementation order: deploy EventBus (from hit feedback brief) before FlowComponent.

### Lifecycle — `_physics_process(delta)`

All flow logic runs in `_physics_process` — gameplay state changes on the physics tick.

```
1. Combo timer:
   if _combo_streak > 0 and _combo_timer > 0.0:
       _combo_timer -= delta
       if _combo_timer <= 0.0:
           _reset_combo()

2. Decay:
   if _decay_timer > 0.0:
       _decay_timer -= delta
   elif _current_flow > 0.0:
       var old_flow := _current_flow
       _current_flow = maxf(_current_flow - decay_rate * delta, 0.0)
       if _current_flow != old_flow:
           _emit_flow_changed()

3. HP regen at max Flow:
   if _current_flow >= max_flow and _health != null and not _health.is_dead():
       _regen_accumulator += regen_rate * delta
       if _regen_accumulator >= 1.0:
           var heal_amount: int = int(_regen_accumulator)
           _health.heal(heal_amount)
           _regen_accumulator -= float(heal_amount)
   else:
       _regen_accumulator = 0.0
```

**HP regen accumulator:** `heal()` takes int. At 5.0 HP/sec and 60fps, `regen_rate * delta ≈ 0.083` — truncating to int gives 0 every frame. The accumulator stores fractional HP and heals 1 HP every 0.2 seconds (at 5.0 HP/sec).

---

## 2. Public Methods

### `add_flow(amount: float) -> void`

Adds Flow directly. Called by `_on_enemy_killed` and available for future systems (pickups, bonuses).

```
_current_flow = minf(_current_flow + amount, max_flow)
_decay_timer = decay_delay
_emit_flow_changed()
```

Resets the decay timer on every gain — Flow only starts decaying `decay_delay` seconds after the LAST gain event.

### `try_spend(amount: float) -> bool`

Atomic check-and-spend for discrete costs (dash, boomerang). Returns false without deducting if insufficient.

```
if amount <= 0.0:
    return true
if _current_flow < amount:
    return false
_current_flow -= amount
_emit_flow_changed()
return true
```

### `drain(amount: float) -> bool`

Continuous drain for per-frame costs (Time-Stop Slash). Always deducts whatever is available. Returns false when depleted — the caller should deactivate the ability.

```
if _current_flow <= 0.0:
    return false
_current_flow = maxf(_current_flow - amount, 0.0)
_emit_flow_changed()
return _current_flow > 0.0
```

Difference from `try_spend`: `drain()` always takes, even partial amounts. `try_spend()` is all-or-nothing.

### `get_current_flow() -> float`

```
return _current_flow
```

### `get_max_flow() -> float`

```
return max_flow
```

### `get_combo_streak() -> int`

```
return _combo_streak
```

### `get_combo_multiplier() -> float`

```
return _combo_multiplier
```

### `get_flow_ratio() -> float`

```
return _current_flow / max_flow if max_flow > 0.0 else 0.0
```

Convenience for HUD — returns 0.0 to 1.0.

---

## 3. Event Handlers

### `_on_enemy_killed(_enemy: Node3D, _enemy_data: EnemyData, _death_position: Vector3) -> void`

Called when any enemy dies (via EventBus).

```
1. Increment combo:
   _combo_streak += 1
   _combo_timer = combo_window

2. Recalculate multiplier:
   var new_multiplier := _calculate_combo_multiplier()
   var multiplier_changed := new_multiplier != _combo_multiplier
   _combo_multiplier = new_multiplier

3. Add Flow:
   var gain := base_gain_per_kill * _combo_multiplier
   add_flow(gain)

4. Emit combo signal if tier changed:
   if multiplier_changed:
       combo_changed.emit(_combo_streak, _combo_multiplier)
   else:
       combo_changed.emit(_combo_streak, _combo_multiplier)
```

Emit `combo_changed` on every kill (streak count always changes). The HUD needs the updated streak count even if the multiplier tier hasn't changed.

### `_on_player_hit(_damage: int, _source_position: Vector3) -> void`

Called when the player takes damage (via EventBus). Nothing emits `player_hit` yet — this is ready for when the player gets a HurtboxComponent.

```
_reset_combo()
```

Resets the combo streak and multiplier. Does NOT reduce the Flow bar — taking damage breaks momentum (combo), not accumulated resource (Flow). This is per D-005.

---

## 4. Private Methods

### `_calculate_combo_multiplier() -> float`

Searches COMBO_TIERS in reverse for the highest tier matching the current streak.

```
for i in range(COMBO_TIERS.size() - 1, -1, -1):
    if _combo_streak >= COMBO_TIERS[i]["min_streak"]:
        return COMBO_TIERS[i]["multiplier"]
return 1.0
```

### `_reset_combo() -> void`

```
if _combo_streak == 0:
    return
_combo_streak = 0
_combo_timer = 0.0
_combo_multiplier = 1.0
combo_changed.emit(_combo_streak, _combo_multiplier)
```

Early return prevents redundant signal emission if combo is already at 0.

### `_emit_flow_changed() -> void`

Handles `flow_changed` and the edge-triggered `flow_full` / `flow_empty` signals.

```
flow_changed.emit(_current_flow, max_flow)

var is_full := _current_flow >= max_flow
if is_full and not _was_full:
    flow_full.emit()
_was_full = is_full

var is_empty := _current_flow <= 0.0
if is_empty and not _was_empty:
    flow_empty.emit()
_was_empty = is_empty
```

`flow_full` and `flow_empty` are edge-triggered — they emit once on the transition, not every frame while at max/zero. This prevents signal spam during sustained max Flow or sustained zero Flow.

### Estimated size: ~140 lines

---

## 5. Player Scene Modifications (`src/player/player.tscn`)

Add two component instances as children of Player:

```
Player (CharacterBody3D)
├── CollisionShape3D                   # existing
├── Head (Node3D)                      # existing
│   ├── Camera3D                       # existing
│   └── MeleeDetector (ShapeCast3D)    # existing
├── SandalWeapon (CanvasLayer)         # existing
│   ├── WeaponPivot (Node2D)           # existing
│   │   └── WeaponSprite              # existing
│   └── Reticle (Node2D)              # existing
├── HealthComponent                    # NEW — instance of health_component.tscn
└── FlowComponent                      # NEW — instance of flow_component.tscn
```

### HealthComponent instance

- Instance of `src/components/health_component.tscn`
- `max_health` = 100

This enables HP regen and prepares the player for future damage-taking (when HurtboxComponent is added). No script changes needed — HealthComponent works out of the box.

### FlowComponent instance

- Instance of `src/components/flow_component.tscn`
- `health_component_path` = `../HealthComponent`
- All other exports at defaults (tweakable in inspector)

---

## 6. Player Script Modifications (`src/player/player.gd`)

### Change 1: Add dash_flow_cost export

Add to the Dash export group (after `dash_duration`):

```gdscript
@export var dash_flow_cost: float = 10.0
```

### Change 2: Add FlowComponent @onready

Add to @onready vars section (after `_camera`):

```gdscript
@onready var _flow_component: FlowComponent = get_node_or_null("FlowComponent") as FlowComponent
```

Uses `get_node_or_null` so the player doesn't crash if FlowComponent is removed for testing. If null, `_can_spend_flow` returns true (everything free).

### Change 3: Replace `_can_spend_flow` stub

Replace lines 121-122:

**Before:**
```gdscript
func _can_spend_flow(_amount: float) -> bool:
    return true
```

**After:**
```gdscript
func _can_spend_flow(amount: float) -> bool:
    if _flow_component == null:
        return true
    return _flow_component.try_spend(amount)
```

When FlowComponent exists, it does the real check-and-spend. When absent (testing, or component removed), everything is free.

### Change 4: Gate dash on Flow cost

Restructure `_start_dash()` to check Flow BEFORE executing the dash. Currently, `_can_spend_flow(0.0)` is called at line 117 AFTER the dash velocity and timer are already set — the return value is ignored and the amount is 0.0.

**Before** (lines 101-118):
```gdscript
func _start_dash() -> void:
    var input_dir: Vector2 = Input.get_vector(
        "move_left", "move_right", "move_forward", "move_back"
    )
    var direction: Vector3
    if input_dir == Vector2.ZERO:
        direction = -_head.transform.basis.z
    else:
        direction = (
            _head.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
        ).normalized()
    direction.y = 0.0
    direction = direction.normalized()
    _dash_velocity = direction * dash_speed
    _dash_timer = dash_duration
    _is_dashing = true
    _can_spend_flow(0.0)
    dashed.emit(direction)
```

**After:**
```gdscript
func _start_dash() -> void:
    if not _can_spend_flow(dash_flow_cost):
        return
    var input_dir: Vector2 = Input.get_vector(
        "move_left", "move_right", "move_forward", "move_back"
    )
    var direction: Vector3
    if input_dir == Vector2.ZERO:
        direction = -_head.transform.basis.z
    else:
        direction = (
            _head.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
        ).normalized()
    direction.y = 0.0
    direction = direction.normalized()
    _dash_velocity = direction * dash_speed
    _dash_timer = dash_duration
    _is_dashing = true
    dashed.emit(direction)
```

Changes:
- `_can_spend_flow(dash_flow_cost)` moved to the first line — gates the entire dash
- Early return if Flow is insufficient
- Removed the old `_can_spend_flow(0.0)` call from line 117

---

## 7. Flow Economy Analysis

With default values, here's how the economy plays out:

### Filling the bar

| Combo tier | Gain per kill | Kills to fill (from 0) |
|---|---|---|
| ×1.0 (streak 1-2) | 15.0 | 7 kills |
| ×1.5 (streak 3-4) | 22.5 | 5 kills |
| ×2.0 (streak 5-9) | 30.0 | 4 kills |
| ×3.0 (streak 10+) | 45.0 | 3 kills |

A sustained killing spree fills the bar fast. Starting from cold (no combo), 7 kills over 21 seconds (3s combo window × 7) fills it. With the decay delay at 5 seconds and a 3-second combo window, the player has a generous buffer between kills.

### Spending

| Ability | Cost | Times at full bar |
|---|---|---|
| Dash | 10.0 | 10 dashes |
| Time-Stop Slash (future) | ~15.0/sec drain | ~6.5 seconds |
| Boomerang (future) | TBD | — |

### Decay pressure

At 8.0 Flow/sec decay (after 5s grace): a full bar (100) empties in 12.5 seconds of complete inactivity. One kill at ×1.0 (15 Flow) buys ~1.9 seconds of decay. The 5-second grace period after the last kill gives a generous breathing room before the pressure kicks in.

### HP regen reward

At max Flow: 5.0 HP/sec = 20 seconds to fully heal (100 HP). This is significant but not overpowered — the player must sustain max Flow (continuous killing, no damage, no spending) to benefit. Spending any Flow for a dash or ability stops the regen.

---

## Dependencies

This brief assumes these are already implemented:

| System | File | What's Used |
|---|---|---|
| EventBus | `src/autoloads/event_bus.gd` | `enemy_killed`, `player_hit` signals |
| HealthComponent | `src/components/health_component.gd` | `heal()`, `is_dead()` |
| Player controller | `src/player/player.gd` | `_can_spend_flow` stub, `_start_dash`, `dashed` signal |

**Critical:** EventBus must be deployed before FlowComponent. FlowComponent connects to EventBus signals in `_ready()` — it will error if EventBus doesn't exist.

If the Implementation agent builds this before the hit feedback brief deploys EventBus, they must implement EventBus first (just the `src/autoloads/event_bus.gd` file + project.godot registration). The signals FlowComponent needs (`enemy_killed`, `player_hit`) are defined in the hit feedback brief §1.

---

## What This Brief Does NOT Add

| Future System | Relationship | Why Not Now |
|---|---|---|
| Player HurtboxComponent | Would emit `EventBus.player_hit` → breaks combo | Player can't take damage yet — separate brief |
| Time-Stop Slash | Calls `drain()` per frame for continuous Flow cost | Separate time-stop brief |
| Boomerang alt-fire | Calls `try_spend()` for throw cost | Separate boomerang brief |
| Flow HUD display | Connects to `flow_changed`, `combo_changed` signals | HUD brief |
| Flow VFX (glow, particles at max) | Visual feedback for Flow state | Art/VFX pass |
| Flow audio (combo sound escalation) | Audio feedback for combo tier changes | Audio brief |
| Per-enemy Flow gain | EnemyData field for flow_reward instead of flat base | Post-MVP tuning |
| Flow gain from non-kill sources | Pickups, environmental, abilities | Post-MVP — `add_flow()` method is ready |

---

## Acceptance Criteria

### FlowComponent Scene + Script
- [ ] `src/components/flow_component.tscn` exists with Node3D root, script attached
- [ ] `src/components/flow_component.gd` exists with `class_name FlowComponent extends Node3D`
- [ ] All type hints present, follows GDScript file organization
- [ ] Script under 400 lines

### Exports (all inspector-editable for real-time tweaking)
- [ ] `max_flow: float` — default 100.0
- [ ] `base_gain_per_kill: float` — default 15.0
- [ ] `decay_rate: float` — default 8.0
- [ ] `decay_delay: float` — default 5.0
- [ ] `combo_window: float` — default 3.0
- [ ] `regen_rate: float` — default 5.0
- [ ] `health_component_path: NodePath` — set per instance

### Signals
- [ ] `flow_changed(current: float, max_flow: float)` emits on every flow value change
- [ ] `flow_full` emits once when flow reaches max (edge-triggered, not every frame)
- [ ] `flow_empty` emits once when flow reaches 0 (edge-triggered)
- [ ] `combo_changed(streak: int, multiplier: float)` emits on every kill and on combo reset

### Flow Gain
- [ ] Listens to `EventBus.enemy_killed` — adds `base_gain_per_kill × combo_multiplier` flow
- [ ] Flow capped at `max_flow`
- [ ] Each gain resets the decay timer to `decay_delay`

### Combo System
- [ ] `_combo_streak` increments on each kill
- [ ] `_combo_timer` resets to `combo_window` on each kill
- [ ] When `_combo_timer` expires without a kill, streak resets to 0 and multiplier to 1.0×
- [ ] Multiplier tiers: 1-2 → 1.0×, 3-4 → 1.5×, 5-9 → 2.0×, 10+ → 3.0×
- [ ] Tiers defined as const array, searched in reverse
- [ ] `EventBus.player_hit` resets combo streak (not the Flow bar)
- [ ] `combo_changed` emits on streak change and on reset

### Flow Decay
- [ ] Decay begins `decay_delay` seconds after the last Flow gain event
- [ ] Decay rate is constant at `decay_rate` Flow/second
- [ ] Decay stops at 0 (no negative Flow)
- [ ] `flow_empty` emits when Flow reaches 0

### Flow Spending
- [ ] `try_spend(amount) -> bool` — returns false without spending if insufficient Flow
- [ ] `try_spend(amount) -> bool` — deducts and returns true if sufficient
- [ ] `try_spend` with amount ≤ 0 returns true without deducting
- [ ] `drain(amount) -> bool` — always deducts (down to 0), returns false when depleted
- [ ] Both methods emit `flow_changed`
- [ ] Both methods trigger `flow_empty` edge signal when appropriate

### HP Regen
- [ ] When Flow is at max and `_health` is not null and not dead, heals at `regen_rate` HP/sec
- [ ] Uses accumulator to handle fractional HP (regen_rate × delta < 1.0 per frame)
- [ ] Regen stops immediately when Flow drops below max
- [ ] Regen stops when HealthComponent is dead
- [ ] Accumulator resets to 0 when regen stops
- [ ] Gracefully handles missing HealthComponent (no regen, no crash)

### Public Getters
- [ ] `get_current_flow() -> float`
- [ ] `get_max_flow() -> float`
- [ ] `get_combo_streak() -> int`
- [ ] `get_combo_multiplier() -> float`
- [ ] `get_flow_ratio() -> float` (0.0 to 1.0)

### Player Scene
- [ ] HealthComponent instance added to player scene, `max_health = 100`
- [ ] FlowComponent instance added to player scene
- [ ] FlowComponent `health_component_path` set to `../HealthComponent`

### Player Script
- [ ] `dash_flow_cost: float = 10.0` export added (Dash group)
- [ ] `_flow_component` @onready resolves FlowComponent via `get_node_or_null`
- [ ] `_can_spend_flow` replaced: delegates to `_flow_component.try_spend()`, returns true if component absent
- [ ] `_start_dash()` gates on `_can_spend_flow(dash_flow_cost)` BEFORE executing dash
- [ ] Old `_can_spend_flow(0.0)` call removed from post-dash position
- [ ] Dash does not execute if Flow is insufficient

### General
- [ ] No new autoloads
- [ ] Component works attached to any Node3D (no parent type references)
- [ ] EventBus signals connected in `_ready()` (EventBus must be deployed first)
- [ ] No modifications to HealthComponent, EnemyBase, or weapon scripts

## References

- Architecture: `Agent Files/CLAUDE.md` §Component Pattern, §Three Layers, §Signal vs Direct Call
- GDD: `docs/gdd.md` §7 (Flow System), §3 (Core Gameplay — the loop)
- Decisions: D-005 (kill-based flow, single pool, decay, max → regen), D-006 (time-stop continuous drain), D-019 (dash costs Flow)
- Player controller: `src/player/player.gd` — `_can_spend_flow` stub at line 121, `_start_dash` at line 101
- Hit feedback brief: `pipeline/03-ready/hit-feedback-system.md` — EventBus signals (§1)
- Combat components: `pipeline/03-ready/combat-components.md` — HealthComponent interface
