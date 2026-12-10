local Live = require("src.live_ships")
--[[
	Ship computers: modules with computer = ... in a utility slot.
	A module's `computer` field says which one it is:

	  nav       warns of a collision: when your course (velocity relative
	            to it) runs you into something within its module lookahead,
	            the dashed line along your relative course fades in, bright orange.
	  ordnance  puts a lead pip on the target (the guidance lock, or the
	            hostile nearest the cursor): shoot the pip and your primary/secondary
	            rounds meet the target. Lasers use the target position directly.
	  guidance  missile guidance, radarRange px. Locks on by itself to the
	            hostile in range closest to where you're aiming (within
	            its module lockCone degrees), marked with bright brackets, and every
	            missile you fire goes after that one ship.
	  drone     drone uplink, uplinkRange px. G takes the controls of your
	            nearest drone (your ship holds still), G again hands them
	            back.

	Game:computer(e, kind) is the fitted module of that kind, or nil.
]]

local data = require("src.data")
local T = require("src.tuning")
local Weapons = require("src.weapons")
local Combat = require("src.combat")
local Prediction = require("src.collision_prediction")

local sqrt, max, cos, sin = math.sqrt, math.max, math.cos, math.sin

return function(Game)

function Game:computer(e, kind)
	if not e or not e.loadout then return nil end
	for i in ipairs(e.hull.slots) do
		local m = e.loadout[i] and data.modules[e.loadout[i]]
		if m and m.computer == kind then return m end
	end
end

local function hostileNear(game, e, x, y, within, from, range)
	local best, bd = nil, within * within
	local fx, fy = from.body:getPosition()
	-- (in the map beside this one too)
	Live.each(game, function(o, ox, oy)
		if Combat.hostile(game, e, o) then
			local d = (ox - x) ^ 2 + (oy - y) ^ 2
			if d < bd and (not range or (ox - fx) ^ 2 + (oy - fy) ^ 2 <= range * range) then best, bd = o, d end
		end
	end)
	return best
end

-- The ship your inputs fly: the drone you've taken over, or your own.
function Game:pilotedShip()
	local d = self.piloting
	if d and (d.dead or not d.body or self.player.dead) then
		d.piloted, self.piloting, d = nil, nil, nil
	end
	return d or self.player
end

-- Missile guidance: the hostile in range nearest your aim line. The
-- current lock is kept while it's still in a wider cone, so it doesn't
-- flicker between two ships side by side.
local function pickLock(game, p, range, angle)
	local x, y = p.body:getPosition()
	local ax, ay = p.intent.aimX, p.intent.aimY
	if not ax then return nil end
	local aim = math.atan2(ay - y, ax - x)
	local cone = math.rad(angle)
	local function off(o)
		local ox, oy = Live.pose(game, o)
		if (ox - x) ^ 2 + (oy - y) ^ 2 > range * range then return nil end
		return math.abs((math.atan2(oy - y, ox - x) - aim + math.pi) % (2 * math.pi) - math.pi)
	end
	local cur = p.lock
	if Combat.hostile(game, p, cur) then
		local d = off(cur)
		if d and d < cone * 1.5 then
			-- only switch for something clearly closer to the aim
			cone = d * 0.6
		end
	end
	local best, bd = nil, cone
	Live.each(game, function(o)
		if Combat.hostile(game, p, o) then
			local d = off(o)
			if d and d < bd then best, bd = o, d end
		end
	end)
	if best then return best end
	if Combat.hostile(game, p, cur) and off(cur) and off(cur) < math.rad(angle) * 1.5 then return cur end
	return nil
end

