--[[
	Flying the system-space nav mesh (src/space_nav.lua,
	docs/world/space-nav.md): one way of following a route for every ship
	out in a system space, online and offline.

	A leg between two places of a planet's map (its stations, buoys,
	outposts; the planet and its moons are one map) is a way on the mesh,
	picked for the ship's own profile as the leg starts (SF.way). Its time is the route's (the terrain's
	slowdown included), so the record's leg clock and the woken ship agree.
	Along it, how far a ship has got is measured in time, not distance: a
	stretch through the belt takes longer than the same length in the open.

	Online (src/ai.lua, a stop's approach) the ship aims a little ahead along its
	way, a few hundred px to its own side of it (so the two ways pass and
	a crowd doesn't fly in one line), at the pace that keeps it on its
	record's leg clock (SF.pace).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local SN = require("src.space_nav")

local SF = {}
local sqrt, max, min, floor = math.sqrt, math.max, math.min, math.floor

-- A record's profile on the mesh: its ship, its own pace, and how much
-- it minds boulders (r.navCaution; the default otherwise).
function SF.profile(r)
	return SN.profile(r and r.ship, r and r.speed, r and r.navCaution)
end

-- The planet whose map, open to the mesh, an area is in (the planet's
-- own map, or a moon built into it), if it is.
function SF.meshPlanet(area)
	if not (area and Fields[area]) then return end
	local planet = Fields.mapOf(area)
	if Fields.merged(planet) and T.systemSpace[planet] then return planet end
end

-- A leg between two points of one map open to the mesh (between its
-- stations, buoys and gates): the mesh's way for this record's profile,
-- (points with the share of its time at each, from
-- (ax, ay), and its time). Nil when the mesh has none: the old way then.
-- (to: a location id instead of bx, by: the way to where it will be when
-- the ship gets there, at clock plus the way's time.) The ends are where
-- they are in the space at clock; the way is kept in the mesh's wheel
-- frame, as SF.point and SF.progress read it.
function SF.way(planet, ax, ay, bx, by, r, to, clock)
	clock = clock or 0
	if to then
		local L = require("src.locations")
		local w = SF.way(planet, ax, ay, bx, by, r, nil, clock)
		if not w then return end
		bx, by = L.position(to, clock + w.time)
	end
	local m = SN.mesh(planet)
	if not m then return end
	ax, ay = SN.toWheel(planet, ax, ay, clock)
	bx, by = SN.toWheel(planet, bx, by, clock)
	local pts, time, times = SN.path(m, ax, ay, bx, by, SF.profile(r), true)
	if not pts or not time or time == math.huge then return end
	local out, at = { { ax, ay } }, { 0 }
	for i, q in ipairs(pts) do out[#out + 1] = { q[1], q[2] }; at[#at + 1] = times[i] or time end
	for i = 1, #at do at[i] = time > 0 and min(1, at[i] / time) or (i - 1) / max(1, #at - 1) end
	return { pts = out, at = at, time = max(0.1, time) }
end

-- SF.way, searched on the route thread (src/worker.lua) when there is one,
-- so a ship setting off doesn't stall the sim step for the search (up to
-- tens of ms in the belt, B-095). done(way or nil) comes later, from
-- Worker.update; with no thread (tests, the headless tools) it comes
-- before this returns, the same as SF.way. A caller keeps whatever it
-- did before the way came (straight, or its own estimate) until then,
-- and checks the answer is still for what it's doing.
local function slim(r)
	if not r then return end
	local s = r.ship
	return { speed = r.speed, navCaution = r.navCaution,
		ship = s and { hull = s.hull, loadout = s.loadout, radius = s.radius } or nil }
end
function SF.wayAsync(planet, ax, ay, bx, by, r, to, clock, done)
	local W = require("src.worker")
	if not W.active("navWay") then return done(SF.way(planet, ax, ay, bx, by, r, to, clock)) end
	W.ask("navWay", { planet, SN.versionOf(planet), ax, ay, bx, by, slim(r), to, clock, n = 9 }, function(w)
		-- (the thread's hideouts were behind: search here)
		if w == "stale" then w = SF.way(planet, ax, ay, bx, by, r, to, clock) end
		done(w or nil)
	end)
end

-- Records waiting on a way from the thread, by the leg it's for (weak, so
-- nothing of it is saved: a save loaded mid-wait finds its way lazily).
SF.waiting = setmetatable({}, { __mode = "k" })
SF.noWay = setmetatable({}, { __mode = "k" })

-- A record's way for the leg it's on now (r.navWay, set as the leg starts:
-- src/alife.lua start), if it has one for that leg.
-- A leg begun some other way (a record placed on it, an old save) gets
-- its way here, the first time it's asked for, keeping the leg's times.
local lazyStep, lazyLeft = -1, 0
function SF.wayOf(r, from, to)
	if not (r and from and to and r.area) then return end
	local planet = SF.meshPlanet(r.area)
	if not planet then return end
	local w = r.navWay
	if w and w.from == from and w.to == to then return w, planet end
	if r.state ~= "travel" or not r.depart then return end
	local wait = SF.waiting[r]
	if wait and wait.from == from and wait.to == to and wait.depart == r.depart then return end
	local none = SF.noWay[r]
	if none and none.from == from and none.to == to and none.depart == r.depart then return end
	-- (legs from a save made before ways were kept, a few a step: they
	-- all ask at once as the save loads, each a search of up to a few ms,
	-- B-095; the rest are drawn straight until their turn)
	if SN.since and r.depart < SN.since and SN.universe and SN.universe.npcs[r.id] == r then
		if SN.steps ~= lazyStep then lazyStep, lazyLeft = SN.steps, T.navLazyWays end
		if lazyLeft <= 0 then return end
		lazyLeft = lazyLeft - 1
	end
	local L = require("src.locations")
	local a, b = L.byId[from], L.byId[to]
	if not (a and b) or Fields.mapOf(a.area) ~= planet or Fields.mapOf(b.area) ~= planet
		or a.kind == "driver" or b.kind == "driver" or a.motion.type == "cloud" or b.motion.type == "cloud" or r.driverArrival then
		return
	end
	local ax, ay = L.position(from, r.depart)
	-- (a leg flown in from where the ship was, not from its last stop)
	local al = r.arrivalLeg
	if al and al.from == from and al.to == to and al.x then ax, ay = al.x, al.y end
	local bx, by = L.position(to, r.arrive or r.depart)
	w = SF.way(planet, ax, ay, bx, by, r, nil, r.depart)
	-- (no way there: remembered for the leg, or every look at where the
	-- ship is searches the whole mesh again, tens of ms a time)
	if not w then SF.noWay[r] = { from = from, to = to, depart = r.depart }; return end
	w.from, w.to = from, to
	r.navWay = w
	return w, planet
end

-- Where a share f (of the leg's time) along a leg is, in the space at
-- this clock, and which way the route runs there (a unit vector).
function SF.point(planet, leg, f, clock)
	local pts, at = leg.pts, leg.at
	f = max(0, min(1, f))
	local i = 2
	while i < #pts and at[i] < f do i = i + 1 end
	local a, b = pts[i - 1], pts[i] or pts[i - 1]
	local span = (at[i] or 1) - (at[i - 1] or 0)
	-- (the very ends are the gates themselves, before the step out and
	-- after the step in, which take no time)
	local u = span > 0 and (f - at[i - 1]) / span or (f <= 0 and 0 or 1)
	if f >= 1 then i = #pts; a, b, u = pts[i - 1], pts[i], 1 end
	local x, y = a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local l = sqrt(dx * dx + dy * dy)
	local sx, sy = SN.toSpace(planet, x, y, clock)
	local ux, uy = SN.toSpace(planet, l > 0 and dx / l or 1, l > 0 and dy / l or 0, clock)
	return sx, sy, ux, uy
end

-- How far along a leg (as a share of its time) a point of the space is:
-- its nearest place on the route.
function SF.progress(planet, leg, x, y, clock)
	x, y = SN.toWheel(planet, x, y, clock)
	local pts, at = leg.pts, leg.at
	local best, bd = 0, math.huge
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l2 = max(1, dx * dx + dy * dy)
		local u = max(0, min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / l2))
		local d = (a[1] + dx * u - x) ^ 2 + (a[2] + dy * u - y) ^ 2
		if d < bd then bd, best = d, at[i - 1] + (at[i] - at[i - 1]) * u end
	end
	return best
end

-- Each ship's own side of a route, by its id: far enough off the line
-- that the two ways pass and a crowd spreads out, near enough to stay in
-- a corridor (T.spaceCorridor either side).
function SF.side(r)
	local id = tostring(r and r.id or "")
	local n = 0
	for i = 1, #id do n = n + id:byte(i) * i * 13 end
	local k = (n * 0.618034) % 1
	return T.navLaneMin + k * (T.navLaneMax - T.navLaneMin)
end

-- Where a record on its way between places in a map open to the mesh
-- is (its navWay, f a share of the leg's time): on its own side of the way, coming in to the way
-- itself at each end (the stops it leaves and makes for). Offline
-- (src/alife_place.lua journeyPoint) and online (src/ai.lua) alike, so
-- ships going opposite ways between two stations pass instead of meeting
-- head on, and a woken ship is where its record was drawn.
function SF.sampleWay(planet, way, r, f, clock)
	local x, y, ux, uy = SF.point(planet, way, f, clock)
	local n = SF.side(r) * math.sin(math.pi * max(0, min(1, f)))
	return x - uy * n, y + ux * n, ux, uy
end

-- How fast a woken ship on a record's way should fly to stay on its
-- record's leg clock (src/ai.lua): the way's planned pace on the stretch
-- it's on (the stretch's length over its share of the leg's time), a
-- little faster when it's behind the clock and slower when ahead. So it
-- gets in when its record says, as the record drawn offline does (design
-- rule 2), rather than at its own cruise and boost (B-094). f is how far
-- along the way it is (SF.progress). Nil when the leg has no clock.
function SF.pace(way, r, f, clock)
	local span = r and r.arrive and r.depart and r.arrive - r.depart
	if not (span and span > 0) then return end
	local pts, at = way.pts, way.at
	local i = 2
	while i < #pts and at[i] < f do i = i + 1 end
	local a, b = pts[i - 1], pts[i]
	if not b then return end
	local share = (at[i] or 1) - (at[i - 1] or 0)
	local len = sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	if share <= 0 or len <= 0 then return end
	local planned = len / (share * span)
	local due = max(0, min(1, (clock - r.depart) / span))
	local k = max(T.navPaceMin, min(T.navPaceMax, 1 + T.navPaceGain * (due - f)))
	return planned * k
end

return SF
