# Backlog

What isn't built yet. Ids are permanent (`B-012`); never reuse one. When an
item ships, delete it here and add one line under **Built** in `status.md`.
Missing art, names and mission content are expected and not tracked.

## Goal

Finish the core game loop before anything else: the player and the NPCs doing
the same work on one board, in a simulation that holds together over a long
session. Work the sections below in order; don't start "Later" items ahead of
"Now".

The direction these lead to, the order of the later phases, the rules
today's code should keep so it doesn't block them, and the open design
questions are in [roadmap.md](roadmap.md).

## Now: the core loop

- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.
- **B-010** Combat contracts on the board for the player.
- **B-004** Task generation layers (simulation, economy, director) and a picker that rotates between them. Only the station-job generators exist ([alife-design.md](npc/alife-design.md#task-generation)).
- **B-005** The director's attention nudge: steer offline events toward the player when things have been quiet.
- **B-063** Cycler polish pass: a focused pass on how riding a cycler feels and reads in play (boarding, the ride, the departures board). Separate from life aboard (B-032).

## Economy balance

Symptoms from soaks. Pick one up only with a specific proposed change, or when it shows as a real problem in play.

- **B-021** NPC trade runs get rejected: most aged runs are dropped because the target is already stocked (519 per board refresh on a 12-hour seed 1 soak). Start there.
- **B-022** NPC haulers go broke: most runs carry about 6 m3 (4% of the bay), so fuel costs more than freight pays. Bigger loads or multi-stop runs are the next lever. Miners also go broke late in long runs.
- **B-024** Missile trades lose money; Olympus (Jupiter)'s hydrogen skimmer (`station:jupiter_1`) is pinned at 4; empty-canister trade margins are around 7k. Verify each before fixing.
- **B-045** Hull frames: re-check in a soak now that frames come in three materials ([industry.md](industry/industry.md#frame-materials)). Before that, the Wayfarer yard at Angelmaschinenwerft Atelier (Venus) waited on frames 91% of a 12-hour soak.
- **B-048** Steel, water, silicon and heavy metals pile up slowly (a plant never runs below `E.scaleMin`); many ammunition and drug orders sit undelivered (the report's `starved` view). Recapture `data/economy_baseline.lua` (`love . --econcapture`) after the pass.
- **B-061** Drug prices sit near twice list everywhere: the Brand's drugs only reach Estates and Diwan systems by smuggling, so their hubs stay short (`C.shape` in `src/markets.lua`). Decide whether that is the intended contraband premium.

## Later

Content and flavour, once the core loop holds.

- **B-033** Travel between planets without cyclers (boosters on the old planet lanes). The lane code is kept for it, unused (`src/transit_lane.lua`, `src/transit_drivers.lua`); nothing launches onto a planet lane now.
- **B-032** Cyclers: life aboard (markets, bars, jobs), hull collisions, speed tuning ([cyclers.md](world/cyclers.md)).
- **B-034** Per-faction berth rent, so Jove charges more and impounds sooner. The design is in the project's `notes/designs/berth-rent.md`.
- **B-019** Police raids on stations with heavy drug use ([drug-crises.md](world/drug-crises.md)).
- **B-006** The cartel (the Brand) as a full faction: its hulls, contraband heat and dependency ([cartel.md](world/cartel.md)).
- **B-027** Things to do while docked: a bar with the NPCs docked there, rumours, dialogue. Options in the project's `notes/designs/docked-interactions.md`.
- **B-050** A signature mechanic per power: Jove has berth arrears (B-034), the Brand debt bondage (B-049); the Estates, Zhuhai and the Diwan need one. Related ideas: B-049 Brand debt bondage, B-053 the Concern as war profiteer, B-054 debt between powers, B-055 the Providence commission ([lore.md](world/lore.md)).
- **B-064** Talk cards and NPC memory of the player: who you helped, robbed or undercut, read from the event stream (after B-027).
- **B-065** Hired ships: the player's own A-Life records working the shared board, paying rent, fuel and wages like any NPC.
- **B-066** Player-owned production: a leased works or module line feeding the real supply chain (shape is open question 5 in the roadmap).
- **B-067** Loans and debt between accounts (player, NPCs, factions); needed by B-049, B-054 and B-055.
- **B-068** Write the Economics section of each faction in [lore.md](world/lore.md) (needs, trade partners, how it pays for itself) before the signature mechanics.
- Unplanned ideas: B-008 capital ships as stations, B-009 rescaling ship size classes, B-013 a wider editor pass.
