# Space Shooter Prototype: Flight Toy

Milestones 0 and 1 from the design doc: the project skeleton and a flight
toy you can fly, fight and tune. It's built in LÖVE 11.5 with plain Lua.

## Running it

1. Install LÖVE 11.5 from https://love2d.org.
2. Either double-click `spacegame.love`, or from this folder run `love .`

On Windows, if double-clicking doesn't work, drag the folder (or the .love
file) onto `love.exe`.

## Controls

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Main engine / retro thrusters | W / S | Left stick up / down |
| Side thrusters | A / D | Left stick left / right |
| Aim (the ship turns to face it) | Mouse | Right stick |
| Primary weapons | Left button | Right trigger |
| Missiles | Right button | Left trigger or right bumper |
| Cargo hold (drag items, R rotate, right-click eject) | Tab | |
| Tractor beam: hold on a pickup to reel it in, tap on a wreck or container to open it, hold on a container to tow it | E | X |
| Afterburner | Shift | A |
| Zoom | Mouse wheel | |
| Debug panel | F1 | Back |
| A-Life debug window | F6 | — |
| Station screen: cycle Storage / Market / Shipyard / Hangar tabs | Tab (docked) | |
| Buy a ship (shipyard list, with your own ship selected) / sell a parked ship | Hangar tab buttons | |
| Save / load newest (docking and quitting autosave; launching continues) | F5 / F9 | |
| New ship after death (at the last station you docked at) | R | Start |
| Hide help | H | |
| Pause menu (resume, save, load, quit) | Esc | Start |

## What's in it

