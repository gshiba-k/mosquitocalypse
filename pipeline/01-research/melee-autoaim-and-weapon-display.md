# Melee Auto-Aim, Swing Arc Hitboxes & Weapon Display — Research

**Date:** 2026-07-08
**Requested by:** Developer (via Manager)
**Status:** Complete — awaiting developer decision

---

## Part 1: Melee Detection & Swing Arc Hitboxes

### Question
Which Godot 4 nodes should we use for (a) detecting enemies in front of the player for auto-aim target selection, and (b) dealing damage in a swing arc? The system needs to support animation-selected attack directions (overhead, horizontal, diagonal) with hitboxes matching each arc.

---

### Relevant Nodes

#### RayCast3D
A single infinitely thin line from origin to `target_position`. Reports the **first** collision only.

- `force_raycast_update()` — immediate same-frame result
- `get_collider()` — returns the single hit object
- Supports `collision_mask` filtering and `add_exception()`
- **Limitation:** Line, not volume. Hits one target. Cannot represent an arc or area.

**Best for:** "What is the crosshair pointing at?" — target lock, auto-aim candidate selection, line-of-sight checks.

#### ShapeCast3D
Sweeps any `Shape3D` along a direction vector. Reports **all** colliders it intersects (up to `max_results`).

- `force_shapecast_update()` — immediate same-frame result, works even when `enabled = false`
- Set `target_position = Vector3.ZERO` for pure overlap query (no sweep, just "what's touching this shape right now?")
- `get_collision_count()`, `get_collider(index)`, `get_collision_point(index)`
- Supports `collision_mask`, `collide_with_areas`, `collide_with_bodies`
- Supports any Shape3D: SphereShape3D, BoxShape3D, CapsuleShape3D, CylinderShape3D, ConvexPolygonShape3D

**Best for:** One-shot melee hit queries. Call on attack frame, get all enemies in the shape, done. No enable/disable timing needed.

#### Area3D + CollisionShape3D
Persistent physics region that fires `area_entered`/`body_entered` signals when objects overlap.

- `get_overlapping_bodies()` — poll all currently overlapping bodies
- Signals fire on the **next physics frame** after the Area3D is created/moved — not immediate
- Lightest CPU cost (passive tracking, no per-frame query)
- Standard hitbox/hurtbox pattern: Hitbox (Area3D) on attacker, Hurtbox (Area3D) on defender

**Best for:** Persistent "who is nearby?" tracking. The hurtbox on enemies. Detection zones.

**Gotcha:** Not reliable for one-shot melee detection — results aren't available in the same frame the shape is enabled. For melee, you must either accept a 1-frame delay or combine with a polling approach.

#### PhysicsDirectSpaceState3D (intersect_shape / intersect_ray)
Low-level API for fully programmatic physics queries. No scene-tree nodes required.

```gdscript
var space := get_world_3d().direct_space_state
var params := PhysicsShapeQueryParameters3D.new()
params.shape = my_sphere
params.transform = my_transform
params.collision_mask = 0b00000100  # layer 3
var results := space.intersect_shape(params, 32)
```

- Must be called during `_physics_process()`
- Returns arrays of dictionaries with `collider`, `collider_id`, `rid`, `shape`
- Most flexible — shape, position, mask all set per-call

**Best for:** Dynamic queries where parameters change every frame, or when you don't want scene-tree nodes.

---

### Comparison Table

| Feature | RayCast3D | ShapeCast3D | Area3D | intersect_shape() |
|---|---|---|---|---|
| Results timing | Immediate | Immediate | Next physics frame | Immediate |
| Multiple results | No (first hit) | Yes | Yes | Yes |
| Volume detection | No (line) | Yes | Yes | Yes |
| Editor visualization | Yes | Yes | Yes | No |
| Scene-tree node | Yes | Yes | Yes | No (code-only) |
| CPU cost | Low | Medium | Low (passive) | Medium |
| Cone/arc shape | No | No (needs dot filter) | No (needs dot filter) | No (needs dot filter) |

**No Godot node natively supports cone/arc shapes.** All approaches require a dot-product angle filter after the initial overlap query.

---

### Approaches for the Full Auto-Aim + Hitbox System

