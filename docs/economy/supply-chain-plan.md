# Manufacturing supply chain rework: plan

Status: built (stages 1 to 5). Follow-up checks are B-042, facility-move knock-ons B-043, the station UI split B-044. The full good-by-good
layout, with today's producers and capacities next to the proposal, is the
sheet "Threshold item economy" in the project; this page is its summary. The
balance pass comes after this work.

## Rules

1. **Roles by region.** Earth and Luna are the high-tech centre. Mars is heavy
   industry, Mercury the smaller second. Titan is the Diwan's chemical moon.
   Jupiter and Uranus supply feedstock from their atmospheres.
2. **One major supplier and one or two minor ones**, at roughly 50 / 30 / 20 of
   capacity, so losing the major slows a chain without stopping it. Where two
   sources fit the lore equally (industrial acids, medical supplies) they split
   about evenly.
3. **Broad names over new items.** A good is added only when no existing one
   can stand in for it.
4. **Every good has a legal sink.**
5. **Logistics hubs stand for surface industry**: a body's surface works ship
   to orbit and sell through its logistics station.
6. **Shipyards build only ships.**
7. **Each module line is built at one works.** Player industry will close the
   gaps later.

## New goods

| Good | Covers | Made from | Used by |
|---|---|---|---|
| Hydrocarbons | methane, tholins, crude feedstock | extracted (Titan), skimmed (Uranus), Triton ice | industrial plastics, siloxanes |
| Industrial gases | helium, neon, argon, xenon | skimmed (Uranus, Jupiter) | electronics, lasers |
| Industrial plastics | polymers, resins, synthetic fibres | hydrocarbons (hydrogen at Uranus) | composites, actuators, medical supplies, pods |
| Siloxanes | silicones, sealants, coatings | silicon, hydrocarbons, alkalines | patch kits (replacing acids), medical supplies, utility modules |
| Composites | fibre-reinforced panels, matrix parts | industrial plastics, silicon | hull frames, drone bays, launchers, reactors, pods |
| Actuators | motors, servos, mounts | steel, superconducting coils, industrial plastics | guns, drone bays, drills, tug beams |

Alkalines gain legal uses: fertilizer (potash), thermal ceramics (flux),
siloxanes (catalyst) and medical supplies (saline).

## Suppliers

| Good | Major | Secondary | Tertiary |
|---|---|---|---|
| Nitrates | Ephraim's Bounty (Titan, Saturn), atmosphere | Olympus and Kyrakos (Jupiter), ammonia | UAE-4 and UAE-7 (Uranus), ammonia |
| Explosives | Abaddon (Titan, Saturn) | Ceres Logistics (Ceres) | UAE-9 (Titania, Uranus); Cinder Works (the Shoals) |
| Fertilizer | Abaddon (Titan, Saturn) | Galileo Regio (Ganymede, Jupiter) | UAE-9 (Titania, Uranus) |
| Hydrocarbons | Ephraim's Bounty (Titan, Saturn) | UAE-4 (Uranus), skimmed | Triton Logistics (Triton, Neptune) |
| Industrial gases | UAE-4 (Uranus) | Olympus (Jupiter) | Kyrakos (Jupiter) |
| Industrial plastics | Abaddon (Titan, Saturn) | UAE-7 (Uranus) | Slag Harbor (the Shoals), recycled |
| Siloxanes | Rephidim (Enceladus, Saturn) | Haephestus Logistics (Mercury) | Jita Orbital Logistics (Earth) |
| Composites | Jita Orbital Logistics (Earth) | The Apollo Heritage Foundation (Luna, Earth) | Rephidim (Enceladus, Saturn) |
| Actuators | Zhuhai Logistics (Mars) | Terminator Station (Mercury) | Ceres Logistics (Ceres) |
| Electronics | Jita Orbital Logistics (Earth) | Thule Prime (Luna, Earth) | Lumen Fabrication (Providence) |
| Superconducting coils | Thule Prime (Luna, Earth) | Lumen Fabrication (Providence) | Pele Works (Io, Jupiter) |
| Thermal ceramics | Pele Works (Io, Jupiter) | Haephestus Logistics (Mercury) | |
| Industrial acids | Pele Works (Io, Jupiter), about half | Venus Logistics (Venus), about half | |
| Medical supplies | Jita Orbital Logistics (Earth), about half | Uruk Station (Ganymede, Jupiter), about half | |
| Steel plate, hull frames | Heaven-Ladder (Mars) | Terminator Station (Mercury) | the quarry depots |

