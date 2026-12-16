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

## Seeing it

With the A-Life overlay on (N on the system map, or F6), the system map and
system space draw the mesh: edges shaded from open blue to thick-belt red,
places as yellow rings.

## Stages

1. Terrain, mesh, routes, overlay, test and probe. **Built.**
2. One flight mode for flying an edge (cruise and lane slot in the open;
   density-capped speed, no afterburner and a local search round real rock in
   the belt). Route traffic moves onto it first.
3. Cycler legs fly the mesh, keeping to the timetable by speed, with a merge
   queue along each hull's pass; the offline twin on the same mesh.
4. Jobs out in the rock (mining, salvage, minor stations) as temporary nodes,
   with a belt soak that counts rock deaths per job.
5. Hires route on the mesh to catch up with you.
