# Mosquitocalypse — Project State

**Last Updated:** 2026-07-08
**Current Phase:** **Phase 0 — Foundation / MVP**
**Version:** **v0.0.2-wip** — Core combat with full feel. Movement, weapon, enemies, Flow, hit feedback (hitstop/shake/knockback/flash/particles/recoil), 3 autoloads.

---

## Systems Status

| System | Status | Notes |
|---|---|---|
| Project Structure | ✅ Done | Folder scaffolding, CLAUDE.md, pipeline, tracking, agent files |
| FPS Controller | ✅ Done | CharacterBody3D + CapsuleShape3D, WASD, mouse look, jump, head bob (idle recovery + forward axis), directional dash. 128 lines. |
| Combat Components | ✅ Done | HealthComponent (40 lines), HitboxComponent (30 lines), HurtboxComponent (27 lines). Full hit registration flow with dedup. |
| Enemies — Mosquito | ✅ Done | 4-state machine (IDLE/CHASE/ATTACK/DEAD), hover flight with vertical tracking, sting attack, separation steering, insect jitter. 189 lines. |
| EnemyData Resource | ✅ Done | src/resources/enemy_data.gd + data/enemies/mosquito.tres |
| Enemy Base Class | ✅ Done | src/enemies/enemy_base.gd — shared base, player lookup via group, death handling. 47 lines. |
| Melee Combat | ✅ Done | ShapeCast3D auto-aim + dot-product arc filter. Camera-pitch swing direction (D-033). Reticle with directional tick marks. 215 lines. |
| Weapons — Fly Swatter | ✅ Done | CanvasLayer + AnimatedSprite2D. External SpriteFrames. WeaponData resource. 4 bob presets. Boomerang alt-fire stubbed. |
| WeaponData Resource | ✅ Done | src/resources/weapon_data.gd + data/weapons/swatter.tres + swatter_frames.tres |
| Reticle | ✅ Done | src/ui/reticle.gd — center dot + directional ticks, target lock color. 42 lines. |
| Flow System | ✅ Done | FlowComponent (140 lines) — combo tiers, decay, try_spend/drain, HP regen. EventBus deployed (7 lines). |
| Time-Stop Slash | ✅ Done | Per-entity time factor, proximity brush, exit ramp, flash-snapshot entry. Player locked during effect (D-041). Needs runtime test. |
| Enemies — Croc | ✅ Done | 7-state charger, grounded, charge+bite, wall-bonk. 221 lines. Time-factor aware. |
| Enemies — Boomer | ✅ Done | 3-state buffer, buff aura+cloud, 2s death fuse (pushable). 197 lines. Wave spawner wired. |
| Boss | 💤 Not Started | Mosquito Lord (simplified for MVP) |
| Arena / Waves | 💤 Not Started | Single arena, escalating waves |
| HUD | ✅ Done | HP bar (flash+punch), Flow bar (glow+regen tag), combo (tier escalation), kills, wave label. CanvasLayer 15. 235 lines. |
| Hit Feedback | ✅ Done | 6 channels: hitstop, shake, knockback, flash+hurt+scale, particles, recoil. GameManager + AudioManager deployed. |
| Gadgets | 💤 Not Started | Post-MVP |
| Room-Based Levels | 💤 Not Started | Post-MVP |
| Audio | 💤 Not Started | SFX + music |
| Save/Load | 💤 Not Started | Post-MVP |

---

## Architecture State

