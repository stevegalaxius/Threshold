# Mining production clock

Sites accumulate elapsed production at a steady interval equal to the old emission interval's mean: (2.5 + 8) / 2 = 5.25 seconds per chunk before the existing crew modifier. Chunk appearance, trajectory and potential yield still use the deterministic per-site sequence. Emission timing no longer depends on that random sequence or the number of update calls.

Saved site state contains `productionAt` and fractional `productionCarry`. Production creates ordinary persistent resource records, with historical birth/settle times, up to the existing cap of 18 outstanding resources per site. Station ore stock caps still stop production. Full sites discard blocked time. Collection/removal settles the affected site's production before freeing its capacity. Existing asteroid drilling, collection and delivery remain unchanged.

A site's active scene, physical outline and ships crossing the muzzle no longer change its production schedule or spawn records. Bodies materialize from those records at their current simulated positions, waiting if the position is obstructed. Effects use the existing emission timestamps rather than replaying a burst of physical ejections after visiting an area. Old saves without a production timestamp begin accounting at their first update; no historical production is invented.

Run `love . --test` for the fast check suite.

## Before/after comparison

Four three-game-hour offline-dominant economy runs used the same starting RNG seed (34711), before/after code, and the existing economy harness with hourly audits. Temporary instrumentation counted free emergency fuel grants. No fuel/ore rates or fleet settings were tuned.

| Step | Measure | Before | After |
|---|---|---:|---:|
| 5 seconds | Water ice delivered by miners | 630 | 1,048 |
| 5 seconds | Iron ore delivered by miners | 4,361 | 4,250 |
| 5 seconds | Fuel produced | 2,937 | 2,951 |
| 5 seconds | Fuel hauled | 644 | 531 |
| 5 seconds | Final dry fuel-service stations | 33/40 | 34/40 |
| 5 seconds | Free emergency fuel grants | 1,648 | 1,668 |
| 60 seconds | Water ice delivered by miners | 89 | 12 |
| 60 seconds | Iron ore delivered by miners | 461 | 164 |
| 60 seconds | Fuel produced | 250 | 66 |
| 60 seconds | Final dry fuel-service stations | 27/40 | 28/40 |
| 60 seconds | Free emergency fuel grants | 1,080 | 918 |

All four runs completed their requested three hours and failed the existing fuel-coverage assertion. The five-second comparison improves ice delivery by about 66%, but fuel production is effectively unchanged and coverage is not better. Increased raw resource generation alone is not a demonstrated fix for fuel shortages.

The site-level tests establish update-independent emission records under the same cap/collection events. They do not establish update-independent NPC collection, navigation, service or delivery. The coarse full-world runs remain severely cadence-sensitive and are unsuitable for tuning normal-game throughput. They also omit full live physics and combat. A shared initial seed does not keep random streams identical after different decisions consume RNG; these are individual diagnostic runs, not statistical balance guarantees.

Next investigation: mining work/collection timing at coarse steps, ore allocation between canisters and plates, fuel producer input coverage/export reserves, and actual fuel burn versus emergency grants. Logs are retained locally in `soak-results/mining-clock/`. No additional production tuning was applied from these results.

## Belt rock and drill chunks

Belt rock is now mostly barren: only `T.oreRockChance` (30%) of loose rock carries iron, drawn rust-toned with rust flecks. Barren chips crumble to dust. Ice is all water ice as before. A gold core can sit in any big rock, ore or barren, and shows nothing outside until a cut reaches it (the old veins are gone). Drill chunks are always ore, never gold, and smaller (`T.drillRockMin..Max` 24..56, about 1.3 units a chunk against 2.1); the drill interval was cut to 1.55..5 s so a drill's ore per hour is unchanged. NPC miners still work only the drills; belt mining for them is the next step.

## Miners: drills and belt prospecting

A drill takes one more crew only while `T.mineChunksPerCrew` chunks per crew are waiting there. A miner that has found nothing for `T.minerIdleReturn` seconds goes home, even with an empty hold, and picks up other work.

Ambitious miners (ambition of at least `T.prospectorAmbition`) take **quarry** jobs (`src/quarry.lua`). `T.quarryCrews` jobs stay open in each belt system in `T.quarryAreas` (Ceres's belt and Providence). For each shift the miner picks a belt station paying within `T.quarryPriceSpread` of the best price. It undocks there, flies out to its own random spot in the rock band and works it. Rock near the player has physics bodies, so a crew there cuts real rock. Anywhere else, and offline, it earns `T.quarryRate` ore a second plus the occasional rare find. Flying out and back are actions, so a ship that wakes up is where its record said it was. The shift ends with a full hold or after `T.quarryShift`.

`love . --probe miners` reports where miners spend their time and how the pay is spread. Fresh world, 6 h, seed random:

| | Before | After |
|---|---:|---:|
| Waiting at a drill | 47% | 13% |
| Working drill rock | 16% | 14% |
| Prospecting belts | — | 17% |
| Ore paid to miners | 574k cr | 639k cr (165k from belts) |
| Mining pay gini | 0.23 | 0.31 |

The Deep Scanner (`scanner` module) outlines hidden gold cores within its `radarRange` (`src/computers.lua`, drawn in `src/render.lua`). NPCs only spot hidden gold when they carry a scanner or are on a quarry shift (`Prospect.seesCores`). Anyone can see a core once a cut has opened it.

## Selling by need

`Markets.sellQuote` pays a station's floating price in full for any good it uses (target above 0), since that price already falls as its shelf fills. For a good it has no use for, it pays full price only up to `Markets.depot`, the ore stockpile a drill's home or a belt station keeps for freight: `T.makerShelfHours` of what that station has been shipping (`Economy.supplyShelf`, from `Economy.outflow`), never under two loads a buyer would take and at most `T.mineDepotM3`. Drills stop, and crews and belt prospectors take other work, while their station holds that pile past its own target. Past that it pays nothing: a station doesn't buy surplus it has no use for, so nothing is made or hauled that nobody needs. Player sales of floating goods go through it, and so do belt prospectors. A drill crew is still paid its home's full price, because the drill's own depot gate stops crews once that depot is full. When only part of a stack would sell, the cargo screen's price line shows the share it gets. A prospector sells at the belt station that wants the most ore, or at the nearest one when none is short.
