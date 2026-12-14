# Status: built and to build

The one page for "where are we". Other docs in `docs/` describe how a built
system works. This page only says what exists and what's next. Keep it short:
when something ships, move its line from the backlog to **Built** and link
the doc or source file that explains it.

Last checked against `main`: 2026-12-08.

## Built

### Flight, combat and ships
- Box2D flight with drag, side thrusters and turn response (`src/ship.lua`).
- Guns, artillery, lasers, missiles, torpedoes and drone launchers (`data/items.lua`, `src/weapons.lua`).
- 37 hulls (`data/ships/`), including drones and the cargo pod. Slot-matched modules (`data/modules.lua`).
- Wrecks you can loot or drill for steel, and parts you can shoot off.
- Death: you wake as a clone at the last station you docked at for a flat `T.cloneFee` (credits can go negative). You keep everything you own; the ship's hold and surviving modules stay in its wreck for you to recover. It's marked YOUR WRECK on the local map, and salvage crews leave it alone for `T.wreckClaimTime` (pirates don't), online and offline (`src/offline_loot.lua`). You wake in a ship you have parked there, or in a free Clone Shuttle (`data/ships/clone_shuttle.lua`) if you have none (`Game:respawn`, `src/world.lua`).
- Patch kits as field repair (`src/item_use.lua`), with Q as the hotkey.

### World
- Planets, moons and moon gates on an orbital clock (`src/fields.lua`, `src/transit.lua`).
- Cyclers between planets ([cyclers.md](world/cyclers.md)): loops and schedule, passes through system space, boarding by matching speed, the ride, the departures board, and NPCs booking berths, merging onto passes and riding offline and online. Every quest site sits out in its planet's system space.
- System space for every planet ([open-space.md](world/open-space.md)): every planet, Ceres and Providence sit with their moons as bubbles in one open space, their maps stretched 1.6× wider with the same rock counts, with no walls, moon gates or edge brake. Flying out of or into a map is a seamless handoff with a fading place name, the moons turn round their planet together as a rigid wheel, nav buoys chain the planet to each moon and neighbouring moons to each other, and the system map (M) shows the whole system with every NPC. There are no gates: NPC moon traffic flies the buoy chains (in sight, crossing into and out of the maps; a timer of the same length offline), and moons with no chain between them are reached by way of the planet. Saturn's rings follow the real ones: C, B and A in its map, then the F, G and wide E ring (thickest on Enceladus's orbit) out in the system, streamed in cells of real rock under a noise-drawn ice band, with cleared corridors for the chains. Ceres and Providence sit in a stretch of belt, rock right across their spaces with their quarries as bubbles out in it and the buoy chains cleared through. Wildcat hideouts are per-site maps at a random spot out past the outermost moon, made when the site opens and gone when it closes, on no chart and flown to; crews raid the planet and its moons. Cartel grids keep their gates and lanes.
- Cartel grids: Milliways, the Shoals, Cordelia and Antichthon, charted and open (`docs/world/cartel.md`), Cordelia Drift and Milliways as bubbles in Uranus's and Pluto's system spaces. The dark-grid system (`src/dark.lua`) is kept but no grid uses it now.
- Instanced sites with acceleration gates (`data/sites.lua`, `src/sites.lua`).
- Wildcat sites ([wildcats.md](world/wildcats.md)): sites open on their own near planets with traffic, crewed by wildcats that raid that planet and pile what they steal on the site's hoard. Losses there get a bounty posted, paid per wildcat to whoever lands the last hit; bounty hunters clear sites offline, and you can warp in on their fight.
- Satellites burn fuel over time; NPC haulers (or the player) take refuel and launch jobs, and the fuel is station-keeping: a fuelled satellite (or hub) holds its altitude and place on the orbit (hubs beside a trade buoy) and recovers from bumps, while a dry one drops to low power, drifts, and its orbit decays until it burns up about 30 minutes later, which posts the replacement launch job (`src/satellites.lua`, `src/sat_jobs.lua`).
- Your own satellites: buy a satellite package (12,000 cr, at the logistics stations) and use it in orbit to put up a relay satellite of your own. You need Friendly standing with the planet's faction (unclaimed space needs none), and up to 3 can be up at once. While it's fuelled it earns 2,400 cr/h. You pay the 900 cr fee when a hauler refuels it, and if it's neglected it comes down and is gone (`Sat.deploy`, `Sat.earn` in `src/satellites.lua`).
- Forward bases out in system space: a forward base kit works out in a planet's system space as well as in orbit. Out there the base is a travel-graph node of its own that follows it when towed, so hulls, goods and refuels can be ordered out to it and NPC haulers fly there. The Manage tab at your forward bases has the same Ship deliveries pane as a station's (the Moorings tab no longer has its own order list). Buy orders go out to a forward base too: the hauler flies out from the base's node, holds on its berth and the goods go into the base's locker (`fobLeg` in `src/transport.lua`). Order screens show a rough delivery estimate (`Transport.eta`). It must be put up `T.fobSpaceClear` clear of the planet's map, every moon's or hideout's map and the buoy chains. A dry one drifts instead of deorbiting. You can have `T.fobSpaceCap` (2) out in the space on top of the 2 in orbit. In orbit inside a map, a base keeps `T.fobStationClear` from every station (`Sat.badSpaceSpot`, `Sat.badOrbit` in `src/satellites.lua`). A low base burns a deuterium canister from its own locker before it posts a refuel job (`Sat.selfRefuel`), so you can keep one stocked. Ships flying out to a base past the planet's map are woken in the system space there, and cross back into the map on the way in (`A.pastEdge`, `baseCrossing` in `src/alife_game.lua`). If a base is lost, any ship left at its node goes back to the planet's trade station. Routes never pass through a base's node on the way somewhere else. NPCs put about half their bases out in the system space (`T.npcBaseSpaceShare`, at most `T.npcBaseSpaceCap` per space, `A.spaceBaseSpot` in `src/npc_assets.lua`).
- Market stalls: rent a stall in any station market (Friendly standing, 150 cr/h), stock it from your hold with anything, and pick one price tag (Cheap, Fair or Premium). NPCs shop it once per docking (`src/npc_shopping.lua`): needs (fuel, ammo, flares) when it's Cheap or the house shelf is out, module upgrades through the refit check, and a few wants by temperament. Unpaid rent closes it and moves the stock to your storage there (`src/stalls.lua`; the station screen's Manage tab, `src/ui/stall.lua`, also shows your standing there, ships and storage there, and your satellites).
- Buy orders: on the Manage tab's Buy orders pane, order any good some station has spare, delivered into your storage or onto your stall there. You pay list price plus the freight quote up front; the order goes on the freight board as an ordinary stocked transport job from the nearest station with enough, NPC haulers carry it, and a part load reposts the rest. Cancel refunds what's left while no hauler has it; goods that don't fit your storage are refunded (`src/buy_orders.lua`, settled in `src/transport.lua`).
- Cargo origins (`src/cargo_tags.lua`): stacks of one item always merge and count their stolen and contracted units and who made them; clean units are spent first, a market buys only the units it will take and sends the rest back to your hold, and the mouseover lists each part. Goods from the cartel's stations carry no mark.
- Persistence for named areas: wrecks, containers and loose cargo (`src/persistence.lua`, `src/loose.lua`).
- Saves of the whole universe (`src/world.lua` `Game:saveState`).

