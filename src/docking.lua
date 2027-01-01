-- Station docking, all of it: how an NPC flies in, how the station's
-- beam catches a ship on the runway or over a pad, the pull into the
-- hangar or the taxi to a berth, parking, and the launch back out.
--
-- It used to be spread over src/game.lua, src/ai.lua and
-- src/dock_approach.lua, and three rewrites in a day each lost a piece
-- (runway-to-berth taxi, the refusal when nothing fits) without anyone
-- noticing. tests/docking.lua has a check per behaviour; add one with any
-- new feature here.
--
-- What stays elsewhere: the A-Life side (which dock to use, src/ai.lua
-- approachDock; queuing for a turn, src/queue.lua), and where a ship is
-- parked once docked (hangar grid and moorings, src/station_parking.lua
-- and src/world.lua).
--
-- The module holds the approach planner (G.plan, G.steer, ...) used by the
-- NPC pilot; G.install(Game) adds the Game methods for the rest.
local T = require("src.tuning")
local Ship = require("src.ship")
local AI = require("src.ai")
local ALife = require("src.alife")
local NpcAccess = require("src.npc_access")
local events = require("src.events")

local G = {}
local sqrt, cos, sin, atan2, pi, max, min, random = math.sqrt, math.cos, math.sin, math.atan2, math.pi, math.max, math.min, love.math.random

------------------------------------------------------------------------
-- Approach: how an NPC flies in on its own engines
-- How an NPC flies in to dock: its own engines, its own physics, along a
-- planned route. Old code flew it straight at the runway once it was in a
-- broad cone in front of the door; a ship coming from the side or behind,
-- or a long hull swinging its tail, hit the station before the tractor
-- beam (which only takes over on the runway) could catch it.
--
-- The route, worked out in the station's own frame so it rides the station:
-- round the station's real shape (src/dock_route.lua: A* over a grid of its
-- fixtures) to the start of a clear last straight, then straight in. A
-- berth's heading is its way out, and every layout's berths are checked to
-- have one (tests/dock_routes.lua). The circle round the hull below is
-- only a fallback for a shape with no clear way in. The AI
-- follows it like any other leg (src/ai.lua), slowing as it closes, and
-- the beam catches it on the runway as before. A ship bound for an
-- exterior berth flies to a point straight out from the pad instead, then
-- in onto it, and the station settles it on the pad (Game:updateDockedShip
-- "taxi") once it's there and slow.

G.orbitMargin = 260     -- the path circles the hull this far beyond hull radius + half length
G.arcSpeed = 450        -- most it flies round the hull (px/s, relative to the station)
G.finalSpeed = 200      -- most on the last straight in
G.endSpeed = 50         -- arriving at the door or the pad

local function wrap(a) return (a + pi) % (2 * pi) - pi end

-- Ship width from the hull outline (half width).
local function halfWidth(e)
	local w = 0
	local s = e.hull and e.hull.shape
	if s then for i = 2, #s, 2 do w = max(w, math.abs(s[i])) end end
	return w
end

-- Which way a ship would come at a dock: the far end of a two-way tunnel
-- when it is on that side.
local function dockSide(game, st, d, x, y)
	if not d.both then return 1 end
	local lx = game.dockLocal(st, 1, x, y, d)
	return lx < 0 and -1 or 1
end

-- The station's centre and safe radius, in the dock's frame.
local function hullCircle(game, e, st, side, d)
	local AI = require("src.ai")
	local cx, cy = game.dockLocal(st, side, st.body:getX(), st.body:getY(), d)
	local R = AI.hullRadius(st) + (e.halfLength or 100) + G.orbitMargin
	return cx, cy, R
end

-- Where on the dock's axis (+x out of the door) the hull circle is cleared.
local function markerX(game, e, st, side, d)
	local cx, cy, R = hullCircle(game, e, st, side, d)
	local mx = cx + sqrt(max(0, R * R - cy * cy))
	return max(mx, d.x2 + d.runway * 0.6 + (e.halfLength or 100)), cx, cy, R
end
G.markerX = markerX

-- Where a ship waits for its turn: out past the marker and off to the side
-- of the runway, so it isn't parked in the way of the player's approach.
-- spread: this ship's own spot in a patch further out and to the side.
-- Every inbound ship used to make for one of the same two points, so a
-- busy station gathered its traffic into two knots that bumped and
-- scorched each other while they waited.
function G.waitPoint(game, e, st, side, d, ry, spread)
	local mx = markerX(game, e, st, side, d)
	local lateral = (d.hw or 100) + (e.halfLength or 100) + 250
	local out = 200
	if spread then
		local a, b = require("src.queue").spreadOf(e.alifeId or e.id or tostring(e))
		out = out + (a * 0.5 + 0.5) * T.dockWaitSpread
		lateral = lateral + (b * 0.5 + 0.5) * T.dockWaitSpread
	end
	return mx + out, (ry or 0) >= 0 and lateral or -lateral
end

-- Hold beside the runway in the station's frame. The slot nearest the
-- runway is open for the next arrival while the leader is still flying in.
function G.stagingPoint(game, e, st, side, dock, lateral, slot)
	local mx, my = G.waitPoint(game, e, st, side, dock, lateral)
	mx = max(mx, dock.x2 + dock.runway * 1.8 + e.halfLength)
	mx = mx + (slot - 1) * max(T.queueGap, 2 * e.halfLength + 100)
	local Nav = require("src.local_navigation")
	local radius = max(e.halfLength, e.hull.radius) + T.aiClearance
	for _, y in ipairs({my, -my}) do
		local xw, yw = game.dockWorld(st, side, mx, y, dock)
		if Nav.stagingClear(game, e, xw, yw, radius) then return xw, yw end
	end
end

-- A berth's pose in the dock's frame: position, the outward heading, and an
-- approach point straight out from the pad, clear of the hull.
local function berthGoal(game, e, st, side, d, bd)
	local sb = st.body
	local wx, wy = sb:getWorldPoint(bd.x, bd.y)
	local bx, by = game.dockLocal(st, side, wx, wy, d)
	local h = math.rad(bd.heading or 0) - (d.a or 0) + (side < 0 and pi or 0)
	local cx, cy, R = hullCircle(game, e, st, side, d)
	local ux, uy = cos(h), sin(h)
	local dx, dy = bx - cx, by - cy
	local dot = dx*ux + dy*uy
	local outward = -dot + sqrt(max(0, dot*dot + R*R - dx*dx - dy*dy))
	local reach = max((e.halfLength or 100) + 350, outward)
	return { mx = bx + ux*reach, my = by + uy*reach,
		ex = bx + ux*130, ey = by + uy*130, ea = h }

end

