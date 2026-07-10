# Mosquitocalypse — Decisions Index

One-line summaries. Full records in `decisions-log.md`.

## Foundation (2026-07-08)
- **D-001:** Melee-first FPS, not ranged shooter
- **D-002:** Billboarded 2.5D sprites (Sprite3D billboard) for enemies
- **D-003:** 5 enemy types mapped to L4D special infected archetypes
- **D-004:** Weapon switching — keep all weapons, weapon wheel
- **D-005:** Flow — kill-based with decay, single shared pool, max Flow → HP regen
- **D-006:** Time-stop slash — invulnerable, continuous drain, multi-mark, consumed even on 0 marks
- **D-007:** Auto-aim assist with animation selection, no precision zone, no auto-tracking
- **D-008:** Directional dash — Shift + WASD, ground + air
- **D-009:** Gadgets are consumables (environment pickups)
- **D-010:** Classic HP bar, max Flow → passive HP regen
- **D-011:** Toy katana (early comedy find) separate from real katana (endgame)
- **D-012:** Snake Mosquito — single grab, mash attack to escape, AoE push on break-free
- **D-013:** Boomer Mosquito — speed buff only (no player slow), buff persists after death
- **D-014:** Room-based with hallways (target), arena with waves (MVP)
- **D-015:** Single player only for now
- **D-016:** Weapon + gadget wheels (hold key + mouse direction)
- **D-017:** Cartoony Cartoon Network + Pizza Tower style, Trevor Belmont dry personality
- **D-018:** Enemies motivated by fear of the player (Dracula feared you), not bloodlust
- **D-019:** Dash — reposition only, Flow cost, no cooldown, anti-spam (no hold-to-spam)
- **D-020:** Art provided by developer — sprite animations, billboarded sprites, placeholder geometry during dev

## Melee & Weapon Display (2026-07-08)
- **D-021:** Weapon display — CanvasLayer + AnimatedSprite2D (Doom-style 2D overlay, no 3D)
- **D-022:** Melee detection — ShapeCast3D sphere overlap + dot-product arc filter (upgrade to hybrid later if needed)
- **D-023:** Swing arc — 60° both directions, tunable parameter
- **D-024:** Detection range — global, not per-weapon
- **D-025:** Screen coverage — ~35% idle, up to ~50% during swings
- **D-026:** Art format — individual frames (.png) into SpriteFrames resource
- **D-027:** Weapon bob — four tunable presets (Classic, Figure-8, Bouncy, Minimal)

## Enemy Design (2026-07-08)
- **D-028:** Enemy data model — universal stats in EnemyData .tres, per-type tuning as @export on scripts
- **D-029:** Croc Mosquito — charge attack + close-range melee bite, wall-bonk longer recovery
- **D-030:** Buff system — refresh/expiry model on EnemyBase (aura reasserts every frame, auto-expires on leave)
- **D-031:** Boomer death — 2s explode fuse, pushable during fuse, cloud spawns at final position
- **D-032:** Boomer screen-edge danger tint — deferred to future HUD system
- **D-033:** Swing direction from camera pitch (player look angle), not auto-aim target position
- **D-034:** Fly swatter implemented first (art ready), sandal data preserved for later

## Time-Stop Slash (2026-07-08)
- **D-006:** (AMENDED) "All enemies freeze" → drastic slow-mo via per-entity time factor (~0.05), 0.0 for execution beat
- **D-035:** Freeze mechanism — per-entity time factor, broadcast via EventBus.time_stop_changed, orthogonal to hitstop/pause
- **D-036:** Marking model — screen-space proximity brush, one-per-pass (Fruit Ninja), uncapped marks, flat per-mark damage
- **D-037:** Pause works normally (PAUSABLE), execution exit ramp ~0.2s (Kill Bill), invulnerability hard-blocks all damage
- **D-038:** Activation bound to F key (activate + execute on same key)
- **D-039:** Execution kills grant 10% Flow (prevents infinite chaining, trial value)
- **D-040:** Hitstop suppressed during execution (prevents Tween stutter from multi-kill hitstops)
- **D-041:** Player locked during Time-Stop — crawls with world, can't attack/dash/jump (overrides brief's full-speed design)
- **D-042:** Flash-snapshot entry + mild marking-phase desaturation (0.35) to punctuate slow-mo transition

## UI & Game Structure (2026-07-08)
- **D-043:** HUD on CanvasLayer 15, HP+Flow bottom-left, combo+kills top-right, wave top-center, no UI shake
- **D-044:** Mosquitoes always aggro (start in CHASE, never de-aggro; `always_aggro` export, default on)
