--[[
	Part of Game (src/game.lua), split out by subject; added with
	require("src.game_planets")(Game) at the end of src/game.lua.

	Planets: currents and flow fields, surface pull, atmosphere and reentry,
	impacts, and asteroids falling in.
]]

local T = require("src.tuning")
local Ship = require("src.ship")
local Hold = require("src.inventory.hold")
local Mining = require("src.mining")
local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

return function(Game)


-- A planet: a static, indestructible disc in a turning field. Ships also
-- feel a gentle inward pull close to the surface. The current circles the
-- planet (clockwise on screen) at flow px/s at the surface, slowing with
-- distance (as 1/sqrt(r)). swirl is how hard it drags things toward the
-- current's speed (per second). Loose things (rocks, wrecks, loot) are also
-- held in their lane while they circle, so the belt doesn't fling outward.
--
-- rocky defines airless cratered artwork, independently of collision rules.
-- Only landable mining worlds use terrain contacts that permit soft landings.
function Game:spawnPlanet(x, y, radius, flow, swirl, rocky, landable)
	local body = love.physics.newBody(self.world, x, y, "static")
	local e = { kind = "planet", invulnerable = true, id = self:nextId(), radius = radius, body = body,
		hue = { 0.35 + random() * 0.2, 0.45 + random() * 0.2, 0.7 + random() * 0.2 } }
	e.rock, e.landable = rocky, landable == true
	local shape
	if e.landable and rocky then
		shape = love.physics.newChainShape(true, rocky.outline)
	else
		shape = love.physics.newCircleShape(radius)
	end
	local f = love.physics.newFixture(body, shape)
	f:setFriction(0.6)
	f:setRestitution(0.1)
	f:setUserData(e)
	body:setUserData(e)
	table.insert(self.entities, e)
	-- atmo: how deep the atmosphere (the haze drawn round it) reaches
	self.well = { x = x, y = y, radius = radius, flow = flow, swirl = swirl, atmo = not rocky and 840 or nil, planet = e }
	return e
end

