--[[
	What plays the music's chords (src/sound/music.lua), so that one place's
	pad isn't another's in a different key. Each is a way of making a sound, not
	a setting of the same one:

	  strings  pairs of saws through a low-pass, hollow taking out the even
	           harmonics (Jove, the Diwan, the Estates, Black Hexagon)
	  brass    a section of horns that opens a little as it gets louder, so a
	           swell blooms (Providence)
	  erhus    a section of them, bowed, inside the strings' chords (Zhuhai)
	  glass    a wet finger on the rim: nearly pure, and never quite even
	           (Mercury)
	  breath   air over the mouth of a pipe, with just enough note in it
	           (Bowman Atmospherics)
	  reeds    a thin buzz beating against itself, side to side (the Brand)
	  metal    noise through the resonances of a bowed plate (deadspace)
	  bowls    bronze bowls rubbed round the rim
	  gong     a great gong brushed up from nothing
	  steel    a bowed bar, singing up and down its harmonics
	  wood     a consort of big wooden strings
	           (these four are on trial: no place plays them yet)

	Tones[tone](e, n, L, R, g0, g1, c): add n samples of note e (e.f, Hz) going
	from level g0 to g1. e keeps whatever it needs between blocks. c: the
	place's hollow, bright, ring, shine and beat (a ratio), g (how far in the note
	is, 0..1), swell (0..1) and t (seconds).
	Tones.drop(o, n, L, R): a struck note o, dying away.
	No pitch here may slide: that is a siren, and on one bowed string a theremin.
]]
local bit = require("bit")
local Synth = require("src.sound.synth")
local bxor, lshift, rshift = bit.bxor, bit.lshift, bit.rshift
local sin, tan, cos, abs, min, max, pi, exp = math.sin, math.tan, math.cos, math.abs, math.min, math.max, math.pi, math.exp
local RATE, TAU, NOISE = Synth.RATE, 2 * math.pi, 1 / 2147483648
local blep = Synth.blep

local Tones = {}

local function filter(c, q)
	local g, k = tan(pi * min(0.45, max(12, c) / RATE)), 1 / q
	local a1 = 1 / (1 + g * (g + k))
	return a1, g * a1, g * g * a1, k
end

-- One note of strings: a pair of saws, one to each ear. hollow takes the saw
-- half a turn on away from it, which leaves only the odd harmonics.
local function pad(e, n, sl, sr, s1, s2, so, hollow, a1, a2, a3, g0, g1, shine)
	local p, q, o, x1, x2, y1, y2, step = e.p, e.q, e.o, e.x1, e.x2, e.y1, e.y2, (g1 - g0) / n
	for i = 0, n - 1 do
		g0 = g0 + step
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		o = o + so; if o >= 1 then o = o - 1 end
		local h = p + 0.5; if h >= 1 then h = h - 1 end
		local saw = 2 * p - 1 - blep(p, s1) - hollow * (2 * h - 1 - blep(h, s1))
		local t3 = saw - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		h = q + 0.5; if h >= 1 then h = h - 1 end
		saw = 2 * q - 1 - blep(q, s2) - hollow * (2 * h - 1 - blep(h, s2))
		t3 = saw - y2
		t1 = a1 * y1 + a2 * t3
		local t4 = y2 + a2 * y1 + a3 * t3
		y1, y2 = 2 * t1 - y1, 2 * t4 - y2
		local top = sin(o * TAU) * shine
		sl[i], sr[i] = sl[i] + (t2 + top) * g0, sr[i] + (t4 + top) * g0
	end
	e.p, e.q, e.o, e.x1, e.x2, e.y1, e.y2 = p, q, o, x1, x2, y1, y2
end


function Tones.strings(e, n, L, R, g0, g1, c)
	local s1 = e.f / RATE
	local a1, a2, a3 = filter(min(3200, e.f * (1 + (c.bright - 1) * (0.55 + 0.45 * c.g) * (0.75 + 0.25 * c.swell))), c.ring)
	pad(e, n, L, R, s1, s1 * c.beat, s1 * 2.001, c.hollow, a1, a2, a3, g0, g1, c.shine)
end

