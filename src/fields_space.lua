--[[
	Where the bodies are and how they hang together: a planet's system of
	moons, its bubbles in system space and how they turn, the links and
	belt lanes between them, ring shapes, rock outlines, orbits and the
	distances between places. Part of the Fields table (src/fields.lua),
	added to it by require("src.fields_space")(Fields).
]]

local T = require("src.tuning")
local cos, sin, pi, floor, random = math.cos, math.sin, math.pi, math.floor, love.math.random

return function(Fields)
-- The moons of a planet, in a fixed order.
function Fields.moonsOf(planet)
	local out = {}
	for id, m in pairs(Fields.moons) do if m.parent == planet and not m.hideout then table.insert(out, id) end end
	table.sort(out)
	return out
end
-- The wildcat hideouts in a planet's system space just now (Fields.hideouts),
-- in a fixed order.
function Fields.hideoutsOf(planet) return Fields.hideouts and Fields.hideouts[planet] or {} end
function Fields.isHideout(id) return Fields.moons[id] ~= nil and Fields.moons[id].hideout == true end
-- The planet whose system space (T.systemSpace) a map sits in: the
-- planet itself or one of its moons. A quarry off a planet with no moons
-- in its space keeps its own walled map.
function Fields.systemOf(id)
	-- a cycler's hull map: the planet it's passing, if any (src/cyclers.lua)
	local F = Fields[id]
	if F and F.cycler then
		local _, _, _, _, planet = require("src.cyclers").at(id)
		return planet
	end
	local m = Fields.moons[id]
	local planet = m and m.parent or id
	local sys = T.systemSpace[planet]
	-- (a quarry off a planet with no moons in its space keeps its gate)
	if not sys or (m and not sys.orbits[id]) then return nil end
	return planet
end
function Fields.openEdge(id) return Fields.systemOf(id) ~= nil end
-- With T.mergedPlanetSpace, a planet's own map holds its system space too:
-- the planet's id if id is such a planet, else nil.
function Fields.merged(id)
	if T.mergedPlanetSpace and id and T.systemSpace[id] and Fields["space_" .. id] then return id end
end
-- With T.mergedMoons, a moon whose map is built into its planet's (a
-- moon of a merged planet, on the still wheel, or an outpost or wildcat
-- hideout there; not a cycler): the planet's id, else nil.
function Fields.mergedMoon(id)
	if not T.mergedMoons or T.moonOrbitPeriod > 0 then return end
	local m = Fields.moons[id]
	-- (a wildcat hideout comes and goes with its site after the map is
	-- built: the map builds and drops its region as it does,
	-- Game:syncRegions)
	if not m or m.outpost and not T.mergedOutposts or m.hideout and not T.mergedHideouts then return end
	local planet = Fields.merged(m.parent)
	if planet and T.systemSpace[planet].orbits[id] then return planet end
end
-- Whether game's map holds area: also for the stand-in tables some callers
-- pass as a game, which are only ever one area (Game:holds otherwise).
function Fields.holds(game, area)
	if not game then return false end
	if game.holds then return game:holds(area) end
	return area ~= nil and game.fieldId == area
end
-- The map an area is built in: its planet's for a merged moon, else its own.
function Fields.mapOf(id) return Fields.mergedMoon(id) or id end
-- Whether two different areas are one stretch of open space (a planet and
-- its moons in one map on the nav mesh): ships fly
-- straight from one to the other over the mesh, with no departure gate.
function Fields.oneMap(a, b)
	if not a or not b or a == b then return false end
	local m = Fields.mapOf(a)
	return m == Fields.mapOf(b) and Fields.merged(m) ~= nil
end
-- Where an area's own coordinates have their origin in the map it's built
-- in: a merged moon's centre in its planet's map, else 0, 0. Everything
-- about an area (its locations, records, rock) is in the map's coordinates.
function Fields.center(id)
	if Fields.mergedMoon(id) then return Fields.bodyCenter(id, 0) end
	return 0, 0
