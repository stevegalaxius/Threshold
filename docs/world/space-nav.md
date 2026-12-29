# System-space navigation

The navigation layer every ship in a planet's system space will fly on:
NPC traffic, cycler legs, miners and salvagers out in the belt, and hires.
Design approved in the project thread "Rework NPC navigation in system space";
built in stages (below). Code: `src/space_nav.lua`. Test: `tests/space_nav.lua`
(in `love . --test`, or alone with `love . --spacenavtest`). Cost:
`love . --probe spacenav`.

## Terrain

Rock in a system space is laid from known fields (`T.systemSpace` bands with
their shape, `T.beltHalo` round each map, `T.spaceDebris`, and the corridors
kept clear), so `SN.terrain(planet, x, y)` works out the rock anywhere without
laying it:

- **cover**: the share of the area small rock takes up, the same measure
  `src/rock_pace.lua` uses for a ship's safe speed;
- **boulders** per million px²: rock bigger than `T.rockPaceBigRock`, which a
  ship steers round rather than threads;
- the map it's in, if any. A map of its own is a hole in the mesh and
  reads no rock. A map built into the planet's (open to the mesh, below)
  reads the rock it lays itself (its belt or a gas giant's rings, and the
  loose rock past its station track: `rockBands` and `looseRock` on the
  field, from `Fields` planetField), so a way through Saturn's rings costs
  what the live ship's slowdown for the real ice does. Where a moon's map
  overlaps its planet's, the moon's holds the point, as in `Game:areaAt`.

The test checks it against the rock the space really lays at several spots
in Providence's space (within about 10% there), and against the ice
Saturn's own map lays in two of its rings.

Any new source of rock in a system space must add itself to `SN.terrain`,
or the mesh can't see it.

## The mesh

`SN.mesh(planet)` builds one mesh per space, kept until the space's hideouts
change. It's in the space's wheel frame (laid at clock 0; `SN.toSpace` and
`SN.toWheel` turn points), so it holds as the moons go round.

- a triangular lattice over the whole space (spacing: radius over
  `T.navCells`, between `T.navSpacingMin` and `T.navSpacingMax`), clear of
  every map;
- **places**: a ring of doors round each map (planet, moons, quarry,
  outposts, hideouts), the buoy chains (Fields.spaceLinks, ends on the
  doors), and in a belt the cyclers' corridors to `<planet>:cyclers:s` and
  `:n`;
- edges between nodes within `T.navLinkReach` spacings, never through a map,
  each carrying its terrain sampled every `T.navEdgeSample` px.

Nodes need not be clear: an edge through the thick of a belt is slow, not
forbidden.

**The whale beside Joint Research Station (Pluto)** is a hole in the mesh too: no node or edge
enters the circles that hold it, with `T.navSolidClear` px to spare
(`Fields.inWhale`).

