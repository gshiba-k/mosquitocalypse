# Mosquitocalypse — Systems Index

**Last Updated:** 2026-07-08 (v0.0.2-wip)

Master index of all game systems. Updated after every deploy.

---

## Player Systems

### FPS Controller
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/player/player.gd` (128 lines)
- **Scene:** `src/player/player.tscn`
- **Notes:** CharacterBody3D + CapsuleShape3D (h=1.8, r=0.4). WASD + mouse look + jump + head bob (idle recovery + forward axis) + directional dash (Shift+WASD). Gravity from ProjectSettings. Flow cost stub (`_can_spend_flow`). `dashed` signal.

### Flow System
- **Status:** Brief ready
- **Brief:** `pipeline/03-ready/flow-system.md`
- **Target code:** `src/components/flow_component.gd` + `.tscn`
- **Notes:** FlowComponent (Node3D component on player). Kill-based gain with combo multiplier (4 tiers: ×1/×1.5/×2/×3). Constant decay after 5s grace period. `try_spend()` for dash/abilities, `drain()` for continuous costs. Max Flow → HP regen via HealthComponent. Wires into player's `_can_spend_flow` stub. Depends on EventBus.

### Time-Stop Slash
- **Status:** Not started
- **Spec:** None yet
- **Target code:** `src/systems/time_stop_system.gd`
- **Notes:** Bullet time marking mode. Invulnerable during cast. Continuous Flow drain. Multi-mark. See GDD §7.

---

## Combat Systems

### Melee Auto-Aim + Sandal Weapon
- **Status:** 🔨 In progress (v0.0.2)
- **Research:** `pipeline/01-research/melee-autoaim-and-weapon-display.md`
- **Brief:** `pipeline/03-ready/sandal-weapon-and-melee-autoaim.md`
- **Target code:** `src/weapons/sandal_weapon.gd`, `src/resources/weapon_data.gd`, `data/weapons/sandal.tres`
- **Notes:** ShapeCast3D sphere overlap + dot-product arc filter (D-022). 60° arc (D-023). Global detection range (D-024). CanvasLayer + AnimatedSprite2D display (D-021). Four weapon bob presets (D-027). Boomerang alt-fire stubbed. Animation direction is cosmetic — single forward cone for damage.

### Weapon Manager
- **Status:** Not started
- **Spec:** None yet
- **Target code:** `src/systems/weapon_manager.gd`
- **Notes:** Weapon switching, weapon wheel, primary/alt-fire dispatch. Not needed until second weapon.

### Hit Feedback
- **Status:** Brief ready
- **Brief:** `pipeline/03-ready/hit-feedback-system.md`
- **Target code:** `src/player/camera_shaker.gd`, `src/effects/hit_effect.tscn`, `src/effects/death_effect.tscn`
- **Notes:** Trauma-based screen shake (ShakeHolder node), hitstop via GameManager, knockback on EnemyBase, damage flash (Sprite3D modulate tween), placeholder GPUParticles3D. All wired through EventBus.

---

## Components

### HealthComponent
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/components/health_component.gd` (52 lines)
- **Scene:** `src/components/health_component.tscn`
- **Notes:** Node3D. Signals: `health_changed`, `died`. Exports: `max_health`. Methods: `take_damage`, `heal`, `reset`. Death gate prevents double-death.

### HitboxComponent
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/components/hitbox_component.gd` (30 lines)
- **Scene:** `src/components/hitbox_component.tscn`
- **Notes:** Area3D (monitoring=false, monitorable=true). Signals: `hit_landed`. Exports: `damage`. Methods: `activate`, `deactivate`, `register_hit`. Dictionary blacklist dedup, cleared on deactivate.

### HurtboxComponent
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/components/hurtbox_component.gd` (27 lines)
- **Scene:** `src/components/hurtbox_component.tscn`
- **Notes:** Area3D (monitoring=true). Signals: `hurt_received`. Exports: `health_component_path`. Auto-routes damage on overlap with HitboxComponent. Gracefully handles missing HealthComponent.

