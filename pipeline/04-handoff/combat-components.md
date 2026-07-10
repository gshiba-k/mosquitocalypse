# Combat Components (Health / Hitbox / Hurtbox) — Handoff

## What Was Built

Three reusable component scenes forming the combat plumbing. Any entity that deals or receives damage uses these. All System layer, entity-agnostic, following the component pattern from `Agent Files/CLAUDE.md`.

Hit registration flow: HurtboxComponent detects overlap → type-checks for HitboxComponent → calls `register_hit()` for dedup → reads damage → calls `take_damage()` on HealthComponent → emits `hurt_received`.

## Files Created/Modified

- `src/components/health_component.gd` — HP management: take_damage, heal, death gate (40 lines)
- `src/components/health_component.tscn` — Node3D root, script attached
- `src/components/hitbox_component.gd` — Damage-dealing zone: activate/deactivate, hit blacklist dedup (30 lines)
- `src/components/hitbox_component.tscn` — Area3D root (monitoring=false, monitorable=true) + CollisionShape3D (disabled)
- `src/components/hurtbox_component.gd` — Damage-receiving zone: area_entered handler, routes to HealthComponent (27 lines)
- `src/components/hurtbox_component.tscn` — Area3D root (monitoring=true, monitorable=true) + CollisionShape3D (enabled)

No files modified. No new autoloads.

## How to Test

These components are standalone — they need to be wired into an entity scene to test in-game. For now, verify in the Godot editor:

1. Open each `.tscn` — verify scene tree matches spec (root type, child nodes, properties)
2. Check scripts attach without errors (no red X in the Script panel)
3. For a manual integration test, temporarily add to a test scene:
   - Add HealthComponent + HurtboxComponent (set `health_component_path` to `../HealthComponent`) to a Node3D
   - Add HitboxComponent to a separate Node3D
   - Assign shapes to both CollisionShape3D nodes
   - Set hitbox collision_layer=4, hurtbox collision_mask=4
   - Call `hitbox.activate()` from a script, move them to overlap
   - Verify: `hurt_received` emits, health decreases, `hit_landed` emits
   - Verify: second overlap during same activation does NOT re-trigger (dedup)
   - Call `hitbox.deactivate()` then `hitbox.activate()` — dedup resets, new hit registers

## Known Limitations

- No knockback direction or force — future scope
- No damage types (fire, electric, etc.) — future scope
- No invincibility frames — handled by the entity or a future system
- CollisionShape3D has no shape assigned in any component — intentional, set per instance

## Integration Notes

- **Player:** Add HurtboxComponent as child (collision_mask=5 for enemy attacks). Add HealthComponent as sibling. Set `health_component_path` to `../HealthComponent`.
- **Enemies:** Add HurtboxComponent (collision_mask=4 for player attacks) + HealthComponent. Add HitboxComponent (collision_layer=5) for their attacks.
- **Weapons:** Player's HitboxComponent uses collision_layer=4. Call `activate()` on damage frames, `deactivate()` when swing ends.
- **Melee auto-aim:** ShapeCast3D detects HurtboxComponents directly (D-022). HitboxComponent still needed for enemy attacks and persistent damage zones.
- **Audio/VFX:** Connect to `hit_landed` (on hitbox) and `hurt_received` (on hurtbox) for hit feedback.
- **Flow system:** Connect to HealthComponent's `died` signal via EventBus for kill tracking → Flow gain.
