# HUD — Implementation Brief

**Version target:** v0.0.4
**Skills consulted:** game-ui-design (patterns: Readability Under Motion, HUD positioning; sharp-edges: no-text-outline, motion-sickness/never-shake-UI, resolution-scaling, colorblind-redundancy).
**Depends on (all deployed):** HealthComponent (`health_changed`, `get_current_health/get_max_health`), FlowComponent (`flow_changed`, `flow_full`, `flow_empty`, `combo_changed`, `get_current_flow/get_max_flow`), GameManager (`kills_changed`, `total_kills`).

The first combat HUD: HP bar, Flow bar, combo display, kill counter, and a wave-number placeholder — on one shared CanvasLayer, cartoony placeholder styling (D-017).

---

## Scope

Build a single HUD scene that reads the player's combat systems and displays them, reacting with punchy but motion-safe feedback. Placeholder visuals (StyleBoxFlat bars, outlined labels) — art/font pass comes later.

**Out of scope:** the reticle (stays weapon-owned — see Integration), weapon/gadget wheels, pause/game-over menus, settings, real wave data (spawner not built — placeholder only), damage numbers, minimap.

---

## Layer placement (fits the existing CanvasLayer stack)

Current stack in `player.tscn`: `SandalWeapon` = **10** (weapon sprite + reticle), `DamageOverlay` = **20** (red damage flash), `TimeStopOverlay` = **1025** (slash + stylize).

**HUD CanvasLayer `layer = 15`** — above the weapon sprite (bars never hide behind it), below the damage flash (a hit still tints the whole HUD red — desired feedback), below Time-Stop (the stylize shader desaturates + vignettes the HUD along with the world during marking — intentional, keep it). No change to any existing layer.

---

## Architecture

- **Manager layer.** Reads Systems (HealthComponent/FlowComponent) and an autoload (GameManager); never called by a System.
- **Files:** `src/ui/hud.tscn` + `src/ui/hud.gd`. Instanced in `player.tscn` (consistent with DamageOverlay/TimeStopOverlay living there).
- **Component discovery:** `var player := get_tree().get_first_node_in_group("player")`, then `player.get_node_or_null("HealthComponent")` / `get_node_or_null("FlowComponent")`. **Null-check every component** and skip wiring gracefully if absent (constraint).
- **Init ordering:** in `_ready`, `await get_tree().process_frame` before reading initial getter values, so component `_ready` (which sets `_current_health`) has run — avoids a race that would show HP 0/0. Then connect signals and seed the bars.
- GameManager is an autoload; connect `GameManager.kills_changed` directly (Manager→Manager, fine).

---

## Scene tree — `hud.tscn`

```
HUD (CanvasLayer)                         layer = 15; script = hud.gd
└── Root (Control)                        anchors_preset = 15 (full rect); mouse_filter = IGNORE
    ├── SafeArea (MarginContainer)        anchors_preset = 15; margins = 5% (via theme_override_constants); OR anchor offsets
    │   └── (layout children anchored inside)
    ├── ResourcePanel (VBoxContainer)     anchor bottom-left; the HP+Flow stack
    │   ├── HealthRow (HBoxContainer)
    │   │   ├── HealthLabel (Label)       "HP"
    │   │   ├── HealthBar (ProgressBar)    min 0, max 100
    │   │   └── HealthValue (Label)        "100/100"
    │   └── FlowRow (HBoxContainer)
    │       ├── FlowLabel (Label)          "FLOW"
    │       ├── FlowBar (ProgressBar)      min 0, max 100
    │       └── RegenTag (Label)           "REGEN" (hidden unless flow full)
    ├── ComboDisplay (Label)              anchor top-center-ish (upper third); big; centered; hidden at streak 0
    ├── KillCounter (Label)               anchor top-right; "KILLS 0"
    └── WaveLabel (Label)                 anchor top-center; "WAVE 1" (placeholder)
```

`Root` and all non-interactive nodes use `mouse_filter = MOUSE_FILTER_IGNORE` so the HUD never eats gameplay clicks. Every `Label` uses a shared `LabelSettings` with an **outline (2px, dark) + soft shadow** (sharp-edges: no-text-outline — text must survive any background). Bars use `StyleBoxFlat` (thick border, rounded corners, bold fill) for the Pizza-Tower/Cartoon-Network chunk; swap to `TextureProgressBar` when art exists.

### Layout — bottom-left stack (chosen)
Reference 1080p; anchor-relative so it scales with the viewport (sharp-edges: resolution-scaling).

| Element | Anchor | Approx pos/size @1080p | Notes |
|---|---|---|---|
| ResourcePanel (HP+Flow) | bottom-left | ~(48, -140) from bottom-left, width ~380 | HP row above Flow row; sits left of the weapon sprite |
| HealthBar | — | ~320×34 | fill green; →red under 25% |
| FlowBar | — | ~320×26 | fill cyan/blue; glow when full |
| ComboDisplay | top-center | y ≈ 22% down, centered | large (≈56–72px), well above the reticle |
| KillCounter | top-right | ~(-48, 40) | ~24px |
| WaveLabel | top-center | ~(0, 40) | ~24px, placeholder |

Center (reticle) and bottom-center (weapon) stay clear (game-ui-design: center is sacred, HUD-obscures-gameplay).

---

## Signal wiring & reactions

All connections in `hud.gd._ready` (after the deferred frame), each guarded by a null check.

