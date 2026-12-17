# Backlog

What isn't built yet. Ids are permanent (`B-012`); never reuse one. When an
item ships, delete it here and add one line under **Built** in `status.md`.
Missing art, names and mission content are expected and not tracked.

## Goal

The core loop (the player and the NPCs doing the same work on one board, in a
simulation that holds together over a long session) is in place. Now follow
**Direction** below: ownership first, quests and dialogue last. Work on one
**Now** item at a time; bugs and balance items are picked up when they show in
play, not as the plan. New ids take the next free number after the highest one
used anywhere in this file (B-087 now), checked against `main` just before merging.

## Now: ownership

One direction at a time. The core loop holds well enough to build on, so the
focus is the ownership climb (build order under **Direction**). Much of the
backend exists; what's missing is what owning lets you do, and a way to hire.

- **B-086** NPC buy orders, and munitions not stocked everywhere. The Armory storefront (`src/stockpile.lua`) is a stopgap and not the intended design: NPCs should place buy orders like the player (`src/buy_orders.lua`) to get ammo delivered to their base, so stations don't all stock every kind. The open problem is a gameplay inconsistency between what the player and NPCs can buy where. Comes back after the NPC pathing fixes.
- **B-085** Minor stations: 28 outposts are built (station review, `docs/world/station-roles.md`). Left: outposts that are uncharted until heard of (Hollows Breakers (The Hollows, Mercury space), Okafor Laboratory (Okafor's rock, Ceres space), The Back Porch (Antichthon space), Raziel (Saturn space), No Quarter (Uranus space)); NPC refuel stops at outposts in route planning; wildcats raiding fringe outposts; population seeding NPC homes there; a soak counting visits per outpost.
- **B-090** Luxury demand: thriving stations with happy residents buy luxuries. Exotic plants (Ishtar Watch, Venus space) exist as an item and an idle profit plant (`greenhouse`) that grows only for a bid, so nothing buys them yet.
- **B-091** Research projects at the labs: repeatable questlines of research assignments (samples, field data from a lent prototype, things that cross an ethical line) with rewards, per the station-roles plan. The labs exist (role research) with plain markets only.
- **B-092** Salvage yards that break wrecks, hulls and scrap into materials and sell cheap used parts. Today the breakers (Hollows Breakers, Graveyard Breakers, Rag and Bone, Spur Salvage) buy and sell like any market.
- **B-089** Mining out in system space: drill sites are travel-graph nodes inside a map (`area/drill/N`, `Fields.miningSources`), so any mining placed out in the open space (rings, belts) can't be routed to the same way. Use dynamic nodes in the planet's area, like forward bases out in the space (`Fields.setBaseNodes`), instead of special zones.
- **B-084** What each station can make: a per-station list of the industry it's able to run, from its design and body (a smelter can't become a farm). Today facilities are fixed per station and there's no such list. Needed before B-065's last step.
- **B-065** Setting a station's industry: once you own a whole station (`Stakes.ownsAll`), choose what it runs from its B-084 list. Only stations with no industry and no homes sell outright (freeports today; more with B-085).

## Bugs

Fix when they show in play; they don't set the direction.

- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.
- **B-096** Ships at burner speed in clear space don't steer round loose rock in time. In `love . --spacerocktest` with `CROWD=12 --seed 3`, one ship leaving Providence (Providence) died 10 s out, 12 km from the station and nowhere near the belt (terrain cover 0): its leg ran at the record's pace times the catch-up (`SF.pace`, up to 1.6x, about 2200 px/s), a 31 px loose rock (`T.spaceDebris`) streamed in 4.7 km ahead, `Nav.steer` reported no danger until 1.5 km, flickered back to clear, and only swerved at 350 px. One hit of 190 killed it. Caution (`navCaution`) plays no part: it only weighs belt boulders when the route is chosen. Look at the steering horizon against small rock at that speed, and whether the catch-up pace should stay under the hull's cruise outside the mesh's rock.
- **B-097** `love . --dockroutes` fails on some seeds: with `--seed 2`, npc/dockleave5 turns back twice leaving Providence (Providence). Seed 1 passes. It already failed on seed 2 at the merge of #264 and passed at the merge of #259, so it came in with the way-clock or nav changes between them (B-094, B-095 or #264).
- **B-077** Offline ships waiting their turn in a station's line jump on the map: a leg that ends with the ship still short of its place in line snaps it back to the hold point, and a line place that moves up snaps it forward (`A.trackPoint`, `Q.holdPoint`). Seen at Ceres Dock (Ceres) when a cycler drops a wave of ships at once.

## Economy balance

Symptoms from soaks. Pick one up only with a specific proposed change, or when it shows as a real problem in play. Run the `threshold-economy-check` skill before and after.

Trade and freight:
- **B-021** NPC trade runs get rejected: most aged runs are dropped because the target is already stocked (519 per board refresh on a 12-hour seed 1 soak). Start there.
- **B-022** NPC haulers go broke: most runs carry about 6 m3 (4% of the bay), so fuel costs more than freight pays. Bigger loads or multi-stop runs are the next lever. Miners also go broke late in long runs.
- **B-024** Missile trades lose money; Olympus (Jupiter)'s hydrogen skimmer (`station:jupiter_1`) is pinned at 4; empty-canister trade margins are around 7k. Verify each before fixing.
- **B-079** Show the player which stations want a good they're carrying (the market only shows when the docked one pays a dump price).

Mining and production:
- **B-080** Early-game miner pay: in the first two hours of a fresh world most miners earn nothing until drills and depots get going.
- **B-045** Hull frames: re-check in a soak now that frames come in three materials ([industry.md](industry/industry.md#frame-materials)). Before that, the Wayfarer yard at Angelmaschinenwerft Atelier (Venus) waited on frames 91% of a 12-hour soak.
- **B-048** Steel, water, silicon and heavy metals pile up slowly (a plant never runs below `E.scaleMin`); many ammunition and drug orders sit undelivered (the report's `starved` view). Recapture `data/economy_baseline.lua` (`love . --econcapture`) after the pass.

Passengers and population:
- **B-082** Climate holds on more ships: only about 17 of some 380 NPCs have climate seats, so passenger contracts between planets often expire unclaimed. Retune once more hulls or fits carry climate space; re-run `love . --probe passengers` after.
- **B-081** Station population as a wider input: a residential station's `population` (today only its passenger demand) could also drive industrial production, food and drug consumption, and other mechanics ([passengers.md](npc/passengers.md)).

Contraband:
- **B-061** Drug prices sit near twice list everywhere: the Brand's drugs only reach Estates and Diwan systems by smuggling, so their hubs stay short (`C.shape` in `src/markets.lua`). Decide whether that is the intended contraband premium.

## Direction

Where the game is going after the core loop, in the owner's order. Build the
foundations with these in mind, so later work doesn't have to undo them.

1. **Ownership: the small-business climb.** The player grows from one ship into a
   business: hired NPC wingmen, satellites, shares in stations and whole stations,
   and property. This comes before quests, because quests will hand out and take
   away the things owned here.
2. **World state that quests can change.** Territory stays defined (each power
   keeps its systems), but major quest outcomes change the world state, and some
   minor stations can change hands after quest events. Ownership records must
   allow a station's owner to change at runtime.
3. **Hails, dialogue and quests, last.** Hail and talk to any NPC one to one,
   with news, comms and quests tied together. Most minor quests are procedurally
   generated from templates; a larger plot runs through every faction. This is the
   last step because it tells its stories with the systems above, so it should not
   start on half-built ones.

### Ownership (comes first)

Build order. Each step is playable on its own and stands on the one before.
Much of the groundwork exists: generic squads (`src/squads.lua`, police only),
rented market stalls (`src/stalls.lua`), berth rent with impounding
(`src/berth_rent.lua`, which already treats the landlord as a field), and
player-owned forward-base satellites (`src/satellites.lua`, `owner = "player"`).

1. **Runtime station owners (B-083).** Done (see status).
2. **Crews, quitting and poaching (B-071).** Done (see status).
3. **Death costs.** Done: you wake as a clone (see status).
4. **Hire NPCs (B-064).** Done (see status).
5. **Part ownership (B-065).** Stakes, their pane and the 49% cap on
   strategic stations are done; setting industry on a station you own outright
   waits on B-084.
6. **Whole stations (B-066)**, then **real estate (B-067)**.
7. **Running costs (B-072)**, last: tune rent, storage and fuel against the
   income sources above once they all exist, not before.

- **B-066** Whole-station ownership. Bought outright, or won through a quest chain (some stations only that way).
- **B-067** Real estate, commercial and residential. Includes a home where you can admire your ship collection, in the style of Test Drive Unlimited's houses.

- **B-072** Money sinks to offset dividends and other passive income. The player's running costs (storage, fuel, berth rent) should be large enough that steady income is a necessity, not a bonus.
- **B-075** Medical facilities as a station service. Register a clone at a station that has one and wake there instead of at home (today you always wake at the last station you docked at). Room to grow: fee tiers, faction-run clinics, insurance.
- **B-076** Revisit the clone fee. It's a flat `T.cloneFee` for now; consider scaling it with net worth once the economy is balanced, alongside what hires lose when you die (`T.hireDeathLoyalty`).

### Quests and dialogue (comes last)

- **B-004** Task generation layers (simulation, economy, director) and a picker that rotates between them. Only the station-job generators exist ([alife-design.md](npc/alife-design.md#task-generation)). Waits on ownership: quests need owned things, hires and NPC memory to act on.
- **B-005** The director's attention nudge: steer offline events toward the player when things have been quiet. Waits with B-004.

- **B-074** NPC memory of the player. Started: each captain keeps a log of what passed between you (see status). Left: more kinds (deals, tips, squadmates you killed), and word spreading to its crew, home regulars and faction.

- **B-068** Hail and talk to NPCs one to one. The first pass is built (see status); left: quest givers through `Comms.extend`, lines that read NPC memory (B-074), and more pools per faction.
- **B-069** Templated, procedurally generated minor quests, drawing on the job board, news and world state.
- **B-070** A questline for each major faction, whose major outcomes change world state and can move minor stations between owners. Each explores the game's theme, what is the threshold for violating your own ethics, in five stages:
  1. *The principle.* The player meets the faction's values through its people and institutions. There is something genuinely admirable there.
  2. *The predicament.* The questgiver faces a real problem their own principles don't seem able to resolve, not an excuse invented to justify misconduct.
  3. *The threshold.* The questgiver chooses a solution that violates one of those principles. They don't necessarily hide it, and may explain exactly why they think it's necessary.
  4. *The tempest.* The player helps carry out the decision, perhaps without first understanding its implications. As it develops, the moral cost gets harder to ignore.
  5. *The resolution.* The player sees what the decision achieved, what it cost and what alternatives there were. The questgiver's position is revealed in full, and the game delivers no verdict.

## Later

Content and flavour, after ownership.

- **B-010** Combat contracts on the board for the player.
- **B-063** Cycler polish pass: how riding a cycler feels and reads in play (boarding, the ride, the departures board). Separate from life aboard (B-032).
- **B-033** Travel between planets without cyclers (boosters on the old planet lanes). The lane code is kept for it, unused (`src/transit_lane.lua`, `src/transit_drivers.lua`); nothing launches onto a planet lane now.
- **B-032** Cyclers: life aboard (markets, bars, jobs), hull collisions, speed tuning ([cyclers.md](world/cyclers.md)).
- **B-034** Per-faction berth rent, so Jove charges more and impounds sooner. The design is in the project's `notes/designs/berth-rent.md`.
- **B-019** Police raids on stations with heavy drug use ([drug-crises.md](world/drug-crises.md)).
- **B-006** The cartel (the Brand) as a full faction: its hulls, contraband heat and dependency ([cartel.md](world/cartel.md)).
- **B-027** Things to do while docked: a bar with the NPCs docked there, rumours, dialogue. The Captains tab (see status) lists who's docked and talks to them; the bar would add a place, regulars and things to do there. Options in the project's `notes/designs/docked-interactions.md`.
- **B-050** A signature mechanic per power: Jove has berth arrears (B-034), the Brand debt bondage (B-049); the Estates, Zhuhai and the Diwan need one. Related ideas: B-049 Brand debt bondage, B-053 the Concern as war profiteer, B-054 debt between powers, B-055 the Providence commission ([lore.md](world/lore.md)).
- **B-095** Nav searches off the sim step: mesh rebuilds are now spread over steps, but a search (up to about 6 ms) still runs inline when a leg starts. The header of `src/space_nav.lua` says it's plain Lua so the route worker (`src/worker.lua`) can run it, but nothing sends it there yet.
- **B-093** The system-space nav rework, stages 4 to 6: the travel graph asking the mesh for system-space legs (deleting the old chain geometry), jobs out in the rock as temporary nodes, and hires routing on it ([space-nav.md](world/space-nav.md)).
- Unplanned ideas: B-008 capital ships as stations, B-009 rescaling ship size classes, B-013 a wider editor pass.
