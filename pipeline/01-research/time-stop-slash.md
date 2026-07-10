# Time-Stop Slash System — Research

**Date:** 2026-07-08
**Requested by:** Developer (via Research Agent role)
**Status:** Complete — awaiting developer decisions
**GDD reference:** §7 (Flow System → Time-Stop Slash), D-006
**Skills consulted:** godot-development, godot-shaders-basics

---

## Purpose

Surface the technical options and Godot 4.6 API specifics for implementing the Time-Stop Slash — the game's signature mechanic. This document does **not** write a spec or make design decisions; it lays out approaches, tradeoffs, and engine constraints so the Developing agent can spec from an informed position.

## The mechanic in one sentence

Press button → world freezes + player becomes invulnerable → mouse moves a screen reticle that scribbles slash marks onto enemies (multi-mark stackable) while Flow drains → on cancel/depletion the marks execute simultaneously for damage per mark, with a stylized visual, enemies still frozen, then time resumes.

## Integration context (from existing code)

Understanding what's already built shapes every option below:

| Fact | Source | Consequence for Time-Stop |
|---|---|---|
| **Hitstop sets `Engine.time_scale`** (to ~0.05, restored via `create_timer(..., ignore_time_scale=true)`) | `pipeline/03-ready/hit-feedback-system.md` §2 | *Was* the central tension. **Resolved by the 1D decision** — Time-Stop uses a per-entity factor and never touches `Engine.time_scale`, so the two are fully orthogonal. |
| **GameManager uses `get_tree().paused`** for the pause menu, and is `PROCESS_MODE_ALWAYS` | hit-feedback brief §2 | 1D leaves `get_tree().paused` untouched, so **pause works normally over Time-Stop** — Escape freezes the whole tree (TimeStopSystem included) and resume continues. Requires TimeStopSystem to stay `PAUSABLE` (not `ALWAYS`). |
| **Enemies self-drive `_physics_process`** with a state machine + `move_and_slide()` (`mosquito.gd`) | `src/enemies/mosquito/mosquito.gd` | Freezing them requires stopping their `_physics_process` AND their sting timers/tweens, or zeroing their delta. |
| **Enemies are in the `"enemies"` group**; player in `"player"` group | mosquito.gd:42, enemy_base.gd:16 | Iterating all enemies to freeze/mark is trivial via `get_tree().get_nodes_in_group("enemies")`. |
| **Enemies use `Sprite3D` + `HurtboxComponent`/`HealthComponent`** on physics layer 3 | CLAUDE.md, mosquito.tscn | Marking can target the hurtbox (layer 3) or the enemy body; damage routes through `HealthComponent.take_damage()`. |
| **Player look is in `_unhandled_input`** via `event.relative` while `MOUSE_MODE_CAPTURED` | `player.gd:43-51` | Switching to reticle mode = intercept the same relative-motion stream and route it to a virtual cursor instead of head/camera rotation. |
| **Player has no HurtboxComponent yet** and cannot take damage | hit-feedback brief §"What This Brief Does NOT Add" | Invulnerability is partly moot today, but the approach must be forward-compatible. |
| **FlowComponent is BUILT** (`src/components/flow_component.gd`), a child of Player, with `drain(amount)->bool` purpose-made for Time-Stop | flow-system handoff | **Dependency satisfied.** `drain()` deducts and returns `false` when empty → drives both continuous drain and the depletion → execution trigger. `get_current_flow()` / `get_flow_ratio()` feed activation gate + HUD. Not time-factored (belongs to player) → drains at full real speed during Time-Stop. |
| **Camera3D lives under `Head` (→ `Head/ShakeHolder/Camera3D` after hit feedback)** | player.gd:36, hit-feedback brief §4 | The screen-to-world raycast and `unproject_position` calls use this camera; path may shift with the ShakeHolder insertion. |

> **Dependency flag:** The **Flow system is built and ready** (its `drain()` was designed for this exact consumer). Time-Stop also touches the **Hit Feedback system** (EventBus/`HealthComponent`) for routing execution damage — EventBus is deployed; GameManager (pause/hitstop) is pending but, under 1D, Time-Stop is orthogonal to it. **No hard blockers remain — Time-Stop is buildable now.**

---

## Area 1: Bullet Time / Freezing the World

### The core question

The GDD calls it "bullet time," but functionally it is a **hard freeze** (enemies fully stop, and stay stopped through execution), not slow motion. That distinction matters: a hard freeze is cleaner to implement than sustained slow-mo, and it removes the "enemies creep during marking" problem.

### Godot 4 facts (verified)