### HP bar — `health_changed(current: int, max_hp: int)`
- Set `HealthBar.max_value = max_hp`, tween `HealthBar.value` toward `current` (~0.15s) for smooth motion.
- Update `HealthValue` = `"%d/%d"` (number is the colorblind-safe backup, always present).
- **On loss** (`current < _last_hp`): flash the fill (modulate → white → back, ~0.1s) + scale-punch the ResourcePanel (1.0→1.06→1.0, <150ms, ease-out). **No shake** — game-ui-design forbids UI shake (motion-sickness); the world shake is CameraShaker's job.
- **Low-HP state** (`current/max < 0.25`): fill color → red + slow alpha pulse; clears when back above threshold. (Color **and** number/label, never color alone.)
- Track `_last_hp` to distinguish loss from heal.

### Flow bar — `flow_changed(current: float, max_flow: float)` / `flow_full` / `flow_empty`
- `flow_changed`: set `FlowBar.max_value = max_flow`, tween `FlowBar.value` toward `current` (~0.1s) so decay reads as a smooth drain.
- `flow_full`: start a glow-pulse (modulate/border tween loop) and show `RegenTag` ("REGEN") — signals max-Flow HP-regen is active.
- `flow_empty`: stop the glow, hide `RegenTag`.
- (Optional) tint the fill brighter as ratio approaches 1.0 using `get_flow_ratio()`.

### Combo — `combo_changed(streak: int, multiplier: float)`
- `streak == 0`: fade `ComboDisplay` out over ~0.3s (game-ui-design fade-out timing), then hide.
- `streak > 0`: set text `"%d  ×%s!"` (streak + multiplier, e.g. `"7  ×2!"`); show; **scale-pop** the label (1.3 → 1.0, ~0.12s, `TRANS_BACK`/ease-out) each increment — punchy.
- **Tier escalation** by `multiplier` (redundant color + size, matches FlowComponent's tiers 1.0/1.5/2.0/3.0):
  - 1.0 → white, base size
  - 1.5 → yellow, +10%
  - 2.0 → orange, +25%
  - 3.0 → red, +45% (peak energy)
  - Text always carries the `×N!`, so tier reads without color (colorblind-safe).

### Kills — `GameManager.kills_changed(total: int)`
- `KillCounter.text = "KILLS %d" % total`. Seed from `GameManager.total_kills` on init.

### Wave — placeholder
- Static `WaveLabel.text = "WAVE 1"`. Reserve the anchor/space. Add a `set_wave(n)` method + a TODO comment so the future wave spawner can drive it (no signal exists yet).

---

## Integration notes
- **Reticle: left as-is.** It lives on `SandalWeapon` (layer 10), already `add_to_group("reticle")`s itself, recenters on resize, and the weapon writes `target_locked`/`swing_indicator` to it. Moving it into the HUD would break the weapon's node reference for no real benefit. Revisit centralizing it when a WeaponManager exists.
- **Damage flash (layer 20)** stays above the HUD — a hit visibly washes the HUD red. No interaction code needed.
- **Time-Stop:** HUD stays visible during marking so the player watches Flow drain in real time. The stylize shader (1025) reads the composited frame including the HUD → HUD desaturates/vignettes with the world. Intentional; do not special-case.
- **Restart (R):** GameManager reloads the scene → HUD re-instances fresh; re-seed from getters on the new `_ready`.
- **Resolution:** anchor-based layout + a shared scaling reference. Recommend (optional, project-wide) setting Project → Display → Window → Stretch = `canvas_items`, aspect `expand`, reference 1920×1080 so all CanvasLayers scale consistently — flag for the developer, don't change silently.

---

## Acceptance Criteria
- [ ] HUD is one CanvasLayer at `layer = 15`, instanced in `player.tscn`; no existing layer changed.
- [ ] HP bar tracks `health_changed`, shows `current/max` text, flashes + scale-punches on damage (no shake), turns red + pulses under 25%.
- [ ] Flow bar tracks `flow_changed` with smooth drain; glow-pulses + shows REGEN while full (`flow_full`), stops on `flow_empty`.
- [ ] Combo shows `streak ×mult!`, scale-pops per increment, escalates color+size by tier, fades out at streak 0.
- [ ] Kill counter tracks `GameManager.kills_changed`; wave placeholder present with a `set_wave()` hook.
- [ ] All components null-checked; HUD degrades gracefully if any is missing. Initial values seeded correctly (no 0/0 flash on spawn).
- [ ] Every label has an outline/shadow; bars have contrasting backgrounds; layout stays within a ~5% safe margin and scales with viewport resize.
- [ ] `hud.gd` typed, < 400 lines, Manager layer (reads systems only). No new autoloads.

---

## References
- **GDD:** §7 (Flow/combo), §8 (Health), §10 (cartoony art direction).
- **Skill:** game-ui-design — Readability Under Motion, HUD-obscures-gameplay, no-text-outline, motion-sickness (never shake UI), colorblind redundancy, resolution-scaling.
- **Decisions:** D-017 (cartoony HUD, not sterile minimalist).
- **New decisions this session (for Manager to log, ~D-039+):**
  - HUD on CanvasLayer **15** (above weapon 10, below damage flash 20, below Time-Stop 1025).
  - HP + Flow bars stacked **bottom-left**; combo upper-center; kills top-right; wave top-center.
  - Reticle stays weapon-owned (not migrated to the HUD) for now.
  - HP damage reaction = flash + scale-punch (**no UI shake**, per game-ui-design).
