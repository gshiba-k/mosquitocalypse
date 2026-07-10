# Combat Components (Health / Hitbox / Hurtbox) — Implementation Brief

## Scope

Three reusable component scenes that form the combat plumbing. Any entity that deals or takes damage uses these. All three are System layer, entity-agnostic, and follow the component pattern from `Agent Files/CLAUDE.md`.

- **HealthComponent** — HP management (current/max, damage, healing, death)
- **HitboxComponent** — Damage-dealing zone (weapon swings, enemy attacks)
- **HurtboxComponent** — Damage-receiving zone, routes hits to HealthComponent

---

## Files to Create

- `src/components/health_component.tscn` + `src/components/health_component.gd`
- `src/components/hitbox_component.tscn` + `src/components/hitbox_component.gd`
- `src/components/hurtbox_component.tscn` + `src/components/hurtbox_component.gd`

## Files to Modify

None. These are standalone components — integration happens in future briefs.

---

## Hit Registration Flow

When a HitboxComponent overlaps a HurtboxComponent during gameplay, the full sequence is:

```
1. HurtboxComponent.area_entered fires (hurtbox detects the hitbox)
2. HurtboxComponent checks: is the overlapping area a HitboxComponent? (area is HitboxComponent)
3. HurtboxComponent calls hitbox.register_hit(self)
   → HitboxComponent checks its blacklist dictionary
   → If already hit this swing: returns false, stop here
   → If new hit: adds to blacklist, emits hit_landed(hurtbox), returns true
4. HurtboxComponent reads hitbox.damage
5. HurtboxComponent calls _health.take_damage(damage)
6. HurtboxComponent emits hurt_received(damage, hitbox)
```

Dedup lives in HitboxComponent. Damage routing lives in HurtboxComponent. Both emit their own signals for external systems (audio, VFX, scoring).

---

## HealthComponent

### Scene Tree (`src/components/health_component.tscn`)

```
HealthComponent (Node3D)
```

Single node. No children.

### Script (`src/components/health_component.gd`)

```gdscript
class_name HealthComponent
extends Node3D
```

**Signals:**

```gdscript
signal health_changed(current: int, max_hp: int)
signal died
```

**Exports:**

```gdscript
@export var max_health: int = 100
```

**Private vars:**

```gdscript
var _current_health: int
var _is_dead: bool = false
```

**Lifecycle — `_ready()`:**

```
_current_health = max_health
```

Do NOT emit `health_changed` in `_ready()` — listeners may not be connected yet. Systems that need the initial value should read `current_health` directly after their own `_ready()`.

**Public methods:**

`take_damage(amount: int) -> void`

```
if _is_dead: return
_current_health = max(_current_health - amount, 0)
emit health_changed(_current_health, max_health)
if _current_health == 0:
    _is_dead = true
    emit died
```

`heal(amount: int) -> void`

```
if _is_dead: return
_current_health = min(_current_health + amount, max_health)
emit health_changed(_current_health, max_health)
```

**Public read-only access:**

```gdscript
func get_current_health() -> int:
    return _current_health

func get_max_health() -> int:
    return max_health

func is_dead() -> bool:
    return _is_dead
```

---

## HitboxComponent

### Scene Tree (`src/components/hitbox_component.tscn`)

```
HitboxComponent (Area3D)
└── CollisionShape3D (no shape assigned — set per instance)
```

### Node Configuration

**HitboxComponent (Area3D):**
- `monitoring` = false — hitbox does NOT detect others
- `monitorable` = true — hurtboxes detect this hitbox
- `collision_layer` = configured per instance:
  - Player weapons → layer 4 (player attacks)
  - Enemy attacks → layer 5 (enemy attacks)
- `collision_mask` = 0 — hitbox never detects anything itself

**CollisionShape3D:**
- `disabled` = true — inactive by default
- No shape assigned — the entity using this component sets the shape (BoxShape3D, SphereShape3D, etc.) per instance to match the attack geometry

### Script (`src/components/hitbox_component.gd`)

```gdscript
class_name HitboxComponent
extends Area3D
```

**Signals:**

```gdscript
signal hit_landed(hurtbox: Area3D)
```