### FlowComponent
- **Status:** Not started
- **Target:** `src/components/flow_component.tscn + .gd`

---

## Data Resources

### WeaponData
- **Status:** 🔨 In progress (v0.0.2)
- **Target:** `src/resources/weapon_data.gd`
- **Notes:** display_name, damage, attack_speed, swing_arc_degrees

### EnemyData
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/resources/enemy_data.gd` (10 lines)
- **Data:** `data/enemies/mosquito.tres` (10 HP, 4.0 speed, 5 dmg, 1.8 range, 2.0s cooldown)

---

## Enemy Systems

### Enemy Base
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/enemies/enemy_base.gd` (47 lines)
- **Notes:** CharacterBody3D. Player lookup via "player" group. `enemy_died` signal. `_setup_from_data`, `_die` with delay + queue_free. Gravity from ProjectSettings.

### Mosquito (Basic)
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/enemies/mosquito/mosquito.gd` (189 lines)
- **Scene:** `src/enemies/mosquito/mosquito.tscn`
- **Notes:** 4-state machine (IDLE/CHASE/ATTACK/DEAD). Hover flight with vertical tracking + sine-wave variance. Separation steering. Insect jitter (dual sine waves, random phase). Sting attack with hitbox activation + cooldown. Detection hysteresis. Billboarded Sprite3D (placeholder).

### Crocodile Mosquito
- **Status:** Not started
- **Target:** `src/enemies/croc_mosquito/`

### Boomer Mosquito
- **Status:** Not started
- **Target:** `src/enemies/boomer_mosquito/`

---

## Autoloads / Managers

### EventBus
- **Status:** ✅ Done (v0.0.2)
- **Code:** `src/autoloads/event_bus.gd` (7 lines)
- **Notes:** Pure signal hub. Signals: `enemy_hit`, `enemy_killed`, `player_hit`. Wave signals (`wave_started`, `wave_cleared`, `all_waves_cleared`) to be added by wave spawner brief.

### GameManager
- **Status:** Brief ready
- **Brief:** `pipeline/03-ready/hit-feedback-system.md` §2
- **Target code:** `src/autoloads/game_manager.gd`
- **Notes:** Game state (PLAYING/PAUSED/GAME_OVER), pause toggle (Escape), scene restart (R key — moved from player.gd), hitstop (Engine.time_scale), kill tracking, score. `process_mode = ALWAYS`.

### AudioManager
- **Status:** Not started
- **Target code:** `src/autoloads/audio_manager.gd`

---

## World Systems

### Wave Spawner
- **Status:** Brief ready
- **Brief:** `pipeline/03-ready/arena-wave-spawner.md`
- **Target code:** `src/systems/wave_spawner.gd`, `src/resources/spawn_entry.gd`, `src/resources/wave_data.gd`
- **Notes:** 6-state machine (PRE_GAME/SPAWNING/WAVE_ACTIVE/WAVE_CLEAR/ALL_CLEAR/GAME_OVER). Data-driven WaveData + SpawnEntry resources. 10 escalating waves. Staggered spawning. Random positions with player/spawn separation. Null scenes gracefully skipped. EventBus wave signals for HUD.

---

## UI Systems

### HUD
- **Status:** Not started
- **Target:** `src/ui/`
- **Notes:** HP bar, Flow bar, crosshair. Weapon/gadget wheels.

---

## Manager Agent Routine — After Every Deploy

1. Archive completed `03-ready/` briefs → `03-ready/executed/`
2. Archive completed `04-handoff/` reports → `04-handoff/executed/`
3. Update this SYSTEMS.md with new/changed systems
4. Update `tracking/PROJECT_STATE.md` with version bump and status changes
5. Update `tracking/backlog.md` — mark completed items
6. Log any new decisions in `tracking/decisions-log.md`
7. Update `tracking/decisions-index.md`
8. Create session log in `tracking/sessions/`
