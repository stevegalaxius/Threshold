# Derived prices

List prices for made goods are worked out from their recipes, not typed per
item. The only prices set by hand are the raw goods' base costs. Code in
`src/pricing.lua`, settings in `data/pricing.lua`. To see it, run
`love . --prices` and open `tools/pricing/prices.html` (below).

## Raw goods: the ladder

Raw goods are set on purpose, by design; drill rates, extraction and wages
are tuned to fit them, never the other way round. Each is `anchor` (100, a
unit of pumped water) x how it's obtained (skimmed or pumped 1, mined 1.15,
processed 1.3, grown 1.6) x how scarce it is (plentiful 1, common 1.15,
scarce 1.6, rare 3.5), in `raw` in `data/pricing.lua`. Iron ore is mined and
plentiful (115), food grown and common (184), gold mined and rare (403). The
gas a skimmer puts in a can is on the same ladder (hydrogen 100, deuterium
160). The median good comes out at about twice its old hand price.

## One root: the crew-hour

Every money amount is counted in crew-hours: `hour` in `data/pricing.lua`
(1,200 credits) is what one hour of one crew member's work costs. Labour is a share of each good's materials by tier (below), and skimmed deuterium carries a fortieth of an hour for the gas itself.

The wages, freight fees, bounties and upkeep in `src/tuning.lua` are counted
in the same unit (`T.hour`): police 3.75 hours an hour, a hire 1, a miner's
crew 0.75, a hunter's 1.25; freight handling a sixth of an hour a shipment;
a pirate's head 5 hours; a base's refuel a third. So changing `hour` moves
goods, incomes and costs together, and no price is anchored on what some
job happens to earn (which would feed back on itself).

Police wages come out of faction accounts (`Accounts.factionPay`).
`love . --probe payroll` runs the world offline with the squads' upkeep and
prints each faction's police, the wages asked and paid and its account: on
seed 1 over two hours every faction paid in full (Estates, 18 ships, about
81,000 an hour) and none came near its floor.

## The rule

A made good's price is

    (inputs + freight + work) x (1 + tier markup) x premium

