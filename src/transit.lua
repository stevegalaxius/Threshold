--[[
	Getting between planets, and the planets that need more than a disc.

	  gates     a site's acceleration gates (src/sites.lua): small guns
	            with one fixed target. Fly into the capture ring and it
	            holds you at the breech, lines you up and fires you down a
	            short lane to the next pocket. (Planet maps used to have a
	            mass driver of the same kind, with an orrery to pick a
	            planet and a fare to pay; cyclers replaced them,
	            src/cyclers.lua.)
	  lane      the highway between two planets. NOT IN USE: nothing
	            launches you onto a planet lane now that the mass drivers
	            are gone. The code is kept as the skeleton of a later way
	            between planets that isn't a cycler (rocket boosters,
	            perhaps): Game:launchTrip(to) still builds and runs one.
	            One long corridor with a current running both ways, outbound below
	            the median and oncoming above it, like a highway. Nothing
	            stops you drifting into the oncoming side. Haulers cruise
	            both ways, rocks drift through now and then, and once in a
	            while a derelict. Its length comes from how far apart the
	            two planets are right now (Fields.distance). Reach the far
	            end and you come out of the other planet's driver, still
	            going fast.
	  gas giant a planet with no surface: you can fly into it, and the
	            deeper you go the harder it crushes your hull.
	  ladder    the Heaven-Ladder: an orbital ring round Mars with gaps to
	            fly through, held up by space elevators down to the surface.

	Added to Game by src/game.lua: require("src.transit")(Game).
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

function Game:tripShape(to, moon, lane)
	local from = self.fieldId
	local au, bearing, half
	if moon then
		au, bearing, half = 0, moon.bearing, moon.length / 2
	elseif lane then
		au, bearing, half = lane.au or 0, lane.bearing, lane.length / 2
	else
		au = Fields.distance(from, to, self.universe.clock)
		-- the lane leaves along the bearing the driver fired you on
		local clock = self.universe.clock
		local ax, ay = Fields.orbitPos(from, clock)
		local bx, by = Fields.orbitPos(to, clock)
		bearing = math.atan2(by - ay, bx - ax)
		half = Fields.laneLength(au) / 2
	end
	local _, rot = Game.laneShape(half * 2, bearing, moon ~= nil)
	return { from = from, to = to, au = au, length = half * 2, rot = rot, moon = moon ~= nil, bearing = bearing, gate = lane and lane.gate or nil,
		deep = lane and lane.deep or nil, land = lane and lane.land or nil }
end

-- Where you come into a lane from the map's edge, in the lane's own
-- coordinates: just short of the mouth off a moon exit, at the start of
-- the run-in out of a driver. (A lane's coordinates only need its trip.)
local function laneEntry(trip)
	local probe = { lane = { R = Game.laneShape(trip.length, trip.bearing, trip.moon), rot = trip.rot, half = trip.length / 2 } }
	local half = trip.length / 2
	if trip.moon then
		local mx, my = Game.laneXYFor(probe.lane, -half, 0)
		return mx - cos(trip.bearing) * T.rampLead, my - sin(trip.bearing) * T.rampLead
	end
	local mx, my = Game.laneXYFor(probe.lane, -half, -T.laneWidth / 2)
	local h = -half / probe.lane.R + trip.rot
	return mx - cos(h) * T.laneRunup, my - sin(h) * T.laneRunup, h
end

-- A save made on a previous course stores poses in that lane's rotated
-- frame. Preserve distance along/across it when its authored heading moves.
function Game:restoreLaneCourse(at)
	local trip=self.trip
	local heading=trip and trip.moon and Fields.fixedMoonCourse(trip.from,trip.to)
	if not heading then return at end
	local _,rot=Game.laneShape(trip.length,heading,true)
	local delta=(rot-(trip.rot or 0)+pi)%(2*pi)-pi
	if abs(delta)<1e-7 then return at end
	local c,s=cos(delta),sin(delta)
	local function rotate(p,angle)
		p.x,p.y=c*p.x-s*p.y,s*p.x+c*p.y
		local vx,vy=p.vx or 0,p.vy or 0
		p.vx,p.vy=c*vx-s*vy,s*vx+c*vy
		p[angle]=(p[angle] or 0)+delta
	end
	local prefix=trip.from.."/"..trip.to.."/"
	for _,r in pairs(self.universe.npcs or {}) do
		local pose=r.pose
		if pose and pose.lane==prefix..tostring(trip.rot) then
			rotate(pose,"a")
			pose.lane=prefix..tostring(rot)
		end
	end
	trip.rot,trip.bearing,trip.destination=rot,heading,nil
	local lx,ly=laneEntry(trip)
	local gx,gy=Locations.position(trip.from.."/to_"..trip.to,0)
	trip.origin={x=lx-gx,y=ly-gy}
	if at and at.x then
		at=require("src.persistence").copy(at)
		rotate(at,"angle")
	end
	return at
end

-- Build the lane ahead of you while you're still on the map, so it's
-- already there (rocks and all, drawn beside the map) when you cross into
-- it. (ex, ey): where on this map you'll cross, which fixes where the lane
-- sits relative to it.
function Game:stageLane(to, moon, lane, ex, ey)
	local st = self.laneStage
	if st and st.to == to then return st end
	self:dropLaneStage()
	local trip = self:tripShape(to, moon, lane)
	local lx, ly = laneEntry(trip)
	trip.origin = { x = lx - ex, y = ly - ey }
	st = { to = to, trip = trip, stage = self:stageField("lane", trip) }
	self.laneStage = st
	return st
end

local function releasePreview(preview, forget)
	if not preview then return end
	if preview.far and preview.far.scene then preview.far.scene:releaseScene(forget) end
	if preview.scene then preview.scene:releaseScene(forget) end
end

function Game:dropLaneStage(forget)
	releasePreview(self.laneStage, forget)
	self.laneStage = nil
end

function Game:dropTrail(forget)
	releasePreview(self.trail, forget)
	self.trail = nil
end

-- A moon's outer belt can reach the observer before the lane begins.
-- Build the same destination scene the player will fly into, at the same
-- translation used inside the lane. Allow time to stage it off screen.
local function stageFarMap(game, st)
	if not st.trip.moon or st.far and (st.far.scene or st.far.failed) then return end
	local x,y = st.scene:laneEndCenter(false)
	local dx = x - st.trip.origin.x - game.camera.x
	local dy = y - st.trip.origin.y - game.camera.y
	local radius = Fields[st.to].radius + T.mapOuter + game:viewReach()
	local distance = sqrt(dx*dx + dy*dy)
	if distance > radius + T.laneDropBehind then return end
	local far = st.far or {stage = game:stageField(st.to), x=x, y=y}
	st.far = far
	repeat
		if Game.advanceStage(far.stage,T.laneStageBudget) then
			far.scene,far.failed = far.stage.scene,far.stage.failed
			if far.scene then far.scene.time = game.time end
			return
		end
	until distance > radius
end

function Game:updateLaneStage()
	local st = self.laneStage
	if not st or st.failed then return end
	if not st.scene and Game.advanceStage(st.stage, T.laneStageBudget) then
		if st.stage.failed then st.failed = true return end
		st.scene = st.stage.scene
		st.scene.time = self.time
	end
	if st.scene then stageFarMap(self,st) end
end

function Game:finishLaneStage()
	local st = self.laneStage
	if not st or st.failed then return false end
	while not st.scene do
		self:updateLaneStage()
		if st.failed then return false end
	end
	stageFarMap(self,st)
	return true
end

-- Into the lane that was built ahead of you: like any handoff, only your
-- ship and the camera move over, and the map you're leaving stays behind
-- the mouth.
function Game:enterStagedLane(st)
	local trip, scene = st.trip, st.scene
	local p = self.player
	local from, to = trip.from, trip.to
	local o = trip.origin
	local x, y = p.body:getPosition()
	local vx, vy = p.body:getLinearVelocity()
	local at = { x = x + o.x, y = y + o.y, angle = p.body:getAngle(), vx = vx, vy = vy }
	local spin = p.body:getAngularVelocity()
	local carry = self:carryFlight(p)
	local record = Ship.record(p)
	local camX, camY = self.camera.x, self.camera.y
	local effects = self.effects
	local origin = self:retainField()
	self.trip = trip
	trip.originScene = origin
	trip.dest = st.far
	self:loadField("lane", { player = record, at = at, prepared = scene, retain = true, quiet = true, deferALife = true })
	self:clearArrival(origin, o.x, o.y, true)
	p = self.player
	p.body:setAngularVelocity(spin)
	self:restoreFlight(p, carry, o.x, o.y)
	self.inputTranslation = { x = o.x, y = o.y }
	self.camera.x, self.camera.y = camX + o.x, camY + o.y
	self.camera.backgroundX = (origin.camera.backgroundX or 0) - o.x
	self.camera.backgroundY = (origin.camera.backgroundY or 0) - o.y
	for _, fx in ipairs(effects or {}) do
		if fx.x then fx.x, fx.y = fx.x + o.x, fx.y + o.y; table.insert(self.effects, fx) end
	end
	if not trip.moon then
		local _, _, h = laneEntry(trip)
		local speed = max(T.laneEntrySpeed, sqrt(vx * vx + vy * vy))
		p.runup = { speed = speed, x = at.x, y = at.y, h = h }
	end
	self:updateALife(true)
	if trip.moon then
		events.emit("travel", from, to)
	else
		self:toast(("%s TO %s  %.2f AU"):format(Fields[from].name:upper(), Fields[to].name:upper(), trip.au), 3)
		events.emit("travel", from, to)
	end
end

-- Into the transit lane toward planet `to`, in the ship you're flying.
-- moon: a short hop between a planet and its moon (src/moons.lua), left
-- off the edge of the map: { bearing, length } instead of the orbits'.
-- lane: { bearing, length } for a trip that isn't between two orbits (a
-- site off a driver or a gate, src/sites.lua): fired down a lane all the
-- same, just of a set length on the bearing it left on.
function Game:launchTrip(to, moon, lane)
	local p = self.player
	if not p or p.dead then return end
	local from = self.fieldId
	-- already in a lane (a second ask in the same step): nothing to do
	if self.lane or not Fields[from] then return end
	-- Re-enter the very same world. The S curve has point symmetry:
	-- reversing its coordinate axes preserves every world-space position.
	local trail = self.trail
	if moon and trail and trail.to == to then
		self.trail = nil
		self:dropLaneStage()
		local trip = trail.scene.trip
		if trip.from ~= from then
			trip.from, trip.to = trip.to, trip.from
			trip.origin, trip.destination = trip.destination, trip.origin
			trip.rot = (trip.rot + pi) % (2*pi)
			trip.bearing = (trip.bearing + pi) % (2*pi)
			trail.scene.lane.rot = trip.rot
			for _, ship in pairs(trail.scene.alifeOnline or {}) do
				if ship.alifeLane then
					ship.cruiseDir = -ship.cruiseDir
					ship.cruiseOffset = -ship.cruiseOffset
				end
			end
		end
		return self:enterStagedLane({trip = trip, scene = trail.scene, far = trail.far})
	end
	-- the lane behind you from the last trip, if it's still in view
	self:dropTrail()
	-- the lane built ahead of you for this trip (Game:stageLane), if any
	local staged = self.laneStage
	if staged and staged.to == to and not self.launchBlocked and not self.driverCut and self:finishLaneStage() then
		self.laneStage = nil
		return self:enterStagedLane(staged)
	end
	self:dropLaneStage()
	self.trip = self:tripShape(to, moon, lane)
	local au, half, bearing = self.trip.au, self.trip.length / 2, self.trip.bearing
	local p0 = self.player
	local vx, vy = p0.body:getLinearVelocity()
	local label = lane and ("%s TO %s"):format(Fields[from].name:upper(), Fields[to].name:upper())
		or not moon and ("%s TO %s  %.2f AU"):format(Fields[from].name:upper(), Fields[to].name:upper(), au)
	-- Fired out of a driver with something solid dead ahead (the barrel
	-- pointed back across the map) you'd fly through the planet you left:
	-- that one still cuts, behind the glow (Game:coverThen).
	local blocked = self.launchBlocked or self.driverCut
	self.launchBlocked, self.driverCut = nil, nil
	if blocked and not moon then
		local speed = max(T.laneEntrySpeed, sqrt(vx * vx + vy * vy))
		self:loadField("lane", { player = Ship.record(p) })
		local mx, my = self:fromLane(-half, -T.laneWidth / 2)
		local h = self:laneHeading(-half)
		local deep = self.trip.deep
		-- (a deadspace gate's shot: straight on at the speed it left off,
		-- into the mouth itself, with the lane's say over your speed and no
		-- run-up, src/deadspace.lua)
		local lead = deep and 0 or T.laneRunup
		if deep then speed = T.deepLaneSpeed end
		local x, y = mx - cos(h) * lead, my - sin(h) * lead
		p = self.player
		p.body:setPosition(x, y)
		p.body:setAngle(h)
		p.body:setLinearVelocity(cos(h) * speed, sin(h) * speed)
		if deep then p.deepRide = true else p.runup = { speed = speed, x = x, y = y, h = h } end
		-- (the view as far ahead as it was on the shot: Game:followCamera)
		local ahead = deep and speed / 8 or 0
		self.camera.x, self.camera.y = x + cos(h) * ahead, y + sin(h) * ahead
		self:toast(label, 3)
		if not lane then events.emit("travel", from, to) end
		return
	end
	-- Otherwise there's no cut at all. The map you're leaving stays alive
	-- as a side scene (trip.originScene), placed in the lane's coordinates
	-- so that you carry on from exactly where you were relative to it, at
	-- the same speed, heading, spin and controls, and it's let go once it's
	-- well out of view (Game:stepSides).
	--   off a map's edge toward a moon (src/moons.lua): you come in just
	--     short of the lane's mouth, flying freely
	--   out of a driver: at the start of the run-up into the mouth, which
	--     carries you in along the lane's heading
	local p0 = self.player
	local ox, oy, angle = p0.body:getX(), p0.body:getY(), p0.body:getAngle()
	local spin = p0.body:getAngularVelocity()
	local record = Ship.record(p)
	local camX, camY = self.camera.x, self.camera.y
	local control={}
	for k,v in pairs(p0.intent) do control[k]=v end
	local weaponState={}
	for i,w in ipairs(p0.weapons) do
	 weaponState[i]={aim=w.aim,cooldown=w.cooldown,ammo=w.ammo,firing=w.firing,barrel=w.barrel}
	end
	local flight={}
	for _,k in ipairs({"power","spool","mainBurn","retroBurn","sideBurn","turnBurn","foreBurn","afterburn","burnerLocked"}) do flight[k]=p0[k] end
	local effects = self.effects
	-- (where the map you're leaving sits is known before the lane is laid
	-- out, so its rocks keep out of that map)
	local px, py, h = laneEntry(self.trip)
	local dx, dy = px - ox, py - oy
	self.trip.origin = { x = dx, y = dy }
	local origin = self:retainField()
	self.trip.originScene = origin
	self:loadField("lane", { player = record, quiet = true, retain = true, deferALife = true })
	self:clearArrival(origin, dx, dy, true)
	p = self.player
	p.body:setPosition(px, py)
	p.body:setAngle(angle)
	p.body:setAngularVelocity(spin)
	p.body:setLinearVelocity(vx, vy)
	for k,v in pairs(flight) do p[k]=v end
	for i,w in ipairs(weaponState) do for k,v in pairs(w) do p.weapons[i][k]=v end end
	for k,v in pairs(control) do p.intent[k]=v end
	if p.intent.aimX then p.intent.aimX=p.intent.aimX+dx end
	if p.intent.aimY then p.intent.aimY=p.intent.aimY+dy end
	self.inputTranslation={x=dx,y=dy}
	self.camera.x, self.camera.y = camX + dx, camY + dy
	self.camera.backgroundX = (origin.camera.backgroundX or 0) - dx
	self.camera.backgroundY = (origin.camera.backgroundY or 0) - dy
	-- the sparks and exhaust in flight carry on too
	for _, fx in ipairs(effects or {}) do
		if fx.x then fx.x, fx.y = fx.x + dx, fx.y + dy; table.insert(self.effects, fx) end
	end
	if not moon then
		local speed = max(T.laneEntrySpeed, sqrt(vx * vx + vy * vy))
		p.runup = { speed = speed, x = px, y = py, h = h }
		p.launch = nil
	end
	self:updateALife(true)
	if label then self:toast(label, 3) end
	if not lane then events.emit("travel", from, to) end
end

-- Both ends of a lane are real maps, alive beside it as side scenes
-- (Game:retainField, Game:stageField): the one you left, kept behind the
-- mouth until it's well out of view, and the one you're heading for, built
-- a slice per frame as you come up on it and running from then on. Each
-- sits at an offset in the lane's coordinates (scene position + offset =
-- lane position) and is drawn there, so what you see ahead of you is the
-- destination itself. Out of the lane, only your ship and the camera move
-- over into it: nothing in it is rebuilt or respawned, and the lane goes
-- on behind you as a side scene of its own (self.trail) until it's out of
-- view.

