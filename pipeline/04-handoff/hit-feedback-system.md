# Hit Feedback System — Handoff

## What Was Built

Complete combat feedback pipeline across six channels: hitstop freeze frames, trauma-based screen shake with directional camera punch, enemy knockback with lerp decay, damage flash (10x modulate white-out) with hurt sprite swap and scale punch, directional hit/death particle effects, weapon recoil, and full audio infrastructure with placeholder call sites. Also deployed GameManager autoload (game state, pause, restart, kill/score tracking), AudioManager autoload (16-slot SFX pool), and AnimatedSprite3D enemy sprite system with idle/hurt animations.

## Files Created

### Autoloads
- `src/autoloads/game_manager.gd` — Game state (PLAYING/PAUSED/GAME_OVER), pause (Escape), R-key restart (moved from player.gd), hitstop via wall-clock `_process` check, kill/score tracking (119 lines)
- `src/autoloads/audio_manager.gd` — Pool of 16 AudioStreamPlayers, `play_sfx(stream, volume_db, pitch_scale)`, null-safe (28 lines)

### Player
- `src/player/camera_shaker.gd` — Trauma-based screen shake + directional camera punch. Quadratic intensity, noise-rate random offsets, forward Z-kick on hit (90 lines)
- `src/player/damage_flash.gd` — ColorRect script, listens to EventBus.player_hit, tweens red flash alpha 0.4→0.0 (12 lines)

### Effects
- `src/effects/vfx_effect.gd` — Shared GPUParticles3D script: emit on ready, queue_free on finished (6 lines)
- `src/effects/hit_effect.tscn` — GPUParticles3D: 18 white particles, 0.25s, directional cone away from player, gravity -6, damping 2-4, scale curve (pop→shrink)
- `src/effects/death_effect.tscn` — GPUParticles3D: 28 red particles, 0.5s, wider cone away from player, gravity -12, damping 1-3, scale curve (pop→hold→shrink)

### Enemy Sprites
- `data/enemies/mosquito_frames.tres` — SpriteFrames resource with "idle" and "hurt" animations

### Audio Folder Structure
```
assets/audio/sfx/
├── player/          ← step, jump, hurt
├── weapons/         ← swing, impact
└── enemies/
    └── mosquito/    ← flying buzz, attack, hurt, death
```

### Unused (can be deleted)
- `src/effects/hit_flash.tscn` + `src/effects/hit_flash.gd` — Replaced by modulate flash
- `assets/vfx/sprite_flash.gdshader` — Replaced by modulate flash (material_override broke sprite visibility)

## Files Modified

### Project Config
- `project.godot` — Registered GameManager + AudioManager autoloads (after EventBus), added `pause` input action (Escape key)

### Player
- `src/player/player.tscn` — Inserted ShakeHolder (Node3D + camera_shaker.gd) between Head and Camera3D; updated SandalWeapon camera_path; added DamageOverlay (CanvasLayer layer 20) + DamageFlash (ColorRect); added HealthComponent + FlowComponent instances
- `src/player/player.gd` — Camera path updated to `$Head/ShakeHolder/Camera3D`, R-key restart removed (→ GameManager), added Audio exports (step_sound, jump_sound, hurt_sound), footstep sound synced to bob cycle, jump/hurt sound wiring, EventBus.player_hit connection (147 lines)

### Weapons
- `src/resources/weapon_data.gd` — Added `knockback_force`, `swing_sound`, `impact_sound` exports (13 lines)
- `data/weapons/swatter.tres` — Set `knockback_force = 5.0`
- `src/weapons/sandal_weapon.gd` — Added EventBus.enemy_hit emit + knockback (duck-typed via `has_method`) in `_deal_damage()`, weapon recoil offset (RECOIL_STRENGTH 15px, RECOIL_DECAY 12/s), swing sound on attack start, impact sound on hit (235 lines)

### Enemies
- `src/resources/enemy_data.gd` — Added Audio exports: `hurt_sound`, `death_sound`, `attack_sound`, `ambient_sound` (15 lines)
- `src/enemies/enemy_base.gd` — Added knockback storage + `apply_knockback()`, damage flash (10x modulate white-out, 0.08s), hurt sprite swap (AnimatedSprite3D "hurt"→"idle"), scale punch (1.3x→1.0 with TRANS_BACK overshoot), directional VFX spawning (rotated away from player), EventBus.enemy_killed emit, audio call sites for hurt/death sounds (116 lines)
- `src/enemies/mosquito/mosquito.gd` — Sprite type changed to AnimatedSprite3D, knockback velocity + lerp decay, death spiral animation (0.8s corkscrew fall + fade), ambient AudioStreamPlayer3D for buzz loop (stops on death), attack sound on sting (227 lines)
- `src/enemies/mosquito/mosquito.tscn` — Sprite3D→AnimatedSprite3D with mosquito_frames.tres, added AmbientAudio (AudioStreamPlayer3D, max_distance 20)

