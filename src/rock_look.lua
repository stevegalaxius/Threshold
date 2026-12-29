--[[
	Lit rock and ice: the faces inside a rock's outline.

	A loose rock is a convex polygon. Here it gets a hump: a ring of faces
	sloping up from its edge, and a crown of smaller ones meeting at a peak.
	Each face is one flat colour, by how squarely it looks at the sun
	(Light.SUN), so rocks turn through the light like hulls do, and break up
	into faces like the cut stones they are (src/rock_chips.lua).

	Faces are plain filled polygons, not meshes: those batch into one draw
	call however many rocks are on screen. Nothing here touches the game's
	random numbers.

	  RockLook.draw(...)       fill a loose rock (render.lua draws its outline)
	  RockLook.giant(e)        a mesh for a giant asteroid, its light baked in
	                           (they never turn)
]]
local Light = require("src.render_light")
local lg = love.graphics
local noise = love.math.noise
local sqrt, max, min, cos, sin, pi, abs, floor = math.sqrt, math.max, math.min, math.cos, math.sin, math.pi, math.abs, math.floor

local RockLook = {}

-- On-screen radius (px) under which a rock is one flat colour, and under
-- which its crown is one flat face.
local FLAT, PLAIN = 5, 14

local SX, SY, SZ
do
	local s = Light.SUN
	local l = sqrt(s[1] ^ 2 + s[2] ^ 2 + s[3] ^ 2)
	SX, SY, SZ = s[1] / l, s[2] / l, s[3] / l
end

-- the normal of a triangle in space, facing the viewer
local function normal(ax, ay, az, bx, by, bz, cx, cy, cz)
	local ux, uy, uz, vx, vy, vz = bx - ax, by - ay, bz - az, cx - ax, cy - ay, cz - az
	local x, y, z = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
	local l = sqrt(x * x + y * y + z * z)
	if l < 1e-9 then return 0, 0, 1 end
	if z < 0 then l = -l end
	return x / l, y / l, z / l
end

-- How each kind catches the light: the shade facing away, how much the sun
-- adds, and how hard a face square to it flares.
local LOOK = {
	rock = { dark = 0.42, sun = 1.75, flare = 0 },
	ice = { dark = 0.62, sun = 1.15, flare = 0.4 },
	junk = { dark = 0.35, sun = 1.5, flare = 0.35 },
}

local faces = setmetatable({}, { __mode = "k" })   -- by the rock's outline: a cut makes a new one