-- Where the map at one end of the lane sits, in the lane's coordinates:
-- its centre straight on past the end by as far in as you'll arrive (a
-- site's pocket: its spawn point at the end of the lane). back: the map
-- you left, which is where it was when you entered.
function Game:laneEndCenter(back)
	local trip, lane = self.trip, self.lane
	if back and trip.origin then return trip.origin.x, trip.origin.y end
	local id = back and trip.from or trip.to
	local F = Fields[id]
	local s = back and -lane.half or lane.half
	local ex, ey = self:fromLane(s, 0)
	if trip.moon and not back then
		if not trip.destination then
			local gx, gy = Locations.position(id .. "/to_" .. trip.from, 0)
			local h = self:laneHeading(s)
			trip.destination = {x = ex + cos(h) * T.rampLead - gx,
				y = ey + sin(h) * T.rampLead - gy}
		end
		return trip.destination.x, trip.destination.y
	end
	-- (a lane that sets where in the map it comes out: a deadspace gate's
	-- way home, beside the planet's gate, src/deadspace.lua)
	if trip.land and not back then return ex - trip.land.x, ey - trip.land.y end
	local h = self:laneHeading(s) + (back and pi or 0)
	local d = (F and F.radius or 10000) - 1500
	-- (a deadspace lane comes out short of the map's edge, with room to
	-- stop before it, src/deadspace.lua)
	if trip.deep and not back then d = (F and F.radius or 10000) + T.deepStandOff end
	return ex + cos(h) * d, ey + sin(h) * d
end

-- The map at that end, if it's alive and ready to fly into, and its offset.
function Game:laneEndScene(back)
	local trip = self.trip
	if not trip then return end
	if back then
		if trip.originScene and not trip.originScene.released and trip.origin then
			return trip.originScene, trip.origin.x, trip.origin.y
		end
	else
		local d = trip.dest
		if d and d.scene and not d.scene.released then return d.scene, d.x, d.y end
	end
end

-- A lane's side scenes (src/side_maps.lua): the map behind the lane's
-- mouth and the one at its far end, the lane behind you once you're out of
-- it, and the lane built ahead of you before you're in it.
Sides.register("lane", function(self) return self.trip or self.trail or self.laneStage end, function(self, list)
	local trip = self.trip
	if trip then
		if trip.originScene and not trip.originScene.released and trip.origin then
			list[#list + 1] = { scene = trip.originScene, x = trip.origin.x, y = trip.origin.y, origin = true }
		end
		if trip.dest and trip.dest.scene and not trip.dest.scene.released then
			list[#list + 1] = { scene = trip.dest.scene, x = trip.dest.x, y = trip.dest.y, dest = true }
		end
	end
	local function farMap(preview, x, y)
		local far = preview.far
		if far and far.scene and not far.scene.released then
			list[#list+1] = {scene=far.scene, x=x+far.x, y=y+far.y}
		end
	end
	local t = self.trail
	if t then farMap(t,t.x,t.y) end
	if t and not t.scene.released then list[#list + 1] = { scene = t.scene, x = t.x, y = t.y, trail = true } end
	-- the lane built ahead of you, before you're in it
	local st = self.laneStage
	if st and st.scene and not st.scene.released then
		farMap(st,-st.trip.origin.x,-st.trip.origin.y)
		list[#list + 1] = { scene = st.scene, x = -st.trip.origin.x, y = -st.trip.origin.y, staged = true }
	end
end)

-- Every side scene alive beside this game, lanes and system space alike.
function Game:sideScenes() return Sides.of(self) end

-- Has a side scene woken this A-Life record? (The game you're in leaves it
-- to that scene.)
function Game:sideOwns(id) return Sides.owns(self, id) end

-- Translate a crossing ship into the neighbouring physics world.
function Game:trafficNeighbour(area, record)
	local root = self.sideScene and self.mainScene or self
	if not root then return end
	local sides = root:sideScenes()
	local x,y = 0,0
	if self ~= root then
		for _,side in ipairs(sides) do
			if side.scene == self then x,y = side.x,side.y; break end
		end
	end
	-- A planet's map with its system space built round it
	-- (T.mergedPlanetSpace) is the space's map too, and a ship crossing
	-- between the two in it stays in it: woken again where it is.
	if self.space and self.space.core and (self:holds(area) or area == "space_" .. self.fieldId) then
		return self, 0, 0
	end
	local function matches(scene)
		if scene ~= self and scene.space and scene.space.core and area == "space_" .. scene.fieldId then return true end
		return scene ~= self and scene:holds(area) and
			(not record or require("src.alife").laneDirection(scene,record)
			 or require("src.npc_cycler").here(scene,record))
	end
	if matches(root) then return root,x,y end
	for _,side in ipairs(sides) do
		if matches(side.scene) then return side.scene,x-side.x,y-side.y end
	end
end

-- How far the view reaches from the ship, at the widest it can be.
local function viewReach(game)
	local w, h = love.graphics.getDimensions()
	local zoom = min(game.camera.zoom or 1, T.minZoom)
	return sqrt(w * w + h * h) / (2 * max(zoom, 0.01))
end
function Game:viewReach() return viewReach(self) end

-- Each step: the side scenes move on with the clock; the far end's
-- A-Life traffic near where you'll come in is woken there ahead of you;
-- the map you left goes once you're well past it, and the lane behind you
-- once it's out of view.
-- (sample: the F8 trace's step sample, src/perfsnap.lua; each side map's
-- own sections go in it as side.<map>.<section>, its pre-waking as
-- side.<map>.prewake)
function Game:stepSides(dt, sample)
	local p = self.player
	local px, py
	if p and not p.dead and p.body and not p.body:isDestroyed() then px, py = p.body:getPosition()
	else px, py = self.camera.x, self.camera.y end
	local vx, vy = 0, 0
	if p and p.body and not p.body:isDestroyed() then vx, vy = p.body:getLinearVelocity() end
	local reach = viewReach(self)
	for _, side in ipairs(self:sideScenes()) do
		local scene = side.scene
		local fx, fy = px - side.x, py - side.y
		scene.focus = scene.focus or {}
		scene.focus.x, scene.focus.y, scene.focus.vx, scene.focus.vy = fx, fy, vx, vy
		scene.camera.x, scene.camera.y = fx, fy
		scene.camera.zoom = self.camera.zoom
		scene.mainScene = self
		local sub = sample and { start = love.timer.getTime() }
		scene:stepScene(dt, self.time, sub)
		local t0 = sample and love.timer.getTime()
		if self.universe.clock >= (scene.prewakeNext or 0) then
			scene.prewakeNext = self.universe.clock + 0.5
			self:prewakeScene(scene, fx, fy)
		end
		if sample then
			local d = sample.sides or {}
			sample.sides = d
			local key = tostring(scene.fieldId)
			for k, v in pairs(sub) do
				if type(v) == "number" and k ~= "start" and k ~= "last" and k ~= "alife_stage" then d[key .. "." .. k] = (d[key .. "." .. k] or 0) + v end
			end
			d[key .. ".prewake"] = (d[key .. ".prewake"] or 0) + (love.timer.getTime() - t0) * 1000
			d[key .. ".bodies"] = scene.world and scene.world:getBodyCount() or 0
			d[key .. ".contacts"] = scene.world and scene.world:getContactCount() or 0
		end
		-- far enough away to let go: past its edge by more than the view
		local r = scene.arenaRadius or 10000
		local away = sqrt(fx * fx + fy * fy)
		if side.origin and self.lane and p and p.laneEntered and away > r + T.mapOuter + reach + T.laneDropBehind then
			scene:releaseScene()
			self.trip.originScene = nil
			self.trip.returning = nil
		elseif side.trail then
			local s = self.trail
			local ex, ey = s.endX, s.endY
			local visible = ex and (fx - ex) ^ 2 + (fy - ey) ^ 2 <= (reach + T.laneDropBehind) ^ 2
			if not visible and s.far then
				local farReach = s.far.scene.arenaRadius + T.mapOuter + reach
				visible = (fx-s.far.x)^2 + (fy-s.far.y)^2 <= farReach^2
			end
			if visible then s.lastSeen = self.universe.clock end
			if not visible and (not s.to or self.universe.clock - s.lastSeen >= T.moonLaneMemory) then
				self:dropTrail()
			end
		end
	end
end

-- Wake the A-Life ships of the map ahead that are near where you'll come
-- in, in that map, so they're flying there already when you arrive.
function Game:prewakeScene(scene, fx, fy)
	local u, ALife, CT = self.universe, require("src.alife"), require("src.npc_cycler")
	local clock = u.clock
	scene.alifeOnline = scene.alifeOnline or {}
	scene:updateTrafficBodies(clock, fx, fy)
	for id, r in pairs(u.npcs or {}) do
		if not self.alifeOnline[id] and not self:sideOwns(id) and
			(r.area == scene.fieldId or ALife.laneDirection(scene, r)
			 or CT.sample(scene, r, clock) or CT.aboardSample(scene, r, clock)) then
			ALife.advance(r, clock, u, scene)
			local x, y
			-- (ships out in a system space on a cycler leg too: seen from
			-- aboard a passing hull, flying in to board it)
			local sample = ALife.laneSample(scene, r, clock)
				or CT.sample(scene, r, clock)
				-- (and ships riding a hull, docked at its station: seen from
				-- out in the space it's passing, not only once you're aboard)
				or CT.aboardSample(scene, r, clock)
			if sample then x, y = sample.x, sample.y
			elseif r.area == scene.fieldId and r.state ~= "dead" and r.state ~= "escaped" then
				x, y = ALife.point(r, clock)
			end
			if x and (x-fx)^2 + (y-fy)^2 < T.alifeNear^2 then ALife.wake(scene, r) end
		end
	end
	require('src.encounters').syncOnline(scene)
end

-- Each frame: build on the map at whichever end you're heading for, once
-- you're coming up on it.
function Game:updateStaging()
	local trip, lane, p = self.trip, self.lane, self.player
	if not trip or not lane or not p or p.dead then return end
	local ps = self:toLane(p.body:getPosition())
	local reach = viewReach(self) + T.laneStageAhead
	local function stage(back)
		local id = back and trip.from or trip.to
		if not Fields[id] then return end
		local slot = back and "returning" or "dest"
		local st = trip[slot]
		if not st then
			st = { stage = self:stageField(id), back = back }
			trip[slot] = st
		end
		if st.scene or st.failed then return end
		if Game.advanceStage(st.stage, T.laneStageBudget) then
			if st.stage.failed then st.failed = true return end
			local scene = st.stage.scene
			scene.time = self.time
			if back then
				-- the map you left, built again because you turned round
				local x, y = self:laneEndCenter(true)
				trip.origin = trip.origin or { x = x, y = y }
				trip.originScene = scene
				self:clearArrival(scene, trip.origin.x, trip.origin.y, true)
				st.scene = scene
			else
				st.scene = scene
				st.x, st.y = self:laneEndCenter(false)
				self:clearArrival(scene, st.x, st.y)
			end
		end
	end
	if lane.half - ps < reach then stage(false) end
	if trip.moon and p.laneEntered and not trip.originScene and ps + lane.half < reach then
		local vx, vy = p.body:getLinearVelocity()
		local _, _, ph = self:toLane(p.body:getPosition())
		if vx * cos(ph) + vy * sin(ph) < 0 then stage(true) end
	end
end

-- Finish building the map at that end now (you got there before it was
-- done). Returns whether it's ready.
function Game:finishStaging(back)
	local trip = self.trip
	if self:laneEndScene(back) then return true end
	local slot = back and "returning" or "dest"
	local st = trip[slot]
	if not st then
		st = { stage = self:stageField(back and trip.from or trip.to), back = back }
		trip[slot] = st
	end
	if st.failed then return false end
	if not st.scene then
		while not Game.advanceStage(st.stage, 1) do end
		if st.stage.failed then st.failed = true return false end
		local scene = st.stage.scene
		scene.time = self.time
		st.scene = scene
		if back then
			local x, y = self:laneEndCenter(true)
			trip.origin = trip.origin or { x = x, y = y }
			trip.originScene = scene
			self:clearArrival(scene, trip.origin.x, trip.origin.y, true)
		else
			st.x, st.y = self:laneEndCenter(false)
			self:clearArrival(scene, st.x, st.y)
		end
	end
	return self:laneEndScene(back) ~= nil
end

-- The maps at either end of a lane (scene at ox, oy from the lane; back:
-- the map you left, else the one ahead) are only drawn while you're in
-- the lane, not flown in, so any of their rock in reach of the lane would
-- be something you pass straight through. Their ring of rock past the
-- edge is cleared from all of the lane you can fly in (the lane's own
-- walls run on through it), on every kind of lane, a moon's too; and the
-- map ahead's own loose rock is cleared from the road for the first
-- stretch in, so you don't come out of the lane into it.
function Game:clearArrival(scene, ox, oy, back)
	-- (nor on a deadspace lane: it comes out short of the map ahead, and
	-- you have the room to stop before its rock)
	if self.trip.moon or self.trip.deep then return end
	local half = self.lane.half
	local ex, ey = self:fromLane(half, 0)
	ex, ey = ex - ox, ey - oy
	local h = self:laneHeading(half)
	local tx, ty = cos(h), sin(h)
	local W = T.laneWidth
	local reach = self:laneBoundary() + (self.lane.hazardDepth or 0) + 1000
	local lead = self.trip.moon and T.rampLead or T.laneRunup
	local function inRoad(e, x, y)
		if e.giant or e.miningId then return false end
		if e.outer then
			local s, n = self:toLane(x + ox, y + oy)
			if abs(n) > reach + e.radius then return false end
			if back then return s > -half - lead - 2000 end
			return s < half + 1000
		end
		if back then return false end
		local dx, dy = x - ex, y - ey
		return dx * tx + dy * ty < 3000 and abs(dy * tx - dx * ty) < W + e.radius
	end
	local keep = {}
	for _, e in ipairs(scene.sleepers or {}) do
		if not inRoad(e, e.body.x, e.body.y) then keep[#keep + 1] = e end
	end
	scene.sleepers = keep
	local gone = {}
	for _, e in ipairs(scene.entities) do
		if e.kind == "asteroid" and not e.removed and inRoad(e, e.body:getPosition()) then gone[#gone + 1] = e end
	end
	for _, e in ipairs(gone) do scene:remove(e) end
end

-- Out of the far end of the lane into the map that's been running there
-- (back: you turned round, into the one you left). Only your ship and
-- the camera cross over, exactly as they were.
function Game:arrive(back)
	local p, trip = self.player, self.trip
	if not p or p.dead or not trip then return end
	local to, from = trip.to, trip.from
	if back then to, from = from, to end
	if not Fields[to] then to = Fields.start end
	local scene, ox, oy = self:laneEndScene(back)
	if not scene then
		self:finishStaging(back)
		scene, ox, oy = self:laneEndScene(back)
	end
	if not scene then return self:arriveCut(back) end
	-- a scene the clock ran on without (debug time skips, tests): bring
	-- its saved objects up to now first
	if (scene.lastClock or self.universe.clock) < self.universe.clock - 1 then scene:syncAreaMotion() end
	local px, py = p.body:getPosition()
	local vx, vy = p.body:getLinearVelocity()
	local at = { x = px - ox, y = py - oy, angle = p.body:getAngle(), vx = vx, vy = vy }
	local spin = p.body:getAngularVelocity()
	local carry = self:carryFlight(p)
	local ship = Ship.record(p)
	local camX, camY = self.camera.x, self.camera.y
	local effects = self.effects
	-- the far end's other scene goes; the lane carries on behind you
	local other = back and trip.dest and trip.dest.scene or not back and trip.originScene
	local far
	if other and other ~= scene and not other.released then
		if trip.moon then
			local x,y = self:laneEndCenter(not back)
			far = {scene=other,x=x,y=y}
		else other:releaseScene() end
	end
	if trip.returning and trip.returning.scene ~= scene and trip.returning.scene ~= other and trip.returning.scene then trip.returning.scene:releaseScene() end
	self:dropTrail()
	local ex, ey = self:fromLane(back and -self.lane.half or self.lane.half, 0)
	local laneScene = self:retainField({ lane = true })
	local moon = trip.moon
	if moon then laneScene.trip.bearing = trip.bearing or self:laneHeading(self.lane.half) end
	self:loadField(to, { player = ship, at = at, prepared = scene, retain = true, deferALife = true })
	p = self.player
	p.body:setAngularVelocity(spin)
	self:restoreFlight(p, carry, -ox, -oy)
	p.driverCooldown = T.driverCooldown
	if not moon then p.laneFade = 1 end

	self.inputTranslation = { x = -ox, y = -oy }
	self.camera.x, self.camera.y = camX - ox, camY - oy
	self.camera.backgroundX = (self.camera.backgroundX or 0) + ox
	self.camera.backgroundY = (self.camera.backgroundY or 0) + oy
	for _, fx in ipairs(effects or {}) do
		if fx.x then fx.x, fx.y = fx.x - ox, fx.y - oy; table.insert(self.effects, fx) end
	end
	-- the lane, behind you now: its own coordinates, less the offset
	self.trail = { scene = laneScene, x = -ox, y = -oy, endX = ex, endY = ey,
		far = far, to = moon and from, lastSeen = self.universe.clock }
	self:updateALife(true)
end

-- No map could be built at that end: the old way, a cut to it, behind the
-- glow.
function Game:arriveCut(back)
	local p, trip = self.player, self.trip
	local to, from = trip.to, trip.from
	if back then to, from = from, to end
	if not Fields[to] then to = Fields.start end
	local exit = self:laneExit(back)
	local at = { driver = from, exit = exit }
	local F = Fields[to]
	if F.instance and F.spawn then
		local a = exit.angle
		local sp = min(sqrt(exit.vx ^ 2 + exit.vy ^ 2), T.siteArriveSpeed)
		at = { x = F.spawn[1], y = F.spawn[2], angle = a, vx = cos(a) * sp, vy = sin(a) * sp }
	end
	self:loadField(to, { player = Ship.record(p), at = at })
	self.flash = { t = 0, life = T.laneCoverOut, peak = 1 }
end

-- What a ship carries across a handoff besides its record: its throttle
-- and burn state, its weapons' timing and its controls.
function Game:carryFlight(p)
	local c = { control = {}, weapons = {}, flight = {} }
	for k, v in pairs(p.intent) do c.control[k] = v end
	for i, w in ipairs(p.weapons) do
		c.weapons[i] = { aim = w.aim, cooldown = w.cooldown, ammo = w.ammo, firing = w.firing, barrel = w.barrel }
	end
	for _, k in ipairs({ "power", "spool", "mainBurn", "retroBurn", "sideBurn", "turnBurn", "foreBurn", "afterburn", "burnerLocked" }) do c.flight[k] = p[k] end
	return c
end

function Game:restoreFlight(p, c, dx, dy)
	for k, v in pairs(c.flight) do p[k] = v end
	for i, w in ipairs(c.weapons) do
		if p.weapons[i] then for k, v in pairs(w) do p.weapons[i][k] = v end end
	end
	for k, v in pairs(c.control) do p.intent[k] = v end
	if p.intent.aimX then p.intent.aimX = p.intent.aimX + dx end
	if p.intent.aimY then p.intent.aimY = p.intent.aimY + dy end
end

-- How you come out of the lane when it has to cut: pointing and moving
-- exactly as you were, in from the destination map's edge on the lane's
-- line (Game:placeAtDriver), or back off a moon trip where you were
-- relative to the planet you left.
function Game:laneExit(back)
	local p = self.player
	local vx, vy = p.body:getLinearVelocity()
	local exit = { angle = p.body:getAngle(), vx = vx, vy = vy, spin = p.body:getAngularVelocity(), moon = self.trip and self.trip.moon }
	if self.lane and self.trip then
		local px, py = p.body:getPosition()
		local cx, cy = self:laneEndCenter(back)
		exit.ox, exit.oy = px - cx, py - cy
		exit.free, exit.continuous = true, true
	end
	return exit
end

-- Out of this planet's driver heading inward, at the driver's exit speed,
-- or, off the highway (exit = { angle, vx, vy }), in from the map's edge
-- on course for the planet.
function Game:placeAtDriver(p, exit)
	local g = self:findDriver()
	-- off the highway needs no driver (moons have none)
	if not g and not exit then return false end
	if exit then
		-- off the highway: not at the driver, but in from the edge of the
		-- map on whichever side lines your course up on the planet, so
		-- you arrive flying the way you were, straight at it
		local d = self.arenaRadius - 1500
		local x, y = exit.ox, exit.oy
		if not x then
			local sp = sqrt(exit.vx ^ 2 + exit.vy ^ 2)
			local dx, dy = exit.vx / max(sp, 1), exit.vy / max(sp, 1)
			if sp < 50 then dx, dy = cos(exit.angle), sin(exit.angle) end
			x, y = -dx * d, -dy * d
		end
		local r = sqrt(x * x + y * y)
		local lim = self.arenaRadius - 200
		if r > lim and not exit.free then x, y = x / r * lim, y / r * lim end
		p.body:setPosition(x, y)
		p.body:setAngle(exit.angle)
		p.body:setLinearVelocity(exit.vx, exit.vy)
		p.body:setAngularVelocity(exit.spin or 0)
		local sp = sqrt(exit.vx ^ 2 + exit.vy ^ 2)
		local fx, fy = cos(exit.angle), sin(exit.angle)
		if sp > 50 then fx, fy = exit.vx / sp, exit.vy / sp end
		-- a station can't be swept, so slide the run sideways off one
		for _ = 1, (exit.continuous and 0 or 4) do
			local hit
			for _, e in ipairs(self.entities) do
				if e.kind == "station" then
					local sx, sy = e.body:getPosition()
					local dx, dy = sx - x, sy - y
					local along, across = dx * fx + dy * fy, dx * fy - dy * fx
					local need = (e.radius or 1000) + 900
					if along > 0 and along < 14000 and math.abs(across) < need then
						hit = (across >= 0 and -1 or 1) * (need - math.abs(across) + 200)
						break
					end
				end
			end
			if not hit then break end
			x, y = x + fy * hit, y - fx * hit
		end
		p.body:setPosition(x, y)
		-- the lane's glow and streaks fade off you instead of blinking out
		if not exit.moon then p.laneFade = 1 end
	else
		local gx, gy = self:driverBreech(g)
		local ix, iy = -cos(g.angle), -sin(g.angle)
		local a = math.atan2(iy, ix)
		p.body:setPosition(gx + ix * (T.driverRadius + 300), gy + iy * (T.driverRadius + 300))
		p.body:setAngle(a)
		p.body:setLinearVelocity(ix * T.laneEntrySpeed, iy * T.laneEntrySpeed)
	end
	p.driverCooldown = T.driverCooldown
	self.camera.x, self.camera.y = p.body:getPosition()
	return true
end


end
