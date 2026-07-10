# Mosquitocalypse — Decisions Log

All design decisions with context and rationale.

---

## D-001: Melee-first FPS
**Date:** 2026-07-08
**Decision:** The game is a melee-first FPS, not a ranged shooter.
**Rationale:** Melee FPS horde is an underserved niche. Most horde games are ranged (Doom, Devil Daggers, VS). Melee inherently creates forward pressure which matches the desired gameplay feel. Cult hits like Dark Messiah and Condemned prove melee FPS can feel incredible.
**Tradeoffs:** Melee FPS feel requires extensive iteration. Flying enemies + melee is an inherent tension solved by auto-aim assist and air dash.

## D-002: Billboarded 2.5D sprites
**Date:** 2026-07-08
**Decision:** All enemies and some props use Sprite3D with billboard mode, not full 3D models.
**Rationale:** Proven aesthetic (Devil Daggers, DUSK, Doom). Manageable art scope for solo/small team. Fits the cartoony art style. Allows Pizza Tower-style expressive animation with squash/stretch and smear frames.

## D-003: 5 enemy types based on FPS archetypes
**Date:** 2026-07-08
**Decision:** Enemy roster maps to proven FPS special infected archetypes: basic (Mosquito), charger (Croc), ranged (Sniper), buffer (Boomer), grabber (Snake).
**Rationale:** L4D proved this archetype system creates emergent combat puzzles. Each enemy demands a different player response, creating constant triage decisions.

## D-004: Weapon switching (keep all weapons)
**Date:** 2026-07-08
**Decision:** Players keep all found weapons and switch freely via weapon wheel. No weapon replacement.
**Rationale:** Each weapon is best at something different (sandal: speed+range, swatter: AoE, electric: stun, katana: damage). Switching creates tactical depth. Losing the sandal's boomerang when upgrading would feel bad.
**Tradeoffs:** More weapons to balance simultaneously. Need distinct situations where each weapon is clearly optimal.

## D-005: Flow mechanic — kill-based, single pool
**Date:** 2026-07-08
**Decision:** Flow builds from consecutive kills and not taking damage. Decays over time. All abilities share one pool.
**Rationale:** Single pool creates tension (save for defense or spend on offense?). Kill-based building matches Doom's aggressive forward pressure. Decay prevents hoarding. Max Flow → HP regen rewards sustained aggression.

## D-006: Time-stop slash — invulnerable, continuous drain, multi-mark (AMENDED 2026-07-08)
**Date:** 2026-07-08 (amended 2026-07-08)
**Decision:** During time-stop slash: player is invulnerable, Flow drains continuously (not per-mark), same enemy can be marked multiple times (more marks = more damage), Flow consumed even on zero marks. **Amendment:** "All enemies freeze" changed to drastic slow-mo via a per-entity time factor (~0.05), with 0.0 reserved for the execution beat. Everything else in D-006 stands.
**Rationale:** Invulnerability makes it dual-purpose (offensive burst OR panic defense — both cost Flow). Continuous drain creates natural scaling (more Flow = longer marking window). Multi-marking same enemy adds skill expression and comedy (frantic scribbling). Zero-mark consumption prevents risk-free scouting. **Amendment rationale:** Slow-mo reads as time manipulation rather than a paused screenshot; per-entity factor avoids touching Engine.time_scale (no hitstop conflict) and get_tree().paused (pause works normally). See D-035.

## D-007: Auto-aim with animation selection (no precision zone)
**Date:** 2026-07-08
**Decision:** Melee uses a larger invisible hitbox that selects attack animation based on enemy position. No precision zone — all hits do same damage. System prioritizes reticle direction, then closest. No auto-tracking on swings.
**Rationale:** Arcade feel. Solves flying-enemy-in-melee problem. Makes the player look skillful. The player controls direction; the system just picks which swing animation matches. Reference: Halo melee, ULTRAKILL punch, Bayonetta targeting.

