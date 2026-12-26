--[[
	Cyclers: huge stations on permanent loops between planets, the way
	between planets (docs/world/cyclers.md, loops in data/cyclers.lua).

	A cycler goes round its loop one way forever. At each stop it makes a
	pass through the planet's system space; then it rides to the next stop.

	The schedule is worked out from the clock alone, with nothing stepped
	or saved:

	- Each hull goes round its loop leg by leg: a ride, which takes
	  ride(distance at departure), so it is short when the two planets are
	  close and long when they're far apart, then a pass through the next
	  stop's space, 30 to 60 s by the size of that space (Cyclers.passTime). So a leg lasts what its ride
	  really takes: Mars to Ceres is a short hop, Jupiter to Neptune a long
	  haul.
	- The hulls start spread evenly round a typical lap, enough of them
	  (lap / cadence, or the loop's own count) that a stop sees one about
	  every cadence. They all ride the same legs, so they keep their order.
	- A hull's legs are worked out forward from before the clock's 0 and
	  kept as they're found (Cyclers.state), the same every run.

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

-- A small fixed spread so loops don't all start on the same second.
local function offsetOf(id, span)
	local h = 0
	for i = 1, #id do h = (h * 31 + id:byte(i)) % 100003 end
	return (h % 997) / 997 * span
end

-- How long a pass through a planet's system space lasts: it drifts in
-- from the edge, slow enough to board, for T.cyclerBoardTime s in the
-- smallest space up to T.cyclerBoardTimeMax in the biggest (Saturn's), in
-- proportion to its radius; then falls toward the planet, speeding up, in
-- T.cyclerFallTime to T.cyclerFallTimeMax s (same scaling), and is flung round it and out in T.cyclerFlingTime s.
local boardTimes, fallTimes
function Cyclers.boardTime(planet)
	if not boardTimes then
		boardTimes, fallTimes = {}, {}
		local lo, hi
		for _, sys in pairs(T.systemSpace) do
			lo, hi = min(lo or sys.radius, sys.radius), max(hi or sys.radius, sys.radius)
		end
		for id, sys in pairs(T.systemSpace) do
			local f = hi > lo and (sys.radius - lo) / (hi - lo) or 0
			boardTimes[id] = T.cyclerBoardTime + (T.cyclerBoardTimeMax - T.cyclerBoardTime) * f
			fallTimes[id] = T.cyclerFallTime + (T.cyclerFallTimeMax - T.cyclerFallTime) * f
		end
	end
	return boardTimes[planet] or T.cyclerBoardTime
end
-- How long the fall toward the planet takes (same scaling).
function Cyclers.fallTime(planet)
	Cyclers.boardTime(planet)
	return fallTimes[planet] or T.cyclerFallTime
end
function Cyclers.passTime(planet)
	return Cyclers.boardTime(planet) + Cyclers.fallTime(planet) + T.cyclerFlingTime
end
-- A pass's boarding window (clock): the slow drift in from the edge.
function Cyclers.window(st)
	local sys = T.systemSpace[st.planet]
	if sys and sys.ring and sys.ring[1] and sys.ring[1].across then
		-- (a belt: the slow stretch round the apex of its arc)
		local mid, w = (st.arrive + st.depart) / 2, (st.depart - st.arrive) * T.cyclerBeltWindow / 2
		return mid - w, mid + w
	end
	return st.arrive, math.max(st.arrive + 1, st.depart - Cyclers.fallTime(st.planet) - T.cyclerFlingTime)
end
-- the pass at the stop after stop i
local function passAfter(L, i) return Cyclers.passTime(L.stops[i % L.n + 1]) end

-- How long the ride from stop i to the next takes when it leaves at t.
function Cyclers.legRide(l, i, t)
	local L = type(l) == "table" and l or Cyclers.loop(l)
	-- (the pass at the far end is part of the trip: the deep-space part
	-- is what's left of the ride, never under cyclerDeepMin)
	local j = L.stops[i % L.n + 1]
	return max(T.cyclerDeepMin, Cyclers.ride(Fields.distance(L.stops[i], j, t)) - Cyclers.passTime(j))
end

local function build(def)
	local L = { id = def.id, def = def, stops = def.stops, n = #def.stops, c = def.cadence, index = {} }
	-- a typical lap: each leg's ride halfway between its nearest and its
	-- furthest, plus a pass at every stop
	local lap = 0
	for i, stop in ipairs(L.stops) do
		local a = assert(Fields.orbits[stop], "cycler loop " .. def.id .. ": unknown stop " .. tostring(stop))
		local b = assert(Fields.orbits[L.stops[i % L.n + 1]], "cycler loop " .. def.id .. ": unknown stop")
		lap = lap + max(T.cyclerDeepMin, (Cyclers.ride(math.abs(a.au - b.au)) + Cyclers.ride(a.au + b.au)) / 2 - passAfter(L, i)) + passAfter(L, i)
		L.index[stop] = L.index[stop] or i
	end
	L.lap = lap
	-- enough hulls that a stop sees one at least every cadence or so
	L.hulls = max(1, def.hulls or ceil(lap / L.c))
	-- Each hull's timeline (Cyclers.state): it left stop 1 at d[1], spread
	-- evenly round the lap, and from there every leg is its ride plus a pass.
	-- Started well before the clock's 0 so every clock has a leg.
	L.tl = {}
	local start = -2 * lap - offsetOf(def.id, lap)
	for h = 1, L.hulls do L.tl[h] = { d = { start + (h - 1) * lap / L.hulls }, at = { 1 } } end
	L.fieldIds = {}
	for h = 1, L.hulls do L.fieldIds[h] = ("cyc_%s_%d"):format(def.id, h) end
	return L
end

local built, builtFrom, builtN
local installMaps
local function loops()
	-- (rebuilt if the data changed, or came in after a first look)
	if builtFrom ~= data.cyclerLoops or builtN ~= #data.list.cyclerLoops then
		built, builtFrom, builtN = nil, data.cyclerLoops, #data.list.cyclerLoops
	end
	if built then return built end
	built = { list = {}, byId = {}, atPlanet = {}, maps = {} }
	for _, id in ipairs(data.list.cyclerLoops) do
		local L = build(data.cyclerLoops[id])
		built.list[#built.list + 1] = L
		built.byId[id] = L
		for h, fid in ipairs(L.fieldIds) do built.maps[fid] = { loop = L, hull = h } end
		for i, stop in ipairs(L.stops) do
			built.atPlanet[stop] = built.atPlanet[stop] or {}
			table.insert(built.atPlanet[stop], { loop = L, index = i })
		end
	end
	installMaps(built.list)
	return built
end

-- Drop the built schedule (after data or tuning changes, in tests).
function Cyclers.reset() built = nil end
function Cyclers.loops() return loops().list end
function Cyclers.loop(id) return loops().byId[id] end
-- Every (loop, stop index) that calls at a planet.
function Cyclers.stopsAt(planet) return loops().atPlanet[planet] or {} end

local function loopOf(l) return type(l) == "table" and l or assert(loops().byId[l], "unknown cycler loop " .. tostring(l)) end

-- A hull's timeline, worked out as far as t: leg k leaves stop at[k] at
-- d[k] and the next one at d[k + 1] (its ride, then its pass).
local function timeline(L, h, t)
	-- (a save from an older schedule can name a hull this loop no longer
	-- has: fold it onto one that exists rather than crash)
	local tl = L.tl[h] or L.tl[((math.floor(tonumber(h) or 1) - 1) % L.hulls) + 1]
	local d, at = tl.d, tl.at
	while d[#d] <= t do
		local k = #d
		d[k + 1] = d[k] + Cyclers.legRide(L, at[k], d[k]) + passAfter(L, at[k])
		at[k + 1] = at[k] % L.n + 1
	end
	return d, at
end
-- The leg a hull is on at t: the last k with d[k] <= t.
local function legAt(L, h, t)
	local d, at = timeline(L, h, t)
	local lo, hi = 1, #d
	if t < d[1] then return 1, d, at end
	while lo < hi do
		local mid = floor((lo + hi + 1) / 2)
		if d[mid] <= t then lo = mid else hi = mid - 1 end
	end
	return lo, d, at
end

-- Where hull h of a loop is at clock t:
--   { phase = "ride", from = i, to = j, depart, arrive, slot }  (slot: the leg it's on)
--   { phase = "pass", stop = j, planet, arrive, depart, slot }  (slot: the leg it leaves j on)
-- Slots count a hull's legs; with the hull they name one departure.
function Cyclers.state(l, h, t)
	local L = loopOf(l)
	local k, d, at = legAt(L, h, t)
	timeline(L, h, d[k] + 1)
	local i, j = at[k], at[k] % L.n + 1
	local arrive = d[k + 1] - passAfter(L, i)
	if t < arrive then
		return { phase = "ride", loop = L.id, hull = h, from = i, to = j, depart = d[k], arrive = arrive, slot = k }
	end
	return { phase = "pass", loop = L.id, hull = h, stop = j, planet = L.stops[j], arrive = arrive,
		depart = d[k + 1], slot = k + 1 }
end

-- When hull h, leaving on leg s, gets in at stop k (riding along through
-- the stops between), and the leg it leaves k on.
function Cyclers.arrival(l, h, s, k)
	local L = loopOf(l)
	local tl = L.tl[h]
	assert(k ~= tl.at[s], "a cycler trip goes somewhere")
	for m = s, s + L.n do
		local d, at = timeline(L, h, tl.d[m] + 1)
		if at[m + 1] == k then return d[m + 1] - passAfter(L, at[m]), m + 1 end
	end
end

-- The next departure from stop i of a loop at or after t: time, hull, slot.
function Cyclers.nextDeparture(l, i, t)
	local L = loopOf(l)
	local best, bh, bs
	for h = 1, L.hulls do
		local k = legAt(L, h, t)
		for m = k, k + L.n + 1 do
			local d, at = timeline(L, h, L.tl[h].d[m] + 1)
			if d[m] >= t and at[m] == i then
				if not best or d[m] < best then best, bh, bs = d[m], h, m end
				break
			end
		end
	end
	return best, bh, bs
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

-- Trips ----------------------------------------------------------------------
-- The soonest way from one planet to another, leaving no earlier than t:
-- board a loop at its next departure, ride it round to any later stop, and
-- change there to another loop (T.cyclerTransfer after getting in) or get
-- off. Earliest arrival at each planet first, so the answer is the soonest.
-- Returns { arrive = time, legs = { { loop, from = i, to = k, hull, slot,
-- depart, arrive }, ... } }, or nil if no loops join them.
local tripCache = {}
function Cyclers.trip(from, to, t)
	if from == to then return { arrive = t, legs = {} } end
	local key = from .. ">" .. to
	local c = tripCache[key]
	if c and c.t == t and c.from == built then return c.trip end
	local best, via, done = { [from] = t }, {}, {}
	while true do
		local planet, at
		for p, a in pairs(best) do
			if not done[p] and (not at or a < at or a == at and p < planet) then planet, at = p, a end
		end
		if not planet or planet == to then break end
		done[planet] = true
		local ready = planet == from and t or at + T.cyclerTransfer
		for _, stop in ipairs(Cyclers.stopsAt(planet)) do
			local L, i = stop.loop, stop.index
			local depart, h, s = Cyclers.nextDeparture(L, i, ready)
			if depart then
				for step = 1, L.n - 1 do
					local k = (i + step - 1) % L.n + 1
					local arrive = Cyclers.arrival(L, h, s, k)
					local q = L.stops[k]
					if not best[q] or arrive < best[q] then
						best[q] = arrive
						via[q] = { loop = L.id, from = i, to = k, hull = h, slot = s, depart = depart, arrive = arrive, prev = planet }
					end
				end
			end
		end
	end
	local trip
	if best[to] then
		local legs, p = {}, to
		while p ~= from do
			local leg = via[p]
			table.insert(legs, 1, leg)
			p = leg.prev
		end
		trip = { arrive = best[to], legs = legs }
	end
	tripCache[key] = { t = t, trip = trip, from = built }
	return trip
end

-- Passes ---------------------------------------------------------------------
-- Where a passing hull is in its planet's system space (planet at 0, 0),
-- also arithmetic on the clock. The path is a quadratic curve from E (out
-- past the space's edge toward the stop it came from) round the far side
-- of the planet through V (a gravity assist) to X (toward the next stop). How far
-- along it the hull is follows a speed profile: it drifts in from the
-- edge at cyclerSlowSpeed (the boarding window), then falls toward the
-- planet ever faster and is flung round V and out, like a gravity assist. In a belt (where there's nothing
-- to swing round) the path is a straight line past the planet.

local atan2, sqrt, cos, sin, abs, pi = math.atan2, math.sqrt, math.cos, math.sin, math.abs, math.pi

local function bearing(from, to, t)
	local ax, ay = Fields.orbitPos(from, t)
	local bx, by = Fields.orbitPos(to, t)
	return atan2(by - ay, bx - ax)
end
local function wrap(a) return (a + pi) % (2 * pi) - pi end

local SAMPLES = 64
local function curvePoint(p, u)
	local a, b, c = (1 - u) * (1 - u), 2 * u * (1 - u), u * u
	return a * p.ex + b * p.cx + c * p.xx, a * p.ey + b * p.cy + c * p.xy
end

-- A belt's cycler lanes: arcs out in the open space above and below its
-- band of rock, in from the space's edge, dipping toward the belt to an
-- apex and back out to the edge: short, and off the rock. Lanes nest, one
-- inside another, each with its apex a fraction of the radius off the
-- centre line, either side. A pass takes its hull's own lane (so hulls
-- don't share one), or the next that clears the quarry and any hideouts.
local LANES = {}
for _, f in ipairs({ 0.6, 0.53, 0.67, 0.74, 0.8 }) do
	LANES[#LANES + 1] = { f, 1 };LANES[#LANES + 1] = { f, -1 }
end
-- (where an arc meets the edge: this far round from straight up or down)
local ARC_SPREAD = 0.62
-- the arc's ends and its apex
local function beltLane(planet, k)
	local sys = T.systemSpace[planet]
	local r = sys and sys.radius or 150000
	local R = r + T.cyclerApproach
	local side = LANES[k][2]
	local ey = side * R * cos(ARC_SPREAD)
	local half = R * sin(ARC_SPREAD)
	return -half, ey, half, ey, 0, side * LANES[k][1] * r
end
-- Where a belt's corridor from the planet out to its cycler arcs ends,
-- this far off the centre line (just short of the innermost arc's apex,
-- clear of a hull's bubble), or nil when the planet isn't a belt stop.
function Cyclers.laneFoot(planet)
	local lo
	for _, l in ipairs(Cyclers.lanes(planet)) do lo = math.min(lo or math.huge, math.abs(l.apexY)) end
	return lo and lo - T.cyclerMapRadius - 5000
end
function Cyclers.lanes(planet)
	local sys = T.systemSpace[planet]
	local band = sys and sys.ring and sys.ring[1]
	if not (band and band.across) or #Cyclers.stopsAt(planet) == 0 then return {} end
	local out = {}
	for k = 1, #LANES do
		local ax, ay, bx, by, vx, vy = beltLane(planet, k)
		out[#out + 1] = { ax = ax, ay = ay, bx = bx, by = by, apexX = vx, apexY = vy }
	end
	return out
end

-- The arc length table and the speed profile of a pass's curve.
local function profile(p, stay, planet)
	p.s = { 0 }
	local lx, ly = p.ex, p.ey
	for k = 1, SAMPLES do
		local x, y = curvePoint(p, k / SAMPLES)
		p.s[k + 1] = p.s[k] + sqrt((x - lx) ^ 2 + (y - ly) ^ 2)
		lx, ly = x, y
	end
	p.length = p.s[SAMPLES + 1]
	-- the speed profile: a slow drift in from the edge (the boarding
	-- window), then a fall toward the planet that keeps speeding up
	-- (v + a r^2, r seconds into it) to V, the nose of the curve, and on
	-- round and out faster still: it only ever speeds up, like a body
	-- falling in and being flung (the engines you see are only a look)
	local v = T.cyclerSlowSpeed
	p.bIn, p.bOut = Cyclers.fallTime(planet), T.cyclerFlingTime
	if p.belt then
		-- (a belt: an arc with nothing to swing round. It comes in, eases
		-- to cyclerSlowSpeed at the apex, and speeds back up the same
		-- way out: speed vmin + k u^2, u from -1 at the edge to 1)
		p.half = stay / 2
		p.vmin = math.min(T.cyclerSlowSpeed, p.length / stay)
		p.k = math.max(0, 3 * (p.length / 2 - p.vmin * p.half) / p.half)
		return p
	end
	p.w = math.max(1, stay - p.bIn - p.bOut)
	-- (in a small space the drift is slower, leaving room for the fall;
	-- down a belt's lane it drifts up to half way)
	p.slow = math.min(v * p.w, p.length * (p.belt and 0.5 or 0.2))
	p.v = p.slow / p.w
	-- where the fling starts: V, or straight on from the drift in a belt
	p.mid = p.belt and p.slow or p.length / 2
	local fall = p.mid - p.slow
	p.aIn = p.bIn > 0 and math.max(0, 3 * (fall - p.v * p.bIn) / p.bIn ^ 3) or 0
	p.vV = p.v + p.aIn * p.bIn * p.bIn
	p.tail = p.length - p.mid
	p.vOut = math.max(0, math.min(p.vV, p.tail / p.bOut))
	p.aOut = math.max(0, 3 * (p.tail - p.vOut * p.bOut) / p.bOut ^ 3)
	return p
end

-- One candidate path. A planet: a curve round its far side from the two
-- stops (turn: swings both ends round by that much; reach: how far out
-- past the near limit the nose starts). A belt: one of its lanes.
local function shape(planet, aIn, aOut, stay, turn, reach0, lane)
	local sys = T.systemSpace[planet]
	local R = (sys and sys.radius or 150000) + T.cyclerApproach
	local near = Fields[planet].radius + T.cyclerPassGap
	local p = { stay = stay }
	local band = sys and sys.ring and sys.ring[1]
	if band and band.across then
		-- down a lane, in from the end nearer the side it came from
		local ax, ay, bx, by, vx, vy = beltLane(planet, lane or 1)
		if (ax - bx) * cos(aIn) + (ay - by) * sin(aIn) < 0 then ax, ay, bx, by = bx, by, ax, ay end
		p.ex, p.ey = ax, ay
		p.xx, p.xy = bx, by
		p.belt = true
		-- (the control point that puts the curve's middle on the apex)
		p.cx, p.cy = 2 * vx - (ax + bx) / 2, 2 * vy - (ay + by) / 2
	else
		aIn, aOut = aIn + (turn or 0), aOut + (turn or 0)
		-- ends no closer together than cyclerMinSpread, about their middle
		local d = wrap(aOut - aIn)
		if abs(d) < T.cyclerMinSpread then
			local mid = aIn + d / 2
			local half = T.cyclerMinSpread / 2 * (d < 0 and -1 or 1)
			aIn, aOut = mid - half, mid + half
		end
		local mx, my = cos(aIn) + cos(aOut), sin(aIn) + sin(aOut)
		local m = sqrt(mx * mx + my * my)
		-- The nose of the curve goes round the far side of the planet from
		-- the two stops, like a gravity assist swinging it round.
		if m < 0.2 then
			-- straight through (from and to on opposite sides): pass beside it
			mx, my, m = -sin(aIn), cos(aIn), 1
		else
			mx, my = -mx, -my
		end
		mx, my = mx / m, my / m
		p.ex, p.ey = cos(aIn) * R, sin(aIn) * R
		p.xx, p.xy = cos(aOut) * R, sin(aOut) * R
		-- the control point that puts the curve's middle on V. With the two
		-- ends close together the arms cut in nearer the planet than V
		-- does: push V out until the whole curve clears it.
		local reach = near * (reach0 or 1)
		for _ = 1, 12 do
			local vx, vy = mx * reach, my * reach
			p.cx, p.cy = 2 * vx - (p.ex + p.xx) / 2, 2 * vy - (p.ey + p.xy) / 2
			local closest = math.huge
			for k = 0, SAMPLES do
				local x, y = curvePoint(p, k / SAMPLES)
				closest = math.min(closest, x * x + y * y)
			end
			closest = sqrt(closest)
			if closest >= near * 0.99 then break end
			reach = reach + (near - closest) * 1.2
		end
	end
	return profile(p, stay, planet)
end

-- how far along the path (px) at tau seconds into the stay
local function along(p, tau)
	if p.belt then
		local u = math.max(-1, math.min(1, (tau - p.half) / p.half))
		-- distance from the apex: integral of vmin + k u^2 over time
		local d = p.half * (p.vmin * u + p.k * u * u * u / 3)
		return math.max(0, math.min(p.length, p.length / 2 + d))
	end
	if tau <= p.w then return p.v * tau end
	local r = tau - p.w
	if r <= p.bIn then return p.slow + p.v * r + p.aIn * r * r * r / 3 end
	r = math.min(p.bOut, r - p.bIn)
	return math.min(p.length, p.mid + p.vOut * r + p.aOut * r * r * r / 3)
end

local function pointAt(p, s)
	-- u from the arc length table
	local S = p.s
	s = math.max(0, math.min(p.length, s))
	local lo, hi = 1, SAMPLES + 1
	while hi - lo > 1 do
		local mid = floor((lo + hi) / 2)
		if S[mid] <= s then lo = mid else hi = mid end
	end
	local seg = S[hi] - S[lo]
	local u = (lo - 1 + (seg > 0 and (s - S[lo]) / seg or 0)) / SAMPLES
	return curvePoint(p, u)
end

local cache, cacheN = {}, 0
-- The other bubbles in a planet's space (moons, the belt's quarry,
-- wildcat hideouts) and how near a hull's bubble may come to each.
local function obstacles(planet)
	local out = {}
	for i, id in ipairs(Fields.systemBodies(planet, true)) do
		if i > 1 then out[#out + 1] = { id = id, clear = Fields[id].radius + T.cyclerMapRadius + T.cyclerBodyGap } end
	end
	return out
end
-- How close a pass comes to running into one of them: the least room to
-- spare (px; below 0 the bubbles overlap), checked where the hull is at
-- each moment against where the bodies are then (they turn on the wheel).
local function margin(p, list, t0)
	if #list == 0 then return math.huge end
	local worst = math.huge
	-- (evenly along the path, not in time: the fast ends cover a lot of
	-- space between moments)
	for k = 0, 96 do
		local s = p.length * k / 96
		local lo, hi = 0, p.stay
		for _ = 1, 24 do
			local mid = (lo + hi) / 2
			if along(p, mid) < s then lo = mid else hi = mid end
		end
		local tau = (lo + hi) / 2
		local x, y = pointAt(p, s)
		for _, o in ipairs(list) do
			local bx, by = Fields.bodyCenter(o.id, t0 + tau)
			local d = sqrt((x - bx) ^ 2 + (y - by) ^ 2) - o.clear
			if d < worst then worst = d end
		end
	end
	return worst
end
-- Ways to vary a pass, gentlest first: a planet's nose further out, then
-- the whole curve swung round a little either way; a belt's other lane.
local TURNS = { 0 }
for k = 1, 15 do TURNS[#TURNS + 1] = k * 0.2;TURNS[#TURNS + 1] = -k * 0.2 end
local REACHES = { 1, 1.4, 2, 2.8 }

local function passShape(L, st)
	local key = L.id .. ":" .. st.hull .. ":" .. st.slot
	local p = cache[key]
	if p then return p end
	local j = st.stop
	local prev = L.stops[(j - 2) % L.n + 1]
	local nxt = L.stops[j % L.n + 1]
	local aIn, aOut, stay = bearing(st.planet, prev, st.arrive), bearing(st.planet, nxt, st.depart), st.depart - st.arrive
	-- the first that clears every other bubble in the space, or the one
	-- that comes nearest to it
	local list = obstacles(st.planet)
	local sys = T.systemSpace[st.planet]
	local belt = sys and sys.ring and sys.ring[1] and sys.ring[1].across
	local best, bestM
	local function try(turn, reach, lane)
		local c = shape(st.planet, aIn, aOut, stay, turn, reach, lane)
		c.turn, c.reach, c.lane = turn, reach, lane
		local m = margin(c, list, st.arrive)
		if not bestM or m > bestM then best, bestM = c, m end
		return m >= 0
	end
	if belt then
		-- (starting from the hull's own lane at this belt: every hull that
		-- calls here gets a different one while there are lanes enough,
		-- so passes don't run down the same line)
		local mine = {}
		for _, at in ipairs(Cyclers.stopsAt(st.planet)) do
			for h = 1, at.loop.hulls do mine[#mine + 1] = at.loop.id .. ":" .. h end
		end
		table.sort(mine)
		local start = 0
		for i, k in ipairs(mine) do if k == L.id .. ":" .. st.hull then start = i - 1 end end
		for i = 0, #LANES - 1 do if try(0, 1, (start + i) % #LANES + 1) then break end end
	else
		local done = false
		for _, turn in ipairs(TURNS) do
			for _, reach in ipairs(REACHES) do
				if try(turn, reach) then done = true break end
			end
			if done then break end
		end
	end
	p = best
	p.margin = bestM
	if cacheN > 256 then cache, cacheN = {}, 0 end
	cache[key], cacheN = p, cacheN + 1
	return p
end

-- How much room a pass leaves the other bubbles in its space (px; below
-- 0 it runs into one).
-- Also how far the curve was swung round to do it (radians), and how far
-- out its nose was pushed (times the usual).
function Cyclers.passMargin(l, h, t, st)
	local L = loopOf(l)
	st = st or Cyclers.state(L, h, t)
	if st.phase ~= "pass" then return nil end
	local p = passShape(L, st)
	return p.margin, p.turn, p.reach
end

-- Where a passing hull is: x, y in its planet's system space and its
-- velocity (px/s), then its state. Nil while it's riding between stops.
function Cyclers.passPoint(l, h, t, st)
	local L = loopOf(l)
	st = st or Cyclers.state(L, h, t)
	if st.phase ~= "pass" then return nil end
	local p = passShape(L, st)
	local tau = t - st.arrive
	local x, y = pointAt(p, along(p, tau))
	local t0, t1 = math.max(0, tau - 0.05), math.min(p.stay, tau + 0.05)
	local x0, y0 = pointAt(p, along(p, t0))
	local x1, y1 = pointAt(p, along(p, t1))
	return x, y, (x1 - x0) / (t1 - t0), (y1 - y0) / (t1 - t0), st
end

-- Where a leg's hull is in the space round its boarding window (board:
-- the planet it boards at, in that planet's space) or its getting-off
-- point at the far end (alight). For picking which of a planet's cycler
-- stops a ship uses (src/travelgraph.lua, src/npc_cycler.lua).
function Cyclers.boardPoint(leg)
	local L = loopOf(leg.loop)
	local st = Cyclers.state(L, leg.hull, leg.depart - 0.5)
	if st.phase ~= "pass" then return nil end
	local w0, w1 = Cyclers.window(st)
	return Cyclers.passPoint(L, leg.hull, (w0 + w1) / 2, st)
end
function Cyclers.alightPoint(leg)
	local L = loopOf(leg.loop)
	local st = Cyclers.state(L, leg.hull, leg.arrive + 0.5)
	if st.phase ~= "pass" then return nil end
	local _, w1 = Cyclers.window(st)
	return Cyclers.passPoint(L, leg.hull, w1 - 1, st)
end
-- Of a planet's cycler stops, the one nearest (x, y) in its space.
function Cyclers.stopNear(planet, x, y, clock)
	local F = Fields[planet]
	local ids = F and F.cyclerStopIds or { F and F.cyclerStopId }
	if not x then return ids[1] end
	local Lc = require("src.locations")
	local best, bd
	for _, id in ipairs(ids) do
		local sx, sy = Lc.position(id, clock or 0)
		local d = (sx - x) ^ 2 + (sy - y) ^ 2
		if not bd or d < bd then best, bd = id, d end
	end
	return best
end

-- Hull maps ------------------------------------------------------------------
-- Each hull is a small map of its own (Fields["cyc_<loop>_<hull>"]): the
-- cycler station still in the middle of open space. During a pass that
-- map is a moving bubble in the planet's system space, crossed into and
-- out of like a moon's (src/system_space.lua); between stops it belongs to
-- no space, and its edge is the ordinary soft brake.
--
-- Fields.systemOf has no clock, so the hull maps go by Cyclers.clock,
-- which the game sets every step (Game:step).

Cyclers.clock = 0
function Cyclers.setClock(t) Cyclers.clock = t or 0 end

function Cyclers.fieldId(l, h) return loopOf(l).fieldIds[h] end
-- The loop and hull of a hull map's field id, or nil.
function Cyclers.hullOf(id)
	local m = loops().maps[id]
	if m then return m.loop, m.hull end
end
function Cyclers.isHull(id) return loops().maps[id] ~= nil end

local function smooth(u) u = max(0, min(1, u)); return u * u * (3 - 2 * u) end
-- which way a pass is going at t
local function tangent(L, st, t)
	local _, _, vx, vy = Cyclers.passPoint(L, st.hull, t, st)
	return math.atan2(vy, vx)
end
local function inBelt(planet)
	local sys = T.systemSpace[planet]
	return sys and sys.ring and sys.ring[1] and sys.ring[1].across
end
-- A swing of the nose from one heading to another, one per hull and leg:
-- { t0, t1, a, turn (the short way round) }.
local swings, swingN = {}, 0
local function swing(L, st)
	local key = L.id .. ":" .. st.hull .. ":" .. st.phase .. ":" .. st.slot
	local s = swings[key]
	if s and s.from == L then return s end
	local a, b
	if st.phase == "ride" then
		-- from the heading it left on to the one it comes in on
		local out = Cyclers.state(L, st.hull, st.depart - 0.5)
		local on = Cyclers.state(L, st.hull, st.arrive + 0.5)
		s = { t0 = st.depart, t1 = st.arrive }
		a, b = tangent(L, out, out.depart), tangent(L, on, on.arrive)
	else
		local _, w1 = Cyclers.window(st)
		s = { t0 = w1, t1 = st.depart - T.cyclerFlingTime * T.cyclerTurnSettle }
		a, b = tangent(L, st, w1), tangent(L, st, st.depart)
	end
	s.a, s.turn, s.from = a, wrap(b - a), L
	if swingN > 256 then swings, swingN = {}, 0 end
	swings[key], swingN = s, swingN + 1
	return s
end

-- Which way a hull points at clock t (radians). It flies nose first through
-- its boarding window and across a belt. Round a planet the path whips
-- about far too fast for a hull with ships moored to it, so it coasts and
-- swings its nose to the way out in good time for the burn. Between stops
-- it turns slowly from the one heading to the next.
function Cyclers.course(id, t)
	local L, h = Cyclers.hullOf(id)
	t = t or Cyclers.clock
	local st = Cyclers.state(L, h, t)
	if st.phase == "pass" then
		if inBelt(st.planet) then return tangent(L, st, t) end
		local _, w1 = Cyclers.window(st)
		if t <= w1 then return tangent(L, st, t) end
	end
	local s = swing(L, st)
	return s.a + s.turn * smooth((t - s.t0) / max(1, s.t1 - s.t0))
end
-- and how fast it's turning (radians a second)
function Cyclers.turning(id, t)
	t = t or Cyclers.clock
	return wrap(Cyclers.course(id, t + 0.05) - Cyclers.course(id, t - 0.05)) / 0.1
end

-- What a hull's engines are doing at clock t, each 0 to 1: the main bells,
-- then the braking ones. Only a look (src/cycler_look.lua): the hull's
-- path is its schedule's. Coming in it brakes, easing off as the boarding
-- window opens; it falls cold; it burns hard out; it rides on a low burn.
function Cyclers.engines(id, t)
	local L, h = Cyclers.hullOf(id)
	t = t or Cyclers.clock
	local st = Cyclers.state(L, h, t)
	local ease, low = T.cyclerBurnEase, T.cyclerCruiseBurn
	if st.phase == "ride" then
		local braking = smooth((t - (st.arrive - ease)) / ease)
		return (low + (1 - low) * (1 - smooth((t - st.depart) / ease))) * (1 - braking), braking
	end
	local w0, w1 = Cyclers.window(st)
	local out = inBelt(st.planet) and w1 or st.depart - T.cyclerFlingTime
	return smooth((t - out) / T.cyclerBurnLight), 1 - smooth((t - w0) / ((w1 - w0) * T.cyclerBrakeShare))
end

-- Where a hull map is at clock t: x, y, vx, vy in the system space of the
-- planet it's passing, and that planet; nil while it's riding.
function Cyclers.at(id, t)
	local L, h = Cyclers.hullOf(id)
	if not L then return nil end
	local x, y, vx, vy, st = Cyclers.passPoint(L, h, t or Cyclers.clock)
	if not x then return nil end
	return x, y, vx, vy, st.planet
end

-- Whether a ship moving at (svx, svy) in the space can cross into a
-- passing hull's bubble: only if it has caught up, its speed within
-- T.cyclerBoardSpeed of the hull's. Then it's swept along with it; one
-- that hasn't matched speed is just passed (or passes it).
function Cyclers.boardable(id, t, svx, svy)
	local x, _, vx, vy = Cyclers.at(id, t)
	if not x then return false end
	local dx, dy = vx - (svx or 0), vy - (svy or 0)
	return dx * dx + dy * dy < T.cyclerBoardSpeed ^ 2
end

-- The hull maps passing through a planet's system space at clock t.
local passCache = {}
function Cyclers.passing(planet, t)
	local c = passCache[planet]
	if c and c.t == t and c.from == built then return c.ids end
	local ids = {}
	for _, at in ipairs(Cyclers.stopsAt(planet)) do
		local L = at.loop
		for h = 1, L.hulls do
			local st = Cyclers.state(L, h, t)
			if st.phase == "pass" and st.stop == at.index then ids[#ids + 1] = L.fieldIds[h] end
		end
	end
	passCache[planet] = { t = t, ids = ids, from = built }
	return ids
end

-- The station design hull h of a loop flies: a loop with several shares
-- them out in turn.
function Cyclers.layout(l, h)
	local at = loopOf(l).def.layout or "cycler_cruciform"
	return type(at) == "table" and at[(h - 1) % #at + 1] or at
end

-- A hull's map. The station is the hull's own location
-- ("station:cyc_<loop>_<hull>"), with no market or services yet: life
-- aboard comes later (docs/world/cyclers.md).
local function hullField(L, h)
	local id = L.fieldIds[h]
	local def = L.def
	local f
	f = {
		name = ("%s %d"):format(def.name, h),
		cycler = { loop = L.id, hull = h },
		spawn = { 0, T.cyclerMapRadius * 0.5 },
		radius = T.cyclerMapRadius,
		mix = { rock = 1 },
		build = function(game)
			local Locations = require("src.locations")
			for _, sid in ipairs(f.stationIds) do
				-- the hull points along its course (Game:updateRotors), and its
				-- rotors turn from the clock alone, so the hull drawn out in
				-- the space (src/cycler_look.lua) is the same one
				local st = Locations.spawnStation(game, sid)
				if st then
					st.course = id
					for _, r in ipairs(st.rotors or {}) do r.phase = 0 end
				end
			end
		end,
		-- (Fields.configureLocations hands a hull map to this)
		configure = function()
			local W = require("src.world_layout")
			local sid = "station:" .. id
			f.navigation = {}
			f.stations, f.stationIds, f.buoyIds, f.drillIds = { f.name }, { sid }, {}, {}
			f.driverIds, f.driverId, f.ladderId, f.ladderIds, f.holdingId = nil, nil, nil, nil, nil
			local wheel = def.wheel
			f.locations = { {
				id = sid, area = id, name = f.name, kind = "station", motion = { type = "fixed", x = 0, y = 0 },
				spin = 0, wheel = wheel, layout = Cyclers.layout(L, h),
				marketId = W.defaults.marketId, services = {}, food = { use = 0 }, uses = {}, cycler = true,
			} }
			W.connect(f)
		end,
	}
	return f
end

-- Make every hull's map and its station's location (once; data changes
-- leave the old ones in place). Done whenever the loops are built, since
-- the data can come in after Locations first loads.
function installMaps(list, Locations)
	Locations = Locations or package.loaded["src.locations"]
	for _, L in ipairs(list) do
		for h, id in ipairs(L.fieldIds) do
			if not Fields[id] then Fields[id] = hullField(L, h) end
			if type(Locations) == "table" and not Locations.byArea[id] then Locations.rebuild(id) end
		end
	end
end
function Cyclers.installMaps(Locations) installMaps(Cyclers.loops(), Locations) end

return Cyclers
