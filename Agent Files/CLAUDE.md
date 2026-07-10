# Mosquitocalypse — Project Reference

**This file is the single source of truth for all agents working on Mosquitocalypse.**
Every agent reads this file at the start of every session.

---

## Project Overview
Mosquitocalypse is a first-person melee horde game with comedic tone, built in Godot 4 (Forward Plus) with GDScript. A samurai on vacation must fight mutant mosquitoes using improvised weapons — sandals, fly swatters, and whatever else is lying around — before reclaiming their katana.

**Genre:** First-person melee action / horde
**Camera:** First-person 3D
**Art Style:** Billboarded 2.5D sprites (Sprite3D) in 3D environments. Cartoony, Pizza Tower energy, early Cartoon Network.
**Tone:** Comedic, self-aware, Dead Rising improvised-weapon humor. Character has dry Trevor Belmont energy.
**Engine:** Godot 4.6, Forward Plus renderer

## Project Paths

| Path | Location |
|---|---|
| **Project Root** | `H:\Mosquitocalyps` |
| **Agent Files** | `H:\Mosquitocalyps\Agent Files` |
| **Godot Project** | `H:\Mosquitocalyps` (project.godot at root) |

All paths in agent files are relative to the Project Root.

---

## Folder Structure

```
Mosquitocalyps/
│
├── Agent Files/                       ← AGENT DEFINITIONS & PROJECT REFERENCE
│
├── src/                               ← ALL GAME CODE (GDScript)
│   ├── player/                        ← Player controller, camera, states
│   ├── enemies/                       ← Enemy types (one subfolder each)
│   │   ├── enemy_base.gd             ← Shared base class
│   │   ├── mosquito/                  ← Basic mosquito
│   │   ├── croc_mosquito/             ← Charger
│   │   ├── sniper_mosquito/           ← Ranged
│   │   ├── boomer_mosquito/           ← AoE buffer
│   │   └── snake_mosquito/            ← Grab/bind
│   ├── weapons/                       ← Weapon scripts + scenes
│   ├── gadgets/                       ← Gadget scripts + scenes
│   ├── systems/                       ← Pure game logic (no scenes)
│   │   ├── flow_system.gd
│   │   ├── time_stop_system.gd
│   │   └── weapon_manager.gd
│   ├── components/                    ← Reusable component scenes + scripts
│   │   ├── health_component.tscn + .gd
│   │   ├── hitbox_component.tscn + .gd
│   │   ├── hurtbox_component.tscn + .gd
│   │   └── flow_component.tscn + .gd
│   ├── autoloads/                     ← Singletons (global managers)
│   │   ├── game_manager.gd
│   │   ├── event_bus.gd
│   │   └── audio_manager.gd
│   ├── resources/                     ← Custom Resource class definitions (.gd)
│   │   ├── weapon_data.gd
│   │   ├── enemy_data.gd
│   │   └── gadget_data.gd
│   ├── ui/                            ← HUD, menus, weapon wheel
│   └── effects/                       ← VFX scenes (particles, hit effects)
│
├── assets/                            ← SHARED ASSETS
│   ├── sprites/                       ← Billboarded enemy/weapon sprites
│   ├── audio/
│   │   ├── sfx/                       ← Sound effects (.wav/.ogg)
│   │   └── music/                     ← Music tracks (.ogg)
│   ├── fonts/
│   └── vfx/                           ← Particle textures, shader assets
│
├── data/                              ← GAME DATA as Godot Resources (.tres)
│   ├── weapons/                       ← WeaponData .tres files
│   ├── enemies/                       ← EnemyData .tres files
│   └── gadgets/                       ← GadgetData .tres files
│
├── scenes/                            ← LEVEL SCENES
│   ├── arenas/                        ← Arena/wave survival maps
│   └── rooms/                         ← Room-based combat encounters
│
├── docs/                              ← DESIGN DOCUMENTS
│   ├── gdd.md                         ← Game Design Document
│   └── (future: art-bible, production-plan)
│
├── pipeline/                          ← AGENT PIPELINE
│   ├── SYSTEMS.md                     ← Master systems index
│   ├── 00-decisions/
│   ├── 01-research/
│   │   └── executed/
│   ├── 02-specs/
│   │   └── executed/
│   ├── 03-ready/
│   │   └── executed/
│   ├── 04-handoff/
│   │   └── executed/
│   └── _kickoffs/
│       └── executed/
│
├── tracking/                          ← PROJECT MANAGEMENT
│   ├── PROJECT_STATE.md               ← Master project state
│   ├── backlog.md                     ← Feature/task backlog
│   ├── bugs.md                        ← Bug backlog
│   ├── decisions-log.md               ← All design decisions with rationale
│   ├── decisions-index.md             ← One-line decision summaries
│   └── sessions/                      ← Per-session work logs
│
├── project.godot                      ← GODOT PROJECT FILE
├── world.tscn                         ← Current test scene
├── Player.gd                          ← Current player script (will move to src/player/)
└── icon.svg
```

