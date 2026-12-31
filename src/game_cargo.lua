--[[
	Part of Game (src/game.lua), split out by subject; added with
	require("src.game_cargo")(Game) at the end of src/game.lua.

	Cargo in space: pickups, ejecting cargo, containers, the loot hold and
	towing, and picking things up each step.
]]

local data = require("src.data")
local T = require("src.tuning")
local Ship = require("src.ship")
local events = require("src.events")
local Hold = require("src.inventory.hold")
local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

return function(Game)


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
	-- a VIP pushed out of the hold is an airlock (src/notables.lua), and
	-- only a rough-up job allows it: otherwise they stay aboard. What
	-- floats away is their body; they wake at a clone bay.
	if id == "vip" and e == self.player then
		local NB = require("src.notables")
		if not NB.mayAirlock(self) then
			if e.hold then Hold.add(e.hold, id, count); e.cargo = Hold.totals(e.hold) else e.cargo[id] = (e.cargo[id] or 0) + count end
			Ship.updateMass(e)
			self:toast("THE VIP WON'T GO NEAR THE AIRLOCK", 1.6)
			return
		end
		NB.airlock(self)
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
	-- (when it was set adrift: an unclaimed one is cleared after
	-- T.containerLife, see Game:containerExpired)
	e.born = self.universe and self.universe.clock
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

-- Containers nobody collects would otherwise pile up for good (23 more
-- after six fight waves in love . --probe leak, B-133). One left adrift
-- longer than T.containerLife is cleared, unless the player is towing it.
function Game:containerExpired(e)
	local clock = self.universe and self.universe.clock
	if not (clock and e.born) or clock - e.born < T.containerLife then return false end
	local p = self.player
	return not (p and p.towTarget == e)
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
				if (e.kind == "husk" or e.kind == "container") and not e.dead then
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
		-- (or a whole wreck under it, to haul to a salvage yard: src/wreck_haul.lua)
		local hl = self.hoverLoot
		if pressed and not best and hl and hl.kind == "husk" and require("src.berths").count(p.hull) > 0 then
			if require("src.berths").towable(p, hl, self) then berthShip = hl
			elseif require("src.wreck_haul").whole(self, hl) then self:toast("NO FREE BERTH FITS THE WRECK", 1.2) end
		end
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
			if require("src.berths").startTow(p, bs, self) then
				p.towTarget = bs;press.towed = true
				self:toast("TRACTORING ONTO YOUR BERTH", 1.2)
			end
		end
		if e then
			local held = self.time - press.t
			if it.tractor and held >= T.tapTime and e.kind == "container" and p.towTarget ~= e then
				p.towTarget = e
				e.stow = Ship.canFit(p, e.item, 1) >= 1
				if not e.stow then self:toast("TOO BIG FOR YOUR HOLD: TOWING", 1.4) end
			elseif released and (held < T.tapTime or e.kind == "husk") and not press.towed then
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
		local w = self:wellAt(k.x, k.y)
		if w then
			local dx, dy = w.x - k.x, w.y - k.y
			local r = max(sqrt(dx * dx + dy * dy), 1)
			local f = self:currentSpeed(r, w)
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
	-- (destroyed in order of place, not of address: Box2D hands their slots
	-- to the next bodies made, and that order carries into contacts)
	local gone
	for body, k in pairs(bodies) do
		if not seen[k] then gone = gone or {}; gone[#gone + 1] = { body = body, k = k } end
	end
	if gone then
		table.sort(gone, function(a, b)
			if a.k.x ~= b.k.x then return a.k.x < b.k.x end
			return a.k.y < b.k.y
		end)
		for _, g in ipairs(gone) do
			if not g.body:isDestroyed() then g.body:destroy() end
			bodies[g.body], g.k.body = nil, nil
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

end