end
-- The area (x, y) is in, in map `id`: a merged moon's when inside its edge,
-- else the map's own. The same answer as Game:areaAt, for a map that isn't
-- loaded (saved wrecks and the like are kept by map).
function Fields.areaAt(id, x, y)
	if x and Fields.merged(id) then
		for _, m in ipairs(Fields.systemBodies(id, true)) do
			if Fields.mergedMoon(m) then
				local cx, cy = Fields.center(m)
				if (x - cx) ^ 2 + (y - cy) ^ 2 < Fields[m].radius ^ 2 then return m end
			end
		end
	end
	return id
end
-- Whether (x, y), round an area's own centre, is within pad of the whale
-- (in its outpost: Fields.outposts, whale), for planning with no map loaded:
-- anywhere in the circle it turns in.
function Fields.inWhale(area, x, y, pad)
	local w = Fields[area] and Fields[area].whale
	if not w then return false end
	for _, b in ipairs(require("data.whale.shape").blocks) do
		if (w.x + b[1] - x) ^ 2 + (w.y + b[2] - y) ^ 2 < (b[3] + (pad or 0)) ^ 2 then return true end
	end
	return false
end
-- What to add to a point in an area's locations (L.position) to put it in
-- its system space's coordinates: the body's centre, less any of it
-- L.position already carries (a merged moon's, Fields.center).
function Fields.frameOffset(id, clock)
	local bx, by = Fields.bodyCenter(id, clock)
	local cx, cy = Fields.center(id)
	return bx - cx, by - cy
end
-- The map that is a planet's system space: its own map when merged, else
-- the space's own (space_<planet>).
function Fields.spaceMap(planet)
	return Fields.merged(planet) or ("space_" .. planet)
end
-- The bodies of a system space: the planet, then its moons in order, and
-- with all, its wildcat hideouts after them (out past the moons, on no
-- chart and with no buoys: Fields.hideouts).
function Fields.systemBodies(planet, all)
	local out = { planet }
	for _, m in ipairs(Fields.moonsOf(planet)) do
		if T.systemSpace[planet].orbits[m] then out[#out + 1] = m end
	end
	if all then
		for _, h in ipairs(Fields.hideoutsOf(planet)) do
			if T.systemSpace[planet].orbits[h] then out[#out + 1] = h end
		end
	end
	return out
end
-- Every bubble in a system space at this clock: its bodies (with
-- hideouts), then the cyclers passing through it (src/cyclers.lua).
function Fields.systemBubbles(planet, clock)
	local out = Fields.systemBodies(planet, true)
	for _, id in ipairs(require("src.cyclers").passing(planet, clock or 0)) do out[#out + 1] = id end
	return out
end
-- How far a system space has turned at this clock. Its moons go round the
-- planet together, as one rigid wheel (T.moonOrbitPeriod). Real moons
-- don't, but this way the distances between them never change, so the
-- buoy chains hold and offline travel times stay the same.
function Fields.systemTurn(clock, planet)
	-- (a belt's space holds still: its quarry and hideouts sit where they
	-- were put, in the rubble, rather than circling like moons)
	local sys = planet and T.systemSpace[planet]
	if sys and sys.still then return 0 end
	local P = T.moonOrbitPeriod
	if not P or P <= 0 then return 0 end
	return (clock or 0) / P * 2 * math.pi
end
-- A point fixed to the turning wheel (laid out at clock 0), at this clock,
-- and how far the wheel has turned.
function Fields.systemPoint(x, y, clock, planet)
	local a = Fields.systemTurn(clock, planet)
	local c, s = cos(a), sin(a)
	return x * c - y * s, x * s + y * c, a
end
-- Where a body's map sits in its system space (the planet at the centre),
-- at this clock. Moons start on the bearing of the planet's gate to them.
function Fields.bodyCenter(id, clock)
	local F = Fields[id]
	if F and F.cycler then
		local x, y = require("src.cyclers").at(id, clock)
		return x or 0, y or 0
	end
	local m = Fields.moons[id]
	if not m then return 0, 0 end
	local d = T.systemSpace[m.parent].orbits[id] or m.gap
	local a = m.phase + Fields.systemTurn(clock, m.parent)
	return cos(a) * d, sin(a) * d
end
-- How fast a body's map is moving through its system space (px/s).
function Fields.bodyVelocity(id, clock)
	local F = Fields[id]
	if F and F.cycler then
		local x, _, vx, vy = require("src.cyclers").at(id, clock)
		if x then return vx, vy end
		return 0, 0
	end
	local P = T.moonOrbitPeriod
	local m = Fields.moons[id]
	if not m or not P or P <= 0 then return 0, 0 end
	local sys = T.systemSpace[m.parent]
	if sys and sys.still then return 0, 0 end
	local x, y = Fields.bodyCenter(id, clock)
	local w = 2 * math.pi / P
	return -y * w, x * w
end
-- Where a moon's lane comes out: its planet, or for a hideout off a moon,
-- that moon (a hideout still belongs to its planet's system: parent).
function Fields.laneEnd(id)
	local m = Fields.moons[id]
	return m and (m.near or m.parent)
end

-- The links of a system space, as pairs of body ids: the planet to each
-- moon, and each moon to its neighbours round the planet where the straight
-- run between them clears the planet's map and the other moons. The buoy
-- chains run along them (src/system_space.lua), and so do the NPCs. The
-- wheel turns rigidly, so they're worked out once, at clock 0.
local spaceLinkCache = {}
function Fields.spaceLinks(planet)
	local cached = spaceLinkCache[planet]
	if cached then return cached end
	local rest = {}
	for _, id in ipairs(Fields.systemBodies(planet)) do
		local x, y = Fields.bodyCenter(id, 0)
		rest[#rest + 1] = { id = id, x = x, y = y, r = assert(Fields[id] and Fields[id].radius, "system space body without a map: " .. id) }
	end
	local links = {}
	-- (an outpost with buoys = false is linked with no chain: bare)
	for i = 2, #rest do
		local m = Fields.moons[rest[i].id]
		links[#links + 1] = { rest[1].id, rest[i].id, bare = m and m.outpost and not m.buoys or nil }
	end
	-- outposts hang off the planet alone; only moons ring round it
	local ring = {}
	for i = 2, #rest do if not Fields.moons[rest[i].id].outpost then ring[#ring + 1] = rest[i] end end
	table.sort(ring, function(p, q) return math.atan2(p.y, p.x) < math.atan2(q.y, q.x) end)
	local function clearOf(p, q, b, pad)
		local dx, dy = q.x - p.x, q.y - p.y
		local t = math.min(1, math.max(0, ((b.x - p.x) * dx + (b.y - p.y) * dy) / (dx * dx + dy * dy)))
		local cx, cy = p.x + dx * t - b.x, p.y + dy * t - b.y
		return cx * cx + cy * cy > (b.r + pad) ^ 2
	end
	-- (two moons are one pair, not a ring of two)
	for i = 1, (#ring > 2 and #ring or #ring - 1) do
		local p, q = ring[i], ring[i % #ring + 1]
		local ok = true
		for _, b in ipairs(rest) do
			if b ~= p and b ~= q and not clearOf(p, q, b, T.spaceBuoySpacing) then ok = false break end
		end
		if ok then links[#links + 1] = { p.id, q.id } end
	end
	spaceLinkCache[planet] = links
	return links
end
-- A planet's rings out in its system space (T.systemSpace[planet].ring):
-- bands { inner, outer, rock =, ice =, peak =, spread = } round the planet.
-- A moon in one isn't given a gap: its bubble is kept clear of rock, and
-- that's all.
function Fields.ringBands(planet)
	local sys = T.systemSpace[planet]
	return sys and sys.ring or {}
end
-- How thick a band is at r, as a share of its rock and ice: all of it right
-- across, or for one with a peak (Saturn's E ring on Enceladus's orbit),
-- most there and thinning away from it.
function Fields.ringShape(band, r)
	if not band.peak then return 1 end
	local k = (r - band.peak) / band.spread
	return math.max(band.floor or 0.15, math.exp(-k * k))
end
function Fields.spaceLinked(a, b)
	local planet = Fields.systemOf(a)
	if not planet or Fields.systemOf(b) ~= planet then return false end
	-- a hideout: straight out from its planet, with no buoys
	local ma, mb = Fields.moons[a], Fields.moons[b]
	if (ma and ma.hideout) or (mb and mb.hideout) then
		return (ma and ma.hideout and b == planet) or (mb and mb.hideout and a == planet) or false
	end
	for _, l in ipairs(Fields.spaceLinks(planet)) do
		if (l[1] == a and l[2] == b) or (l[1] == b and l[2] == a) then return true end
	end
	return false
end
-- The run from body a's map edge to body b's, in their system space at
-- this clock: where it leaves a, where it reaches b, and its length (the
-- same at every clock: the wheel is rigid).
function Fields.spaceEnds(a, b, clock)
	local ax, ay = Fields.bodyCenter(a, clock)
	local bx, by = Fields.bodyCenter(b, clock)
	local dx, dy = bx - ax, by - ay
	local d = math.sqrt(dx * dx + dy * dy)
	local ux, uy = dx / d, dy / d
	local ra, rb = Fields[a].radius, Fields[b].radius
	return ax + ux * ra, ay + uy * ra, bx - ux * rb, by - uy * rb, math.max(1000, d - ra - rb)
end

-- In a belt system (Ceres, Providence), the lanes kept clear of rock in
-- body `id`'s own map, as segments in its frame: a straight run out to its
-- edge toward each body it's linked to, where its buoy chain (or a flight
-- out to a hideout) leaves, so the cleared corridor out in the belt carries
-- on in to the stations. from: how far out it starts (a fraction of the
-- radius: a map with a current keeps its inner rock turning, so starts
-- past it). nil outside a belt.
function Fields.beltLanes(id, clock, from)
	local planet = Fields.systemOf(id)
	local sys = planet and T.systemSpace[planet]
	local band = sys and sys.ring and sys.ring[1]
	if not (band and band.across) then return nil end
	local out = {}
	local R = Fields[id].radius
	local cx, cy = Fields.bodyCenter(id, clock)
	for _, other in ipairs(Fields.systemBodies(planet, true)) do
		if other ~= id and Fields.spaceLinked(id, other) then
			local ox, oy = Fields.bodyCenter(other, clock)
			local dx, dy = ox - cx, oy - cy
			local d = math.sqrt(dx * dx + dy * dy)
			local ux, uy = dx / d, dy / d
			local a = R * (from or 0)
			out[#out + 1] = { ax = ux * a, ay = uy * a, dx = ux * (R - a), dy = uy * (R - a), l2 = (R - a) ^ 2 }
		end
	end
	-- the planet's own map: on out to the buoyed corridors up and down to
	-- the cyclers' arcs (src/system_space.lua), from the hub to the edge
	if id == planet and require("src.cyclers").laneFoot(planet) then
		local a = R * (from or 0)
		for _, side in ipairs({ 1, -1 }) do
			out[#out + 1] = { ax = 0, ay = side * a, dx = 0, dy = side * (R - a), l2 = (R - a) ^ 2 }
		end
	end
	return out
end
function Fields.onLane(lanes, x, y, pad)
	for _, c in ipairs(lanes or {}) do
		local t = math.min(1, math.max(0, ((x - c.ax) * c.dx + (y - c.ay) * c.dy) / c.l2))
		local ex, ey = c.ax + c.dx * t - x, c.ay + c.dy * t - y
		if ex * ex + ey * ey < pad * pad then return true end
	end
	return false
end

-- The moons that share a planet with this one (its sisters), in a fixed
-- order. In a system space, only those a buoy chain links it to.
function Fields.siblingMoons(id)
	local m = Fields.moons[id]
	local out = {}
	if not m or m.hideout then return out end
	local open = Fields.systemOf(id)
	for _, other in ipairs(Fields.moonsOf(m.parent)) do
		-- (a moon outside the system space, a cartel grid, keeps its lanes
		-- only to the others outside it)
		if other ~= id and (open and Fields.spaceLinked(id, other) or not open and not Fields.systemOf(other)) then
			table.insert(out, other)
		end
	end
	return out
end

function Fields.fixedMoonCourse(a,b)
	local ma,mb=Fields.moons[a],Fields.moons[b]
	local heading=ma and ma.corridors and ma.corridors[b]
	local reverse=mb and mb.corridors and mb.corridors[a]
	return heading or (reverse and reverse+pi)
end

-- The highway between two sister moons: the bearing (radians) it leaves
-- moon a on, and its length in px. Each moon is put at its gap along its
-- authored phase round the planet, the same fixed frame the planet's
-- corridors use, so the corridor stays put while the moons orbit.
function Fields.moonLink(a, b)
	local ma, mb = Fields.moons[a], Fields.moons[b]
	local ax, ay = cos(ma.phase) * ma.gap, sin(ma.phase) * ma.gap
	local bx, by = cos(mb.phase) * mb.gap, sin(mb.phase) * mb.gap
	local dx, dy = bx - ax, by - ay
	-- A fixed course has one authored heading. The reciprocal mouth faces
	-- down the same lane, with room on both moons for their Mars exits.
	return Fields.fixedMoonCourse(a,b) or math.atan2(dy,dx),
		math.max(12000, math.sqrt(dx*dx + dy*dy))
end

-- Which way a moon lies from its planet at this clock (radians).
function Fields.moonAngle(id, clock)
	local m = Fields.moons[id]
	return m.phase + clock / (T.yearLength * m.period) * pi * 2
end

-- An airless rock's outline, the same every visit, with craters (drawn,
-- not collided). Points are local to its centre. lumpy: 0 is a round
-- world (Luna), 1 a potato (Phobos). maria: dark lava plains, as on Luna.
function Fields.rockShape(name, R, lumpy, maria)
	lumpy = lumpy or 1
	local rng = love.math.newRandomGenerator(#name * 104729 + floor(R))
	local n = 96
	-- a few broad lumps plus a little roughness
	local waves = {}
	for k = 1, 4 do waves[k] = { f = k + 1, a = rng:random() * 0.07 / k * 2 * lumpy, p = rng:random() * pi * 2 } end
	local outline = {}
	for i = 0, n - 1 do
		local a = i / n * pi * 2
		local r = 1 + (rng:random() - 0.5) * 0.015 * math.max(lumpy, 0.2)
		for _, w in ipairs(waves) do r = r + w.a * sin(w.f * a + w.p) end
		outline[#outline + 1] = cos(a) * R * r
		outline[#outline + 1] = sin(a) * R * r
	end
	local craters = {}
	for _ = 1, 14 do
		local a, d = rng:random() * pi * 2, math.sqrt(rng:random()) * R * 0.8
		craters[#craters + 1] = { cos(a) * d, sin(a) * d, R * (0.04 + rng:random() * 0.12) }
	end
	local plains = {}
	for _ = 1, maria or 0 do
		local a, d = rng:random() * pi * 2, math.sqrt(rng:random()) * R * 0.55
		plains[#plains + 1] = { cos(a) * d, sin(a) * d, R * (0.15 + rng:random() * 0.2) }
	end
	return { outline = outline, craters = craters, maria = plains }
end

-- Where an orbit of au goes on a map of the system, as a fraction of its
-- radius: squashed (power 0.4) so Mercury and Neptune both fit.
function Fields.mapScale(au)
	local maxAU = 0
	for _, o in pairs(Fields.orbits) do maxAU = math.max(maxAU, o.au) end
	return (au / maxAU) ^ 0.4
end

-- How long a lane is for a trip of au: full length per AU out to
-- T.laneFarAU, then each AU past that counts for only T.laneFarScale of
-- one, so the outer planets are a longer trip but not minutes of road.
function Fields.laneLength(au)
	local eff = au
	if au > T.laneFarAU then eff = T.laneFarAU + (au - T.laneFarAU) * T.laneFarScale end
	return T.laneBase + T.lanePerAU * eff
end

-- Where a planet is around the Sun at this clock, in AU.
function Fields.orbitPos(id, clock)
	-- a moon or hideout sits where its planet does
	while not Fields.orbits[id] and Fields.moons[id] do id = Fields.moons[id].parent end
	local o = Fields.orbits[id]
	local a = o.phase + clock / (T.yearLength * o.year) * pi * 2
	return cos(a) * o.au, sin(a) * o.au
end

-- How far apart two planets are right now, in AU.
function Fields.distance(a, b, clock)
	local ax, ay = Fields.orbitPos(a, clock)
	local bx, by = Fields.orbitPos(b, clock)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

end