-- A section of horns, two to an ear, each holding its own note as well as a
-- player can: a few cents and a little breath either way, all the time. It opens
-- up as it gets louder, but never far: past about 1.8 kHz a horn has next to
-- nothing, and left open a saw at full strength is a cheap keyboard. So the top
-- comes off twice as steeply as the strings', and the bell adds a little round 450.
function Tones.brass(e, n, L, R, g0, g1, c)
	local v = e.v
	if not v then
		v = { t = (e.f * 2.71) % 40, p = {}, x = {} }
		for i = 1, 4 do v.p[i] = (i * 0.618 + e.f) % 1 end
		for i = 1, 12 do v.x[i] = 0 end
		e.v = v
	end
	v.t = v.t + n / RATE
	local blow = c.g * c.g * (0.45 + 0.55 * c.swell)
	local top = min(1800, 280 + e.f * (0.9 + 0.58 * c.bright * blow))
	local a1, a2, a3 = filter(top, 0.75)
	local b1, b2, b3 = filter(top * 1.25, 0.62)
	local c1, c2, c3, bell = filter(450, 0.9)
	local x, step, wide = v.x, (g1 - g0) / n, c.beat - 1
	for ear = 0, 1 do
		local o, out = ear * 2, ear == 0 and L or R
		local w1, w2 = v.t * (1.1 + 0.3 * o) + o, v.t * (1.7 - 0.2 * o) + 2 + o
		local s1 = e.f / RATE * (1 + wide * (0.7 * sin(w1) + 0.4 * sin(w1 * 3.7) - 0.3))
		local s2 = e.f / RATE * (1 + wide * (0.7 * sin(w2) + 0.4 * sin(w2 * 3.1) + 0.3))
		local p, q, j, g = v.p[o + 1], v.p[o + 2], ear * 6, g0
		local h1, h2 = 0.5 + 0.08 * sin(w2 * 2.3), 0.5 + 0.08 * sin(w1 * 2.9)
		-- (from where they were, so that it doesn't step)
		local d1, d2 = v[o + 1] or h1, v[o + 2] or h2
		v[o + 1], v[o + 2] = h1, h2
		h1, h2 = (h1 - d1) / n, (h2 - d2) / n
		local x1, x2, y1, y2, z1, z2 = x[j + 1], x[j + 2], x[j + 3], x[j + 4], x[j + 5], x[j + 6]
		for i = 0, n - 1 do
			g, d1, d2 = g + step, d1 + h1, d2 + h2
			p = p + s1; if p >= 1 then p = p - 1 end
			q = q + s2; if q >= 1 then q = q - 1 end
			local raw = (2 * p - 1 - blep(p, s1)) * d1 + (2 * q - 1 - blep(q, s2)) * d2
			local t3 = raw - x2
			local t1 = a1 * x1 + a2 * t3
			local t2 = x2 + a2 * x1 + a3 * t3
			x1, x2 = 2 * t1 - x1, 2 * t2 - x2
			t3 = t2 - y2
			t1 = b1 * y1 + b2 * t3
			local t4 = y2 + b2 * y1 + b3 * t3
			y1, y2 = 2 * t1 - y1, 2 * t4 - y2
			t3 = t4 - z2
			t1 = c1 * z1 + c2 * t3
			z1, z2 = 2 * t1 - z1, 2 * (z2 + c2 * z1 + c3 * t3) - z2
			out[i] = out[i] + (t4 + t1 * bell * 0.5) * 1.15 * g
		end
		v.p[o + 1], v.p[o + 2] = p, q
		x[j + 1], x[j + 2], x[j + 3], x[j + 4], x[j + 5], x[j + 6] = x1, x2, y1, y2, z1, z2
	end
end

-- Noise narrowed round the note's own partials. tab: { ratio, level, q }.
local function rubbed(e, n, L, R, g0, g1, tab, pure)
	local v = e.w
	if not v then v = { r = 5501, x = {} }; for i = 1, #tab * 4 do v.x[i] = 0 end; e.w = v end
	while #v.x < #tab * 4 do v.x[#v.x + 1] = 0 end
	local x, step, r = v.x, (g1 - g0) / n, v.r
	for k, t in ipairs(tab) do
		local f = e.f * t[1]
		if f < 9000 then
			local a1, a2, a3, d = filter(f, t[3])
			local up = d * (t[3] * 1800 / f) ^ 0.5 * t[2]
			local j, g = k * 4 - 3, g0
			local x1, x2, y1, y2 = x[j], x[j + 1], x[j + 2], x[j + 3]
			for i = 0, n - 1 do
				g = g + step
				r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
				local noise = r * NOISE
				local t3 = noise - x2
				local t1 = a1 * x1 + a2 * t3
				x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
				L[i] = L[i] + t1 * up * g
				r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
				t3 = r * NOISE - y2
				t1 = a1 * y1 + a2 * t3
				y1, y2 = 2 * t1 - y1, 2 * (y2 + a2 * y1 + a3 * t3) - y2
				R[i] = R[i] + t1 * up * g
			end
			x[j], x[j + 1], x[j + 2], x[j + 3] = x1, x2, y1, y2
		end
	end
	v.r = r
	if pure > 0 then
		local p, q, s1, s2, g = e.p, e.q, e.f / RATE, e.f * 1.0013 / RATE, g0
		for i = 0, n - 1 do
			g = g + step
			p = p + s1; if p >= 1 then p = p - 1 end
			q = q + s2; if q >= 1 then q = q - 1 end
			L[i] = L[i] + (sin(p * TAU) + 0.16 * sin(p * 2 * TAU) + 0.05 * sin(p * 3 * TAU)) * pure * g
			R[i] = R[i] + (sin(q * TAU) + 0.16 * sin(q * 2 * TAU) + 0.05 * sin(q * 3 * TAU)) * pure * g
		end
		e.p, e.q = p, q
	end
end
local GLASS = { { 1, 1.1, 90 }, { 2.32, 0.5, 140 }, { 4.25, 0.26, 160 }, { 6.63, 0.1, 160 } }
function Tones.glass(e, n, L, R, g0, g1, c) rubbed(e, n, L, R, g0, g1, GLASS, 0.3) end
local BREATH = { { 1, 0.55, 14 }, { 2, 0.16, 12 }, { 3, 0.07, 9 } }
function Tones.breath(e, n, L, R, g0, g1, c) rubbed(e, n, L, R, g0, g1, BREATH, 0.5) end
local METAL = { { 1, 0.9, 50 }, { 1.47, 0.7, 70 }, { 2.09, 0.6, 80 }, { 2.56, 0.45, 80 }, { 3.93, 0.35, 90 }, { 5.37, 0.2, 90 } }
function Tones.metal(e, n, L, R, g0, g1, c) rubbed(e, n, L, R, g0, g1, METAL, 0) end

-- A ringing thing as its own partials, each a sine to an ear a hair apart from
-- the other ear's, each coming and going by itself. That slow beating, and two
-- chords' worth of it at a change, is the whole of the richness here, so the
-- partials are true harmonics or near it: a real gong's or bar's aren't, and a
-- chord of them is a headache.
-- tab: { ratio, level, Hz between the ears, seconds to come and go, how much }.
-- shape(k, t, f): how much of partial k there is now.
local function bank(e, n, L, R, g0, g1, tab, shape, l, r)
	local v = e.v
	if not v then
		v = { t = (e.f * 3.7) % 50 }
		for k = 1, #tab * 2 do local a = (k * 0.618 + e.f) % 1 * TAU; v[k] = { cos(a), sin(a), 0 } end
		e.v = v
	end
	v.t = v.t + n / RATE
	for k, p in ipairs(tab) do
		local f = e.f * p[1]
		if f < 5000 then
			-- (past 1500 Hz it thins out, whatever the note: that's where it starts to hurt)
			local a = p[2] * shape(k, v.t, f) * min(1, 1500 / f) * g1
			for ear = 0, 1 do
				local o, out = v[k * 2 - 1 + ear], ear == 0 and L or R
				local w = (f + (ear - 0.5) * p[3]) * TAU / RATE
				local goal = a * (ear == 0 and (l or 1) or r or 1) * (1 - p[5] * (0.5 + 0.5 * sin(v.t * TAU / p[4] + k * 2.4 + ear * 1.9)))
				local co, si, x, y, h, d = cos(w), sin(w), o[1], o[2], o[3], (goal - o[3]) / n
				for i = 0, n - 1 do
					h = h + d
					x, y = x * co - y * si, x * si + y * co
					out[i] = out[i] + y * h
				end
				local fix = 1.5 - 0.5 * (x * x + y * y)
				o[1], o[2], o[3] = x * fix, y * fix, goal
			end
		end
	end
end

-- A bronze bowl with a stick going round its rim: round, and throbbing as it goes.
local BOWL = { { 1, 1, 0.5, 5.3, 0.35 }, { 2, 0.5, 0.8, 7.1, 0.6 }, { 3, 0.34, 1.1, 4.3, 0.75 }, { 4, 0.2, 0.9, 6.1, 0.8 }, { 5, 0.13, 1.4, 8.3, 0.9 }, { 6, 0.12, 1.2, 3.7, 0.9 }, { 8, 0.08, 1.7, 5.9, 0.95 } }
local RIM = { { 1, 0.4, 130 }, { 2.76, 0.34, 200 }, { 5.27, 0.17, 240 } }
function Tones.bowls(e, n, L, R, g0, g1, c)
	-- (the stick: from one ear round to the other, every couple of seconds)
	local t = (e.v and e.v.t or 0) * TAU / (2.1 + e.f % 1)
	bank(e, n, L, R, g0, g1, BOWL, function(k) return k == 1 and 1 or 0.45 + 0.75 * c.g * c.swell end, 0.72 + 0.28 * sin(t), 0.72 - 0.28 * sin(t))
	rubbed(e, n, L, R, g0, g1, RIM, 0)
end

-- A great gong brushed up from nothing: the deep of it first, then everything
-- above blooming out as it swells, and the top the first to go.
local GONG = { { 1, 0.9, 0.35, 9.1, 0.3 }, { 1.5, 0.42, 0.5, 7.3, 0.6 }, { 2, 0.7, 0.6, 6.1, 0.5 }, { 3, 0.6, 0.8, 5.3, 0.6 }, { 4, 0.46, 1, 7.9, 0.7 }, { 4.5, 0.2, 1.1, 4.7, 0.8 },
	{ 5, 0.28, 1.2, 6.7, 0.8 }, { 6, 0.34, 1.3, 4.1, 0.75 }, { 8, 0.27, 1.5, 5.1, 0.8 }, { 9, 0.18, 1.6, 3.9, 0.85 }, { 10, 0.14, 1.7, 4.9, 0.85 }, { 12, 0.16, 1.9, 3.3, 0.85 }, { 16, 0.1, 2.1, 2.9, 0.9 } }
local PLATE = { { 1.52, 0.55, 60 }, { 2.41, 0.6, 75 }, { 3.37, 0.6, 85 }, { 4.72, 0.55, 95 }, { 6.35, 0.42, 100 }, { 8.9, 0.3, 110 }, { 12.1, 0.16, 120 } }
function Tones.gong(e, n, L, R, g0, g1, c)
	local up = c.g * c.g * c.swell
	bank(e, n, L, R, g0, g1, GONG, function(k) return k < 4 and 1 or 1.5 * up ^ (0.35 + 0.13 * k) end)
	local was = e.up or up
	e.up = up
	rubbed(e, n, L, R, g0 * was, g1 * up, PLATE, 0)
end

-- Steel, bowed: the bow finds one harmonic after another, up and back down, so
-- it sings. Each note has its own place from left to right.
local STEEL = {}
for k = 1, 11 do STEEL[k] = { k, 0.75 / k ^ 0.35, 0.3 + 0.12 * k, 3.1 + (k * 2.3) % 4, 0.4 } end
local EDGE = { { 2.09, 0.22, 110 }, { 3.93, 0.2, 130 }, { 5.37, 0.13, 140 } }
function Tones.steel(e, n, L, R, g0, g1, c)
	local side = 0.75 * sin(e.f * 1.7)
	local t = e.v and e.v.t or 0
	local top = 2.1 + 3.6 * (0.5 - 0.5 * cos(t * TAU / 11)) * (0.4 + 0.6 * c.swell)
	bank(e, n, L, R, g0, g1, STEEL, function(k)
		local d = (k - top) / 1.15
		return (k == 1 and 0.55 or 0.1) + 0.8 * exp(-d * d)
	end, 1 - 0.8 * max(0, side), 1 + 0.8 * min(0, side))
	rubbed(e, n, L, R, g0, g1, EDGE, 0)
end

-- A consort of big wooden strings: two players an ear, each a little unsteady,
-- through the same wooden body.
local BODY = { { 190, 2.2, 0.55 }, { 310, 3, 0.75 }, { 520, 3, 0.55 }, { 940, 2.5, 0.28 } }
function Tones.wood(e, n, L, R, g0, g1, c)
	local v = e.v
	if not v then
		v = { t = (e.f * 1.91) % 40, p = {}, x = {}, l = {} }
		for i = 1, 4 do v.p[i] = (i * 0.618 + e.f) % 1 end
		for i = 1, 24 do v.x[i] = 0 end
		e.v = v
	end
	v.t = v.t + n / RATE
	local x, step, buf, wide = v.x, (g1 - g0) / n, v.l, c.beat - 1
	local a1, a2, a3 = filter(min(2000, 300 + e.f * (1.2 + c.bright * c.g * c.swell)), 0.7)
	for ear = 0, 1 do
		local o, out, j = ear * 2, ear == 0 and L or R, ear * 12
		local w = v.t * (0.9 + 0.23 * ear) + ear * 3
		local s1 = e.f / RATE * (1 + wide * (0.6 * sin(w * 1.3) + 0.35 * sin(w * 5.1) - 0.45))
		local s2 = e.f / RATE * (1 + wide * (0.6 * sin(w * 1.7 + 2) + 0.35 * sin(w * 4.3) + 0.45))
		local p, q, x1, x2, g = v.p[o + 1], v.p[o + 2], x[j + 1], x[j + 2], g0
		for i = 0, n - 1 do
			g = g + step
			p = p + s1; if p >= 1 then p = p - 1 end
			q = q + s2; if q >= 1 then q = q - 1 end
			local t3 = p + q - 1 - 0.5 * (blep(p, s1) + blep(q, s2)) - x2
			local t1 = a1 * x1 + a2 * t3
			local t2 = x2 + a2 * x1 + a3 * t3
			x1, x2 = 2 * t1 - x1, 2 * t2 - x2
			buf[i] = t2 * g
			out[i] = out[i] + t2 * g * 0.5
		end
		v.p[o + 1], v.p[o + 2], x[j + 1], x[j + 2] = p, q, x1, x2
		for m, b in ipairs(BODY) do
			local b1, b2, b3, d = filter(b[1], b[2])
			d = d * b[3] * 1.5
			local at = j + 1 + m * 2
			x1, x2 = x[at], x[at + 1]
			for i = 0, n - 1 do
				local t3 = buf[i] - x2
				local t1 = b1 * x1 + b2 * t3
				x1, x2 = 2 * t1 - x1, 2 * (x2 + b2 * x1 + b3 * t3) - x2
				out[i] = out[i] + t1 * d
			end
			x[at], x[at + 1] = x1, x2
		end
	end
end

-- Two narrow pulses a little apart; the loudness leans from ear to ear a few
-- times a second.
function Tones.reeds(e, n, L, R, g0, g1, c)
	local s1, s2, step = e.f / RATE, e.f * c.beat / RATE, (g1 - g0) / n
	local a1, a2, a3 = filter(min(2600, e.f * c.bright + 260), c.ring)
	local p, q, o, x1, x2 = e.p, e.q, e.o, e.x1, e.x2
	local so = 2.7 / RATE
	for i = 0, n - 1 do
		g0 = g0 + step
		p = p + s1; if p >= 1 then p = p - 1 end
		q = q + s2; if q >= 1 then q = q - 1 end
		o = o + so; if o >= 1 then o = o - 1 end
		local h = p + 0.22; if h >= 1 then h = h - 1 end
		local j = q + 0.3; if j >= 1 then j = j - 1 end
		local x = 2 * (p - h) - blep(p, s1) + blep(h, s1) + 2 * (q - j) - blep(q, s2) + blep(j, s2)
		local t3 = x - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		t2 = t2 * g0 * 0.62
		local lean = 0.3 * sin(o * TAU)
		L[i], R[i] = L[i] + t2 * (1 + lean), R[i] + t2 * (1 - lean)
	end
	e.p, e.q, e.o, e.x1, e.x2 = p, q, o, x1, x2
end

-- A section of erhus, two of them an octave down: each its own hand and its own
-- place from left to right, through the skin's resonances. They hold still: much
-- of a vibrato makes a busy noise of five of them, and a theremin of one.
local SKIN = { { 560, 1, 0.8 }, { 1100, 1.5, 0.7 }, { 1900, 1.5, 0.2 } }
local PLAYERS = { { 1, -0.7, 5.1 }, { 1, 0.6, 5.9 }, { 1, 0, 5.5 }, { 0.5, -0.35, 4.7 }, { 0.5, 0.4, 5.3 } }
function Tones.erhus(e, n, L, R, g0, g1, c)
	local v = e.v
	if not v then v = { t = (e.f * 1.37) % 9, x = {}, p = {}, l = {}, r = {} }; for i = 1, 12 do v.x[i] = 0 end; for i = 1, 5 do v.p[i] = (i * 0.618 + e.f) % 1 end; e.v = v end
	v.t = v.t + n / RATE
	local l, r, step, x = v.l, v.r, (g1 - g0) / n, v.x
	for i = 0, n - 1 do l[i], r[i] = 0, 0 end
	for k, w in ipairs(PLAYERS) do
		local s = e.f * w[1] / RATE * 2 ^ ((3 * sin(v.t * TAU * w[3] + k * 2) + 4 * sin(k * 4.1)) / 1200)
		local p, a, b = v.p[k], 1 - w[2] * 0.6, 1 + w[2] * 0.6
		for i = 0, n - 1 do
			p = p + s; if p >= 1 then p = p - 1 end
			local y = 2 * p - 1 - blep(p, s)
			l[i], r[i] = l[i] + y * a, r[i] + y * b
		end
		v.p[k] = p
	end
	for j, t in ipairs(SKIN) do
		local a1, a2, a3, q = filter(t[1], t[2])
		q = q * t[3] * 0.5
		for ear = 0, 1 do
			local from, to, at, g = ear == 0 and l or r, ear == 0 and L or R, (j - 1) * 4 + ear * 2 + 1, g0
			local x1, x2 = x[at], x[at + 1]
			for i = 0, n - 1 do
				g = g + step
				local t3 = from[i] - x2
				local t1 = a1 * x1 + a2 * t3
				x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
				to[i] = to[i] + t1 * q * g
			end
			x[at], x[at + 1] = x1, x2
		end
	end
end

-- Struck notes: how loud each harmonic starts and how many seconds it lasts at
-- 220 Hz. felt and wire are strings (the higher the harmonic, the sharper and
-- the shorter); a tine is one bar and the pickup's growl.
local STRUCK = {
	felt = { attack = 0.006, sharp = 0.0004, { 1, 3.4 }, { 0.5, 2.2 }, { 0.24, 1.4 }, { 0.12, 0.8 }, { 0.07, 0.5 }, { 0.03, 0.3 } },
	wire = { attack = 0.002, sharp = 0.0001, { 0.7, 1.9 }, { 0.8, 1.5 }, { 0.6, 1.1 }, { 0.5, 0.8 }, { 0.36, 0.55 }, { 0.3, 0.42 }, { 0.2, 0.3 }, { 0.14, 0.22 } },
	tines = { attack = 0.003, sharp = 0, trem = 4.3, { 1, 3 }, { 0.34, 1.2 }, { 0.2, 0.7 }, { 0.05, 0.4 }, { 0.03, 0.2 } },
}
function Tones.drop(o, n, L, R)
	local k = STRUCK[o.tone]
	local l, r = cos((o.side + 1) * pi / 4) * o.hard, sin((o.side + 1) * pi / 4) * o.hard
	local rise = 1 - exp(-1 / (RATE * k.attack))
	for h, t in ipairs(k) do
		local f = o.f * h * (1 + k.sharp * h * h)
		local e = o.e[h] or t[1]
		if e > 0.0003 and f < 9000 then
			local fall, p, s = exp(-1 / (RATE * t[2] * 0.5 * (220 / o.f) ^ 0.5)), o.p[h] or 0, f / RATE
			local a = o["a" .. h] or 0
			local lean, turn, ts = k.trem and 0.3 or 0, o.turn or 0, (k.trem or 0) / RATE
			for i = 0, n - 1 do
				a = a + (1 - a) * rise
				e = e * fall
				p = p + s; if p >= 1 then p = p - 1 end
				turn = turn + ts
				local x = sin(p * TAU) * e * a
				local w = lean * sin(turn * TAU)
				L[i], R[i] = L[i] + x * l * (1 + w), R[i] + x * r * (1 - w)
			end
			o["a" .. h], o.p[h], o.e[h] = a, p, e
			if h == #k or h == 1 then o.nextTurn = turn end
		end
	end
	o.turn = (o.nextTurn or 0) % 1
end

return Tones
