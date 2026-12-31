--[[
	The navigation layer of a system space (docs/world/space-nav.md).

	Rock in a planet's space is laid from known fields (T.systemSpace: the
	bands, their shape and halo round each map, the loose debris, and the
	corridors kept clear), so how much rock there is anywhere can be worked
	out without laying a single rock: the terrain (SN.terrain). Online and
	offline read the same numbers.

	Over it is one mesh per space (SN.mesh): a lattice of nodes covering the
	whole space, the places things happen (each map's edge, the buoys, the
	cyclers' lane feet), and edges between them that carry the terrain they
	cross. Nodes don't have to be clear: an edge through the thick of a belt
	is slow, not forbidden. How slow depends on the ship (a profile, from
	its handling: src/rock_pace.lua's safe speed), so one mesh weighs
	differently for a nimble miner and a heavy freighter.

	Routes between places are searched once per profile and kept (SN.route);
	a job anywhere (a rock, a wreck) is joined to the mesh for its own short
	search (SN.path). Everything is in the space's wheel frame (laid out at
	clock 0; SN.toSpace and SN.toWheel turn it), so the mesh never has to be
	rebuilt as the moons go round.

	Plain Lua with no LÖVE calls, so the route worker thread and the
	headless tools can use it too.
]]

local T = require("src.tuning")
local Fields = require("src.fields")

local SN = {}
local sqrt, floor, min, max, abs, huge = math.sqrt, math.floor, math.min, math.max, math.abs, math.huge
local cos, sin, pi = math.cos, math.sin, math.pi

-- Wheel frame <-> the space as it is at this clock.
function SN.toSpace(planet, x, y, clock)
	local sx, sy = Fields.systemPoint(x, y, clock, planet)
	return sx, sy
end
function SN.toWheel(planet, x, y, clock)
	local a = -Fields.systemTurn(clock, planet)
	local c, s = cos(a), sin(a)
	return x * c - y * s, x * s + y * c
end

-- The mean area of a rock whose radius is a + u^k (b - a), u uniform:
-- what one rock of a band adds to the cover, on average.
local function meanArea(a, b, k)
	-- E[r^2] = a^2 + 2a(b-a)E[u^k] + (b-a)^2 E[u^2k], E[u^n] = 1/(n+1)
	local d = b - a
	return pi * (a * a + 2 * a * d / (k + 1) + d * d / (2 * k + 1))
end

