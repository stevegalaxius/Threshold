--[[
	Part of Game (src/game.lua), split out by subject; added with
	require("src.game_wrecks")(Game) at the end of src/game.lua.

	The dead: reaping destroyed entities, husks and wrecks with their
	holds, breakable pieces, and removing entities.
]]

local data = require("src.data")
local T = require("src.tuning")
local Ship = require("src.ship")
local Combat = require("src.combat")
local HullShape = require("src.hullshape")
local events = require("src.events")
local History = require("src.simulation_history")
local Hold = require("src.inventory.hold")
local Grid = require("src.inventory.grid")
local Shapes = require("src.inventory.shapes")
local ALife = require("src.alife")
local RockChips = require("src.rock_chips")
local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

return function(Game)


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
		elseif e.kind == "container" and not e.dead and self:containerExpired(e) then
			-- left adrift too long: cleared quietly, with what it held
			table.remove(self.entities, i)
			e.body:destroy()
			e.removed = true
		elseif e.dead and e.kind == "asteroid" then
			table.remove(self.entities, i)
			self:breakAsteroid(e)          -- reads the body, so before destroying it
			e.body:destroy()
			e.removed = true
		elseif e.fleeing and not e.dead and e.body:getX() ^ 2 + e.body:getY() ^ 2 > ((self.space and self.space.core and self.space.radius or self.arenaRadius) + 600) ^ 2 then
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
		elseif e.dead and (e.kind == "husk" or e.kind == "satellite" or e.kind == "container") then
			if e.sat then require("src.satellites").lost(self, e) end
			table.remove(self.entities, i)
			local x, y = e.body:getPosition()
			e.body:destroy()
			e.removed = true
			self:explode(x, y, e.halfLength, 0, 0, nil, nil, e.kind)
			self:spark(x, y, 16, { 0.8, 0.7, 0.6 })
			-- one pickup per stack, so a burst husk scatters what it held
			-- drilled apart, a wreck gives up its hull steel (shot apart, it's slag)
			if (e.kind == "husk" or e.kind == "satellite") and e.drilled and (e.steel or 0) > 0 then
				self:spawnPickup(x, y, "steel_plate", e.steel)
			end
			if e.kind == "husk" and e.drilled then events.emit("wreck_cleared", e.lastHitBy, e) end
			-- drilled or shot apart, a ship wreck pays its system's clearing bounty
			if e.kind == "husk" then require("src.wreck_bounty").cleared(self, e.lastHitBy, e, self:areaAt(x, y)) end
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
					events.emit("drone_back", o, e.itemId)
				else
					self:spawnPickup(x, y, e.itemId, 1)
					if o.isPlayer then self:toast("No room for the drone", 1.2) end
				end
			end
		elseif e.dead then
			if e.alifeId then
				-- (a merged moon's when it died there, not the planet's)
				local area = self:areaAt(e.body:getPosition())
				ALife.capture(self, e, false); ALife.detach(self,e,"dead")
				local r=self.universe.npcs[e.alifeId]
				if r then History.death(self.universe,r,self.universe.clock,area,History.entityId(e.lastHitBy)) end
				local owed = r and require("src.wildcats").death(self.universe,r,History.entityId(e.lastHitBy))
				if owed then self:toast(("WILDCAT BOUNTY: %d CR"):format(owed), 2) end
				local wanted = r and require("src.pirate_bounty").death(self.universe,r,History.entityId(e.lastHitBy))
				if wanted then self:toast(("PIRATE BOUNTY: %d CR"):format(wanted), 2) end
				if r and History.entityId(e.lastHitBy)=="player" then require("src.reputation").shipKilled(self.universe,r,area) end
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
				require("src.hires").playerDied(self)
				events.emit("death", e)
			end
			-- ships on its berths fly off unpiloted (src/berths.lua)
			if e.carried then require("src.berths").release(self, e) end
			e.body:destroy()
			e.removed = true
			table.remove(self.entities, i)
			if not e.drone then
				local husk = self:spawnHusk(e, x, y, a, vx, vy, w)
				-- the system's authority puts a price on clearing it (src/wreck_bounty.lua)
				if husk and e.alifeId and not e.isPlayer then require("src.wreck_bounty").post(self.universe, e.alifeId, self:areaAt(x, y), husk.steel, e.hull and e.hull.name) end
				-- what a ship the player killed carried is stolen from its faction
				local victim = e.alifeId and self.universe.npcs[e.alifeId]
				if victim and History.entityId(e.lastHitBy) == "player" and husk and husk.hold then
					husk.stolenTag = require("src.cargo_tags").stealAll(husk.hold, victim)
				end
				if e.isPlayer then self.playerHusk = husk end
				local r=e.alifeId and self.universe.npcs[e.alifeId]
				if r then husk.historyWreckId=History.wreck(self.universe,r,self.universe.clock,self:areaAt(x,y)) end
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
	-- Your own wreck: salvage crews leave it alone until claimUntil, so
	-- going back for it is a race against pirates, then fair game.
	if ship.isPlayer then
		h.origin = { hull = hull.name, player = true, claimUntil = ((self.universe and self.universe.clock) or 0) + T.wreckClaimTime }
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

end
