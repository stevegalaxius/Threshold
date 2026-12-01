--[[
	System space: a planet and its moons in one big open space (T.systemSpace,
	docs/world/open-space.md). The planet's map and each moon's map are
	bubbles in it, at Fields.bodyCenter. There's no wall anywhere: fly out
	past a map's edge and you're in the space; fly into a bubble and you're
	in that map. Only one of them is ever the game you're in. The others
	near you are side scenes (src/transit.lua's Game:sideScenes), built a
	slice per frame as you come up on them, drawn at their offset and let go
	once you're well clear.

	  in a bubble  self.spaceTrail: the space around it, once you're near
	               the edge (built ahead, kept a while after you come in)
	  in space     self.space.sides[id]: the bubbles near you

	The space itself is a transit field (Fields["space_<planet>"]): nothing
	in it is saved, and its rock and nav buoys are laid the same every visit
	from a fixed seed. A save made out in space is written as the nearest
	bubble's map with you outside its edge, which puts you back out here on
	load.

	The moons turn round the planet together as one rigid wheel
	(Fields.systemTurn), so the bubbles, and the buoys between them, move
	through the space while keeping the same distances. Each side scene's
	offset follows its body every frame, and a crossing turns your velocity
	into the new map's frame.

	Player only for now: NPC travel between the bubbles is still the moon
	gates' timers (src/travelgraph.lua), out of sight.

	Added to Game by src/game.lua: require("src.system_space")(Game).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local Ship = require("src.ship")

local sqrt, cos, sin, floor, max = math.sqrt, math.cos, math.sin, math.floor, math.max

return function(Game)

local function spaceId(planet) return "space_" .. planet end

-- The buoy chains' runs at this clock, for keeping rock off them.
local function corridors(planet, clock)
	local out = {}
	for _, l in ipairs(Fields.spaceLinks(planet)) do
		local ax, ay, bx, by, len = Fields.spaceEnds(l[1], l[2], clock)
		out[#out + 1] = { ax = ax, ay = ay, dx = bx - ax, dy = by - ay, l2 = len * len }
	end
	return out
end
local function onCorridor(list, x, y, pad)
	for _, c in ipairs(list) do
		local t = math.min(1, max(0, ((x - c.ax) * c.dx + (y - c.ay) * c.dy) / c.l2))
		local ex, ey = c.ax + c.dx * t - x, c.ay + c.dy * t - y
		if ex * ex + ey * ey < pad * pad then return true end
	end
	return false
end

-- Lay out the space: loose rock clear of every bubble and corridor (and a
-- planet's ring, if it has one: Saturn's), and a chain of nav buoys from
-- the planet's edge out to each moon's.
function Game:buildSystemSpace(planet)
	local sys = T.systemSpace[planet]
	self.space = { system = planet, sides = {} }
	self.arenaRadius = sys.radius
	local bodies = {}
	for _, id in ipairs(Fields.systemBodies(planet)) do
		local x, y = Fields.bodyCenter(id, self.universe and self.universe.clock or 0)
		bodies[#bodies + 1] = { id = id, x = x, y = y, r = Fields[id].radius }
	end
	local function clear(x, y, pad)
		for _, b in ipairs(bodies) do
			if (x - b.x) ^ 2 + (y - b.y) ^ 2 < (b.r + pad) ^ 2 then return false end
		end
		return true
	end
	local rng = love.math.newRandomGenerator(#planet * 7919 + sys.radius)
	local R = sys.radius
	local n = floor(math.pi * R * R / 1e8 * T.spaceDebris)
	local mix = Fields[planet].mix
	local lanes = corridors(planet, self.universe and self.universe.clock or 0)
	for _ = 1, n do
		local a, d = rng:random() * 2 * math.pi, sqrt(rng:random()) * R
		local x, y = cos(a) * d, sin(a) * d
		local r = 30 + rng:random() ^ 2 * 150
		if clear(x, y, 4000) and not onCorridor(lanes, x, y, T.spaceCorridor) then
			local kind = "rock"
			if mix then
				local total, k = 0, nil
				for _, w in pairs(mix) do total = total + w end
				local pick = rng:random() * total
				for _, name in ipairs({ "rock", "ice", "junk", "sat" }) do
					if mix[name] then
						if pick < mix[name] then k = name break end
						pick = pick - mix[name]
					end
				end
				kind = k or "rock"
			end
			self:spawnAsteroid(x, y, r, kind, nil, true)
		end
	end
	-- The ring: ice rubble from the planet's map out deep into the system.
	-- The moons sweep their own gaps in it as they go round (sweep, below).
	local ring = sys.ring
	for _, band in ipairs(ring and Fields.ringBands(planet) or {}) do
		local inner, outer = band[1], band[2]
		local count = floor(math.pi * (outer * outer - inner * inner) / 1e8 * ring.density)
		local total = 0
		for _, w in pairs(ring.mix) do total = total + w end
		for _ = 1, count do
			local a = rng:random() * 2 * math.pi
			local d = sqrt(inner * inner + rng:random() * (outer * outer - inner * inner))
			local x, y = cos(a) * d, sin(a) * d
			if clear(x, y, 1500) and not onCorridor(lanes, x, y, T.spaceCorridor) then
				local pick, kind = rng:random() * total, "ice"
				for _, k in ipairs({ "ice", "rock", "junk" }) do
					local w = ring.mix[k]
					if w then
						if pick < w then kind = k break end
						pick = pick - w
					end
				end
				self:spawnAsteroid(x, y, 25 + rng:random() ^ 2.5 * 160, kind, nil, true)
			end
		end
	end
	-- Buoys: fixed beacons, not bodies (nothing can knock them off station).
	-- Satellites will hang off them later. Laid on the wheel at clock 0
	-- (rx, ry) and turned with it (placeBuoys).
	self.spaceBuoys = {}
	local rest = {}
	for _, id in ipairs(Fields.systemBodies(planet)) do
		local x, y = Fields.bodyCenter(id, 0)
		rest[#rest + 1] = { id = id, x = x, y = y, r = Fields[id].radius }
	end
	local function chain(from, to)
		local dx, dy = to.x - from.x, to.y - from.y
		local len = sqrt(dx * dx + dy * dy)
		local ux, uy = dx / len, dy / len
		local s0, s1 = from.r + 3000, len - to.r - 3000
		local count = max(1, floor((s1 - s0) / T.spaceBuoySpacing))
		local a = math.atan2(uy, ux)
		for k = 0, count do
			local s = s0 + (s1 - s0) * k / count
			-- runway lights toward the next buoy each way (src/render.lua)
			local arms = {}
			if k < count then arms[#arms + 1] = { ra = a } end
			if k > 0 then arms[#arms + 1] = { ra = a + math.pi } end
			self.spaceBuoys[#self.spaceBuoys + 1] = { rx = from.x + ux * s, ry = from.y + uy * s, ra = a,
				from = from.id, to = to.id, k = k, arms = arms }
		end
	end
	-- along each of the system's links (Fields.spaceLinks: the planet to
	-- each moon, and neighbours round the ring where the run is clear)
	local byId = {}
	for _, b in ipairs(rest) do byId[b.id] = b end
	for _, l in ipairs(Fields.spaceLinks(planet)) do chain(byId[l[1]], byId[l[2]]) end
	self:placeBuoys()
end

-- Turn the buoys with the wheel to where they are at this clock.
function Game:placeBuoys()
	local clock = self.universe and self.universe.clock or 0
	for _, b in ipairs(self.spaceBuoys or {}) do
		local x, y, turn = Fields.systemPoint(b.rx, b.ry, clock)
		b.x, b.y, b.a = x, y, b.ra + turn
		for _, arm in ipairs(b.arms) do arm.a = arm.ra + turn end
	end
end

-- The moons sweep their orbits clear: loose rock a bubble has come over is
-- gone, and so is rock the buoy corridors have turned onto (only sleeping
-- rock; anything awake is near you and stays).
local function sweep(game)
	if not game.space or (game.sweepAt or 0) > game.time then return end
	game.sweepAt = game.time + 1
	local clock = game.universe and game.universe.clock or 0
	local bodies = {}
	for i, id in ipairs(Fields.systemBodies(game.space.system)) do
		if i > 1 then
			local x, y = Fields.bodyCenter(id, clock)
			bodies[#bodies + 1] = { x = x, y = y, r2 = (Fields[id].radius + 500) ^ 2 }
		end
	end
	local lanes = corridors(game.space.system, clock)
	for _, e in ipairs(game.sleepers or {}) do
		if not e.removed and e.sleep and e.sleep.still then
			local x, y = e.body.x, e.body.y
			for _, b in ipairs(bodies) do
				if (x - b.x) ^ 2 + (y - b.y) ^ 2 < b.r2 then e.removed = true break end
			end
			if not e.removed and onCorridor(lanes, x, y, T.spaceCorridor) then e.removed = true end
		end
	end
end

-- The space's side scenes, for Game:sideScenes and Game:sideOwns.
function Game:spaceSides(list)
	list = list or {}
	if self.space then
		for id, s in pairs(self.space.sides) do
			if s.scene and not s.scene.released then list[#list + 1] = { scene = s.scene, x = s.x, y = s.y, bubble = id } end
		end
	end
	local t = self.spaceTrail
	if t and t.scene and not t.scene.released then list[#list + 1] = { scene = t.scene, x = t.x, y = t.y, spaceTrail = true } end
	return list
end

-- Everything the space kept alive goes (a load, a cut to another map).
function Game:dropSystemSpace(forget)
	if self.space then
		for id, s in pairs(self.space.sides) do
			if s.scene then s.scene:releaseScene(forget) end
			self.space.sides[id] = nil
		end
	end
	if self.spaceTrail then self.spaceTrail.scene:releaseScene(forget) end
	self.spaceTrail, self.spaceStage = nil, nil
end

local function busy(game)
	local p = game.player
	return not p or p.dead or p.dockState or game.state ~= "playing" or game.lane or game.cover
		or p.launch or p.driverTractor or game.driverMenu or game.pendingFlight
end

local function viewAhead(game) return game:viewReach() + T.laneStageAhead end

-- Each step: notice when you cross a bubble's edge (the crossing itself
-- runs after the step: Game:crossSpace).
function Game:updateSystemSpace(dt)
	if self.sideScene or busy(self) then return end
	local p = self.player
	local x, y = p.body:getPosition()
	if self.space then
		local clock = self.universe.clock
		for _, id in ipairs(Fields.systemBodies(self.space.system)) do
			local cx, cy = Fields.bodyCenter(id, clock)
			if (x - cx) ^ 2 + (y - cy) ^ 2 < (Fields[id].radius - T.spaceHandoff) ^ 2 then
				self.pendingSpace = id
				return
			end
		end
	elseif Fields.openEdge(self.fieldId) then
		-- (on the way out to a cartel grid's gate, the lane takes you)
		if x * x + y * y > (self.arenaRadius + T.spaceHandoff) ^ 2 and not self:onMoonRoad(x, y) then self.pendingSpace = "out" end
	end
end

-- Each frame: build what's coming up, a slice at a time, and let go of
-- what's well behind.
function Game:updateSpaceStaging()
	if self.sideScene then return end
	local p = self.player
	local x, y
	if p and not p.dead and p.body and not p.body:isDestroyed() then x, y = p.body:getPosition()
	else x, y = self.camera.x, self.camera.y end
	local ahead, behind = viewAhead(self), viewAhead(self) + T.laneDropBehind
	local clock = self.universe.clock
	if self.space then
		self:placeBuoys()
		sweep(self)
		for _, id in ipairs(Fields.systemBodies(self.space.system)) do
			local cx, cy = Fields.bodyCenter(id, clock)
			local d = sqrt((x - cx) ^ 2 + (y - cy) ^ 2) - Fields[id].radius
			local side = self.space.sides[id]
			if side then side.x, side.y = cx, cy end
			if d < ahead then
				if not side then
					side = { stage = self:stageField(id), x = cx, y = cy }
					self.space.sides[id] = side
				end
				if not side.scene and not side.failed and Game.advanceStage(side.stage, T.laneStageBudget) then
					side.scene, side.failed = side.stage.scene, side.stage.failed
					if side.scene then side.scene.time = self.time end
				end
			elseif side and d > behind then
				if side.scene then side.scene:releaseScene() end
				self.space.sides[id] = nil
			end
		end
		return
	end
	local planet = Fields.systemOf(self.fieldId)
	if not planet then return end
	local d = self.arenaRadius - sqrt(x * x + y * y)
	local cx, cy = Fields.bodyCenter(self.fieldId, clock)
	local t = self.spaceTrail
	if t then
		-- the space slides past as this map rides round the wheel
		t.x, t.y = -cx, -cy
		t.scene:placeBuoys()
		sweep(t.scene)
		if d > behind then
			t.scene:releaseScene()
			self.spaceTrail = nil
		end
		return
	end
	if d < ahead then
		local st = self.spaceStage
		if not st then
			st = { stage = self:stageField(spaceId(planet)) }
			self.spaceStage = st
		end
		st.x, st.y = -cx, -cy
		if Game.advanceStage(st.stage, T.laneStageBudget) then
			self.spaceStage = nil
			if st.stage.scene then
				st.stage.scene.time = self.time
				self.spaceTrail = { scene = st.stage.scene, x = st.x, y = st.y }
			end
		end
	elseif self.spaceStage and d > behind then
		self.spaceStage = nil
	end
end

-- Finish building a stage now (you got there first).
local function finish(stage)
	while not Game.advanceStage(stage, 1) do end
	return stage.scene
end

-- Hand the player from this game into `scene`, which sits at (ox, oy) from
-- here (its coordinates + offset = ours) and moves at (ovx, ovy). Only your
-- ship and the camera move; this game becomes a side scene, which is
-- returned.
local function handoff(game, id, scene, ox, oy, ovx, ovy)
	local p = game.player
	local px, py = p.body:getPosition()
	local vx, vy = p.body:getLinearVelocity()
	local at = { x = px - ox, y = py - oy, angle = p.body:getAngle(), vx = vx - ovx, vy = vy - ovy }
	local spin = p.body:getAngularVelocity()
	local carry = game:carryFlight(p)
	local record = Ship.record(p)
	local camX, camY = game.camera.x, game.camera.y
	local effects = game.effects
	local behind = game:retainField()
	behind.pendingSpace, behind.spaceTrail, behind.spaceStage = nil, nil, nil
	game:loadField(id, { player = record, at = at, prepared = scene, retain = true, quiet = true, deferALife = true })
	p = game.player
	p.body:setAngularVelocity(spin)
	game:restoreFlight(p, carry, -ox, -oy)
	game.inputTranslation = { x = -ox, y = -oy }
	game.camera.x, game.camera.y = camX - ox, camY - oy
	game.camera.backgroundX = (behind.camera.backgroundX or 0) + ox
	game.camera.backgroundY = (behind.camera.backgroundY or 0) + oy
	for _, fx in ipairs(effects or {}) do
		if fx.x then fx.x, fx.y = fx.x - ox, fx.y - oy; table.insert(game.effects, fx) end
	end
	return behind
end

-- Across a bubble's edge: "out" into the space from the map you're in, or
-- into map `id` from the space.
function Game:crossSpace(to)
	if busy(self) then return end
	local clock = self.universe.clock
	if to == "out" then
		local planet = Fields.systemOf(self.fieldId)
		if not planet then return end
		local here = self.fieldId
		local cx, cy = Fields.bodyCenter(here, clock)
		local t = self.spaceTrail
		local scene = t and t.scene
		if not scene then
			local st = self.spaceStage or { stage = self:stageField(spaceId(planet)) }
			scene = finish(st.stage)
			if not scene then return end
		end
		self.spaceTrail, self.spaceStage = nil, nil
		-- the space sits at -c from this map
		local vx, vy = Fields.bodyVelocity(here, clock)
		local bubble = handoff(self, spaceId(planet), scene, -cx, -cy, -vx, -vy)
		self.space.sides[here] = { scene = bubble, x = cx, y = cy }
	else
		local side = self.space and self.space.sides[to]
		if not side then
			local cx, cy = Fields.bodyCenter(to, clock)
			side = { stage = self:stageField(to), x = cx, y = cy }
		end
		local scene = side.scene or finish(side.stage)
		if not scene then return end
		-- the other bubbles go; the space stays behind you a while
		for id, s in pairs(self.space.sides) do
			if id ~= to and s.scene then s.scene:releaseScene() end
			self.space.sides[id] = nil
		end
		local cx, cy = Fields.bodyCenter(to, clock)
		local vx, vy = Fields.bodyVelocity(to, clock)
		local space = handoff(self, to, scene, cx, cy, vx, vy)
		space.space = { system = space.space.system, sides = {} }
		self.spaceTrail = { scene = space, x = -cx, y = -cy }
	end
	-- name the space you're now in (src/hud.lua fades it in and out)
	local F = Fields[self.fieldId]
	local name = F and F.space and (Fields[F.space].name .. " system") or (F and F.name)
	if name then self.placeTitle = { text = name, at = love.timer.getTime() } end
	self:updateALife(true)
end

-- Where to write a save made out in space: the nearest bubble's map, with
-- you where you are relative to it (outside its edge), and how fast that
-- map is moving.
function Game:spaceSaveFrame()
	if not self.space then return end
	local p = self.player
	local x, y = 0, 0
	if p and p.body and not p.body:isDestroyed() then x, y = p.body:getPosition() end
	local best, bx, by, bd
	for _, id in ipairs(Fields.systemBodies(self.space.system)) do
		local cx, cy = Fields.bodyCenter(id, self.universe.clock)
		local d = (x - cx) ^ 2 + (y - cy) ^ 2 - Fields[id].radius ^ 2
		if not bd or d < bd then best, bx, by, bd = id, cx, cy, d end
	end
	return best, bx, by, Fields.bodyVelocity(best, self.universe.clock)
end

-- The space's side scenes join the lane's (src/transit.lua).
local laneSides, laneOwns = Game.sideScenes, Game.sideOwns
function Game:sideScenes() return self:spaceSides(laneSides(self)) end
function Game:sideOwns(id)
	if laneOwns(self, id) then return true end
	for _, side in ipairs(self:spaceSides()) do
		local online = side.scene.alifeOnline
		if online and online[id] then return true end
	end
	return false
end

end
