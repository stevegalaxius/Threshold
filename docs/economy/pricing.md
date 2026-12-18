# Derived prices

List prices for made goods are worked out from their recipes, not typed per
item. The only prices set by hand are the raw goods' base costs. Code in
`src/pricing.lua`, settings in `data/pricing.lua`, check with
`love . --prices`.

## The rule

A made good's price is

    (inputs + freight + work) x (1 + tier markup) x premium

- **inputs**: the cheapest recipe in `data/industry.lua` that makes it from
  inputs (stockless recipes don't count), each input per unit of output at
  its own derived price. Prices chain: titanium ore sets titanium plate,
  which sets titanium frames.
- **freight**: bringing those inputs in over `legAU` in a full `loadM3`
  load, at the haulers' terms (`T.freightCreditsPerM3`, `PerM3AU`,
  `ValueShare`, `Handling`, `HandlingPerAU` in `src/tuning.lua`). Bulky,
  cheap inputs cost more to make into goods far from where they're dug.
- **work**: optional credits per unit for what a plant puts in besides
  materials (energy, crew, plant time), for goods whose recipe holds only a
  little material. Empty by default.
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

## Using it

- **Add a product**: give it a recipe. Add a `tier` line if the default
  doesn't fit. `love . --test` fails if a made good can't be priced (a loop,
  or a recipe whose inputs have no price).
- **Retune**: change a base cost, a markup or the freight leg, then run
  `love . --prices`. It prints every good's hand price, derived price, the
  change and how it was built (`recipe: inputs + freight, tier +markup`).
- **`apply`**: off, the prices are worked out but the hand prices in
  `data/items.lua` stand (each item keeps `handPrice` either way). On, the
  derived prices replace them at load. Run `love . --econhealth` before and
  after turning it on or making a big change.

The fast suite (`tests/pricing.lua`) checks that the settings name real
goods and tiers, every made good is priced from a recipe within its markup,
and a base cost carries through to what's made from it.
