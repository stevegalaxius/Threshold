local DebrisView = require("src.sleeping_debris_view")
local NpcAccess = require("src.npc_access")
--[[
	The flight-toy arena: one Box2D world, a flat list of entities (ships
	and asteroids), and lists of projectiles, pickups and effects. Systems
	are just functions that loop over those lists each step.

	This is the loaded instance layer. Scenery and unmanaged ships are rebuilt on
	arrival; selected world objects are restored from src/persistence.lua.
	Station traders use persistent records and temporary bodies (src/alife.lua).
	The universe in src/world.lua keeps those records alongside station
	storage, hangars, home, travel and save state.
]]

local data = require("src.data")
local T = require("src.tuning")
local softBoundary=require("src.soft_boundary")
local Ship = require("src.ship")
local Combat = require("src.combat")
local Aggression = require("src.aggression")
local HullShape = require("src.hullshape")
local Stations = require("src.stations")
local Weapons = require("src.weapons")
local AI = require("src.ai")
local Camera = require("src.camera")
local events = require("src.events")
local History = require("src.simulation_history")
local Fields = require("src.fields")
local Locations = require("src.locations")
local Cyclers = require("src.cyclers")
local Hold = require("src.inventory.hold")
local Grid = require("src.inventory.grid")
local Shapes = require("src.inventory.shapes")
local Persistence = require("src.persistence")
local ALife = require("src.alife")
local Fuel = require("src.reactor_fuel")
local ItemUse = require("src.item_use")
local Mining = require("src.mining")

local Game = {}
Game.__index = Game

local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

function Game.new(opts)
	opts = opts or {}
	-- every cycler hull's map, now the data is in (src/cyclers.lua)
	Cyclers.installMaps()
 if not opts.universe and not opts.preview and love.filesystem.getInfo('world_layout.lua') then
  local ok,err=require('src.world_authoring').loadDefinition()
  if not ok then print('World layout could not be loaded: '..tostring(err)) end
 end
	local self = setmetatable({}, Game)
	love.physics.setMeter(64)
	self.world = love.physics.newWorld(0, 0, true)
	self.world:setCallbacks(function(...) self:beginContact(...) end)

	self.preview = opts.preview
	self.idCounter = 0
	self.entities = {}
	self.projectiles = {}
	self.pickups = {}
	self.effects = {}
	self.toasts = {}
	self.contacts = {}
	self.time = 0
	self.arenaRadius = 4500
	self.camera = Camera.new()

	self.playerHull = opts.hull or "intaki_wisp"
	self.kills = 0
	self.state = "playing"
	self.stats = { maxImpulse = 0, maxImpactSpeed = 0 }
	if opts.universe then self.universe = opts.universe else self:newUniverse() end
	-- a lane built ahead of you (Game:stageLane) is laid out from its trip
	self.trip = opts.trip

	self:loadField(opts.field or Fields.start)
	if not opts.preview then require("src.reputation").listen(self); require("src.news").listen(self) end
	return self
end

-- Keep this map alive as a side scene (Game:stepScene) while the player
-- carries on in the next one: the planet behind a lane's mouth, or the lane
-- behind you once you're out of it. Everything in it stays where it is and
-- keeps moving. A-Life ships stay owned by this world until they fly
-- across to its neighbour or are captured on unload.
function Game:retainField(opts)
	self:returnNearbyDebris()
	self.borrowedDebris = nil
	opts = opts or {}
	Mining.captureResources(self)
	self.alifeActiveArea = nil
	local scene = setmetatable({}, Game)
	for k, v in pairs(self) do scene[k] = v end
	scene.camera = Camera.new()
	for k, v in pairs(self.camera) do scene.camera[k] = v end
	scene.trip = nil
	if opts.lane then
		scene.trip = {}
		for _, key in ipairs({"from","to","length","bearing","moon","rot","origin","destination","au"}) do
			scene.trip[key] = self.trip[key]
		end
	end
	scene.contacts = {}
	scene.alifeOnline, scene.alifeActiveArea, scene.preview = self.alifeOnline or {}, nil, true
	scene.laneStage = nil
	for _, ship in pairs(scene.alifeOnline) do ship.alifeGame = scene end
	scene.autosaveOff, scene.sideScene, scene.live = true, true, true
	scene.toasts, scene.flash, scene.cover, scene.trail = {}, nil, nil, nil
	scene.pendingGate, scene.pendingFlight, scene.pendingArrive = nil, nil, nil
	scene.world:setCallbacks(function(...) scene:beginContact(...) end)
	-- the player's ship leaves with the player; this map keeps the rest
	local p = self.player
	if p then
		for i, o in ipairs(scene.entities) do
			if o == p then table.remove(scene.entities, i) break end
		end
	end
	scene.player = nil
	scene.effects = {}
	scene.lastClock = self.universe.clock
	-- its body stays in this world otherwise: the ship goes on as a record
	if p then
		if p.body and not p.body:isDestroyed() then p.body:destroy() end
		p.removed = true
	end
	-- the map's mining rocks and loose pickups now belong to the scene
	self.miningLive, self.alifeOnline = {}, {}
	return scene
end

-- A side scene's world goes: what's in it is written back first (its area,
-- its mining rocks, any A-Life ships it had woken), then its bodies freed.
-- forget: the universe it belonged to is being replaced (a load, a new
-- game): nothing is written back.
function Game:releaseScene(forget)
	if self.released then return end
	self.released = true
	if not forget then
		if self.field and not self.field.transit and self.universe then self:captureArea() end
		Mining.unload(self)
		for id, e in pairs(self.alifeOnline or {}) do
			ALife.capture(self, e, true)
			self.alifeOnline[id] = nil
		end
	end
	for _, e in ipairs(self.entities or {}) do e.removed = true end
	for _, e in ipairs(self.sleepers or {}) do e.removed = true end
	if self.world and not self.world:isDestroyed() then self.world:destroy() end
end

