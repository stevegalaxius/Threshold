# Backlog

Everything not built yet, triaged by what the game needs first. The goal
right now is a stable, compelling core framework: the player and the NPCs
doing the same work on one board, in a simulation that holds together.
Dynamic NPC behaviours and the quest system hang on that framework, so
they come next; content and flavour systems come after.

Ids are permanent (`B-012`); never reuse one. When an item ships, delete it
here and add it under **Built** in `status.md`. Missing art, names and
mission content are expected at this stage and are not tracked as items.

## 1. Stability

The core loop must not break or degrade over a session.

- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.

## 2. Core loop

Major mechanics the framework is missing. The player has to be able to do every kind of board work the NPCs do, and travel between planets.

- **B-007** **Rewards and completion for other board work.** The player can only take freight off the board so far.
- **B-010** Combat contracts (plan not approved).
- **B-033** A non-cycler way between planets on the old planet lanes, with rocket boosters or similar instead of mass drivers. The lane code is kept, unused (`Game:launchTrip`, `src/transit.lua`; the driver branches in `src/travelgraph.lua`, `src/alife.lua`, `src/ai.lua`); nothing launches onto a planet lane now.
- **B-026** Bounties on pirates who rob ships, not only on wildcats.

## 3. Framework for the next layer

What dynamic behaviours and the quest system will be built on: where work and events come from, and how the world steers toward the player.

- **B-004** **Task generation layers** (simulation, economy, director) and a picker that rotates between them. Only the station-job generators exist ([alife-design.md](npc/alife-design.md#task-generation)).
- **B-005** **The director's attention nudge.** Steering offline events toward the player when things have been quiet.
- **B-025** Food, water and medical supplies are price-driven now (`T.priceDriven`); what's left is deleting the planner path for goods that aren't, once every good is.

## 4. Later: content and flavour

Good additions once tiers 1 to 3 hold. Don't start these ahead of them.

- **B-032** Cyclers: what's left is life aboard (markets, bars, jobs), collisions between hulls and anything else, and tuning the cycler speeds ([cyclers.md](world/cyclers.md)).
- **B-034** **Per-faction berth rent (Jove).** Make the flat berth-rent mechanic faction-aware so Jove can charge more and impound sooner (rent as debt, arrears as repossession). Move the hardcoded rent constants into `tuning.lua`, add per-faction rate and grace overrides via `Rep.ofNode`. Design and scope: [berth-rent.md](economy/berth-rent.md).
- **B-019** Police raids on stations with heavy drug use: the market is restricted during a raid, docked players risk inspection, and security goods sell at a markup. The part of [drug-crises.md](world/drug-crises.md) not yet built.
- **B-006** **The fifth faction.** Milliways is now a drug cartel on open grids: embargoed by the Estates and the Diwan, traded with by Jove and Zhuhai (`docs/world/cartel.md`). Cartel hulls, contraband heat and dependency are not built yet.
- **B-027** Things to do while docked: a bar tab with the NPCs who are docked there and rumours, then dialogue, illustrated concourses, and walkable interiors. Options and costs in [docked-interactions.md](player/docked-interactions.md).
- **B-049** Brand debt bondage: a pilot who owes the Brand (Milliways) flies assigned Brand routes and carries its product until the debt is paid. From the lore doc ([lore.md](world/lore.md)).
- **B-050** A signature mechanic per power, grown from its lore: something unique, or a shared system that runs in more detail for that power. So far Jove's impoundment and arrears (B-034, [berth-rent.md](economy/berth-rent.md)), Brand debt bondage (B-049); the Estates, Zhuhai and the Diwan still need one each.
- **B-053** The Concern as war profiteer: station damage that needs rebuilding, with repair and reconstruction contracts the Concern wins, and Concern supply runs to both sides of a fight.
- **B-054** Debt between powers: the Estates' Houses owe Jove and the Diwan, and Black Hexagon (Triton, Neptune) buys that debt up. Needs a model of faction debt before it can show in play.
- **B-055** Providence commission: votes shared out by each power's tonnage through Providence, and embassies there for summits. Could feed news and summit events.
- **B-008** Capital ships as stations (plan not approved).
- **B-009** Rescaling ship size classes (not approved). Ship `class` values are still mixed free text.
- **B-011** Ship carrier (shelved).
- **B-013** A wider pass on the editor.

## Tuning watchlist

Economy symptoms from soaks, not tasks. Many likely come from unfinished systems above. Pick one up only with a specific proposed change, or when it shows as a real problem in play.

- **B-021** Find out why NPC trade runs get rejected and fix the biggest cause. The soak's hourly line says most aged trade runs are dropped because the target is already stocked (519 per board refresh on a 12-hour seed 1 soak), so start there. (Follow-up from the price-economy work, PR 181.)
- **B-022** NPC haulers go broke. The handling fee now grows with route length (`T.freightHandlingPerAU`), which cut broke haulers from 86 to 58 on a 12-hour soak, but haulers still spend more on fuel than freight pays: most runs carry about 6 m3 (4% of the bay). Bigger loads or multi-stop runs are the next lever. Miners also go broke late in long runs.
- **B-024** Smaller economy issues from PR 181: missile trades lose money; Olympus (Jupiter)'s hydrogen skimmer (`station:jupiter_1`) is pinned at 4; empty-canister trade margins are around 7k. Verify each before fixing.
- **B-045** Hull frames are tight since they take composites: the four hull frame lines wait on composites about a third of the time, and the Wayfarer yard at Angelmaschinenwerft Atelier (Venus) waited on hull frames 91% of a 12-hour soak while hubs elsewhere held spare frames. Balance pass: composite capacity or the frame recipe, and why Venus Logistics (Venus) gets no frames. [supply-chain-plan.md](economy/supply-chain-plan.md)
- **B-048** Capacity against demand for the balance pass: steel, water, silicon and heavy metals still pile up slowly (a plant never runs below `E.scaleMin`, a quarter of capacity); and many ammunition and drug orders sit for hours undelivered (the report's `starved` view). Recapture `data/economy_baseline.lua` (`love . --econcapture`) after the pass, since facilities have moved since it was taken.
- **B-061** Drug prices sit near twice list everywhere although most stations hold their target: the Brand's drugs only reach Estates and Diwan systems by smuggling, so their hubs stay short and every station prices off its hub (`C.shape` in `src/markets.lua`). Decide whether that is the intended contraband premium; if not, let hub targets for contraband ignore the system sum.
