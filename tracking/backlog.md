# Mosquitocalypse — Feature Backlog

| Priority | Feature | Phase | Status | Notes |
|---|---|---|---|---|
| 1 | Player restructure (CapsuleShape3D, src/player/) | MVP | ✅ Done | v0.0.2 — head bob idle recovery + forward axis added |
| 2 | Directional dash (Shift + WASD) | MVP | ✅ Done | v0.0.2 — Flow cost stubbed, anti-spam |
| 3 | Fly swatter weapon + auto-aim + reticle | MVP | ✅ Done | v0.0.2 — camera-pitch swing, external SpriteFrames (D-033, D-034) |
| 4 | Health/Hitbox/Hurtbox components | MVP | ✅ Done | v0.0.2 — full hit registration flow with dedup |
| 5 | Flow system | MVP | ✅ Done | v0.0.2 — combo tiers, decay, try_spend/drain, HP regen, EventBus |
| 6 | Basic Mosquito enemy | MVP | ✅ Done | v0.0.2 — 4-state, hover, separation, jitter |
| 7 | Time-stop slash | MVP | ✅ Done | v0.0.4 — per-entity time factor, proximity brush, player locked (D-035-042). Needs runtime test. |
| 8 | Crocodile Mosquito | MVP | ✅ Done | v0.0.3 — 7-state charger, charge+bite, wall-bonk (D-029) |
| 9 | Boomer Mosquito | MVP | ✅ Done | v0.0.3 — buff aura, death fuse, pushable cloud (D-030, D-031) |
| 10 | Arena + wave spawner | MVP | Pending | Escalating waves |
| 11 | HUD (HP, Flow, crosshair) | MVP | ✅ Done | v0.0.4 — CanvasLayer 15, all bars + combo + kills + wave |
| 12 | Hit feedback system | MVP | ✅ Done | v0.0.2 — 6 channels, GameManager + AudioManager deployed |
| 13 | Boss: Mosquito Lord | MVP | Pending | Simplified multi-phase |
| 14 | Basic audio pass | MVP | Pending | Weapon SFX, enemy buzz, hit sounds |
| — | Fly Swatter weapon | Post-MVP | Pending | Range + AoE upgrade |
| — | Electric Fly Swatter | Post-MVP | Pending | Stun + electric damage |
| — | Toy Katana | Post-MVP | Pending | Comedy find, fast swings |
| — | Real Katana | Post-MVP | Pending | Endgame weapon |
| — | Weapon wheel UI | Post-MVP | Pending | Hold + mouse direction |
| — | Gadget wheel UI | Post-MVP | Pending | Hold + mouse direction |
| — | Spiral Incense gadget | Post-MVP | Pending | Area slow + damage |
| — | Bait Grenade gadget | Post-MVP | Pending | Attract + explode |
| — | Electric Zapper gadget | Post-MVP | Pending | Point defense |
| — | Bug Spray gadget | Post-MVP | Pending | Short-range continuous |
| — | Bug Spray + Lighter | Post-MVP | Pending | Flamethrower |
| — | Sniper Mosquito | Post-MVP | Pending | Ranged blood-shot |
| — | Snake Mosquito | Post-MVP | Pending | Grab + mash escape + AoE push |
| — | Room-based levels | Post-MVP | Pending | Rooms + hallways + boss per zone |
| — | Zone 1: Beach/Resort | Post-MVP | Pending | First full level |
| — | Save/Load system | Post-MVP | Pending | |
| — | Settings menu | Post-MVP | Pending | |
