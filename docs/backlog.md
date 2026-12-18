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
used anywhere in this file (B-114 now), checked against `main` just before merging.

## Now: ownership

One direction at a time. The core loop holds well enough to build on, so the
focus is the ownership climb (build order under **Direction**). Much of the
backend exists; what's missing is what owning lets you do, and a way to hire.

- **B-085** Minor stations: 28 outposts are built (station review, `docs/world/station-roles.md`), as regions of their planet's one map flown to over the nav mesh. Left: outposts that are uncharted until heard of (Hollows Breakers (The Hollows, Mercury space), Okafor Laboratory (Okafor's rock, Ceres space), The Back Porch (Antichthon space), Raziel (Saturn space), No Quarter (Uranus space)); NPC refuel stops at outposts in route planning; wildcats raiding fringe outposts; population seeding NPC homes there; a soak counting visits per outpost.
- **B-099** Industrial tools in the economy: today they are made at the actuator works only for retooling (`src/retool.lua`). Give some production chains a use for them alongside their other inputs, and run the `threshold-economy-check` skill before and after. Do it in the same pass as luxury goods (B-090).
- **B-090** Luxury demand: thriving stations with happy residents buy luxuries. Exotic plants (Ishtar Watch, Venus space) exist as an item and an idle profit plant (`greenhouse`) that grows only for a bid, so nothing buys them yet.
- **B-091** Research projects at the labs: repeatable questlines of research assignments (samples, field data from a lent prototype, things that cross an ethical line) with rewards, per the station-roles plan. The labs exist (role research) with plain markets only.
- **B-092** Salvage yards, the rest: the breakers (Hollows Breakers (The Hollows, Mercury space), Graveyard Breakers (The Graveyard, Earth space), Rag and Bone (Uranus space), Spur Salvage (The Spur, Tombstone space)) now buy whole wrecks off berth haulers and scrap or refit them ([wreck-hauling.md](npc/wreck-hauling.md)). Left: a parts counter selling the modules they strip cheap; yard stock of scrap that feeds industry beyond steel plate.

## Bugs

Fix when they show in play; they don't set the direction.

- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.
- **B-098** `tests/space_traffic.lua:110` ("a ship leaving just in time waits out by the station") failed once in `love . --test` (seed 1) and passed on two reruns of the same code: the cycler-catch check looks timing-sensitive.
- **B-077** Offline ships waiting their turn in a station's line jump on the map: a leg that ends with the ship still short of its place in line snaps it back to the hold point, and a line place that moves up snaps it forward (`A.trackPoint`, `Q.holdPoint`). Seen at Ceres Dock (Ceres) when a cycler dropped a wave of ships at once; cyclers have no stops now, so re-check before fixing.

## Economy balance

Symptoms from soaks. Pick one up only with a specific proposed change, or when it shows as a real problem in play. Run the `threshold-economy-check` skill before and after.

- **B-100** Captains who own a forward base are mostly broke. The bases seeded at game start go to captains holding 2,000 credits or less, and two loads of missiles cost about 7,000. In a fresh world (seed 1), half of the 25 owners were at or near 0 after an hour, so their bases' shortfalls go unordered and unbid (`NpcAssets.baseBids` bids only what the captain can pay). Look at what base owners earn and spend (shelf rearming, spares, upkeep) before changing the depot itself.
- **B-101** Drones have one maker, Ashgrove Drone Foundry (Mercury). It splits its time between three drone sizes, and in a fresh world only 1 to 5 small drones exist at any time, at about 6,000 to 7,000 credits each. A second foundry, or a faction retooling a slot toward drones (station-industry plan step 4), would let supply follow demand.

Trade and freight:
- **B-021** NPC trade runs get rejected: most aged runs are dropped because the target is already stocked (519 per board refresh on a 12-hour seed 1 soak). Start there.
- **B-022** NPC haulers go broke: most runs carry about 6 m3 (4% of the bay), so fuel costs more than freight pays. Bigger loads or multi-stop runs are the next lever. Miners also go broke late in long runs.
- **B-024** Missile trades lose money; Olympus (Jupiter)'s hydrogen skimmer (`station:jupiter_1`) is pinned at 4; empty-canister trade margins are around 7k. Verify each before fixing.
- **B-079** Show the player which stations want a good they're carrying (the market only shows when the docked one pays a dump price).

