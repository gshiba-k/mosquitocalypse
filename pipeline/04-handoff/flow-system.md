# Flow System + FlowComponent — Handoff

## What Was Built

Flow resource mechanic rewarding aggressive play. Kill enemies to build Flow (with combo multiplier), spend it on dash and future abilities, lose it to decay during inactivity. Max Flow grants passive HP regen. Also deployed EventBus (minimal — 3 combat signals) as a prerequisite.

## Files Created

- `src/autoloads/event_bus.gd` — Global signal hub with `enemy_hit`, `enemy_killed`, `player_hit` signals (7 lines)
- `src/components/flow_component.gd` — Flow pool, decay, combo tracking, spending, HP regen (140 lines)
- `src/components/flow_component.tscn` — Node3D scene wrapper with script attached

## Files Modified

- `project.godot` — Registered EventBus as autoload
- `src/player/player.tscn` — Added HealthComponent instance (max_health=100) and FlowComponent instance (health_component_path=../HealthComponent) as Player children
- `src/player/player.gd` — Added `dash_flow_cost` export (10.0), `_flow_component` @onready, replaced `_can_spend_flow` stub to delegate to FlowComponent, gated `_start_dash()` on Flow cost (136 lines, was 131)

## How to Test

### Basic Flow Gain
1. Open project in Godot, run the scene
2. Kill mosquitoes with the weapon
3. Add a breakpoint or print in `flow_component.gd:_on_enemy_killed` to verify Flow increases
4. Alternatively, connect a temporary `print()` to `flow_changed` signal to see values in console

### Combo System
1. Kill enemies in quick succession (within 3s combo_window)
2. Verify combo streak increments and multiplier tiers change:
   - 1-2 kills: ×1.0 (15 Flow/kill)
   - 3-4 kills: ×1.5 (22.5 Flow/kill)
   - 5-9 kills: ×2.0 (30 Flow/kill)
   - 10+ kills: ×3.0 (45 Flow/kill)
3. Wait >3s between kills — combo should reset to 0

### Flow Decay
1. Build some Flow by killing enemies
2. Stop killing — after 5s (decay_delay), Flow should decrease at 8.0/sec
3. Kill again — decay timer resets, decay stops

### Dash Flow Cost
1. With 0 Flow, press Shift+WASD — dash should NOT execute
2. Kill enemies to build ≥10 Flow, then dash — should work and deduct 10 Flow
3. With FlowComponent removed from scene, dash should work freely (null fallback)

### HP Regen at Max Flow
1. Take damage somehow (or set player HealthComponent max_health lower for testing)
2. Build Flow to max (100.0) by killing enemies
3. Verify HP heals at 5.0 HP/sec while Flow stays at max
4. Spend Flow (dash) — regen should stop immediately

### EventBus Wiring
1. Verify project runs without errors (EventBus autoload loads)
2. Note: nothing emits `enemy_killed` yet — the hit feedback brief will wire EnemyBase to emit this signal. Until then, FlowComponent listens but receives no events.

**Important:** To fully test Flow gain, EnemyBase must emit `EventBus.enemy_killed` on death. This wiring is part of the hit feedback brief. Until that's deployed, FlowComponent won't receive kill events. You can test manually by calling `FlowComponent.add_flow(15.0)` from a debug script or the Godot debugger.

## Known Limitations

- **No kill events yet:** Nothing emits `EventBus.enemy_killed` — EnemyBase wiring is in the hit feedback brief. FlowComponent is fully ready to receive but won't get events until that's deployed.
- **No player_hit events yet:** Nothing emits `EventBus.player_hit` — player has no HurtboxComponent. Combo reset on damage is wired but untriggered.
- **No HUD:** Flow bar, combo display not implemented — separate HUD brief.
- **No VFX/audio:** No visual or audio feedback for Flow state changes.
- **Flat gain per kill:** All enemies give the same base Flow. Per-enemy `flow_reward` in EnemyData is post-MVP.

## Integration Notes

- **EventBus is now deployed.** The hit feedback brief should use the existing `src/autoloads/event_bus.gd` rather than creating a new one. It only needs to add its wiring (EnemyBase emitting `enemy_killed`, weapon emitting `enemy_hit`).
- **GameManager is NOT deployed.** The hit feedback brief still needs to create `src/autoloads/game_manager.gd` and register it.
- **FlowComponent signals** (`flow_changed`, `flow_full`, `flow_empty`, `combo_changed`) are local — HUD and other systems connect directly via player group lookup, not through EventBus.
- **Player now has HealthComponent.** Any system that needs player HP (future HurtboxComponent, HUD) can access it as a child of the Player node.
- **`try_spend()` vs `drain()`:** Discrete costs (dash, boomerang) use `try_spend()` (all-or-nothing). Continuous costs (Time-Stop Slash) use `drain()` (always deducts, returns false when empty).
- **`add_flow()` is public** — ready for future non-kill sources (pickups, bonuses).
