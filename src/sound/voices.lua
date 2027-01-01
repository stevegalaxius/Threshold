--[[
	Sounds that go on for as long as something does, and change with it:
	engines, beams, drills, tractor beams, wind, the hum of a station. These
	can't be made ahead of time, so they are worked out live, a short block at
	a time, by the audio thread (src/sound/mixer.lua). No LÖVE calls here.

	Each is fill(v, out, n): write n samples into out. v holds:
	  p1, p2, p3   what drives it (each kind says which), 0..1, already smoothed
	  bend         pitch factor: 1, or the doppler shift of something passing
	  scale        how big the thing is (1 = a small ship or a medium gun)
	  char         0..1, fixed per hull or weapon, so two makes don't sound alike
	  rng          its own noise
	and whatever it keeps between blocks. Levels here are around 0.3.
]]
local bit = require("bit")
local Synth = require("src.sound.synth")
local bxor, lshift, rshift = bit.bxor, bit.lshift, bit.rshift
local sin, tan, abs, min, max, pi, exp = math.sin, math.tan, math.abs, math.min, math.max, math.pi, math.exp
local RATE, TAU, NOISE = Synth.RATE, 2 * math.pi, 1 / 2147483648
local blep = Synth.blep

local Voices = {}

-- State variable filter numbers for a cutoff and sharpness.
local function filter(c, q)
	local g, k = tan(pi * min(0.45, max(12, c) / RATE)), 1 / q
	local a1 = 1 / (1 + g * (g + k))
	return a1, g * a1, g * g * a1, k
end

-- A slow wander in -1..1, moved on once a block, so nothing holds perfectly
-- still. speed: roughly how many times a second it changes its mind.
local function wander(v, key, speed, n)
	v.rng = Synth.nextRandom(v.rng)
	local dt = n / RATE
	local w = v[key] or 0
	w = w + (-w * speed * dt) + v.rng * NOISE * (2.4 * speed * dt) ^ 0.5
	w = max(-1, min(1, w))
	v[key] = w
	return w
end

-- p1 throttle (how far the engine has spooled up), p2 afterburner,
-- p3 maneuvering jets.
-- Two layers do most of it: the exhaust, noise whose filter opens with the
-- throttle, and the machinery, a pair of saws a hair apart.
function Voices.engine(v, out, n)
	local thr, burn, jets, k, c = v.p1, v.p2, v.p3, v.scale ^ -0.6, v.char
	local f = 46 * k * (0.9 + 0.25 * c) * (1 + 0.6 * thr + 0.3 * burn) * v.bend * (1 + 0.012 * wander(v, "w1", 3, n))
	local gust = 1 + 0.22 * wander(v, "w2", 9, n)
	local s1, s2, whine = f / RATE, f * (1.006 + 0.008 * c) / RATE, f * (11 + 7 * c) / RATE
	local a1, a2, a3 = filter((70 + 290 * thr ^ 1.4 + 480 * burn) * v.scale ^ -0.4 * gust, 0.7)
	local b1, b2, b3 = filter(f * (2.5 + 3 * thr + 3 * burn), 1.1)
	local c1, c2, c3, ck = filter(1150 * v.scale ^ -0.4 * gust * v.bend, 0.8)
	local h1, h2, h3, hk = filter(2100 * v.scale ^ -0.3, 0.6)
	local gExhaust, gTone, gWhine = thr * (2.5 + 0.6 * burn), 0.05 + 0.3 * thr, 0.012 * thr * thr
	local gRoar, gJets = burn * 0.3, jets * 0.3
	local p, q, w = v.a or 0, v.b or 0.37, v.c or 0
	local x1, x2, y1, y2, z1, z2, j1, j2 = v.x1 or 0, v.x2 or 0, v.y1 or 0, v.y2 or 0, v.z1 or 0, v.z2 or 0, v.j1 or 0, v.j2 or 0
	local r = v.rng
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local noise = r * NOISE
		local t3 = noise - x2
		local t1 = a1 * x1 + a2 * t3
		local low = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * low - x2
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		local saw = p + q - 1 - 0.5 * (blep(p, s1) + blep(q, s2))
		t3 = saw - y2
		t1 = b1 * y1 + b2 * t3
		local tone = y2 + b2 * y1 + b3 * t3
		y1, y2 = 2 * t1 - y1, 2 * tone - y2
		w = w + whine; if w >= 1 then w = w - 1 end
		t3 = noise - z2
		t1 = c1 * z1 + c2 * t3
		local t2 = z2 + c2 * z1 + c3 * t3
		z1, z2 = 2 * t1 - z1, 2 * t2 - z2
		local roar = ck * t1
		t3 = noise - j2
		t1 = h1 * j1 + h2 * t3
		t2 = j2 + h2 * j1 + h3 * t3
		j1, j2 = 2 * t1 - j1, 2 * t2 - j2
		local mix = low * gExhaust + tone * gTone + sin(w * TAU) * gWhine + roar * gRoar + hk * t1 * gJets
		out[i] = mix / (1 + abs(mix) * 0.6)
	end
	v.a, v.b, v.c, v.rng = p, q, w, r
	v.x1, v.x2, v.y1, v.y2, v.z1, v.z2, v.j1, v.j2 = x1, x2, y1, y2, z1, z2, j1, j2
