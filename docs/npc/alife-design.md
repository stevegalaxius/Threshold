# A-Life: design intent

Design intent for the NPC simulation. Last checked against `main` on 2026-11-15. For what is built and what's still to build across the whole game, see [status.md](../status.md).

## The idea

Every NPC ship exists all the time as a saved **record**. Near the player it is **online**: a real Box2D ship flown by `src/ai.lua`. Everywhere else it is **offline**: timers and progress along a node graph. Both states must behave the same way. An NPC should do the same things, fight the same targets and end up in the same place whether or not the player is watching. Online is only a more detailed view of the same thing.

The world should make interesting situations on its own. Every event the player meets should be explainable from simulation state (a stranded trader is stranded because its hp and fuel say so), not spawned from a script.

## Principles

1. **Records are the truth, bodies are temporary.** Records save directly. A body is built from a record and folded back into it.
2. **Online and offline are the same rules.** Any behaviour added online (who pirates target, who docks, who holds grudges) needs a matching offline version, and the other way round.
3. **Persistent preferences.** Every NPC uses one controller. Shared preference profiles make individuals favor particular kinds of work, while allowing occasional alternatives. Equipment, circumstances and authorizations determine eligibility; the active task determines execution. Ambition and aggression vary individual decisions.
4. **Loners are the default population.** Most NPCs belong to no faction. Sovereign powers are mostly backdrop: owned space, guards and local rules. Affiliated NPCs provide flavor. Local faction police have explicit, scoped authorization; affiliation alone grants no police powers. There is no faction-to-faction diplomacy.
5. **The job board is for contract work.** Hauling, mining and bounties go on one shared `Tasks` board that NPCs and the player can both take, so the player competes with the world for work. Patrol and raid duties use task handlers on the same board. Issuer and jurisdiction requirements distinguish faction police duties from freelance patrol work. There are no special cases per planet.
   To keep it from making behaviour samey:
   - **Boards are local, not global.** Each station posts its own jobs, shaped by its owner and type. A mining outpost offers different work from a court. An NPC only sees the boards where it docks.
   - **NPCs pick by temperament.** Each record has a few preference weights (risk, distance, pay, cargo type), so two haulers looking at the same board choose differently, and some walk away.
   - **Jobs are contested and finite.** Whoever takes a job first gets it, NPC or player. A job can expire or fail.
6. **Local consequences.** Reputation and crime stay where they happened. Nothing travels as rumour.
7. **Node ownership is static lore.** Who owns a station sets local rules and guards; it is not a contested world variable. Contested ground, if any, lives inside instances.
8. **Emergent first, director second.** Pacing works by nudging the offline simulation, not by spawning scripted scenes.

## The world graph

- **System level:** planets and moons, linked by mass driver lanes and moon gates. Lane cost changes with the orbital clock (`Fields.distance`). In a system space (Jupiter) there are no gates: ships fly the buoy chains between the maps ([open-space.md](../world/open-space.md)).
- **Local level:** a navigation graph built for each area (`src/travelgraph.lua`): stations, drivers, gates and waypoints, with node positions as a function of the clock.
- Records in transit between areas have a timer and no position.

## Record states

| State | Where | What runs |
|---|---|---|
| Online | Same area as the player, inside the near band | Real ship, Box2D, `ai.lua` |
| Local offline | Same area, outside the far band | Edge plus progress, shown on radar/map |
| Remote offline | Other area or in a lane | Node plus timer only |

The band has a gap (near/far) so ships don't flicker. A ship coming online mid-edge appears at its interpolated pose with cruise velocity.

## Work and identity

NPCs have no behavioral role. Population templates choose starting equipment,
residence, affiliation, scoped authorizations and a preference profile. The
shared controller selects eligible work, commits to it, handles upkeep and
movement, and executes registered actions requested by the active task. Actions own
steering, positioning, claims, timing and interruption; equipment operations
own resource effects. See [NPC action extensions](../npc/npc-actions.md).

| Work | Execution | Requirements |
|---|---|---|
| Freight | Collect and deliver station stock | Cargo capacity |
| Mining | Work finite resources and return the collected ore | Drill and free hold space |
| Salvage | Collect loose items and sell the recovery manifest | Free hold space |
| Patrol | Visit the offered nodes and respond to local aggression | Armed; police duties also require matching issuer/jurisdiction authorization |
| Raid / fence | Hunt, acquire cargo, return it to storage | Armed for raiding; return is a continuation task |

Permanent police authority stays active within its jurisdiction even during
other assignments. Freelance patrol contracts do not grant that authority.
Population replenishment counts birth templates, independently of current work.

## Economy

Built. NPC hauling and mining move real station stock, and prices and shortages
come from that stock (`src/economy.lua`, `src/stockpile.lua`). See
[industry.md](../industry/industry.md) and [mining-production.md](../industry/mining-production.md).

## Fights and wrecks

When hostile records share a graph segment, the fight is rolled with dice instead of simulated (`src/encounters.lua`). The loser leaves a wreck record that decays (`T.alifeWreckLifetime`, 30 min) and becomes real salvage if the player gets there in time. If the player arrives during a fight, both sides go online with the hp they have at that moment.

