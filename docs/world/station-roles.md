# Station roles and outposts

Every station carries two labels in `src/world_layout.lua`: `role` (what it
is for) and `size` (`major` or `minor`). They are labels for the map, the
editor, news and `docs/stations.md` (its Role column). The game does not fill
anything in from them. What a station actually does still comes from its
`services`, `facilities`, `uses` and `residential`, set by hand.

Two rules read `size`:

- `Stakes.strategic` (`src/stakes.lua`): a minor station is never strategic,
  so it sells whole. A habitat under `T.stakeStrategicHomes` homes isn't
  strategic either (Charterhouse (Tombstone)).
- Placement: minor stations live in outposts (below) or, like Ahuna Watch
  (Ceres quarry, Ceres), on a grid beside a major station.

## Roles

These are templates: what a station of a role and size normally has.
Stations may differ.

| Role | Major | Minor | What it adds |
|---|---|---|---|
| residential | habitat rings, the big homes | a small hab or company town | homes, food and consumer demand, passengers, crew hiring |
| research | a faction institute | an isolated lab or observatory | quest hub: projects and research assignments (B-091), a clone bay (major only) |
| shipyard | the main yards | a small yard: repairs, refits, a used lot | hull and module sales |
| industrial | smelters, factories | a workshop, a small farm or greenhouse | production (small when minor) |
| mining | mines, quarries | an ice or rock camp | buys ore, sells fuel and water |
| trade | logistics hubs | a trading post or freeport | full market, stalls, warehousing; a freeport has a clone bay |
| patrol | a faction base | a patrol post out in the space | police and hunters, bounty board |
| salvage | a breakers' yard | a scrapper's yard | buys wrecks and scrap, sells cheap used parts |
| customs | a moon's or planet's link to its surface | never minor | the surface's goods up and down |

## Outposts

An outpost is a small bubble map (`T.outpostRadius`) out in a planet's system
space, holding one minor station. They are authored in `Fields.outposts`
(`src/fields.lua`): parent planet, bearing at clock 0, distance, rock, and
`whale` for the one with the whale in it, and `buoys = false` for one you
reach by flying the bearing instead of a buoy chain. Each becomes a `Fields.moons` entry with `outpost = true`, so it turns
with the wheel, stages, hands off and saves like a moon. Differences from a
moon:

- It links to its planet only, never to the moons round it
  (`Fields.spaceLinks`), so it never breaks up a moon's chain.
- A bare link (`buoys = false`) has no buoy chain, on the map or in the space.

Its station is in `src/world_layout.lua` under the outpost's id, its owner in
`Rep.AREAS` (`src/reputation.lua`; independents have none) and its market in
`data/markets.lua`. Tombstone's Spur holds two stations, linked to each other
in `W.navigation.spur`.

Not built yet: outposts that are uncharted until you hear of them (all are
charted for now), research projects at the labs (B-091), and salvage yards
that break wrecks into materials (they buy and sell like any market).

## Traffic at outposts

- **Homes** (`src/npc_home.lua`): the home picker counts an outpost's station among its planet's own, with `T.outpostHomes` homes each, whatever the station's `uses`. A free one is taken first, as a residential home is, so NPCs of the planet (not its police) settle there, work the shared board and come home between jobs.
- **Refuel stops** (`Upkeep.outpostStop`, `src/upkeep.lua`): a ship that needs fuel takes an outpost of its planet when the outpost is nearer over the nav mesh than any station in its region. The fuel range check counts outposts too.
- **Raids** (`W.outpostRaid`, `src/wildcats.lua`): on `T.wildcatOutpostRaidChance` of sorties, a wildcat crew flies to an outpost of its planet that it guesses would pay (`Shake.guess`: its read of the guns, off by up to `T.shakedownGuess`, so it is sometimes refused), skipping military posts, pirate havens and cartel stations, and shakes it down (below). The sortie's time starts when the crew gets there. Paid offline, it takes the goods home to the hoard. Paid live, it stays to scoop up the loose cargo before heading home. Refused, it stays out raiding until the sortie is up.

