# Open space, moons and cyclers

A planet and its moons are one continuous stretch of space you fly
through at normal scale; travel between planets is by cycler
([cyclers.md](cyclers.md)). Life aboard cyclers is B-032. How ships find
their way through a system space, rock and all, is the nav mesh
([space-nav.md](space-nav.md)).

## System space for every planet

`T.systemSpace` (`src/tuning.lua`) lists the systems with a system space:
Mercury, Venus, Earth (Luna), Mars (Phobos, Deimos), Ceres (Belt),
Providence (Ring), Jupiter (Io, Europa, Ganymede, Callisto), Saturn
(Enceladus, Titan), Uranus (Titania), Neptune (Triton), Pluto, and the
cartel's two planets, Tombstone and Antichthon. Each
space is `Fields.space_<planet>`; Jupiter's is about 1.1M px across with
its hideouts. `src/system_space.lua` runs them. The examples below use
Jupiter.

- **The cartel's moon grids** (Cordelia Drift in Uranus's space, Milliways
  in Pluto's) are bubbles in their planet's system space like any moon,
  reached along a buoy chain. Nothing uses the moon gates and lanes any more.
- **The belt systems** (Ceres, Providence and Tombstone) are a stretch of belt: a
  thick band of rock across the middle of the space, `half` (0.45) of its
  radius either side of a centre line and thickest along it, with open
  space above and below where the cyclers pass (`T.systemSpace.belt` and
  `.ring`: one band with `across = true`, measured off that line instead
  of round the middle). A belt's space holds still (`still = true`): its
  quarry (on the band's centre line, where the rock is thickest) and
  hideouts stay where they were put instead of turning on the wheel.
  A buoyed corridor runs straight up and down from the planet's map
  through the band to where the cyclers' arcs come by
  (`Cyclers.laneFoot`). It starts inside the planet's own map, from the
  hub out to the edge, with its rock cleared and buoys along it
  (`Game:spawnLaneBuoys`, `Fields.beltLanes`), and a cycler stop sits at the
  top and bottom of the map's edge, one per lane. NPCs on a cycler leg fly out and back in
  along it (`src/npc_cycler.lua` viaCorridor).
  - The rock is streamed in cells round you like Saturn's outer rings
    (`Game:updateRing`), from the band's `mix` and `size`, and its haze is
    drawn in the band's `dust` colour with each map cut out of it.
  - Each system's quarry (Ceres Quarry, Ring Quarry) is a bubble out in
    the rubble on an orbit like a moon's, reached along a buoy chain whose
    corridor is cleared of rock. Off the chain you fly through rock.
  - The rock is mostly small, with a share of big boulders (`big`) so
    it reads as a belt and not a ring; Ceres's own outer belt has the
    same boulders.
  - Round each map out in the belt the rock thins a little over
    `T.beltHalo` past its edge, easing into the map's own.
  - Inside the maps the rock thickens toward the edge to meet the belt
    (`T.beltEdgeDensity` for Ceres's outer belt and Providence's edge,
    `T.quarryBeltDensity` through the quarries), with lanes cut through
    it so the cleared corridors connect: `Fields.beltLanes` gives a
    straight run from each map's middle (past the turning inner rock, in
    Ceres's) out to its edge toward each body it's linked to, and
    `Game:rockLaneFree` keeps rock off them as the map is built. The
    quarries' drill rocks keep `T.quarryDrillRoom` clear round them.
- **Wildcat hideouts** are not fixed areas. Each one is a site's own map,
  made when the site opens and removed when it closes
  (`Fields.setHideouts`, driven by `Sites.syncHideouts`). Its id is the
  site's pocket id, `site/<inst>/1`.
  - Where it sits is picked at random when the site opens
    (`Fields.hideoutSpot`) and saved on the site (`inst.spot`, a bearing
    and a distance). It lies on a ring out past the system's outermost
    moon: at least `T.hideoutGap` (30k px) beyond it, and up to
    `T.hideoutSpread` (90k px) further. The bearing is one whose straight
    run in from the planet's edge clears every moon, and two hideouts in
    one system never overlap. The space is made big enough to hold the
    whole ring. Hideouts turn with the wheel like the moons (except in the
    belt systems, which hold still).
  - There's no buoy chain, gate or mass driver to one. It's on no chart
    until you know of it (found, or under a bounty: then the system map
    shows it as an orange diamond). Anyone flying out there can find it.
  - The travel graph links each to its planet only
    (`Fields.spaceLinked`). Wildcats and hunters fly there across the
    space like moon traffic, online and offline. Their door is the
    hideout's holding position (`W.door` in `src/wildcats.lua`).
  - Adding or removing a hideout rebuilds its planet's locations and
    sets the planet's `navigationVersion` to a string built from the
    hideouts' spots, and the same list is sent to the route worker
    thread (`J.hideouts`), so both sides agree on the graph.
  - Saves from before this change, with a site in a fixed hideout area,
    are moved to a new random spot on load (`Sites.restore`).
- **Orbits.** Each moon's orbit is the planet's map radius, an open gap
  and the moon's map radius. Mars's two moons sit on nearly opposite
  sides, so no chain runs between them: Phobos to Deimos goes by way of
  Mars. Saturn's Enceladus and Titan are the same.
- **Saturn's rings.** Saturn's map edge sits at about 2.8 Saturn radii,
  as on the real one: inside it are the C ring (faint), the B ring
  (densest), the Cassini division (the station track) and the A ring. Out
  in the system space (`ring` in its entry, `Fields.ringBands`) come the
  narrow, dense F ring just past the edge, the faint G ring, then the wide
  E ring, fed by Enceladus's plumes: thickest along Enceladus's orbit and
  thinning away from it (`peak`, `spread`, `Fields.ringShape`). Moons get
  no gap, only their bubble kept clear. The rocks are real and streamed in
  8000 px cells round you (`Game:updateRing`): each cell is laid from its
  own seed when you come near, and emptied once you're well past and all
  its rock is asleep, so only a few hundred rocks are live. Rock broken,
  mined or swept stays gone for the visit. Every ring, inside the map and
  out, is drawn as one noise pattern (`drawRingNoise` in `src/render.lua`,
  a shader): fine streaks running round the planet over slower blotches,
  fixed to the world, soft at each band's edges. The buoy chains run
  through on corridors kept clear of rock (`T.spaceCorridor`), which show
  as thinner ice: rock is laid off them, and rock they turn onto while
  you're out there is swept away when it's asleep. The rings show on the
  system map.

- **Bubbles.** Jupiter's map sits at the centre. Each moon's map sits at
  `Fields.bodyCenter(id, clock)`: its orbit distance from
  `T.systemSpace.jupiter.orbits` (Io 160k, Europa 215k, Ganymede 270k,
  Callisto 340k px), starting on the bearing of Jupiter's old gate to it.
  - The moons hold still round Jupiter (`T.moonOrbitPeriod` is 0), each
    on its starting bearing; their stations still orbit them inside their
    maps. The wheel is still there to turn on: a period in seconds turns
    every moon, hideout, buoy chain and space base round the planet
    together as one rigid wheel (`Fields.systemTurn`). It was turned off
    because it put every moon's stations in a moving frame for little
    gameplay, and a still system can later become one continuous world
    ([one-space-per-planet.md](one-space-per-planet.md)).
  - Each side scene's offset follows its body every frame. Crossing into
    or out of a moon's map turns your velocity into the new frame
    (`Fields.bodyVelocity`), so nothing jumps; saves out in space store
    velocity relative to the nearest body.
  - Set the period to 0 to hold the moons still.
- **Roomier maps.** The planet's and moons' own maps stretch their open
  space by a further `T.spaceMapStretch` (1.6), so stations, belts and
  rings sit further out. Debris is thinned to keep the same rock counts.
  Jupiter's map is about 98k px in radius, and the moons' about 38–45k.
- **No walls.** There's no rock wall, no moon gates and no edge brake on
  these maps.
  - Fly `T.spaceHandoff` px past a map's edge and you cross into the space.
  - Fly that far inside a bubble's edge and you cross into its map.
  - Wrecks, containers, loose hulls and satellites or forward bases go
    with where they are: one `T.spaceObjectHandoff` px past a map's edge
    moves into the space's physics world, and one that far inside a
    bubble moves into its map (`Game:exchangeEdgeObjects`), so ships and
    rock on either side collide with them. A base keeps its record, now
    held fixed in its new map. The space saves them in its own area
    (`universe.areas["space_<planet>"]`, src/persistence.lua) like any map.
  - You can also put a forward base up out in the space (`Sat.deploy`).
    It turns with the moons, holding its place on the wheel on its own
    thrusters while fuelled (`r.wheel`, `Sat.toWheel`), so it can go
    anywhere clear of the maps and buoy chains where they are now,
    a moon's orbit included (`Sat.badSpaceSpot`). It's a travel-graph
    node of the planet's own map (`Fields.setBaseNodes`, `Sat.syncNodes`),
    orbiting at the moons' rate: the planet sits at the space's origin,
    so a point out there is a point in that map past its edge. Deliveries, buy
    orders and refuels route to the node like to any other (online and
    offline), then fly out to the base's berth. The run out past the planet's
    map counts in the freight and ship-delivery fees (every
    `T.fobPxPerAU` px as an AU of route), plus a flat out-of-the-way
    charge (`T.fobFreightPerM3`, `T.fobShipFee`). Towed and let go, that's its
    place, and the node follows once it's `T.fobNodeMove` from the old one; lost, the node goes. Dry,
    it's lost after `Sat.deorbit` like one in orbit. The route thread gets
    the same list (`baseNodes` in `src/worker_jobs.lua`). Check with
    `love . --probe fob`.
  - Either way it's the same seamless handoff as the lanes: your ship,
    speed, controls and camera carry over, and the map you left stays
    alive beside you as a side scene.
  - The space has a soft brake only at its own outer edge.
- **One map per planet.** With `T.mergedPlanetSpace` (on), a planet's own map is built with its system
  space round it (`Fields.merged`, `Game:buildSystemSpace(planet, true)`,
  which marks `game.space.core`): the space's rock, buoys and ring, and
  what was saved out there, go into the planet's map, which saves them as
  its own. Flying out past the planet's edge is no crossing. Moons,
  outposts, hideouts and cyclers are still bubbles, and from one of them
  the map round you is the planet's (`Fields.spaceMap`). NPC crossings
  between the planet and the space are woken again in place
  (`trafficNeighbour` returns the map itself), forward bases out past the
  edge belong to `space_<planet>` as before (`Sat.spaceOf`), and rock pace
  counts only the planet's own map. Checked by `tests/merged_space.lua`
  (in `--test`, or `--mergedtest`); the rest of the suite, the cycler, hire,
  docking and belt checks and the live smoke test pass with it on too.
- **Moons in the planet's map.** With `T.mergedMoons` (on; needs
  `T.mergedPlanetSpace` and still moons) each moon is built into its
  planet's map too, as a region at its place (`Fields.mergedMoon`,
  `Fields.mapOf`, `Game:buildRegion` in `src/game_regions.lua`). An area
  keeps its own coordinates round its body, and `Fields.center(area)` is
  where that origin sits in the map: `L.position` adds it, so stations,
  buoys, records and mining sites are all in the map's coordinates, and
  `L.localPosition` gives the place round its own body for the offline
  rules that measure heights and bearings. A map holds several areas
  (`Game:holds`, `Game:areaAt`); each region has its own well, so the
  current, the surface pull and sleeping rock use `Game:wellAt(x, y)`,
  and the air and impacts run once per well (`Game:eachWell`). Loading a
  moon (`loadField('io')`) loads its planet's map with you at the moon,
  and an old save's moon area is folded into the planet's map when it's
  built. Only cyclers, outposts and wildcat hideouts are still bubbles;
  hideouts come and go with their sites after the map is built. Checked
  by the Io part of `tests/merged_space.lua`, the hauler into Io in
  `tests/space_traffic.lua` and the smoke test's Luna and Milliways steps.
