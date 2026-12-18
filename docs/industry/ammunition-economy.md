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

Each recipe stores up to eight batches. Full storage or missing ingredients does not bank unused factory time. Factories start without finished ammunition, and no station keeps a fixed reserve (B-086). Makers and full markets shelve every munition in their Armory. Anywhere else, the Armory shelves only what the station's own captains ordered: an NPC with a home station that finds a munition short at any stop records the shortfall as demand at its home (`E.demand`, from `src/supplies.lua`), and once that use reaches `T.armoryOrderRate` an hour the home shelves it (`Stockpile.refreshArmories`, every economy minute) and wants it, so ordinary freight brings it in. A captain with a forward base of its own orders into the base's locker instead (`Supplies.order`, `BuyOrders.placeNpc`): the same freight job as a player's buy order, paid from its credits, one open order per good, kept in `u.buyOrders.npc` apart from the player's list. It takes the delivery aboard whenever it visits the base (`Supplies.fromLocker`), and an idle captain that's low flies out to rearm when something is waiting (`NpcAssets.baseVisit`). An NPC with neither a base nor a home (a vagrant) orders nothing and buys where it's sold. NPCs buy munitions only off a shelf the player can see too (`Stockpile.sells`).

NPC rearming respects each weapon's selected ammunition and takes only what the station has. Shortages leave ships partially supplied. Player purchases consume the same finite stock; sales replenish it. These products bypass automatic shop restocking. Debug supplies remain unlimited. Missiles and torpedoes also require electronics and share this facility; see [electronics-economy.md](../industry/electronics-economy.md). Drones and flares retain their existing supply behavior.

Run `love . --test` for the fast check suite.
