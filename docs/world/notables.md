# Notables and the world-state ledger

Code: `src/notables.lua`, `src/worldstate.lua`. Data: `data/notables.lua`. Generated list of every consequence: `docs/world/world-state.md` (`luajit tools/worldstate_doc.lua`). Test: `tests/notables.lua` (in `tests/fast.lua`).

## The idea

A fixed cast of unique named people, three for each of the four powers and the cartel: a journalist (the editor of the faction's paper), a leader, and a magnate who owns real production lines. The corporations are smaller: Ceres Concern and Bowman Atmospherics each have a CEO, and the Beltway (Ceres's paper) has an editor. They are not pilots. They can afford clone bays, so in open play nobody keeps them dead: a death sends them to a bay and back to work ([Endings](#endings)). Only the faction lines and the ending take one out for good, and then the world changes for good, Kenshi-style.

**Who gets the writing.** Five of the cast carry the story: the four powers' magnates are the questgivers and the Beltway's editor is the journalist ([questlines.md](questlines.md)). The rest stay thin: a leader needs one belief, an editor needs a voice for their paper.

## Presence

- **Seat.** Each notable lives at a station. The Jobs tab lists the notables staying where you're docked.
- **Circuits.** Journalists, magnates and CEOs ride to the stations on their circuit and back, about every two hours, as **VIP passenger contracts**: a `passenger` offer with item `vip`, one seat, 8 times a single fare, a seat of comfort 0.5 or better, and a standing floor (their staff won't book a captain their faction is wary of). NPC transports take most of them. If nobody takes one in 30 minutes, they miss the trip and stay put. A booked run is due 2 hours after booking: an NPC carrier that runs over gives them up where it is; a player who runs over loses 10 standing with their faction, and the next station they dock at takes the VIP off the ship (`C.expire`, `C.collectLapsed`: any contract with a `timeLimit` works the same way).
- **Summits.** Every 3 hours 2 or 3 leaders go to Providence (neutral ground). Every 5th summit is a grand one with every living leader. The news announces it 30 minutes ahead, when their VIP runs go up. After the session they ride home. A leader whose run nobody takes misses the summit: they're dropped from the attendees, listed in `summit.missed`, and the `notable_missed_summit` event fires for the quest layer.

## Endings

In open play (B-115) a notable can't be killed or handed over. Every VIP run follows the same rules:

- **Their transport is destroyed**, by the player or anyone else, or the player's own ship is wrecked with them aboard: they die and wake at the clone bay nearest where they boarded (`N.clone`, `C.bayFor` in `src/clones.lua`; the bay uses a cell stock if it has one). A trip they were on is missed, a summit with it, and they stay at the bay a while before going on. Whoever killed the ship pays for it as for any kill. Nothing goes into the ledger.
- **No airlock.** Ejecting a VIP from the hold is refused; they stay aboard.
- **No hand-over.** Cancelling anywhere just leaves them there.

**Rough-up jobs.** A side quest can pay the player to scare a notable for their enemies: the equivalent of beating someone up and leaving them on the turnpike. The quest calls `N.roughUp(u, id, { mode = 'airlock' | 'handover', station = ..., client = faction, quest = id })` and only then does the action work on that notable's run: eject them in space (they wake at a clone bay) or cancel at the named station (they go on from there; with no station, anywhere but where they boarded). Either way they come back, the player loses standing with their faction (`roughUpStanding`) and gets heat at their seat, the client warms a little, and nothing in the world changes. `notable_roughed_up` (id, order, how) fires for the quest to settle. `N.cancelRoughUp` withdraws an order.

**Endings for good.** `N.kill` and `N.capture` are kept for the faction lines and the ending ([questlines.md](questlines.md)); nothing in open play calls them. They run the consequences below.

## Consequences (role rules, `D.consequences`)

All of them go through the ledger as sourced effects, and never revert:

| Role | Lasting | One-off |
|---|---|---|
| all | | obituaries in every paper (own paper mourns, hostile ones gloat); player deed: journalist -30, leader -50, magnate -40 standing, heat at the seat; factions hostile to them warm to you |
| journalist | their paper keeps 35% of its runs and price influence; a rival paper takes over their beat | |
| leader | faction markets 5% dearer; police wanted in its systems x0.7; squads hold at each stop half as long; authored stance changes (`stances`) | their goods +40% across the faction, fading over 6h |
| magnate | their facilities keep 40% of output | their goods +60% at their works, fading over 6h |
| CEO | the company's police x0.7 and holds halved, like a leader; their facilities keep 40% of output | their goods +60% at their works |

Extra hand-authored effects go in a notable's `extra` list, in the same shape.

## The ledger (`src/worldstate.lua`)

The rule: nothing changes the world directly. An event sets a flag (`notable.<id> = dead`), writes to an append-only log, and applies effects. Lasting effects are modifiers tagged with their source, and systems ask for them:

- `WS.mul(u,'output',station,facility)` in `I.scale`
- `WS.mul(u,'price',station,item)` in `Markets.price`
- `WS.mul(u,'outlet_reach',outlet)` in the news; `WS.beats(u)` behind `News.beat(u,o)` and `News.covers(u,o,area)`, the only way any code asks what a paper covers (both take the universe, so nothing reads a stale or global copy)
- `WS.mul(u,'patrols','faction:<id>')` in `S.policeWanted` (fewer police arrive; the ships already serving stay until lost)
- `WS.mul(u,'inspections','faction:<id>')` in the squad sweep hold time

The lookup index is rebuilt only when an effect is added: per target and place it holds the product of everything that applies, with faction-wide effects already copied onto each of the faction's stations. A lookup is one or two table reads. The log keeps only its newest 200 lines (`WS.T.logMax`), since nothing in the game reads it; flags and effects hold everything that matters.
- stance effects call `Rep.setStance`, which is saved with reputation

`where` can be a station, an outlet, or `faction:<id>` (every station the faction owns). `WS.validate` checks every id an effect names. The test runs it over the whole cast, so a renamed station, item or facility fails the build. F1 debug panel, "Notables and world state": where everyone is, the next summit, a button to call one now, every flag, every lasting effect by source, and the log.
