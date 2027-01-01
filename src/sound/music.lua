--[[
	The music: worked out as it plays, from the moods in data/music.lua, so
	it never repeats and never loops. Runs in the audio thread beside the
	mixer (src/sound/mixer.lua); no LÖVE calls, so the command line tool can
	render it too.

	  Music.new()                    a player, silent until told a mood
	  Music.set(m, mood, key)        where you are: a mood's name and a 0..1 that
	                                 picks the key, so each place has its own
	  Music.fill(m, L, R, n, gain)   add n stereo samples to L and R

	What it's made of, all from one chord at a time:
	  pad    the chord held by pairs of saws a hair apart, one of each pair
	         per ear, through a slow low-pass. Each voice moves to its nearest
	         note in the next chord, one after another, as strings would
	  low    the chord's root an octave down, nearly a sine
	  lead   now and then a slow bowed note over it, a step or two from the last
	  pulse  a low note gated on every step of the tempo: the fight's drive
	  air    breath of noise, gated by the pulse when there is one
	The lead and the pulse go through an echo that crosses from ear to ear.
	Moods melt into each other: every number is a blend of all of them,
	weighted by how far each has come in or gone out.
]]
local bit = require("bit")
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Moods = require("data.music")
local bxor, lshift, rshift = bit.bxor, bit.lshift, bit.rshift
local sin, tan, abs, min, max, pi, exp, floor = math.sin, math.tan, math.abs, math.min, math.max, math.pi, math.exp, math.floor
local RATE, TAU, NOISE = Synth.RATE, 2 * math.pi, 1 / 2147483648
local blep = Synth.blep