- **Floating origin.** Box2D keeps positions in 32-bit floats, which
  step in 0.03 px at 500k px and freeze a slow drift altogether near
  1M px. In a system space the physics origin moves to the player once
  they're `T.floatOriginRebase` (40k px) from it on either axis, snapped
  to `T.floatOriginGrid` (`src/float_origin.lua`, called from the end of
  `Game:step`). Game code never sees it: the module wraps every LÖVE
  physics call that takes or gives a world point (body positions, world
  and local points, forces at a point, queries, ray casts, contact
  points, new bodies), so all positions stay in true coordinates. A
  world never rebased pays only a flag check. Checked in
  `tests/float_origin.lua`.
- **Staging.** Bubbles you come up on are built a slice per frame
  (`updateSpaceStaging`, the lane's `laneStageBudget` and
  `laneStageAhead`). They're let go once you're `laneDropBehind` clear.
  In a bubble, the space around it is built as you near the edge.
- **Place title.** Each crossing fades in the name of the space you're
  now in ("Io", "Jupiter system") near the top of the screen
  (`game.placeTitle`, drawn by `src/hud.lua`).
- **System map.** In a system space the map (M, `src/ui/localmap.lua`)
  shows the whole system: the planet and every moon at its place, each
  map's edge, the buoy chains, and the other bodies' stations as small
  marks. It opens fitted to the system and zooms in to a map's own
  stations. It still works in the frame of the map you're in.
  - Every NPC in the system is on it (`src/ui/alife_overlay.lua`): in each
    moon's map at its record's place, and out on the chains at its leg's
    place (`A.spacePoint`). A selected ship's route carries on through
    the other maps and along the chains.
