# Roadmap: where Threshold is heading

The backlog lists items; this page says where they lead, in what order, and
what today's code must not do so it doesn't block them. It is a direction,
not a schedule. Items carry backlog ids (`B-###`); the **open questions** at
the end are the person's to decide, and nothing here should be built on an
assumed answer to one of them.

Last written: 2026-12-09, against `main` after PRs 234 to 236.

## The game we are building toward

A solar system that runs on its own: four powers held in equilibrium by
trade that rides their cycler loops, a cartel living off their habits, and
companies living off their contracts. The player is one operator among
thousands of A-Life NPCs doing the same jobs on the same board. Over a long
game the player's leverage grows from one ship, to a small fleet and some
property, to a position the powers have to reckon with, and the world shows
it through prices, news, standing and the people at the bar, never through a
script.

Four pillars, each built on the one before:

1. **The working system** (mostly built): flight, docking, cyclers, a
   price-driven economy, A-Life on one job board, saves.
2. **A career inside it**: work that comes from real state (task layers,
   combat contracts), places to spend time when docked, standing that opens
   and closes doors.
3. **Property and leverage**: owning ships that work for you, stalls,
   satellites, berths, and later production, all paying the same rent, fuel
   and risk as NPCs.
4. **Politics you can push**: each power's signature mechanic, the Brand as
   a full faction, crises, crackdowns and the commission at Providence
   (Providence), reacting to what the player and NPCs actually did.

## Planned systems, in order

Each phase starts only when the one before holds up in a 12-hour soak. Inside
a phase the order is a suggestion.

### Phase 1: close the core loop (the backlog's "Now")

| Item | What it needs first | Why it comes now |
|---|---|---|
| B-015 slowdown after fights | nothing | every later system adds entities; a leak now multiplies |
| B-004 task layers and picker | event bus and fight log (built) | the source of all player work; combat contracts and the director plug into it |
| B-010 combat contracts | B-004's simulation layer | the shooter half of the game has no board work yet |
| B-005 director attention nudge | B-004's picker | pacing without scripted spawns (design rule 6) |
| B-063 cycler polish | nothing | cyclers are the rhythm of play; they must read well before content rides them |
| Economy balance (B-021, B-022, B-048) | nothing | NPC haulers and miners must make a living before the player competes with them for property |

### Phase 2: a career when docked

| Item | What it needs first |
|---|---|
| B-027 venues (rest area: job board, people, rumours) | B-004 (the board it shows), `src/events.lua` (rumours) |
| B-064 talk cards and NPC memory of the player | B-027; goodwill per NPC (built) |
| B-034 per-faction berth rent | nothing (design ready in `notes/designs/berth-rent.md`) |
| B-032 life aboard cyclers | B-027's venue framework, so a cycler is just another venue host |

### Phase 3: property and fleets

| Item | What it needs first |
|---|---|
| B-065 hired ships: the player's own A-Life records working the board | B-022 (NPC haulers profitable), berth rent, task layers |
| B-066 player-owned production (a leased works or module line) | supply chain rule 7 ("player industry will close the gaps"), B-048 |
| B-067 loans and debt | accounts per faction (built); prerequisite for B-049 and B-054 |

### Phase 4: the powers' politics

| Item | What it needs first |
|---|---|
| B-050 a signature mechanic per power (Jove berth arrears = B-034) | phase 2 venues and phase 3 debt, which most candidates use |
| B-006 the Brand as a full faction, with B-049 debt bondage | B-067 loans and debt; contraband heat |
| B-019 police raids | B-006 heat; crisis system (built) |
| B-055 the Providence commission | per-power freight volume through Providence (Providence), which the soak log can already count |
| B-053 the Concern as war profiteer, B-054 debt between powers | B-067; world state (`src/worldstate.lua`) |
| B-068 lore economics written per faction | nothing; should land before phase 4 so mechanics match it |

### Later, unordered

B-033 interplanetary travel without cyclers (see open question 1), B-008
capital ships as stations, B-009 ship size classes, B-013 editor pass, the
fifth faction ([alife-design.md](npc/alife-design.md#the-fifth-faction-not-built)).

## Guardrails for today's code

These are the decisions that, if broken now, make the phases above expensive.
Treat a change that breaks one as needing a note in its PR.

1. **The player is an A-Life participant, not a special case.** Anything the
   player can own or do (ships, stalls, contracts, debts) should be a record
   or board entry an NPC could also hold. Hired ships (B-065) then come almost
   free. Avoid `if isPlayer` branches in economy and job code; put the
   difference in the UI.
2. **Every task points at real records and resolves against what happened.**
   New quest or contract types read state through ids and write only through
   the levers in [alife-design.md](npc/alife-design.md#task-generation). No
   quest-only entities that the offline sim can't see.
3. **Money moves between accounts; it isn't created or destroyed.** New fees,
   fines, rent and wages go through `src/accounts.lua`, so faction treasuries
   stay meaningful for debt (B-067) and the commission (B-055).
4. **Faction behaviour is data on the faction, not code per faction.** Berth
   rent, scanning (`T.policeNoScanner`), drug bans and stance are already
   dials; keep new per-power rules as dials in `src/tuning.lua` or
   `src/reputation.lua` so signature mechanics (B-050) are configuration plus
   one module each.
5. **Owners, not hardcoded places.** Cycler loops, stations and areas carry an
   owner faction; code should ask the owner rather than test names, so
   ownership can change hands later (open question 3).
6. **Events for everything that happens.** Arrivals, deaths, trades, fines,
   impounds and crises go on `src/events.lua`, online and offline alike. News,
   rumours, the director and NPC memory all read that one stream.
7. **Venues are hosts, not screens.** Stations and cyclers both declare
   `venues` as data; a venue's logic doesn't know which kind of host it is in.
8. **Saves are records plus a version.** New persistent state lives on records
   or in `World` save tables, and bumps `Save.VERSION` (there are no upgrade
   steps). Don't keep long-lived state on Box2D bodies or UI tables.
9. **One rule set online and offline** (design rule 2). A feature that can't
   be rolled offline isn't finished.
10. **Station names with locations, and station ids as keys.** Never key logic
    on a display name; names are placeholders.

## Open questions for the person

Each of these changes what gets built. Recorded here so nobody guesses.

1. **Private interplanetary travel (B-033).** The lore says there are no
   private interplanetary drives, yet the lane code is kept for boosters. Does
   the player ever travel between planets without a cycler, and if so, what
   does it cost in lore terms?
2. **How far does the player climb?** Does the career end at a fleet and some
   property (phase 3), or can the player hold a station, a seat on the
   Providence commission or a cycler loop?
3. **Can territory change hands?** Are faction holdings fixed for the game,
   or can wars, debt or the commission move stations and loops between owners?
4. **Is there open war?** The equilibrium says no power can afford one. Is
   that a law of the game or a state the simulation can break?
5. **Player industry.** Lease a works that already exists, or build new
   stations and facilities?
6. **Signature mechanics** for the Estates, Zhuhai and the Diwan (B-050). The
   lore suggests invitations and favour, quotas and sabotage accusations, and
   embargo and courtesy; which one per power?
7. **Joining a side.** Can the player enlist with a power or the Brand (ranks,
   exclusive work), or stay a free operator who only earns standing?
8. **Docked interiors.** Venues are decided as menu rooms; is a walkable
   interior ever on the table, or permanently parked?
9. **Story.** Is there any authored arc (an opening, a crisis), or is it
   fully emergent with only the director nudging?
10. **Drug prices (B-061).** Is the near-double price the intended contraband
    premium?
