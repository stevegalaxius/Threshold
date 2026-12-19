--[[
	Munition recipes from the munitions' own stats (D.munitions in
	data/industry.lua). A recipe marked fromStats gets, per unit made:

	  steel plates  mass x casing[family] / plateTonnes
	  explosives    a warhead (a shot with splash): damage x (1 + splash /
	                100) / warhead (or warheadBy[family]); a solid round: damage / propellant
	  electronics   mass x guidance[family]

	times its batch. Runs once when the data loads (src/data.lua), before
	prices are worked out from the recipes (src/pricing.lua).
]]
local M = {}

-- Inputs per unit for one munition item, or nil if it isn't one.
function M.perUnit(item, rule)
	if not item or item.kind ~= "ammo" then return nil end
	local shot, mass, fam = item.shot or {}, item.mass or 0, item.family
	local out = {}
	local steel = mass * (rule.casing[fam] or 0) / rule.plateTonnes
	if steel > 0 then out[#out + 1] = { item = "steel_plate", n = steel } end
	local dmg = shot.damage or 0
	local explosives = (shot.splash or 0) > 0 and dmg * (1 + shot.splash / 100) / (rule.warheadBy and rule.warheadBy[fam] or rule.warhead)
		or dmg / rule.propellant
	if explosives > 0 then out[#out + 1] = { item = "explosives", n = explosives } end
	local electronics = mass * (rule.guidance[fam] or 0)
	if electronics > 0 then out[#out + 1] = { item = "electronics", n = electronics } end
	return out
end

function M.apply(data)
	local D = require("data.industry")
	for _, c in ipairs(D.recipes) do
		if c.fromStats then
			local per = assert(M.perUnit(data.items[c.item], D.munitions),
				("recipe %s: %s is not a munition with stats"):format(c.id, tostring(c.item)))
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
