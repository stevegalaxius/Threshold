--[[
	Industry slots (B-084): what a station is able to run, from its role,
	size, layout and the body it orbits (data/industry.lua D.slots). Plain
	functions of a station's layout entry, so tools/station_doc.lua can use
	them outside the game.

	  Slots.kind(type)            the slot kind a facility type fills, or nil
	  Slots.of(entry, area)       { [kind] = count }
	  Slots.capabilities(entry, area)  sorted facility types it could run
	  Slots.problems(entry, area) what of its present industry doesn't fit
]]
local D = require("data.industry")
local S = D.slots
local Slots = {}

function Slots.kind(type)
	if S.kind[type] then return S.kind[type] end
	if type:match("_assembly$") then return "yard" end
end

local function has(area, resource)
	for _, r in ipairs(S.bodies[area] or {}) do if r == resource then return true end end
	return false
end

function Slots.of(entry, area)
	local out = {}
	local rule = S.roles[entry.size == "minor" and "minor" or entry.role] or {}
	for k, n in pairs(rule) do out[k] = n end
	local layout = entry.adapter == "cloud" and "cloud_city" or entry.layout
	for k, n in pairs(S.layouts[layout] or {}) do out[k] = n end
	for k, n in pairs(S.stations[entry.id] or {}) do out[k] = n end
	-- digging and skimming need something to dig or skim
	local any, gas = false, has(area, "gas")
	for _, r in ipairs(S.bodies[area] or {}) do if r ~= "gas" then any = true end end
	if not any then out.extract = nil end
	if not gas then out.skim = nil end
	for k, n in pairs(out) do if n <= 0 then out[k] = nil end end
	return out
end

-- Can this station run this facility type at all?
local function able(entry, area, slots, type)
	local k = Slots.kind(type)
	if not k or not slots[k] then return false end
	local need = S.needs[type]
	return need == nil or has(area, need)
end

function Slots.capabilities(entry, area)
	local slots, out = Slots.of(entry, area), {}
	for type in pairs(D.facilities) do
		if able(entry, area, slots, type) then out[#out + 1] = type end
	end
	table.sort(out)
	return out
end

function Slots.problems(entry, area)
	local slots, used, out = Slots.of(entry, area), {}, {}
	for id, inst in pairs(entry.facilities or {}) do
		local type = inst.type or id
		local k = Slots.kind(type)
		if k then
			used[k] = (used[k] or 0) + 1
			if not able(entry, area, slots, type) then out[#out + 1] = type .. " can't run here" end
		end
	end
	for k, n in pairs(used) do
		if n > (slots[k] or 0) then out[#out + 1] = ("%d %s facilities in %d slots"):format(n, k, slots[k] or 0) end
	end
	table.sort(out)
	return out
end

-- "extract 3, chem 2" for docs and panels
function Slots.describe(entry, area)
	local slots, order, out = Slots.of(entry, area), { "extract", "skim", "refine", "chem", "farm", "fab", "yard" }, {}
	for _, k in ipairs(order) do if slots[k] then out[#out + 1] = k .. " " .. slots[k] end end
	return table.concat(out, ", ")
end

return Slots
