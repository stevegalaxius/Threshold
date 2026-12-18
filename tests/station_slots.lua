-- Industry slots (B-084, src/station_slots.lua): every station's present
-- industry fits the slots its role, size, layout and body give it, every
-- facility a station runs that makes something has a slot kind, and the list of what
-- a station can run includes what it runs today.
return function()
	local Slots = require("src.station_slots")
	local L = require("src.locations")
	local n, empty = 0, 0
	for key, p in pairs(L.byId) do
		if p.kind == "station" then
			n = n + 1
			local problems = Slots.problems(p, p.area)
			assert(#problems == 0, key .. ": " .. table.concat(problems, "; "))
			local can = {}
			for _, t in ipairs(Slots.capabilities(p, p.area)) do can[t] = true end
			for id, inst in pairs(p.facilities or {}) do
				local t = inst.type or id
				local consumer = t == "water" or t:match("^use_")
				assert(consumer or Slots.kind(t), key .. " runs " .. t .. ", which has no slot kind (data/industry.lua D.slots.kind)")
				assert(consumer or can[t], key .. " runs " .. t .. " but can't")
			end
			if next(Slots.of(p, p.area)) == nil then empty = empty + 1 end
		end
	end
	print(("ok  station slots: %d stations fit their slots (%d with none)"):format(n, empty))
end