end

-- p1 on, p2 touching something. A beam laser: a monitor degaussing, held.
-- A relay thumps and the coil slams on at far more than it can carry: mains
-- hum pushed flat, shuddering like the picture did. The
-- shudder dies away, but the strain (held) stays: when that faded too, a
-- beam held down was lost under the engine within two seconds. Touching
-- something loads it down again and the core buzzes. Every harmonic comes from the one note being pushed: a
-- second voice or a resonant filter turns it into a synthesizer.
-- What keeps a held one off a bass drum: most of it is the core's pull at
-- twice the note, and the core's plates chatter (lift), no two strokes quite
-- the same. A pulse has the low note in full, dropping a little as it kicks,
-- and the chatter only as a bite on the front: lasting, it hid the bass
-- sinking, which is the part that sounds like a monitor.
function Voices.beam(v, out, n)
	v.age = (v.age or 0) + n / RATE
	local on, hit = v.p1, v.p2
	local slam, relay, snap = exp(-v.age / 0.42), exp(-v.age / 0.013), (v.dies and 0.2 or 0.5) * exp(-v.age / 0.006)
	-- (v.dies: a pulse laser. The same slam, but nothing holds it up after)
	local held = v.dies and slam or 0.7 + 0.3 * slam
	local f = 61 * v.scale ^ -0.3 * (0.92 + 0.16 * v.char) * v.bend * (1 + 0.06 * (v.dies and exp(-v.age / 0.16) or 0) - 0.03 * hit)
	local step, shake = f / RATE, (7 + 7 * slam) / RATE
	local a1, a2, a3 = filter(((v.dies and 520 or 760) + 900 * held + 330 * hit) * v.scale ^ -0.3, 0.6)
	local b1, b2, b3 = filter((640 + 500 * hit) * v.scale ^ -0.3, 0.6)
	local push, depth = 1.3 + 7 * held + 2.2 * hit, 0.08 + 0.42 * slam + 0.1 * hit
	local level, buzz, thump = 0.5 + 1.0 * held + 0.12 * hit, 0.1 + 0.35 * held + 0.75 * hit, relay * 1.6
	local low = v.dies and 0.4 or 0.08
	local p, m = v.a or 0, v.b or 0.75
	local x1, x2, z1, z2, r = v.x1 or 0, v.x2 or 0, v.z1 or 0, v.z2 or 0, v.rng
	local spit, was, mean, settle = v.c or 0, v.d or 0, v.e or 0, TAU * 20 / RATE
	local slack, plate, chatter = v.slack or 0.3, v.plate or 0, v.dies and 90 * exp(-v.age / 0.07) or 30 * (0.5 + 0.5 * held)
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		p = p + step; if p >= 1 then p = p - 1; slack = 0.2 + 0.16 * abs(r * NOISE) end
		m = m + shake; if m >= 1 then m = m - 1 end
		local coil = (sin(p * TAU) + 0.35 * sin(2 * p * TAU + 0.6)) * push
		coil = coil / (1 + abs(coil))
		-- the core is pulled twice a cycle, whichever way the current runs
		local core = coil * coil
		local x = coil * low + (core - 0.4) * 1.5
		local t3 = x - x2
		local t1 = a1 * x1 + a2 * t3
		local hum = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * hum - x2
		t3 = r * NOISE * (core * buzz + thump) - z2
		t1 = b1 * z1 + b2 * t3
		local rattle = z2 + b2 * z1 + b3 * t3
		z1, z2 = 2 * t1 - z1, 2 * rattle - z2
		x = (hum * level + rattle * 1.7) * (1 - depth * (0.5 + 0.5 * sin(m * TAU)))
		-- the plates lift off each other on every pull and clap back
		local lift = max(0, core - slack)
		lift = plate + (lift - plate) * 0.35
		x = x + (lift - plate) * chatter + r * NOISE * snap
		plate = lift
		-- touching something: it fries
		if hit > 0.01 and r * NOISE > 0.994 then spit = 1 end
		spit = spit * 0.992
		local hiss = r * NOISE * (0.05 + 0.3 * spit) * hit
		x = x + (hiss - was) * 0.6
		was = hiss
		-- (the pull is all one way: take out the part that only pushes the speaker)
		mean = mean + (x - mean) * settle
		x = x - mean
		out[i] = x / (1 + abs(x) * 0.3) * on
	end
	v.a, v.b, v.x1, v.x2, v.z1, v.z2, v.rng, v.c, v.d, v.e, v.slack, v.plate = p, m, x1, x2, z1, z2, r, spit, was, mean, slack, plate
