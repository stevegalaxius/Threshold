# Threshold: guide for Claude and other agents

Threshold is a 2D space trader/shooter in LÖVE 11.5 with plain Lua (LuaJIT). You fly
between planets, moons and stations, trade, haul, mine and fight in a universe where
A-Life NPCs do the same work whether you watch or not. About 100k lines; `src/` holds
the logic, `data/` the content.

Read this first, then `docs/status.md` (what is built), `docs/backlog.md` (what
isn't, with `B-###` ids) and the doc for the system you are touching (map below;
`docs/README.md` indexes the doc folders).

## Running and testing

| What | Command |
|---|---|
| Play | `love .` (`--nodev` hides the developer keys and map teleports, `--nosound` plays without sound) |
| Fast test suite (about 1.5 min; quick checks of every system) | `love . --test` (fixed random seed 1; `--seed N` to try others) |
| Slow suite (thorough: the fast suite plus live flights, long sims and the whale, belt, docking-route, cycler, deadspace and station-screen runs, each in a launch of its own; once before a merge) | `love . --test slow` |
| One area's tests (seconds, for small changes; `love . --test list` names the areas: docking, nav, maps, traffic, cyclers, whale, deadspace, freight, factions, economy, salvage, outposts, captains, screens, ui, sound, editor; defined in `tests/areas.lua`) | `love . --test <area>` |
| Every station screen (each tab and pane, and your own windows, drawn at every station as the world runs 2 game hours; about 2 min; one quick look: `love . --test screens`) | `love . --screenstest` |
| Long soak | `love . --soak` (summarize with `tools/soaklog/report.py`) |
| Comms checks | `love . --commstest`, `love . --commsshot` |
| Economy model / capture | `love . --econmodel`, `love . --econcapture` (viewer: `tools/econmodel/viewer.html`) |
| Derived prices: every good's hand price beside the one worked out from its recipe (`data/pricing.lua`); writes the viewer `tools/pricing/prices.html` (each price's parts, the chain map, live settings) | `love . --prices` |
| Economy health (a fresh world over 4 game hours: money bounded and no job over 10% broke, with reports on climbing stock, shocks and swinging prices; about 3 min, `ECON_HOURS=N`) | `love . --econhealth` |
| Probes (measurements for tuning, not pass/fail) | `love . --probe <name> [--hours N]`: ammo, freight, passengers, quests, shortage, dock, player_dock, leak, cyclers, rockjobs, shock, payroll, complexes (see `tools/probes/README.md`) |
| Cycler crowd (16 ships catching one hull; `CROWD=24` for more, `CROWD_FROM=ring` or `belt` for Providence's or Ceres's stop down through the belt; about 1 min) | `love . --cyclercrowd` |
| A hire riding a cycler with you (out, aboard, the ride, off; about 1 min) | `love . --hirecycler` |
| Ships through the belt on the nav mesh (six out to a hideout across Providence's belt, careful and reckless; about 1 min) | `love . --spacerocktest` |
| One map per planet (`T.mergedPlanetSpace`: Jupiter's map with its space round it, out and into Io and back) | `love . --mergedtest` |
| A leg round Earth on the nav mesh (`T.navMeshLocal`: two stations on far sides, offline and flown live) | `love . --navlocaltest` |
| The whale beside Joint Research Station (Pluto): solid, and three hulls flown round it to the station and back (about 30 s) | `love . --whaletest` |
| Docking routes (six ships into Providence and a cycler from all round; about 1 min) | `love . --dockroutes` |
| Gates and deadspace (out and back, a complex cleared with a hire, hunters racing offline and live; about 30 s) | `love . --deadspacetest` |
| New content through the Shipyard (F2): a hull, weapon and icon made with the editor's functions, exported, loaded again and flown (seconds; also in the fast suite and `--test editor`) | `love . --editortest` |
| Same seed, same world: the game launched twice with one seed and compared part by part, flown then offline (about 30 s; `--seed N`; `REPEAT_DUMP=<folder>` to diff the states; also in the slow suite) | `love . --repeattest` |
| Station registry | `luajit tools/station_doc.lua` (rewrite) / `--check` |
| Manufacturer overview | `luajit tools/manufacturers_doc.lua` (rewrite) / `--check` |
| World-state doc | `luajit tools/worldstate_doc.lua` |
| Live smoke test (fresh world over the bridge: system space, a lane, a cycler; about 5 min) | `python3 tools/smoke/live_smoke.py` |
| Live game for Claude (MCP bridge) | `love . --bridge` (see `docs/tools/mcp-bridge.md`) |

The sim steps at a fixed 120 Hz (`Game:step` in `src/game.lua`); drawing is per frame.
**A seeded run repeats exactly** (the tests, `--soak`, `--econhealth`, or a probe given `--seed N`; not live `--bridge` play, where the route thread answers when it can):
LuaJIT orders string keys differently on every launch, so those runs swap in a `pairs` that goes in
key order (`src/ordered.lua`). It can't order tables keyed by objects (ships, records, bodies): where
such a loop's order can reach the world, keep a list instead. Play uses plain `pairs`.
**New code can break this**: a `pairs` loop over a table keyed by objects, the wall clock, or a sort by
`tostring(table)` in the simulation. After adding any of these run `love . --repeattest`; it only flies
20 s and runs 5 min offline, so for rarer code (fights, sites) also give it `REPEAT_LIVE` (seconds) and
`REPEAT_MINUTES`, and don't take a pass as proof.
**The game clock runs in real time**: `u.clock` is seconds, and a game hour is a real hour of
play. There is no calendar or day cycle to speak of. Size anything the player waits on
(build times, downtime, timers) in minutes, not hours or days.
For any economy change (recipes, facilities, station layout, freight tuning) use the
`threshold-economy-check` skill before and after, and run `love . --econhealth`
before and after to see how the economy behaves.

`tests/fast.lua` is the suite. Add a check there only if it is fast; longer
checks go in their own `tests/*.lua` with a `love . --<flag>`.

## Checking the live game (MCP bridge)

Headless tests and probes miss bugs that only show in a real session (rocks
left behind after a map load, NPCs parked in empty space). For those, use the
MCP debug bridge ([`docs/tools/mcp-bridge.md`](docs/tools/mcp-bridge.md)):

- For checks on a fresh world, try running the game yourself first: install
  LÖVE in the container (for example `love` plus `xvfb` for a virtual display),
  run `xvfb-run love . --bridge --seed 1` in the background and use the bridge
  there. Use the user's PC through Remote Control (repo at
  `C:\Users\alek\Documents\GitHub\Threshold`) only when the issue depends on
  their save, settings or hardware.
- On the user's PC, they start the game with `love . --bridge` (ask them to if
  `game_status` can't connect). Claude Code in the repo folder gets the `threshold` MCP server
  from `.mcp.json`; without it, pipe JSON-RPC lines into
  `node tools/mcp_bridge/server.js`, or send raw JSON lines to `127.0.0.1:7777`.
- Tools: `game_status`, `game_eval` (Lua with `game` in scope), `game_entities`,
  `game_npcs`, `game_pause`/`game_resume`/`game_step` (exact 120 Hz steps),
  `game_screenshot`, `game_key`. Look before you change: `game_eval` can alter
  the user's live world, and their save. Don't quicksave or edit records unless asked.
- A new bridge command goes in `Bridge.commands` (`src/debug_bridge.lua`) and
  in `TOOLS` in `tools/mcp_bridge/server.js`.

## Stations: always give the location

There are 116 stations, 31 of them minor ones in outposts. **Whenever you name a station, in chat, docs, PRs or
commits, give its location too**: "Thule Prime (Luna, Earth)", "Pele Works (Io,
Jupiter)", "Saturn Logistics (Saturn)". Look it up in
[`docs/stations.md`](docs/stations.md), the generated registry (location, id,
faction, services, facilities, layout).

