-- A floating origin for Box2D. Box2D keeps positions in 32-bit floats,
-- which out at Jupiter's edge (500k px and more) step in 0.03 px and
-- worse: a ship drifting at a few px/s there moves in jerks, or not at
-- all past 1M px. Game code keeps working in true coordinates (Lua
-- doubles); this module wraps the few LÖVE physics calls that take or
-- give a world point so each world's bodies are stored relative to that
-- world's own origin, and FO.rebase moves the origin under the player
-- when they stray far from it.
--
-- A world nobody has rebased has origin 0,0, and every wrapped call then
-- goes straight through to LÖVE's own, so maps that never rebase pay
-- almost nothing.
local T = require('src.tuning')
local FO = {}

local origins = setmetatable({}, { __mode = 'k' })   -- world -> {x, y}
local any = false

function FO.origin(world)
	local o = origins[world]
	if o then return o[1], o[2] end
	return 0, 0
end

local installed = false
function FO.install()
	if installed then return end
	installed = true
	-- (one throwaway world and body to reach the shared type metatables)
	local w = love.physics.newWorld(0, 0, false)
	local b = love.physics.newBody(w, 0, 0, 'dynamic')
	local f = love.physics.newFixture(b, love.physics.newCircleShape(1))
	local Body = getmetatable(b).__index
	local World = getmetatable(w).__index
	local Fixture = getmetatable(f).__index
	local Physics = love.physics

	local function off(world)
		local o = origins[world]
		if o then return o[1], o[2] end
		return 0, 0
	end
	local function offB(body) return off(body:getWorld()) end

	local getPosition, setPosition = Body.getPosition, Body.setPosition
	local getX, getY = Body.getX, Body.getY
	local setTransform = Body.setTransform
	local getWorldPoint, getWorldPoints, getLocalPoint = Body.getWorldPoint, Body.getWorldPoints, Body.getLocalPoint
	local velAt = Body.getLinearVelocityFromWorldPoint
	local applyForce, applyLinearImpulse = Body.applyForce, Body.applyLinearImpulse
	local query, rayCast = World.queryBoundingBox, World.rayCast
	local testPoint, fixRay = Fixture.testPoint, Fixture.rayCast
	local newBody = Physics.newBody
	FO.rawSetPosition = setPosition
	FO.rawGetPosition = getPosition

	function Body.getPosition(body)
		local x, y = getPosition(body)
		if not any then return x, y end
		local ox, oy = offB(body)
		return x + ox, y + oy
	end
	function Body.getX(body)
		if not any then return getX(body) end
		local ox = offB(body)
		return getX(body) + ox
	end
	function Body.getY(body)
		if not any then return getY(body) end
		local _, oy = offB(body)
		return getY(body) + oy
	end
	function Body.setPosition(body, x, y)
		if not any then return setPosition(body, x, y) end
		local ox, oy = offB(body)
		return setPosition(body, x - ox, y - oy)
	end
	function Body.setTransform(body, x, y, a)
		local ox, oy = 0, 0
		if any then ox, oy = offB(body) end
		if a == nil then return setTransform(body, x - ox, y - oy) end
		return setTransform(body, x - ox, y - oy, a)
	end
	function Body.getWorldPoint(body, lx, ly)
		local x, y = getWorldPoint(body, lx, ly)
		if not any then return x, y end
		local ox, oy = offB(body)
		return x + ox, y + oy
	end
	function Body.getWorldPoints(body, ...)
		if not any then return getWorldPoints(body, ...) end
		local ox, oy = offB(body)
		local p = { getWorldPoints(body, ...) }
		for i = 1, #p, 2 do p[i], p[i + 1] = p[i] + ox, p[i + 1] + oy end
		return unpack(p)
	end
	function Body.getLocalPoint(body, x, y)
		if not any then return getLocalPoint(body, x, y) end
		local ox, oy = offB(body)
		return getLocalPoint(body, x - ox, y - oy)
	end
	function Body.getLinearVelocityFromWorldPoint(body, x, y)
		if not any then return velAt(body, x, y) end
		local ox, oy = offB(body)
		return velAt(body, x - ox, y - oy)
	end
	function Body.applyForce(body, fx, fy, x, y)
		if not x then return applyForce(body, fx, fy) end
		if not any then return applyForce(body, fx, fy, x, y) end
		local ox, oy = offB(body)
		return applyForce(body, fx, fy, x - ox, y - oy)
	end
	function Body.applyLinearImpulse(body, ix, iy, x, y)
		if not x then return applyLinearImpulse(body, ix, iy) end
		if not any then return applyLinearImpulse(body, ix, iy, x, y) end
		local ox, oy = offB(body)
		return applyLinearImpulse(body, ix, iy, x - ox, y - oy)
	end
	function World.queryBoundingBox(world, x1, y1, x2, y2, cb)
		if not any then return query(world, x1, y1, x2, y2, cb) end
		local ox, oy = off(world)
		return query(world, x1 - ox, y1 - oy, x2 - ox, y2 - oy, cb)
	end
	function World.rayCast(world, x1, y1, x2, y2, cb)
		if not any then return rayCast(world, x1, y1, x2, y2, cb) end
		local ox, oy = off(world)
		return rayCast(world, x1 - ox, y1 - oy, x2 - ox, y2 - oy, function(fix, x, y, nx, ny, frac)
			return cb(fix, x + ox, y + oy, nx, ny, frac)
		end)
	end
	function Fixture.testPoint(fix, x, y)
		if not any then return testPoint(fix, x, y) end
		local ox, oy = offB(fix:getBody())
		return testPoint(fix, x - ox, y - oy)
	end
	function Fixture.rayCast(fix, x1, y1, x2, y2, ...)
		if not any then return fixRay(fix, x1, y1, x2, y2, ...) end
		local ox, oy = offB(fix:getBody())
		return fixRay(fix, x1 - ox, y1 - oy, x2 - ox, y2 - oy, ...)
	end
	function Physics.newBody(world, x, y, kind)
		if not x then return newBody(world) end
		local ox, oy = 0, 0
		if any then ox, oy = off(world) end
		if kind == nil then return newBody(world, x - ox, (y or 0) - oy) end
		return newBody(world, x - ox, (y or 0) - oy, kind)
	end
	-- (contact points come from the contact; it has no world of its own,
	-- so it's asked through its first fixture's body)
	local c
	w:setCallbacks(function(_, _, contact) c = contact end)
	local b2 = love.physics.newBody(w, 0.5, 0, 'dynamic')
	love.physics.newFixture(b2, love.physics.newCircleShape(1))
	w:update(1 / 60)
	if c then
		local Contact = getmetatable(c).__index
		local getPositions = Contact.getPositions
		function Contact.getPositions(contact)
			if not any then return getPositions(contact) end
			local fa = contact:getFixtures()
			local ox, oy = offB(fa:getBody())
			local p = { getPositions(contact) }
			for i = 1, #p, 2 do p[i], p[i + 1] = p[i] + ox, p[i + 1] + oy end
			return unpack(p)
		end
	end
	w:destroy()
