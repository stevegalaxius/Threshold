# Captains: who they are, what they remember, how you talk to them

Every A-Life NPC is a captain the player can hail, talk to, hire and build a
history with. This doc covers the identity layer (origin, name), the memory
layer (history), and the conversation layer (hailing, facts, the Captains
tab, recruiting), and how to build on them.

It's a **scaffold**. Several systems it touches are unfinished (quests,
wants, squad orders), so it's built to grow without rewrites:

- **Registries, not wiring.** History kinds, fact kinds and origins are
  each one table. Adding or removing an entry is a one-place change.
- **Tolerant saves.** Everything lives as plain tables on the A-Life record.
  Readers skip kinds they don't know, so old and new saves both load.
- **Made from the record id.** Origin, name and which stories a captain read
  are derived from `r.id`, never the world's random stream, so they're the
  same online and offline and never shift the simulation.
- **Thin reads into other systems.** Captains reach squads, quests, news and
  reputation only through their public calls.

## Identity: origin and name

`src/origins.lua`, data in `data/origins.lua`.

Origin is **where a captain comes from, not who it works for**. It's fixed for
life. Affiliation (`r.affiliation`, `Rep.crewFaction`) is separate and can be
anything: a Zhuhai commoner can haul for the Concern, owe Black Hexagon money
or run product for the Brand. Origin should lean a captain's choices a little
and never decide them. The gap between the two is where character vignettes
come from.

| Origin | Share | Sub-origins |
|---|---|---|
| Estates | 20% | Earth-born, Venus-born |
| Zhuhai | 20% | Heavener, Commoner |
| Jove | 20% | Ganymedean, Olympian, Callistan, Europan |
| Diwan | 20% | Diwani |
| Bowman | 10% | Bowman-raised |
| Providence | 10% | Providence-born |

Companies and the cartel (Ceres Concern, Black Hexagon, the Brand) are
employers, not origins. Bowman and Providence are the odd minorities:

- **Bowman-raised:** plain-living, communal, devout about the company's way.
  Ones who left carry it: stiff about procedure, uneasy with excess.
- **Providence-born:** cosmopolitan, worldly, fast-talking, argumentative,
  at home with every embassy's gossip and loyal to none.

Write these as temperament and outlook. Names and lines must read as people
from these places, never as ethnic caricature.

**Seeding.** `O.ensure(r)` runs on first read. A captain whose home system
belongs to an origin's power is from there `T.originHomePull` of the time;
the rest are drawn by share across everyone, so the mix stays close to the
table (the test checks it).

```
r.origin  = { id = 'jove', sub = 'europan' }
r.captain = { given = 'Kofi', family = 'Mensah', callsign = 'Clock' }
```

Readers: `O.label(r)` ("Jove, Europan"), `O.fullName(r)`, `O.display(r)`
(`Kofi "Clock" Mensah`). Callsigns come mostly from the line of work
(`data/origins.lua`, `callsigns`).

**To add an origin or sub-origin:** add an entry to `O.origins` with `share`,
`areas` (the `Rep.AREAS` factions that pull toward it) and its name pools.
Existing captains keep what they have, because origin is saved once it's made.

## Memory: history with the player

`src/npc_history.lua` (the start of B-074).

```
r.history = { log = { {clock, kind, n}, ... }, totals = { [kind] = n } }
```

The log keeps the last `T.historyKeep` entries. The same kind within
`T.historyMerge` folds into the last entry (`n` counts), so a long fight is
one line. Totals count forever.

| Kind | Tone | Written by |
|---|---|---|
| `rescued` | good | `src/quests.lua` (rescue quest done) |
| `shot` | bad | `Rep.shipHit` |
| `hired` | | `Squads.hire` |
| `released` | | `Squads.dismiss` |
| `quit` | bad | `src/squads.lua` payroll (unpaid or poached) |
| `robbed_you` | | `src/robbery.lua` (a pirate record robbed you) |