---

## Architecture Rules

### Three Layers

All code belongs to exactly one layer.

| Layer | What it contains | Can call | Cannot call | Lives in |
|---|---|---|---|---|
| **Data** | Constants, resource definitions, config values. No logic. | Nothing | — | `data/`, `src/resources/`, exported vars |
| **System** | Pure game logic. No UI, no scene tree manipulation. | Data | Managers | `src/systems/`, `src/components/` |
| **Manager** | Orchestration, scene tree, UI, save/load. | Systems, Data | — | `src/autoloads/`, `src/ui/` |

**If a System calls a Manager, that's a bug in the architecture.** Systems emit signals; Managers listen.

### Autoload Rules

| Autoload | Responsibility | Owns |
|---|---|---|
| `GameManager` | Game state, scene transitions, pause, wave management | Current scene, game phase |
| `EventBus` | Signal relay for cross-system events | Nothing — pure signal hub |
| `AudioManager` | Play SFX, play music, volume control | Audio bus state |

New autoloads require developer approval.

### Signal vs Direct Call

| Situation | Use | Example |
|---|---|---|
| One system cares about an event | Direct call | `health_component.take_damage(10)` |
| Multiple systems might care | Signal | `EventBus.enemy_killed.emit(enemy_data)` |
| Child notifying parent | Signal | `health_component.died.emit()` |
| Parent commanding child | Direct call | `weapon.play_swing()` |
| UI reacting to game state | Signal | `EventBus.flow_changed.emit(new_value)` |

### Component Pattern (3D)

Components are reusable nodes that provide a single behavior. They use Area3D + CollisionShape3D.

**Component rules:**
- Components are scenes (`.tscn`) with a script, not bare scripts
- Components communicate via signals (up) and exported vars (configuration)
- Components never reference their parent by type — they use `get_parent()` or signals
- A component should work if you attach it to any Node3D

**Standard components:**

| Component | Base Type | Signals | Config | Purpose |
|---|---|---|---|---|
| `HealthComponent` | Node3D | `health_changed`, `died` | `max_health` | HP management |
| `HitboxComponent` | Area3D | `hit_landed` | `damage` | Deals damage on overlap |
| `HurtboxComponent` | Area3D | `hurt_received` | — | Receives damage, routes to HealthComponent |
| `FlowComponent` | Node3D | `flow_changed`, `flow_full` | `max_flow`, `decay_rate` | Flow resource tracking |

### Resource Pattern

Game data is stored as Godot Resources (`.tres` files).

| Data type | Storage | Why |
|---|---|---|
| Weapon definitions | `data/weapons/sandal.tres` | Tweakable in inspector |
| Enemy stats | `data/enemies/mosquito.tres` | Balance without code changes |
| Gadget definitions | `data/gadgets/bait_grenade.tres` | Data-driven |
| Structural constants | Script constants | Grid size, physics values |

### 3D-Specific Rules

| Rule | Detail |
|---|---|
| **Player** | `CharacterBody3D` with `CapsuleShape3D` (not ConvexPolygon) |
| **Enemies** | `CharacterBody3D` for grounded, `CharacterBody3D` with flight logic for airborne |
| **Enemy visuals** | `Sprite3D` with `billboard = BILLBOARD_ENABLED`, pixel-filtered |
| **Hitboxes/Hurtboxes** | `Area3D` with `CollisionShape3D` |
| **No RigidBody3D** | Not used for gameplay entities — CharacterBody3D only |
| **Physics layers** | Layer 1: world geometry. Layer 2: player. Layer 3: enemies. Layer 4: player attacks. Layer 5: enemy attacks. Layer 6: gadgets. |
| **Gravity** | Always read from `ProjectSettings`, never hardcode |

### Melee Auto-Aim System

