# Industry definitions

`data/industry.lua` owns recipes, facility types, service reserve policies and food's consumption/shortage parameters. `src/world_layout.lua` installs facilities at stations. `src/industry.lua` executes recipes and allocates shared facility time; `src/markets.lua` supplies local quotes and customer bids. `src/commodities.lua` compiles the station/recipe indexes used by freight and demand queries.

## Add a production chain

Define the items in `data/items.lua`, then add a recipe to `D.recipes` before the definition-finalization loop:

```lua
{id='make_components', item='components', time=1,
 inputs={{item='steel_plate',n=2},{item='explosives',n=1}},
 outputs={{item='components',n=8,cap=160},{item='water_ice',n=1,cap=40}}}
```

`item` names the primary output and its stock-flow owner. Every output has an integer quantity and storage cap. The shorthand `item`, `batch` (default 1) and `cap` defines a single output. `time` defaults to one processing unit per batch. No inputs means direct extraction; it doesn't require a separate producer implementation.

Add a facility type:

```lua
component_works={policy='profit',recipes={'make_components','make_other_components'}}
```

Install it in a station definition:

```lua
facilities={assembly={type='component_works',capacity=24}}
```

The installation ID is independent of the type. Omitting `type` uses the installation ID as the type. Capacity is processing units per game hour, shared across the supported recipes. A recipe may be installed only once per station; use the installation's capacity to represent several identical production lines. Separate installations supporting different recipes have independent capacity pools.

Policies:

- `fixed`: equal shares across supported recipes.
- `profit`: allocations gradually follow reachable customer revenue minus freight and local input costs, per processing unit. Near-equal positive margins preserve the existing mix. No profitable demand eventually idles the facility.
- `orders`: choose one declared recipe at a time, rotating after completed output. Used for finished ships supplied to a dealership; a full sales lot or no suitable commercial parking idles assembly.
- `adaptive`: the existing single-product industry response, slowing with stock accumulation and accelerating with unmet demand when inputs are present. Authored capacity is multiplied by the existing 0.25–4 adjustment. Multiple recipes divide that capacity equally before their adjustments.

New recipe outputs participate in local pricing by default; set `market=false` to retain catalogue prices. Legacy fuel and food definitions retain their original pricing behavior. All recipe inputs and outputs automatically participate in the goods list and receive a stocked storefront if the station's shops don't already list them. Freight generation and saving need no item-specific additions.

## Inventory and demand

The executor uses unreserved inputs and physical output storage. Outputs are produced atomically in whole batches: a full co-product store stops the entire batch. Reading a secondary output also catches up the primary recipe. Fractional processing progress persists; time blocked by missing inputs or storage cannot accumulate into a production burst.

Fractional input quantities use saved material credits. Farming, for example, consumes one fertilizer cargo unit for twenty food batches without creating fractional inventory. All outputs still have whole cargo quantities.

Station `reserves={item=quantity}` sets explicit local reserve floors. `D.reserves` and recipe `reserve` entries specify minimum service stock, either `minimum` units or `stacks`, an optional service requirement, producer exclusion, and an `openingMultiplier`. Ammunition uses two stacks at supplied customer stations; repair services retain their steel floor. Fuel retains its existing service floor.

Factory input demand follows allocated work and output room, using a half-hour operating buffer (`D.inputHours`, overridable per facility type or installation). Profit facilities keep a starter batch for each usable ingredient so an idle recipe can restart. Independent facilities’ buffers add together. Full output stores stop new input demand; farms allow for food consumed during the buffer interval. Dealerships order frames for their next selected assembly job.

Factory consumption is tracked separately from service consumption. Past factory throughput cannot maintain a large input target after production stops; repair, ammunition and fuel service reserves still apply. Each economy update trims unclaimed excess freight when demand falls, preserving accepted shipments and cargo already in transit. Ordinary buyers can order up to twice their target, so the default operating buffer supports roughly 30–60 minutes of work. Fuel recipes use the same input allocation weight as other recipes.

`openingInputs={item=hours}` on a facility type seeds input stock according to its most input-intensive recipe. Recipe `opening` supplies a default initial primary-output quantity. These are opening world stock, not periodic restocking.

## Food and event-driven consumers

