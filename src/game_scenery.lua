--[[
	Part of Game (src/game.lua), split out by subject; added with
	require("src.game_scenery")(Game) at the end of src/game.lua.

	Fixed scenery: stations (rotors, guns, grudges, drone bays), buoys,
	orbits, structures, lane buoys and the field's scattered asteroids.
]]

local data = require("src.data")
local T = require("src.tuning")
local Ship = require("src.ship")
local Combat = require("src.combat")
local Stations = require("src.stations")
local Weapons = require("src.weapons")
local AI = require("src.ai")
local Fields = require("src.fields")
local Locations = require("src.locations")
local Aggression = require("src.aggression")
local History = require("src.simulation_history")
local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

return function(Game)


-- A wheel station (the classic 2001 shape): a round ring joined to a
-- central hub by spokes, turning slowly. R is the ring's centre line, tube
-- its thickness. The ring collides as many short pieces, but is drawn as a
-- smooth circle. Indestructible, and kinematic so it turns without being
-- pushed around, unless simulated: then it's a very heavy dynamic body that
-- gravity and collisions act on like anything else.
function Game:spawnWheelStation(x, y, R, tube, spin, simulated, locationId)
	-- the wheel's layout as parts (src/stations.lua); a station { } with
	-- the same id in data or mods replaces it
	local id = Stations.ringId(R, tube)
	if not data.stations[id] then
		local _, err = data.defineStation(Stations.ring(R, tube))
		if err then error(err, 0) end
	end
	return self:spawnStation(id, x, y, spin, simulated, locationId)
end

-- A station from its definition (data.stations): every colliding part
-- is solid, and the part tagged dock is the docking module.
function Game:spawnStation(id, x, y, spin, simulated, locationId)
	Game.buildYield()
	local def = data.stations[id]
	local body = love.physics.newBody(self.world, x, y, simulated and "dynamic" or "kinematic")
	-- Box2D puts a body turning slower than about 0.035 rad/s to sleep,
	-- which zeroes its spin: a slow wheel would stop dead after half a second
	body:setSleepingAllowed(false)
	body:setAngle(random() * pi * 2)
	body:setAngularVelocity(def.rotors and 0 or spin or 0.04)
	-- Authored stations receive an explicit location ID below. Runtime
	-- editor/debug stations have temporary keys and are not catalogue entries.
	self.stationCount = (self.stationCount or 0) + 1
	local n = self.stationCount
	local names = self.field and self.field.stations
	local e = { kind = "station", invulnerable = true, id = self:nextId(), body = body,
		def = def, role = def.role,
		key = ("%s/runtime_station_%d"):format(self.fieldId or "?", n),
		name = names and names[n] or ((self.field and self.field.name or "") .. " Station " .. n) }
	-- The dock (see Game:updateDocking): x1..x2 its extent out from the
	-- centre along +x, hw its half-width. Ships that fly into the capture
	-- zone in front of its door are pulled inside.
	e.docks = {}
	for _, d in ipairs(def.docks) do
		local copy = {}
		for k, v in pairs(d) do copy[k] = v end
		table.insert(e.docks, copy)
	end
	e.dock = e.docks[1]
	e.radius = def.radius
	-- the dock module is solid too; ships only get inside by being pulled in
	local function solid(b, part, ox, oy)
		for _, t in ipairs(part.tris) do
			local a2 = math.abs((t[3] - t[1]) * (t[6] - t[2]) - (t[5] - t[1]) * (t[4] - t[2]))
			if a2 > 4 then
				local f = love.physics.newFixture(b, love.physics.newPolygonShape(
					t[1] - ox, t[2] - oy, t[3] - ox, t[4] - oy, t[5] - ox, t[6] - oy))
				f:setFriction(0.5)
				f:setRestitution(0.1)
				f:setUserData(e)
			end
		end
	end
	-- rotors (def.rotors): their parts on kinematic bodies of their own,
	-- pivoting on the core; Game:updateRotors keeps them turning
	if def.rotorParts then
		e.rotors = {}
		for name, r in pairs(def.rotors) do
			local px, py = r.x or 0, r.y or 0
			local rb = love.physics.newBody(self.world, body:getWorldPoint(px, py))
			rb:setType("kinematic")
			rb:setSleepingAllowed(false)
			rb:setUserData(e)
			for _, part in ipairs(def.rotorParts[name]) do
				if part.collide ~= false then solid(rb, part, px, py) end
			end
			table.insert(e.rotors, { name = name, body = rb, x = px, y = py, spin = r.spin or spin or 0.04, fixed = r.spin ~= nil, over = r.over, phase = random() * pi * 2 })
		end
	end
	for _, part in ipairs(def.parts) do
		if part.collide ~= false and not part.rotor then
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
	self:armStation(e, locationId)
	local R = def.radius
	if simulated then
		-- hundreds of times a battleship's mass, and no drag
		local m = 300000
		body:setMassData(0, 0, m, m * R * R)
		body:setLinearDamping(0)
		body:setAngularDamping(0)
		body:setAngularVelocity(def.rotors and 0 or spin or 0.04)
	end
	body:setUserData(e)
	table.insert(self.entities, e)
	if locationId then self:bindLocation(e, locationId) end
	return e