The game uses an arcade-style melee assist:
- Visible reticle for player feedback
- Larger invisible detection zone checks for nearby enemies
- System picks highest-priority target (reticle direction first, then closest)
- Animation is selected based on target position (overhead, horizontal, diagonal)
- Hitbox activates matching the animation arc — all enemies in that arc take damage
- No precision zone — all hits do the same damage regardless of aim accuracy
- Swing animations do NOT auto-track moving targets — player controls direction

### File Size Discipline

No single `.gd` file should exceed ~400 lines. Split by responsibility.

### Naming Conventions

| Thing | Convention | Example |
|---|---|---|
| Folders | `snake_case` | `src/components/` |
| Scene files | `snake_case.tscn` | `player.tscn` |
| Script files | `snake_case.gd` | `health_component.gd` |
| Resource files | `snake_case.tres` | `sandal.tres` |
| Classes | `PascalCase` | `class_name HealthComponent` |
| Functions | `snake_case` | `func take_damage(amount):` |
| Signals | `snake_case` (past tense) | `signal health_changed` |
| Constants | `UPPER_SNAKE` | `const MAX_FLOW = 100.0` |
| Private functions | `_leading_underscore` | `func _process_internal():` |

### GDScript File Organization

Every `.gd` file follows this order:

```gdscript
class_name ClassName
extends BaseClass

## Signals
signal something_happened(value: int)

## Enums
enum State { IDLE, RUNNING, ATTACKING }

## Constants
const MAX_SPEED: float = 200.0

## @export vars
@export var speed: float = 100.0

## Public vars
var current_state: State = State.IDLE

## Private vars
var _internal_timer: float = 0.0

## @onready vars
@onready var sprite: Sprite3D = $Sprite3D

## Lifecycle methods
func _ready() -> void:
    pass

func _physics_process(delta: float) -> void:
    pass

## Public methods
func take_damage(amount: int) -> void:
    pass

## Private methods
func _calculate_knockback() -> Vector3:
    return Vector3.ZERO
```

**Type hints are required** on all function parameters, return types, and variable declarations.

---

## Design Pillars

Every feature must support at least one. If it doesn't, cut it.

1. **Arcade Aggression** — Forward pressure. Killing builds Flow. Stopping kills momentum. The player should always be pushing into the horde.
2. **Comedic Power Fantasy** — You're an overpowered samurai with underpowered weapons. The humor comes from competence + absurd tools, not from weakness.
3. **Readable Chaos** — Dozens of enemies on screen, but the player always knows what to prioritize and where danger is coming from.
4. **Flow State** — Both the mechanic (build Flow → spend on abilities) AND the feeling (enter a rhythm of swing-dash-swing-slash that becomes automatic).

---

## Controls

| Action | Binding | Notes |
|---|---|---|
| Primary Attack | LMB | Swing arc, animation chosen by auto-aim |
| Alt-Fire | RMB | Weapon-specific (sandal: boomerang, etc.) |
| Jump | Space | |
| Dash | Shift + WASD | Directional, works on ground and in air |
| Weapon Wheel | Hold key (TBD) | Mouse direction selects weapon |
| Gadget Wheel | Hold key (TBD) | Mouse direction selects gadget |
| Time-Stop Slash | TBD | Activates bullet time marking mode |
| Look | Mouse | FPS camera |
| Move | WASD | |
| Restart Scene | R | Debug: reloads current scene |

---

## Universal Agent Rules

1. **Mosquitocalypse only.** Do not reference Legend of Eternia or other projects.
2. **Developer decides.** No agent makes design decisions. Present options with tradeoffs; the developer chooses.
3. **Never invent.** If something is ambiguous or missing, ask. Do not fill gaps with assumptions.
4. **Read before acting.** Every session starts by reading this file and the agent's listed reference files.
5. **Structured handoffs.** When passing work between pipeline stages, use the defined output templates.
6. **Architecture is law.** The three-layer rules, component independence, and physics layer assignments above are hard constraints.
7. **Use Skills.** Invoke the relevant Skill tool (godot-development, godot-shaders-basics, etc.) before starting domain work. Not optional.
8. **Report before proceeding.** Implementation/Developing agents present their plan and wait for developer approval before writing code or specs.

### Role Boundaries

| Agent | Can Do | Cannot Do |
|---|---|---|
| Manager | Route tasks, track state, log decisions, deploy | Write game code, make design decisions |
| Research | Explore problems, surface tradeoffs, compare games | Write code, produce files without being asked |
| Developing | Design systems, write specs + briefs | Write implementation code, invent decisions |
| Implementation | Write code, output handoffs | Deploy, refactor outside scope, add unrequested features |
