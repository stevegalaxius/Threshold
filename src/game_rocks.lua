--[[
	Part of Game (src/game.lua), split out by subject; added with
	require("src.game_rocks")(Game) at the end of src/game.lua.

	Rocks and sleepers: debris kinds, asteroids and their bodies, sleeping
	debris woken near ships, loose rocks carried between maps, and breaking
	a rock apart.
]]

local DebrisView = require("src.sleeping_debris_view")
local data = require("src.data")
local T = require("src.tuning")
local Fields = require("src.fields")
local Mining = require("src.mining")
local Ore = require("src.ore")
local RockChips = require("src.rock_chips")
local Sides = require("src.side_maps")
local events = require("src.events")
local sqrt, cos, sin, max, min, floor, pi, random, exp = math.sqrt, math.cos, math.sin, math.max, math.min, math.floor, math.pi, love.math.random, math.exp

return function(Game)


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
	-- (round the well it was put to sleep round: a merged moon's own,
	-- Game:wellAt)
	local w = o.well or self.well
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
				local w = self.regions and self:wellAt(x, y) or w
				if w then
					local dx, dy = x - w.x, y - w.y
					local r2 = dx * dx + dy * dy
					e.sleep = { r = sqrt(r2), a = math.atan2(dy, dx), t = self.time, rate = (dx * vy - dy * vx) / max(r2, 1),
						spin = b:getAngularVelocity(), well = w ~= self.well and w or nil }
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
	for _, side in ipairs(Sides.of(self)) do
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
		events.emit("rock_broken", self, x, y, e.radius)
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
	events.emit("rock_broken", self, x, y, e.radius)
	self:addEffect({ kind = "explosion", x = x, y = y, r = e.radius * 0.8, life = 0.3, t = 0, dust = true })
end

end