end

-- Turn every station's rotors: each pivot rides the core, and its angle
-- comes from the clock, so it needs nothing saved.
function Game:updateRotors()
	local clock = self.universe and self.universe.clock or self.time
	-- the Heaven-Ladder's ring (src/game_giants.lua): its arcs turn about the planet
	local ladder = self.ladder
	if ladder then
		local a = (ladder.spin * clock) % (pi * 2)
		local c, s = cos(a), sin(a)
		local x = ladder.cx - (ladder.cx * c - ladder.cy * s)
		local y = ladder.cy - (ladder.cx * s + ladder.cy * c)
		for _, e in ipairs(ladder.segments) do
			if not e.removed then
				e.body:setTransform(x, y, a)
				e.body:setAngularVelocity(ladder.spin)
			end
		end
	end
	for _, e in ipairs(self.entities) do
		-- a cycler's hull: its heading comes from its schedule, so every
		-- map that shows it agrees
		if e.course and not e.removed then
			local Cyclers = require("src.cyclers")
			e.body:setAngle(Cyclers.course(e.course, clock))
			e.body:setAngularVelocity(Cyclers.turning(e.course, clock))
		end
		if e.rotors and not e.removed then
			local b = e.body
			local a, av = b:getAngle(), b:getAngularVelocity()
			for _, r in ipairs(e.rotors) do
				local x, y = b:getWorldPoint(r.x, r.y)
				r.body:setPosition(x, y)
				r.body:setAngle(a + r.phase + r.spin * clock)
				r.body:setLinearVelocity(b:getLinearVelocityFromWorldPoint(x, y))
				r.body:setAngularVelocity(av + r.spin)
			end
		end
	end
end

-- Station turrets (def.turrets): each fires its weapon module like a
-- ship's turret, with endless ammo and power, at whatever
-- Game:stationHostile says. The station itself is the gun's owner, so it
-- carries the few fields Weapons.fire reads off a ship.
local STATION_MULT = { primaryFireRate = 1, primaryDamage = 1, missileDamage = 1, ramDamage = 1 }
local ENDLESS = { __index = function() return math.huge end }
local GRUDGE_TIME = 30        -- seconds a station stays angry at whoever shot it
local RETARGET = 0.4          -- seconds between each turret's target checks
local STATION_DRONE_REACH = 5000   -- how near a target a station's drone bays launch at
Game.STATION_DRONE_REACH = STATION_DRONE_REACH

function Game:armStation(e, locationId)
	local list = {}
	-- a station of the world is armed as itself (src/station_arms.lua);
	-- one with no place (an editor preview) as its design says
	local guns = locationId and require("src.station_arms").of(locationId) or e.def.turrets or {}
	for _, t in ipairs(guns) do
		local m = data.modules[t.module]
		if m and m.weapon then
			-- missile, torpedo and drone launchers are fixed bays: they
			-- point one way (heading, or straight out from the centre);
			-- missiles curve round to the target, drones fly off to it
			local bay = m.family == "bay"
			local out = (t.x == 0 and t.y == 0) and 0 or math.atan2(t.y, t.x)
			table.insert(list, { slot = { x = t.x, y = t.y }, module = m, w = m.weapon,
				group = "primary", bay = bay,
				ammo = data.ammoFor(m), ammoOptions = data.ammoOptions(m),
				cooldown = random() * 0.5, think = random() * RETARGET,
				mount = bay and "bay" or "turret", turn = math.rad(t.turn or 90),
				aim = bay and (t.heading and math.rad(t.heading) or out) or random() * pi * 2 })
		end
	end
	if #list == 0 then return end
	e.weapons = list
	e.stats = { mult = STATION_MULT }
	-- real rounds, out of the station's magazine (src/station_arms.lua):
	-- the same table offline fire and the refill use, so a long fight
	-- empties it; one with no place (an editor preview) has endless
	if locationId then e.cargo = require("src.station_arms").magazine(self.universe, locationId)
	else e.cargo = setmetatable({}, ENDLESS) end
	e.power = math.huge
	e.intent = Ship.emptyIntent()
	e.color = e.color or e.def.color        -- its drones' paint
	e.grudge = e.grudge or setmetatable({}, { __mode = "k" })
end

-- Would this station shoot at o? Only at aggression: anyone who has shot
-- the station lately, or a raider or scripted enemy that has lately opened
-- fire on someone else. A pirate just passing by is left alone, which is
-- also all the offline simulation can know about (it has no stations).
function Game:stationHostile(st, o)
	if o.kind ~= "ship" or o.dead or o.removed or o.dockState or o.driverProtected or o.unpiloted
		or Combat.allied(self.universe, st, o) then return false end
	-- the player: by standing with the owner and local heat (saved, so
	-- it holds across saves and while you're away, cooling on the clock)
	if Combat.controller(o).isPlayer then
		local Rep = require("src.reputation")
		return Rep.hostile(Rep.stationAttitude(self.universe, st.key or st.locationId))
	end
	-- a station's drones (any station's) are never its targets
	if o.drone and o.owner and o.owner.kind == "station" then return false end
	-- a ship that shot the station lately: the saved aggression ring
	-- (src/aggression.lua), which offscreen fights and dispatch read too,
	-- so the grudge survives saves and map changes. Ships with no record
	-- (scripted enemies) fall back on the station's own short memory.
	local who = History.entityId(o)
	if who and st.locationId then
		local u = self.universe
		local hit = Aggression.find(u, who, st.locationId, self:areaAt(st.body:getPosition()), u.clock)
		if hit and u.clock - hit.lastAt < GRUDGE_TIME then return true end
	end
	local g = st.grudge and st.grudge[o]
	if g and self.time - g < GRUDGE_TIME then return true end
	return Combat.sceneEnemy(o) and o.aggressedAt ~= nil and self.time - o.aggressedAt < GRUDGE_TIME