**To add a kind:** register it in `H.KINDS` (`tone`, `text`) and call
`H.note(u, r, kind)` where the thing already happens. Read with
`H.count(r, kind)` or `H.lines(r)`.

What reads it so far: the Captains tab profile ("Between you"). Planned:
openers, prices, whether a captain answers or calls you, whether it signs on.

## Conversation

### Hailing in flight

`src/npc_chat.lua`, script `src/dialogs/chat.lua`, window `src/ui/comms.lua`.

C with no hail waiting calls the A-Life ship nearest the cursor, else the
nearest to you (`T.hailRange`). Before a channel opens:

- **Ignored** (no channel, a "No answer" toast): docked ships, outlaws
  (wildcats, raiders), or a captain you hung up on in the last `T.chatRehail`.
- **Refused:** a hostile captain says one line and cuts the channel.
- **Busy:** fighting or on approach, it answers in one line and carries on.
- Otherwise it **stops to talk**: `AI.think` holds its job and keeps station
  on you (`Chat.holding`) until the call ends, then it resumes.

Closing the window on a call you made hangs up (`Chat.hangUp`). Calls opened
by others (patrols, pirates) stay on their chip until their timer runs out.

### What a captain says

No small talk. "What have you seen?" gives the best fact the captain hasn't
told you yet (`Chat.FACTS`, each a function that adds `{key, kind, vars,
mark, score}`):

- its own job: cargo, route, prices at both ends
- wildcat crews in this system, found or not
- police heat on you here, and its faction's opinion of you
- sometimes a story the papers ran about this system (whether it read a
  given story is fixed per captain and story)

A captain tells each fact once and forgets after `T.chatRest`. With nothing
left, the row disappears. A fact with a place offers "Mark it" (nav strip).
Wording is templates per fact kind in `data/chat.lua`.

**To add a fact kind:** append a function to `Chat.FACTS` and add its
templates under `C.fact` in `data/chat.lua`.

### The Captains tab (docked)