- **Seeing where things are.**
  - Each moon and the planet is on the compass strip, with its distance,
    from anywhere in the system.
  - Bodies not alive beside you are drawn as their planet or moon at their
    place.
- **Nav buoys.** A chain of beacons runs from Jupiter's edge to each
  moon's (`T.spaceBuoySpacing`, 15k px), and from each moon to its
  neighbours round the planet, where the straight run clears Jupiter's
  map and the other moons (at Jupiter: a ring Io, Ganymede, Callisto,
  Europa). They're laid on the wheel and turn with it (`placeBuoys`).
  - They're permanent infrastructure: drawn, not bodies, so they can't be
    destroyed.
  - They're drawn as the same machine as a planet's trade buoys: the
    Jupiter region's `buoyProp` in the world layout, else
    `defaults.buoyProp`, else the plain beacon.
  - A short, dim row of runway lights reaches toward each neighbour, just
    enough to show there's a chain.
  - Satellites are meant to hang off them later.
- **Rock.** There's sparse loose rock across the space
  (`T.spaceDebris`), laid from a fixed seed, clear of the bubbles. The
  moons sweep their orbits: sleeping rock a bubble comes over is
  removed. The space keeps only its wrecks and bases in a save.
- **Saves.** A save made out in space is written as the nearest bubble's
  map, with you outside its edge, which puts you straight back out in
  the space on load.