end

-- p1 how far the drill is out and turning, p2 biting. The motor bogs down
-- when it bites, and the teeth chop the grinding into beats.
function Voices.drill(v, out, n)
	local spin, bite = v.p1, v.p2
	local f = (38 + 105 * spin) * v.scale ^ -0.5 * (1 - 0.24 * bite) * v.bend * (1 + (0.01 + 0.05 * bite) * wander(v, "w1", 11, n))
	local s1, s2, s3 = f / RATE, f * 4.03 / RATE, f * 0.25 / RATE
	local a1, a2, a3 = filter(700 + 900 * spin, 1)
	local b1, b2, b3, bk = filter((1300 + 500 * wander(v, "w2", 7, n)) * v.scale ^ -0.35, 1.3)
	local p, q, m = v.a or 0, v.b or 0, v.c or 0
	local x1, x2, z1, z2, r, spark = v.x1 or 0, v.x2 or 0, v.z1 or 0, v.z2 or 0, v.rng, v.spark or 0
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local noise = r * NOISE
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		m = m + s3; if m >= 1 then m = m - 1 end
		local motor = (2 * p - 1 - blep(p, s1)) * 0.55 + (4 * abs(q - 0.5) - 1) * 0.3
		local t3 = motor - x2
		local t1 = a1 * x1 + a2 * t3
		local tone = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * tone - x2
		if noise > 0.992 then spark = noise * 2 end
		spark = spark * 0.985
		local tooth = 1 - m
		t3 = noise * (0.35 + spark) * (0.35 + 0.65 * tooth * tooth) - z2
		t1 = b1 * z1 + b2 * t3
		local t2 = z2 + b2 * z1 + b3 * t3
		z1, z2 = 2 * t1 - z1, 2 * t2 - z2
		local x = tone * 0.3 * spin + (bk * t1 + t2 * 0.8) * bite * 1.5
		out[i] = x / (1 + abs(x) * 0.8)
	end
	v.a, v.b, v.c, v.x1, v.x2, v.z1, v.z2, v.rng, v.spark = p, q, m, x1, x2, z1, z2, r, spark
