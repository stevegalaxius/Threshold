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

-- Passes ---------------------------------------------------------------------
-- Where a passing hull is in its planet's system space (planet at 0, 0),
-- also arithmetic on the clock. The path is a quadratic curve from E (out
-- past the space's edge toward the stop it came from) through its nearest
-- point V beside the planet's map to X (toward the next stop). How far
-- along it the hull is follows a speed profile: fast in, cyclerSlowSpeed
-- for cyclerSlowTime round V, fast out. In a belt it's a straight line
-- past the planet at cyclerBeltSpeed the whole way.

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

local function shape(planet, aIn, aOut, stay)
	local sys = T.systemSpace[planet]
	local R = (sys and sys.radius or 150000) + T.cyclerApproach
	local near = Fields[planet].radius + T.cyclerPassGap
	local p = { stay = stay }
	local band = sys and sys.ring and sys.ring[1]
	if band and band.across then
		-- straight past: in from the side it came from, square to the line
		-- to the planet, at the set speed, nearest point in the middle
		local ux, uy = -sin(aIn), cos(aIn)
		if (cos(aOut) * ux + sin(aOut) * uy) < 0 then ux, uy = -ux, -uy end
		local len = T.cyclerBeltSpeed * stay
		local nx, ny = cos(aIn) * near, sin(aIn) * near
		p.line = true
		p.ex, p.ey = nx - ux * len / 2, ny - uy * len / 2
		p.xx, p.xy = nx + ux * len / 2, ny + uy * len / 2
		p.length = len
		return p
	end
	-- ends no closer together than cyclerMinSpread, about their middle
	local d = wrap(aOut - aIn)
	if abs(d) < T.cyclerMinSpread then
		local mid = aIn + d / 2
		local half = T.cyclerMinSpread / 2 * (d < 0 and -1 or 1)
		aIn, aOut = mid - half, mid + half
	end
	local mx, my = cos(aIn) + cos(aOut), sin(aIn) + sin(aOut)
	local m = sqrt(mx * mx + my * my)
	if m < 0.2 then
		-- straight through (from and to on opposite sides): pass beside it
		mx, my, m = -sin(aIn), cos(aIn), 1
	end
	mx, my = mx / m, my / m
	p.ex, p.ey = cos(aIn) * R, sin(aIn) * R
	p.xx, p.xy = cos(aOut) * R, sin(aOut) * R
	local vx, vy = mx * near, my * near
	-- the control point that puts the curve's middle on V
	p.cx, p.cy = 2 * vx - (p.ex + p.xx) / 2, 2 * vy - (p.ey + p.xy) / 2
	-- arc length table, for speed along the curve
	p.s = { 0 }
	local lx, ly = p.ex, p.ey
	for k = 1, SAMPLES do
		local x, y = curvePoint(p, k / SAMPLES)
		p.s[k + 1] = p.s[k] + sqrt((x - lx) ^ 2 + (y - ly) ^ 2)
		lx, ly = x, y
	end
	p.length = p.s[SAMPLES + 1]
	-- the speed profile: a slow window round the middle, and either side a
	-- run that starts fast and eases down to the slow speed where it meets
	-- it (speed v + a r, r seconds from the window)
	local v = T.cyclerSlowSpeed
	p.w = math.min(T.cyclerSlowTime, stay * 0.6)
	local slow = math.min(v * p.w, p.length * 0.5)
	p.v = slow / p.w
	p.side = (stay - p.w) / 2
	p.lead = (p.length - slow) / 2
	local dd = p.side
	p.a = dd > 0 and math.max(0, 2 * (p.lead - p.v * dd) / (dd * dd)) or 0
	return p
end

-- the distance covered r seconds out from the slow window
local function run(p, r) return p.v * r + p.a * r * r / 2 end

-- how far along the path (px) at tau seconds into the stay
local function along(p, tau)
	if p.line then return p.length * math.max(0, math.min(1, tau / p.stay)) end
	local d = p.side
	if tau <= d then return math.max(0, p.lead - run(p, d - tau)) end
	if tau <= d + p.w then return p.lead + p.v * (tau - d) end
	return math.min(p.length, p.lead + p.v * p.w + run(p, math.min(d, tau - d - p.w)))
end

local function pointAt(p, s)
	if p.line then
		local k = s / p.length
		return p.ex + (p.xx - p.ex) * k, p.ey + (p.xy - p.ey) * k
	end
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
local function passShape(L, st)
	local key = L.id .. ":" .. st.hull .. ":" .. st.slot
	local p = cache[key]
	if p then return p end
	local j = st.stop
	local prev = L.stops[(j - 2) % L.n + 1]
	local nxt = L.stops[j % L.n + 1]
	p = shape(st.planet, bearing(st.planet, prev, st.arrive), bearing(st.planet, nxt, st.depart), st.depart - st.arrive)
	if cacheN > 256 then cache, cacheN = {}, 0 end
	cache[key], cacheN = p, cacheN + 1
	return p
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

return Cyclers
