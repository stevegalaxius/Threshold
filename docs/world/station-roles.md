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

Tested in `tests/outposts.lua` (`love . --test outposts`). `love . --probe outposts` counts homes, visits and fuel stops per outpost.

## Docking bans

A station bans a ship that shoots it from docking for `T.dockBanTime` (30 minutes). It uses the same rule as the station's grudge in `Game:damage`, so rams, civilian crossfire and its own drones don't count. The player is also refused anywhere its standing with the owner is hostile, and gets a "DOCKING REFUSED" toast. The bans are in `src/npc_access.lua` (`Access.ban`, `Access.unban`, `Access.banned`; `u.dockBans`, saved). NPCs meet them through `Access.canDock`, and the player at the docking tractor (`src/docking.lua`). Offline NPCs never shoot stations, so the rule is the same both ways.

## Station parts for quests

`src/station_acts.lua` holds things a station can do, or have done to it, that nothing in the simulation uses on its own. They were kept from the shakedowns (taken out, B-140) for quests and scripted moments:
- `Acts.callPolice`: calls the owner's police to the station and says when the first squad should arrive.
- `Acts.policeAt`: tells whether the owner's police are at the station now.
- `Acts.handOver`: moves goods off the shelves to a ship, either a share of each good or set counts, no more than the ship's hold takes. When both are in the map, the goods go out of the airlock as loose cargo (`Acts.eject`); offline, they go into the record's hold. The player's hold is never filled from afar.
- `Acts.inReach` and `Acts.hail`: find the station in hailing range and open a comms script with it.
- `Acts.attack` and `Acts.standDown`: set an NPC on a station. A live ship of it targets the station and fires (`S.target` and `S.hostile` in `src/security.lua`).

Tested in `tests/station_acts.lua` (`love . --test outposts`).

## Station guns

**Guns** (`src/station_arms.lua`):
- A design's `turrets` are its guns on hardpoints, authored in `data/stations/<layout>.lua` and edited in the station editor, each with its own weapon. `tools/stations/hardpoints.py` wrote a first set onto the designs that had none.
- How many of them a station mans comes from a formula on the station itself: its role, size and uses, plus a roll on its id. Most stations man one or two, military posts and pirate havens more, never over `T.stationArmsMax`. Their damage together stays under `T.stationDpsMax` (300), and their turrets turn no faster than `T.stationTurretTurn`, so a quick ship can outrun them. Only manned guns are drawn, so what you see on a station is what fires. A station entry in `src/world_layout.lua` can set `arms = n` by hand.
- `love . --probe station_guns` lists every station's guns and firepower.
- Guns fire real rounds from the station's magazine (`u.stationMagazines`, saved), online and offline (`Arms.spend`). Each economy minute the magazine tops up from the station's own shelves (`Arms.refill`, booked as use through `E.consume`). When the shelves are empty it records demand instead, so the armory orders the ammo and freight brings it. A gun with no rounds counts for nothing (`Arms.dps`).
- The online guns (`Game:armStation`) and offline fights (`E.stationDps`) read the same guns.

Tested in `tests/outposts.lua`.

