--[[
	System space: a planet and its moons in one big open space (T.systemSpace,
	docs/world/open-space.md). The planet's map and each moon's map are
	bubbles in it, at Fields.bodyCenter. There's no wall anywhere: fly out
	past a map's edge and you're in the space; fly into a bubble and you're
	in that map. Only one of them is ever the game you're in. The others
	near you are side scenes (src/transit.lua's Game:sideScenes), built a
	slice per frame as you come up on them, drawn at their offset and let go
	once you're well clear.

	  in a bubble  self.spaceTrail: the space around it, once you're near
	               the edge (built ahead, kept a while after you come in)
	  in space     self.space.sides[id]: the bubbles near you

	The space itself is a transit field (Fields["space_<planet>"]): nothing
	in it is saved but its wrecks and bases, and its rock and nav buoys are laid the same every visit
	from a fixed seed. A save made out in space is written as the nearest
	bubble's map with you outside its edge, which puts you back out here on
	load.

	The moons turn round the planet together as one rigid wheel
	(Fields.systemTurn), so the bubbles, and the buoys between them, move
	through the space while keeping the same distances. Each side scene's
	offset follows its body every frame, and a crossing turns your velocity
	into the new map's frame.

	Player only for now: NPC travel between the bubbles is still the moon
	gates' timers (src/travelgraph.lua), out of sight.

	Added to Game by src/game.lua: require("src.system_space")(Game).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local Ship = require("src.ship")
local Cyclers = require("src.cyclers")

local sqrt, cos, sin, floor, max = math.sqrt, math.cos, math.sin, math.floor, math.max

local Sides = require("src.side_maps")

return function(Game)

local function spaceId(planet) return "space_" .. planet end

-- The buoy chains' runs at this clock, for keeping rock off them, and in
-- a belt the cyclers' lanes across it (src/cyclers.lua, wider: a hull's
-- whole bubble goes down them).
local function corridors(planet, clock)
	local out = {}
	for _, l in ipairs(Fields.spaceLinks(planet)) do
		local ax, ay, bx, by, len = Fields.spaceEnds(l[1], l[2], clock)
		out[#out + 1] = { ax = ax, ay = ay, dx = bx - ax, dy = by - ay, l2 = len * len }
	end
	-- and a way out from the planet's map to them, straight up and down
	-- through the rock, so ships can fly out to board and back in
	local reach = 0
	for _, l in ipairs(require("src.cyclers").lanes(planet)) do
		reach = max(reach, math.abs(l.apexY))
	end
	for _, side in ipairs(reach > 0 and { 1, -1 } or {}) do
		local dy = side * reach
		out[#out + 1] = { ax = 0, ay = 0, dx = 0, dy = dy, l2 = dy * dy, pad = T.spaceCorridor * 1.5 }
	end
	return out
end
local function onCorridor(list, x, y, pad)
	for _, c in ipairs(list) do
		local t = math.min(1, max(0, ((x - c.ax) * c.dx + (y - c.ay) * c.dy) / c.l2))
		local ex, ey = c.ax + c.dx * t - x, c.ay + c.dy * t - y
		local w = c.pad or pad
		if ex * ex + ey * ey < w * w then return true end
	end
	return false
end

-- Lay out the space: loose rock clear of every bubble and corridor (and a
-- planet's ring, if it has one: Saturn's), and a chain of nav buoys from
-- the planet's edge out to each moon's.
function Game:buildSystemSpace(planet)
	local sys = T.systemSpace[planet]
	self.space = { system = planet, sides = {} }
	self.arenaRadius = sys.radius
	local bodies = {}
	for _, id in ipairs(Fields.systemBodies(planet, true)) do
		local x, y = Fields.bodyCenter(id, self.universe and self.universe.clock or 0)
		bodies[#bodies + 1] = { id = id, x = x, y = y, r = Fields[id].radius }
	end
	local function clear(x, y, pad)
		for _, b in ipairs(bodies) do
			if (x - b.x) ^ 2 + (y - b.y) ^ 2 < (b.r + pad) ^ 2 then return false end
		end
		return true
	end
	local rng = love.math.newRandomGenerator(#planet * 7919 + sys.radius)
	local R = sys.radius
	local n = floor(math.pi * R * R / 1e8 * T.spaceDebris)
	local mix = Fields[planet].mix
	local lanes = corridors(planet, self.universe and self.universe.clock or 0)
	for _ = 1, n do
		local a, d = rng:random() * 2 * math.pi, sqrt(rng:random()) * R
		local x, y = cos(a) * d, sin(a) * d
		local r = 30 + rng:random() ^ 2 * 150
		if clear(x, y, 4000) and not onCorridor(lanes, x, y, T.spaceCorridor) then
			local kind = "rock"
			if mix then
				local total, k = 0, nil
				for _, w in pairs(mix) do total = total + w end
				local pick = rng:random() * total
				for _, name in ipairs({ "rock", "ice", "junk", "sat" }) do
					if mix[name] then
						if pick < mix[name] then k = name break end
						pick = pick - mix[name]
					end
				end
				kind = k or "rock"
			end
			self:spawnAsteroid(x, y, r, kind, nil, true)
		end
	end
	-- The ring (Saturn's) is streamed in cells around you: updateRing.
	self.space.ring = sys.ring and { cells = {}, gone = {}, bands = Fields.ringBands(planet) } or nil
	-- Buoys: fixed beacons, not bodies (nothing can knock them off station).
	-- Satellites will hang off them later. Laid on the wheel at clock 0
	-- (rx, ry) and turned with it (placeBuoys).
	self.spaceBuoys = {}
	local rest = {}
	for _, id in ipairs(Fields.systemBodies(planet)) do
		local x, y = Fields.bodyCenter(id, 0)
		rest[#rest + 1] = { id = id, x = x, y = y, r = Fields[id].radius }
	end
	local function chain(from, to)
		local dx, dy = to.x - from.x, to.y - from.y
		local len = sqrt(dx * dx + dy * dy)
		local ux, uy = dx / len, dy / len
		local s0, s1 = from.r + 3000, len - to.r - 3000
		local count = max(1, floor((s1 - s0) / T.spaceBuoySpacing))
		local a = math.atan2(uy, ux)
		for k = 0, count do
			local s = s0 + (s1 - s0) * k / count
			-- runway lights toward the next buoy each way (src/render.lua)
			local arms = {}
			if k < count then arms[#arms + 1] = { ra = a } end
			if k > 0 then arms[#arms + 1] = { ra = a + math.pi } end
			self.spaceBuoys[#self.spaceBuoys + 1] = { rx = from.x + ux * s, ry = from.y + uy * s, ra = a,
				from = from.id, to = to.id, k = k, arms = arms }
		end
	end
	-- along each of the system's links (Fields.spaceLinks: the planet to
	-- each moon, and neighbours round the ring where the run is clear)
	local byId = {}
	for _, b in ipairs(rest) do byId[b.id] = b end
	for _, l in ipairs(Fields.spaceLinks(planet)) do if not l.bare then chain(byId[l[1]], byId[l[2]]) end end
	-- and in a belt, straight up and down the corridors from the planet to
	-- where the cyclers' arcs come by: the way out to board
	local foot = Cyclers.laneFoot(planet)
	if foot and byId[planet] then
		for _, side in ipairs({ 1, -1 }) do
			chain(byId[planet], { id = planet .. ":cyclers", x = 0, y = side * foot, r = 0 })
		end
	end
	self:placeBuoys()
end

-- Turn the buoys with the wheel to where they are at this clock.
function Game:placeBuoys()
	local clock = self.universe and self.universe.clock or 0
	for _, b in ipairs(self.spaceBuoys or {}) do
		local x, y, turn = Fields.systemPoint(b.rx, b.ry, clock, self.space and self.space.system)
		b.x, b.y, b.a = x, y, b.ra + turn
		for _, arm in ipairs(b.arms) do arm.a = arm.ra + turn end
	end
end

-- The moons (and passing cyclers) sweep their paths clear: loose rock a
-- bubble has come over is gone, and so is rock the buoy corridors have
-- turned onto (only sleeping rock; anything awake is near you and stays).
local function sweep(game)
	if not game.space or (game.sweepAt or 0) > game.time then return end
	game.sweepAt = game.time + 1
	local clock = game.universe and game.universe.clock or 0
	local bodies = {}
	for i, id in ipairs(Fields.systemBubbles(game.space.system, clock)) do
		if i > 1 then
			local x, y = Fields.bodyCenter(id, clock)
			bodies[#bodies + 1] = { x = x, y = y, r2 = (Fields[id].radius + 500) ^ 2 }
		end
	end
	local lanes = corridors(game.space.system, clock)
	for _, e in ipairs(game.sleepers or {}) do
		if not e.removed and e.sleep and e.sleep.still then
			local x, y = e.body.x, e.body.y
			for _, b in ipairs(bodies) do
				if (x - b.x) ^ 2 + (y - b.y) ^ 2 < b.r2 then e.removed = true break end
			end
			if not e.removed and onCorridor(lanes, x, y, T.spaceCorridor) then e.removed = true end
		end
	end
end

-- A planet's ring, streamed. Laid all at once it would be hundreds of
-- thousands of rocks over a space a million px across, so it's split into
-- cells and only the cells around (fx, fy) hold their rock: real rock,
-- laid the same every time from the cell's own seed. A cell you leave is
-- emptied once all its rock is asleep; rock in it that was mined, broken
-- or swept off a corridor meanwhile stays gone for the rest of the visit.
local RING_CELL = 8000
-- a band's mix as a flat list to draw from: { rock = 9, ice = 1 } is nine
-- rocks and an ice
local mixes = setmetatable({}, { __mode = "k" })
local function mixList(mix)
	local list = mixes[mix]
	if list then return list end
	list = {}
	local names = {}
	for kind in pairs(mix) do names[#names + 1] = kind end
	table.sort(names)
	for _, kind in ipairs(names) do for _ = 1, mix[kind] do list[#list + 1] = kind end end
	mixes[mix] = list
	return list
end
function Game:updateRing(fx, fy)
	local ring = self.space and self.space.ring
	if not ring then return end
	local reach = self:viewReach() + RING_CELL
	local keep = reach + RING_CELL * 2
	local clock = self.universe and self.universe.clock or 0
	-- let go of cells well behind you
	for key, cell in pairs(ring.cells) do
		if (cell.x - fx) ^ 2 + (cell.y - fy) ^ 2 > keep * keep then
			local awake = false
			for _, e in ipairs(cell.rocks) do
				if not e.removed and not e.dead and not e.sleep then awake = true break end
			end
			if not awake then
				local gone = ring.gone[key] or {}
				for k, e in ipairs(cell.rocks) do
					if e.removed or e.dead then gone[e.ringIndex or k] = true end
					e.removed, e.ringUnloaded = true, true
				end
				ring.gone[key] = next(gone) and gone or nil
				ring.cells[key] = nil
			end
		end
	end
	-- and fill the cells you're coming up on
	local x0, x1 = floor((fx - reach) / RING_CELL), floor((fx + reach) / RING_CELL)
	local y0, y1 = floor((fy - reach) / RING_CELL), floor((fy + reach) / RING_CELL)
	local bands = ring.bands
	local bodies, lanes
	for cx = x0, x1 do for cy = y0, y1 do
		local key = cx .. ":" .. cy
		local mx, my = (cx + 0.5) * RING_CELL, (cy + 0.5) * RING_CELL
		if not ring.cells[key] and (mx - fx) ^ 2 + (my - fy) ^ 2 < reach * reach then
			local d = sqrt(mx * mx + my * my)
			local touches = false
			for _, b in ipairs(bands) do
				local bd = b.across and math.abs(my) or d
				if bd + RING_CELL > b[1] and bd - RING_CELL < b[2] then touches = true break end
			end
			local cell = { x = mx, y = my, rocks = {} }
			ring.cells[key] = cell
			if touches then
				if not bodies then
					bodies, lanes = {}, corridors(self.space.system, clock)
					for _, id in ipairs(Fields.systemBodies(self.space.system, true)) do
						local bx, by = Fields.bodyCenter(id, clock)
						bodies[#bodies + 1] = { x = bx, y = by, r = Fields[id].radius, r2 = (Fields[id].radius + 1500) ^ 2 }
					end
				end
				local rng = love.math.newRandomGenerator((cx * 73856093 + cy * 19349663) % 2147483647 + 1)
				local gone = ring.gone[key]
				-- each band's own rock, fine ice, thinned by its shape (the
				-- draws are made whether a rock is laid or not, so a cell is
				-- the same every time)
				for bi, band in ipairs(bands) do
					local bd = band.across and math.abs(my) or d
					if bd + RING_CELL > band[1] and bd - RING_CELL < band[2] then
						local count = floor(RING_CELL * RING_CELL / 1e6 * band.rock + rng:random())
						local size, kinds = band.size, band.mix and mixList(band.mix)
						for j = 1, count do
							local k = bi * 100000 + j
							local x = cx * RING_CELL + rng:random() * RING_CELL
							local y = cy * RING_CELL + rng:random() * RING_CELL
							local sz, roll = rng:random(), rng:random()
							local r = size and size[1] + sz ^ 2 * (size[2] - size[1]) or 10 + sz ^ 3 * 60
							-- (now and then a big one: a belt reads as a belt by its boulders)
							local big = band.big
							if big and roll < big[1] then r = big[2] + (roll / big[1]) * (big[3] - big[2]) end
							local keep = rng:random()
							local kind = kinds and kinds[1 + floor(rng:random() * #kinds)] or "ice"
							local rr = band.across and math.abs(y) or sqrt(x * x + y * y)
							local free = rr >= band[1] and rr < band[2] and keep < Fields.ringShape(band, rr)
								and not (gone and gone[k]) and not onCorridor(lanes, x, y, T.spaceCorridor)
							if free then
								for _, b in ipairs(bodies) do
									local d2 = (x - b.x) ^ 2 + (y - b.y) ^ 2
									if d2 < b.r2 then free = false break end
									-- (a belt thins away round each map: you come out of
									-- one into thin rock)
									if band.across and d2 < (b.r + T.beltHalo) ^ 2 then
										local t = (sqrt(d2) - b.r) / T.beltHalo
										if keep >= Fields.ringShape(band, rr) * (0.5 + 0.5 * t) then free = false break end
									end
								end
							end
							-- (nor on top of a rock already in this cell)
							if free then
								for _, o in ipairs(cell.rocks) do
									local ox, oy = o.body:getPosition()
									if (x - ox) ^ 2 + (y - oy) ^ 2 < (r + o.radius + 40) ^ 2 then free = false break end
								end
							end
							if free then
								local e = self:spawnAsteroid(x, y, r, kind, nil, true)
								e.ringIndex = k
								cell.rocks[#cell.rocks + 1] = e
							end
						end
					end
				end
			end
		end
	end end
end

-- The space's side scenes, for src/side_maps.lua.
function Game:spaceSides(list)
	list = list or {}
	if self.space then
		for id, s in pairs(self.space.sides) do
			if s.scene and not s.scene.released then list[#list + 1] = { scene = s.scene, x = s.x, y = s.y, bubble = id } end
		end
	end
	local t = self.spaceTrail
	if t and t.scene and not t.scene.released then list[#list + 1] = { scene = t.scene, x = t.x, y = t.y, spaceTrail = true } end
	return list
end

-- Everything the space kept alive goes (a load, a cut to another map).
function Game:dropSystemSpace(forget)
	if self.space then
		for id, s in pairs(self.space.sides) do
			if s.scene then s.scene:releaseScene(forget) end
			self.space.sides[id] = nil
		end
	end
	if self.spaceTrail then self.spaceTrail.scene:releaseScene(forget) end
	self.spaceTrail, self.spaceStage = nil, nil
end

local function busy(game)
	local p = game.player
	return not p or p.dead or p.dockState or game.state ~= "playing" or game.lane or game.cover
		or p.launch or p.driverTractor or game.driverMenu or game.pendingFlight
end

local function viewAhead(game) return game:viewReach() + T.laneStageAhead end

-- A passing cycler's hull is solid out in the space too. Its real
-- station lives in the hull's own map (a side scene here, in its own
-- physics world), so out here a stand-in of the same shape rides the pass:
-- a kinematic body with the station's colliding parts, moved to where the
-- hull is and turned with the clock (Cyclers.angle) each step. Ships that
-- haven't matched speed bump off it instead of flying through the hull;
-- ones that have cross into the hull's map at its bubble's edge, long
-- before they reach it. It isn't in game.entities: it's never drawn,
-- reaped or saved, only collided with.
local function makeHull(game, id)
	local def = require("src.locations").stationDefinition("station:" .. id)
	local body = love.physics.newBody(game.world, 0, 0, "kinematic")
	body:setSleepingAllowed(false)
	local e = { kind = "station", invulnerable = true, id = game:nextId(), body = body, def = def,
		name = Fields[id].name, locationId = "station:" .. id, cyclerHull = id, radius = def.radius }
	for _, part in ipairs(def.parts or {}) do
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
	body:setUserData(e)
	return { e = e, world = game.world }
end

local function dropHull(h)
	if h.e.body and not h.e.body:isDestroyed() then h.e.body:destroy() end
	h.e.removed = true
end

function Game:updateCyclerHulls()
	local hulls = self.cyclerHulls
	if not self.space or not self.universe then
		if hulls then
			for _, h in pairs(hulls) do if h.world == self.world then dropHull(h) end end
			self.cyclerHulls = nil
		end
		return
	end
	hulls = hulls or {}
	self.cyclerHulls = hulls
	local clock = self.universe.clock
	local here = {}
	for _, id in ipairs(Fields.systemBubbles(self.space.system, clock)) do
		if Fields[id].cycler then
			local x, y, vx, vy = Cyclers.at(id, clock)
			if x then
				here[id] = true
				local h = hulls[id]
				if h and (h.world ~= self.world or h.e.body:isDestroyed()) then h = nil end
				if not h then
					h = makeHull(self, id)
					hulls[id] = h
				end
				local cx, cy = Fields.bodyCenter(id, clock)
				local b = h.e.body
				b:setTransform(cx, cy, Cyclers.angle(clock))
				b:setLinearVelocity(vx, vy)
				b:setAngularVelocity(T.cyclerSpin)
				-- solid only through the slow boarding stretch: falling
				-- round the planet and flung out it's going thousands of
				-- px/s, and would run down whatever it crosses unseen
				local L, hn = Cyclers.hullOf(id)
				local w0, w1 = Cyclers.window(Cyclers.state(L, hn, clock))
				local slow = clock >= w0 and clock <= w1
				if b:isActive() ~= slow then b:setActive(slow) end
			end
		end
	end
	for id, h in pairs(hulls) do
		if not here[id] then
			if h.world == self.world then dropHull(h) end
			hulls[id] = nil
		end
	end
end

-- Each step: notice when you cross a bubble's edge (the crossing itself
-- runs after the step: Game:crossSpace).
function Game:updateSystemSpace(dt)
	if self.sideScene or busy(self) then return end
	local p = self.player
	local x, y = p.body:getPosition()
	if self.space then
		local clock = self.universe.clock
		for _, id in ipairs(Fields.systemBubbles(self.space.system, clock)) do
			local cx, cy = Fields.bodyCenter(id, clock)
			-- (a cycler you haven't matched speed with goes by: Cyclers.boardable)
			if (x - cx) ^ 2 + (y - cy) ^ 2 < (Fields[id].radius - T.spaceHandoff) ^ 2
				and (not Fields[id].cycler or Cyclers.boardable(id, clock, p.body:getLinearVelocity())) then
				self.pendingSpace = id
				return
			end
		end
	elseif Fields.openEdge(self.fieldId) then
		-- (on the way out to a cartel grid's gate, the lane takes you)
		if x * x + y * y > (self.arenaRadius + T.spaceHandoff) ^ 2 and not self:onMoonRoad(x, y) then self.pendingSpace = "out" end
	end
end

-- Wrecks, containers, loose hulls and bases belong to whichever map
-- they're in: one that drifts out past a bubble's edge goes into the
-- space, and one in the space that drifts into a bubble goes into its map.
-- Each map has its own physics world, so a thing left in the wrong one is
-- seen and shot (Live.each) but nothing bumps into it, it can't be docked
-- with or salvaged, and the other map's rock goes through it. The space
-- keeps them in its saved area like any map (src/persistence.lua).
local P = require("src.persistence")

-- Something mid-handling stays put: towed, docked at, or held by a tractor.
local function busyObject(scene, e)
	for _, o in ipairs(scene.entities) do
		if o.towTarget == e then return true end
		local ds = o.dockState
		if ds and ds.station == e then return true end
	end
	return false
end

-- Move e from map `from` to map `to`. (ox, oy) is where `to`'s origin
-- sits in `from`'s coordinates and (ovx, ovy) how fast `to`'s frame moves.
local function moveObject(from, to, toId, e, ox, oy, ovx, ovy)
	local r = P.record(from, e)
	r.x, r.y, r.vx, r.vy, r.orbit = r.x - ox, r.y - oy, r.vx - ovx, r.vy - ovy, nil
	from:remove(e, true)
	-- a base keeps its record's map, held where it now is
	local sat = r.sat and require("src.satellites").get(from.universe, r.sat)
	if sat then
		sat.field, sat.fixed, sat.x, sat.y = toId, true, r.x, r.y
		sat.anchor, sat.buoy, sat.wheel = nil, nil, nil
		-- (out in the space it turns with the moons, on the wheel:
		-- src/satellites.lua Sat.toWheel)
		local space = Fields[toId] and Fields[toId].space
		if space then
			sat.x, sat.y = require("src.satellites").toWheel(space, r.x, r.y, from.universe.clock)
			sat.wheel = true
		end
	end
	local moved = to:restoreObject(r)
	if moved and sat then require("src.satellites").adopt(moved, sat) end
	-- (a base out in the space has a travel-graph node there; one moved
	-- into a map has its map's)
	if sat then require("src.satellites").syncNodes(from.universe) end
	return moved
end

-- Hand over what has crossed between the space and one bubble. `space`
-- and `bubble` are the two maps, the bubble's centre at (cx, cy) in the
-- space and moving at (vx, vy); `bubbleId` its field id.
local function exchange(space, bubble, bubbleId, cx, cy, vx, vy)
	if space.released or bubble.released then return end
	local R = Fields[bubbleId].radius
	local out2, in2 = (R + T.spaceObjectHandoff) ^ 2, (R - T.spaceObjectHandoff) ^ 2
	local spaceId = "space_" .. space.space.system
	for i = #bubble.entities, 1, -1 do
		local e = bubble.entities[i]
		if e and P.selected(e) and not e.dead and not e.removed and e.body and not e.body:isDestroyed() then
			local x, y = e.body:getPosition()
			if x * x + y * y > out2 and not busyObject(bubble, e) then
				moveObject(bubble, space, spaceId, e, -cx, -cy, -vx, -vy)
			end
		end
	end
	for i = #space.entities, 1, -1 do
		local e = space.entities[i]
		if e and P.selected(e) and not e.dead and not e.removed and e.body and not e.body:isDestroyed() then
			local x, y = e.body:getPosition()
			if (x - cx) ^ 2 + (y - cy) ^ 2 < in2 and not busyObject(space, e) then
				moveObject(space, bubble, bubbleId, e, cx, cy, vx, vy)
			end
		end
	end
end

function Game:exchangeEdgeObjects()
	if self.sideScene or not self.universe then return end
	local clock = self.universe.clock
	if self.space then
		for id, side in pairs(self.space.sides) do
			if side.scene and Fields[id] then
				local vx, vy = Fields.bodyVelocity(id, clock)
				exchange(self, side.scene, id, side.x, side.y, vx, vy)
			end
		end
	elseif self.spaceTrail and self.spaceTrail.scene and self.spaceTrail.scene.space then
		local t = self.spaceTrail
		local vx, vy = Fields.bodyVelocity(self.fieldId, clock)
		exchange(t.scene, self, self.fieldId, -t.x, -t.y, vx, vy)
	end
end

-- Each frame: build what's coming up, a slice at a time, and let go of
-- what's well behind.
function Game:updateSpaceStaging()
	if self.sideScene then return end
	local p = self.player
	local x, y
	if p and not p.dead and p.body and not p.body:isDestroyed() then x, y = p.body:getPosition()
	else x, y = self.camera.x, self.camera.y end
	local ahead, behind = viewAhead(self), viewAhead(self) + T.laneDropBehind
	local clock = self.universe.clock
	if self.space then
		self:placeBuoys()
		sweep(self)
		self:updateRing(x, y)
		local here = {}
		for _, id in ipairs(Fields.systemBubbles(self.space.system, clock)) do
			here[id] = true
			local cx, cy = Fields.bodyCenter(id, clock)
			local d = sqrt((x - cx) ^ 2 + (y - cy) ^ 2) - Fields[id].radius
			local side = self.space.sides[id]
			if side then side.x, side.y = cx, cy end
			if d < ahead then
				if not side then
					side = { stage = self:stageField(id), x = cx, y = cy }
					self.space.sides[id] = side
				end
				if not side.scene and not side.failed and Game.advanceStage(side.stage, T.laneStageBudget) then
					side.scene, side.failed = side.stage.scene, side.stage.failed
					if side.scene then side.scene.time = self.time end
				end
			elseif side and d > behind then
				if side.scene then side.scene:releaseScene() end
				self.space.sides[id] = nil
			end
		end
		-- a cycler that has left the space goes with it
		for id, side in pairs(self.space.sides) do
			if not here[id] then
				if side.scene then side.scene:releaseScene() end
				self.space.sides[id] = nil
			end
		end
		return
	end
	local planet = Fields.systemOf(self.fieldId)
	-- Aboard a cycler's map the space it was in goes when the pass ends,
	-- and the next stop's comes up when the next pass begins.
	local t0 = self.spaceTrail
	if t0 and t0.scene.space and t0.scene.space.system ~= planet then
		t0.scene:releaseScene()
		self.spaceTrail = nil
	end
	if self.spaceStage and self.spaceStage.planet ~= planet then self.spaceStage = nil end
	if not planet then return end
	local d = self.arenaRadius - sqrt(x * x + y * y)
	-- Aboard a passing cycler the space is kept the whole pass, wherever
	-- you are on the hull's map: you see the ships out there, and the
	-- ones flying in to board cross in in sight instead of turning up on
	-- the berths.
	if Fields[self.fieldId] and Fields[self.fieldId].cycler then d = 0 end
	local cx, cy = Fields.bodyCenter(self.fieldId, clock)
	local t = self.spaceTrail
	if t then
		-- the space slides past as this map rides round the wheel
		t.x, t.y = -cx, -cy
		t.scene:placeBuoys()
		sweep(t.scene)
		t.scene:updateRing(x - t.x, y - t.y)
		if d > behind then
			t.scene:releaseScene()
			self.spaceTrail = nil
		end
		return
	end
	if d < ahead then
		local st = self.spaceStage
		if not st then
			st = { stage = self:stageField(spaceId(planet)), planet = planet }
			self.spaceStage = st
		end
		st.x, st.y = -cx, -cy
		if Game.advanceStage(st.stage, T.laneStageBudget) then
			self.spaceStage = nil
			if st.stage.scene then
				st.stage.scene.time = self.time
				self.spaceTrail = { scene = st.stage.scene, x = st.x, y = st.y }
			end
		end
	elseif self.spaceStage and d > behind then
		self.spaceStage = nil
	end
end

-- Finish building a stage now (you got there first).
local function finish(stage)
	while not Game.advanceStage(stage, 1) do end
	return stage.scene
end

-- Hand the player from this game into `scene`, which sits at (ox, oy) from
-- here (its coordinates + offset = ours) and moves at (ovx, ovy). Only your
-- ship and the camera move; this game becomes a side scene, which is
-- returned.
local function handoff(game, id, scene, ox, oy, ovx, ovy)
	local p = game.player
	local px, py = p.body:getPosition()
	local vx, vy = p.body:getLinearVelocity()
	local at = { x = px - ox, y = py - oy, angle = p.body:getAngle(), vx = vx - ovx, vy = vy - ovy }
	local spin = p.body:getAngularVelocity()
	local carry = game:carryFlight(p)
	local record = Ship.record(p)
	local camX, camY = game.camera.x, game.camera.y
	local effects = game.effects
	local behind = game:retainField()
	behind.pendingSpace, behind.spaceTrail, behind.spaceStage = nil, nil, nil
	game:loadField(id, { player = record, at = at, prepared = scene, retain = true, quiet = true, deferALife = true })
	p = game.player
	p.body:setAngularVelocity(spin)
	game:restoreFlight(p, carry, -ox, -oy)
	game.inputTranslation = { x = -ox, y = -oy }
	game.camera.x, game.camera.y = camX - ox, camY - oy
	game.camera.backgroundX = (behind.camera.backgroundX or 0) + ox
	game.camera.backgroundY = (behind.camera.backgroundY or 0) + oy
	for _, fx in ipairs(effects or {}) do
		if fx.x then fx.x, fx.y = fx.x - ox, fx.y - oy; table.insert(game.effects, fx) end
	end
	return behind
end

-- Across a bubble's edge: "out" into the space from the map you're in, or
-- into map `id` from the space.
function Game:crossSpace(to)
	if busy(self) then return end
	local clock = self.universe.clock
	if to == "out" then
		local planet = Fields.systemOf(self.fieldId)
		if not planet then return end
		local here = self.fieldId
		local cx, cy = Fields.bodyCenter(here, clock)
		local t = self.spaceTrail
		local scene = t and t.scene
		if not scene then
			local st = self.spaceStage or { stage = self:stageField(spaceId(planet)) }
			scene = finish(st.stage)
			if not scene then return end
		end
		self.spaceTrail, self.spaceStage = nil, nil
		-- the space sits at -c from this map
		local vx, vy = Fields.bodyVelocity(here, clock)
		local bubble = handoff(self, spaceId(planet), scene, -cx, -cy, -vx, -vy)
		self.space.sides[here] = { scene = bubble, x = cx, y = cy }
	else
		local side = self.space and self.space.sides[to]
		if not side then
			local cx, cy = Fields.bodyCenter(to, clock)
			side = { stage = self:stageField(to), x = cx, y = cy }
		end
		local scene = side.scene or finish(side.stage)
		if not scene then return end
		-- the other bubbles go; the space stays behind you a while
		for id, s in pairs(self.space.sides) do
			if id ~= to and s.scene then s.scene:releaseScene() end
			self.space.sides[id] = nil
		end
		local cx, cy = Fields.bodyCenter(to, clock)
		local vx, vy = Fields.bodyVelocity(to, clock)
		local space = handoff(self, to, scene, cx, cy, vx, vy)
		-- (keeping its streamed rock: without it the space had no ring
		-- left when you came back out)
		space.space = { system = space.space.system, sides = {}, ring = space.space.ring }
		self.spaceTrail = { scene = space, x = -cx, y = -cy }
	end
	-- name the space you're now in (src/hud.lua fades it in and out)
	local F = Fields[self.fieldId]
	local name = F and F.space and (Fields[F.space].name .. " system") or (F and F.name)
	if name then self.placeTitle = { text = name, at = love.timer.getTime() } end
	self:updateALife(true)
end

-- Where to write a save made out in space: the nearest bubble's map, with
-- you where you are relative to it (outside its edge), and how fast that
-- map is moving.
function Game:spaceSaveFrame()
	if not self.space then return end
	local p = self.player
	local x, y = 0, 0
	if p and p.body and not p.body:isDestroyed() then x, y = p.body:getPosition() end
	local best, bx, by, bd
	for _, id in ipairs(Fields.systemBodies(self.space.system, true)) do
		local cx, cy = Fields.bodyCenter(id, self.universe.clock)
		local d = (x - cx) ^ 2 + (y - cy) ^ 2 - Fields[id].radius ^ 2
		if not bd or d < bd then best, bx, by, bd = id, cx, cy, d end
	end
	return best, bx, by, Fields.bodyVelocity(best, self.universe.clock)
end

-- The space's side scenes join the lane's (src/side_maps.lua).
Sides.register("space", function(game) return game.space or game.spaceTrail end, function(game, list) Game.spaceSides(game, list) end)

end