**Exports:**

```gdscript
@export var damage: int = 10
```

**Private vars:**

```gdscript
var _hit_targets: Dictionary = {}
```

**@onready vars:**

```gdscript
@onready var _collision_shape: CollisionShape3D = $CollisionShape3D
```

**Public methods:**

`activate() -> void`

```
_collision_shape.disabled = false
```

Enables the collision shape. Called by the weapon/attack system when the active damage frames begin.

`deactivate() -> void`

```
_collision_shape.disabled = true
_hit_targets.clear()
```

Disables the collision shape AND clears the hit blacklist. Called when the attack ends. Clearing on deactivate means the next activation starts with a fresh blacklist.

`register_hit(hurtbox: Area3D) -> bool`

```
if _hit_targets.has(hurtbox):
    return false
_hit_targets[hurtbox] = true
emit hit_landed(hurtbox)
return true
```

Called by HurtboxComponent during the hit registration flow. Returns `false` if this hurtbox was already hit during the current activation (dedup). Returns `true` and emits `hit_landed` if it's a new hit.

---

## HurtboxComponent

### Scene Tree (`src/components/hurtbox_component.tscn`)

```
HurtboxComponent (Area3D)
└── CollisionShape3D (no shape assigned — set per instance)
```

### Node Configuration

**HurtboxComponent (Area3D):**
- `monitoring` = true — hurtbox detects incoming hitboxes
- `monitorable` = true
- `collision_layer` = 0 — hurtbox is not on any layer itself
- `collision_mask` = configured per instance:
  - Player's hurtbox → mask layer 5 (detects enemy attacks)
  - Enemy's hurtbox → mask layer 4 (detects player attacks)

**CollisionShape3D:**
- `disabled` = false — always active (hurtbox is always receptive)
- No shape assigned — the entity using this component sets the shape per instance to match the entity's vulnerable area

### Script (`src/components/hurtbox_component.gd`)

```gdscript
class_name HurtboxComponent
extends Area3D
```

**Signals:**

```gdscript
signal hurt_received(damage: int, hitbox: Area3D)
```

**Exports:**

```gdscript
@export var health_component_path: NodePath
```

Set in the inspector to point at the sibling HealthComponent. Example: if both are children of the same entity, path is `../HealthComponent`.

**Private vars:**

```gdscript
var _health: HealthComponent = null
```

**Lifecycle — `_ready()`:**

```
_health = get_node(health_component_path) as HealthComponent
connect area_entered → _on_area_entered
```

Connect `area_entered` to `_on_area_entered` in code (not via editor signal wiring) so the component is self-contained.

**Private methods:**

`_on_area_entered(area: Area3D) -> void`

```
if area is not HitboxComponent: return
var hitbox := area as HitboxComponent
if not hitbox.register_hit(self): return

if _health:
    _health.take_damage(hitbox.damage)
emit hurt_received(hitbox.damage, hitbox)
```

The null check on `_health` allows HurtboxComponent to work without a HealthComponent — it still emits `hurt_received` for systems that only care about hit events (e.g., invulnerability feedback, sound effects).

---

## Physics Layer / Mask Reference

Summary of how collision layers work across the three components, copied from `Agent Files/CLAUDE.md` for quick reference:

| Layer | Name | Used By |
|---|---|---|
| 1 | World geometry | Static bodies, CharacterBody3D masks |
| 2 | Player | Player CharacterBody3D |
| 3 | Enemies | Enemy CharacterBody3D |
| 4 | Player attacks | Player's HitboxComponent |
| 5 | Enemy attacks | Enemy's HitboxComponent |
| 6 | Gadgets | Gadget entities |

**Per-entity configuration examples:**

Player entity:
- HitboxComponent (sandal swing): `layer=4, mask=0`
- HurtboxComponent: `layer=0, mask=5`

Enemy entity:
- HitboxComponent (sting attack): `layer=5, mask=0`
- HurtboxComponent: `layer=0, mask=4`

These are NOT set in the component .tscn — they're configured per instance in the entity's scene.

---

## Integration Example (Not Part of This Brief)

For reference only — shows how a future enemy scene would wire these three components together. This is NOT built now.

