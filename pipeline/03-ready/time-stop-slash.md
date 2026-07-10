# Time-Stop Slash — Implementation Brief

**Version target:** v0.0.4
**Research:** `pipeline/01-research/time-stop-slash.md` (all 12 questions resolved)
**Decisions:** D-006 (amended — slow-mo via per-entity factor), D-035, D-036, D-037. New this session: activation = **F**, execution kills grant Flow at **10%** rate.
**Dependencies (all deployed):** FlowComponent (`drain()`, `try_spend()`), EventBus, GameManager (`hitstop_enabled`, `state`), Player (camera at `$Head/ShakeHolder/Camera3D`), EnemyBase (emits `EventBus.enemy_killed` synchronously on death), Mosquito.

This is the most complex MVP system. Read the whole brief before starting.

---

## Scope

The signature mechanic: press **F** → world drops to drastic slow-mo + player becomes invulnerable → mouse drives a screen reticle that brushes slash-marks onto enemies while Flow drains → on second F-press or Flow depletion, all marks execute simultaneously (flat damage per mark) with a stylized flash, then time eases back to normal.

Built as a **System brain + Manager-layer coordinator**, connected only by signals (Systems can't call Managers). Per-entity time control via a `_time_factor` broadcast on `EventBus` that every enemy honors.

**Out of scope (documented hooks only):** player HurtboxComponent (invuln flag is forward-compatible), per-entity staggered ramp-back, artist slash sprites (Control._draw placeholder lines for now).

---

## Files to Create/Modify

### Create
- `src/systems/time_stop_system.gd` — **System**, Node. State machine, activation/execution, Flow drain, edge-pan calc, time-factor broadcast, execution Tween. Owns a marker helper.
- `src/systems/time_stop_marker.gd` — **System**, RefCounted. Virtual cursor accumulator, screen-space proximity marking + hysteresis, mark dictionary, slash draw data. (Split out so neither file nears 400 lines and screen math lives in one place.)
- `src/ui/time_stop_overlay.gd` + `.tscn` — **UI / Manager coordinator**. CanvasLayer (`layer = 1025`): a `Control` (`_draw` slash lines + movable marking reticle) and a `ColorRect` (stylize shader). Listens to system signals; toggles visibility; drives the shader uniform; suppresses/restores GameManager hitstop during execution; hides the gameplay reticle during marking.
- `src/effects/time_stop_stylize.gdshader` — **Data/asset**. Fullscreen `canvas_item` shader: desaturate + contrast + red vignette, driven by an `amount` uniform.

### Modify
- `src/autoloads/event_bus.gd` — add `signal time_stop_changed(factor: float)`.
- `src/enemies/enemy_base.gd` — add `_time_factor` infrastructure (var, EventBus subscription, spawn-time init, group query). Shared for ALL enemies.
- `src/enemies/mosquito/mosquito.gd` — honor `_time_factor` (scale velocity + attack timer).
- `src/components/flow_component.gd` — add a kill-gain scale hook for the 10% execution-kill rule.
- `src/player/player.gd` — add `is_invulnerable` flag; connect to system signals for invuln + edge-pan.
- `src/player/player.tscn` — add `TimeStopSystem` child + instance `time_stop_overlay.tscn`; wire NodePaths.
- `project.godot` — add `time_stop` input action (F key).

All scripts are typed, System/UI layered correctly, under 400 lines.

> **⚠️ EnemyBase coordination:** The pending **Croc/Boomer brief** (`03-ready/croc-and-boomer-enemies.md`) also modifies `enemy_base.gd`. The two edits are independent (this adds `_time_factor`; that adds movement/buff helpers) but whichever lands second must merge, and **every enemy — mosquito, croc, boomer — must honor `_time_factor`.** Add it to the enemy-authoring checklist.

---

## Architecture & Signal Flow

```
        F / mouse ──▶ TimeStopSystem (System, PAUSABLE, group "time_stop")
                          │  owns _marker (RefCounted), execution Tween, _current_factor
                          │
   EventBus.time_stop_changed(factor) ──▶ every EnemyBase (velocity/timer scale)
                          │
   signals ▼                                    reads ▲ (Manager→System, legal)
   ├─ marking_started ──────────────▶ TimeStopOverlay: show overlay, hide HUD reticle
   ├─ marking_ended ────────────────▶                  hide overlay, show HUD reticle
   ├─ execution_started ────────────▶                  GameManager.hitstop_enabled=false
   ├─ execution_finished ───────────▶                  hitstop_enabled=true, hide shader
   ├─ stylize_amount_changed(a) ────▶                  ColorRect shader "amount"=a
   ├─ invulnerability_changed(b) ───▶ Player.is_invulnerable=b
   └─ look_pan_requested(Vector2) ──▶ Player rotates head/camera (edge-pan)
```

**Layer rules honored:** the System emits signals and never references the UI/Managers. The overlay is Manager-layer, so it *may* read the System (`get_reticle_pos()`, `get_slash_draw_data()`) and touch GameManager. The System reads FlowComponent and rotates nothing itself (edge-pan is a signal the Player applies). Mouse stays `MOUSE_MODE_CAPTURED` the entire time (virtual cursor, 2A) — no mode switching.

---

## Part 1 — TimeStopSystem (`src/systems/time_stop_system.gd`)

### State machine
```
INACTIVE ──F pressed & try_spend(activation_flow_cost) ok──▶ MARKING
MARKING  ──F pressed OR flow.drain() returns false──▶ EXECUTING
EXECUTING ──execution Tween completes──▶ INACTIVE
```
Pressing F while EXECUTING is ignored. If activation `try_spend` fails (not enough Flow), stay INACTIVE (this is the activation gate + honors "zero-mark still costs Flow").

### Signals
`marking_started`, `marking_ended`, `execution_started`, `execution_finished`, `stylize_amount_changed(amount: float)`, `invulnerability_changed(active: bool)`, `look_pan_requested(delta: Vector2)`.

### Exports (all feel values tunable — nothing hardcoded)
| export | default | meaning |
|---|---|---|
| `slow_factor` | 0.05 | time factor during MARKING |
| `freeze_factor` | 0.0 | time factor during the execution beat |
| `entry_ramp_dur` | 0.08s | ease 1.0 → slow_factor on activation |
| `exit_ramp_dur` | 0.20s | ease 0.0 → 1.0 on execution end (Kill Bill) |
| `activation_flow_cost` | 5.0 | spent on activation (gate + anti-scout) |
| `drain_rate` | 40.0 | Flow/sec drained while MARKING |
| `reticle_sensitivity` | 0.8 | virtual-cursor px per mouse-relative unit |
| `edge_margin` | 0.12 | outer screen band that triggers pan |
| `pan_speed` | 0.9 | max rad/s camera pan at deepest edge |
| `per_mark_damage` | 5 | flat damage per mark (weapon-independent) |
| `execution_flow_gain_scale` | 0.1 | **10%** Flow gain on execution kills |
| `stylize_in_dur` / `hold_dur` / `stylize_out_dur` | 0.1 / 0.15 / 0.15s | execution choreography |
| `slash_flash_dur` | 0.15s | slash-line reveal before damage |

### Setup
- `process_mode = PROCESS_MODE_PAUSABLE` (default — do NOT set ALWAYS; pause must work over it, D-037).
- `add_to_group("time_stop")` in `_ready` (lets mid-effect-spawned enemies query the current factor).
- Resolve `@onready` refs via exported NodePaths: `_camera` (`Head/ShakeHolder/Camera3D`), `_flow` (Player's `FlowComponent`). Instantiate `_marker = TimeStopMarker.new()`.
- `var _current_factor: float = 1.0`.

### `_input(event)` (runs before Player's `_unhandled_input`)
- `time_stop` action pressed → dispatch by state (`_try_activate` / `_start_execution` / ignore); `set_input_as_handled()`.
- While MARKING, `InputEventMouseMotion` → `_marker.update_reticle(event.relative, reticle_sensitivity, viewport_rect)`; `set_input_as_handled()` (so the Player camera never sees it — no player input change needed).

### `_process(delta)` — only while MARKING
1. **Drain:** `if not _flow.drain(drain_rate * delta): _start_execution(); return` (`drain()` returns false at empty — this is the depletion trigger).
2. **Mark:** `_marker.process_marking(_camera, get_tree().get_nodes_in_group("enemies"), brush_enter_radius, brush_exit_radius)`.
3. **Edge-pan:** compute pan from `_marker.reticle_pos` vs viewport rect; if inside `edge_margin`, `look_pan_requested.emit(Vector2(yaw, pitch) * delta)` scaled by edge depth and `pan_speed`. Reticle stays pinned at the edge (clamped in the marker) while the camera pans — Dead Eye style (D-037/Q6).

### `_try_activate()`
`if _flow == null or not _flow.try_spend(activation_flow_cost): return` → `_state = MARKING`; `_marker.reset(viewport_center)`; tween `_broadcast_factor` 1.0 → `slow_factor` over `entry_ramp_dur`; emit `marking_started` + `invulnerability_changed(true)`.

### `_start_execution()` — the choreography Tween (created on this PAUSABLE node)
```
_state = EXECUTING; emit execution_started
tween = create_tween()
  .tween_callback(_broadcast_factor.bind(freeze_factor))         # hard freeze the beat
  .tween_method(_set_stylize, 0.0, 1.0, stylize_in_dur)          # stylize in
  .tween_interval(slash_flash_dur)                                # slash lines flash (overlay)
  .tween_callback(_apply_execution_damage)                        # deal damage
  .tween_interval(hold_dur)                                       # dramatic hold
  .tween_method(_set_stylize, 1.0, 0.0, stylize_out_dur)          # stylize out
  .tween_method(_broadcast_factor, freeze_factor, 1.0, exit_ramp_dur)  # ease time back
  .tween_callback(_finish)
```
Because the tree is NOT paused during Time-Stop, this Tween runs at full real speed while enemies sit frozen. (If Escape is pressed mid-execution, the tree pauses, this PAUSABLE Tween pauses too, resume continues it — free, per D-037.)

### `_apply_execution_damage()`
```
if _flow: _flow.set_kill_gain_scale(execution_flow_gain_scale)   # 10% window
for rec in _marker.get_marked_enemies():                          # [{enemy, marks}], pre-validated
    if is_instance_valid(rec.enemy):
        var hc := rec.enemy.get_node_or_null("HealthComponent")
        if hc: hc.take_damage(rec.marks * per_mark_damage)
if _flow: _flow.set_kill_gain_scale(1.0)
```
`take_damage` → death path emits `EventBus.enemy_killed` **synchronously** (`enemy_base.gd:59`), so the 10% scale is active for every kill in the loop, then restored. Deaths route through the normal pipeline (flash, death VFX, score, combo) for free. GameManager hitstop is suppressed by the coordinator during EXECUTING so the choreography Tween isn't time-scaled by kill-hitstops.

### `_finish()`
`_state = INACTIVE`; `_marker.clear()`; emit `execution_finished`, `invulnerability_changed(false)`, `marking_ended`. (Factor already at 1.0 from the exit ramp.)

### Helpers
- `_broadcast_factor(f)`: `_current_factor = f; EventBus.time_stop_changed.emit(f)`.
- `_set_stylize(a)`: `stylize_amount_changed.emit(a)`.
- `get_current_factor() -> float`, `get_reticle_pos() -> Vector2` (→ `_marker.reticle_pos`), `get_slash_draw_data() -> Array` (→ `_marker.get_slash_draw_data(_camera)`).

---

## Part 2 — TimeStopMarker (`src/systems/time_stop_marker.gd`, RefCounted)

### Data
```gdscript
var reticle_pos: Vector2 = Vector2.ZERO
var _records: Dictionary = {}        # instance_id (int) -> record

# record = { "enemy": Node3D, "marks": int, "inside": bool, "angles": Array[float] }
```
Keyed by `get_instance_id()` so a freed enemy never leaves a dangling reference; validate with `is_instance_valid()` before use (a queued death from the prior frame could land).

### Methods
- `reset(center: Vector2)`: clear records, `reticle_pos = center`.
- `update_reticle(relative, sensitivity, rect)`: `reticle_pos = (reticle_pos + relative * sensitivity).clamp(rect.position, rect.end)` (clamp pins it at edges for Dead-Eye pan).
- `process_marking(camera, enemies, enter_r, exit_r)`: for each enemy, skip if `camera.is_position_behind(enemy.global_position)`; `var sp := camera.unproject_position(enemy.global_position)`; `var d := reticle_pos.distance_to(sp)`. **Hysteresis (one mark per pass, D-036/Q4):**
  - not tracked & `d < enter_r` → create record, `marks = 1`, `inside = true`, push a random `angle`.
  - tracked & `inside` & `d > exit_r` → `inside = false` (must leave to re-mark).
  - tracked & not `inside` & `d < enter_r` → `marks += 1`, `inside = true`, push a random `angle`.
  Uncapped marks (D-036/Q5). `enter_r < exit_r` prevents boundary-jitter double-marking.
- `get_marked_enemies() -> Array`: `[{enemy, marks}]` for valid, marked enemies.
- `get_slash_draw_data(camera) -> Array`: per valid, in-front enemy, one entry **per mark**: `{pos: unproject_position(enemy), angle, length}` (length ∝ the enemy's on-screen size or a constant). The overlay draws these as red segments centred on `pos`.
- `clear()`.

---

## Part 3 — EnemyBase `_time_factor` (shared infrastructure)

Add to `enemy_base.gd` (composes with the existing 126-line file; ~8 new lines):
```gdscript
var _time_factor: float = 1.0

# in _ready(), after existing setup:
EventBus.time_stop_changed.connect(_on_time_stop_changed)
var ts := get_tree().get_first_node_in_group("time_stop")
if ts != null and ts.has_method("get_current_factor"):
    _time_factor = ts.get_current_factor()   # newly-spawned enemy joins at current speed

func _on_time_stop_changed(factor: float) -> void:
    _time_factor = factor
```
**Contract for every enemy subclass** (document in the authoring note):
1. `velocity *= _time_factor` immediately before `move_and_slide()` — scales ALL motion (movement, hover, jitter, separation, knockback) uniformly. `0.05` = crawl, `0.0` = frozen.
2. Scale discrete gate timers by the factor (e.g. attack cooldown) so attacks don't fire at full cadence during slow-mo.
3. Stray `SceneTreeTimer`-based hitboxes (e.g. the sting window) may still resolve at full speed — that's fine: the player is invulnerable during Time-Stop, so any landed hit is harmless.

### Mosquito changes (`mosquito.gd`)
- Line 76-78 choke point: insert `velocity *= _time_factor` **before** `move_and_slide()` (after the knockback add). One line — covers everything.
- `_execute_sting` / `_process_attack`: `_attack_timer -= delta * _time_factor` (line 159) so stings pace with slow-mo.
- (Optional) `_process_death_spiral`: `_death_time += delta * _time_factor` if dying enemies should also slow; low priority (cosmetic corpses).

---

## Part 4 — FlowComponent kill-gain scale (10% rule)

Add to `flow_component.gd`:
```gdscript
var _kill_gain_scale: float = 1.0
func set_kill_gain_scale(scale: float) -> void:
    _kill_gain_scale = scale
```
In `_on_enemy_killed` (line 136), change the gain line to:
```gdscript
var gain := base_gain_per_kill * _combo_multiplier * _kill_gain_scale
```
Default 1.0 leaves normal kills unchanged; the system sets 0.1 only around the execution damage loop. Combo streak still increments normally (design note: revisit if execution should also freeze combo — for now it counts).

---

## Part 5 — Player changes (`player.gd`)

- Add `var is_invulnerable: bool = false` (future HurtboxComponent gates on it; harmless today).
- In `_ready`, get the child system and connect:
  ```gdscript
  var ts := $TimeStopSystem
  ts.invulnerability_changed.connect(func(active): is_invulnerable = active)
  ts.look_pan_requested.connect(_on_time_stop_pan)
  ```
- `_on_time_stop_pan(d: Vector2)`: `_head.rotate_y(d.x)`; `_camera.rotate_x(d.y)`; re-clamp pitch to `[pitch_min, pitch_max]`.
- **No `_unhandled_input` change needed** — the system consumes mouse motion in `_input` + `set_input_as_handled()` while marking, so the camera code never receives it.

---

## Part 6 — TimeStopOverlay (`src/ui/time_stop_overlay.tscn` + `.gd`, Manager coordinator)

### Scene tree
```
TimeStopOverlay (CanvasLayer)          layer = 1025   # above HUD (1024)
│   script = time_stop_overlay.gd  (export: time_stop_system_path, gameplay_reticle_path)
├── SlashLayer (Control)               full-rect; _draw slash lines + marking reticle; hidden by default
└── Stylize (ColorRect)                full-rect; material = time_stop_stylize.gdshader; hidden by default
```

### Behavior
- Resolve `_system` from the exported path (Manager→System read, legal).
- Connect system signals:
  - `marking_started` → `SlashLayer.show()`; hide gameplay reticle.
  - `marking_ended` → `SlashLayer.hide()`; show gameplay reticle.
  - `execution_started` → `GameManager.hitstop_enabled = false`; `Stylize.show()`.
  - `execution_finished` → `GameManager.hitstop_enabled = true`; `Stylize.hide()`.
  - `stylize_amount_changed(a)` → `Stylize.material.set_shader_parameter("amount", a)`.
- `SlashLayer._process`: while visible, `queue_redraw()`. `_draw()`: draw each `_system.get_slash_draw_data()` entry as a red line through `pos` at `angle`±jitter (comic-slash look); draw the marking reticle at `_system.get_reticle_pos()`.
- Gameplay reticle hide: via exported `gameplay_reticle_path` (or a `reticle` group). **Optional one-line `reticle.gd` change:** `add_to_group("reticle")` in its `_ready` if you prefer group lookup over an explicit path.

---

## Part 7 — Stylize shader (`src/effects/time_stop_stylize.gdshader`)

```glsl
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;   // driven by stylize_amount_changed
uniform float contrast = 1.6;
uniform vec4 tint : source_color = vec4(0.9, 0.1, 0.1, 1.0);
uniform float vignette_strength = 1.2;

void fragment() {
    vec3 src = texture(screen_tex, SCREEN_UV).rgb;
    float luma = dot(src, vec3(0.299, 0.587, 0.114));       // desaturate
    vec3 styl = vec3(luma);
    styl = (styl - 0.5) * contrast + 0.5;                    // contrast
    float vig = 1.0 - distance(SCREEN_UV, vec2(0.5)) * vignette_strength;
    styl *= mix(vec3(1.0), tint.rgb, 1.0 - clamp(vig, 0.0, 1.0)); // red edge vignette
    COLOR = vec4(mix(src, styl, amount), 1.0);               // ease in/out via amount
}
```
Notes (from shaders skill): `hint_screen_texture` + `SCREEN_UV` for post-process; `source_color` on the tint; `amount` uniform blends the effect in/out (no branching). The `layer = 1025` CanvasLayer ensures it reads the composited game+HUD frame.

---

## Part 8 — Input action (`project.godot`)

Add under `[input]`:
```
time_stop={
"deadzone": 0.5,
"events": [Object(InputEventKey,..., "physical_keycode":70, ...)]   # F
}
```
(Match the existing action format; `physical_keycode` 70 = F.)

---

## Integration & interaction notes
- **Pause (D-037):** system is PAUSABLE → cannot even be activated while paused (no input while paused); Escape mid-sequence pauses everything including the execution Tween; resume continues. No coordination code needed.
- **Hitstop:** neutralized two ways — Time-Stop never touches `Engine.time_scale`, and the coordinator suppresses `GameManager.hitstop_enabled` during EXECUTING so kill-hitstops don't slow the choreography.
- **Invulnerability:** flag only today (no player hurtbox yet). Under slow-mo enemies still creep, so the flag genuinely matters once the hurtbox exists (D-037/Q11 — hard block).
- **ShakeHolder:** camera path `$Head/ShakeHolder/Camera3D` confirmed present; raycast/unproject use it.
- **Restart (R):** GameManager.restart_scene reloads the scene → system, marks, and factor reset fresh; enemies re-spawn at factor 1.0.

---

## Acceptance Criteria

**Time control**
- [ ] Pressing F drops enemies to `slow_factor` crawl (velocity-scaled) while player, reticle, Flow drain, and execution Tween run at full speed.
- [ ] `EnemyBase._time_factor` is honored by the Mosquito (and is required of Croc/Boomer). An enemy spawned mid-effect starts at the current factor.
- [ ] `Engine.time_scale` and `get_tree().paused` are never touched by Time-Stop.

**Marking**
- [ ] Mouse moves a screen reticle (mouse stays captured); camera does not rotate from the mouse during marking.
- [ ] Sweeping the reticle near an enemy marks it once per pass; must leave (`> exit_r`) and re-enter (`< enter_r`) to add another mark; marks uncapped.
- [ ] Reticle pins at the screen edge and the camera pans slowly (~10-15%) while pinned.
- [ ] Flow drains continuously; hitting empty auto-triggers execution; a second F press triggers it early; activation always costs `activation_flow_cost` even with zero marks.

**Execution**
- [ ] Slash lines flash, all marked enemies take `marks × per_mark_damage`, stylize shader eases in then out, time eases 0→1 over `exit_ramp_dur`.
- [ ] Execution kills grant Flow at 10% of normal; hitstop is suppressed during the sequence so the ramp isn't stuttered.
- [ ] Freed/dying enemies never crash the damage loop (instance-id keyed, validated).

**Architecture**
- [ ] TimeStopSystem (System) emits signals only — never calls the overlay or a Manager. Overlay (UI) reads the system + touches GameManager. Player applies edge-pan/invuln via signals.
- [ ] TimeStopSystem is PAUSABLE. All feel values are exports. Both new scripts < 400 lines.

---

## References
- **Research:** `pipeline/01-research/time-stop-slash.md` (Areas 1-6, all 12 questions resolved).
- **GDD:** §7 (Time-Stop Slash).
- **Decisions:** D-006 (amended), D-035 (per-entity factor broadcast), D-036 (screen-space brush, one-per-pass, uncapped flat damage), D-037 (pause works, exit ramp, hard-block invuln).
- **New decisions this session (for Manager to log, ~D-038+):**
  - Time-Stop activation bound to **F**.
  - Execution kills grant Flow at **10%** (`execution_flow_gain_scale`, trial value) — revisit after playtest.
  - Coordinator suppresses `GameManager.hitstop_enabled` during EXECUTING (prevents kill-hitstops from time-scaling the choreography Tween).
  - Split into `time_stop_system.gd` + `time_stop_marker.gd` for the 400-line limit.