| File | Layer | Lines | Health |
|---|---|---|---|
| src/player/player.gd | System | 128 | ✅ Clean — exports, head bob, dash, Flow stub |
| src/components/health_component.gd | System | 52 | ✅ Clean — includes reset() for runtime init |
| src/components/hitbox_component.gd | System | 30 | ✅ Clean |
| src/components/hurtbox_component.gd | System | 27 | ✅ Clean |
| src/enemies/enemy_base.gd | System | 47 | ✅ Clean |
| src/enemies/mosquito/mosquito.gd | System | 189 | ✅ Clean — separation, jitter, vertical tracking |
| src/resources/enemy_data.gd | Data | 10 | ✅ Clean |
| src/resources/weapon_data.gd | Data | 9 | ✅ Clean |
| src/weapons/sandal_weapon.gd | System | 215 | ✅ Clean — auto-aim, damage, bob, reticle |
| src/ui/reticle.gd | System | 42 | ✅ Clean — directional ticks, target lock |
| src/components/flow_component.gd | System | 140 | ✅ Clean — combo, decay, spend, regen |
| src/autoloads/event_bus.gd | Manager | 7 | ✅ Clean — enemy_hit, enemy_killed, player_hit |
| src/autoloads/game_manager.gd | Manager | 119 | ✅ Clean — state, pause, restart, hitstop, kills/score |
| src/autoloads/audio_manager.gd | Manager | 28 | ✅ Clean — 16-slot SFX pool, null-safe |
| src/player/player.gd | System | 147 | ✅ Clean — audio, ShakeHolder cam path (was 136) |
| src/player/camera_shaker.gd | System | 90 | ✅ Clean — trauma-based shake + directional punch |
| src/enemies/enemy_base.gd | System | 116 | ✅ Clean — knockback, flash, hurt sprite, VFX, audio (was 47) |
| src/enemies/mosquito/mosquito.gd | System | 227 | ✅ Clean — AnimatedSprite3D, death spiral, buzz (was 189) |
| world.tscn | — | — | ✅ Instances player.tscn + 3 mosquitoes |

---

## Active Pipeline

| Version | Items | Status |
|---|---|---|
| v0.0.1 | Project scaffolding + prototype | ✅ Deployed |
| v0.0.2 | Melee auto-aim + weapon display research | ✅ Research complete |
| v0.0.2 | Player restructure + dash | ✅ Implemented + handoff |
| v0.0.2 | Combat components (Health/Hitbox/Hurtbox) | ✅ Implemented + handoff |
| v0.0.2 | Basic Mosquito enemy | ✅ Implemented + handoff |
| v0.0.2 | Fly swatter weapon + melee auto-aim + reticle | ✅ Implemented + handoff |
| v0.0.2 | Hit feedback system (shake, hitstop, knockback, VFX) | 📋 Brief ready (pipeline/03-ready/) |
| v0.0.2 | EventBus + GameManager autoloads | 📋 Brief ready (part of hit feedback) |
| v0.0.3 | Flow system + FlowComponent | 📋 Brief ready (pipeline/03-ready/) |
| v0.0.3 | Arena + wave spawner (10 waves) | 📋 Brief ready (pipeline/03-ready/) |

---

## MVP Checklist

- [x] Restructure Player.gd → src/player/ with proper CapsuleShape3D
- [x] Directional dash (Shift + WASD)
- [x] Fly swatter weapon (swing arc + boomerang alt-fire stub)
- [x] Melee auto-aim system + reticle with directional preview
- [x] HealthComponent + HitboxComponent + HurtboxComponent
- [x] FlowComponent (build/decay/spend/combo/regen) + EventBus
- [x] Time-stop slash (needs runtime test)
- [x] Mosquito enemy (basic flier)
- [x] Crocodile Mosquito (charger + bite, wall-bonk, time-factor aware)
- [x] Boomer Mosquito (buff aura, death fuse, pushable cloud)
- [ ] Boss: Mosquito Lord (simplified)
- [ ] Arena with wave spawner
- [x] HUD (HP bar, Flow bar, combo, kills, wave label)
- [x] Hit feedback (hitstop, shake, knockback, flash, particles, recoil)
- [ ] Basic audio pass

---

## Recent Decisions

See `tracking/decisions-log.md` for full records.
- D-001 through D-018: Initial design session (2026-07-08)
- D-019 through D-027: Dash design, art pipeline, melee detection, weapon display (2026-07-08)
- D-028 through D-034: Enemy data model, croc/boomer design, buff system, swing direction, fly swatter first (2026-07-08)
- D-035 through D-042: Time-stop slash — per-entity factor, marking model, pause/exit, F key, 10% exec Flow, hitstop suppression, player locked, flash-snapshot (2026-07-08)

---

## Blockers

None currently.

---

## Next Steps

1. Complete sandal weapon + melee auto-aim implementation
2. Hit feedback system (screen shake, particles, knockback) — combat feel
3. Flow system + FlowComponent
4. HUD (HP bar, Flow bar, crosshair)
5. Time-stop slash
