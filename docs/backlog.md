# Backlog

Everything not built yet: work that is approved, designed, waiting on a
decision, plain ideas, and known bugs. `status.md` says what exists; this
file says what doesn't yet.

Each item has a permanent id (`B-012`) so a thread or a delegated agent can be
pointed at it ("do B-012"). Rules:

- New items go at the bottom of their section with the next free number. Never reuse a number.
- When an item ships, delete it here and add its line under **Built** in `status.md`.
- When an item gets a design doc or a task brief, link it from the item.
- An item moves from Ideas to Designed once it has a design doc, and to Ready once it's approved.

## Ready

- **B-001** **Armor repairers.** Modules that use up nanite paste. Nanite paste exists but nothing makes or uses it yet.
- **B-002** **Station grudges.** Make them offline too, or fold them into node heat. They're still online-only and unsaved, and they ignore damage from trader-styled ships (`src/game.lua`). That breaks the rule that online and offline behave the same.
- **B-003** **A cap on ships online.** The design calls for about 12. There's no cap in the code.
- **B-030** Delete the outer rock wall, moon gates and moon lanes once only cartel grids and quarries use them, and give Ceres (Belt) and Providence (Ring) belt-shaped open spaces with cleared corridors ([open-space.md](world/open-space.md), phase 2).
- **B-032** Cyclers: what's left is life aboard (markets, bars, jobs), collisions between hulls and anything else, and tuning the cycler speeds ([cyclers.md](world/cyclers.md)).
- **B-033** A non-cycler way between planets on the old planet lanes, with rocket boosters or similar instead of mass drivers. The lane code is kept, unused (`Game:launchTrip`, `src/transit.lua`; the driver branches in `src/travelgraph.lua`, `src/alife.lua`, `src/ai.lua`); nothing launches onto a planet lane now.
- **B-021** Find out why NPC trade runs get rejected: count failures by price gap, cargo stake, distance, the hauler's choice and cargo space, then fix the biggest one. (Follow-up from the price-economy work, PR 181.)
- **B-022** NPC haulers go broke: probably too few paying runs or courier fees that are too low. A cost-based courier fee was planned. Miners also go broke late in long runs.
- **B-023** Damp swings in intermediate goods with hysteresis or smoothing on production scale.
- **B-024** Smaller economy issues from PR 181: missile trades lose money; Olympus (Jupiter)'s hydrogen skimmer (`station:jupiter_1`) is pinned at 4; empty-canister trade margins are around 7k. Verify each before fixing.