### Stations and the player economy
- Markets and Quartermaster storefronts (`data/markets.lua`, `src/market.lua`).
- Hangars, berths and ship hauling (`src/berths.lua`).
- Dealers, used lots and new-ship deliveries ([used-ships.md](npc/used-ships.md)).
- Freight, passenger and ship delivery contracts on the shared board ([player-contracts.md](player/player-contracts.md)); mining, salvage and patrol stay NPC duties by design.
- Station jobs: rescues, satellite and site jobs, ore contracts (`src/quests.lua`).
- Reputation: standing per faction, heat per node and goodwill per NPC (`src/reputation.lua`).
- Station stakes (B-065; the Ownership pane in a station's Manage tab): a station whose account runs low offers a stake (10% by default) for a large sum that pays into its account; quests can put up their own offers (`Stakes.offer`). Strategic stations (any industry, or homes: `Stakes.strategic`) sell at most 49% and cost more; a station with neither, like a freeport, can be bought outright (`Stakes.ownsAll`). Cyclers and faction-run depots never sell. Perks scale with the stake: your stall rent there drops by your share, your share of the station's interior hangar cells and of its outside berths is rent-free, and a daily dividend of your share from the station's real gains (`src/stakes.lua`).
- Quartermasters and full markets (`src/station_services.lua`): every station's Market tab has its Quartermaster, which sells and buys only fuel, provisions, repair supplies, its own catalogue and the goods its industry makes or uses. Munitions sit in a separate Armory storefront: a full one at full markets and munitions makers, a small one where a station's own catalogue lists some, none elsewhere (44 of 72 stations have one). A full market (buys anything, extra storefronts, stall rental) is only at stations with homes, logistics hubs and the freeports (`fullMarket = true` in `src/world_layout.lua`). Stalls rented before this at other stations keep running.

### Simulated economy
- Real station stock, prices and shortages (`src/economy.lua`, `src/stockpile.lua`).
- Industry chains with adaptive output ([industry.md](industry/industry.md)).
- Mining against finite resources ([mining-production.md](industry/mining-production.md)).
- Belt rock: only some carries iron (rust-toned), gold cores are hidden until cut, and a Deep Scanner outlines them. Drill chunks are small and gold-free. Stations pay full price for what they want and 50 to 30% for goods they have no use for; the cargo screen shows the share ([mining-production.md](industry/mining-production.md)).
- Ammunition, electronics and fuel supply ([ammunition-economy.md](industry/ammunition-economy.md), [electronics-economy.md](industry/electronics-economy.md), [fuel and canisters](industry/industry.md#fuel-and-canisters)).
- Merchant houses and fences that sell what raiders bring in (`src/merchants.lua`, `src/dark.lua`).
- Module factories by faction, with heavy metals, coils and ceramics for engines and reactors. Utility pods still restock on a timer.
- Supply chain: major and minor suppliers per good at about 50 / 30 / 20, surface industry on the logistics hubs, signature inputs per module line ([industry.md](industry/industry.md#supply-chain-layout)).
- Ship makers in one table (`data/manufacturers.lua`, overview in [manufacturers.md](manufacturers.md)): yards, dealer lineups, assembly recipes and police fleets are derived from it.
- Ships built on steel, titanium or composite frames, made by different powers, so one shortage stalls only some yards ([industry.md](industry/industry.md#frame-materials)).
- One price-driven economy: every good's price floats with local stock, makers make what they sell, and freight goes wherever the spread pays; logistics hubs anchor their system's prices. The Brand's freeports warehouse contraband (`T.depotStock`); white hubs never stock it (`src/economy.lua` isDepot).
- Soak log per-station output and use, and report views for supply splits, use, lanes, balance, prices, the economy model and several-seed comparisons (`tools/soaklog/report.py`, [economy-model.md](economy/economy-model.md)).

### A-Life (NPCs)
- One shared NPC loop for every job: travel, arrive, stay, decide (`src/npc.lua`).
- Crews (B-071): miners and bounty hunters can form crews under the generic squads (`src/squads.lua`). Crews form organically: an ambitious captain (ambition at least `T.crewFounderAmbition`) with `T.crewFounderCredits` founds one, and captains who rolled as crew-minded against their independence trait sign on with the best-paying crew in their system whose boss can afford them; loners never join. The boss takes jobs off the board and members take the same job at the same place (another mine job at the boss's drill site), or fly with the boss as escorts where there is only the one job (a site bounty). The boss pays an hourly wage, settled hour by hour over long offline steps, and takes a cut of members' ore pay. Loyalty rises while paid and falls while unpaid or while another crew pays clearly better; at zero a member quits, and a low-loyalty member is poached. A boss alone with no money gives the crew up. `love . --probe crews` reports how many form.
- Runtime station owners (B-083): `Rep.setOwner(u, node, faction)` moves a station to another faction or leaves it unowned; the override is saved in `u.stationOwners` and wins in `Rep.ofNode`, which emits `station_owner_changed`. Nothing calls it yet; quests and sales will.
- Hires (B-064): `Squads.hire`/`dismiss` put an NPC in the player's squad under the same wage and loyalty rules, paid from your credits; hires follow your dock or nearest buoy. You hire and release them by hailing.
- Hailing NPCs (first pass of B-068): C with no hail waiting calls the A-Life ship by the cursor (else the nearest). No small talk: captains tell facts from the simulation, best first and each once (their own job, cargo and prices; wildcat crews in this system; police heat and faction feeling about you; now and then a story the papers ran here), and a fact with a place can be marked on the nav strip. Business signs them on or releases them (`src/npc_chat.lua`, `src/dialogs/chat.lua`, wording in `data/chat.lua`). The comms window is a wide panel above the hotbar with a scrolling log; keys 1-9 pick answers while it is open (`src/ui/comms.lua`). A hailed captain holds its job and keeps station on you for the call (`src/ai.lua`), and one that is fighting or docking answers briefly and carries on. Docked, the station's Captains tab (`src/ui/captains.lua`) lists the captains docked there; picking one shows its profile (ship, work, hold, home, what it thinks of you) and Talk opens the same conversation in the tab: a first step toward the bar (B-027).
- Miners leave dry drills for other work; ambitious ones prospect Ceres's belt and Providence (`src/quarry.lua`), selling where ore is wanted. `love . --probe miners` reports their time and pay ([mining-production.md](industry/mining-production.md)).
- Work comes from the shared `Tasks` board, chosen by preference profile: freight, mining, salvage, patrol and raid ([npc-actions.md](npc/npc-actions.md), [alife-design.md](npc/alife-design.md)).
- Fights between offline ships are rolled, they leave wreck records, and records keep a `fight_log` (`src/encounters.lua`, `src/simulation_history.lua`).
- Population targets come from demand (`src/arbiter.lua`, [freight-capacity.md](economy/freight-capacity.md)).
- The director keeps station stock caught up to the clock (`src/director.lua`).
- NPCs dock along routes planned round each station's real shape (`src/dock_route.lua`): A* over an occupancy grid, pulled taut, ending on a clear last straight to the door or berth. Berth traffic doesn't wait in the runway's line. `tests/dock_routes.lua` checks every berth has a way in (fast suite) and that ships reach Providence and Ring loop 2 from all round (`love . --dockroutes`).
- No ship gets trapped in a drill chunk (B-088): a chunk only comes into the map where its outline clears every hull's real fixtures, a ship waking from offline is stepped clear of rocks and ships whatever it was doing (not only mid-trip), and a live chunk found inside a ship is lifted out beside it every mining scan (`Mining.unstickChunks`). `love . --probe chunks` measures it.

### Tools
- Debug panel (F1), A-Life inspector, item spawner, F8 performance dump.
- In-game editor, including the ship builder and icon editor (`src/editor/`).
- Fast test suite (`tests/fast.lua`), tuning probes (`tools/probes/`), and a live smoke test over the bridge (`tools/smoke/live_smoke.py`).
- MCP debug bridge (`--bridge`): Claude can query, step, screenshot and run Lua in the live game ([tools/mcp-bridge.md](tools/mcp-bridge.md)).

### Other built pieces
- Hotbar on keys 1 to 0 (`src/hotbar.lua`); usable utility modules with a `feed` item (`src/item_use.lua`), such as the Armor Repairer.
- A shared UI kit (`src/ui/kit.lua`).
- Main menu (`src/ui/mainmenu.lua`): the THRESHOLD title over Continue, New Game, Load Game, Settings and Quit; picking a game runs the intro zoom. Save slots (autosave, quick save, slots 1 to 3) are listed with their times; the pause menu saves to and loads from them. A backdrop of rocks and satellites orbiting a planetoid (`src/ui/menu_scene.lua`, decoration only). Settings (fullscreen, VSync, HUD help) live in `settings.lua` in the save folder (`src/settings.lua`). Menu lists are shared in `src/ui/menu_list.lua`.
- Pirates and wildcats who rob a ship where a station keeps the law are wanted there and carry a bounty (`src/pirate_bounty.lua`).
- Station grudges read the saved aggression ring, so they survive saves and match offscreen fights.
- `Save.upgrade` refuses older saves; saved facility state for a facility that moved or changed is dropped on load (`I.prune`).

## To build

Everything not built yet (approved work, designs, ideas and known bugs) is in [backlog.md](backlog.md).
