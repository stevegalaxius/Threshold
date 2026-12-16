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
	local path, time = SN.route(m, from, to, p)
	if not path then return end
	local pts, at = {}, { 0 }
	-- (in at the start from the map it leaves, out at the end into the one
	-- it's bound for: the doors sit a little off each map's edge)
	for _, n in ipairs(path) do pts[#pts + 1] = { n.x, n.y } end
	local total = 0
	for i = 2, #path do
		local a, b = path[i - 1], path[i]
		for _, e in ipairs(a.edges) do
			if e.to == b then total = total + SN.edgeCost(e, p); break end
		end
		at[i] = total
	end
	for i = 1, #at do at[i] = total > 0 and at[i] / total or (i - 1) / max(1, #at - 1) end
	leg = { pts = pts, at = at, time = total, from = from, to = to }
	byMesh[key] = leg
	return leg
end

-- A record's leg across its space, if it's on one.
function SF.of(r)
	local t = r and r.state == "transit" and r.transit
	if not (t and t.space) then return end
	return SF.leg(t.space, t.from, t.to, SF.profile(r)), t.space
end

-- The length of a leg at its pace that takes as long as the route: what
-- the leg clock divides by its speed.
function SF.length(planet, from, to, r)
	local leg = SF.leg(planet, from, to, SF.profile(r))
	if not leg then return end
	return leg.time * max(1, r and r.speed or SN.profile(nil).cruise)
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
	local u = span > 0 and (f - at[i - 1]) / span or 1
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