## D-008: Directional dash (Shift + WASD)
**Date:** 2026-07-08
**Decision:** Dash is directional (Shift + movement direction), works on ground and in air.
**Rationale:** Directional is more versatile than camera-direction-only. Ground dash for combat repositioning, air dash for reaching flying enemies and aerial play. Shift is a natural modifier key.

## D-009: Gadgets are consumables
**Date:** 2026-07-08
**Decision:** Gadgets are found as environment pickups, not cooldown-based abilities.
**Rationale:** Consumable creates scarcity decisions (when is the right time to use this?). Fits the "improvised vacation weapons" theme. Prevents gadget spam.

## D-010: Classic HP bar, max Flow regens HP
**Date:** 2026-07-08
**Decision:** Player has a classic HP bar (no regen by default). Sustaining max Flow triggers passive HP regeneration.
**Rationale:** Ties health directly to aggression — play well, stay alive. Creates a positive feedback loop without making the game too easy (you have to maintain max Flow, which means constant killing without taking damage).

## D-011: Toy katana is separate from real katana
**Date:** 2026-07-08
**Decision:** Toy katana is found early (comedy moment). Real katana is the endgame weapon. Both are separate inventory items.
**Rationale:** The toy katana discovery is a key character/comedy moment. Having both lets the endgame upgrade feel earned. The toy is still usable (faster, weaker) — "it's not the tool that matters."

## D-012: Snake Mosquito — single grab, mash attack, AoE push
**Date:** 2026-07-08
**Decision:** Only one Snake can grab the player at a time. Escape by mashing the attack button (not WASD). On break-free, AoE push knocks nearby enemies away. Mash duration: ~1.5s fast / ~2.5s average.
**Rationale:** WASD mash conflicts with movement input — attack button is cleaner. Single-grab prevents unavoidable death spirals. AoE push turns punishment into opportunity (break free → free hits while enemies recover). Mash duration long enough for tension, short enough to not be a death sentence.

## D-013: Boomer — speed buff only, persists after death
**Date:** 2026-07-08
**Decision:** Boomer Mosquito buffs enemy speed only (no player slow). Buff persists after the Boomer dies (cloud lingers). Screen edge tint communicates the danger zone.
**Rationale:** Player slow in a melee game is anti-fun (removes your only tool: closing distance). Enemy speed buff achieves the same "kill Boomer first" priority without frustrating the player. Persistent cloud is area denial — final punishment for not reaching the Boomer fast enough.

## D-014: Room-based structure with arena MVP
**Date:** 2026-07-08
**Decision:** Target structure is Doom-style rooms connected by hallways with a boss per zone. MVP is a single arena with escalating waves.
**Rationale:** Room-based is proven (Doom) and creates good pacing variety. Arena MVP lets us validate the core combat loop before investing in level design. Target zone duration: 15-20 minutes.

## D-015: Single player only
**Date:** 2026-07-08
**Decision:** Game is single-player for now. Co-op may be explored later.
**Rationale:** Scope control. Melee FPS feel needs to be right before adding networking complexity. Co-op horde has a proven market (L4D, Killing Floor) but is a massive scope increase.

## D-016: Weapon + gadget wheels
**Date:** 2026-07-08
**Decision:** Weapon selection via weapon wheel (hold key + mouse direction). Same for gadgets.
**Rationale:** Fewer keybindings than 1-2-3-4 mapping. Works naturally in the flow of mouse-based combat. Proven UI pattern (Doom Eternal, Ratchet & Clank).

## D-017: Comedy tone — Cartoon Network + Trevor Belmont
**Date:** 2026-07-08
**Decision:** Art style is cartoony (early Cartoon Network, Pizza Tower energy). Character has dry Trevor Belmont personality — competent, annoyed, professional dealing with absurdity.
**Rationale:** Comedy tone lowers art quality bar (jank is charming). Dry competence is funnier than bumbling incompetence — the humor comes from the gap between the samurai's skill and their tools, not from them being bad.

