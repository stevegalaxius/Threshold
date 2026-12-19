--[[
	Derived prices (data/pricing.lua).

	A good's list price is worked out from what makes it, not typed per item:

	  raw good      its base cost (data/pricing.lua base), the only prices
	                set by hand
	  made good     the cheapest recipe's inputs per unit, each at its own
	                derived price plus the freight to bring it in over a
	                typical leg (pricing.legAU), plus labour (its tier's
	                share of those, or a work cost the good names),
	                times (1 + its
	                tier's markup), times a named premium if it has one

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

-- The freight terms a price is built on: per m3, per m3 per AU, a share of
-- the goods' value and handling per shipment. With a hauler model
-- (pricing.hauler) the per-m3 terms are what the haul costs: its running
-- cost an hour (crew plus fuel and wear, in crew-hours) over its hold, for
-- the handling time and the flying time per AU. Live freight pay
-- (src/tuning.lua) still uses its own terms until derived prices go on.
function P.terms(cfg, T)
	local h = cfg.hauler
	local t = { perM3 = T.freightCreditsPerM3 or 0, perM3AU = T.freightCreditsPerM3AU or 0,
		valueShare = T.freightValueShare or 0, handling = T.freightHandling or 0,
		handlingPerAU = T.freightHandlingPerAU or 0 }
	if h then
		local perHour = (cfg.hour or 0) * (h.crew + h.upkeep) / (cfg.loadM3 or 30)
		t.perM3, t.perM3AU = perHour * h.handlingHours, perHour * h.hoursPerAU
	end
	return t
end

-- Freight to bring one unit of a good in over legAU, for a full load: per
-- m3, per m3 per AU, a share of the goods' value, and the handling per
-- shipment spread over the load.
function P.freight(d, price, cfg, T)
	local f = P.terms(cfg, T)
	local vol = d.volume or 1
	local au = cfg.legAU or 1
	local units = math.max(1, math.floor((cfg.loadM3 or 30) / vol))
	local handling = f.handling + f.handlingPerAU * au
	return vol * (f.perM3 + f.perM3AU * au) + price * f.valueShare + handling / units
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

-- What one plant makes of each recipe's outputs in an hour: the middle of
-- its installations' capacities (batches an hour, src/commodities.lua) over
-- its time per batch, times the batch. recipe id -> output item -> units.
function P.plantRates(recipes)
	local rates = {}
	for _, c in ipairs(recipes) do
		local caps = {}
		for _, n in pairs(c.make or {}) do if n > 0 then caps[#caps + 1] = n end end
		if #caps > 0 then
			table.sort(caps)
			local batches = caps[math.floor((#caps + 1) / 2)] / (c.time or 1)
			rates[c.id] = {}
			for _, o in ipairs(c.outputs or { { item = c.item, n = c.batch or 1 } }) do
				if o.item then rates[c.id][o.item] = batches * (o.n or 1) end
			end
		end
	end
	return rates
end

-- Every item's derived price: id -> { price, how = "base" | "recipe" |
-- "hand", recipe, inputs (per unit, at derived prices), freight (per unit
-- of output), work (plant time per unit), perHour (units a plant makes an
-- hour), tier, markup, premium, parts (input id -> units per unit) }.
-- rates: P.plantRates, or nil for no plant-time costs.
function P.derive(items, recipes, cfg, T, rates)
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
		local tier = cfg.tier[id] or cfg.defaultTier
		local best
		for _, m in ipairs(options) do
			local inputs, freight, ok, parts = 0, 0, true, {}
			for _, i in ipairs(m.ins) do
				local r = derive(i.item)
				if not r or r.how == "loop" then ok = false; break end
				local per = i.n / m.out
				parts[i.item] = (parts[i.item] or 0) + per
				inputs = inputs + per * r.price
				freight = freight + per * P.freight(items[i.item] or {}, r.price, cfg, T)
			end
			if ok then
				-- plant time: what a plant-hour costs over what it makes an hour
				local perHour = rates and rates[m.recipe.id] and rates[m.recipe.id][id]
				-- labour: a share of the materials and their freight, by tier
				local work = cfg.work and cfg.work[id] or (cfg.labour[tier] or 0) * (inputs + freight)
				if not best or inputs + freight + work < best.inputs + best.freight + best.work then
					best = { recipe = m.recipe.id, inputs = inputs, freight = freight, work = work,
						perHour = perHour, parts = parts }
				end
			end
		end
		busy[id] = nil
		if not best then
			out[id] = { price = d.price or 0, how = "hand" }
			return out[id]
		end
		local markup = cfg.markup[tier] or 0
		local premium = cfg.premium[id] and cfg.premium[id].x or 1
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
	require("src.commodities")   -- (fills each recipe's installed capacities)
	local derived = P.derive(data.items, D.recipes, cfg, T, P.plantRates(D.recipes))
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
				r.work > 0 and (" + labour %.1f"):format(r.work) or "", r.tier,
				math.floor(r.markup * 100 + .5), r.premium ~= 1 and (" x%.1f premium"):format(r.premium) or "")
		end
		lines[#lines + 1] = ("%-24s %8s %8s %7s  %s"):format(id, tostring(hand), tostring(r.price),
			hand > 0 and ("%+.0f%%"):format((r.price / hand - 1) * 100) or "-", how)
	end
	return table.concat(lines, "\n")
end

-- The viewer's data (tools/pricing/viewer.html): the settings, the
-- haulers' terms, every priced good, the recipes that make them with what a
-- plant makes an hour, and the prices worked out here, so the viewer can
-- rework them as you move a setting and flag it if it ever disagrees.
function P.export(data)
	local cfg = require("data.pricing")
	local D = require("data.industry")
	local T = require("src.tuning")
	require("src.commodities")
	local rates = P.plantRates(D.recipes)
	local derived = P.derive(data.items, D.recipes, cfg, T, rates)
	local items, recipes, prices = {}, {}, {}
	for id, r in pairs(derived) do
		local d = data.items[id]
		items[id] = { name = d.name or id, volume = d.volume or 1, hand = d.handPrice or d.price or 0, kind = d.kind,
			damage = d.shot and d.shot.damage, splash = d.shot and d.shot.splash, family = d.family, mass = d.mass }
		prices[id] = { price = r.price, how = r.how, recipe = r.recipe }
	end
	for _, c in ipairs(D.recipes) do
		local ins = c.inputs or (c.input and { c.input }) or {}
		local outs = {}
		for _, o in ipairs(c.outputs or { { item = c.item, n = c.batch or 1 } }) do
			if o.item and items[o.item] then outs[#outs + 1] = { item = o.item, n = o.n or 1 } end
		end
		if #ins > 0 and #outs > 0 and not c.stockless then
			local list = {}
			for _, i in ipairs(ins) do list[#list + 1] = { item = i.item, n = i.n } end
			recipes[#recipes + 1] = { id = c.id, ins = list, outs = outs, perHour = rates[c.id] or {},
				fromStats = c.fromStats, batch = c.batch or 1 }
		end
	end
	local premium = {}
	for id, p in pairs(cfg.premium) do premium[id] = { x = p.x, why = p.why } end
	return {
		apply = cfg.apply, crisisMax = T.priceCrisisMax,
		cfg = { legAU = cfg.legAU, loadM3 = cfg.loadM3, base = cfg.base, markup = cfg.markup,
			defaultTier = cfg.defaultTier, tier = cfg.tier, premium = premium,
			labour = cfg.labour, hour = cfg.hour, work = cfg.work or {} },
		freight = P.terms(cfg, T),
		items = items, recipes = recipes, prices = prices, munitions = D.munitions,
	}
end

local function json(v)
	local t = type(v)
	if t == "table" then
		if #v > 0 then
			local parts = {}
			for i = 1, #v do parts[i] = json(v[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, x in pairs(v) do parts[#parts + 1] = json(tostring(k)) .. ":" .. json(x) end
		table.sort(parts)
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			return ({ ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n" })[c] or ("\\u%04x"):format(c:byte())
		end) .. '"'
	elseif t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "0" end
		return ("%.10g"):format(v)
	elseif t == "boolean" then return tostring(v) end
	return "null"
end
P.json = json

-- love . --prices also writes tools/pricing/prices.html: the viewer with
-- today's data in it (or PRICES_JSON=file for the data alone).
function P.writeViewer(data, path)
	local blob = json(P.export(data))
	local jsonPath = os.getenv("PRICES_JSON")
	if jsonPath then
		local f = assert(io.open(jsonPath, "w")); f:write(blob); f:close()
		print("wrote " .. jsonPath)
	end
	local f = io.open("tools/pricing/viewer.html", "r")
	if not f then print("no tools/pricing/viewer.html here: run from the repo root for the viewer"); return end
	local page = f:read("*a"); f:close()
	local slot = '<script id="prices-data" type="application/json">null</script>'
	local at = assert(page:find(slot, 1, true), "viewer has no data slot")
	page = page:sub(1, at - 1) .. '<script id="prices-data" type="application/json">'
		.. blob:gsub("</", "<\\/") .. "</script>" .. page:sub(at + #slot)
	path = path or "tools/pricing/prices.html"
	f = assert(io.open(path, "w")); f:write(page); f:close()
	-- (the table above scrolls past; the chart is the readable version)
	local full = (love and love.filesystem.getWorkingDirectory and love.filesystem.getWorkingDirectory() .. "/" or "") .. path
	print(("\n==== Price chart: open %s in a browser ====\n"):format(full))
end

return P
