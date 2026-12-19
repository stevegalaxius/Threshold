--[[
	Derived prices (src/pricing.lua).

	The only prices set by hand here are the raw goods' base costs: what ore,
	ice, gas and food cost where they come out of the ground or the air.
	Every made good's price is worked out from its cheapest recipe
	(data/industry.lua): its inputs at their own derived prices, plus the
	freight to bring them in over legAU (a full loadM3 load, at the haulers'
	terms in src/tuning.lua), plus its tier's markup, times a premium if it
	has one.

	To add a product: give it a recipe. If the default tier doesn't fit, add
	a tier line. To retune: change a base cost or a tier's markup and every
	price built on it moves with it. `love . --prices` prints every good's
	hand price beside its derived one and how it was built.

	apply: false works the prices out without using them (for --prices and
	the tests); true writes them over the hand prices in data/items.lua.

	One root: every money amount here is counted in crew-hours, what one
	hour of one crew member's work costs (hour). Raw goods are the hours it
	takes to get one unit out, plants cost their crew's hours, and the
	wages, freight fees, bounties and upkeep in src/tuning.lua are counted
	in the same hours. Change hour and goods, incomes and costs all move
	together.
]]
local hour = 1200
-- n crew-hours in credits, to the credit
local function h(n) return math.floor(n * hour + .5) end
return {
	apply = false,
	hour = hour,

	-- The haul a made good's inputs are priced over: a typical leg between
	-- neighbouring stations, in a full medium hauler's hold.
	legAU = 1,
	loadM3 = 30,

	-- Raw goods, per unit where they're mined, pumped, skimmed or grown:
	-- the crew-hours one unit takes (iron ore: twenty an hour).
	base = {
		water_ice = h(1/30), iron_ore = h(1/20), silicon = h(1/20), titanium_ore = h(.075),
		hydrocarbons = h(1/22), nitrates = h(1/20), industrial_acids = h(1/20), alkalines = h(1/17),
		heavy_metals = h(1/15), industrial_gases = h(.075), water = h(1/20), food_crate = h(1/30),
		gold_ore = h(.18), cryo_crystal = h(.15),
	},

	-- Margin a maker adds over inputs and freight, by how much work and
	-- know-how the product takes.
	markup = {
		bulk = .15,        -- pressed, rolled or filled: canisters, steel, fertilizer
		refined = .20,     -- chemistry and refining: plastics, siloxanes, titanium plate
		component = .25,   -- parts: electronics, actuators, coils, frames, tools
		munition = .25,    -- ammunition, drones
		consumable = .30,  -- kits and medicine
		fancy = .40,       -- luxuries and hard-to-grow goods
	},
	defaultTier = "refined",
	tier = {
		empty_canister = "bulk", hydrogen_canister = "bulk", deuterium_canister = "bulk",
		steel_plate = "bulk", fertilizer = "bulk", explosives = "bulk",
		electronics = "component", actuators = "component", composites = "component",
		superconducting_coils = "component", thermal_ceramics = "component",
		industrial_tools = "component", hull_frame = "component",
		titanium_frame = "component", composite_frame = "component",
		rounds_s = "munition", rounds_m = "munition", airburst_s = "munition", airburst_m = "munition",
		shell_s = "munition", shell_m = "munition", shell_l = "munition",
		shot_s = "munition", shot_m = "munition", shot_l = "munition",
		missile_s = "munition", missile_m = "munition", missile_l = "munition",
		torp_s = "munition", torp_m = "munition", torp_l = "munition",
		drone_s = "munition", drone_m = "munition", drone_l = "munition",
		patch_kit = "consumable", nanite_paste = "consumable", medical_supplies = "consumable",
		flare = "consumable",
		exotic_plants = "fancy", amphetamines = "fancy", fentanyl = "fancy", cannabinoid_moss = "fancy",
	},

	-- Labour: the crew time that goes into one unit, as a share of what its
	-- materials and their freight cost, by tier. A first-tier good (pressed,
	-- rolled, refined) takes little work over its materials; a part or a
	-- luxury takes a lot. It's priced from the goods themselves, never from
	-- how fast a plant was set to run, so tuning supply can't move a price.
	labour = {
		bulk = .10, refined = .15, component = .60, munition = .30, consumable = .30, fancy = .60,
	},
	-- A good's labour in credits per unit, set by hand where materials
	-- don't say it (the gas a skimmer takes from the air). Overrides labour.
	work = {
		-- skimming or cracking deuterium: the gas itself, which a can's
		-- price alone left free (a fortieth of a crew-hour a can)
		deuterium_canister = h(1/40),
	},

	-- Goods worth more than their making, each with its reason. With the
	-- crisis cap (T.priceCrisisMax) on top, a x3 premium on the fancy tier
	-- puts a drug's worst-case price near 9x what it costs to make.
	premium = {
		fentanyl = { x = 3, why = "illegal: the risk of making and moving it" },
		amphetamines = { x = 3, why = "illegal: the risk of making and moving it" },
		cannabinoid_moss = { x = 2, why = "grey market, tolerated in places" },
	},
}