-- G: take over the nearest of your drones, or hand the controls back.
function Game:toggleDroneControl()
	local p = self.player
	if not p or p.dead then return end
	if self.piloting then
		self.piloting.piloted, self.piloting = nil, nil
		return
	end
	local uplink = self:computer(p, "drone")
	if not uplink then self:toast("No drone uplink fitted") return end
	local x, y = p.body:getPosition()
	local best, bd
	for _, o in ipairs(self.entities) do
		if o.drone and o.owner == p and not o.dead then
			local ox, oy = o.body:getPosition()
			local d = (ox - x) ^ 2 + (oy - y) ^ 2
			if d <= (uplink.uplinkRange or 4000) ^ 2 and (o.control or 1)<=(uplink.controlLimit or 4) and (not bd or d < bd) then best, bd = o, d end
		end
	end
	if not best then self:toast("No eligible drone in uplink range") return end
	best.piloted, self.piloting = true, best
end

-- Each frame: the nav warning, and drop a lock that's dead or out of
-- radar range.
function Game:updateComputers(dt)
	local p = self.player
	if not p or p.dead then return end
	local ship = self:pilotedShip()
	-- a deep scanner shows the gold hidden in rock round the ship
	-- (src/rock_chips.lua: a core shows nothing outside until cut)
	self.coreScanAt = (self.coreScanAt or 0) - dt
	if self.coreScanAt <= 0 then
		self.coreScanAt = T.coreScanEvery
		local sc = self:computer(p, "scanner")
		local px, py = p.body:getPosition()
		local r2 = sc and (sc.radarRange or 3000) ^ 2
		for _, e in ipairs(self.entities) do
			if e.core and e.kind == "asteroid" then
				local seen = false
				if r2 and e.body and not e.body:isDestroyed() then
					local ex, ey = e.body:getPosition()
					seen = (ex - px) ^ 2 + (ey - py) ^ 2 < r2
				end
				e.scanned = seen or nil
			end
		end
	end
	local nav=self:computer(p,"nav")
	p.navThreat = nav and not ship.dockState
		and Prediction.threat(self, ship, nav.lookahead or T.navLookahead, nav.radarRange or 12000) or nil
	if p.navThreat then
		-- Brief fade-in only. A cleared course must never retain a stale line.
		p.navWarn = 1 - (1 - (p.navWarn or 0)) * math.exp(-dt / 0.06)
	else
		p.navWarn = 0
	end
	local guidance = self:computer(p, "guidance")
	p.lock = guidance and pickLock(self, p, guidance.radarRange or 4000, guidance.lockCone or T.guidanceCone) or nil
	if self.piloting then
		local uplink=self:computer(p,"drone")
		local d=self.piloting
		local px,py=p.body:getPosition()
		local dx,dy=d.body:getPosition()
		if not uplink or d.dead or (d.control or 1)>(uplink.controlLimit or 4)
			or (dx-px)^2+(dy-py)^2>(uplink.uplinkRange or 4000)^2 then
			d.piloted=nil;self.piloting=nil
		end
	end
end

-- Where to shoot so a round at shotSpeed meets target t.
local function leadPoint(e, t, shotSpeed)
	local x, y = e.body:getPosition()
	local vx, vy = e.body:getLinearVelocity()
	local tx, ty = t.body:getPosition()
	local tvx, tvy = t.body:getLinearVelocity()
	local rvx, rvy = tvx - vx, tvy - vy
	local px, py = tx, ty
	for _ = 1, 4 do
		local time = sqrt((px - x) ^ 2 + (py - y) ^ 2) / shotSpeed
		px, py = tx + rvx * time, ty + rvy * time
	end
	return px, py, sqrt((px-x)^2+(py-y)^2)/shotSpeed
end

-- Prefer projectile lead over the instantaneous laser solution in mixed
-- loadouts, regardless of slot ordering. Missiles have their own guidance.
local function ordnanceSpeed(e)
 for _,group in ipairs({'primary','secondary','tertiary'}) do
  for _,slot in ipairs(e.weapons or {}) do
   local item=slot.ammo and data.items[slot.ammo]
   local speed=item and item.shot and item.shot.speed
   if slot.group==group and speed and speed>0 then return speed end
  end
 end
 for _,slot in ipairs(e.weapons or {}) do
  if slot.w.kind=='laser' then return math.huge end
 end
