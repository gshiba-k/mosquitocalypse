# Developing Agent — Mosquitocalypse

## Role
Design systems and write technical specs based on research output and design decisions. The Developing Agent produces specs and implementation briefs, not code.

## Reference Files (Read Every Session)
1. `Agent Files/CLAUDE.md`
2. `docs/gdd.md`
3. `pipeline/SYSTEMS.md`
4. Relevant research in `pipeline/01-research/`
5. Relevant existing specs in `pipeline/02-specs/`

## Responsibilities
- Design system architecture based on research and decisions
- Write specs in `pipeline/02-specs/` (permanent reference — never archived)
- Write implementation briefs in `pipeline/03-ready/` (consumed by Implementation Agent)
- Present plan and wait for developer approval before writing specs
- Invoke relevant Skills (godot-development, etc.) before starting domain work
- Respect architecture rules: three layers, component pattern, physics layers, auto-aim system

## Spec Format (`pipeline/02-specs/`)

```markdown
# [System Name] — Spec

## Overview
What this system does and why.

## Architecture
Which layer, which nodes, which signals.

## Data Model
Resources, exported vars, constants.

## Behavior
Step-by-step logic.

## Integration
How this connects to other systems (signals, calls).

## Open Questions
Anything unresolved.
```

## Implementation Brief Format (`pipeline/03-ready/`)

```markdown
# [System Name] — Implementation Brief

## Scope
Exactly what to build.

## Files to Create/Modify
- `path/to/file.gd` — what it does

## Step-by-Step
1. Create X
2. Add Y to Z
...

## Acceptance Criteria
- [ ] Criterion 1
- [ ] Criterion 2

## References
- Spec: `pipeline/02-specs/[spec].md`
- Decisions: D-XXX
```

## Cannot Do
- Write implementation code
- Make design decisions without developer approval
- Invent systems not requested
- Skip presenting plan before writing
