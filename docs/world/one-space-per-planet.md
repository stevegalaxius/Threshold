# One continuous space per planet: findings

Question: could each planet's system space and its planet/moon maps become one
world, so map handoffs remain only for cyclers and travel between planets?

**Short answer: yes, it's feasible, and raw cost isn't the blocker. The blocker is
the turning wheel.** With moons that move, every station, queue, berth and rock in
a moon's map lives in a moving frame, which is exactly what the separate maps hide
today. If the moons hold still (`T.moonOrbitPeriod = 0`, already supported), the
merge becomes a large but mechanical refactor. If they keep turning, I'd keep the
handoffs and let the nav mesh (PR 257) span the maps instead.

## What I measured (seed 1, live game under xvfb over the bridge)

| Map | Load | Step (120 Hz) | Box2D bodies | Sleeping rock |
|---|---|---|---|---|
| Jupiter | 632 ms | 0.64 ms | 39 | 2,503 |
| Io / Europa / Ganymede / Callisto | ~47 ms each | 0.57–0.94 ms | 26–33 | 17–95 |
| Saturn | 1,092 ms | 1.57 ms | 53 | 8,014 |

- A-Life records: 53 in the Jupiter system, 40 in Saturn's (331 total).
- So a whole Jupiter system in one Box2D world is about 160 live bodies plus ~2.8k
  sleepers. Physics is cheap. Rock already streams by distance (sleepers wake inside
  `T.sleepNear` 6k px, ring/belt cells via `Game:updateRing`). Stations and
  satellites would need the same treatment (only build bodies within ~20k px),
  which is a small extension of the sleeper pattern.
- The load time is the real cost: Jupiter's 0.6 s and Saturn's 1.1 s can't happen
  at once on entering the system. They'd be built a slice per frame the way
  `updateSpaceStaging` already builds bubbles, so this is solved in principle.

## The four hard parts

1. **Moving frames (the blocker).** Moons ride the wheel at 90–200 px/s, and
   stations orbit their moon's centre (`motion.type='orbit'`, `game:setOrbit` in
   `src/locations.lua`) in map-local coordinates. Docking (`src/docking.lua`),
   queues (`src/queue.lua`), parking (`station_parking.lua`), berths, runways and
   AI dock choice all assume a station's frame is the map's origin. In one world,
   each moon's contents would need to move as a group: every body there gets the
   moon's velocity added, and every local point (berths, runway lights, queue
   slots, buoys, drill rocks) becomes `bodyCenter(t) + local`. That touches
   hundreds of call sites, and Box2D contacts between a moving moon group and
   still space rock add new edge cases. **With the wheel stopped, this whole
   problem goes away**: a moon is just a fixed offset, and local code keeps
   working with one translation at load.
2. **Coordinate precision.** Box2D stores float32 in metres (`setMeter(64)`). At
   Jupiter's ~1.1M px reach (hideouts), one float32 step is about 0.13 px; at
   Callisto's 340k px it's about 0.03 px. A ship at 200 px/s moves 1.7 px a step,
   so the far hideouts would get visible jitter in slow docking and contact
   resolution. Needs a floating origin: re-centre the world on the player when
   they're more than ~50k px from it. LÖVE 11 doesn't expose Box2D's
   `ShiftOrigin`, so this is `setPosition` on every body plus shifting sleepers,
   effects and cached points. Doable, but everything that caches world
   coordinates has to opt in.
3. **Everything keyed by map id.** `game.fieldId` appears 263 times in 60 files,
   `.area` 481 times in 88 files. Most `.area` uses are meaningful as a *place*
   (ownership in `Rep.AREAS`, travel-graph nodes, rock-pace profiles per area,
   markets, saves in `universe.areas`, A-Life record placement). The sensible
   approach keeps `area` as a region label (which bubble you're in, by distance)
   and only merges the physics world. Then saves, records, ownership and rock pace
   stay keyed as now; what changes is code that equates "area" with "the physics
   world that's loaded" (`fieldId`, side scenes, `alifeOnline`, the per-map
   A-Life wake/sleep tick, `exchangeEdgeObjects`).
4. **The A-Life tick and side scenes.** The per-map tick (`src/alife_game.lua`)
   wakes records whose area is the loaded map. In one world it would wake by
   distance from the player across all regions of the planet, which is simpler in
   the end. Side scenes (`src/side_maps.lua`) and the space handoff
   (`T.spaceHandoff`, crossing velocity changes, `A.crossingTarget`,
   `baseCrossing`) would be retired inside a planet and kept for lanes and
   cyclers. `Live.each` already hides which map a ship is in, which helps.

## What you'd gain

- No more handoffs inside a planet: no crossing bugs, no frame changes, no side
  scenes for system space, and one A-Life wake rule.
