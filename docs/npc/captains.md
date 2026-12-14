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
your squad is full. Accepting calls `Squads.hire`, and a hire can be released
the same way.

## Where this is going

The design is in the project's design doc (captains with stakes: wants,
deals, history and voice). In order:

1. Hires that fly and fight with you, with a few orders.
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
origins fixed per record with the population split.
