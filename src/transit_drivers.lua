--[[
	Mass drivers: the gates at a map's edge that hold a ship in the breech,
	aim and fire it down a lane, and the coast after the shot. The lane
	itself and the trip it starts are in src/transit.lua and
	src/transit_lane.lua.

	Added to Game by src/game.lua: require("src.transit_drivers")(Game).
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

-- Gates ------------------------------------------------------------------------

-- The breech: where you're held. The body sits at the gun's middle, the
-- axis it turns on, half a barrel up from the breech.
local function breech(g)
	local gx, gy = g.body:getPosition()
	local h = (g.barrel or T.driverBarrel) / 2
	return gx - cos(g.angle) * h, gy - sin(g.angle) * h
end
function Game:driverBreech(g) return breech(g) end

-- A point in a driver's frame: lx along the barrel (the breech at 0, the
-- approach behind it negative), ly across it.
local function driverLocal(g, x, y)
	local gx, gy = breech(g)
	local dx, dy = cos(g.angle), sin(g.angle)
	local rx, ry = x - gx, y - gy
	return rx * dx + ry * dy, -rx * dy + ry * dx
end
function Game:driverLocal(g, x, y) return driverLocal(g, x, y) end

function Game:findDriver()
	for _, g in ipairs(self.entities) do
		if g.kind == "driver" and not g.gate then return g end
	end
end

-- A gate's approach zone (a gate can set its own).
local function zone(g) return g.zone or T.driverZone, g.zoneWidth or T.driverZoneWidth end

-- Go through a warning gate after all (src/ui/gate_warning.lua), or fire
-- from a planet's gate at the deadspace site picked off its list
-- (src/ui/gate_list.lua).
function Game:engageGate(site)
	local menu, p = self.driverMenu, self.player
	if not (menu and (menu.warning or menu.deep and site)) or not p or p.dead then return false end
	local g = menu.driver
	self.driverMenu = nil
	p.launch = { driver = g, to = site or g.gate.to, gate = true, t = 0 };p.driverProtected = true
	g.driverShip = p
	self:toast("GATE LOCK", 1.2)
	return true
end

-- Back out of the targeting window: you drift free of the ring.
function Game:closeDriverMenu()
	local p = self.player
	local g = self.driverMenu and self.driverMenu.driver
	self.driverMenu = nil
	if p then
	 p.driverCooldown=T.driverCooldown;p.driverProtected=nil
	 if g and g.driverShip==p then g.driverShip=nil end
	end
end

-- Catch the player in the driver's ring and hold them at the breech while
-- the targeting window is up; then run the launch: line up on the rail
-- and fire outward. p.launch = { driver, to, t } while it runs.
-- How far along the ray from (x, y) heading (dx, dy) to the first
-- planet, station or structure it would hit (math.huge if none).
function Game:solidAhead(x, y, dx, dy)
	local best = math.huge
	for _, e in ipairs(self.entities) do
		if (e.kind == "planet" and not e.gas) or e.kind == "station" or e.kind == "structure" or (e.kind == "asteroid" and e.giant) then
			local ex, ey = e.body:getPosition()
			local r = e.radius or 500
			local rx, ry = ex - x, ey - y
			local along = rx * dx + ry * dy
			if along > 0 then
				local off2 = rx * rx + ry * ry - along * along
				if off2 < r * r then best = min(best, along - sqrt(r * r - off2)) end
			end
		end
	end
	return best
end

-- Which way the barrel should point: at the destination while a launch
-- is on, otherwise straight out from the planet.
local function barrelTarget(game, g, p)
	local L = p and p.launch
	-- (an acceleration gate is pre-aimed; a planet's gate to deadspace
	-- swings to the complex it's firing at, src/deadspace.lua)
	if g.gate then return g.gate.deep and require("src.deadspace").aim(game, g, p) or g.angle end
	if L and L.driver == g then
		local clock = game.universe and game.universe.clock or 0
		local ax, ay = Fields.orbitPos(game.fieldId, clock)
		local bx, by = Fields.orbitPos(L.to, clock)
		return math.atan2(by - ay, bx - ax)
	end
	if g.orbit then return g.orbit.angle end
	return g.angle
end

-- Swing every driver's barrel toward where it should point, at
-- T.driverSlew rad/s. Returns how far the player's launch driver still has
-- to turn.
function Game:aimDrivers(dt)
	local p = self.player
	for _, g in ipairs(self.entities) do
		if g.kind == "driver" then
			if g.driverShip and (g.driverShip.dead or g.driverShip.removed) then g.driverShip=nil end
			local want = barrelTarget(self, g, g.driverShip or p)
			local diff = (want - g.angle + pi) % (2 * pi) - pi
			local step = T.driverSlew * dt
			g.angle = g.angle + max(-step, min(step, diff))
			g.aimLeft = math.abs(diff) - math.min(math.abs(diff), step)
		end
	end
end

function Game:requestDriver(p,g,to)
 if g.driverShip and g.driverShip~=p then return false end
 if p.driverCooldown and p.driverCooldown>0 then return false end
 local lx,ly=driverLocal(g,p.body:getPosition())
 local zl,zw=zone(g)
 if lx>=150 or lx<=-zl or math.abs(ly)>=zw then return false end
 g.driverShip=p;p.driverProtected=true
 p.driverTractor={driver=g,to=to,t=0}
 return true
end

function Game:updateDriverLaunch(p,dt)
	local L = p.launch
	local menu = p==self.player and self.driverMenu
	if L or menu then
		local g = (L or menu).driver
		local gx, gy = breech(g)
		local x, y = p.body:getPosition()
		local dx, dy = cos(g.angle), sin(g.angle)
		p.intent.thrust, p.intent.strafe, p.intent.boost = 0, 0, false
		p.intent.firePrimary, p.intent.fireSecondary, p.intent.fireTertiary = false, false, false
		local a = p.body:getAngle()
		local diff = (g.angle - a + pi) % (2 * pi) - pi
		p.body:setAngle(a + diff * min(1, dt * 4))
		p.body:setAngularVelocity(0)
		if menu or L.t < T.driverAlign or (g.aimLeft or 0) > 0.002 then
			-- the clock waits for the barrel to come round
			if L and (g.aimLeft or 0) <= 0.002 then L.t = L.t + dt end
			-- held in the breech, riding along as the gun travels and turns
			local gvx, gvy = g.body:getLinearVelocity()
			if L and (x - gx) ^ 2 + (y - gy) ^ 2 < 300 ^ 2 then
				p.body:setPosition(gx, gy)
				p.body:setLinearVelocity(gvx, gvy)
			else
				p.body:setLinearVelocity(gvx + (gx - x) * 3, gvy + (gy - y) * 3)
			end
		else
			L.t = L.t + dt
			-- once it fires, the ship passes through whatever's in the way
			-- (the bearing can point back across the map)
			if not L.ghost then
				L.ghost = true
				p.coasting=true
				for _, f in ipairs(p.body:getFixtures()) do f:setSensor(true) end
			end
			local ft = L.t - T.driverAlign
			-- (an acceleration gate is a much gentler shot than a driver; a
			-- deadspace gate's carries you across the system, src/deadspace.lua)
			local D = g.gate and require("src.deadspace")
			local deep = D and D.isDeep(self, g)
			if deep and not L.shot then
				-- the shot it gives: as fast as the crossing needs, from the
				-- breech along the barrel
				local bx, by = breech(g)
				L.shot = D.shot(self.fieldId, bx, by, dx, dy, self.universe.clock)
				-- (who was with you as it fired: they're fired after you)
				if p==self.player then self.deepHires = D.hiresAtGate(self) end
			end
			local v0 = deep and L.shot.v or g.gate and T.gateExitSpeed or T.driverExitSpeed
			local v1 = g.gate and T.gateCoastSpeed or T.driverCoastSpeed
			local s
			if ft < T.driverFire then
				-- down the barrel, harder and harder, engine lit
				local u = ft / T.driverFire
				s = v0 * u * u
				if p==self.player then self:shake(0.08 * u) end
			elseif deep then
				-- out over the system at the shot's speed, for as long as
				-- the crossing takes, then the flash into the lane, which
				-- picks up at that speed. Moved along the line by hand:
				-- far faster than Box2D moves a body.
				local t = ft - T.driverFire
				s = L.shot.v
				L.speed = s
				L.from = L.from or { x = x, y = y }
				p.body:setPosition(L.from.x + dx * s * t, L.from.y + dy * s * t)
				if p==self.player and not L.kicked then
					L.kicked = true
					self:shake(0.6)
					self:spark(x, y, 30, { 0.7, 0.95, 1 })
				end
				if t >= L.shot.time then
					if p==self.player then
					 self.driverCut = true
					 self.deepShotSpeed = s
					 self.flash = { t = 0, life = 0.7, peak = 1 }
					 self.pendingGate = L.driver.gate; self.pendingGateTo = L.to
					else
					 p.launch=nil
					 p.deepFired=true;self.deepFired=true
					 if g.driverShip==p then g.driverShip=nil end
					end
				end
			else
				-- out of the muzzle and still climbing, the camera pulling
				-- wide so everything falls away behind you
				local u = min(1, (ft - T.driverFire) / T.driverCoast)
				s = v0 + (v1 - v0) * u
				-- the kick out of the muzzle
				if p==self.player and not L.kicked then
					L.kicked = true
					self:shake(0.6)
					self:spark(x, y, 30, { 0.7, 0.95, 1 })
				end
				-- the bearing can point back across the map: cut to the lane
				-- early rather than fly into the planet (or a station). A
				-- driver shot is a cut into the lane, hidden in the flash
				-- off the driver (the map isn't kept behind you: you're
				-- often over the planet when it fires).
				if u >= 1 or self:solidAhead(x, y, dx, dy) < s * 0.8 + 2000 then
					if p==self.player then
					 self.driverCut = true
					 -- a full white-out off the driver hides the cut
					 self.flash = { t = 0, life = 0.7, peak = 1 }
					 if L.gate then self.pendingGate = L.driver.gate; self.pendingGateTo = L.to else self.pendingFlight = L.to end
					else
					 p.launch=nil
					 -- (a deadspace gate: src/deadspace.lua takes it from here)
					 if g.gate then p.deepFired=true;self.deepFired=true else p.alifeDepart=true end
					 if g.driverShip==p then g.driverShip=nil end
					end
				end
			end
			p.body:setLinearVelocity(dx * s, dy * s)
			p.intent.thrust, p.intent.boost = 1, true
			p.mainBurn=1
		end
		return
	end
end

function Game:updateDrivers(dt)
	self:aimDrivers(dt)
	-- the player in a driver's beam, breech or targeting window holds up
	-- the NPCs queued for it (src/queue.lua)
	local pl = self.player
	local using = pl and not pl.dead and ((pl.driverTractor and pl.driverTractor.driver) or (pl.launch and pl.launch.driver) or (self.driverMenu and self.driverMenu.driver))
	if using and using.locationId then require("src.queue").hold(using.locationId, dt, self.universe.clock) end
	for _,e in ipairs(self.entities) do
	 if e.kind=="ship" and not e.dead and not e.removed then
	  if e~=self.player then e.driverCooldown=max(0,(e.driverCooldown or 0)-dt) end
	  if e.launch or e==self.player and self.driverMenu then self:updateDriverLaunch(e,dt)
	  elseif e.driverTractor then self:updateDriverTractor(e,dt) end
	 end
	end
	local p=self.player
	if not p or p.dead or p.dockState then self.driverMenu=nil;return end
	if p.launch or p.driverTractor or self.driverMenu then return end
	p.driverCooldown = max(0, (p.driverCooldown or 0) - dt)
	if p.driverCooldown > 0 then return end
	for _, g in ipairs(self.entities) do
		if g.kind == "driver" and not (g.driverShip and g.driverShip ~= p) then
			local lx, ly = driverLocal(g, p.body:getPosition())
			local zl, zw = zone(g)
			if lx < 0 and lx > -zl and math.abs(ly) < zw then
				if g.gate and not self:gateOpen(g) then
					if not g.warned then g.warned = true; self:toast("GATE LOCKED: " .. select(2, self:gateOpen(g)), 2) end
				else
					self:requestDriver(p,g)
					self:toast("TRACTOR LOCK", 1.4)
					return
				end
			elseif g.gate then g.warned = nil end
		end
	end
end

-- The approach, like a station's runway: fly into the zone behind the
-- breech and the beam takes over, easing you onto the centre line, nose
-- along the barrel, and drawing you in, gently at first and firmer near
-- the breech. Its grip on the player has a limit (T.beamGrip, px/s^2), so come in too
-- fast and you sail straight through the breech and out the far side.
function Game:updateDriverTractor(p, dt)
	local tr = p.driverTractor
	local g = tr.driver
	tr.t = tr.t + dt
	local x, y = p.body:getPosition()
	local lx, ly = driverLocal(g, x, y)
	local dx, dy = cos(g.angle), sin(g.angle)
	local nx, ny = -dy, dx
	-- an NPC's engines are off in the beam; the player keeps the stick
	if p ~= self.player then p.intent.thrust, p.intent.strafe, p.intent.boost = 0, 0, false end
	p.intent.firePrimary, p.intent.fireSecondary, p.intent.fireTertiary = false, false, false
	local zl, zw = zone(g)
	-- the player can overshoot or slide out of the beam; an NPC is held
	if p == self.player and (lx > 150 or math.abs(ly) > zw * 1.5 or lx < -zl * 1.2) then
		-- overshot the breech, or slid out of the beam
		p.driverTractor = nil
		p.driverProtected=nil;if g.driverShip==p then g.driverShip=nil end
		p.driverCooldown = 3
		if p.isPlayer then self:toast(lx > 150 and "OVERSHOT THE BREECH: TOO FAST" or "TRACTOR LOST", 1.8) end
		return
	end
	-- velocity relative to the driver, which rides its track round the planet
	local vx, vy = p.body:getLinearVelocity()
	local gvx, gvy = g.body:getLinearVelocity()
	vx, vy = vx - gvx, vy - gvy
	if lx > -120 and math.abs(ly) < 120 and vx * vx + vy * vy < 250 ^ 2 then
		p.driverTractor = nil
		if p==self.player and g.gate and g.warning then
		 -- a gate in to a wildcat site asks first (src/ui/gate_warning.lua)
		 self.driverMenu = { driver = g, warning = true }
		elseif p==self.player and g.gate and g.gate.deep then
		 -- a planet's gate to deadspace asks where to (src/ui/gate_list.lua)
		 self.driverMenu = { driver = g, deep = true }
		elseif p==self.player and g.gate then
		 -- an acceleration gate has one target: no window, it just fires
		 p.launch={driver=g,to=g.gate.to,gate=true,t=0};p.driverProtected=true
		 self:toast("GATE LOCK", 1.2)
		elseif p~=self.player then p.launch={driver=g,to=tr.to,t=0} end
		return
	end
	local near = 1 - max(0, min(1, -lx / zl))
	local inward = min(T.driverReel, max(60, -lx * 0.6))
	require("src.beam").hold(self, p, { t = tr.t, near = near, fvx = gvx, fvy = gvy,
		wx = dx * inward - nx * ly * 0.8, wy = dy * inward - ny * ly * 0.8, nose = g.angle, dt = dt })
end

-- Just fired from a driver you're a projectile: no drag (Ship.fly) until
-- you're down to T.coastSpeed, but the planet's current still pushes you
-- off your line.
function Game:updateCoast(dt)
	local p = self.player
	if not p or p.dead or not p.coasting then return end
	local vx, vy = p.body:getLinearVelocity()
	if vx * vx + vy * vy < T.coastSpeed ^ 2 then p.coasting = nil end
	local m = p.body:getMass()
	p.body:applyForce((p.flowX or 0) * T.coastDrift * m, (p.flowY or 0) * T.coastDrift * m)
end

-- The lane for a trip from here to `to` (see Game:launchTrip).

end