#### Option A: ShapeCast3D (overlap mode) + dot-product filter

**How it works:**
1. Attach a ShapeCast3D with SphereShape3D (radius = weapon range) as child of player
2. Set `target_position = Vector3.ZERO` (overlap mode, no sweep)
3. On attack input, call `force_shapecast_update()`
4. For each collider, apply dot-product angle filter:
   ```gdscript
   var dir_to_enemy := (enemy.global_position - global_position).normalized()
   var forward := -global_transform.basis.z
   var dot := forward.dot(dir_to_enemy)
   if dot > cos(deg_to_rad(attack_half_angle)):
       # enemy is within the swing arc
   ```
5. All passing enemies take damage

**For auto-aim target selection:** Before the attack, use the same query to find the best target (highest dot product = closest to crosshair center, then nearest by distance). Select animation based on target's relative position (above → overhead, level → horizontal, angled → diagonal).

- **Pros:** Immediate results, no enable/disable timing, works even when disabled, clean one-shot pattern, no duplicate-hit tracking needed (single query per attack)
- **Cons:** No editor-visible arc shape (the sphere is visible but the cone filter is code-only)
- **Reference:** Recommended by multiple Godot forum threads for melee FPS

#### Option B: Area3D hitbox/hurtbox pattern (traditional)

**How it works:**
1. Pre-place multiple Area3D hitboxes as children of the player, one per swing direction (overhead, horizontal, diagonal), each with a BoxShape3D or ConvexPolygonShape3D shaped to match the arc
2. All disabled by default (`CollisionShape3D.disabled = true`)
3. Auto-aim selects target → determines swing direction → enables the matching hitbox
4. AnimationPlayer keyframes enable/disable the CollisionShape3D during the swing's active frames
5. Hurtbox (Area3D) on each enemy connects `area_entered` → routes damage via HealthComponent

**Hit deduplication required:** A blacklist dictionary prevents the same enemy being damaged twice per swing:
```gdscript
var _hit_targets: Dictionary = {}
func _on_area_entered(area: Area3D) -> void:
    if _hit_targets.has(area): return
    _hit_targets[area] = true
    # deal damage...
func end_attack() -> void:
    _hit_targets.clear()
```

- **Pros:** Editor-visible hitbox shapes per swing direction, integrates naturally with AnimationPlayer, well-documented community pattern, uses existing project component architecture (HitboxComponent/HurtboxComponent)
- **Cons:** Requires per-swing-direction shapes, enable/disable timing is fiddly, 1-frame signal delay, needs hit deduplication logic, more nodes in scene tree
- **Reference:** GDQuest hitbox/hurtbox tutorial, standard for action games

#### Option C: Hybrid — Area3D for detection + ShapeCast3D for damage

**How it works:**
1. A persistent Area3D (SphereShape3D, always enabled) around the player tracks nearby enemies
2. On attack input, query the Area3D's `get_overlapping_bodies()` + dot-product filter for auto-aim target selection
3. For actual damage dealing, use a ShapeCast3D with `force_shapecast_update()` shaped/positioned for the specific swing arc
4. This separates "who could I target?" (Area3D, persistent, cheap) from "who did I hit?" (ShapeCast3D, one-shot, precise)

- **Pros:** Best of both — persistent tracking for UI (crosshair highlighting, target indicators) + immediate damage resolution, clean separation of concerns
- **Cons:** Two overlapping systems, slightly more complexity
- **Reference:** Common in games that have both target-lock and AoE attacks

---

### Recommendation

**Option C (Hybrid)** is the strongest fit for Mosquitocalypse:

- The **Area3D detection zone** (always-on sphere around the player) feeds the auto-aim system — it knows which enemies are in range at all times for crosshair feedback and target selection
- The **ShapeCast3D** fires once per attack for immediate, same-frame damage resolution — no timing issues, no deduplication
- This matches the GDD's description: "Invisible detection zone checks for enemies" (Area3D) → "System picks highest-priority target" (dot-product scoring) → "Hitbox activates matching the animation arc" (ShapeCast3D)
- The existing HurtboxComponent (Area3D on enemies) still works — ShapeCast3D can `collide_with_areas = true` to detect enemy hurtboxes directly

