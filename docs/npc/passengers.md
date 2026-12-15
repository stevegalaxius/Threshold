# Residential stations and passengers

Code: `src/passengers.lua`. Config: `residential = { population, homes, routes }` on a station in `src/world_layout.lua`. Housing is its own capability: it grants no industry, market or ship sales.

Residential stations (see [`docs/stations.md`](../stations.md)): Daybreak Commons (Mercury), Cytheria (Venus), Elysium (Earth), Tranquility Commons (Luna, Earth), Ziwei Huan (Mars), Ceres Commons (Ceres), Providence (Providence), Charterhouse (Tombstone), Gor (Antichthon), Olympus (Jupiter), Bowman's Folly (UAE-1) (Europa, Jupiter), Galileo Regio (Ganymede, Jupiter), Asgard Station (Callisto, Jupiter), Shiloh (Saturn), Jotbathah (Enceladus, Saturn), Hazeroth (Titan, Saturn), Harland House (Triton, Neptune), and one minor habitat, The Lagrangian (Earth-Moon L5, Earth space).

Each has two kinds of route:
- **work**: commutes to stations in its own system. Heaven-Ladder is Ziwei Huan's most heavily weighted workplace.
- **visit**: trips to residential stations on other planets. Every residential station has at least two, so trips between planets come up everywhere, not only at Mars and the Moon.

Tranquility Commons and Ziwei Huan have their own passenger-service market profiles, with climate pods and navigation computers but no dealership. Unspecified station markets use a general supply catalogue without a named dealer; 

## Contracts

- Each residential station may post one contract every `T.passengerInterval` (300 s). Stations are staggered by id.
- Demand cap per home: `clamp(round(population / 1000), 1, 6)` open contracts. Accepted contracts and parties already aboard count toward it.
- At its cap, a station withdraws its oldest offer nobody has taken for `T.passengerStale` (15 min) and posts a fresh one, so unwanted offers don't hold its demand. Any unaccepted offer is withdrawn after `T.passengerExpiry` (30 min). Industry never depends on passengers.
- Party size is 1 to 8, drawn as `1 + floor(x ^ T.passengerPartySkew × 8)`: small parties are more usual, full cabins common enough (about 4 on average). Each passenger takes one climate cell. Work routes run in both directions: 40% of commutes are going home.
- Contracts are `kind='passenger'` offers on the shared board (`src/tasks.lua`). NPCs choose them through work preferences (`passenger` weight: freight_regular 3, generalist 2, scavenger 1, others 0). Players take them on the Jobs tab.

## Journey

When a contract is posted, its route (`Transport.route`) is measured once (`P.measure`):
- `o.flown`: pixels flown under the ship's own power (local legs, moon lanes).
- `o.fixed`: seconds no engine shortens: waiting for and riding a cycler, riding a mass driver's lane (`T.laneFlow`), and `T.passengerDockSeconds` at each end.

A ship's journey is `flown / its travel speed + fixed`. The reference ship's journey in minutes (`P.minutes`) prices the fare; the ship's own journey scores the job for NPCs (credits per second, the run to the pickup included).

## Fare

`party × (80 + 10 × journey minutes + 60 × route AU) × (1 + comfort premium + speed incentive)`

- Journey minutes are the reference ship's, capped at `T.passengerFareMinutesCap` (90) so a long cycler wait isn't a windfall. A party of four pays about 450 on a local commute and 800 to 3,500 between planets.
- Comfort premium: up to +40%. It uses the average comfort of the seats the party fills, best seats first. Built-in climate holds carry `comfort` (Wayfarer 1, Pony 0.5). A Climate Pod gives 0.3.
- Speed incentive: up to +25%. It is computed from the ship's NPC cruise speed, which is already capped at ±15% of the reference hull, and only counts the flown share of the journey. Cycler and mass-driver legs take everyone the same time, so raw top speed earns nothing extra there.
- The fare is locked on acceptance (`t.fare`, `t.fareDetail`), so a refit afterwards does not change it.

## Residential homes

Ships living at a residential station park in its berths, like at any other home. `homes` caps how many new ships choose it: when a home is picked, residential stations with homes to spare come first. Established homes are never redistributed. The idle grace period, home return and work search are all unchanged.

F6 shows the passenger status (parked at residential home, waiting for a home berth, travelling to pickup, carrying N passengers), the locked fare, and why an NPC can't take the nearest passenger contract.

Measure: `love . --probe passengers` (posted, delivered, expired, fares, residents per station). Few NPC hulls have climate seats yet (B-082), so many trips between planets still expire unclaimed.