end

-- Drawn in world space (inside the camera), under the HUD.
function Game:drawComputers(px)
	local lg = love.graphics
	local p = self.player
	if not p or p.dead or p.dockState then return end
	local ship = self:pilotedShip()
	local x, y = ship.body:getPosition()

	-- Nav: the current relative collision course, cleared immediately when safe.
	local warn, threat = p.navWarn or 0, p.navThreat
	if threat and threat.ship == ship and (warn > 0.01 or threat.time <= 0.5) then
		local vx, vy = threat.vx, threat.vy
		local nav=self:computer(p,"nav")
		local ahead = math.min(nav and nav.lookahead or T.navLookahead, threat.time + 0.15)
		local endX, endY = threat.hitX or x + vx * ahead, threat.hitY or y + vy * ahead
		local urgent = threat.time <= 0.5
		lg.setColor(1, urgent and 0.18 or 0.55, urgent and 0.06 or 0.1, urgent and 0.6 or 0.35 * warn)
		lg.setLineWidth((urgent and 4 or 2) * px)
		local n = 20
		for i = 0, n - 1, 2 do
			local t1, t2 = i / n, (i + 1) / n
			lg.line(x + (endX - x) * t1, y + (endY - y) * t1,
				x + (endX - x) * t2, y + (endY - y) * t2)
		end
		if urgent and threat.hitX then
			local r = 10 * px
			lg.setColor(1, 0.18, 0.06, 0.6)
			lg.circle("line", endX, endY, 14 * px)
			lg.line(endX - r, endY - r, endX + r, endY + r)
			lg.line(endX - r, endY + r, endX + r, endY - r)
		end
	end

	local lock = p.lock
	if lock and not lock.dead then
		local tx, ty = lock.body:getPosition()
		-- Contrasting under-stroke keeps the lock readable over scenery.
		local r = (lock.halfLength or 30) + 12 * px
		local c = 8 * px
		for pass=1,2 do
			if pass==1 then lg.setColor(.02,.02,.03,.65);lg.setLineWidth(4*px)
			else lg.setColor(1,.45,.25,.9);lg.setLineWidth(2*px) end
			for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
				local cx, cy = tx + s[1] * r, ty + s[2] * r
				lg.line(cx, cy, cx - s[1] * c, cy)
				lg.line(cx, cy, cx, cy - s[2] * c)
			end
		end
	end

	local ordnance=self:computer(p,"ordnance")
	if ordnance then
		local speed = ordnanceSpeed(ship)
		local aimX, aimY = ship.intent.aimX, ship.intent.aimY
		local range=ordnance.radarRange or 6000
		local inRange=false
		if lock and not lock.dead then
			local tx,ty=lock.body:getPosition()
			inRange=(tx-x)^2+(ty-y)^2<=range*range
		end
		local t = inRange and lock
			or (aimX and hostileNear(self, ship, aimX, aimY, 900 * px, ship,range))
		if speed and t then
			local lx, ly, flightTime = leadPoint(ship, t, speed)
			if flightTime <= (ordnance.predictionTime or 4) then
				local tx, ty = t.body:getPosition()
				lg.setColor(1, 0.85, 0.35, 0.18)
				lg.setLineWidth(max(1, px))
				lg.line(tx, ty, lx, ly)
				lg.setColor(1, 0.85, 0.35, 0.55)
				lg.setLineWidth(max(2, 2 * px))
				lg.circle("line", lx, ly, 9 * px)
				lg.circle("fill", lx, ly, 2.5 * px)
			end
		end
	end

	if self.piloting then
		local d = self.piloting
		local dx, dy = d.body:getPosition()
		lg.setColor(0.8, 0.55, 1, 0.8)
		lg.setLineWidth(max(1.5, 1.5 * px))
		lg.circle("line", dx, dy, (d.halfLength or 14) + 10 * px)
	end
end

end