- **`Engine.time_scale`** multiplies the `delta` handed to *every* `_process` and `_physics_process` in the tree. At `time_scale = 0.0`, delta is `0` — code still runs every frame, but all `x * delta` motion, timers, and animation advancement produce zero progress. **It does not stop code execution; it stops the passage of scaled time.**
- **`process_mode`** values (Godot 4): `PROCESS_MODE_INHERIT` (default, follows parent), `PROCESS_MODE_PAUSABLE` (runs only when tree **not** paused), `PROCESS_MODE_WHEN_PAUSED` (runs only when tree **is** paused), `PROCESS_MODE_ALWAYS` (always runs), `PROCESS_MODE_DISABLED` (never runs).
- **`get_tree().paused = true`** stops all `PAUSABLE`/`INHERIT` nodes completely (zero processing, physics included) and lets `ALWAYS`/`WHEN_PAUSED` nodes keep running with **real, unscaled delta**.
- **`SceneTreeTimer`** (`get_tree().create_timer()`) is affected by `time_scale` **and** by pause **by default**. The 4-arg form `create_timer(time, process_always, process_in_physics, ignore_time_scale)` lets you opt out — this is exactly the trick GameManager's hitstop uses.

### Approaches

#### Option 1A: `Engine.time_scale = 0` (global slow/stop)

Set `Engine.time_scale = 0.0` (or `0.01` for a "creeping" bullet-time look) on activation; restore to `1.0` on execution-complete.

- **Pros:** One line. Affects everything uniformly. Familiar (same lever as hitstop).
- **Cons (significant):**
  - **Collides with hitstop.** Both write the same global. A hitstop timer firing mid-Time-Stop would stomp `time_scale` back to `1.0`. Requires GameManager to expose ownership/guarding.
  - **Freezes the player too.** The reticle movement, Flow drain, camera edge-pan, and execution choreography all run on scaled delta → also zero. Everything driving the effect would need to compute its own **unscaled** delta (via `Time.get_ticks_msec()` deltas or `process_mode` tricks that don't actually help, since time_scale hits `ALWAYS` nodes too). This is the killer drawback.
  - Physics still ticks at delta 0 — generally fine, but particle/tween edge cases exist (known Godot issue where particles jitter when pausing with `time_scale != 1`).

#### Option 1B: `get_tree().paused = true` + `process_mode` overrides

Pause the whole tree. Set the Time-Stop controller, player, reticle/HUD overlay, and Flow drain to `PROCESS_MODE_ALWAYS`. Enemies (default `PAUSABLE`) freeze completely — physics, state machine, sting timers, everything.

- **Pros:**
  - **Real delta for the live nodes.** Player reticle, Flow drain, camera pan, and execution Tween all receive normal unscaled delta — no manual timekeeping. This is the canonical Godot pattern for "cutscene where only some things move."
  - Enemies get *exactly zero* processing (cleaner than delta-0 creep). Their `AnimationPlayer`/tweens also pause automatically.
  - Independent of `Engine.time_scale`, so **coexists with hitstop without a fight** (a hitstop that lands the same frame is irrelevant — nothing is moving anyway; and Time-Stop can reset `time_scale = 1.0` on entry as insurance).
- **Cons:**
  - Shares `get_tree().paused` with GameManager's pause menu → must coordinate (they're mutually exclusive; e.g., Time-Stop refuses to start if `GameManager.state == PAUSED`, and Escape is ignored or cancels Time-Stop during the sequence).
  - Every node that must stay live during the freeze needs `PROCESS_MODE_ALWAYS` set explicitly (player, its input, weapon/HUD overlays, the controller). Easy to miss one.
  - Global VFX already in flight (hit particles, death splats) will also pause — probably desirable, but worth noting.

#### Option 1C: Custom per-enemy `freeze()` flag

Add `freeze()`/`unfreeze()` to `EnemyBase` setting a `_frozen: bool`; each enemy's `_physics_process` early-returns while frozen, and any active `AnimationPlayer`/sting `SceneTreeTimer` is paused/stored. No global pause, no time_scale change.

- **Pros:**
  - **Zero interference** with hitstop and pause menu — fully orthogonal.
  - Per-entity control (could selectively keep a boss phase animating, or freeze only enemies while world hazards continue).
  - Explicit and debuggable.
- **Cons:**
  - Every enemy type must honor the flag (base class can early-return, but subclasses each override `_physics_process`, so discipline required — `mosquito.gd`, future croc/boomer).
  - Must manually pause things `paused` would handle for free: sting timers (`create_timer` callbacks), damage-flash tweens, `AnimationPlayer`. In-flight sniper projectiles (future) would each need to respect the flag too.
  - Binary on/off only — no slow-mo creep.

