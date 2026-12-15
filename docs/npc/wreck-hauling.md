# Wreck hauling and salvage yards

Code: `src/wreck_haul.lua`. Test: `tests/wreck_haul.lua` (in `love . --test`, alone with `love . --wreckhaul`). Probe: `love . --probe wreckhaul`.

Small salvage stays shooting work: loose cargo, pieces shot off a wreck and stripped hulks are the salvage board's (`src/salvager.lua`), and crews shoot or drill them apart and sell what spills. A dead ship that is still mostly in one piece is worth more whole, so it goes to the breakers on a berth.

## The yards

The salvage yards are the stations with role `salvage` in `src/world_layout.lua`:

| Yard | Location |
|---|---|
| Hollows Breakers | The Hollows, Mercury space |
| Graveyard Breakers | The Graveyard, Earth space |
| Spur Salvage | The Spur, Tombstone space |
| Rag and Bone | Uranus space |

Each has the shipyard service and a used lot of its own (`D.def` returns a "Refit yard" for it, `src/dealers.lua`), with no opening stock: only the ships it refits go on it.

## The job

- **Listing.** Once a game minute (`WH.tick`, from the map's A-Life chores) every haulable wreck gets one `wreck_haul` offer on the board, bound for the yard fewest legs away. A wreck is haulable when it is a dead ship's hull (a saved wreck in `u.alifeWrecks`, a husk saved with its area, or a husk in the loaded map), not a broken-off part, not drilled, not yours, has at least `T.wreckHaulMinFrac` of its hull still on, and some hull design has a berth it fits.
- **Who takes it.** Any NPC whose ship has berths (capability `berths`) with a free berth that fits, already in the wreck's planet system. Ship movers (`ship_hauler`) take it between deliveries; scavenger-tempered haulers prefer it when they fly a carrier. A planet whose system has a salvage yard wants one berth hauler for it (`WH.berthsWanted`, added to the hauler population's ship-mover target).
- **Keeping the shooters off.** For `T.wreckHaulGrace` after a wreck is first listed, and for `T.wreckHaulHold` once a hauler holds the job, salvage crews leave it alone (`WH.reserved`, checked by the salvage board and by `src/offline_loot.lua`). A saved wreck taken by a hauler lasts that long too. After the grace, an untaken wreck is fair game to shoot apart as before.
- **Clamping.** In the wreck's area the hauler works it with the `clamp` operation (target provider `wreck`): it holds alongside for `T.wreckClampTime`, then the wreck comes off the map onto the berth as a ship record with `rec.wreck` set, drawn dull. Online and offline run the same operation. Clearing the wreck pays the usual wreck bounty (`src/wreck_bounty.lua`). A carrier that dies drops its wrecks as wrecks again.
- **Selling.** At the yard the hauler is paid the offer's value: `T.wreckHaulIntactRate` of the hull's stock price for an intact wreck, `T.wreckHaulScrapRate` times the share left for one missing pieces, never less than its steel. Whatever was still in its hold goes into the yard's stock.

## Scrap or refit

An intact wreck (nothing shot off or stripped) is refitted with a `T.refurbishChance` chance: it goes on the yard's lot as a used ship with its stock fit and `T.refurbishCondition` of its armour, if there is parking for it. Everything else is scrapped: the hull's steel plate (`Game.wreckSteel`) goes into the yard's stock, and each module it died with survives with the usual `T.moduleSalvage` chance into the yard's resale. `u.salvageYards[station]` counts what each yard bought, scrapped and refitted.
