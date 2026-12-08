# Cyclers

Cyclers replaced the mass drivers and planet lanes as the way between
planets: huge stations on permanent loops, each going round its loop one
way forever. At each stop a cycler makes a pass through the planet's
system space ([open-space.md](open-space.md)); then it rides to the next
stop. Built in stages; this page says what exists now (what's left is
B-032).


## Code map

Cycler code lives in three files. Everything else only asks them.

| File | Owns |
|---|---|
| `src/cyclers.lua` | The hulls themselves: loops and schedule (`Cyclers.trip`, `departuresFrom`, `nextDeparture`), where a hull is at a clock (`Cyclers.at`, `passing`), its pass through a planet's space (`passPoint`, `boardPoint`, `alightPoint`, `lanes`, `laneFoot`), boarding speed (`boardable`), and its map (`fieldId`, `isHull`, `installMaps`). |
| `src/npc_cycler.lua` | An NPC's cycler trip, both twins in one file. Offline: the plan of segments (`CT.plan`, `start`, `hold`, `segment`, `point`, `replan`, `boarded`). Online, at the end of the file: the same plan flown for real (`CT.here`, `sample`, `aboard`, `aboardSample`, `steer`, `check`). `A.cycler*` in `src/alife_place.lua` are only names for these. |
| `src/ui/cyclers.lua` | The departures board (Cyclers tab). |

Where other systems hook in (one call each; change the three files above, not these):

| Where | What it does with cyclers |
|---|---|
| `src/travelgraph.lua` | Route edges between two planets' cycler stops, timed by `Cyclers.trip`. |
| `src/npc.lua` | An NPC waits docked until its hull is due (`CT.hold`). |
| `src/alife_bodies.lua` | Waking: a record on a cycler leg gets a body in the space (`CT.sample`) or aboard (`CT.aboardSample`). |
| `src/alife_game.lua` | Each step: `CT.check` says flying, boarded or arrived, and the ship crosses into the hull's map or the planet's. |
| `src/transit.lua` | Which neighbouring map a crossing ship goes to (`trafficNeighbour`). |
| `src/system_space.lua` | The player boarding a passing hull (`Cyclers.boardable`) and keeping the space while aboard. |
| `src/fields.lua` | A hull's map moves with the hull (`Fields.bodyCenter`). |
| `src/docking.lua` | Docking at a hull's station; NPCs stay docked until their stop. |
| `src/hud.lua`, `src/ui/localmap.lua`, `src/ui/cargo.lua` | Showing hulls and where you are on a loop. |

Tests: `tests/space_traffic.lua` flies an NPC from the stop to boarding;
`tests/trip_twin.lua` checks that a woken ship flies the same way as its
offline plan (the cycler fly-out included).

## Built: loops and the schedule

- **Loops** are data, in `data/cyclers.lua` (`cyclerLoop { ... }`,
  registered by `src/data.lua`): the planets a loop calls at in order, its
  owner faction, its `cadence` (seconds between departures from any one
  stop), berths (ships) per departure, and optionally how many `hulls`
  run it. The nine loops there are a working draft:

  | Loop | Stops | Owner |
  |---|---|---|
  | Estates loop | Earth, Venus, Mercury, Antichthon | Estates |
  | Ring loop | Earth, Mars, Providence | Providence |
  | Bowman charter | Earth, Providence, Uranus | Bowman |
  | Zhuhai works loop | Mars, Ceres, the Shoals, Jupiter | Zhuhai |
  | Jovian loop | Jupiter, Mars, Providence | Jove |
  | Garden run | Venus, Saturn, Providence | Diwan |
  | Trust run | Saturn, Neptune, Providence | Diwan |
  | Accord outer run | Jupiter, Neptune, Uranus | Jove |
  | Pluto run | Uranus, Pluto, Neptune (one hull) | Milliways |

  Providence is Ring Station's planet id `ring`, Ceres's is `belt`. The
  cartel planets (Antichthon, the Shoals) are ordinary stops.
- **Ride length** (`Cyclers.ride`, `T.cyclerRide*`): 42 s × AU^0.87, never
  under 45 s, with a flat tail past Saturn's distance up to a 6-minute cap
  at Pluto's. The distance is the planets' real one at departure
  (`Fields.distance`), so a ride is short when the two are close.
  `T.cyclerTestRide` makes every ride a fixed length for testing.