- Box2D flight: thrust and torque only, with quadratic drag giving a natural top speed instead of a hard cap.
- Thrust is relative to the nose, and the main engine only pushes forward. Reverse and sideways movement come from built-in maneuvering thrusters (the hull's `sideThrust`). Light hulls have plenty, so they can strafe with their guns on target. Heavy hulls (Bastion, Hauler) can't strafe: A/D turn them, and built-in maneuvering thrust helps them turn faster. Maneuvering thrust is configured per hull with `sideThrust`.
- Mass is hull + modules + whatever's in the hold. Firing ammo makes you lighter; picking up loot makes you heavier.
- Your hold is a grid of 1 m3 cells (Wisp 6 x 4, Bastion 12 x 10, Hauler 20 x 20), and each Cargo Pod adds a small grid of its own. Items take shapes on it (rounds 1 x 1 in stacks of 50, missiles 2 or 3 cells long, crates 2 x 2), so a hold can fill up before its raw volume does. Press Tab to open it: drag stacks around, R rotates while dragging, Shift-drag splits a stack, and right-clicking a stack (or dragging it out of the window) ejects it behind the ship. Docked at a station, the same screen opens next to that station's storage: Ctrl-click or right-click moves a stack to the other panel, and double-clicking an ammo crate unboxes it into loose rounds.
- Docked, the left side of the cargo screen shows your ship's equipment on the hull outline. Drag a module from the hold or storage onto a slot (or double-click it) to fit it; the old one goes back where the new one came from. The panel shows top speed, acceleration, turn, spare power and mass before and after. Refitting only works docked, and a Cargo Pod with cargo in it can't be pulled. You can't launch without a reactor and an engine or thrusters (side jets push you forward when there's no engine). Modules never wear out, and each one fitted to a wreck has a 50% chance to survive as loot.
- Wrecks and drills: drill a wreck apart (instead of shooting it) and it gives up Salvaged hull alloy, a fixed amount per hull however many pieces it breaks into. Salvagers carry drills: they strip wrecks, drill the hulls apart and sell the lot.
- Looting: tap E with the cursor on a wreck or a cargo container in tractor range to open it next to your hold, then drag, Ctrl-click or right-click to take things, or press Take All. While it's open your tractor beam holds it, matching your speed and pulling it back in when it drifts past about half the beam's range; the pull has a limit, so burn away hard and it slips out of reach and the window closes. Cargo containers (8 x 4 inside) drift in every field, and a Hauler carries its cargo packed in them, so its wreck holds loaded containers: double-click one to open it, or move the whole thing if your hold has room. Shooting a container apart spills its contents. Hold E on a floating container to tow it (slowly); if your hold has room for its 8 x 5 shape it's reeled in and stowed, cargo and all (a Wisp's hold doesn't, an Anvil's just does).
- 36 hulls (`data/ships/`, drones and the cargo pod included) with slot layouts, and catalog modules with strict size matching (`data/modules.lua`).
- Fast projectiles: guns reach about 1,000 px and artillery 2,000 to 3,000 px. Lasers run on power instead of ammo, and missiles are guided. Artillery shells and missiles have a proximity fuse, so they burst near an enemy, on contact, or at the end of their range. Every round is an item in the hold.
- Hulls can be built from several polygons (`parts` in data/hulls.lua), each shaded or tinted apart from the ship's colour. Its wreck stays whole, but each part besides the biggest can be shot off, breaking away as its own small wreck with its share of the loot. The Hauler is the first.
- Knockback, recoil and ram damage. Ram damage scales with impact force, so heavy ships hit harder. Each hull also has its own impact speed below which a bump does it no harm (`ramSpeed`): a Wisp takes damage from about 100 px/s, an Anvil 170, a Hauler 200 and a Bastion 250.
- Five enemy types built from the same parts and flight code as you. The basic Scrap Drone has no side thrusters, so it flies straight at you and is easy to hit. The Dart harasser is the twitchy, hard-to-hit one. Each level has its own enemies scattered around it; they leave you alone until you come within about 2,600 px or shoot them.
- An Enemy damage slider (default 0.7) in the debug panel is the quick difficulty knob.
- Wrecks drop part of their ammo plus salvage, and a full hold leaves loot behind.
- Planets: you start at Earth (the big planet map). Venus and Mars are planet maps too, and Mars has the Heaven-Ladder, an orbital ring with gaps to fly through, held up by four space elevators. Jupiter is a first, barebones gas giant: a map three times Earth's size with no surface, where the deeper you sink below the cloud tops the harder it crushes your hull. The asteroid field, giant asteroid and lone station maps are kept as instance maps for missions later (debug panel). Scenery and combat NPCs regenerate on arrival; traders persist across regions and saves; station state, wrecks, containers and loose cargo persist in named areas.
- Mass drivers: every planet has one mass driver at the very edge of its map. Fly up its runway lights toward the breech and its tractor beam takes you like a station's, easing you in and holding you at the breech (come in too fast and it can't stop you: you overshoot out the barrel). It opens an orrery of the planets where they are right now; pick one (100 cr plus 60 per AU) and it fires you into the transit lane: a long highway arc laid out in full when you enter (rocks on the road, rocks off-road and the odd derelict, nothing popping in), longer the further apart the planets are right now (they circle the Sun with their real year lengths relative to each other; Earth's year is 30 minutes of game clock). There's no current in it: your thrusters just hit far harder while you're on it (the afterburner gets nothing extra). At the far end you come in from the edge of the other planet's map, still flying the way you were and lined up on the planet; turn round and fly back out the near end and you come home instead. The debug panel can switch drivers to the other way of travelling instead: a warp trip and a catch through braking rings at the other end.
- Sites: instanced places off the map (data/sites.lua, src/sites.lua). A site is a chain of pockets built from pieces (rocks, a giant rock, dockable stations, enemies, containers, spawn sets, gates), so a meetup, an unlisted station, a dungeon and a raid are all just data. Open sites show on the driver's orrery as a diamond in the site's own colour beside its home planet; hover for its name and when it closes, click to pay and be fired there. The driver fires you down a lane to the site. Inside, acceleration gates (small mass drivers with one fixed target, coils in the site colour) tractor you in and fire you down a short lane to the next pocket once they unlock (clear the hostiles, kill a tagged enemy, or carry an item), and an exit gate sends you back out of the driver you came from. Hidden sites stay off the orrery until discovered. The debug panel's Sites section spawns any template.
- Hangar: docked, press Tab (or click the Hangar tab on top of the window). Each station's hangar bay is a 30 x 14 grid, and every ship takes a footprint the size of its hull (Wisp 4 x 2, Anvil 8 x 3, Bastion 14 x 5, Hauler 14 x 6), including the one you're docked in, so a bay only holds so many. Click a ship to select it, drag to move it (R rotates), and double-click or press Fly to swap into it; the ship you came in stays parked where it was. Cargo opens the Cargo tab with three panels: your hold, then station storage, then the parked ship's hold. Ships on the storage panel opens the first parked ship, Next cycles through them and x closes it. With a parked ship open, each panel has a Target button: right-click (or Ctrl-click) sends a stack to the target panel (the parked ship to start with), and from the target panel back to your hold (or from your hold to storage). The equipment panel hides while three panels are open, so close the parked panel to refit. You can buy ships from a station's shipyard list and sell parked ones from the Hangar tab; the debug panel's "Park a new ..." buttons still add ships for testing.
- Market: docked, the Market tab shows your hold (or station storage: the Your hold / Storage tabs on the left panel switch), a shared trade grid in the middle and the station's shelf on the right. You start with 5,000 cr. Put your goods and the station's on the trade grid (drag, or Ctrl-click / right-click to move a stack across); green frames are yours, amber the station's, and hovering a stack shows its price in green. The totals show what you get, what you pay and your balance after, and Complete trade settles it all at once. Bought goods go into your hold first, then storage. Leave the tab (or launch) and everything on the grid goes home. Buying costs the list price and selling pays 50% of it (a loaded container sells with everything in it). Each station sells its own catalogue (data/markets.lua), restocking each item a stack at a time on its own timer, and anything you sell stays on its shelf, where you can buy it back, for 10 minutes before it's sold on. The filters on the shelf (Ammo, Weapons, Modules, Misc) dim the rest.
- Death ends the ship. Press R for a starter Wisp docked at the last station you docked at (in whatever level it is), or at the start if you never docked. Your wreck stays where you died with everything you had.
- Reputation: in flight, the Tab inventory has a Reputation tab showing your standing with each faction (The Estates, Zhuhai, The Diwan, Jove, and the secondary Ceres Concern, Milliways and Bowman Atmospherics). Shooting a faction's stations or patrols lowers it, killing pirates in its space raises it, and it fades back toward neutral over time. Stations turn their guns on you when you're Hostile; friends get market discounts.
- Comms: ships hail you instead of shouting into the notifications. A pirate's demand or a police inspection shows a HAIL chip at the top of the screen with its countdown; press C (or click it) to open a small floating window with the conversation and buttons for your answers, and C, Esc or x to close it again. You keep flying while it's open. Ignoring a hail is an answer too: a pirate opens fire, and police mark you as running. Scripts live in `src/dialogs/` (see `src/comms.lua`); `love . --commstest` checks them.
- Contraband: amphetamines, fentanyl and cannabinoid moss are illegal in Estates and Diwan space. A police squad holding at a stop on its beat may stop you for a scan: comply (contraband is seized and fined at its value, and costs standing), offer a bribe, or run (that power's police shoot on sight for five minutes). A scan takes a few seconds and you have to stay close: flying off mid-inspection counts as running, and contraband you dump while they're watching is scooped up and fined like the rest. A pirate's demand takes priority, and the patrol turns on the pirate. Hails in progress are saved. A patrol with a Deep Scanner reads your hold in a few seconds, containers you carry included; one without looks you over by eye, slower and patchier, and misses what's packed in containers. Dumping a container of contraband counts too: they take the whole box.
- Deep Scanner: besides wrecks and containers, it scans every ship within 1800 px; each takes 3 s in range (leave range and it starts over). Hover a scanned ship to read its hold, containers it carries included. Goods illegal where you are are marked. Jove and Zhuhai don't inspect for it.
- Saving: the game picks up from your latest save when it starts. Docking and quitting autosave, F5 saves, and F9 loads whichever save is newest. The debug panel has New game. Saves hold the universe (every station's storage, hangar and market shelf, named-area wrecks and cargo, your home station, your credits and the game clock), your ship with its hold, and where it is. They're plain Lua tables in LÖVE's save folder, versioned so later builds can upgrade them.

## Stable locations

Authored stations, trade buoys, mass drivers and moon departure points have
explicit IDs such as `earth/orbital_one` and `mars/to_deimos`. These identify
places independently of their display names, construction order and physics
bodies. `src/locations.lua` provides `get(id)`, `list(area)`, `position(id, clock)`,
`heading(id, clock)` and `velocity(id, clock)` without loading an area.

Loaded bodies follow those same clock-based motion rules, including station
orbits and cloud-city drift. Retained highway views also stay synchronized.
`game:locationEntity(id)` finds the physical representation if that area is
loaded. F1's **Location IDs and positions** section lists the local catalogue.

Station storage, hangars and home/save references now use location IDs. Markets
can declare a `location` ID, independently of their display label. Runtime/debug
stations remain temporary and are not catalogue entries. Start a new game when
switching to this build: old numbered station references are not migrated.

This catalogue does not yet assign NPCs, offer smart-terrain jobs or plan routes.

## Area-object persistence

Wrecks (including detached parts and placed derelicts), cargo containers, and
loose dropped items survive travel between named areas and save/load. Their
position, motion, damage, part damage, remaining loot and nested cargo are
stored as plain records under `universe.areas`. Collected and destroyed objects
stay gone; an emptied area does not regenerate its cargo containers.

Around planets and moons, unloaded objects advance along the orbital current
using elapsed game time, at constant altitude. Other areas retain their saved
positions. This is a lightweight motion approximation, not offline physics.
Saved loose pickups outside a planet follow the same damped current as live
pickups, including their gradual outward drift, so travel catch-up does not
exaggerate a loot cloud into a longer arc. NPCs, projectiles, effects,
and background asteroid populations are not persistent in this first step.
Highways are temporary per-trip areas and are excluded. There is no offline NPC
simulation, expiration policy, or permanent NPC registry yet.

Save version 2 adds optional area snapshots. Older object snapshots can load,
but old numbered station references are not migrated by the location catalogue.

## Close-surface flight

Every planet and moon gently pulls ships inward near its surface, even when
stationary. The pull builds smoothly with proximity and follows rocky outlines.
Its reach is capped at 2,200 pixels on large worlds and half the radius on small
moons. Gas giants pull 4 times harder around and below the cloud tops, so a
cloud-city approach needs altitude control. Once fully docked, the station holds
the ship. Existing atmospheric heating and gas pressure hazards still apply.

F1 exposes **Surface inward pull**, **Surface pull reach**, and **Cloud-top pull
multiplier**. Defaults are 35 px/s² at the surface, 2,200 pixels maximum reach,
and 4 times strength for gas giants.

## The debug panel (F1)

- Ship, modules and hold: swap hulls, refit any slot, add ammo, repair, show the hold grid.
- Handling readout: acceleration, top speed, turn rate, mass, and the hardest impact so far.
- Flight tuning: every handling knob as a live slider. When something feels right, copy the number into `src/tuning.lua`.
- Spawn and arena: spawn any enemy (these come straight for you), clear enemies, jump to any level.
- Docked: park a new ship of any hull in this station's hangar. +10,000 credits. Save, load and load the autosave.
- Also: god mode and infinite ammo.

The separate **A-Life debug window (F6)** contains **A-Life records and connections**
and **Simulation history**. It can also be opened from F1 and moved, resized or
closed independently of the general debug panel.

## Where things live

```
main.lua          LÖVE callbacks, fixed 120 Hz simulation step
conf.lua          window settings
data/             ALL content: hulls, modules, ammo/salvage, enemies, station markets
src/data.lua      sandboxed loader for data/ and mods/
src/stats.lua     hull + modules -> final stats
src/ship.lua      ship bodies and flight (player and AI share it)
src/weapons.lua   firing, ammo use, projectiles
src/ai.lua        enemy behaviour (fills the same intent the player's controls do)
src/game.lua      the level: world, collisions, explosions, pickups, docking
src/world.lua     the universe: station storage, hangars, travel, respawn, save state
src/market.lua    credits, station shelves and their timers, settling a trade
src/fields.lua    the planet maps and the planets' orbits
src/transit.lua   mass drivers, the flight and catch, the old lane, gas giants, the Heaven-Ladder
src/save.lua      save files (plain Lua tables, sandboxed on load)
src/ui/           cargo screen (with the market tab), hangar tab, mass driver orrery, in-flight view, pause menu
src/render.lua    placeholder drawing
src/hud.lua       HUD
src/debugui.lua   debug panel (Slab)
src/input.lua     keyboard, mouse and gamepad
src/tuning.lua    flight-feel knobs
src/inventory/    grid hold: item shapes, grids, holds
src/events.lua    event bus (fire, hit, kill, pickup, death, ram): the future modding API
src/autotest.lua  scripted smoke test
lib/Slab          Slab UI library (MIT)
mods/             drop mod folders here
```

## Adding content

Content is plain Lua tables. To add a gun, put this in any file in `data/`:

```lua
module {
	id = "scatter_s", name = "Scatterbox", maker = "Brute Industries",
	family = "primary", size = "S", mass = 5, powerDraw = 1, price = 2600,
	weapon = { kind = "gun", fireRate = 4, damage = 2, speed = 2200, range = 600,
	           spread = 12, gimbal = 10, knockback = 150, recoil = 60 },
}
```

The comments at the top of each data file list every field. If something's
wrong (a missing field, a module in a slot it doesn't fit), the game stops
with an error naming the file and the problem.

Mods work the same way, from `mods/<modname>/data/*.lua`. A mod can add new
things or replace base ones by reusing their id. Data files run in a sandbox,
so they can only define content.

## Smoke test

`love . --autotest` flies a scripted run. It prints handling numbers and a
damage breakdown, saves screenshots to the save folder, then quits. Run it
after changing data or flight code.

## Expanded destinations

Io and Callisto use Jupiter's existing moon highways; Enceladus uses Saturn's,
Titania uses Uranus's, and Deimos joins Phobos at Mars. Fly through the marked departure arc at the
parent map's edge to reach a moon, and use the moon's return arc to come back.
Sister moons of the same planet are linked directly too: each moon's edge has an
exit toward every sister (Io to Europa, Phobos to Deimos, Titan to Enceladus), so
you don't have to go back through the planet. The bearing and length come from
where the two moons sit in the planet's fixed corridor frame (`Fields.moonLink`),
nudged along the edge so no two exits overlap.
Pluto is a mass-driver destination (the `-` shortcut in the target window).

Phobos and Deimos retain their irregular rocky moon bodies (radii 1,400 and
800 pixels). Mars keeps the Heaven-Ladder and its existing stations, with nine
local traders and much less rock debris.

## Dark grids

Some areas are off the public charts (`src/dark.lua`). A dark grid is either a moon-like hop off a planet's map (`dark = true` on its `Fields.moons` entry and its field) or a place on an orbit with its own mass driver (`dark = true` on its `Fields.orbits` entry), and is simulated like anywhere else (stations trade, NPCs route there through its corridor). The player's way out to a hidden moon (`Game:spawnMoonGates`) only opens once it's discovered, and a dark orbit only appears as a mass driver destination (under DISCOVERED) once found. Discovery is saved in `universe.discovered`; arriving on the grid discovers it, and `Dark.discover(u, area)` is the hook for tip-offs, scans and quests. `Dark.isDarkArea`/`isDarkNode` are there for public systems (freight board, contracts) to keep dark stations off their listings once a dark economy exists.

The dark grids are:

- `milliways` off Pluto: Milliways Freeport, the pirates' main base.
- `shoals` on the belt's orbit, halfway between Ceres and Providence, with its own mass driver (it joins the driver window's DISCOVERED list once found): the Shoals, a pirate industrial quarry. Slag Harbor rolls steel and presses canisters from the rock its miners haul in, Cinder Works makes ammunition, and Shoals Freeport is a pirate base with a shipyard.
- `cordelia` off Uranus: Cordelia Freeport, a pirate base in the ring debris. It cuts ring ice and cracks it into deuterium: the dark fuel depot.
- `antichthon` on Earth's orbit, opposite Earth across the Sun, with its own mass driver: Antichthon Gardens, the pirates' hydroponics farm.

The dark chain covers the basics: Slag Harbor rolls steel, presses canisters and melts water; Cinder Works makes nitrates, explosives and fertilizer and turns steel and explosives into ammunition; Cordelia makes deuterium; Antichthon grows food. Electronics, guided munitions, silicon and new hulls are deliberately missing: they come only from raids, fences or smugglers.

Only NPCs with dark access work the dark grids (`Templates.darkAccess`, `Access.darkOffer`): every raider, plus a fixed share of white haulers and miners (`T.darkAccessShare`, picked by id). Those smugglers carry the dark grids' imports and exports; without access an NPC can't take a job that starts or ends at a dark station, mine there, or make its home there. Raiders don't haul freight. The player isn't gated.

The two networks trade with each other but prefer their own: the economy fills every shortage from the buyer's own network first and only then buys across (`T.darkCrossingAU` also makes a crossing run count as a longer haul). On a dark grid every good floats in price with its stock (`Markets.floats`), food and fuel included, so a short dark station bids up what it needs, and that gap in price is what raises the freight pay smugglers chase.

While they're being built, `Dark.DEBUG_CHARTED` lists them all as already found; take one out of that table to make it start hidden.

## Known gaps (on purpose for this milestone)

- Combat NPCs and background asteroids still regenerate; highway debris is transient. Station traders persist.
- The art is placeholder outlines, and there's no audio.

For what is built and what's still to build, see [docs/status.md](docs/status.md).

## Local map

Press **M** to see the current region: planet, stations, trade buoys, mass driver,
moon departure gates, and your ship. Numbered markers match the location list;
click a marker or list entry to select it and see its distance. Loaded ships,
wrecks, cargo, and nearby offline traders appear as smaller contacts. Transit lanes show both exits.

Drag to pan, scroll to zoom, **Home** to fit the whole region, and **P** to center
on your ship. **M** or **Esc** closes the map. The map has its own camera and
blocks flight controls while open; the simulation continues running.

## Persistent traders

All 54 existing station traders have persistent identities, ship state, and
itineraries from the start of a universe. Loading an area never refills its
population. Cargo, loadout, armor, paint, journey, and docking waits survive
area changes and save/load. Dead traders stay dead and use normal wreck creation.
The shared replenishment timer introduces new traders to replace losses.
Mars retains its nine traders; other populated regions retain their three.

Highway previews draw the same circular map edge and departure arcs as local
space. Region labels are attached to fixed points on that edge, with no
camera-following badges or separate straight imitation of the boundary.

One in three traders takes a repeating planet/moon round trip where both ends
have stations (10 itineraries in the current world). Others keep their existing
station/buoy loops. Travellers fly directly between their station and moon gate,
bypassing mass drivers, then cross the highway, dock, wait, and return home. Phobos/Deimos have
no docking stations yet, and Neptune has no port, so these are not docking-trip
destinations. Moon corridor bearings stay fixed over time, so ships can reach an exit without
chasing its orbit. No station structures or artificial navigation points are added.

NPC gate approaches turn toward the exit early and straighten into an outward
radial approach before crossing the boundary. Powered traders follow the same
curved approach used by offline travel and the graph overlay, and compensate
for orbital current when aiming at a stationary exit. This applies to both
planet departures and moon return gates, including Earth and Deimos.

The graph names real locations and declared journeys in `fields.lua`. Earth has
six places and nine connections. The system-level connection for a moon is its
existing pair of departure gates and highway length. NPC movement never adds
nodes or edges.

- Online within 18,000 world units: real ship, existing flight/docking AI.
- Offline beyond 22,000: one journey record with progress; no physics body.
- Remote region/highway: arrival and activity timers, without map positions.
- Same highway as the player: matching persistent travellers can become physical
  ships, including oncoming traffic. These are the actual NPC records, not
  independently generated freighters. Departing ships remain visible in local
  space under powered AI and still react to attackers. Following them into a moon highway preserves relative position and
  departure velocity rather than assigning a fixed highway speed. Damage/cargo
  carry into their destination.

Each trader has a persistent cross-track offset up to 1,500 world units that
fades toward local endpoints. Offline station stops last 60 seconds; online
stops retain the existing 30–90-second behavior. Economic transactions remain deferred. Persistent transport duties use mass
drivers; patrols and pirates also participate in offline encounters. Highway derelict generation is unchanged.

Open **F6 → A-Life records and connections**, enable **Show simulation connections
and NPCs**, then open **M**. Blue lines are declared connections. Labels show
actual trader identity, state, and destination; the debug panel also lists
travellers in connecting highways. The map shows contacts sharing your highway.


Preview poses are render-only; repeated physics transforms on an unstepped world previously caused a native broad-phase crash on return.

The navigation computer shows the current relative collision course only when
contact between the actual collision fixtures is predicted within its lookahead
(default two seconds). Bounding circles alone do not trigger a warning. It fades in
briefly and clears immediately when the course is safe; reversing does not
leave a stale warning. Moving hazards are evaluated relative to the ship, and
the line follows the earliest predicted contact rather than an arbitrary object.
During the final half second before impact, the line becomes thicker and red,
and a larger X with a ring marks the obstacle surface. The warning clears
immediately when danger passes.

### Mars mining slice

Phobos and Deimos have permanent surface strip mines. Their miners drill real
chunks, collect `iron_ore`, and unload it into each strip mine's saved stock.
Mars haulers collect ten units from that same stock, carry it through the moon
gates, and deposit it in their destination Mars station's raw-material stock.
An empty strip mine leaves its haulers docked until miners deliver enough ore;
elapsed time alone never refills station stock. Competing haulers cannot load
ore already taken by another ship, and a lost shipment is not refunded.

Mars haulers take this work off the shared Tasks board like every other freight
order (see below); industry, prices and player contracts are now built
(docs/industry/industry.md, docs/player/player-contracts.md).

Station stock, loaded cargo, and task reservations survive online/offline changes
and save/load. Existing miner deposits are immediately available to haulers.
Legacy automatic mine counters no longer supply cargo. Already-loaded legacy
Martian-ore manifests can finish and deposit their existing cargo, but no new
placeholder ore jobs are assigned.

**F6 → A-Life records and connections** shows station stock and current duties.

Debug travel is available in **F1 → Teleport and destinations**: filter areas by name and jump to the selected planet or moon. On the **M map**, the dropdown beneath the planet name teleports to a selected area; scroll the list to reach all planets and moons. Right-click a map point to teleport within the current area. Right-click a planet on the mass-driver map to teleport directly to that area. The current ship, equipment, cargo and damage are preserved, and no travel fare is charged.

## NPC tasks and interplanetary dispatch

A role-neutral task board in `src/tasks.lua` owns available work and exclusive
reservations. Task definitions specify eligible roles, requirements, selection
scores, preparation, route planning and completion. NPC records keep their
current task and last outcome; the board and tasks survive save/load.
Death releases a reservation, and idle workers retry after ten seconds.

`src/transport.lua` carries a station's real orders (src/economy.lua) from the
station that has the goods to the one that wants them. Any NPC with cargo room
can take them, picked by its preference profile, and the player can take the
same orders as contracts (docs/player/player-contracts.md). Mining, salvage, patrol and
raid duties use the same board; see docs/npc/npc-actions.md.

## Engine exhaust

Player and NPC ships use the same warm engine exhaust. Each fitted engine
emits from its slot's `x, y` hardpoint, so placing two engines in the shipyard
creates two plumes. Exhaust points aft (local negative X), scales with engine
module-defined dimensions and throttle, and extends under afterburner.
Engine modules define an `exhaust` table in `data/modules.lua`: `width`, `length`,
`color`, `coreColor`, `glowColor`, `afterburnScale`, and `flicker`.
Changing an engine changes its effect for both player and NPC ships. Empty slots produce no flame.
Legacy unplaced engines use a tail fallback. Maneuvering jets use the same warm
palette.

Exhaust also burns intersecting ships, rocks, wrecks and cargo containers.
Each engine's `exhaust.damage` sets damage per second at full throttle (30/50/80
for Flit/Mule/Cinder); zero or an omitted value disables damage. Throttle scales
damage, afterburner extends its reach, and overlapping engine plumes add damage.
The entire visible plume, including its outer glow, shares collision geometry
with rendering. Asteroids briefly glow orange while being burned. It cannot damage its own ship or burn while docked. Damage uses the
normal attribution, immunity and retaliation rules and can hit friendly ships.

Ordnance computers also support laser-only ships (direct target marker) and
secondary guns. Mixed laser/projectile loadouts retain projectile lead regardless
of weapon ordering. Navigation and ordnance marks use translucent strokes; missile
guidance uses bright brackets with a dark under-stroke for contrast.

Computer variants are authored in `data/modules.lua` with two settings each:

| Computer | Range (world pixels) | Second setting |
| --- | --- | --- |
| Navigation | `radarRange = 12000` | `lookahead = 2` seconds |
| Ordnance | `radarRange = 6000` | `predictionTime = 4` seconds |
| Missile guidance | `radarRange = 4000` | `lockCone = 25` degrees, half-angle |
| Drone uplink | `uplinkRange = 4000` | `controlLimit = 4` |

Ordnance range applies even when another computer supplies a missile lock.
Its prediction horizon limits projectile flight time; lasers have zero flight
time. Drone controlLimit is the largest drone control cost eligible for direct
piloting (S=1, M=2, L=4); launch bays keep their own capacity. Leaving uplink range
or fitting a smaller controller hands control back to the ship. Existing mod
computers without these fields retain defaults. The global navigation/cone
sliders now serve as fallbacks for those older definitions.

Side Jets are no longer a module or equipment slot. Hull `sideThrust` provides maneuvering thrust directly and is editable in the shipyard. Baseline hull values retain the previous scaled Side Jets thrust; ships no longer carry the module mass or continuous power draw. Existing saves/designs with the old slot layout may need to be recreated.

Moon transit uses the local-map slowdown-and-drift response beyond
`laneWidth + laneRamp + 2500` pixels from the route. It retains ordinary moon
flight (no highway thrust buff or near-end wall). A denser rock belt spans the
edge and extends `laneHazardDepth` pixels beyond it by default (24,000;
Transit lane debug setting), expanded for the widest camera view and limited
to valid lane geometry. Density is retained in bands across the wider field.
Those rocks are laid out at entry, stay clear of
the handoff mouths, and are not pushed back inside by the moon boundary.
`laneOffroad` controls their population; zero disables the off-road rocks.

Mass-driver users share one tractor/alignment/barrel/coast controller.
NPC dispatch workers reserve the driver, are reeled into its breech, aim at
their task destination and fire with the same choreography as the player.
NPC launches do not take over the player's camera, menus or travel state.
Both get the blue transit glow and immunity to damage and weapon knockback
while captured, held or being fired off. Losing the beam or cancelling the
targeting menu releases that protection. NPC launch phases survive save/load.

## NPC traffic debugging

Press **F4**, or use **F6 > A-Life records and connections > NPC traffic monitor**.
The live route board groups directed journeys and shows each NPC progressing
from departure to arrival. Click a marker for identity, role, task, cargo,
online/offline state, launch phase, departure/arrival clock and ETA. Hover for
quick details; click again to cycle stacked markers.

**Tab** toggles moon routes, the wheel scrolls routes or the inspector, and
**Space** freezes/resumes the displayed snapshot. Freezing the view does not
pause or advance the game. The header identifies an already-paused simulation.
**Escape/F4** closes it. The monitor is a debug schematic, not a gameplay map or
a claim about physical solar-system positions. It reads existing records without
advancing remote NPCs, spawning bodies or teleporting the player. Arrival timers
that have expired but await a simulation tick are marked as pending.

## Custom station docks

In the station editor, select a docking part and disable **Auto direction from
station center** to set its heading independently of the station shape.
Enable **Custom entrance position** to place the door in station-local X/Y
coordinates. Opening width, interior depth, runway length, tractor half-width,
door-frame thickness, and a second tunnel opening are configurable per dock.
Headings use local +X = 0 degrees and +Y = 90 degrees. Other station parts retain
their authored collision shapes; the preview helps keep the approach clear.

The canvas previews the actual runtime geometry: amber door/centerline, green
tractor footprint. Custom entrance points follow whole-part drags and duplicate
offsets; mirrors reflect both heading and entrance position. All settings survive
export, reopen and autosave. Automatic geometry remains available for ring
stations. Data fields: `dockHeading`, `dockX`, `dockY`, `dockWidth`,
`dockDepth`, `dockRunway`, `dockCapture` (tractor half-width), `dockWall`,
and `dockBoth`.

Circular map edges and transit side boundaries share one response: brake outward
velocity, then apply the same small inward drift regardless of distance outside.
They do not apply a distance-proportional spring force. The outer rock belt
remains in place.

Moon exits hand off directly when the player crosses the map edge outward
through a marked exit. There is no scripted alignment, velocity override,
input lock, ghosting, flash or cinematic zoom. The retained origin scenery,
ship motion/spin, cursor aim, zoom, capacitor, engine spool and weapon cadence
carry across the coordinate change. The player can steer, reverse, boost or fire
immediately. Mass-driver launches retain their separate scripted sequence.

Jupiter has two orbital trade buoys on its station track. Moon exits and the
mass driver connect to this corridor, with Olympus reached through a buoy rather
than used as a through-traffic junction. City-bound pilots finish circling above
the gravity band before descending to the runway. The city's tractor supports
NPCs against gravity just as it supports the player. Existing saved routes adopt
the buoy approach without teleporting their ships.

Berths accept ships up to three times their authored pad half-length; the
editor marker keeps its existing dimensions. `T.berthShipScale` controls this
capacity multiplier. Players and NPCs use the same admission rule: a ship
with a free footprint in the station's hangar grid and a usable doorway enters
the interior; otherwise it needs the nearest unoccupied exterior berth that fits. Switching
ships while berthed preserves that placement and docking entrance. If the new
ship does not fit, it uses the nearest suitable free berth. Ships that fit the
corridor and hangar grid can use the station interior; oversized ships use a
suitable free authored berth. If none is available, docking is refused without
moving the ship to a generated overflow position. Berths provide normal station
access and survive saves and ship switching; undocking launches from that position.
Saves retain the player's berth or mooring, entrance and docking side.
Docked NPCs reserve grid cells just like stored ships and
release them when departing. Restored NPCs keep only parking assignments that
remain valid. Offline station visits are still timed abstractions; advance
reservations and a station-wide docking queue are not implemented.

Enceladus, Pluto, Titania, Io, Europa, Ganymede, Callisto, Mercury and Triton
use the Moon's round rocky surface treatment: cratered terrain in each world's
own colors, without atmospheric haze or cloud bands. Surface appearance is
independent of landing rules: only Phobos, Deimos and Ceres permit soft terrain
contacts for mining. Other planetary impacts remain lethal, including Luna.
Titan retains its atmosphere; Phobos and Deimos retain their irregular outlines.

## World layout and NPC homes

`src/world_layout.lua` is the authoring definition for station placement. Station
IDs are opaque, permanent identities (`station:...`), independent of names and
regions. Moving an entry to another region retains its ID, saved inventory,
hangar, NPC references and market profile. `data/markets.lua` defines independent
`market:...` profiles; placements reference `marketId`, with a general shop as
the default. There is no display-name lookup. Old name-based save references
are translated once through the compatibility alias table.

A placement specifies `name`, optional `layout`/`marketId`, and either
`position = {x=..., y=...}` or orbital `phase`/`radius`/`spin`. Positions on rotating
worlds become orbits through those coordinates at world clock zero; add
`fixed=true` for stationary structures. Existing ports have explicit phases,
so adding another does not redistribute them. `uses` tags (`trade`, `mining`,
`patrol`, `pirateBase`) select roles; ordinary trade/mining/patrol use is enabled
by default. `primary=true` supplies a stable default home independent of list order.

Developer code can edit the running world transactionally:

```lua
local ok, id = game:editWorldLayout(function(world)
    return world.addStation('earth', {
        name = 'New port', layout = 'shipyard_1',
        position = {x=26000, y=6000},
    })
end)
assert(ok, id)

game:editWorldLayout(function(world)
    world.moveStation(id, 'mars', {x=15000, y=7000})
end)
game:editWorldLayout(function(world)
    world.setStationEnabled(id, false) -- reversible removal
    -- world.removeStation(id) removes the placement entry instead
end)
require('src.world_authoring').save() -- world_layout.lua in the LÖVE save folder
```

`addStation` assigns the ID once; export it rather than generating one each
startup. The exported file loads automatically on startup. Definitions can also
be edited directly, or exported/imported through `WorldLayout.export` and
`WorldAuthoring.import`. Invalid edits restore the previous world. Live edits
return dragged/staged items, snapshot the universe, rebuild the catalogue and
loaded scene, and restore the player and NPCs against the new definition.

Every rotating region has an explicit buoy list in `WorldLayout.navigation`.
`navigation[area].buoys` also accepts a count of at least two or explicit
`id`/`phase`/`radius` entries. Ordinary corridors are ordered by bearing;
`corridor='buoys'` keeps stations on spurs. Extra full-ID pairs use `links`.
Buoy visuals can reference an F2 **Prop** by its exported ID: add
`prop='my_beacon', scale=1.5, heading=0` to a buoy entry. `heading` and optional
`spin` use radians. The prop's parts, colours and lights use the standard model
renderer. Set `navigation[area].buoyProp` for a regional default or
`WorldLayout.defaults.buoyProp` for a global default; a per-buoy `prop` overrides
those defaults (`false` opts out). Unassigned buoys retain the original beacon.
Save/export the prop through F2 so it is available on the next run.

Navigation, local trader circuits, patrol destinations, pirate routes, dispatch
manifests, mine job sources and population eligibility all derive from the
catalogue. `navigation[area].population` can override role counts. Shared
inter-region itineraries use existing gates and mass drivers. No new per-frame
world pathfinding is added.

Every persistent NPC saves `homeStation`, separately from its home region and
current destination. Removing a home assigns a reachable replacement; NPCs with
no available home/route hold safely and retry when the world definition changes.
Recovery uses the ordinary flight controller, mass-driver/gate navigation and
station docking, then resumes the NPC's role. Loaded deliveries can finish when
the source disappears; a missing destination cancels the duty while preserving
its cargo. Miners get replacement home/job sources; pirates keep stolen cargo
and provenance when a haven changes. Wreck and mineral loot is retained.

Removed station storage, hangars and shop stock remain saved under the station
ID and return if it is re-enabled/re-added with that ID. A player docked at a
removed port uses a surviving local port or the region's normal spawn; moving a
docked port between regions retains the docking reference. F6 shows living
resident counts; F6/F4 show each ship's home. Rosters derive from NPC records,
without a second saved membership list.

Cloud cities, surface mines and the Heaven-Ladder retain construction adapters.
The Ladder can be disabled through its shared definition, removing its access
points and geometry together; changes to its special placement belong to the
adapter. Live construction and offline services use the same definitions.

## Patrols and pirates

Milliways Freeport at Pluto (formerly Tombaugh Station) uses the Jovian Kink
layout and is tagged `uses.pirateBase` in `src/world_layout.lua` as the base for the pirate
loot-and-return loop. Its immutable station identity keeps inventory, ships, saves and routes attached
to the same place; the old Tombaugh identifier remains only as a save alias.
Existing pirates now opportunistically break nearby wrecks open and tractor
exposed loose cargo using the shared pickup accounting. After five units or a
25-second looting window following the first pickup, they abandon the raid,
travel to Milliways, unload stolen cargo into its saved stash, and redeploy to
their home region's raid corridor. Low-health looters leave early. Their identity,
ship, ordinary ammunition, damage and home population remain intact. Moon routes
use their existing gates before joining the interplanetary driver network.

F6's A-Life section shows the current pirate activity and Milliways' stash.
Pirates acquire loot physically and from fully unloaded saved resources; return,
delivery and redeployment work both physically and abstractly. Surrender demands and more selective/bounded hunting remain future work.
Offline pirates can claim saved loose items, containers and combat wrecks in
their region, approach them over simulated time, and transfer cargo using the
same inventory rules. Claims are exclusive; live areas, retained travel scenes,
online NPCs and expired wrecks are excluded. Depleted inventories remain depleted
when restored or materialized. Combat wreck loot is rolled once, including
surviving fitted modules and packed cargo, then saved; it is not rerolled on
arrival. Loose items and containers persist in area snapshots, while combat
wreck records retain their existing 30-minute expiry. Physical containers are looted intact when their
footprint fits; smaller ships extract stacks that fit, recursively accessing
nested crates while leaving the shells and remaining cargo in place. Loaded
containers keep their internal grids, mass and stolen provenance through saves
and transfer intact into Milliways’ saved container stash. Full holds do not
consume source cargo. No loot is conjured from a living ship. An unloaded stash is not a market
sale and produces no credits.

The main planets with orbital trade corridors seed two independent patrols and
one pirate as persistent A-Life records. They replace disposable field enemies
on those planets. Legacy authored pilots are restricted to the Asteroid field,
Giant asteroid and Space station instance maps. Roles remain fixed; patrols are
seeded once and lost ships are replenished through the saved arrival schedules below.

Patrols choose inspection duties through the shared task board and visit existing
stations and buoys. Every third station visit is an actual docking stop, staggered
by NPC identity; the decision and visit counter persist. Passing inspections wait
outside the station hull and runway corridors rather than at the dock mouth.
Patrols below 70% armor prioritize stations with repair service. All persistent
A-Life roles repair at four armor points per game second while fully docked at a
station offering repairs, staying long enough to finish. Traders and couriers
use their scheduled stops. Damaged miners return to their repair-capable home
station, deliver any ore, then resume mining; an empty repair trip retains its
reserved job. Damaged pirates return to Milliways even without stolen cargo,
repair, then redeploy through their existing return loop. Online/offline progress
and saves preserve armor, repair timing and ship identity. NPC maintenance does
not debit player credits; billing remains deferred with the economy. Timing,
health threshold and repair speed are tuning values. Pirates choose buoy raids
and relocation duties, preferring passing traders as targets. Patrols engage
pirates and defend themselves when
attacked; peaceful ships are not automatic targets. Nearby combat uses the same
flight controller, fitted weapons, ammunition, damage and wrecks as other ships.
After losing contact, ships resume their selected duty. F6's A-Life list and the
map graph overlay show role, duty, destination and current target.

Every current station includes **Supplies** in the Market's existing vendor
dropdown. The common vendor sells ammunition and flare charges, replenishing
its displayed stock immediately; other vendors retain their existing stock
and restock behavior. Player purchases use the normal grid trade and prices.
NPCs use the same unlimited supplies source without consuming the player's
shelf or credits while their economy is deferred.

Persistent NPCs replenish fitted weapons only while fully docked. Archetype
starting ammo is the default reserve; `ammoReserve={item=count}` on an archetype
or NPC overrides it. Other fitted weapons default to 30 seconds of ammunition.
Below 20% reserve, patrols prioritize a supply stop and pirates return to their
haven; armed miners return home and resume their mining reservation. Traders
and couriers replenish at normal delivery stops, before loading the next job.
Power-only lasers/drills need no ammo. Holds are respected, cargo and container
contents are preserved, and fresh ammo remains separate from stolen loot.
Online/offline resupply and saves use the same counts. `src/supplies.lua` owns
the catalogue and replenishment rules; thresholds are in `src/tuning.lua`.

Remote encounters only compare records sharing a graph segment or endpoint.
Periodic seeded exchanges spend actual ammunition and carry hull damage across
online/offline transitions and saves. In offline encounters, low-health ships
withdraw; lengthy fights
also disengage. A fight involving a physical ship never receives abstract damage.
When the player approaches, both participants become physical where practical and
ordinary AI takes over. Offline deaths leave salvage records for 30 minutes;
approaching materializes each wreck once, after which normal area persistence
handles its cargo, looting and destruction. Pricing, reputation, node heat and an
event director remain future work.

## Station services prototype

Docking opens four services: **Storage**, **Market**, **Shipyard**, and **Hangar**, beneath
a persistent station header. Panels size around their actual inventory contents,
using the player inventory frames, colors, typography, small-cell renderer,
and item controls. Storage keeps equipment beside the ship hold and station storage, including parked cargo
and opened containers. Equipment remains part of the inventory service. The
in-space inventory is unchanged.

Market uses three panels: player inventory (hold/storage selector), a pending
offer with separate **You give** and **You receive** grids, and station stock.
Right-click/Ctrl-click offers a stack; dragging, splitting and rotation still
work. Completing a trade uses the existing pricing and atomic settlement.
The separate **Shipyard** service opens owned stored ships on the left,
a pending offer in the center, and this station's ships for sale on the right.
Its inventory selectors also allow goods to be included in the offer.
Stations without a ship catalogue explain that they have no ships for sale;
they still buy stored ships. Hull footprints can be dragged or
right-clicked into the same offer as goods. Ship sales include installed modules,
cargo and containers; the active ship must be stored by switching ships before
it can be sold. Ownership changes only when the trade completes. Parking is
checked for the entire offer, including space released by sold ships.
A ship you sell (or trade in) goes onto that station's dealer lot as it is,
same fit, paint and wear, priced as a used ship off its condition.
Ships you leave parked pay **berth rent** by the hour on the game clock
(`src/berth_rent.lua`): a rate per hangar cell, dearer in an interior bay than
on an outside mooring; the ship you fly pays nothing. Unpaid rent runs up as a
debt that must be settled before the ship can leave, and after 48 hours of
arrears the station impounds it onto its lot, paying you whatever is left.
Docked NPCs shopping for a refit (`src/npc_refit.lua`) also look at the
station's ship lot: if a ship there scores clearly better for their job by the
same fit scoring (`src/ship_fit.lua`) and they can afford it with their old
ship traded in, they buy it, and the old ship goes on that lot for anyone,
the player included, to buy. This runs for NPCs docked in the live scene too:
a module goes onto the live ship, and a new hull replaces it at the dock while
the old one stays parked on the lot.
Leaving Market or Shipyard returns the staged goods and ship offers. No prices or economic simulation
rules were replaced.

The Hangar service shows a small interior packing grid, exterior mooring
positions, and shared ship details/actions. Ship shopping is in Shipyard. Owned ships have one location:
`bay` for interior grid coordinates or `mooring` for a reserved exterior slot.
Purchases require a suitable free location. Switching ships leaves the old ship
in its own location and selects the new ship at its existing location. Both
types retain equipment, damage and their real cargo/container grids. The move
action transfers a ship between interior and exterior storage when space fits.
Drag an owned ship onto a specific free berth, or from its berth back into the
interior grid; occupied and unsuitable berths reject the drop. Use the exterior
list's arrows or mouse wheel to reach additional positions.

Layouts are station-specific, not hull-class limits. Defaults are a 12×10
interior grid with 20-unit cells and authored exterior berths. No overflow
positions are generated. Station definitions can set `hangar = { w = 12, h = 10 }`.
Berths may set `maxLength` and `maxWidth` independently of
their existing editor marker `size`. These settings survive F2 export and
autosaves; dedicated capacity-editing controls are not part of this prototype.
Larger ships and larger station layouts use the same system. Mooring fit checks
validate the parked hull against station geometry. A straight departure corridor
is not required to accept an otherwise usable berth.

Parking locations, owned ships and exterior coordinates persist through travel
and saves. Stored exterior ships are drawn at their moorings using the existing
hull renderer; they remain stored records rather than additional simulated NPCs.

## Shipyard comparison

In F2, click **Compare ships** to open a movable, resizable comparison window.
The left column follows the current unsaved design; the right column selects a
ship from the hull list. Both use their fitted default modules and cargo, with
an option to empty both holds. Invalid or unfinished designs show an explanation
while the reference ship remains available. Preview ships live in a separate
physics world and do not replace the live ship or registered hull definitions.

The window includes the F1 handling numbers, power, armor, hold capacity and
maximum afterburner speed. The same afterburner maximum now appears in F1; it is
the full-power speed relative to the local current before capacitor reserve mode.
F1 can toggle the debug panel while the editor or its text inputs have focus.

Online
ownership ends before a body is destroyed; ordinary culling preserves the record
and its duty instead of marking the ship gone.

Afterburner reserve protects the configured capacitor floor (30% by default).
Holding boost stays at reduced output once that floor is reached, without
cycling to empty and back. Release boost to recharge and rearm full output.
Weapons and passive power deficits can still use charge below the reserve.
Engine plumes interpolate between normal, reserve and full boost; their damage
bounds use the same geometry.

## NPC replenishment and warp-ins

Pirates, traders, patrols and miners share `src/population.lua`. Each role checks
for replacements every 3–5 minutes of game time, with a separate saved timer per
home region. Pirates retain their target of two; other roles use the region's
existing trader, patrol or miner population. Living ships still count toward
their home population while visiting another region or travelling between planets.

Dead or escaped ships are replaced with new identities, fitted ships and their
role's existing routes or jobs. Each overdue role gets at most one arrival per
check, without catch-up swarms. Remote arrivals remain records without physics
bodies. Local arrivals use the same clear-space checks and blue warp flash as
pirates. Instance maps do not receive persistent A-Life reinforcements.

In **F1 > Spawn and arena**, select a role and use **Warp in … (A-Life)** for an
immediate arrival near the player. This debug action bypasses the automatic
population target. The panel shows each supported role's count, target and next
check. Role intervals and warp duration are in `src/tuning.lua`; additional
roles register their target, navigation nodes and ship/job creation with the
population module. Existing pirate saves retain their scheduled arrival time.

## NPC local navigation

NPCs sweep their hull clearance against nearby collision fixtures and moving
traffic before choosing a local heading. They prefer clear detours, keep a
consistent passing side, and can turn back out of concave obstacles. Waiting
patrols and pirates use separate holding positions around a shared buoy. The
authored travel graph and planetary routes still determine their destinations.

Traders, security ships and highway traffic use their fitted afterburners when
aligned with a clear route and sufficiently far from their stopping point.
Obstacle avoidance, final approaches and braking disable boost; ordinary engine
power and capacitor reserve rules apply. Low-altitude departures climb out of
the gravity band before resuming their orbital route. Cloud-city NPCs receive
the existing runway support until clear of the structure, including across an
immediate save/load.

Steering decisions are cached for 0.2 seconds while the route remains stable,
and geometry queries use the physics broad phase. Clearance, refresh interval,
boost cruise multiplier and stopping margin live in `src/tuning.lua`.

Terrain chains have multiple broad-phase proxies, so navigation processes each
fixture once per query before expanding its edges.

Cloud-city inspection visits use a point above the gravity band, following the
city's bearing. Non-docking patrols approach and hold there instead of trying to
reach the docking runway below their avoidance boundary. Remote materialization
and saved inspection offsets use the same point.

F1 debug travel and map teleports use shared cleanup, closing cargo/trade
UI and cancelling old travel state. Unloading a field disposes of its complete
physics world instead of reusing its native allocations. Distant generated
debris is put to sleep before NPCs start navigating, avoiding an initial scan
of the complete belt. Only highway origin
and arrival scenes that are still needed remain alive; adopting a retained
scene preserves that scene's world.

## Drill sites and A-Life miners

Surface drill props on Phobos, Deimos and Ceres, plus the large asteroid props at
Providence, periodically blast out batches of mineable rock. The Giant
asteroid instance has a drill site as well, without adding A-Life pilots there.
Each drill emits three chunks every 18 game seconds and stops at twelve
outstanding chunks or ore stacks. Timers survive revisits and saves; overdue
sites emit one batch rather than a catch-up swarm. Chunk damping keeps the work
close to its source. Timing, population, batch and capacity settings live in
`src/tuning.lua`.

Two independent miners per populated mining region choose work through the
shared task board. They approach a chunk, use their fitted **Bore Drills** at
contact range, tractor the actual dropped ore, and return to dock with a load.
They unload into saved station raw-material stock and choose their next duty.
Stock is shown in F6's A-Life section; pricing and market settlement remain
separate work. NPCs and the player use the same drill damage, ore drop table,
power rules and pickup transport. Ordinary drilled debris keeps its existing
fragmentation behavior; industrial chunks are consumed once into their ore.

Miner identities, cargo, drill timers, chunk health, loose ore and delivered
stock all persist. Miners retain pickup destinations outside tractor range and
seek saved resources that drift beyond the local physics band, rather than
returning to an empty waiting node. Distant workers use the same finite chunk/loot records and
fitted drill power budget, without remote physics bodies. A resource represented
by a live body or pickup is excluded from abstract mining. Physical resources
stay awake around the player or an online miner, within the per-site cap.

## Simulation history

F6 → **Simulation history** shows the newest 40 observations from a saved,
bounded history of 256 entries. This first slice covers combat starting and
ending, NPC deaths, and wreck creation; it does not generate contracts or change
NPC decisions. Entries contain universe-clock timestamps, area and participant
IDs, results, and stable fight IDs. NPC records retain their latest fight summary
in `fight_log`, even after the corresponding history entry has aged out.

Physical targeting or damage starts an engagement. Offline fights use the same
history API. Bringing an offline encounter online retains its fight ID; saving
or unloading a body does not itself end combat. Physical retreat/disengagement
is reported after five seconds without targeting or damage, while the offline
resolver reports its explicit result. These are observations of the existing
simulation, not a replay system or a claim that the two combat models produce
identical damage. `T.historyLimit` and `T.historyQuietTime` control retention and
the quiet interval.

NPC death and wreck creation are recorded once per persistent NPC identity.
`historyWreckId` follows salvage from its abstract record to its physical husk
and area save. The reference remains historical if the wreck is later looted,
destroyed or expires. Combat summaries list dead/fleeing participants and wreck
references; they do not snapshot inventories. Existing saves begin with empty
history, without inventing past events. The event bus emits
`simulation_outcome(entry)` after recording each observation, with a copy of its
plain saved data. Existing gameplay event signatures remain unchanged.

## Inventory reactor-fuel prototype

Reactors consume **Water ice** from ordinary cargo space. Buy spare units from
any station's **Market → Supplies** vendor, or obtain them as normal cargo. No
separate tank is needed. Each unit provides 1,200 electrical energy: the reactor
loads one whole item and retains its partially consumed charge on the ship.
The HUD shows spare units, active-unit percentage, and actual reactor output.

A full capacitor with no equipment or propulsion demand does not burn fuel.
Passive equipment, flight (including turning), capacitor recharge, and powered
weapons/drills create demand. When fuel runs out, the capacitor remains usable;
when it is also empty, powered thrust and steering stop. Momentum and external
forces remain. An active fuel unit stays with its ship when spare cargo is
removed, and both active charge and capacitor survive saves, teleports and
hangar storage/swaps.

New ships and older saves get a one-time allowance up to eight spare units,
subject to available cargo space. Empty ships are never refueled merely by
loading a save or going online again. NPCs carry the same inventory fuel and
request it through their existing Supplies visits, with fuel loaded before
ammunition and transport cargo. Remote travel uses an estimated propulsion
load; unsupported powered progress pauses when its fuel and capacitor run out.
Remote drills and lasers are limited by available electrical energy.

This is a balancing prototype: Supplies fuel is unlimited like its ammunition,
NPC refueling is unbilled, and supply production/hauling, route-specific fuel
reserve planning, distress/rescue behavior and precise offline maneuver costs
are deferred. Scripted transfers and docked ships do not run normal flight
loads. Fuel item, energy per unit, starting allowance and NPC reserve targets
are configured in `src/tuning.lua`.

### NPC fuel conditions

NPCs retain a saved `fuelStatus` alongside their existing task/travel state:
**normal**, **low**, **empty** (fuel gone, capacitor still usable), or **stranded**
(fuel and capacitor exhausted). F6's A-Life records and the F4 traffic monitor's
status details show the condition. Low fuel uses the existing role-specific
Supplies-return behavior; traders continue toward their scheduled station stop.
Nearest-station diversion and route-specific reserve planning remain deferred.

Stranding pauses powered route progress, timed idle duties, and active NPC AI
without replacing the record, releasing its cargo/task reservation, or reducing
its population count. Existing momentum and externally powered mass-driver
transport remain possible. Refueling through ordinary inventory/Supplies clears
the condition and allows the same duty to resume. Miners do not retrospectively
complete work for the time they were stranded. Stranded NPCs remain vulnerable
to other ships; they do not initiate new offline attacks or take combat turns.

Each change emits one saved `fuel_condition_changed` history entry with the old
and new conditions, remaining fuel energy and capacitor charge. Repeated updates,
materialization and save/load preserve the condition without repeating entries.
The first healthy observation initializes the record silently. `--fueltest`
includes controlled online/offline depletion, duty retention, history deduplication,
recovery, idle timing and persistence checks. Rescue tasks are not implemented.

## A-Life salvagers

**Salvager** is a civilian role with a recurring station-board `salvage` job.
One starts in each populated planet system, with shared population timers
replacing losses. Its saved home remains the planet while it visits that
planet's moons. Jobs are reserved exclusively, and successive assignments
rotate through the system's local stations and moon routes. F1's existing
**Spawn and arena** role picker can spawn a salvager in a supported home system;
F6 shows its current job, activity and lifetime salvage earnings.

Salvagers fly toward real loose cargo and collect it with the normal tractor
transport. They return to a local station when loaded, their collection window
ends, nearby loot is exhausted, or they need maintenance. Remote salvagers
reserve and consume saved pickups, using the shared offline-loot accounting;
they cannot collect a second copy from an area whose live scene owns the items.
This first role collects ordinary loose pickups such as ore, ammo and scrap;
opening containers and dismantling wrecks remain separate work.

At the destination station they sell recovered items at the normal resale price,
put the goods on its market shelf, and receive credits on their own NPC record.
The player's wallet is unaffected. Starting supplies are not sale cargo; fuel
and ammunition reserves are retained, including recovered supplies needed for
the next trip. Full resale shelves handle onward sales like normal player trade.
The job completes, its reservation is released, and the salvager chooses another.

Identity, cargo, the recovery manifest, earnings, visits and board reservations
survive online/offline changes and save/load. Pirates regard salvagers as civilian
prey. The same fuel, stranding and maintenance rules apply as for other NPCs.
`T.salvagerPopulation`, `T.salvagerLoad`, `T.salvagerCollectTime`,
`T.salvagerRange` and `T.salvagerStay` control population and pacing.

Saved task assignments whose implementation is unavailable are suspended rather
than completed or discarded. Their cargo, delivery phase and reservation survive
save/load. NPCs wait for task support instead of accepting replacement work.
When that task kind is registered again, the same assignment resumes without
running pickup preparation again. Explicit cancellation or the worker's death
still releases its reservation normally.

Freight orders pay NPC haulers `(2 + route AU) × delivered units` credits,
rounded down to whole credits. `T.freightCreditsPerUnit` controls the base rate;
`T.freightCreditsPerAU` controls the AU surcharge. Route AU sums the delivery's
mass-driver legs at posting time, quoted to hundredths. Local and planet–moon
runs use the base rate. Empty pickup travel and service detours add no charge.
Existing flat-rate contracts retain their agreed price. The destination commissions the shipment from an
unlimited operating budget; haulers do not purchase the goods. The quoted rate
survives saves and service detours. Pickup earns nothing, lost cargo earns
nothing, and reduced loads earn proportionally. F6 shows each NPC's credits,
freight earnings, quoted AU, unit rate and active delivery payment. Successful deliveries record a
`freight_delivered` simulation outcome with cargo, route and payment.


NPCs have saved `ambition` and `aggression` traits from 0 to 1, visible in F6.
They are generated from each NPC's ID, including existing saves, without
consuming the simulation's random sequence. Ambition shifts freight selection
between nearby work and longer, better-paying shipments; urgency and feasibility
still take precedence. Aggression modestly adjusts combat engagement odds,
robbery resistance and armour retreat thresholds. Pirates use the same odds
threshold online against NPC opponents and offline; retaliation is unaffected.
Roles, weapon damage, and fuel requirements do not change.


All persistent NPCs use one controller (`src/npc.lua`). Freight, salvage,
mining, patrol, raid and fencing are task handlers; an NPC's identity never
selects a controller or grants access to work. Population templates seed a
ship, equipment, home, affiliation, authorization and `workProfile`. Population
groups count replenishment only. Profiles favor freight, salvage, industrial,
police or raiding work; `workWeights` can override each category, with zero
disabling it. The stable weighted choice advances only on job acceptance.
Capabilities and authorization are checked before ranking; opportunity scoring
and route checks then pick a feasible offer. Jobs choose destinations and operations. Shared actions handle steering,
positioning, claims, execution timing, interruption and completion.

Faction police receive explicit grants, for example
`{kind="police", issuer="zhuhai", jurisdiction="mars"}`. A patrol offer declares
its `issuer`, `jurisdiction`, and `requires={authorization="police"}`. Both issuer
and jurisdiction must match a grant; affiliation or preference alone grants no
authority. All patrol work requires an armed ship. A freelance patrol offer can
omit the authorization requirement and use the same handler, without granting
police powers. Freelance contracts protect their declared jurisdiction while
active; permanent police remain on call while doing other work, including
service returns. Police enforcement uses standing with the grant's issuer;
affiliation affects personal reputation independently of occupation.
No faction-to-faction diplomacy is introduced.

F6 shows identity, preferences, affiliation, authorizations and the active task.
This architecture targets fresh saves; no old-role save migration is provided.


NPC execution uses registered `travel`, `dock`, `hold`, `approach` and `work`
actions. Mining and salvage share their approach and work runner, including
online/offline resource ownership and cancellation. Operations (`drill`,
`collect`, `recover`) change resources and inventory; they do not steer ships.
F6 shows the current action, target, phase and pause/failure reason. See
[Adding NPC jobs and actions](docs/npc/npc-actions.md) for the extension contracts.


## Economy model

`love . --econmodel` prints what the economy must make and haul, and where it's short, from the data files in about a second. Run it before changing recipes, facilities or stations. See docs/economy/economy-model.md.

## Tests

`love . --test` runs the whole suite (`tests/fast.lua`) in about half a minute: every map loads and runs for a second, ten seconds of play on the starting map, a save/load round trip, and one simulated hour of markets. Keep it that small; don't add long soak tests to it.
