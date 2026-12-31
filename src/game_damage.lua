--[[
	Part of Game (src/game.lua), split out by subject; added with
	require("src.game_damage")(Game) at the end of src/game.lua.

	Hits: contacts and impact damage, raycasts (into side scenes too),
	damage, explosions.
]]

local T = require("src.tuning")
local Ship = require("src.ship")
local Combat = require("src.combat")
local Aggression = require("src.aggression")
local Weapons = require("src.weapons")
local events = require("src.events")
local History = require("src.simulation_history")
local RockChips = require("src.rock_chips")
local Live = require("src.live_ships")
local Sides = require("src.side_maps")
local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

return function(Game)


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
	if (a.kind == "husk" or a.kind == "satellite") and b.kind == "station" then self:clearDebris(b, a) end
	if (b.kind == "husk" or b.kind == "satellite") and a.kind == "station" then self:clearDebris(a, b) end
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
				local rock = o.kind == "asteroid" or o.kind == "husk" or o.kind == "satellite" or o.kind == "container"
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
-- sides: also look into the maps alive beside this one (Live.maps),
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
	-- every map alive beside this one, both ways: from the map you're in
	-- into a side scene (a cycler's map seen from system space), and from a
	-- side scene back into the map you're in, so a ship there can shoot back
	if sides and Sides.any(self) then
		for i, m in ipairs(Live.maps(self)) do
			local scene, ox, oy = m.scene, m.x, m.y
			if i > 1 and scene.world and not scene.released then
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
		Aggression.record(self.universe,History.entityId(source),id,self:areaAt(e.body:getPosition()),self.universe.clock,cause or "hit",id)
	end
	-- fire on a station in a shakedown presses it (src/shakedown.lua)
	if e and e.kind == "station" and e.locationId and source and amount > 0 then
		require("src.shakedown").hit(self, e.locationId, Combat.controller(source), amount)
	end
	-- the player's aggression is remembered: heat at a station it shoots,
	-- goodwill with the ship it shoots, standing with their faction
	if e and source and source.isPlayer and amount > 0 and cause ~= "ram" and e ~= source then
		local Rep = require("src.reputation")
		if e.kind == "station" and e.weapons then Rep.stationHit(self.universe, e.key or e.locationId)
		elseif e.kind == "ship" and e.alifeId then Rep.shipHit(self.universe, self.universe.npcs[e.alifeId], self:areaAt(e.body:getPosition())) end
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
	if e and (e.kind=='husk' or e.kind=='satellite') and not e.dead and amount>0 then
		e.drilled=cause=='drill';e.lastHitBy=source
		if e.pieces and self:damagePiece(e,amount,hx,hy) then return end
	end
	if e and (e.kind == "asteroid" or e.kind == "husk" or e.kind == "satellite" or e.kind == "container") and not e.dead and amount > 0 then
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
	-- the blast reaches every live map it overlaps, in that map's own
	-- coordinates (a missile bursting beside a cycler's hull from space)
	for _, m in ipairs(Live.maps(self)) do
		local scene, bx, by = m.scene, x - m.x, y - m.y
		if scene.world and not scene.released then
			local seen = {}
			scene.world:queryBoundingBox(bx - radius - 40, by - radius - 40, bx + radius + 40, by + radius + 40, function(fixture)
				local e = fixture:getUserData()
				if e and not seen[e] and not e.dead then
					seen[e] = true
					local ex, ey = e.body:getPosition()
					local dx, dy = ex - bx, ey - by
					local d = sqrt(dx * dx + dy * dy)
					local edge = (e.kind == "ship") and Ship.distanceTo(e, bx, by) or (d - e.radius)
					local fall = 1 - max(0, min(1, edge / radius))
					if e == direct then fall = 1 end
					-- (airburst falls off linearly like any blast; the squared falloff
					-- made its edges near useless)
					if fall > 0 then
						scene:damage(e, damage * fall, owner, cause or "splash", bx, by)
						if d > 1 and e.kind == "ship" and not e.driverProtected then
							local k = knockback * fall
							e.body:applyLinearImpulse(dx / d * k, dy / d * k)
						end
					end
				end
				return true
			end)
		end
	end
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

end