- **The schedule** (`src/cyclers.lua`) is worked out from the clock
  alone, so it costs nothing offline and saves nothing:
  - Each leg lasts its real ride (the formula above, at the distance when
    the hull leaves), and the pass through the next stop's space is part
    of it: the deep-space part is the ride less the pass, never under
    `T.cyclerDeepMin` (`Cyclers.legRide`). A pass is a slow drift in from
    the edge (the boarding window, `Cyclers.window`): 60 s in the smallest
    space (Mercury's) up to 90 s in the biggest (Saturn's), by radius
    (`Cyclers.boardTime`, `T.cyclerBoardTime`, `T.cyclerBoardTimeMax`),
    then 35 to 55 s falling toward the planet, by size (`Cyclers.fallTime`), gaining speed gradually at first, and
    `T.cyclerFlingTime` s flung round it and out (`Cyclers.passTime`).
    Short hops are padded up to a full pass plus the deep-space minimum.
  - The hulls start spread evenly round a typical lap, `lap / cadence` of
    them (or the loop's `hulls`), so a stop sees one about every cadence.
    They ride the same legs, so they keep their order. The Pluto run runs
    one hull, so Pluto sees it once a lap.
  - A hull's legs are worked out forward from before the clock's 0 and
    kept as they're found (`Cyclers.state`); a slot is a hull's leg number.
- **Pass paths** (`Cyclers.passPoint(loop, hull, t)`: position and
  velocity in the planet's system space). A pass comes in from the bearing
  of the stop it left and goes out toward the next one, both ends
  `T.cyclerApproach` past the space's edge. Around a planet it is a wide
  curve that swings round the far side of the
  planet, like a gravity assist, and stays `T.cyclerPassGap` clear of the
  planet's map all the way. In a belt system (Ceres, Providence, the Shoals) it is
  an arc in the open space above or below the band of rock: in from the
  edge, dipping toward the belt to an apex and back out to the edge
  (`Cyclers.lanes`: ten nested arcs, five each side, apex at 0.53 to 0.8
  of the radius). Each hull that calls at a belt has its own arc while
  there are enough. Its speed eases to `T.cyclerSlowSpeed` at the apex and
  back up the same way (about 7k px/s at the edge), and the boarding
  window is the middle `T.cyclerBeltWindow` of the pass round the apex.
  **Keeping clear:** a pass keeps the hull's bubble `T.cyclerBodyGap` px
  clear of every other bubble in the space (moons, quarries, hideouts),
  checked evenly along the path against where each body is when the hull
  gets there (they turn on the wheel). Around a planet it tries the plain
  curve, then the nose pushed further out, then the whole curve swung
  round a little at a time either way, and takes the first that clears;
  in a belt, its own lane, or the next one clear of the quarry and
  hideouts (`Cyclers.passMargin`).
  Over two years of passes about a quarter are moved, swung by up to
  about 1.2 rad, and none overlap (`tests/cyclers.lua`). Either way the
  speed profile is the same, and reads as a gravity assist: it only
  ever speeds up. It enters at the edge at `T.cyclerSlowSpeed` and drifts
  in at that speed through the boarding window (slow enough for any ship
  to catch, never stopped), then falls toward the planet faster and
  faster (speed v + a r^2) to the nose of the curve, and is flung round
  and out faster still. NPCs merge late in the window (nearest the
  planet) and get off at its end; they plan their flight out with
  `T.cyclerFlySettle` s and 15% to spare, so they're settled at the merge
  point before the hull comes up.
- **The hull is solid in the space.** Its station lives in the hull's own
  map, so out in the planet's space a stand-in with the same colliding
  parts rides the pass (`Game:updateCyclerHulls`, `src/system_space.lua`):
  a kinematic body moved to the hull each step, never drawn or saved. A
  ship that hasn't matched speed bumps off the hull instead of flying
  through it. It's solid only through the slow boarding stretch (falling
  round the planet and flung out it would run ships down unseen), and it
  pushes ships aside without ram damage. Hulls turn at `T.cyclerSpin` from the clock
  (`Cyclers.angle`, `clockSpin` in `Game:updateRotors`), so the hull's map
  and the stand-in agree.
- **NPCs board at the bubble's edge, not at the hull.** The merge ends
  `T.cyclerMergeLead` px ahead of the hull (`CT.mergePoint`), speeds
  matched, so the ship crosses into the hull's map well clear of the
  station. Getting off, the way in starts that far to the hull's side
  (the stop's side), and a ship undocking aboard crosses out into the space
  only once it's `T.cyclerHullClear` past the station. In a belt, a way
  from one side of the band to the other (off a hull above it, on to a
  stop or a hull below) goes up its own corridor, round outside the belt,
  and down the far corridor, never round the planet through the rock. On a cycler leg an
  NPC whose way would run into a hull in the next `T.cyclerHullLook` s
  slides off sideways (`CT.steer`).
- **Aboard during a pass** the planet's space stays loaded the whole pass
  (`Game:updateSpaceStaging`), wherever you are on the hull's map, and it
  wakes the ships out there on cycler legs (`Game:prewakeScene`), so you
  see them fly in, cross into the hull's map and dock, rather than turn
  up on the berths. A cycler's station has no hangar: everyone riding
  takes a berth (`Game:hangarFit`).
- **Hull maps.** Every hull is a small map of its own,
  `Fields["cyc_<loop>_<hull>"]` (`T.cyclerMapRadius`), with its station
  (`station:cyc_<loop>_<hull>`, no market or services yet) still in the
  middle. Its design is the loop's `layout`, by default
  `shipyard_cruciform`, for its sixteen berths. Its hangar door is on the
  atrium's south-east face, between the south and east piers, so you can
  fly straight in; NPCs ride on the pier berths, so you see them aboard. They're made from the loop data when the game starts
  (`Cyclers.installMaps`) and aren't in `Fields.list`. During a pass the
  map is a moving bubble in the planet's system space
  (`Fields.systemBubbles`): `Fields.systemOf`, `bodyCenter` and
  `bodyVelocity` follow the pass path, so crossing in and out works like a
  moon's. You only cross in once you've caught up: your
  speed within `T.cyclerBoardSpeed` of the hull's. Then you're swept
  along with it; otherwise it goes by. When the pass ends,
  the map belongs to no space: anyone in it rides along, with its edge a
  soft brake, and the next stop's space comes up when the next pass
  begins. `Fields.systemOf` has no clock, so hull maps go by
  `Cyclers.clock`, which `Game:step` sets.
- **Seeing them:** passing hulls are drawn as wheels out in the space,
  listed on the compass strip, and on the system map with their whole
  pass dotted and the time until they leave.
- **Docking aboard** is the ordinary kind: the station sits still in its
  map. You stay docked when it leaves on its ride. A cycler never becomes
  your home (where you respawn).
- **The departures board** (the Cyclers tab, `src/ui/cyclers.lua`): at any
  station in a system cyclers call at, the next three departures on each
  loop, where each goes next and when it gets in, and which are in the
  space now. Aboard, the stops ahead and when it reaches them.
- **Trips** (`Cyclers.trip(from, to, t)`): the soonest way between two
  planets leaving no earlier than t. Board a loop at its next departure,
  ride it to any later stop, and change there to another loop (the next
  one leaving at least `T.cyclerTransfer` after you get in). It's a
  search on earliest arrival, so the answer is the soonest. The fast
  suite checks every pair is reachable; the longest is Ceres to Pluto,
  about an hour and three quarters (the Pluto run's single hull).
- **Asking it:** `Cyclers.state(loop, hull, t)` (riding a leg, or passing a
  stop, with times), `Cyclers.nextDeparture`, `Cyclers.departuresFrom(planet,
  t)`, `Cyclers.arrival` (when a departure gets in further round the loop).

`tests/cyclers.lua` (fast suite) checks the data against the planets and
factions, the ride curve, and every hull through two years: stays never
under the minimum, departures on their slots, rides and arrivals agreeing,
and every pass path finite, smooth, clear of the planet's map and slow
enough to catch in the middle. `tests/open_edge.lua` catches a Ring loop
hull in Earth space, crosses into it, and rides it out of the space.

## Plan

The rest is in the design plan ("Cyclers: build plan" in the project):

2. **Passes and boarding** (built, above): each hull its own map, a moving
   bubble in the space during a pass, docked like any station.
3. **The ride** (built). Docked aboard at departure, you stay in the
   cycler's map as it leaves; at the next stop it becomes a bubble in that
   space again. Saves made aboard load back aboard. The HUD's place line
   says where the hull is ("riding to Mars, in at 1:18"). Life aboard
   (markets, bars, other ships) is phase 4.
4. **NPCs.** Built offline: every planet map has a `cycler_stop` (a gate
   on the map's edge with no fixed destination). Routes between planets go
   stop to stop (`G.plan`), and `G.transit` makes that leg a `cycler`
   transit from `Cyclers.trip`, so it gets in when the schedule says, waits
   included, with no fuel burnt. Freight and passenger AU count these legs.
   A ship docked at a station (on the planet or one of its moons) with a
   cycler to catch stays docked until it's time to go and meet the hull
   (`CT.hold`, from `go` in `src/npc.lua`; leaving `T.cyclerHoldMargin` s
   early, so any longer wait is spent docked). The A-Life inspector says "cycler:
   docked until Jovian loop 2 is due". The leg is then a plan
   (`src/npc_cycler.lua`, kept on the record as `transit.plan`), worked
   out when it starts:
   - **wait** where it is (at the stop, or where it got off its last
     hull) until it's time to fly out: never out on a pass with no hull
     in sight;
   - **fly** from the stop round the planet's map (never back across it,
     `T.cyclerStopClear` outside) and round every moon, quarry and hideout
     on the way (`T.cyclerMoonClear` outside its map, where it will be
     when the ship gets there), at `T.cyclerFlySpeed` (it boosts; a ship
     that cruises faster keeps its own speed), to a point on the hull's pass ahead of
     the hull, there just as its slow stretch begins;
   - **merge**: along the pass, speeding up evenly from there
     (`T.cyclerMergeRun`), so the hull comes up behind it just as their
     speeds match, and it's aboard (`CT.mergePoint`). Each ship merges to
     one side (up to `T.cyclerMergeSide`) and from its own distance (up to
     `T.cyclerMergeSpread` more), by id, so ships for one hull don't stack;
   - **ride** the hull to the slow stretch where it gets off;
   - **fly** round to that planet's stop (changing loops repeats fly,
     merge, ride).
   The record is wherever its plan puts it (`CT.point`), and the leg gets
   in when the plan ends. Online, out in that planet's system space, the
   ship flies the same plan (`CT.steer`, `CT.check`, steered
   from `src/ai.lua`): timed along its way out, then the planned merge
   point and speed, pulled back to it when off. It goes aboard once it's
   inside the bubble and within `T.cyclerBoardSpeed`; the ship goes and
   the record rides on. A ship still outside when the hull leaves books
   again from where it is. At the far end it flies round to the stop and
   crosses into the planet's map, on with its next leg. The inspector's
   "Driven by" line says where it is ("cycler: matching speed with …",
   "cycler: aboard …, off at Mars in 4:10"), with `cycler` trace lines;
   the debug overlay on a system map draws it. `tests/space_traffic.lua`
   follows one from Jupiter's stop through its merge to boarding, checks
   a missed pass rebooks, follows one off its hull into Jupiter's map,
   and holds one docked at Olympus (Jupiter) until its hull is due.
   Aboard, online: a ship that boards beside you crosses into the hull's
   map and docks on one of its piers' berths (cycler stations put ships
   on berths, not in the hangar: `parking` in `src/docking.lua`).
   A record riding a hull whose map is loaded (you're aboard, or it's
   passing beside you) wakes docked there (`CT.aboard`). It stays
   docked, its record still on the cycler leg, until the hull is at the
   slow stretch where it gets off (`traderCanDepart`), then undocks, flies
   out of the bubble toward the planet and crosses into the space, on
   with its plan. Each departure takes `berths` ships (data, default 12):
   a plan books a berth on each hull it rides (`u.cyclerBookings`) and a
   full departure is passed over for the next.
5. **Freight and passengers** on cycler legs: carried by the ships riding
   them, in their own holds (the cycler carries ships, not cargo).
6. **Removal** (built). Planet maps have no mass drivers, so the orrery
   (the driver's targeting window) and driver fares are gone. Ships leave
   and arrive by a cycler stop: each planet has several round its map's
   edge (top and bottom for belts, eight elsewhere), and a ship uses the one
   nearest where its hull's pass enters or leaves (`Cyclers.stopNear`). The planet lane code is kept but nothing
   launches onto one: it's the skeleton of a later non-cycler way between
   planets (rocket boosters or the like, B-033). Every quest site
   (`data/sites.lua`) now sits out in its planet's system space like a
   wildcat hideout: pocket 1 is a body of the space, flown to and crossed
   into, with no exit gate; deeper pockets are maps of their own, reached
   by the site's acceleration gates, and a deep exit gate brings you back
   to pocket 1. The fast suite checks a three-pocket site this way.