end

-- p1 on, p2 holding something: a chord that shivers, and settles when it
-- has hold of something.
function Voices.tractor(v, out, n)
	local on, held = v.p1, v.p2
	local f = 164 * v.scale ^ -0.3 * v.bend * (1 + 0.004 * wander(v, "w1", 5, n)) * (1 + 0.12 * held)
	local s1, s2, s3, s4 = f / RATE, f * 1.4983 / RATE, f * 2.006 / RATE, (8.5 - 3 * held) / RATE
	local p, q, m, t = v.a or 0, v.b or 0, v.c or 0, v.d or 0
	for i = 0, n - 1 do
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		m = m + s3; if m >= 1 then m = m - 1 end
		t = t + s4; if t >= 1 then t = t - 1 end
		local shiver = 0.62 + 0.38 * sin(t * TAU)
		local x = sin(p * TAU + 0.9 * sin(m * TAU)) * 0.5 + sin(q * TAU) * 0.3 * shiver + sin(m * TAU) * 0.18 * (1.3 - shiver)
		out[i] = x * on * (0.2 + 0.08 * held) * (0.6 + 0.4 * shiver)
	end
	v.a, v.b, v.c, v.d = p, q, m, t
end

-- A pad: notes that each swell and sink by themselves over a body of low saws.
-- p1 on, p2 how hard it's pulled: it sinks a little, opens up and quickens.
-- It is sent twice, left and right, and the char keeps the two apart.
-- root Hz, tones and body { times the root, level, ... }, lp of the body, air and
-- low the level of each.
local function pad(root, tones, body, lp, air, low)
	local nt, nb = #tones / 2, #body / 2
	return function(v, out, n)
		local on, pull, dt = v.p1, v.p2, n / RATE
		local o, q = v.o, v.q
		if not o then
			o, q = {}, {}
			for i = 1, nt do
				v.rng = Synth.nextRandom(v.rng); local at = v.rng * NOISE
				v.rng = Synth.nextRandom(v.rng)
				o[i] = { p = 0, g = 0, swell = at * pi, pace = 0.25 + 0.9 * ((i * 0.618 + v.char * 0.37) % 1), off = v.rng * NOISE * 0.004 }
			end
			for i = 1, nb * 2 do v.rng = Synth.nextRandom(v.rng); q[i] = 0.5 + 0.5 * v.rng * NOISE end
			v.o, v.q = o, q
		end
		local f = root * v.scale ^ -0.5 * v.bend * (1 - 0.06 * pull)
		for i = 0, n - 1 do out[i] = 0 end
		for i = 1, nt do
			local t, ratio = o[i], tones[i * 2 - 1]
			t.swell = (t.swell + TAU * t.pace * (1 + 1.5 * pull) * dt) % TAU
			local was, goal = t.g, tones[i * 2] * (0.55 + 0.45 * sin(t.swell)) * air * on * (1 + 0.25 * pull * min(1, ratio / 4))
			local p, s, step = t.p, TAU * f * ratio * (1 + t.off) / RATE, (goal - was) / n
			for j = 0, n - 1 do p = p + s; was = was + step; out[j] = out[j] + sin(p) * was end
			t.p, t.g = p % TAU, goal
		end
		local a1, a2, a3 = filter((lp + 900 * pull) * v.scale ^ -0.3, 0.7)
		local y1, y2, g = v.y1 or 0, v.y2 or 0, v.low or 0
		v.beat = ((v.beat or v.char * 0.2) + (1.1 + 5 * pull) * dt) % 1
		local goal = low * on * (1 + 0.5 * pull) * (1 - (0.1 + 0.12 * pull) * (0.5 + 0.5 * sin(v.beat * TAU)))
		local step = (goal - g) / n
		for j = 0, n - 1 do
			local x = 0
			for i = 1, nb * 2 do
				local k = i - (i + 1) % 2          -- (two to a note, a hair apart)
				local s = f * body[k] * (i % 2 == 1 and 0.9965 - 0.001 * v.char or 1.0035) / RATE
				local p = q[i] + s; if p >= 1 then p = p - 1 end
				q[i] = p
				x = x + (2 * p - 1 - blep(p, s)) * body[k + 1] * 0.5
			end
			local t3 = x - y2
			local t1 = a1 * y1 + a2 * t3
			local t2 = y2 + a2 * y1 + a3 * t3
			y1, y2 = 2 * t1 - y1, 2 * t2 - y2
			g = g + step
			out[j] = (out[j] + t2 * g) * 0.5
		end
		v.y1, v.y2, v.low = y1, y2, goal
	end
