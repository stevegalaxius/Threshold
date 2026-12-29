--[[
	How a cycler looks under way: its engine plumes, and its hull seen from
	far off in a planet's space. Drawing only; what the engines are doing
	comes from the schedule (Cyclers.engines).

	A hull is an ordinary station design (data/stations/cycler_*.lua). Its
	bells are parts with role = "engine" (they burn aft, toward -x) or
	"retro" (ahead, toward +x), and each plume comes out of the part's mouth,
	its furthest edge that way, as wide as that edge. So moving or resizing
	a bell in the F2 editor moves its plume.
]]
local T = require("src.tuning")
local Common = require("src.render_common")
local Light = require("src.render_light")
local HullShape = require("src.hullshape")
local lg = love.graphics
local min, max, sin, sqrt = math.min, math.max, math.sin, math.sqrt

local Look = {}

-- layers of a plume: how wide (times the mouth), how long, colour, strength
local LAYERS = {
	{ 1.9, 1, { 0.16, 0.34, 1 }, 0.3 },
	{ 1.15, 0.8, { 0.3, 0.62, 1 }, 0.55 },
	{ 0.55, 0.5, { 0.85, 0.95, 1 }, 0.95 },
}

-- Where a bell part's plume starts: x, y, half-width, and which way (-1 aft).
function Look.mouth(part)
	local dir = part.role == "engine" and -1 or part.role == "retro" and 1
	if not dir then return nil end
	local s, far = part.shape, -math.huge
	for k = 1, #s, 2 do far = max(far, s[k] * dir) end
	local y1, y2 = math.huge, -math.huge
	for k = 1, #s, 2 do
		if s[k] * dir > far - 2 then y1, y2 = min(y1, s[k + 1]), max(y2, s[k + 1]) end
	end
	return far * dir, (y1 + y2) / 2, max(4, (y2 - y1) / 2), dir
end

-- One plume as a mesh, 1 long and 1 to a side, fading along and across.
local plumeMesh
local function mesh()
	if plumeMesh then return plumeMesh end
	local v, map, n = {}, {}, 14
	for i = 0, n do
		local u = i / n
		local w, a = (0.62 + 0.5 * sqrt(u)) * (1 - 0.75 * u ^ 3), (1 - u) ^ 1.7
		v[#v + 1] = { u, -w, 0, 0, 1, 1, 1, 0 }
		v[#v + 1] = { u, 0, 0, 0, 1, 1, 1, a }
		v[#v + 1] = { u, w, 0, 0, 1, 1, 1, 0 }
	end
	for i = 0, n - 1 do
		for _, k in ipairs({ 1, 2, 4, 2, 5, 4, 2, 3, 5, 3, 6, 5 }) do map[#map + 1] = i * 3 + k end
	end
	plumeMesh = lg.newMesh(v, "triangles", "static")
	plumeMesh:setVertexMap(map)
	return plumeMesh
end

-- A bell's plume at burn (0 to 1), in the hull's own frame.
function Look.plume(part, burn, time)
	if burn <= 0.01 then return end
	local x, y, w, dir = Look.mouth(part)
	if not x then return end
	local m = mesh()
	local flicker = 1 + 0.04 * sin(time * 41 + y)
	-- (a braking bell is small for the push it gives, so its plume is wider)
	local len, k = w * (3 + 13 * burn) * flicker, 0.45 + 0.55 * burn
	if dir > 0 then w, len, k = w * 1.5, w * 18 * burn * flicker, burn end
	lg.setBlendMode("add")
	for _, l in ipairs(LAYERS) do
		lg.setColor(l[3][1], l[3][2], l[3][3], l[4] * k)
		lg.draw(m, x, y, 0, dir * len * l[2], w * l[1])
	end
	lg.setColor(0.6, 0.8, 1, 0.8 * k)
	lg.ellipse("fill", x, y, w * 0.3, w * 0.85)
	lg.setBlendMode("alpha")
end

-- Every plume of a hull (def, its station design; id, its map).
function Look.plumes(def, id, clock, time)
	local main, braking = require("src.cyclers").engines(id, clock)
	for _, part in ipairs(def.parts) do
		if part.role == "engine" then Look.plume(part, main, time)
		elseif part.role == "retro" then Look.plume(part, braking, time) end
	end
end

-- The whole hull at x, y, as seen out in the space it's passing.
function Look.drawFar(id, x, y, clock, time)
	local def = require("src.locations").stationDefinition("station:" .. id)
	local screenPx = Common.screenPx
	local scale = max(1, T.cyclerFarSize * screenPx / (2 * def.radius))
	lg.push()
	lg.translate(x, y)
	lg.rotate(require("src.cyclers").course(id, clock))
	lg.scale(scale)
	local px = screenPx / scale
	Look.plumes(def, id, clock, time)
	local col = def.color or { 0.55, 0.63, 0.74 }
	-- (small on screen, the outlines thin so the shape isn't all line)
	local line = max(2, min(1.5, def.radius / px / 60) * px)
	-- windows and lamps would be nothing but speckle on a hull this small
	local lamps = def.radius / px > 60
	local function draw(parts, ox, oy)
		Light.drawHull(def, col, 0.37, line, px, parts, ox, oy)
		if lamps then HullShape.drawLights(def, time, px, parts, ox, oy) end
	end
	local function rotors(over)
		for name, r in pairs(def.rotors or {}) do
			if (r.over or false) == over then
				lg.push()
				lg.translate(r.x or 0, r.y or 0)
				lg.rotate((r.spin or 0) * clock)
				draw(def.rotorParts[name], r.x or 0, r.y or 0)
				lg.pop()
			end
		end
	end
	rotors(false)
	draw(def.staticParts or def.parts)
	rotors(true)
	lg.pop()
end

return Look