#### Option 1D: Per-entity time factor — **RECOMMENDED** (developer-selected, 2026-07-08)

The generalization of 1C: instead of a binary `_frozen` bool, every enemy and bullet carries a `_time_factor: float` (1.0 = normal). A global "time-stop active" state broadcasts a factor (e.g. `0.05` for dramatic slow-mo, or `0.0` for a hard freeze) and each entity slows *itself*. This is the **Max Payne / DOOM Eternal / Superhot model** — time is a per-entity property, not a global engine setting.

**How each entity applies the factor:**

- **Movement via velocity, not delta.** `move_and_slide()` uses the physics delta internally — you cannot hand it a scaled delta. So slow a `CharacterBody3D` by scaling its **velocity** (`velocity *= _time_factor` → half speed → half distance per physics tick). At `_time_factor = 0.0`, velocity is zero → frozen. This is *the* Godot gotcha for this approach.
- **Timers scale:** `attack_timer -= delta` → `-= delta * _time_factor`. The mosquito's procedural hover/jitter (`_hover_offset += delta`) already scales naturally since it's delta-driven.
- **Animations scale:** `AnimationPlayer.speed_scale` / `AnimatedSprite3D.speed_scale = _time_factor`.
- **No `SceneTreeTimer` for gameplay timing.** The mosquito's sting uses `get_tree().create_timer(STING_DURATION)`, which ignores the factor and would fire at full speed. Time-aware enemies need manual delta-accumulated timers (or the invulnerability flag simply makes stray attacks harmless — see Area 6).

**Why this is the strongest option — it is a superset of 1A/1B/1C:**

- `_time_factor = 0.0` reproduces the **hard freeze** of 1B/1C; `0.05` gives **slow-mo creep** that 1B/1C can't; per-entity values give variation (time-resistant boss, staggered ramp-back-up, future "time bubble" radius) that 1A can't.
- **Never touches `Engine.time_scale`** → the hitstop conflict (the headline problem in this doc) evaporates entirely.
- **Never touches `get_tree().paused`** → no coordination with GameManager's pause menu.
- Player, reticle, Flow drain, camera pan, and execution Tween never read the factor, so they run at **full real speed for free** — no manual unscaled-delta bookkeeping.

- **Cons (the standing tax):**
  - **Discipline: every enemy and bullet must be time-factor-aware, forever** — not just the three that exist, but croc/boomer/snake/sniper/boss too. This belongs in the enemy-authoring checklist and as a shared, overridable helper in `EnemyBase`.
  - Slightly heavier per-type than 1C's early-return (you scale everything correctly rather than just skipping).
  - Enemies spawned *mid*-effect must start at the current factor (see architecture note below).

**Architecture fit:** enemies are Systems and Systems can't call Managers. Cleanest is an **`EventBus.time_stop_changed(factor)`** signal enemies/bullets subscribe to (fits "multiple systems care → signal"), with the current factor readable from the `TimeStopSystem` (System→System is legal) so a newly spawned enemy can initialize to the right speed.

### Comparison

| | 1A: time_scale=0 | 1B: paused + ALWAYS | 1C: per-enemy flag | **1D: time factor ★** |
|---|---|---|---|---|
| Coexists with hitstop | ❌ fights global | ✅ orthogonal | ✅ orthogonal | ✅ orthogonal |
| Player/reticle stays live | ❌ manual unscaled delta | ✅ real delta | ✅ (never paused) | ✅ (never factored) |
| Freezes enemy timers/anims | delta-0 (creeps) | ✅ automatic | ❌ manual | ❌ manual (scaled) |
| Slow-mo creep possible | ✅ | ❌ binary | ❌ binary | ✅ (any factor) |
| Per-entity control | ❌ | ❌ | ✅ | ✅ |
| Coordination cost | time_scale ownership | share `get_tree().paused` | none | none |
| Standing cost | ~1 line | set process_modes | per-type early-return | **per-type time-awareness** |

### Note on "bullet time" vs "freeze" (design amended 2026-07-08)

The GDD (§7, **D-006**) originally reads as a hard freeze ("all enemies freeze," "remain frozen during execution"). The developer has amended this to **drastic slow-mo** via the per-entity factor (Option 1D). Slow-mo reads more clearly as *time manipulation* (enemies and bullets visibly crawl) rather than a paused screenshot, and the same mechanism still supports a hard freeze (`factor = 0.0`) if desired for the execution beat specifically. **Manager to log the D-006 amendment.**

---