## D-018: Enemies motivated by fear, not bloodlust
**Date:** 2026-07-08
**Decision:** Mosquitoes attack the player because Dracula feared this samurai, so the mosquitoes fear them too. They want to eliminate the threat preemptively.
**Rationale:** "They're attacking you because you're too dangerous to leave alive" is a better power fantasy than "they want to eat you." It makes the player the predator even when they're the one being swarmed.

## D-019: Dash — reposition only, Flow cost, no cooldown, anti-spam
**Date:** 2026-07-08
**Decision:** Dash is a pure reposition tool. No i-frames, no cooldown. Costs Flow to use. Input handling should prevent accidental spam (e.g., require re-press, not hold).
**Rationale:** Dash is a mobility tool, not a defensive iframe ability. Flow cost creates a natural gate — you can dash as much as you can afford. Anti-spam prevents burning Flow by holding Shift accidentally.

## D-020: Art provided by developer
**Date:** 2026-07-08
**Decision:** All visual art (billboarded enemy sprites, first-person weapon/player sprite animations) is created and provided by the developer, not generated or placeholder-dependent. Systems use placeholder geometry during development; art swaps in without code changes.
**Rationale:** Developer handles art direction. Architecture (Sprite3D billboard, AnimatedSprite3D for weapons) must support clean art drops. Weapon animations are sprite-based (SpriteFrames).

## D-021: Weapon display — CanvasLayer + AnimatedSprite2D
**Date:** 2026-07-08
**Decision:** First-person weapon sprites are displayed using CanvasLayer + AnimatedSprite2D (Doom-style 2D overlay). The weapon never exists in 3D space.
**Rationale:** Weapons are sprite-animated, not 3D models. 2D overlay gives pixel-perfect rendering, zero clipping, simplest setup. Matches the cartoony art style. The `frame_changed` signal naturally connects to hitbox activation per animation frame. Multiple Godot retro FPS projects use this approach.
**Tradeoffs:** Weapon cannot receive 3D lighting or cast shadows (irrelevant for art style). Weapon bob must be faked with position offsets (standard approach).

## D-022: Melee detection — ShapeCast3D with sphere overlap + dot-product arc filter
**Date:** 2026-07-08
**Decision:** Melee auto-aim and damage use a single ShapeCast3D node (SphereShape3D, overlap mode). `force_shapecast_update()` runs per physics frame for auto-aim target selection and per attack for damage. Dot-product filter restricts hits to the swing arc. Upgrade path: add a persistent Area3D for UI features later if needed.
**Rationale:** Simplest approach that covers both auto-aim and damage. One node, immediate same-frame results, no enable/disable timing, no hit deduplication needed. The Area3D can be added later without rewriting anything. Compared options: Area3D hitbox/hurtbox (fiddly timing), Hybrid Area3D+ShapeCast (clean but unnecessary for MVP), PhysicsDirectSpaceState3D (code-only, no editor viz).

## D-023: Swing arc — 60° both directions, tunable
**Date:** 2026-07-08
**Decision:** Starting swing arc angle is 60° for both horizontal and overhead swings. Will be adjusted through playtesting. Implemented as a tunable parameter, not hardcoded.
**Rationale:** 60° is a reasonable starting point — wide enough to feel generous, narrow enough that aim still matters. Tunable so we can adjust per-weapon later if needed.

## D-024: Detection range — global, not per-weapon
**Date:** 2026-07-08
**Decision:** Auto-aim detection range is a single global value shared across all weapons, not per-weapon.
**Rationale:** Simplicity for MVP. All MVP weapons are melee with similar range. Per-weapon range can be added later by reading from WeaponData resource if needed.

## D-025: Screen coverage — ~35% idle, up to 50% during swings
**Date:** 2026-07-08
**Decision:** Weapon sprite occupies approximately 35% of the screen at idle (bottom-center), expanding to up to 50% during swing animations. Implemented as a tunable scale parameter.
**Rationale:** Melee-first game needs the weapon to have screen presence — it IS the core interaction. Standard melee FPS coverage is 30-40%. Swings should feel like they sweep across the screen.

