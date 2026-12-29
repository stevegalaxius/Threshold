# Station editor: custom docks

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

A berth's `heading` is its way out: the direction a ship backs off the pad,
pointing into open space, never into the hull behind it. NPCs fly in along
that line (`src/dock_route.lua`), and `love . --test` fails if any berth of any
layout has no clear straight for the hulls that fit it. Providence's berths
once all faced the wall behind them and no ship could ever reach one. A berth
too tight for the longest hulls to turn in can take `maxLength` to keep them off.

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

A cycler's hull (`data/stations/cycler_*.lua`) is a station like any other. Its
engine bells are parts ticked **Main engine bell** or **Braking engine bell**; the
canvas shows them lit ([cyclers.md](../world/cyclers.md), The hulls).
