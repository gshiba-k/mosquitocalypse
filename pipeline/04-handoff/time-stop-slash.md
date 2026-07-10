# Time-Stop Slash — Handoff

**Version target:** v0.0.4
**Brief:** `pipeline/03-ready/time-stop-slash.md`
**Status:** Implemented — needs in-editor runtime test (Godot MCP not available in this session).

## Post-Brief Revision (developer bugfix request)

Two behavior changes were made **after** the initial build, at the developer's direction — they intentionally override the brief's Dead-Eye design (D-036/D-037, "player acts at full speed during marking"):

1. **Player is now locked into the slash (Channeling → Casting → Normal).** During marking the player *crawls* with the world (velocity scaled by the same broadcast `_time_factor`), freezes fully during the cast beat, and rides the exit ramp back to full control. Weapon attacks, dash and jump are all locked during Channeling + Casting.
2. **Flash-snapshot entry effect.** Pressing F now pops a full-screen white flash (fades over `snapshot_duration`) and eases a mild desaturation (`marking_stylize_amount` = 0.35) in for the whole marking phase, so entering slow-mo *snaps into focus* instead of easing in invisibly. The execution stylize now ramps from that marking level to full (no dip).

## Flurry-Execution Revision (developer request)

Execution changed from "flash once → damage all marks simultaneously" to a **sequential flurry**: on freeze, marks are consumed one at a time in **placement order**, each with its own streak-and-fade animation, and each applies `per_mark_damage` to its enemy **at the moment it's consumed** (so a 3×-marked enemy takes 3 staggered hits, each firing the normal flash/particle/kill pipeline).

- **Marker** now keeps an ordered per-mark list (`_order` of `{enemy, angle, consumed}`) plus a lightweight `inside` hysteresis map. New methods: `get_ordered_marks`, `get_mark_draw_data`, `consume`, `get_pending_slash_draw_data`. Removed `get_marked_enemies`.
- **System** — `_start_execution` builds the flurry: freeze → deepen stylize → for each mark `tween_callback(_consume_mark)` + `tween_interval` → hold → stylize out → time ramp → finish. `_consume_mark(i)` deals the per-mark damage and emits new signal `mark_consumed(pos, angle, length)`. Cadence: `slice_interval` (0.04s) capped by `max_flurry_dur` (0.6s) so large counts stay snappy. 10% Flow window opens before the loop, closes after. `slash_flash_dur` / `_apply_execution_damage` removed.
- **Overlay** — draws pending marks static; on `mark_consumed` spawns a self-animating slash (per-slash tween, ~0.15s: white-hot→red, alpha 1→0, length ×1→×1.4). Draw logic shared via `_draw_slash()`.

## Slash-Mark Visual Revision (developer request)

The placeholder marks were uniform-width `draw_line` segments — rounded caps made them read as round sticks. Replaced with a **tapered lens polygon** (`draw_colored_polygon`): pointed at both tips, widest at the belly, with a thin bright center line as the "cut." Slimmed down (`SLASH_THICKNESS` 6 → 4). They now read as blade slashes. Tunable via `SLASH_THICKNESS` / `SLASH_CORE_WIDTH` / colors in `time_stop_overlay.gd`. Still `_draw`-based placeholders pending artist slash sprites.

## What Was Built

The signature bullet-time mechanic. Press **F** → world drops to per-entity slow-mo + player becomes invulnerable → mouse drives a screen-space reticle that brushes slash-marks onto enemies while Flow drains → second F-press or Flow depletion executes all marks simultaneously (`marks × per_mark_damage`) with a stylized red-vignette flash, then time eases back to normal (Kill Bill exit ramp).

Architecture as specified: a **System brain** (`TimeStopSystem`) that emits signals only, a **RefCounted marker helper** for screen math, a **Manager-layer overlay** that reads the system and touches `GameManager`, and a per-entity `_time_factor` broadcast over `EventBus` that every enemy honors. `Engine.time_scale` and `get_tree().paused` are never touched.

## Files Created/Modified