Food consumption and its gradual output penalty remain a consumption policy, rather than pretending to be manufacturing. Farms execute `grow_food` through the same recipe controller as the other facilities. Food production remains exempt from its own shortage penalty. Farm output and station food-use rates are unchanged.

Repairs, rearming and fuel sales remain event-driven consumers of the shared available-stock API. They do not need a manufacturing loop. Manufacturing cannot consume their freight reservations, and service consumers cannot consume manufacturing shipments reserved for pickup.

## State and inspection

Facility mixes and margins are saved in `universe.facilities`, keyed by station/installation. Recipe processing carries and input credits are saved with the shop's recipe state. Market prices and bids are saved separately in `universe.markets`. This refactor does not migrate the previous save schema.

F6 lists each installed facility, capacity, policy, recipe allocation/margin, output stock/prices, and available versus physical inputs.

Run `love . --test` for the fast check suite.

## Typed ship outputs

Recipes with `stockless=true` and `storefront=false` can declare `outputs={{kind='ship',hull='brute_anvil',n=1}}` instead of a primary cargo item. Inputs and processing time still use the shared executor. The output adapter in `src/industry_outputs.lua` checks dealer capacity and appends a specific ship with its fit, paint and quoted price. No cargo item is created for the finished ship.

Who builds which hull, and at which yard, is [`data/manufacturers.lua`](../../data/manufacturers.lua); [manufacturers.md](../manufacturers.md) is the generated overview. Each maker's yard gets its `<id>_assembly` facility and its dealer's hulls from there. A hull's frames and parts follow its price and mass (about one frame per 25k, two electronics per 5k, one plate per 50 mass); a maker entry can override one hull. Manufacturing is scheduled with the economy for all inhabited stations. Ordinary dealers' timed replenishment also runs on that schedule. Reading a dealer list, drawing a hangar, or looking up a lot never advances production or restocking.

Scheduled recipe carries and selected work save with the facility; ship outputs save with dealer inventory. Full lots and missing/reserved inputs discard blocked whole-batch time. Each assembly facility has two processing units/hour; a hull's time in units equals its weight in `data/industry.lua`, so a light hull takes one hour and a heavy one several, before food penalties and supply limits. Both sales-lot capacity and suitable physical parking bound output. The shared dealer parking planner applies the normal grid, doorway, berth-size and station-hull clearance checks, including at remote stations. `D.dealerParking` reserves the bottom 25% of hangar rows and the two largest berths for guests. Ships receive saved bay/berth assignments at production; the planner also accounts for docked NPCs and live docked ships. If the selected hull cannot fit, assembly can choose another supported hull that can. If none fits, frame orders and production stop. Timed restocking and opening dealer inventory obey the same commercial-space limits.

`love . --industrycatalogue` prints the complete output and installation catalogue from the current data.

## In-game production explanations

F6's factory panel shows a derived status for every recipe: active batch progress, waiting behind another assembly job, missing input (including stock reserved for freight), full output storage, sales/parking capacity, no profitable customer demand, or a food-shortage slowdown. Consumer installations are labeled as consumption. Fractional material credits count as usable input, matching the executor. These explanations are derived from current limits rather than maintaining a second production state machine.

F6's freight/population panel also shows arrival deferrals, including the absence of an affordable suitable ship. See [used-ships.md](../npc/used-ships.md) for shared sales inventory and population acquisition.

## Planning rules

- Every recipe gets the same default input allocation weight (fuel used to get four times as much).
- A factory plans half an hour of allocated work, limited by its output room, plus a starter batch for an idle but profitable recipe. Ordinary import orders can refill up to twice that target.
- Factory usage and service usage are accounted separately. When an output bin is full, unclaimed excess freight is released; shipments already accepted stay intact.
- Rated capacity is a budget, not guaranteed throughput: food, prices, inputs, storage and transport all limit actual output. The feedback test checks the budgets against the definitions.
- Surface drills (such as on Ceres) use the solid body boundary for their material, not the sinking-salvage exclusion band that ordinary salvage uses.

## Supply chain layout

The rules for where a good is made:

