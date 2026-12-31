# Backlog

What isn't built yet. Ids are permanent (`B-012`); never reuse one. When an
item ships, delete it here and add one line under **Built** in `status.md`.
Missing art, names and mission content are expected and not tracked. Quest and lore ideas live in [writing/](writing/README.md); an item here is a missing mechanic a quest needs, never the quest itself.

## Goal

The core loop (the player and the NPCs doing the same work on one board, in a
simulation that holds together over a long session) is in place. Now follow
**Direction** below: ownership first, quests and dialogue last. Work on one
**Now** item at a time; bugs and balance items are picked up when they show in
play, not as the plan. New ids take the next free number after the highest one
used anywhere in this file (B-121 now), checked against `main` just before merging.

## Now: ownership

One direction at a time. The core loop holds well enough to build on, so the
focus is the ownership climb (build order under **Direction**). Much of the
backend exists; what's missing is what owning lets you do, and a way to hire.

- **B-085** Minor stations: 28 outposts are built (station review, `docs/world/station-roles.md`), as regions of their planet's one map flown to over the nav mesh. Left: outposts that are uncharted until heard of (Hollows Breakers (The Hollows, Mercury space), Okafor Laboratory (Okafor's rock, Ceres space), The Back Porch (Antichthon space), Raziel (Saturn space), No Quarter (Uranus space)); NPC refuel stops at outposts in route planning; wildcats raiding fringe outposts; population seeding NPC homes there; a soak counting visits per outpost.
- **B-099** Industrial tools in the economy: today they are made at the actuator works only for retooling (`src/retool.lua`). Give some production chains a use for them alongside their other inputs, and run the `threshold-economy-check` skill before and after. Do it in the same pass as luxury goods (B-090).
- **B-090** Luxury demand: thriving stations with happy residents buy luxuries. Exotic plants (Ishtar Watch, Venus space) exist as an item and an idle profit plant (`greenhouse`) that grows only for a bid, so nothing buys them yet.
- **B-091** Research projects at the labs: repeatable questlines of research assignments (samples, field data from a lent prototype, things that cross an ethical line) with rewards, per the station-roles plan. The labs exist (role research) with plain markets only. Joint Research Station (Milliways, Pluto) is the one with the most to say: what each power's team studies about the whale and what they argue over is in [inbox.md](writing/inbox.md), and those arguments reaching the papers and captains needs a new kind of story in `src/news.lua`, whose false stories are only about prices today.
- **B-092** Salvage yards, the rest: the breakers (Hollows Breakers (The Hollows, Mercury space), Graveyard Breakers (The Graveyard, Earth space), Rag and Bone (Uranus space), Spur Salvage (The Spur, Tombstone space)) now buy whole wrecks off berth haulers and scrap or refit them ([wreck-hauling.md](npc/wreck-hauling.md)). Left: a parts counter selling the modules they strip cheap; yard stock of scrap that feeds industry beyond steel plate.

## Bugs

Fix when they show in play; they don't set the direction.

- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.
- **B-105** `tests/hail.lua:76` ("no answer from ...") failed in 2 of 4 `love . --test` runs (seed 1): the "captain on a call holds still" check picks any nearby ship that isn't busy, but `Chat.ignores` can still turn the hail away. Pick a ship that doesn't ignore you, or clear its reason first.
- **B-098** `tests/space_traffic.lua:110` ("a ship leaving just in time waits out by the station") failed once in `love . --test` (seed 1) and passed on two reruns of the same code: the cycler-catch check looks timing-sensitive.
- **B-077** Offline ships waiting their turn in a station's line jump on the map: a leg that ends with the ship still short of its place in line snaps it back to the hold point, and a line place that moves up snaps it forward (`A.trackPoint`, `Q.holdPoint`). Seen at Ceres Dock (Ceres) when a cycler dropped a wave of ships at once; cyclers have no stops now, so re-check before fixing.
- **B-125** A crash when a forward base is lost while a ship is on its way there from another planet: `Sat.syncNodes` (`src/satellites.lua`) sends ships bound for a lost base home, but skips those in transit, and theirs stops on `unknown location .../base/...` when they arrive (`src/alife.lua`, `start`). Seen once, in the second hour of a fast soak (a base in Uranus's space).

## Economy balance

Symptoms from soaks. Pick one up only with a specific proposed change, or when it shows as a real problem in play. Run the `threshold-economy-check` skill before and after.

- **B-108** Crew-hour pricing: what is still set by hand, and what each part waits on. Audited December 2026 on main. Already on the root (multiples of `HOUR` in `src/tuning.lua`): the clone fee, police, miner, hunter and hire wages, retooling, shore leave, base upkeep, head, robbery and wreck bounties, freight pay and handling, ship delivery, rescue pay. Not yet, each blocked on another system, so don't pick one up as a quick tuning pass:
  - *Hulls and modules*: hand prices in `data/ships/` and `data/modules.lua`. Waits on build recipes for them (`data/manufacturers.lua` derives yards and dealers, not costs) so `src/pricing.lua` can price them.
  - *Fuel*: not priced by the hour of burn (a medium reactor burns a canister every couple of minutes). Waits on a settled fuel burn and supply model.
  - *NPC cash floors and starting money*: `npcSupplyReserve`, `tradeReserve`, `restReserve`, `npcSpareReserve`, `npcBaseOrderReserve`, `npcStartingCredits`, `crewFounderCredits`, the player's `startCredits`. Each should be a few hours of what that NPC spends, so they wait on the spending they guard (ammo, cargo, rest, ship rent, base fuel) being in hours first.
  - *Station stakes and opening balances*: `stakePercentPublic`, `stakePercentPrivate`, `stakeOfferBelow`, `stationOpeningCredits`, `factionOpeningCredits`. Wait on station and faction accounts (src/accounts.lua, src/stakes.lua) having a measured income in hours to value them by.
  - *NPC miners' pay*: on the root, but badly spread. With prices on, the average miner earns about 1.6 crew-hours an hour, yet two thirds earn nothing, waiting at full drills (`love . --probe miners`). Waits on ore hauling and selling keeping up with the drills, not on the wage.
  - A 4-hour `love . --econhealth` failed the same 5 ways with prices on as off (moss and plastics swinging at Earth stations), so those failures aren't caused by this work.
- **B-102** Canisters don't recover from losing Heaven-Ladder (Mars) on some worlds. Olympus (Jupiter) uses most of them; Pele Works (Io, Jupiter) can't cover it alone because Io's press is short of iron ore, and Heaven-Ladder's stock costs about 75 a canister landed at Jupiter against Olympus's price of about 50 (list 45). Olympus's price stays low because the orders already claimed from Io count as stock on hand, so it only pays for the Mars haul after hours in shortage. Options: price on stock plus loaded cargo only, more iron ore at Io, or a bigger press in the Jupiter system. `love . --econhealth` lists who's still short and the cheapest landed stock.
- **B-104** Gold ore and cryo crystals have no use: miners and prospectors sell them to any station at list price (`Prospect.sell`), past the rule that stops the player selling a good nobody wants, and stock climbs. Give them a use with luxury goods (B-090), then make NPC rare-ore sales follow the same rule as the player's.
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
- **B-075** More from clone bays (`src/clones.lua`): fee tiers, faction-run clinics, insurance.
- **B-129** Captains talk about having been cloned. Since B-118, a captain killed with money comes back (`r.cloned` counts the times), so lines about dying can come back into the conversation work ([captain-conversations-build.md](npc/captain-conversations-build.md), Dying as a nuisance). Waits on the dialogue rework (B-068).
- **B-128** Deliver ships you already own. Ship haulers only carry new hulls off a lot (`src/ship_delivery.lua`); let the player, and NPC captains, have a hull parked at one station carried to another, on the same board.
- **B-126** Redo the medical supply chain. Cell stock for clone bays is a placeholder made from food at The Apollo Heritage Foundation (Luna, Earth) (`make_cell_stock`, `data/industry.lua`); give it real inputs alongside medical supplies, with the Estates as the main supplier ([inbox.md](writing/inbox.md), The Estates' beauty house).
- **B-076** Revisit the clone fee. It's a flat `T.cloneFee` for now; consider scaling it with net worth once the economy is balanced, alongside what hires lose when you die (`T.hireDeathLoyalty`). The fee is fronted against the ships you own, up to a point ([inbox.md](writing/inbox.md), Who gets cloned), so it needs a credit limit, and past it a plain game over that isn't made into a hard barrier; today credits can go negative without end.

### Quests and dialogue (comes last)

- **B-114** Settling with a hostile power at its embassy on Providence: pay in money, property or a hire who takes the blame ([questlines.md](world/questlines.md#the-way-back-a-settlement-at-providence)). Today a hostile station offers no quests (`Q.willOffer`) and standing only drifts back by 2 an hour. Needs embassies with someone to talk to, a record of which hires were with you when you did it, and a way for a hire to be arrested. Property waits on B-066.
- **B-113** Send hires on jobs. Today a hire can follow, hold, dock, go home or attack ([captains.md](npc/captains.md#hires)). Let the player give one a job or quest to do alone, as questgivers do with the player ([questlines.md](world/questlines.md#where-it-leads-the-player-becomes-the-questgiver)). NPCs already take work from the shared board, so start from that. Works offline too.
- **B-004** Task generation layers (simulation, economy, director) and a picker that rotates between them. Only the station-job generators exist ([alife-design.md](npc/alife-design.md#task-generation)). Waits on ownership: quests need owned things, hires and NPC memory to act on.
- **B-005** The director's attention nudge: steer offline events toward the player when things have been quiet. Waits with B-004.

- **B-111** NPC faction standing. Generalise the courier standing NPCs already keep (`r.courierRep[faction]`, `src/transport.lua`) into `r.standing[faction]`, earned and lost on the player's events (deliveries and lost cargo, bounty kills and wreck clears through `B.payTo`, robberies where a station keeps the law). Then point the NPC gates at it in place of faction affiliation alone: service markups (`A.serviceMarkup`), bases in faction space (`A.allowedIn`), faction satellite jobs spilling over. Police treating NPCs by standing is a separate pass with a soak.
- **B-074** NPC memory of the player. Started: each captain keeps a log of what passed between you (see status). Left: more kinds (deals, tips, squadmates you killed), and word spreading to its crew, home regulars and faction.

- **B-117** Rename Estates captains. `data/origins.lua` still gives Earth-born and Venus-born captains English names, but the Estates are French and German in manner ([lore.md](world/lore.md#the-estates-earth-venus-mercury-luna)). Not urgent: do it when captains' names matter in play. Captains already in a save keep the name they have.
- **B-068** Hail and talk to NPCs one to one. The first pass is built (see status); a prototype of a fuller conversation system is in [captain-conversations.md](npc/captain-conversations.md), set aside until it's settled what a call is for in play. It would take in quest givers through `Comms.extend` and lines that read NPC memory (B-074).
- **B-130** Rough-up quests: the side quests that use `N.roughUp` ([notables.md](world/notables.md#endings), the "Rough up a VIP" inbox idea). The hooks are built; the quests aren't. Settle these when writing them:
  - An order never expires: a dropped or failed quest must call `N.cancelRoughUp`, or orders get a timeout.
  - One job costs -15 with the notable's faction, which is exactly their staff's booking floor (`standingMin`), so a player at neutral may not be able to book the next run. Let a rough-up job book below the floor, or make the cost smaller.
  - Name the hand-over station; with none, anywhere but where they boarded counts.
  - Shooting down an NPC carrying a VIP costs only what any kill costs. Decide whether it should cost more.
  - A cloned notable is away about 32 minutes (clone growth plus a stay); a leader on the way to a summit misses it.
  - A spaced VIP still leaves "Remains in a pressure suit" floating; check it reads right and isn't worth selling.
- **B-069** Templated, procedurally generated minor quests, drawing on the job board, news and world state.
  Three quest templates for it, each started by something the simulation already does:
  - **B-108** Flight recorder. A wreck from a fight (offline fights keep a `fight_log`, `src/simulation_history.lua`) carries a recorder you can cut out. Who you bring it to decides the outcome: the system's police (the killer gets a warrant, posted as a bounty job with a fresh sighting), the victim's faction or crew (pay and goodwill), or a fence (pays most, buries the story, and the killer's crew remembers you kindly). It goes stale after a couple of hours.
  - **B-109** Field survey. An assay office at a belt station (Ceres, Providence, Saturn's rings) posts a survey of a stretch of belt it hasn't charted: fly the cell slowly with a Deep Scanner for about a minute and bring back the chart. A good find can turn into a follow-up (a crew boss buys the chart, or the station posts ore contracts there) and draws prospectors to the cell.
  - **B-110** Satellite tap. The cartel taps a faction relay and sells what it sees to raiders, so a planet's ships get robbed more often near it. A technician job (or a captain's tip when hailed) points at the relay: lock on, find the tap and pull it, then choose to hand it to police (standing) or sell it back to a fence. Leaving it lets the robberies go on.
- **B-070** A questline for each major faction, whose major outcomes change world state and can move minor stations between owners. The theme, the five stages and each faction's line are in [questlines.md](world/questlines.md).

## Later

Content and flavour, after ownership.

- **B-121** Wildcat hideout bounties on open contracts (one contract per hideout, up to 3 crews, winner takes all; per-head pay stays), using the open contract the complexes have ([deadspace.md](world/deadspace.md), [wildcats.md](world/wildcats.md)).
- **B-116** Billboards in space: ads along the buoy lanes and off some stations, as scenery nothing collides with, like the nav buoys (`Game:spawnBuoy`, `src/game_scenery.lua`). Which ads show depends on who holds the space. The brands are in the writing inbox ([inbox.md](writing/inbox.md)).
- **B-112** Kuiper belt capture: a job round Pluto and Neptune. Reach a drifting rock, match its speed and push or tow it into orbit, by thrust and mass, so big powerful tugs are worth owning. It is the job the tug crew was on in the opening cutscene ([lore.md](world/lore.md#the-opening-and-the-player)). A new mechanic and not a small one: planning only, with more design passes before any code. NPCs do it too.
- **B-010** Combat contracts on the board for the player.
- **B-063** Cycler polish pass: how riding a cycler feels and reads in play (boarding, the ride, the departures board). Separate from life aboard (B-032).
- **B-033** Travel between planets without cyclers (boosters on the old planet lanes). The lane code is kept for it, unused (`src/transit_lane.lua`, `src/transit_drivers.lua`); nothing launches onto a planet lane now.
- **B-122** Cycler hangar sizes: the guideline is about 6 ships in each. They hold 6 to 9 of a normal mix, but big ships take the berths first, so 11 to 16 small ones fit. Decide whether to cap them ([cyclers.md](world/cyclers.md)).
- **B-123** The Brand's own cycler: the Pluto run flies the plain cross until it has a design.
- **B-032** Cyclers: life aboard (markets, bars, jobs) and speed tuning (the hull is no longer solid, so collisions are settled) ([cyclers.md](world/cyclers.md)).
- **B-034** Per-faction berth rent, so Jove charges more and impounds sooner. The design is in the project's `notes/designs/berth-rent.md`.
- **B-019** Police raids on stations with heavy drug use ([drug-crises.md](world/drug-crises.md)).
- **B-006** The cartel (the Brand) as a full faction: its hulls, contraband heat and dependency ([cartel.md](world/cartel.md)).
- **B-027** Things to do while docked: a bar with the NPCs docked there, rumours, dialogue. The Captains tab (see status) lists who's docked and talks to them; the bar would add a place, regulars and things to do there. Options in the project's `notes/designs/docked-interactions.md`.
- **B-050** A signature mechanic per power: Jove has berth arrears (B-034), the Brand debt bondage (B-049); the Estates, Zhuhai and the Diwan need one. Related ideas: B-049 Brand debt bondage, B-053 the Concern as war profiteer, B-054 debt between powers, B-055 the Providence commission ([lore.md](world/lore.md)).
- **B-095** The rest of the nav searches off the sim step: legs, job approaches and hire catch-up now search on the route thread, but a cycler plan still searches inline when a ship sets off (`love . --probe navframes`; the docked wait for a hull, CT.hold, is now a rule with no plan), and so does `G.meshTime` on a cache miss (a few ms in Jupiter's map).
- Unplanned ideas: B-008 capital ships as stations, B-009 rescaling ship size classes, B-013 a wider editor pass.