Removed: the nitrate wells at Galileo Regio (Ganymede, Jupiter) and Sinai Deep
(Enceladus, Saturn), the ice-to-nitrate lines at Ceres Dock (Ceres) and Cinder
Works (the Shoals), and the chemical plant at Asgard Station (Callisto,
Jupiter). UAE-9 (Titania, Uranus) keeps its ice wells and chemical plant.

## Station changes

- **Saturn.** Titan is the industrial moon: Ephraim's Bounty extracts nitrates
  and hydrocarbons; Abaddon is the chemical works (explosives, fertilizer,
  plastics, flares, reactors); Gilgal Arsenal builds missiles. Rephidim
  (Enceladus) makes siloxanes and a little composite; Sinai Deep (Enceladus)
  takes over water, ice and alkalines. Shiloh (Saturn) stays a habitat,
  Zebulun's Bounty (Saturn) a farm, and Diwan Military Yards (Saturn) only
  assembles ships.
- **Ceres.** Ceres Dock keeps ice, water, the drill works and the reactor
  works. Canister pressing and deuterium cracking move to a new Concern works
  in the Ceres quarry. Ceres Logistics runs the Concern's surface explosives
  works.
- **Mercury.** Engines move from Brute Industries Shipyard to Terminator
  Station.
- **Logistics hubs.** Jita Orbital Logistics (Earth) carries Earth's
  electronics, composites and medical supplies; Zhuhai Logistics (Mars) Mars's
  actuators; Ceres Logistics Ceres's explosives; Triton Logistics Triton's
  hydrocarbons.
- **Station screen.** Surface industry gets its own group in the station UI
  ("Surface (shipped up)", naming the body) apart from the industry on the
  station itself, and F6 tags surface installations the same way. Display
  only: the simulation already treats both alike, and the goods still sell
  through the hub's market (B-044).

## Modules

Each line keeps one works and gets a pair of signature inputs no other line
shares.

| Line | Works | Signature inputs |
|---|---|---|
| Guns, artillery | Heaven-Ladder (Mars) | actuators, heavy metals |
| Lasers | Loki Laboratory (Io, Jupiter) | industrial gases, superconducting coils |
| Missile launchers | Gilgal Arsenal (Titan, Saturn) | composites, explosives |
| Drone bays | Ashgrove Drone Foundry (Mercury) | actuators, composites |
| Drills | Ceres Dock (Ceres) | actuators, thermal ceramics |
| Engines | Terminator Station (Mercury) | heavy metals, thermal ceramics |
| Reactors | Ceres Dock (Ceres) | deuterium, superconducting coils |
| Utility, avionics | Ashgrove Drone Foundry (Mercury); Kepler Avionics Works (Luna, Earth) | electronics, siloxanes |
| Pods | Ganymede Outfitting Works (Ganymede, Jupiter) | industrial plastics, composites |

## Cycler logistics

Saturn's exports reach Earth and Mars in two rides through Providence (Garden
or Trust run, then the Ring loop), and Venus and Mercury through the Garden run
and the Estates loop. Jupiter is one ride from Mars and Ceres, so its nitrates
feed the Concern's explosives and Zhuhai's ammunition. Earth's composites and
electronics reach Mars in one ride (Ring loop) and the Estates yards in one
(Estates loop). Providence becomes the main transshipment port; the Ring
loop's berths and its logistics hub need checking under load.

## Build stages

1. Nitrogen chemistry and the Ceres split (no new goods). Economy check before
   and after.
2. Gas giant skimming: ammonia to nitrates, hydrocarbons, industrial gases.
3. Industrial plastics and siloxanes; patch kits and medical supplies switch
   over; alkalines' new uses.
4. Composites and actuators; hull frames and modules take their new inputs.
5. Rebalance electronics, acids and medical supplies toward their target
   splits.
6. Docs (industry catalogue, station registry, lore), economy model against
   main, a two-hour soak. Then the balance pass.
