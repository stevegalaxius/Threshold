--[[
	Gas giants and what lives in them: the crush below the cloud tops,
	cloud cities drifting round the planet, and the Heaven-Ladder.

	Added to Game by src/game.lua: require("src.game_giants")(Game).
]]

local T = require("src.tuning")
local softBoundary=require("src.soft_boundary")
local Ship = require("src.ship")
local AI = require("src.ai")
local Fields = require("src.fields")
local Locations = require("src.locations")
local events = require("src.events")
local data = require("src.data")
local Stations = require("src.stations")

local sqrt, cos, sin, pi, max, min, abs, random, floor = math.sqrt, math.cos, math.sin, math.pi, math.max, math.min, math.abs, love.math.random, math.floor

local Sides = require("src.side_maps")

return function(Game)

-- Gas giants -----------------------------------------------------------------

-- A gas giant: the same turning field as a planet, but nothing solid at
-- the middle. Inside its radius the crush builds with depth.
function Game:spawnGasGiant(x, y, radius, flow, swirl, hue)
	local body = love.physics.newBody(self.world, x, y, "static")
	local e = { kind = "planet", gas = true, invulnerable = true, id = self:nextId(), radius = radius, body = body,
		hue = hue or { 0.85, 0.65, 0.45 } }
	body:setUserData(e)
	table.insert(self.entities, e)
	-- the crush starts at the first band drawn inside the cloud tops
	-- (the bands step in by 1/13 of the radius; see drawPlanet)
	self.well = { x = x, y = y, radius = radius, flow = flow, swirl = swirl, gas = true, planet = e, crushStart = radius / 13 }
	return e
end

-- Cloud cities -----------------------------------------------------------------

local function wrapAngle(a) return (a + pi) % (2 * pi) - pi end

-- Where a cloud city's drift has it now, and the angle round the planet.
function Game:cityTarget(e)
	if e.locationId then return Locations.position(e.locationId, self.universe.clock) end
	local w, d, t = self.well, e.drift, self.universe.clock
	local rr = d.r + d.up * sin(t / d.upPeriod * pi * 2 + d.phase)
	local aa = d.a + d.across * sin(t / d.acrossPeriod * pi * 2 + d.phase * 0.7) / d.r
	return w.x + cos(aa) * rr, w.y + sin(aa) * rr, aa
end

-- Move each cloud city along its drift: a slow loop round its spot, set as
-- a velocity so ships docking with it ride along.
function Game:updateCities(dt)
	local w = self.well
	if not w then return end
	for _, e in ipairs(self.entities) do
		local d = e.drift
		if d and not e.removed then
			local tx, ty, aa = self:cityTarget(e)
			local x, y = e.body:getPosition()
			e.body:setLinearVelocity((tx - x) / dt, (ty - y) / dt)
			e.body:setAngularVelocity(wrapAngle(aa + pi / 2 - e.body:getAngle()) / dt)
		end
	end
end

