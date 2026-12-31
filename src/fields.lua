--[[
	Playing fields, which are the game's levels: what the arena is filled
	with. Each field has a name, where the player launches from, and a build
	function that places everything. Optional:
	  enemies   { { enemy id, count }, ... } placed around the level; they
	            leave you alone until you come close (T.aggroRange)
	Station identities, names and placements are authored in src/world_layout.lua.
	Between planets you ride the cyclers (src/cyclers.lua), from each planet
	map's cycler stop. Planet maps used to have a mass driver that fired you
	into a transit lane (the "lane" field) to another planet; the lane code
	is kept, unused, for a later non-cycler way between planets.
	F1 debug travel and the map teleport controls select named destinations
	for testing.

	Planets also circle the Sun (Fields.orbits): each one's year keeps its
	real length relative to Earth's, all sped up to T.yearLength seconds of
	game clock for Earth. That only sets the distance between two planets,
	which sets how long the transit lane between them is.

	  mercury, venus, earth, mars, belt (Ceres)
	                       planet maps (Mars has the Heaven-Ladder)
	  jupiter, saturn, uranus, neptune
	                       gas giants with rings (Jupiter's Olympus and
	                       Uranus's Herschel float in the cloud tops)
	  lane                 the transit lane between two planets
	Instance blueprints: not part of the live game. They're kept as starting
	points for mission and site instances (blueprint = true), and reached
	only from the debug panel's field list.

	  asteroids  open space with a scattering of breakable rocks
	  giant      one huge asteroid in the middle, far too big to damage,
	             that everyone fights around, plus some loose rocks
	  station    a space station in the middle: a hub, four docking arms
	             and an outer ring with gaps to fly through
]]

local T = require("src.tuning")

local Fields = {}

local cos, sin, pi, floor, random = math.cos, math.sin, math.pi, math.floor, love.math.random

Fields.list = { "mercury", "venus", "earth", "luna", "mars", "phobos", "deimos", "belt", "ring", "quarry", "ceres_quarry", "shoals", "antichthon", "jupiter", "io", "europa", "ganymede", "callisto",
	"saturn", "enceladus", "titan", "uranus", "titania", "cordelia", "neptune", "triton", "pluto", "milliways", "asteroids", "giant", "station" }
Fields.start = "earth"

-- Orbits: distance from the Sun in AU, year length in Earth years, where
-- it starts, and its dot colour on the orrery and the trip view.
Fields.orbits = {
	mercury = { au = 0.39, year = 0.24, phase = 5.2, color = { 0.75, 0.7, 0.65 } },
	venus = { au = 0.72, year = 0.615, phase = 2.1, color = { 0.95, 0.85, 0.55 } },
	earth = { au = 1.0, year = 1.0, phase = 0, color = { 0.45, 0.75, 1 } },
	mars = { au = 1.52, year = 1.88, phase = 4.0, color = { 1, 0.5, 0.35 } },
	belt = { au = 2.77, year = 4.6, phase = 3.0, color = { 0.65, 0.6, 0.55 } },
	ring = { au = 2.77, year = 4.6, phase = 3.0 + math.pi, color = { 0.8, 0.75, 0.6 } },   -- across the Sun from Ceres
	jupiter = { au = 5.2, year = 11.86, phase = 1.2, color = { 0.9, 0.7, 0.5 } },
	saturn = { au = 9.54, year = 29.46, phase = 0.5, color = { 0.95, 0.85, 0.6 } },
	uranus = { au = 19.2, year = 84.0, phase = 2.8, color = { 0.6, 0.9, 0.95 } },
	neptune = { au = 30.07, year = 164.8, phase = 4.6, color = { 0.4, 0.55, 1 } },
	pluto = { au = 39.48, year = 248, phase = 3.8, color = { 0.75, 0.65, 0.6 } },
	-- dark = true: an unlisted place with its own mass driver (src/dark.lua),
	-- a driver destination only once found. cartel = true: one of the
	-- Milliways cartel's open grids, a pirate haven on the public charts. The Shoals ride the belt's orbit
	-- halfway between Ceres and Providence.
	-- Antichthon: Earth's orbit, directly opposite it across the Sun, where
	-- nobody looks. The pirates' hydroponics farm.
	antichthon = { au = 1.0, year = 1.0, phase = math.pi, cartel = true, color = { 0.45, 0.75, 0.45 } },
	shoals = { au = 2.77, year = 4.6, phase = 3.0 + math.pi / 2, cartel = true, color = { 0.75, 0.45, 0.4 } },
}

-- Moons: each is its own small map, reached by flying off the edge of
-- its planet's map toward it, onto a short highway (src/moons.lua), not
-- by mass driver. A moon has no orbit round the Sun of its own: for
-- anything at AU scale it sits on its planet.
--   parent   the planet it circles
--   period   its month, in Earth years (the same game clock as the planets)
--   phase    where it starts round the planet
--   gap      how long the highway from planet to moon is, in px
-- A new moon is one line here plus its map (planetField, below, with
-- parent = its planet).
Fields.moons = {
	luna = { parent = "earth", period = 0.075, phase = 1.0, gap = 30000, color = { 0.8, 0.8, 0.78 } },
	phobos = { parent = "mars", period = 0.02, phase = 2.5, gap = 14000, color = { 0.65, 0.55, 0.5 } },
	deimos = { parent = "mars", period = 0.04, phase = 5.0, gap = 20000, corridors = {phobos = -pi/2}, color = { 0.7, 0.6, 0.5 } },
	io = { parent = "jupiter", period = 0.025, phase = 1.8, gap = 22000, color = { 0.95, 0.8, 0.35 } },
	callisto = { parent = "jupiter", period = 0.2, phase = 5.2, gap = 54000, color = { 0.6, 0.57, 0.52 } },
	enceladus = { parent = "saturn", period = 0.03, phase = 1.6, gap = 24000, color = { 0.7, 0.88, 0.95 } },
	europa = { parent = "jupiter", period = 0.05, phase = 0.3, gap = 30000, color = { 0.9, 0.85, 0.75 } },
	ganymede = { parent = "jupiter", period = 0.1, phase = 3.6, gap = 42000, color = { 0.7, 0.68, 0.62 } },
	titan = { parent = "saturn", period = 0.15, phase = 4.4, gap = 40000, color = { 0.95, 0.7, 0.35 } },
	titania = { parent = "uranus", period = 0.09, phase = 2.0, gap = 30000, color = { 0.7, 0.72, 0.75 } },
	triton = { parent = "neptune", period = 0.1, phase = 5.5, gap = 32000, color = { 0.8, 0.85, 0.9 } },
	-- not a moon: Providence's mining field, a short hop out from the hub
	-- (the phase fixes which side of the hub's map the way out is on)
	quarry = { parent = "ring", period = 1, phase = 0, gap = 16000, color = { 0.7, 0.62, 0.5 } },
	-- and Ceres's: Ceres itself is drilled for ice, rock comes from here
	ceres_quarry = { parent = "belt", period = 1, phase = math.pi, gap = 14000, color = { 0.66, 0.6, 0.52 } },
	-- The cartel's outer grids: bubbles in their planet's system space
	-- (T.systemSpace), like any moon. Milliways off Pluto; Cordelia Drift, a
	-- pirate freeport in Uranus's inner ring debris.
	milliways = { parent = "pluto", period = 0.2, phase = 1.3, gap = 26000, cartel = true, color = { 0.85, 0.35, 0.55 } },
	cordelia = { parent = "uranus", period = 0.03, phase = 5.0, gap = 20000, cartel = true, color = { 0.6, 0.4, 0.75 } },
}


require("src.fields_space")(Fields)

Fields.asteroids = {
	blueprint = true,
	instance = true,
	name = "Asteroid field",
	spawn = { 0, 0 },
	radius = 10000,
	enemies = { { "swarmer", 4 }, { "gunner", 2 }, { "interceptor", 2 } },
	build = function(game)
		game:spawnAsteroids(220)
		game:spawnContainers(T.fieldContainers)
	end,
}

Fields.giant = {
	blueprint = true,
 miningAsteroids={{x=0,y=0,radius=1800}},
	instance = true,
	name = "Giant asteroid",
	spawn = { 0, 2600 },
	radius = 10000,
	enemies = { { "gunner", 3 }, { "brawler", 2 }, { "sniper", 1 } },
	build = function(game)
		game:spawnGiantAsteroid(0, 0, 1800)
		game:spawnAsteroids(110)
		game:spawnContainers(T.fieldContainers, 2200)
	end,
}

Fields.station = {
	blueprint = true,
	instance = true,
	name = "Space station",
	spawn = { 0, 2600 },
	radius = 9000,
	enemies = { { "swarmer", 2 } },
	build = function(game)
		for _,id in ipairs(Fields.station.stationIds) do require("src.locations").spawnStation(game,id) end
		-- A thin scattering of rocks well outside.
		game:spawnAsteroids(70, 2200)
		game:spawnContainers(T.fieldContainers, 2200)
	end,
}

-- Debris: what you hit in space. Each planet map has a mix (weights for
-- the kinds below), so the inner worlds are mostly junk and
-- the outer reaches mostly rock and ice. See Game:spawnDebris.
--   rock   plain asteroids        ice   ice asteroids (pale, brittle)
--   junk   dead hardware
-- (Working satellites are real ones now: src/satellites.lua.)
local MIX = {
	inner = { junk = 4, rock = 6 },
	mars = { junk = 3, rock = 7 },
	belt = { rock = 9, ice = 1 },
	giant = { rock = 5, ice = 4, junk = 1 },
	ice = { ice = 8, rock = 2 },
}
Fields.mixes = MIX

-- A planet field, from a table of settings (all distances in px):
--   name, R            name and planet radius
--   depth              open space past the surface: the arena edge is at
--                      R + depth. This, not R, is how roomy the map is.
--   density            loose debris per million px^2 of open space past
--                      the station track
--   mix                debris weights (see MIX above)
--   belt               belt (or, round a gas giant, ring) density per
--                      million px^2; beltIn/beltOut: its band above the
--                      surface, as fractions of depth (default 0.25..0.38)
--   track              the station track, as a fraction of depth (0.55)
--   beltMix            the belt's own mix (default rock)
--   rings              a gas giant's rings, instead of a belt: bands
--                      { inner, outer (fractions of depth), density =,
--                      big = chance of a large chunk }, all small ice
--   stations           names for its orbital stations (none if nil)
--   landable           enable soft terrain contacts for mining worlds only
--   city               a cloud city's name: a station floating in a gas
--                      giant's cloud tops, above the crush (station 1)
--   enemies            { { enemy id, count }, ... }
--   gas                a gas giant (see Game:spawnGasGiant)
--   extra(game, R)     more to build once the planet is in
local function planetField(o)
	local name, R = o.name, o.R
	-- T.mapScale stretches every planet map's open space; T.mapDensity
	-- thins its debris so a bigger map doesn't carry (scale^2) more rocks.
	-- A map in a system space (T.systemSpace) is stretched further by
	-- T.spaceMapStretch, with its debris thinned to keep the same counts:
	-- there's room out there, and a roomier map eases you into it.
	local stretch = (T.systemSpace[o.parent or name:lower()] and T.spaceMapStretch) or 1
	local depth = (o.depth or 35000) * T.mapScale * stretch
	local dens = T.mapDensity / (stretch * stretch)
	local edge = R + depth
	-- Everything is laid out as fractions of the open space (depth), so a
	-- roomier map spreads its belt and stations out instead of leaving
	-- the extra room empty at the edge.
	local beltIn, beltOut = R + depth * (o.beltIn or 0.25), R + depth * (o.beltOut or 0.38)
	local sd = R + depth * (o.track or 0.55)  -- the station track
	local looseIn = sd + 2000                 -- loose debris starts past the station track
	local area = function(r1, r2) return pi * (r2 * r2 - r1 * r1) / 1e6 end
	-- The belt, or a gas giant's rings: bands of { inner, outer, how many
	-- per million px^2, mix, size(game) for each piece }. Rings are all ice
	-- and mostly small chunks; o.rings lists them as fractions of depth,
	-- with big: the chance of an occasional large chunk.
	local bands = {}
	if o.gas then
		for _, rb in ipairs(o.rings or {}) do
			local big = rb.big or 0
			table.insert(bands, { R + depth * rb[1], R + depth * rb[2], (rb.density or 0) * dens, { ice = 1 }, big = big,
				size = function() return random() < big and 60 + random() * 60 or 10 + random() ^ 3 * 60 end })
		end
	elseif o.belts then
		-- several belts, each { inner, outer (fractions of depth), density
		-- per million px^2, mix }
		for _, b in ipairs(o.belts) do
			table.insert(bands, { R + depth * b[1], R + depth * b[2], b[3] * dens, b[4] or { rock = 1 }, boulders = b.boulders })
		end
	else
		bands[1] = { beltIn, beltOut, (o.belt or 0) * dens, o.beltMix or { rock = 1 } }
	end
	local scattered = floor((o.density or 0) * dens * area(looseIn, edge))
	-- the planet's colour, the same every visit (so it can be drawn ahead
	-- of you on the highway before you arrive)
	local rng = love.math.newRandomGenerator(#name * 7919 + R)
	local hue = { 0.35 + rng:random() * 0.2, 0.45 + rng:random() * 0.2, 0.7 + rng:random() * 0.2 }
	if o.hue then hue = o.hue end
	local field
	field = {
		name = name,
		stationTrack = sd, stationTrack2 = o.track2 and R + depth * o.track2, surfaceMine = o.surfaceMine, city = o.city, cityScale = o.cityScale, traderPopulation = o.traders or 5,
		planetR = R, gas = o.gas, hue = hue, rocky = o.rocky, landable = o.landable, lumpy = o.lumpy, maria = o.maria, parent = o.parent,
		mix = o.mix or MIX.inner,
		rings = o.gas and bands or nil,
		-- what the build lays (below), for the system space's nav mesh to
		-- read the map's rock without building it (src/space_nav.lua)
		rockBands = bands, looseRock = { looseIn, edge - 150, scattered },
		enemies = o.enemies,
		spawn = { 0, sd - 800 },
		belt = { beltIn, beltOut },
		radius = edge,
		rockDrag = 0,
		build = function(game)
			local planet = o.gas and game:spawnGasGiant(0, 0, R, 290, 0.1, hue)
				or game:spawnPlanet(0, 0, R, 290, 0.1, o.rocky and Fields.rockShape(name, R, o.lumpy, o.maria), o.landable)
			if not o.gas then planet.hue = hue end
			planet.look = name
			if o.gas then planet.rings = bands end
			-- The catalogue drives both physical construction and remote navigation.
            local Locations=require('src.locations')
            for _,id in ipairs(field.stationIds) do Locations.spawnStation(game,id) end
            for _,id in ipairs(field.buoyIds) do
                local buoy=game:spawnBuoy(0,0,id);local m=Locations.get(id).motion
                local ox,oy=Fields.center(Locations.get(id).area)
                game:setOrbit(buoy,(m.cx or 0)+ox,(m.cy or 0)+oy,Locations.rate(m)*m.radius)
            end
            if o.extra then o.extra(game,R) end

			-- The belt (or rings), already circling with the current.
			for _, band in ipairs(bands) do
				local b1, b2 = band[1], band[2]
				local n = floor(band[3] * area(b1, b2))
				local placed = 0
				for _ = 1, n * 12 do
					if placed >= n then break end
					local kind = game:pickDebris(band[4])
					local radius = band.size and band.size() or game:debrisSize(kind)
					-- (a belt's boulders: { chance, smallest, largest })
					local bo = band.boulders
					if bo and random() < bo[1] then radius = bo[2] + random() * (bo[3] - bo[2]) end
					local a = random() * pi * 2
					local d = b1 + random() * (b2 - b1)
					local x, y = cos(a) * d, sin(a) * d
					-- ring ice is packed too densely to check every placement
					-- against every other piece; they're tiny, so let them be
					if (band.size or game:isClear(x, y, radius + 40)) and game:areaObjectClear(x, y, radius + 40)
						and game:rockLaneFree(x, y, radius) then
						local e = game:spawnDebris(kind, x, y, radius)
						local v = game:currentSpeed(d)
						e.body:setLinearVelocity(-sin(a) * v, cos(a) * v)
						placed = placed + 1
					end
				end
			end
			game:spawnAsteroids(scattered, looseIn)
			game:spawnContainers(T.fieldContainers, sd)
		end,
	}
	return field
end

-- Providence: the belt's other stop, across the Sun from Ceres. No
-- planet: a turning wheel station in a wide clear space kept by traffic
-- control, with only loose rock drifting in from the field. The mining is
-- next door in the Quarry (Fields.quarry), reached the way a moon is.
Fields.ring = {
	name = "Providence",
	spawn = { 0, 3800 * T.mapScale },
	radius = 26000 * T.mapScale,
	mix = MIX.belt,
	enemies = { { "swarmer", 2 }, { "interceptor", 1 } },
	build = function(game)
		for _,id in ipairs(Fields.ring.stationIds) do require("src.locations").spawnStation(game,id) end
		-- rock from well outside the hub to the edge, as thick as it was
		-- before the mining moved to the Quarry
		local S = T.mapScale
		local area = pi * ((26000 * S) ^ 2 - (9000 * S) ^ 2) / 1e6
		game:spawnAsteroids(floor(area * 0.18 * T.mapDensity), 9000 * S)
		-- and toward the edge, thickening to meet the belt outside
		-- (T.systemSpace.ring), with lanes cut through (Game:rockLaneFree)
		local outer = 26000 * 0.7 * S
		game:spawnAsteroids(floor(pi * ((26000 * S) ^ 2 - outer ^ 2) / 1e6 * T.beltEdgeDensity * T.mapDensity), outer)
		game:spawnContainers(T.fieldContainers, 6000)
	end,
}

-- Milliways: the cartel's grid in Pluto's system space; no planet, no beacons. The freeport sits
-- in a pocket of cleared ice with loose rock out to the edge.
Fields.milliways = {
	name = "Milliways",
	cartel = true,
	spawn = { 0, 3200 * T.mapScale },
	radius = 20000 * T.mapScale,
	mix = { ice = 7, rock = 3 },
	enemies = { { "sniper", 1 }, { "interceptor", 2 } },
	build = function(game)
		for _,id in ipairs(Fields.milliways.stationIds) do require("src.locations").spawnStation(game,id) end
		local S = T.mapScale
		local area = pi * ((20000 * S) ^ 2 - (6000 * S) ^ 2) / 1e6
		game:spawnAsteroids(floor(area * 0.12 * T.mapDensity), 6000 * S)
		game:spawnContainers(T.fieldContainers, 5000)
	end,
}

-- A quarry: a station's mining field, its own map off the edge of its
-- parent's (Fields.moons). Thick belt rock, a few huge rocks the drill
-- crews work, and an ore depot they haul back to.
local function quarryField(id, name, dark, clear)
	local f
	f = {
		miningAsteroids = {},
		name = name,
		dark = dark or nil,
		spawn = { 0, 3000 * T.mapScale },
		radius = 22000 * T.mapScale,
		mix = MIX.belt,
		enemies = { { "swarmer", 3 }, { "interceptor", 2 }, { "gunner", 2 } },
		build = function(game)
			for _,sid in ipairs(f.stationIds) do require("src.locations").spawnStation(game,sid) end
			-- (room round the drill rocks for the crews working them)
			game.rockKeepOut = {}
			for _,s in ipairs(f.miningAsteroids) do
				game:spawnGiantAsteroid(s.x,s.y,s.radius)
				game.rockKeepOut[#game.rockKeepOut + 1] = { s.x, s.y, s.radius + T.quarryDrillRoom }
			end
			-- thick rock from the depot's clear zone out to the edge, as
			-- thick as the belt round it in a belt system (with its lanes cut)
			local S, c = T.mapScale, clear or 4500
			local area = pi * ((22000 * S) ^ 2 - (c * S) ^ 2) / 1e6
			local thick = Fields.systemOf(game.fieldId) and T.quarryBeltDensity or 0.18
			game:spawnAsteroids(floor(area * thick * T.mapDensity), c * S)
			game:spawnContainers(T.fieldContainers, c)
		end,
	}
	for k = 0, 3 do
		local a, d = k / 4 * pi * 2 + 0.4, (8000 + (k % 2) * 4500) * T.mapScale
		f.miningAsteroids[#f.miningAsteroids + 1] = { x = cos(a) * d, y = sin(a) * d, radius = 900 + (k % 3) * 400 }
	end
	Fields[id] = f
end
quarryField("quarry", "Ring Quarry")
quarryField("ceres_quarry", "Ceres Quarry")
-- The Shoals: a dark quarry on the belt's orbit, between Ceres and Ring
-- Station, with its own mass driver. Pirate-run depots crush the rock
-- into steel, canisters and ammunition for the shadow economy.
-- The Shoals' shape: a settled channel through the rock. A rocky core with
-- drill rocks, a cleared ring road (the channel) the three stations circle
-- along, and a thick outer wall with more drill rocks, cut by one lane in
-- from the mass driver. The stations' orbit radius lives in world_layout.
local SHOALS = {
	radius = 34000,
	channel = { 9500, 16500 },     -- the cleared ring the stations travel
	orbit = 13000,                 -- where they ride in it
	lane = 1800,                   -- half-width of the driver's way in
	-- the drill rocks: an outer wall only (a dark grid mines for itself);
	-- the first `ice` of them are ice
	wall = { n = 5, d = 24000, r = { 1300, 1800 }, ice = 2 },
}
Fields.shoalsShape = SHOALS
Fields.shoals = {
	miningAsteroids = {},
	name = "Tombstone",
	cartel = true,
	radius = SHOALS.radius,
	spawn = { 0, -(SHOALS.channel[1] + 400) },   -- in the channel, inside the stations' track
	mix = MIX.belt,
	enemies = { { "swarmer", 2 }, { "interceptor", 2 }, { "gunner", 1 } },
	build = function(game)
		local f = Fields.shoals
		for _, sid in ipairs(f.stationIds) do require("src.locations").spawnStation(game, sid) end
		for _, src in ipairs(f.miningAsteroids) do game:spawnGiantAsteroid(src.x, src.y, src.radius) end
		-- a straight cut from the channel out to the cycler stop
		local dx, dy
		if f.cyclerStopId then
			local x, y = require("src.locations").position(f.cyclerStopId, game.universe and game.universe.clock or 0)
			local len = math.sqrt(x * x + y * y)
			dx, dy = x / len, y / len
		end
		local function open(x, y)
			local d = math.sqrt(x * x + y * y)
			if d > SHOALS.channel[1] and d < SHOALS.channel[2] then return true end
			if dx and d >= SHOALS.channel[1] and x * dx + y * dy > 0 and math.abs(x * dy - y * dx) < SHOALS.lane then return true end
			return false
		end
		-- dense rock everywhere that isn't the channel or the lane: a heavy
		-- core and a heavier outer wall, so the settlement reads as a pocket
		local function scatter(inner, outer, density)
			local area = pi * (outer ^ 2 - inner ^ 2) / 1e6
			local n, placed = floor(area * density * T.mapDensity), 0
			for _ = 1, n * 8 do
				if placed >= n then break end
				local kind = game:pickDebris()
				local radius = kind == "rock" and 28 + random() ^ 2 * 140 or game:debrisSize(kind)
				local a = random() * pi * 2
				local d = math.sqrt(inner ^ 2 + random() * (outer ^ 2 - inner ^ 2))
				local x, y = cos(a) * d, sin(a) * d
				if not open(x, y) and game:isClear(x, y, radius + 60) then game:spawnAsteroid(x, y, radius, kind); placed = placed + 1 end
			end
		end
		scatter(1500, SHOALS.channel[1] - 300, 0.9)
		scatter(SHOALS.channel[2] + 300, SHOALS.radius - 150, 0.5)
		game:spawnContainers(T.fieldContainers, SHOALS.channel[1])
	end,
}
do
	local f, rng = Fields.shoals, love.math.newRandomGenerator(4471)
	for _, ring in ipairs({ SHOALS.wall }) do
		for k = 0, ring.n - 1 do
			local a = k / ring.n * pi * 2 + 0.35 + rng:random() * 0.4
			-- keep the outer wall's drill rocks out of the driver's lane
			-- (a lone driver sits at -pi/2 + .6, see the driver block below)
			local off = (a - (-pi / 2 + .6) + pi) % (2 * pi) - pi
			if ring == SHOALS.wall and math.abs(off) < 0.3 then a = a + (off >= 0 and 0.3 or -0.3) end
			local d = ring.d * (0.9 + rng:random() * 0.2)
			f.miningAsteroids[#f.miningAsteroids + 1] = { x = cos(a) * d, y = sin(a) * d, radius = ring.r[1] + rng:random() * (ring.r[2] - ring.r[1]), ore = k < (ring.ice or 0) and "ice" or nil }
		end
	end
end

-- Antichthon: the Brand's farm country on Earth's orbit, behind the Sun.
-- Four stations in a cleared pocket, thin rock and ice out to the edge.
Fields.antichthon = {
	name = "Antichthon",
	cartel = true,
	spawn = { 0, 3000 * T.mapScale },
	radius = 24000 * T.mapScale,
	mix = { ice = 5, rock = 5 },
	enemies = { { "interceptor", 1 } },
	build = function(game)
		for _,id in ipairs(Fields.antichthon.stationIds) do require("src.locations").spawnStation(game,id) end
		local S = T.mapScale
		local area = pi * ((24000 * S) ^ 2 - (8000 * S) ^ 2) / 1e6
		game:spawnAsteroids(floor(area * 0.06 * T.mapDensity), 8000 * S)
		game:spawnContainers(T.fieldContainers, 5000)
	end,
}

-- Cordelia Drift: the cartel's grid in Uranus's system space; one freeport in cleared ice,
-- rock and ice out to the edge.
Fields.cordelia = {
	name = "Cordelia Drift",
	cartel = true,
	spawn = { 0, 3000 * T.mapScale },
	radius = 18000 * T.mapScale,
	mix = { ice = 6, rock = 4 },
	enemies = { { "sniper", 1 }, { "interceptor", 2 } },
	build = function(game)
		for _,id in ipairs(Fields.cordelia.stationIds) do require("src.locations").spawnStation(game,id) end
		local S = T.mapScale
		local area = pi * ((18000 * S) ^ 2 - (5500 * S) ^ 2) / 1e6
		game:spawnAsteroids(floor(area * 0.12 * T.mapDensity), 5500 * S)
		game:spawnContainers(T.fieldContainers, 5000)
	end,
}

-- Outposts: small bubbles out in a planet's system space, each holding one
-- minor station (two for Tombstone's yards), placed by hand where they make
-- sense (docs/world/station-roles.md). Each is a moon in all but name:
-- Fields.moons gets an entry (outpost = true), so it turns with the wheel,
-- stages, links and hands off like one; its station is in
-- src/world_layout.lua under the outpost's id.
--   parent  the planet whose space it is in
--   phase   its bearing from the planet at clock 0 (radians)
--   d       how far out (px); also its orbit in T.systemSpace
--   buoys   false: no buoy chain out to it, you fly the bearing
--   mix     its rock; density per million px^2 (before T.mapDensity)
--   clear   how far round the middle is kept clear of rock (px)
--   whale   the whale's middle, from the bubble's (docs/world/whale/README.md)
Fields.outposts = {
	-- Mercury (no moons: the outposts are its only bodies out there)
	perihelion = { parent = "mercury", name = "Perihelion", phase = 0.0, d = 150000, buoys = false, mix = { rock = 7, junk = 3 } },
	hollows = { parent = "mercury", name = "The Hollows", phase = 3.0, d = 110000, buoys = false, mix = { junk = 6, rock = 4 }, density = 0.08 },
	-- Venus
	ishtar = { parent = "venus", name = "Ishtar Watch", phase = 1.2, d = 120000, mix = { rock = 1 } },
	garde = { parent = "venus", name = "Garde du Corps", phase = 4.0, d = 150000, buoys = false, mix = { rock = 1 } },
	-- Earth: the Lagrange points 60 degrees either side of Luna, on its orbit
	lagrangian = { parent = "earth", name = "Earth-Moon L5", phase = 1.0 - math.pi / 3, d = 168000, mix = { junk = 5, rock = 5 }, density = 0.08 },
	fukasawa = { parent = "earth", name = "Earth-Moon L4", phase = 1.0 + math.pi / 3, d = 168000, buoys = false, mix = { junk = 3, rock = 7 } },
	graveyard = { parent = "earth", name = "The Graveyard", phase = 4.0, d = 120000, buoys = false, mix = { junk = 1 }, density = 0.14 },
	-- Mars
	liberty = { parent = "mars", name = "Liberty Gate", phase = 3.8, d = 200000, mix = { rock = 1 } },
	wanglou = { parent = "mars", name = "Wanglou", phase = 3.5, d = 140000, mix = { junk = 3, rock = 7 } },
	shubian = { parent = "mars", name = "Shubian", phase = 0.3, d = 170000, buoys = false, mix = { rock = 1 } },
	tianwen = { parent = "mars", name = "Tianwen", phase = 1.4, d = 190000, buoys = false, mix = { rock = 1 } },
	-- Ceres (in the band: the space holds still)
	okafor = { parent = "belt", name = "Okafor's rock", phase = 1.2, d = 130000, buoys = false, mix = { rock = 8, ice = 2 }, density = 0.3 },
	amalgamation = { parent = "belt", name = "Amalgamation claims", phase = 4.4, d = 100000, mix = { rock = 1 }, density = 0.3 },
	-- Providence
	tylers = { parent = "ring", name = "Tyler's Guard", phase = 1.25, d = 90000, mix = { rock = 1 }, density = 0.2 },
	temperance = { parent = "ring", name = "Temperance Bay", phase = 3.6, d = 130000, buoys = false, mix = { rock = 1 }, density = 0.3 },
	-- Tombstone: the salvage yard and the shipyard share one cleared spur
	spur = { parent = "shoals", name = "The Spur", phase = 2.4, d = 100000, mix = { rock = 9, junk = 1 }, density = 0.3, clear = 9000, cartel = true },
	-- Antichthon
	ark = { parent = "antichthon", name = "The Ark", phase = 0.6, d = 90000, buoys = false, mix = { ice = 7, rock = 3 }, cartel = true },
	backporch = { parent = "antichthon", name = "The Back Porch", phase = 3.4, d = 110000, buoys = false, mix = { ice = 6, rock = 4 }, density = 0.1, cartel = true },
	-- Jupiter
	kalachakra = { parent = "jupiter", name = "Kalachakra", phase = -0.4, d = 140000, buoys = false, mix = { rock = 1 } },
	upaya = { parent = "jupiter", name = "Upaya", phase = 2.5, d = 390000, buoys = false, mix = { rock = 8, ice = 2 }, density = 0.12 },
	mahakala = { parent = "jupiter", name = "Mahakala", phase = -1.45, d = 395000, mix = { rock = 1 } },
	-- Saturn
	elim = { parent = "saturn", name = "Elim", phase = 3.0, d = 210000, mix = { ice = 9, rock = 1 }, density = 0.12 },
	mizpah = { parent = "saturn", name = "Mizpah", phase = 0.2, d = 330000, buoys = false, mix = { ice = 6, rock = 4 } },
	raziel = { parent = "saturn", name = "Raziel", phase = -2.1, d = 470000, buoys = false, mix = { ice = 6, rock = 4 } },
	-- Uranus
	ragbone = { parent = "uranus", name = "Rag and Bone", phase = 0.6, d = 160000, buoys = false, mix = { junk = 6, ice = 4 }, density = 0.1 },
	noquarter = { parent = "uranus", name = "No Quarter", phase = 3.6, d = 280000, buoys = false, mix = { ice = 7, rock = 3 } },
	-- Neptune
	deadreckoning = { parent = "neptune", name = "Dead Reckoning", phase = -0.6, d = 300000, buoys = false, mix = { ice = 9, rock = 1 } },
	longitude = { parent = "neptune", name = "Longitude", phase = 2.4, d = 280000, buoys = false, mix = { ice = 8, rock = 2 } },
	-- Pluto: straight across the planet from Milliways, the whale and the lab
	-- where all four powers study it
	joint = { parent = "pluto", name = "Joint Research Station", phase = 1.3 + math.pi, d = 100000, mix = { ice = 7, rock = 3 }, clear = 9500,
		whale = { x = -400, y = -6500 } },   -- (its turning circle clear of the station's way out)
}
do
	local R = T.outpostRadius
	local ids = {}
	for id in pairs(Fields.outposts) do ids[#ids + 1] = id end
	table.sort(ids)
	-- (before the instance blueprints at the end of the list)
	local at = #Fields.list
	for i, id in ipairs(Fields.list) do if id == "asteroids" then at = i break end end
	for _, id in ipairs(ids) do
		local o = Fields.outposts[id]
		Fields.moons[id] = { parent = o.parent, period = 1, phase = o.phase, gap = o.d, outpost = true, buoys = o.buoys ~= false,
			cartel = o.cartel, color = { 0.7, 0.7, 0.72 } }
		T.systemSpace[o.parent].orbits[id] = o.d
		table.insert(Fields.list, at, id)
		at = at + 1
		Fields[id] = {
			name = o.name,
			outpost = true,
			cartel = o.cartel,
			spawn = { 0, 3000 * T.mapScale },
			radius = R,
			mix = o.mix,
			whale = o.whale,
			build = function(game)
				if o.whale then
					game:spawnWhale(o.whale.x, o.whale.y)
				end
				for _, sid in ipairs(Fields[id].stationIds) do require("src.locations").spawnStation(game, sid) end
				local inner = o.clear or 5500
				local area = pi * (R ^ 2 - inner ^ 2) / 1e6
				game:spawnAsteroids(floor(area * (o.density or 0.05) * T.mapDensity), inner)
				game:spawnContainers(math.max(1, floor(T.fieldContainers / 3)), inner)
			end,
		}
	end
end

-- Authored industrial sites, shared by the catalogue and the simulation.
function Fields.miningSources(area)
 local f=Fields[area];local sources={}
 if f.landable then sources[1]={x=0,y=0,radius=f.planetR,planet=true,ore=f.drillOre} end
 for _,source in ipairs(f.miningAsteroids or {}) do sources[#sources+1]=source end
 return sources
end

-- The solid worlds from Enceladus up to Mars are sized on one curve from their
-- real widths, R = 9000 * (real / Mars's) ^ 0.312, so they stay in order and
-- all look big beside a cycler. Venus, Earth, the giants and Mars's two
-- moons are set by hand.
-- Each planet's map. Planet sizes are as set; how roomy a map is comes
-- from depth, and its character from density, mix and belt.
Fields.mercury = planetField({ name = "Mercury", R = 8100, depth = 15000, hue = { 0.387, 0.58, 0.873 }, rocky = true, lumpy = 0,
	density = 0.07, mix = { junk = 3, rock = 7 }, belt = 1.1,
	enemies = { { "gunner", 2 }, { "swarmer", 2 } } })
Fields.venus = planetField({ name = "Venus", R = 14300, depth = 18000,
	density = 0.1, mix = MIX.inner, belt = 1.1, track2 = 0.8,   -- second station orbit, out past the belt
	enemies = { { "gunner", 2 }, { "swarmer", 3 } } })
Fields.earth = planetField({ name = "Earth", R = 15000, depth = 18000,
	density = 0.1, mix = MIX.inner, belt = 1.1, track2 = 0.8,   -- second station orbit, out past the belt
	enemies = { { "brawler", 2 }, { "sniper", 2 }, { "gunner", 2 } } })
Fields.mars = planetField({ name = "Mars", R = 9000, depth = 17000, hue = { 0.85, 0.38, 0.24 },   -- rust red
	density = 0.005, mix = { junk = 7, rock = 1 },
	belt = 0.025, beltMix = { junk = 7, rock = 1 }, traders = 9,
	enemies = { { "gunner", 2 }, { "interceptor", 2 } },
	extra = function(game, R) if game.field.ladderId then game:spawnHeavenLadder(0, 0, R + 1100) end end })
-- The asteroid belt: Ceres in the middle and rock everywhere.
-- Close in, Ceres's own ice and rock; out past the station track, the belt
-- proper, all rock, thickening toward the edge of the map.
Fields.belt = planetField({ name = "Ceres", R = 4900, depth = 20000, hue = { 0.466, 0.641, 0.849 }, rocky = true, landable = true, lumpy = 0.15,
	density = 0.12, mix = { rock = 1 },
	-- (the outer one thickening toward the belt it meets past the edge, T.systemSpace.belt)
	belts = { { 0.06, 0.4, 0.9, { ice = 1, rock = 1 } }, { 0.7, 1, T.beltEdgeDensity, { rock = 1 }, boulders = T.systemSpace.belt.ring[1].big } },
	enemies = { { "swarmer", 3 }, { "interceptor", 2 }, { "brawler", 1 } } })
-- Ceres's surface drill brings up ice; its rock is mined in the Ceres Quarry.
Fields.belt.drillOre = "ice"
Fields.jupiter = planetField({ name = "Jupiter", R = 45000, depth = 22000, gas = true,
	hue = { 0.85, 0.65, 0.45 },
	-- ring stretched out to the edge (x2.43 from the surface); stations
	-- orbit inside it
	density = 0.08, mix = MIX.giant, track = 0.4, rings = { { 0.485, 0.97, density = 1.5 } },
	city = true, cityScale = 2,
	enemies = { { "brawler", 3 }, { "sniper", 2 }, { "interceptor", 3 } } })
Fields.saturn = planetField({ name = "Saturn", R = 45000, depth = 34000, gas = true,
	hue = { 0.9, 0.8, 0.55 },
	density = 0.08, mix = { ice = 6, rock = 4 }, track = 0.71,   -- in the Cassini division
	track2 = 0.2,   -- second station orbit, inside the faint C ring
	-- C ring (faint), B ring (dense, the odd big chunk), the Cassini
	-- division, then the A ring (medium)
	-- (stretched x1.617 from the surface so the A ring meets the edge)
	rings = { { 0.243, 0.404, density = 0.5 }, { 0.404, 0.679, density = 3, big = 0.03 }, { 0.744, 0.97, density = 2 } },
	enemies = { { "gunner", 3 }, { "sniper", 2 }, { "swarmer", 3 } } })
Fields.uranus = planetField({ name = "Uranus", R = 30000, depth = 20000, gas = true,
	hue = { 0.55, 0.85, 0.9 },
	-- ring stretched out to the edge (x2.43); stations orbit inside it
	density = 0.09, mix = MIX.ice, track = 0.45, rings = { { 0.606, 0.97, density = 2 } },
	city = true,
	enemies = { { "interceptor", 3 }, { "sniper", 2 } } })
Fields.neptune = planetField({ name = "Neptune", R = 30000, depth = 20000, gas = true,
	hue = { 0.35, 0.5, 0.95 },
	density = 0.09, mix = { ice = 9, rock = 1 }, -- four dense rings, well out from the planet, in pairs: a wider ring
	-- then a thin one just outside it, twice
	-- (stretched x1.183 so the outer pair meets the edge; stations in the
	-- wide gap between the pairs)
	track = 0.7,
	rings = { { 0.399, 0.461, density = 6 }, { 0.564, 0.590, density = 6 }, { 0.822, 0.885, density = 6 }, { 0.951, 0.97, density = 6 } },
	enemies = { { "brawler", 3 }, { "interceptor", 3 }, { "sniper", 2 } } })

-- The moons' maps (see Fields.moons). Airless bodies retain their rocky
-- silhouettes; infrastructure can be added separately without replacing them.
Fields.luna = planetField({ name = "Luna", R = 7300, depth = 15000, rocky = true, lumpy = 0, maria = 6, parent = "earth",
	hue = { 0.62, 0.62, 0.6 }, density = 0.08, mix = { rock = 7, junk = 3 }, belt = 0.6,
	enemies = { { "gunner", 2 }, { "swarmer", 2 } } })
Fields.phobos = planetField({ name = "Phobos", surfaceMine = true, R = 1400, depth = 9000, rocky = true, landable = true, parent = "mars",
	hue = { 0.5, 0.42, 0.38 }, density = 0.04, mix = { rock = 1 }, belt = 0.45, beltIn = 0.15, beltOut = 0.4 })
Fields.deimos = planetField({ name = "Deimos", surfaceMine = true, R = 800, depth = 9000, rocky = true, landable = true, parent = "mars",
	hue = { 0.55, 0.48, 0.42 }, density = 0.035, mix = { rock = 1 }, belt = 0.3, beltIn = 0.15, beltOut = 0.4 })
Fields.io = planetField({ name = "Io", R = 7400, depth = 14000, parent = "jupiter", rocky = true, lumpy = 0,
	hue = { 0.85, 0.65, 0.25 }, density = 0.035, mix = { rock = 7, junk = 3 }, belt = 0.15,
	enemies = { { "gunner", 2 }, { "interceptor", 1 } } })
Fields.callisto = planetField({ name = "Callisto", R = 8100, depth = 16000, parent = "jupiter", rocky = true, lumpy = 0,
	hue = { 0.48, 0.45, 0.42 }, density = 0.08, mix = { rock = 6, ice = 3, junk = 1 }, belt = 0.4,
	enemies = { { "swarmer", 2 }, { "gunner", 2 } } })
Fields.enceladus = planetField({ name = "Enceladus", R = 4000, depth = 13000, parent = "saturn", rocky = true, lumpy = 0,
	hue = { 0.72, 0.85, 0.9 }, density = 0.09, mix = { ice = 9, junk = 1 },
	belt = 0.7, beltMix = { ice = 1 },
	enemies = { { "interceptor", 2 } } })
Fields.pluto = planetField({ name = "Pluto", R = 6500, depth = 16000, rocky = true, lumpy = 0,
	hue = { 0.65, 0.52, 0.45 }, density = 0.06, mix = { ice = 8, rock = 2 },
	belt = 0.35, beltMix = { ice = 1 },
	enemies = { { "sniper", 1 }, { "interceptor", 2 } } })
Fields.europa = planetField({ name = "Europa", R = 7100, depth = 15000, parent = "jupiter", rocky = true, lumpy = 0,
	hue = { 0.85, 0.8, 0.7 }, density = 0.08, mix = { ice = 8, rock = 2 }, belt = 0.8,
	enemies = { { "interceptor", 2 }, { "sniper", 1 } } })
Fields.ganymede = planetField({ name = "Ganymede", R = 8300, depth = 17000, parent = "jupiter", rocky = true, lumpy = 0,
	hue = { 0.6, 0.58, 0.55 }, density = 0.08, mix = { ice = 5, rock = 5 }, belt = 0.8,
	enemies = { { "brawler", 2 }, { "gunner", 2 } } })
Fields.titan = planetField({ name = "Titan", R = 8300, depth = 17000, parent = "saturn",
	hue = { 0.9, 0.62, 0.3 }, density = 0.07, mix = { ice = 6, rock = 4 }, belt = 0.7,
	enemies = { { "gunner", 2 }, { "sniper", 2 } } })
Fields.titania = planetField({ name = "Titania", R = 5700, depth = 14000, parent = "uranus", rocky = true, lumpy = 0,
	hue = { 0.62, 0.64, 0.67 }, density = 0.07, mix = { ice = 6, rock = 3, junk = 1 },
	belt = 0.45, beltMix = { ice = 7, rock = 3 },
	enemies = { { "interceptor", 2 }, { "gunner", 1 } } })
Fields.triton = planetField({ name = "Triton", R = 6800, depth = 15000, parent = "neptune", rocky = true, lumpy = 0,
	hue = { 0.75, 0.8, 0.85 }, density = 0.09, mix = { ice = 9, rock = 1 }, belt = 0.8,
	enemies = { { "interceptor", 3 }, { "sniper", 1 } } })

-- The transit lane: built from game.trip (see Game:launchTrip).
-- Each planet's system space (src/system_space.lua): the open space its
-- moons' maps sit in (its rock and buoys are laid the same
-- every visit; only the wrecks and bases out in it are saved).
for planet, sys in pairs(T.systemSpace) do
	Fields["space_" .. planet] = { name = Fields[planet].name .. " space", spawn = { 0, 0 }, radius = sys.radius,
		transit = true, space = planet, build = function(game) game:buildSystemSpace(planet) end }
end

Fields.lane = {
	name = "In transit",
	spawn = { 0, 0 },
	radius = 1e6,
	transit = true,
	build = function(game) game:buildLane() end,
}

-- Stable authored station IDs. Display names may change without changing
-- these references. Factory calls pass these IDs explicitly to each body.
local WorldLayout=require('src.world_layout')
function Fields.configureLocations(area)
	local F = Fields[area]
	-- (a cycler's hull map lays out its own: src/cyclers.lua)
	if F.configure then return F.configure() end
	F.locations, F.stationIds, F.buoyIds = {}, {}, {}
 F.ladderId,F.ladderIds=nil,nil
	local function add(id, name, kind, motion, spin, destination)
		local full = kind=="station" and id or area .. "/" .. id
		F.locations[#F.locations + 1] = { id = full, area = area, name = name, kind = kind,
			motion = motion, spin = spin, destination = destination }
		return full
	end
    F.navigation=WorldLayout.navigation[area] or {}
    local entries={}
    for _,entry in ipairs(WorldLayout.stations[area] or {}) do if entry.enabled~=false then entries[#entries+1]=entry end end
    -- A planet can have a second station orbit (track2): entries with
    -- orbit=2 ride it, and each orbit spaces its own stations evenly.
    local function orbitOf(entry) return (entry.orbit==2 and F.stationTrack2) and 2 or 1 end
    local orbitCount={0,0}
    for _,entry in ipairs(entries) do if not entry.adapter and (not entry.motion or entry.motion.type=='orbit') then local k=orbitOf(entry);orbitCount[k]=orbitCount[k]+1 end end
    F.stations={}
    local orbitIndex={0,0}
    for i,entry in ipairs(entries) do
        local id=assert(entry.id,'station needs a stable id')
        local motion,spin=entry.motion,entry.spin
        if entry.position then
            local p=entry.position
            if F.stationTrack and not p.fixed then
                local radius=math.sqrt(p.x*p.x+p.y*p.y)
                assert(radius>0,'orbiting station must be outside the planet centre')
                motion={type='orbit',radius=radius,phase=math.atan2(p.y,p.x),surface=F.planetR}
            elseif p.rate then
                -- no planet: stations circling their common centre at a set rate (rad/s)
                local radius=math.sqrt(p.x*p.x+p.y*p.y)
                motion={type='orbit',radius=radius,phase=math.atan2(p.y,p.x),rate=p.rate}
            else motion={type='fixed',x=p.x,y=p.y} end
        end
        local wheel=entry.wheel or {900,120}
        local layout=entry.layout or require('src.stations').ringId(wheel[1],wheel[2])
        if entry.adapter=='surface_mine' then
            local outline=Fields.rockShape(F.name,F.planetR,F.lumpy,F.maria).outline
            local x,y=0,math.huge
            for j=1,#outline,2 do if outline[j+1]<y then x,y=outline[j],outline[j+1] end end
            motion=motion or {type='fixed',x=x,y=y-100};spin=spin or 0
        elseif entry.adapter=='cloud' then
            local tunnel=require('src.stations').CITY_TUNNEL
            local top,bottom=F.planetR-60-tunnel,F.planetR-F.planetR/13+tunnel+100
            motion=motion or {type='cloud',a=-pi/2+.35,r=(top+bottom)/2,
                up=math.max(0,(top-bottom)/2*.85),across=T.cityDriftAcross,
                upPeriod=T.cityDriftUp,acrossPeriod=T.cityDriftAcrossPeriod,phase=area=='jupiter' and .7 or 2.1}
            layout=entry.layout or 'city_'..(F.cityScale or 1)
        elseif F.stationTrack and (not motion or motion.type=='orbit') then
            local k=orbitOf(entry)
            orbitIndex[k]=orbitIndex[k]+1
            local n=orbitIndex[k]
            motion=motion or {type='orbit',radius=entry.radius or (k==2 and F.stationTrack2 or F.stationTrack),surface=F.planetR,
                phase=entry.phase or -.8+(n-1)*pi*2/math.max(1,orbitCount[k])}
            spin=spin or (n==1 and .05 or -.05)
        else
            motion=motion or {type='fixed',x=0,y=0};spin=spin or .04
        end
        F.stations[i]=entry.name or id
        F.stationIds[i]=add(id,F.stations[i],'station',motion,spin)
        local place=F.locations[#F.locations]
        -- Out of any planet's well (quarries, dark grids) nothing holds a
        -- station still: the whole station, core and all, slowly tumbles
        -- (drift), on top of whatever its rotors do with spin. Each one
        -- at its own rate, alternating direction.
        if not F.stationTrack and not F.planetR and not entry.adapter then
            local rates=T.freeStationDrift
            place.drift=entry.drift or (i%2==1 and 1 or -1)*rates[(i-1)%#rates+1]
        end
        place.layout,place.wheel,place.adapter=layout,wheel,entry.adapter
        place.marketId=entry.marketId or WorldLayout.defaults.marketId
        -- what this station offers and makes belong to the place, not its design
        place.services,place.facilities=entry.services,entry.facilities
        place.food=entry.food
        place.reserves=entry.reserves
        -- a logistics hub: its planet's depot and trunk-freight terminal
        place.hub=entry.hub
        -- residential: passenger demand and resident storage (src/passengers.lua)
        place.residential=entry.residential
        -- a moon's customs: the one way its goods leave and arrive
        place.customs=entry.customs
        -- a freeport's full market and any stake cap set by hand (src/station_services.lua, src/stakes.lua)
        place.fullMarket,place.stakeCap=entry.fullMarket,entry.stakeCap
        -- labels from the station review (docs/world/station-roles.md): what it is and how big
        place.role,place.size=entry.role,entry.size
        place.arms=entry.arms   -- guns set by hand (src/station_arms.lua)
        -- a clone bay (src/clones.lua; world_layout's defaults)
        place.cloneBay=entry.cloneBay==true
        place.primary,place.uses=entry.primary,{trade=true,mining=true,patrol=true}
        for purpose,enabled in pairs(entry.uses or {}) do place.uses[purpose]=enabled end
    end
    local function home(purpose)
        local candidates={}
        for _,place in ipairs(F.locations) do
            if place.uses[purpose] then candidates[#candidates+1]=place end
        end
        table.sort(candidates,function(a,b)
            if not not a.primary~=not not b.primary then return not not a.primary end
            return a.id<b.id
        end)
        return candidates[1] and candidates[1].id
    end
    F.tradeHome,F.miningHome=home('trade'),home('mining')
    local population=F.navigation.population or {}
    F.alifeTraders=F.tradeHome and not F.surfaceMine and (population.hauler~=nil and population.hauler or population.trader~=nil and population.trader or F.traderPopulation) or nil

	-- The Heaven-Ladder (Mars): one station with four elevator anchors as its
	-- access points, each a location (and a travel-graph node) of its own.
	-- The first is the station's identity; the others say accessOf it, so
	-- routes to the Ladder end at whichever anchor is nearest, and all four
	-- share its storage and market, with independent anchor hangars (see Game:spawnHeavenLadder).
	if area == "mars" and F.planetR and WorldLayout.specials.heavenLadder.enabled~=false then
		local LR = F.planetR + 1100
		F.ladderIds = {}
		for k = 0, 3 do
			local a = (k * 2 + 1) / 8 * pi * 2
			local lid = add(WorldLayout.specials.heavenLadder.access[k+1],
				k == 0 and "Heaven-Ladder" or ("Heaven-Ladder anchor " .. (k + 1)), "station",
				{ type = "orbit", radius = LR, phase = a, rate = -T.elevatorSpin }, 0)
			local place = F.locations[#F.locations]
			-- the anchors turn with the ring, against the planet's current
			place.heading,place.layout,place.uses,place.radial = a,"ladder_anchor",{patrol=true},true
            place.marketId=WorldLayout.specials.heavenLadder.marketId
            place.food=WorldLayout.specials.heavenLadder.food
            if k==0 then place.facilities=WorldLayout.specials.heavenLadder.facilities;place.hub=WorldLayout.specials.heavenLadder.hub;place.uses.trade=true;place.uses.mining=true end
			if k > 0 then place.accessOf = F.ladderIds[1] end
			F.ladderIds[k + 1] = lid
		end
		F.ladderId = F.ladderIds[1]
	end

	-- (a planetless hub such as Providence lays out buoys given a radius)
	if F.stationTrack or type(F.navigation.buoys)=='table' then
        local specs=F.navigation.buoys
        local count=type(specs)=="table" and #specs or assert(specs,"rotating region needs a buoy definition: "..area)
        assert(count>=2,"rotating regions need at least two navigation buoys")
        for i=1,count do
            local spec=type(specs)=='table' and specs[i] or {}
            F.buoyIds[i]=add(spec.id or ('trade_buoy_'..string.char(96+i)),spec.name or ('Trade buoy '..i),'buoy',
                {type='orbit',radius=spec.radius or F.stationTrack,surface=F.planetR,
                 phase=spec.phase or -.8+pi/2+(i-1)*pi*2/count},spec.spin or 0)
            local place=F.locations[#F.locations]
            place.prop=spec.prop
            if place.prop==nil then place.prop=F.navigation.buoyProp end
            if place.prop==nil then place.prop=WorldLayout.defaults.buoyProp end
            place.scale,place.heading=spec.scale or 1,spec.heading or 0
		end
	end
	if Fields.orbits[area] then
		-- (planet maps had mass drivers here, firing ships into planet
		-- lanes; cyclers replaced them)
		-- The planet's cycler node: where a route changes onto the cyclers
		-- (src/travelgraph.lua G.transit works the trip out from the
		-- schedule). Not a place anyone flies to: a ship leaves for its
		-- hull straight from the station (or wherever) it was at before it,
		-- over the nav mesh to where it meets the hull, and off the far
		-- end flies straight on to the place after it (src/alife.lua start,
		-- src/npc_cycler.lua). Its position, on the map's edge, is only a
		-- fallback for code that wants a point for "the planet's cyclers".
		-- (There used to be eight of these round the edge, flown to and
		-- waited at; they went once the nav mesh covered the whole space.)
		F.cyclerStopIds = {}
		do
			local sid = add("cycler_stop", "Cyclers", "moon_gate",
				{ type = "orbit", radius = F.radius, phase = pi / 2 + 0.6, rate = 0 })
			local place = F.locations[#F.locations]
			place.cycler, place.space = true, Fields.systemOf(area)
			F.cyclerStopIds[1] = sid
		end
		F.cyclerStopId = F.cyclerStopIds[1]
	end
	do -- moon gates (also the Quarry's, off Providence, which has no planet)
		local function gate(to, moon, back)
			local m = Fields.moons[moon]
			add("to_" .. to, "Departure to " .. Fields[to].name, "moon_gate",
				{ type = "orbit", radius = F.radius, phase = m.phase + (back and pi or 0), rate = 0 }, nil, to)
		end
		-- (in a system space only moons outside it, the cartel grids, keep
		-- a gate)
		for _, moon in ipairs(Fields.moonsOf(area)) do
			if not Fields.systemOf(moon) then gate(moon, moon, false) end
		end
		-- In a system space there are no gates to fly through: a departure
		-- is the point on the map's edge facing the body it's for, turning
		-- with the wheel. Ships fly off the edge there and on along the
		-- buoys (src/system_space.lua). Not shown on the map.
		local planet = Fields.systemOf(area)
		local moon = Fields.moons[area]
		if planet then
			local P = T.moonOrbitPeriod
			local ways = {}
			if moon then ways[1] = moon.parent else
				local bodies = Fields.systemBodies(planet, true)
				for i = 2, #bodies do ways[#ways + 1] = bodies[i] end
			end
			for _, sister in ipairs(moon and Fields.siblingMoons(area) or {}) do ways[#ways + 1] = sister end
			for _, to in ipairs(ways) do
				-- (none between bodies of one map on the nav mesh: it's all
				-- open space, flown straight across: Fields.oneMap)
				if Fields.oneMap(area, to) then goto nextWay end
				local ax, ay, bx, by = Fields.spaceEnds(area, to, 0)
				add("to_" .. to, "Departure to " .. Fields[to].name, "moon_gate",
					-- (turning with the wheel, but a belt's space holds still:
					-- a Providence gate that turned anyway drifted round the
					-- map's edge, away from its chain, and ships flew to the
					-- wrong side of the map and jumped when they left it)
					{ type = "orbit", radius = F.radius, phase = math.atan2(by - ay, bx - ax),
						rate = P and P > 0 and not T.systemSpace[planet].still and 2 * pi / P or 0 }, nil, to)
				F.locations[#F.locations].space = planet
				::nextWay::
			end
			moon = nil
		elseif moon then gate(Fields.laneEnd(area), area, true) end
		-- Sister corridors sit on their true bearing, nudged along the edge
		-- so no two exits' arcs overlap (the planet's stays where it is).
		if moon then
			local sep = T.departArc / F.radius * 2.5
			local function d(a, b) return (b - a + pi) % (2 * pi) - pi end
			local fixed, ways = moon.phase + pi, {}
			for _, sister in ipairs(Fields.siblingMoons(area)) do
				ways[#ways + 1] = { id = sister, a = (Fields.moonLink(area, sister)) }
			end
			for _ = 1, 40 do
				for i, w in ipairs(ways) do
					local k = d(fixed, w.a)
					if math.abs(k) < sep then w.a = fixed + (k >= 0 and sep or -sep) end
					for j = i + 1, #ways do
						local o = ways[j]
						local e = d(w.a, o.a)
						if math.abs(e) < sep then
							local push = (sep - math.abs(e)) / 2 * (e >= 0 and 1 or -1)
							w.a, o.a = w.a - push, o.a + push
						end
					end
				end
			end
			for _, w in ipairs(ways) do
				add("to_" .. w.id, "Departure to " .. Fields[w.id].name, "moon_gate",
					{ type = "orbit", radius = F.radius, phase = w.a, rate = 0 }, nil, w.id)
			end
		end
	end
 F.drillIds={}
 for i,source in ipairs(Fields.miningSources(area)) do
  F.drillIds[i]=add('drill/'..i,'Drill site '..i,'mining_site',
   {type='mining',x=source.x,y=source.y,radius=source.radius,planet=source.planet,home=source.home or F.miningHome})
 end
 -- forward bases out in this planet's system space (Fields.setBaseNodes):
 -- a node each, where the base is (the planet is the space's origin, so a
 -- point out there is a point in this map's frame, past its edge)
 -- (x, y on the wheel at clock 0: the node turns with the moons, at their
 -- rate, so it keeps its place among them; a still space doesn't turn)
 local sys=T.systemSpace[area]
 local P=T.moonOrbitPeriod
 local wheel=(sys and not sys.still and P and P>0) and pi*2/P or 0
 for _,b in ipairs(Fields.baseNodes[area] or {}) do
  add('base/'..b[1],b[5] or 'Forward base','waypoint',{type='orbit',radius=math.sqrt(b[3]^2+b[4]^2),phase=math.atan2(b[4],b[3]),rate=wheel})
  F.locations[#F.locations].sat=b[1]
 end
 -- the planet's acceleration gate to deadspace (data/gates.lua), fixed
 local gate=require('data.gates')[area]
 F.gateId=nil
 if gate then
  local a=math.rad(gate.angle)
  F.gateId=add('gate',gate.name,'waypoint',{type='fixed',x=math.cos(a)*gate.dist,y=math.sin(a)*gate.dist})
  F.locations[#F.locations].gate=true
 end
 F.holdingId=nil
 if #F.stationIds==0 and #F.buoyIds==0 then
  F.holdingId=add('holding','Holding position','waypoint',{type='fixed',x=F.spawn and F.spawn[1] or 0,y=F.spawn and F.spawn[2] or 0})
 end
 -- Population defaults depend on available navigation, not an exact buoy count.
 F.alifeSecurity=Fields.orbits[area] and F.tradeHome and #F.buoyIds>=2 and {patrol=population.patrol or 2,pirate=population.pirate or 1} or nil
 WorldLayout.connect(F)

end

-- Wildcat hideouts (src/wildcats.lua, src/sites.lua): not places of their
-- own but a wildcat site's map, put into its planet's system space for as
-- long as the site lasts, at a spot picked when it opens (Sites.spawn). They
-- sit out past the outermost moon: from T.hideoutGap beyond its map to
-- T.hideoutSpread further, on a bearing whose run in from the planet's edge
-- clears every moon. Each space is made big enough to hold them.
Fields.hideouts = {}
local HIDEOUT_R = 16000 * T.mapScale
Fields.hideoutRadius = HIDEOUT_R
-- How far out a planet's hideouts can be: nearest and furthest centre.
function Fields.hideoutRing(planet)
	local sys = T.systemSpace[planet]
	local reach = Fields[planet].radius
	for _, m in ipairs(Fields.moonsOf(planet)) do
		local d = sys.orbits[m]
		if d then reach = math.max(reach, d + Fields[m].radius) end
	end
	local near = reach + T.hideoutGap + HIDEOUT_R
	return near, near + T.hideoutSpread
end
for planet, sys in pairs(T.systemSpace) do
	local _, far = Fields.hideoutRing(planet)
	sys.radius = math.max(sys.radius, far + HIDEOUT_R + T.hideoutGap)
	-- (a belt's band of rock runs `half` of the final radius either side of
	-- its centre line, leaving the top and bottom of the space open)
	for _, band in ipairs(sys.ring or {}) do
		if band.across and band.half then band[2] = band.half * sys.radius end
	end
end
-- A spot for a new hideout off planet: a bearing on the wheel (at clock 0)
-- and a distance, clear of the moons, the straight run in from the planet
-- and the hideouts already there (taken: { {a, d}, ... }). rand() gives
-- 0..1. Nil when none of the tries fits.
function Fields.hideoutSpot(planet, rand, taken)
	local sys = T.systemSpace[planet]
	if not sys then return nil end
	local near, far = Fields.hideoutRing(planet)
	local moons = {}
	for _, m in ipairs(Fields.moonsOf(planet)) do
		local d = sys.orbits[m]
		if d then moons[#moons + 1] = { x = cos(Fields.moons[m].phase) * d, y = sin(Fields.moons[m].phase) * d, r = Fields[m].radius } end
	end
	for _ = 1, 40 do
		local a, d = rand() * 2 * pi, near + rand() * (far - near)
		local ux, uy = cos(a), sin(a)
		local ok = true
		for _, m in ipairs(moons) do
			local t = math.max(0, m.x * ux + m.y * uy)
			if (m.x - ux * t) ^ 2 + (m.y - uy * t) ^ 2 < (m.r + HIDEOUT_R + T.spaceBuoySpacing) ^ 2 then ok = false break end
		end
		for _, h in ipairs(taken or {}) do
			if ok and (cos(h[1]) * h[2] - ux * d) ^ 2 + (sin(h[1]) * h[2] - uy * d) ^ 2 < (HIDEOUT_R * 2 + T.hideoutGap) ^ 2 then ok = false end
		end
		if ok then return a, d end
	end
end
-- A hideout's map: the site's own pocket (src/sites.lua builds what's in it).
function Fields.hideoutField(id, planet, siteId, name)
	local f
	f = {
		hideout = true, site = siteId, pocket = 1, parent = planet,
		name = name or (Fields[planet].name .. " hideout"),
		spawn = { 0, 6000 * T.mapScale },
		radius = HIDEOUT_R,
		mix = MIX.belt,
		build = function(game)
			local S = T.mapScale
			local area = pi * ((16000 * S) ^ 2 - (3500 * S) ^ 2) / 1e6
			game:spawnAsteroids(floor(area * 0.05 * T.mapDensity), 3500 * S)
			local Sites = require("src.sites")
			local site = game.universe and Sites.list(game.universe)[siteId]
			if site then Sites.build(game, site, 1) end
		end,
	}
	return f
end
-- Forward bases out in system space as travel-graph nodes of their planet's
-- map (src/satellites.lua Sat.syncNodes): list is { {satId, planet, x, y,
-- name}, ... }, exactly the ones there are. Each planet touched gets its
-- places rebuilt and its navigation version set from the bases' places,
-- so the route thread (src/worker_jobs.lua), given the same list, agrees.
Fields.baseNodes = {}
function Fields.baseNodeId(planet, satId) return planet .. "/base/" .. satId end
-- (rebuilding a map's places bumps its version as a number: it's put back
-- to the base first, then named after what's out in the space)
local function rebuildNav(planet)
	local f = Fields[planet]
	f.navBase = f.navBase or f.navigationVersion
	f.navigationVersion = f.navBase
	require("src.locations").rebuild(planet)
	local sig = {}
	for _, id in ipairs(Fields.hideoutsOf(planet)) do sig[#sig + 1] = Fields[id].navigationVersion .. id end
	for _, b in ipairs(Fields.baseNodes[planet] or {}) do sig[#sig + 1] = ("base@%s@%.0f@%.0f"):format(b[1], b[3], b[4]) end
	f.navigationVersion = #sig > 0 and (f.navBase .. "|" .. table.concat(sig, ",")) or f.navBase
end
function Fields.setBaseNodes(list)
	local want = {}
	for _, b in ipairs(list) do
		want[b[2]] = want[b[2]] or {}
		table.insert(want[b[2]], b)
	end
	local function same(a, b)
		if #(a or {}) ~= #(b or {}) then return false end
		for i, x in ipairs(a or {}) do
			local y = b[i]
			if x[1] ~= y[1] or x[3] ~= y[3] or x[4] ~= y[4] or x[5] ~= y[5] then return false end
		end
		return true
	end
	local planets = {}
	for p in pairs(want) do planets[p] = true end
	for p in pairs(Fields.baseNodes) do planets[p] = true end
	for planet in pairs(planets) do
		if Fields[planet] and not same(Fields.baseNodes[planet], want[planet]) then
			Fields.baseNodes[planet] = want[planet]
			rebuildNav(planet)
		end
	end
end
-- Put exactly these hideouts in their spaces: list is { {id, planet, a, d,
-- siteId, name}, ... }. The ones not in it go. Each area touched gets its
-- places rebuilt and a navigation version named after the hideouts in it,
-- so the route thread (src/worker_jobs.lua), given the same list, agrees.
function Fields.setHideouts(list)
	local L = require("src.locations")
	local want, touched = {}, {}
	for _, h in ipairs(list) do want[h[1]] = h end
	for planet, ids in pairs(Fields.hideouts) do
		for i = #ids, 1, -1 do
			local id = ids[i]
			local h = want[id]
			if not h or h[2] ~= planet or Fields.moons[id].phase ~= h[3] or T.systemSpace[planet].orbits[id] ~= h[4] then
				table.remove(ids, i)
				Fields.moons[id], Fields[id] = nil, nil
				T.systemSpace[planet].orbits[id] = nil
				for pid, place in pairs(L.byId) do if place.area == id then L.byId[pid] = nil end end
				L.byArea[id] = nil
				touched[planet] = true
			end
		end
	end
	for _, h in ipairs(list) do
		local id, planet, a, d = h[1], h[2], h[3], h[4]
		if not Fields[id] and T.systemSpace[planet] then
			Fields[id] = Fields.hideoutField(id, planet, h[5], h[6])
			Fields.moons[id] = { parent = planet, period = 1, phase = a, gap = d, hideout = true, color = { 0.85, 0.5, 0.3 } }
			T.systemSpace[planet].orbits[id] = d
			Fields.hideouts[planet] = Fields.hideouts[planet] or {}
			table.insert(Fields.hideouts[planet], id)
			table.sort(Fields.hideouts[planet])
			touched[planet] = true
			L.rebuild(id)
			-- (named after where it is: a cached graph of a hideout of the
			-- same id somewhere else, in another universe, is never reused)
			Fields[id].navigationVersion = ("hideout@%.6f@%.1f"):format(a, d)
		end
	end
	-- (a planet's map that's loaded builds or drops their regions:
	-- Game:syncRegions; and the nav mesh's version, src/space_nav.lua, is
	-- kept by it, so it's counted before anything rebuilds)
	if next(touched) then Fields.hideoutsVersion = (Fields.hideoutsVersion or 0) + 1 end
	for planet in pairs(touched) do rebuildNav(planet) end
end

for _,area in ipairs(Fields.list) do Fields.configureLocations(area) end

return Fields
