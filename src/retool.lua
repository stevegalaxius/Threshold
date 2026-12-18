--[[
	Retooling (B-065): the owner of a whole station (Stakes.ownsAll)
	changes what one of its industry slots runs, choosing from the
	station's slots (src/station_slots.lua, B-084).

	A retool takes three things: T.retoolCost from the owner up front; the
	old plant shut at once and the slot idle at least T.retoolMinutes; and
	T.retoolTools crates of industrial tools on the station's shelf. The
	station wants the tools like any other good (E.target asks
	Retool.wants), so haulers bring them off the one freight board. When
	both the time and the tools are in, the tools are used up and the new
	plant starts.

	A station's facilities are layout data (src/world_layout.lua) compiled
	into recipe rates (src/commodities.lua). A save keeps only the stations
	that changed; Retool.apply puts their facilities on the layout entries
	(or the layout's own back) and recompiles.

	  u.retool = { installed = { [key] = { [id] = installation } },
	               jobs = { [key] = { slot, add, at, ready, tools, from } } }
]]
local T = require("src.tuning")
local L = require("src.locations")
local Slots = require("src.station_slots")
local R = {}
R.TOOLS = "industrial_tools"

local defaults
local function entries()
	local W = require("src.world_layout")
	local out = {}
	for area, list in pairs(W.stations) do for _, e in ipairs(list) do out[e.id] = { entry = e, area = area } end end
	for _, e in pairs(W.specials or {}) do if e.id then out[e.id] = { entry = e, area = e.area } end end
	return out
end
local function snapshot()
	if defaults then return defaults end
	defaults = {}
	for id, x in pairs(entries()) do defaults[id] = x.entry.facilities end
	return defaults
end

function R.state(u)
	u.retool = u.retool or { installed = {}, jobs = {} }
	return u.retool
end

-- The station's facilities in this game.
function R.facilities(u, key)
	local s = u.retool
	return s and s.installed[key] or snapshot()[key] or {}
end

-- Put every station's facilities for this game on the layout and recompile.
function R.apply(u)
	local s = u.retool
	-- nothing to undo and nothing to put in: the layout is already right
	if not R.dirty and not (s and next(s.installed)) then return end
	snapshot()
	R.dirty = s and next(s.installed) ~= nil
	for id, x in pairs(entries()) do
		local f = s and s.installed[id] or defaults[id]
		x.entry.facilities = f
		local p = L.byId[id]
		if p then p.facilities = f end
	end
	require("src.commodities").load()
	if u.facilities then require("src.industry").prune(u) end
end

-- A capacity for a new plant of this type: what the type runs at
-- elsewhere in the world, on average.
local function capacity(type)
	local sum, n = 0, 0
	for _, f in pairs(snapshot()) do
		for id, inst in pairs(f) do
			if (inst.type or id) == type and (inst.capacity or 0) > 0 then sum, n = sum + inst.capacity, n + 1 end
		end
	end
	return n > 0 and math.max(1, math.floor(sum / n + 0.5)) or 1
end
R.capacity = capacity

local function where(key)
	local p = L.byId[key]
	return p, p and p.area
end

-- Each slot of the station, in order: { kind, id (installed facility or
-- nil), type }.
function R.slots(u, key)
	local p, area = where(key)
	if not p then return {} end
	local have, out = {}, {}
	for id, inst in pairs(R.facilities(u, key)) do
		local k = Slots.kind(inst.type or id)
		if k then have[k] = have[k] or {}; table.insert(have[k], { id = id, type = inst.type or id }) end
	end
	for _, list in pairs(have) do table.sort(list, function(a, b) return a.id < b.id end) end
	local job = R.state(u).jobs[key]
	for _, kind in ipairs({ "extract", "skim", "refine", "chem", "farm", "fab", "yard" }) do
		local n = Slots.of(p, area)[kind] or 0
		local list = have[kind] or {}
		for i = 1, math.max(n, #list) do
			local f = list[i]
			out[#out + 1] = { kind = kind, id = f and f.id, type = f and f.type, index = i }
		end
	end
	if job then
		for _, sl in ipairs(out) do
			if sl.kind == job.slot and not sl.id and not sl.job then sl.job = job; break end
		end
	end
	return out
end

-- The facility types this slot could take.
function R.choices(u, key, kind)
	local p, area = where(key)
	if not p then return {} end
	local out = {}
	for _, type in ipairs(Slots.capabilities(p, area)) do
		if Slots.kind(type) == kind then out[#out + 1] = type end
	end
	return out
end

function R.canStart(u, key, slot, add)
	if not require("src.stakes").ownsAll(u, key) then return false, "you don't own the whole station" end
	if R.state(u).jobs[key] then return false, "a retool is already under way here" end
	if add then
		local ok = false
		for _, t in ipairs(R.choices(u, key, slot.kind)) do if t == add then ok = true end end
		if not ok then return false, "this station can't run that" end
		if add == slot.type then return false, "it already runs that" end
	end
	if (u.credits or 0) < T.retoolCost then return false, "not enough credits" end
	return true
end

-- Start refitting one slot: shut what's there now and, if add is a
-- facility type, put it in once the time and the tools are in.
function R.start(u, key, slot, add)
	local ok, why = R.canStart(u, key, slot, add)
	if not ok then return false, why end
	local s = R.state(u)
	local f = {}
	for id, inst in pairs(R.facilities(u, key)) do f[id] = inst end
	if slot.id then f[slot.id] = nil end
	s.installed[key] = f
	u.credits = u.credits - T.retoolCost
	s.jobs[key] = { slot = slot.kind, add = add, from = slot.type, at = u.clock or 0,
		ready = (u.clock or 0) + T.retoolMinutes * 60, tools = add and T.retoolTools or 0 }
	R.apply(u)
	return true, s.jobs[key]
end

-- The tools a station still wants delivered for its retool (E.target).
function R.wants(u, key, item)
	if item ~= R.TOOLS then return 0 end
	local job = u.retool and u.retool.jobs[key]
	return job and job.tools or 0
end

-- Finish retools whose time is up and whose tools are on the shelf.
function R.update(u, clock)
	local s = u.retool
	if not s then return end
	local Stock = require("src.stockpile")
	for key, job in pairs(s.jobs) do
		if clock >= job.ready and (job.tools == 0 or Stock.count(u, key, R.TOOLS) >= job.tools) then
			if job.tools > 0 then assert(Stock.take(u, key, R.TOOLS, job.tools)) end
			local f = s.installed[key] or {}
			if job.add then
				local id = job.add
				local n = 1
				while f[id] do n = n + 1; id = job.add .. "_" .. n end
				f[id] = { type = job.add ~= id and job.add or nil, capacity = capacity(job.add) }
			end
			s.installed[key] = f
			s.jobs[key] = nil
			R.apply(u)
		end
	end
end

return R