- **inputs**: the cheapest recipe in `data/industry.lua` that makes it from
  inputs (stockless recipes don't count), each input per unit of output at
  its own derived price. Prices chain: titanium ore sets titanium plate,
  which sets titanium frames.
- **freight**: bringing those inputs in over `legAU` in a full `loadM3`
  load, at what the haul costs (`hauler` in `data/pricing.lua`, `P.terms`):
  a crew of 2 plus fuel and wear counted as 2 more crew-hours an hour, half
  an hour of flying per AU and a quarter hour of docking and handling, over
  the hold; plus `T.freightValueShare` and the per-shipment handling. Live
  freight pay (`T.freightCreditsPerM3`, `PerM3AU`) keeps its own terms until
  derived prices go on: raised alone against today's prices, a 4-hour
  `--econhealth` left Mars short of food it couldn't afford to haul in.
- **work** (labour): the crew time in one unit, as the tier's `labour`
  share of its materials and their freight: 10% for bulk goods, 15% refined,
  30% munitions and kits, 60% for parts and luxuries. It comes from the goods
  alone, never from how fast a plant was set to run (plant speeds were tuned
  for supply), so supply tuning can't move a price. Later, crew skill,
  fatigue or upgrades can scale it. `work[id]` sets one by hand (skimmed
  deuterium's gas).
- **tier markup**: 15% to 40% by how much know-how the product takes (bulk,
  refined, component, munition, consumable, fancy). A good without a tier
  line uses `defaultTier`.
- **premium**: a named multiplier with its reason, for goods worth more than
  their making (the illegal drugs). With the crisis cap
  (`T.priceCrisisMax`, 2.2x list) a x3 premium on the fancy tier puts a
  drug's worst-case price near 9x what it costs to make.

Raw goods (no recipe with inputs, or listed in `base`) take their base cost.
Goods with no recipe and no base (keys, kits, packages, passengers) keep their
hand price. Modules and hulls keep theirs too: their recipes size their
inputs from their price, so deriving one from the other would go round.

## Munitions

Munition recipes are plain recipes in `data/industry.lua`: whole units in,
whole units out. Every size of a kind takes the same inputs and makes fewer
of the bigger ones, by the object's size (its volume): 3 steel and 2
explosives make 40 Shell S, 20 Shell M or 10 Shell L. A
new kind of munition is one line per size. Combat stats play no part in
the price.

## The viewer

`love . --prices` prints the table and writes `tools/pricing/prices.html`
(not committed): `tools/pricing/viewer.html` with today's data in it. Open
it in a browser.

- **Every good**: its hand price, derived price and change, the shortage
  ceiling over its cost (list x `T.priceCrisisMax` / cost: the 7-10x target
  for drugs), credits per damage for ammunition, and a bar split into base cost, materials, freight, plant
  time, markup and premium, with a tick at today's hand price.
- **A good's panel** (click it): each part of its price and where it comes
  from, the tree of what it's made from with each input's share, what it
  goes into and how much of their price it makes up, and its recipe's input
  amounts to try.
- **Chain map**: raw goods on the left, each column made from the ones
  before. Clicking a good lights up its whole supply chain and everything
  built on it.
- **Settings**: every markup, plant-hour cost, base cost, premium, tier and
  the freight leg, live. Changed ones are highlighted; "Copy changes as
  Lua" gives the entries to paste into `data/pricing.lua` (and recipe lines
  for `data/industry.lua`).

The page reworks the prices itself, so it carries a copy of the rule. At
the game's own settings it compares its result with the game's for every
good and says so in a banner at the top; if `src/pricing.lua` changes and
the page doesn't, the banner lists the goods that differ.

## Using it

- **Add a product**: give it a recipe. Add a `tier` line if the default
  doesn't fit. `love . --test` fails if a made good can't be priced (a loop,
  or a recipe whose inputs have no price).
- **Retune**: try it in the viewer, copy the changes into
  `data/pricing.lua`, then run `love . --prices`. It prints every good's hand price, derived price, the
  change and how it was built (`recipe: inputs + freight, tier +markup`).
- **`apply`**: on (since PR 274). Off, the prices are worked out but the hand prices in
  `data/items.lua` stand (each item keeps `handPrice` either way). On, the
  derived prices replace them at load. Run `love . --econhealth` before and
  after turning it on or making a big change.

The fast suite (`tests/pricing.lua`) checks that the settings name real
goods and tiers, every made good is priced from a recipe within its markup,
a base cost carries through to what's made from it, and the viewer's data
is complete.

## What isn't counted in crew-hours yet

Audited in December 2026, closing the old pricing follow-up (B-106, then
B-108). Everything in `src/tuning.lua` written as a multiple of `HOUR`
follows the root: the clone fee, police, miner, hunter and hire wages,
retooling, shore leave, base upkeep, head, robbery and wreck bounties,
freight pay and handling, ship delivery and rescue pay. Still set in plain
credits, on purpose for now:

- hull and module prices (hand prices in `data/ships/` and `data/modules.lua`);
- fuel, which isn't priced by the hour of burn;
- NPC cash floors and starting money: `npcSupplyReserve`, `tradeReserve`,
  `restReserve`, `npcSpareReserve`, `npcBaseOrderReserve`,
  `npcStartingCredits`, `crewFounderCredits`, `startCredits`;
- station stakes and opening balances: `stakePercentPublic`,
  `stakePercentPrivate`, `stakeOfferBelow`, `stationOpeningCredits`,
  `factionOpeningCredits`.

NPC miners' pay was badly spread when last measured: about 1.6 crew-hours
an hour on average, but two thirds earned nothing, waiting at full drills
(`love . --probe miners`). Revisit any of these only as its own task.