-- What one piece of debris of a map's mix adds to the cover, on average
-- (Game:debrisSize's sizes for each kind).
local function mixArea(mix)
	local total, a = 0, 0
	for kind, w in pairs(mix or { rock = 1 }) do
		total = total + w
		a = a + w * (kind == "junk" and meanArea(16, 146, 2.5)
			or kind == "sat" and 0.15 * meanArea(60, 120, 1) + 0.85 * meanArea(20, 55, 1)
			or meanArea(28, 128, 2))
	end
	return total > 0 and a / total or meanArea(28, 128, 2)
end

-- Split a band's pieces at T.rockPaceBigRock: the mean area the small ones
-- add to the cover per piece laid, and the share that are boulders to steer
-- round. big: { chance, smallest, largest } (radii uniform between).
local function splitBig(small, big)
	if not big then return small, 0 end
	local lo = min(big[3], max(big[2], T.rockPaceBigRock))
	local span = max(1, big[3] - big[2])
	local under = (lo - big[2]) / span
	return small * (1 - big[1]) + big[1] * under * meanArea(big[2], lo, 1), big[1] * (1 - under)
end

-- The rock a map built into the planet's lays of its own (its belt or
-- rings, and the loose rock past its station track: Fields planetField's
-- build), by distance from its body, so the mesh weighs the way through
-- Saturn's rings as it does the belt outside. Nil for a map that lays none.
local function ownRock(F)
	if not F.rockBands then return end
	local rock = { bands = {} }
	for _, band in ipairs(F.rockBands) do
		local area, boulder
		if band.size then
			-- (a gas giant's rings: small ice, now and then a bigger chunk)
			area, boulder = splitBig(meanArea(10, 70, 3), band.big and band.big > 0 and { band.big, 60, 120 } or nil)
		else
			area, boulder = splitBig(mixArea(band[4]), band.boulders)
		end
		if band[3] > 0 then rock.bands[#rock.bands + 1] = { band[1], band[2], band[3], area = area, boulder = boulder } end
	end
	local L = F.looseRock
	if L and L[3] > 0 and L[2] > L[1] then
		-- (Game:spawnAsteroids lays them evenly by distance, not by area:
		-- thinner further out)
		rock.loose = { from = L[1], to = L[2], n = L[3], area = mixArea(F.mix) }
	end
	return rock
end
local function ownCover(rock, d)
	local cover, boulders = 0, 0
	for _, band in ipairs(rock.bands) do
		if d >= band[1] and d < band[2] then
			cover = cover + band[3] * band.area / 1e6
			boulders = boulders + band[3] * band.boulder
		end
	end
	local L = rock.loose
	if L and d >= L.from and d < L.to then
		cover = cover + L.n / (2 * pi * d * (L.to - L.from)) * L.area
	end
	return cover, boulders
end
SN.ownRock, SN.ownCover = ownRock, ownCover

-- The terrain's fixed parts for one space, worked out once for the
-- hideouts open now. (Kept by that set: a cache filled by a ship's rock
-- check before a hideout opened was otherwise used to build the next
-- mesh, which then missed the new hideout.)
local fixed = {}
local versionOf
local function fieldsOf(planet)
	local version = versionOf(planet)
	local f = fixed[planet]
	if f and f.version == version then return f end
	local sys = T.systemSpace[planet]
	f = { bodies = {}, lanes = {}, bands = {}, solids = {} }
	for _, id in ipairs(Fields.systemBodies(planet, true)) do
		local x, y = Fields.bodyCenter(id, 0)
		-- (hideouts and moons ride the wheel: at clock 0 is the wheel frame)
		if not sys.still then x, y = SN.toWheel(planet, x, y, 0) end
		local F = Fields[id]
		-- A map built into this planet's (T.mergedPlanetSpace,
		-- T.mergedMoons) is open to the mesh too: only
		-- the body itself and its pull band (block) keep the mesh out. Its
		-- rock is still its own business (the terrain reads none there).
		-- the whale, as the circle it turns in
		if F.whale then
			for _, b in ipairs(require("data.whale.shape").blocks) do
				f.solids[#f.solids + 1] = { x = x + F.whale.x + b[1], y = y + F.whale.y + b[2], r = b[3] + T.navSolidClear, id = "whale" }
			end
		end
		local block = F.radius
		if (Fields.merged(id) or Fields.mergedMoon(id)) then
			local R = F.planetR or 0
			block = R > 0 and R + min(T.surfacePullRange, R * 0.5) + T.navPullClear or 0
		end
		local open = block < F.radius
		f.bodies[#f.bodies + 1] = { id = id, x = x, y = y, r = F.radius, block = block, core = open and (F.planetR or 0) > 0 and F.planetR or nil, open = open, rock = open and ownRock(F) or nil }
	end
	-- the corridors kept clear (src/system_space.lua's corridors)
	for _, l in ipairs(Fields.spaceLinks(planet)) do
		local ax, ay, bx, by, len = Fields.spaceEnds(l[1], l[2], 0)
		f.lanes[#f.lanes + 1] = { ax = ax, ay = ay, dx = bx - ax, dy = by - ay, l2 = len * len, pad = T.spaceCorridor }
	end
	local reach = 0
	for _, l in ipairs(require("src.cyclers").lanes(planet)) do reach = max(reach, abs(l.apexY)) end
	if reach > 0 then
		for _, side in ipairs({ 1, -1 }) do
			local dy = side * reach
			f.lanes[#f.lanes + 1] = { ax = 0, ay = 0, dx = 0, dy = dy, l2 = dy * dy, pad = T.spaceCorridor * 1.5 }
		end
	end
	-- loose debris all over (Game:buildSystemSpace): rocks per million px²
	-- and the cover each adds
	f.debris = T.spaceDebris / 100
	f.debrisArea = meanArea(30, 180, 2)
	for _, band in ipairs(sys.ring or {}) do
		local small = band.size and meanArea(band.size[1], band.size[2], 2) or meanArea(10, 70, 3)
		local big = band.big
		-- a boulder big enough to steer round (src/rock_pace.lua leaves
		-- those out of the cover) counts apart: boulders per rock laid;
		-- the smaller boulders count in the cover like the rest
		local area, boulder = splitBig(small, big)
		f.bands[#f.bands + 1] = { band = band, area = area, boulder = boulder }
	end
	f.version = version
	fixed[planet] = f
	return f
end
function SN.forget(planet) fixed[planet] = nil end

local function onLane(f, x, y)
	for _, c in ipairs(f.lanes) do
		local t = min(1, max(0, ((x - c.ax) * c.dx + (y - c.ay) * c.dy) / c.l2))
		local ex, ey = c.ax + c.dx * t - x, c.ay + c.dy * t - y
		if ex * ex + ey * ey < c.pad * c.pad then return true end
	end
	return false
end

-- The rock at (x, y) in the wheel frame: its cover (the share of the area
-- small rock takes up, as src/rock_pace.lua measures it), boulders per
-- million px² (rock big enough to steer round), and the bubble it's in, if
-- any. A map of its own is a hole the mesh goes round, and reads no rock;
-- a map built into the planet's (open to the mesh) reads the rock it lays
-- (its belt or rings), so offline legs through it take as long as live
-- ones slowed by the real rock.
function SN.terrain(planet, x, y)
	local f = fieldsOf(planet)
	-- (the planet's moons and outposts first, then the planet: where a
	-- moon's map overlaps the planet's, the moon's region holds the point,
	-- as Game:areaAt has it)
	local bodies = f.bodies
	for k = 2, #bodies + 1 do
		local b = bodies[k] or bodies[1]
		local d2 = (x - b.x) ^ 2 + (y - b.y) ^ 2
		if d2 < b.r * b.r then
			if not b.rock then return 0, 0, b.id end
			local cover, boulders = ownCover(b.rock, sqrt(d2))
			return cover, boulders, b.id
		end
	end
	if onLane(f, x, y) then return 0, 0 end
	local near = false
	for _, b in ipairs(f.bodies) do
		if (x - b.x) ^ 2 + (y - b.y) ^ 2 < (b.r + 4000) ^ 2 then near = true break end
	end
	local cover = near and 0 or f.debris * f.debrisArea / 1e6
	local boulders = 0
	local d = sqrt(x * x + y * y)
	for _, B in ipairs(f.bands) do
		local band = B.band
		local rr = band.across and abs(y) or d
		if rr >= band[1] and rr < band[2] then
			local share = Fields.ringShape(band, rr)
			for _, b in ipairs(f.bodies) do
				local d2 = (x - b.x) ^ 2 + (y - b.y) ^ 2
				if d2 < (b.r + T.navBodyRockClear) ^ 2 then share = 0 break end
				if band.across and d2 < (b.r + T.beltHalo) ^ 2 then
					local t = (sqrt(d2) - b.r) / T.beltHalo
					share = min(share, share * (0.5 + 0.5 * t))
				end
			end
			local n = band.rock * share
			cover = cover + n * B.area / 1e6
			boulders = boulders + n * B.boulder
		end
	end
	return cover, boulders
end

-- A ship's way of weighing the mesh: its handling (for the safe speed in
-- rock), its cruise, and how much it minds the chance of meeting a boulder
-- (seconds of detour it would trade for one fewer in its way).
-- (Keyed by how the ship handles, not only its hull: two of one hull
-- fitted with other thrusters weigh the rock differently.)
function SN.profile(ship, cruise, caution)
	cruise = floor((cruise or T.traderCruise) / 50 + 0.5) * 50
	caution = caution or T.navCaution
	local hull = ship and ship.hull or "?"
	local brake = ship and require("src.rock_pace").handling(ship) or 0
	-- (handling to the nearest T.navProfileBrakeStep: fits that brake
	-- about alike share their searches and edge costs, B-095)
	local step = T.navProfileBrakeStep
	brake = floor(brake / step + 0.5) * step
	return { key = hull .. ":" .. brake .. ":" .. cruise .. ":" .. caution, ship = ship, cruise = cruise, caution = caution }
end

-- How long a profile takes over an edge, with its risk folded in as time.
local RP
local function edgeCost(e, p)
	local c = e.cost[p.key]
	if c then return c end
	RP = RP or require("src.rock_pace")
	local n, t = #e.cover, 0
	local piece = e.len / n
	for i = 1, n do
		t = t + piece / min(p.cruise, RP.safeSpeed(p.ship, e.cover[i]))
	end
	-- the boulders the ship's swept path is likely to meet, each worth its
	-- caution in seconds
	local width = 2 * (T.rockPaceRockR + (p.ship and p.ship.radius or 60)) + 600
	c = t + e.boulders * e.len * width / 1e6 * p.caution
	e.cost[p.key] = c
	-- (the flying time alone, kept beside the cost: B-094)
	e.cost[p.key .. "|t"] = t
	return c
end
SN.edgeCost = edgeCost

-- How long a profile really takes to fly an edge: its cost without the
-- caution. The caution's seconds choose the route (a careful ship goes
-- round the boulders), but no ship spends them, so a record timed by the
-- cost got in long after its woken twin (B-094).
local function edgeTime(e, p)
	local t = e.cost[p.key .. "|t"]
	if t then return t end
	edgeCost(e, p)
	return e.cost[p.key .. "|t"]
end
SN.edgeTime = edgeTime

-- A segment passes through a bubble (other than the one it starts or ends at)?
local function crossesBubble(f, ax, ay, bx, by, pad)
	local dx, dy = bx - ax, by - ay
	local l2 = max(1, dx * dx + dy * dy)
	for _, b in ipairs(f.bodies) do
		local t = min(1, max(0, ((b.x - ax) * dx + (b.y - ay) * dy) / l2))
		local cx, cy = ax + dx * t - b.x, ay + dy * t - b.y
		local r = b.block
		-- (a place inside a body's pull band, such as Ceres's drill: the way
		-- in or out of the band is open, only the body itself is shut)
		if b.core and r > 0 then
			local r2 = r * r
			if (ax - b.x) ^ 2 + (ay - b.y) ^ 2 < r2 or (bx - b.x) ^ 2 + (by - b.y) ^ 2 < r2 then r = b.core + T.navPullClear end
		end
		if r > 0 and cx * cx + cy * cy < (r + (b.open and 0 or pad)) ^ 2 then return b.id end
	end
	for _, b in ipairs(f.solids) do
		local t = min(1, max(0, ((b.x - ax) * dx + (b.y - ay) * dy) / l2))
		if (ax + dx * t - b.x) ^ 2 + (ay + dy * t - b.y) ^ 2 < b.r * b.r then
			-- (a ship already up against it can always leave)
			local r2 = b.r * b.r
			if (ax - b.x) ^ 2 + (ay - b.y) ^ 2 >= r2 and (bx - b.x) ^ 2 + (by - b.y) ^ 2 >= r2 or l2 <= 1 then return b.id end
		end
	end
end

-- The mesh of one space. Built lazily, kept per planet and the hideouts
-- open at the time (they come and go: Fields.setHideouts).
local meshes = {}
-- (kept until the hideouts change, Fields.hideoutsVersion: every terrain
-- sample asks, and building the string each time was a good part of a
-- cycler plan's cost, B-095)
local versions, versionsAt = {}, nil
function versionOf(planet)
	if versionsAt ~= Fields.hideoutsVersion then versions, versionsAt = {}, Fields.hideoutsVersion end
	local v = versions[planet]
	if v then return v end
	v = table.concat(Fields.hideoutsOf(planet), ",")
	versions[planet] = v
	return v
end

-- A rebuild after a hideout opens or closes is spread over sim steps
-- (B-095): the build counts its work (terrain samples) and, run as a job
-- by SN.step, pauses every T.navRebuildSlice of them. In between the old
-- mesh serves; legs already under way keep their own route anyway
-- (t.navLeg, r.navWay). A first build, with no old mesh to serve, runs
-- whole as before. The slice is counted in work, not wall time, so a run
-- comes out the same on any machine.
local rebuilding = {}
local building
local function work(n)
	local job = building
	if not job then return end
	job.done = job.done + n
	if job.done >= T.navRebuildSlice then
		job.done = 0
		coroutine.yield()
	end
end

local build
function SN.mesh(planet)
	local sys = T.systemSpace[planet]
	if not sys then return nil end
	local version = versionOf(planet)
	local m = meshes[planet]
	if m and m.version == version then
		rebuilding[planet] = nil
		return m
	end
	if m and T.navRebuildSlice > 0 then
		local job = rebuilding[planet]
		if not (job and job.version == version) then
			rebuilding[planet] = { version = version, done = 0, co = coroutine.create(function() return build(planet, version) end) }
		end
		return m
	end
	rebuilding[planet] = nil
	m = build(planet, version)
	meshes[planet] = m
	return m
end

-- Each sim step (Game:step): a slice of every rebuild under way. A rebuild
-- that finished takes the old mesh's place; one whose hideouts changed
-- again under it starts over at the next SN.mesh.
SN.steps = 0
function SN.step(u)
	SN.steps = SN.steps + 1
	-- (when this universe came to be stepped: legs begun before then are
	-- a save's, src/space_flight.lua SF.wayOf)
	if u and u ~= SN.universe then SN.universe, SN.since = u, u.clock end
	for planet, job in pairs(rebuilding) do
		if job.version ~= versionOf(planet) then
			rebuilding[planet] = nil
		else
			building = job
			local ok, m = coroutine.resume(job.co)
			building = nil
			if not ok then
				rebuilding[planet] = nil
				error(m)
			elseif coroutine.status(job.co) == "dead" then
				rebuilding[planet] = nil
				meshes[planet] = m
			end
		end
	end
end

-- A rebuild under way, finished now (a test, or anything that must see
-- the new hideouts at once).
function SN.finish(planet)
	local job = rebuilding[planet]
	if not job then return SN.mesh(planet) end
	rebuilding[planet] = nil
	if job.version ~= versionOf(planet) then meshes[planet] = nil; return SN.mesh(planet) end
	while coroutine.status(job.co) ~= "dead" do
		building = job
		local ok, m = coroutine.resume(job.co)
		building = nil
		if not ok then error(m) end
		if coroutine.status(job.co) == "dead" then meshes[planet] = m end
	end
	return meshes[planet]
end
SN.versionOf = versionOf
function SN.rebuilding(planet) return rebuilding[planet] ~= nil end

function build(planet, version)
	local sys = T.systemSpace[planet]
	local f = fieldsOf(planet)
	local R = sys.radius
	local S = max(T.navSpacingMin, min(T.navSpacingMax, R / T.navCells))
	local m = { planet = planet, version = version, spacing = S, nodes = {}, places = {}, grid = {}, routes = {} }
	local nodes = m.nodes
	local function add(x, y, kind, place)
		local n = { i = #nodes + 1, x = x, y = y, kind = kind, place = place, edges = {} }
		n.cover, n.boulders, n.inside = SN.terrain(planet, x, y)
		work(1)
		nodes[n.i] = n
		local gx, gy = floor(x / S), floor(y / S)
		local key = gx .. ":" .. gy
		local cell = m.grid[key]
		if not cell then cell = {}; m.grid[key] = cell end
		cell[#cell + 1] = n
		if place then
			local list = m.places[place]
			if not list then list = {}; m.places[place] = list end
			list[#list + 1] = n
		end
		return n
	end
	local samples = T.navEdgeSample
	local function link(a, b)
		for _, e in ipairs(a.edges) do if e.to == b then return end end
		local dx, dy = b.x - a.x, b.y - a.y
		local len = sqrt(dx * dx + dy * dy)
		local n = max(1, floor(len / samples + 0.5))
		work(n)
		local cover, boulders = {}, 0
		for k = 1, n do
			local t = (k - 0.5) / n
			local c, bo = SN.terrain(planet, a.x + dx * t, a.y + dy * t)
			cover[k] = c
			boulders = boulders + bo / n
		end
		local e = { to = b, len = len, cover = cover, boulders = boulders, cost = {} }
		local r = { to = a, len = len, cover = cover, boulders = boulders, cost = e.cost }
		a.edges[#a.edges + 1] = e
		b.edges[#b.edges + 1] = r
	end
	-- Round each open body (a map built into the planet's)
	-- the mesh is rings, finest at the body's pull band and opening out ring
	-- by ring (T.navInnerGrowth) until they're as far apart as the lattice,
	-- which carries on from there: one mesh, graded, with no line where a
	-- map's edge used to be. Each body's rings are worked out first so the
	-- lattice and other bodies' rings can give way where they're finer.
	local open = {}
	for _, b in ipairs(f.bodies) do
		if b.open then
			local rings, step, r = {}, T.navInnerSpacing, b.block + T.navInnerSpacing * 0.5
			while step < S do
				rings[#rings + 1] = { r = r, step = step }
				step = min(S, step * T.navInnerGrowth)
				r = r + step
			end
			b.rings, b.ringEnd = rings, r - step * 0.5
			open[#open + 1] = b
		end
	end
	-- (the spacing the mesh has at x, y by the bodies round it: S where
	-- none is near)
	local function stepAt(x, y, except)
		local best = S
		for _, b in ipairs(open) do
			if b ~= except then
				local d = sqrt((x - b.x) ^ 2 + (y - b.y) ^ 2)
				if d < b.ringEnd then
					for _, ring in ipairs(b.rings) do
						if d < ring.r + ring.step * 0.5 then best = min(best, ring.step); break end
					end
				end
			end
		end
		return best
	end
	-- 1. the lattice: a triangular grid over the space, clear of the maps
	-- and of the rings round the open ones
	local rowH = S * sqrt(3) / 2
	local rows = floor(R / rowH)
	local lattice = {}
	for j = -rows, rows do
		local y = j * rowH
		local off = (j % 2 == 0) and 0 or S / 2
		local cols = floor(R / S) + 1
		for k = -cols, cols do
			local x = k * S + off
			if x * x + y * y < (R - S * 0.5) ^ 2 and not crossesBubble(f, x, y, x, y, T.navBubblePad) and stepAt(x, y) >= S then
				lattice[#lattice + 1] = add(x, y, "open")
			end
		end
	end
	-- the rings themselves (a ring's node where another body's rings are
	-- finer gives way to them)
	m.open = {}
	for _, b in ipairs(open) do
		local place, gap = {}, huge
		for _, ring in ipairs(b.rings) do
			local r, step = ring.r, ring.step
			local count = max(8, floor(2 * pi * r / step))
			local phase = (r / step) % 2 * pi / count
			local nodes_ = {}
			for k = 0, count - 1 do
				local a = phase + k / count * 2 * pi
				local x, y = b.x + cos(a) * r, b.y + sin(a) * r
				if x * x + y * y < R * R and not crossesBubble(f, x, y, x, y, T.navBubblePad) and stepAt(x, y, b) >= step then
					-- (linked only to its near neighbours: at the lattice's reach
					-- each would have dozens of edges)
					local n = add(x, y, "open")
					n.reach = step * T.navInnerReach
					nodes_[#nodes_ + 1] = n
				end
			end
			-- (the ring nearest where the map's edge was stands for the
			-- body as a place, for SN.route)
			if abs(r - b.r) < gap and #nodes_ > 0 then place, gap = nodes_, abs(r - b.r) end
		end
		m.open[b.id] = true
		local list = m.places[b.id] or {}
		m.places[b.id] = list
		for _, n in ipairs(place) do n.place = b.id; list[#list + 1] = n end
	end
	-- 2. the places: round each map's edge, its doors out into the space
	for _, b in ipairs(f.bodies) do
		if b.open then goto nextBody end
		do
		local r = b.r + T.navBubblePad + 500
		local count = max(6, min(24, floor(2 * pi * r / (S * 0.75))))
		for k = 0, count - 1 do
			local a = k / count * 2 * pi
			local x, y = b.x + cos(a) * r, b.y + sin(a) * r
			if x * x + y * y < R * R then add(x, y, "door", b.id) end
		end
		end
		::nextBody::
	end
	-- (the buoy chains are only scenery: the mesh runs through their
	-- corridors, kept clear of rock, without nodes of its own along them)
	local chains = {}
	-- in a belt, the cyclers' corridors from the planet's map to where the
	-- arcs come by, and a stop at each foot
	local foot = require("src.cyclers").laneFoot(planet)
	if foot then
		for _, side in ipairs({ 1, -1 }) do
			local base = Fields[planet].radius + T.navBubblePad + 500
			local count = max(1, floor((foot - base) / T.spaceBuoySpacing))
			local chain = {}
			for k = 0, count do
				local y = side * (base + (foot - base) * k / count)
				chain[#chain + 1] = add(0, y, "lane", k == 0 and planet or k == count and (planet .. ":cyclers" .. (side > 0 and ":s" or ":n")) or nil)
			end
			chains[#chains + 1] = chain
		end
	end
	for _, chain in ipairs(chains) do
		for k = 2, #chain do link(chain[k - 1], chain[k]) end
	end
	-- 3. the edges: each node to its neighbours, never through a map
	local reach2 = (S * T.navLinkReach) ^ 2
	for _, a in ipairs(nodes) do
		work(1)
		local gx, gy = floor(a.x / S), floor(a.y / S)
		for cx = gx - 2, gx + 2 do for cy = gy - 2, gy + 2 do
			for _, b in ipairs(m.grid[cx .. ":" .. cy] or {}) do
				local r2 = reach2
				if a.reach or b.reach then r2 = min(a.reach or huge, b.reach or huge) ^ 2 end
				if b.i > a.i and (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 <= r2 then
					local inside = crossesBubble(f, a.x, a.y, b.x, b.y, T.navBubblePad)
					if not inside then link(a, b) end
				end
			end
		end end
	end
	return m
end
function SN.drop(planet) meshes[planet] = nil; rebuilding[planet] = nil; SN.forget(planet) end

-- A small binary heap of (node, cost) for the searches.
-- (a binary heap kept in two flat arrays, nodes and their keys: no table
-- per entry and no table.remove, B-095; a cycler plan's searches spent
-- much of their time here)
local function push(h, k, n, c)
	local i = h.size + 1
	h.size = i
	while i > 1 do
		local p = floor(i / 2)
		local pc = k[p]
		if pc <= c then break end
		h[i], k[i] = h[p], pc
		i = p
	end
	h[i], k[i] = n, c
end
local function pop(h, k)
	local size = h.size
	local top, topc = h[1], k[1]
	local last, lastc = h[size], k[size]
	h[size], k[size] = nil, nil
	size = size - 1
	h.size = size
	if size > 0 then
		local i = 1
		while true do
			local l = 2 * i
			if l > size then break end
			local s, sc = l, k[l]
			local r = l + 1
			if r <= size and k[r] < sc then s, sc = r, k[r] end
			if sc >= lastc then break end
			h[i], k[i] = h[s], sc
			i = s
		end
		h[i], k[i] = last, lastc
	end
	return top, topc
end

-- The cheapest way from any of `starts` (node -> cost already spent) to
-- any node `goal` accepts, for this profile: A* with straight-line time
-- at cruise as its guess (never more than the real time, so it's exact).
-- Returns the node list and the time.
local function search(m, starts, goal, p, gx, gy, extra)
	local best, from, h, k = {}, {}, { size = 0 }, {}
	-- (by place, not in table order: the nodes are keyed by address, which
	-- changes every launch, and the order settles ties between routes)
	local first = {}
	for n in pairs(starts) do first[#first + 1] = n end
	table.sort(first, function(a, b)
		if a.x ~= b.x then return a.x < b.x end
		return a.y < b.y
	end)
	for _, n in ipairs(first) do best[n] = starts[n]; push(h, k, n, starts[n]) end
	local cruise = p.cruise
	local function guess(n) return gx and sqrt((n.x - gx) ^ 2 + (n.y - gy) ^ 2) / cruise or 0 end
	-- (a goal can carry a tail, the time on from it to the target: the
	-- first goal reached isn't the best then, so the search goes on until
	-- nothing left can beat the best goal's total)
	local found, total = nil, huge
	while h.size > 0 do
		local n, f = pop(h, k)
		if f >= total then break end
		local c = best[n]
		if f - (gx and guess(n) or 0) <= c + 1e-6 then
			local done, tail = goal(n)
			if done and c + (tail or 0) < total then found, total = n, c + (tail or 0) end
			local list = n.edges
			if extra and extra[n] then list = extra[n] end
			for _, e in ipairs(list) do
				local nc = c + edgeCost(e, p)
				if nc < (best[e.to] or huge) then
					best[e.to], from[e.to] = nc, n
					push(h, k, e.to, nc + guess(e.to))
				end
			end
		end
	end
	if found then
		local n, path = found, { found }
		while from[n] do n = from[n]; table.insert(path, 1, n) end
		return path, total
	end
end

-- The way between two places (a map, a buoy chain's end, a cycler stop)
-- for this profile: kept, so each pair is searched once per profile.
-- Returns the node list (from one of a's doors to one of b's) and the time.
function SN.route(m, a, b, p)
	local byProfile = m.routes[p.key]
	if not byProfile then byProfile = {}; m.routes[p.key] = byProfile end
	local key = a .. ">" .. b
	local r = byProfile[key]
	if r then return r.path, r.time end
	local starts = {}
	for _, n in ipairs(m.places[a] or {}) do starts[n] = 0 end
	local path, time = search(m, starts, function(n) return n.place == b end, p)
	byProfile[key] = { path = path or false, time = time or huge }
	return path, time
end

-- The nodes near (x, y) a ship there can reach straight away, each with
-- an edge to it costed by the terrain between.
local function joins(m, planet, x, y, count)
	local S = m.spacing
	local gx, gy = floor(x / S), floor(y / S)
	local found = {}
	for cx = gx - 2, gx + 2 do for cy = gy - 2, gy + 2 do
		for _, n in ipairs(m.grid[cx .. ":" .. cy] or {}) do
			local d2 = (n.x - x) ^ 2 + (n.y - y) ^ 2
			if d2 <= (S * T.navLinkReach * 1.5) ^ 2 and not crossesBubble(fieldsOf(planet), x, y, n.x, n.y, 0) then
				found[#found + 1] = { n = n, d2 = d2 }
			end
		end
	end end
	table.sort(found, function(p, q) return p.d2 < q.d2 end)
	local out = {}
	for i = 1, min(count or 6, #found) do
		local n = found[i].n
		local len = sqrt(found[i].d2)
		local k = max(1, floor(len / T.navEdgeSample + 0.5))
		local cover, boulders = {}, 0
		for j = 1, k do
			local t = (j - 0.5) / k
			local c, bo = SN.terrain(planet, x + (n.x - x) * t, y + (n.y - y) * t)
			cover[j] = c
			boulders = boulders + bo / k
		end
		out[#out + 1] = { to = n, len = max(1, len), cover = cover, boulders = boulders, cost = {} }
	end
	return out
end
SN.joins = joins

-- A way from any point to any point of the space (a job out in the rock, a
-- wreck, the player), both in the wheel frame: each end joined to the mesh
-- nodes near it, then searched. Returns a list of { x, y } points (the
-- start left out, the end last) and the time.
-- (flying: give back the time a ship really takes along the route, for a
-- record's way between places, B-094; otherwise its cost, the caution's
-- seconds included, as the cycler and space-leg planners were tuned to)
function SN.path(m, x, y, tx, ty, p, flying)
	local planet = m.planet
	local starts, startTime = {}, {}
	for _, e in ipairs(joins(m, planet, x, y)) do
		local c = edgeCost(e, p)
		if c < (starts[e.to] or huge) then starts[e.to], startTime[e.to] = c, edgeTime(e, p) end
	end
	local ends, endTime = {}, {}
	for _, e in ipairs(joins(m, planet, tx, ty)) do
		-- the way back out of the end node to the target, costed the same
		local back = { to = e.to, len = e.len, cover = e.cover, boulders = e.boulders, cost = {} }
		ends[e.to] = edgeCost(back, p)
		endTime[e.to] = edgeTime(back, p)
	end
	-- (straight there, if that's no slower than the mesh: a short hop)
	local direct = { to = false, len = max(1, sqrt((tx - x) ^ 2 + (ty - y) ^ 2)), cover = {}, boulders = 0, cost = {} }
	local path, time = search(m, starts, function(n)
		local c = ends[n]
		return c ~= nil, c
	end, p, tx, ty)
	-- (sampled only when nothing blocks it and it could beat the mesh: it
	-- takes at least its length at cruise. A long line sampled for nothing
	-- was a good part of a cycler plan's searches, B-095)
	local straight = huge
	if not (path and direct.len / p.cruise > time) and not crossesBubble(fieldsOf(planet), x, y, tx, ty, 0) then
		local k = max(1, floor(direct.len / T.navEdgeSample + 0.5))
		for j = 1, k do
			local t = (j - 0.5) / k
			local c, bo = SN.terrain(planet, x + (tx - x) * t, y + (ty - y) * t)
			direct.cover[j] = c
			direct.boulders = direct.boulders + bo / k
		end
		straight = edgeCost(direct, p)
	end
	if not path or straight <= time then
		if straight == huge or not flying then return { { tx, ty } }, straight, { straight } end
		local t = edgeTime(direct, p)
		return { { tx, ty } }, t, { t }
	end
	local stretch = flying and edgeTime or edgeCost
	-- (and the time at each point, for flying it by time:
	-- src/space_flight.lua; flying time, not the cost the route was picked
	-- by, so the record's clock is the pace a woken ship really keeps)
	local out, at = {}, {}
	local t = flying and startTime[path[1]] or starts[path[1]]
	for i, n in ipairs(path) do
		if i > 1 then
			for _, e in ipairs(path[i - 1].edges) do
				if e.to == n then t = t + stretch(e, p); break end
			end
		end
		out[#out + 1] = { n.x, n.y }
		at[#at + 1] = t
	end
	t = flying and t + (endTime[path[#path]] or 0) or time
	out[#out + 1] = { tx, ty }
	at[#at + 1] = t
	return out, t, at
end

-- The nodes of a route as points, for drawing and for flying it.
function SN.points(path)
	local out = {}
	for _, n in ipairs(path or {}) do out[#out + 1] = { n.x, n.y } end
	return out
end

return SN