**Planets and moons open to the mesh.** With a planet's
own map and its moons built into one map (`T.mergedPlanetSpace`,
`T.mergedMoons`), those maps aren't holes in the mesh any more. Only each
body and its pull band keep it out (`block`). A way to or from a place
inside the band (Ceres's drill, the Heaven-Ladder (Mars)) may cross the band, but
not the body. Round each such body the mesh is
rings, the first `T.navInnerSpacing` px apart just off the pull band, each next
`T.navInnerGrowth` times further out until they're as far apart as the lattice,
which carries on from there (each ring node linked to those within
`T.navInnerReach` of its ring's spacing). The lattice and other bodies' rings
give way where a body's rings are finer, so the mesh is one graded net with no
line where the map's edge was. The ring nearest the old edge stands for the
body as a place (`SN.route`). The map's rock is still its
own business: the terrain reads none there, and live ships slow for the real
rock by `rock_pace.here` as before.

A leg between two places in such a map (stations, buoys, gates;
not mass drivers or cloud cities) is planned on the mesh as it starts
(`SF.way` in `src/space_flight.lua`, kept on the record as `r.navWay`): from
the place it leaves to where the next stop will be when the leg ends. Its
time is the leg's: the time a ship really takes to fly it
(`SN.path(..., flying)`), not the cost the route was picked by, whose
caution seconds no ship spends. Offline, the record is drawn along it by time
(`journeyPoint`); online, `src/ai.lua` aims `T.navLook` px ahead along it
(never back) until the stop is close, then flies in as before, and the old
orbit-arc steering is off for it. Online it also keeps to the record's leg
clock (`SF.pace`): the way's planned pace on the stretch it's on, faster
when it's behind the clock and slower when ahead (`T.navPaceGain`,
between `T.navPaceMin` and `T.navPaceMax` of the plan), burning only to
catch up. So a woken ship gets in when its record does: in
`--spacerocktest` the careful ships land within a second of their
record's time and the reckless ones, slowed more by the real rock, within
about 50 s of a 380 s leg (both checked, to 25%). A leg begun some other way gets its way the
first time it's asked for (`SF.wayOf`). The A-Life overlay draws only the
mesh for such a map, with its places as rings. Checked by
`tests/nav_local.lua` (in `--test`, or `love . --navlocaltest`): a leg between
two of Earth's stations on far sides of the planet goes round it on the mesh,
offline and flown live, and gets there within 25% of the leg's time.

**Buoy chains are scenery**: the mesh has no nodes along them, and runs through their corridors (kept clear of rock) like anywhere else.

**No departures between a planet and its moons.** In such a map the planet and
its moons are one open space (`Fields.oneMap`): no `to_<moon>`, `to_<planet>`
or sister departures are laid out, `G.plan` gives a single leg between places
on different bodies, and `A.start` makes it a local leg on the mesh, its
record's area the one it's going to. A moon's ships leave for other planets
as the planet's do: straight from their station over the mesh to their
cycler hull, with no stop on the way ([cyclers.md](cyclers.md)). A save with routes,
service visits or round trips through the old departures is rerouted on load
(`src/world_reconcile.lua`). Checked in `tests/space_traffic.lua` (Io to
Callisto in one leg) and `tests/trip_twin.lua` (the same leg offline and flown
live, Jupiter to Io).

## Costs and profiles

`SN.profile(ship, cruise, caution)` weighs the mesh for one kind of ship. An
edge costs the time to fly it at `min(cruise, safe speed in its cover)` for
that hull, plus the boulders its path is likely to meet times `caution`
(seconds, default `T.navCaution`). So a nimble miner takes a short cut through
rock that a freighter goes round. A profile is keyed by the ship's handling
(`rock_pace.handling`, from its fit), not only its hull: two ships of one
hull with other thrusters weigh the rock differently.

- `SN.route(m, a, b, p)`: between two places, searched once per profile and
  kept.
- `SN.path(m, x, y, tx, ty, p)`: from any point to any point (a job out in the
  rock, a wreck, the player), each end joined to nearby nodes; straight there
  when that's no slower. The search counts the last stretch from the mesh
  to the target, so it keeps going past the first end node it reaches until
  nothing left can beat the best. A path with no way on the mesh that
  would run through a body comes back with time `math.huge`; callers fall
  back to the old way then. With `flying` set (a record's way between
  places) the time and the time at each point are the flying time along
  the route; otherwise they're its cost, as the cycler and space-leg
  planners use.

Measured with the probe (one mesh per planet, rings round each body): a mesh
is 1,760 to 3,670 nodes (Saturn and Jupiter the biggest) and builds in 30 to
60 ms; a route between places takes about 1 to 3 ms; a point-to-point search
takes 0.4 to 1.7 ms on average, under 6 ms at worst.

The first mesh for a planet is built when it's first asked for. After that a
hideout opening or closing doesn't rebuild it in one go: `SN.mesh` keeps
serving the old mesh and starts a rebuild that `SN.step` (called from
`Game:step`) runs a slice at a time, `T.navRebuildSlice` terrain samples per
slice, and swaps in when done; a second change meanwhile starts it over.
`SN.finish(planet)` completes one at once. The terrain cache is keyed by the
hideout version too, so it can't outlive a change. Records from an old save
with no `r.navWay` get theirs at most `T.navLazyWays` a step. Search profiles
round braking to `T.navProfileBrakeStep`, so ships of near-alike hulls share
cached legs.

The searches for a leg setting off, a job approach out in the rock (online
and offline) and a hire catching up run on the route thread
(`SF.wayAsync`, the `navWay` job in `src/worker_jobs.lua`): until the
answer comes, a leg is timed the old way and drawn straight, then takes
the way and its time (and rebooks its turn at the chokepoint); a job or
hire flies straight. With no thread (tests, tools) the answer comes at
once, the same as before. The thread is sent the hideouts and forward
bases as it starts, and answers "stale" (searched on the main thread)
if its hideouts are behind. A leg with no way is
remembered (`SF.noWay`) and drawn straight, not searched again.
Still inline (B-095): cycler plans, which
skip any hull they couldn't reach even straight at full speed before
searching, and `G.meshTime` on a cache miss. `love . --probe navframes`
times every step and the searches inside it.

## Flying it

`src/space_flight.lua` flies a leg inside a planet's map on the mesh, online and
offline alike:

- A leg between places in a map open to the mesh keeps its way on the
  record (`r.navWay`, in the mesh's wheel frame). Offline and online, a ship
  flies it on its own side (`SF.sampleWay`: `SF.side` to the left of the
  way's direction, coming in to the way at each end), so ships going
  opposite ways between two stations pass instead of meeting head on.
- Progress along a leg is a share of its time, not its length (`SF.progress`,
  `SF.point`). `A.point` and the wake use it, so a ship wakes on its way, on
  its own side.
- Each ship keeps `T.navLaneMin` to `T.navLaneMax` px to its own side of its
  route, by id, so the two ways pass and a crowd spreads out without leaving a
  corridor.
- Online, a stop's approach in `src/ai.lua` aims `T.navLook` px (or two
  seconds) ahead along the way at the record's pace (`SF.pace`), and the
  real rock slows it as it does any live ship (`rock_pace.here`).

Check: `love . --spacerocktest` opens a hideout off to the side of
Providence's space, at a spot where a reckless ship's way out runs through the
belt, and flies up to six ships out to it from the planet's map, twice: once
careful (the default caution) and once reckless (`navCaution = 0`). Ships fly
at the pace the game gives their hull (`NPC.travelSpeed`), so the test follows
any change to hulls, engines or cruise. It fails on a death, a ship that never
arrives, or an arrival more than a quarter of the leg off the record's time.
At the time of writing, seeds 1, 2, 4 and 5 pass with arrivals within 10 s
of the record; on seed 3 one reckless ship died to a single rock hit at
731 px/s.

## Seeing it

With the A-Life overlay on (N on the system map, or F6), the system map and
system space draw the mesh: edges shaded from open blue to thick-belt red,
places as yellow rings.

## Stages

1. Terrain, mesh, routes, overlay, test and probe. **Built.**
2. One flight mode for flying the mesh, and legs between bodies on it.
   **Built.**
3. Cycler ways on the mesh, rock mode for cycler ships, staggered
   departures and a crawl out of the waiting crowd ([cyclers.md](cyclers.md)).
   **Built.**
4. The travel graph asks the mesh: inside a planet's map (the planet and its
   moons, outposts and hideouts are one map) a plan between two places is one
   leg straight there (`G.meshPair`), and its time is the mesh's flying time
   (`G.meshTime`, kept `T.navPlanKeep` s), so route choice, upkeep and
   freight estimates agree with the way flown. The old chain legs between
   separate maps of one space (`transit.space`, `SF.leg`, `A.spacePoint` and
   the chain steering), the moon lanes between a planet and its moons, the
   `T.navMeshLocal` switch and the cycler code's hand-built corridor ways are
   gone. **Built.**
5. Jobs out in the rock: a work or approach move (a wreck, loot, a rock, a
   quarry's belt spot) further than `T.navJobFar` from the ship in a planet's
   map is joined to the mesh for its own search (`src/npc_actions.lua`):
   offline the record follows `SF.way` at the way's time (`a.navWay` on the
   action), online the ship aims `T.navLook` ahead along the same way, then
   goes straight in. With the planet, moons, outposts, hideouts and quarries
   in one map, a drill site or belt spot anywhere in it is already a place
   the mesh reaches, so no separate temporary nodes are needed. The belt
   soak is `love . --probe rockjobs`: it watches working and travelling ships
   in Providence's and Ceres's maps and counts rock deaths and damage by job
   (14 ships, none hurt, at the time of writing). **Built.**
6. Hires catch up on the mesh: a hire more than `T.hireNavFar` from its
   slot in a planet's map flies a mesh way toward it (`AI.hireWay` in
   `src/ai.lua`), planned again once the slot has moved off the way's end
   by `T.hireNavDrift` of the distance. Checked in `tests/hires.lua` (round
   Earth, never through its pull band). **Built.**
