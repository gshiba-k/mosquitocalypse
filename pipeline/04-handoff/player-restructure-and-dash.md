# Player Controller Restructure + Directional Dash — Handoff

## What Was Built

Restructured the prototype player controller from a bare root script into a proper scene + script under `src/player/`. Replaced ConvexPolygonShape3D with CapsuleShape3D, gravity now reads from ProjectSettings, and all tuning values are exports. Added directional dash (Shift + WASD, or Shift alone for forward dash). Updated input actions to named gameplay actions. Updated `world.tscn` to instance the new player scene.

### Post-Brief Testing Fixes

- **Head bob idle recovery:** Camera now lerps back to neutral when the player stops moving instead of freezing mid-stride. Tunable via `bob_recovery_speed` export (default 8.0, ~0.3s settle).
- **Forward/backward bob axis:** Added Z-axis head bob (`bob_forward_amplitude`, default 0.04) using cos phase shift — head leans forward at the top of each stride for natural walk feel.

## Files Created/Modified

- `src/player/player.gd` — Player controller with movement, mouse look, jump, head bob (with idle recovery + forward bob), directional dash (128 lines)
- `src/player/player.tscn` — Player scene: CharacterBody3D (layer=2, mask=1) + CapsuleShape3D (h=1.8, r=0.4) + Head + Camera3D
- `project.godot` — Replaced input actions: `up/down/left/right/sprint` → `move_forward/move_back/move_left/move_right/dash`. Jump unchanged.
- `world.tscn` — Removed inline Player node subtree + orphaned sub_resources (CapsuleMesh, ConvexPolygonShape3D). Added instanced `player.tscn` at same transform.
- `Player.gd` (root) — Deleted

## How to Test

1. Open project in Godot, run the scene (F5)
2. **Movement:** WASD to move, mouse to look — should feel identical to prototype
3. **Jump:** Space on ground — same as before
4. **Head bob:** Walk on ground — camera bobs vertically, horizontally, and slightly forward/back
5. **Head bob recovery:** Stop moving mid-stride — camera smoothly settles back to neutral (~0.3s)
6. **Pitch clamp:** Look up/down — clamped to -80°/+80° (wider range than prototype's -40°/+60°)
6. **Dash with direction:** Hold W + tap Shift — burst forward. Try all four WASD directions.
7. **Dash without direction:** Stand still, tap Shift — dashes in camera-facing direction
8. **Dash in air:** Jump, then tap Shift — should dash horizontally mid-air
9. **Dash anti-spam:** Hold Shift — should only dash once (no repeat)
10. **Dash is horizontal:** Look up at sky, tap Shift — should dash horizontally, not upward
11. **Gravity during dash:** Dash off a ledge — should fall, not float
12. **Camera during dash:** Move mouse while dashing — look should still work
13. **Scene restart:** Press R — scene reloads
14. **Inspector:** Select Player node — verify export groups (Movement, Camera, Head Bob, Dash) with tunable values

## Known Limitations

- Pitch clamp range changed from prototype's -40°/+60° to -80°/+80° per brief — intentional wider FPS range
- No dash VFX or sound — future systems connect to the `dashed` signal
- `_can_spend_flow()` stub always returns `true` — wiring point for FlowComponent
- No i-frames during dash — not in scope per brief
- Debug MeshInstance3D (capsule mesh) from prototype is removed — player is invisible in first-person (correct, camera IS the player's view)

## Integration Notes

- **FlowComponent:** Replace `_can_spend_flow()` stub. Connect to the `dashed` signal for Flow cost deduction.
- **Weapons:** Add `CanvasLayer` → `AnimatedSprite2D` as child of Player for weapon display (D-021)
- **Melee auto-aim:** Add `ShapeCast3D` as child of Head/Camera3D (D-022)
- **HurtboxComponent:** Add as child of Player for receiving enemy damage
- **Audio/VFX:** Connect to `dashed` signal for dash effects