local function build(e)
	local v, R = e.verts, e.radius0 or e.radius
	local n = #v / 2
	local seed = ((e.id or 1) * 0.618034) % 1 * 200
	local cx, cy = 0, 0
	for i = 1, #v, 2 do cx, cy = cx + v[i] / n, cy + v[i + 1] / n end
	local out = { inner = {}, n = n }
	local inner, h = out.inner, {}
	-- (worked out from the direction, so a rock keeps its faces as it's cut)
	for i = 1, n do
		local dx, dy = v[i * 2 - 1] - cx, v[i * 2] - cy
		local l = max(1e-6, sqrt(dx * dx + dy * dy))
		local ux, uy = dx / l, dy / l
		local k = 0.42 + 0.36 * noise(ux * 1.7 + seed, uy * 1.7 + 7)
		inner[i * 2 - 1], inner[i * 2] = cx + dx * k, cy + dy * k
		h[i] = R * (0.30 + 0.22 * noise(ux * 2.3 + 31, uy * 2.3 + seed))
	end
	local px = cx + (noise(seed, 3.3) - 0.5) * R * 0.35
	local py = cy + (noise(seed, 8.1) - 0.5) * R * 0.35
	local ph = R * 0.52
	for i = 1, n do
		local j = i % n + 1
		local ax, ay, bx, by = v[i * 2 - 1], v[i * 2], v[j * 2 - 1], v[j * 2]
		local ix, iy, jx, jy = inner[i * 2 - 1], inner[i * 2], inner[j * 2 - 1], inner[j * 2]
		local x, y, z = normal(ax, ay, 0, bx, by, 0, (ix + jx) / 2, (iy + jy) / 2, (h[i] + h[j]) / 2)
		out[i] = { ax, ay, bx, by, jx, jy, ix, iy, nx = x, ny = y, nz = z, tone = 0.92 + 0.16 * noise(i * 1.7, seed) }
		x, y, z = normal(ix, iy, h[i], jx, jy, h[j], px, py, ph)
		out[n + i] = { ix, iy, jx, jy, px, py, nx = x, ny = y, nz = z, tone = 0.92 + 0.16 * noise(i * 1.7 + 50, seed) }
	end
	return out
end

local quad, tri, ring = { 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 }, {}

-- Fill rock e at x, y (c, s: the cosine and sine of its turn) in r, g, b.
-- px: world units to a screen pixel. rust: a second colour some faces lean
-- toward. False when it's too small to have faces.
function RockLook.draw(e, x, y, c, s, r, g, b, alpha, px, rust)
	local size = e.radius / px
	if not Light.hulls or size < FLAT or not e.verts then return false end
	local f = faces[e.verts]
	if not f then f = build(e); faces[e.verts] = f end
	local look = LOOK[e.debris or "rock"] or LOOK.rock
	local dark, sun, flare = look.dark, look.sun, look.flare
	-- the sun as the rock sees it
	local sx, sy = SX * c + SY * s, SY * c - SX * s
	local n = f.n
	local function shade(nx, ny, nz, tone)
		local d = max(0, nx * sx + ny * sy + nz * SZ)
		local k = (dark + sun * d * d) * tone
		local w = flare > 0 and flare * max(0, d - 0.86) / 0.14 or 0
		local r1, g1, b1 = r, g, b
		if rust then
			local q = max(0, min(1, (tone - 0.94) * 9))
			r1, g1, b1 = r + (rust[1] - r) * q, g + (rust[2] - g) * q, b + (rust[3] - b) * q
		end
		lg.setColor(r1 * k + w, g1 * k + w, b1 * k + w, alpha and min(1, alpha * (0.75 + 0.5 * d)) or 1)
	end
	for i = 1, size < PLAIN and n or n * 2 do
		local p = f[i]
		shade(p.nx, p.ny, p.nz, p.tone)
		local to = #p == 8 and quad or tri
		for q = 1, #p, 2 do
			local vx, vy = p[q], p[q + 1]
			to[q], to[q + 1] = x + vx * c - vy * s, y + vx * s + vy * c
		end
		lg.polygon("fill", to)
	end
	if size < PLAIN then
		local v = f.inner
		for q = 1, #v, 2 do ring[q], ring[q + 1] = x + v[q] * c - v[q + 1] * s, y + v[q] * s + v[q + 1] * c end
		for q = #v + 1, #ring do ring[q] = nil end
		shade(0, 0, 1, 1)
		lg.polygon("fill", ring)
	end
	return true
end

-- A giant asteroid: the same faces, thousands of them, over a lumpy hump
-- with its craters pressed in.
local giants = setmetatable({}, { __mode = "k" })
local RINGS = 14   -- (its rim of 6 x 14 points falls on every corner of the 28-sided outline)

local function buildGiant(e)
	local o, R = e.outline, e.radius
	local n = #o / 2
	local seed = ((e.id or 1) * 0.618034) % 1 * 200
	local function edge(a)
		-- the outline, straight between its corners as it's drawn
		local t = (a / (2 * pi) % 1) * n
		local i = floor(t) % n
		local j = (i + 1) % n
		local f = t - floor(t)
		return o[i * 2 + 1] + (o[j * 2 + 1] - o[i * 2 + 1]) * f, o[i * 2 + 2] + (o[j * 2 + 2] - o[i * 2 + 2]) * f
	end
	local function height(x, y, k)
		local z = R * 0.7 * sqrt(max(0, 1 - k * k))
		z = z + R * 0.11 * (noise(x / R * 1.6 + seed, y / R * 1.6) - 0.5)
			+ R * 0.035 * (noise(x / R * 3.6, y / R * 3.6 + seed) - 0.5)
		for _, c in ipairs(e.craters) do
			local d = sqrt((x - c[1]) ^ 2 + (y - c[2]) ^ 2) / c[3]
			if d < 1 then z = z - c[3] * 0.55 * (1 - d * d)
			elseif d < 1.5 then z = z + c[3] * 0.18 * (1.5 - d) * 2 end
		end
		return z
	end
	-- rings of 6, 12, 18... points, so the faces are all about one size
	local P = { [0] = { [0] = { 0, 0, height(0, 0, 0) } } }
	for i = 1, RINGS do
		P[i] = {}
		for j = 0, 6 * i - 1 do
			local k, a = i / RINGS, j / (6 * i) * 2 * pi
			if i < RINGS then
				k = k + (noise(i * 3.1 + seed, j * 2.7) - 0.5) * 0.8 / RINGS
				a = a + (noise(i * 2.3, j * 3.7 + seed) - 0.5) * 0.8 * 2 * pi / (6 * i)
			end
			local ex, ey = edge(a)
			P[i][j] = { ex * k, ey * k, height(ex * k, ey * k, k) }
		end
	end
	local s, v = e.shade, {}
	local function face(a, b, c)
		local x, y, z = normal(a[1], a[2], a[3], b[1], b[2], b[3], c[1], c[2], c[3])
		local d = max(0, x * SX + y * SY + z * SZ)
		local mx, my = (a[1] + b[1] + c[1]) / 3 / R, (a[2] + b[2] + c[2]) / 3 / R
		-- broad patches of browner and greyer stone
		local q = noise(mx * 2.2 + seed, my * 2.2 + 40)
		local k = (0.42 + 1.75 * d * d) * s * (0.9 + 0.2 * noise(mx * 30, my * 30))
		local r, g, b1 = (0.25 + 0.05 * q) * k, 0.245 * k, (0.275 - 0.06 * q) * k
		for _, p in ipairs({ a, b, c }) do v[#v + 1] = { p[1], p[2], 0, 0, r, g, b1, 1 } end
	end
	for i = 0, RINGS - 1 do
		local function near(q, j) return P[i][i == 0 and 0 or (q * i + j) % (6 * i)] end
		local function far(q, j) return P[i + 1][(q * (i + 1) + j) % (6 * (i + 1))] end
		for q = 0, 5 do
			for j = 0, i do
				face(far(q, j), far(q, j + 1), near(q, j))
				if j < i then face(near(q, j), near(q, j + 1), far(q, j + 1)) end
			end
		end
	end
	return lg.newMesh(v, "triangles", "static")
end

function RockLook.giant(e)
	if not Light.hulls then return nil end
	local m = giants[e]
	if m == nil then
		m = buildGiant(e)
		giants[e] = m
	end
	return m
end

return RockLook