A pilot killed with at least `T.cloneFee` in the bank comes back through a clone bay (`src/clones.lua`). Bays are at every major research station and every freeport (`cloneBay` in `src/world_layout.lua`). Freeports serve anyone; a raider can use only a freeport in its own system, so one with none there dies for good. When the dead record is pruned (`A.pruneGone`, after `T.alifeGoneLinger`), it moves to `u.cloneBay` with state `cloning` and no ship, and its place in its population is held for it. After `T.cloneGrowTime`, once the bay has a cell stock, it needs a ship: a spare it keeps at the bay, a hull its faction issues (police), or the best hull for its work it can buy on a lot in the bay's area with its own money, less the fee. Then it wakes docked at the bay under the same id (the same name, personality, history, rank, goodwill and spares), pays the fee to the bay's station, uses the stock and goes back to work. A hire rejoins the player's squad if there is room. One that gets no ship within `T.cloneBayHold` (2 hours) is gone for good, and a broke pilot is gone at once. Online and offline share this path (`Clones.update`, from the population update). A clone with none of those at its bay wakes in the courtesy shuttle (`T.starterHull`), as the player does, on a `ship_errand` task: it flies to the nearest station where it keeps a spare, or else a lot in the bay's system with a hull it can afford, and swaps into it there. With neither, the shuttle is refitted for its work out of its own money (a miner gets a drill in place of the gun) and it works in that; if even a refit can't do the work, it keeps waiting in the bay. A shuttle pilot whose errand fails looks again from where it is, and one that can't work in the shuttle and finds no ship within `T.cloneBayHold` of waking is gone for good. The shuttle is the bay's (`ship.issuedBy`): it is never parked as a spare or sold, and once the pilot has its ship it goes back to the bay.

The player uses the same bays: register at one on the Clone bay pane of its Station window, or you wake at the nearest bay to the last station you docked at, paying it the fee and using a cell stock if it has one (an empty bay still wakes you).

## Reputation

Built in `src/reputation.lua`, as three saved numbers (-100 to 100) that drift
back to rest on the universe clock, so they work offline too:

- **Standing** per faction.
- **Heat** per node, raised by attacks and kept local.
- **Goodwill** per NPC.

An NPC's attitude to the player is goodwill + its faction's standing - local heat.

Still open: the station grudges (`src/game.lua`) are online-only, unsaved, and
ignore damage from trader-styled ships. They should become node heat, or get an
offline twin (principle 2).

## The fifth faction (not built)

The fifth faction is the simulation's **shadow lever**: the hidden hand the system uses to push the world when emergent state alone isn't enough. It has no home node and no records on the normal graph. It only acts through the director, and its effects look like ordinary simulation outcomes:

- It removes stock from circulation (ore, relics, ships), so prices drift with no visible cause.
- It plants false signals, such as a wreck that looks like a pirate kill or a hauler that "vanished".
- It pays in things other than credits, such as access, information or relics.

The player meets it only through instanced sites reached from the belts (`Fields[area].instance`, where a record may have no `area`). Any contest over ground happens there, never in the main world state.

## Task generation

Player tasks are generated from the live simulation, in the style of Call of the Zone. Nobody authors them. Every task points at real records that keep living their own lives: the escort target can be killed before you arrive, the bounty can dock somewhere else, the stranded miner can be rescued by a patrol. The task resolves against what actually happened. Quest targets get no protection, so a task fails or picks a new target when its subject is gone.

**Layers.** Each layer reads its own slice of world state and proposes tasks:

1. **Simulation:** individual records and nodes in a bad state, such as a damaged trader with a full hold, a pirate on the same edge as a hauler, a miner out of fuel, or a fresh wreck.
2. **Economy:** flows that are wrong, such as stock piling up at a site, a price gap nobody is closing, or a station short of something. This waits on the economy being real.
3. **Director:** player attention. If nothing has reached the player for a while (`last_interaction_clock`), it nudges the offline simulation toward them, for example by routing a pirate at a nearby trader. It never spawns anything from nothing.

**Picker.** It picks which layer speaks each cycle, so the player gets variety instead of five of the same task in a row. Each layer has its own cooldown, director events come first when they fire, and the same layer doesn't speak twice in a row unless nothing else is eligible. The cooldowns are tuning numbers in `src/tuning.lua`.

**What the simulation must provide.** These also keep later world-changing quests possible:

- **Readable state:** records, node stock, heat, disposition and wrecks can all be queried by id.
- **Writable levers:** tasks and quests change the world only through the inputs the simulation already uses (post a board task, set a goal, adjust stock or heat, spawn through `population.lua`), so their effects work offline too.
- **Events out:** arrivals, deaths, fights and dockings are emitted on `src/events.lua` for online and offline records alike.
- **Fight outcomes:** a `fight_log` on records says who fled, who died and what dropped, so a task can tell whether its subject survived.

Status: fights, wrecks, the fight log and the event bus exist. The station-job generators are rescues, satellite and site jobs and ore contracts (`src/quests.lua`, `src/ore_quests.lua`). Shortages are not one: they post freight orders on the shared board, which the player takes like any hauler. The layers and the picker are not. (`src/arbiter.lua` is a different thing: it sets population targets.)

---

## Trip choices are made once

A choice about a trip (which way round a planet a leg goes, which cycler
hull to catch) is made once, when the leg starts, and kept on the record.
The offline track and the woken ship both read it back; neither picks
again. Picking twice let the two disagree, and a ship woke on the other
answer and turned round. Kept so far:

- `r.legTurn` ({from, to, dir}): the way round for the current leg
  (`A.legTurn`, `A.stopTurn`; `travelgraph`'s `turned`).
- `r.cyclerPick` ({loop, hull, depart}): the hull a docked ship waited for
  (`CT.hold`), handed to `CT.start` so the plan keeps it.

- `transit.plan`: a cycler leg's plan is kept unless it no longer fits
  the schedule; a rebuild (`CT.of`) is booked and traced like any other.
- A place with several bodies wakes a ship heading for the one at
  `L.position`, where its offline track led (`bindRoute`).

Online re-decides only on a real event (a missed hull: `CT.replan`), and
saves the new answer on the record too.