- **B-028** Remove the remaining old-save guards. Saves from older builds are refused now (`Save.upgrade`), so code that patches up records "from older saves" is dead: `src/wildcats.lua` (garrisons), `src/squads.lua`, `src/satellites.lua`, `src/news.lua`, `src/salvager.lua`, `src/transport.lua` (retired return manifests, `martian_ore`), `src/dealers.lua`, `src/world.lua` (loose ids), `src/npc_profile.lua` (`r.archetype`), `src/reactor_fuel.lua`, `src/ship.lua` (climate rules), `src/game.lua` (old approach and tractor states), `src/aggression.lua` (`A.migrate`, and its test), `src/alife.lua` (Mars-job haulers), `src/wreck_bounty.lua`. Check each one isn't also the path for a new game before removing it, and run `love . --test` after.
- **B-034** **Per-faction berth rent (Jove).** Make the flat berth-rent mechanic faction-aware so Jove can charge more and impound sooner (rent as debt, arrears as repossession). Move the hardcoded rent constants into `tuning.lua`, add per-faction rate and grace overrides via `Rep.ofNode`. Design and scope: [berth-rent.md](economy/berth-rent.md).
- **B-035** Tidy the leftovers from the game.lua and alife.lua splits (PR 219): game.lua still requires modules only its parts use, and `A.cycler*` in `src/alife_place.lua` are aliases for `CT.*` in `src/npc_cycler.lua`; point the callers at `CT.*` and drop the aliases.
- **B-036** Split the remaining big files the way game.lua and alife.lua were split (PR 219): `src/ui/cargo.lua` (2,400 lines), `src/render.lua` (2,100), `src/transit.lua` (1,800, tangled with cycler travel: do it first), `src/fields.lua` (1,300).
- **B-037** A scripted live smoke test on the MCP bridge: load a fresh world, fly out to system space, through a lane and alongside a cycler, and assert no ship is awake in two maps (`Live.maps`), none sits still mid-trip, and nothing errors. The checks used by hand for PR 219 are a starting point.
- **B-043** Moving or removing a facility has knock-on effects to handle while industry is still scaffolding: notables tied to specific works (`data/notables.lua` `works`), facility state saved per station and installation with no migration, and `data/economy_baseline.lua` needing a fresh capture.
- **B-044** Show surface industry apart from on-station industry: a "Surface (shipped up)" group in the station UI naming the body, and a surface tag in F6. Facilities already carry `surface=true`; only `src/economy_model.lua` reads it today. Display only. [supply-chain-plan.md](economy/supply-chain-plan.md)
- **B-045** Hull frames are tight since they take composites: the four hull frame lines wait on composites about a third of the time, and the Wayfarer yard at Angelmaschinenwerft Atelier (Venus) waited on hull frames 91% of a 12-hour soak while hubs elsewhere held spare frames. Balance pass: composite capacity or the frame recipe, and why Venus Logistics (Venus) gets no frames. [supply-chain-plan.md](economy/supply-chain-plan.md)
- **B-046** Stations overshoot small targets and sell the excess back: a Venus station with a food target of 64 swings up to 500, and the Venusian Trust buys the glut into Venus Logistics (Venus), so about 650 food crates an hour go back and forth on the same lanes (on main too). Look at order lots against small targets (`E.orderLevel`) and the merchant houses' buy thresholds. Measure with the soak log's `lanes` view.
- **B-047** Prices ratchet up: over 12 hours amphetamines, fentanyl analogues and cannabinoid moss double, and hull frames go from 2,400 to about 3,850 while their stock rises (on main too). Check the resale markup through hubs (`src/markets.lua`).
- **B-048** Capacity against demand for the balance pass: steel, water, silicon and heavy metals still pile up slowly (a plant never runs below `E.scaleMin`, a quarter of capacity); the economy model calls guns_works at Heaven-Ladder (Mars) 148% and engines_works at Brute Industries Shipyard (Mercury) 120% loaded on the new baseline; and many ammunition and drug orders sit for hours undelivered (the report's `starved` view).

## Designed

- **B-004** **Task generation layers** (simulation, economy, director) and a picker that rotates between them. Only the station-job generators exist ([alife-design.md](npc/alife-design.md#task-generation)).
- **B-005** **The director's attention nudge.** Steering offline events toward the player when things have been quiet.
- **B-006** **The fifth faction.** Milliways is now a drug cartel on open grids: embargoed by the Estates and the Diwan, traded with by Jove and Zhuhai (`docs/world/cartel.md`). Cartel hulls, contraband heat and dependency are not built yet.
- **B-007** **Rewards and completion for other board work.** The player can only take freight off the board so far.
- **B-019** Police raids on stations with heavy drug use: the market is restricted during a raid, docked players risk inspection, and security goods sell at a markup. The part of [drug-crises.md](world/drug-crises.md) not yet built.
- **B-025** Move food, water and medical supplies onto the price-driven economy, then delete the old planner path.
- **B-026** Bounties on pirates who rob ships, not only on wildcats.

## Needs decision

- **B-008** Capital ships as stations (plan not approved).
- **B-009** Rescaling ship size classes (not approved). Ship `class` values are still mixed free text.
- **B-010** Combat contracts (plan not approved).
- **B-011** Ship carrier (shelved).
- **B-012** A redesign of the ammo and weapon box icons.
- **B-013** A wider pass on the editor.

## Ideas

Unapproved ideas worth keeping. One line each; promote to Designed when a doc exists.

- **B-049** Brand debt bondage: a pilot who owes the Brand (Milliways) flies assigned Brand routes and carries its product until the debt is paid. From the lore doc ([lore.md](world/lore.md)).
- **B-050** A signature mechanic per power, grown from its lore: something unique, or a shared system that runs in more detail for that power. So far Jove's impoundment and arrears (B-034, [berth-rent.md](economy/berth-rent.md)), Brand debt bondage (B-049); the Estates, Zhuhai and the Diwan still need one each.
- **B-051** Rename the cartel's display name from Milliways to the Brand (`src/reputation.lua`, outlets and notables text); Milliways stays a place name. From [lore.md](world/lore.md).
- **B-052** Two Trusts: the Estates' merchant house (Venusian Trust, `src/merchants.lua`) clashes with the Diwan's Trust (its reserve and the Trust run). Rename the Estates' one.
- **B-053** The Concern as war profiteer: station damage that needs rebuilding, with repair and reconstruction contracts the Concern wins, and Concern supply runs to both sides of a fight.
- **B-054** Debt between powers: the Estates' Houses owe Jove and the Diwan, and Black Hexagon (Triton, Neptune) buys that debt up. Needs a model of faction debt before it can show in play.
- **B-055** Providence commission: votes shared out by each power's tonnage through Providence, and embassies there for summits. Could feed news and summit events.
- **B-056** Bowman's stance on the Brand: Bowman disapproves of the cartel's product in the lore but has no stance in `Rep.STANCE`; decide whether it embargoes.
- **B-057** Station, ship and notable names are placeholders. Revisit them against the lore (for example Zhuhai as a board-run conglomerate, the Brand's freeports).
- **B-027** Things to do while docked: a bar tab with the NPCs who are docked there and rumours, then dialogue, illustrated concourses, and walkable interiors. Options and costs in [docked-interactions.md](player/docked-interactions.md).

## Bugs

- **B-014** A Bison gets wedged under the UAE-4 (Uranus) tunnel.
- **B-015** Slowdown that persists after fights. No leak found yet; F8 dumps data for it.
- **B-016** F-key bindings overlap between `main.lua` and the local map.
- **B-017** Drones, the cargo pod and the Brute Runt have no `turnResponse`.
- **B-018** Audio: there isn't any.
- **B-029** Find and fix seed-dependent checks in the fast suite: run `love . --test --seed N` for a handful of seeds. Seeds 1 to 15 pass. One known failure didn't come back in 19 runs: the player satellite check in `tests/fast.lua` (around line 474) on seed 2. Likely the same cause as the Earth trip twin's random failures, fixed in PR 219: map staging and the A-Life sweep stopped on a wall-clock budget (now off for test runs, `T.wallClockBudgets`). Close this if seeds 1 to 15 stay green.
- **B-038** At about 4,000 speed the camera leads so far ahead that your own ship goes off screen.
- **B-039** Shooting a ship aboard a passing cycler from system space is covered by `tests/fast.lua` (shots cross maps both ways) but hasn't been tried in a real game: try it by hand.