end

-- A tractor beam for as long as it holds something, straining with the load.
Voices.tow = pad(92, { 2, 0.5, 3, 0.6, 4, 0.5, 5, 0.28, 6, 0.3, 8, 0.16, 9, 0.1 }, { 1, 0.5, 2, 0.5, 3, 0.22 }, 480, 0.34, 0.5)
-- Being scanned: what hums under the beam (Voices.sweep).
Voices.scan = pad(116, { 1, 0.4, 2, 0.6, 2.25, 0.45, 2.52, 0.4, 2.83, 0.3, 3, 0.35, 4, 0.4, 4.49, 0.25, 5.04, 0.2 }, { 1, 0.5, 2, 0.4 }, 420, 0.45, 0.4)

-- p1 on, p2 where along your ship the scanner's beam is, p3 how fast it's
-- moving. Two notes climb as it goes from end to end, and it picks out higher
-- and higher harmonics of the hum on the way.
function Voices.sweep(v, out, n)
	local at, level = v.p2, v.p1 * (0.35 + 0.65 * v.p3) * 0.55
	local f, g, c = 116 * v.bend, 232 * 2 ^ (1.25 * at) * v.bend, 300 * 2 ^ (2.5 * at)
	local a1, a2, a3, ak = filter(c, 5)
	local b1, b2, b3, bk = filter(c * 1.52, 6)
	local p, q, r, w = v.a or 0, v.b or 0, v.c or 0, v.d or 0
	local x1, x2, z1, z2 = v.x1 or 0, v.x2 or 0, v.z1 or 0, v.z2 or 0
	local s1, s2, s3, s4 = f / RATE, f * 1.006 / RATE, TAU * g / RATE, TAU * g * 1.5 / RATE
	for i = 0, n - 1 do
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		local saw = p + q - 1 - 0.5 * (blep(p, s1) + blep(q, s2))
		local t3 = saw - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		local y = ak * t1
		t3 = saw - z2
		t1 = b1 * z1 + b2 * t3
		t2 = z2 + b2 * z1 + b3 * t3
		z1, z2 = 2 * t1 - z1, 2 * t2 - z2
		y = y + bk * t1 * 0.6
		r, w = r + s3, w + s4
		out[i] = (y * 1.1 + sin(r + 0.5 * sin(r)) * 0.3 + sin(w) * 0.14) * level
	end
	v.a, v.b, v.c, v.d, v.x1, v.x2, v.z1, v.z2 = p, q, r % TAU, w % TAU, x1, x2, z1, z2
end

-- p1 burning: a missile's motor.
function Voices.missile(v, out, n)
	local a1, a2, a3, ak = filter(1250 * v.scale ^ -0.4 * v.bend * (1 + 0.2 * wander(v, "w1", 12, n)), 1.1)
	local x1, x2, r, on = v.x1 or 0, v.x2 or 0, v.rng, v.p1
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local t3 = r * NOISE - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		out[i] = (ak * t1 * 0.6 + t2 * 0.55) * on
	end
	v.x1, v.x2, v.rng = x1, x2, r
end

