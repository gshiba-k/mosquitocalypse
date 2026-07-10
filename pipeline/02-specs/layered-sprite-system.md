# Layered Sprite System — Spec

## Overview

Enemies use layered billboarded sprites — separate body and wing AnimatedSprite3D nodes that animate independently. Wings flap on a constant loop while the body plays state-driven animations (idle, attack, hurt). This replaces the single `Sprite3D` node convention.

## Architecture

**Layer:** System (visual presentation, no Manager calls)

### Scene Tree Pattern

Every enemy uses a `SpriteRoot` (Node3D) container holding one or more sprite children:

```
EnemyRoot (CharacterBody3D)
├── CollisionShape3D
├── SpriteRoot (Node3D)
│   ├── WingSprite (AnimatedSprite3D, billboard, optional)
│   └── BodySprite (AnimatedSprite3D or Sprite3D, billboard)
├── HealthComponent
├── HurtboxComponent
├── HitboxComponent
└── ...
```

**Node naming is mandatory.** `enemy_base.gd` locates sprites by these exact names:
- `SpriteRoot` — Node3D container
- `BodySprite` — primary visual, always present
- `WingSprite` — wing overlay, optional (null-safe in all code paths)

### Layer Ordering

Wings render behind the body using `sorting_offset`:
- **WingSprite:** `sorting_offset = 0.01` (treated as farther → drawn first → behind)
- **BodySprite:** `sorting_offset = 0.0` (default → drawn on top)

Do NOT use Z-position offsets for layering — billboard sprites face the camera, so a Z offset in parent space would flicker as the camera orbits.

### Wing Positioning

WingSprite has a Y-offset within SpriteRoot to position wings near the top of the body. This value is per-enemy (set in the .tscn, tuned visually in editor). Typical range: 0.2–0.4.

### Billboard

Both BodySprite and WingSprite set `billboard = BILLBOARD_ENABLED` independently. The SpriteRoot container does NOT billboard (it's a plain Node3D).

### Pixel Filtering

All sprite nodes: `texture_filter = TEXTURE_FILTER_NEAREST` (pixel art, no smoothing). Match `pixel_size` across body and wings for visual consistency.

## Data Model

### SpriteFrames Resources

Each enemy with layered sprites has two SpriteFrames .tres files:

**Body SpriteFrames** (`data/enemies/<enemy>_body_frames.tres`):

| Animation | Frames | Loop | FPS | Usage |
|---|---|---|---|---|
| `idle` | 2+ | Yes | ~4 | Default state |
| `attack` | 1+ | No | ~8 | During attack/sting |
| `hurt` | 1 | No | — | Damage flash + death (same frame for both) |

**Wing SpriteFrames** (`data/enemies/<enemy>_wing_frames.tres`):

| Animation | Frames | Loop | FPS | Usage |
|---|---|---|---|---|
| `flap` | 2 | Yes | ~12 | Constant loop, speed varies by state |

Base FPS is set in the SpriteFrames resource. Per-state speed variation is applied via `speed_scale` on the AnimatedSprite3D at runtime.

## Behavior

### Visual Effects (enemy_base.gd)

**Damage flash (`_flash_damage`):**
1. Find all sprite children of SpriteRoot
2. Set ALL sprites to `FLASH_COLOR` (modulate)
3. Tween ALL sprites back to `Color.WHITE` in parallel
4. BodySprite only: play "hurt" animation, return to "idle" after tween
5. WingSprite continues flapping uninterrupted (only modulate changes)

**Scale punch (`_scale_punch`):**
1. Scale the SpriteRoot node to 1.3x
2. Tween back to 1.0x with `TRANS_BACK` overshoot
3. Transform propagation applies the scale to ALL children automatically — no iteration needed

**Legacy fallback:** If `SpriteRoot` is not found, methods fall back to `get_node_or_null("Sprite3D")` for backward compatibility. All enemies should use SpriteRoot — the fallback is a safety net, not a design choice.

### Wing Flap Speed

Individual enemy scripts set `WingSprite.speed_scale` on state transitions:

| State | Typical speed_scale | Feel |
|---|---|---|
| Idle | 0.5 | Relaxed hover |
| Chase | 1.5 | Aggressive pursuit |
| Attack | 2.0 | Frantic |
| Dead | 0.0 (`.stop()`) | Wings freeze mid-frame |

Exact values are per-enemy (exports or constants in the enemy script).

### Death

On death:
1. BodySprite plays "hurt" animation (same as damage flash)
2. WingSprite stops (`.stop()`) — wings freeze in place
3. Both sprites fade together during death spiral (modulate.a)

## Integration

### Signals

No new signals. The system uses existing:
- `HealthComponent.health_changed` → `_flash_damage()` + `_scale_punch()` (already wired in enemy_base.gd)
- `HealthComponent.died` → `_die()` (already wired)

### Dependencies

- `enemy_base.gd` must be updated before any enemy scene is converted
- Enemy scripts reference `$SpriteRoot/BodySprite` and `$SpriteRoot/WingSprite` via `@onready`
- WingSprite references must be null-safe for enemies without wings (croc, boomer until art arrives)

## Conventions

| Rule | Detail |
|---|---|
| Container name | Always `SpriteRoot` |
| Body sprite name | Always `BodySprite` |
| Wing sprite name | Always `WingSprite` (when present) |
| Layering | `sorting_offset` only, never Z-position |
| Modulate effects | Must iterate all SpriteRoot children |
| Scale effects | Target SpriteRoot (transform propagation) |
| State-driven anims | BodySprite only |
| Flap speed | WingSprite.speed_scale, set per state |
| Death | Wings stop, body plays "hurt", both fade together |