- **No gates.** The system's links (`Fields.spaceLinks`) are the planet to
  each moon and the buoy-chain neighbours round the ring. A moon's
  sisters (`Fields.siblingMoons`) are only the ones a chain links it to.
  - Each link's departure is a point on the map's open edge facing the
    body it's for (still `moon_gate` locations inside, marked `space`).
    It turns with the wheel and isn't drawn or listed on the local map.
  - Routes between moons with no chain go by way of the planet (Io to
    Callisto runs through Jupiter's map).
- **NPC traffic.** A link's leg (`G.transit`, `space = planet`) is as long
  as the chain, edge to edge (`Fields.spaceEnds`). The wheel is rigid, so
  that never changes, and offline the leg is a plain timer at the ship's
  speed.
  - Online, out in the space, a ship on a leg is placed along its chain
    from the leg's clock (`A.spaceSample`), on its own side so the two
    ways pass. It's woken when near, steers along the chain
    (`A.spaceHeading`), and when it reaches the far map crosses into it if
    that map is alive beside you (`updateTrafficBodies`).
  - A ship leaving a map flies off the edge at its departure and crosses
    into the space if it's alive beside you (`A.crossingTarget`).
  - Crossings change the ship's velocity into the new frame, as yours do.
  - A ship's place on the chain sets its leg's clock when it's put back
    to sleep.

`tests/open_edge.lua` checks that crossing out of Jupiter and into Io
keeps your speed and position, and that saving out in space works.
`tests/space_traffic.lua` checks the links and routes, and flies a hauler
along the chain into Io.
