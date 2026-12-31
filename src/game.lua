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
local Weapons = require("src.weapons")
local AI = require("src.ai")
local Camera = require("src.camera")
local Fields = require("src.fields")
local Locations = require("src.locations")
local Cyclers = require("src.cyclers")
local Grid = require("src.inventory.grid")
local Persistence = require("src.persistence")
local ALife = require("src.alife")
local Fuel = require("src.reactor_fuel")
local ItemUse = require("src.item_use")
local Mining = require("src.mining")

local FloatOrigin = require("src.float_origin")
local Net = require("src.crash_net")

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
	FloatOrigin.install()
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
		for _, key in ipairs({"from","to","length","bearing","moon","rot","origin","destination","au","gate","deep","shot"}) do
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
		if self.field and require("src.persistence").keeps(self.field) and self.universe then self:captureArea() end
		Mining.unload(self)
		for id, e in pairs(self.alifeOnline or {}) do
			ALife.capture(self, e, true)
			self.alifeOnline[id] = nil
		end
	end
	for _, e in ipairs(self.entities or {}) do e.removed = true end
	for _, e in ipairs(self.sleepers or {}) do e.removed = true end
	if self.world and not self.world:isDestroyed() then FloatOrigin.forget(self.world); self.world:destroy() end
end

-- Building a map over several frames (Game:stageField): the spawners hand
-- the frame back once the slice's time is up. Only inside a staging
-- coroutine, and never while a saved area is being restored (that walks
-- the universe's shared records, which the running game may change).
Game.staging = nil
function Game.buildYield()
	local st = Game.staging
	if not st or st.noYield or coroutine.running() ~= st.co then return end
	if T.wallClockBudgets and love.timer.getTime() >= st.deadline then coroutine.yield() end
end

-- Start building field `id` off to the side, for the player to fly into.
-- Returns a stage: Game.advanceStage(stage, seconds) builds on, and
-- stage.scene is the finished side scene.
function Game:stageField(id, trip)
	local universe = self.universe
	id = Fields.mapOf(id)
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
function Game:stepScene(dt, time, sample)
	if self.released then return end
	self.time = time - dt
	self:step(dt, sample)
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
	-- a moon built into its planet's map (T.mergedMoons) is loaded as that
	-- map, with a place given in the moon's own coordinates moved out to it
	local planet = Fields.mergedMoon(id)
	if planet then
		local at = opts.at
		local cx, cy = Fields.center(id)
		if at and at.x then
			local moved = {}
			for k, v in pairs(at) do moved[k] = v end
			moved.x, moved.y = at.x + cx, at.y + cy
			opts = setmetatable({ at = moved }, { __index = opts })
		elseif not (at and (at.station or at.driver)) and not opts.prepared then
			-- (nowhere given: the moon's own spawn point, not the planet's)
			local sp = Fields[id].spawn
			opts = setmetatable({ at = { x = sp[1] + cx, y = sp[2] + cy, angle = -math.pi / 2 } }, { __index = opts })
		end
		id = planet
	end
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
			if not self.world:isDestroyed() then FloatOrigin.forget(self.world); self.world:destroy() end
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
	self.alifeDueIds = nil -- (the last map's: src/alife_game.lua)
	self.field = assert(Fields[id], "unknown field " .. tostring(id))
	-- arriving on a dark grid puts it on your charts (src/dark.lua)
	if self.field.dark and self.universe and not self.preview then require("src.dark").discover(self.universe, id) end
	self.arenaRadius = self.field.radius or 10000
	self.well, self.lane, self.driverMenu, self.ladder = nil, nil, nil, nil
	self.space, self.spaceBuoys, self.regions = nil, nil, nil
	self.boardList = nil
	self.beltLanes, self.rockKeepOut = nil, nil
	if not self.field.transit then self.trip = nil end
	self.stationCount = 0
	if opts.prepared then
		local scene = opts.prepared
		for _, key in ipairs({ "entities", "sleepers", "sleepTick", "projectiles", "pickups", "effects",
			"contacts", "well", "moonGates", "stationCount", "idCounter", "ladder", "miningLive", "pickupBodies", "lane", "arenaRadius",
			"space", "spaceBuoys", "regions" }) do
			self[key] = scene[key]
		end
		-- A-Life ships the scene already had flying (woken ahead of you)
		-- stay as they are, now this game's
		self.alifeOnline = self.alifeOnline or {}
		for id, e in pairs(scene.alifeOnline or {}) do self.alifeOnline[id] = e; e.alifeGame = self end
		scene.alifeOnline = {}
		self.world:setCallbacks(function(...) self:beginContact(...) end)
		scene.released = true
		-- (a map built ahead as a side scene was a preview, which puts up
		-- no satellites: one put up since it was last saved, such as a
		-- forward base's own new map, goes up now)
		require("src.satellites").populate(self)
	else
		self.restoringArea = self.universe.areas and self.universe.areas[id]
		self.field.build(self)
		self:spawnLaneBuoys()
		self:spawnMoonGates()
		if Game.staging then Game.staging.noYield = true end
		self:restoreArea(self.restoringArea)
		if Game.staging then Game.staging.noYield = nil end
		self.restoringArea = nil
		-- the planet's map with its system space round it
		-- (T.mergedPlanetSpace): the space's rock, buoys and ring, and
		-- what was saved out there. Saved from now on as this map's.
		if Fields.merged(id) then
			self:buildSystemSpace(id, true)
			-- and its moons, each at its place (T.mergedMoons)
			-- (its outposts and hideouts too: T.mergedOutposts, T.mergedHideouts)
			for _, m in ipairs(Fields.systemBodies(id, true)) do
				if Fields.mergedMoon(m) then self:buildRegion(m) end
			end
			self.regionsVersion = Fields.hideoutsVersion
			local spaceArea = self.universe and self.universe.areas and self.universe.areas["space_" .. id]
			if spaceArea then
				if Game.staging then Game.staging.noYield = true end
				self:restoreArea(spaceArea, true)
				if Game.staging then Game.staging.noYield = nil end
				if not self.preview then self.universe.areas["space_" .. id] = nil end
			end
		end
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
	local p = Ship.new(self, { hull = self.playerHull, loadout = rec.loadout, triggers = rec.triggers, hotbar = rec.hotbar, loads = rec.loads, cargo = rec.cargo, hold = rec.hold, armor = rec.armor,
		fuelCharge=rec.fuelCharge, fuelInitialized=rec.fuelInitialized, power=rec.power,
		x = sx, y = sy, angle = -pi / 2, color = rec.color, grid = true })
	p.isPlayer = true
	p.repairOrder=rec.repairOrder
	p.helmMode=self.universe and self.universe.helmModes and self.universe.helmModes[p.hull.id]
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

local function stepShip(self, e, dt)
	-- (a ship folded back into its record earlier this step has lost its
	-- body but is still listed until the sweep: skip it, B-127)
	if e.kind == "ship" and not e.dead and not (e.removed or (e.body and e.body:isDestroyed())) then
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
			local a=Game.dockAngle(e.dockExit.station,e.dockExit.side,e.dockExit.dock)
			local x,y=e.body:getPosition()
			e.intent.thrust,e.intent.strafe,e.intent.boost=0,0,false
			e.intent.aimX,e.intent.aimY=x+cos(a)*300,y+sin(a)*300
			e.intent.firePrimary,e.intent.fireSecondary,e.intent.fireTertiary=false,false,false
			Ship.fly(e,dt)
		elseif e == self.player and e.driverTractor and not e.launch and not self.driverMenu then
			-- like a station's runway, the player flies on under a driver's
			-- beam and can pull out of it
			Ship.fly(e, dt)
		elseif e.driverTractor or e.launch or e.deepShot or (e==self.player and self.driverMenu) then
			Fuel.step(e,e.stats,dt,false)
			e.mainBurn=(e.deepShot or e.launch and e.launch.ghost) and 1 or 0
			e.sideBurn,e.retroBurn,e.foreBurn,e.turnBurn=0,0,0,0
		else
			if e.cruise then self:cruise(e, dt) elseif e.def and not e.piloted then AI.think(self, e, dt) end
			Ship.fly(e, dt)
			if not e.driverProtected then Weapons.update(self, e, dt) end
		end
	end
end

local function markStep(sample, section)
	local now = love.timer.getTime()
	sample[section] = (now - (sample.last or sample.start)) * 1000
	sample.last = now
end

function Game:step(dt, sample)
	-- one stamp per step: per-step caches (src/local_navigation.lua) key on it
	self.navStamp = (self.navStamp or 0) + 1
	-- (hideouts that came or went since: built into or dropped from this map)
	if self.regionsVersion ~= Fields.hideoutsVersion then self:syncRegions() end
	-- (and a slice of any nav mesh rebuild under way: src/space_nav.lua)
	if not self.sideScene then require("src.space_nav").step(self.universe) end

	self.time = self.time + dt
	if self.universe and not self.sideScene then
		self.universe.clock = self.universe.clock + dt
		-- (cycler hull maps go by it: Fields.systemOf)
		Cyclers.setClock(self.universe.clock)
	end

	for _, e in ipairs(self.entities) do
		Net.run(self, "ship step", e, stepShip, self, e, dt)
	end

	for id,e in pairs(self.alifeOnline or {}) do
		if not e.removed then Fuel.observe(self.universe,self.universe.npcs[id],self.universe.clock,e) end
	end

	self:updateRotors()
	self:updateStationGuns(dt)
	if sample then markStep(sample, "ships_and_station_guns") end
	self:updateSleepers()
	if sample then markStep(sample, "sleepers") end
	Net.run(self, "alife", nil, self.updateALife, self, nil, sample)
	if sample then markStep(sample, "alife") end
	-- ship-to-ship conversations, and police inspections that open them
	Net.run(self, "comms", nil, require("src.comms").update, self)
	-- station shakedowns under way: deadlines, a demander gone (src/shakedown.lua)
	if not self.sideScene and not self.preview then require("src.shakedown").update(self) end
	Net.run(self, "contraband", nil, require("src.contraband").update, self)
	Net.run(self, "ship scan", nil, require("src.ship_scan").update, self)
	self:applyBoundary()
	self:applyCurrent(dt)
	require("src.satellites").keep(self, dt)
	self:applySurfacePull()
	self:updateDockExits(dt)
	self:updateRunwayPush(dt)
	self:updateDebrisClear(dt)
	self:updateLane(dt)
	self:eachWell(function() self:updateAtmosphere(dt) end)
	self:updateCrush(dt)
	self:updateDrivers(dt)
	self:updateSites(dt)
	self:updateCoast(dt)
	self:deepStep()
	self:updateMoonGates(dt)
	self:updateSystemSpace(dt)
	-- the player's hires on its wing cross with it (src/hires.lua)
	if not self.sideScene and not self.preview then require("src.hires").update(self) end
	-- (every quarter second: stations far from you out of the physics)
	self.streamTick = (self.streamTick or 0) - 1
	if self.streamTick <= 0 then self.streamTick = 30; self:streamStations() end
	self:updateOrbits(dt)
	self:updateCities(dt)
	self:updateBillboards(dt)
	self:updateTow(dt)
	self:updateLootHold(dt)
	if sample then markStep(sample, "navigation_and_world") end
	self:bringNearbyDebris(dt)
	self.world:update(dt)
	if sample then markStep(sample, "box2d") end
	require("src.exhaust_damage").update(self,dt)
	if sample then markStep(sample, "exhaust") end
	self:eachWell(function() self:planetImpacts() end)
	self:updateDocking(dt)
	self:resolveContacts()
	Weapons.updateProjectiles(self, dt)
	self:updatePickups(dt)
	self:reap()
	if sample then markStep(sample, "contacts_and_cleanup") end
	if self.sideScene then return end
	self:stepSides(dt, sample)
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
	-- (and any that came or went during it, before anything reads the map:
	-- a save made now)
	if self.regionsVersion ~= Fields.hideoutsVersion then self:syncRegions() end
	-- Out in a system space the player can be 500k px from its origin,
	-- where Box2D's floats step coarsely: keep the physics origin near them
	-- (src/float_origin.lua; true coordinates don't change).
	FloatOrigin.refresh()
	local p = self.player
	if p and p.body and not p.dead and not self.sideScene and self.space then
		local x, y = p.body:getPosition()
		FloatOrigin.rebase(self.world, x, y)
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
	if self.space and self.space.core then return self.space.radius end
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

-- How fast you're going, while a deadspace gate has you: on its shot (moved
-- by hand, faster than your body can say) or in its lane. Nil otherwise.
function Game:deepSpeed()
	local p = self.player
	if not p or p.dead or not p.body or p.body:isDestroyed() then return end
	local L = p.launch
	if L and L.shot then return L.speed or 0, L.shot.dx, L.shot.dy end
	if self.lane and self.trip and self.trip.deep then
		local vx, vy = p.body:getLinearVelocity()
		local v = sqrt(vx * vx + vy * vy)
		if v > 1 then return p.carrySpeed or v, vx / v, vy / v end
	end
end

-- Per-frame update for things that aren't simulation: effects, camera, toasts.
function Game:frame(dt, aimX, aimY)
	-- (the zoom is the player's alone: nothing here takes it over)
	-- fired by a deadspace gate: the view shakes, harder the faster you go
	local fast = self:deepSpeed()
	if fast then self.camera.trauma = max(self.camera.trauma, min(T.deepShakeMax, fast / T.deepShakeAt)) end
	if self.flash then
		self.flash.t = self.flash.t + dt
		if self.flash.t >= self.flash.life then self.flash = nil end
	end
	self:ageEffects(dt)
	self:updateStaging()
	self:updateLaneStage()
	self:updateSpaceStaging()
	self:exchangeEdgeObjects()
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
		if p.launch or p.runup or p.coasting or p.deepRide then
			-- carried by a driver (launching, on the run-up, coasting the
			-- lane): one rule for all of it, look
			-- down the line ahead. The follow lags its target by v/8, so a
			-- target v/4 out leaves the view v/8 ahead of the ship, held
			-- within a fixed share of the screen so it never runs off.
			local vx, vy = ship.body:getLinearVelocity()
			-- (a deadspace gate's shot is faster than its body can say)
			local L = p.launch
			if L and L.shot and L.speed then vx, vy = L.shot.dx * L.speed, L.shot.dy * L.speed end
			self.camera:follow(x + vx * 0.25, y + vy * 0.25, x + vx * 0.25, y + vy * 0.25, dt)
			local w, h = love.graphics.getDimensions()
			local cap = 0.3 * min(w, h) / max(self.camera.zoom, 0.01)
			local dx, dy = self.camera.x - x, self.camera.y - y
			local d = sqrt(dx * dx + dy * dy)
			if d > cap then
				self.camera.x, self.camera.y = x + dx * cap / d, y + dy * cap / d
			end
		elseif self.freeCam then
			-- docked: look around from the parked ship (src/ui/desk.lua)
			x, y = x + self.freeCam.x, y + self.freeCam.y
			self.camera:follow(x, y, x, y, dt)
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

-- Game's methods, split by subject (each file says what it holds)
require("src.game_rocks")(Game)
require("src.game_planets")(Game)
require("src.game_scenery")(Game)
require("src.game_cargo")(Game)
require("src.game_damage")(Game)
require("src.game_wrecks")(Game)

ALife.install(Game)
Locations.install(Game)
Persistence.install(Game)
require("src.world")(Game)
require("src.docking").install(Game)
require("src.station_parking")(Game)
require("src.transit")(Game)
require("src.transit_drivers")(Game)
require("src.transit_lane")(Game)
require("src.game_giants")(Game)
require("src.moons")(Game)
require("src.system_space")(Game)
require("src.game_regions")(Game)
require("src.sites").install(Game)
require("src.deadspace").install(Game)
require("src.computers")(Game)
require("src.market")(Game)

return Game
