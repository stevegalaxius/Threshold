# Cyclers

Cyclers are the way between planets: huge stations on permanent loops, each going round its loop one
way forever. At each stop a cycler makes a pass through the planet's
system space ([open-space.md](open-space.md)); then it rides to the next
stop. What's left (life aboard) is B-032.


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
| `src/travelgraph.lua` | Route edges between two planets' cycler nodes, timed by `Cyclers.trip`. On the nav mesh a route is `place, planet A's node, planet B's node, place`: nobody flies to the nodes (see **No stops** below). |
| `src/npc.lua` | An NPC waits docked until its hull is due (`CT.hold`); one idle out at a drill or a buoy waits there the same way. Ships that do wait out in the space spread out round where they wait (`CT.waitPoint`). |
| `src/alife_bodies.lua` | Waking: a record on a cycler leg gets a body in the space (`CT.sample`) or aboard (`CT.aboardSample`). |
| `src/alife_game.lua` | Each step: `CT.check` says flying, boarded or arrived, and the ship crosses into the hull's map or the planet's. |
| `src/transit.lua` | Which neighbouring map a crossing ship goes to (`trafficNeighbour`). |
| `src/system_space.lua` | The player boarding a passing hull (`Cyclers.boardable`) and keeping the space while aboard. |
| `src/fields.lua` | A hull's map moves with the hull (`Fields.bodyCenter`). |
| `src/docking.lua` | Docking at a hull's station; NPCs stay docked until their stop. |
| `src/hud.lua`, `src/ui/localmap.lua`, `src/ui/cargo.lua` | Showing hulls and where you are on a loop. |

Tests: `tests/space_traffic.lua` flies an NPC from Io's station to boarding and back off the hull toward Io;
`tests/trip_twin.lua` checks that a woken ship flies the same way as its
offline plan (the cycler fly-out included).

## Loops and the schedule

- **Loops** are data, in `data/cyclers.lua` (`cyclerLoop { ... }`,
  registered by `src/data.lua`): the planets a loop calls at in order, its
  owner faction, its `cadence` (seconds between departures from any one
  stop), `berths` (ships aboard on any one leg), and optionally how many `hulls`
  run it. The nine loops there are a working draft:

  | Loop | Stops | Owner |
  |---|---|---|
  | Estates loop | Earth, Venus, Mercury, Antichthon | Estates |
  | Ring loop | Earth, Mars, Providence | Providence |
  | Bowman charter | Earth, Providence, Uranus | Bowman |
  | Zhuhai works loop | Mars, Ceres, Tombstone, Jupiter | Zhuhai |
  | Jovian loop | Jupiter, Mars, Providence | Jove |
  | Garden run | Venus, Saturn, Providence | Diwan |
  | Trust run | Saturn, Neptune, Providence | Diwan |
  | Accord outer run | Jupiter, Neptune, Uranus | Jove |
  | Pluto run | Uranus, Pluto, Neptune (one hull) | Milliways |

  Providence is Ring Station's planet id `ring`, Ceres's is `belt`. The
  cartel planets (Antichthon, Tombstone) are ordinary stops.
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
  planet's map all the way. In a belt system (Ceres, Providence, Tombstone) it is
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
- **The hull isn't solid in the space.** Its station lives in the hull's
  own map, which you cross into at the bubble's edge once you've matched
  speed; out in the planet's space the hull is only drawn, and anything
  that hasn't matched speed flies through it. (It used to have a solid
  stand-in riding the pass; that made catching a hull, and a crowd merging
  onto one, a fight with its piers.) Hulls turn at `T.cyclerSpin` from the
  clock (`Cyclers.angle`, `clockSpin` in `Game:updateRotors`).
- **No stops.** There used to be eight cycler stops round each planet's
  map edge (two in a belt), flown to before every trip and back from after
  it. With the nav mesh over the whole system they went: each planet keeps
  one hidden node (`<planet>/cycler_stop`, never drawn) only so routes have
  somewhere to change onto the cyclers. The leg to it takes no time
  (`src/alife.lua start` remembers where the ship was in `r.cyclerFrom`);
  the trip's way out (`CT.plan`) starts just clear of that station
  (`CT.fromAt`), or online wherever the ship undocked, and goes straight
  over the mesh to its merge. At the far end the way in goes to the place
  after the far node (`lane.toId`), and the ship carries on to it as an
  ordinary leg once it's in the planet's map or `T.cyclerArriveNear` from
  it. A ship changing loops waits where it got off. Old saves with the
  removed stops in their routes are rerouted by `src/world_reconcile.lua`.