## D-026: Art format — individual frames, SpriteFrames resource
**Date:** 2026-07-08
**Decision:** Weapon art is delivered as individual frame images (.png), imported into Godot's SpriteFrames resource for AnimatedSprite2D. Not spritesheets.
**Rationale:** Individual frames are easier to iterate on — swap one frame without regenerating a whole sheet. Frames can differ in size. SpriteFrames resource handles animation naming and timing. Art can be swapped by replacing images at the same path; all code/animation references work by name.

## D-027: Weapon bob — four tunable presets
**Date:** 2026-07-08
**Decision:** Weapon bob implemented with four selectable presets: Classic (small sine, Doom-style), Figure-8 (medium, Quake-style), Bouncy (large, Pizza Tower-style), Minimal (tiny sway, modern FPS). All driven by movement velocity. Tunable amplitude and speed per preset.
**Rationale:** Multiple presets let us pick the best feel through playtesting without rearchitecting. Bouncy and Figure-8 are the strongest candidates given the cartoony art direction.

## D-028: Enemy data model — universal stats in EnemyData, per-type tuning as exports
**Date:** 2026-07-08
**Decision:** EnemyData resource keeps universal stats (HP, speed, damage, range, cooldown). Per-enemy-type tuning (charge_speed, buff_radius, etc.) lives as @export vars on each enemy's script. EnemyData is NOT extended per type.
**Rationale:** Avoids class explosion (CrocMosquitoData, BoomerMosquitoData). Matches existing Mosquito convention where detection_range, hover_height, etc. are script exports. Universal stats are balanced in .tres files, type-specific tuning in the inspector.

## D-029: Croc Mosquito — charge + close-range bite
**Date:** 2026-07-08
**Decision:** Crocodile Mosquito has both a straight-line charge attack (high damage, locked direction, recovery window) AND a close-range melee bite (when player is point-blank). Wall-bonk during charge triggers longer recovery.
**Rationale:** Charge-only would leave the Croc doing nothing when the player is already in its face during recovery. The bite punishes players who camp at point-blank range. Two attack modes create richer counterplay: dodge the charge at range, don't get greedy during recovery.

## D-030: Buff system — refresh/expiry model on EnemyBase
**Date:** 2026-07-08
**Decision:** Enemy buffs use a refresh/expiry model. The buff source (aura or cloud) calls `apply_buff()` every physics frame on overlapping enemies with a short refresh_time (~0.2s). When an enemy leaves the buff area, the timer expires and stats reset to 1.0×. No enter/exit bookkeeping.
**Rationale:** Handles overlapping clouds, the living-aura→death-cloud handoff, and buff removal on exit with zero bookkeeping. Enemies leaving the cloud naturally lose the buff. Simpler and more robust than reference-counting enter/exit signals.

## D-031: Boomer death — 2s explode fuse, pushable, cloud at final position
**Date:** 2026-07-08
**Decision:** When a Boomer Mosquito reaches 0 HP, it enters a 2-second fuse state instead of dying immediately. Physics stay active during the fuse (gravity, knockback velocity). After the fuse, a lingering buff cloud spawns at the Boomer's current (possibly pushed) position, then the Boomer queue_frees.
**Rationale:** Creates emergent gameplay: the player can knock the fused Boomer away from allies to reposition the cloud. Kill credit (enemy_died signal) fires immediately at 0 HP so scoring isn't delayed. The aura stays active during the fuse for buff continuity.
**Tradeoffs:** More complex than instant-death-spawns-cloud. Worth it for the knockback interaction.

## D-032: Boomer screen-edge danger tint — deferred to HUD system
**Date:** 2026-07-08
**Decision:** The screen edge tint that communicates the Boomer's danger zone (per D-013) is deferred to a future HUD/post-process brief. The Boomer brief documents the hook but does not implement the visual.
**Rationale:** Requires HUD or post-process infrastructure that doesn't exist yet. The Boomer's gameplay function (buff aura + death cloud) works without the visual tell. The tell makes it better, but is a polish layer.

