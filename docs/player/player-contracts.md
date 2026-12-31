# Player contracts

Dock at any station and open **Jobs**, then **Freight**. The freight list reads the same offers as NPC task selection; it does not generate separate player jobs. It lists pickups in this station's system. Jobs it can't take yet say why (hold size, climate control, an authorization, or an active contract). Newly generated freight is visible to players immediately; NPCs can reserve it after a 30-second game-time listing window, including when bundling other orders. This provides a chance to accept work without guaranteeing a permanent backlog.

Each row shows source, destination, cargo quantity/volume, delivery payment and quoted route distance in AU. The accepted quantity is limited to available source stock and space in the current ship’s actual grid hold. For a partial load, the row shows the load versus the full order quantity. The remainder stays on the shared board for other workers. Acceptance takes just the selected order, without NPC-style automatic bundling of other goods on the route.

## Payment

New quotes use **200 credits handling + volume × (10 + 6 × route AU)**. Volume is cargo quantity multiplied by the item’s volume in m³. A full 30 m³ order pays 500 credits locally, 680 at 1 AU, or 1,400 at 5 AU. NPCs and players use the same invoice and rates.

The original order’s handling allowance is divided across its quantity. Accepting half of an order earns half its handling allowance; the remainder retains the other half. Combining several orders on one trip caps total handling at 200 credits. Splitting an existing order never creates another allowance. Rounding down to whole credits can lose a fraction of a credit per line. The active contract displays its handling share within the total reward.

Quotes freeze when created. Accepted contracts retain their price across saves and orbital changes; unclaimed older economy listings are refreshed to the new rates. Manufacturing and freight source selection use volume-based freight costs as well.

## Taking a contract

Only one player contract (freight, passengers or a ship delivery) may be active at a time:

1. **Accept freight** reserves the offer and its source stock. If already at the source, cargo loads immediately. Otherwise travel there and use **Load cargo**.
2. Fly to the destination with the goods aboard the current ship, then use **Deliver & collect**. This transfers actual cargo into station stock and pays the existing freight quote into the player’s credits. The shared settlement records the delivery in simulation history and freight statistics.
3. Before pickup, **Cancel contract** releases the reservation. After pickup, return the required cargo to the source and use **Return & cancel**. Missing cargo must be replaced before delivery or return. Goods in station storage or a different ship must first be moved into the current ship.

In flight, open your inventory with Tab and pick **Jobs** on the bar to read the active assignment. Acceptance and cargo handling require completed station docking. Jobs are rechecked on acceptance, so a stale screen cannot steal an offer already reserved by an NPC.

The owner/task lives in `universe.tasks.player`, alongside the normal offers. Cargo remains in the actual player ship rather than a second saved inventory. Existing task saving includes the contract; cleanup recognizes player ownership, and the normal economy preserves accepted orders. Completion uses the same transport loading, stock and payment code as NPC freight.

## Ship deliveries

Ships move between stations on a carrier's berths (`src/ship_delivery.lua`). Two kinds of order go on the same board, and a player flying a ship with a berth that fits the hull can take them from the Freight pane:

- **Dealer restocks:** a dealer that sells but doesn't build ships wants a hull a shipyard has on its lot. Pays 3% of the ship's price plus 1,500 credits per AU of route (`T.shipDeliveryRate`, `T.shipDeliveryPerAU`); the ship joins the dealer's lot.
- **NPC buyers' spares:** an NPC buys a spare hull away from home and has it delivered to its home station, or to its forward base if it has one (`A.buySpare` in `src/npc_assets.lua`). The buyer pays the price and the fee up front; the carrier gets the fee and the ship parks, or moors, as the NPC's.

- **Owned ships:** a ship already owned, parked at one station, sent to another (`SD.orderOwned`, `SD.orderNpcSpare`). In the Ships screen's Hangar, pick a stored ship and use **Deliver to…**: step through the stations with a route (Previous / Next station) and confirm. From anywhere you're docked, select your active ship and use **Bring a ship here…** to step through your stored ships at other stations (`SD.ownedElsewhere`) and call one to where you are. Either way you pay only the hauler's fee (the same rate, on the ship's value). The ship stays parked, marked `rec.deliveryOrder`, until a hauler loads it; it can't be flown, sold or put on a berth meanwhile, and **Cancel delivery** gives the fee back. It parks in your hangar at the far end and its rent is owed there from then on. An NPC whose home moves sends its station spares the same way (`A.rehome`), and only moves or sells them outright when no hauler can. If the hauler is lost with the ship aboard, the owner gets the ship's resale value (`Game.shipSellPrice`) and the fee back, and the ship is not thrown off as a derelict: losing it never pays more than selling it.

An NPC's spare is on the list like any other delivery: collect it from its parking and deliver it for the fee. Handed back with **Return & cancel** at the station you collected it from, it parks there again and the job goes back on the board.

Your own ship orders aren't on the list: you've paid an NPC hauler to bring them.

Steps:

1. **Accept delivery** at any station in the pickup's system. The parking spot at the far end is reserved at once. If you are at the yard, the ship goes straight onto a free berth; otherwise dock there and use **Load ship**.
2. Fly to the destination and use **Deliver & collect**. For a forward base, dock at the base and use **Moor it here**: while you carry a ship for it, its owner's base lets you dock, with only the Jobs tab open (no locker or moorings). If there's no free parking yet, try again shortly.
3. Before pickup, **Cancel contract** releases the offer. After pickup, bring the ship back to the yard and use **Return & cancel**: it goes back on the lot, and an NPC buyer gets its money back.

A ship under contract can't be parked off your berth anywhere else. If your ship is wrecked on the way, the contract fails unpaid.

A lot promised to any delivery is marked `lot.soldTo` (the offer's id); older saves' `lot.playerDelivery` is moved over when the dealer is next read. A player's order no longer needs an NPC carrier nearby to be placed: it waits on the board for one.

## What stays NPC work

The board also holds mining, salvage, patrol and raid duties. Those are not player contracts by design: the player mines and salvages through their own systems (ore contracts, wreck bounties), and patrol is police work. Satellite refuel and launch jobs reach the player as station requests (`src/sat_quests.lua`).

Run `love . --test` for the fast check suite.
