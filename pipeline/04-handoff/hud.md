# HUD — Handoff

**Brief:** `pipeline/03-ready/hud.md`
**Status:** Implemented — needs in-editor runtime test (Godot MCP not available in this session).

## What Was Built

The first combat HUD: one `CanvasLayer` at `layer = 15` (above the weapon sprite/10, below the damage flash/20 and Time-Stop/1025 — no existing layer touched). HP bar, Flow bar, combo display, kill counter, and a wave label, all reading the player's combat systems and reacting with motion-safe feedback (fade / scale / color only — **never a UI shake**, per game-ui-design). Cartoony placeholder styling: chunky `StyleBoxFlat` bars (thick border, rounded corners) and `LabelSettings` with outline + shadow on every label so text survives any background. Every state carries a number/label backup, so nothing relies on color alone (colorblind-safe).

## Files Created/Modified

### Created
- `src/ui/hud.tscn` — CanvasLayer (layer 15) → Root (Control, mouse IGNORE) → ResourcePanel (VBox, bottom-left: HP row + Flow row), KillCounter (top-right), WaveLabel (top-center), ComboDisplay (top-right, stacked under the kills counter, right-aligned). Bars styled with per-bar `StyleBoxFlat` bg/fill; 4 shared `LabelSettings` (outline+shadow).
- `src/ui/hud.gd` — **Manager layer** (~235 lines). Deferred-frame init, null-guarded component discovery, all signal wiring + reactions.

### Modified
- `src/player/player.tscn` — instanced `hud.tscn` as `HUD` under the player (alongside DamageOverlay / TimeStopOverlay). No other change.

## Reactions (per brief)
- **HP** (`health_changed`): bar value tweens (0.15s); `HP current/max` text always shown; on **loss** → fill flash (white→back) + ResourcePanel **scale-punch** (1.06→1.0, TRANS_BACK, no shake); **<25%** → fill turns red + slow alpha pulse, clears above threshold. `_last_hp` distinguishes damage from heal.
- **Flow** (`flow_changed`/`flow_full`/`flow_empty`): value tweens (0.1s) so decay reads as a smooth drain; at full → looping glow-pulse + "REGEN" tag; on empty → glow stops, tag hides.
- **Combo** (`combo_changed`): `"7×2!"` text (top-right, under the kills counter, right-aligned; pop pivots on the right edge so it grows leftward and never clips the screen edge), scale-pop per increment (overshoot→base, TRANS_BACK), tier escalation by multiplier — white→yellow→orange→red **and** growing base scale (1.0/1.1/1.25/1.45); fades out over 0.3s at streak 0. `×N!` always present so tier reads without color.
- **Kills** (`GameManager.kills_changed`): `"KILLS %d"`, seeded from `total_kills`.
- **Wave:** `set_wave(n)` public hook + `"WAVE %d"`.

## How to Test
1. Run `world.tscn`. On spawn the HUD shows **HP 100/100** (green) and an empty Flow bar — no 0/0 flash (deferred-frame init).
2. Take a hit → HP bar dips smoothly, flashes, the panel scale-punches (no positional shake), number updates. Drop below 25% → bar goes red and pulses.
3. Kill enemies → Flow bar fills; kill counter climbs; combo appears and pops, escalating color+size as the multiplier tiers up (×1→×1.5→×2→×3); let the streak lapse → combo fades out.
4. Fill Flow to max (debug key `5`) → glow-pulse + "REGEN" tag; spend/decay below max → glow stops.
5. Trigger Time-Stop (F) → HUD desaturates/vignettes with the world (Time-Stop shader reads the composited frame — intentional). Take damage → whole HUD washes red (damage flash sits above it — intentional).
6. Wave label updates to the current wave as the spawner starts each wave (see Integration).
7. Resize the window → layout stays anchored (bottom-left / top corners) and readable.
8. Press **R** → HUD re-instances and re-seeds cleanly.

## Known Limitations / Flags
- **Not runtime-tested** — no Godot MCP this session; verified by static review + live IDE diagnostics + signal-signature cross-check.
- **Wave label is wired live (beyond the brief's "placeholder").** The brief predates the WaveSpawner; since `EventBus.wave_started` now ships, `hud.gd` connects it to `set_wave()` so the label tracks real waves. The `set_wave(n)` hook remains for any direct driver. Flag if you'd prefer it left as a static placeholder.
- **Safe margins use the brief's ~48px/40px offsets** (~2.5–4% at 1080p). Fine for a PC title (sharp-edge guidance: 0–5% for PC, 5% only for console). If console is ever targeted, wrap in a SafeArea `MarginContainer` at 5% and/or enable the stretch setting below.
- **Resolution scaling:** layout is anchor-based with 1080p-referenced pixel offsets. Recommend (project-wide, **your call — not changed silently**) Project → Display → Window → Stretch = `canvas_items`, aspect `expand`, reference 1920×1080, so all CanvasLayers scale consistently. Without it, offsets are fixed pixels (fine at/near 1080p).
- Reticle intentionally left weapon-owned (layer 10); not migrated. No damage numbers / wheels / menus (out of scope).

## Integration Notes
- **Manager layer, reads only:** discovers `HealthComponent`/`FlowComponent` via the `"player"` group + `get_node_or_null`, each null-checked (HUD degrades gracefully if a component is absent). `GameManager` and `EventBus` are autoloads (Manager→Manager, fine). No System calls the HUD.
- **No new autoloads.** `hud.gd` typed, ~235 lines (<400).
- **Combo tiers** mirror `FlowComponent.COMBO_TIERS` multipliers (1.0/1.5/2.0/3.0) — keep them in sync if Flow's tiers change.
- **Layer interactions are intentional and need no code:** damage flash (20) washes the HUD red; Time-Stop stylize (1025) desaturates it with the world.

## For the Manager (decisions to log, ~D-045)
- HUD on CanvasLayer **15**; HP+Flow bottom-left, kills top-right, wave top-center, combo top-right under kills (moved from upper-center per developer).
- Reticle stays weapon-owned (not migrated to HUD).
- HP damage reaction = flash + scale-punch, **no UI shake** (motion-sickness sharp-edge).
- (These overlap the D-043 entry already logged — reconcile rather than duplicate.)
- Wave label wired to `EventBus.wave_started` (spawner shipped after the brief).
