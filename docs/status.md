# Status: built and to build

The one page for "where are we". Other docs in `docs/` describe how a built
system works. This page only says what exists and what's next. Keep it short:
when something ships, move its line from the backlog to **Built** and link
the doc or source file that explains it.

Last checked against `main`: 2026-11-25.

## Built

### Flight, combat and ships
- Box2D flight with drag, side thrusters and turn response (`src/ship.lua`).
- Guns, artillery, lasers, missiles, torpedoes and drone launchers (`data/items.lua`, `src/weapons.lua`).
- 36 hulls (`data/ships/`), including drones and the cargo pod. Slot-matched modules (`data/modules.lua`).
- Wrecks you can loot or drill for steel, and parts you can shoot off.
- Patch kits as field repair (`src/item_use.lua`), with Q as the hotkey.

### World
- Planets, moons and moon gates on an orbital clock (`src/fields.lua`, `src/transit.lua`).
- Cyclers between planets ([cyclers.md](world/cyclers.md)): loops and schedule, passes through system space, boarding by matching speed, the ride, the departures board, and NPCs booking berths, merging onto passes and riding offline and online. They replaced the planet mass drivers, the orrery and fares; the planet lane code is kept, unused (B-033). Every quest site sits out in its planet's system space.
- System space for every planet ([open-space.md](world/open-space.md)): every planet, Ceres and Providence sit with their moons as bubbles in one open space, their maps stretched 1.6× wider with the same rock counts, with no walls, moon gates or edge brake. Flying out of or into a map is a seamless handoff with a fading place name, the moons turn round their planet together as a rigid wheel, nav buoys chain the planet to each moon and neighbouring moons to each other, and the system map (M) shows the whole system with every NPC. There are no gates: NPC moon traffic flies the buoy chains (in sight, crossing into and out of the maps; a timer of the same length offline), and moons with no chain between them are reached by way of the planet. Saturn's rings follow the real ones: C, B and A in its map, then the F, G and wide E ring (thickest on Enceladus's orbit) out in the system, streamed in cells of real rock under a noise-drawn ice band, with cleared corridors for the chains. Ceres and Providence sit in a stretch of belt, rock right across their spaces with their quarries as bubbles out in it and the buoy chains cleared through. Wildcat hideouts are per-site maps at a random spot out past the outermost moon, made when the site opens and gone when it closes, on no chart and flown to; crews raid the planet and its moons. Cartel grids keep their gates and lanes.
- Cartel grids: Milliways, the Shoals, Cordelia and Antichthon, charted and open (`docs/world/cartel.md`), Cordelia Drift and Milliways as bubbles in Uranus's and Pluto's system spaces. The dark-grid system (`src/dark.lua`) is kept but no grid uses it now.
- Instanced sites with acceleration gates (`data/sites.lua`, `src/sites.lua`).
- Wildcat sites ([wildcats.md](world/wildcats.md)): sites open on their own near planets with traffic, crewed by wildcats that raid that planet and pile what they steal on the site's hoard. Losses there get a bounty posted, paid per wildcat to whoever lands the last hit; bounty hunters clear sites offline, and you can warp in on their fight.
- Satellites burn fuel over time; NPC haulers (or the player) take refuel and launch jobs, and the fuel is station-keeping: a fuelled satellite (or hub) holds its altitude and place on the orbit (hubs beside a trade buoy) and recovers from bumps, while a dry one drops to low power, drifts, and its orbit decays until it burns up about 30 minutes later, which posts the replacement launch job (`src/satellites.lua`, `src/sat_jobs.lua`).
- Your own satellites: buy a satellite package (12,000 cr, at the logistics stations) and use it in orbit to put up a relay satellite of your own. You need Friendly standing with the planet's faction (unclaimed space needs none), and up to 3 can be up at once. While it's fuelled it earns 2,400 cr/h. You pay the 900 cr fee when a hauler refuels it, and if it's neglected it comes down and is gone (`Sat.deploy`, `Sat.earn` in `src/satellites.lua`).
- Market stalls: rent a stall in any station market (Friendly standing, 150 cr/h), stock it from your hold with anything, and pick one price tag (Cheap, Fair or Premium). NPCs shop it once per docking (`src/npc_shopping.lua`): needs (fuel, ammo, flares) when it's Cheap or the house shelf is out, module upgrades through the refit check, and a few wants by temperament. Unpaid rent closes it and moves the stock to your storage there (`src/stalls.lua`; the station screen's Manage tab, `src/ui/stall.lua`, also shows your standing there, ships and storage there, and your satellites).
- Buy orders: on the Manage tab's Buy orders pane, order any good some station has spare, delivered into your storage or onto your stall there. You pay list price plus the freight quote up front; the order goes on the freight board as an ordinary stocked transport job from the nearest station with enough, NPC haulers carry it, and a part load reposts the rest. Cancel refunds what's left while no hauler has it; goods that don't fit your storage are refunded (`src/buy_orders.lua`, settled in `src/transport.lua`).
- Persistence for named areas: wrecks, containers and loose cargo (`src/persistence.lua`, `src/loose.lua`).
- Saves of the whole universe (`src/world.lua` `Game:saveState`).