## Area 2: Input Mode Switching (FPS look → reticle)

### Current state

`player.gd` intercepts `InputEventMouseMotion.relative` in `_unhandled_input` and applies it to `_head.rotate_y` / `_camera.rotate_x` while `MOUSE_MODE_CAPTURED`.

### Approaches for the reticle

#### Option 2A: Keep `MOUSE_MODE_CAPTURED`, drive a virtual cursor

Stay captured. While in marking mode, route `event.relative` into a `Vector2 _reticle_pos` accumulator, clamped to the viewport rect, instead of rotating the head/camera.

- **Pros:** Consistent sensitivity (same units as FPS look), cursor can't leave the window, no OS-cursor visibility flicker, seamless return to FPS look (no recentering needed). Matches how the mouse already behaves.
- **Cons:** Must draw the reticle yourself (a Control/TextureRect/`_draw`) since there's no OS cursor. (You want a custom reticle anyway.)

#### Option 2B: Switch to `MOUSE_MODE_VISIBLE`, read `get_viewport().get_mouse_position()`

Release the mouse, read absolute position.

- **Pros:** OS cursor "just works" as the reticle; trivial position read.
- **Cons:** Cursor can leave the game window (loses focus / clicks other apps in windowed mode); transitioning back to `CAPTURED` recenters the mouse and can cause a camera jump; sensitivity/feel differs from FPS look. Weaker fit for a fast action game.

**Leaning:** 2A (virtual cursor) is the stronger fit — it preserves feel and window focus, and a custom reticle is desired regardless.

### Camera edge-pan (10-15%)

