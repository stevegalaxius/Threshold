--[[
	Flying the system-space nav mesh (src/space_nav.lua,
	docs/world/space-nav.md): one way of following a route for every ship
	out in a system space, online and offline.

	A leg across a space is a route on the mesh between two places, picked
	for the ship's own profile. Its time is the route's (the terrain's
	slowdown included), so the record's leg clock and the woken ship agree.
	Along it, how far a ship has got is measured in time, not distance: a
	stretch through the belt takes longer than the same length in the open.

	Online (SF.steer) the ship aims a little ahead along its route, a few
	hundred px to its own side of it (so the two ways pass and a crowd
	doesn't fly in one line), and picks its mode from the rock where it is:
	in the open it cruises and may burn; in rock it keeps to the speed it
	can still dodge at, plans round the real rocks near it, and never
	lights the afterburner.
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

-- The route of a leg between two bodies of a space, as points in the
-- wheel frame with the share of the leg's time at each (0 at the start, 1
-- at the end), and the leg's time for this profile. Kept per pair and
-- profile key.
local legs = setmetatable({}, { __mode = "k" })
function SF.leg(planet, from, to, p)
	local m = SN.mesh(planet)
	if not m then return end
	local byMesh = legs[m]
	if not byMesh then byMesh = {}; legs[m] = byMesh end
	local key = from .. ">" .. to .. ">" .. p.key
	local leg = byMesh[key]
	if leg then return leg end
	-- From where the leg leaves its map to where it comes into the next:
	-- the gates on each map's edge facing the other (Fields.spaceEnds, the
	-- same ends the chain between them runs), a little out from each edge.
	-- (Any door of either map would do for the mesh, but the map's own leg
	-- before and after starts and ends at its gate: a route out of a door on
	-- the far side showed the ship jump round the map.)
	local ax, ay, bx, by, len = Fields.spaceEnds(from, to, 0)
	if not ax or len <= 0 then return end
	if not T.systemSpace[planet].still then ax, ay = SN.toWheel(planet, ax, ay, 0); bx, by = SN.toWheel(planet, bx, by, 0) end
	local ux, uy = (bx - ax) / len, (by - ay) / len
	local step = T.navBubblePad + 500
	local sx, sy, ex, ey = ax + ux * step, ay + uy * step, bx - ux * step, by - uy * step
	local way, total, times = SN.path(m, sx, sy, ex, ey, p)
	-- (no way on the mesh, and straight there runs through a body: the
	-- caller keeps the old chain rather than a leg that never ends)
	if not way or not total or total == math.huge then return end
	local pts, at = { { ax, ay }, { sx, sy } }, { 0, 0 }
	for i, q in ipairs(way) do pts[#pts + 1] = q; at[#at + 1] = times[i] end
	pts[#pts + 1] = { bx, by }; at[#at + 1] = total
	for i = 1, #at do at[i] = total > 0 and at[i] / total or (i - 1) / max(1, #at - 1) end
	leg = { pts = pts, at = at, time = total, from = from, to = to }
	byMesh[key] = leg
	return leg
end

-- A record's leg across its space, if it's on one. Kept on the record's
-- transit (t.navLeg, saved with it) the first time it's asked for, so the
-- leg it set out on stays its leg: a mesh rebuilt as a hideout comes or
-- goes, or a record whose pace or caution has changed since, would
-- otherwise find another route under the same leg clock and jump to it.
local function copyLeg(leg)
	local pts, at = {}, {}
	for i, q in ipairs(leg.pts) do pts[i] = { q[1], q[2] }; at[i] = leg.at[i] end
	return { pts = pts, at = at, time = leg.time, from = leg.from, to = leg.to }
end
function SF.of(r)
	local t = r and r.state == "transit" and r.transit
	if not (t and t.space) then return end
	local kept = t.navLeg
	if kept and kept.from == t.from and kept.to == t.to then return kept, t.space end
	local leg = SF.leg(t.space, t.from, t.to, SF.profile(r))
	if not leg then return end
	t.navLeg = copyLeg(leg)
	return t.navLeg, t.space
end

-- The length of a leg at its pace that takes as long as the route: what
-- the leg clock divides by its speed. With the record on the leg (its
-- transit from and to these), the leg is kept on it (SF.of).
function SF.length(planet, from, to, r)
	local t = r and r.transit
	local leg
	if t and t.space == planet and t.from == from and t.to == to and r.state == "transit" then
		t.navLeg = nil
		leg = SF.of(r)
	else
		leg = SF.leg(planet, from, to, SF.profile(r))
	end
	if not leg then return end
	return leg.time * max(1, r and r.speed or SN.profile(nil).cruise)
end

-- The planet whose map, open to the mesh, an area is in (T.navMeshLocal:
-- the planet's own map, or a moon built into it), if it is.
function SF.meshPlanet(area)
	if not (T.navMeshLocal and area and Fields[area]) then return end
	local planet = Fields.mapOf(area)
	if Fields.merged(planet) and T.systemSpace[planet] then return planet end
end

-- A leg between two points of one map open to the mesh (between its
-- stations, buoys and gates): the mesh's way for this record's profile,
-- as SF.leg gives one (points with the share of its time at each, from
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
	if not w then return end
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

-- Where a record on its leg is, from its leg clock (f, a share of the
-- leg's time): on its side of the route.
function SF.sample(planet, leg, r, f, clock)
	local x, y, ux, uy = SF.point(planet, leg, f, clock)
	local n = SF.side(r)
	return x - uy * n, y + ux * n, ux, uy
end

-- The same along a leg between places in a map open to the mesh (a
-- record's navWay): on its own side of the way, coming in to the way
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

-- Which way and how fast a ship on its leg wants to go (src/ai.lua):
-- the point it aims at, the speed it may fly at there, whether it is in
-- rock (so: no burner, and a plan round the rock near it), and the
-- route's heading there.
function SF.steer(game, e, r)
	local leg, planet = SF.of(r)
	if not leg then return end
	local clock = game.universe.clock
	local x, y = e.body:getPosition()
	local vx, vy = e.body:getLinearVelocity()
	local f = SF.progress(planet, leg, x, y, clock)
	local len = max(1, leg.time * max(1, r.speed or 600))
	local look = max(T.navLook, sqrt(vx * vx + vy * vy) * 2)
	local g = f + look / len
	local tx, ty, ux, uy
	if g >= 1 then
		-- the end of the route: on through the door into the map
		local cx, cy = Fields.bodyCenter(leg.to, clock)
		tx, ty = cx, cy
		ux, uy = 0, 0
	else
		tx, ty, ux, uy = SF.sample(planet, leg, r, g, clock)
	end
	local wx, wy = SN.toWheel(planet, x, y, clock)
	local cover, boulders = SN.terrain(planet, wx, wy)
	local speed = math.huge
	if cover > 0 then
		speed = require("src.rock_pace").safeSpeed(r.ship, cover)
	end
	local rock = cover >= T.navRockCover or boulders > 0
	return tx, ty, speed, rock, ux, uy
end

return SF