`src/ui/captains.lua`: a first step toward the bar (B-027). It lists every
captain docked at this station (`Chat.station`: live ships, or a stand-in
entity for records that aren't awake), with your hires first. Picking one
shows its profile (origin, ship, what it's doing, home, hold, "Between you").
**Talk** opens the conversation in the tab. Picking someone else, leaving the
tab or undocking ends the call.

### Recruiting

"Business" then "Fly with me": the captain names a wage (`T.hireWage` scaled
by ambition) and a signing fee (`T.hireFeeHours`). It refuses if it thinks
poorly of you (`T.recruitMinAttitude`), is police, leads its own crew, or
your squad is full. Accepting calls `Squads.hire`. For a hire, the menu row
is "Orders" instead of "Business" (orders, and "You're released").

## Hires

`src/hires.lua` is the part of the player's squad that needs a live ship or
an order; pay, loyalty and the offline plan stay in `src/squads.lua`
(`S.hire`, `S.dismiss`, `S.payroll`, `hirePlan`). Up to `T.hireMax`.

- **Your side.** `Squads.hiredBy(u, r)`; `Combat.allied` counts the player
  and its hires as allies, so neither locks or damages the other. A live
  hire's target (`Hires.target`, through `Squads.sharedTarget`): the ship
  you told it to take, else whoever hit you in the last `T.squadHitMemory`
  seconds, else your lock if you're fighting it. `Squads.attackedAlly` makes
  those fair game in `Security.hostile`.
- **On your wing.** `AI.wing` (`src/ai.lua`) flies a following hire to its
  slot in a wedge behind you (`Hires.slot`, `T.hireWingBack`,
  `T.hireWingSpread`) matching your velocity, round rocks (`Nav.steer`), and
  breaks off a fight that strays past `T.hireLeash`. Not fighting close by,
  not docked: else the usual AI runs. A hire on a call keeps flying.
- **Flying with you** (`r.escort`, `Hires.update` each step of the map
  you're in). A following hire awake within `T.hireEscortRange` of you
  travels with you: at every crossing you make (out into system space and
  back into a bubble, onto a lane and off, into a cycler's hull map and out
  at the next stop, a save and a load) its ship is taken into your new map
  beside you, rebuilt there from its record as your own ship is (each map
  is its own physics world). Its record is a plain idle record at the graph
  node nearest you (`Hires.place`: in system space the planet's map, whose
  frame the space shares; on a lane the far end's gate; aboard a hull its
  station), so nothing else needs to know. Docked aboard a cycler you ride
  together: they hold where they are in the hull's map till you come out.
  It ends when you dock anywhere else (they dock with you), when the hire
  is told to hold, dock or go home, or when it's more than
  `T.hireEscortRange` off when you cross (it's never moved to you: it stays
  where it is and flies after you); it starts again once it's back on your
  wing. On your map a hire is never put to sleep for distance
  (`updateTrafficBodies`), and `AI.wing` uses the afterburner to catch up
  (`T.hireCatchUp`). More than `T.hireNavFar` off its slot in a planet's
  map it flies a way on the nav mesh toward it (`AI.hireWay`), round the
  planet and through the thinner rock rather than straight
  ([space-nav.md](../world/space-nav.md)).
- **Catching up.** A hire not flying with you routes offline to
  `S.playerNode`: your dock, else `Hires.place`. Docked with you, they
  launch when you do. On a cycler's hull it waits where it is and routes to
  where you get off.
- **Untested: cyclers.** Hires riding a cycler with you (boarding, the
  ride, getting off) has only had one bridge run, not a playtest; it waits
  on the cycler fixes. Check it once those land.
- **Orders** (`r.hireOrder`, saved; the plan follows them offline too):
  follow (default), hold (`r.hireHold`, the node where it was told, and the
  exact point while live), dock (`r.hireDock`: your station, else the
  nearest), home (`npc_home`). "Attack" isn't kept: each live hire takes
  your current lock (`e.hireTarget`) until it's gone. Given to one hire from
  its hail (Orders), or to all with **V** (`src/ui/squad.lua`, keys 1-5).
- **Roster.** V in flight: each hire's name, ship, where, loyalty and status
  (`Hires.status`, `Hires.where`). Docked, the Captains tab's right pane
  with no one picked shows the squad wherever it is and the ones you lost.
  Green corner brackets with the callsign mark hires on screen, and an open
  arrow at the edge when off it (`src/hud.lua`).
- **Deaths.** A hire found dead on the squad update is reported once
  (`Hires.lost`, `u.hireLosses`, toasted by `Hires.flush`); quits and
  poaching are reported the same way. When you die (B-064), each hire loses
  `T.hireDeathLoyalty`; any at zero walks out (history: quit). The rest hold
  by your wreck (`r.hireGuarding`) and come back to you when you wake.

## Where this is going

A prototype of a fuller conversation system, set aside for later, is in
[captain-conversations.md](captain-conversations.md).

The design is in the project's design doc (captains with stakes: wants,
deals, history and voice). In order:

1. Hires that fly and fight with you, with a few orders (built, above).
2. History-aware openers, and a patience limit on held calls.
3. Dialog traits (warmth, greed, honesty, pride) next to the work traits.
4. **Wants:** a captain wants something real from its situation (fuel,
   escort, offloading cargo, payback). Deals become quests with the captain
   as giver, and other NPCs can meet the want too (online and offline alike).
5. Origin leaning choices: sympathies, who it crews with, where it settles.
6. Quest rows through `Comms.extend`, ready for B-069.

## Tests

`tests/hail.lua` (run by `love . --test` and `love . --commstest`): facts told
once, marking, recruiting, holding for a call, busy, ignored and refused
hails, hanging up, the Captains tab, history folding and unknown kinds, and
origins fixed per record with the population split. `tests/hires.lua` (same
runs): hires allied with the player, taking its attacker and its target, the
wing slot, the five orders from code and from the hail, the lane's far end,
and the player's and a hire's death.
