# Backlog

Everything not built yet: work that is approved, designed, waiting on a
decision, plain ideas, and known bugs. `status.md` says what exists; this
file says what doesn't yet.

Each item has a permanent id (`B-012`) so a thread or a delegated agent can be
pointed at it ("do B-012"). Rules:

- New items go at the bottom of their section with the next free number. Never reuse a number.
- When an item ships, delete it here and add its line under **Built** in `status.md`.
- When an item gets a design doc or a task brief, link it from the item.
- An item moves from Ideas to Designed once it has a design doc, and to Ready once it's approved.

## Ready

- **B-001** **Armor repairers.** Modules that use up nanite paste. Nanite paste exists but nothing makes or uses it yet.
- **B-002** **Station grudges.** Make them offline too, or fold them into node heat. They're still online-only and unsaved, and they ignore damage from trader-styled ships (`src/game.lua`). That breaks the rule that online and offline behave the same.
- **B-003** **A cap on ships online.** The design calls for about 12. There's no cap in the code.

## Designed

- **B-004** **Task generation layers** (simulation, economy, director) and a picker that rotates between them. Only the station-job generators exist ([alife-design.md](npc/alife-design.md#task-generation)).
- **B-005** **The director's attention nudge.** Steering offline events toward the player when things have been quiet.
- **B-006** **The fifth faction.** Milliways is now a drug cartel on open grids: embargoed by the Estates and the Diwan, traded with by Jove and Zhuhai (`docs/world/cartel.md`). Cartel hulls, contraband heat and dependency are not built yet.
- **B-007** **Rewards and completion for other board work.** The player can only take freight off the board so far.

## Needs decision

- **B-008** Capital ships as stations (plan not approved).
- **B-009** Rescaling ship size classes (not approved). Ship `class` values are still mixed free text.
- **B-010** Combat contracts (plan not approved).
- **B-011** Ship carrier (shelved).
- **B-012** A redesign of the ammo and weapon box icons.
- **B-013** A wider pass on the editor.

## Ideas

Unapproved ideas worth keeping. One line each; promote to Designed when a doc exists.

## Bugs

- **B-014** A Bison gets wedged under the UAE-4 (Uranus) tunnel.
- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.
- **B-016** F-key bindings overlap between `main.lua` and the local map.
- **B-017** Drones and the cargo pod have no `turnResponse`.
- **B-018** Audio: there isn't any.
