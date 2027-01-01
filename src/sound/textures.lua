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
local sin, tan, abs, min, max, pi, exp = math.sin, math.tan, math.abs, math.min, math.max, math.pi, math.exp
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

-- Air from a duct in the ceiling: faint, soft, steady. Only inside a station;
-- out in space it was wind.
function Voices.air(v, out, n)
	local a1, a2, a3 = filter(380 * (0.9 + 0.2 * v.char), 0.7)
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

-- A crowd a long way off: a concourse at the end of a corridor. Enough people
-- that no one of them stands out: six voices with a vowel each were random
-- beeps. Each of these talks in phrases and stops for breath; the pitch is
-- never still and the mouth is always on its way somewhere. Worked out at a
-- quarter of the rate, because nothing above 2 kHz gets down the corridor.
local PEOPLE, QUARTER = 26, RATE / 4
local VOWELS = { { 730, 1150 }, { 570, 950 }, { 440, 1050 }, { 310, 2000 }, { 520, 1750 }, { 640, 1500 }, { 340, 900 }, { 480, 1350 } }
local function nextSyllable(v, t)
	t.left = t.left - 1
	if t.left <= 0 then
		-- a breath, or somebody else's turn
		t.saying = not t.saying
		t.left = t.saying and 5 + math.floor(16 * roll(v)) or 1
		t.length = t.saying and 1 or (0.4 + 3 * roll(v) ^ 2) * QUARTER
		if t.saying then t.lift, t.loud = 1.16 + 0.12 * roll(v), t.near * (0.6 + 0.4 * roll(v)) end
		if not t.saying then t.goal = 0 return end
	end
	local vowel = VOWELS[1 + math.floor(roll(v) * #VOWELS)]
	t.to1, t.to2 = vowel[1] * t.size, vowel[2] * t.size
	t.length = QUARTER * (0.1 + 0.15 * roll(v))
	-- (a voice sinks through the phrase, and leans on a word now and then)
	t.lift = t.lift * 0.985
	t.toF = t.pitch * t.lift * (0.9 + 0.2 * roll(v))
	t.goal = t.loud * (roll(v) < 0.3 and 1 or 0.35 + 0.4 * roll(v))
	t.hiss = roll(v) < 0.35 and t.loud * 0.5 or 0
end
function Voices.crowd(v, out, n)
	if not v.people then
		v.people = {}
		for k = 1, PEOPLE do
			local high = k % 2 == 0
			local pitch = high and 170 + 70 * roll(v) or 88 + 50 * roll(v)
			v.people[k] = { pitch = pitch, f = pitch, toF = pitch, size = (high and 1.14 or 1) * (0.94 + 0.12 * roll(v)), near = 0.35 + 0.65 * roll(v) ^ 2,
				left = 1 + math.floor(12 * roll(v)), saying = roll(v) < 0.5, loud = 0.5, lift = 1.1, length = QUARTER * roll(v), age = 0, p = 0, e = 0, goal = 0, hiss = 0, h = 0,
				to1 = 500, to2 = 1200, f1 = 500, f2 = 1200, x1 = 0, x2 = 0, y1 = 0, y2 = 0 }
		end
		v.quarter = {}
	end
	local q, m = v.quarter, n / 4
	for i = 1, m do q[i] = 0 end
	local r, ease = v.rng, 1 - exp(-m / QUARTER / 0.045)
	for _, t in ipairs(v.people) do
		t.age = t.age + m
		if t.age >= t.length then v.rng = r; t.age = 0; nextSyllable(v, t); r = v.rng end
		-- (the syllable opens and closes)
		local u = t.age / t.length
		local open = t.goal * (0.25 + 0.75 * min(1, 4 * u, 2.2 * (1 - u)))
		t.f, t.f1, t.f2 = t.f + (t.toF - t.f) * ease * 0.7, t.f1 + (t.to1 - t.f1) * ease, t.f2 + (t.to2 - t.f2) * ease
		t.h = t.h + ((u < 0.25 and t.hiss or 0) - t.h) * ease
		local e, step = t.e, (open - t.e) / m
		if e > 0.0005 or open > 0.0005 or t.h > 0.0005 then
			local g1, g2, k1, k2 = tan(pi * t.f1 / QUARTER), tan(pi * t.f2 / QUARTER), 0.16, 0.12
			local a1, c1 = 1 / (1 + g1 * (g1 + k1)), 1 / (1 + g2 * (g2 + k2))
			local a2, a3, c2, c3 = g1 * a1, g1 * g1 * a1, g2 * c1, g2 * g2 * c1
			local p, x1, x2, y1, y2, s, h, c = t.p, t.x1, t.x2, t.y1, t.y2, t.f / QUARTER, t.h, t.c or 0
			for i = 1, m do
				r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
				local noise = r * NOISE
				e = e + step
				p = p + s * (1 + 0.05 * noise); if p >= 1 then p = p - 1 end
				-- the throat: a soft pulse, and the breath in it
				-- (only its edge: the bottom of a voice doesn't carry)
				local b = (p < 0.6 and sin(p * 5.236) ^ 2 or 0) + 0.12 * noise
				local x = (b - c) * 2.2 * e
				c = b
				local t3 = x - x2; local t1 = a1 * x1 + a2 * t3
				x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
				local o = k1 * t1
				t3 = x + noise * 0.5 * h - y2; t1 = c1 * y1 + c2 * t3
				y1, y2 = 2 * t1 - y1, 2 * (y2 + c2 * y1 + c3 * t3) - y2
				q[i] = q[i] + o + k2 * t1 * 1.3
			end
			t.p, t.x1, t.x2, t.y1, t.y2, t.c = p, x1, x2, y1, y2, c
		end
		t.e = open
	end
	v.rng = r
	-- back up to the full rate, through the length of the corridor
	local a1, a2, a3 = filter(1250, 0.6)
	local x1, x2, was, g = v.x1 or 0, v.x2 or 0, v.was or 0, 0.42 * v.p1
	for i = 1, m do
		local to = q[i]
		for j = 0, 3 do
			local t3 = was + (to - was) * (j + 1) / 4 - x2
			local t1 = a1 * x1 + a2 * t3
			local t2 = x2 + a2 * x1 + a3 * t3
			x1, x2 = 2 * t1 - x1, 2 * t2 - x2
			out[(i - 1) * 4 + j] = t2 * g
		end
		was = to
	end
	v.x1, v.x2, v.was = x1, x2, was
end

-- A pump on your own ship: it runs for a while, a dull stroke and its return,
-- never quite even, and stops. Strokes, not a hum: nothing in it is a note.
-- Slow ones: several a second are buffeting air.
function Voices.pump(v, out, n)
	clear(out, n)
	local dt = n / RATE
	v.left = (v.left or 2 + 8 * roll(v)) - dt
	if v.left <= 0 then
		v.on = not v.on
		v.left = v.on and 9 + 15 * roll(v) or 10 + 22 * roll(v)
		if v.on then v.every, v.deep = 1 + 0.7 * roll(v), 95 + 60 * roll(v); v.next, v.back = 0, false end
	end
	v.run = toward(v.run or 0, v.on and 1 or 0, dt / 2.5)
	if v.run > 0 then
		v.next = (v.next or 0) - dt
		if v.next <= 0 then
			v.back = not v.back
			v.next = v.next + v.every * (v.back and 0.42 or 0.58) * (0.95 + 0.1 * roll(v))
			v.hit = (v.back and 0.55 or 1) * (0.8 + 0.2 * roll(v))
		end
	end
	local e, hit = v.e or 0, v.hit or 0
	if e < 0.0001 and hit == 0 then return end
	local a1, a2, a3 = filter((v.deep or 110) * (v.back and 1.5 or 1), 0.9)
	local x1, x2, r, g, fall = v.x1 or 0, v.x2 or 0, v.rng, v.run * v.p1 * 1.5, exp(-1 / (RATE * 0.045))
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		if hit > 0 then e = e + 0.006; if e >= hit then hit = 0 end else e = e * fall end
		local t3 = r * NOISE * e - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		out[i] = t2 * g
	end
	v.e, v.hit, v.x1, v.x2, v.rng = e, hit, x1, x2, r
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

-- Loads going by on rollers, somewhere across the floor: a run of dull small
-- knocks, and a while of nothing.
function Voices.rollers(v, out, n)
	local dt = n / RATE
	v.left = (v.left or 1 + 5 * roll(v)) - dt
	if v.left <= 0 then v.on = not v.on; v.left = v.on and 5 + 9 * roll(v) or 4 + 10 * roll(v) end
	v.run = toward(v.run or 0, v.on and 1 or 0, dt / 1.8)
	local level = v.p1
	v.p1 = v.run
	patter(v, out, n, 26, 130, 620, 0.02)
	v.p1 = level
	for i = 0, n - 1 do out[i] = out[i] * level * 3 end
end

-- The music in the lift, out of a small speaker at the far end of somewhere:
-- an easy tune on soft bars over slow chords, made up as it goes, in the key
-- of the station's own hum (Voices.station at the size data/ambience.lua gives
-- it, so the two agree). It plays for half a minute, and then it doesn't.
local TUNES = { { 0, 4, 7, 11 }, { 9, 12, 16, 19 }, { 2, 5, 9, 12 }, { 7, 11, 14, 17 }, { 5, 9, 12, 16 }, { 4, 7, 11, 14 } }
local NEXT = { { 2, 5, 6 }, { 3, 5 }, { 4 }, { 1, 1, 2 }, { 3, 4, 6 }, { 2 } }
local BARS = 10
function Voices.muzak(v, out, n)
	clear(out, n)
	local dt = n / RATE
	v.left = (v.left or 3 + 14 * roll(v)) - dt
	if v.left <= 0 then
		v.on = not v.on
		v.left = v.on and 24 + 16 * roll(v) or 30 + 50 * roll(v)
		if v.on then v.beat, v.step, v.tune, v.was = 0, 0, 1, 7 end
	end
	v.run = toward(v.run or 0, v.on and 1 or 0, dt / 3)
	if v.run == 0 then return end
	if not v.bars then v.bars = {}; for k = 1, BARS do v.bars[k] = { a = 0, p = 0, f = 0, to = 0 } end end
	local home = 50 * 0.5 ^ -0.25 * (0.88 + 0.26 * v.char) * 4
	local function strike(semitones, hard)
		local best = v.bars[1]
		for _, b in ipairs(v.bars) do if b.to < best.to then best = b end end
		best.p, best.f, best.to, best.a = 0, home * 2 ^ (semitones / 12), hard, 0
	end
	v.beat = v.beat - dt
	if v.beat <= 0 then
		-- two steps to a beat, the second late: it swings
		local at, chord = v.step % 8, TUNES[v.tune]
		v.beat = v.beat + (at % 2 == 0 and 0.38 or 0.27)
		if at == 0 then
			local ways = NEXT[v.tune]
			if v.step > 0 then v.tune = ways[1 + math.floor(roll(v) * #ways)]; chord = TUNES[v.tune] end
			strike(chord[1] - 12, 0.5)
			for k = 2, 4 do strike(chord[k], 0.24) end
		elseif at == 5 and roll(v) < 0.6 then
			for k = 2, 4 do strike(chord[k], 0.16) end
		end
		-- the tune takes a step from where it was, and rests as often as not
		if roll(v) < (at % 2 == 0 and 0.55 or 0.3) then
			local best, far = nil, 99
			local want = v.was + 7 * (roll(v) - 0.5)
			for k = 1, 4 do for o = 0, 12, 12 do
				local s = chord[k] + o
				if s ~= v.was and abs(s - want) < far then best, far = s, abs(s - want) end
			end end
			v.was = max(5, min(24, best)); strike(best + 12 * (best < 7 and 1 or 0), 0.34 + 0.16 * roll(v))
		end
		v.step = v.step + 1
	end
	v.wob = ((v.wob or 0) + 4.6 * dt) % 1
	local g, fall = v.run * v.run * v.p1 * 0.3 * (1 + 0.22 * sin(v.wob * TAU)), exp(-1 / (RATE * 0.55))
	for _, b in ipairs(v.bars) do
		if b.to > 0.002 then
			local p, s, to, a = b.p, b.f / RATE, b.to, b.a
			for i = 0, n - 1 do
				p = p + s
				to = to * fall; a = a + (to - a) * 0.004      -- (a soft mallet: no click to it)
				out[i] = out[i] + (sin(p * TAU) + 0.1 * to * sin(p * 4 * TAU)) * a * g
			end
			b.p, b.to, b.a = p % 1, to, a
		else b.to = 0 end
	end
	-- the speaker: no bottom to it
	local a1, a2, a3, k = filter(520, 0.7)
	local x1, x2 = v.x1 or 0, v.x2 or 0
	for i = 0, n - 1 do
		local t3 = out[i] - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		out[i] = k * t1 + 0.25 * t2
	end
	v.x1, v.x2 = x1, x2
end

end