end

-- Move the world's origin to (x, y): every body keeps its true place.
function FO.setOrigin(world, x, y)
	local ox, oy = FO.origin(world)
	local dx, dy = x - ox, y - oy
	if dx == 0 and dy == 0 then return end
	for _, body in ipairs(world:getBodies()) do
		local bx, by = FO.rawGetPosition(body)
		FO.rawSetPosition(body, bx - dx, by - dy)
	end
	if x == 0 and y == 0 then origins[world] = nil else origins[world] = { x, y } end
	any = next(origins) ~= nil
end

-- A world about to be destroyed: drop its origin, so the wrapped calls
-- go back to the fast path once no live world is rebased.
function FO.forget(world)
	if origins[world] then origins[world] = nil; any = next(origins) ~= nil end
end
function FO.active() return any end
-- (a world dropped without FO.forget leaves the weak table once it's
-- collected; this notices, so the fast path comes back)
function FO.refresh() if any then any = next(origins) ~= nil end end

-- Re-centre on (x, y) once it's T.floatOriginRebase from the origin, on a
-- grid so the origin stays a round number.
function FO.rebase(world, x, y)
	local R = T.floatOriginRebase
	if not R or R <= 0 then return end
	local ox, oy = FO.origin(world)
	if math.abs(x - ox) < R and math.abs(y - oy) < R then return end
	local g = T.floatOriginGrid
	FO.setOrigin(world, math.floor(x / g + .5) * g, math.floor(y / g + .5) * g)
end

return FO