When the virtual reticle reaches a screen-edge band (e.g., outer 10-15% margin), rotate the head/camera slowly toward that edge. Straightforward: each frame, if `reticle.x > width * (1 - margin)`, apply `head.rotate_y(-pan_speed * edge_factor * delta)` (and pitch on the camera for vertical), where `pan_speed` is a small fraction (10-15%) of normal look speed and `edge_factor` scales with how deep into the margin the reticle is. Must run on real delta (see Area 1 — favors 1B/1C so this isn't zeroed).

- **Open detail:** does the reticle stay pinned at the edge while the camera pans (RDR Dead Eye style), or does the camera pan and the reticle drift back toward center? Design call.

### Mode transition

A single state flag decides behavior. Cleanest is a **dedicated `TimeStopController`** (System or a node under Player) holding the state; `player.gd` queries it (or receives a signal) to decide whether `_unhandled_input` rotates the camera or forwards relative motion to the reticle. This keeps `player.gd` from ballooning and respects the 400-line limit. Transition in: raise flag, snap reticle to screen center. Transition out: lower flag, resume FPS look (no recenter needed under 2A).

---

## Area 3: Marking Enemies Through the Screen

### Screen → world conversion (verified API)

```gdscript
var from := camera.project_ray_origin(reticle_pos)          # ray start (near plane)
var dir  := camera.project_ray_normal(reticle_pos)          # normalized direction into scene
# physics query:
var space := camera.get_world_3d().direct_space_state
var query := PhysicsRayQueryParameters3D.create(from, from + dir * RAY_LENGTH)
query.collision_mask = 0b00000100        # layer 3 (enemies)
query.collide_with_areas = true          # to hit HurtboxComponent (Area3D)
var hit := space.intersect_ray(query)    # {} if nothing, else {collider, position, ...}
```

### Two detection philosophies

#### Option 3A: Ray hit-test (point at the collider)

Cast the ray each frame from the reticle; whatever collider it hits is the "hovered" enemy; mark on hover (or on a per-tick cadence to control mark rate).

- **Pros:** Precise, uses existing physics layers/hurtboxes, no per-enemy loop.
- **Cons:** Small billboarded flying enemies are **hard to point at exactly** — punishing during a frantic scribble. Requires the ray to intersect the actual collision shape.

#### Option 3B: Screen-space proximity (magnetized)

Each frame, `unproject_position()` every enemy in the group to 2D screen space; any enemy whose screen position is within `mark_radius` px of the reticle gets marked (nearest, or all within radius).

```gdscript
for e in get_tree().get_nodes_in_group("enemies"):
    var sp := camera.unproject_position(e.global_position)
    if reticle_pos.distance_to(sp) < mark_radius:
        _add_mark(e)
```

- **Pros:** Forgiving "brush" feel — the reticle sweeps and marks anything it passes near. Matches the GDD's frantic-scribble intent and the project's generous auto-aim philosophy (D-007: assist over precision). Tunable radius.
- **Cons:** `unproject_position` returns garbage for enemies **behind the camera** — must filter (check the point is in front: `camera.is_position_behind(pos)` or a dot-product test). O(n) per frame over enemies (trivial at MVP counts).

**Leaning:** 3B (proximity) fits the design pillars far better. A **hybrid** is possible: ray to find the primary target under the reticle, proximity to catch the sweep. Present both; developer decides brush radius / whether marking is per-frame or rate-limited.

### Mark rate

Marking every frame while hovering could pile on dozens of marks instantly. Options: (a) rate-limit (one mark per enemy per N ms of hover), (b) one mark per "pass" (mark on enter, must leave and re-enter the radius to mark again — rewards deliberate scribbling), (c) unlimited per-frame (chaotic, fast). Design call — affects balance heavily.

### Mark tracking data structure

The system must track, per enemy, how many marks it has and (for visuals) where each slash line sits. A robust shape:

```gdscript
# key by instance_id (survives the reference; validate before use)
var _marks: Dictionary = {}   # int(enemy_id) -> Array[SlashMark]
```

where each `SlashMark` (a small `RefCounted`/inner class or Dictionary) stores the enemy reference and the slash line's parameters (angle, offset, screen or local endpoints for drawing). Damage at execution = `marks.size() * per_mark_damage`. **Must handle enemies freed mid-sequence** — validate with `is_instance_valid()` (unlikely while frozen, but a queued death from the frame before could land). Keying by `get_instance_id()` avoids holding a stale node reference.

---

## Area 4: Slash Line Visuals

The reticle and marking are **screen-space**, so the slash marks are most naturally drawn in screen space too.

#### Option 4A: 2D overlay — `CanvasLayer` + `Control._draw()` (recommended for marking)

A full-rect `Control` on a `CanvasLayer`. Each frame, `queue_redraw()`; in `_draw()`, for each mark, `unproject_position()` the enemy to 2D and draw a red slash segment through/across it (`draw_line` with width, or `draw_polyline`).

- **Pros:** Trivially matches the screen-space reticle; cheap; fully code-styleable (color, thickness, jitter); lines auto-track each enemy's screen position (moot while frozen, but robust). No 3D orientation math.
- **Cons:** Behind-camera enemies unproject wrong (filter them). Purely 2D — no depth/perspective on the slash (fine for a stylized comic look; arguably *better* for the "scribbled marks" aesthetic).
- **Reference feel:** MGR Blade Mode's marking lines, comic slash overlays.

#### Option 4B: 3D geometry — `MeshInstance3D` + `ImmediateMesh` (or thin quads)

Build slash-line geometry in world space at each enemy.

- **Pros:** Correct depth/occlusion; lives in the world; good if slashes should be part of the 3D scene.
- **Cons:** Orientation math for arbitrary-direction thick lines is fiddly (a known Godot pain point); overkill when marking is screen-space; mismatch between where the player scribbled (screen) and where the line sits (world).

#### Option 4C: `Sprite3D` slash decals (best for the *execution* burst / final art)

Instance a billboarded slash sprite on each enemy per mark (artist-authored slash textures).

- **Pros:** Directly art-driven, matches the billboard 2.5D style, easy to animate (scale/fade) during execution; artist controls the look.
- **Cons:** Needs art (placeholder until then); many marks = many sprites (fine at MVP scale).

**Leaning:** **4A for the marking phase** (fast, screen-space, matches the reticle), optionally transitioning to **4C sprite slashes** for the execution flourish once art exists. 4B only if slashes must be true 3D world objects.

### Execution stylization ("high-contrast")

#### Option S1: Fullscreen shader on `CanvasLayer` + `ColorRect` (recommended)

A full-rect `ColorRect` with a `canvas_item` shader using `hint_screen_texture` + `SCREEN_UV`, toggled on during execution. Can do desaturate + contrast boost + invert/posterize + a red-tint vignette — the "stylized slash world" look.

- **Godot 4.6 gotchas (from docs):** UI/`Window` content renders at layer **1024**; to sit *above* dynamic UI the post-process `CanvasLayer` may need `layer = 1025`. Screen-reading shaders require `hint_screen_texture` and respect draw order.
- **Pros:** Dramatic, fully controllable, animatable via shader uniforms (tween contrast/desaturation in and out). Reuses the shaders skill's `screenspace_*` templates.
- **Cons:** One more shader to author; must sit at the right layer.

#### Option S2: `WorldEnvironment` adjustments

Enable `Environment.adjustment_enabled` and tween `adjustment_brightness/contrast/saturation` (and optionally a color-correction ramp).

- **Pros:** No custom shader; smooth tweenable; affects the 3D render only (UI stays clean).
- **Cons:** Less expressive than a custom shader (no invert/posterize/edge lines); requires a `WorldEnvironment` in the scene (arena will have one).

**Leaning:** S1 (ColorRect shader) for the signature high-contrast look; S2 is a lighter fallback or can layer underneath.

---

## Area 5: Execution Sequence

### The choreography

`freeze (already active) → enable stylize → flash/animate all slash lines → apply damage → hold beat → disable stylize → unfreeze`.

### Sequencing tool

- **`Tween`** (recommended): create on the (default `PAUSABLE`) TimeStopSystem — the tree isn't paused during Time-Stop, so the Tween runs at full real speed while enemies crawl. `tween_callback()` for discrete steps (enable shader, deal damage, ease factor back), `tween_property()` for the shader-uniform/overlay animations, slash-line reveal, and the ~0.2s exit ramp of the broadcast factor (Kill Bill ease-out), `tween_interval()` for the hold beat. Flexible, code-driven, easy to tune. Bonus: since it's `PAUSABLE`, hitting Escape mid-execution pauses the Tween too and resume continues it.
- **`AnimationPlayer`**: better if an artist wants to keyframe the flourish visually. More setup for a mostly-code sequence.

**Leaning:** Tween for MVP (matches the codebase's tween usage in hit-feedback/enemy flash); consider AnimationPlayer later if the flourish gets art-heavy.

### Keeping enemies slowed/frozen while slash VFX animate

Under **1D (time factor)** the controller and overlay never read the factor, so their Tween animates at full real speed while enemies crawl (or sit still at factor 0.0) — slash lines draw and flash normally. During the execution beat the controller can drop the broadcast factor to `0.0` for a clean simultaneous "everything stops, then gets cut" moment, then restore 1.0 on exit. (Under 1A the Tween would be time-scaled to zero unless driven by unscaled time — one of the reasons 1A was rejected.)

### Damage application

Iterate the mark dictionary; for each valid enemy, `health.take_damage(marks * per_mark_damage)`. Route through the existing `HealthComponent` so the hit-feedback signal flow (flash, death VFX, `EventBus.enemy_killed`) fires for free. **Question:** should deaths/knockback/VFX play *during* the frozen execution (dramatic simultaneous pop) or be deferred until unfreeze? Deferring is safer (death `queue_free` timers, knockback physics need unpaused physics). If dealing damage while paused, death VFX spawned as `ALWAYS` will animate; knockback won't apply until physics resumes.

---

## Area 6: Invulnerability During Time-Stop

### Reality check

Under **1D (slow-mo, not freeze)** enemies still *creep*, so a sting or an in-flight projectile can technically still resolve at ~5% speed — meaning **the invulnerability flag genuinely earns its keep here** (it is *not* automatic, unlike a hard freeze). The flag covers stray attacks, damage-over-time zones, gadget/environmental hazards, and projectiles mid-resolution. (If the developer sets `factor = 0.0` — a true freeze — invulnerability becomes near-automatic, but the flag should still exist for the edges.)

### Approaches (forward-looking — player has no HurtboxComponent yet)

#### Option 6A: `_invulnerable` flag checked at the damage routing

When the player eventually has a `HurtboxComponent`/`HealthComponent`, gate `take_damage` (or the hurtbox routing) on a flag the Time-Stop controller sets.

- **Pros:** Central, explicit, reusable for other i-frames (dash i-frames later?). Cheap.
- **Cons:** Requires the health/hurtbox path to consult the flag.

#### Option 6B: Disable the player's `HurtboxComponent`

Set the future player hurtbox `monitoring/monitorable = false` (or `process_mode = DISABLED`) for the duration.

- **Pros:** Physically stops overlap detection; no per-hit check.
- **Cons:** Component-level on/off; must restore exactly; less flexible than a flag if other systems also want to force i-frames.

**Leaning:** 6A (flag) is cleanest and matches the component architecture (a small, explicit gate). Given the freeze already blocks attacks, this is low-stakes today — but the flag should exist so the mechanic is correct once the player can take damage. Note: under **1B (paused)**, a player hurtbox set to `PAUSABLE` is inert during the freeze anyway.

---

## Cross-cutting recommendation (developer decides)

The three technical spines interlock; the freeze choice cascades into everything else:

- **Slow the world via a per-entity time factor (1D)** — developer-selected. Enemies and bullets each carry a `_time_factor` broadcast on activation (drastic slow-mo ~0.05, or 0.0 for a hard freeze). It leaves `Engine.time_scale` and `get_tree().paused` untouched (no hitstop fight, no pause-menu coordination), keeps the player/reticle/Flow-drain at full real speed for free, and is a superset of the freeze options. Its standing cost is per-entity time-awareness discipline for every current and future enemy/bullet.
- **Reticle via virtual cursor (2A)** preserves feel and window focus; a dedicated **`TimeStopController`** holds the mode state so `player.gd` stays lean.
- **Marking via screen-space proximity (3B)** matches the auto-aim/assist philosophy; mark-tracking keyed by `instance_id`.
- **Slash lines via 2D `Control._draw()` overlay (4A)** for marking, **fullscreen ColorRect shader (S1)** for the execution stylization.
- **Execution via Tween** on the `ALWAYS` controller; damage through `HealthComponent` to reuse the hit-feedback pipeline.
- **Invulnerability via a flag (6A)**, low-stakes until the player hurtbox exists.

This clusters into a clean shape: a **`TimeStopSystem`** (`PAUSABLE`, so pause works over it) that owns the state machine (INACTIVE → MARKING → EXECUTING), broadcasts the time factor (via `EventBus.time_stop_changed`), holds the mark dictionary, computes damage, and drains Flow via the FlowComponent — emitting signals for the reticle/input-mode switch and the overlay/shader, which are actuated by a Manager-layer coordinator (input mode + UI are Manager concerns — see architecture note below).

---

## Architecture-layer question (flag for developer + Developing agent)

Per CLAUDE.md's three layers, **which layer owns Time-Stop?** It switches `Input.mouse_mode` and toggles UI overlays — **Manager** concerns — yet it's also core game logic (a **System**). Note 1D removed one Manager concern: it does *not* manipulate `get_tree().paused`. Likely split:

- **System** (`src/systems/time_stop_system.gd`, already reserved in SYSTEMS.md): pure state machine, mark tracking, damage math, Flow drain calc, and broadcasting the time factor — emits signals. `PAUSABLE`.
- **Manager/coordination**: a node that listens and performs the input-mode switch and UI/shader toggling (could live on the player scene or GameManager).

Systems can't call Managers (architecture law), so the input/UI actuation must be driven by signals the System emits. The time-factor broadcast itself fits the `EventBus.time_stop_changed(factor)` signal (enemies/bullets subscribe). The Developing agent should resolve this boundary in the spec.

---

## Open Questions (for the developer)

> **Status key:** ✅ resolved · 🔲 open · ⚪ neutralized by the 1D decision

1. ✅ **Freeze or slow-mo?** → **Slow-mo via per-entity time factor (1D)**, ~0.05, with `0.0` available for the execution beat. Amends D-006. *(2026-07-08)*
2. ✅ **Flow dependency:** → **Satisfied.** The Flow system is already built (`src/components/flow_component.gd`) and its `drain(amount) -> bool` was purpose-designed for Time-Stop ("Continuous costs use `drain()`... returns false when empty" — flow-system handoff). Continuous drain + zero-mark consumption both fall out of `drain()`. Activation gate can use `get_current_flow() > 0` (or a minimum via `try_spend`). **Time-Stop can be built now.** *(2026-07-08)*
3. ✅ **Marking model:** → **Screen-space proximity brush (3B) for now.** Brush radius is a tuning value. *(2026-07-08)*
4. ✅ **Mark rate:** → **One-per-pass (Fruit Ninja style)** — must leave and re-enter the brush to re-mark an enemy. Rewards deliberate scribbling, kills the "park on one target" exploit. *(2026-07-08)*
5. ✅ **Per-mark damage / cap:** → **Uncapped, skill-driven** — marks stack without limit; the comedy is the player frantically flailing the mouse. Per-mark damage is flat (Time-Stop is its own damage source, weapon-independent) and a pure tuning value. *(2026-07-08)*
6. ✅ **Camera edge-pan:** → **Reticle pinned at edge while camera pans slowly** (Dead Eye style), pan speed ~10-15% of normal look, scaling with edge depth. *(2026-07-08)*
7. ✅ **Execution timing:** → **Damage lands on the stylized beat; physical consequences (knockback, death, particle motion) resolve as time eases back to 1.0.** All timing values exposed as tunable exports. *(2026-07-08)*
8. ✅ **Pause during Time-Stop:** → **Pause works normally, no special-casing.** Because 1D never touches `get_tree().paused`, Escape pauses the whole tree — TimeStopSystem, Flow drain, and execution Tween included (all `PAUSABLE`) — and resume continues seamlessly. **Requirement: TimeStopSystem must NOT be `PROCESS_MODE_ALWAYS`.** *(2026-07-08)*
9. ✅ **Reticle sensitivity:** → **Separate, slightly lower** tunable than FPS look (fine-motor marking task). *(2026-07-08)*
10. ⚪ **Hitstop coordination:** *neutralized by 1D* — Time-Stop no longer touches `Engine.time_scale`, so there is no tug-of-war. Hits don't land while enemies are factored down anyway. No action needed.
11. ✅ **Mid-swing sting edge (from 1D):** → **Hard block.** While Time-Stop is active the player ignores all incoming damage outright (invuln flag authoritative) — no reasoning about in-flight attack states. Matches GDD "invulnerable during the entire sequence." *(2026-07-08)*
12. ✅ **Exit ramp (from 1D):** → **Ease back (Kill Bill / Matrix style)**, ~0.2s tween of the broadcast factor from its slowed value up to 1.0, for a smooth "time resumes" whoosh. Per-entity staggered ramp remains a post-MVP flourish. *(2026-07-08)*

---

## What we still don't know (engine-level uncertainties to validate in a prototype)

- Whether hit/death `GPUParticles3D` should also slow with the time factor (they have a `speed_scale` property that could be driven by the broadcast factor) or play at full speed — a feel call to settle in a prototype. No pause/`time_scale` jitter risk under 1D since neither is touched.
- Whether `unproject_position` filtering for behind-camera enemies needs `is_position_behind()` or a manual dot test in 4.6 (both work; pick one in prototype).
- Interaction between the ShakeHolder camera insertion (hit-feedback brief) and the raycast/unproject camera path — verify the final camera node path before wiring.
- One-per-pass hysteresis radius: to avoid an enemy re-marking on tiny reticle jitter at the brush boundary, the "left the brush" test likely needs a slightly larger exit radius than entry radius — confirm the feel in a prototype.

---

## Sources

### Time control & pause
- [Godot Docs: Pausing games and process mode](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html)
- [Godot Docs: Engine class (time_scale)](https://docs.godotengine.org/en/stable/classes/class_engine.html)
- [Godot Forum: Engine.time_scale and timers](https://forum.godotengine.org/t/engine-time-scale-doesnt-work-with-timers/74824)
- [Godot Forum: Timer / Engine.time_scale](https://forum.godotengine.org/t/timer-engine-time-scale/11222)
- [GitHub Issue #76056: particles jitter when pausing with time_scale != 1](https://github.com/godotengine/godot/issues/76056)
- [UhiyamaLab: Controlling Pause with Process Mode](https://uhiyama-lab.com/en/notes/godot/node-process-mode-pause-control/)

### Screen-to-world raycasting
- [Godot Docs: Ray-casting](https://docs.godotengine.org/en/stable/tutorials/physics/ray-casting.html)
- [Godot Docs: PhysicsRayQueryParameters3D](https://docs.godotengine.org/en/stable/classes/class_physicsrayqueryparameters3d.html)
- [Godot Forum: proper way to raycast from screen to 3D world](https://forum.godotengine.org/t/a-proper-way-to-raycast-from-screen-to-3d-world-space/62327)
- [Godot 4 Recipes: Shooting with Raycasts](https://kidscancode.org/godot_recipes/4.x/3d/shooting_raycasts/index.html)

### Slash line / 3D & 2D drawing
- [Godot Docs: Using ImmediateMesh](https://docs.godotengine.org/en/stable/tutorials/3d/procedural_geometry/immediatemesh.html)
- [ratshack: 3D as 2D line drawing (unproject_position + _draw)](https://ratshack.neocities.org/text/godot/linedrawing)
- [Godot Forum: Create 3D lines](https://forum.godotengine.org/t/create-3d-lines/114905)
- [godot-proposals #5683: node to unproject 3D→2D](https://github.com/godotengine/godot-proposals/discussions/5683)

### Post-processing / stylization
- [Godot Docs: Custom post-processing](https://docs.godotengine.org/en/stable/tutorials/shaders/custom_postprocessing.html)
- [Godot Docs: Screen-reading shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html)
- [The Shaggy Dev: UI and post-processing shaders in Godot 4](https://shaggydev.com/2025/04/09/godot-ui-postprocessing-shaders/)
- [GitHub: Godot 4 Color Correction and Screen Effects](https://github.com/ArseniyMirniy/Godot-4-Color-Correction-and-Screen-Effects)

### Reference games (marking/time mechanics — design feel)
- Okami (brush mode), Metal Gear Rising (Blade Mode), Red Dead Redemption (Dead Eye) — cited in GDD §7 for marking-visual and reticle-behavior reference.
