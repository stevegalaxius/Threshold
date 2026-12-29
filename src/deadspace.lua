--[[
	Acceleration gates and deadspace (docs/world/deadspace.md).

	A gate is a fixed structure in the open space round a planet, one each,
	in the same spot in every world (data/gates.lua). Fly into its approach
	and it holds you at the breech and lists the destinations you know at it
	(src/ui/gate_list.lua). Pick one and it fires you, with the mass drivers'
	own breech and shot (src/transit_drivers.lua), into the coast: T.gateCoast
	seconds of open stars (Fields.coast, game.coast) on a course and at a
	speed the gate sets, with only your heading left to you. Then you arrive
	in the pocket, still moving, along the line its layout keeps clear.
	Every gate inside a complex works the same way, and the way out puts you
	down beside the planet's gate.

	A complex (data/sites.lua, deep = true) is a site (src/sites.lua) on no
	map: inst.deep, with no spot in its planet's space, all of its pockets
	maps of their own.

	Added to Game by src/game.lua: require("src.deadspace").install(Game).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local Gates = require("data.gates")

local D = {}
local cos, sin, pi, sqrt = math.cos, math.sin, math.pi, math.sqrt
local random = function(...) return love.math.random(...) end

-- The gates' own colour, on the map, the HUD and the machine itself.
D.COLOR = { 0.74, 0.62, 1 }

local function Sites() return require("src.sites") end

-- Gates ------------------------------------------------------------------------

-- Where planet's gate stands (x, y in its map's frame) and which way it
-- fires; nil if it has none.
function D.gateSpot(planet)
	local g = planet and Gates[planet]
	if not g then return end
	local a = math.rad(g.angle)
	return cos(a) * g.dist, sin(a) * g.dist, a
end
-- The gate's place on the travel graph.
function D.gateNode(planet) return Gates[planet] and planet .. "/gate" or nil end

-- The planets with a gate, in a fixed order.
D.planets = {}
for id in pairs(Gates) do D.planets[#D.planets + 1] = id end
table.sort(D.planets)

-- Put the gate up in the space round its planet (src/system_space.lua).
function D.spawnGate(game, planet)
	local x, y, a = D.gateSpot(planet)
	if not x then return end
	local body = love.physics.newBody(game.world, x, y, "kinematic")
	local g = { kind = "driver", invulnerable = true, id = game:nextId(), body = body, angle = a,
		radius = T.deepGateRadius, barrel = T.deepGateBarrel, hw = T.deepGateHalfWidth,
		zone = T.deepGateZone, zoneWidth = T.deepGateZoneWidth,
		color = D.COLOR, gate = { deep = planet }, locationId = D.gateNode(planet), name = Gates[planet].name }
	body:setUserData(g)
	table.insert(game.entities, g)
	return g
end

-- The live gate entity in this map, if it's here.
function D.findGate(game, planet)
	for _, e in ipairs(game.entities) do
		if e.kind == "driver" and e.gate and e.gate.deep and (not planet or e.gate.deep == planet) then return e end
	end
end

-- Complexes --------------------------------------------------------------------

-- Every open complex, oldest first.
function D.open(u)
	local out = {}
	for _, inst in pairs(Sites().list(u)) do
		if inst.deep and not inst.done then out[#out + 1] = inst end
	end
	table.sort(out, function(a, b)
		if a.spawned ~= b.spawned then return a.spawned < b.spawned end
		return a.id < b.id
	end)
	return out
end

-- A new complex behind planet's gate.
function D.create(u, planet, template)
	assert(Gates[planet], "no gate at " .. tostring(planet))
	local id = template or "complex"
	u.nextSiteId = (u.nextSiteId or 0) + 1
	local inst = { id = ("%s_%d"):format(id, u.nextSiteId), template = id, home = planet, deep = true,
		bearing = random() * pi * 2, spawned = u.clock or 0, discovered = false,
		pockets = {}, hoard = {}, layout = Sites().LAYOUT }
	Sites().list(u)[inst.id] = inst
	Sites().register(inst)
	return inst
end

-- Which sites the player knows at planet's gate.
function D.known(u, planet)
	local out = {}
	for _, inst in ipairs(D.open(u)) do
		if inst.home == planet and D.knows(u, inst) then out[#out + 1] = inst end
	end
	return out
end
function D.knows(u, inst) return inst.known == true end

function D.timeLeft(u, inst) return inst.expires and math.max(0, inst.expires - (u.clock or 0)) end

-- Is somebody in there (or on the way in) that a closing complex would drop?
function D.busy(u, inst, game)
	local c = game and game.coast
	if c and c.to.site == inst.id then return true end
	return false
end

-- A pocket keeps rock off the line you come in on and away from its gates.
function D.keepOut(game, pk)
	local list = game.rockKeepOut or {}
	game.rockKeepOut = list
	local x, y = pk.spawn[1], pk.spawn[2]
	local d = sqrt(x * x + y * y)
	-- (from outside the edge to a little past the middle)
	for s = -2000, d + 2500, 700 do list[#list + 1] = { x * (1 - s / d), y * (1 - s / d), 900 } end
	for _, pc in ipairs(pk.pieces or {}) do
		if pc.type == "gate" then
			-- (its approach is behind the breech)
			local c, s = cos(pc.angle or 0), sin(pc.angle or 0)
			for back = -600, T.gateZone + 900, 500 do list[#list + 1] = { pc.x - c * back, pc.y - s * back, 700 } end
		end
	end
end

-- The coast --------------------------------------------------------------------

-- A destination is { site = id, pocket = n } or { planet = id }: the field it
-- is in, or nil once it's gone.
function D.fieldOf(to)
	local id = to.site and Sites().fieldId(to.site, to.pocket) or to.planet
	return Fields[id] and id or nil
end

-- Where you come out: x, y and the heading you arrive on. A pocket: in from
-- its edge along the line kept clear. A planet: down past the side of its
-- gate, clear of the way in, so it doesn't catch you again.
function D.arrival(u, to)
	if to.site then
		local f = Fields[Sites().fieldId(to.site, to.pocket)]
		if not f then return end
		local x, y = f.spawn[1], f.spawn[2]
		return x, y, math.atan2(-y, -x)
	end
	local x, y, a = D.gateSpot(to.planet)
	if not x then return end
	local out, side = T.deepGateReturn, T.deepGateReturnSide
	return x + cos(a) * out - sin(a) * side, y + sin(a) * out + cos(a) * side, a + pi
end

-- What a save made mid-coast says: the place it's firing you to, as if you
-- had just come out there (src/world.lua).
function D.saveFrame(game)
	local c = game.coast
	if not c then return end
	local to = D.fieldOf(c.to) and c.to or { planet = c.from }
	local x, y, a = D.arrival(game.universe, to)
	if not x then return end
	local v = T.deepArriveSpeed * 0.3
	return D.fieldOf(to), { x = x, y = y, angle = a, vx = cos(a) * v, vy = sin(a) * v }
end

function D.install(Game)

-- Fired from a gate (its launch is done): out into the coast toward `to`.
-- The map there is built a slice at a time while you fly (Game:stageField).
function Game:startDeepCoast(to)
	local u = self.universe
	local here = require("src.sites").of(self.fieldId)
	local from = self.fieldId
	if here then local inst = Sites().list(u)[here]; from = inst and inst.home or to.planet or Fields.start end
	if not D.fieldOf(to) then to = { planet = Gates[from] and from or "earth" } end
	local _, _, heading = D.arrival(u, to)
	local p = self.player
	local rec = require("src.ship").record(p)
	local carry = self:carryFlight(p)
	local v = T.gateCoastSpeed
	-- (the white-out off the muzzle hides the cut, and that the course out
	-- there is already the one you'll arrive on)
	self.flash = { t = 0, life = 0.8, peak = 1 }
	self:loadField("coast", { player = rec, quiet = true,
		at = { x = 0, y = 0, angle = heading, vx = cos(heading) * v, vy = sin(heading) * v } })
	p = self.player
	self:restoreFlight(p, carry, 0, 0)
	p.coasting, p.driverProtected = true, true
	self.coast = { to = to, from = from, heading = heading, t = 0, stage = self:stageField(D.fieldOf(to)) }
end

-- Each step of the coast: the gate has your course and speed, you have your
-- heading. It runs a little long if the map ahead isn't built yet.
function Game:updateDeepCoast(dt)
	local c = self.coast
	if not c or self.sideScene then return end
	local p = self.player
	c.t = c.t + dt
	local ready = Game.advanceStage(c.stage, T.laneStageBudget)
	if not p or p.dead then return end
	local v = T.gateCoastSpeed
	p.body:setLinearVelocity(cos(c.heading) * v, sin(c.heading) * v)
	p.coasting = true
	if c.t >= T.gateCoast and (ready or c.t >= T.gateCoast + T.gateCoastWait) then self.pendingCoastEnd = true end
end

-- Out of the coast and into the map ahead.
function Game:endDeepCoast()
	local c = self.coast
	local p = self.player
	if not c or not p or p.dead then return end
	local u = self.universe
	local to = c.to
	local scene
	if D.fieldOf(to) then
		while not Game.advanceStage(c.stage, 1) do end
		scene = c.stage.scene
	else
		-- it closed while you were on your way: back to the gate you left
		to = { planet = c.from }
	end
	local x, y, a = D.arrival(u, to)
	local v = T.deepArriveSpeed
	local at = { x = x, y = y, angle = a + (p.body:getAngle() - c.heading), vx = cos(a) * v, vy = sin(a) * v }
	local spin = p.body:getAngularVelocity()
	local rec = require("src.ship").record(p)
	local carry = self:carryFlight(p)
	local bx, by = self.camera.backgroundX or 0, self.camera.backgroundY or 0
	local cx, cy = self.camera.x, self.camera.y
	if scene then scene.time = self.time end
	self.flash = { t = 0, life = 0.6, peak = 0.85 }
	self:loadField(D.fieldOf(to), { player = rec, at = at, prepared = scene })
	p = self.player
	p.body:setAngularVelocity(spin)
	self:restoreFlight(p, carry, 0, 0)
	-- (the stars stay where they were behind you)
	self.camera.backgroundX = bx + cx - self.camera.x
	self.camera.backgroundY = by + cy - self.camera.y
	self:shake(0.5)
	p.coasting, p.glide = true, T.deepGlide
	p.driverCooldown = T.driverCooldown
end

end

return D
