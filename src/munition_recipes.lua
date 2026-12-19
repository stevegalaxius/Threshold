--[[
	Munition recipes from bills of materials (D.munitions in
	data/industry.lua): what the object is made of per unit at size S, times
	the size's multiple, times the recipe's batch. Runs once when the data
	loads (src/data.lua), before prices are worked out from the recipes
	(src/pricing.lua).
]]
local M = {}

-- Inputs per unit for one munition item, or nil if it has no bill.
function M.perUnit(item, rule)
	if not item or not item.id then return nil end
	local kind, size = item.id:match("^(.-)_(%a)$")
	local bill = kind and rule.bill[kind]
	if not bill then return nil end
	local k = rule.size[(size or "s"):upper()] or 1
	local ids = {}
	for id in pairs(bill) do ids[#ids + 1] = id end
	table.sort(ids)
	local out = {}
	for _, id in ipairs(ids) do out[#out + 1] = { item = id, n = bill[id] * k } end
	return out
end

function M.apply(data)
	local D = require("data.industry")
	for _, c in ipairs(D.recipes) do
		if c.fromStats then
			local per = assert(M.perUnit(data.items[c.item], D.munitions),
				("recipe %s: %s has no bill of materials"):format(c.id, tostring(c.item)))
			-- (round to a thousandth of a unit per batch: input credits carry the rest)
			local inputs = {}
			for _, i in ipairs(per) do
				inputs[#inputs + 1] = { item = i.item, n = math.max(.001, math.floor(i.n * (c.batch or 1) * 1000 + .5) / 1000) }
			end
			c.inputs = inputs
		end
	end
end

return M