local Music = {}
local NAMES = {}
for name in pairs(Moods) do NAMES[#NAMES + 1] = name end
table.sort(NAMES)
local PADS = 5
local NUMBERS = { "pad", "bright", "drift", "low", "lead", "gap", "pulse", "gate", "tempo", "air", "airAt" }
-- (how fast one mood gives way to another, a share a second)
local FADE = 0.18
local ECHO_L, ECHO_R = floor(RATE * 0.47), floor(RATE * 0.62)

local function filter(c, q)
	local g, k = tan(pi * min(0.45, max(12, c) / RATE)), 1 / q
	local a1 = 1 / (1 + g * (g + k))
	return a1, g * a1, g * g * a1, k
end

local function random(m)
	m.rng = Synth.nextRandom(m.rng)
	return (m.rng % 1000003) / 1000003
end

function Music.new(seed)
	local m = { rng = Synth.seedState(seed or 11), weight = {}, mood = nil, key = 0, t = 0,
		chord = 0, nextChord = 0, pads = {}, lead = { f = 220, env = 0, goal = 0, p = 0, q = 0.3, v = 0, x1 = 0, x2 = 0, rest = 4 },
		pulse = { p = 0, q = 0.5, step = 0, at = 0, env = 0, x1 = 0, x2 = 0 },
		fl = { 0, 0, 0, 0, 0, 0, 0, 0 }, low = { p = 0, f = 55, goal = 55 },
		echoL = ffi.new("float[?]", ECHO_L), echoR = ffi.new("float[?]", ECHO_R), eAt = 0, eL = 0, eR = 0,
		level = 0 }
	for k = 1, PADS do
		m.pads[k] = { f = 110 * k, goal = 110 * k, g = 0, want = 0, wait = 0, p = random(m), q = random(m), w = random(m) * 100 }
	end
	for _, name in ipairs(NAMES) do m.weight[name] = 0 end
	return m
end

function Music.set(m, mood, key)
	if mood and not Moods[mood] then mood = nil end
	m.mood, m.key = mood, key or m.key
end

-- The mood that leads, which chooses the chords.
local function leading(m)
	local best, w = nil, 0.001
	for _, name in ipairs(NAMES) do if m.weight[name] > w then best, w = name, m.weight[name] end end
	return best
end

-- A scale step to a frequency in the octave above the key's root.
local function note(mood, root, step)
	local s = mood.scale
	local oct = floor(step / #s)
	return root * 2 ^ ((s[step - oct * #s + 1] + 12 * oct) / 12)
end

-- The nearest octave of f to where a voice already is, kept between lo and hi.
local function near(f, at, lo, hi)
	while f < at / 1.42 do f = f * 2 end
	while f > at * 1.42 do f = f / 2 end
	while f < lo do f = f * 2 end
	while f > hi do f = f / 2 end
	return f
end

local function nextChord(m, mood)
	local root = 55 * 2 ^ (floor(m.key * 11.99) / 12)
	m.chord = m.chord % #mood.chords + 1
	local base = mood.chords[m.chord]
	m.root = note(mood, root, base)
	local order = {}
	for k = 1, PADS do order[k] = k end
	-- (they don't all move at once, and not always in the same order)
	for k = PADS, 2, -1 do local j = 1 + floor(random(m) * k); order[k], order[j] = order[j], order[k] end
	for k = 1, PADS do
		local v = m.pads[k]
		local step = mood.stack[k]
		if step then
			v.goal = near(note(mood, root * 2, base + step), v.f, 98, 620)
			v.want = 1 / (1 + 0.35 * (k - 1))
		else
			v.want = 0
		end
	end
	for i, k in ipairs(order) do m.pads[k].wait = m.t + (i - 1) * (0.5 + random(m) * 0.6) end
	m.low.goal = near(m.root, m.low.f, 41, 82)
	m.nextChord = m.t + mood.change[1] + random(m) * (mood.change[2] - mood.change[1])
end

-- The blend of every mood's numbers as things stand.
local mix = {}
local function blend(m)
	local total = 0
	for _, name in ipairs(NAMES) do total = total + m.weight[name] end
	for _, key in ipairs(NUMBERS) do mix[key] = 0 end
	if total < 0.0001 then return mix, 0 end
	for _, name in ipairs(NAMES) do
		local w = m.weight[name] / total
		if w > 0 then
			local mood = Moods[name]
			for _, key in ipairs(NUMBERS) do mix[key] = mix[key] + (mood[key] or 0) * w end
		end
	end
	return mix, min(1, total)
end

function Music.fill(m, L, R, n, gain)
	local dt = n / RATE
	m.t = m.t + dt
	for _, name in ipairs(NAMES) do
		local goal = name == m.mood and 1 or 0
		local w = m.weight[name]
		m.weight[name] = w + max(-FADE * dt, min(FADE * dt, goal - w))
	end
	local lead = leading(m)
	if not lead then m.level = 0 return end
	local mood = Moods[lead]
	if m.t >= m.nextChord or not m.root then nextChord(m, mood) end
	local x, present = blend(m)
	m.level = m.level + ((gain or 1) * present - m.level) * min(1, dt * 2)
	local level = m.level
	if level < 0.0005 then return end

	-- the pad: each voice moves to its next note when its turn comes
	local glide = 1 - exp(-dt / 1.6)
	local padL, padR = 0, 0
	for k = 1, PADS do
		local v = m.pads[k]
		if m.t >= v.wait then v.f = v.f * (v.goal / v.f) ^ glide end
		v.g = v.g + (v.want - v.g) * min(1, dt * 0.8)
		v.w = v.w + dt
	end
	local a1, a2, a3 = filter(x.bright * (1 + 0.45 * sin(m.t * TAU / 23)), 2.4)
	local fl = m.fl
	local x1, x2, y1, y2 = fl[1], fl[2], fl[3], fl[4]

	-- the low root
	local low = m.low
	low.f = low.f * (low.goal / low.f) ^ glide
	local ls, lp = low.f / RATE, low.p

	-- the lead: rests, then rises on a step or two from its last note
	local ld = m.lead
	ld.rest = ld.rest - dt
	if x.lead > 0.01 and x.gap > 0 and ld.rest <= 0 and ld.goal == 0 then
		local steps = { -2, -1, -1, 1, 1, 2, 0 }
		ld.step = max(4, min(13, (ld.step or 7) + steps[1 + floor(random(m) * #steps)]))
		ld.f = note(mood, 55 * 2 ^ (floor(m.key * 11.99) / 12) * 4, ld.step - 7)
		ld.goal, ld.hold, ld.age = 1, 2 + random(m) * 3, 0
	end
	if ld.goal == 1 then
		ld.age = ld.age + dt
		if ld.age > ld.hold then ld.goal = 0; ld.rest = x.gap * (0.45 + 0.55 * random(m)) end
	end
	ld.env = ld.env + (ld.goal - ld.env) * min(1, dt * (ld.goal == 1 and 0.9 or 0.45))
	local vib = 1 + 0.004 * min(1, (ld.age or 0) / 1.5) * sin(m.t * TAU * 4.7)
	local lf = ld.f * vib
	local ls1, ls2 = lf / RATE, lf * 1.0035 / RATE
	local b1, b2, b3 = filter(min(2400, lf * 2.6), 0.7)
	local leadGain = x.lead * ld.env * 0.3

	-- the pulse: one step of the tempo at a time
	local pu = m.pulse
	local stepLen = 60 / max(30, x.tempo)
	local accent = (Moods[lead].accent or { 1 })
	local pulseGain = x.pulse
	local pf = (m.root or 55)
	while pf > 82 do pf = pf / 2 end
	while pf < 41 do pf = pf * 2 end
	local ps1, ps2 = pf / RATE, pf * 2.004 / RATE
	local hold = x.gate * stepLen
	local decay = exp(-1 / (RATE * max(0.02, stepLen * 0.35)))
	local attack = 1 - exp(-1 / (RATE * 0.004))

	-- air
	local c1, c2, c3, ck = filter(x.airAt * (1 + 0.3 * sin(m.t * TAU / 17)), 1.4)
	local airGain = x.air * 0.5
	local z1, z2, w1, w2 = fl[5], fl[6], fl[7], fl[8]

	-- the echo
	local eL, eR, eAt = m.echoL, m.echoR, m.eAt
	local dampL, dampR = m.eL, m.eR

	local r = m.rng
	local padGain = x.pad * 0.16
	local drift = x.drift / 1200 * 0.6931
	local pads = m.pads
	local v1, v2, v3, v4, v5 = pads[1], pads[2], pads[3], pads[4], pads[5]
	local step = {}
	for k = 1, PADS do
		local v = pads[k]
		local d = exp(drift * sin(v.w * TAU / (9 + 3.7 * k)))
		step[k] = v.f * d / RATE
		step[k + PADS] = v.f * d * (1.0028 + 0.0009 * k) / RATE
	end
	local gains = { v1.g, v2.g, v3.g, v4.g, v5.g }
	local sinceStep, t0 = pu.at, pu.step
	local pe, pp, pq, p1, p2 = pu.env, pu.p, pu.q, pu.x1, pu.x2

	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local noise = r * NOISE
		-- pad: saw pairs, one to each ear
		local sl, sr = 0, 0
		for k = 1, PADS do
			local g = gains[k]
			if g > 0.001 then
				local v = pads[k]
				local s1, s2 = step[k], step[k + PADS]
				local p, q = v.p + s1, v.q + s2
				if p >= 1 then p = p - 1 end
				if q >= 1 then q = q - 1 end
				v.p, v.q = p, q
				sl = sl + (2 * p - 1 - blep(p, s1)) * g
				sr = sr + (2 * q - 1 - blep(q, s2)) * g
			end
		end
		local t3 = sl - x2
		local t1 = a1 * x1 + a2 * t3
		local ol = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * ol - x2
		t3 = sr - y2
		t1 = a1 * y1 + a2 * t3
		local orr = y2 + a2 * y1 + a3 * t3
		y1, y2 = 2 * t1 - y1, 2 * orr - y2
		-- low root
		lp = lp + ls; if lp >= 1 then lp = lp - 1 end
		local sub = sin(lp * TAU) + 0.18 * sin(2 * lp * TAU)
		sub = sub * x.low * 0.22
		-- lead
		local lead1, lead2 = ld.p + ls1, ld.q + ls2
		if lead1 >= 1 then lead1 = lead1 - 1 end
		if lead2 >= 1 then lead2 = lead2 - 1 end
		ld.p, ld.q = lead1, lead2
		local saw = (2 * lead1 - 1 - blep(lead1, ls1)) + (2 * lead2 - 1 - blep(lead2, ls2)) + noise * 0.15
		t3 = saw - ld.x2
		t1 = b1 * ld.x1 + b2 * t3
		local song = ld.x2 + b2 * ld.x1 + b3 * t3
		ld.x1, ld.x2 = 2 * t1 - ld.x1, 2 * song - ld.x2
		song = song * leadGain
		-- pulse
		local beat = 0
		if pulseGain > 0.005 then
			sinceStep = sinceStep + 1 / RATE
			if sinceStep >= stepLen then sinceStep = sinceStep - stepLen; t0 = t0 + 1 end
			local want = sinceStep < hold and accent[t0 % #accent + 1] or 0
			if want > pe then pe = pe + (want - pe) * attack else pe = pe * decay end
			pp = pp + ps1; if pp >= 1 then pp = pp - 1 end
			pq = pq + ps2; if pq >= 1 then pq = pq - 1 end
			local raw = (2 * pp - 1 - blep(pp, ps1)) + 0.5 * (2 * pq - 1 - blep(pq, ps2))
			local g2 = tan(pi * min(0.45, (90 + 1300 * pe * pe) / RATE))
			local hp = g2 / (1 + g2)
			p1 = p1 + (raw - p1) * hp
			p2 = p2 + (p1 - p2) * hp
			beat = p2 * pe * pulseGain * 0.45
		end
		-- air, gated by the pulse when there's one
		t3 = noise - z2
		t1 = c1 * z1 + c2 * t3
		local bandL = ck * t1
		z1, z2 = 2 * t1 - z1, 2 * (z2 + c2 * z1 + c3 * t3) - z2
		local gate = 1 - min(1, pulseGain * 1.6) * (1 - pe)
		local breath = bandL * airGain * gate
		-- the echo, crossing over
		local back = 0.5
		local fromL, fromR = eL[eAt % ECHO_L], eR[eAt % ECHO_R]
		dampL = fromL + (dampL - fromL) * 0.55
		dampR = fromR + (dampR - fromR) * 0.55
		local send = song + beat * 0.35 + (ol + orr) * padGain * 0.3
		eL[eAt % ECHO_L] = send + dampR * back + 1e-18
		eR[eAt % ECHO_R] = send * 0.6 + dampL * back + 1e-18
		eAt = eAt + 1
		local centre = sub + song + beat
		L[i] = L[i] + (ol * padGain + centre + breath + dampL * 0.5) * level
		R[i] = R[i] + (orr * padGain + centre + breath * -0.8 + dampR * 0.5) * level
	end
	m.rng = r
	low.p = lp
	fl[1], fl[2], fl[3], fl[4], fl[5], fl[6], fl[7], fl[8] = x1, x2, y1, y2, z1, z2, w1, w2
	m.eAt, m.eL, m.eR = eAt % (ECHO_L * ECHO_R), dampL, dampR
	pu.at, pu.step, pu.env, pu.p, pu.q, pu.x1, pu.x2 = sinceStep, t0, pe, pp, pq, p1, p2
end

return Music