-- Building a map over several frames (Game:stageField): the spawners hand
-- the frame back once the slice's time is up. Only inside a staging
-- coroutine, and never while a saved area is being restored (that walks
-- the universe's shared records, which the running game may change).
Game.staging = nil
function Game.buildYield()
	local st = Game.staging
	if not st or st.noYield or coroutine.running() ~= st.co then return end
	if love.timer.getTime() >= st.deadline then coroutine.yield() end
end

-- Start building field `id` off to the side, for the player to fly into.
-- Returns a stage: Game.advanceStage(stage, seconds) builds on, and
-- stage.scene is the finished side scene.
function Game:stageField(id, trip)
	local universe = self.universe
	local stage = {}
	stage.co = coroutine.create(function()
		local scene = Game.new({ field = id, universe = universe, preview = true, trip = trip })
		scene.autosaveOff, scene.sideScene, scene.live = true, true, true
		if scene.player then scene:remove(scene.player, true) end
		scene.player = nil
		return scene
	end)
	return stage
end

function Game.advanceStage(stage, budget)
	if stage.scene or stage.failed then return true end
	local before = Game.staging
	Game.staging = stage
	stage.deadline = love.timer.getTime() + budget
	local ok, result = coroutine.resume(stage.co)
	Game.staging = before
	if not ok then
		print("Building the next map failed: " .. tostring(result))
		stage.failed = true
		return true
	end
	if coroutine.status(stage.co) == "dead" then stage.scene = result return true end
	return false
end

-- One step of a side scene: everything in it moves on with the universe's
-- clock (which the player's own game advances), with no player in it.
function Game:stepScene(dt, time)
	if self.released then return end
	self.time = time - dt
	self:step(dt)
	self:ageEffects(dt)
	self.lastClock = self.universe.clock
	if self.focus and self.universe.clock >= (self.miningNext or 0) then
		self.miningNext = self.universe.clock + 0.5
		Mining.materialize(self)
	end
end

-- Clear the arena and build a level (a playing field, src/fields.lua) in
-- it: its contents, its mass drivers and its enemies. Then the player:
--   opts.player  a ship record to fly in (Ship.record), or a fresh one
--   opts.at      where: { station = key } docked there, { driver = fieldId }
--                coming out of the driver from that planet, { x, y, angle,
--                vx, vy }, or the field's spawn point
function Game:loadField(id, opts)
	self:returnNearbyDebris()
	self.borrowedDebris = nil
	opts = opts or {}
	if self.universe then Cyclers.setClock(self.universe.clock) end
	require("src.comms").reset(true)   -- conversations hold this map's ships
	Mining.unload(self)
	self.miningNext = nil
	self:captureALife(true)
	self.alifeNext, self.alifeRemoteSlot, self.alifeStage = nil, nil, nil
	if not opts.skipCapture then self:captureArea() end
	-- Side scenes the trip kept (the planet behind the lane, the one built
	-- ahead) go with the lane, unless one is the map being adopted.
	if not opts.retain and self.trail then self:dropTrail(opts.skipCapture) end
	if self.laneStage and not opts.retain then self:dropLaneStage(opts.skipCapture) end
	if not opts.retain then self:dropSystemSpace(opts.skipCapture) end
	if not opts.retain and self.trip then
		local function drop(scene) if scene and scene ~= opts.prepared then scene:releaseScene(opts.skipCapture) end end
		drop(self.trip.originScene)
		drop(self.trip.dest and self.trip.dest.scene)
	end
	if not opts.retain then
		-- Unloading a field ends ownership of the whole Box2D world, including
		-- native broad-phase/contact allocations and any untracked bodies.
		local adoptingCurrent = opts.prepared and opts.prepared.world == self.world
		if not adoptingCurrent then
			for _, e in ipairs(self.entities) do e.removed = true end
			for _, e in ipairs(self.sleepers or {}) do e.removed = true end
			if not self.world:isDestroyed() then self.world:destroy() end
		end
	end
	self.world = opts.prepared and opts.prepared.world or love.physics.newWorld(0, 0, true)
	self.world:setCallbacks(function(...) self:beginContact(...) end)
	self.sleepers, self.sleepTick, self.sleepCursor = {}, T.sleepEvery, nil   -- first step sorts them
	self.entities, self.projectiles, self.pickups, self.effects, self.contacts = {}, {}, {}, {}, {}
	self.pickupBodies = {}
	self.player, self.playerHusk, self.deathX, self.deathY = nil, nil, nil, nil
	self.wreckContractNotice = nil
	self.fieldId = id
	self.field = assert(Fields[id], "unknown field " .. tostring(id))
	-- arriving on a dark grid puts it on your charts (src/dark.lua)
	if self.field.dark and self.universe and not self.preview then require("src.dark").discover(self.universe, id) end
	self.arenaRadius = self.field.radius or 10000
	self.well, self.lane, self.driverMenu, self.ladder = nil, nil, nil, nil
	self.space, self.spaceBuoys = nil, nil
	self.beltLanes, self.rockKeepOut = nil, nil
	if not self.field.transit then self.trip = nil end
	self.stationCount = 0
	if opts.prepared then
		local scene = opts.prepared
		for _, key in ipairs({ "entities", "sleepers", "sleepTick", "projectiles", "pickups", "effects",
			"contacts", "well", "moonGates", "stationCount", "idCounter", "ladder", "miningLive", "pickupBodies", "lane", "arenaRadius",
			"space", "spaceBuoys" }) do
			self[key] = scene[key]
		end
		-- A-Life ships the scene already had flying (woken ahead of you)
		-- stay as they are, now this game's
		self.alifeOnline = self.alifeOnline or {}
		for id, e in pairs(scene.alifeOnline or {}) do self.alifeOnline[id] = e; e.alifeGame = self end
		scene.alifeOnline = {}
		self.world:setCallbacks(function(...) self:beginContact(...) end)
		scene.released = true
	else
		self.restoringArea = self.universe.areas and self.universe.areas[id]
		self.field.build(self)
		self:spawnLaneBuoys()
		self:spawnMoonGates()
		if Game.staging then Game.staging.noYield = true end
		self:restoreArea(self.restoringArea)
		if Game.staging then Game.staging.noYield = nil end
		self.restoringArea = nil
		require("src.satellites").populate(self)
		self:spawnFieldEnemies()
	end
	if opts.prepared then self:syncLocations() end
	self:placePlayer(opts.player, opts.at)
	if not opts.retain and not self.preview and self.player and self.moonGates and not self.lane then
		self:prepareMoonLane(self.player.body:getPosition())
	end
	-- Cull distant generated debris before NPC placement and the first AI step.
	-- Otherwise local steering scans the entire freshly built belt once.
	if not opts.prepared then self:updateSleepers() end
	ALife.seed(self)
	if not opts.deferALife then self:updateALife(true) end
	-- the new level's name replaces any still showing (the game builds
	-- Earth before loading the save, which flashed EARTH wherever you were)
	for i = #self.toasts, 1, -1 do
		if self.toasts[i].big then table.remove(self.toasts, i) end
	end
	if not opts.quiet then self:toast(self.field.name:upper(), 2, nil, true) end
end

function Game:nextId()
	self.idCounter = self.idCounter + 1
	return self.idCounter
end

-- Spawning -------------------------------------------------------------------

-- A new player ship at the field's spawn point. hullId can instead be a
-- ship record (Ship.record) to bring back a parked or saved ship.
function Game:spawnPlayer(hullId, loadout, cargo)
	if self.player and not self.player.removed then self:remove(self.player) end
	local rec = type(hullId) == "table" and hullId or { hull = hullId, loadout = loadout, cargo = cargo }
	if not data.hulls[rec.hull or self.playerHull] then rec = { hull = T.starterHull } end
	self.playerHull = rec.hull or self.playerHull
	local sx, sy = self.field.spawn[1], self.field.spawn[2]
	local p = Ship.new(self, { hull = self.playerHull, loadout = rec.loadout, triggers = rec.triggers, loads = rec.loads, cargo = rec.cargo, hold = rec.hold, armor = rec.armor,
		fuelCharge=rec.fuelCharge, fuelInitialized=rec.fuelInitialized, power=rec.power,
		x = sx, y = sy, angle = -pi / 2, color = rec.color, grid = true })
	p.isPlayer = true
	p.repairOrder=rec.repairOrder
	if rec.carried then p.carried=rec.carried;Ship.updateMass(p) end
	table.insert(self.entities, p)
	self.player = p
	self.state = "playing"
	self.camera.x, self.camera.y = sx, sy
	return p
end

-- opts.idle: it minds its own business until the player comes close or
-- shoots it (enemies placed by a level); otherwise it comes straight for
-- the player.
function Game:spawnEnemy(id, x, y, opts)
	Game.buildYield()
	local def = assert(data.enemies[id], "unknown enemy " .. tostring(id))
	local angle = 0
	if self.player and not self.player.dead then
		local px, py = self.player.body:getPosition()
		angle = math.atan2(py - y, px - x)
	end
	local e = Ship.new(self, { hull = def.hull, loadout = def.loadout, cargo = def.cargo, x = x, y = y, angle = angle, enemy = def })
	e.scriptedEnemy = true
	e.aggro = not (opts and opts.idle)
	table.insert(self.entities, e)
	return e
end

-- A drone from a drone bay: a small AI ship on the launcher's side, in the
-- launcher's paint, that fights until its life runs out or it's destroyed.
local DRONE_AI = { style = "orbit", range = 450, accuracy = 0.6, throttle = 0.9, burstOn = 1.2, burstOff = 0.8 }
-- The drone comes out of the least worn stack in the hold, and carries
-- its wear (the share of armour it had lost) back in when it docks.
function Game:launchDrone(owner, item, x, y, angle)
	local shot = item.shot
	local wear = 0
	if owner.hold then
		-- the count already went down (Weapons took the ammo); take that stack
		local bestG, bestS
		for _, g in ipairs(owner.hold.grids) do
			for _, s in ipairs(g.stacks) do
				if s.id == item.id and not s.inner and (not bestS or (s.wear or 0) < (bestS.wear or 0)) then bestG, bestS = g, s end
			end
		end
		if bestS then
			wear = bestS.wear or 0
			bestS.n = bestS.n - 1
			if bestS.n <= 0 then Grid.remove(bestG, bestS) end
		end
	end
	local d = Ship.new(self, {
		hull = shot.hull, cargo = shot.cargo, x = x, y = y, angle = angle,
		color = owner.color, enemy = { id = item.id, ai = DRONE_AI },
	})
	-- drones never expire: they come home once there's nothing to fight
	d.drone, d.owner, d.itemId = true, owner, item.id
	d.armor = d.stats.armor * (1 - wear)
	-- A ship never collides with its own drones (or they with each other):
	-- Box2D skips contacts between fixtures sharing a negative group index.
	-- (Group indexes are 16-bit, so hand them out from a small counter.)
	if not owner.collisionGroup then
		self.groupCounter = (self.groupCounter or 0) % 30000 + 1
		owner.collisionGroup = -self.groupCounter
		for _, f in ipairs(owner.body:getFixtures()) do f:setGroupIndex(owner.collisionGroup) end
	end
	for _, f in ipairs(d.body:getFixtures()) do f:setGroupIndex(owner.collisionGroup) end
	local vx, vy = owner.body:getLinearVelocity()
	d.body:setLinearVelocity(vx + cos(angle) * shot.speed, vy + sin(angle) * shot.speed)
	table.insert(self.entities, d)
	return d
end

-- A point a given distance from the player, kept inside the arena.
function Game:spawnPoint(minD, maxD)
	local cx, cy = 0, 0
	if self.player and not self.player.dead then cx, cy = self.player.body:getPosition() end
	for _ = 1, 20 do
		local a = random() * pi * 2
		local d = minD + random() * (maxD - minD)
		local x, y = cx + cos(a) * d, cy + sin(a) * d
		if x * x + y * y < (self.arenaRadius - 200) ^ 2 and self:isClear(x, y, 150) then return x, y end
	end
	local a = random() * pi * 2
	return cos(a) * (self.arenaRadius - 300), sin(a) * (self.arenaRadius - 300)
end

-- What a sleeping piece of debris has instead of a body: just enough for
-- drawing it (and for anything that asks where it is).
local Ghost = {}
Ghost.__index = Ghost
function Ghost:getPosition() return self.x, self.y end
function Ghost:setPosition(x, y) self.x, self.y = x, y end
function Ghost:getAngle() return self.a end
function Ghost:getLinearVelocity() return 0, 0 end
function Ghost:destroy() end

-- Sleeping debris. Around a planet, every loose rock, ice chunk and piece
-- of junk just circles with the current, so the ones far from the player
-- don't need simulating: they're taken out of the world (their bodies
-- switched off, out of self.entities) and kept as an orbit (radius, angle
-- at a time, turn rate), and put back, exactly where that orbit has
-- carried them, when the player comes near. Far from the player is past
-- T.sleepFar; they wake inside T.sleepNear. Checked every T.sleepEvery
-- steps.
function Game:sleeperPos(e)
	local o = e.sleep
	-- (made asleep and never moved: right where it was put)
	if o.still then return e.body.x, e.body.y, o.a end
	local w = self.well
	-- no well (a lane): it just carries on in a straight line
	if not o.r then
		local t = self.time - o.t
		return o.x + o.vx * t, o.y + o.vy * t
	end
	local a = o.a + o.rate * (self.time - o.t)
	return w.x + cos(a) * o.r, w.y + sin(a) * o.r, a
end

-- Is any ship's body within r (plus a little) of (x, y)?
function Game:shipNear(x, y, r)
	r = r + 60
	local hit = false
	self.world:queryBoundingBox(x - r, y - r, x + r, y + r, function(fixture)
		local o = fixture:getUserData()
		if o and o.kind == "ship" and not fixture:isSensor() then hit = true; return false end
		return true
	end)
	return hit
end

function Game:updateSleepers()
	local w = self.well
	self.sleepTick = (self.sleepTick or 0) + 1
	local p = self.player
	local px, py
	if p and not p.dead then px, py = p.body:getPosition() else px, py = self.camera.x, self.camera.y end
	local far2, near2 = T.sleepFar ^ 2, T.sleepNear ^ 2
	-- Zoomed out, the screen reaches past sleepNear: what's on it is kept
	-- awake too (with T.sleepViewMargin to spare, and that again before it
	-- sleeps), so shots and traffic out there hit real rock. Only the
	-- screen's rectangle counts, so zooming out costs no more than it shows.
	local cam = self.camera
	local cx, cy, hw, hh = 0, 0, -1, -1
	if cam and cam.zoom and love.graphics then
		local sw, sh = love.graphics.getDimensions()
		local z = max(cam.zoom, 0.01)
		cx, cy = cam.x or px, cam.y or py
		hw, hh = sw / (2 * z) + T.sleepViewMargin, sh / (2 * z) + T.sleepViewMargin
		-- (near the player's own circle already covers it)
		if hw * hw + hh * hh < near2 then hw, hh = -1, -1 end
	end
	local m2 = T.sleepViewMargin
	local abs = math.abs
	-- Wake the ones the player is coming up on. A slice of them each step,
	-- so each is still looked at once every T.sleepEvery + 1 steps, but
	-- the work is spread out instead of landing on one step as a hitch
	-- (a ringed planet has over ten thousand). The first step after a map
	-- is made or handed over looks at all of them.
	local sl = self.sleepers
	local n = #sl
	local count = self.sleepCursor and math.ceil(n / (T.sleepEvery + 1)) or n
	local i = self.sleepCursor or 1
	while count > 0 and n > 0 do
		count = count - 1
		if i > n then i = 1 end
		local e = sl[i]
		local wake, x, y, a = false
		if not e.removed then
			if e.sleep.still then x, y, a = e.body.x, e.body.y, e.sleep.a else x, y, a = self:sleeperPos(e) end
			wake = (x - px) ^ 2 + (y - py) ^ 2 < near2 or (abs(x - cx) < hw and abs(y - cy) < hh)
			-- not right on top of a ship (traffic passing through it while
			-- it slept): it would wake inside the hull and wreck it. It
			-- tries again next time round, once the ship's clear.
			if wake and self:shipNear(x, y, e.radius) then wake = false end
		end
		if e.removed or wake then
			DebrisView.remove(sl, e)
			-- out of the list: the last one takes its place (and is looked
			-- at next)
			sl[i] = sl[n]; sl[n] = nil; n = n - 1
		else
			i = i + 1
		end
		if wake then
			local o = e.sleep
			e.sleep = nil
			self:debrisBody(e, x, y, e.body.a, o.spin)
			if o.r then
				local v = o.rate * o.r
				e.body:setLinearVelocity(-sin(a) * v, cos(a) * v)
			elseif e.drift then
				-- (made still, set moving when it wakes: a lane's rock
				-- drifting onto the road)
				e.body:setLinearVelocity(e.drift[1], e.drift[2])
				e.drift = nil
			else
				e.body:setLinearVelocity(o.vx, o.vy)
			end
			table.insert(self.entities, e)
		end
	end
	self.sleepCursor = i
	-- and, every T.sleepEvery + 1 steps, put the far ones to sleep
	if self.sleepTick <= T.sleepEvery then return end
	self.sleepTick = 0
	local awake = {}
	for _, e in ipairs(self.entities) do
		local slept = false
		if e.kind == "asteroid" and not e.giant and not e.miningId and not (self.borrowedDebris and self.borrowedDebris[e]) and not e.dead and not e.removed and not e.reentry then
			local b = e.body
			local x, y = b:getPosition()
			if (x - px) ^ 2 + (y - py) ^ 2 > far2 and not (abs(x - cx) < hw + m2 and abs(y - cy) < hh + m2) then
				local vx, vy = b:getLinearVelocity()
				if w then
					local dx, dy = x - w.x, y - w.y
					local r2 = dx * dx + dy * dy
					e.sleep = { r = sqrt(r2), a = math.atan2(dy, dx), t = self.time, rate = (dx * vy - dy * vx) / max(r2, 1),
						spin = b:getAngularVelocity() }
				else
					e.sleep = { x = x, y = y, vx = vx, vy = vy, t = self.time, spin = b:getAngularVelocity() }
				end
				-- out of the physics world entirely (an inactive body still
				-- costs Box2D a little every step, and there are thousands)
				e.body = setmetatable({ x = x, y = y, a = b:getAngle() }, Ghost)
				b:destroy()
				e.previousBody = nil
				sl[#sl + 1] = e
				DebrisView.add(sl, e)
				slept = true
			end
		end
		if not slept then awake[#awake + 1] = e end
	end
	self.entities = awake
end

-- Debris kinds (see Fields.mixes): shade/colour, how tough per px^2, and
-- what they break into.
local DEBRIS = {
	rock = { fill = { 0.24, 0.24, 0.27 }, line = { 0.6, 0.62, 0.68 }, tough = 1, breaks = "rock" },
	ice = { fill = { 0.42, 0.55, 0.62 }, line = { 0.8, 0.92, 1 }, tough = 0.6, breaks = "ice" },
	junk = { fill = { 0.25, 0.27, 0.31 }, line = { 0.66, 0.71, 0.78 }, tough = 0.8, breaks = "junk" },
	sat = { fill = { 0.3, 0.31, 0.34 }, line = { 0.8, 0.83, 0.88 }, tough = 0.7 },   -- bursts, no pieces
}
Game.DEBRIS = DEBRIS
-- What a drilled piece of each kind of debris drops when it breaks.
local Ore = require("src.ore")
local RockChips = require("src.rock_chips")

-- The convex hull of a flat list of points (x1, y1, x2, y2, ...), as the
-- same kind of list, counter-clockwise (monotone chain).
local function convexHull(v)
	local pts = {}
	for i = 1, #v, 2 do pts[#pts + 1] = { v[i], v[i + 1] } end
	table.sort(pts, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
	local function cross(o, a, b) return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1]) end
	local lower, upper = {}, {}
	for _, p in ipairs(pts) do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do table.remove(lower) end
		lower[#lower + 1] = p
	end
	for i = #pts, 1, -1 do
		local p = pts[i]
		while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 0 do table.remove(upper) end
		upper[#upper + 1] = p
	end
	local out = {}
	for i = 1, #lower - 1 do out[#out + 1] = lower[i][1]; out[#out + 1] = lower[i][2] end
	for i = 1, #upper - 1 do out[#out + 1] = upper[i][1]; out[#out + 1] = upper[i][2] end
	return out
end

-- A random kind from a mix of weights ({ rock = 5, ice = 2, ... }).

function Game:pickDebris(mix)
	mix = mix or (self.field and self.field.mix) or { rock = 1 }
	local total = 0
	for _, w in pairs(mix) do total = total + w end
	local r = random() * total
	for _, k in ipairs({ "rock", "ice", "junk", "sat" }) do
		local w = mix[k]
		if w then
			if r < w then return k end
			r = r - w
		end
	end
	return "rock"
end

-- A typical size for a piece of debris of this kind.
function Game:debrisSize(kind)
	if kind == "sat" then
		-- mostly small birds, now and then a big platform
		return random() < 0.15 and 60 + random() * 60 or 20 + random() * 35
	end
	if kind == "junk" then return 16 + random() ^ 2.5 * 130 end   -- scraps, and the odd wrecked hulk
	return 28 + random() ^ 2 * 100
end

-- A breakable piece of debris: rock, ice, junk or a satellite. They all
-- fly, collide and break the same way; only the look, the shape and how
-- tough they are differ.
function Game:spawnDebris(kind, x, y, radius)
	return self:spawnAsteroid(x, y, radius, kind)
end

-- asleep: made straight into a sleeper (Game:updateSleepers), standing
-- still, with no body until the player comes near: how a lane's walls and
-- the rock past a map's edge are laid out, thousands at a time.
function Game:spawnAsteroid(x, y, radius, kind, savedVerts, asleep)
	Game.buildYield()
	kind = kind or "rock"
	local D = DEBRIS[kind] or DEBRIS.rock
	local verts = {}
	if kind == "sat" then
		-- a boxy bus (the panels are drawn, not collided)
		local h = radius * 0.45
		verts = { -h, -h, h, -h, h, h, -h, h }
	elseif kind == "junk" then
		-- jagged, flat scraps
		local n = random(4, 6)
		for j = 0, n - 1 do
			local ang = j / n * pi * 2 + (random() - 0.5) * 0.5
			local rr = radius * (0.5 + 0.5 * random()) * (j % 2 == 0 and 1 or 0.7)
			table.insert(verts, cos(ang) * rr)
			table.insert(verts, sin(ang) * rr)
		end
	else
		for j = 0, 7 do
			local ang = j / 8 * pi * 2 + (random() - 0.5) * 0.35
			local rr = radius * ((kind == "ice" and 0.7 or 0.82) + (kind == "ice" and 0.3 or 0.18) * random())
			table.insert(verts, cos(ang) * rr)
			table.insert(verts, sin(ang) * rr)
		end
	end
	-- jagged outlines can come out concave: keep their convex hull, so
	-- every piece is a polygon (never a plain circle)
	if not love.math.isConvex(verts) then verts = convexHull(verts) end
	local e = { kind = "asteroid", debris = kind, id = self:nextId(), radius = radius, verts = savedVerts or verts,
		shade = 0.55 + random() * 0.25, fill = D.fill, line = D.line, blink = random() * 10,
		hp = radius * radius * T.asteroidToughness * D.tough }
	if not savedVerts then RockChips.seed(e) end
	local angle, spin = random() * pi * 2, (random() - 0.5) * (kind == "sat" and 0.2 or 0.6)
	if asleep then
		e.body = setmetatable({ x = x, y = y, a = angle }, Ghost)
		local w = self.well
		if w then
			local dx, dy = x - w.x, y - w.y
			e.sleep = { r = sqrt(dx * dx + dy * dy), a = math.atan2(dy, dx), t = self.time, rate = 0, spin = spin, still = true }
		else
			e.sleep = { x = x, y = y, vx = 0, vy = 0, t = self.time, spin = spin, still = true }
		end
		self.sleepers = self.sleepers or {}
		table.insert(self.sleepers, e)
		DebrisView.add(self.sleepers, e)
		return e
	end
	self:debrisBody(e, x, y, angle, spin)
	e.body:setLinearVelocity((random() - 0.5) * 20, (random() - 0.5) * 20)
	table.insert(self.entities, e)
	return e
end

-- The physics body for a piece of debris (made again when it wakes).
function Game:debrisBody(e, x, y, angle, spin)
	Game.buildYield()
	local kind, radius = e.debris, e.radius
	local body = love.physics.newBody(self.world, x, y, "dynamic")
	body:setAngle(angle or 0)
	local fixture = love.physics.newFixture(body, love.physics.newPolygonShape(e.verts), 1)
	fixture:setRestitution(kind == "ice" and 0.1 or 0.2)
	fixture:setFriction(kind == "ice" and 0.1 or 0.5)
	local m = 0.12 * radius * radius * (kind == "ice" and 0.6 or 1)
	body:setMassData(0, 0, m, m * radius * radius * 0.5)
	-- rocks around a planet keep their orbits, so no drag there
	body:setLinearDamping(self.field and self.field.rockDrag or 0.25)
	body:setAngularDamping(0.2)
	body:setAngularVelocity(spin or 0)
	fixture:setUserData(e)
	body:setUserData(e)
	e.body, e.fixture = body, fixture
end


local function moveLooseRock(from,to,rock,dx,dy,id)
	local body = rock.body
	local x,y = body:getPosition()
	local vx,vy = body:getLinearVelocity()
	local angle,spin = body:getAngle(),body:getAngularVelocity()
	local drag,angularDrag = body:getLinearDamping(),body:getAngularDamping()
	for i,e in ipairs(from.entities) do
		if e == rock then table.remove(from.entities,i);break end
	end
	body:destroy()
	rock.id,rock.previousBody = id,nil
	to:debrisBody(rock,x+dx,y+dy,angle,spin)
	rock.body:setLinearVelocity(vx,vy)
	rock.body:setLinearDamping(drag)
	rock.body:setAngularDamping(angularDrag)
	table.insert(to.entities,rock)
end

-- Return departing rocks to their owning grid, with the motion and damage
-- from the collision. A discarded transient grid leaves its rock here.
function Game:returnNearbyDebris(x,y)
	for rock,home in pairs(self.borrowedDebris or {}) do
		local keep = not rock.removed and not rock.dead and not home.scene.released
		if keep then
			local rx,ry = rock.body:getPosition()
			keep = x and (rx-x)^2+(ry-y)^2 < (self.player.halfLength+rock.radius+1500)^2
			if not keep then moveLooseRock(self,home.scene,rock,-home.x,-home.y,home.id) end
		end
		if not keep then self.borrowedDebris[rock] = nil end
	end
end

-- Box2D cannot make a contact across worlds. Give loose debris on the
-- ship's approach one real body in the active world before stepping it.
function Game:bringNearbyDebris(dt)
	local p = self.player
	if self.sideScene or not p or p.dead then return end
	local x, y = p.body:getPosition()
	if self.borrowedDebris then self:returnNearbyDebris(x,y) end
	if not (self.trip or self.trail or self.laneStage) then return end
	local vx, vy = p.body:getLinearVelocity()
	local padding = p.halfLength + 500
	for _, side in ipairs(self:sideScenes()) do
		local scene = side.scene
		local sx, sy = x - side.x, y - side.y
		if scene.debrisObserver ~= self.world then
			-- A freshly staged world sorted sleepers around its original spawn.
			scene.camera.x, scene.camera.y = sx, sy
			scene.sleepCursor = nil
			scene:updateSleepers()
			scene.debrisObserver = self.world
		end
		local nearby
		local ex, ey = sx + vx * dt, sy + vy * dt
		scene.world:queryBoundingBox(min(sx,ex)-padding, min(sy,ey)-padding,
			max(sx,ex)+padding, max(sy,ey)+padding, function(fixture)
				local rock = fixture:getUserData()
				if rock and rock.kind == "asteroid" and not rock.dead and not rock.giant and not rock.miningId then
					nearby = nearby or {}
					nearby[rock] = true
				end
				return true
			end)
		if nearby then
			self.borrowedDebris = self.borrowedDebris or {}
			for rock in pairs(nearby) do
				self.borrowedDebris[rock] = {scene=scene,x=side.x,y=side.y,id=rock.id}
				moveLooseRock(scene,self,rock,side.x,side.y,self:nextId())
			end
		end
	end
end

-- Is a circle at (x, y) clear of asteroids and structures (by margin)?
function Game:isClear(x, y, margin)
	if not self:areaObjectClear(x, y, margin) then return false end
	for _, o in ipairs(self.entities) do
		local kind = o.kind
		if kind == "asteroid" or kind == "structure" or kind == "planet" or kind == "station" or kind == "ship" then
			local ox, oy = o.body:getPosition()
			ox, oy = ox + (o.cx or 0), oy + (o.cy or 0)
			local r = (kind == "ship") and o.halfLength or o.radius
			if (ox - x) ^ 2 + (oy - y) ^ 2 < (r + margin) ^ 2 then return false end
		end
	end
	return true
end

-- One enormous rock, far too big to damage: a static body built from a
-- fan of triangles around a lumpy outline.
function Game:spawnGiantAsteroid(x, y, radius)
	Game.buildYield()
	local n = 28
	local outline = {}
	for j = 0, n - 1 do
		local ang = j / n * pi * 2
		local rr = radius * (0.88 + 0.12 * random())
		table.insert(outline, cos(ang) * rr)
		table.insert(outline, sin(ang) * rr)
	end
	local body = love.physics.newBody(self.world, x, y, "static")
	local e = { kind = "asteroid", giant = true, invulnerable = true, id = self:nextId(), radius = radius,
		outline = outline, tris = love.math.triangulate(outline), body = body, shade = 0.6, craters = {} }
	for _ = 1, 9 do
		local a, d = random() * pi * 2, random() * radius * 0.6
		table.insert(e.craters, { cos(a) * d, sin(a) * d, radius * (0.06 + random() * 0.1) })
	end
	for j = 0, n - 1 do
		local k = (j + 1) % n
		local f = love.physics.newFixture(body, love.physics.newPolygonShape(0, 0,
			outline[j * 2 + 1], outline[j * 2 + 2], outline[k * 2 + 1], outline[k * 2 + 2]))
		f:setFriction(0.6)
		f:setRestitution(0.15)
		f:setUserData(e)
	end
	body:setUserData(e)
	table.insert(self.entities, e)
	return e
end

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
function Game:currentSpeed(r)
	local w = self.well
	if not w then return 0 end
	-- easing off to a standstill over the outer part of the map, so past
	-- its edge nothing moving still looks right
	local R = self.arenaRadius or r
	local band = R * T.edgeCurrentFade
	local k = band > 0 and max(0, min(1, (R - r) / band)) or 1
	k = k * k * (3 - 2 * k)
	return w.flow * min(1, w.radius / 6000) * sqrt(w.radius / max(r, w.radius)) * T.currentScale * k
end

-- The current's velocity at (x, y): along the tangent, clockwise on screen.
function Game:flowAt(x, y)
	local w = self.well
	if not w then return 0, 0 end
	local dx, dy = w.x - x, w.y - y
	local r = max(sqrt(dx * dx + dy * dy), 1)
	local f = self:currentSpeed(r)
	return dy / r * f, -dx / r * f
end

-- Acceleration from the turning field on something at (x, y) moving at
-- (vx, vy): a drag along the tangent toward the current's speed, and, if
-- hold, just enough pull inward to keep whatever it's circling at on a
-- circle (zero for something not moving around the planet).
function Game:currentAt(x, y, vx, vy, hold)
	local w = self.well
	if not w then return 0, 0 end
	local dx, dy = w.x - x, w.y - y
	local r = max(sqrt(dx * dx + dy * dy), 1)
	local nx, ny = dx / r, dy / r
	local tx, ty = ny, -nx                     -- clockwise on screen
	local vt = vx * tx + vy * ty
	local s = (self:currentSpeed(r) - vt) * w.swirl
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
		if not e.removed and b:getType() == "dynamic" then
			local x, y = b:getPosition()
			local vx, vy = b:getLinearVelocity()
			local ax, ay
			if e.kind == "ship" then
				-- Ships ride the current through their own drag (see
				-- Ship.fly), and are held on the curve as they go round.
				local dx, dy = self.well.x - x, self.well.y - y
				local r = max(sqrt(dx * dx + dy * dy), 1)
				local tx, ty = dy / r, -dx / r
				local f = self:currentSpeed(r)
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
					local dx, dy = self.well.x - x, self.well.y - y
					local r = max(sqrt(dx * dx + dy * dy), 1)
					local f = self:currentSpeed(r)
					ax, ay = ax + dy / r * f * d, ay - dx / r * f * d
				end
				if e.orbitR then
					-- steer a newly arrived rock into its lane: a damped
					-- spring on its distance from the planet
					local dx, dy = self.well.x - x, self.well.y - y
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
	local w = self.well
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
		if not e.removed and not e.dockState and b:getType() == "dynamic" and (e.kind == "ship" or e.kind == "asteroid" or e.kind == "husk" or e.kind == "container") then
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
		elseif o.kind == "husk" or o.kind == "container" then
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
	self:armStation(e)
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
	-- the Heaven-Ladder's ring (src/transit.lua): its arcs turn about the planet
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

function Game:armStation(e)
	local list = {}
	for _, t in ipairs(e.def.turrets or {}) do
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
	e.cargo = setmetatable({}, ENDLESS)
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

function Game:tryBerthTractor(e, st, dock, berth, pose)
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
	local x, y = e.body:getPosition()
	local inZone, lx, _, side, dock = self:inTractorZone(st, x, y, assignedDock)
	if not inZone or relativeDockSpeed2(e, st) > 550^2 then return false end
	if require("src.queue").dockBusy(self, st, dock, e) then return false end
	local door = dock.x2 + e.halfLength + 40
	if not self:tractorPathClear(e, st, side, dock, lx, door) then return false end
	local bay = self:fitsDock(e, dock) and self:hangarFit(st, e.hull.id, e)
	-- A ship that doesn't fit the hangar (too wide for the door, no room
	-- inside, or a station with no hangar, like a cycler's) is caught on the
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
	local Approach = require("src.dock_approach")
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

-- The nearest free berth at the station that the ship fits on, or nil (no berths,
-- all taken, or all too small). Without one, the ship must fit the interior
-- or docking is refused; no overflow positions are generated.
function Game:freeBerth(st, e)
	local berths = st.def and st.def.berths
	if not berths or #berths == 0 then return nil end
	local taken = {}
	for _, o in ipairs(self.entities) do
		local ods = o ~= e and not o.dead and not o.removed and o.dockState
		if ods and ods.station == st and ods.berth then taken[ods.berth] = true end
		-- (caught on the runway for a berth: held for it from the catch)
		if ods and ods.station == st and ods.toBerth then taken[ods.toBerth.berth] = true end
	end
	for _,rec in ipairs(self:stationRoster(st)) do
		local slot=rec.mooring and self:stationMoorings(st)[rec.mooring]
		if slot and slot.berth then taken[slot.berth]=true end
	end
	local x, y = st.body:getLocalPoint(e.body:getPosition())
	local best, distance = nil, math.huge
	for i, b in ipairs(berths) do
  if not taken[i] and self:mooringFits(st,i,e.hull.id,e) then
			local d = (b.x - x)^2 + (b.y - y)^2
			if d < distance then best, distance = i, d end
		end
	end
	return best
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
		if o ~= e and (o.kind == "husk" or not wrecksOnly and o.kind == "ship")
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
	if o.kind == "husk" then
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
			if (tx - x) ^ 2 + (ty - y) ^ 2 > 200 ^ 2 then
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
			local arms = { { ra = a, a = a } }
			if k > 0 then arms[#arms + 1] = { ra = a + pi, a = a + pi } end
			self.spaceBuoys[#self.spaceBuoys + 1] = { x = 0, y = side * (s0 + (R - s0) * k / count), a = a, ra = a,
				rx = 0, ry = side * (s0 + (R - s0) * k / count), k = k, arms = arms, from = id, to = id .. ":cyclers" }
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

-- inner: what a loaded container carries (its hold).
function Game:spawnPickup(x, y, item, count, inner, tag)
	Game.buildYield()
	if data.items[item].kind == "container" then          -- a stowed container floats out as itself
		for _ = 1, count do self:spawnContainer(x + (random() - 0.5) * 40, y + (random() - 0.5) * 40, item, false, inner) end
		return
	end
	local a = random() * pi * 2
	local s = 40 + random() * 120
	local p = self:pickupView(x, y, item, count, cos(a) * s, sin(a) * s)
	p.tag = tag
	require("src.loose").adopt(self, p)
	return p
end

-- A live pickup with no record of its own (its record already exists).
function Game:pickupView(x, y, item, count, vx, vy)
	local p = { x = x, y = y, vx = vx or 0, vy = vy or 0, item = item, count = count, spin = random() * pi * 2 }
	table.insert(self.pickups, p)
	return p
end

-- Push something out of the player's hold: it floats out behind the ship
-- as an ordinary pickup (the tractor beam can reel it back in).
-- tag: the origin tag the goods carry (src/cargo_tags.lua); they keep it
-- floating, so a jettison and pickup doesn't launder them.
function Game:eject(e, id, count, inner, tag)
	local x, y = e.body:getPosition()
	local a = e.body:getAngle()
	local vx, vy = e.body:getLinearVelocity()
	local c, s = cos(a), sin(a)
	local back = e.tailX - 24
	local side = (random() - 0.5) * e.hull.radius
	if data.items[id].kind == "container" then
		local back2 = e.tailX - 40
		local boxes = {}
		for _ = 1, count do
			local box = self:spawnContainer(x + c * back2 - s * side, y + s * back2 + c * side, id, false, inner)
			box.tag = tag
			box.body:setLinearVelocity(vx - c * 60, vy - s * 60)
			boxes[#boxes + 1] = box
		end
		self:toast(("-%d %s"):format(count, data.items[id].name), 1.2, "pickup")
		events.emit("eject", e, id, count, nil, boxes)
		return
	end
	-- a VIP pushed out of the hold is an airlock (src/notables.lua): what
	-- floats away is their body
	if data.items[id].passengers and id == "vip" and e == self.player then
		require("src.notables").airlock(self)
		id = "vip_remains"
	end
	local pickup = self:pickupView(x + c * back - s * side, y + s * back + c * side, id, count,
		vx - c * 90 + (random() - 0.5) * 30, vy - s * 90 + (random() - 0.5) * 30)
	pickup.tag = tag
	require("src.loose").adopt(self, pickup)
	self:toast(("-%d %s"):format(count, data.items[id].name), 1.2, "pickup")
	events.emit("eject", e, id, count, pickup)
end

-- A cargo container floating in space: a box with a grid hold of its own.
-- loaded fills it from the item's fill table; inner is a hold it already
-- carries (one that was stowed or packed into a wreck). Like a husk it
-- soaks damage until it breaks, and then spills what it held.
function Game:spawnContainer(x, y, id, loaded, inner)
	Game.buildYield()
	id = id or "cargo_container"
	local item = data.items[id]
	local w, h = item.body[1], item.body[2]
	local body = love.physics.newBody(self.world, x, y, "dynamic")
	local hold = inner or Hold.new({ { key = "main", name = item.name, w = item.grid[1], h = item.grid[2] } })
	local e = {
		kind = "container", id = self:nextId(), item = id, body = body, hold = hold,
		w = w, h = h, radius = sqrt(w * w + h * h) / 2, halfLength = w / 2, hp = item.hp,
	}
	if loaded then
		Hold.fill(hold, require("src.loot_tables").fill(item, { area = self.fieldId }, nil, nil) , { random = random })
	end
	e.loot = Hold.totals(hold)
	local f = love.physics.newFixture(body, love.physics.newRectangleShape(w, h), 1)
	f:setRestitution(0.2)
	f:setFriction(0.5)
	f:setUserData(e)
	body:setUserData(e)
	body:setAngle(random() * pi * 2)
	body:setAngularVelocity((random() - 0.5) * 0.5)
	body:setLinearDamping(0.1)
	body:setAngularDamping(0.2)
	self:containerMass(e)
	table.insert(self.entities, e)
	return e
end

-- A container weighs its own mass plus what's in it.
function Game:containerMass(e)
	local m = data.items[e.item].mass
	for id, n in pairs(e.loot) do m = m + data.items[id].mass * n end
 m=m+Hold.innerMass(e.hold,data.items)
	m = m * T.massScale
	e.body:setMassData(0, 0, m, m * (e.w * e.w + e.h * e.h) / 12)
	e.massDirty = nil
end

-- The area's containers: its spawn sets (data/spawn_sets.lua, src/spawn.lua),
-- placed past minD. n is ignored now; the sets say how many.
function Game:spawnContainers(n, minD)
	require("src.spawn").baseline(self, minD or 600)
end

-- Put rolled loot (item = count) into a container's hold.
function Game:fillContainer(e, counts)
	Hold.fill(e.hold, counts, { random = random })
	e.loot = Hold.totals(e.hold)
	self:containerMass(e)
end

-- Looting: while a wreck or container is open in the cargo screen
-- (game.looting, set by the cargo screen), the tractor beam tries to keep
-- it in reach. It matches your velocity and, past lootHoldAt of the beam's
-- range, closes back in. The beam has a limited force: enough to pull
-- something your own ship's mass at lootHoldAccel, times (1 + tractorPower)
-- from tractor modules. Heavier things move less, and the beam pulls your
-- ship back just as hard, so slinging a big wreck around drags you too.
function Game:updateLootHold(dt)
	local p, e = self.player, self.looting
	if not e or e.removed or e.dead or not p or p.dead or p.dockState then return end
	local px, py = p.body:getPosition()
	local ex, ey = e.body:getPosition()
	local dx, dy = px - ex, py - ey
	local d = max(sqrt(dx * dx + dy * dy), 1)
	local edge = Ship.distanceTo(p, ex, ey) - e.radius
	local want = max(0, edge - Ship.tractorRange(p) * T.lootHoldAt) * 2
	local pvx, pvy = p.body:getLinearVelocity()
	local evx, evy = e.body:getLinearVelocity()
	local ax, ay = (pvx + dx / d * want - evx) * 4, (pvy + dy / d * want - evy) * 4
	local m = e.body:getMass()
	local fx, fy = ax * m, ay * m
	local f = sqrt(fx * fx + fy * fy)
	local cap = T.lootHoldAccel * p.body:getMass() * Ship.tractorPower(p)
	if f > cap then fx, fy = fx / f * cap, fy / f * cap end
	e.body:applyForce(fx, fy)
	p.body:applyForce(-fx, -fy)
end

-- Towing: a line from the player's ship to the container it holds with
-- the tractor beam. Slack up to towLength from the hull; past that it
-- pulls both ways (so a full container drags on you), and the ship can't
-- go faster than towSpeed. A container your hold has room for is reeled
-- in and stowed instead, cargo and all.
function Game:updateTow(dt)
	for _, e in ipairs(self.entities) do
		if e.kind == "container" and e.massDirty then self:containerMass(e) end
	end
	local p = self.player
	local c = p and not p.dead and p.towTarget
	if not c then return end
	if c.removed or c.dead or p.dockState then
		if c.berthTow then require("src.berths").stopTow(c) end
		p.towTarget = nil return
	end
	-- an unpiloted ship being tractored onto a berth (src/berths.lua)
	if c.berthTow then
		local r = require("src.berths").stepTow(self, p, c, dt)
		if r == "done" then self:toast(c.hull.name:upper() .. " CLAMPED ON", 1.4); p.towTarget = nil
		elseif r == "lost" then self:toast("TOW LOST", 1.2); p.towTarget = nil end
		return
	end
	local px, py = p.body:getPosition()
	local cx, cy = c.body:getPosition()
	local dx, dy = px - cx, py - cy
	local d = max(sqrt(dx * dx + dy * dy), 1)
	local nx, ny = dx / d, dy / d
	local edge = Ship.distanceTo(p, cx, cy) - c.radius
	if edge > Ship.tractorRange(p) * 1.3 then
		p.towTarget = nil
		self:toast("TOW LOST", 1.2)
		return
	end
	local pvx, pvy = p.body:getLinearVelocity()
	local cvx, cvy = c.body:getLinearVelocity()
	if c.stow then
		-- reel it in like a pickup
		local want = min(300, d * 3)
		local blend = min(1, dt * 6)
		c.body:setLinearVelocity(cvx + (pvx + nx * want - cvx) * blend, cvy + (pvy + ny * want - cvy) * blend)
		if edge < 10 then
			if Ship.stowContainer(p, c) then
				self:toast("+1 " .. data.items[c.item].name, 1.4, "pickup")
				events.emit("pickup", p, c.item, 1)
				self:remove(c)
			end
			p.towTarget = nil
		end
		return
	end
	local slack = T.towLength
	if edge > slack then
		local closing = (pvx - cvx) * nx + (pvy - cvy) * ny   -- how fast the ship pulls away
		local mc, mp = c.body:getMass(), p.body:getMass()
		local mu = mc * mp / (mc + mp)
		local f = (T.towStiffness * (edge - slack) + T.towDamping * max(0, closing)) * mu
		c.body:applyForce(nx * f, ny * f)
		p.body:applyForce(-nx * f, -ny * f)
	end
	local sp = sqrt(pvx * pvx + pvy * pvy)
	local top = T.towSpeed * Ship.tractorPower(p)     -- a stronger beam tows faster
	if sp > top then
		local k = (sp - top) * p.body:getMass() * 30
		p.body:applyForce(-pvx / sp * k, -pvy / sp * k)
	end
end

-- Each station keeps its own storage: a big grid you can leave cargo in
-- while docked there. It lives in the universe, so it's still there when
-- you come back to the level (and in the save).
function Game:stationStorage(st)
	return self:stationRecord(st).storage
end

function Game:enemyCount()
	local n = 0
	for _, e in ipairs(self.entities) do
		if Combat.sceneEnemy(e) and not e.dead and not e.fleeing then n = n + 1 end
	end
	return n
end

-- Simulation -----------------------------------------------------------------

function Game:setPlayerIntent(intent)
	local p = self.player
	if not p or p.dead or (p.dockState and p.dockState.phase ~= "tractor") or p.launch then return end
	local d = self:pilotedShip()
	if d ~= p then
		-- flying a drone: it gets the stick, your ship holds still
		for k, v in pairs(intent) do d.intent[k] = v end
		d.intent.targetDist = nil
		local x, y = p.body:getPosition()
		local a = p.body:getAngle()
		for k, v in pairs(intent) do p.intent[k] = v end
		p.intent.thrust, p.intent.strafe, p.intent.boost, p.intent.tractor = 0, 0, false, false
		p.intent.firePrimary, p.intent.fireSecondary, p.intent.fireTertiary = false, false, false
		p.intent.aimX, p.intent.aimY = x + cos(a) * 700, y + sin(a) * 700
		return
	end
	for k, v in pairs(intent) do p.intent[k] = v end
end

local function markStep(sample, section)
	local now = love.timer.getTime()
	sample[section] = (now - (sample.last or sample.start)) * 1000
	sample.last = now
end

function Game:step(dt, sample)
	-- one stamp per step: per-step caches (src/local_navigation.lua) key on it
	self.navStamp = (self.navStamp or 0) + 1

	self.time = self.time + dt
	if self.universe and not self.sideScene then
		self.universe.clock = self.universe.clock + dt
		-- (cycler hull maps go by it: Fields.systemOf)
		Cyclers.setClock(self.universe.clock)
	end

	for _, e in ipairs(self.entities) do
		if e.kind == "ship" and not e.dead then
			if e.casting or e.auras then ItemUse.update(self, e, dt) end
			if e.life then
				e.life = e.life - dt
				if e.life <= 0 then e.dead = true end
			end
			if e.dockState then
				-- the player flies on under the beam until it's pulled inside
				if e == self.player and e.dockState.phase == "tractor" then Ship.fly(e, dt) end
				self:updateDockedShip(e, dt)
			elseif e.dockExit and not e.isPlayer then
				-- Follow the supported city runway until the entire hull is clear.
				local a=dockAngle(e.dockExit.station,e.dockExit.side,e.dockExit.dock)
				local x,y=e.body:getPosition()
				e.intent.thrust,e.intent.strafe,e.intent.boost=0,0,false
				e.intent.aimX,e.intent.aimY=x+cos(a)*300,y+sin(a)*300
				e.intent.firePrimary,e.intent.fireSecondary,e.intent.fireTertiary=false,false,false
				Ship.fly(e,dt)
			elseif e == self.player and e.driverTractor and not e.launch and not self.driverMenu then
				-- like a station's runway, the player flies on under a driver's
				-- beam and can pull out of it
				Ship.fly(e, dt)
			elseif e.driverTractor or e.launch or (e==self.player and self.driverMenu) then
				Fuel.step(e,e.stats,dt,false)
				e.mainBurn=e.launch and e.launch.ghost and 1 or 0
				e.sideBurn,e.retroBurn,e.foreBurn,e.turnBurn=0,0,0,0
			else
				if e.cruise then self:cruise(e, dt) elseif e.def and not e.piloted then AI.think(self, e, dt) end
				Ship.fly(e, dt)
				if not e.driverProtected then Weapons.update(self, e, dt) end
			end
		end
	end

	for id,e in pairs(self.alifeOnline or {}) do
		if not e.removed then Fuel.observe(self.universe,self.universe.npcs[id],self.universe.clock,e) end
	end

	self:updateRotors()
	self:updateStationGuns(dt)
	if sample then markStep(sample, "ships_and_station_guns") end
	self:updateSleepers()
	if sample then markStep(sample, "sleepers") end
	self:updateALife(nil,sample)
	if sample then markStep(sample, "alife") end
	-- ship-to-ship conversations, and police inspections that open them
	require("src.comms").update(self)
	require("src.contraband").update(self)
	require("src.ship_scan").update(self)   -- Deep Scanner: ships in range
	self:applyBoundary()
	self:applyCurrent(dt)
	require("src.satellites").keep(self, dt)
	self:applySurfacePull()
	self:updateDockExits(dt)
	self:updateRunwayPush(dt)
	self:updateDebrisClear(dt)
	self:updateLane(dt)
	self:updateAtmosphere(dt)
	self:updateCrush(dt)
	self:updateDrivers(dt)
	self:updateSites(dt)
	self:updateCoast(dt)
	self:updateMoonGates(dt)
	self:updateSystemSpace(dt)
	self:updateOrbits(dt)
	self:updateCities(dt)
	self:updateTow(dt)
	self:updateLootHold(dt)
	if sample then markStep(sample, "navigation_and_world") end
	self:bringNearbyDebris(dt)
	self.world:update(dt)
	if sample then markStep(sample, "box2d") end
	require("src.exhaust_damage").update(self,dt)
	if sample then markStep(sample, "exhaust") end
	self:planetImpacts()
	self:updateDocking(dt)
	self:resolveContacts()
	Weapons.updateProjectiles(self, dt)
	self:updatePickups(dt)
	self:reap()
	if sample then markStep(sample, "contacts_and_cleanup") end
	if self.sideScene then return end
	self:stepSides(dt)
	if sample then markStep(sample, "side_scenes") end
	self:updateCover(dt)
	-- Into a lane: seamless (src/transit.lua), unless the launch had to cut
	-- short because something solid was dead ahead, which hides behind the
	-- glow. The step clock restarts after either, so the frame the work
	-- took isn't caught up in a burst afterwards.
	local function go(action)
		if self.launchBlocked then self:coverThen(action) else action(); self.resetClock = true end
	end
	if self.cover then
		-- already on the way out: the cover's action does the load
		self.pendingGate, self.pendingFlight, self.pendingArrive = nil, nil, nil
	elseif self.pendingGate then
		local gate = self.pendingGate
		self.pendingGate = nil
		go(function() self:throughGate(gate) end)
	elseif self.pendingFlight then
		local to = self.pendingFlight
		self.pendingFlight = nil
		go(function() self:launchTrip(to) end)
	elseif self.pendingArrive then
		local back = self.pendingArrive == "back"
		self.pendingArrive = nil
		self:arrive(back)
		self.resetClock = true
	elseif self.pendingSpace then
		local to = self.pendingSpace
		self.pendingSpace = nil
		self:crossSpace(to)
		self.resetClock = true
	end
end

-- Hide a level swap: the screen washes over to the lane's glow over
-- T.laneCoverIn, the swap runs once it's fully covered (so the frame the
-- load takes, and everything vanishing and appearing, happen behind it),
-- and the glow clears over T.laneCoverOut. The step clock restarts after
-- the load so the long frame isn't caught up afterwards.
function Game:coverThen(action)
	if self.cover then return end
	self.cover = { t = 0, life = T.laneCoverIn or 0.18, action = action }
end

function Game:updateCover(dt)
	local c = self.cover
	if not c then return end
	c.t = c.t + dt
	if c.t < c.life then return end
	self.cover = nil
	-- the launch kept running under the cover and kept asking to go: that's
	-- this action, so those asks are spent
	self.pendingGate, self.pendingFlight, self.pendingArrive = nil, nil, nil
	c.action()
	self.pendingGate, self.pendingFlight, self.pendingArrive = nil, nil, nil
	self.flash = { t = 0, life = T.laneCoverOut or 0.55, peak = 1 }
	self.resetClock = true
end

-- Soft arena edge: brake outward motion, then drift gently inward.
-- Where the soft brake starts: the map's edge. A map in a system space
-- (src/system_space.lua) has none: past its edge you're out in the space,
-- which has its own edge.
function Game:edgeRadius()
	if self.field and not self.field.transit and Fields.openEdge(self.fieldId) then return math.huge end
	return self.arenaRadius
end

function Game:applyBoundary()
	local R = self:edgeRadius()
	for _, e in ipairs(self.entities) do
		local b = e.kind ~= "asteroid" and e.body   -- (rock drifts on out)
		if b then
		local x, y = b:getPosition()
		local d = sqrt(x * x + y * y)
		-- only what people built is turned back (rocks drift on out), and
		-- gently: past the edge your outward speed bleeds away (harder the
		-- further out) and you drift slowly back in, rather than being
		-- sprung back. Heading out a way to a moon, it lets you go.
		if d > R and e.kind ~= "asteroid" and not e.fleeing and not e.launch and not e.alifeEgress
			and not ((e.isPlayer or e.alifeId and e.route and e.route[e.routeIndex].kind == "moon_gate") and self:onMoonRoad(x, y)) then
			local nx, ny = x / d, y / d
			local vx, vy = b:getLinearVelocity()
			local out = vx * nx + vy * ny
			local m = b:getMass()
			local f = softBoundary(d-R,out,m)
			b:applyForce(nx * f, ny * f)
		end
		end
	end
end

-- Crashes: each is measured once, when two bodies first touch, from how
-- fast they were closing along the contact normal (so corner and glancing
-- hits behave like head-on ones). Damage is worked out in resolveContacts.
function Game:beginContact(fa, fb, contact)
	local a, b = fa:getUserData(), fb:getUserData()
	if not a or not b or not a.body or not b.body or fa:isSensor() or fb:isSensor() then return end
	local x, y = contact:getPositions()
	if not x then return end
	local nx, ny = contact:getNormal()
	local avx, avy = a.body:getLinearVelocityFromWorldPoint(x, y)
	local bvx, bvy = b.body:getLinearVelocityFromWorldPoint(x, y)
	-- The normal points from a to b: positive is closing. A separating
	-- contact (a ship already sliding off) is not a crash.
	local closing = (avx - bvx) * nx + (avy - bvy) * ny
	if a.kind == "husk" and b.kind == "station" then self:clearDebris(b, a) end
	if b.kind == "husk" and a.kind == "station" then self:clearDebris(a, b) end
	if closing <= 0 then return end
	local key = a.id < b.id and (a.id * 1000003 + b.id) or (b.id * 1000003 + a.id)
	local c = self.contacts[key]
	if not c or closing > c.v then self.contacts[key] = { a = a, b = b, v = closing, x = x, y = y } end
end

-- How much a body's own speed changes in a crash at closing speed v: the
-- lighter one takes most of it (momentum), and anything immovable (a
-- station, a planet, the giant asteroid: mass 0) gives the full v.
local function speedChange(m, other, v)
	if m == 0 then return 0 end
	if other == 0 then return v end
	return v * other / (m + other)
end

-- Each side takes  ramDamage x its mass x (speed change - grace)^2 / toughness,
-- times the other ship's ram-damage upgrade (rocks, wrecks and containers:
-- x asteroidImpact instead). A pair can't crash again for a moment, so one
-- grinding contact isn't a dozen crashes.
function Game:resolveContacts()
	self.ramCooldown = self.ramCooldown or {}
	for key, c in pairs(self.contacts) do
		self.contacts[key] = nil
		if not (c.a.removed or c.b.removed) and (self.ramCooldown[key] or -1) <= self.time then
			local ma, mb = c.a.body:getMass(), c.b.body:getMass()
			if c.v > self.stats.maxImpactSpeed then self.stats.maxImpactSpeed = c.v end
			local function hurt(o, m, dv, other)
				local over = dv - T.ramGrace
				if over <= 0 then return 0 end
				local rock = o.kind == "asteroid" or o.kind == "husk" or o.kind == "container"
				local tough = (o.kind == "ship" and o.hull.toughness) or 1
				local mult = rock and T.asteroidImpact or (other.kind == "ship" and other.stats.mult.ramDamage or 1)
				local dmg = T.ramDamage * m * over * over / tough * mult
				self:damage(o, dmg, other, "ram", c.x, c.y)
				if o.dead and o.kind == "ship" and other.kind == "station" and not o.stationImpact then
					-- what killed it, for the A-Life trace: a bad approach,
					-- a launch, or plain flying into the station
					o.stationImpact = { station = other.locationId or other.key, speed = c.v,
						phase = o.dockState and o.dockState.phase
							or o.dockExit and "departure" or "free flight" }
					local r = o.alifeId and self.universe and self.universe.npcs[o.alifeId]
					if r then
						require("src.alife_trace").note(r, self.universe.clock, "death",
							("rammed %s at %d px/s (%s)"):format(tostring(o.stationImpact.station), c.v, o.stationImpact.phase))
					end
				end
				return dmg
			end
			local da = hurt(c.a, ma, speedChange(ma, mb, c.v), c.b)
			local db = hurt(c.b, mb, speedChange(mb, ma, c.v), c.a)
			local base = max(da, db)
			if base > 0 then
				self.ramCooldown[key] = self.time + 0.25
				self:spark(c.x, c.y, min(14, 3 + floor(base / 4)), { 1, 0.9, 0.7 })
				if c.a == self.player or c.b == self.player then self:shake(min(0.5, base / 40)) end
				events.emit("ram", c.a, c.b, base)
			end
		end
	end
end

-- Closest hit along a segment. Weapons pass through allied ships.
-- sides: also look into the maps alive beside this one (src/transit.lua),
-- whose rock is drawn past the edge but lives in its own physics world; a
-- hit there carries scene (and lx, ly, the hit in that scene's own
-- coordinates) so Game:damageHit lands it on the right map.
function Game:raycast(x1, y1, x2, y2, source, sides, weapon)
	-- Box2D asserts on a segment its float32 maths sees as zero length (a
	-- shot that barely moved this step), and on NaN
	local ls = (x2 - x1) ^ 2 + (y2 - y1) ^ 2
	if not (ls > 1e-6) or x1 ~= x1 or y1 ~= y1 then return nil end
	local function ignored(e)
		return not e or e.dead or e.podHidden or e == source
			or (weapon and source and (e == Combat.controller(source)
				or e.kind == "ship" and Combat.allied(self.universe, source, e)))
	end
	local best
	self.world:rayCast(x1, y1, x2, y2, function(fixture, x, y, xn, yn, fraction)
		local e = fixture:getUserData()
		if ignored(e) then return -1 end
		best = { entity = e, x = x, y = y, nx = xn, ny = yn, fraction = fraction }
		return fraction
	end)
	if sides and (self.trip or self.trail or self.laneStage) then
		for _, side in ipairs(self:sideScenes()) do
			local scene, ox, oy = side.scene, side.x, side.y
			if scene.world and not scene.released then
				local sb
				scene.world:rayCast(x1 - ox, y1 - oy, x2 - ox, y2 - oy, function(fixture, x, y, xn, yn, fraction)
					local e = fixture:getUserData()
					if ignored(e) then return -1 end
					sb = { entity = e, x = x + ox, y = y + oy, lx = x, ly = y, nx = xn, ny = yn, fraction = fraction, scene = scene }
					return fraction
				end)
				if sb and (not best or sb.fraction < best.fraction) then best = sb end
			end
		end
	end
	return best
end

-- Damage what a raycast hit, on whichever map it belongs to.
function Game:damageHit(hit, amount, source, cause)
	local scene = hit.scene
	if scene then return scene:damage(hit.entity, amount, source, cause, hit.lx, hit.ly) end
	return self:damage(hit.entity, amount, source, cause, hit.x, hit.y)
end

-- cause: gun, artillery, laser, missile, splash or ram (passed on to listeners)
-- hx, hy: where it hit, when that's known (a wreck built in parts takes
-- it on the part that was hit).
function Game:damage(e, amount, source, cause, hx, hy)
	if e and e.driverProtected then return end
	-- a station remembers who shot it (and its turrets answer)
	-- (not for bumps, and not from traders: their crossfire at pirates and
	-- their docking scrapes are accidents, not attacks)
	-- (nor from a station's own drones, whose strays can clip it)
	if e and e.grudge and source and source.kind == "ship" and amount > 0 and cause ~= "ram"
		and not (source.drone and source.owner and source.owner.kind == "station")
		and not (source.def and source.def.ai and source.def.ai.style == "civilian") then
		e.grudge[source] = self.time
		local id=e.locationId
		Aggression.record(self.universe,History.entityId(source),id,self.fieldId,self.universe.clock,cause or "hit",id)
	end
	-- the player's aggression is remembered: heat at a station it shoots,
	-- goodwill with the ship it shoots, standing with their faction
	if e and source and source.isPlayer and amount > 0 and cause ~= "ram" and e ~= source then
		local Rep = require("src.reputation")
		if e.kind == "station" and e.weapons then Rep.stationHit(self.universe, e.key or e.locationId)
		elseif e.kind == "ship" and e.alifeId then Rep.shipHit(self.universe, self.universe.npcs[e.alifeId], self.fieldId) end
	end
	-- remember who starts shooting at other ships (stations answer it)
	if e and e.kind == "ship" and source and source.kind == "ship" and amount > 0
		and cause ~= "ram" and not Combat.allied(self.universe, source, e) then
		source.aggressedAt = self.time
		Combat.controller(source).aggressedAt = self.time
	end
	-- Asteroids, husks and containers don't flinch: they soak damage until they break
	-- apart (in reap).
	if e and (e.invulnerable or e.dockState) then return end
	-- a hit on a ship riding a carrier's berth damages that ship instead
	if e and e.carried and amount > 0 and require('src.berths').hit(self, e, amount, hx, hy, source) then return end
	-- a working satellite takes hits as a whole, like a ship; once it's
	-- knocked out it's a wreck and breaks apart like one (src/satellites.lua)
	if e and e.sat and not e.dead and amount>0 then
		e.lastHitBy=source
		require("src.satellites").damage(self,e,amount)
		return
	end
	if e and e.kind=='husk' and not e.dead and amount>0 then
		e.drilled=cause=='drill';e.lastHitBy=source
		if e.pieces and self:damagePiece(e,amount,hx,hy) then return end
	end
	if e and (e.kind == "asteroid" or e.kind == "husk" or e.kind == "container") and not e.dead and amount > 0 then
		if cause=="exhaust" then e.exhaustHit=self.time end
		if e.kind == "asteroid" then
			-- a chip only breaks to weapons: bumps would waste the ore in it
			if e.chip and not RockChips.weapon(cause) and cause ~= nil then return end
			RockChips.hit(self, e, cause, source, hx, hy)
		end
		e.hp = e.hp - amount
		if e.hp <= 0 then e.dead = true end
		return
	end
	if not e or e.kind ~= "ship" or e.dead or amount <= 0 then return end
	if source and source.def then amount = amount * T.enemyDamage end   -- difficulty knob
	-- A bump or a wash of engine exhaust is an accident unless whoever did
	-- it was already going after this ship (or it's the player). Ships
	-- jostling while they waited for a dock used to take a hard knock or a
	-- scorch as an attack, shoot back, and start a brawl in the line.
	local accidental = (cause == "ram" or cause == "exhaust") and source and not source.isPlayer
		and source.combatTarget ~= e and source.aiFightTarget ~= e and source.aggressor ~= e
	local deliberate = not accidental and (cause ~= "ram" or amount >= (e.stats and e.stats.armor or 0) * T.ramAggroShare)
	local opposed = source and not Combat.allied(self.universe,source,e)
	local victim=e.alifeRecord
	local node=victim and victim.route and victim.route[e.routeIndex or victim.index]
	local incident=History.hit(self,e,source,amount>0 and deliberate and opposed and (cause or "hit"),node)
	if incident and cause ~= "ram" then
		require("src.security").reportRaid(self,Combat.controller(source).alifeRecord,victim,incident)
	end
	e.flash = 0.08
	if e.isPlayer and T.dev.god then return end
	e.armor = e.armor - amount
	e.lastHitBy = source
	-- a neutral that gets shot remembers who did it, and shoots back
	-- a bump isn't an attack: only a hard ram (a real share of its armour) counts
	if not e.unpiloted and opposed and source.kind == "ship" and deliberate then e.aggressor = source end
	e.lastHitTime = self.time
	if e.isPlayer then self:shake(min(0.35, amount / 50)) end
	events.emit("hit", e, amount, source, cause)
	if e.armor <= 0 then
		e.armor = 0
		e.dead = true
	end
end

-- Splash damage and a radial shove. It hits everyone in the blast, the
-- shooter and their side included.
function Game:explode(x, y, radius, damage, knockback, owner, direct, cause)
	radius = radius or 40
	local seen = {}
	self.world:queryBoundingBox(x - radius - 40, y - radius - 40, x + radius + 40, y + radius + 40, function(fixture)
		local e = fixture:getUserData()
		if e and not seen[e] and not e.dead then
			seen[e] = true
			local ex, ey = e.body:getPosition()
			local dx, dy = ex - x, ey - y
			local d = sqrt(dx * dx + dy * dy)
			local edge = (e.kind == "ship") and Ship.distanceTo(e, x, y) or (d - e.radius)
			local fall = 1 - max(0, min(1, edge / radius))
			if e == direct then fall = 1 end
			-- (airburst falls off linearly like any blast; the squared falloff
			-- made its edges near useless)
			if fall > 0 then
				self:damage(e, damage * fall, owner, cause or "splash", x, y)
				if d > 1 and e.kind == "ship" and not e.driverProtected then
					local k = knockback * fall
					e.body:applyLinearImpulse(dx / d * k, dy / d * k)
				end
			end
		end
		return true
	end)
	if cause=='airburst' then
		self:addEffect({kind='airburst',x=x,y=y,r=radius,life=.2,t=0})
		return
	end
	self:addEffect({ kind = "explosion", x = x, y = y, r = radius, life = 0.22, t = 0 })
	-- a weapon's blast reads big: a white-hot gradient flash for a split
	-- second, then a shockwave ring racing out past the blast (missiles and
	-- torpedoes larger still)
	if damage > 0 then
		local big = (cause == "missile" or cause == "torpedo") and 1.6 or 1
		local r = max(50, radius) * big
		self:addEffect({ kind = "flash", x = x, y = y, r = r * 1.5, life = 0.09, t = 0 })
		self:addEffect({ kind = "shockwave", x = x, y = y, r = r * 2.4, life = 0.28, t = 0 })
	end
	self:spark(x, y, 10 + floor(radius / 8), { 1, 0.7, 0.35 })
	if self.player and not self.player.dead then
		local px, py = self.player.body:getPosition()
		local d = sqrt((px - x) ^ 2 + (py - y) ^ 2)
		self:shake(max(0, 0.35 - d / 2500) * radius / 60)
	end
end

-- Pickups float where they were dropped until someone takes them; nothing
-- is collected by flying over it. Holding the tractor beam key with the
-- cursor on a pickup within tractor range locks onto it and reels it in;
-- it goes into the hold when it reaches the hull.
--
-- With the cursor on a husk or a container in range instead, a tap of the
-- key opens it (game.openLoot, which the cargo screen picks up), and
-- holding it on a container tows it (updateTow).
function Game:updatePickups(dt)
	local p = self.player
	local alive = p and not p.dead and not p.dockState
	local list = self.pickups
	self.hoverPickup, self.hoverLoot = nil, nil

	if alive then
		local range = Ship.tractorRange(p)
		local it = p.intent
		-- What's under the cursor (a little slack, wider when zoomed out).
		local grab = 28 / self.camera.zoom
		local best, bestD = nil, grab * grab
		for _, k in ipairs(list) do
			local d = (k.x - it.aimX) ^ 2 + (k.y - it.aimY) ^ 2
			if d < bestD and Ship.distanceTo(p, k.x, k.y) < range then best, bestD = k, d end
		end
		self.hoverPickup = best
		if not best then
			local lootD = math.huge
			for _, e in ipairs(self.entities) do
				if (e.kind == "husk" or e.kind == "container") and not e.dead and not e.sat then
					local ex, ey = e.body:getPosition()
					local d = sqrt((ex - it.aimX) ^ 2 + (ey - it.aimY) ^ 2)
					if d < e.radius + grab and d < lootD and Ship.distanceTo(p, ex, ey) - e.radius < range then
						self.hoverLoot, lootD = e, d
					end
				end
			end
		end
		-- the E that just closed a loot window: ignore it until it's let go,
		-- or its release reads as a tap and opens the container again
		if self.eatTractor then
			if it.tractor then it.tractor = false else self.eatTractor = nil end
		end
		if not it.tractor then
			p.tractorTarget = nil
		elseif not p.tractorTarget and not p.towTarget then
			p.tractorTarget = best
		end

		-- Tap to open, hold to tow.
		local pressed, released = it.tractor and not p.tractorHeld, p.tractorHeld and not it.tractor
		p.tractorHeld = it.tractor
		-- a satellite under the cursor: a tap asks it for a berth (src/satellites.lua)
		if pressed and not best and not self.hoverLoot then
			for _, o in ipairs(self.entities) do
				if o.sat and not o.dead and not o.removed then
					local ox, oy = o.body:getPosition()
					local d = sqrt((ox - it.aimX) ^ 2 + (oy - it.aimY) ^ 2)
					if d < o.radius * 0.6 + grab and Ship.distanceTo(p, ox, oy) - o.radius < range then
						require("src.satellites").request(self, o); break
					end
				end
			end
		end
		-- an unpiloted ship under the cursor, with a berth of yours it fits:
		-- hold the beam to reel it aboard (src/berths.lua)
		local berthShip
		if pressed and not best and not self.hoverLoot then
			local B = require("src.berths")
			for _, o in ipairs(self.entities) do
				if o.kind == "ship" and o.unpiloted and not o.dead and not o.removed then
					local ox, oy = o.body:getPosition()
					local d = sqrt((ox - it.aimX) ^ 2 + (oy - it.aimY) ^ 2)
					if d < (o.halfLength or 30) + grab and Ship.distanceTo(p, ox, oy) - (o.halfLength or 30) < range then
						if B.towable(p, o) then berthShip = o else self:toast("NO FREE BERTH FITS IT", 1.2) end
						break
					end
				end
			end
		end
		if pressed then p.tractorPress = { t = self.time, loot = (not best) and self.hoverLoot or nil, berthShip = berthShip } end
		local press = p.tractorPress
		local e = press and press.loot
		if e and (e.removed or e.dead) then
			p.tractorPress, e = nil, nil
		end
		local bs = press and press.berthShip
		if bs and it.tractor and self.time - press.t >= T.tapTime and p.towTarget ~= bs and not bs.removed then
			if require("src.berths").startTow(p, bs) then
				p.towTarget = bs
				self:toast("TRACTORING ONTO YOUR BERTH", 1.2)
			end
		end
		if e then
			local held = self.time - press.t
			if it.tractor and held >= T.tapTime and e.kind == "container" and p.towTarget ~= e then
				p.towTarget = e
				e.stow = Ship.canFit(p, e.item, 1) >= 1
				if not e.stow then self:toast("TOO BIG FOR YOUR HOLD: TOWING", 1.4) end
			elseif released and (held < T.tapTime or e.kind == "husk") then
				self.openLoot = e
			end
		end
		if released then
			if p.towTarget and p.towTarget.berthTow then require("src.berths").stopTow(p.towTarget) end
			p.tractorPress, p.towTarget = nil, nil
		end
	end

	local target = alive and p.tractorTarget
	local bodies, seen = self.pickupBodies or {}, {}
	self.pickupBodies = bodies
	local i = 1
	while i <= #list do
		local k = list[i]
		seen[k] = true
		self:pickupBody(k)
		k.spin = k.spin + dt * 1.5
		-- slow down relative to the current (around a planet they drift
		-- with it like everything else)
		local damp = exp(-dt * T.pickupDrag)
		local fx, fy = 0, 0
		if self.well then
			local dx, dy = self.well.x - k.x, self.well.y - k.y
			local r = max(sqrt(dx * dx + dy * dy), 1)
			local f = self:currentSpeed(r)
			fx, fy = dy / r * f, -dx / r * f
		end
		k.vx, k.vy = fx + (k.vx - fx) * damp, fy + (k.vy - fy) * damp
		local remove = false
		local collector=k==target and p or k.collector
		if collector and collector.tractorTarget==k and collector.intent.tractor then
			remove=require("src.tractor").pull(self,collector,k,dt)
		end
		if remove then
			list[i] = list[#list]; list[#list] = nil
			seen[k] = nil
		else
			-- The physics step moves it next frame, against world geometry.
			k.body:setLinearVelocity(k.vx, k.vy)
			k.setVx, k.setVy = k.vx, k.vy
			i = i + 1
		end
	end
	-- Bodies whose pickups left the list (collected, despawned, reloaded).
	for body, k in pairs(bodies) do
		if not seen[k] then
			if not body:isDestroyed() then body:destroy() end
			bodies[body], k.body = nil, nil
		end
	end
end

-- Loose items are small dynamic circles that bounce off stations, rocks and
-- wrecks but pass through ships and each other. The pickup table stays the
-- record other systems read and write; this keeps its body in step with it.
function Game:pickupBody(k)
	local b = k.body
	if b and not b:isDestroyed() then
		local bx, by = b:getPosition()
		if k.x == k.syncX and k.y == k.syncY then
			k.x, k.y = bx, by
		else
			b:setPosition(k.x, k.y)          -- something else moved it
		end
		-- Keep velocity changes made elsewhere; add what collisions did.
		local vx, vy = b:getLinearVelocity()
		k.vx, k.vy = k.vx + vx - (k.setVx or vx), k.vy + vy - (k.setVy or vy)
	else
		b = love.physics.newBody(self.world, k.x, k.y, "dynamic")
		local f = love.physics.newFixture(b, love.physics.newCircleShape(T.pickupRadius), 0.2)
		f:setRestitution(0.3)
		f:setFriction(0.4)
		f:setCategory(T.collidePickup)
		f:setMask(T.collideShip, T.collidePickup)
		b:setLinearVelocity(k.vx, k.vy)
		k.body, k.setVx, k.setVy = b, k.vx, k.vy
		self.pickupBodies = self.pickupBodies or {}
		self.pickupBodies[b] = k
	end
	k.syncX, k.syncY = k.x, k.y
end

-- Loose rock and ice chip away under fire instead (src/rock_chips.lua);
-- what's left here is junk, and mining-site rock. Those, broken, split
-- into two to four smaller
-- rocks flying apart; pieces too small to matter just crumble to dust.
function Game:breakAsteroid(e)
	local x, y = e.body:getPosition()
	local vx, vy = e.body:getLinearVelocity()
	-- loose rock and ice chip away instead of splitting (src/rock_chips.lua)
	if RockChips.breakRock(self, e, x, y, vx, vy) then
		self:spark(x, y, 4 + floor(e.radius / 4), e.line or { 0.65, 0.65, 0.7 })
		self:addEffect({ kind = "explosion", x = x, y = y, r = e.radius * 0.8, life = 0.3, t = 0, dust = true })
		return
	end
	local breaks = (DEBRIS[e.debris or "rock"] or DEBRIS.rock).breaks
	if e.miningId then breaks=nil end
	local n = breaks and random(2, 4) or 0
	local spin = random() * pi * 2
	for k = 1, n do
		local r = e.radius * sqrt(1 / n) * (0.75 + random() * 0.25)
		if r >= 14 then
			local a = spin + k / n * pi * 2 + (random() - 0.5) * 0.6
			local rock = self:spawnAsteroid(x + cos(a) * e.radius * 0.45, y + sin(a) * e.radius * 0.45, r, breaks)
			local s = 40 + random() * 90
			rock.body:setLinearVelocity(vx + cos(a) * s, vy + sin(a) * s)
		end
	end
	-- drilled rock gives up ore: more for a bigger piece
	local ore,n = Ore.drop(e.debris or "rock",e.radius)
	local pickup
	if e.drilled and ore and data.items[ore] then
		pickup=self:spawnPickup(x, y, ore, n)
	end
	Mining.breakRock(self,e,pickup)
	self:spark(x, y, 8 + floor(e.radius / 4), e.line or { 0.65, 0.65, 0.7 })
	self:addEffect({ kind = "explosion", x = x, y = y, r = e.radius * 0.8, life = 0.3, t = 0, dust = true })
end

-- Remove the dead. Ships explode and (unless they're drones) leave a husk
-- holding everything they carried; a destroyed husk bursts into pickups.
-- Broken asteroids split apart or crumble into chips.
function Game:reap()
	local i = 1
	while i <= #self.entities do
		local e = self.entities[i]
		-- a rock taking fire sheds chips as it goes (src/rock_chips.lua)
		if e.kind == "asteroid" and not e.dead and e.maxHp then RockChips.update(self, e) end
		if e.kind == "asteroid" and not e.dead and RockChips.expired(self, e) then
			table.remove(self.entities, i)
			e.body:destroy()
			e.removed = true
		elseif e.dead and e.kind == "asteroid" then
			table.remove(self.entities, i)
			self:breakAsteroid(e)          -- reads the body, so before destroying it
			e.body:destroy()
			e.removed = true
		elseif e.fleeing and not e.dead and e.body:getX() ^ 2 + e.body:getY() ^ 2 > (self.arenaRadius + 600) ^ 2 then
			-- A fleeing enemy that made it well past the edge is gone for good;
			-- a wildcat that runs regroups at its post; a hunter gives up
			-- on the site (src/wildcats.lua)
			local r = e.alifeId and self.universe.npcs and self.universe.npcs[e.alifeId]
			if r and (r.garrison or r.assault) then
				ALife.capture(self, e, false)
				require("src.wildcats").fled(self, r)
				if self.alifeOnline then self.alifeOnline[e.alifeId] = nil end
			else
				ALife.detach(self,e,"escaped")
			end
			table.remove(self.entities, i)
			e.body:destroy()
			e.removed = true
			self:toast(((e.def.name or "ENEMY") .. " escaped"):upper(), 1.5)
		elseif e.dead and (e.kind == "husk" or e.kind == "container") then
			if e.sat then require("src.satellites").lost(self, e) end
			table.remove(self.entities, i)
			local x, y = e.body:getPosition()
			e.body:destroy()
			e.removed = true
			self:explode(x, y, e.halfLength, 0, 0)
			self:spark(x, y, 16, { 0.8, 0.7, 0.6 })
			-- one pickup per stack, so a burst husk scatters what it held
			-- drilled apart, a wreck gives up its hull steel (shot apart, it's slag)
			if e.kind == "husk" and e.drilled and (e.steel or 0) > 0 then
				self:spawnPickup(x, y, "steel_plate", e.steel)
			end
			if e.kind == "husk" and e.drilled then events.emit("wreck_cleared", e.lastHitBy, e) end
			-- drilled or shot apart, a ship wreck pays its system's clearing bounty
			if e.kind == "husk" then require("src.wreck_bounty").cleared(self, e.lastHitBy, e, self.fieldId) end
			for _, g in ipairs(e.hold.grids) do
				for _, st in ipairs(g.stacks) do
					require('src.wreck_salvage').scatter(self,x,y,st,e.kind=='container' or e.drilled or e.shotSalvage)
				end
			end
		elseif e.recalled then
			-- a drone back in its bay: into the owner's hold, wear and all
			table.remove(self.entities, i)
			local x, y = e.body:getPosition()
			e.body:destroy()
			e.removed = true
			local o = e.owner
			-- an owner that has left the map (handed off, docked away) has a
			-- destroyed body: the drone is lost with it rather than crashing
			if o and not o.dead and not o.removed and o.body and not o.body:isDestroyed() and e.itemId then
				local wear = 1 - e.armor / e.stats.armor
				local s = { id = e.itemId, n = 1, wear = wear > 0.005 and wear or nil }
				if not o.hold then
					o.cargo[e.itemId] = (o.cargo[e.itemId] or 0) + 1
				elseif Hold.placeStack(o.hold, s) then
					o.cargo[e.itemId] = (o.cargo[e.itemId] or 0) + 1
					Ship.updateMass(o)
					if o.isPlayer then self:toast("Drone returned", 1.2) end
				else
					self:spawnPickup(x, y, e.itemId, 1)
					if o.isPlayer then self:toast("No room for the drone", 1.2) end
				end
			end
		elseif e.dead then
			if e.alifeId then
				ALife.capture(self, e, false); ALife.detach(self,e,"dead")
				local r=self.universe.npcs[e.alifeId]
				if r then History.death(self.universe,r,self.universe.clock,self.fieldId,History.entityId(e.lastHitBy)) end
				local owed = r and require("src.wildcats").death(self.universe,r,History.entityId(e.lastHitBy))
				if owed then self:toast(("WILDCAT BOUNTY: %d CR"):format(owed), 2) end
				if r and History.entityId(e.lastHitBy)=="player" then require("src.reputation").shipKilled(self.universe,r,self.fieldId) end
			end
			local x, y = e.body:getPosition()
			local a = e.body:getAngle()
			local vx, vy = e.body:getLinearVelocity()
			local w = e.body:getAngularVelocity()
			self:explode(x, y, e.halfLength * 1.6, 0, 3000)
			self:spark(x, y, 24, { 1, 0.6, 0.3 })
			if e.def and not e.drone then self.kills = self.kills + 1 end
			events.emit("kill", e, e.lastHitBy)
			if e.isPlayer then
				self.state = "dead"
				self.deathTime = self.time
				self.wreckContractNotice = require("src.player_contracts").onWreck(self, e)
				self.deathX, self.deathY = x, y
				self:shake(1)
				events.emit("death", e)
			end
			-- ships on its berths fly off unpiloted (src/berths.lua)
			if e.carried then require("src.berths").release(self, e) end
			e.body:destroy()
			e.removed = true
			table.remove(self.entities, i)
			if not e.drone then
				local husk = self:spawnHusk(e, x, y, a, vx, vy, w)
				-- what a ship the player killed carried is stolen from its faction
				local victim = e.alifeId and self.universe.npcs[e.alifeId]
				if victim and History.entityId(e.lastHitBy) == "player" and husk and husk.hold then
					husk.stolenTag = require("src.cargo_tags").stealAll(husk.hold, victim)
				end
				if e.isPlayer then self.playerHusk = husk end
				local r=e.alifeId and self.universe.npcs[e.alifeId]
				if r then husk.historyWreckId=History.wreck(self.universe,r,self.universe.clock,self.fieldId) end
			end
		else
			i = i + 1
		end
	end
end

-- What a dead ship leaves behind: its whole hold (nothing is lost) and the
-- modules that survived.
local function lootOf(e)
	local loot = {}
	for id, count in pairs(e.cargo) do
		local item = data.items[id]
		if count > 0 then loot[id] = (loot[id] or 0) + count end
	end
	-- Fitted modules: each one has a T.moduleSalvage chance of surviving.
	-- Remembered by slot, so a wreck in parts can put each one in the part
	-- its slot sits on (Game:breakablePieces).
	e.salvagedSlots = {}
	for i in ipairs(e.hull.slots) do
		local id = e.loadout[i]
		if id and data.items[id] and random() < T.moduleSalvage then
			loot[id] = (loot[id] or 0) + 1
			e.salvagedSlots[i] = id
		end
	end
	-- no rolled salvage: a wreck's metal comes from drilling it (hull steel)
	return loot
end

-- A husk's hold: one grid the size of the ship's main hold, loosely packed
-- (it's wreckage), growing if it has to so nothing is lost.
local function huskHold(ship)
	local gw, gh
	if ship.hold then
		gw, gh = ship.hold.grids[1].w, ship.hold.grids[1].h
	else
		gw, gh = Shapes.gridFor(ship.stats.hold)
	end
	local loot=lootOf(ship)
 local carried={}
 if ship.hold then for _,g in ipairs(ship.hold.grids) do for _,stack in ipairs(g.stacks) do
  if stack.inner or stack.wear~=nil then
   local moved={};for key,value in pairs(stack) do moved[key]=value end
   carried[#carried+1]=moved;loot[stack.id]=(loot[stack.id] or 0)-stack.n
   if loot[stack.id]<=0 then loot[stack.id]=nil end
  end
 end end end
 return Hold.pack(loot, gw, gh, ship.hull.name .. " husk", random, carried)
end

-- A burnt-out wreck in the dead ship's shape. It drifts and tumbles, holds
-- the ship's loot in a grid hold (to be opened with the tractor beam once
-- the loot window exists), and can be shot apart, which spills the loot as
-- pickups.
Game.huskHold=huskHold
-- Hull steel a wreck yields when drilled apart: set by the hull alone, and
-- shared out among its parts when they break off, so a wreck gives the
-- same total however many pieces it ends up in.
function Game.wreckSteel(hull)
	return math.max(2, math.floor((hull and hull.mass or 80) * T.wreckSteelPerTonne + 0.5))
end
function Game:spawnHusk(ship, x, y, a, vx, vy, w, preparedHold)
	local hull = ship.hull
	local body = love.physics.newBody(self.world, x, y, "dynamic")
	local hold = preparedHold or huskHold(ship)
	local h = {
		kind = "husk", id = self:nextId(), hull = hull, color = ship.color,
		spine = ship.spine, noseX = ship.noseX, tailX = ship.tailX, halfLength = ship.halfLength,
		radius = ship.halfLength, body = body, hold = hold, loot = Hold.totals(hold),
		hp = ship.stats.armor * T.huskToughness, flicker = random() * 10,
		steel = Game.wreckSteel(hull),
	}
	-- Who this was, for the loot window: hull, ship type and the A-Life record.
	if ship.def or ship.alifeId then
		local rec = ship.alifeId and self.universe and self.universe.npcs and self.universe.npcs[ship.alifeId]
		h.origin = { hull = hull.name, type = ship.def and ship.def.name, role = rec and rec.label, npc = ship.alifeId }
	end
	local s1, s2, r = ship.spine[1], ship.spine[2], hull.radius
	if #hull.parts > 1 then
		self:breakablePieces(h, ship)
	else
		local n = math.ceil((s2 - s1) / r) + 1
		for k = 0, n - 1 do
			local cx = (n > 1) and (s1 + (s2 - s1) * k / (n - 1)) or s1
			local f = love.physics.newFixture(body, love.physics.newCircleShape(cx, 0, r), 1)
			f:setRestitution(0.2)
			f:setFriction(0.5)
			f:setUserData(h)
		end
	end
	local m = ship.stats.mass * T.massScale * 0.7
	body:setMassData(0, 0, m, m * r * r * 0.5)
	body:setAngle(a)
	body:setLinearVelocity(vx * 0.6, vy * 0.6)
	body:setAngularVelocity(w * 0.5 + (random() - 0.5) * 0.8)
	body:setLinearDamping(0.15)
	body:setAngularDamping(0.1)
	body:setUserData(h)
	table.insert(self.entities, h)
	return h
end

-- A placed wreck or prop (data.wrecks): rolls its loot table, then becomes
-- a husk like a dead ship's, so it drifts, loots and breaks apart the same.
-- A container (or prop) drawn in the Shipyard, filled from its loot table
-- or the one given (lootTable).
function Game:spawnWreck(id, x, y, a, vx, vy, lootTable, preparedHold)
	Game.buildYield()
	local def = data.wrecks[id]
	if not def then return nil end
	local cargo = (def.kind == "prop" or def.kind == "satellite") and {} or require("src.loot_tables").fill(def, { area = self.fieldId }, lootTable)
	-- a stand-in for the ship a husk normally comes from
	local noseX, tailX = 0, 0
	for k = 1, #def.shape, 2 do noseX, tailX = max(noseX, def.shape[k]), min(tailX, def.shape[k]) end
	local r = def.radius
	local s1, s2 = tailX + r, noseX - r
	if s2 < s1 then s1, s2 = (s1 + s2) / 2, (s1 + s2) / 2 end
	local ghost = {
		hull = def, color = def.color or { 0.7, 0.72, 0.75 }, spine = { s1, s2 },
		noseX = noseX, tailX = tailX, halfLength = max(noseX, -tailX),
		stats = { armor = def.armor / T.huskToughness, hold = def.hold, mass = def.mass },
		cargo = cargo, loadout = {},
	}
	local h = self:spawnHusk(ghost, x, y, a or random() * pi * 2, (vx or 0) / 0.6, (vy or 0) / 0.6, (random() - 0.5) * 0.2, preparedHold)
	h.placed = def.kind
	return h
end

-- A wreck of a hull built in parts stays whole, but each part outside the
-- biggest (the core) can be shot off. Every part collides in its own
-- shape and holds a share of the loot, weighted by its size (the
-- wreck's hold has it all until then; containers go whole).
-- When a part's share of the wreck's toughness is used up it breaks away
-- as its own small wreck, taking what's left of its share with it.
local function partFixtures(body, part, h, ox, oy)
	local list = {}
	if part.collide == false then return list end
	for _, t in ipairs(part.tris) do
		local pts = { t[1] - ox, t[2] - oy, t[3] - ox, t[4] - oy, t[5] - ox, t[6] - oy }
		local tri = math.abs((pts[3] - pts[1]) * (pts[6] - pts[2]) - (pts[5] - pts[1]) * (pts[4] - pts[2]))
		if tri > 4 then
			local f = love.physics.newFixture(body, love.physics.newPolygonShape(pts), 1)
			f:setRestitution(0.2)
			f:setFriction(0.5)
			f:setUserData(h)
			-- a sensor part is hit by shots but nothing bumps into it
			if part.sensor then f:setSensor(true) end
			table.insert(list, f)
		end
	end
	return list
end

-- Restore exact wreck state without rolling loot or choosing new part shares.
function Game:restoreHusk(r, hull, hold)
	local body = love.physics.newBody(self.world, r.x, r.y, "dynamic")
	local h = { kind = "husk", id = self:nextId(), hull = hull, body = body,
		hold = hold, loot = Hold.totals(hold), color = r.color, spine = r.spine,
		noseX = r.noseX, tailX = r.tailX, halfLength = r.halfLength, radius = r.radius,
		hp = r.hp, flicker = r.flicker, placed = r.placed, armorBase = r.armorBase, origin = r.origin,shotSalvage=r.shotSalvage }
	if r.part then
		h.part = hull.parts[r.part]
		if not h.part then body:destroy(); return nil end
		partFixtures(body, h.part, h, h.part.cx, h.part.cy)
	elseif r.pieces then
		h.pieces, h.partsLeft = {}, {}
		for _, saved in ipairs(r.pieces) do
			local part = hull.parts[saved.part]
			if part then
				local pc = { part = part, core = saved.core, hp = saved.hp, frac = saved.frac,
					massFrac = saved.massFrac, share = {} }
				for id, n in pairs(saved.share or {}) do if data.items[id] then pc.share[id] = n end end
				pc.fixtures = partFixtures(body, part, h, 0, 0)
				h.pieces[#h.pieces + 1] = pc
				h.partsLeft[#h.partsLeft + 1] = part
			end
		end
	else
		local s1, s2 = r.spine[1], r.spine[2]
		local n = math.ceil((s2 - s1) / hull.radius) + 1
		for k = 0, n - 1 do
			local x = n > 1 and (s1 + (s2 - s1) * k / (n - 1)) or s1
			local f = love.physics.newFixture(body, love.physics.newCircleShape(x, 0, hull.radius), 1)
			f:setRestitution(0.2)
			f:setFriction(0.5)
			f:setUserData(h)
		end
	end
	body:setUserData(h)
	table.insert(self.entities, h)
	return h
end

function Game:breakablePieces(h, ship)
	local hull = ship.hull
	-- Core parts (HullShape.isCore) never break off. The wreck's body is
	-- the biggest core part, else the biggest part that collides, which
	-- then stays on too. Loot goes to the parts tagged cargo, or to every
	-- part if none is.
	local isCore = HullShape.isCore
	local total, core, tagged = 0, nil, nil
	for _, part in ipairs(hull.parts) do
		total = total + part.area
		if isCore(part) and (not tagged or part.area > tagged.area) then tagged = part end
		if part.collide ~= false and (not core or part.area > core.area) then core = part end
	end
	core = tagged or core
	local anyCargo = false
	for _, part in ipairs(hull.parts) do
		if part.cargo then anyCargo = true end
	end
	local function carries(part)
		return part.collide ~= false and (part.cargo or not anyCargo)
	end
	h.pieces, h.armorBase = {}, ship.stats.armor * T.huskToughness
	local lootTotal = 0
	for _, part in ipairs(hull.parts) do
		-- parts that never break off count as the core
		local fixed = part == core or isCore(part) or part.collide == false
		local piece = { part = part, core = fixed, frac = part.area / total, share = {} }
		piece.hp = h.armorBase * piece.frac * (part.armor or 1)
		piece.fixtures = partFixtures(h.body, part, h, 0, 0)
		table.insert(h.pieces, piece)
		if carries(part) then lootTotal = lootTotal + part.area end
	end
	-- hull steel: each breakable part carries its share; the core the rest
	local steel, given = h.steel or 0, 0
	for _, pc in ipairs(h.pieces) do
		if not pc.core then pc.steel = math.floor(steel * pc.frac); given = given + pc.steel end
	end
	h.steel = steel - given
	-- mass tag: a part's share of the wreck's weight, when it breaks away
	local massTotal = 0
	for _, pc in ipairs(h.pieces) do massTotal = massTotal + pc.part.area * (pc.part.mass or 1) end
	for _, pc in ipairs(h.pieces) do pc.massFrac = pc.part.area * (pc.part.mass or 1) / max(massTotal, 1) end
	-- fitted modules that survived go to the part their slot sits on (the
	-- topmost one under the hardpoint); unplaced slots stay with the core
	local reserved = {}
	for i, id in pairs(ship.salvagedSlots or {}) do
		local slot = hull.slots[i]
		local owner
		if slot and slot.x then
			for k = #h.pieces, 1, -1 do
				local pc = h.pieces[k]
				if pc.part.collide ~= false and HullShape.contains(pc.part, slot.x, slot.y or 0) then owner = pc break end
			end
		end
		reserved[id] = (reserved[id] or 0) + 1
		if owner and not owner.core then owner.share[id] = (owner.share[id] or 0) + 1 end
	end
	-- share the rest out: loose items unit by unit, containers whole
	if lootTotal > 0 then
		for id, n in pairs(Hold.totals(h.hold)) do
			for _ = 1, n - (reserved[id] or 0) do
				local r, pick = random() * lootTotal, nil
				for _, pc in ipairs(h.pieces) do
					if carries(pc.part) then
						pick = pc
						r = r - pc.part.area
						if r <= 0 then break end
					end
				end
				if pick and not pick.core then pick.share[id] = (pick.share[id] or 0) + 1 end
			end
		end
	end
end

-- Damage on a wreck in parts: the part nearest the hit (or any, if we
-- don't know where) takes it. Returns true if a breakable part took it;
-- hits on the core fall through to the wreck as a whole.
function Game:damagePiece(h, amount, hx, hy)
	local piece
	if hx then
		local lx, ly = h.body:getLocalPoint(hx, hy)
		local best = math.huge
		for _, pc in ipairs(h.pieces) do
			local d = pc.part.collide == false and math.huge or (lx - pc.part.cx) ^ 2 + (ly - pc.part.cy) ^ 2
			if d < best then best, piece = d, pc end
		end
	else
		piece = h.pieces[random(1, #h.pieces)]
	end
	if not piece or piece.core then return false end
	piece.hp = piece.hp - amount
	if piece.hp <= 0 then self:breakOff(h, piece) end
	return true
end

function Game:breakOff(h, piece)
	local part = piece.part
	for i, pc in ipairs(h.pieces) do if pc == piece then table.remove(h.pieces, i) break end end
	for _, f in ipairs(piece.fixtures) do f:destroy() end
	h.partsLeft = {}
	for _, pc in ipairs(h.pieces) do table.insert(h.partsLeft, pc.part) end
	-- what's left of its share leaves with it
	local taken, stacks = {}, {}
	for id, n in pairs(piece.share) do
		if data.items[id].kind == "container" then
			-- containers go whole, cargo and all
			for _, g in ipairs(h.hold.grids) do
				for k = #g.stacks, 1, -1 do
					local s = g.stacks[k]
					if n > 0 and s.id == id then
						Grid.remove(g, s)
						table.insert(stacks, { id = s.id, n = 1, inner = s.inner })
						n = n - 1
					end
				end
			end
		else
			local got = Hold.take(h.hold, id, n)
			if got > 0 then taken[id] = got end
		end
	end
	h.loot = Hold.totals(h.hold)
	local x, y = h.body:getWorldPoint(part.cx, part.cy)
	if part.explode then
		-- this part bursts instead of drifting off: its share scatters
		local salvage=require('src.wreck_salvage')
		for id,n in pairs(taken) do salvage.scatter(self,x,y,{id=id,n=n,tag=h.stolenTag},h.drilled or h.shotSalvage) end
		for _,st in ipairs(stacks) do salvage.scatter(self,x,y,st,h.drilled or h.shotSalvage) end
		self:spark(x, y, 28, { 1, 0.7, 0.35 })
		self:explode(x, y, part.reach * 1.2, 0, 0)
		return
	end
	local vx, vy = h.body:getLinearVelocityFromWorldPoint(x, y)
	local hx, hy = h.body:getPosition()
	local ox, oy = x - hx, y - hy
	local ol = max(sqrt(ox * ox + oy * oy), 1)
	local kick = 80 + random() * 120
	local body = love.physics.newBody(self.world, x, y, "dynamic")
	local bits = {
		kind = "husk", id = self:nextId(), hull = h.hull, part = part, color = h.color,
		noseX = part.reach, tailX = -part.reach, halfLength = part.reach, radius = part.reach, body = body,
		hold = Hold.pack(taken, 4, 3, h.hull.name .. " wreckage", random, stacks), hp = h.armorBase * piece.frac * 0.5,
		flicker = random() * 10,
	}
	-- a stolen wreck's parts are stolen too (src/cargo_tags.lua)
	if h.stolenTag then require("src.cargo_tags").tagAll(bits.hold, h.stolenTag); bits.stolenTag = h.stolenTag end
	bits.loot = Hold.totals(bits.hold)
	bits.steel, bits.drilled, bits.origin = piece.steel or 0, h.drilled, h.origin
	bits.shotSalvage=h.shotSalvage
	partFixtures(body, part, bits, part.cx, part.cy)
	local m = max(1, h.body:getMass() * (piece.massFrac or piece.frac))
	body:setMassData(0, 0, m, m * part.reach * part.reach * 0.4)
	body:setAngle(h.body:getAngle())
	body:setLinearVelocity(vx + ox / ol * kick, vy + oy / ol * kick)
	body:setAngularVelocity(h.body:getAngularVelocity() + (random() - 0.5) * 2)
	body:setLinearDamping(0.15)
	body:setAngularDamping(0.1)
	body:setUserData(bits)
	table.insert(self.entities, bits)
	self:spark(x, y, 16, { 1, 0.6, 0.3 })
	self:explode(x, y, part.reach * 0.6, 0, 0)
end

function Game:remove(e, preserveRecord)
	ALife.detach(self,e,not preserveRecord and (e.dead and "dead" or "escaped") or nil)
	local control=e.launch or e.driverTractor
	if control and control.driver.driverShip==e then control.driver.driverShip=nil end
	for i, o in ipairs(self.entities) do
		if o == e then table.remove(self.entities, i); break end
	end
	if not e.removed and e.body and not e.body:isDestroyed() then e.body:destroy() end
	e.removed = true
end

function Game:clearEnemies()
	for i = #self.entities, 1, -1 do
		local e = self.entities[i]
		if Combat.sceneEnemy(e) then self:remove(e) end
	end
	self.projectiles = {}
	for _, r in ipairs(require("src.wildcats").members(self.universe, self.fieldId)) do r.state = "dead" end
end

-- Visual effects (don't affect the simulation) -------------------------------

function Game:addEffect(fx)
	table.insert(self.effects, fx)
end

function Game:spark(x, y, n, color)
	for _ = 1, n do
		local a = random() * pi * 2
		local s = 60 + random() * 260
		self:addEffect({ kind = "spark", x = x, y = y, vx = cos(a) * s, vy = sin(a) * s, life = 0.2 + random() * 0.35, t = 0, color = color })
	end
end

function Game:muzzle(x, y, angle, size)
	self:addEffect({ kind = "muzzle", x = x, y = y, a = angle, size = size, life = 0.09, t = 0 })
end

function Game:shake(amount)
	self.camera:shake(amount)
end


-- big: a headline (arriving in a level)
function Game:toast(text, duration, style, big)
	for _, t in ipairs(self.toasts) do
		if t.text == text then t.t = 0; t.life = duration or 1.5; return end
	end
	table.insert(self.toasts, { text = text, t = 0, life = duration or 1.5, style = style, big = big })
	if #self.toasts > 5 then table.remove(self.toasts, 1) end
end

-- Per-frame update for things that aren't simulation: effects, camera, toasts.
function Game:frame(dt, aimX, aimY)
	-- (the zoom is the player's alone: nothing here takes it over)
	local p = self.player
	if p and p.laneFade then
		p.laneFade = p.laneFade - dt / 1.5
		if p.laneFade <= 0 then p.laneFade = nil end
	end
	if self.flash then
		self.flash.t = self.flash.t + dt
		if self.flash.t >= self.flash.life then self.flash = nil end
	end
	self:ageEffects(dt)
	self:updateStaging()
	self:updateLaneStage()
	self:updateSpaceStaging()
	for j = #self.toasts, 1, -1 do
		local t = self.toasts[j]
		t.t = t.t + dt
		if t.t >= t.life then table.remove(self.toasts, j) end
	end
	require("src.notify").update(dt)
	self:followCamera(dt, aimX, aimY)
end

function Game:ageEffects(dt)
	local i = 1
	while i <= #self.effects do
		local fx = self.effects[i]
		fx.t = fx.t + dt
		if fx.vx then
			fx.x, fx.y = fx.x + fx.vx * dt, fx.y + fx.vy * dt
			local damp = exp(-dt * 3)
			fx.vx, fx.vy = fx.vx * damp, fx.vy * damp
		end
		if fx.t >= fx.life then
			self.effects[i] = self.effects[#self.effects]; self.effects[#self.effects] = nil
		else
			i = i + 1
		end
	end
end

local Pose = require("src.render_pose")
function Game:followCamera(dt, aimX, aimY)
	local p = self.player
	local follow = self.debugFollow
	if follow and (follow.dead or follow.removed or not follow.body or follow.body:isDestroyed()) then self.debugFollow, follow = nil, nil end
	if follow then
		-- F6 inspector: watch an NPC
		if p and not p.dead then self:updateComputers(dt) end
		local x, y = Pose.position(follow)
		self.camera:follow(x, y, x, y, dt)
	elseif p and not p.dead then
		self:updateComputers(dt)
		local ship = self:pilotedShip()
		local x, y = Pose.position(ship)
		if p.launch or p.runup or p.coasting then
			-- carried by a driver (launching, on the run-up, coasting the
			-- lane): one rule for all of it, look
			-- down the line ahead. The follow lags its target by v/8, so a
			-- target v/4 out leaves the view v/8 ahead of the ship, held
			-- within a fixed share of the screen so it never runs off.
			local vx, vy = ship.body:getLinearVelocity()
			self.camera:follow(x + vx * 0.25, y + vy * 0.25, x + vx * 0.25, y + vy * 0.25, dt)
			local w, h = love.graphics.getDimensions()
			local cap = 0.3 * min(w, h) / max(self.camera.zoom, 0.01)
			local dx, dy = self.camera.x - x, self.camera.y - y
			local d = sqrt(dx * dx + dy * dy)
			if d > cap then
				self.camera.x, self.camera.y = x + dx * cap / d, y + dy * cap / d
			end
		else
			self.camera:follow(x, y, aimX or x, aimY or y, dt)
		end
	elseif self.playerHusk and not self.playerHusk.removed then
		-- Death screen: watch your own wreck drift.
		local hx, hy = Pose.position(self.playerHusk)
		self.camera:follow(hx, hy, hx, hy, dt)
	elseif self.deathX then
		self.camera:follow(self.deathX, self.deathY, self.deathX, self.deathY, dt)
	end
end

ALife.install(Game)
Locations.install(Game)
Persistence.install(Game)
require("src.world")(Game)
require("src.station_parking")(Game)
require("src.transit")(Game)
require("src.moons")(Game)
require("src.system_space")(Game)
require("src.sites").install(Game)
require("src.computers")(Game)
require("src.market")(Game)

return Game