- The nav mesh can route straight from a moon's station to a hideout with no
  door-at-the-edge step.
- Combat, scans and targets work the same everywhere in a system.

## Recommendation

1. **Decide the wheel first.** If the moons can hold still (they already do in
   the belt systems, and distances between bodies are already fixed), the merge
   is a solid multi-PR refactor. If the turning wheel matters to you, I'd not do
   the merge; the cost and risk sit almost entirely in moving frames.
2. If you go ahead, stage it so each step ships on its own:
   1. Stop the wheel and check cyclers, buoy chains and hideout spots still work. Done: `T.moonOrbitPeriod = 0`.
   2. Floating origin in the current maps (also helps the big system spaces today). Done: `src/float_origin.lua`.
   3. Stream stations and satellites by distance like sleeping rock. Measured and not needed: Box2D takes 0.06–0.35 ms a step in a map (Io, Callisto, Jupiter, Saturn), out of 1–1.9 ms in all. Nearly all the rest is work for the whole universe (berth rent, stakes, economy, transport orders), which runs once whatever the map, so the four Jupiter moons' ~120 extra bodies would add well under a millisecond. Revisit if a merged system measures slow.
   4. First slice built and on by default (`T.mergedPlanetSpace`): the planet's own map and its system space are one map (they already share coordinates), and moons stay bubbles. Every check passes with it on; with it on, Jupiter's map, its space included, takes 0.3 s to load a second time and 1.75 ms a step (2.0 ms out in the space), against 1.6 ms a step for the map alone. Next: moons as fixed regions of the same map.
   5. Second slice built and on by default (`T.mergedMoons`): one physics world per planet with each moon's map placed at its fixed place (`Fields.center`), its area found from position (`Game:areaAt`) and its own well (`Game:wellAt`). With it on Jupiter's map holds about 150 bodies and loads in 0.25 s. Cyclers, outposts and wildcat hideouts are still bubbles. Every check passes with it on (`--test`, merged, dock routes, hire on a cycler, cycler crowd, belt, docking, smoke).
   6. One nav mesh per planet (`T.navMeshLocal`, on): the system mesh covers the planet's map and its moons' too, and legs between their stations, buoys and gates are planned and flown on it (`docs/world/space-nav.md`). Stations far from you are out of the physics (`Game:streamStations`), which brought a map beside you from 1.6 ms of Box2D a step to 0.14 ms.
   7. No planet zone: no departures between a planet and its moons (one leg straight over the mesh), the mesh graded out from each body with no inner circle, no edge circle on the local map, and the current tapering with distance (`T.edgeCurrentFade` 0.6 of its reach) instead of in a band at the edge. The one rule left at that distance is the forward bases': past where the current dies out a base holds still, the space is unclaimed, and it has its own base slots (`Sat.spaceOf`); nothing is drawn for it.
   8. Outposts and wildcat hideouts are regions of their planet's map too (`T.mergedOutposts`, `T.mergedHideouts`, on): built like a merged moon (`Game:buildRegion`), a hideout built and dropped as its site opens and closes (`Fields.hideoutsVersion`, `Game:syncRegions`, `Game:dropRegion`) with its satellites (`Sat.populateRegion`). Site logic goes by the area the player is in (`Game:playerArea`), and posted crews and hunters keep their places in the pocket's own frame, put out at the hideout's centre (`W.frame`). Only cyclers' hulls and a site's deeper pockets are maps of their own now. Checked in `--test` (warping into a hideout mid-fight, dungeon pockets) and `--mergedtest` (every outpost loads as a region).
   7. Switch the A-Life tick to wake by distance; retire in-system side scenes
      and the space handoff.
3. Meanwhile, the nav mesh in PR 257 can already span a planet's maps through its
   doors, so NPC routing doesn't need to wait for any of this.

Measured with `love . --bridge --seed 1` under xvfb in the container;
`love . --test` wasn't needed since nothing in the repo changed.

## Working with merged moons

A moon, outpost or hideout sits far off the middle of its planet's map, and `game.fieldId` there is the planet. Two mistakes keep coming back:

- **Measuring from 0,0 or `game.well`.** Use `game:wellAt(x, y)` for a live thing, `Fields.center(area)` for a record, and `L.localPosition` for a station's place round its own body (`L.position` is in the map's coordinates). Mining and loose resource records are kept in the area's own coordinates, so add the centre when you read them (`Loose.mapPosition`) and take it off when you write them. Ship records and wrecks are in the map's.
- **Calling the area `game.fieldId`.** Use `game:areaAt(x, y)`, `Fields.areaAt(map, x, y)` with no live game, or `game:playerArea()`. Saved map objects are kept under the planet: `u.areas[Fields.mapOf(area)]`.

`tests/moon_frames.lua` (part of `love . --test`) checks every merged moon for these.