- **NPCs board at the bubble's edge, not at the hull.** The merge ends
  `T.cyclerMergeLead` px ahead of the hull (`CT.mergePoint`), speeds
  matched, so the ship crosses into the hull's map well clear of the
  station. Getting off, the way in starts that far to the hull's side
  (the side the ship is going), and a ship undocking aboard crosses out into the space
  only once it's `T.cyclerHullClear` past the station. In a belt, a way
  from one side of the band to the other (off a hull above it, on to a
  station or a hull below) goes up its own corridor, round outside the belt,
  and down the far corridor, never round the planet through the rock.
- **Ways on the nav mesh.** Every way out to a merge and back in to a station
  is a route on the system space's nav mesh (`CT.navWay`, `src/space_nav.lua`,
  [space-nav.md](space-nav.md)) for the ship's own handling: down the
  cleared corridors where they serve, through the rock where that's quicker
  for it. The way's time includes the rock's slowdown (`way.time`), so the
  plan sets off early enough. The corridor-and-detour way above is only the
  fallback when the mesh has none. Online, in the rock (the terrain says
  so), a cycler ship flies as any ship there does: no faster than it can
  dodge, a plan round the nearby rock, and no afterburner; elsewhere it
  burns only when `Nav.steer` finds the way clear.
- **Crowds.** A dozen or more ships catching one hull used to fly out nose
  to tail on one way and die in each other's exhaust. Now (all by id, so
  online and offline agree): docked ships leave up to `T.cyclerHoldStagger`
  s apart (`CT.hold`); where it waits each eases out to its own place in a
  disc of `T.cyclerWaitSpread` (`CT.waitOffset`, `CT.waitPoint`), quick off
  the spot so the next one out doesn't land on it, and flies on from
  there; its way out runs in its own lane up to `T.cyclerWaySpread` to one
  side (`spreadWay`), wherever it waited. Each sets off up to
  `T.cyclerDepartSpread` s earlier than it must (`CT.lead`), flying its way
  a little slower to be there on time, so the crowd strings out along the
  way instead of leaving in one second; and it eases out from among the
  ships still waiting at no more than `T.cyclerDepartCrawl` until it's clear
  of the disc. Online, the cycler steering goes through `Nav.steer`
  like any trader's, relative to the hull's pace while merging, and a ship
  waiting only nudges (`T.cyclerWaitThrottle`) or coasts, so its burn
  doesn't scorch its neighbours. `love . --cyclercrowd` (`tests/cycler_crowd.lua`)
  flies 16 ships (`CROWD=24` for more) onto one hull from Io's station, or
  Providence's or Ceres's (`CROWD_FROM=ring` or `belt`): down through the belt.
  `CROWD_HITS=1` prints each ram. With the nav mesh, the stagger and the
  crawl out, each of the three loses 1 armour (Providence's lost 308
  before, most of it leaving the stop).
- **Aboard during a pass** the planet's space stays loaded the whole pass
  (`Game:updateSpaceStaging`), wherever you are on the hull's map, and it
  wakes the ships out there on cycler legs (`Game:prewakeScene`), so you
  see them fly in, cross into the hull's map and dock, rather than turn
  up on the berths. Small ships park in the hull's hangar, long ones on
  its berths (`Game.ridesOutside`; see The hulls).
- **Hull maps.** Every hull is a small map of its own,
  `Fields["cyc_<loop>_<hull>"]` (`T.cyclerMapRadius`), with its station
  (`station:cyc_<loop>_<hull>`, no market or services yet) still in the
  middle. Its design is the loop's `layout`, one per owner (see The hulls
  below); NPCs ride on its outside berths, so you see them aboard. They're made from the loop data when the game starts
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
- **Seeing them:** passing hulls are drawn out in the space as themselves (`src/cycler_look.lua`), never under `T.cyclerFarSize` on screen,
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

## The hulls

