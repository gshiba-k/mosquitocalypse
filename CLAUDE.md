# Mosquitocalypse

First-person melee horde game. Godot 4.6, GDScript.

**Read these files at the start of every session:**
1. `Agent Files/CLAUDE.md` — Full project reference (architecture, rules, conventions)
2. `docs/gdd.md` — Game Design Document
3. `tracking/PROJECT_STATE.md` — Current state and next steps
4. `pipeline/SYSTEMS.md` — Systems index

**Key rules:**
- Three-layer architecture: Data / System / Manager. Systems never call Managers.
- Components are scenes (.tscn + .gd), signal up, never reference parent by type.
- Physics layers: 1=world, 2=player, 3=enemies, 4=player attacks, 5=enemy attacks, 6=gadgets.
- Type hints required. 400-line file limit. No hardcoded gravity.
- Present plan before writing code. Developer decides all design questions.
- Use Skills (godot-development, etc.) before domain work.
- Decisions logged in `tracking/decisions-log.md` with D-XXX numbers.
- Combat feel/polish work goes inline. Pipeline for big systems only.