```
Mosquito (CharacterBody3D)
├── Sprite3D
├── CollisionShape3D           ← physics body (layer 3, mask 1)
├── HealthComponent            ← max_health = 30
├── HurtboxComponent           ← health_component_path = ../HealthComponent
│   └── CollisionShape3D       ← layer 0, mask 4 (player attacks)
└── HitboxComponent            ← damage = 5
    └── CollisionShape3D       ← layer 5, mask 0 (enemy attacks)
```

---

## What This Brief Does NOT Add

| Future System | Relationship | Why Not Now |
|---|---|---|
| Melee auto-aim (ShapeCast3D) | ShapeCast3D with `collide_with_areas=true` will detect HurtboxComponents directly for damage (D-022). HitboxComponent is still needed for enemy attacks and persistent damage zones. | Separate melee brief |
| FlowComponent | Listens to HealthComponent signals and EventBus for kill tracking | Separate Flow brief |
| Knockback | Could be added as a signal payload or separate component | Future scope |
| Damage types (electric, fire) | Could extend HitboxComponent.damage to a resource or add a type enum | Future scope |

---

## Acceptance Criteria

### HealthComponent
- [ ] `src/components/health_component.tscn` exists with Node3D root, script attached
- [ ] `class_name HealthComponent`, all type hints, follows GDScript file organization
- [ ] `max_health` export, `_current_health` initialized in `_ready()`
- [ ] `take_damage(amount: int)` reduces health, clamps to 0, emits `health_changed`
- [ ] `heal(amount: int)` increases health, clamps to max, emits `health_changed`
- [ ] `died` emits exactly once when HP reaches 0
- [ ] `take_damage()` and `heal()` no-op after death
- [ ] Public `get_current_health()`, `get_max_health()`, `is_dead()` accessors

### HitboxComponent
- [ ] `src/components/hitbox_component.tscn` exists with Area3D root + CollisionShape3D child
- [ ] `class_name HitboxComponent`, all type hints, follows GDScript file organization
- [ ] Area3D: `monitoring=false`, `monitorable=true`
- [ ] CollisionShape3D: `disabled=true` by default (no shape assigned — set per instance)
- [ ] `collision_layer` and `collision_mask` left at defaults in .tscn (configured per instance)
- [ ] `damage` export (int, default 10)
- [ ] `activate()` enables CollisionShape3D
- [ ] `deactivate()` disables CollisionShape3D AND clears hit blacklist
- [ ] `register_hit(hurtbox: Area3D) -> bool` returns false for duplicates, true + emits `hit_landed` for new hits
- [ ] Blacklist uses Dictionary keyed by the hurtbox Area3D

### HurtboxComponent
- [ ] `src/components/hurtbox_component.tscn` exists with Area3D root + CollisionShape3D child
- [ ] `class_name HurtboxComponent`, all type hints, follows GDScript file organization
- [ ] Area3D: `monitoring=true`, `monitorable=true`
- [ ] CollisionShape3D: `disabled=false` (always active, no shape assigned — set per instance)
- [ ] `collision_layer` and `collision_mask` left at defaults in .tscn (configured per instance)
- [ ] `health_component_path` NodePath export, resolved in `_ready()`
- [ ] Connects `area_entered` in code (self-contained, no editor signal wiring)
- [ ] On overlap with HitboxComponent: calls `register_hit()`, reads `damage`, calls `take_damage()`, emits `hurt_received`
- [ ] Gracefully handles missing HealthComponent (still emits `hurt_received`)
- [ ] Ignores overlapping areas that are not HitboxComponent

### General
- [ ] All three components work when attached to any Node3D
- [ ] No component references its parent entity by type
- [ ] No new autoloads
- [ ] All scripts under 400 lines

## References

- Architecture: `Agent Files/CLAUDE.md` §Component Pattern, §Physics Layers, §Signal vs Direct Call
- Research: `pipeline/01-research/melee-autoaim-and-weapon-display.md` §Part 1 (hitbox/hurtbox patterns, dedup approach)
- Decisions: D-022 (ShapeCast3D for melee — context for how HitboxComponent fits alongside it)
