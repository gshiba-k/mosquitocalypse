# Crocodile Mosquito + Boomer Mosquito — Implementation Brief

**Version target:** v0.0.3
**Depends on:** EnemyBase, EnemyData, HealthComponent, HitboxComponent, HurtboxComponent (all ✅ done). No dependency on EventBus/GameManager/hit-feedback — but designed to compose with knockback when it lands.

---

## Scope

Add two new enemy types, and refactor `EnemyBase` into a **reusable behavior foundation** so a new enemy is just a state machine assembled from shared helpers.

1. **Reusable `EnemyBase`** — promote shared movement helpers + a generic buff system into the base class. Migrate the existing Mosquito to consume them (behavior-preserving, keeps its exact tuning).
2. **Crocodile Mosquito** — grounded charger with a windup→charge→recovery loop *and* a close-range melee bite.
3. **Boomer Mosquito** — flying support unit that buffs nearby enemies; on death it runs a 2s explode fuse (pushable during the fuse), then spawns a lingering buff cloud.

Data model: **universal stats stay in `EnemyData` `.tres`; per-type tuning lives as `@export` vars on each enemy script** (matches the existing Mosquito convention). `EnemyData` is **not** modified.

Out of scope (documented hooks only): Boomer screen-edge danger tint (needs future HUD/post-process + an EventBus signal); knockback force itself (Boomer's EXPLODING state is built to accept it when hit-feedback ships).

---

## Files to Create/Modify

### Modify
- `src/enemies/enemy_base.gd` — add reusable movement helpers + generic buff system.
- `src/enemies/mosquito/mosquito.gd` — migrate to the shared helpers; read the buff multiplier. **Behavior must be identical to today.**

### Create
- `src/enemies/croc_mosquito/croc_mosquito.gd` — charger state machine (System).
- `src/enemies/croc_mosquito/croc_mosquito.tscn` — scene.
- `src/enemies/boomer_mosquito/boomer_mosquito.gd` — buffer state machine + explode fuse (System).
- `src/enemies/boomer_mosquito/boomer_mosquito.tscn` — scene.
- `src/enemies/boomer_mosquito/buff_aura.gd` — reusable Area3D that buffs enemies inside it (System).
- `src/enemies/boomer_mosquito/buff_aura.tscn` — scene.
- `src/enemies/boomer_mosquito/buff_cloud.gd` — lingering death cloud (System).
- `src/enemies/boomer_mosquito/buff_cloud.tscn` — scene.
- `data/enemies/croc_mosquito.tres` — `EnemyData`.
- `data/enemies/boomer_mosquito.tres` — `EnemyData`.

All scripts are **System layer**. None call a Manager. All under the 400-line limit.

---

## Part 1 — Reusable `EnemyBase`

Add these **protected helpers** (take tuning as params so each enemy keeps its own `@export` vars) and a **generic buff system**. Keep existing members (`enemy_died`, `enemy_data`, `_gravity`, `_player`, `_setup_from_data`, `_on_health_died`, `_die`, `_get_direction_to_player`, `_get_distance_to_player`).

```gdscript
## Movement helpers (protected)
func _apply_gravity(delta: float) -> void:
    velocity.y -= _gravity * delta

func _apply_hover(delta: float, base_y: float, variance: float, lerp_speed: float = 5.0) -> void:
    # Extracted verbatim from Mosquito, parameterized. Uses an internal _hover_offset.
    ...

func _seek_player_horizontal(speed: float) -> void:
    # Sets velocity.x/z toward the player on the XZ plane, scaled by get_speed_multiplier().
    ...

func _compute_separation(radius: float, force: float) -> Vector3:
    # Extracted verbatim from Mosquito (iterates "enemies" group).
    ...

func _face_player() -> void:
    # Extracted verbatim from Mosquito (yaw-only look_at).
    ...

## Generic buff system (refresh/expiry model)
var _buff_speed_mult: float = 1.0
var _buff_attack_mult: float = 1.0
var _buff_timer: float = 0.0

func apply_buff(speed_mult: float, attack_mult: float, refresh_time: float) -> void:
    _buff_speed_mult = speed_mult
    _buff_attack_mult = attack_mult
    _buff_timer = refresh_time

func _tick_buff(delta: float) -> void:
    if _buff_timer > 0.0:
        _buff_timer -= delta
        if _buff_timer <= 0.0:
            _buff_speed_mult = 1.0
            _buff_attack_mult = 1.0

func get_speed_multiplier() -> float:
    return _buff_speed_mult

func get_attack_speed_multiplier() -> float:
    return _buff_attack_mult
```

**Why refresh/expiry (not enter/exit counting):** a buff source (living aura *or* death cloud) re-asserts `apply_buff(...)` every physics frame on the enemies it overlaps, with `refresh_time` slightly larger than a frame (~0.2s). An enemy that stops being refreshed (left the cloud) decays back to `1.0` automatically. This handles overlapping clouds and the aura→cloud handoff with zero bookkeeping and satisfies D-013 "enemies leaving the cloud lose the buff."

**Contract:** every enemy calls `_tick_buff(delta)` once per `_physics_process`, and reads `get_speed_multiplier()` / `get_attack_speed_multiplier()` where it applies `move_speed` and `attack_cooldown`.

### Mosquito migration (behavior-preserving)
- Replace Mosquito's local `_apply_hover`, `_compute_separation`, `_face_player` with calls to the base versions, passing its existing `@export` vars (`hover_variance`, `separation_radius`, `separation_force`, etc.). Keep `_compute_jitter` local (Mosquito-specific).
- In `_process_chase`, route horizontal movement through `_seek_player_horizontal(enemy_data.move_speed)` (this also folds in `get_speed_multiplier()` for free — mosquitoes are now buffable).
- In `_execute_sting`, change the cooldown line to `_attack_timer = enemy_data.attack_cooldown / get_attack_speed_multiplier()`.
- Add `_tick_buff(delta)` at the top of `_physics_process`.
- Net behavior with no buff active and no code path change must be identical to current.

---

## Part 2 — Crocodile Mosquito (grounded charger)

### Scene tree — `croc_mosquito.tscn`
```
CrocMosquito (CharacterBody3D)          collision_layer=4 (enemies), collision_mask=1 (world)
│   script = croc_mosquito.gd
│   enemy_data = data/enemies/croc_mosquito.tres
├── CollisionShape3D                    CapsuleShape3D (radius 0.6, height 1.4)  # bigger, grounded
├── Sprite3D                            billboard=1, texture_filter=0, placeholder texture (bulkier silhouette)
├── HealthComponent   (instance)
├── HurtboxComponent  (instance)        collision_layer=0, collision_mask=8 (player attacks), health_component_path=../HealthComponent
└── HitboxComponent   (instance)        collision_layer=16 (enemy attacks), collision_mask=0
```
Grounded: uses `_apply_gravity(delta)` + `move_and_slide()` (not the flier hover). Collides with world (mask=1) so wall-bonk detection works via slide collisions.

### State machine
```
IDLE ──player within detection_range──▶ CHASE
CHASE ──dist ≤ attack_range AND charge on cooldown──▶ ATTACK
CHASE ──dist ≤ charge_trigger_range AND charge ready──▶ CHARGE_WINDUP
CHASE ──player lost / dist > detection_range*1.5──▶ IDLE
CHARGE_WINDUP ──after charge_windup_time──▶ CHARGING   (locks charge direction at end of windup)
CHARGING ──charge_duration elapsed──▶ RECOVERY
CHARGING ──wall hit (get_slide_collision)──▶ RECOVERY   (uses wall_bonk_recovery, longer)
ATTACK ──after bite / player out of range──▶ CHASE
RECOVERY ──after recovery_time──▶ CHASE
any ──HealthComponent.died──▶ DEAD
```

### Behavior detail
- **CHASE:** `_apply_gravity`, `_seek_player_horizontal(enemy_data.move_speed)`, `_face_player`. Slower than the Mosquito (walk speed 2.0).
- **ATTACK (melee bite):** stop horizontal, face player. Set `_hitbox.damage = enemy_data.damage` (bite), activate hitbox for a short window (reuse the Mosquito's `STING_DURATION` pattern), set `_attack_timer = enemy_data.attack_cooldown / get_attack_speed_multiplier()`. This is the punish for hugging the Croc during recovery.
- **CHARGE_WINDUP:** stationary, telegraph (placeholder: e.g. sprite modulate flash / brief scale). Duration `charge_windup_time`. At the end, snapshot `_charge_dir = _get_direction_to_player()` flattened to XZ.
- **CHARGING:** set `_hitbox.damage = charge_damage`, activate hitbox for the whole charge. Move along `_charge_dir` at `charge_speed`. Turn rate ≈ 0 (optional `charge_turn_speed` export, default small). Ends on timer or wall. Player is hit at most once (HitboxComponent dedup); the Croc plows past rather than stopping on the player.
- **RECOVERY:** deactivate hitbox, stop horizontal, stunned pose (placeholder). Duration `recovery_time`, or `wall_bonk_recovery` if the charge ended on a wall. Vulnerability = it is stationary and predictable (no damage multiplier — keeps `HealthComponent` untouched).
- **DEAD:** override `_die()` like the Mosquito does — set state DEAD, `_hitbox.deactivate()`, `super._die()`.

### `@export` tuning (on the script)
`detection_range`, `charge_trigger_range`, `charge_windup_time`, `charge_speed`, `charge_duration`, `charge_cooldown`, `charge_turn_speed`, `recovery_time`, `wall_bonk_recovery`, plus a `charge_damage: int`. A `_charge_cooldown_timer` gates re-charging.

---

## Part 3 — Boomer Mosquito (flying buffer)

### Scene tree — `boomer_mosquito.tscn`
```
BoomerMosquito (CharacterBody3D)        collision_layer=4 (enemies), collision_mask=1 (world)
│   script = boomer_mosquito.gd
│   enemy_data = data/enemies/boomer_mosquito.tres
├── CollisionShape3D                    SphereShape3D (radius 0.4)
├── Sprite3D                            billboard=1, texture_filter=0, placeholder (distinct color/silhouette)
├── HealthComponent   (instance)
├── HurtboxComponent  (instance)        collision_layer=0, collision_mask=8, health_component_path=../HealthComponent
└── BuffAura          (instance buff_aura.tscn)   ignored_body=.. (excludes the Boomer itself)
```
No `HitboxComponent` — the Boomer deals no contact damage (the buff is the threat). Flier: uses `_apply_hover`.

### Scene tree — `buff_aura.tscn`
```
BuffAura (Area3D)                       collision_layer=0, collision_mask=4 (enemies), monitoring=true, monitorable=false
│   script = buff_aura.gd
│   (exports: speed_buff_mult, attack_buff_mult, buff_refresh_time, buff_radius, ignored_body:NodePath)
└── CollisionShape3D                    SphereShape3D (radius = buff_radius)
```
`buff_aura.gd` each `_physics_process` iterates `get_overlapping_bodies()`, and for every body that `is EnemyBase` and is not the ignored body, calls `body.apply_buff(speed_buff_mult, attack_buff_mult, buff_refresh_time)`. Detection is by physics layer 3, so it buffs Mosquitoes, Crocs, and other Boomers alike. Setting the CollisionShape radius from `buff_radius` in `_ready` keeps one tunable source of truth.

### Scene tree — `buff_cloud.tscn`
```
BuffCloud (Node3D)
│   script = buff_cloud.gd   (configure(radius, speed_mult, attack_mult, refresh_time, duration))
├── BuffAura      (instance buff_aura.tscn)   ignored_body empty (cloud buffs everyone)
├── LifeTimer     (Timer, one_shot)           timeout → queue_free
└── Particles     (GPUParticles3D)            placeholder cloud visual (per D-020)
```
`buff_cloud.gd` is tiny: `configure(...)` forwards params onto the BuffAura and sets `LifeTimer.wait_time = duration`, starts it; `_on_life_timer_timeout()` → `queue_free()`.

### State machine
```
IDLE ──ally enemies nearby──▶ REPOSITION
REPOSITION ──no allies nearby──▶ IDLE
any ──HealthComponent.died──▶ EXPLODING   (2s fuse)
EXPLODING ──fuse elapsed──▶ spawn buff_cloud + queue_free
```
Note deviation from the original "BUFFING" state: the aura is **always on while alive**, so buffing is passive, not a movement state.

### Behavior detail
- **IDLE:** `_apply_hover`, gentle idle drift. Ignores the player entirely.
- **REPOSITION:** `_apply_hover`; compute the centroid of nearby enemies in the "enemies" group (excluding self) and move toward it, but stop `cluster_standoff` metres short so it hovers *within* the pack rather than colliding into the center. Light `_compute_separation` so Boomers don't stack. Never seeks the player.
- **Death → EXPLODING (2s fuse):** override `_on_health_died()`:
  1. `enemy_died.emit(enemy_data)` immediately (kill/score registers the instant HP hits 0).
  2. Enter `EXPLODING`, start a `explode_fuse` (2.0s) timer, play a placeholder fuse/inflate animation.
  3. **Do NOT** call `super._die()` / do not disable physics. Keep `_physics_process` running so knockback can push it: apply gravity or hover-decay and damp horizontal velocity each frame (`velocity.x/z` lerp toward 0). When the hit-feedback knockback system exists, its impulse on `velocity` will carry the Boomer during the fuse. The aura stays active during the fuse (buff continuity).
  4. On fuse timeout: instance `buff_cloud.tscn`, add it to the **current scene** (`get_tree().current_scene.add_child(...)`, so it survives this node's freeing), set its `global_position` to the Boomer's *current* (possibly-pushed) position, `configure(buff_radius, speed_buff_mult, attack_buff_mult, buff_refresh_time, cloud_duration)`, then `queue_free()` self.

Emergent property: pushing the fused Boomer relocates where its cloud lands.

### `@export` tuning (on the script)
`detection_range`, `hover_height`, `hover_variance`, `idle_drift_*`, `separation_radius`, `separation_force`, `cluster_standoff`, `buff_radius`, `speed_buff_mult`, `attack_buff_mult`, `buff_refresh_time`, `explode_fuse`, `cloud_duration`.

---

## Part 4 — Data files (Option C: universal stats only)

`data/enemies/croc_mosquito.tres` (`EnemyData`):
| field | value | meaning |
|---|---|---|
| display_name | &"Crocodile Mosquito" | |
| max_health | 40 | |
| move_speed | 2.0 | walk (slower than Mosquito's 4.0) |
| damage | 12 | **bite** damage (charge damage is `charge_damage` on the script) |
| attack_range | 2.0 | bite range |
| attack_cooldown | 1.5 | bite cooldown |

`data/enemies/boomer_mosquito.tres` (`EnemyData`):
| field | value | meaning |
|---|---|---|
| display_name | &"Boomer Mosquito" | |
| max_health | 18 | killable quickly once reached |
| move_speed | 3.0 | reposition speed |
| damage | 0 | no contact damage |
| attack_range | 0.0 | unused |
| attack_cooldown | 0.0 | unused |

Script-side starting tuning:
- **Croc:** detection_range 20, charge_trigger_range 10, charge_windup_time 0.7, charge_speed 12.0, charge_duration 1.0, charge_cooldown 4.0, charge_turn_speed 0.5, recovery_time 1.5, wall_bonk_recovery 2.5, charge_damage 22.
- **Boomer:** detection_range 20, buff_radius 6.0, speed_buff_mult 1.5, attack_buff_mult 1.5, buff_refresh_time 0.2, explode_fuse 2.0, cloud_duration 8.0, cluster_standoff 3.0.

---

## Integration with existing systems
- **Combat components:** both enemies use HealthComponent/HurtboxComponent exactly as the Mosquito. HurtboxComponent (mask=8) receives player-attack HitboxComponents (layer 4) unchanged. Croc's own HitboxComponent (layer 16 / enemy attacks) is caught by the player's hurtbox.
- **`enemy_died`:** inherited. Boomer emits it at HP 0 (before the fuse), so future kill/score/EventBus wiring counts the kill immediately.
- **Buff system:** self-contained in the enemy layer. No Managers involved; the aura calls enemy methods directly (System→System). No new signals, no new autoloads.
- **Knockback (future):** Boomer EXPLODING keeps physics live specifically so the hit-feedback knockback impulse works during the fuse. No code coupling needed now.
- **Groups:** both call `add_to_group("enemies")` in `_ready` (after `super._ready()`), as the Mosquito does — required for separation, cluster-seek, and buff-by-layer to see them.

---

## Acceptance Criteria

**Reusable base**
- [ ] `EnemyBase` exposes `_apply_gravity`, `_apply_hover`, `_seek_player_horizontal`, `_compute_separation`, `_face_player`, and the buff API (`apply_buff`, `_tick_buff`, `get_speed_multiplier`, `get_attack_speed_multiplier`).
- [ ] Mosquito migrated to the shared helpers; its in-game behavior is unchanged.
- [ ] A Mosquito standing in a Boomer's aura visibly moves/attacks faster; it returns to normal shortly after leaving.

**Croc**
- [ ] Chases at walk speed; at mid-range it telegraphs, then charges in a straight locked line at high speed.
- [ ] Charge deals `charge_damage` on contact (once per charge); hitting a wall ends the charge into a longer recovery.
- [ ] After a charge it is stationary and vulnerable for `recovery_time`; hugging it point-blank triggers the melee bite (`enemy_data.damage`).
- [ ] Grounded (respects gravity), does not fly.

**Boomer**
- [ ] Repositions toward enemy clusters, ignores the player, deals no contact damage.
- [ ] Its aura buffs nearby enemies (speed + attack) while alive.
- [ ] When killed, it survives ~2s (fuse) and can be pushed during that window; at fuse end it spawns a buff cloud at its current position and frees.
- [ ] The cloud keeps buffing enemies inside it for `cloud_duration`, then disappears; enemies that leave stop being buffed.

**General**
- [ ] All new scripts ≤ 400 lines, full type hints, correct physics layers (enemies=layer3/val4, player-attack mask=val8, enemy-attack layer=val16, aura mask=val4).
- [ ] No System calls a Manager; no new autoloads; `EnemyData` unchanged.

---

## References
- **Spec:** none (design captured in this brief).
- **GDD:** §6 (enemy roster, Boomer/Croc rows, interaction rules).
- **Existing decisions:** D-013 (Boomer speed-buff only, persists after death), D-020 (placeholder visuals).
- **New decisions this session (for Manager to log, next free numbers ~D-028+):**
  - Enemy data model = **universal stats in `EnemyData`, per-type tuning as `@export` on scripts** (Option C); `EnemyBase` hosts reusable movement + buff helpers.
  - Croc has **both** a charge and a close-range melee bite.
  - Boomer buff uses a **refresh/expiry multiplier** model on `EnemyBase`.
  - Boomer death = **2s explode fuse, pushable during the fuse, cloud spawns at final position**.
  - Boomer screen-edge danger tint **deferred** to the future HUD system (documented hook).