## D-033: Swing direction from camera pitch, not auto-aim target
**Date:** 2026-07-08
**Decision:** Swing animation is selected by the player's camera pitch (look angle), not by the auto-aim target's position. Thresholds: up >15° → overhead, down >20° → diagonal, middle band → horizontal. The horizontal band is widest.
**Rationale:** Gives the player agency over swing type — they develop muscle memory for look-swing-dash rhythm. Target-based selection would feel unpredictable when targets move. Supports the Flow State design pillar.
**Supersedes:** The original D-007 description of "animation selected based on target position." The auto-aim still picks the best target; swing direction is now player-controlled.

## D-034: Fly swatter as first implemented weapon
**Date:** 2026-07-08
**Decision:** The fly swatter is implemented first (with real art), not the sandal. Sandal data preserved in sandal.tres for future use. The weapon system is generic (WeaponData + SpriteFrames resources) so any weapon swaps in cleanly.
**Rationale:** Developer has fly swatter art ready (mamon_arm.png). Art-driven development — build what has assets first. The weapon system doesn't care which weapon is first; the architecture supports swapping via data resources.

## D-035: Time-Stop freeze mechanism — per-entity time factor
**Date:** 2026-07-08
**Decision:** Time-Stop uses a per-entity time factor (not Engine.time_scale or get_tree().paused). Enemies and bullets each carry a `_time_factor: float` broadcast via `EventBus.time_stop_changed(factor)`. They slow themselves by scaling velocity (not delta) and internal timers. Default slow-mo factor ~0.05, with 0.0 for the execution beat.
**Rationale:** Superset of freeze/slow-mo. Orthogonal to hitstop (Engine.time_scale) and pause menu (get_tree().paused). Player, reticle, and Flow drain run at full real speed for free. Per-entity values enable future variation (time-resistant boss, staggered ramp-up).
**Tradeoffs:** Every current and future enemy/bullet must be time-factor-aware — standing discipline cost. Belongs in the enemy-authoring checklist as a shared, overridable helper in EnemyBase.

## D-036: Time-Stop marking model — screen-space proximity brush, one-per-pass
**Date:** 2026-07-08
**Decision:** Marking uses screen-space proximity (not precise ray hit-test). One mark per enemy per reticle pass (must leave and re-enter brush radius to re-mark — Fruit Ninja style). Uncapped marks, skill-driven. Flat per-mark damage, weapon-independent.
**Rationale:** Matches auto-aim assist philosophy (D-007 — assist over precision). One-per-pass rewards deliberate scribbling and kills the "park on one target" exploit. Uncapped fits the comedic power fantasy (frantic mouse-flailing). Flat damage makes Time-Stop its own damage source independent of current weapon.

## D-037: Time-Stop pause behavior and exit ramp
**Date:** 2026-07-08
**Decision:** Pause (Escape) works normally during Time-Stop — freezes the whole sequence, resumes seamlessly. Requires TimeStopSystem to be PAUSABLE (not ALWAYS). Execution: damage lands on the stylized beat, physics/deaths resolve as the factor eases back to 1.0 over ~0.2s (Kill Bill style). Invulnerability hard-blocks all incoming damage for the duration.
**Rationale:** Normal pause behavior is intuitive and requires no special-casing. The exit ramp (ease from slow-mo to normal) creates a dramatic "time resumes" moment. Hard-block invulnerability is simpler and more reliable than conditional damage gating.

## D-038: Time-Stop activation bound to F key
**Date:** 2026-07-08
**Decision:** Time-Stop Slash is activated with F key. Second press (or Flow depletion) triggers execution.
**Rationale:** F is the next available left-hand key near WASD. Single key for both activate and execute keeps the input simple.

## D-039: Execution kills grant Flow at 10% rate
**Date:** 2026-07-08
**Decision:** Enemies killed during the Time-Stop execution phase grant only 10% of normal Flow gain (via `set_kill_gain_scale(0.1)` on FlowComponent). Combo streak still increments normally. Trial value — revisit after playtest.
**Rationale:** Full Flow gain from execution kills would let the player chain Time-Stops indefinitely (spend Flow → kill many → refill → repeat). 10% rewards skill (more marks = more Flow back) without breaking the economy. Combo still counts so the player maintains momentum.

