# Ammunition manufacturing

Zhongke Intelligent Manufacturing shares 24 processing units per game hour across their ballistic ammunition recipes. Local input prices and reachable customer bids, less freight, determine profit per batch and gradually shift factory allocations. Industry shortages reduce production through the existing food system. Production requires actual steel plates and explosives.

| Product | Output per batch | Steel plates | Explosives |
|---|---:|---:|---:|
| Solid Rounds S / M | 200 / 100 | 1 | 1 |
| Airburst Rounds S / M | 200 / 100 | 1 | 3 |
| Explosive Shells S | 24 | 1 | 2 |
| Explosive Shells M | 12 | 2 | 3 |
| Explosive Shells L | 12 | 4 | 6 |
| Scatter Shells S | 64 | 1 | 1 |
| Scatter Shells M | 32 | 2 | 1 |
| Scatter Shells L | 24 | 4 | 2 |

Each recipe stores up to eight batches. Full storage or missing ingredients does not bank unused factory time. Factories start without finished ammunition, and no station keeps a fixed reserve (B-086). Makers and full markets shelve every munition in their Armory. Anywhere else, the Armory shelves only what the station's own captains ordered: an NPC with a home station that finds a munition short at any stop records the shortfall as demand at its home (`E.demand`, from `src/supplies.lua`), and once that use reaches `T.armoryOrderRate` an hour the home shelves it (`Stockpile.refreshArmories`, every economy minute) and wants it, so ordinary freight brings it in. A captain with a forward base of its own keeps its munitions at the base instead. The base works as a depot: every economy minute (throttled by `T.npcAssetCheck`) it aims to hold `T.npcBaseStockLoads` (2) full loads of each munition its owner's ship and spare hulls carry, counts what's in the locker and what's already on its way, and orders the shortfall (`NpcAssets.stockBases`, `BuyOrders.placeNpc`). An order is the same freight job as a player's buy order, out to the base's locker, paid from the captain's credits down to `T.npcBaseOrderReserve` (so it can still pay the base's fuel), in the same list as the player's orders with the captain as its `buyer`, so it stays off the player's order screen and cap. There's no limit on how many are open; it orders again whenever stock runs low. Another ship hauls the order in, the captain doesn't. Whatever a base still lacks after its orders, up to what the captain can pay, goes on the market as a bid (`NpcAssets.baseBids`, read by `Markets.update`), so the munition's makers run for a base's shortfall the way they do for a station's. The captain pays list price at the maker and the freight on top, so the bid nets the maker list price wherever the base is (`paysFreight` in `Industry.allocate`). The captain rearms from the locker whenever it's at the base, the way it would off a shelf (`Supplies.fromLocker`), and when it's idle between jobs and low on something the locker holds, it flies out to rearm (`NpcAssets.baseVisit`). Ship deliveries to a base are a separate path (`ShipDelivery.orderNpc`) and are untouched. An NPC with neither a base nor a home (a vagrant) orders nothing and buys where it's sold. NPCs buy munitions only off a shelf the player can see too (`Stockpile.sells`).

NPC rearming respects each weapon's selected ammunition and takes only what the station has. Shortages leave ships partially supplied. Player purchases consume the same finite stock; sales replenish it. These products bypass automatic shop restocking. Debug supplies remain unlimited. What each munition takes is a bill of materials for what the object is (`D.munitions.bill` in `data/industry.lua`, doubled for each size up), filled into the recipes by `src/munition_recipes.lua`; combat stats don't enter it ([pricing.md](../economy/pricing.md)). Missiles and torpedoes also require electronics and share this facility; see [electronics-economy.md](../industry/electronics-economy.md). Drones and flares retain their existing supply behavior.

Run `love . --test` for the fast check suite.