Stations are defined in `src/world_layout.lua` (grouped by the body they orbit);
designs live in `data/stations/<layout>.lua`, markets in `data/markets.lua`,
ownership in `src/reputation.lua` (`Rep.AREAS`, `Rep.NODES`). After adding,
renaming or moving a station, run `luajit tools/station_doc.lua`; `love . --test`
fails while `docs/stations.md` is stale. Its Notes column is hand-written and kept.

## System map

| System | Main files | Docs |
|---|---|---|
| Core loop, collisions, explosions | `main.lua`, `src/game.lua` (the map: new, load, step, camera), `src/tuning.lua`; Game's other methods by subject in `src/game_rocks.lua`, `game_planets.lua`, `game_scenery.lua` (stations, buoys), `game_cargo.lua` (pickups, containers, tow), `game_damage.lua` (contacts, raycasts, explosions), `game_wrecks.lua` (reaping, husks, wrecks), `game_giants.lua` (gas giants, cloud cities, the Heaven-Ladder) | |
| Maps beside you (side scenes) | `src/side_maps.lua`: `Sides.of`/`around`/`owns`/`any`. Lanes (`transit.lua`) and system space (`system_space.lua`) register providers; nobody else reads trip/trail/space side fields | |
| Live ships across maps | `src/live_ships.lua`: `Live.find`/`awake`/`here`/`release`, `Live.each` (every entity in every live map, for targets, scans, map dots; physics stays on `game.entities`), `Live.pose`. Never look a ship up by id in `game.alifeOnline` outside the owners (`game.lua`, `world.lua`, `transit.lua`, `side_maps.lua`, `live_ships.lua`, the `alife*` files): a ship can be awake in the map beside you (a side scene), so use `Live.find`/`awake`. Looping over it for the ships in this map's own physics (fights, queues, scans, inspections) is fine | test in `tests/fast.lua` |
| Flight, ships, fitting | `src/ship.lua`, `ship_fit.lua`, `hullshape.lua`, `data/ships/`, `data/modules.lua` | `tools/shipgen/README.md` |
| Ship and module makers (who builds which hull or module, where) | `data/manufacturers.lua` (the only place to edit; recipes, yards, dealers and fleets are derived from it) | `docs/manufacturers.md` (generated: `luajit tools/manufacturers_doc.lua`); module lines too |
| Weapons, combat, loot | `src/weapons.lua`, `combat.lua`, `ammunition.lua`, `loot.lua`, `data/items.lua` | `docs/industry/ammunition-economy.md` |
| World, areas, travel | `src/fields.lua` (the maps' data, outposts in `Fields.outposts`; system geometry, links and distances in `fields_space.lua`), `moons.lua`, `transit.lua` (trips, staging, arrival; `transit_drivers.lua` mass drivers, `transit_lane.lua` the lane itself), `travelgraph.lua`, `world_layout.lua`, `locations.lua` | `docs/stations.md`, `docs/world/station-roles.md` |
| Navigation in system space (terrain, nav mesh, routes) | `src/space_nav.lua`; flying it in `src/space_flight.lua` and `AI.flyNav` | `docs/world/space-nav.md`; test in `tests/space_nav.lua`, ships through the belt in `love . --spacerocktest`, cost in `love . --probe spacenav` |
| Cyclers (travel between planets) | `src/cyclers.lua`, `data/cyclers.lua` | `docs/world/cyclers.md`; online/offline twins in `tests/trip_twin.lua` |
| Sites, wildcats, cartel | `src/sites.lua`, `wildcats.lua`, `dark.lua`, `data/sites.lua` | `docs/world/wildcats.md`, `docs/world/cartel.md` |
| Acceleration gates, deadspace complexes | `src/deadspace.lua` (gates, contracts, NPC crews, grudges), `complex_quests.lua`, `src/ui/gate_list.lua`, `data/gates.lua`; the pockets are sites (`src/sites.lua`, `wildcats.lua`) | `docs/world/deadspace.md`; test in `tests/deadspace.lua` |
| Saves | `src/world.lua`, `save.lua`, `persistence.lua` | |
| Economy, stock, prices | `src/economy.lua`, `stockpile.lua`, `market.lua`, `commodities.lua`, `data/markets.lua`; list prices from recipes in `src/pricing.lua`, `data/pricing.lua` | `docs/economy/economy-model.md`, `docs/economy/pricing.md` |
| Industry, mining | `src/industry.lua`, `industry_outputs.lua`, `mining.lua`, `ore.lua`, `data/industry.lua` | `docs/industry/industry.md`, `docs/industry/mining-production.md` |
| Freight, contracts, buy orders | `src/transport.lua`, `tasks.lua`, `player_contracts.lua`, `buy_orders.lua` | `docs/player/player-contracts.md`, `docs/economy/freight-capacity.md` |
| Salvage, whole wrecks, salvage yards | `src/salvager.lua` (the salvage board and job), `src/wreck_haul.lua` (whole wrecks: clamp, haul, yard sale, scrap or refit), `src/offline_loot.lua` (collecting) | `docs/npc/wreck-hauling.md`; test in `tests/wreck_haul.lua` (`love . --wreckhaul`) |
| A-Life NPCs | `src/alife.lua` (records, routes, seeding, advance; parts: `alife_place.lua` where a record is, `alife_bodies.lua` wake/capture, `alife_game.lua` the per-map tick), `npc.lua`, `npc_*.lua`, `arbiter.lua`, `population.lua`, `director.lua` | `docs/npc/alife-design.md`, `docs/npc/npc-actions.md` |
| Passengers, crews, food | `src/passengers.lua`, `crew_fatigue.lua`, `food.lua` | `docs/npc/passengers.md` |
| Factions, reputation, notables | `src/reputation.lua`, `notables.lua`, `worldstate.lua`, `data/notables.lua` | `docs/world/lore.md`, `docs/world/notables.md`, `docs/world/world-state.md` |
| Drug crises, contraband | `src/crisis.lua`, `crisis_quests.lua`, `contraband.lua` | `docs/world/drug-crises.md` |
| Satellites | `src/satellites.lua`, `sat_jobs.lua`, `sat_quests.lua` | |
| Docking (runway, berths, taxi, launch) | `src/docking.lua`; dock choice and queues in `src/ai.lua`, `queue.lua`; parking in `station_parking.lua` | tests: `love . --docktest` |
| Station services, hangars, dealers | `src/station_services.lua`, `berths.lua`, `dealers.lua`, `stalls.lua` | `docs/npc/used-ships.md` |
| Comms, news | `src/comms.lua`, `news.lua`, `src/ui/comms.lua` | |
| Captains: hailing, history, origins, hires | `src/npc_chat.lua`, `src/dialogs/chat.lua`, `npc_history.lua`, `origins.lua`, `hires.lua` (the player's wingmen: targets, formation, orders, losses; pay and plan in `squads.lua`), `src/ui/captains.lua`, `src/ui/squad.lua` (V), `data/chat.lua`, `data/origins.lua` | `docs/npc/captains.md`; tests in `tests/hail.lua`, `tests/hires.lua` |
| UI screens and windows | `src/ui/desk.lua` (every window, the station's tabs, who gets each click and key), `ui/windows.lua` (the frames), `src/ui/` (goods and the market in `ui/cargo.lua`, item cards and tooltips in `ui/cargo_cards.lua`), `src/dialogs/`, `src/inventory/`, `src/hud.lua`; world drawing in `src/render.lua` with `render_planets.lua`, `render_effects.lua` and the shared `render_common.lua` | `docs/player/windows.md`; test in `tests/windows.lua` |
| The look: planets, lit hulls, rocks, glow | `src/planet_look.lua` (each planet's look), `src/render_light.lua`, `src/rock_look.lua` (loose rock, ice, scrap, giant asteroids) | `docs/look.md` |
| Sound (made from numbers, no audio files) | `src/sound.lua` (listens to the game), `src/sound/` (the audio thread, mixer, synth, steady sounds, captains' voices, music), `data/sounds.lua` (recipes), `data/music.lua` (each place's music), `data/ambience.lua` (stations' and space's layers) | `docs/sound.md`; test in `tests/sound.lua`, WAVs with `luajit tools/sound/render.lua` |
| The whale at Pluto | `Fields.outposts.joint`, `Game:spawnWhale` (`src/game_scenery.lua`), `src/whale_look.lua`, `data/whale/` (baked by `tools/whale/bake.py`) | `docs/world/whale/README.md`; test in `tests/whale.lua` |
| In-game editor | `src/editor/` | `docs/tools/icon-builder.md`, `docs/tools/station-editor.md` |
| Lore and quest writing (ideas, cards, faction kits, the levers a quest can use) | | `docs/writing/README.md` (quest ideas go here, not in the backlog) |
| Content and data format | `src/data.lua`, `data/` | `docs/content.md` |
| Mods | `mods/` | `mods/README.md` |

If a system you change has no doc, or its doc is wrong, fix the doc in the same PR.
When a backlog item ships, delete it from `docs/backlog.md` and add it under Built in
`docs/status.md`. New ideas and bugs go in the backlog with the next free id.

## Design rules

1. **Records are the truth, bodies are temporary.** NPC records save; Box2D bodies are built from them and folded back.
2. **Online and offline follow the same rules.** Any NPC behaviour added online needs its offline twin, and the reverse.
3. **Content is plain Lua tables** in `data/`, with no side effects (loaded through `src/data.lua`). Mods use the same format.
4. **One job board for everyone.** NPCs and the player compete for the same freight, mining, salvage, patrol and raid work.
5. **Consequences stay local.** Standing per faction, heat per node, goodwill per NPC.
6. **Emergent first, director second.** Pace by nudging the simulation, not by scripted spawns.

## Debug keys

F1 debug panel, F2 editor, F4 NPC traffic, F6 A-Life inspector, F7 frame profiler, F8 performance snapshot.
F1, F2, F4, F6 and the local map's teleports (right-click, destination list) are developer
tools behind `T.devTools` in `src/tuning.lua` (on by default); `love . --nodev` plays without them.

## Code conventions

- Modules are plain tables of functions; no classes. String ids everywhere (`station:saturn_3`, factions, items).
- Match the surrounding file's style (tabs vs one-space indent varies by file); keep diffs small.
- Keep simulation out of draw code; keep tuning numbers in `src/tuning.lua` or the data files.
- Comments say why, in plain sentences, like the existing ones.

## Working on this repo

- **Pull requests:** keep follow-up work on a thread's existing PR. Open a new PR only for clearly unrelated work or when asked.
- For a small change, run `love . --test <area>` for what you touched. Run `love . --test` before opening a PR, and `love . --test slow` once before it merges. If LÖVE is not available (cloud containers), say which checks you could not run.
- Shared notes, mockups and soak logs live in the project folder (`notes/`, `mockups/`, `soaks/`), not the repo. Anything an agent will need again belongs in `docs/`.