## D-040: Hitstop suppressed during Time-Stop execution
**Date:** 2026-07-08
**Decision:** The TimeStopOverlay coordinator sets `GameManager.hitstop_enabled = false` during the EXECUTING phase and restores it on `execution_finished`. Kill-hitstops are prevented from time-scaling the choreography Tween.
**Rationale:** Multiple kills resolving simultaneously during execution would trigger multiple hitstops, stuttering the Tween and ruining the dramatic beat. Suppression keeps the choreography smooth. Hitstop is restored after execution so normal combat feel returns.

## D-041: Player locked during Time-Stop (channeling/casting)
**Date:** 2026-07-08
**Decision:** During Time-Stop, the player crawls with the world (velocity scaled by the broadcast _time_factor), and cannot attack, dash, or jump. Three phases: CHANNELING (marking — player crawls, mouse drives reticle), CASTING (execution beat — player fully frozen), NONE (normal). Attacks, dash, and jump are gated to NONE phase.
**Rationale:** Prevents exploiting invulnerability for free full-speed repositioning during marking. Makes Time-Stop a commitment — you're powerful but locked in place. The ability costs Flow AND positional control, creating real risk/reward.
**Supersedes:** The brief's original design (D-036/D-037) where the player acted at full speed during marking. Reticle and Flow drain still run at full speed.

## D-042: Flash-snapshot entry + marking-phase desaturation
**Date:** 2026-07-08
**Decision:** Pressing F pops a full-screen white flash (fades over ~0.15s) and eases in mild desaturation (marking_stylize_amount = 0.35) for the entire marking phase. Execution stylize ramps from the marking level to full (no dip). All values are exports.
**Rationale:** The original brief had no visual feedback on entry — time just eased in invisibly. The flash-snapshot creates a visceral "time snaps into focus" moment that punctuates the transition. Mild desaturation during marking distinguishes the marking state from normal gameplay without being as dramatic as execution.

## D-043: HUD on CanvasLayer 15, bottom-left resource bars
**Date:** 2026-07-08
**Decision:** HUD lives on CanvasLayer layer 15 (above weapon 10, below damage flash 20, below Time-Stop 1025). HP + Flow bars stacked bottom-left. Combo display top-right (under kill counter, right-aligned). Kill counter top-right. Wave label top-center (wired to EventBus.wave_started). Reticle stays weapon-owned (not migrated to HUD). HP damage reaction uses flash + scale-punch, never UI shake (per game-ui-design).
**Rationale:** Layer 15 puts HUD above weapon art but below feedback overlays — damage flash tints the whole HUD red (desired), Time-Stop stylize desaturates HUD with the world (intentional). Bottom-left avoids center (sacred for gameplay) and bottom-center (weapon sprite). No UI shake prevents motion sickness while camera shake handles world feel.

## D-044: Mosquitoes always aggro on the player
**Date:** 2026-07-08
**Decision:** Mosquitoes lock onto the player the instant they spawn and never de-aggro, at any range across the arena. Implemented as `@export var always_aggro: bool = true` on mosquito.gd: when true, the mosquito starts in CHASE (skips IDLE/idle-drift) and the CHASE→IDLE distance de-aggro branch is disabled. Toggle remains for future passive/ambient mosquitoes.
**Rationale:** With the WaveSpawner spawning enemies 15–31m from the player (some beyond the 20m detection range), detection-gated aggro left far-spawned mosquitoes idly drifting instead of engaging — dead air in a horde game. Always-aggro guarantees every wave applies immediate forward pressure, matching the Arcade Aggression pillar. Kept as an export (default on) rather than hardcoded so non-hostile mosquito variants stay possible.
**Supersedes:** The mosquito's original detection-range-gated aggro (IDLE until player within 20m). The detection/IDLE logic is retained and used only when `always_aggro` is false.