end

function Game:updateStationGuns(dt)
	for _, st in ipairs(self.entities) do
		if st.kind == "station" and st.weapons and not st.removed then
			local sa = st.body:getAngle()
			for _, slot in ipairs(st.weapons) do
				slot.cooldown = max(0, slot.cooldown - dt)
				Weapons.arm(st, slot, dt)
				local wx, wy = Ship.hardpoint(st, slot.slot)
				-- (a drone's "range" is how far it flies on launch; a drone
				-- bay launches at anything inside STATION_DRONE_REACH)
				local range = slot.w.kind == "drone" and STATION_DRONE_REACH or Weapons.range(slot)
				-- now and then, the nearest hostile in reach
				slot.think = slot.think - dt
				local tg = slot.target
				if slot.think <= 0 or (tg and (tg.dead or tg.removed or tg.dockState)) then
					slot.think = RETARGET
					tg = nil
					local best = range * range
					for _, o in ipairs(self.entities) do
						if o.kind == "ship" and self:stationHostile(st, o) then
							local ox, oy = o.body:getPosition()
							local d = (ox - wx) ^ 2 + (oy - wy) ^ 2
							if d < best then tg, best = o, d end
						end
					end
					slot.target = tg
				end
				if tg then
					-- lead the target by the shot's flight time (lasers hit
					-- at once; missiles steer themselves)
					local tx, ty = tg.body:getPosition()
					local kind = slot.ammo and data.items[slot.ammo].family or slot.w.kind
					if not data.LASERS[kind] and kind ~= "missile" and slot.ammo then
						local speed = data.items[slot.ammo].shot.speed
						local vx, vy = tg.body:getLinearVelocity()
						local svx, svy = st.body:getLinearVelocityFromWorldPoint(wx, wy)
						local t = sqrt((tx - wx) ^ 2 + (ty - wy) ^ 2) / max(1, speed)
						tx, ty = tx + (vx - svx) * t, ty + (vy - svy) * t
					end
					local want = Ship.wrapAngle(math.atan2(ty - wy, tx - wx) - sa)
					local err = Ship.wrapAngle(want - slot.aim)
					local cone = 0.06
					if slot.mount == "bay" then
						-- fixed: missiles launch whichever way the target is
						-- (they steer); torpedoes only down the bay's line
						cone = (kind == "missile" or kind == "drone") and math.huge or 0.15
					else
						local step = slot.turn * dt
						slot.aim = Ship.wrapAngle(slot.aim + max(-step, min(step, err)))
					end
					if math.abs(err) < cone then
						st.intent.aimX, st.intent.aimY = tx, ty
						st.lock = tg
						Weapons.fire(self, st, slot, dt)
					end
				end
			end
		end
	end
end

-- A navigation buoy: a marker that nothing collides with (it has no
-- fixtures), usually set on a track with setOrbit.
function Game:spawnBuoy(x, y, locationId)
	local body = love.physics.newBody(self.world, x, y, "kinematic")
	local e = { kind = "buoy", invulnerable = true, id = self:nextId(), body = body, radius = 24, blink = random() }
	body:setUserData(e)
	table.insert(self.entities, e)
	if locationId then
  local def,scale=Locations.buoyDefinition(locationId)
  e.propId,e.propScale=Locations.get(locationId).prop,scale or 1
  e.def=def
  if def then e.radius=def.radius*e.propScale end
  self:bindLocation(e,locationId)
 end
	return e
end

