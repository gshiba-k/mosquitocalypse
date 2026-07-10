# Mosquitocalypse — Game Design Document

**Version:** 0.1.0 (2026-07-08)
**Engine:** Godot 4.6 (Forward Plus)
**Genre:** First-person melee horde action
**Platform:** PC
**Players:** Single-player

---

## 1. Elevator Pitch

A samurai fresh off defeating Dracula goes on vacation — but a mosquito that drank Dracula's blood has mutated into a horde-commanding Mosquito Lord. The mutant army attacks during your vacation because you're the only one they fear. Armed with nothing but your sandals, you fight your way through swarms of mutant mosquitoes in a first-person melee frenzy, upgrading from flip-flops to fly swatters to your lost katana.

**Doom's aggression + Devil Daggers' intensity + Dead Rising's improvised weapons + Pizza Tower's energy.**

---

## 2. Story & Setting

### Backstory
The player is a legendary samurai who recently defeated Dracula. During the final battle, a single mosquito drank some of Dracula's blood. That mosquito mutated, gained intelligence and power, and began breeding a mutant mosquito army. They attack the samurai during their well-earned vacation — not to feed, but because Dracula feared this samurai, and so do they. Their strategy: strike while the samurai is unarmed and unprepared.

### Character
- **Name:** TBD
- **Personality:** Trevor Belmont energy — competent, dry, annoyed about the situation. Not comedic in the "class clown" sense, but in the "sighing professional dealing with absurdity" sense.
- **Key quote:** *(finding a toy katana replica)* "*sigh*... It is not the tool that matters, only the skill of the user."

### Setting
Vacation locations — tropical, resort-themed environments. Beaches, pool areas, hotel lobbies, jungle trails, airports.

### Boss: The Mosquito Lord
The original mutant mosquito that drank Dracula's blood. Has grown massive and gained vampire-like powers. Final boss of the game. Think chimera ants (HxH) or L4D special infected mutations taken to their extreme.

---

## 3. Core Gameplay

### The Loop
**Kill mosquitoes → build Flow → spend Flow on abilities → kill more mosquitoes → repeat.**

The game rewards aggressive forward pressure. Standing still means Flow decays, enemies surround you, and you lose momentum. Pushing into the horde keeps Flow high, abilities available, and the player in control.

### Camera & Movement
- First-person 3D
- WASD movement, mouse look
- Jump (Space)
- Directional dash (Shift + WASD) — works on ground AND in air
- No sprint — the dash IS the speed tool

### Combat Feel Targets
- **Screen shake** on every hit
- **Splat particles** on kill
- **Satisfying squish/thwack sounds** per weapon
- **Knockback** on all hits (even non-lethal pushes enemies away)
- **Hit VFX** — impact flashes, blood splatter sprites
- **Swing arc** — wide melee arc, not point-targeted

### Melee Auto-Aim System
The game uses an arcade-style melee assist to keep combat feeling responsive without requiring precise aim on small flying targets:

1. Player presses attack
2. Invisible detection zone (larger than the visible reticle) checks for enemies in front of the player
3. System prioritizes: reticle direction first, then closest enemy
4. Animation is selected based on target position:
   - Enemy above → overhead swing
   - Enemy at player level → horizontal arc
   - Enemy at an angle → diagonal swing
   - No enemies → default horizontal swing (whiff)
5. Hitbox activates matching the selected animation arc
6. All enemies in that arc take damage (not just the targeted one)

**No precision zone** — all hits deal the same damage. The system makes the player look skillful without removing agency. Swings do NOT auto-track moving targets — the player controls direction.

Reference implementations: Halo melee lunge, ULTRAKILL punch, Bayonetta melee targeting.

---

## 4. Weapons

Players keep all weapons and can switch freely via a **weapon wheel** (hold key + mouse direction).

### Sandal
- **Role:** Starter weapon. Fastest swing speed. Only weapon with ranged alt-fire.
- **Primary (LMB):** Fast horizontal/vertical swat. Short range.
- **Alt-Fire (RMB):** Boomerang throw — sandal flies out and returns. Ranged option.
- **Feel:** Quick, snappy, comedic thwack.

### Fly Swatter
- **Role:** Mid-game upgrade. More range, damage, and AoE than the sandal.
- **Primary (LMB):** Wide swing arc. Good crowd control.
- **Alt-Fire (RMB):** TBD (overhead slam for grounded AoE suggested).
- **Feel:** Satisfying flat smack. Bigger impact.

### Electric Fly Swatter
- **Role:** Late-mid-game. Adds stun/electric damage.
- **Primary (LMB):** Swing with electric crackle. Stuns hit enemies briefly.
- **Alt-Fire (RMB):** TBD (charged zap cone suggested).
- **Feel:** Electric buzz, spark VFX, chain-lightning potential.

### Toy Katana (Replica)
- **Role:** Early comedic find. Low damage, fast swings. Found before the real katana.
- **Discovery moment:** Player gets excited → realizes it's a Kimetsu no Yaiba replica / plastic lightsaber → "*sigh*... It is not the tool that matters, only the skill of the user."
- **Stats:** Lower damage than fly swatter, but faster. Different animations.

