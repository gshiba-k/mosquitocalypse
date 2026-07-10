# Player HurtboxComponent Wiring — Handoff

## What Was Built

Wired the player to receive damage from enemies via the existing HurtboxComponent, with directional knockback, Time-Stop invulnerability gating, and a game over sequence with on-screen text + R to restart.

### Player Damage Reception
- HurtboxComponent instanced on player (CapsuleShape3D r=0.5, h=1.8, collision_mask=16 for enemy attacks)
- Transform matches the player's physics CollisionShape3D (y=0.9)
- Slightly larger radius (0.5 vs 0.4) for generous hit detection
- `health_component_path` routes damage to the existing HealthComponent

### Knockback
- `_on_hurt_received` computes horizontal knockback direction (away from attacker)
- Fallback pushes backward if positions overlap
- `hit_knockback_force` (8.0) and `knockback_decay` (10.0) tunable in inspector
- Applied before `move_and_slide()`, decays via lerp each frame

### EventBus Integration
- `EventBus.player_hit` emitted on every hit — triggers FlowComponent combo reset, DamageFlash, CameraShaker trauma, hurt sound (all pre-existing downstream systems)

### Time-Stop Invulnerability
- `_on_invulnerability_changed` now disables the hurtbox CollisionShape3D during Time-Stop
- No `area_entered` events fire while shape is disabled — zero damage path

### Game Over
- When HealthComponent HP reaches 0: `_on_player_died` disables physics processing, locks attacks, calls `GameManager.trigger_game_over(false)`
- GameOverOverlay (CanvasLayer layer 25, process_mode ALWAYS) shows "GAME OVER" + "Press R to restart"
- R-key restart handled by existing GameManager logic

## Files Created/Modified

### Created
- `src/player/game_over_overlay.gd` — game over display (11 lines)

### Modified
- `src/player/player.gd` — hurtbox wiring, knockback, death, invulnerability (233 lines)
- `src/player/player.tscn` — HurtboxComponent instance + GameOverOverlay node tree

## How to Test

1. **Take damage:** Let a mosquito sting you — HP bar should decrease, red flash triggers, camera shakes, hurt sound plays, Flow combo resets.
2. **Knockback:** On hit, player should be pushed away from the attacker horizontally. Movement resumes smoothly (knockback decays).
3. **Multiple hits:** Multiple mosquitoes stinging simultaneously each deal damage independently (no i-frames — noted as future design decision in brief).
4. **Game over:** Let HP reach 0 — player freezes, "GAME OVER" appears in red text, mouse cursor shows. Press R to restart.
5. **Time-Stop invulnerability:** Activate time-stop — enemies should not be able to damage the player during marking/execution. After time-stop ends, damage works normally.
6. **Croc damage:** Let a croc bite or charge you — same damage/knockback/feedback flow.
7. **Inspector tuning:** Adjust `hit_knockback_force` and `knockback_decay` in the Player inspector to tune feel.

## Known Limitations

- No i-frames (post-hit invincibility). Multiple simultaneous stings deal damage in one frame. Documented as an open design question in the brief.
- Enemy HitboxComponent collision shapes still need editor configuration for enemy→player overlap detection to work (same note from croc/boomer handoff).
- Game over overlay uses default Godot font — needs styled font when art pass happens.

## Integration Notes

- **No script modifications** to HurtboxComponent or HealthComponent — pure wiring.
- **Signal flow:** Enemy HitboxComponent (layer 16) overlaps Player HurtboxComponent (mask 16) → HurtboxComponent routes to HealthComponent → health_changed/died signals fire → player handles knockback + game over.
- **Downstream systems fire automatically** via `EventBus.player_hit`: DamageFlash, CameraShaker, FlowComponent, hurt sound — all pre-existing, no changes needed.
- **GameManager.trigger_game_over** sets GAME_OVER state, releases mouse, emits `game_over_triggered` → overlay shows. WaveSpawner also listens and stops spawning.