-- A cloud city: a fixed platform hanging in a gas giant's cloud tops, at
-- angle a round the planet, with its docking tunnel just under the tops.
-- It doesn't turn or drift. You dock by flying into either end of the
-- tunnel (dock.both); the clamp is in the middle. k: size (1 or 2).
function Game:spawnCloudCity(a, k, locationId, layoutId)
	k = k or 1
	local w = self.well
	local TH = Stations.CITY_TUNNEL
	-- It floats in the layer between the cloud tops and the crush, drifting
	-- slowly round a fixed spot: across (along the clouds) and up and down,
	-- never above the tops or into the crush. See Game:updateCities.
	local top, bottom = w.radius - 60 - TH, w.radius - w.crushStart + TH + 100
	local mid = (top + bottom) / 2
	local r = mid
	local body = love.physics.newBody(self.world, w.x + cos(a) * r, w.y + sin(a) * r, "kinematic")
	body:setAngle(a + pi / 2)                -- local -y points out to space
	self.stationCount = (self.stationCount or 0) + 1
	local n = self.stationCount
	local names = self.field and self.field.stations
	-- the layout (src/stations.lua): a station { } with this id in the
	-- data or the mods folder (say, from the Shipyard) replaces it
	local id = layoutId or Stations.cityId(k)
	if not data.stations[id] then
		local _, err = data.defineStation(Stations.city(k))
		if err then error(err) end
	end
	local def = data.stations[id]
	local e = { kind = "station", city = true, invulnerable = true, id = self:nextId(), body = body,
		def = def, key = ("%s/runtime_station_%d"):format(self.fieldId or "?", n), locationId = locationId,
		name = names and names[n] or "Cloud city", radius = 1680 * k,
		cloudY = def.haze or (-TH - 60),
		drift = { a = a, r = mid, up = max(0, (top - bottom) / 2 * 0.85), across = T.cityDriftAcross,
			upPeriod = T.cityDriftUp, acrossPeriod = T.cityDriftAcrossPeriod, phase = random() * pi * 2 } }
	e.docks = {}
	for _, d in ipairs(def.docks) do
		local c = {}
		for kk, v in pairs(d) do c[kk] = v end
		table.insert(e.docks, c)
	end
	e.dock = e.docks[1]
	self:armStation(e)
	if locationId then
		local location = Locations.get(locationId)
		e.key, e.name = location.id, location.name
	end
	local sx, sy, sa = self:cityTarget(e)
	body:setPosition(sx, sy)
	body:setAngle(sa + pi / 2)
	for _, part in ipairs(def.parts) do
		if part.collide ~= false then
			for _, t in ipairs(part.tris) do
				local a2 = math.abs((t[3] - t[1]) * (t[6] - t[2]) - (t[5] - t[1]) * (t[4] - t[2]))
				if a2 > 4 then
					local f = love.physics.newFixture(body, love.physics.newPolygonShape(t))
					f:setFriction(0.5)
					f:setRestitution(0.1)
					f:setUserData(e)
				end
			end
		end
	end
	body:setUserData(e)
	table.insert(self.entities, e)
	if locationId then self:bindLocation(e, locationId) end
	return e
end

function Game:updateCrush(dt)
	local w = self.well
	if not w or not w.gas then return end
	for _, e in ipairs(self.entities) do
		local b = e.body
		if not e.removed and not e.dead and b:getType() == "dynamic" then
			local x, y = b:getPosition()
			local r = sqrt((x - w.x) ^ 2 + (y - w.y) ^ 2)
			local cs = w.crushStart or T.crushStart
			local depth = (w.radius - cs - r) / T.crushDepth
			if r < w.radius then
				-- thickening air all the way down, crushing past crushStart
				local thick = min(1, (w.radius - r) / (cs + T.crushDepth))
				local vx, vy = b:getLinearVelocity()
				local m = b:getMass()
				b:applyForce(-vx * T.crushDrag * 0.3 * thick * m, -vy * T.crushDrag * 0.3 * thick * m)
			end
			if depth > 0 then
				depth = min(1, depth)
				local vx, vy = b:getLinearVelocity()
				local m = b:getMass()
				b:applyForce(-vx * T.crushDrag * depth * m, -vy * T.crushDrag * depth * m)
				if e.kind == "ship" then
					self:damage(e, T.crushDamage * depth * depth * dt, nil, "crushed")
					if e == self.player and (self.crushWarn or 0) < self.time then
						self.crushWarn = self.time + 3
						self:toast(depth > 0.5 and "HULL BUCKLING" or "PRESSURE RISING", 1.4)
					end
				elseif depth > 0.6 then
					self:remove(e)
				end
			end
		end
	end
end

-- The Heaven-Ladder ----------------------------------------------------------

