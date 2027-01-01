--[[
	More steady sounds, added to src/sound/voices.lua: the layers a station or
	a stretch of space is made of (data/ambience.lua says which, and how much).
	Same form: fill(v, out, n), p1 how present.

	None of them may swell and sink slowly all at once: noise that comes and
	goes every few seconds is the sea, whatever it was meant to be. What moves
	here is small, quick, or a machine being switched on and off.
]]
local bit = require("bit")
local Synth = require("src.sound.synth")
local bxor, lshift, rshift = bit.bxor, bit.lshift, bit.rshift
local sin, cos, tan, abs, min, max, pi, exp = math.sin, math.cos, math.tan, math.abs, math.min, math.max, math.pi, math.exp
local RATE, TAU, NOISE = Synth.RATE, 2 * math.pi, 1 / 2147483648
local blep = Synth.blep

return function(Voices)

local function filter(c, q)
	local g, k = tan(pi * min(0.45, max(12, c) / RATE)), 1 / q
	local a1 = 1 / (1 + g * (g + k))
	return a1, g * a1, g * g * a1, k
end
-- 0..1 from the sound's own noise
local function roll(v) v.rng = Synth.nextRandom(v.rng); return abs(v.rng * NOISE) end
local function toward(x, goal, step) return x + max(-step, min(step, goal - x)) end

-- A band of noise added to out. s holds the filter between blocks. At a high
-- q it is nearly a note, with the unevenness of something being blown or
-- rubbed; level is made up for the width it loses.
local function band(v, s, out, n, f, q, g)
	local a1, a2, a3, k = filter(f, q)
	local x1, x2, r, was = s[1] or 0, s[2] or 0, v.rng, s[3] or g
	local step = (g - was) / n
	local up = k * (q * 1800 / f) ^ 0.5
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		was = was + step
		local t3 = r * NOISE - x2
		local t1 = a1 * x1 + a2 * t3
		x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
		out[i] = out[i] + t1 * up * was
	end
	s[1], s[2], s[3], v.rng = x1, x2, g, r
end
local function states(v, count)
	if not v.s then v.s = {}; for i = 1, count do v.s[i] = {} end end
	return v.s
end
local function clear(out, n) for i = 0, n - 1 do out[i] = 0 end end

