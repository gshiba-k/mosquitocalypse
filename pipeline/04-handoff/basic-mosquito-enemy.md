# Basic Mosquito Enemy — Handoff

## What Was Built

The first hittable, killable enemy: a hovering mosquito with IDLE/CHASE/ATTACK/DEAD states, sine-wave flight, sting attack, and death cleanup. Also built the EnemyData resource system and EnemyBase class that all future enemies will extend.

Added `reset()` method to HealthComponent so EnemyBase can sync health from EnemyData at runtime.

### Post-Brief Testing Fixes

- **Vertical tracking:** `_apply_hover()` now takes a `base_y` parameter. IDLE uses fixed `hover_height`. CHASE/ATTACK track `player.y + hover_height` so mosquitoes ascend to reach elevated players instead of slamming into walls.
- **Separation steering:** Mosquitoes join the `"enemies"` group. Each frame they compute a repulsion vector from nearby enemies within `separation_radius` (2m), scaled by `separation_force` (3.0). Prevents stacking when multiple mosquitoes converge on the player.
- **Insect jitter:** Two offset sine waves at irrational-ratio frequencies (1.7, 1.3) applied along the mosquito's local right axis and world up. Each mosquito gets a random phase offset at spawn so they don't jitter in sync. Lateral sway + vertical wobble only — no forward/backward displacement. Tunable via `jitter_strength` (1.5) and `jitter_frequency` (12.0) exports.

## Files Created/Modified

- `src/resources/enemy_data.gd` — EnemyData resource class: display_name, max_health, move_speed, damage, attack_range, attack_cooldown (10 lines)
- `data/enemies/mosquito.tres` — Mosquito stat values (10 HP, 4.0 speed, 5 dmg, 1.8 range, 2.0s cooldown)
- `src/enemies/enemy_base.gd` — Shared base class: player lookup via group, _setup_from_data, _die with delay, utility methods (47 lines)
- `src/enemies/mosquito/mosquito.gd` — Mosquito behavior: 4-state machine, hover flight with vertical tracking, sting attack, idle drift, separation steering, insect jitter (189 lines)
- `src/enemies/mosquito/mosquito.tscn` — Mosquito scene: CharacterBody3D + SphereShape3D + Sprite3D (billboard icon.svg) + HealthComponent + HurtboxComponent (mask=player attacks) + HitboxComponent (layer=enemy attacks)
- `src/components/health_component.gd` — Added `reset(new_max: int)` method (52 lines, was 46)
- `world.tscn` — Added Player to group "player", placed 3 mosquito instances at (5,2,-5), (-8,2,5), (10,2,-10)

## How to Test

1. Run the project (F5)
2. **Idle state:** Mosquitoes hover in place with gentle drift, sine-wave bobbing, and insect jitter
3. **Detection:** Walk toward a mosquito — it should start chasing when within 20m
4. **Chase:** Mosquito flies directly at the player at speed 4.0 (slightly slower than walk)
5. **Vertical tracking:** Climb onto a box — mosquitoes ascend to match, sliding up wall faces via move_and_slide
6. **Attack:** When mosquito reaches attack range (1.8m), it stings (hitbox flashes active for 0.2s)
7. **Cooldown:** After stinging, waits 2.0s before next sting
8. **Separation:** Multiple mosquitoes converging on the player should fan out around them, not stack
9. **Jitter:** Mosquitoes sway laterally and wobble vertically — no forward/backward displacement
10. **Hysteresis:** Back away from attack range — mosquito returns to chase. Run far enough (>30m) — mosquito returns to idle
11. **No player crash:** If you remove the Player from the "player" group, mosquitoes should idle harmlessly (no errors)
12. **Death:** Currently no way to kill mosquitoes (player has no weapon hitbox yet) — but the plumbing is ready for when melee combat is implemented. You can test via the debugger: call `$HealthComponent.take_damage(10)` on a mosquito.
13. **Sprite:** Mosquitoes appear as billboarded sprites, always facing the camera

## Known Limitations

- No way to damage mosquitoes in gameplay yet — player needs a weapon with HitboxComponent (melee brief)
- Placeholder visual: Godot icon.svg scaled down — real sprites come from art pipeline (D-020)
- No pathfinding — mosquitoes fly in straight lines, can get stuck behind complex geometry (vertical tracking helps with platforms but not around corners)
- No death VFX or sound — future hit feedback and audio briefs
- No knockback on hit
- Hover height in IDLE is absolute world Y — fine for flat arena. CHASE/ATTACK track player altitude dynamically.

## Integration Notes

- **Melee weapon:** Player needs a HitboxComponent on collision_layer 4 (player attacks). When its hitbox overlaps a mosquito's HurtboxComponent (mask=4), damage flows automatically through the component plumbing.
- **Wave spawner:** Instantiate `mosquito.tscn`, set `enemy_data`, connect `enemy_died` signal for wave tracking.
- **EventBus:** Connect `enemy_died` to `EventBus.enemy_killed` for Flow gain and scoring.
- **Audio:** Connect to HitboxComponent's `hit_landed` for sting sound, HealthComponent's `died` for death splat.
- **New enemy types:** Extend EnemyBase, override `_setup_from_data()` and `_die()`, create a new EnemyData .tres with different stats.