### Stations and the player economy
- Markets and Quartermaster storefronts (`data/markets.lua`, `src/market.lua`).
- Hangars, berths and ship hauling (`src/berths.lua`).
- Dealers, used lots and new-ship deliveries ([used-ships.md](npc/used-ships.md)).
- Freight, passenger and ship delivery contracts on the shared board ([player-contracts.md](player/player-contracts.md)); mining, salvage and patrol stay NPC duties by design.
- Station jobs: rescues, satellite and site jobs, ore contracts (`src/quests.lua`).
- Reputation: standing per faction, heat per node and goodwill per NPC (`src/reputation.lua`).

### Simulated economy
- Real station stock, prices and shortages (`src/economy.lua`, `src/stockpile.lua`).
- Industry chains with adaptive output ([industry.md](industry/industry.md), [manufacturing-outputs.md](industry/manufacturing-outputs.md)).
- Mining against finite resources ([mining-production.md](industry/mining-production.md)).
- Ammunition, electronics and fuel supply ([ammunition-economy.md](industry/ammunition-economy.md), [electronics-economy.md](industry/electronics-economy.md), [fuel and canisters](industry/industry.md#fuel-and-canisters)).
- Merchant houses and fences that sell what raiders bring in (`src/merchants.lua`, `src/dark.lua`).
- Module factories by faction, with heavy metals, coils and ceramics for engines and reactors ([manufacturing-outputs.md](industry/manufacturing-outputs.md#ship-modules)). Utility pods still restock on a timer.
- Supply chain rework: hydrocarbons, industrial gases, industrial plastics, siloxanes, composites and actuators; Titan-led nitrogen chemistry with ammonia skimmed at Jupiter and Uranus; surface industry on the logistics hubs; major and minor suppliers at about 50 / 30 / 20; signature inputs per module line; the Ceres split onto Ceres Cracking Works (Ceres quarry, Ceres); checked in 12-hour soaks on four seeds, with a fresh economy baseline ([supply-chain-plan.md](economy/supply-chain-plan.md)).
- One price-driven economy (B-025): every good's price floats with local stock, makers make what they sell, and freight goes wherever the spread pays. The hub-and-customs planner and trunk runs are gone; logistics hubs only anchor their system's prices. The Brand's freeports, Milliways Freeport (Pluto), Shoals Freeport (the Shoals) and Cordelia Freeport (Cordelia Drift, Uranus), warehouse contraband (`T.depotStock`); white hubs never stock it (`src/economy.lua` isDepot).
- Soak log per-station output and use, and report views for supply splits, use, lanes, balance, prices, the economy model and several-seed comparisons (`tools/soaklog/report.py`, [economy-model.md](economy/economy-model.md)).

### A-Life (NPCs)
- One shared NPC loop for every job: travel, arrive, stay, decide (`src/npc.lua`).
- Work comes from the shared `Tasks` board, chosen by preference profile: freight, mining, salvage, patrol and raid ([npc-actions.md](npc/npc-actions.md), [alife-design.md](npc/alife-design.md)).
- Fights between offline ships are rolled, they leave wreck records, and records keep a `fight_log` (`src/encounters.lua`, `src/simulation_history.lua`).
- Population targets come from demand (`src/arbiter.lua`, [freight-capacity.md](economy/freight-capacity.md)).
- The director keeps station stock caught up to the clock (`src/director.lua`).

### Tools
- Debug panel (F1), A-Life inspector, item spawner, F8 performance dump.
- In-game editor, including the icon editor (`src/editor/`).
- Fast test suite, run with `--test` (`tests/fast.lua`), and tuning probes (`tools/probes/`).
- Function keys work with the local map open (B-016); cycler legs are called through `CT.*` in `src/npc_cycler.lua` and game.lua requires only what it uses (B-035).
- The cartel shows as the Brand (Milliways is its freeport), Bowman embargoes it, and the Estates' merchant house is the Venusian Esteem (B-051, B-052, B-056).
- Station grudges read the saved aggression ring, so they survive saves and map changes and match what offscreen fights and dispatch see (B-002).
- A live smoke test over the bridge: fresh world, system space, a lane and a cycler, checking no ship is awake in two maps or stuck mid-trip (`tools/smoke/live_smoke.py`, B-037).
- Old-save guards removed now that `Save.upgrade` refuses older saves, including the dead "bounty owed" tab in the Jobs screen (B-028). What stays handles content that changes under a save of the same version (satellite designs, converted yards).
- Surface industry shown apart: the station's industry view groups it last as "Surface (shipped up from <body>)", and the F1 factory panel tags it `[surface]` (B-044).
- Saved facility state for a facility that moved, was removed or changed its recipes is dropped on load (`I.prune`); notables' works are checked against the layout in the notables test (B-043).
- Big files split (B-036): transit.lua into trips, drivers (`transit_drivers.lua`), the lane (`transit_lane.lua`) and gas giants (`game_giants.lua`); fields.lua's geometry into `fields_space.lua`; render.lua's planets and effects into `render_planets.lua` and `render_effects.lua`; the cargo screen's cards into `ui/cargo_cards.lua`.
- Hotbar on keys 1 to 0 (`src/hotbar.lua`): shown along the bottom of the cargo screen too, where you drag an item or a fitted module onto a key (or hover and press the number); saved per ship. Utility modules can carry a `use` table with a `feed` item (`src/item_use.lua`). First one: the Armor Repairer, burning nanite paste (B-001).
- A shared UI kit (`src/ui/kit.lua`): one hit test, text and button for every screen.
- MCP debug bridge (`--bridge`): Claude can query, step, screenshot and run Lua in the live game (`src/debug_bridge.lua`, `tools/mcp_bridge/`, [tools/mcp-bridge.md](tools/mcp-bridge.md)).

### Ship frame materials (December 2026)
- Hulls are built on steel, titanium or composite frames, each made by different powers, so one shortage no longer stalls every yard ([industry.md](industry/industry.md#frame-materials)). Titanium is extracted at Mercury, Luna and Phobos and refined at Terminator Station (Mercury) and Heaven-Ladder (Mars).
- New: Ezion-Geber (Saturn), the Diwan's frame yard; Red Meridian, a small Triton faction with one patrol, laying composite frames at Triton Logistics (Triton, Neptune).
- Ship builder: frame material, a maker list, and climate hold comfort (resizing the hold no longer drops it). Mirrored parts with a repeated point no longer lose part of their outline. The unused `ramSpeed` hull field is gone.

### Economy pass (December 2026)
- A landed cost counts toward a station's resale floor only up to `T.basisMax` (1.35) times list, so goods passed hub to hub no longer ratchet prices up (hull frames ended a 12-hour soak at 3,077, was 4,037).
- Nanite paste is made at the patch kit lines of Cinder Works (Shoals) and Heaven-Ladder (Mars); the Armor Repairer is built on the Estates utility module line.
- Capacity raised where the economy model found plants over 100%: engines at Brute Industries Shipyard (Mercury), guns at Heaven-Ladder (Mars), farms at Antichthon Gardens (Antichthon) and Valhalla Port (Callisto, Jupiter), ammonia at Olympus (Jupiter), water at Ceres Dock (Ceres), Slag Harbor (Shoals), Pwyll Station and Conamara Station (Europa, Jupiter); also the Brand lab and moss beds at Cinder Works (Shoals).
- Adaptive plants serving unmet demand hold their pace inside a dead band (`T.scaleHoldBand`) instead of flipping each minute.
- A consumer's order lot is at most `T.orderLotTargetMul` times its target, so small targets no longer overshoot and sell back.
- The freight handling fee grows with route length (`T.freightHandlingPerAU`).
- Pirates and wildcats who rob a ship where a station keeps the law are wanted there for `T.pirateWantedHours`; each robbery raises the bounty, and whoever kills them is paid (`src/pirate_bounty.lua`, B-026).

## To build

Everything not built yet (approved work, designs, ideas and known bugs) is in [backlog.md](backlog.md).
