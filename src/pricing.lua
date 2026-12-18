--[[
	Derived prices (data/pricing.lua).

	A good's list price is worked out from what makes it, not typed per item:

	  raw good      its base cost (data/pricing.lua base), the only prices
	                set by hand
	  made good     the cheapest recipe's inputs per unit, each at its own
	                derived price plus the freight to bring it in over a
	                typical leg (pricing.legAU), plus any work cost the
	                good names (pricing.work), times (1 + its tier's
	                markup), times a named premium if it has one

	So changing one base cost or markup moves everything built from it, and
	a new product needs only its recipe (data/industry.lua) and, if the
	default tier doesn't fit, a tier line. Goods with no recipe and no base
	(keys, kits, packages) keep their hand price. Modules and hulls keep
	theirs too for now: their recipe inputs are sized from their price
	(data/industry.lua), so deriving one from the other would go round.

	Runs once when the data loads (src/data.lua). With pricing.apply off it
	only works the prices out, for `love . --prices` to compare against the
	hand prices; with it on, it writes them over the items' prices (the hand
	price is kept as item.handPrice).
]]
local P = {}

-- Freight to bring one unit of a good in over legAU, for a full load: the
-- same terms a hauler is quoted (src/transport.lua): per m3, per m3 per AU,
-- a share of the goods' value, and the handling per shipment spread over
-- the load.
function P.freight(d, price, cfg, T)
	local vol = d.volume or 1
	local au = cfg.legAU or 1
	local units = math.max(1, math.floor((cfg.loadM3 or 30) / vol))
	local handling = (T.freightHandling or 0) + (T.freightHandlingPerAU or 0) * au
	return vol * ((T.freightCreditsPerM3 or 0) + (T.freightCreditsPerM3AU or 0) * au)
		+ price * (T.freightValueShare or 0) + handling / units
end

local function makers(recipes)
	local by = {}
	for _, c in ipairs(recipes) do
		local outs = c.outputs or { { item = c.item, n = c.batch or 1 } }
		local ins = c.inputs or (c.input and { c.input }) or {}
		if not c.stockless and #ins > 0 then
			for _, o in ipairs(outs) do
				if o.item then
					by[o.item] = by[o.item] or {}
					table.insert(by[o.item], { recipe = c, out = o.n or 1, ins = ins })
				end
			end
		end
	end
	return by
end

-- Every item's derived price: id -> { price, how = "base" | "recipe" |
-- "hand", recipe, inputs (per unit, at derived prices), freight (per unit
-- of output), tier, markup, premium }.
function P.derive(items, recipes, cfg, T)
	local by = makers(recipes)
	local out, busy = {}, {}
	local function derive(id)
		if out[id] then return out[id] end
		local d = items[id]
		if not d then return nil end
		if cfg.base[id] then
			out[id] = { price = cfg.base[id], how = "base" }
			return out[id]
		end
		local options = by[id]
		if not options or busy[id] then
			-- (a loop in the recipes falls back on the hand price)
			return { price = d.price or 0, how = busy[id] and "loop" or "hand" }
		end
		busy[id] = true
		local best
		for _, m in ipairs(options) do
			local inputs, freight, ok = 0, 0, true
			for _, i in ipairs(m.ins) do
				local r = derive(i.item)
				if not r or r.how == "loop" then ok = false; break end
				local per = i.n / m.out
				inputs = inputs + per * r.price
				freight = freight + per * P.freight(items[i.item] or {}, r.price, cfg, T)
			end
			if ok and (not best or inputs + freight < best.inputs + best.freight) then
				best = { recipe = m.recipe.id, inputs = inputs, freight = freight }
			end
		end
		busy[id] = nil
		if not best then
			out[id] = { price = d.price or 0, how = "hand" }
			return out[id]
		end
		local tier = cfg.tier[id] or cfg.defaultTier
		local markup = cfg.markup[tier] or 0
		local premium = cfg.premium[id] and cfg.premium[id].x or 1
		best.work = cfg.work and cfg.work[id] or 0
		local raw = (best.inputs + best.freight + best.work) * (1 + markup) * premium
		best.price = raw >= 1 and math.floor(raw + .5) or math.max(.1, math.floor(raw * 10 + .5) / 10)
		best.how, best.tier, best.markup, best.premium = "recipe", tier, markup, premium
		out[id] = best
		return best
	end
	for id, d in pairs(items) do
		if d.price and d.kind ~= "module" then derive(id) end
	end
	return out
end

-- At load (src/data.lua): work every price out and, with cfg.apply, write
-- them over the hand prices.
function P.load(data)
	local cfg = require("data.pricing")
	local D = require("data.industry")
	local T = require("src.tuning")
	local derived = P.derive(data.items, D.recipes, cfg, T)
	P.derived = derived
	for id, r in pairs(derived) do
		local d = data.items[id]
		d.handPrice = d.handPrice or d.price
		if cfg.apply and (r.how == "base" or r.how == "recipe") then d.price = r.price end
	end
	return derived
end

-- love . --prices: every derived item against its hand price.
function P.report(data)
	local derived = P.derived or P.load(data)
	local cfg = require("data.pricing")
	local ids = {}
	for id in pairs(derived) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b) return (derived[a].price or 0) < (derived[b].price or 0) end)
	local lines = { ("derived prices (apply = %s)"):format(tostring(cfg.apply)),
		("%-24s %8s %8s %7s  %s"):format("item", "hand", "derived", "change", "how") }
	for _, id in ipairs(ids) do
		local r, d = derived[id], data.items[id]
		local hand = d.handPrice or d.price or 0
		local how = r.how
		if r.how == "recipe" then
			how = ("%s: inputs %.1f + freight %.1f%s, %s +%d%%%s"):format(r.recipe, r.inputs, r.freight,
				r.work > 0 and (" + work %d"):format(r.work) or "", r.tier,
				math.floor(r.markup * 100 + .5), r.premium ~= 1 and (" x%.1f premium"):format(r.premium) or "")
		end
		lines[#lines + 1] = ("%-24s %8s %8s %7s  %s"):format(id, tostring(hand), tostring(r.price),
			hand > 0 and ("%+.0f%%"):format((r.price / hand - 1) * 100) or "-", how)
	end
	return table.concat(lines, "\n")
end

return P