Each owner flies one design of its own (a loop's `layout`), with its engines aft. The
berths are sheltered: behind something wide that leads, or inside the hull's own arms.
Rings belong to the Estates; nobody else's cycler has one.

| Owner | Design (`data/stations/`) | Berths | Hangar (px) |
|---|---|---|---|
| The Estates | `cycler_estates_stick`: a garden ring at the bow, small rings down the spine, ships along both sides | 14 | 360 x 600 in two halls |
| Zhuhai | `cycler_zhuhai_pagoda`: a pagoda on its side, widest roof first, ships hanging behind each roof | 20 | 340 x 560 in two halls |
| The Diwan | `cycler_diwan_star`: a six-pointed star without its aft point, the middle a harbour open astern | 12 | 380 x 420 |
| Jove | `cycler_jove_flattop`: one spine, ships clamped along both sides, broken by solid stretches | 18 | 320 x 500 |
| Providence | `cycler_providence_vee`: two armoured wings in a V, shut at the bow, ships along the inner faces | 14 | 380 x 560 |
| Bowman | `cycler_bowman_dome`: built like its cloud platforms, the dome the hangar, a branch off the tail | 16 | 500 x 340 |
| The Brand | none yet: the Pluto run names no layout, so it flies the plain cross (`cycler_cruciform`) | 24 | none |

The hangar (the design's `hangar` field, cells of 20 px) is a working one. Ships up to
`T.cyclerHangarLength` park inside; longer ones ride on a berth and go inside only when
the berths are full (`Game.ridesOutside`, asked by the live docking and the offline
placing alike). A loop may book more ships than the hull has berths, as long as berths
and hangar together hold them; the fast suite checks that with three in four of them long haulers. The hulls are 3,000 to
4,300 px long. Hangars are kept close to each other in size (7 to 12 ships of 200 px), and
ships need about 630 px of open space ahead of a berth's edge to get in.

Files no loop flies, which still open in the editor: the long haulers
(`cycler_estates`, `cycler_zhuhai` and so on, one per owner) and earlier shapes
(`cycler_estates_orrery`, `cycler_estates_liner`, `cycler_zhuhai_yard`,
`cycler_zhuhai_fortress`, `cycler_diwan_crescent`, `cycler_diwan_caravanserai`,
`cycler_jove_fork`, `cycler_bowman_sphere`, `cycler_bowman_carrier`,
`cycler_providence_wedge`, `cycler_brand_pack`).

They're ordinary station designs: open them in the Shipyard (F2) and edit them
like any other. +x is the way the hull flies. A part ticked **Main engine bell**
(`role = "engine"`) or **Braking engine bell** (`role = "retro"`) gets a plume out
of its far edge, as wide as that edge. Keep a design's furthest point within
`T.cyclerMergeLead` less `T.cyclerHullClear` of its middle (2500 px), or ships
would meet it inside its own hull.

`Cyclers.course` says which way a hull points and `Cyclers.engines` what its
engines show, both from the clock. Nothing flies by them: the path and the
timetable don't change. Coming in, the braking engines burn and ease off early
in the boarding window; it falls cold, swinging its nose to the way out (slower
than the path itself bends, since ships are moored to it); the main engines burn
hard on the way out and run low through deep space.

## Berths

A ship aboard burns no reactor fuel for the ride, offline as online (`ReactorFuel.advance`): it's berthed, as the player is docked.

A ship books a berth on every leg it's aboard for (`CT.legs`, `CT.book`),
so ships riding on through a stop and ships boarding there are counted
together; a departure whose fullest leg is full (`CT.fullest`) is passed
over for the next hull. (Before, only who boarded at each stop was
counted, and hulls overfilled.)

`love . --probe cyclers --hours 6` measures demand with no cap: ships
aboard per leg, per loop. Seed 1, six hours, 386 NPCs:

| Loop | Mean | p90 | p99 | Max | Berths |
|---|---|---|---|---|---|
| Estates loop | 4.8 | 10 | 16 | 17 | 20 |
| Ring loop | 4.4 | 9 | 16 | 18 | 20 |
| Bowman charter | 2.1 | 4 | 6 | 7 | 12 |
| Zhuhai works loop | 7.5 | 14 | 23 | 27 | 24 |
| Jovian loop | 5.5 | 11 | 21 | 24 | 24 |
| Garden run | 4.0 | 8 | 13 | 15 | 16 |
| Trust run | 3.1 | 7 | 12 | 12 | 12 |
| Accord outer run | 1.9 | 3 | 8 | 8 | 12 |
| Pluto run | 1.3 | 2 | 3 | 3 | 6 |

Berths are set at about the busiest 1 leg in 100; a ship turned away
waits one cadence for the next hull. A hull's design has at least the
berths its loops book (the fast suite checks). 24 is about as many as fit:
past that a loop wants a shorter cadence (more hulls) rather than a bigger hull. Re-run the probe
after economy or population changes.

`tests/cyclers.lua` (fast suite) checks the data against the planets and
factions, the ride curve, and every hull through two years: stays never
under the minimum, departures on their slots, rides and arrivals agreeing,
and every pass path finite, smooth, clear of the planet's map and slow
enough to catch in the middle. `tests/open_edge.lua` catches a Ring loop
hull in Earth space, crosses into it, and rides it out of the space.
