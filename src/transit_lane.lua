--[[
	The transit lane: its shape and frame (toLane, fromLane), the flow that
	carries ships down it, its traffic and hazards, and cruising along it.
	The trip that loads a lane and hands you off at its end is in
	src/transit.lua.

	Added to Game by src/game.lua: require("src.transit_lane")(Game).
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
local laneXYFor   -- (defined with laneXY below)

local Sides = require("src.side_maps")

return function(Game)

-- The transit lane -----------------------------------------------------------

-- The lane is a slight S: two arcs of radius lane.R meeting at the
-- origin, heading +x there. The near half (s < 0) is a circle round
-- (0, R) and the far half (s > 0) one round (0, -R), so it bends one way
-- and then back, and leaves heading the same way it came in. In lane
-- coordinates s is the distance along it and n the offset from its median
-- (negative: the outbound side). Holding a straight line drifts you
-- across it.
--
-- The whole thing is then turned by lane.rot so both ends lie along the
-- real bearing between the planets (the way the driver fired you, and
-- the way you come in at the other end). toLane's phi is the world
-- direction of the lane at that point.
function Game:toLane(x, y)
	local R, r = self.lane.R, self.lane.rot or 0
	local c, s = cos(-r), sin(-r)
	x, y = x * c - y * s, x * s + y * c
	if x < 0 then
		local dx, dy = x, y - R
		local phi = math.atan2(dx, -dy)
		return phi * R, R - sqrt(dx * dx + dy * dy), phi + r
	end
	local dx, dy = x, y + R
	local psi = math.atan2(dx, dy)
	return psi * R, sqrt(dx * dx + dy * dy) - R, -psi + r
end

-- A lane's point at (s, n) for a lane of arc radius R turned by r, in its
-- own coordinates (Game:fromLane for the lane you're on; src/moons.lua
-- uses it to draw a moon's highway out past a planet map's edge).
local function laneXY(R, r, s, n)
	local phi = s / R
	local x, y
	if s < 0 then
		x, y = sin(phi) * (R - n), R - cos(phi) * (R - n)
	else
		x, y = sin(phi) * (R + n), -R + cos(phi) * (R + n)
	end
	local c, si = cos(r), sin(r)
	return x * c - y * si, x * si + y * c
end
Game.laneXY = laneXY
function laneXYFor(lane, s, n) return laneXY(lane.R, lane.rot or 0, s, n) end
Game.laneXYFor = laneXYFor   -- (src/transit.lua reads lane points through it)

function Game:fromLane(s, n)
	return laneXY(self.lane.R, self.lane.rot or 0, s, n)
end

-- The arc radius and turn of a lane `length` long leaving along bearing.
-- A moon's highway keeps its gentle S; a driver's lane runs dead straight
-- along the line it fired you on (an arc this big is a line), so flying
-- straight on keeps you on the road.
function Game.laneShape(length, bearing, moon)
	local Rc = moon and max(T.laneArc, length * 0.9) or 1e9
	return Rc, bearing + length / 2 / Rc
end

-- The lane's world direction at distance s along it.
function Game:laneHeading(s)
	return -math.abs(s) / self.lane.R + (self.lane.rot or 0)
end

-- The lane's current at offset n: outbound below the median, oncoming
-- above it, easing through zero across the median.
function Game:laneFlow(n)
	return T.laneFlow * max(-1, min(1, -n / T.laneMedian)) * self:laneStrength(n)
end

-- How much of the lane there is at offset n: full inside it, fading out
-- over T.laneRamp past its edge (the buff and the current alike).
function Game:laneStrength(n)
	local out = abs(n) - T.laneWidth
	if out <= 0 then return 1 end
	if T.laneRamp <= 0 then return 0 end
	return max(0, 1 - out / T.laneRamp)
end

function Game:buildLane()
	if not self.trip then
		-- reached from the debug panel: a lane from Earth to Mars
		local au = Fields.distance("earth", "mars", self.universe.clock)
		self.trip = { from = "earth", to = "mars", au = au, length = Fields.laneLength(au) }
	end
	self.lane = { half = self.trip.length / 2, R = Game.laneShape(self.trip.length, 0, self.trip.moon), rot = self.trip.rot or 0 }
	self.arenaRadius = 1e7
	self:populateLane()
end

-- Everything on the road, laid out once when you enter and left alone
-- until you leave: no pop-in, nothing invented as you go. A fresh layout
-- every trip (the planets have moved since the last one). Rocks drifting across the road and walls of rock either side. The first and
-- last few thousand px stay clear for the drivers.
function Game:populateLane()
	local lane, trip = self.lane, self.trip
	-- (a gate's lane is open space: nothing laid out on it)
	if trip.gate then return end
	local rng = love.math.newRandomGenerator(random(1, 2147483646))
	local W = T.laneWidth
	local s1, s2 = -lane.half + 3000, lane.half - 3000
	local span = max(0, s2 - s1)
	-- off the road, the field reaches back past the mouth over the run-in
	-- from the map's edge, so the space you cross into the lane isn't bare
	-- (but not inside the map you left, which is there itself)
	local lead = trip.moon and T.rampLead or T.laneRunup
	local o1 = -lane.half - lead - 2000
	local ospan = max(0, s2 - o1)
	local O = trip.origin
	local OR = O and Fields[trip.from] and (Fields[trip.from].radius or 10000) + 600
	-- nor inside the map ahead: that's there itself, built ahead of you.
	-- Its ring of rock past the edge is, too, but that map is only drawn
	-- while you're in the lane, not flown in, so its rock would be
	-- something you pass straight through: the lane's own walls carry on
	-- through the ring instead, and the ring is cleared from the lane's
	-- width (Game:clearArrival)
	local dest = Fields[trip.to]
	local DX, DY, DR
	if dest and not dest.transit then
		DX, DY = self:laneEndCenter(false)
		DR = (dest.radius or 10000) + 600
	end
	-- what's on the road: the mix where you're headed
	local mix = dest and dest.mix
	-- Keeping rocks apart: a grid of what's been placed, so each check
	-- looks at a few neighbours (Game:isClear walks every entity, and a
	-- lane lays out tens of thousands of rocks).
	local CELL = 800
	local grid = {}
	local function key(cx, cy) return cx * 65536 + cy end
	local function at(s, n, r)
		local x, y = self:fromLane(s, n)
		if OR and (x - O.x) ^ 2 + (y - O.y) ^ 2 < (OR + r) ^ 2 then return end
		if DR and (x - DX) ^ 2 + (y - DY) ^ 2 < (DR + r) ^ 2 then return end
		local cx, cy = floor(x / CELL), floor(y / CELL)
		for i = cx - 1, cx + 1 do
			for j = cy - 1, cy + 1 do
				for _, q in ipairs(grid[key(i, j)] or {}) do
					if (q[1] - x) ^ 2 + (q[2] - y) ^ 2 < (q[3] + r) ^ 2 then return end
				end
			end
		end
		local k = key(cx, cy)
		grid[k] = grid[k] or {}
		table.insert(grid[k], { x, y, r })
		return x, y
	end
	-- on the road
	for _ = 1, floor(span / 10000 * T.laneRocks) do
		local s, n = s1 + rng:random() * span, (rng:random() * 2 - 1) * W * 0.9
		local cluster = rng:random() < 0.25 and 3 or 1
		-- Only a mass-driver road has cross traffic from the rock field.
		local across = not trip.moon and (n > 0 and -1 or 1) * (120 + rng:random() * 200)
		n = (n > 0 and 1 or -1) * (W + rng:random() * T.laneRamp)
		for k = 1, cluster do
			local r = 25 + rng:random() ^ 2 * (k == 1 and 140 or 50)
			local x, y = at(s + (k - 1) * 260, n + (rng:random() - 0.5) * 400, r + 60)
			if x then
				local e = self:spawnAsteroid(x, y, r, self:pickDebris(mix), nil, true)
				e.lane = "rock"
				if across then
					local _, _, phi = self:toLane(x, y)
					e.drift = { -sin(phi) * across, cos(phi) * across }
				end
			end
		end
	end
	-- off the road, either side
	for _ = 1, floor(ospan / 10000 * T.laneOffroad) do
		local side = rng:random() < 0.5 and -1 or 1
		local s, n = o1 + rng:random() * ospan, side * (W + 200 + rng:random() * (T.laneRamp + 2000))
		local r = 30 + rng:random() ^ 2 * 160
		local x, y = at(s, n, r + 40)
		if x then
			local e = self:spawnAsteroid(x, y, r, self:pickDebris(mix), nil, true)
			e.lane = "offroad"
		end
	end
	-- A denser debris belt continues beyond the soft edge. Lay it out with
	-- the rest of the trip; it must not pop into view as the player wanders.
	if span>0 and T.laneOffroad>0 then
		local edge=self:laneBoundary()
		local depth=self:moonHazardDepth()
		lane.hazardDepth=depth
		local bands=math.max(1,math.ceil((depth+500)/6500))
		for _,side in ipairs({-1,1}) do
			for band=1,bands do
				for _=1,math.max(1,floor(ospan/10000*T.laneOffroad*2)) do
					local s=o1+rng:random()*ospan
					local n=side*(edge-500+((band-1)+rng:random())/bands*(depth+500))
					local r=30+rng:random()^2*160
					local x,y=at(s,n,r+40)
					if x then
						local e=self:spawnAsteroid(x,y,r,self:pickDebris(mix),nil,true)
						e.lane="hazard"
					end
				end
			end
		end
	end
end

-- Several screens of continuous debris beyond the region where braking
-- ramps up. Keep the field density when widening it and avoid lane-coordinate
-- inversion at the inside of the arc.
function Game:moonHazardDepth()
 local w,h=love.graphics.getDimensions()
 local zoom=T.minZoom
 local view=math.sqrt(w*w+h*h)/math.max(.01,zoom)
 return math.min(math.max(T.laneHazardDepth,T.edgeSoft+view*2),
  self.lane.R-self:laneBoundary()-1000)
end

-- How fast the shot off a driver carries you at distance s along the
-- lane: launched at the driver's speed (T.driverExitSpeed), slowing at a steady rate so it's
-- down to T.laneEntrySpeed (about a ship's own pace) at the far end, then
-- nothing: you're flying yourself. A steady slowing takes 2L/v to cover
-- the lane.
function Game:shotLaunch()
	if self.trip and self.trip.deep then return self.trip.shot end
	if self.trip and self.trip.gate then return T.gateExitSpeed end
	return T.driverExitSpeed
end
function Game:shotSpeed(s)
	local lane = self.lane
	if self.trip and self.trip.deep then
		return require("src.deadspace").laneSpeed(s + lane.half, 2 * lane.half, self.trip.shot, true)
	end
	local v0, v1 = self:shotLaunch(), T.laneEntrySpeed
	local u = max(0, min(1, (s + lane.half) / (2 * lane.half)))
	if u >= 1 then return 0 end
	return sqrt(v0 * v0 * (1 - u) + v1 * v1 * u)
end

-- Box2D moves no body more than 2 m a step (15,360 px/s here), and a
-- deadspace lane carries you far faster: the rest of the way is made up by
-- hand, along the velocity the body has been given.
function Game:carryFast(e, dt)
	local b = e.body
	local vx, vy = b:getLinearVelocity()
	local v = sqrt(vx * vx + vy * vy)
	local cap = 2 * love.physics.getMeter() / dt
	-- (how fast it's really going, for whatever shows it)
	e.carrySpeed = v > cap and v or nil
	if v <= cap then return end
	local x, y = b:getPosition()
	local k = (1 - cap / v) * dt
	b:setPosition(x + vx * k, y + vy * k)
end

function Game:laneBoundary()
 return T.laneWidth+T.laneRamp+2500
end

function Game:updateLane(dt)
	local lane, p = self.lane, self.player
	if not lane then return end
	local W = T.laneWidth
	for _, e in ipairs(self.entities) do
		local b = e.body
		-- (rock is left alone in a lane: it's most of what's there, tens of
		-- thousands of pieces, and none of what follows applies to it)
		if not e.removed and e.kind ~= "asteroid" and b:getType() == "dynamic" then
			local x, y = b:getPosition()
			local s, n, phi = self:toLane(x, y)
			local tx, ty = cos(phi), sin(phi)
			local m = b:getMass()
			if e.kind == "ship" then
				-- in the lane: the buff (thrust up, drag down)
				local k = self:laneStrength(n)
				-- (not on a moon trip: just your own ship in open space)
				e.laneBuff = k > 0 and not (self.trip and self.trip.moon) and k or nil
				if e == p then
					-- A driver's lane: you're the shot. Your speed along the
					-- road is the shot's, losing pace at a steady rate from
					-- the launch to your own ship's speed at the far end
					-- (Game:shotSpeed); your engine only steers you across
					-- it. Your drag is measured against the shot, so steering
					-- feels like ordinary flight. A moon trip is just your
					-- own ship in open space.
					local flow = 0
					if not (self.trip and self.trip.moon) then
						e.laneBuff = 1
						local c = self:shotSpeed(s)
						if c > 0 then
							-- The shot is the least you're doing, never the
							-- most: your drag is measured against the shot
							-- less your own top speed, so at full throttle you
							-- do the shot's speed, and on the afterburner more.
							-- (Near the end that frame is still: it's just you.)
							e.ownTop = e.ownTop or Ship.performance(e).topSpeed
							flow = max(0, c - e.ownTop)
							local vx, vy = b:getLinearVelocity()
							local va = vx * tx + vy * ty
							-- (A deadspace lane holds you to its pace both ways
							-- until it lets you go: your own drag would have you
							-- running ahead of it and off its end too fast.)
							if p.deepRide then flow = c end
							if va < c or p.deepRide then b:setLinearVelocity(vx + tx * (c - va), vy + ty * (c - va)) end
							self:carryFast(e, dt)
						end
					end
					e.laneFrame = true
					if flow ~= 0 then e.flowX, e.flowY = tx * flow, ty * flow else e.flowX, e.flowY = nil, nil end
					-- (past the lane's say on a deadspace lane: you're on your own)
					if p.deepRide and self:shotSpeed(s) <= 0 then p.deepRide = nil end
				elseif e.deepShot then
					-- a ship a deadspace gate fired, flying the lane the way the
					-- lane carries you, on its own line (src/deadspace.lua)
					local v = require("src.deadspace").laneSpeed(s + lane.half, 2 * lane.half, self.trip.shot)
					local want = e.deepLine or 0
					local side = (want - n) * 2
					b:setLinearVelocity(tx * v - ty * side, ty * v + tx * side)
					b:setAngle(phi)
					b:setAngularVelocity(0)
					self:carryFast(e, dt)
				elseif e.cruise and not (self.trip and self.trip.moon) then
					-- traffic rides the lane the same way, its own direction
					local flow = T.laneFlow * (e.cruiseDir or 1) * k
					e.laneFrame = true
					if flow ~= 0 then e.flowX, e.flowY = tx * flow, ty * flow else e.flowX, e.flowY = nil, nil end
				end
			end
			-- Shared soft lateral edge, including moon trips. Debris beyond
			-- it stays in place instead of being herded back into the road.
			-- (you, in a driver's lane: only past the far side of the
			-- walls, so the rock is all that's in your way, never an
			-- edge pinning you against it)
			local edge = self:laneBoundary()
			if e == p and not (self.trip and self.trip.moon) then edge = edge + (lane.hazardDepth or 0) + 1000 end
			local over = abs(n) - edge
			local moonDebris=e.kind=="asteroid"
			if over > 0 and not moonDebris then
				local sign=n>0 and 1 or -1
				local nx,ny=-sin(phi)*sign,cos(phi)*sign
				local vx,vy=b:getLinearVelocity()
				local force=softBoundary(over,vx*nx+vy*ny,m)
				b:applyForce(nx*force,ny*force)
			end
			if s < -lane.half and e ~= p and e.kind == "ship" and not (self.trip and self.trip.moon) then b:applyForce(tx * (-lane.half - s) * m * 6, ty * (-lane.half - s) * m * 6) end
		end
	end
	if not p or p.dead then return end
	local ps, pn, ph = self:toLane(p.body:getPosition())
	local R = p.runup
	if R then
		-- the run-up: held on the line into the mouth, braking from the
		-- driver's speed to the lane's
		local tx, ty = cos(R.h), sin(R.h)
		local x, y = p.body:getPosition()
		local u = max(0, min(1, ((x - R.x) * tx + (y - R.y) * ty) / T.laneRunup))
		-- easing off only a little: you hit the lane still carrying most of
		-- the driver's kick
		local keep = self:shotLaunch()
		local sp = R.speed + (keep - R.speed) * u * u
		local it = p.intent
		it.thrust, it.strafe, it.boost = 0, 0, false
		it.firePrimary, it.fireSecondary, it.fireTertiary = false, false, false
		p.body:setLinearVelocity(tx * sp, ty * sp)
		p.body:setAngle(R.h)
		p.body:setAngularVelocity(0)
		if u >= 1 then
			p.runup = nil
			self:toast("ON THE HIGHWAY", 1.5)
		end
		return
	end
	if ps > -lane.half then p.laneEntered = true end
	if self.trip.moon then
		local back = ps < 0
		local cx, cy = self:laneEndCenter(back)
		local x, y = p.body:getPosition()
		local vx, vy = p.body:getLinearVelocity()
		local dx, dy = x - cx, y - cy
		local radius = Fields[back and self.trip.from or self.trip.to].radius
		if dx*dx + dy*dy < radius^2 and dx*vx + dy*vy < 0 then
			self.pendingArrive = back and "back" or true
		end
		return
	end
	if ps > lane.half - 400 and not p.launch then self.pendingArrive = true end

end

-- Traffic flies its own side of the lane at its own speed, nose along
-- the lane: thrusting (and side-jetting) to match the velocity it wants.
function Game:cruise(e, dt)
	local x, y = e.body:getPosition()
	local along, n, phi = self:toLane(x, y)
	local dir = e.cruiseDir or (self:laneFlow(n) >= 0 and 1 or -1)
	local tx, ty = cos(phi) * dir, sin(phi) * dir
	local want = T.laneFlow * (e.cruiseSpeed or 1)
	local remaining = max(0, self.lane.half - along * dir)
	if self.trip.moon and e.npcCruise then
		local brake = require("src.local_navigation").brakeAccel(e)
		want = min(want, sqrt(e.npcCruise ^ 2 + 2 * brake * remaining))
	end
	local across = e.cruiseOffset and (e.cruiseOffset - n) * 0.4 or 0
	local wvx, wvy = tx * want - sin(phi) * across, ty * want + cos(phi) * across
	-- Retaliation still runs for the same trader while it flies its lane.
	if e.def then AI.think(self, e, dt or 1 / 120) end
	AI.navigate(self,e,wvx,wvy,sqrt(wvx*wvx+wvy*wvy),0,0,remaining)
	if not e.aggressor and not e.aiFightTarget then
		e.intent.aimX, e.intent.aimY = e.routeAimX or x + tx * 1000, e.routeAimY or y + ty * 1000
	end
end


end