-- p1 how hard it blows (air, clouds, a lane's glow streaming past), p2 how
-- bright: thick air is dull, a lane hisses.
function Voices.wind(v, out, n)
	local blow, bright = v.p1, v.p2
	local gust = wander(v, "w1", 0.9, n)
	local a1, a2, a3, ak = filter((160 + 500 * blow + 700 * bright) * (1 + 0.35 * gust), 0.9)
	local b1, b2, b3, bk = filter((700 + 1300 * blow + 1800 * bright) * (1 + 0.25 * wander(v, "w2", 1.7, n)), 2.2)
	local x1, x2, z1, z2, r = v.x1 or 0, v.x2 or 0, v.z1 or 0, v.z2 or 0, v.rng
	local g, whistle = blow * (0.8 + 0.25 * gust), blow * blow * (0.1 + 0.25 * bright)
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local noise = r * NOISE
		local t3 = noise - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		local low = ak * t1 * 0.9 + t2 * 1.2
		t3 = noise - z2
		t1 = b1 * z1 + b2 * t3
		t2 = z2 + b2 * z1 + b3 * t3
		z1, z2 = 2 * t1 - z1, 2 * t2 - z2
		out[i] = low * g + bk * t1 * whistle
	end
	v.x1, v.x2, v.z1, v.z2, v.rng = x1, x2, z1, z2, r
end

-- p1 how near a station is (1 = docked in it): transformers and air ducts,
-- and a pump that turns over every couple of seconds.
function Voices.station(v, out, n)
	local near = v.p1
	local f = 50 * v.scale ^ -0.25 * (0.88 + 0.26 * v.char)
	local s, beat = f / RATE, 0.45 / RATE
	local a1, a2, a3 = filter(330 + 60 * wander(v, "w1", 0.7, n), 0.8)
	local p, m, x1, x2, r = v.a or 0, v.b or 0, v.x1 or 0, v.x2 or 0, v.rng
	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		p = p + s; if p >= 2 then p = p - 2 end
		m = m + beat; if m >= 1 then m = m - 1 end
		local t3 = r * NOISE - x2
		local t1 = a1 * x1 + a2 * t3
		local air = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * air - x2
		local pump = 0.5 + 0.5 * sin(m * TAU)
		local hum = sin(p * TAU) * 0.5 + sin(p * 2 * TAU) * 0.3 * (0.7 + 0.3 * pump) + sin(p * 3.5 * TAU) * 0.07
		out[i] = (hum * 0.22 + air * (0.32 + 0.16 * pump * pump)) * near
	end
	v.a, v.b, v.x1, v.x2, v.rng = p, m, x1, x2, r
end

-- p1 how present. Open space: a few very low notes that swell and fade on
-- their own time. The char picks the key, so each world has its own.
local ROOTS = { 41.2, 43.65, 46.25, 49, 51.91, 55, 58.27, 61.74 }
local CHORD = { 1, 2, 2.9966, 4.4898, 5.9932, 8 }
function Voices.space(v, out, n)
	local root = ROOTS[1 + math.floor(min(0.999, v.char) * #ROOTS)]
	v.notes = v.notes or {}
	for i = 0, n - 1 do out[i] = 0 end
	for k = 1, #CHORD do
		local note = v.notes[k]
		if not note then note = { a = 0, b = 0.5, t = k * 1.7 }; v.notes[k] = note end
		note.t = note.t + n / RATE
		local swell = 0.55 + 0.45 * sin(note.t * TAU / (17 + 6.3 * k))
		local g, was = swell * swell * v.p1 * (k == 1 and 0.1 or 0.13 / k ^ 0.7), note.g or 0
		local f = root * CHORD[k]
		local s1, s2 = f / RATE, (f + 0.13 + 0.07 * k) / RATE
		local p, q, step = note.a, note.b, (g - was) / n
		for i = 0, n - 1 do
			p = p + s1; if p >= 1 then p = p - 1 end
			q = q + s2; if q >= 1 then q = q - 1 end
			was = was + step
			out[i] = out[i] + (sin(p * TAU + 0.6 * sin(q * TAU)) + sin(q * TAU)) * was
		end
		note.a, note.b, note.g = p, q, g
	end
end

return Voices
