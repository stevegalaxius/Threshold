--[[
	Cyclers: huge stations on permanent loops between planets, the way
	between planets (docs/world/cyclers.md, loops in data/cyclers.lua).

	A cycler goes round its loop one way forever. At each stop it makes a
	pass through the planet's system space; then it rides to the next stop.

	The schedule is arithmetic on the clock, with nothing stepped or saved:

	- Departures from every stop fall on one grid of slots, `cadence`
	  seconds apart (slot s leaves at offset + s * cadence).
	- A ride takes ride(distance at departure), so it is short when the two
	  planets are close and long when they're far apart.
	- The hull that leaves stop i in slot s always leaves the next stop in
	  slot s + K[i]. K[i] is the fewest slots that hold the longest ride the
	  leg can ever have plus T.cyclerMinStay, so the stay at the next stop
	  (the rest of those slots) is never shorter than that. A short ride
	  just means a longer stay.
	- So a hull is a slot residue round the loop's period P = sum of K, and
	  hulls never bunch or pass each other. With P hulls every slot at every
	  stop has a departure; a loop that runs fewer (data: hulls) has gaps.

	Online and offline code use the same functions here (design rule 2).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local data = require("src.data")

local Cyclers = {}
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

-- How long a ride of au takes, in seconds (T.cyclerRide*).
function Cyclers.ride(au)
	if T.cyclerTestRide then return T.cyclerTestRide end
	local function curve(a) return max(T.cyclerRideFloor, T.cyclerRideBase * a ^ T.cyclerRidePower) end
	if au <= T.cyclerRideTailAU then return curve(au) end
	local at = curve(T.cyclerRideTailAU)
	local k = min(1, (au - T.cyclerRideTailAU) / (T.cyclerRideCapAU - T.cyclerRideTailAU))
	return max(at, at + (T.cyclerRideCap - at) * k)
end

-- A small fixed spread so loops with the same cadence don't all leave on
-- the same second.
local function offsetOf(id, cadence)
	local h = 0
	for i = 1, #id do h = (h * 31 + id:byte(i)) % 100003 end
	return (h % 997) / 997 * cadence
end

local function build(def)
	local L = { id = def.id, def = def, stops = def.stops, n = #def.stops, c = def.cadence,
		K = {}, cum = {}, index = {} }
	local P = 0
	for i, stop in ipairs(L.stops) do
		local a = assert(Fields.orbits[stop], "cycler loop " .. def.id .. ": unknown stop " .. tostring(stop))
		local b = assert(Fields.orbits[L.stops[i % L.n + 1]], "cycler loop " .. def.id .. ": unknown stop")
		-- planets on circles are never further apart than the two radii
		local longest = Cyclers.ride(a.au + b.au)
		L.K[i] = max(1, ceil((longest + T.cyclerMinStay) / L.c))
		L.cum[i] = P
		P = P + L.K[i]
		L.index[stop] = L.index[stop] or i
	end
	L.P = P
	L.hulls = max(1, min(P, def.hulls or P))
	-- hull h sits on residue byResidue^-1: spread evenly round the period
	L.residue, L.hullOf = {}, {}
	for h = 1, L.hulls do
		local r = floor((h - 1) * P / L.hulls)
		L.residue[h], L.hullOf[r] = r, h
	end
	L.offset = offsetOf(def.id, L.c)
	return L
end

local built, builtFrom
local function loops()
	if builtFrom ~= data.cyclerLoops then built, builtFrom = nil, data.cyclerLoops end
	if built then return built end
	built = { list = {}, byId = {}, atPlanet = {} }
	for _, id in ipairs(data.list.cyclerLoops) do
		local L = build(data.cyclerLoops[id])
		built.list[#built.list + 1] = L
		built.byId[id] = L
		for i, stop in ipairs(L.stops) do
			built.atPlanet[stop] = built.atPlanet[stop] or {}
			table.insert(built.atPlanet[stop], { loop = L, index = i })
		end
	end
	return built
end

-- Drop the built schedule (after data or tuning changes, in tests).
function Cyclers.reset() built = nil end
function Cyclers.loops() return loops().list end
function Cyclers.loop(id) return loops().byId[id] end
-- Every (loop, stop index) that calls at a planet.
function Cyclers.stopsAt(planet) return loops().atPlanet[planet] or {} end

local function loopOf(l) return type(l) == "table" and l or assert(loops().byId[l], "unknown cycler loop " .. tostring(l)) end

function Cyclers.slotTime(l, s)
	local L = loopOf(l)
	return L.offset + s * L.c
end

-- Which hull (1..hulls) leaves stop i in slot s, or nil for a gap.
function Cyclers.hullLeaving(l, i, s)
	local L = loopOf(l)
	return L.hullOf[(s - L.cum[i]) % L.P]
end

-- How long the ride from stop i to the next takes when it leaves at t.
function Cyclers.legRide(l, i, t)
	local L = loopOf(l)
	return Cyclers.ride(Fields.distance(L.stops[i], L.stops[i % L.n + 1], t))
end

-- Where hull h of a loop is at clock t:
--   { phase = "ride", from = i, to = j, depart, arrive, slot }  (slot: the one it left i in)
--   { phase = "pass", stop = j, planet, arrive, depart, slot }  (slot: the one it leaves j in)
function Cyclers.state(l, h, t)
	local L = loopOf(l)
	local r = assert(L.residue[h], "no such hull")
	local now = floor((t - L.offset) / L.c)
	-- the latest slot at or before now in which the hull left each stop;
	-- the latest of those is the leg it's on
	local best, bi
	for i = 1, L.n do
		local s = now - (now - r - L.cum[i]) % L.P
		if not best or s > best then best, bi = s, i end
	end
	local depart = Cyclers.slotTime(L, best)
	local j = bi % L.n + 1
	local arrive = depart + Cyclers.legRide(L, bi, depart)
	if t < arrive then
		return { phase = "ride", loop = L.id, hull = h, from = bi, to = j, depart = depart, arrive = arrive, slot = best }
	end
	local out = best + L.K[bi]
	return { phase = "pass", loop = L.id, hull = h, stop = j, planet = L.stops[j], arrive = arrive,
		depart = Cyclers.slotTime(L, out), slot = out }
end

-- When a hull that left stop i in slot s gets in at stop k (riding along
-- through the stops between), and the slot it leaves k in.
function Cyclers.arrival(l, i, s, k)
	local L = loopOf(l)
	assert(k ~= i, "a cycler trip goes somewhere")
	while true do
		local t = Cyclers.slotTime(L, s)
		local arrive = t + Cyclers.legRide(L, i, t)
		s = s + L.K[i]
		i = i % L.n + 1
		if i == k then return arrive, s end
	end
end

-- The next departure from stop i of a loop at or after t: time, hull, slot.
function Cyclers.nextDeparture(l, i, t)
	local L = loopOf(l)
	local s = ceil((t - L.offset) / L.c)
	for k = 0, L.P - 1 do
		local h = Cyclers.hullLeaving(L, i, s + k)
		if h then return Cyclers.slotTime(L, s + k), h, s + k end
	end
end

-- The next departure from a planet on every loop that calls there, soonest
-- first: { loop, index, hull, slot, depart, next (the next stop's planet) }.
function Cyclers.departuresFrom(planet, t)
	local out = {}
	for _, at in ipairs(Cyclers.stopsAt(planet)) do
		local L = at.loop
		local depart, h, s = Cyclers.nextDeparture(L, at.index, t)
		out[#out + 1] = { loop = L.id, index = at.index, hull = h, slot = s, depart = depart,
			next = L.stops[at.index % L.n + 1] }
	end
	table.sort(out, function(a, b) return a.depart < b.depart end)
	return out
end

return Cyclers
