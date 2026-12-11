--[[
	The main menu's backdrop: a small planetoid with rocks and a few
	satellites circling it over a still star field. Pure decoration, built
	from its own seed and drawn with plain shapes, so it needs no content,
	save or game (the menu shows before any of those load).
]]
local Scene = {}

local lg = love.graphics
local stars, rocks, sats, craters, time

local function build()
	local rng = love.math.newRandomGenerator(7)
	stars = {}
	for i = 1, 260 do
		stars[i] = { rng:random(), rng:random(), rng:random() * .6 + .15, rng:random() < .08 and 2 or 1 }
	end
	craters = {}
	for i = 1, 9 do
		local a, d = rng:random() * math.pi * 2, rng:random() ^ .7 * .75
		craters[i] = { math.cos(a) * d, math.sin(a) * d, rng:random() * .14 + .05 }
	end
	-- rocks in a loose band; inner ones go round faster
	rocks = {}
	for i = 1, 70 do
		local r = 1.55 + rng:random() * .9 + (rng:random() < .2 and rng:random() * .8 or 0)
		local pts, n, s = {}, rng:random(5, 8), rng:random() * .05 + .015
		for k = 1, n do
			local a = k / n * math.pi * 2
			local m = s * (.65 + rng:random() * .5)
			pts[#pts + 1], pts[#pts + 2] = math.cos(a) * m, math.sin(a) * m
		end
		rocks[i] = { r = r, a = rng:random() * math.pi * 2, w = .06 / r ^ 1.5, spin = (rng:random() - .5) * 1.2,
			pts = pts, shade = .32 + rng:random() * .25 }
	end
	sats = {}
	for i = 1, 4 do
		local r = 1.35 + i * .42
		sats[i] = { r = r, a = rng:random() * math.pi * 2, w = .14 / r ^ 1.5 * (i % 2 == 0 and -1 or 1),
			tilt = rng:random() * math.pi, size = .028 + rng:random() * .015, blink = rng:random() * 3 }
	end
	time = 0
end

function Scene.update(dt)
	if not stars then build() end
	time = time + dt
end

function Scene.draw()
	if not stars then build() end
	local w, h = lg.getDimensions()
	for _, s in ipairs(stars) do
		lg.setColor(.75, .82, 1, s[3])
		lg.rectangle("fill", math.floor(s[1] * w), math.floor(s[2] * h), s[4], s[4])
	end
	-- the planetoid sits low and to the right, clear of the title and buttons
	local R = h * .2
	local cx, cy = w * .8, h * .78
	local flat = .38                          -- orbits seen at a slant
	local function orbit(r, a) return cx + math.cos(a) * r * R, cy + math.sin(a) * r * R * flat, math.sin(a) end

	local function drawRock(k)
		local x, y = orbit(k.r, k.a + time * k.w)
		lg.push(); lg.translate(x, y); lg.rotate(k.a * 3 + time * k.spin); lg.scale(R)
		lg.setColor(k.shade, k.shade * .95, k.shade * .9)
		lg.polygon("fill", k.pts)
		lg.pop()
	end
	local function drawSat(s)
		local x, y = orbit(s.r, s.a + time * s.w)
		local z = s.size * R
		lg.push(); lg.translate(x, y); lg.rotate(s.tilt + time * .15)
		lg.setColor(.35, .5, .75)
		lg.rectangle("fill", -z * 3.2, -z * .45, z * 2.2, z * .9)
		lg.rectangle("fill", z * 1, -z * .45, z * 2.2, z * .9)
		lg.setColor(.78, .8, .82)
		lg.rectangle("fill", -z * .7, -z * .7, z * 1.4, z * 1.4)
		if (time + s.blink) % 2.4 < .15 then
			lg.setColor(1, .35, .3); lg.circle("fill", 0, -z * .9, math.max(1.5, z * .25))
		end
		lg.pop()
	end

	-- the far half of each orbit goes behind the planetoid
	local function pass(front)
		for _, k in ipairs(rocks) do
			local _, _, s = orbit(k.r, k.a + time * k.w)
			if (s > 0) == front then drawRock(k) end
		end
		for _, s in ipairs(sats) do
			local _, _, z = orbit(s.r, s.a + time * s.w)
			if (z > 0) == front then drawSat(s) end
		end
	end
	pass(false)
	lg.setColor(.3, .27, .25)
	lg.circle("fill", cx, cy, R, 64)
	lg.stencil(function() lg.circle("fill", cx, cy, R, 64) end, "replace", 1)
	lg.setStencilTest("greater", 0)
	for _, c in ipairs(craters) do
		lg.setColor(.22, .2, .19); lg.circle("fill", cx + c[1] * R, cy + c[2] * R, c[3] * R, 24)
		lg.setColor(.36, .33, .3); lg.circle("fill", cx + c[1] * R - c[3] * R * .2, cy + c[2] * R - c[3] * R * .2, c[3] * R * .7, 24)
	end
	-- light from the upper left: shade the far side
	lg.setColor(0, 0, 0, .42)
	lg.circle("fill", cx + R * .55, cy + R * .45, R * 1.05, 64)
	lg.setStencilTest()
	pass(true)
	lg.setColor(1, 1, 1)
end

return Scene