-- Keep tiny-world currents gentle: a shared tangential speed makes their
-- short orbits whirl much faster than those around larger planets.
-- How fast the field's current runs at distance r from the planet.
-- (w: the well it's round, when it isn't the map's own: a merged moon's,
-- Game:wellAt, which carries its own map's radius)
function Game:currentSpeed(r, w)
	w = w or self.well
	if not w then return 0 end
	-- easing off to a standstill with distance over the outer part of its
	-- reach (T.edgeCurrentFade), so far out nothing moving still looks right
	local R = w.R or self.arenaRadius or r
	local band = R * T.edgeCurrentFade
	local k = band > 0 and max(0, min(1, (R - r) / band)) or 1
	k = k * k * (3 - 2 * k)
	return w.flow * min(1, w.radius / 6000) * sqrt(w.radius / max(r, w.radius)) * T.currentScale * k
end

-- The current's velocity at (x, y): along the tangent, clockwise on screen.
function Game:flowAt(x, y)
	local w = self:wellAt(x, y)
	if not w then return 0, 0 end
	local dx, dy = w.x - x, w.y - y
	local r = max(sqrt(dx * dx + dy * dy), 1)
	local f = self:currentSpeed(r, w)
	return dy / r * f, -dx / r * f
end

-- Acceleration from the turning field on something at (x, y) moving at
-- (vx, vy): a drag along the tangent toward the current's speed, and, if
-- hold, just enough pull inward to keep whatever it's circling at on a
-- circle (zero for something not moving around the planet).
function Game:currentAt(x, y, vx, vy, hold)
	local w = self:wellAt(x, y)
	if not w then return 0, 0 end
	local dx, dy = w.x - x, w.y - y
	local r = max(sqrt(dx * dx + dy * dy), 1)
	local nx, ny = dx / r, dy / r
	local tx, ty = ny, -nx                     -- clockwise on screen
	local vt = vx * tx + vy * ty
	local s = (self:currentSpeed(r, w) - vt) * w.swirl
	local ax, ay = tx * s, ty * s
	if hold then
		local c = vt * vt / r
		ax, ay = ax + nx * c, ay + ny * c
	end
	return ax, ay
end

function Game:applyCurrent(dt)
	if not self.well then return end
	for _, e in ipairs(self.entities) do
		local b = e.body
		-- (inside a merged moon that has no well of its own: no current)
		local w = not e.removed and b:getType() == "dynamic" and self:wellAt(b:getPosition())
		if w then
			local x, y = b:getPosition()
			local vx, vy = b:getLinearVelocity()
			local ax, ay
			if e.kind == "ship" then
				-- Ships ride the current through their own drag (see
				-- Ship.fly), and are held on the curve as they go round.
				local dx, dy = w.x - x, w.y - y
				local r = max(sqrt(dx * dx + dy * dy), 1)
				local tx, ty = dy / r, -dx / r
				local f = self:currentSpeed(r, w)
				e.flowX, e.flowY = tx * f, ty * f
				-- Hold only the part of the ship's motion that is riding the
				-- current. Holding all of it (vt^2 / r) pulled a fast ship
				-- down toward the planet harder the faster it went: at
				-- 800 px/s, 16000 px out, that was 40 px/s^2 of unasked-for
				-- pull, more than the surface pull itself.
				local vt = max(0, min(vx * tx + vy * ty, f))
				local c = vt * vt / r
				ax, ay = dx / r * c, dy / r * c
			else
				ax, ay = self:currentAt(x, y, vx, vy, true)
				-- Box2D's damping slows against the world; push back so it
				-- only slows wrecks and containers relative to the current
				-- (otherwise they'd sit still while everything else turns).
				local d = b:getLinearDamping()
				if d > 0 then
					local dx, dy = w.x - x, w.y - y
					local r = max(sqrt(dx * dx + dy * dy), 1)
					local f = self:currentSpeed(r, w)
					ax, ay = ax + dy / r * f * d, ay - dx / r * f * d
				end
				if e.orbitR then
					-- steer a newly arrived rock into its lane: a damped
					-- spring on its distance from the planet
					local dx, dy = w.x - x, w.y - y
					local r = max(sqrt(dx * dx + dy * dy), 1)
					local nx, ny = dx / r, dy / r
					local vr = -(vx * nx + vy * ny)          -- outward speed
					local s = (r - e.orbitR) * 0.004 + vr * 0.13
					ax, ay = ax + nx * s, ay + ny * s
				end
			end
			local m = b:getMass()
			b:applyForce(ax * m, ay * m)
		end
	end
	for _, p in ipairs(self.pickups) do
		local ax, ay = self:currentAt(p.x, p.y, p.vx, p.vy, true)
		p.vx, p.vy = p.vx + ax * dt, p.vy + ay * dt
	end
end

-- A shallow gravity band for ship handling, separate from the current's
-- speed-dependent orbit holding. Small moons have proportionally short
-- bands; large worlds share a capped reach. Rocky altitude follows the
-- actual outline so the pull does not start at an invisible circular surface.
function Game:surfacePullAt(x, y)
	local w = self:wellAt(x, y)
	if not w then return 0, 0 end
	local dx, dy = x - w.x, y - w.y
	local r = sqrt(dx * dx + dy * dy)
	if r < 1 then return 0, 0 end
	local reach = min(T.surfacePullRange, w.radius * 0.5)
	local surface = w.radius
	local rock = w.planet and w.planet.rock
	if rock then
		local nx, ny = dx / r, dy / r
		local outline = rock.outline
		for i = 1, #outline, 2 do
			local j = (i + 1) % #outline + 1
			local ax, ay = outline[i], outline[i + 1]
			local ex, ey = outline[j] - ax, outline[j + 1] - ay
			local cross = nx * ey - ny * ex
			if math.abs(cross) > 0.000001 then
				local distance = (ax * ey - ay * ex) / cross
				local along = (ax * ny - ay * nx) / cross
				if distance > 0 and along >= 0 and along <= 1 then surface = distance; break end
			end
		end
	end
	local u = max(0, min(1, 1 - (r - surface) / reach))
	local pull = T.surfacePull * min(1, w.radius / 6000) * (w.gas and T.gasPullScale or 1) * u * u * (3 - 2 * u)
	return -dx / r * pull, -dy / r * pull
end

-- An NPC just launched from a cloud city is carried by the city's beam
-- until it is out of the pull and the air (or T.cloudClimbTime runs out):
-- no cloud-top pull and no sinking, only the air's drag.
-- Traffic coming in to a cloud city is held the same way once it is
-- within T.cloudHoldRange of it: a hauler weaker than the pull down there
-- could not brake its dive, fell past the city and was crushed.
function Game:cloudClimbing(e)
	if e.isPlayer or e.kind ~= "ship" then return false end
	local stop = e.route and e.route[e.routeIndex or 1]
	if stop and stop.city and stop.body and not stop.removed and e.alifeId then
		local x, y = e.body:getPosition()
		local sx, sy = stop.body:getPosition()
		if (x - sx) ^ 2 + (y - sy) ^ 2 < T.cloudHoldRange ^ 2 then return true end
	end
	local until_ = e.cloudClimb
	if not until_ then return false end
	local w = self.well
	if not w or e.dead or e.removed or self.time > until_ then e.cloudClimb = nil; return false end
	local x, y = e.body:getPosition()
	local r = sqrt((x - w.x) ^ 2 + (y - w.y) ^ 2)
	if r > w.radius + max(w.atmo or 0, min(T.surfacePullRange, w.radius * 0.5)) + 200 then e.cloudClimb = nil; return false end
	return true
end

function Game:applySurfacePull()
	for _, e in ipairs(self.entities) do
		-- Docked ships ride the station. The tractor approach remains exposed
		-- until it has actually brought the ship inside or onto its berth.
		if e.kind == "ship" and not e.dead and not e.removed
			and (not e.dockState or e.dockState.phase == "tractor")
			and not e.launch and not e.runup then
			local b = e.body
			if not self:cloudClimbing(e) then
				local ax, ay = self:surfacePullAt(b:getPosition())
				b:applyForce(ax * b:getMass(), ay * b:getMass())
			end
		end
	end
end

-- Re-entry. Inside the planet's atmosphere things are dragged against the
-- current, sink toward the surface, and heat up with speed: ships take
-- heat damage and glow (e.reentry, 0..1, plus the direction of travel for
-- the flame); rocks just glow. Deeper means thicker. Rocks that drifted
-- back out of a re-entry respawn as usual only if they hit the ground.
local REENTRY_DRAG, REENTRY_SINK, REENTRY_HEAT = 0.7, 70, 6

function Game:updateAtmosphere(dt)
	local w = self.well
	if not w or not w.atmo then return end
	for _, e in ipairs(self.entities) do
		local b = e.body
		e.reentry = nil
		if not e.removed and not e.dockState and b:getType() == "dynamic" and (e.kind == "ship" or e.kind == "asteroid" or e.kind == "husk" or e.kind == "satellite" or e.kind == "container") then
			local x, y = b:getPosition()
			local dx, dy = w.x - x, w.y - y
			local r = sqrt(dx * dx + dy * dy)
			local depth = 1 - (r - w.radius) / w.atmo
			if depth > 0 and r > 1 then
				depth = min(1, depth)
				local nx, ny = dx / r, dy / r
				-- drag against the air, which moves with the current
				local f = self:currentSpeed(r)
				local vx, vy = b:getLinearVelocity()
				local rvx, rvy = vx - ny * f, vy + nx * f
				local m = b:getMass()
				local k = REENTRY_DRAG * depth
				local sink = self:cloudClimbing(e) and 0 or REENTRY_SINK * depth
				b:applyForce((-rvx * k + nx * sink) * m, (-rvy * k + ny * sink) * m)
				local rs = sqrt(rvx * rvx + rvy * rvy)
				-- the glow builds as soon as you're in, and with speed
				local heat = min(1, depth * 1.6) * (0.45 + 0.55 * min(1, rs / 300))
				if heat > 0.05 then
					-- flame direction: the way it moves through the air, or
					-- straight down for something just sinking in it
					local fx, fy = rvx / max(rs, 1), rvy / max(rs, 1)
					if rs < 60 then fx, fy = nx, ny end
					e.reentry, e.reentryX, e.reentryY = heat, fx, fy
					if e.kind == "ship" and sink > 0 then self:damage(e, REENTRY_HEAT * heat * (1 + rs / 300) * dt, nil, "heat") end
				end
			end
		end
	end
end

-- Mining-world surfaces use normal impulse damage; all other planets remain lethal.
-- Hitting the planet itself: wrecks burn up, and rocks
-- shatter and are replaced by a new one falling in from the edge of the
-- map onto an orbit.
function Game:planetImpacts()
	local w = self.well
	if not w or not w.planet or w.planet.removed then return end
	local hit = {}
	for _, c in ipairs(w.planet.body:getContacts()) do
		if c:isTouching() then
			local fa, fb = c:getFixtures()
			for _, f in ipairs({ fa, fb }) do
				local o = f:getUserData()
				if o and o ~= w.planet and not o.dead and not o.removed then hit[o] = true end
			end
		end
	end
	for o in pairs(hit) do
		local x, y = o.body:getPosition()
		if o.kind == "ship" and not o.dockState and not w.planet.landable then
			self:damage(o, 1e9, nil, "crash")
			if o == self.player then self:toast("CRASHED", 2) end
		elseif o.kind == "asteroid" then
			local radius = o.radius
			self:addEffect({ kind = "explosion", x = x, y = y, r = radius * 1.4, life = 0.5, t = 0, dust = true })
			self:spark(x, y, 10, { 1, 0.6, 0.3 })
			self:remove(o)
			self:spawnInfallingAsteroid(radius, o.debris)
		elseif o.kind == "husk" or o.kind == "satellite" or o.kind == "container" then
			self:addEffect({ kind = "explosion", x = x, y = y, r = 120, life = 0.4, t = 0, dust = true })
			if o.sat then require("src.satellites").lost(self, o) end
			self:remove(o)
		end
	end
end

-- A rock arriving from the edge of the map: it comes in moving with the
-- current and is steered into a lane in the belt (e.orbitR, see
-- applyCurrent), where it settles into orbit.
function Game:spawnInfallingAsteroid(radius, kind)
	local w = self.well
	local Rm = self.arenaRadius - 400
	for _ = 1, 20 do
		local a = random() * pi * 2
		local x, y = w.x + cos(a) * Rm, w.y + sin(a) * Rm
		if self:isClear(x, y, radius + 80) then
			local e = self:spawnAsteroid(x, y, radius, kind)
			local f = self:currentSpeed(Rm)
			e.body:setLinearVelocity(-sin(a) * f - cos(a) * 250, cos(a) * f - sin(a) * 250)
			-- settles into the map's belt
			local band = self.field and self.field.belt or { w.radius + 1500, w.radius + 6000 }
			e.orbitR = band[1] + random() * (band[2] - band[1])
			return e
		end
	end
end

end