### Katana (Real)
- **Role:** Endgame weapon. The samurai's actual blade, recovered late in the game.
- **Primary (LMB):** Clean, precise slashes. Highest damage.
- **Alt-Fire (RMB):** TBD (iaijutsu quick-draw suggested).
- **Feel:** Authoritative. The moment the game shifts from comedy to power fantasy.

### Weapon Design Principles
- Each weapon must be **best at something different** so switching is natural:
  - Sandal: speed + ranged (boomerang)
  - Fly Swatter: range + AoE
  - Electric Swatter: crowd control (stun)
  - Katana: raw damage
- Weapons all use the same auto-aim system
- Alt-fires are weapon-specific and distinctive

---

## 5. Gadgets

Gadgets are **consumable** — found as pickups in the environment. Selected via **gadget wheel** (hold key + mouse direction).

| Gadget | Effect | Notes |
|---|---|---|
| **Spiral Incense** | Placed area that slows and damages enemies over time | Zone control. Lasts ~10 seconds. |
| **Bait Grenade** | Thrown — attracts mosquitoes to it, then explodes | Crowd-pull + burst damage. |
| **Electric Zapper** | Placed — damages and briefly stuns nearby enemies | Point defense. |
| **Bug Spray** | Short-range spray, continuous damage | Held use, consumes over time. |
| **Bug Spray + Lighter** | Flamethrower — wider cone, more damage, limited fuel | The premium version. Comedic upgrade. |

### Gadget Design Principles
- Gadgets provide **tools the melee weapons can't** — zone control, crowd pull, area denial
- Scarcity creates meaningful decisions about when to use them
- All gadgets lean into the vacation/pest-control comedy theme

---

## 6. Enemies

All enemies are **billboarded Sprite3D** in 3D space, small-dog-sized (easily visible and hittable).

Enemy motivation: they fear the player because Dracula feared the player. They attack to eliminate the threat, not to feed.

### Enemy Roster

| Enemy | Archetype | Behavior | Player Response |
|---|---|---|---|
| **Mosquito** | Basic / Imp | Flies toward player, does a sting attack on contact | Crowd-clear with swing arc |
| **Crocodile Mosquito** | Charger / Pinky | Charges in a straight line with slow turn rate | Sidestep the charge, punish recovery |
| **Sniper Mosquito** | Ranged / Arachnotron | Charges a blood-shot projectile in a straight line | Close distance fast or break line of sight |
| **Boomer Mosquito** | Buffer / Archvile | Explodes in a cloud that buffs nearby enemies with movement + attack speed | Priority kill target — must be eliminated first |
| **Snake Mosquito** | Grabber / Smoker | Binds the player — mash attack button to break free | Positioning awareness, don't get isolated |

### Enemy Interaction Rules

**Boomer Mosquito:**
- Speed buff on nearby enemies (no player slow — anti-fun)
- Screen edge tint to communicate danger zone to the player
- Buff **persists after the Boomer dies** (lingers in cloud)
- Priority target — forces player to push through horde to reach it

**Snake Mosquito:**
- Only **one Snake can grab the player at a time**
- Grab has a ~1.5s fast-mash / ~2.5s average-mash duration (mash attack button, not WASD)
- On break-free: **AoE push** knocks nearby enemies away — turns punishment into opportunity
- Other enemies still attack during grab (the grab is dangerous but survivable)

### Boss: Mosquito Lord
- The original mutant mosquito with Dracula's blood
- Massive, with vampire-like powers (blood attacks, transformation, speed)
- Multi-phase fight
- Design reference: chimera ants (HxH), L4D special infected mutations

---

## 7. Flow System

Flow is the game's core resource mechanic — it rewards aggressive play and powers all special abilities.

### Building Flow
- **Consecutive kills** increase Flow
- **Not taking damage** keeps the combo alive
- Taking damage doesn't reset Flow instantly but breaks the combo multiplier

### Spending Flow
All abilities draw from **one shared pool**:

| Ability | Flow Cost | Effect |
|---|---|---|
| **Dash** | Low | Directional burst of speed (ground or air) |
| **Time-Stop Slash** | Continuous drain | Bullet-time marking mode (see below) |
| **Boomerang Throw** | Medium | Sandal ranged alt-fire (if tied to Flow) |
| **Other abilities** | TBD | Future expansion |

### Flow Decay
- Flow **decays over time** when not killing
- Decay creates the aggressive pressure — stop fighting and you lose your resource
- Max Flow triggers **HP regeneration** (reward for sustained aggression)

### Time-Stop Slash (Signature Mechanic)

The player's most powerful ability. References: Okami brush mode, MGR Blade Mode, RDR Dead Eye.

**Activation:**
1. Player presses the Time-Stop button
2. World enters **bullet time** — all enemies freeze
3. Player becomes **invulnerable** during the entire sequence
4. Mouse stops controlling the camera and instead moves a **reticle on screen**
5. Flow bar **drains continuously** from activation until cancel/depletion