### Created
- `src/systems/time_stop_marker.gd` — **System / RefCounted** (110 lines). Virtual cursor, instance-id-keyed mark records, screen-space proximity marking with enter/exit hysteresis (one mark per pass, uncapped), slash draw data (one entry per mark, length ∝ on-screen size).
- `src/systems/time_stop_system.gd` — **System / Node** (208 lines). PAUSABLE, group `"time_stop"`. State machine (INACTIVE/MARKING/EXECUTING), Flow drain + activation gate, entry/exit factor ramps, execution choreography Tween, edge-pan calc, all feel values exported. Emits the 7 signals; reads only FlowComponent.
- `src/ui/time_stop_overlay.gd` — **Manager coordinator** (95 lines). Connects system signals; toggles overlay/HUD-reticle visibility; drives shader `amount`; suppresses/restores `GameManager.hitstop_enabled`. Draws slash lines + marking reticle via the `SlashLayer.draw` signal (keeps it a single script).
- `src/ui/time_stop_overlay.tscn` — CanvasLayer `layer=1025` → `SlashLayer` (Control) + `Stylize` (ColorRect w/ ShaderMaterial) + **(Revision)** `Flash` (white ColorRect on top, for the snapshot). All hidden by default.
- `src/ui/time_stop_overlay.gd` — **(Revision)** Stylize now shows for the whole marking phase (not just execution); `_play_snapshot_flash()` pops+fades the white Flash on `marking_started`; `snapshot_duration`/`snapshot_color` exports.
- `src/systems/time_stop_system.gd` — **(Revision)** `marking_stylize_amount` export; entry ramp now eases factor **and** stylize in together (parallel tween); execution stylize ramps from the marking level to full.
- `src/effects/time_stop_stylize.gdshader` — canvas_item post-process: desaturate + contrast + red edge vignette, blended by `amount` uniform (no branching).