## How to Test

### Hit Impact (should feel punchy)
1. Attack a mosquito — you should see ALL of these simultaneously:
   - Sprite flashes bright white (10x modulate, 0.08s)
   - Sprite swaps to hurt frame during flash
   - Sprite scales up 1.3x then bounces back (overshoot)
   - White particles burst away from you in a cone
   - Camera kicks forward (punch) then springs back
   - Camera shakes (trauma 0.3)
   - Game freezes for ~30ms (hitstop)
   - Weapon sprite kicks down 15px then recovers
   - Enemy pushed away (knockback 5.0, lerp decay)

### Kill Impact (bigger)
1. Land a killing blow — all of the above plus:
   - Red particles burst in a wider cone with gravity arc
   - Bigger camera shake (trauma 0.5)
   - Longer hitstop (~60ms)
   - Enemy switches to hurt sprite, spirals downward corkscrewing, fades out over 0.8s
   - Kill count + score increment on GameManager

### Particle Direction
1. Particles should burst AWAY from the player, never toward the camera
2. They arc downward via gravity after the initial burst
3. Particles shrink as they age (scale curve)

### Hitstop
1. Should feel like a brief freeze on each hit, NOT get stuck
2. Fixed via wall-clock `_process` check instead of `create_timer`
3. Press R to restart if anything feels off — GameManager resets `Engine.time_scale`
4. Disable in inspector: GameManager → `hitstop_enabled = false`

### Pause
1. Escape toggles pause (mouse released/captured)
2. R key restarts scene (resets kills, score, time_scale)

### Audio (infrastructure ready, sounds not assigned)
1. All audio call sites are wired but exports are null by default
2. Drop `.wav`/`.ogg` files into the audio folders
3. Assign in inspector:

| Where | Exports | Folder |
|---|---|---|
| Player node (inspector) | `step_sound`, `jump_sound`, `hurt_sound` | `assets/audio/sfx/player/` |
| `data/weapons/swatter.tres` | `swing_sound`, `impact_sound` | `assets/audio/sfx/weapons/` |
| `data/enemies/mosquito.tres` | `hurt_sound`, `death_sound`, `attack_sound`, `ambient_sound` | `assets/audio/sfx/enemies/mosquito/` |

4. Footstep sound triggers synced to head bob half-cycle (one per step)
5. Ambient buzz loops on AudioStreamPlayer3D (3D positioned, max 20m), stops on death

### Flow System Integration
1. Kill mosquitoes — EventBus.enemy_killed fires → FlowComponent receives → Flow builds
2. Combo multiplier increases with rapid kills
3. Dash costs 10 Flow (can't dash at 0 Flow)
4. Max Flow → passive HP regen at 5 HP/sec

## Known Limitations

- **Player damage flash untriggered** — nothing emits `EventBus.player_hit` yet (no player HurtboxComponent)
- **Game over untriggered** — `trigger_game_over()` exists but nothing calls it
- **No pause menu UI** — pause toggles `get_tree().paused` with no visual menu
- **No audio files** — all exports null, infrastructure only
- **Placeholder VFX** — white/red sphere particles, not final art
- **Score formula placeholder** — enemy max_health as score
- **Knockback uniform** — all enemies get same force; future types can override `apply_knockback()`
- **Unused files on disk** — `hit_flash.tscn`, `hit_flash.gd`, `sprite_flash.gdshader` can be deleted

## Integration Notes

- **Three autoloads now deployed** (load order in project.godot): EventBus → GameManager → AudioManager. Future autoloads go after AudioManager.
- **Camera path changed permanently.** Any code referencing the camera must use `$Head/ShakeHolder/Camera3D`. MeleeDetector stays under Head (unaffected by shake).
- **Knockback is duck-typed.** SandalWeapon calls `apply_knockback` via `has_method` — no type reference to EnemyBase.
- **Enemy sprite convention:** All enemies use AnimatedSprite3D node named `"Sprite3D"` with a SpriteFrames resource containing at minimum `"idle"` and `"hurt"` animations. EnemyBase finds and flashes it automatically.
- **Adding a new enemy:** Create SpriteFrames resource at `data/enemies/{name}_frames.tres`, AnimatedSprite3D in the scene, extend EnemyBase. Flash, scale punch, knockback, VFX, and audio all work automatically.
- **AudioManager is null-safe.** `play_sfx(null)` returns silently — empty exports don't crash.
- **Particles orient away from player.** `_spawn_effect()` rotates the effect node so its local -Z points away from the player. Particle direction `(0, 0, -1)` emits in that direction.
- **Hitstop uses wall-clock time.** `Time.get_ticks_msec()` in `_process`, not `create_timer`. Immune to `Engine.time_scale` issues.