**Marking:**
- Moving the reticle over an enemy **marks** them with a red slash line
- Same enemy **can be marked multiple times** — each mark adds a slash line (the player frantically scribbles sword strikes across enemies)
- More marks on one enemy = more damage to that enemy
- Camera **pans slowly (10-15%)** when the reticle reaches screen edges — subtle adjustment, not full rotation

**Execution:**
- When Flow runs out OR player presses the button again:
  - Screen goes stylized (high-contrast, slash lines visible)
  - All slash marks execute simultaneously
  - Enemies take damage per mark
  - Marked enemies' slash lines are consumed
  - Camera stays **first-person** with heavy visual stylization
- **Enemies remain frozen during execution**, resume after
- If zero enemies are marked, Flow is still consumed (prevents risk-free scouting/invulnerability abuse)

**Design Intent:**
- Offensive burst: mark many enemies for massive burst damage
- Panic defensive: activate just for invulnerability (expensive, but available)
- Skill expression: marking more enemies in less time = more efficient
- Cinematic payoff: the execution moment should feel incredible every time

---

## 8. Health & Resources

### Player Health
- **Classic HP bar** — no regeneration by default
- **Max Flow → HP regen** — sustaining peak Flow passively heals the player
- Health pickups exist in the environment
- Getting hit breaks Flow combo (but doesn't reset the bar)

### Gadget Pickups
- Gadgets are found in the environment as collectible items
- Limited inventory (TBD how many of each you can carry)
- No shops — find what you find

---

## 9. Game Structure

### Target Structure (Post-MVP)
**Room-based** with traversal hallways, inspired by Doom's level layout:
- Each **zone** is a series of combat rooms connected by exploration hallways
- Rooms lock on entry, unlock when cleared
- Hallways contain pickups, gadgets, light environmental storytelling
- **Boss fight** at the end of each zone before progressing to the next
- Target zone duration: **15-20 minutes** (5-7 rooms + hallways + boss)
- Full game: **4-5 zones** (~1-1.5 hours first playthrough)

### Zone Themes (Tentative)
1. Beach / Resort Pool
2. Hotel Interior / Lobby
3. Jungle Trail
4. TBD
5. Mosquito Lord's Lair (final zone)

### MVP Structure
- **Single arena** with escalating waves
- Waves increase in enemy count, introduce new enemy types, ramp difficulty
- Boss encounter at a milestone wave (e.g., wave 10)
- Used to validate the core combat loop before building rooms

---

## 10. Art Direction

### Visual Style
- **Cartoony** — early Cartoon Network, Pizza Tower energy
- **Billboarded 2.5D sprites** for all enemies and some props
- **3D environments** — simple geometry, strong silhouettes, readable spaces
- **Exaggerated animations** — squash/stretch, smear frames on sprites
- **Color-coded enemies** — each type is instantly recognizable by silhouette and color

### VFX Style
- **Juicy** — every hit produces feedback (particles, screen shake, flash)
- **Splat effects** on kills
- **Blood** is stylized/cartoony (not realistic gore)
- **Electric effects** for electric swatter
- **Time-stop slash** has its own distinct visual language (high-contrast, slash lines)

### Audio Direction
- **Weapon sounds** are exaggerated and satisfying (THWACK, BZZT, SPLAT)
- **Enemy buzzing** increases with horde density
- **Music** is high-energy, escalates with combat intensity
- **Comedy beats** in sound design (record scratch on finding toy katana, etc.)

---

## 11. MVP Scope

### What's In
- [x] Player controller (FPS movement, jump, mouse look) — exists as prototype
- [ ] Directional dash (Shift + WASD, ground + air)
- [ ] Sandal weapon (swing arc + boomerang alt-fire)
- [ ] Melee auto-aim system (animation selection, hitbox arcs)
- [ ] Flow system (build from kills, decay over time, single pool)
- [ ] Time-stop slash (marking mode, execution, invulnerability)
- [ ] 3 enemy types: Mosquito, Crocodile Mosquito, Boomer Mosquito
- [ ] Boss: Simplified Mosquito Lord
- [ ] One arena with escalating waves
- [ ] Basic HUD (HP bar, Flow bar, crosshair)
- [ ] Hit feedback (screen shake, particles, knockback, sounds)
- [ ] Scene restart (R key) — exists

### What's NOT in MVP
- Fly Swatter, Electric Swatter, Katana weapons
- Gadgets
- Sniper Mosquito, Snake Mosquito
- Room-based levels / zone progression
- Weapon wheel (only one weapon in MVP)
- Save/load
- Settings menu
- Full audio pass

---

## 12. Design Decisions Log

Major decisions are tracked in `tracking/decisions-log.md` with full rationale. Key decisions from initial design:

- **D-001:** Melee-first FPS (not ranged shooter)
- **D-004:** Weapon switching — keep all weapons, not replacement
- **D-005:** Flow — kill-based with decay, single shared pool
- **D-006:** Time-stop slash — invulnerable, continuous drain, multi-mark same enemy
- **D-007:** Auto-aim with animation selection, no precision zone
- **D-012:** Snake Mosquito — single grab, mash attack to escape, AoE push on break-free
- **D-013:** Boomer Mosquito — speed buff only (no player slow), persists after death