-- A great hollow space with machinery somewhere in it: air finding the notes
-- of the hall. p2 how bright. The char moves the whole set.
local HALL = { { 1, 1, 30 }, { 1.498, 0.8, 34 }, { 2.245, 0.55, 40 }, { 3.02, 0.45, 44 }, { 4.49, 0.3, 50 }, { 5.94, 0.2, 55 } }
function Voices.hall(v, out, n)
	clear(out, n)
	local s, f = states(v, #HALL), 58 * (0.85 + 0.45 * v.char) * v.scale ^ -0.25
	for i, h in ipairs(HALL) do band(v, s[i], out, n, f * h[1], h[3], h[2] * (0.5 + 0.5 * v.p2 * i / 3) * 0.13 * v.p1) end
end

-- What open space is made of: overtones of the ship's own note (Voices.deep:
-- the same pitch for the same char), each coming up and sinking away on its
-- own over half a minute or so, so the chord is never quite the one it was.
-- There is no noise in it. Air in space, however faint, was static over
-- everything else. The louder a tone gets the more edge it has, as with
-- anything bowed. p2 is how fast you're going: the high ones open up with it.
-- Ratios under 50 Hz apart beat, so the low ones are whole numbers.
--   set = { { ratio, level }, ... }   edge: how much bite
local function overtones(set, edge)
	return function(v, out, n)
		clear(out, n)
		local f, dt = 46 * (0.9 + 0.2 * v.char), n / RATE
		if not v.tones then
			v.tones = {}
			for k = 1, #set do v.tones[k] = { p = roll(v), at = roll(v), rate = 1 / (17 + 24 * roll(v)), g = 0 } end
		end
		for k, x in ipairs(set) do
			local o = v.tones[k]
			o.at = (o.at + dt * o.rate) % 1
			local up = 0.5 - 0.5 * cos(o.at * TAU)
			local high = min(1, (k - 1) / (#set - 1))
			local goal = x[2] * (0.25 + 0.75 * up * up) * (1 + high * (1.4 * v.p2 - 0.3)) * 0.05 * v.p1
			local p, g, s, step = o.p, o.g, f * x[1] / RATE, (goal - o.g) / n
			local bite = edge * (0.3 + 0.7 * up)
			for i = 0, n - 1 do
				p = p + s; if p >= 1 then p = p - 1 end
				g = g + step
				local w = p * TAU
				out[i] = out[i] + sin(w + bite * sin(w)) * g
			end
			o.p, o.g = p, goal
		end
	end
end
Voices.open = overtones({ { 2, 0.8 }, { 3, 1 }, { 4, 0.8 }, { 6, 0.7 }, { 9, 0.5 }, { 12, 0.28 } }, 0.5)
-- Jupiter: heavy, and sour at the top, where its field is
Voices.jovian = overtones({ { 1, 1.5 }, { 2, 1.5 }, { 3, 1.1 }, { 5, 0.7 }, { 7, 0.6 }, { 10, 0.25 } }, 1.5)
-- Saturn: thin and high, leaving the room under it to the ice
Voices.ringed = overtones({ { 4, 0.7 }, { 6, 0.7 }, { 9, 0.5 }, { 12, 0.35 }, { 15, 0.25 }, { 18, 0.18 } }, 0.3)
-- Uranus: plain
Voices.pale = overtones({ { 3, 1 }, { 4, 0.9 }, { 6, 0.7 }, { 8, 0.5 } }, 0.15)
-- Neptune: a cold minor chord over a deep floor
Voices.cold = overtones({ { 1, 1.1 }, { 2, 1.2 }, { 3, 0.9 }, { 4.8, 0.8 }, { 7.2, 0.6 }, { 9.6, 0.35 }, { 14.4, 0.16 } }, 0.7)

-- Air from a duct in the ceiling: faint, soft, and steady. Only where people
-- live; out in space it was static.
function Voices.air(v, out, n)
	local a1, a2, a3 = filter(400 * (0.9 + 0.2 * v.char), 0.7)
	local x1, x2, r, g = v.x1 or 0, v.x2 or 0, v.rng, 0.31 * v.p1
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local t3 = r * NOISE - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		out[i] = t2 * g
	end
	v.x1, v.x2, v.rng = x1, x2, r
end

-- A big electric motor some decks away: one shaft and its gear teeth. It runs
-- for a while, is switched off, and another starts.
function Voices.motor(v, out, n)
	local dt = n / RATE
	v.left = (v.left or 2 + 6 * roll(v)) - dt
	if v.left <= 0 then
		v.on = not v.on
		v.left = v.on and 9 + 14 * roll(v) or 4 + 8 * roll(v)
		if v.on then v.shaft = (27 + 17 * roll(v)) * v.scale ^ -0.3; v.teeth = 9 + math.floor(6 * roll(v)) end
	end
	local was = v.run or 0
	v.run = toward(was, v.on and 1 or 0, dt / 1.6)
	if was + v.run == 0 then clear(out, n) return end
	-- (it idles at most of its speed before you hear it, so there is no wail)
	local f = v.shaft * (0.88 + 0.12 * v.run)
	local s1, s2, s3 = f / RATE, f * v.teeth * 1.0 / RATE, f * v.teeth * 2.01 / RATE
	local a1, a2, a3 = filter(240 + 120 * v.run, 1)
	local p, q, w, x1, x2, r, rub = v.a or 0, v.b or 0, v.c or 0, v.x1 or 0, v.x2 or 0, v.rng, v.rub or 0
	local g, step = was * was * v.p1, (v.run * v.run - was * was) * v.p1 / n
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		g = g + step
		rub = rub + (r * NOISE - rub) * 0.002
		p = p + s1 * (1 + rub * 0.5); if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		w = w + s3; if w >= 1 then w = w - 1 end
		local t3 = 2 * p - 1 - blep(p, s1) + r * NOISE * 0.25 - x2
		local t1 = a1 * x1 + a2 * t3
		local low = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * low - x2
		-- the teeth bite harder once a turn
		local bite = 0.55 + 0.45 * sin(p * TAU)
		out[i] = (low * 0.3 + (sin(q * TAU + 1.3 * sin(p * TAU)) * 0.05 + sin(w * TAU) * 0.018) * bite) * g
	end
	v.a, v.b, v.c, v.x1, v.x2, v.rng, v.rub = p, q, w, x1, x2, r, rub
end

-- Racks of electronics: two banks of fans not quite at one speed, so they beat.
function Voices.racks(v, out, n)
	clear(out, n)
	local s = states(v, 2)
	band(v, s[1], out, n, 1350 * (0.9 + 0.2 * v.char), 0.8, 0.03 * v.p1)
	local f = 109 * (0.88 + 0.24 * v.char)
	local s1, s2, s3 = f / RATE, f * 1.011 / RATE, f * 2.52 / RATE
	local a1, a2, a3 = filter(520, 0.8)
	local p, q, w, x1, x2 = v.a or 0, v.b or 0.4, v.c or 0, v.x1 or 0, v.x2 or 0
	local g = 0.085 * v.p1
	for i = 0, n - 1 do
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		w = w + s3; if w >= 1 then w = w - 1 end
		local t3 = p + q + 0.5 * w - 1.25 - 0.5 * (blep(p, s1) + blep(q, s2)) - x2
		local t1 = a1 * x1 + a2 * t3
		local low = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * low - x2
		out[i] = out[i] + low * g
	end
	v.a, v.b, v.c, v.x1, v.x2 = p, q, w, x1, x2
end

-- Gas in pipes: a steady rush with the pipe's own note in it, and a valve
-- that opens now and then.
function Voices.vents(v, out, n)
	clear(out, n)
	local dt, s = n / RATE, states(v, 3)
	v.left = (v.left or 3 * roll(v)) - dt
	if v.left <= 0 then v.open = not v.open; v.left = v.open and 0.5 + 2 * roll(v) or 4 + 9 * roll(v) end
	v.valve = toward(v.valve or 0, v.open and 1 or 0, dt / (v.open and 0.08 or 0.5))
	local f = 310 * (0.85 + 0.4 * v.char)
	band(v, s[1], out, n, f, 9, 0.07 * v.p1)
	band(v, s[2], out, n, f * 2.97, 7, (0.035 + 0.03 * v.valve) * v.p1)
	band(v, s[3], out, n, 2600, 0.8, (0.012 + 0.1 * v.valve * v.valve) * v.p1)
end

-- Something big under load, giving a little: metal sticking and slipping,
-- many small slips a second, heard through the structure. Short, far apart.
function Voices.strain(v, out, n)
	local dt = n / RATE
	v.rest = (v.rest or 2 + 6 * roll(v)) - dt
	if v.rest <= 0 and not v.age then v.age, v.long, v.from, v.give, v.hard = 0, 1.2 + 2.4 * roll(v), 17 + 20 * roll(v), 0.5 * roll(v), 0.4 + 0.6 * roll(v) end
	if not v.age then clear(out, n) return end
	v.age = v.age + dt
	local t = min(1, v.age / v.long)
	local goal, was = (sin(t ^ 0.6 * pi) ^ 1.5) * v.hard * v.p1, v.load or 0
	local s = v.from * 2 ^ (-v.give * t) * v.scale ^ -0.3 / RATE
	local a1, a2, a3, ak = filter(128, 4)
	local b1, b2, b3, bk = filter(347, 6)
	local c1, c2, c3, ck = filter(905, 6)
	local step, p, slip, r = (goal - was) / n, v.a or 0, v.b or 1, v.rng
	local x1, x2, y1, y2, z1, z2 = v.x1 or 0, v.x2 or 0, v.y1 or 0, v.y2 or 0, v.z1 or 0, v.z2 or 0
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local noise = r * NOISE
		was = was + step
		local sp = s * slip
		p = p + sp
		-- (very uneven: even slips are a voice)
		if p >= 1 then p = p - 1; slip = 1 + 0.55 * noise end
		local x = (2 * p - 1 - blep(p, sp) + noise * 0.3 * p * p) * was
		local t3 = x - x2; local t1 = a1 * x1 + a2 * t3
		x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
		local o = ak * t1
		t3 = x - y2; t1 = b1 * y1 + b2 * t3
		y1, y2 = 2 * t1 - y1, 2 * (y2 + b2 * y1 + b3 * t3) - y2
		o = o + bk * t1 * 0.9
		t3 = x - z2; t1 = c1 * z1 + c2 * t3
		z1, z2 = 2 * t1 - z1, 2 * (z2 + c2 * z1 + c3 * t3) - z2
		out[i] = o + ck * t1 * 0.5
	end
	v.load, v.a, v.b, v.rng = goal, p, slip, r
	v.x1, v.x2, v.y1, v.y2, v.z1, v.z2 = x1, x2, y1, y2, z1, z2
	if t >= 1 then v.age, v.rest = nil, 8 + 18 * roll(v) end
end

-- Specks on the hull, each its own small knock. low, high: how deep they
-- sound; rate: a second, flat out. They are there because you run into them:
-- p1 is how fast you're going, and at rest there are none.
local GRAINS = 9
local function patter(v, out, n, rate, low, high, long)
	clear(out, n)
	local go = v.p1
	rate = rate * (0.25 + 0.75 * go)
	local loud = go ^ 0.5
	v.grains = v.grains or {}
	for k = 1, GRAINS do
		local g = v.grains[k]
		if not g then g = { level = 0, x1 = 0, x2 = 0 }; v.grains[k] = g end
		if g.level < 0.0005 and go > 0.02 and roll(v) < rate / GRAINS * n / RATE then
			-- most are dust, a few are not
			local size = roll(v) ^ 5
			g.level, g.f = 0.07 + 0.5 * size, low * (high / low) ^ (roll(v) * (1 - 0.6 * size))
			g.fall = exp(-1 / (RATE * long * (0.25 + roll(v) + 2 * size)))
			g.x1, g.x2 = 0, 0
		end
		if g.level >= 0.0005 then
			local a1, a2, a3, ak = filter(g.f, 1.6)
			local x1, x2, e, fall, r = g.x1, g.x2, g.level, g.fall, v.rng
			for i = 0, n - 1 do
				r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
				e = e * fall
				local t3 = r * NOISE - x2
				local t1 = a1 * x1 + a2 * t3
				x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
				out[i] = out[i] + ak * t1 * e * loud
			end
			g.x1, g.x2, g.level, v.rng = x1, x2, e, r
		end
	end
end
-- Saturn's rings: ice, fine and bright.
function Voices.ice(v, out, n) patter(v, out, n, 17, 1100, 5200, 0.007) end

end