**Developer decides.** The tradeoff is: Option A is simpler (one node does both jobs), Option B fits the existing component pattern best, Option C is most architecturally clean but adds a second detection system.

---

### Open Questions (Part 1)

1. **Swing arc angle** — How wide should each swing be? (e.g., 90° horizontal, 60° overhead?) This determines the dot-product threshold per animation.
2. **Detection zone radius** — How far ahead should the auto-aim detect enemies? Should this differ per weapon?
3. **Priority scoring** — The GDD says "reticle direction first, then closest." Should we weight dot-product vs distance, or use a strict priority (only check distance if no enemy is near the reticle)?

---

## Part 2: First-Person Weapon Sprite Display

### Question
How should we display the player's weapon in first-person, given sprite-based animations? Which node setup?

---

### Approaches

#### Option A: CanvasLayer + AnimatedSprite2D (The Doom Approach)

**Node tree:**
```
Player (CharacterBody3D)
  Camera3D
  CanvasLayer
    Control (Full Rect)
      AnimatedSprite2D  ← weapon sprite
```

The weapon is a pure 2D overlay drawn on top of the 3D viewport. The sprite never enters 3D space. Position it at the bottom-center of the screen using Control anchors.

- `AnimatedSprite2D.play("swing")` triggers animation
- `frame_changed` signal fires hitbox activation on specific frames

**Pros:**
- Zero clipping issues — weapon is in 2D screen space, independent of 3D geometry
- Perfect pixel-art rendering — exact pixel resolution, unaffected by FOV or perspective
- Simplest setup, cheapest performance, no extra cameras or viewports
- This is literally how Doom did it — proven for retro FPS
- Easy to scale to fixed screen percentage regardless of resolution

**Cons:**
- Weapon cannot receive 3D lighting or cast shadows (irrelevant for our cartoony art style)
- No parallax or perspective on the weapon itself (a feature for retro aesthetics, not a bug)
- Weapon bob must be faked with position offsets driven by velocity

#### Option B: AnimatedSprite3D as Child of Camera3D

**Node tree:**
```
Player (CharacterBody3D)
  Camera3D
    AnimatedSprite3D  ← weapon sprite
```

The weapon is a flat quad in 3D space, parented to the camera. Uses `SpriteFrames` resource for animations.

- Set `no_depth_test = true` to draw over world geometry
- Set `shaded = false` to ignore 3D lighting (retro look)
- Set `texture_filter = NEAREST` for pixel-art crispness
- Leave `billboard = DISABLED` (already faces camera as a child)

**Pros:**
- Simple one-node setup
- Lives in 3D space — could receive lighting if desired
- Built-in `play()`, `animation_finished`, `frame_changed` signals

**Cons:**
- Can clip through nearby walls/geometry (fixable with `no_depth_test` but loses ALL depth sorting)
- Sprite scales with camera FOV and distance — not pixel-perfect
- No rendering isolation between weapon and world

#### Option C: Sprite3D + AnimationPlayer as Child of Camera3D

**Node tree:**
```
Player (CharacterBody3D)
  Camera3D
    Sprite3D          ← weapon spritesheet
    AnimationPlayer   ← keyframes the `frame` property
```

Like Option B but uses a spritesheet (`hframes`/`vframes`) with AnimationPlayer keyframing the `frame` property. Allows animating position, rotation, and modulate color simultaneously.

**Pros:**
- Maximum control over timing — each frame can have exact duration and easing
- Can animate weapon position bob + frame changes + color flash in one timeline
- Good for melee weapons with complex multi-property swing animations

**Cons:**
- More setup than AnimatedSprite3D (manual keyframing)
- Same clipping/depth issues as Option B
- Spritesheets must use uniform grid (unlike SpriteFrames which allows individual images)

#### Option D: SubViewport with Separate Weapon Camera

**Node tree:**
```
Player (CharacterBody3D)
  Camera3D
    RemoteTransform3D → syncs to SubViewport camera
SubViewportContainer (Full Rect)
  SubViewport (Transparent BG)
    Camera3D (weapon camera, cull mask = layer 2)
    AnimatedSprite3D (visual layer 2)
```

