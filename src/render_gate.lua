--[[
	Drawing a planet's acceleration gate (src/deadspace.lua): not a mass
	driver's rails but a line of hoops standing in open space, seen from
	above as pairs of claws, with a broken ring turning round the middle one.
	The way in is lit behind the breech like a driver's.

	Called from src/render.lua: require("src.render_gate")(game, entity).
]]
local T = require("src.tuning")
local Light = require("src.render_light")
local Common = require("src.render_common")
local Pose = require("src.render_pose")
local lg = love.graphics
local pi, cos, sin, max, floor = math.pi, math.cos, math.sin, math.max, math.floor

local PAINT = { 0.56, 0.56, 0.72 }
local HOOPS = 5
local frame, ring

local function build(len, hw)
	local parts = {}
	local function both(shape, layer, shade)
		for side = -1, 1, 2 do
			local p = { layer = layer, shade = shade }
			for i = 1, #shape, 2 do p[i], p[i + 1] = shape[i], shape[i + 1] * side end
			parts[#parts + 1] = p
		end
	end
	-- the spines that hold the hoops in line
	both({ -120, hw * 1.35, len * 0.5, hw * 1.75, len, hw * 1.2, len, hw * 1.36, len * 0.5, hw * 2, -120, hw * 1.62 }, "detail", 0.7)
	-- the hoops: a claw each side, the tallest in the middle, leaning forward
	for k = 0, HOOPS - 1 do
		local x = len * k / (HOOPS - 1)
		local grow = 1 + 0.55 * sin(pi * k / (HOOPS - 1))
		local w = 62 * grow
		both({ x - w, hw * 1.2, x - w * 0.2, hw * 0.92, x + w, hw * 1.05, x + w * 0.9, hw * 2.05 * grow, x + w * 0.1, hw * 2.4 * grow, x - w * 0.8, hw * 1.9 * grow })
	end
	-- the breech: two long horns reaching back to either side of the way in
	both({ -420, hw * 2.5, -340, hw * 2.05, -60, hw * 1.15, 40, hw * 1.2, 60, hw * 2.1, -120, hw * 2.4 })
	both({ -300, hw * 2.2, -110, hw * 1.55, -90, hw * 1.75, -280, hw * 2.35 }, "detail", 1.15)
	return Light.build("deep_gate", parts, true)
end

-- The broken ring: four arcs with room between them for the hoop.
local function buildRing(r)
	local parts = {}
	for k = 0, 3 do
		local a0, a1 = k * pi / 2 + 0.3, (k + 1) * pi / 2 - 0.3
		for j = 0, 3 do
			local a, b = a0 + (a1 - a0) * j / 4, a0 + (a1 - a0) * (j + 1) / 4
			local r0, r1 = r * 0.9, r * ((j == 0 or j == 3) and 1 or 1.05)
			parts[#parts + 1] = { cos(a) * r0, sin(a) * r0, cos(a) * r1, sin(a) * r1, cos(b) * r1, sin(b) * r1, cos(b) * r0, sin(b) * r0 }
		end
	end
	return Light.build("deep_gate_ring", parts, true)
end

return function(game, e)
	local len, hw = e.barrel, e.hw
	frame = frame or build(len, hw)
	local R = hw * 5.2
	ring = ring or buildRing(R)
	local x, y = Pose.position(e)
	x, y = x - cos(e.angle) * len / 2, y - sin(e.angle) * len / 2
	local px = Common.screenPx
	local p = e.driverShip
	local firing = p and not p.dead and p.launch and p.launch.driver == e
	local busy = firing or p and p.driverTractor or game.driverMenu and game.driverMenu.driver == e
	local c = e.color
	lg.push()
	lg.translate(x, y)
	lg.rotate(e.angle)
	-- the ring, slow until it fires
	e.ringTurn = (e.ringTurn or 0) + max(0, math.min(0.1, game.time - (e.ringAt or game.time))) * (firing and 2.6 or 0.12)
	e.ringAt = game.time
	lg.push()
	lg.translate(len / 2, 0)
	lg.rotate(e.ringTurn)
	Light.drawHull(ring, PAINT, 0.3, Common.outline(2), px)
	lg.setColor(c[1], c[2], c[3], firing and 1 or 0.6)
	lg.setLineWidth(max(6, 1.5 * px))
	for k = 0, 3 do lg.arc("line", "open", 0, 0, R * 0.86, k * pi / 2 + 0.42, (k + 1) * pi / 2 - 0.42, 12) end
	lg.pop()
	-- the field in each hoop, a pulse running up them the way it fires
	lg.setBlendMode("add")
	local rate = firing and 3.2 or busy and 1.4 or 0.5
	for k = 0, HOOPS - 1 do
		local t = (game.time * rate - k / HOOPS) % 1
		local a = 0.16 + 0.75 * max(0, 1 - t * 2.2)
		local hx, w = len * k / (HOOPS - 1), 26
		lg.setColor(c[1], c[2], c[3], a * 0.35)
		lg.ellipse("fill", hx, 0, w * 2.4, hw * 0.98)
		lg.setColor(c[1], c[2], c[3], a)
		lg.ellipse("fill", hx, 0, w * 0.45, hw * 0.94)
	end
	lg.setBlendMode("alpha")
	Light.drawHull(frame, PAINT, 0.34, Common.outline(2), px)
	-- the way in: lights along both edges, strobes chasing in to the breech
	local lr = max(7, 3 * px)
	local zw = e.zoneWidth
	local n = floor(e.zone / 110)
	for i = 0, busy and -1 or n do
		local lx = -200 - i * 110
		local fade = 1 - i / (n + 1) * 0.6
		lg.setColor(c[1], c[2], c[3], 0.85 * fade)
		lg.circle("fill", lx, zw, lr)
		lg.circle("fill", lx, -zw, lr)
		local on = (game.time * 1.3 + i / n) % 1 < 0.14
		lg.setColor(1, 1, 1, (on and 1 or 0.12) * fade)
		lg.circle("fill", lx, 0, on and lr * 1.7 or lr)
	end
	lg.pop()
end