1. **Roles by region.** Earth and Luna are the high-tech centre. Mars is heavy industry, Mercury the smaller second. Titan is the Diwan's chemical moon. Jupiter and Uranus supply feedstock from their atmospheres.
2. **One major supplier and one or two minor ones**, at roughly 50 / 30 / 20 of capacity, so losing the major slows a chain without stopping it.
3. **Broad names over new items.** A good is added only when no existing one can stand in for it.
4. **Every good has a legal sink.**
5. **Logistics hubs stand for surface industry** (`surface=true`): a body's surface works ship to orbit and sell through its logistics station.
6. **Shipyards build only ships.**
7. **Each module line is built at one works**, with a pair of signature inputs (`D.moduleSignature` in `data/industry.lua`).

The installed capacities come from `love . --industrycatalogue`.

## Fuel and canisters

Fuel is 2,500 energy per canister. One ore presses two empty canisters. The supply chain has headroom for fuel plus hydrogen skimming (up to 208 canisters/hour):

| Facility | Nominal output/hour |
|---|---:|
| Heaven-Ladder (Mars) canister press | 10,000 empty canisters |
| Ganymede Canister Works (Ganymede, Jupiter) press | 2,000 empty canisters |
| Ceres Cracking Works (Ceres quarry, Ceres) press | 1,200 empty canisters |
| Fuchs Slag Works (Tombstone) press | 800 empty canisters |
| Ceres Cracking Works (Ceres quarry, Ceres) deuterium cracking | 1,200 fuel canisters |
| Each of four Jupiter/Uranus fuel refineries | 2,400 fuel canisters |

Producers store 6,000 empty canisters and 4,000 fuel. Fuel service stations keep a minimum of 120 canisters and open with 240. Presses and refineries start with half an hour of their inputs. These are one-time opening stocks, not periodic grants. With less supply than this the economy fails to bootstrap: NPCs queue to refuel, shelves empty, and mining and freight stop.

## Dealership assembly

A manufacturing dealership declares `assembly="<name>_assembly"` (for example `redfu_assembly` at Red Furnace Shipyard (Mars)), naming an installed facility. Each hull's recipe takes hull frames and processing units by its weight in `data/industry.lua` (a Crane takes one of each, a Gila three). Assembly runs in the economy update, whether or not anyone is watching, and requests frames only for the next selected ship. Full lots, or lots with no suitable parking, request none. A built ship gets a real bay or berth, keeping the guest hangar strip and the two largest guest berths free. Non-manufacturing dealerships keep their timed replenishment.

Hull frames start only at installations whose type declares `openingOutputs`. Heaven-Ladder (Mars) rolls steel and makes the frames that the Mars yards consume.

### Frame materials

Every hull is built on one of three frame materials (`D.frames` in `data/industry.lua`), so a shortage of one stalls only the yards that build on it:

| Material | Frame item | Made from | Parts plate | Frame works |
|---|---|---|---|---|
| steel | `hull_frame` | 5 steel plate | steel plate | `shipworks`: Terminator Station (Mercury), Heaven-Ladder (Mars), Ontonagon Campus (Ceres quarry, Ceres), Keystone Yard Incorporated (Quarry, Providence) |
| titanium | `titanium_frame` | 3 titanium plate, 1 steel plate | titanium plate | `titanium_shipworks`: Terminator Station (Mercury), Heaven-Ladder (Mars), Ezion-Geber (Saturn) |
| composite | `composite_frame` | 3 composites, 1 siloxanes | composites | `composite_shipworks`: Ezion-Geber (Saturn), Triton Logistics (Triton, Neptune) |

A hull's assembly takes its material's frame, and its parts plates (`D.assemblyParts[...].steel`) in that material too. Each hull says its material in its own file (`frame = "titanium"`, set in the ship builder); the recipes read it from there. Steel: Ferrous, Red Furnace, MACK, Brute, Briggs. Titanium: Angelmaschinenwerft, Intaki, Estates Military. Composite: the Diwan's service hulls.

Titanium ore comes only from station extraction (`titanium_mine`: Terminator Station (Mercury), Thule Prime (Luna), The Star-Breaking Mine (Phobos, Mars)); nobody mines it from rock. `titanium_refinery` at Terminator Station (Mercury) and Heaven-Ladder (Mars) turns three ore into a plate.