Tested in `tests/outposts.lua` (`love . --test outposts`). Tested with the shakedowns in the same file. `love . --probe outposts` counts homes, visits and fuel stops per outpost.

## Station guns and shakedowns

**Guns** (`src/station_arms.lua`):
- A design's `turrets` are its guns on hardpoints, authored in `data/stations/<layout>.lua` and edited in the station editor, each with its own weapon. `tools/stations/hardpoints.py` wrote a first set onto the designs that had none.
- How many of them a station mans comes from a formula on the station itself: its role, size and uses, plus a roll on its id. Most stations man one or two, military posts and pirate havens more, never over `T.stationArmsMax`. Their damage together stays under `T.stationDpsMax` (300), and their turrets turn no faster than `T.stationTurretTurn`, so a quick ship can outrun them. Only manned guns are drawn, so what you see on a station is what fires. A station entry in `src/world_layout.lua` can set `arms = n` by hand.
- `love . --probe station_guns` lists every station's guns and firepower.
- Guns fire real rounds from the station's magazine (`u.stationMagazines`, saved), online and offline (`Arms.spend`). Each economy minute the magazine tops up from the station's own shelves (`Arms.refill`, booked as use through `E.consume`). When the shelves are empty it records demand instead, so the armory orders the ammo and freight brings it. A gun with no rounds counts for nothing (`Arms.dps`).
- The online guns (`Game:armStation`), offline fights (`E.stationDps`) and shakedowns all read the same guns.

**Shakedowns** (`src/shakedown.lua`) follow one rule for NPCs and the player. A demand opens a standoff (`u.standoffs`, saved) at the station:
1. The station calls its faction's police straight away (`Squads.call`) and works out when the first squad gets there.
2. Until the deadline (`T.shakedownWindow`), it keeps weighing three things (`Shake.weigh`):
   - its guns (with rounds) against the demander's
   - whether its police are already at the station, or will get there before the deadline
   - pressure: the demander's fire on it (`Shake.hit`, from `Game:damage`), where `T.shakedownPressure` damage matches its full nerve
3. Its stance follows from those:
   - `refuse`: a military post, a station that outguns the demander by `T.shakedownStandFirm`, or police at the station. It ends the standoff.
   - `pay`: pressure has beaten its nerve, so it gives the whole share (`T.shakedownShare` of each shelved good).
   - `stall`: help will arrive before the deadline, so it plays for time.
   - `counter`: it offers a cut, which grows the harder it's pressed.
4. At the deadline a pay is paid, a counter pays its cut, and a stall is a refusal.
5. The demander can take what's on offer (`Shake.accept`), back off (`Shake.backOff`), or press by firing on the station. Firing makes the station's own guns answer, from the grudge every station already keeps.

Paying pushes the goods out of the airlock as loose cargo tagged stolen, no more than the demander's hold could take. The demander has to pick them up, and anyone else can take them first. Offline, the goods go straight into the record's hold.

Afterwards, whatever the outcome:
- The station bars the demander from docking for `T.shakedownBar`, in both `Access.canDock` and the docking tractor.
- An NPC demander goes in the station's aggression ring.
- The player gets heat at the station (`T.shakedownHeat`) and loses standing with its owner (`T.shakedownStanding`).
- The shakedown goes in the history (`shakedown`) and the news.
- The station can't be shaken down again for `T.shakedownCooldown`.

**The player** presses C with no ship in hailing range. The station answers through `src/dialogs/shakedown.lua`, whose lines follow its stance as it changes.

**NPCs**:
- A live NPC presses by flying at the station and firing: while its standoff is open, `S.target` and `S.hostile` in `src/security.lua` make the station its target. It takes a pay, or a cut worth `T.shakedownTakeCut` of its demand, and backs off from a stall.
- Offline, `Shake.settle` plays the same steps out at once: a window of fire both ways, then the deadline.
- Wildcats pick their outpost from a guess at its guns (`Shake.guess`), so they're sometimes refused.

Tested in `tests/outposts.lua`.