Complete rendering isolation. Weapon renders in its own viewport with its own camera, composited on top.

**Pros:**
- Zero clipping, weapon can have different FOV than world camera
- Professional solution for 3D weapon models

**Cons:**
- Most complex setup (two cameras, visual layers, RemoteTransform3D)
- Known Godot 4 shadow bugs in SubViewports
- Total overkill for flat sprite weapons
- Performance overhead (rendering scene twice)

---

### Recommendation

**Option A: CanvasLayer + AnimatedSprite2D** is the clear winner for Mosquitocalypse:

- The weapons are sprite-animated, not 3D models — they don't need to exist in 3D space
- Pixel-perfect rendering matches the cartoony art style
- Zero clipping complexity
- The `frame_changed` signal naturally connects to hitbox activation — "on frame 3 of the swing animation, fire the ShapeCast3D"
- Multiple Godot retro FPS projects and Doom-clone tutorials use exactly this approach
- Simplest to implement, easiest for the developer to swap in final art

The only reason to choose Option B or C would be if the weapon sprites need 3D lighting or perspective effects. Given the cartoony/Pizza Tower art direction, they don't.

**Developer decides.**

---

### Open Questions (Part 2)

1. **Weapon bob** — Should the weapon sprite bob with player movement? If so, how aggressively? (Subtle Doom-style or exaggerated Pizza Tower-style?)
2. **Screen coverage** — How much of the screen should the weapon sprite occupy? (Doom: ~30% bottom-center. Some retro FPS go bigger for melee.)
3. **Animation format** — Will weapon sprites be delivered as individual frames or spritesheets? (Individual frames → SpriteFrames resource. Spritesheets → can still import into SpriteFrames via atlas.)

---

## Sources

### Melee Detection
- [GDQuest: Hitboxes and Hurtboxes in Godot 4](https://www.gdquest.com/library/hitbox_hurtbox_godot4/)
- [Godot Docs: ShapeCast3D](https://docs.godotengine.org/en/stable/classes/class_shapecast3d.html)
- [Godot Docs: RayCast3D](https://docs.godotengine.org/en/stable/classes/class_raycast3d.html)
- [Godot Docs: PhysicsDirectSpaceState3D](https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html)
- [Godot Docs: Collision Shapes 3D](https://docs.godotengine.org/en/stable/tutorials/physics/collision_shapes_3d.html)
- [Godot Forum: RayCast vs ShapeCast vs Area](https://forum.godotengine.org/t/raycast-vs-shapecast-vs-area/95569)
- [Godot Forum: How to Make a Melee Attack](https://forum.godotengine.org/t/how-do-i-make-a-melee-attack/63947)
- [Godot Forum: Melee in First-Person 3D](https://forum.godotengine.org/t/how-can-i-add-melee-atacks-in-a-fist-person-3d-game/42063)
- [Dre Dyson: Fix Duplicate Hit Detection](https://dredyson.com/fix-using-area3d-for-hurt-hit-boxes-and-getting-duplicate-hits-in-under-5-minutes-actually-works-a-quick-step-by-step-fix-guide-for-godot-4-developers/)

### Weapon Display
- [Godot Docs: AnimatedSprite3D](https://docs.godotengine.org/en/stable/classes/class_animatedsprite3d.html)
- [Godot Docs: SpriteBase3D](https://docs.godotengine.org/en/stable/classes/class_spritebase3d.html)
- [Godot Docs: SubViewport](https://docs.godotengine.org/en/stable/classes/class_subviewport.html)
- [Godot 4 Recipes: Basic FPS Character](https://kidscancode.org/godot_recipes/4.x/3d/basic_fps/index.html)
- [Godot Forum: Render Priority for 3D Sprite](https://forum.godotengine.org/t/clarification-on-render-priority-keeping-a-3d-asset-at-the-forefront/26889)
- [GameDev Newsletter: SubViewports for FPS Clipping](https://gamedevnewsletter.substack.com/p/dont-fight-fps-clipping-fix-it-with-subviewports-godot4)
- [Godot Asset Library: Simple FPS Weapon System](https://godotengine.org/asset-library/asset/4105)