-- An orbital ring of radius R round (cx, cy), cut by gaps to fly through,
-- turning slowly against the planet's current (Game:updateRotors spins it
-- from the clock). Four elevator anchors (data/stations/ladder_anchor.lua)
-- sit where the tethers come up from the surface and turn with the ring,
-- which runs through them; each has a dock and berths for the traffic
-- waiting on the Ladder. Turning: -T.elevatorSpin radians a second (about
-- 50 px/s at the rim), anticlockwise on screen where the current runs clockwise.
function Game:spawnHeavenLadder(cx, cy, R)
	local w = self.well
	local surface = w and w.radius or R - 1000
	local thick, gaps, gapW = 100, 8, 700   -- thick: half the ring's depth (the anchors' channel is 110 each side)
	local gapA = gapW / R
	local segments = {}
	for i = 0, gaps - 1 do
		local a1 = (i + 0.5) / gaps * pi * 2 + gapA / 2
		local a2 = (i + 1.5) / gaps * pi * 2 - gapA / 2
		local n = math.ceil((a2 - a1) * R / 400)
		for k = 0, n - 1 do
			local b1, b2 = a1 + (a2 - a1) * k / n, a1 + (a2 - a1) * (k + 1) / n
			local e = self:addStructure({
				cx + cos(b1) * (R - thick), cy + sin(b1) * (R - thick),
				cx + cos(b2) * (R - thick), cy + sin(b2) * (R - thick),
				cx + cos(b2) * (R + thick), cy + sin(b2) * (R + thick),
				cx + cos(b1) * (R + thick), cy + sin(b1) * (R + thick),
			}, { role = "ladder" })
			-- the gate lights at each end of an arc, either side of a gap
			e.gate = (k == 0 and 1 or 0) + (k == n - 1 and 2 or 0)
			-- lit windows, in districts: each arc is cut into modules of
			-- different lengths, and each module is housing (a dense warm
			-- grid), industry (one sparse amber strip), a greenhouse (a
			-- green band on the planet side), a sign (a short cyan run) or
			-- dark; within a module some rooms are out. Deterministic, so
			-- the ring looks the same every visit.
			local function hash(...)
				local h = 2166136261
				for _, v in ipairs({ ... }) do h = (h * 16777619 + v * 2654435761) % 4294967296 end
				return h
			end
			local wins = {}
			local step = 34 / R                      -- one window's pitch, as an angle
			local rows = { -0.75, -0.45, -0.15, 0.15, 0.45, 0.75 }
			local t = b1 + step
			local m = 0
			while t < b2 - step do
				m = m + 1
				local h = hash(i, k, m)
				local len = 3 + h % 9                 -- windows in this module
				local kind = math.floor(h / 16) % 10   -- 0-4 housing, 5-6 industry, 7 greenhouse, 8 sign, 9 dark
				local lit = 0.55 + (math.floor(h / 256) % 40) / 100
				for j = 0, len - 1 do
					local tj = t + j * step
					if tj > b2 - step then break end
					for r, off in ipairs(rows) do
						local show, col
						if kind <= 4 then
							show, col = r >= 2 and r <= 5, (hash(i, k, m, j, r) % 100 < lit * 100) and 1 or nil
						elseif kind <= 6 then
							show, col = r == 3 and j % 2 == 0, 4
						elseif kind == 7 then
							show, col = r <= 2, 2
						elseif kind == 8 then
							show, col = r == 4 and j < 4, 3
						end
						if show and col then
							local rr = R + off * thick
							wins[#wins + 1] = { cx + cos(tj) * rr, cy + sin(tj) * rr, col }
						end
					end
				end
				t = t + (len + 1 + math.floor(h / 4096) % 3) * step   -- a gap of bulkhead between modules
			end
			e.windows = wins
			e.body:setType("kinematic")
			segments[#segments + 1] = e
		end
	end
	self.ladder = { segments = segments, spin = -T.elevatorSpin, cx = cx, cy = cy }
	-- the elevators: still anchors on the ring, tethers down to the surface
	for i = 0, 3 do
		local a = (i * 2 + 1) / gaps * pi * 2
		local ux, uy, nx, ny = cos(a), sin(a), -sin(a), cos(a)
		local tw = 24
		local top = R - 560   -- the anchor's tether head
		local tether = self:addStructure({
			cx + ux * surface + nx * tw, cy + uy * surface + ny * tw,
			cx + ux * top + nx * tw, cy + uy * top + ny * tw,
			cx + ux * top - nx * tw, cy + uy * top - ny * tw,
			cx + ux * surface - nx * tw, cy + uy * surface - ny * tw,
		}, { role = "tether" })
		-- built where it is at clock 0; it turns with the ring
		tether.body:setType("kinematic")
		segments[#segments + 1] = tether
		-- One economic station, four physical access locations. The canonical
		-- key shares storage and markets; hangars use each access location ID.
		-- Game:locationEntity picks the nearest when given a position.
		local ids = self.field and self.field.ladderIds
		local id = ids and ids[i + 1]
		local st = self:spawnStation("ladder_anchor", cx + ux * R, cy + uy * R, 0, false, id)
		st.accessIndex = i + 1
		if id then
			-- carried round on its location's orbit (src/fields.lua), facing out
			self:setOrbit(st, cx, cy, -T.elevatorSpin * R)
		else
			st.body:setAngle(a)
		end
		if id then
			-- each anchor is its own location; the station record is the Ladder's
			st.key = ids[1]
			st.name = require("src.locations").get(ids[1]).name .. (" (anchor %d)"):format(i + 1)
		end
	end
end

end
