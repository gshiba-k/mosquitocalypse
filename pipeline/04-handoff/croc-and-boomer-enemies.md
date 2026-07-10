# Crocodile Mosquito + Boomer Mosquito — Handoff

## What Was Built

Two new enemy types, a reusable EnemyBase foundation with shared movement helpers and a generic buff system, wave spawner integration for both types, and a bug fix in the time-stop system.

### EnemyBase Refactor
- Added movement helpers: `_apply_gravity`, `_apply_hover`, `_seek_player_horizontal`, `_compute_separation`, `_face_player`
- Added buff system: `apply_buff`, `_tick_buff`, `get_speed_multiplier`, `get_attack_speed_multiplier` with refresh/expiry model
- All existing functionality preserved: knockback, damage flash, scale punch, death VFX, time-stop factor

### Mosquito Migration
- Replaced local `_apply_hover`, `_compute_separation`, `_face_player` with base class versions
- Chase movement now routes through `_seek_player_horizontal` (includes buff multiplier)
- Attack cooldown now divided by `get_attack_speed_multiplier()`
- Added `_tick_buff(delta)` call — mosquitoes are now buffable
- Net behavior with no buff active: identical to previous

### Crocodile Mosquito (Grounded Charger)
- 7-state machine: IDLE / CHASE / CHARGE_WINDUP / CHARGING / ATTACK / RECOVERY / DEAD
- Grounded movement (gravity, no hover), walks at 2.0 speed
- Charge: 0.7s windup with red flash telegraph → locked-direction charge at 12.0 speed → recovery
- Wall-bonk detection via `get_slide_collision` → longer recovery (2.5s vs 1.5s)
- Melee bite at close range when charge is on cooldown (12 dmg, 1.5s cooldown)
- Charge damage: 22, once per charge (HitboxComponent dedup)
- All timers scale with `_time_factor`, velocity `*= _time_factor` before `move_and_slide()`
- Runtime placeholder: dark green 1m square (generated if no texture assigned)

### Boomer Mosquito (Flying Buffer)
- 3-state machine: IDLE / REPOSITION / EXPLODING
- Flier that repositions toward enemy cluster centroid, never seeks player
- BuffAura child continuously buffs nearby enemies (speed ×1.5, attack ×1.5)
- Death override: emits kill signal immediately, enters 2s fuse with pulsing sprite
- During fuse: physics stays live (gravity + horizontal damp), knockback can push it
- At fuse end: spawns BuffCloud at current (possibly pushed) position, then queue_free
- BuffCloud: lingering Node3D with its own BuffAura + Timer, buffs for 8s then frees
- Runtime placeholder: orange 0.6m square (generated if no texture assigned)

### Wave Spawner Integration
- Wired `croc_mosquito.tscn` into all croc SpawnEntries (waves 4–10)
- Wired `boomer_mosquito.tscn` into all boomer SpawnEntries (waves 6–10)
- Full escalation table now active: mosquito-only (1–3), +croc (4–5), +boomer (6–10)

### Time-Stop Freed-Instance Crash Fix
- `time_stop_marker.gd`: removed typed `Node3D` annotation from enemy assignments in `get_pending_slash_draw_data` and `get_mark_draw_data` — GDScript 4 validates types on assignment, crashing before `is_instance_valid()` could guard
- `time_stop_system.gd`: same fix in `_consume_mark`
- Root cause: croc uses EnemyBase's 0.3s real-time `queue_free` timer (not the Mosquito's long death spiral), so the croc could be freed while still marked in the time-stop overlay

## Files Created/Modified

