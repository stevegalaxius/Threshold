# Probes

Probes are measuring tools for tuning, not tests: they simulate the world and
print numbers, and nothing passes or fails. Run one before and after a change to
see what moved.

```
love . --probe <name> [--hours N]
```

All but `leak` fast-forward a fresh world offline in 5-second steps (NPCs,
mining, economy, arbiter, population) for N game hours, then print a summary.

| Probe | Default | What it measures | Use it when |
|---|---|---|---|
| `ammo` | 3 h | Stock, shortages, production and use of rounds and missiles; Mars ammo stations in detail | Tuning ammunition recipes, prices or combat demand |
| `freight` | 6 h | The freight board over time: offers open, reserved and available, how fast NPCs claim orders, how many expire or are withdrawn | Tuning freight capacity, order sizes or listing times |
| `payroll` | 2 h | Each faction's police, the wages asked and paid (`Accounts.factionPay`) and its account start and end | Changing police wages, faction tax or the money root (`hour`) |
| `passengers` | 3 h | Fares posted, delivered and expired; carriers; residents per residential station | Changing passengers, residential stations or berths |
| `quests` | 3 h | Open delivery and rescue quests every half hour, and ships stranded without fuel | Changing quest generators or the fuel economy |
| `miners` | 6 h | What NPC miners spend their time on (working rocks, waiting at a drill, other jobs), how mining pay spreads (median, p90, gini) and how many drills sit full | Changing miner AI, drills or ore pay |
| `shortage` | 3 h | Every station shortage: how old it is, whether supply is in flight, has no supplier, or is stale; the top items short | Any economy change that might starve a station |
| `shock` | 12 h | Shuts the biggest maker of one good (`SHOCK_ITEM`, default steel_plate) from hour `SHOCK_AT` (2) for `SHOCK_FOR` hours (3; 0 for good), then prints the good's fill against wants, stations short, world stock and hours of cover every half hour, and how long it took to recover | Changing station industry, retooling or stock targets ([station-industry.md](../../docs/economy/station-industry.md)) |
| `complexes` | 3 h (`--hours 2` is about 90 s) | Each deadspace complex: who signed on, went in, killed and died, and how it ended | Tuning the complexes' crews or the hunters' (`T.deep*`, [deadspace.md](../../docs/world/deadspace.md)) |
| `cyclers` | 3 h | Ships aboard each cycler leg with no berth cap, per loop (mean, p50, p90, p99, max) beside the berths now | Sizing `berths` in `data/cyclers.lua` after population or route changes |
| `navframes` | `--hours` (default .03) | Sim step times in five maps open to the mesh, the slow steps (over 8 ms) and the nav searches inside them, and what still searches on the main thread. Runs with the route thread on; `NOTHREAD=1` to search inline | Checking that nav searches stay off the sim step (B-095) |
| `spacenav` | seconds | Each system space's nav mesh (`src/space_nav.lua`): nodes, edges, places, build time, every route between places, and point-to-point searches | Checking nav cost after changing the mesh, the terrain or `T.nav*` |
| `dock` | 3 min | How NPCs dock and launch on the starting map: docks completed, station contacts above the ram grace, NPC deaths against stations. Also `love . --dockprobe [minutes]` | Changing station layouts, dock geometry or approach AI |
| `player_dock` | short | Puts the player on each Earth station's runway and flies it at the door. Also `love . --playerdock` | Changing docking capture or runways |
| `clones` | 4 h | Pilots lost by line of work and how many could pay the clone fee; clones woken (and where their ship came from), lapsed and waiting; ships alive per line and NPC credits every hour. Runs the world as the fast soak does, and on a branch without clone bays too | Changing clone bays, the clone fee or NPC wealth (`src/clones.lua`, B-118) |
| `crews` | 12 h | Miner and hunter crews formed, their size, who could found one, and miner and hunter credits every 2 h | Tuning crews and wages (`src/squads.lua`) |
| `chunks` | .15 h live | Drill chunks that come into the map on a ship, ships inside a chunk for over 5 s, chunks lifted out of ships; beside a drill in four mining maps, or `--save <path>` to replay a save's map | Changing drills, chunk placement or how NPCs wake |
| `fob` | 3 h | One of your forward bases past Callisto in Jupiter's space: a buy order and a refuel sent out to it, who takes each, and when they land | Changing forward bases out in system space or their travel nodes |
| `wreckhaul` | 6 h | Whole wrecks on the salvage board, taken, clamped on and sold; what each salvage yard scrapped or refitted | Changing wreck hauling, berth haulers or the yards ([wreck-hauling.md](../../docs/npc/wreck-hauling.md)) |
| `rockjobs` | .2 h live | In Providence's and Ceres's maps, after an hour offline, keeps beside one working or travelling NPC at a time (a minute each) and counts rock deaths and rock damage by the job it was on | Changing the nav mesh, rock pace or how jobs out in the rock are flown ([space-nav.md](../../docs/world/space-nav.md)) |
| `leak` | ~4 min live | Frame and update cost, garbage, draw calls, bodies and growing tables while waves of enemies spawn and die; per-function profile | Hunting the slowdown after fights (backlog B-015) |

`leak` runs in a live session with god mode on, spawning four gunners every 20 s and
quitting after about 260 s. For economy-wide checks, the `threshold-economy-check`
skill and `love . --econmodel` are quicker.

A new probe is a file here returning `function(game)`. Use
`require('tools.probes.hours')(default)` for its duration, and add a row above.

- `outposts`: per outpost station, NPCs homed there, docked visits and fuel stops over the run.
- `station_guns`: every station's manned guns and their damage per second, highest first (`src/station_arms.lua`).