-- Put a kinematic body (a station) on a fixed circular track around
-- (cx, cy), moving at speed px/s (positive is clockwise on screen, the way
-- the planet's well turns). Not simulated: it just follows the track.
function Game:setOrbit(e, cx, cy, speed)
	local x, y = e.body:getPosition()
	local r = sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
	e.orbit = { cx = cx, cy = cy, r = r, angle = math.atan2(y - cy, x - cx), rate = speed / r }
end

-- Stations far from you out of the physics, and back in as you near
-- them. A station is hundreds of fixtures, and an orbiting one moves every
-- one of them through Box2D's broad phase each step: with a planet's moons
-- in its map (T.mergedMoons) that was most of a step, even for a map
-- beside you. Nothing out there needs them solid: live ships are only
-- woken within T.alifeFar of you, and ships docked are out of the physics
-- already. A station still has its place, and it's still drawn.
function Game:streamStations()
	local fx, fy
	if self.sideScene then
		fx, fy = self.focus and self.focus.x, self.focus and self.focus.y
	elseif self.player and not self.player.dead and self.player.body and not self.player.body:isDestroyed() then
		fx, fy = self.player.body:getPosition()
	end
	if not fx then return end
	local out2, in2 = T.stationStreamOut, T.stationStreamIn
	for _, e in ipairs(self.entities) do
		if e.kind == "station" and not e.removed and e.body and not e.body:isDestroyed() then
			local x, y = e.body:getPosition()
			local d = sqrt((x - fx) ^ 2 + (y - fy) ^ 2) - (e.radius or 0)
			local out
			if e.streamedOut then out = d > in2 else out = d > out2 end
			if out ~= (e.streamedOut or false) then
				e.streamedOut = out or nil
				e.body:setActive(not out)
				if out then e.body:setLinearVelocity(0, 0); e.body:setAngularVelocity(0) end
				for _, r in ipairs(e.rotors or {}) do if r.body and not r.body:isDestroyed() then r.body:setActive(not out) end end
			end
		end
	end
end

function Game:updateOrbits(dt)
	for _, e in ipairs(self.entities) do
		local o = e.orbit
		if o and not e.removed then
			local tx, ty
			if e.locationId then
				tx, ty, o.angle = Locations.position(e.locationId, self.universe.clock)
				if e.kind == "station" then
					local want = Locations.heading(e.locationId, self.universe.clock)
					local diff = (want - e.body:getAngle() + pi) % (2 * pi) - pi
					if math.abs(diff) > 0.05 then
						-- far off its heading (built for another clock, e.g. on
						-- load): snap to it. Turning there in one step spun the
						-- station so fast its hull hit docked ships at 150,000 px/s.
						e.body:setAngle(want)
						e.body:setAngularVelocity(0)
					else
						e.body:setAngularVelocity(diff / dt)
					end
				end
			else
				o.angle = o.angle + o.rate * dt
				tx, ty = o.cx + cos(o.angle) * o.r, o.cy + sin(o.angle) * o.r
			end
			local x, y = e.body:getPosition()
			if e.streamedOut then
				-- (out of the physics while far from you, Game:streamStations:
				-- Box2D moves it no more, so it's set on its track)
				e.body:setPosition(tx, ty)
			elseif (tx - x) ^ 2 + (ty - y) ^ 2 > 200 ^ 2 then
				-- far off its track: jump there rather than close the gap in
				-- one step at an enormous speed
				e.body:setPosition(tx, ty)
				e.body:setLinearVelocity(0, 0)
			else
				-- velocity that lands it exactly on the track this step
				e.body:setLinearVelocity((tx - x) / dt, (ty - y) / dt)
			end
		end
	end
end

-- A static, indestructible piece of station: one convex polygon (world
-- coordinates, up to 8 points). Each piece is its own entity, so the AI
-- steers around pieces rather than the whole station.
function Game:addStructure(verts, opts)
	local cx, cy = 0, 0
	local n = #verts / 2
	for i = 1, #verts, 2 do cx, cy = cx + verts[i] / n, cy + verts[i + 1] / n end
	local r = 0
	for i = 1, #verts, 2 do r = max(r, sqrt((verts[i] - cx) ^ 2 + (verts[i + 1] - cy) ^ 2)) end
	local body = love.physics.newBody(self.world, 0, 0, "static")
	local e = { kind = "structure", invulnerable = true, id = self:nextId(), verts = verts,
		cx = cx, cy = cy, radius = r, role = opts and opts.role, body = body, blink = random() * 10 }
	local f = love.physics.newFixture(body, love.physics.newPolygonShape(verts))
	f:setFriction(0.5)
	f:setRestitution(0.1)
	f:setUserData(e)
	body:setUserData(e)
	table.insert(self.entities, e)
	return e
end

-- The whale at Pluto (docs/world/whale/README.md): dead, solid, turning
-- slowly where it is. It collides with exactly what's drawn: the edge of its
-- skin and each metal tip, as chains along the same points
-- (data/whale/shape.lua), like a landable planet's outline. A "structure",
-- so ships steer round it and nothing damages or mines it. Kinematic, so it
-- turns without being pushed; its angle follows the clock, so it's where it
-- should be whenever the map is built.
function Game:spawnWhale(x, y)
	Game.buildYield()
	local shape = require("data.whale.shape")
	local body = love.physics.newBody(self.world, x, y, "kinematic")
	local e = { kind = "structure", role = "whale", invulnerable = true, id = self:nextId(), body = body,
		cx = 0, cy = 0, radius = shape.blocks[1][3] }
	for _, pts in ipairs({ shape.outline, unpack(shape.tips) }) do
		local f = love.physics.newFixture(body, love.physics.newChainShape(true, pts))
		f:setFriction(0.6)
		f:setRestitution(0.15)
		f:setUserData(e)
	end
	body:setAngle(T.whaleSpin * (self.universe and self.universe.clock or 0))
	body:setAngularVelocity(T.whaleSpin)
	body:setUserData(e)
	table.insert(self.entities, e)
	return e
end

-- Whether a rock of radius r may be laid at (x, y) as the map is built: off
-- a belt map's cleared lanes (Fields.beltLanes) and out of any room kept
-- round its drill rocks (rockKeepOut: { x, y, r }).
-- In a belt planet's own map: the buoy chains to the cyclers' arcs
-- start here, from the hub out to the edge, and run on through the space
-- beyond (Game:buildSystemSpace), so the way out to board reads as one.
function Game:spawnLaneBuoys()
	local id = self.fieldId
	if Fields.systemOf(id) ~= id or not require("src.cyclers").laneFoot(id) then return end
	self.spaceBuoys = self.spaceBuoys or {}
	local R, s0 = self.arenaRadius or Fields[id].radius, 9000 * T.mapScale
	-- (closer together than out in the space: the map is small)
	local count = max(1, floor((R - s0) / (T.spaceBuoySpacing / 2.5)))
	for _, side in ipairs({ 1, -1 }) do
		local a = side * pi / 2
		for k = 0, count do
			-- The first two buoys each way sit among the hub's orbiting
			-- stations and only cluttered them: they're still where the chain
			-- starts, but unseen, and the next one's lights reach only outward.
			local shown = k >= T.laneBuoysHidden
			local arms = shown and { { ra = a, a = a } } or {}
			if k > T.laneBuoysHidden then arms[#arms + 1] = { ra = a + pi, a = a + pi } end
			self.spaceBuoys[#self.spaceBuoys + 1] = { x = 0, y = side * (s0 + (R - s0) * k / count), a = a, ra = a,
				rx = 0, ry = side * (s0 + (R - s0) * k / count), k = k, arms = arms, from = id, to = id .. ":cyclers",
				hidden = not shown or nil }
		end
	end
end

function Game:rockLaneFree(x, y, r)
	if self.beltLanes == nil then
		local lanes = Fields.beltLanes(self.fieldId, self.universe and self.universe.clock or 0, self.well and T.beltLaneFrom or 0)
		self.beltLanes = lanes or false
	end
	if self.beltLanes and Fields.onLane(self.beltLanes, x, y, T.spaceCorridor + r) then return false end
	for _, k in ipairs(self.rockKeepOut or {}) do
		if (x - k[1]) ^ 2 + (y - k[2]) ^ 2 < (k[3] + r) ^ 2 then return false end
	end
	return true
end

-- Scatter n breakable asteroids, no closer than minD to the centre.
function Game:spawnAsteroids(n, minD)
	minD = minD or 450
	local placed = 0
	for _ = 1, n * 10 do
		if placed >= n then break end
		local kind = self:pickDebris()
		local radius = kind == "rock" and 28 + random() ^ 2 * 100 or self:debrisSize(kind)
		local a = random() * pi * 2
		local d = minD + random() * (self.arenaRadius - minD - 150)
		local x, y = cos(a) * d, sin(a) * d
		if self:isClear(x, y, radius + 60) and self:rockLaneFree(x, y, radius) then self:spawnAsteroid(x, y, radius, kind); placed = placed + 1 end
	end
end


-- Billboards (B-116): scenery, placed from W.billboards (src/world_layout.lua)
-- and the ads in data/billboards.lua; drawn by src/render.lua, shown on the
-- local map. Nothing collides with them and nothing saves: the list is
-- rebuilt for each map (and again when its highway buoys change).

-- (their own random numbers: cosmetic puffs mustn't move the simulation's)
local boardRandom = love.math.newRandomGenerator(116)

-- The ads a power runs, in name order (none listed: it runs everywhere).
local adPools = {}
local function adPool(power)
	power = power or "independent"
	local pool = adPools[power]
	if not pool then
		pool = {}
		for name, ad in pairs(require("src.world_layout").ads) do
			local runs = not ad.powers
			for _, p in ipairs(ad.powers or {}) do runs = runs or p == power end
			if runs then pool[#pool + 1] = name end
		end
		table.sort(pool)
		adPools[power] = pool
	end
	return pool
end
local function powerOf(area, id)
	local Rep = require("src.reputation")
	return (id and Rep.NODES[id]) or Rep.ofArea(area) or Rep.ofArea(Fields.mapOf(area))
end
-- n ads for a spot, picked by its key (so it shows the same ones every time,
-- and a new ad only moves the spots it lands on), none twice on one board.
local function adsAt(pool, key, n)
	local h = 5381
	for c = 1, #key do h = (h * 33 + key:byte(c)) % 2147483647 end
	local out = {}
	for k = 1, min(n, #pool) do out[k] = pool[(h + (k - 1) * 7) % #pool + 1] end
	for k = 2, #out do if out[k] == out[k - 1] then out[k] = pool[(h + k) % #pool + 1] end end
	return out
end

-- A steady number from a key in [0, 1): a spot's own jitter, the same each time.
local function jitter(key, salt)
	local h = 7
	for c = 1, #key do h = (h * 31 + key:byte(c)) % 1000003 end
	-- (scrambled, so keys a letter apart land far apart)
	local v = math.sin(h * 12.9898 + salt * 78.233) * 43758.5453
	return v - floor(v)
end

function Game:billboards()
	local key = self.spaceBuoys or false
	if self.boardList and self.boardKey == key then return self.boardList end
	local W = require("src.world_layout")
	local cfg = W.billboards
	local list = {}
	self.boardList, self.boardKey = list, key
	-- kind: "single", "double" (stacked) or "long" (three across, turns)
	local plaster = cfg.plaster
	local function add(b, pool, keyName, kind, animated, area)
		if #pool == 0 then return end
		b.key, b.kind = keyName, kind

		b.panels = kind == "single" and 1 or kind == "double" and 2 or 3
		b.ads = adsAt(pool, keyName, animated and cfg.quiet.cycle or b.panels)
		b.animated = animated or nil
		b.turns = kind == "long" or nil
		-- (never on top of another: where it is now against the rest; a
		-- station's scatter turns as one, so the gaps hold as it orbits)
		local x, y = b.place(self, self.universe and self.universe.clock or 0)
		if x then
			local r = b.panels == 3 and 590 or b.panels == 2 and 290 or 220
			for _, o in ipairs(list) do
				if o.x0 and not (b.packed and o.packed) and (o.x0 - x) ^ 2 + (o.y0 - y) ^ 2 < (r + o.r + cfg.gap) ^ 2 then return end
			end
			b.x0, b.y0, b.r = x, y, r
		end
		b.w, b.fire = 0, 0
		b.keepAt = self.time + cfg.turn.keep[1] + boardRandom:random() * (cfg.turn.keep[2] - cfg.turn.keep[1])
		list[#list + 1] = b
	end
	-- a spot off a path: side px to either side, turned a little off it
	local function off(keyName, side, tilt)
		return (jitter(keyName, 1) * 2 - 1) * side, (jitter(keyName, 2) * 2 - 1) * tilt
	end
	for area, F in pairs(Fields) do
		if type(F) == "table" and F.stationIds and (area == self.fieldId or Fields.mapOf(area) == self.fieldId) then
			local cx, cy = Fields.center(area)
			local pool = adPool(powerOf(area))
			local tracks = {}
			for _, id in ipairs(F.stationIds) do
				local place = Locations.byId[id]
				if place then
					local per = W.stationAds[id]
					local quiet = per == nil
					local spool = adPool(powerOf(area, id))
					local m = place.motion
					if m.type == "orbit" and m.radius and m.radius > 0 then
						tracks[m.radius] = tracks[m.radius] or {}
						table.insert(tracks[m.radius], m)
					end
					-- a ring round it, evenly spaced, facing it, turning with its orbit
					-- (not its spin)
					local C = cfg.circle
					local ringN = W.stationRings[id] or 0
					local phase0 = jitter(id .. ":ring", 1) * pi * 2
					for k = 1, ringN do
						local a = phase0 + (k - 1) / ringN * pi * 2
						add({ place = function(_, clock)
							local x, y, oa = Locations.position(id, clock)
							local aa = a + (m.type == "orbit" and oa or 0)
							return x + cos(aa) * C.radius, y + sin(aa) * C.radius, aa + pi / 2
						end }, spool, id .. ":ring:" .. k, "single", nil, area)
					end
					-- a line beside each dock's runway, turning with the station: a
					-- quiet station's one board cycles its ads; a busy one fills its
					-- lines further out and gets a long turning board past the first
					local A = cfg.approach
					local st
					for _, e in ipairs(self.entities) do
						if e.kind == "station" and e.locationId == id then st = e break end
					end
					per = per or 1
					local ends = {}
					for di, d in ipairs(st and st.docks or {}) do
						for _, side in ipairs(d.both and { 1, -1 } or { 1 }) do ends[#ends + 1] = { d = d, side = side, k = di .. (side < 0 and "b" or "") } end
					end
					-- (a dock frame's point x along, y across, to the world; see
					-- dockWorld in src/docking.lua)
					local function at(d, side, lx, ly)
						local c, sn = cos(d.a or 0), sin(d.a or 0)
						local rx, ry = lx * side + (d.xc or 0), ly * side + (d.yc or 0)
						local x, y = st.body:getWorldPoint(rx * c - ry * sn, rx * sn + ry * c)
						return x, y, st.body:getAngle() + (d.a or 0) + (side < 0 and pi or 0)
					end
					-- (a quiet station's one board stands at its first dock only)
					for ei, en in ipairs(ends) do
						if quiet and ei > 1 then break end
						local d, side = en.d, en.side
						local across = (d.hw + A.side) * (jitter(id .. en.k, 1) < 0.5 and 1 or -1)
						for k = 1, per do
							local kk = id .. ":dock" .. en.k .. ":" .. k
							local along = d.x2 + A.first + (k - 1) * A.step
							add({ place = function()
								if not st.body or st.body:isDestroyed() then return end
								local x, y, a = at(d, side, along, across)
								return x, y, a + pi / 2
							end, packed = true }, spool, kk, "single", quiet or nil, area)
						end
					end
					-- a long board off to the side, `ahead` px along the station's
					-- orbit: it keeps its place by the station but not its spin, and
					-- turns to face ships on its own (updateBillboards)
					if W.longBoards[id] then
						local ahead = cfg.long.ahead
						add({ place = function(_, clock)
							if m.type == "orbit" and m.radius and m.radius > 0 then
								local m2 = setmetatable({ phase = m.phase + ahead / m.radius }, { __index = m })
								local x, y, a = Locations.motionPosition(m2, clock)
								return x + cx, y + cy, a + pi / 2
							end
							local x, y = Locations.position(id, clock)
							return x + ahead, y, pi / 2
						end }, spool, id .. ":long", "long", nil, area)
					end
				end
			end
			-- a ring on the stations' own orbit (the track with the most of them),
			-- spread through the gaps between them, more in a wider gap
			local count = cfg.orbitRing[area] or 0
			local track, best = nil, 0
			for _, ms in pairs(tracks) do if #ms > best then track, best = ms, #ms end end
			if track and count > 0 then
				table.sort(track, function(p, q) return p.phase % (pi * 2) < q.phase % (pi * 2) end)
				local placed = 0
				for i, m1 in ipairs(track) do
					local m2 = track[i % #track + 1]
					local gap = #track == 1 and pi * 2 or (m2.phase - m1.phase) % (pi * 2)
					local nb = i == #track and count - placed or math.floor(count * gap / (pi * 2) + 0.5)
					nb = max(0, min(nb, count - placed))
					placed = placed + nb
					for k = 1, nb do
						local mk = setmetatable({ phase = m1.phase + gap * k / (nb + 1) }, { __index = m1 })
						add({ place = function(_, clock)
							local x, y, a = Locations.motionPosition(mk, clock)
							return x + cx, y + cy, a + pi / 2
						end }, pool, area .. ":orbit:" .. i .. ":" .. k, k % 2 == 0 and "double" or "single", nil, area)
					end
				end
			end
			-- a second ring, evenly spaced, `out` px beyond that orbit
			local OR = cfg.outerRing
			local n2 = OR[area] or 0
			if track and n2 > 0 then
				local m1 = track[1]
				for k = 1, n2 do
					local mk = setmetatable({ radius = m1.radius + OR.out, phase = m1.phase + (k - 0.5) / n2 * pi * 2 }, { __index = m1 })
					add({ place = function(_, clock)
						local x, y, a = Locations.motionPosition(mk, clock)
						return x + cx, y + cy, a + pi / 2
					end }, pool, area .. ":outer:" .. k, k % 2 == 0 and "double" or "single", nil, area)
				end
			end
		end
	end
	-- in the gaps of the system-space highways
	local buoys = self.spaceBuoys or {}
	local h = cfg.highways
	local last = {}
	for _, b in ipairs(buoys) do local ch = b.from .. ">" .. b.to; last[ch] = max(last[ch] or 0, b.k) end
	local pool = adPool(powerOf(Fields.systemOf(self.fieldId)))
	for i, b in ipairs(buoys) do
		local nb = buoys[i + 1]
		if nb and nb.from == b.from and nb.to == b.to and not (b.hidden or nb.hidden) then
			local count = last[b.from .. ">" .. b.to]
			local d = min(b.k, count - 1 - b.k)
			local corridor = b.to:find(":cyclers", 1, true)
			local dense = (plaster[b.from] or 1) > 1 or (plaster[b.to] or 1) > 1
			if corridor or dense or d < h.nearEnds or b.k % h.every == 1 then
				local body = b.k <= count - 1 - b.k and b.from or b.to
				local kk = b.from .. ">" .. b.to .. ":" .. b.k
				local kind = (d < h.nearEnds and plaster[body]) and "double" or "single"
				local sd, tilt = off(kk, h.side, h.tilt)
				local t = 0.35 + jitter(kk, 8) * 0.3
				add({ place = function()
					if not b.x or not nb.x then return end
					return b.x + (nb.x - b.x) * t - sin(b.a) * sd, b.y + (nb.y - b.y) * t + cos(b.a) * sd, b.a + tilt
				end }, pool, kk, kind, nil, (plaster[b.from] and b.from) or (plaster[b.to] and b.to) or nil)
			end
		end
	end
	-- where the cyclers pass: round each loop's boarding window (the spots
	-- are set by updateBillboards: cyclerSpots)
	local planet = Fields.systemOf(self.fieldId)
	local Cyc = require("src.cyclers")
	local c = cfg.cyclers
	self.cyclerSpots, self.cyclerSpotsAt = {}, 0
	for _, at in ipairs(planet and Cyc.stopsAt(planet) or {}) do
		local loopId = at.loop.id
		for k = 1, c.per do
			local kk = planet .. ":cyc:" .. loopId .. ":" .. k
			local along = ((k - 1) / max(1, c.per - 1) - 0.5) * 2 * c.spread
			local side = (jitter(kk, 1) * 2 - 1) * c.side
			local tilt = (jitter(kk, 2) - 0.5) * 0.6
			add({ loopId = loopId, place = function(game)
				local s = game.cyclerSpots[loopId]
				if not s then return end
				return s.x + cos(s.a) * along - sin(s.a) * side, s.y + sin(s.a) * along + cos(s.a) * side, s.a + tilt
			end }, pool, kk, k == 2 and "double" or "single")
		end
	end
	-- long-forgotten boards adrift in the deep space where the cyclers pass
	local dr = cfg.derelicts
	local count = planet and dr[planet]
	local SS = planet and T.systemSpace and T.systemSpace[planet]
	if count and SS then
		local ox, oy = 0, 0
		local clock = self.universe and self.universe.clock or 0
		if not self.space then ox, oy = Fields.bodyCenter(self.fieldId, clock); ox, oy = -ox, -oy end
		-- (the bearings of the loops' boarding windows, or anywhere if none)
		local bearings = {}
		for _, leg in ipairs(Cyc.departuresFrom(planet, clock)) do
			local x, y = Cyc.boardPoint(leg)
			if x then bearings[#bearings + 1] = math.atan2(y, x) end
		end
		for k = 1, count do
			local kk = planet .. ":derelict:" .. k
			local around = #bearings > 0 and bearings[(k - 1) % #bearings + 1] or jitter(kk, 1) * pi * 2
			local a = around + (jitter(kk, 2) * 2 - 1) * dr.near
			local r = SS.radius * (dr.from + jitter(kk, 3) * (dr.to - dr.from))
			local x0, y0 = cos(a) * r + ox, sin(a) * r + oy
			local spin = (jitter(kk, 4) * 2 - 1) * dr.spin
			local da, dv = jitter(kk, 5) * pi * 2, jitter(kk, 6) * dr.drift
			local a0 = jitter(kk, 7) * pi * 2
			local n = #list
			add({ place = function(_, t)
				-- (a slow drift back and forth, never off on its own for good)
				local d = dv * 600 * sin(t / 600 + a0)
				return x0 + cos(da) * d, y0 + sin(da) * d, a0 + spin * t
			end }, pool, kk, jitter(kk, 8) < 0.25 and "double" or "single")
			if #list > n then list[#list].faded = true end
		end
	end
	return list
end

-- Where each board is, and a long board's turn toward the nearest ship:
-- thrusters at its corners swing it (b.fire, -1 to 1, for the drawing) and now and then
-- give a station-keeping puff (b.puffAt, b.puffCorner). Only boards near you
-- turn; the rest hold their heading.
function Game:updateBillboards(dt)
	if self.preview then return end
	local boards = self:billboards()
	if #boards == 0 then return end
	local cfg = require("src.world_layout").billboards.turn
	local clock = self.universe and self.universe.clock or 0
	local fx, fy
	if self.player and self.player.body and not self.player.body:isDestroyed() then fx, fy = self.player.body:getPosition()
	elseif self.camera then fx, fy = self.camera.x, self.camera.y end
	local reach = 16000
	local ships = {}
	if fx then
		for _, e in ipairs(self.entities) do
			if e.kind == "ship" and not e.dead and e.body and not e.body:isDestroyed() then
				local x, y = e.body:getPosition()
				if (x - fx) ^ 2 + (y - fy) ^ 2 < reach * reach then ships[#ships + 1] = x; ships[#ships + 1] = y end
			end
		end
	end
	-- each loop's next boarding window, moved on only while you're far from it
	if (self.cyclerSpotsAt or 0) <= self.time then
		self.cyclerSpotsAt = self.time + 5
		local planet = Fields.systemOf(self.fieldId)
		local Cyc = require("src.cyclers")
		local ox, oy = 0, 0
		if not self.space then ox, oy = Fields.bodyCenter(self.fieldId, clock); ox, oy = -ox, -oy end
		for _, leg in ipairs(planet and Cyc.departuresFrom(planet, clock) or {}) do
			local s = self.cyclerSpots and self.cyclerSpots[leg.loop]
			local far = not s or not fx or (s.x - fx) ^ 2 + (s.y - fy) ^ 2 > (reach + 4000) ^ 2
			if far and leg.depart then
				local x, y, vx, vy = Cyc.boardPoint(leg)
				if x then self.cyclerSpots[leg.loop] = { x = x + ox, y = y + oy, a = math.atan2(vy or 0, vx or 1) } end
			end
		end
	end
	for _, b in ipairs(boards) do
		local x, y, base = b.place(self, clock)
		b.x, b.y = x, y
		if x then
			b.fire = 0
			if not b.turns then b.a = base
			elseif not b.a then b.a = base end
			if b.turns and fx and (x - fx) ^ 2 + (y - fy) ^ 2 < reach * reach then
				local best, tx, ty = cfg.watch * cfg.watch
				for k = 1, #ships, 2 do
					local d2 = (ships[k] - x) ^ 2 + (ships[k + 1] - y) ^ 2
					if d2 < best then best, tx, ty = d2, ships[k], ships[k + 1] end
				end
				-- (its face, the +y side, toward the ship)
				local want = tx and math.atan2(ty - y, tx - x) - pi / 2 or b.a
				local err = (want - b.a + pi) % (pi * 2) - pi
				local goal = max(-cfg.rate, min(cfg.rate, err * 0.6))
				local push = max(-cfg.accel, min(cfg.accel, (goal - b.w) / max(dt, 1e-3)))
				if math.abs(push) < cfg.accel * 0.05 then push = 0 end
				b.w = b.w + push * dt
				b.a = b.a + b.w * dt
				b.fire = push / cfg.accel
				if self.time > b.keepAt then
					b.puffAt, b.puffCorner = self.time, floor(boardRandom:random() * 4) + 1
					b.keepAt = self.time + cfg.keep[1] + boardRandom:random() * (cfg.keep[2] - cfg.keep[1])
				end
			end
		end
	end
end

end