Mining and production:
- **B-080** Early-game miner pay: in the first two hours of a fresh world most miners earn nothing until drills and depots get going.
- **B-045** Hull frames: re-check in a soak now that frames come in three materials ([industry.md](industry/industry.md#frame-materials)). Before that, the Wayfarer yard at Angelmaschinenwerft Atelier (Venus) waited on frames 91% of a 12-hour soak.
- **B-048** Many ammunition and drug orders sit undelivered (the report's `starved` view). Recapture `data/economy_baseline.lua` (`love . --econcapture`) after the pass.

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
5. **Part ownership (B-065).** Done: stakes, their pane, the 49% cap on
   strategic stations, and retooling a station you own outright (see status).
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
- **B-070** A questline for each major faction, whose major outcomes change world state and can move minor stations between owners ([questlines.md](world/questlines.md)). Each explores the game's theme, what is the threshold for violating your own ethics, in five stages:
  1. *The principle.* The player meets the faction's values through its people and institutions. There is something genuinely admirable there.
  2. *The predicament.* The questgiver faces a real problem their own principles don't seem able to resolve, not an excuse invented to justify misconduct.
  3. *The threshold.* The questgiver chooses a solution that violates one of those principles. They don't necessarily hide it, and may explain exactly why they think it's necessary.
  4. *The tempest.* The player helps carry out the decision, perhaps without first understanding its implications. As it develops, the moral cost gets harder to ignore.
  5. *The resolution.* The player sees what the decision achieved, what it cost and what alternatives there were. The questgiver's position is revealed in full, and the game delivers no verdict.

## Gameplay web: flesh out the silos, then tie them together

Salvage, mining, bounty hunting, satellite work, stalls and stakes were each
built on their own. Each works, but each ends at a payout: nothing one of them
does makes work for another, so a player who does one never wanders into the
next, and an NPC keeps one trade for life. The economy is being rebuilt on its
own, so these items treat prices as an input and leave tuning to that work.
B-105 to B-108 deepen a silo each, B-109 to B-111 add the missing pieces,
and B-112 to B-114 are the weave. Build B-112 first, since most of the
others are rows in it. Each item names the
systems it feeds, because that link is the point of it.

Deepen what exists:
- **B-105** Bounty hunting as a player trade. Today warrants (`src/pirate_bounty.lua`) and site bounties (`src/wildcats.lua`) pay the last hit, but there is no way to find a target. Add a bounty board at stations that pay for law (the `wreck_bounty` payer) listing warrants with a last-seen place and time, fed by what captains tell you when hailed and by news; dead or alive, where a disabled raider towed to the paying station pays more and goes to its jail instead of a wreck. Feeds salvage (every kill is a wreck), comms (sightings are a fact captains trade) and B-074 (the pirate's crew remembers who brought it in).
- **B-106** Satellites that do something. Today they only burn fuel and need refuelling. Give each kind a service to its owner and the system: relay (comms and hail range, news reaches you sooner), survey (marks ore and gold cores in its system's rock, see B-107), traffic (shows ships on the system map, see B-105). Add faults beside fuel: a debris strike or a wildcat raid that wants electronics or a repair kit brought to it, so satellite work buys from the economy. A system whose satellites are down loses those services, which is a reason for someone to go fix them.
- **B-107** Mining claims and surveys. Ore is free to anyone today. Let a survey (Deep Scanner pass or survey satellite) record a rich field as data cargo, sold to miners and crew bosses or used to stake a claim: a buoy that gives you a cut of what anyone drills there while it stands. Claims are what wildcats raid and what crews fight over, and a claim is a small piece of property (B-067).
- **B-108** Black boxes and salvage rights. Offline fights already keep a `fight_log` on the wreck record (`src/simulation_history.lua`). Make the flight recorder a salvage item: brought to police it names the killer (a warrant, B-105), to the victim's faction or family it pays and lifts goodwill, to a fence it pays more and buries the story. Add salvage rights on a wreck (whoever tags it first has `T.wreckClaimTime`, the rule the player's own wreck already uses), so salvage has a rivalry.

Add what's missing:
- **B-109** Insurance. Ships, cargo and owned satellites can be insured at a station for a premium (a running cost for B-072). A loss pays out, and the insurer posts what it wants back: a recovery job on the wreck (salvage), a bounty on the killer (B-105), an investigation when claims look staged. NPC captains insure too, so their losses make the same jobs.
- **B-110** Information as cargo. Surveys (B-107), black boxes (B-108), satellite logs and sightings become items with a buyer: labs (B-091), news desks, police, fences, miners. Gives the explorer and the snoop a way to earn, and lets news and quests read who knows what.
- **B-111** Real estate that leans on its neighbours (shape for B-067). Properties earn from the traffic round them: a hangar beside a busy salvage yard rents to haulers, quarters on a mining station fill when its drills pay, a warehouse at a hub stores for buy orders. Income follows the station's health, so a shortage, a raid or a dry belt reaches the owner, and the owner has a reason to post the job that fixes it.

Tie them together:
- **B-112** Consequence hooks. One small table mapping simulation events (ship destroyed, satellite down, site opened, claim raided, station short, warrant issued, property earning less) to the jobs they post on the shared board, for NPCs and the player alike, with the same rule offline. Most of the weave above is rows in this table, so build it before B-106 to B-111 and add rows as they land. It is the simulation layer of B-004.
- **B-113** NPC careers that move between trades. A captain's trade should change with its life: a miner whose ship is wrecked takes up salvage to rebuild, a broke hauler turns wildcat, a rich bounty hunter retires to own a stall or a claim, a crew boss buys property. Uses the preference profiles and B-071's crews; the player meets the same captain in a new line of work, and B-074's memory carries over.
- **B-114** A probe for the weave: `love . --probe web` counts, per game hour, jobs posted by another system's event (B-112) and NPCs who changed trade (B-113), so the web shows up as a number and a soak can say whether it holds.

## Later

Content and flavour, after ownership.

- **B-010** Combat contracts on the board for the player. Escorts and convoy cover fit here: a hauler carrying something valuable, or a crew boss short of guns, posts the job, and the player or an NPC takes it (B-105's bounty board shares the screen).
- **B-063** Cycler polish pass: how riding a cycler feels and reads in play (boarding, the ride, the departures board). Separate from life aboard (B-032).
- **B-033** Travel between planets without cyclers (boosters on the old planet lanes). The lane code is kept for it, unused (`src/transit_lane.lua`, `src/transit_drivers.lua`); nothing launches onto a planet lane now.
- **B-032** Cyclers: life aboard (markets, bars, jobs) and speed tuning (the hull is no longer solid, so collisions are settled) ([cyclers.md](world/cyclers.md)).
- **B-034** Per-faction berth rent, so Jove charges more and impounds sooner. The design is in the project's `notes/designs/berth-rent.md`.
- **B-019** Police raids on stations with heavy drug use ([drug-crises.md](world/drug-crises.md)).
- **B-006** The cartel (the Brand) as a full faction: its hulls, contraband heat and dependency ([cartel.md](world/cartel.md)).
- **B-027** Things to do while docked: a bar with the NPCs docked there, rumours, dialogue. The Captains tab (see status) lists who's docked and talks to them; the bar would add a place, regulars and things to do there. Options in the project's `notes/designs/docked-interactions.md`.
- **B-050** A signature mechanic per power: Jove has berth arrears (B-034), the Brand debt bondage (B-049); the Estates, Zhuhai and the Diwan need one. Related ideas: B-049 Brand debt bondage, B-053 the Concern as war profiteer, B-054 debt between powers, B-055 the Providence commission ([lore.md](world/lore.md)).
- **B-095** The rest of the nav searches off the sim step: legs, job approaches and hire catch-up now search on the route thread, but a cycler plan still searches inline when a ship sets off (`love . --probe navframes`; the docked wait for a hull, CT.hold, is now a rule with no plan), and so does `G.meshTime` on a cache miss (a few ms in Jupiter's map).
- Unplanned ideas: B-008 capital ships as stations, B-009 rescaling ship size classes, B-013 a wider editor pass.
