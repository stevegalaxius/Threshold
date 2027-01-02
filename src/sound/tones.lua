--[[
	What plays the music's chords (src/sound/music.lua), so that one place's
	pad isn't another's in a different key. Each is a way of making a sound, not
	a setting of the same one:

	  strings  pairs of saws through a low-pass, hollow taking out the even
	           harmonics (Jove, the Diwan, the Estates, Black Hexagon)
	  choir    six throats a little apart, through a mouth that opens as the
	           note comes up (Zhuhai)
	  brass    its edge follows its loudness, as breath into a horn does, so a
	           swell blooms (Providence)
	  halo     the harmonics of a note each coming and going by themselves, from
	           one side to the other (the Concern)
	  bow      one string bowed hard over a skin: a whole tune on one bow (the
	           theme at Mars). It is the only one whose pitch moves
	  organ    a few pure pipes at whole multiples and a slow turning speaker
	           (nobody now: held low, it was heard as an organ in the machinery)
	  glass    a wet finger on the rim: nearly pure, and never quite even
	           (Mercury)
	  breath   air over the mouth of a pipe, with just enough note in it
	           (Bowman Atmospherics)
	  reeds    a thin buzz beating against itself, side to side (the Brand)
	  metal    noise through the resonances of a bowed plate (deadspace)

	Tones[tone](e, n, L, R, g0, g1, c): add n samples of note e (e.f, Hz) going
	from level g0 to g1. e keeps whatever it needs between blocks. c: the
	place's hollow, bright, ring, shine and beat (a ratio), g (how far in the note
	is, 0..1), swell (0..1) and t (seconds).
	Tones.drop(o, n, L, R): a struck note o, dying away.
	Tones.struck[tone]: whether a tone is one of those.
	No pitch here may slide, for that is a siren. bow alone steps from note to
	note in a twentieth of a second and has a player's vibrato, as an erhu must.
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

-- Three throats an ear, and no two agree: each wanders a few cents round the
-- note by itself, which is what makes them people and not one buzzer. A throat
-- is far duller than a saw, and left bright a crowd of them is a hive of bees.
-- Then the mouth, from "oo" to "ah" as the note comes up.
local OO, AH, SHARE = { 340, 700, 2500 }, { 610, 1040, 2600 }, { 1, 0.42, 0.1 }
function Tones.choir(e, n, L, R, g0, g1, c)
	local v = e.v
	if not v then
		v = { p = {}, s = {}, x = {}, d = { 0, 0, 0, 0 }, t = (e.f * 7.13) % 60 }
		for i = 1, 6 do v.p[i] = (i * 0.618 + e.f) % 1 end
		for i = 1, 12 do v.x[i] = 0 end
		e.v = v
	end
	v.t = v.t + n / RATE
	local open = c.g * c.g * (0.6 + 0.4 * c.swell)
	local wide = c.beat - 1
	local dull = 1 - exp(-TAU * max(900, e.f * 2.6) / RATE)
	local step, x = (g1 - g0) / n, v.x
	local b = {}
	for k = 1, 3 do
		local a1, a2, a3, q = filter(OO[k] + (AH[k] - OO[k]) * open, k == 1 and 3.2 or 6)
		b[k] = { a1, a2, a3, q * SHARE[k] * (k == 2 and 0.5 + 0.5 * open or 1) }
	end
	local A, B, C = b[1], b[2], b[3]
	local a1, a2, a3, a4, b1, b2, b3, b4, c1, c2, c3, c4 = A[1], A[2], A[3], A[4], B[1], B[2], B[3], B[4], C[1], C[2], C[3], C[4]
	for ear = 0, 1 do
		local out, o = ear == 0 and L or R, ear * 3
		local s = {}
		for i = 1, 3 do
			local w = o + i
			s[i] = e.f / RATE * (1 + wide * (sin(v.t * (1.3 + 0.37 * w) + w * 2.1) + 0.8 * (i - 2) + 0.3 * sin(v.t * (29 + 1.3 * w))))
		end
		local s1, s2, s3, p1, p2, p3 = s[1], s[2], s[3], v.p[o + 1], v.p[o + 2], v.p[o + 3]
		local d1, d2 = v.d[ear * 2 + 1], v.d[ear * 2 + 2]
		local j = ear * 6
		local x1, x2, y1, y2, z1, z2 = x[j + 1], x[j + 2], x[j + 3], x[j + 4], x[j + 5], x[j + 6]
		local g = g0
		for i = 0, n - 1 do
			g = g + step
			p1 = p1 + s1; if p1 >= 1 then p1 = p1 - 1 end
			p2 = p2 + s2; if p2 >= 1 then p2 = p2 - 1 end
			p3 = p3 + s3; if p3 >= 1 then p3 = p3 - 1 end
			local raw = 2 * (p1 + p2 + p3) - 3 - blep(p1, s1) - blep(p2, s2) - blep(p3, s3)
			d1 = d1 + (raw - d1) * dull
			local w = d1
			local t3 = w - x2; local t1 = a1 * x1 + a2 * t3
			x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
			local y = t1 * a4
			t3 = w - y2; t1 = b1 * y1 + b2 * t3
			y1, y2 = 2 * t1 - y1, 2 * (y2 + b2 * y1 + b3 * t3) - y2
			y = y - t1 * b4
			t3 = w - z2; t1 = c1 * z1 + c2 * t3
			z1, z2 = 2 * t1 - z1, 2 * (z2 + c2 * z1 + c3 * t3) - z2
			out[i] = out[i] + (y + t1 * c4 + d1 * 0.16) * 1.4 * g
		end
		v.p[o + 1], v.p[o + 2], v.p[o + 3] = p1, p2, p3
		v.d[ear * 2 + 1], v.d[ear * 2 + 2] = d1, d2
		x[j + 1], x[j + 2], x[j + 3], x[j + 4], x[j + 5], x[j + 6] = x1, x2, y1, y2, z1, z2
	end
end

-- The filter opens with the square of how loud it is, and the lip buzzes.
function Tones.brass(e, n, L, R, g0, g1, c)
	local s1 = e.f / RATE
	local blow = c.g * c.g * (0.35 + 0.65 * c.swell)
	local a1, a2, a3 = filter(min(3600, e.f * (1.1 + c.bright * blow) + 420 * blow), 1.1)
	pad(e, n, L, R, s1, s1 * c.beat, s1, 0, a1, a2, a3, g0, g1, 0)
end

-- Stops: 8, 5 1/3, 4, 2 2/3 and 2 foot.
function Tones.organ(e, n, L, R, g0, g1, c)
	local p, step = e.p, (g1 - g0) / n
	local s = e.f / RATE * 0.5
	local turn = c.t * TAU * 0.7 + e.f
	-- (the speaker turns: nearer one ear, then the other)
	local l, r = 0.8 + 0.2 * sin(turn), 0.8 + 0.2 * sin(turn + 2.2)
	local l0, r0 = e.y1 ~= 0 and e.y1 or l, e.y2 ~= 0 and e.y2 or r
	local dl, dr = (l - l0) / n, (r - r0) / n
	for i = 0, n - 1 do
		g0, l0, r0 = g0 + step, l0 + dl, r0 + dr
		p = p + s; if p >= 1 then p = p - 1 end
		local w = p * 2 * TAU
		local x = sin(w) + 0.3 * sin(w * 1.5) + 0.55 * sin(w * 2) + 0.26 * sin(w * 3) + 0.16 * sin(w * 4) + 0.07 * sin(w * 6)
		x = x * g0 * 0.62
		x = x / (1 + abs(x) * 0.25)
		L[i], R[i] = L[i] + x * l0, R[i] + x * r0
	end
	e.p, e.y1, e.y2 = p, l, r
end

-- Noise narrowed round the note's own partials. tab: { ratio, level, q }.
local function rubbed(e, n, L, R, g0, g1, tab, pure)
	local v = e.v
	if not v then v = { r = 5501, x = {} }; for i = 1, #tab * 4 do v.x[i] = 0 end; e.v = v end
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

-- Every harmonic of the note comes and goes by itself and keeps its own place
-- between the ears, so a chord is never the same from one moment to the next
-- and has no front to it at all.
local HALO = 9
function Tones.halo(e, n, L, R, g0, g1, c)
	local v = e.v
	if not v then
		v = { t = (e.f * 3.77) % 90, x = {}, y = {}, l = {}, r = {} }
		for k = 1, HALO do local a = (k * 0.618 + e.f) % 1 * TAU; v.x[k], v.y[k] = cos(a), sin(a) end
		e.v = v
	end
	v.t = v.t + n / RATE
	local step = (g1 - g0) / n
	for k = 1, HALO do
		local f = e.f * k
		if f < 4200 then
			-- (the third and the fifth stand out a little, and the top opens with the swell)
			local level = (k == 3 and 1.15 or k == 5 and 1.1 or 1) / k ^ (1.6 - 0.45 * c.swell) * 0.9
			local w = v.t * (0.31 + 0.083 * ((k * 5) % 7)) + k * 2.4
			local here = level * (0.62 + 0.38 * sin(w))
			local lean = k == 1 and 0.15 or 0.6
			local l, r = here * (1 + lean * sin(w * 0.47 + k)), here * (1 - lean * sin(w * 0.47 + k))
			local l0, r0 = v.l[k] or l, v.r[k] or r
			v.l[k], v.r[k] = l, r
			local dl, dr = (l - l0) / n, (r - r0) / n
			-- (each a hair off its true place, so they never lock into one tone)
			local a = TAU * (f + 0.19 * sin(k * 7.7 + e.f)) / RATE
			local ca, sa, x, y, g = cos(a), sin(a), v.x[k], v.y[k], g0
			for i = 0, n - 1 do
				x, y = x * ca - y * sa, x * sa + y * ca
				g, l0, r0 = g + step, l0 + dl, r0 + dr
				L[i], R[i] = L[i] + y * l0 * g, R[i] + (y * 0.8 + x * 0.6) * r0 * g
			end
			local fix = 1 / (x * x + y * y) ^ 0.5
			v.x[k], v.y[k] = x * fix, y * fix
		end
	end
end

-- An erhu. The note is reached quickly, and only then does the hand begin to
-- rock; the bow bites a little at each new one. The skin has a few resonances of
-- its own, which stay where they are whatever the note: that is the voice in it.
-- e.since: seconds since the note began.
local SKIN = { { 520, 1.6, 0.6 }, { 1050, 2.4, 0.95 }, { 1750, 2.6, 0.7 }, { 2900, 2.2, 0.4 } }
function Tones.bow(e, n, L, R, g0, g1, c)
	local v = e.v
	if not v then v = { f = e.f * 2 ^ (-1.5 / 12), t = 0, x = {}, bite = 1 }; for i = 1, 8 do v.x[i] = 0 end; e.v = v end
	local dt = n / RATE
	v.t = v.t + dt
	v.f = v.f * (e.f / v.f) ^ (1 - exp(-dt / 0.022))
	local hand = max(0, min(1, (e.since - 0.28) / 0.7))
	local rock = sin(v.t * TAU * (5.3 + 0.35 * sin(v.t * 0.9)))
	local f = v.f * 2 ^ (hand * 0.2 * rock / 12)
	local bite = (1 - 0.4 * exp(-e.since / 0.05)) * (1 + 0.07 * hand * rock)
	local b0, bs = v.bite, (bite - v.bite) / n
	v.bite = bite
	local a = 1 - exp(-TAU * min(5200, f * 7) / RATE)
	local s, p, d, x, step = f / RATE, e.p, e.q, v.x, (g1 - g0) / n
	local k = {}
	for i, t in ipairs(SKIN) do local a1, a2, a3, q = filter(t[1], t[2]); k[i] = { a1, a2, a3, q * t[3] * (i % 2 == 0 and -1 or 1) } end
	if not v.buf then v.buf = {} end
	local buf = v.buf
	for i = 0, n - 1 do
		p = p + s; if p >= 1 then p = p - 1 end
		d = d + (2 * p - 1 - blep(p, s) - d) * a
		buf[i + 1] = d
	end
	for j = 1, 4 do
		local a1, a2, a3, q = k[j][1], k[j][2], k[j][3], k[j][4]
		local x1, x2, g, b = x[j * 2 - 1], x[j * 2], g0, b0
		-- (the higher it is, the more it leans to one side: one string, but not a dot)
		local l, r = q * (j == 3 and 0.7 or 1), q * (j == 2 and 0.75 or 1)
		for i = 0, n - 1 do
			g, b = g + step, b + bs
			local t3 = buf[i + 1] - x2
			local t1 = a1 * x1 + a2 * t3
			x1, x2 = 2 * t1 - x1, 2 * (x2 + a2 * x1 + a3 * t3) - x2
			L[i], R[i] = L[i] + t1 * l * g * b, R[i] + t1 * r * g * b
		end
		x[j * 2 - 1], x[j * 2] = x1, x2
	end
	e.p, e.q = p, d
end

-- Struck notes: how loud each harmonic starts and how many seconds it lasts at
-- 220 Hz. felt and wire are strings (the higher the harmonic, the sharper and
-- the shorter); a tine is one bar and the pickup's growl.
local STRUCK = {
	felt = { attack = 0.006, sharp = 0.0004, { 1, 3.4 }, { 0.5, 2.2 }, { 0.24, 1.4 }, { 0.12, 0.8 }, { 0.07, 0.5 }, { 0.03, 0.3 } },
	wire = { attack = 0.002, sharp = 0.0001, { 0.7, 1.9 }, { 0.8, 1.5 }, { 0.6, 1.1 }, { 0.5, 0.8 }, { 0.36, 0.55 }, { 0.3, 0.42 }, { 0.2, 0.3 }, { 0.14, 0.22 } },
	tines = { attack = 0.003, sharp = 0, trem = 4.3, { 1, 3 }, { 0.34, 1.2 }, { 0.2, 0.7 }, { 0.05, 0.4 }, { 0.03, 0.2 } },
	-- (a soft pluck with the hand on the strings)
	mute = { attack = 0.014, sharp = 0, { 1, 1.5 }, { 0.5, 0.8 }, { 0.3, 0.5 }, { 0.13, 0.32 }, { 0.07, 0.22 } },
}
Tones.struck = STRUCK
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
