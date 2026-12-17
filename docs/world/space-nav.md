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
- the map it's in, if any (a map's own rock is the map's business).

The test checks it against the rock the space really lays at several spots
in Providence's space (within about 10% there).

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

**Planets and moons open to the mesh** (`T.navMeshLocal`, on). With a planet's
own map and its moons built into one map (`T.mergedPlanetSpace`,
`T.mergedMoons`), those maps aren't holes in the mesh any more. Only each
body and its pull band keep it out (`block`). Round each such body the mesh is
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
time is the leg's. Offline, the record is drawn along it by time
(`journeyPoint`); online, `src/ai.lua` aims `T.navLook` px ahead along it
(never back) until the stop is close, then flies in as before, and the old
orbit-arc steering is off for it. A leg begun some other way gets its way the
first time it's asked for (`SF.wayOf`). The A-Life overlay draws only the
mesh for such a map, with its places as rings. Checked by
`tests/nav_local.lua` (in `--test`, or `love . --navlocaltest`): a leg between
two of Earth's stations on far sides of the planet goes round it on the mesh,
offline and flown live, and gets there.

**Buoy chains are scenery** with `T.navMeshLocal`: the mesh has no nodes along them, and runs through their corridors (kept clear of rock) like anywhere else.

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
rock that a freighter goes round.

- `SN.route(m, a, b, p)`: between two places, searched once per profile and
  kept.
- `SN.path(m, x, y, tx, ty, p)`: from any point to any point (a job out in the
  rock, a wreck, the player), each end joined to nearby nodes; straight there
  when that's no slower.

Measured with the probe: a mesh is 1,700 to 2,900 nodes and builds in 15 to
60 ms; a route between places takes about 1 ms; a point-to-point search takes
0.3 to 0.7 ms on average, under 8 ms at worst.

## Flying it

`src/space_flight.lua` flies a leg across a space on the mesh, online and
offline alike:

- A leg between two bodies (`r.transit.space`) is the mesh route for the
  record's profile (`SF.profile`: its ship, its pace, `r.navCaution`). Its
  length for the leg clock is the route's time at the record's speed, so the
  terrain's slowdown is in the offline time too (`A.start` in `src/alife.lua`).
- Progress along a leg is a share of its time, not its length (`SF.progress`,
  `SF.point`). `A.spacePoint`, `A.spaceProgress` and the wake use it, so a ship
  wakes on its route, on its own side.
- Each ship keeps `T.navLaneMin` to `T.navLaneMax` px to its own side of its
  route, by id, so the two ways pass and a crowd spreads out without leaving a
  corridor.
- Online, `AI.flyNav` (`src/ai.lua`) aims `T.navLook` px (or two seconds)
  ahead along the route. In the open it cruises and burns when the way is
  clear. Where the cover is `T.navRockCover` or more, or there are boulders,
  it flies in rock mode: no faster than the hull can dodge at
  (`rock_pace.safeSpeed`), a plan round the real rock near it
  (`Nav.waypoint`), and no afterburner.

Check: `love . --spacerocktest` opens a hideout off to the side of
Providence's space (Providence) and flies six ships out to it from the
planet's map, through the belt, twice: once careful (the default caution) and
once reckless (`navCaution = 0`). It fails on a death, a ship that never
arrives, or an arrival more than a quarter of the leg off the record's time.
At the time of writing, no ships died, a reckless ship lost 4 armour to rock,
and arrivals were within 28 to 47 s on 355 and 242 s legs.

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
4. The travel graph asks the mesh for every leg across a system space, and
   the old straight-chain geometry (and the cycler code's hand-built ways)
   goes.
5. Jobs out in the rock (mining, salvage, minor stations) as temporary nodes,
   with a belt soak that counts rock deaths per job.
6. Hires route on the mesh to catch up with you.
