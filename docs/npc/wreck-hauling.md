# Whole wrecks and salvage yards

Code: `src/wreck_haul.lua`, as part of the salvage job (`src/salvager.lua`). Test: `tests/wreck_haul.lua` (in `love . --test`, alone with `love . --wreckhaul`). Probe: `love . --probe wreckhaul`.

Salvage is one job on one board. What a crew does with a piece depends on the piece and on its ship.

## The yards

The salvage yards are the stations with role `salvage` in `src/world_layout.lua`:

| Yard | Location |
|---|---|
| Hollows Breakers | The Hollows, Mercury space |
| Graveyard Breakers | The Graveyard, Earth space |
| Spur Salvage | The Spur, Tombstone space |
| Rag and Bone | Uranus space |

Each has the shipyard service and a used lot of its own (`D.def` returns a "Refit yard" for it, `src/dealers.lua`), with no opening stock: only the ships it refits go on it.

## Whole wrecks on the salvage board

The salvage board (`S.pieces`) lists each wreck, container and bit of loose cargo as before. A dead ship's wreck that is still mostly in one piece is listed **whole** (`o.whole`), bound for the yard fewest legs away (`o.yard`), and worth what the yard pays for it. A listing kept from one refresh to the next follows its piece: it reads whole, with its hull and yard, only while the piece is still whole. Whole means: a saved wreck, a husk saved with its area, or a husk in the loaded map (the map you're in, not one open beside it); not a broken-off part, not drilled (yours counts: a crew can haul it off before you get back to it, though the shooters still wait out your claim); at least `T.wreckHaulMinFrac` of its hull still on; and some hull design has a berth it fits. Small salvage (loose cargo, pieces shot off, stripped hulks) is listed as before.

- **A crew with a free berth that fits** takes the whole wreck as a haul (`t.haul`). In the wreck's area it holds alongside for `T.wreckClampTime` (operation `clamp`, target provider `wreck`, the same online and offline), and the wreck comes off the map onto the berth as a ship record with `rec.wreck` set, drawn dull. Clearing it pays the wreck's posted bounty, if its system's authority posted one when the ship died (`src/wreck_bounty.lua`). Before it goes on the berth, what fits of the wreck's cargo moves into the crew's own hold (the salvage manifest, `r.salvageCargo`). The crew then flies to the yard and sells the wreck, then takes that cargo on to the nearest market that isn't a yard (the yard's own area, its moon's planet, or the planet whose space it's in) and sells it there at the usual salvage rate (`S.sell`); with none to reach, the yard's market takes it. Docked short of the yard (it clamped on just before docking, or had no way there from where it was) it sets off again from there (`WH.continue`), and with no way to the yard for `T.wreckHaulGiveUp` the job ends and the wreck is written off. A job that ends without the sale takes the wreck off the berth of the record and of the live ship alike (`WH.unload`), so folding the live ship back into its record can't bring it back; a wreck on a berth from a job the ship no longer holds is dropped (`WH.dropOrphans`). A carrier that dies drops its wrecks as wrecks again.
- **A crew without one** shoots a whole wreck apart for what spills, like any wreck, but only while no carrier that could take it works salvage in that planet system (`WH.leftForCarriers`, checked when a crew takes the job and when it picks what to shoot). With a carrier about, whole wrecks are the carrier's; with none, nothing piles up.
- **Carriers:** any NPC that works salvage and flies a hull with berths. Berth ships (`ship_hauler`) have two trades weighted alike: moving new ships and salvage. A planet whose system has a salvage yard wants one berth hauler (`WH.berthsWanted`, added to the hauler population's ship-mover target).

The yard pays `T.wreckHaulIntactRate` of the hull's stock price for an intact wreck, `T.wreckHaulScrapRate` times the share left for one missing pieces, never less than its steel.

## The player

Flying a ship with berths, hold the tractor beam on a whole wreck (one the board would list as whole, your own included) and it is reeled onto a free berth that fits, the same as an unpiloted ship (`B.towable`, `B.stepTow`); a tap still opens its loot. It rides as a wreck record, with armour of its own, and if it is shot off it drops as a wreck again. Docked at a salvage yard, the hangar's unload sells it to the yard (`WH.sellPlayer`): the same price a crew gets, cargo left aboard included, and the same scrap or refit. Loot it first (tap the beam) to sell its cargo at full price elsewhere. Anywhere else it stays aboard ("only a salvage yard buys wrecks").

## Scrap or refit

Whatever is still in the wreck's hold goes into the yard's stock, and the yard pays `T.wreckCargoRate` of its list price for it on top of the hull's price. An intact wreck (nothing shot off or stripped) is refitted with a `T.refurbishChance` chance: it goes on the yard's lot as a used ship with its stock fit and `T.refurbishCondition` of its armour, if there is parking for it. Everything else is scrapped: the hull's steel plate (`Game.wreckSteel`) and a little electronics, heavy metals and plastics per tonne (`T.wreckScrap`, rough numbers for the economy to tune) go into the yard's stock, and each module it died with survives with the usual `T.moduleSalvage` chance onto the yard's parts counter.

The parts counter: stripped modules wait in the yard's record (`u.salvageYards[station].parts`, saved, filled whether or not anyone is docked; at most `T.partsCounterMax`) and go on the market shelf when it is opened (`WH.stockCounter`). There they sell as used parts at `T.partsCounterRate` of list, above the sell rate so they can't be flipped, and leave after `T.partsCounterTime` (four hours). Any module on resale at a yard's shelf is priced this way (`WH.usedPart`, `Game.buyPrice`). `u.salvageYards[station]` counts what each yard bought, scrapped and refitted.
