-- Derived prices (src/pricing.lua, data/pricing.lua): every made good gets a
-- price from its recipe, the config names only real goods, the markups stay
-- in their band, and a base cost carries through to what's made from it.
local data = require("src.data")
local P = require("src.pricing")
local D = require("data.industry")
local T = require("src.tuning")

return function()
	local cfg = require("data.pricing")
	for id in pairs(cfg.base) do assert(data.items[id], "pricing base names no item: " .. id) end
	for id, tier in pairs(cfg.tier) do
		assert(data.items[id], "pricing tier names no item: " .. id)
		assert(cfg.markup[tier], ("pricing tier %s for %s has no markup"):format(tier, id))
	end
	assert(cfg.markup[cfg.defaultTier], "pricing defaultTier has no markup")
	for id, p in pairs(cfg.premium) do
		assert(data.items[id], "pricing premium names no item: " .. id)
		assert(p.x and p.why, "pricing premium for " .. id .. " needs x and why")
	end
	for _, m in pairs(cfg.markup) do assert(m >= 0 and m <= .5, "pricing markup out of 0-50%") end

	require("src.commodities")
	local derived = P.derive(data.items, D.recipes, cfg, T, P.plantRates(D.recipes))
	-- every good a recipe makes from inputs is priced from it (no loops, no
	-- hand fallback), unless it's a raw good with a base cost
	for _, c in ipairs(D.recipes) do
		local ins = c.inputs or (c.input and { c.input }) or {}
		for _, o in ipairs(c.outputs or { { item = c.item } }) do
			local d = o.item and data.items[o.item]
			if d and #ins > 0 and not c.stockless and d.kind ~= "module" and not cfg.base[o.item] then
				local r = derived[o.item]
				assert(r and r.how == "recipe", ("%s is made by %s but not priced from a recipe (%s)"):format(
					o.item, c.id, r and r.how or "none"))
				local cost = r.inputs + r.freight + r.work
				local want = cost * (1 + r.markup) * r.premium
				assert(cost > 0 and math.abs(r.price - want) <= math.max(.5, want * .01),
					("%s: price %s against cost %.1f is outside its %s markup"):format(o.item, r.price, cost, r.tier))
			end
		end
	end
	for id, b in pairs(cfg.base) do assert(derived[id].price == b, id .. " doesn't take its base cost") end

	-- one base cost moves what's made from it
	local up = setmetatable({ base = setmetatable({ iron_ore = cfg.base.iron_ore * 2 }, { __index = cfg.base }) },
		{ __index = cfg })
	local bumped = P.derive(data.items, D.recipes, up, T, P.plantRates(D.recipes))
	assert(bumped.steel_plate.price > derived.steel_plate.price * 1.5, "iron ore's base cost doesn't carry to steel")
	assert(bumped.hull_frame.price > derived.hull_frame.price * 1.5, "iron ore's base cost doesn't carry to hull frames")

	-- with apply off the hand prices stand
	if not cfg.apply then
		for id in pairs(derived) do
			local d = data.items[id]
			assert(d.price == d.handPrice, id .. " lost its hand price with pricing off")
		end
	end
	-- munition recipes come from the munitions' stats (src/munition_recipes.lua)
	for _, c in ipairs(D.recipes) do
		if c.fromStats then
			assert(#c.inputs > 0, c.id .. " has no inputs from its stats")
			local per = require("src.munition_recipes").perUnit(data.items[c.item], D.munitions)
			for k, i in ipairs(per) do
				assert(c.inputs[k].item == i.item and math.abs(c.inputs[k].n - i.n * c.batch) < .001 + 1e-9,
					c.id .. " inputs don't match its stats")
			end
		end
	end
	for id, d in pairs(data.items) do
		if d.kind == "ammo" and derived[id] and derived[id].how == "recipe" then
			local c
			for _, r in ipairs(D.recipes) do if r.item == id then c = r end end
			assert(c.fromStats, id .. " is a munition with typed recipe amounts: mark it fromStats")
		end
	end

	-- the viewer's data (love . --prices) carries every derived good and
	-- what the page needs to rework it; the page itself checks it agrees
	local ex = P.export(data)
	for id, r in pairs(derived) do
		assert(ex.prices[id] and ex.items[id], "viewer data is missing " .. id)
	end
	assert(#ex.recipes > 0 and ex.freight and ex.cfg.plantHour, "viewer data is incomplete")
	local f = io.open("tools/pricing/viewer.html", "r")
	if f then
		local page = f:read("*a"); f:close()
		assert(page:find('<script id="prices-data" type="application/json">null</script>', 1, true),
			"tools/pricing/viewer.html lost its data slot")
	end
	print(("ok  pricing: %d goods derived (apply = %s)"):format((function() local n = 0 for _ in pairs(derived) do n = n + 1 end return n end)(), tostring(cfg.apply)))
end