### Modified
- `src/autoloads/event_bus.gd` — added `signal time_stop_changed(factor: float)`.
- `src/enemies/enemy_base.gd` — added `_time_factor`, EventBus subscription, spawn-time init from the `time_stop` group (mid-effect spawns join at current factor), `_on_time_stop_changed` handler.
- `src/enemies/mosquito/mosquito.gd` — `velocity *= _time_factor` before `move_and_slide()`; attack timer and death-spiral timer scaled by `_time_factor`.
- `src/components/flow_component.gd` — added `_kill_gain_scale` + `set_kill_gain_scale()`; gain line now multiplies by it (default 1.0 → no change to normal kills).
- `src/player/player.gd` — added `is_invulnerable` flag; `_ready` connects to `TimeStopSystem.invulnerability_changed` + `look_pan_requested`; `_on_time_stop_pan` rotates head/camera with pitch re-clamp. **(Revision)** added `TimeStopPhase {NONE, CHANNELING, CASTING}`, `is_attack_locked` flag, `_time_stop_factor` (from `EventBus.time_stop_changed`); velocity scaled by the factor while in a Time-Stop phase; dash/jump initiation gated to `NONE`; phase set from `marking_started`/`execution_started`/`marking_ended`.
- `src/weapons/sandal_weapon.gd` — **(Revision)** `_physics_process` early-returns before attack input when `_is_attack_locked()` (reads parent's `is_attack_locked` via `get()`, no type coupling). Auto-aim still updates.
- `src/player/player.tscn` — added `TimeStopSystem` child (camera_path + flow_component_path wired) and instanced `time_stop_overlay.tscn` (time_stop_system_path wired).
- `src/ui/reticle.gd` — `add_to_group("reticle")` so the overlay can hide it during marking.
- `project.godot` — added `time_stop` input action (physical F, keycode 70).

## How to Test

1. Open the project in Godot 4.6 and run `world.tscn`.
2. Bank Flow — kill a few mosquitoes, or press **debug key `5`** (debug builds only) to fill Flow to max instantly. Need ≥ `activation_flow_cost` = 5 to activate.
3. **Press F** → a white flash snaps the screen, the world desaturates and drops to a crawl, and **the player also crawls** (WASD gives a slow drift, not a run). Try to **swing (LMB), dash, jump** — all locked. The reticle and Flow drain stay full-speed. A yellow marking reticle appears; the HUD crosshair hides.
4. **Move the mouse** — the reticle moves, the camera does NOT rotate from the mouse. Sweep across enemies: each gets one red slash mark per pass; sweep off (past exit radius) and back on to stack more marks.
5. **Push the reticle to a screen edge** → it pins and the camera pans slowly (Dead-Eye style).
6. **Press F again** (or let Flow hit empty) → player freezes, then the marks fire **one-by-one in placement order** (rapid *shk-shk-shk* flurry) — each slash flares white→red and fades while its enemy takes `per_mark_damage` at that instant (heavily-marked enemies get multiple staggered hits). After the last slice: hold, stylize eases out, time + control ramp back together. Verify a big combo reads as a fast wave of pops, not one instant blob.
7. Confirm execution kills grant only ~10% Flow, and the choreography isn't stuttered by kill-hitstops.
8. **Escape mid-sequence** should pause everything (incl. the execution Tween); resume continues it. **R** restarts clean.

**Tuning:** every feel value is an export on the `TimeStopSystem` node (grouped: Time / Flow / Marking / Edge Pan / Execution). Shader look is tunable on the `Stylize` ColorRect material (contrast, tint, vignette_strength).

## Known Limitations
- **Not runtime-tested** — Godot MCP was unavailable this session; verified by static review + live IDE diagnostics only. Needs a play-test pass.
- **No player hurtbox yet** — `is_invulnerable` is a forward-compatible flag with no consumer today (enemies still creep during slow-mo, so it will matter once the hurtbox lands).
- **Slash visuals are placeholder** `Control._draw` tapered-lens polygons (blade-shaped, slim); awaiting artist slash sprites.
- **Exit ramp-back is uniform**, not per-entity staggered (out of scope).
- Enemy sting hitboxes use `SceneTreeTimer` and may still resolve at full speed during slow-mo — harmless while the player is invulnerable (documented in brief Part 3).

## Integration Notes
- **⚠️ EnemyBase coordination:** the pending Croc/Boomer brief also edits `enemy_base.gd`. My change only adds `_time_factor` infrastructure — independent of the movement/buff helpers. Whichever lands second must merge. **Every new enemy MUST honor `_time_factor`:** `velocity *= _time_factor` immediately before `move_and_slide()`, and scale discrete gate timers (e.g. attack cooldown) by it. Add to the enemy-authoring checklist.
- **Two exports not in the brief's table** were added to satisfy "all feel values are exports": `brush_enter_radius` (60px) and `brush_exit_radius` (100px). `enter < exit` prevents boundary-jitter double-marking.
- **Reticle hiding** uses the `reticle` group (one-liner in `reticle.gd`) rather than an exported path, since the overlay is a separately-instanced scene.
- **Overlay drawing** is done from the `SlashLayer.draw` signal handler inside the single coordinator script (CanvasLayer has no `_draw`), avoiding a second drawer script.

## For the Manager (decisions to log, ~D-041+)
- Time-Stop activation bound to **F** (`time_stop` action, physical keycode 70).
- Execution kills grant Flow at **10%** (`execution_flow_gain_scale`, trial value — revisit after playtest).
- Coordinator suppresses `GameManager.hitstop_enabled` during EXECUTING (prevents kill-hitstops time-scaling the choreography Tween).
- Split into `time_stop_system.gd` + `time_stop_marker.gd` for the 400-line limit.
- Added `brush_enter_radius`/`brush_exit_radius` exports (not in original table).
- **Revision — overrides D-036/D-037:** player is locked into the slash (Channeling→Casting→Normal): crawls with the world, cannot attack/dash/jump during the effect. Movement reuses the enemy `_time_factor` broadcast; attack lock via `Player.is_attack_locked`.
- **Revision:** flash-snapshot entry effect + mild marking-phase desaturation (`marking_stylize_amount` = 0.35, `snapshot_duration` = 0.15) to punctuate the transition into slow-mo.
- **Revision:** execution is a sequential **flurry** — marks consumed one at a time in placement order, each with its own animation and its own damage tick (`slice_interval` = 0.04, `max_flurry_dur` = 0.6). Replaces the simultaneous flash+damage-all.
