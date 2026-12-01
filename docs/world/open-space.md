# Open space, moons and cyclers

The rock wall at each map's edge is going away. A planet and its moons
become one continuous stretch of space you fly through at normal scale,
and travel between planets moves to cyclers: big stations on permanent
loops between planets. This replaces the mass drivers and planet lanes.
It is being built in phases; this page says what exists now and what the
plan is.

## Built: open edges (Jupiter only so far)

A system listed in `T.openEdgeSystems` (`src/tuning.lua`) gets open edges.
For now that is only Jupiter. `Fields.openEdge(id)` is true for the planet
and its moons, but not for hideouts or cartel grids.

- **No rock wall.** `Game:spawnOuterBelt` lays nothing on these maps. The
  map's radius is just where its own debris ends.
- **The soft brake moves out.** `Game:edgeRadius` puts it
  `T.openEdgeMargin` (30k px) past the map's edge, and `applyBoundary` and
  the dashed edge line use that radius.
- **Open gaps to the moons.** A moon trip is still the lane scene and the
  same handoff (`stageLane`, `stepScene`, `releaseScene`, continuous exit),
  but when `Game:openGap` is true:
  - there's no belt past the sides;
  - the sides have a sparse scatter of rock (`T.gapOffroad` per 10k px);
  - the soft side edge sits `T.gapHalfWidth` px off the line.

  Moon trips already had no current and no speed boost.
- **Pathing is unchanged.** Gate pairs and gap lengths in
  `src/travelgraph.lua` work as before.

`tests/open_edge.lua` checks all of this in the fast suite.

## Plan

1. **All moon systems.** Open edges for every planet and its moons, then
   delete the wall and the hazard-belt code.
2. **Hideouts in open space.** A hideout is an area far past the outermost
   moon, on its own bearing. Anyone flying out there can find it; it isn't
   listed or gated behind discovery. It is reached by a gap like a moon's,
   not by the planet's mass driver. Leaving one never puts a planet in
   view.
3. **Cyclers.** These are moving travel nodes on a schedule. Each cycler
   passes through the open space beside a planet's map, and you match
   course and dock. The ride is 2 minutes for now while testing; the real
   curve comes later. NPCs book berths and ride the same timers offline.
   Capacity and missed passes are where the friction comes from. Planet
   drivers and planet lanes are removed.
4. **Life aboard.** Markets, bars and jobs on cyclers, plus raids, outages
   and news.

The full design and the decisions behind it are in the "Cyclers: replacing
map edges" design doc in the project.