-- A path, in the dock's frame, from (sx, sy) round the hull to an approach
-- point and then straight to the end point: the door (nose in) by default,
-- or an exterior berth (goal from berthGoal). Points are {x, y}; s is
-- cumulative length; .final is where the last straight starts.
local function circlePath(game, e, st, side, d, sx, sy, goal)
	local mx0, cx, cy, R = markerX(game, e, st, side, d)
	local door = not goal
	goal = goal or { mx = mx0, my = 0, ex = d.x2 + (e.halfLength or 100) + 40, ey = 0, ea = pi }
	local mx, my = goal.mx, goal.my
	local pts = { { sx, sy } }
	local r0 = sqrt((sx - cx) ^ 2 + (sy - cy) ^ 2)
	local a0 = atan2(sy - cy, sx - cx)
	local front
	if door then
		front = sx > mx - 50 and math.abs(sy) < max(d.hw * 2, (sx - d.x2) * 0.4)
	else
		-- Replanning midway down the pad's approach must keep flying in.
		-- The pad is inside the broad hull circle, so orbiting it again
		-- would pull the ship back out before it reached the local beam.
		local ox, oy = cos(goal.ea), sin(goal.ea)
		local dx, dy = sx - goal.ex, sy - goal.ey
		local ahead, across = dx*ox + dy*oy, math.abs(dx*oy - dy*ox)
		front = ahead >= -85 and across < (e.halfLength or 100) + 300
		if front and across > 125 then
			local intercept = max(380, ahead)
			pts[#pts + 1] = { goal.ex + ox*intercept, goal.ey + oy*intercept }
		end
	end
	if r0 < R and not front then
		-- inside the hull's circle (in a bay, beside a wing): straight out first
		pts[#pts + 1] = { cx + cos(a0) * R, cy + sin(a0) * R }
		r0 = R
	end
	local rm = sqrt((mx - cx) ^ 2 + (my - cy) ^ 2)
	local am = atan2(my - cy, mx - cx)
	local gap = wrap(am - a0)
	if not front and math.abs(gap) > 0.05 then
		local n = max(4, math.ceil(math.abs(gap) / 0.12))
		for i = 1, n do
			local f = i / n
			local fs = f * f * (3 - 2 * f)
			-- never in closer than the safe radius while going round
			local r = max(min(R, r0), r0 + (rm - r0) * fs)
			if i < n then r = max(r, R) end
			local a = a0 + gap * f
			pts[#pts + 1] = { cx + cos(a) * r, cy + sin(a) * r }
		end
	elseif not front then
		pts[#pts + 1] = { mx, my }
	end
	if door then
		-- out in front: ease onto the axis a little way out before the final run
		local last = pts[#pts]
		if last[1] > goal.ex + 200 then
			pts[#pts + 1] = { max(goal.ex + 100, min(last[1] - 150, mx)), 0 }
		end
	end
	pts[#pts + 1] = { goal.ex, goal.ey }
	local s = 0
	pts[1].s = 0
	for i = 2, #pts do
		s = s + sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
		pts[i].s = s
	end
	pts.final, pts.ea = door and pts[#pts - 1].s or (front and 0 or max(0, s - 400)), goal.ea
	return pts, s
end

local Route = require("src.dock_route")

-- How much room a ship needs round it in flight, and either side of it on
-- the last straight (where it flies lined up).
local function routeRoom(e)
	local radius = max(e.halfLength or 100, e.hull.radius or 0) + Route.margin
	return radius, (e.hull.radius or 40) + 10
end

-- The end of the way in, in the station's own frame: the end point E, the
-- way out from it, and how long the last straight must at least be.
local function routeEnd(game, e, st, side, d, goal)
	-- (ea is the heading held on the last straight: out from a berth, the
	-- ship backing on or turning after; in at the door, nose first)
	local ex, ey, ea, least, ux, uy
	if goal then
		ex, ey, ea = goal.ex, goal.ey, goal.ea
		ux, uy = cos(ea), sin(ea)
		least = (e.halfLength or 100) + 220
	else
		ex, ey, ea = d.x2 + (e.halfLength or 100) + 40, 0, pi
		ux, uy = 1, 0
		least = d.runway * 0.6 + (e.halfLength or 100)
	end
	local wx, wy = game.dockWorld(st, side, ex, ey, d)
	local ox, oy = game.dockWorld(st, side, ex + ux, ey + uy, d)
	local lx, ly = st.body:getLocalPoint(wx, wy)
	local px, py = st.body:getLocalPoint(ox, oy)
	return lx, ly, px - lx, py - ly, least, ea
end

-- The way in for this ship to the door or a berth, if the station's shape
-- leaves one: the last straight's start and end in the station's frame.
function G.lane(game, e, st, side, d, goal)
	local radius, width = routeRoom(e)
	local ex, ey, ux, uy, least = routeEnd(game, e, st, side, d, goal)
	local fx, fy = Route.final(st, radius, width, ex, ey, ux, uy, least, goal and 40)
	return fx, fy, ex, ey
end

-- The way in to berth `index` (nil: the door) at st for ship e, as G.lane.
function G.laneFor(game, e, st, index, d)
	d = d or st.dock
	if not index then return G.lane(game, e, st, 1, d) end
	local bd = game:berthPose(st, index, e.hull.id) or st.def.berths[index]
	return G.lane(game, e, st, 1, d, berthGoal(game, e, st, 1, d, bd))
end

-- A ship going past or away from stations (not docking at `docking`): the
-- point to make for instead of (hx, hy) when a station's real shape is in
-- the way, and that station; with no point when the straight past a station
-- is clear (it's still accounted for: the steering needn't shy from it). A cached aim is kept
-- for half a second so the A* runs a couple of times a second, not every tick.
function G.around(game, e, x, y, hx, hy, docking)
	local c = e.aroundCache
	if c and game.time < c.until_ then
		if not c.st then return nil end
		if not c.st.removed then
			if not c.lx then return nil, nil, c.st end
			local wx, wy = c.st.body:getWorldPoint(c.lx, c.ly)
			if (wx - x) ^ 2 + (wy - y) ^ 2 > 150 ^ 2 then return wx, wy, c.st end
		end
	end
	e.aroundCache = nil
	local AI = require("src.ai")
	local radius = routeRoom(e)
	for _, st in ipairs(game.entities) do
		if st.kind == "station" and st ~= docking and not st.city and not st.removed and st.body then
			local cx, cy = st.body:getPosition()
			local out = AI.hullRadius(st) + radius + 200
			-- (only a station within reach of the leg)
			local dx, dy = hx - x, hy - y
			local l2 = max(1, dx * dx + dy * dy)
			local t = max(0, min(1, ((cx - x) * dx + (cy - y) * dy) / l2))
			if (x + dx * t - cx) ^ 2 + (y + dy * t - cy) ^ 2 < out * out then
				local sx, sy = st.body:getLocalPoint(x, y)
				local tx, ty = st.body:getLocalPoint(hx, hy)
				-- Passing (not docking) it keeps well off the hull: a way
				-- that only just cleared Providence left no room to dodge
				-- another ship, and the dodge put it on the hull. Only where
				-- the wide way is shut (deep in a bay) does it take the
				-- narrow one.
				local wide = radius + T.aiPassingRoom
				local lx, ly = Route.around(st, wide, sx, sy, tx, ty, out + T.aiPassingRoom)
				if not lx and not Route.sight(st, wide, sx, sy, tx, ty) then
					lx, ly = Route.around(st, radius, sx, sy, tx, ty, out)
				end
				e.aroundCache = { st = st, lx = lx, ly = ly, until_ = game.time + .5 }
				-- (clear straight: no new aim, but the station is accounted for)
				if not lx then return nil, nil, st end
				local wx, wy = st.body:getWorldPoint(lx, ly)
				return wx, wy, st
			end
		end
	end
	e.aroundCache = { until_ = game.time + .5 }
end

-- A path, in the dock's frame, from (sx, sy) to the door (goal nil) or an
-- exterior berth (goal from berthGoal), round the station's real shape
-- (src/dock_route.lua). Points are {x, y}; s is cumulative length; .final
-- is where the last straight starts. A station shape with no clear way in
-- falls back to the old circle path (tests check no layout needs it).
local function buildPath(game, e, st, side, d, sx, sy, goal)
	local radius, width = routeRoom(e)
	local ex, ey, ux, uy, least, ea = routeEnd(game, e, st, side, d, goal)
	local fx, fy = Route.final(st, radius, width, ex, ey, ux, uy, least, goal and 40)
	local wx, wy = game.dockWorld(st, side, sx, sy, d)
	local lx, ly = st.body:getLocalPoint(wx, wy)
	local route, finalIndex
	if fx then route, finalIndex = Route.path(st, radius, width, lx, ly, fx, fy, ex, ey) end
	if not route then
		local pts, s = circlePath(game, e, st, side, d, sx, sy, goal)
		pts.fallback = true
		return pts, s
	end
	local pts = {}
	for i, p in ipairs(route) do
		local px, py = st.body:getWorldPoint(p[1], p[2])
		local dx, dy = game.dockLocal(st, side, px, py, d)
		pts[i] = { dx, dy }
	end
	pts[1] = { sx, sy }
	local s = 0
	pts[1].s = 0
	for i = 2, #pts do
		s = s + sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
		pts[i].s = s
	end
	pts.final, pts.ea = pts[finalIndex].s, ea
	return pts, s
end

-- Point and direction along a path at distance s.
local function sample(pts, s)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		if s <= b.s or i == #pts then
			local len = max(1e-6, b.s - a.s)
			local f = max(0, min(1, (s - a.s) / len))
			return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, (b[1] - a[1]) / len, (b[2] - a[2]) / len
		end
	end
	local p = pts[#pts]
	return p[1], p[2], -1, 0
end


-- Nearest distance along the path to (x, y), in the dock's frame.
local function along(pts, x, y)
	local best, bs = math.huge, 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l2 = max(1e-6, dx * dx + dy * dy)
		local f = max(0, min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / l2))
		local px, py = a[1] + dx * f, a[2] + dy * f
		local dd = (x - px) ^ 2 + (y - py) ^ 2
		if dd < best then best, bs = dd, a.s + (b.s - a.s) * f end
	end
	return bs, sqrt(best)
end

-- Where this ship parks: inside (fits the doorway and the hangar) or on a
-- free exterior berth that fits it (nil: the door anyway, and the station
-- turns it away at the door as it always has).
-- Of the free berths that fit, the one quickest to fly to round the
-- station's shape (not the nearest as the crow flies: from behind
-- Providence's closed back that was the deepest berth in the bay, the
-- longest way round of all), skipping any with no clear way in.
local function bestBerth(game, e, st, d, any)
	local list = game:freeBerths(st, e)
	if any or #list <= 1 then return list[1] end
	local radius = routeRoom(e)
	local sx, sy = st.body:getLocalPoint(e.body:getPosition())
	local far = Route.distances(st, radius, sx, sy)
	local best, bestCost
	for _, i in ipairs(list) do
		local fx, fy, ex, ey = G.laneFor(game, e, st, i, d)
		if fx then
			local c = far(fx, fy)
			if c and (not bestCost or c < bestCost) then best, bestCost = i, c end
		end
	end
	return best or list[1]
end

-- (any: only whether it's a berth, not which: the queue asks every tick)
local function parking(game, e, st, d, any)
	-- (a big ship aboard a cycler takes a berth, and leaves the hangar to
	-- the small ones)
	if game.ridesOutside(st.locationId, e.hull.id) then
		local berth = bestBerth(game, e, st, d, any)
		if berth then return berth end
	end
	-- The hangar when the runway is free; with the runway in use a ship
	-- that would only queue for it takes a free berth outside instead, so a
	-- station with open berths docks many at once, not one per runway.
	if game:fitsDock(e, d) and game:hangarFit(st, e.hull.id, e) then
		if not require("src.queue").dockBusy(game, st, d, e) then return nil end
		return bestBerth(game, e, st, d, any)
	end
	return bestBerth(game, e, st, d, any)
end

-- Is this ship making for an exterior berth rather than the door? A berth
-- has its own way in, so it doesn't wait for the runway (src/queue.lua).
function G.berthBound(game, e, st, d)
	local ap = e.dockApproach
	if ap and ap.stop == st then return ap.berth ~= nil end
	return parking(game, e, st, d or st.dock, true) ~= nil
end

-- Plan (or keep) the route for e to its stop's dock. Rebuilt from where the
-- ship is every couple of seconds, so a push or a detour just re-plans.
function G.plan(game, e, stop, d)
	local ap = e.dockApproach
	local x, y = e.body:getPosition()
	if ap and ap.stop == stop and ap.dock == d and game.time < ap.refresh then return ap end
	local side = dockSide(game, stop, d, x, y)
	local berth = ap and ap.stop == stop and ap.berth
	if berth and not game:mooringFits(stop, berth, e.hull.id, e) then berth = nil end
	if not berth or not ap then berth = parking(game, e, stop, d) end
	local bd = berth and (game:berthPose(stop, berth, e.hull.id) or stop.def.berths[berth])
	local lx, ly = game.dockLocal(stop, side, x, y, d)
	local goal = bd and berthGoal(game, e, stop, side, d, bd) or nil
	local pts, len = buildPath(game, e, stop, side, d, lx, ly, goal)
	ap = { stop = stop, dock = d, side = side, pts = pts, len = len, berth = bd and berth or nil,
		pose = bd, goal = goal, refresh = game.time + 2 }
	e.dockApproach = ap
	return ap
end

-- Steering for one frame: the point to head for (world), the speed it
-- wants relative to the station, and the heading to hold on the last
-- straight (nil: face the way it's going).
function G.steer(game, e, stop, d, brake)
	local ap = G.plan(game, e, stop, d)
	local st, side = stop, ap.side
	local x, y = e.body:getPosition()
	local lx, ly = game.dockLocal(st, side, x, y, d)
	local s, off = along(ap.pts, lx, ly)
	local vx, vy = e.body:getLinearVelocity()
	local fx, fy = st.body:getLinearVelocityFromWorldPoint(x, y)
	local speed = sqrt((vx - fx) ^ 2 + (vy - fy) ^ 2)
	local look = max(220, min(700, speed * 0.9)) + off * 0.5
	local tx, ty = sample(ap.pts, min(ap.len, s + look))
	if not ap.pts.fallback then
		-- Aim no further ahead than it can fly straight to: across the
		-- inside of a bend the look-ahead would cut through the hull.
		local radius = routeRoom(e)
		local ax, ay = st.body:getLocalPoint(x, y)
		for _ = 1, 4 do
			local wx, wy = game.dockWorld(st, side, tx, ty, d)
			if Route.sight(st, radius, ax, ay, st.body:getLocalPoint(wx, wy)) then break end
			look = look * .5
			tx, ty = sample(ap.pts, min(ap.len, s + look))
		end
	end
	local remaining = max(0, ap.len - s)
	local final = s >= ap.pts.final - 50
	local want = sqrt(G.endSpeed ^ 2 + 2 * brake * 0.45 * remaining)
	want = min(want, final and G.finalSpeed or G.arcSpeed)
	-- Brake for the bends ahead as for the end: a sharp turn is taken at
	-- the arrival speed, a gentle one nearer full speed. Without it a heavy
	-- hull swept into Providence's bay at full arc speed, overshot the turn
	-- for its berth by a ship's length and swung back and forth across it.
	for i = 2, #ap.pts - 1 do
		local p = ap.pts[i]
		if p.s > s then
			if p.s - s > 2500 then break end
			local a, b = ap.pts[i - 1], ap.pts[i + 1]
			local ax, ay = p[1] - a[1], p[2] - a[2]
			local bx, by = b[1] - p[1], b[2] - p[2]
			local la, lb = sqrt(ax * ax + ay * ay), sqrt(bx * bx + by * by)
			if la > 1 and lb > 1 then
				local cosT = (ax * bx + ay * by) / (la * lb)
				local corner = G.endSpeed + (G.arcSpeed - G.endSpeed) * max(0, cosT)
				want = min(want, sqrt(corner ^ 2 + 2 * brake * 0.45 * (p.s - s)))
			end
		end
	end
	-- well off the line: slow so it can get back on it
	if off > 300 then want = min(want, max(120, G.arcSpeed * 300 / off)) end
	local wx, wy = game.dockWorld(st, side, tx, ty, d)
	local nx, ny
	if final then
		local h = ap.pts.ea
		-- a hull that steers with side thrust backs onto a berth facing out;
		-- one that can only turn keeps its nose on the way in
		if ap.berth and Ship.turnHelm(e) then h = h + pi end
		local a = (d.a or 0) + (side < 0 and pi or 0)
		nx, ny = st.body:getWorldVector(cos(h + a), sin(h + a))
	end
	ap.s, ap.off, ap.want, ap.final = s, off, want, final
	ap.crossing = nil
	if s + look >= ap.pts.final then
		-- Check the join and the lane ahead before aiming into crossing traffic.
		local goal = final and ap.pts[#ap.pts] or {tx, ty}
		local gx, gy = game.dockWorld(st, side, goal[1], goal[2], d)
		ap.crossing = require("src.queue").crossing(game, e, st, gx, gy, max(want, G.finalSpeed))
	end
	return wx, wy, want, nx, ny, remaining, ap
end

function G.tryBerth(game, e, stop)
	local ap = e.dockApproach
	if ap and ap.stop == stop and ap.berth and ap.pose then
		return game:tryBerthTractor(e, stop, ap.dock, ap.berth, ap.pose)
	end
end

function G.playerBerth(game, p)
	if (p.berthCheckAt or 0) > game.time then return false end
	p.berthCheckAt = game.time + .15
	local x, y = p.body:getPosition()
	for _, st in ipairs(game.entities) do
		if st.kind == "station" and not st.removed and not st.city and st.dock then
			local sx, sy = st.body:getPosition()
			local radius = require("src.ai").hullRadius(st) + 750
			if (x-sx)^2 + (y-sy)^2 < radius^2 then
				-- Every free berth that fits, nearest first: the player is
				-- caught on whichever lane they're actually flying down. Only
				-- the nearest was tried, so a berth worked when it happened to
				-- be the nearest to the ship and not when a pad on the far side
				-- of a wall (the next row, a pier's other face) was nearer.
				for _, berth in ipairs(game:freeBerths(st, p)) do
					local pose = game:berthPose(st, berth, p.hull.id)
					if pose and game:tryBerthTractor(p, st, st.dock, berth, pose) then return true end
				end
			end
		end
	end
	return false
end


------------------------------------------------------------------------
-- Capture, pull, taxi, parking and launch (methods added to Game)

local Game = {}

-- Docking. A ship that flies into the tractor zone along a station's
-- runway lights is caught: its own controls cut out and the beam eases it
-- onto the runway's centre line, matches it to the station's motion,
-- turns its nose to the door and draws it in, gently at first and firmer
-- as it gets close ("tractor"). At the door it stops colliding and slides
-- inside over PULL_TIME ("pull"), and then it's docked ("done"). The
-- player gets the station screen (state "docked") until Game:undock();
-- traders stay a while (ds.stay seconds) and then launch on their own.
local PULL_TIME = 2.2

-- A dock's frame: station-local coordinates with +x out of the door. A dock
-- with d.both (a cloud city's tunnel) opens both ways along x, and side -1
-- is the frame mirrored, for the far end.
-- A station can have several docks; each sits in its own frame, turned by
-- d.a and shifted d.xc along and d.yc across (all 0 for a dock along the
-- station's +x). A tunnel (d.both) is centred on its frame, so its far
-- end is the same frame mirrored (side -1).
-- d defaults to the station's first dock.
local function dockLocal(st, side, x, y, d)
	d = d or st.dock
	local lx, ly = st.body:getLocalPoint(x, y)
	local a = d.a or 0
	local c, s = cos(a), sin(a)
	local rx, ry = lx * c + ly * s - (d.xc or 0), -lx * s + ly * c - (d.yc or 0)
	return rx * side, ry * side
end
local function dockWorld(st, side, lx, ly, d)
	d = d or st.dock
	local a = d.a or 0
	local c, s = cos(a), sin(a)
	local rx, ry = lx * side + (d.xc or 0), ly * side + (d.yc or 0)
	return st.body:getWorldPoint(rx * c - ry * s, rx * s + ry * c)
end
local function dockVector(st, side, vx, vy, d)
	d = d or st.dock
	local a = d.a or 0
	local c, s = cos(a), sin(a)
	vx, vy = vx * side, vy * side
	return st.body:getWorldVector(vx * c - vy * s, vx * s + vy * c)
end
local function dockAngle(st, side, d)
	d = d or st.dock
	return st.body:getAngle() + (d.a or 0) + (side < 0 and pi or 0)
end
Game.dockWorld, Game.dockAngle, Game.dockLocal = dockWorld, dockAngle, dockLocal

local function tractorSize(d)
	return d.runway * 1.8, max((d.capture or 0) * 1.5, d.hw * 3.1)
end

local function berthLane(pose, hull)
	local a = math.rad(pose.heading or 0)
	return { a = a, xc = pose.x * cos(a) + pose.y * sin(a), yc = -pose.x * sin(a) + pose.y * cos(a),
		x2 = 0, runway = 340, hw = min(70, max(45, hull.radius * .65)) }
end

-- Check the two legs the beam will use: across to the axis, then straight
-- inward. A wide catch envelope must not grab through a station wall.
function Game:tractorPathClear(e, st, side, lane, lx, target)
	local function clear(ax, ay, bx, by)
		if (ax-bx)^2 + (ay-by)^2 < .01 then return true end
		local open = true
		self.world:rayCast(ax, ay, bx, by, function(fixture)
			if fixture:getBody() == e.body or fixture:isSensor() then return -1 end
			open = false
			return 0
		end)
		return open
	end
	local x, y = e.body:getPosition()
	local ax, ay = dockWorld(st, side, max(lx, target), 0, lane)
	local bx, by = dockWorld(st, side, target, 0, lane)
	return clear(x, y, ax, ay) and clear(ax, ay, bx, by)
end

-- Station-local position of a point, and whether it's in the tractor zone
-- (over the runway, in front of the door), and from which side.
function Game:inTractorZone(st, x, y, dock)
	for _, d in ipairs(dock and { dock } or st.docks or { st.dock }) do
		local lx, ly = dockLocal(st, 1, x, y, d)
		local side = (d.both and lx < 0) and -1 or 1
		lx, ly = lx * side, ly * side
		local reach, width = tractorSize(d)
		if lx > d.x2 and lx < d.x2 + reach and math.abs(ly) < width then
			return true, lx, ly, side, d
		end
	end
	return false
end

function Game:beginDocking(e, st, side, dock, berth, pose, bay)
 if e.alifeRecord and not NpcAccess.canStop(e.alifeRecord,st.locationId,self.universe) then return false end
	e.queueStop, e.queueEntered = nil, nil
	e.dockState = { station = st, phase = "tractor", t = 0, side = side or 1, dock = dock or st.dock, berth = berth, mooring = pose }
	e.bay, e.bayStation = bay, st.locationId or st.key
 for i,candidate in ipairs(st.docks or {st.dock}) do if candidate==e.dockState.dock then e.dockState.dockIndex=i end end
	-- the player keeps the stick while the beam works (like a mass
	-- driver's): it can be fought, overshot or slid out of
	if e ~= self.player then
		e.intent.thrust, e.intent.strafe, e.intent.boost = 0, 0, false
		e.mainBurn, e.retroBurn, e.sideBurn, e.foreBurn, e.turnBurn = 0, 0, 0, 0, 0
	end
	e.intent.firePrimary, e.intent.fireSecondary, e.intent.fireTertiary = false, false, false
	if e == self.player then self:toast("TRACTOR LOCK", 1.4) end
 return true
end

local function relativeDockSpeed2(e, st)
	local vx, vy = e.body:getLinearVelocity()
	local fx, fy = st.body:getLinearVelocityFromWorldPoint(e.body:getPosition())
	return (vx - fx)^2 + (vy - fy)^2
end

-- A station that has banned this ship (src/npc_access.lua), or one whose
-- owner the player is hostile with, won't take it in.
local function refused(game, e, st)
	if not st.locationId then return false end
	local Access = require("src.npc_access")
	local no = Access.banned(game.universe, st.locationId, e)
	if not no and e == game.player then
		local Rep = require("src.reputation")
		no = Rep.hostile(Rep.stationAttitude(game.universe, st.key or st.locationId))
	end
	if no and e == game.player and (game.refusedHintAt or -99) < game.time - 4 then
		game.refusedHintAt = game.time
		game:toast("DOCKING REFUSED", 2)
	end
	return no
end

function Game:tryBerthTractor(e, st, dock, berth, pose)
	if refused(self, e, st) then return false end
	local lane = berthLane(pose, e.hull)
	local lx, ly = dockLocal(st, 1, e.body:getX(), e.body:getY(), lane)
	local reach, width = tractorSize(lane)
	if lx < -30 or lx > reach or math.abs(ly) >= width or relativeDockSpeed2(e, st) > 380^2 then return false end
	if not self:mooringFits(st, berth, e.hull.id, e) or not self:tractorPathClear(e, st, 1, lane, lx, 0) then return false end
	if not self:beginDocking(e, st, 1, dock, berth, pose) then return false end
	e.dockApproach = nil
	return true
end

function Game:tryHangarTractor(e, st, assignedDock)
	if refused(self, e, st) then return false end
	local x, y = e.body:getPosition()
	local inZone, lx, _, side, dock = self:inTractorZone(st, x, y, assignedDock)
	if not inZone or relativeDockSpeed2(e, st) > 550^2 then return false end
	if require("src.queue").dockBusy(self, st, dock, e) then
		-- (the player used to get no word at all and sat on the runway
		-- wondering why the beam wouldn't take it)
		if e == self.player and (self.dockBusyHintAt or -99) < self.time - 4 then
			self.dockBusyHintAt = self.time
			self:toast("DOCK BUSY: WAIT FOR THE RUNWAY", 2)
		end
		return false
	end
	local door = dock.x2 + e.halfLength + 40
	if not self:tractorPathClear(e, st, side, dock, lx, door) then return false end
	local bay = self:fitsDock(e, dock) and self:hangarFit(st, e.hull.id, e)
	-- A ship that doesn't fit the hangar (too wide for the door, no room
	-- inside) is caught on the
	-- runway all the same and taxied on to a free berth that fits it.
	local berth, pose
	if not bay then
		berth = self:freeBerth(st, e)
		pose = berth and self:berthPose(st, berth, e.hull.id)
	end
	if not bay and not pose then
		if e == self.player and (self.berthHintAt or -99) < self.time - 4 then
			self.berthHintAt = self.time
			self:toast("NO SUITABLE FREE BERTH", 2)
		end
		if e.alifeId then
			e.dockCooldown = 4
			require("src.upkeep").rejected(self, e, st)
		end
		return false
	end
	if not self:beginDocking(e, st, side, dock, nil, nil, bay or nil) then return false end
	if not bay then e.dockState.toBerth = { berth = berth, pose = pose } end
	return true
end

function Game:updateDocking(dt)
	local Queue = require("src.queue")
	local Approach = G
	for _, e in ipairs(self.entities) do
		if e.kind == "ship" and not e.dead and not e.removed and not e.dockState then
			e.dockCooldown = max(0, (e.dockCooldown or 0) - dt)
			if e.dockCooldown == 0 and not (e.dockExit or e.driverTractor or e.launch or e.ghost) then
				if e == self.player then
					if not Approach.playerBerth(self, e) then
						for _, st in ipairs(self.entities) do
							if st.kind == "station" and st.dock and not st.removed and self:tryHangarTractor(e, st) then break end
						end
					end
				else
					local stop = e.route and e.route[e.routeIndex or 1]
					if stop and stop.kind == "station" and stop.dock and not stop.removed and not e.bayExit then
						local ap = e.dockApproach
						if ap and ap.stop == stop and ap.final then self:clearArrivalDebris(e, stop, ap) end
						if not (ap and ap.stop == stop and ap.crossing) and not (e.alifeId and Queue.holding(self, e, stop)) then
							if ap and ap.stop == stop and ap.berth then
								Approach.tryBerth(self, e, stop)
							else
								self:tryHangarTractor(e, stop, e.alifeId and AI.approachDock(e, stop))
							end
						end
					end
				end
			end
		end
	end
end

local function wrapAngle(a) return (a + pi) % (2 * pi) - pi end

-- The free berths at the station that the ship fits on, nearest first (empty:
-- no berths, all taken, or all too small). Without one, the ship must fit the interior
-- or docking is refused; no overflow positions are generated.
function Game:freeBerths(st, e)
	local berths = st.def and st.def.berths
	if not berths or #berths == 0 then return {} end
	local taken = {}
	for _, o in ipairs(self.entities) do
		local ods = o ~= e and not o.dead and not o.removed and o.dockState
		if ods and ods.station == st and ods.berth then taken[ods.berth] = true end
		-- (caught on the runway for a berth: held for it from the catch)
		if ods and ods.station == st and ods.toBerth then taken[ods.toBerth.berth] = true end
		-- (and the one another ship is already flying in to: two inbound
		-- ships picked the same nearest berth and fought over its lane)
		local oap = o ~= e and not o.dead and not o.removed and not o.dockState and o.dockApproach
		if oap and oap.stop == st and oap.berth then taken[oap.berth] = true end
	end
	for _,rec in ipairs(self:stationRoster(st)) do
		local slot=rec.mooring and self:stationMoorings(st)[rec.mooring]
		if slot and slot.berth then taken[slot.berth]=true end
	end
	local x, y = st.body:getLocalPoint(e.body:getPosition())
	local list, distance = {}, {}
	for i, b in ipairs(berths) do
  if not taken[i] and self:mooringFits(st,i,e.hull.id,e) then
			list[#list + 1], distance[i] = i, (b.x - x)^2 + (b.y - y)^2
		end
	end
	table.sort(list, function(a, b) return distance[a] < distance[b] end)
	return list
end

-- The nearest free berth that fits (see Game:freeBerths), or nil.
function Game:freeBerth(st, e)
	return self:freeBerths(st, e)[1]
end

-- Berths are exterior anchors; a ship without one may only enter a dock
-- whose doorway passes its width. The hangar grid governs storage length.
function Game:fitsDock(e,d)
 local width=0
 for i=2,#e.hull.shape,2 do width=max(width,math.abs(e.hull.shape[i])) end
 return width+10<=d.hw
end

function Game:finishDocking(e, ds, st)
	ds.phase, ds.done, ds.t = "done", true, 0
	if e == self.player then
		self.state = "docked"
		self:playerDocked(st)
	else
		ds.stay = 30 + random() * 60
  if e.alifeAboard then
   -- aboard a cycler: docked until it's at the stop it gets off at; the
   -- record stays on its cycler leg (src/npc_cycler.lua)
   ds.departAt=e.alifeAboard.t1
   ds.stay=math.max(0,ds.departAt-self.universe.clock)
   events.emit("dock", e, st)
   return
  end
  if e.alifeRecord then
   e.alifeRecord.ship.armor=e.armor
   if not require('src.npc').beginDocked(e.alifeRecord,st.locationId,self.universe.clock,self.universe) then
    -- The ship is already inside the dock. Use the normal launch lane
    -- without completing the visit or doing station work.
    e.alifeRecord.untilTime,e.alifeRecord.nextDecisionAt=self.universe.clock,nil
    return
   end
   ds.departAt=e.alifeRecord.untilTime
   ds.stay=math.max(0,ds.departAt-self.universe.clock)
  end
	end
 if e.alifeRecord and e.alifeRecord.action and e.alifeRecord.action.kind=='dock' then
  require('src.npc_actions').complete({u=self.universe,game=self,r=e.alifeRecord,e=e,clock=self.universe.clock})
 end
	events.emit("dock", e, st)
end

-- One step of a docking ship: tractor it in, pull it inside (or over to a
-- berth), or wait.
function Game:updateDockedShip(e, dt)
 if e.dockState.station.sat then return require('src.satellites').updateDock(self,e,dt) end
 if e==self.player and e.dockState.done then self:updateRepairs(e.dockState.station) end
 local record=e.alifeRecord
 local ds=e.dockState
 local admitted=not record or NpcAccess.canStop(record,ds.station.locationId,self.universe)
 if admitted then require("src.npc_repair").online(self,e,dt) end
	local st, d = ds.station, ds.dock or ds.station.dock
	local b, sb = e.body, st.body
	local side = ds.side or 1
	-- Older saves can restore an approach whose controller was removed.
	-- Release ownership of the runway and resume flight from the saved pose.
	if not ds.done and ds.phase ~= "tractor" and ds.phase ~= "taxi" and ds.phase ~= "pull" then
		self:applyParking(e, nil)
		e.dockState, e.bayStation, e.dockApproach, e.aiNextPlan = nil, nil, nil, nil
		if e.alifeRecord then e.alifeRecord.state, e.alifeRecord.docking = "travel", nil end
		b:setActive(true)
		b:setLinearVelocity(sb:getLinearVelocityFromWorldPoint(b:getPosition()))
		b:setAngularVelocity(sb:getAngularVelocity())
		return
	end
	ds.t = ds.t + dt

	if ds.phase == "tractor" then
		local lane = ds.mooring and berthLane(ds.mooring, e.hull) or d
		local reach, width = tractorSize(lane)
		local x, y = b:getPosition()
		local lx, ly = dockLocal(st, side, x, y, lane)
		local target = ds.mooring and 0 or d.x2 + e.halfLength + 40
		local function release()
			self:applyParking(e, nil)
			e.dockState, e.bayStation, e.dockApproach, e.dockCooldown = nil, nil, nil, 3
			e.aiNextPlan = nil
			if e == self.player then self:toast("TRACTOR LOST", 1.4) end
		end
		-- Thrust and steering stay live for the player. NPC pilots commit to
		-- the beam; a blocked lane can still be released by the station.
		if (e == self.player and (lx > lane.x2 + reach*1.2 or math.abs(ly) > width*1.2))
			or not admitted or (e ~= self.player and ds.t > 35) then
			release()
			return
		end
		if (ds.checkAt or 0) <= self.time then
			ds.blocked = not self:tractorPathClear(e, st, side, lane, lx, target)
			ds.checkAt = self.time + .2
		end
		local gap = lx - target
		local inward = max(-260, min(200, -gap * 1.4))
		if ds.blocked or math.abs(ly) > lane.hw * .38 then inward = max(0, inward) end
		local wx, wy = dockVector(st, side, inward, max(-360, min(360, -ly*1.5)), lane)
		local svx, svy = sb:getLinearVelocityFromWorldPoint(x, y)
		local gx, gy
		if st.city then gx, gy = self:surfacePullAt(x, y) end
		local heading = dockAngle(st, side, lane) + (ds.mooring and 0 or pi)
		require("src.beam").hold(self, e, { station = true, t = ds.t,
			near = 1 - max(0, min(1, gap / reach)), fvx = svx, fvy = svy, wx = wx, wy = wy,
			nose = heading, spin = sb:getAngularVelocity(), gx = gx, gy = gy, dt = dt })

		if not ds.blocked and math.abs(gap) < 30 and math.abs(ly) < lane.hw * .28
			and relativeDockSpeed2(e, st) < 65^2 then
			if ds.mooring then
				-- The pad clamps only once the active body has reached it.
				ds.phase, ds.t, ds.dur = "taxi", 0, 1.5
				ds.lx, ds.ly = sb:getLocalPoint(x, y)
				ds.la = b:getAngle() - sb:getAngle()
			else
				local to = ds.toBerth
				if to and self:mooringFits(st, to.berth, e.hull.id, e) then
					-- on along the station to the berth it was caught for
					ds.toBerth = nil
					ds.berth, ds.mooring = to.berth, to.pose
					ds.lx, ds.ly = sb:getLocalPoint(x, y)
					ds.la = b:getAngle() - sb:getAngle()
					local bd = to.pose
					ds.phase, ds.t = "taxi", 0
					ds.dur = max(1.5, min(8, sqrt((bd.x - ds.lx) ^ 2 + (bd.y - ds.ly) ^ 2) / 220))
					b:setActive(false)
					return
				end
				-- A tractor state from an old save may not have a reserved bay.
				e.bay = e.bay or (self:fitsDock(e,d) and self:hangarFit(st,e.hull.id,e))
				if not e.bay then
					release()
					if e == self.player then self:toast("NO SUITABLE FREE BERTH", 2) end
					return
				end
				ds.phase, ds.t, ds.lx, ds.ly, ds.la = "pull", 0, lx, ly, b:getAngle()-heading
			end
			b:setActive(false)
		end
		return
	end

	if ds.phase == "taxi" then
		local bd = ds.mooring or st.def.berths[ds.berth]
		local f = min(1, ds.t / ds.dur)
		f = f * f * (3 - 2 * f)
		local ba = math.rad(bd.heading)
		b:setPosition(sb:getWorldPoint(ds.lx + (bd.x - ds.lx) * f, ds.ly + (bd.y - ds.ly) * f))
		b:setAngle(sb:getAngle() + ds.la + wrapAngle(ba - ds.la) * f)
		b:setLinearVelocity(0, 0)
		b:setAngularVelocity(0)
		if f >= 1 then self:finishDocking(e, ds, st) end
		return
	end

	if ds.phase == "pull" then
		local f = min(1, ds.t / PULL_TIME)
		f = f * f * (3 - 2 * f)
		local tx = (d.x1 + d.x2) / 2
		local da = wrapAngle(pi - ds.la)
		b:setPosition(dockWorld(st, side, ds.lx + (tx - ds.lx) * f, ds.ly * (1 - f), d))
		b:setAngle(dockAngle(st, side, d) + ds.la + da * f)
		b:setLinearVelocity(0, 0)
		b:setAngularVelocity(0)
		if f >= 1 then self:finishDocking(e, ds, st) end
		return
	end

	-- docked: ride along, parked on a berth or inside
	if ds.berth or ds.mooring then
		local bd = ds.mooring or st.def.berths[ds.berth]
		b:setPosition(sb:getWorldPoint(bd.x, bd.y))
		b:setAngle(sb:getAngle() + math.rad(bd.heading))
	else
		b:setPosition(dockWorld(st, side, (d.x1 + d.x2) / 2, 0, d))
	end
	-- Hold departure while the launch point is occupied; checked before the
	-- trader's departure planning so that only runs when it can actually leave.
	-- Persistent ships share the record's clocks with offline simulation.
	local record=e.alifeRecord
	local ready=ds.resumeDeparture or record and self.universe.clock>=require('src.npc').readyAt(record)
	 or not record and ds.stay and ds.t>=ds.stay
	if ready then
		local blocker = self:launchBlocker(e)
		if not blocker then
			if ds.resumeDeparture and record then
				ALife.start(record, self.universe.clock, ds.resumeDeparture)
				self:undockShip(e)
			elseif not e.alifeId or self:traderCanDepart(e,ds.station) then
				self:undockShip(e)
			end
		else
			self:clearRunway(e, blocker)
		end
	end
end

-- Launch a docked ship back out of the door.
-- Where an undocking ship appears, and how it leaves.
local function launchPose(e)
	local ds = e.dockState
	local st, d = ds.station, ds.dock or ds.station.dock
	local sb = st.body
	local side = ds.side or 1
	local bd = ds.mooring or ds.berth and st.def.berths[ds.berth]
	if bd then
		-- off the berth, nose first, gently
		local wx, wy = sb:getWorldPoint(bd.x, bd.y)
		local wa = sb:getAngle() + math.rad(bd.heading or 0)
		return wx, wy, wa, cos(wa), sin(wa), 140, bd
	end
	local wx, wy = dockWorld(st, side, d.x2 + e.halfLength + 60, 0, d)
	local ox, oy = dockVector(st, side, 1, 0, d)
	return wx, wy, dockAngle(st, side, d), ox, oy, 260, nil
end

-- Test the full departure lane in its moving frame. The round footprint
-- also covers a long ship's tail while it turns after launch.
local function laneDistance2(x, y, wx, wy, ox, oy, length)
	local dx, dy = x - wx, y - wy
	local along = max(0, min(length, dx*ox + dy*oy))
	return (dx - along*ox)^2 + (dy - along*oy)^2
end

local function laneBlocker(game, e, wx, wy, ox, oy, length, wrecksOnly)
	for _, o in ipairs(game.entities) do
		if o ~= e and (o.kind == "husk" or o.kind == "satellite" or not wrecksOnly and o.kind == "ship")
			and not o.dead and not o.removed and o.body and o.body:isActive() then
			local x, y = o.body:getPosition()
			local r = (e.halfLength or 50) + (o.halfLength or 50) + T.launchClearance
			if laneDistance2(x, y, wx, wy, ox, oy, length) < r*r then return o end
		end
	end
end

function Game:launchBlocker(e)
	local ds = e.dockState
	if not ds then return nil end
	local wx, wy, _, ox, oy = launchPose(e)
	return laneBlocker(self, e, wx, wy, ox, oy, (ds.dock or ds.station.dock).runway)
end

function Game:clearArrivalDebris(e, st, approach)
	if approach.berth or (e.debrisCheckAt or 0) > self.time then return end
	e.debrisCheckAt = self.time + .5
	local d, side = approach.dock, approach.side
	local wx, wy = dockWorld(st, side, d.x2, 0, d)
	local ox, oy = dockVector(st, side, 1, 0, d)
	local wreck = laneBlocker(self, e, wx, wy, ox, oy, d.runway * 1.15, true)
	if wreck then self:clearDebris(st, wreck) end
end

function Game:clearDebris(st, husk)
	if husk.dead or husk.removed or husk.debrisClear or (husk.debrisRetryAt or 0) > self.time then return end
	husk.debrisClear = { station = st, t = 0 }
end

-- Pick a clear corridor to a point outside the hull and away from the
-- runway axes. Check the route again while towing as the scene moves.
local function findDebrisDestination(game, wreck, c, x, y, radius)
	local st, sb = c.station, c.station.body
	local sx, sy = sb:getPosition()
	local dx, dy = x - sx, y - sy
	local bearing = math.atan2(dy, dx)
	local reach = max(sqrt(dx*dx + dy*dy) + 150, AI.hullRadius(st) + radius + 200)
	local Nav = require("src.local_navigation")
	for _, turn in ipairs({0, .25, -.25, .5, -.5, .85, -.85, 1.2, -1.2}) do
		local a = bearing + turn
		local gx, gy = sx + cos(a)*reach, sy + sin(a)*reach
		local offRunway = true
		for _, dock in ipairs(st.docks or {st.dock}) do
			local lx, ly = dockLocal(st, 1, gx, gy, dock)
			if (lx >= dock.x2 or dock.both and lx <= -dock.x2) and math.abs(ly) < dock.hw + radius + 120 then
				offRunway = false
				break
			end
		end
		if offRunway and c.leaving and c.leaving.dockState and c.leaving.dockState.station == st then
			local wx, wy, _, ox, oy = launchPose(c.leaving)
			local d = c.leaving.dockState.dock or st.dock
			offRunway = laneDistance2(gx, gy, wx, wy, ox, oy, d.runway)
				> (radius + c.leaving.halfLength + T.launchClearance)^2
		end
		if offRunway and Nav.towClear(game, wreck, x, y, gx, gy, radius, st) then
			return sb:getLocalPoint(gx, gy)
		end
	end
end

function Game:updateDebrisClear(dt)
	local Nav = require("src.local_navigation")
	for _, o in ipairs(self.entities) do
		local c = o.debrisClear
		if c then
			local st, b = c.station, o.body
			c.t = c.t + dt
			if o.dead or o.removed or not b or b:isDestroyed() or st.removed or not st.body or st.body:isDestroyed() then
				o.debrisClear = nil
			elseif c.t > 30 then
				o.debrisClear, o.debrisRetryAt = nil, self.time + 1
			else
				local sb = st.body
				local x, y = b:getPosition()
				local radius = max(o.halfLength or 50, o.hull.radius) + 12
				if (c.checkAt or 0) <= self.time then
					local gx, gy
					if c.x then gx, gy = sb:getWorldPoint(c.x, c.y) end
					if not gx or not Nav.towClear(self, o, x, y, gx, gy, radius, st) then
						c.x, c.y = findDebrisDestination(self, o, c, x, y, radius)
					end
					c.checkAt = self.time + .5
				end
				if c.x then
					local gx, gy = sb:getWorldPoint(c.x, c.y)
					local dx, dy = gx-x, gy-y
					local gap = sqrt(dx*dx + dy*dy)
					if gap < 25 then
						o.debrisClear = nil
					else
						local fx, fy = sb:getLinearVelocityFromWorldPoint(x, y)
						local vx, vy = b:getLinearVelocity()
						local speed = min(160, gap)
						local k = min(1, dt*2)
						b:setLinearVelocity(vx + (fx + dx/gap*speed - vx)*k, vy + (fy + dy/gap*speed - vy)*k)
						b:setAngularVelocity(b:getAngularVelocity() * (1 - k))
					end
				else
					-- No safe route right now. Traffic can request another attempt.
					o.debrisClear, o.debrisRetryAt = nil, self.time + 1
				end
			end
		end
	end
end

function Game:clearRunway(e, o)
	if not o or o.dockState or o.runwayPush or o.dockExit then return end
	local ds = e.dockState
	if o.kind == "husk" or o.kind == "satellite" then
		self:clearDebris(ds.station, o)
		if o.debrisClear and o.debrisClear.station == ds.station and o.debrisClear.leaving ~= e then
			o.debrisClear.leaving, o.debrisClear.x, o.debrisClear.checkAt = e, nil, nil
		end
		return
	end
	local wx, wy, _, ox, oy = launchPose(e)
	o.runwayPush = { x = wx, y = wy, ox = ox, oy = oy, t = 0, leaving = e,
		length = (ds.dock or ds.station.dock).runway,
		r = (e.halfLength or 50) + (o.halfLength or 50) + T.launchClearance }
	if o == self.player then self:toast("STATION TRACTOR: CLEARING THE RUNWAY", 1.6) end
end
Game.runwayPushSpeed, Game.runwayPushTime = 160, 8
function Game:updateRunwayPush(dt)
	for _, o in ipairs(self.entities) do
		local p = o.runwayPush
		if p then
			local b = o.body
			local x, y
			if b and not o.dead and not o.removed and not b:isDestroyed() then x, y = b:getPosition() end
			-- the launch point rides with the station while the ship waits
			local le = p.leaving
			local sb = le and le.dockState and le.dockState.station and le.dockState.station.body
			if sb then p.x, p.y, _, p.ox, p.oy = launchPose(le) end
			local d2 = x and laneDistance2(x, y, p.x, p.y, p.ox, p.oy, p.length)
			p.t = p.t + dt
			if not sb or not x or o.dockState or p.t > Game.runwayPushTime or d2 > (p.r + 60) ^ 2 then
				o.runwayPush = nil
			else
				-- sideways off the runway, the side it's already on, and a
				-- little outward along it
				local nx, ny = -p.oy, p.ox
				local s = (x - p.x) * nx + (y - p.y) * ny >= 0 and 1 or -1
				-- A ship lying against the hull beside the door (a stranded
				-- one drifts there) was pushed sideways into the hull for
				-- ever, and the ship waiting to launch waited with it. Against
				-- the station, the beam pushes it out along the runway instead.
				local side, out = Game.runwayPushSpeed, 40
				if sb and o.body:isTouching(sb) then side, out = 0, Game.runwayPushSpeed end
				local vx, vy = b:getLinearVelocity()
				-- relative to the station (its runway moves with it)
				local fx, fy = 0, 0
				if sb then fx, fy = sb:getLinearVelocityFromWorldPoint(p.x, p.y) end
				local tx = fx + nx * s * side + p.ox * out
				local ty = fy + ny * s * side + p.oy * out
				local k = math.min(1, dt * 3)
				b:setLinearVelocity(vx + (tx - vx) * k, vy + (ty - vy) * k)
			end
		end
	end
end

function Game:undockShip(e)
	local ds = e.dockState
	if not ds or not ds.done then return end
 if e==self.player then e.repairOrder=nil end
	local st, d = ds.station, ds.dock or ds.station.dock
	local sb = st.body
	local side = ds.side or 1
	local wx, wy, wa, ox, oy, speed, bd = launchPose(e)
	local svx, svy = sb:getLinearVelocityFromWorldPoint(wx, wy)
	e.body:setPosition(wx, wy)
	e.body:setAngle(wa)
	e.body:setActive(true)
	e.body:setLinearVelocity(svx + ox * speed, svy + oy * speed)
	e.body:setAngularVelocity(sb:getAngularVelocity())
	e.dockState = nil
	e.bay,e.mooring,e.parkingMooring,e.bayStation=nil,nil,nil,nil
	e.dockCooldown = 4
	if st.city and not bd then
		e.dockExit = { station = st, dock = d, side = side, t = 0 }
	end
	-- (an NPC leaving a berth inside a bay flies out the way it came in: src/ai.lua)
	e.bayExit = bd and e.alifeId and st or nil
	if e.route then e.routeIndex = (e.routeIndex or 1) % #e.route + 1 end
	if e.alifeId then self:traderUndocked(e, st) end
	events.emit("undock", e, st)
end

-- Cloud-city departure: keep the ship supported and guide it outward
-- along the runway, then release once clear. Flight controls remain live.
local function updateDockExit(self, e, dt)
	local assist = e and e.dockExit
	if not assist then return end
	local st, d, side = assist.station, assist.dock, assist.side
	assist.t = assist.t + dt
	-- An NPC let go deep in the clouds is handed on to the climb assist
	-- (Game:cloudClimbing): a slow hauler can't outpull the cloud tops on
	-- its own engines, and sank, burning, until it died.
	local function release()
		e.dockExit = nil
		if not e.isPlayer and not e.dead then e.cloudClimb = self.time + T.cloudClimbTime end
	end
	if e.dead or st.removed or assist.t > (e.isPlayer and 10 or 22) then release(); return end
	local b = e.body
	local x, y = b:getPosition()
	local lx, ly = dockLocal(st, side, x, y, d)
	local clearance=e.isPlayer and d.runway or max(d.runway,st.radius)
	if lx > d.x2 + clearance + e.halfLength + 120 or lx < d.x2 or math.abs(ly) > d.hw * 2 then
		release(); e.dockCooldown = 2
		return
	end
	e.dockCooldown = max(e.dockCooldown or 0, 0.5)
	local wx, wy = dockVector(st, side, 260, -ly * 0.8, d)
	local svx, svy = st.body:getLinearVelocityFromWorldPoint(x, y)
	local vx, vy = b:getLinearVelocity()
	local ax, ay = (svx + wx - vx) * 2.2, (svy + wy - vy) * 2.2
	local a = sqrt(ax * ax + ay * ay)
	if a > T.beamGrip then ax, ay = ax / a * T.beamGrip, ay / a * T.beamGrip end
	local gx, gy = self:surfacePullAt(x, y)
	b:applyForce((ax - gx) * b:getMass(), (ay - gy) * b:getMass())
end

function Game:updateDockExits(dt)
 for _,e in ipairs(self.entities) do if e.dockExit then updateDockExit(self,e,dt) end end
end

-- The player's launch button on the station screen.
function Game:undock()
	local p = self.player
	if not p or not p.dockState or not p.dockState.done then return end
	local missing = Ship.launchProblem(p)
	if missing then self:toast(("CAN'T LAUNCH: %s"):format(missing:upper()), 1.6) return end
	if p.dockState.station.sat then
		require("src.satellites").undock(self, p)
		self.state = "playing"
		self:toast("LAUNCHED", 1)
		return
	end
	local blocker = self:launchBlocker(p)
	if blocker then
		-- (one on its way in to dock waits; anything else is pushed clear)
		if blocker.dockState then self:toast("CAN'T LAUNCH: TRAFFIC ON THE RUNWAY", 1.6)
		else self:clearRunway(p, blocker); self:toast("CLEARING THE RUNWAY: LAUNCH AGAIN IN A MOMENT", 1.6) end
		return
	end
	self:undockShip(p)
	self.state = "playing"
	self:toast("LAUNCHED", 1)
end


function G.install(target)
	for k, v in pairs(Game) do target[k] = v end
end

return G