### Created
- `src/enemies/croc_mosquito/croc_mosquito.gd` — charger state machine (221 lines)
- `src/enemies/croc_mosquito/croc_mosquito.tscn` — CharacterBody3D, CapsuleShape3D(0.6×1.4)
- `src/enemies/boomer_mosquito/boomer_mosquito.gd` — buffer state machine (197 lines)
- `src/enemies/boomer_mosquito/boomer_mosquito.tscn` — CharacterBody3D, SphereShape3D(0.4)
- `src/enemies/boomer_mosquito/buff_aura.gd` — Area3D buff applicator (40 lines)
- `src/enemies/boomer_mosquito/buff_aura.tscn` — Area3D, mask=4 (enemies)
- `src/enemies/boomer_mosquito/buff_cloud.gd` — lingering death cloud (25 lines)
- `src/enemies/boomer_mosquito/buff_cloud.tscn` — Node3D + BuffAura + Timer + GPUParticles3D stub
- `data/enemies/croc_mosquito.tres` — 40 HP, 2.0 speed, 12 bite dmg
- `data/enemies/boomer_mosquito.tres` — 18 HP, 3.0 speed, 0 dmg

### Modified
- `src/enemies/enemy_base.gd` — shared helpers + buff system (194 lines)
- `src/enemies/mosquito/mosquito.gd` — migrated to base helpers (202 lines)
- `world.tscn` — wired croc + boomer scenes into wave SpawnEntries
- `src/systems/time_stop_marker.gd` — freed-instance crash fix (2 locations)
- `src/systems/time_stop_system.gd` — freed-instance crash fix (1 location)

## How to Test

1. **Mosquito regression:** Verify chase, sting, death spiral, jitter, separation behave exactly as before.
2. **Croc basic:** Crocs appear as dark green squares, chase at walking speed, telegraph (red flash) and charge in a straight line. Charge deals 22 dmg once. Recovery lasts 1.5s.
3. **Croc wall-bonk:** Lure a Croc to charge into a wall — enters longer recovery (2.5s).
4. **Croc bite:** Stand point-blank while charge is on cooldown — Croc bites (12 dmg, 1.5s cooldown).
5. **Boomer positioning:** Boomers appear as orange squares, hover toward enemy clusters, never chase the player.
6. **Boomer buff:** Mosquitoes near a Boomer move/attack visibly faster (×1.5). Buff wears off ~0.2s after leaving aura.
7. **Boomer death fuse:** Kill the Boomer — it pulses for ~2s, spawns a cloud, disappears. Kill registers immediately.
8. **Boomer knockback during fuse:** Hit the fusing Boomer to push it. Cloud spawns at the pushed position.
9. **Buff cloud:** Buffs enemies inside for 8s, then disappears. Enemies leaving lose the buff.
10. **Wave escalation:** Waves 1–3 mosquito-only, wave 4 introduces 1 croc, wave 6 introduces 1 boomer. Counts scale up to wave 10.
11. **Time-stop with crocs:** Mark enemies, kill a croc just before activating time-stop — should NOT crash.

## Known Limitations

- Sprite3D visuals are runtime-generated colored squares — need art assets.
- GPUParticles3D on BuffCloud has `emitting = false` and no process material — visual placeholder only.
- Croc charge windup telegraph is a basic red modulate flash — needs proper animation.
- Boomer fuse visual is a sine-wave scale pulse — needs proper inflate/warning animation.
- HurtboxComponent and HitboxComponent collision shapes need to be configured in the editor (follows existing Mosquito pattern — enemy→player damage via hitbox overlap is not yet functional for any enemy type).
- Croc `charge_turn_speed` defaults to 0.5 — may need tuning. Set to 0.0 for perfectly locked charges.

## Integration Notes

- **Wave Spawner:** Both enemies use standard EnemyBase pattern — instance the `.tscn`, they auto-join "enemies" group and emit `enemy_died` / `EventBus.enemy_killed`. No special wiring needed.
- **Buff System:** Any EnemyBase subclass is automatically buffable. The BuffAura targets physics layer 3 (enemies, value 4). New enemy types just need `collision_layer = 4` and they'll be buffed.
- **EnemyData unchanged:** Per-type tuning is on `@export` vars on each script, not in the `.tres`. Balance without touching code by editing exports in the inspector.
- **Time-Stop:** The freed-instance fix applies to all enemy types. Any enemy that queue_frees while marked is now handled gracefully (mark skipped, no crash).
- **No new autoloads, no Manager calls.** Pure System layer.
