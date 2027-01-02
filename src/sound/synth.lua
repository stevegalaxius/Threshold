--[[
	Renders a sound recipe (data/sounds.lua) into samples. Plain LuaJIT with
	no LÖVE calls, so the audio thread (src/sound/mixer.lua) and the command
	line tool (tools/sound/render.lua) share it.

	  Synth.render(recipe, scale, seed[, pause])  ->  left, length in samples, right
	  (right is nil when both ears hear the same)

	scale is how big the thing making the sound is, 1 being what the recipe
	was written for. Bigger things ring lower and longer, so one explosion
	recipe covers a popped drone and a dying hauler, and a modded weapon gets
	a fitting sound from its damage alone.
	seed picks the variation: the noise, and how far each layer's pitch,
	length and level stray (recipe.vary).
	pause, if given, is called every few hundred microseconds of work, so the
	audio thread can render one in a coroutine between two blocks of sound.

	It keeps its own random numbers. LÖVE's are shared by every thread, and
	drawing from them here would change what the simulation rolls next.
]]
local ffi = require("ffi")
local bit = require("bit")
local bxor, lshift, rshift, tobit = bit.bxor, bit.lshift, bit.rshift, bit.tobit
local sqrt, sin, exp, tan, abs, max, min, floor, pi = math.sqrt, math.sin, math.exp, math.tan, math.abs, math.max, math.min, math.floor, math.pi

local Synth = { RATE = 44100, WAVES = { noise = 0, sine = 1, saw = 2, square = 3, tri = 4, fm = 5, crackle = 6, ring = 7, stack = 7, grains = 7, shock = 7, fire = 7, tear = 7, beam = 7, struck = 7, wrench = 7 } }
local RATE = Synth.RATE
local TAU = 2 * pi

-- How pitch, filters and lengths follow the scale.
local PITCH, CUTOFF, LENGTH = -0.6, -0.45, 0.5

-- xorshift: returns the next state; state * 2^-31 is noise in -1..1
local function nextRandom(s)
	s = bxor(s, lshift(s, 13))
	s = bxor(s, rshift(s, 17))
	return bxor(s, lshift(s, 5))
end
Synth.nextRandom = nextRandom
local NOISE = 1 / 2147483648

-- A usable starting state for any seed (xorshift must not start at 0).
function Synth.seedState(seed)
	local s = tobit(seed * 2654435761 % 4294967296)
	if s == 0 then s = 1 end
	for _ = 1, 4 do s = nextRandom(s) end
	return s
end

-- Smooths the jump in a saw or square so it doesn't alias (polyBLEP).
local function blep(t, dt)
	if t < dt then t = t / dt return t + t - t * t - 1 end
	if t > 1 - dt then t = (t - 1) / dt return t * t + t + t + 1 end
	return 0
end
Synth.blep = blep

-- A value that starts at a and settles to b over about tau seconds. Recipes
-- write it as { a, b, tau }, or as one number when it doesn't move.
local function sweep(v, k)
	if type(v) == "table" then return v[1] * k, v[2] * k, v[3] end
	return v * k, v * k, 1
end

-- (a resonance rings on after what set it off has died)
local function combTail(l, pitch) return l.comb and 6.9 / (l.comb[1] * pitch) / -math.log(abs(l.comb[2])) or 0 end

local STRUCK = require("data.struck")
local function layerLength(l, long, pitch)
	if l.wave == "fire" then
		local t = 0
		for _, p in ipairs(l.shape) do t = max(t, p[3] + p[4] + p[5] * 6.9) end
		return ((l.at or 0) + t) * long
	elseif l.wave == "struck" then
		local t, o = 0, STRUCK[l.object] or error("nothing struck called " .. tostring(l.object))
		for i = 1, #o, 5 do
			if o[i] < (l.upto or 1e9) then t = max(t, o[i] + o[i + 2] * 6.9) end
		end
		if o.rest then t = max(t, min((l.upto or 1e9) - (l.from or 0), #o.rest[5] / o.rest[4] * o.rest[1])) end
		return ((l.at or 0) + t / 1000 * (l.long or 1) + (l.rattle and l.rattle[4] or 0)) * long
	elseif l.wave == "shock" and not l.d then return ((l.at or 0) + (l.spread or 0.08) * 6 + (l.len or 0.006) * 40) * long end
	return (l.at or 0) * long + ((l.a or 0) + (l.h or 0) + max(l.d or 0.1, l.tail and l.tail[1] or 0) * 6.9) * long + combTail(l, pitch)
end

function Synth.length(recipe, scale)
	local long, pitch, t = (scale or 1) ^ LENGTH, (scale or 1) ^ PITCH, 0
	for _, l in ipairs(recipe.layers) do t = max(t, layerLength(l, long, pitch)) end
	if recipe.room then t = t + recipe.room[1] * long * 3 + 0.09 end
	if recipe.shell then t = t + recipe.shell[1] * long * 4 end
	return min(t, recipe.max or 6)
end

-- Things that ring ---------------------------------------------------------------

-- How a sheet of plate divides up when it's struck: every whole number of
-- waves across by every whole number along. Dense and never in tune with
-- itself, which is what makes it metal and not a chime.
local PLATE = {}
for i = 1, 12 do for j = 1, 12 do PLATE[#PLATE + 1] = (i * i + j * j * 0.47) / 1.47 end end
table.sort(PLATE)

-- wave = "ring": something struck. n resonances up from f, each with its own
-- length: the high ones die first (damp). A few milliseconds of noise set
-- them off, softened above `strike` Hz, so no two hits start alike.
local function ring(src, count, l, f0, long, cutoff, s, pause)
	local modes, n = l.modes or PLATE, l.n or 24
	if l.modes then n = min(n, #modes) end
	local burst = max(8, floor((l.burst or 0.003) * long * RATE))
	local strike, damp, tilt = (l.strike or 3000) * cutoff, l.damp or 0.7, l.tilt or 0.4
	local total = 0
	for k = 1, n do
		if pause and k % 4 == 0 then pause() end
		s = nextRandom(s); local off = 1 + s * NOISE * (l.modes and 0.002 or 0.025)
		s = nextRandom(s); local amp = l.modes and 1 or 0.65 + 0.35 * s * NOISE
		local ratio = modes[k]
		local f = f0 * ratio * off
		if f < RATE * 0.42 then
			amp = amp * ratio ^ -tilt * exp(-f / strike)
			local tau = l.d * long / ratio ^ damp
			-- each is a pair a hair apart, so it shimmers as it dies
			for pair = 0, 1 do
				local w = TAU * f * (1 + pair * 0.0035) / RATE
				local r = exp(-1 / (tau * RATE))
				local b1, b2, drive = 2 * r * math.cos(w), -r * r, sin(w) * amp * (burst * 0.33) ^ -0.5
				local y1, y2 = 0, 0
				local last = min(count - 1, burst + floor(tau * 6.9 * RATE))
				for i = 0, last do
					local x = 0
					if i < burst then s = nextRandom(s); x = s * NOISE * drive end
					local y = x + b1 * y1 + b2 * y2
					y2, y1 = y1, y
					src[i] = src[i] + y
				end
			end
			total = total + amp * amp
		end
	end
	local g = 1 / max(1e-6, total) ^ 0.5
	for i = 0, count - 1 do src[i] = src[i] * g end
	return s
end

-- What a crash is made of besides resonances: metal crumpling, which is noise.
-- rest = { ms a step, lowest band, ratio, bands, levels }, one letter a level
-- (data/struck.lua). Each band is noise held to the level measured there.
local function crumple(src, count, rest, long, pitch, from, upto, s, pause)
	local hop, bands, text = rest[1] / 1000 * long * RATE, rest[4], rest[5]
	local skip = floor(from / rest[1])
	local steps = min(floor(#text / bands), math.ceil(min(upto, 1e7) / rest[1])) - skip
	local n = min(count, floor(steps * hop))
	if n < 64 then return s end
	local noise = ffi.new("float[?]", n)
	for b = 0, bands - 1 do
		if pause then pause() end
		local hz = rest[2] * rest[3] ^ b * pitch
		if hz < RATE * 0.42 then
			local g, k = tan(pi * hz / RATE), 1 / 4.3
			local a1 = 1 / (1 + g * (g + k)); local a2 = g * a1; local a3 = g * a2
			local x1, x2, y1, y2, sum = 0, 0, 0, 0, 0
			for i = 0, n - 1 do
				s = nextRandom(s)
				local v3 = s * NOISE - x2
				local v1, v2 = a1 * x1 + a2 * v3, x2 + a2 * x1 + a3 * v3
				x1, x2 = 2 * v1 - x1, 2 * v2 - x2
				v3 = k * v1 - y2
				v1, v2 = a1 * y1 + a2 * v3, y2 + a2 * y1 + a3 * v3
				y1, y2 = 2 * v1 - y1, 2 * v2 - y2
				noise[i] = v1; sum = sum + v1 * v1
			end
			local even = 1 / (sqrt(sum / n) + 1e-9)
			local function level(j)
				if j >= steps then return 0 end
				local c = text:byte((j + skip) * bands + b + 1)
				return 10 ^ (((c == 126 and 92 or c) - 110) / 20) * even
			end
			local j, here, there = 0, level(0), level(1)
			for i = 0, n - 1 do
				local x = i / hop
				while x >= j + 1 do j = j + 1; here, there = there, level(j + 1) end
				src[i] = src[i] + noise[i] * (here + (there - here) * (x - j))
			end
		end
	end
	return s
end

-- wave = "struck": a real thing being struck, slid or set down (object, one of
-- data/struck.lua): every resonance measured from it, each starting at its own
-- moment. No two takes are quite the same: each strays in pitch, length and
-- level, as it would struck in another spot. from and upto (ms) keep only
-- what starts between them: one knock out of several, or no wait before it.
-- long stretches it: a bigger one of the same thing is lower and rings longer.
-- rattle = { from, to, settling, seconds }: struck again and again, from Hz
-- times a second and then to Hz, as by a motor turning against it: never twice
-- as hard, or quite on time.
local function struck(src, count, l, long, pitch, s, pause)
	local to, whole, slow = src, count, long
	long = long * (l.long or 1)
	if l.rattle then
		src = ffi.new("float[?]", count)
		whole = floor(l.rattle[4] * slow * RATE); count = max(64, count - whole)
	end
	local o, stray, from, upto = STRUCK[l.object], l.stray or 0.03, l.from or 0, l.upto or 1e9
	for k = 1, #o, 5 do
		if pause and k % 40 == 1 then pause() end
		s = nextRandom(s); local f = o[k + 1] * pitch * (1 + s * NOISE * stray)
		s = nextRandom(s); local tau = o[k + 2] / 1000 * long * (1 + s * NOISE * stray * 3)
		s = nextRandom(s); local amp = o[k + 3] / 1000 * (1 + s * NOISE * min(0.5, stray * 6))
		if f < RATE * 0.42 and o[k] >= from and o[k] < upto then
			local first, w, d = floor((o[k] - from) / 1000 * long * RATE), TAU * f / RATE, exp(-1 / (tau * RATE))
			local b1, b2, p = 2 * d * math.cos(w), -d * d, o[k + 4] / 100
			-- (the two samples before the first, so it starts on its own phase)
			local y1, y2 = amp * sin(p - w) / d, amp * sin(p - 2 * w) / (d * d)
			for i = first, min(count - 1, first + floor(tau * 6.9 * RATE)) do
				local y = b1 * y1 + b2 * y2
				y2, y1 = y1, y
				src[i] = src[i] + y
			end
		end
	end
	if o.rest then s = crumple(src, count, o.rest, long, pitch, from, upto, s, pause) end
	if l.rattle then
		local r, at, high = l.rattle, 0, true
		while at < whole do
			if pause then pause() end
			-- (a loose thing bounces: every other turn finds it in the air)
			s = nextRandom(s); local amp = (high and 1 or 0.55) * (0.7 + 0.3 * s * NOISE); high = not high
			local first = floor(at)
			for i = 0, count - 1 do to[first + i] = to[first + i] + src[i] * amp end
			s = nextRandom(s)
			at = at + RATE / (r[2] + (r[1] - r[2]) * exp(-at / RATE / r[3])) * (1 + 0.09 * s * NOISE)
		end
	end
	return s
end

-- wave = "stack": n harmonics of one low note, held together or let slide
-- apart (fan), the high ones dying first (damp). A single one is a beep;
-- forty are a horn, a transformer or an arc.
local function stack(src, count, l, f0, f1, ft, long, s, pause)
	local n, slope, damp, fan, stretch = l.n or 24, l.slope or 1, l.damp or 0, l.fan or 0, l.stretch or 0
	local total, tau = 0, (l.d or 0.1) * long
	local lead = ((l.a or 0) + (l.h or 0)) * long
	-- wobble = { times a second, depth }: the pitch strays. Slow, it's metal
	-- under strain; hundreds of times a second, the harmonics smear into an arc
	local bend, walk, aim = ffi.new("float[?]", floor(count / 32) + 1), 0, 0
	if l.wobble then
		local often, wait = max(1, RATE / 32 / l.wobble[1]), 0
		for i = 0, floor(count / 32) do
			wait = wait - 1
			if wait <= 0 then s = nextRandom(s); aim = s * NOISE * l.wobble[2]; wait = often end
			walk = walk + (aim - walk) * min(1, 2.5 / often)
			bend[i] = walk
		end
	end
	for v = 1, l.voices or 2 do
		for k = 1, n do
			if pause and k % 4 == 0 then pause() end
			s = nextRandom(s); local off = 1 + s * NOISE * (l.detune or 0.004)
			s = nextRandom(s); local slide = 1 + s * NOISE * fan
			s = nextRandom(s); local angle = s * NOISE * pi
			local ratio = (l.odd and 2 * k - 1 or k) * (1 + stretch * k * k) ^ 0.5 * off
			if f1 * ratio < RATE * 0.4 then
				local amp = ratio ^ -slope
				total = total + amp * amp
				local x, y = math.cos(angle) * amp, sin(angle) * amp
				local fade = damp > 0 and exp(-damp * (k - 1) / (tau * RATE)) or 1
				local c, d = 1, 0
				for i = 0, count - 1 do
					if i % 32 == 0 then
						local t = i / RATE
						local w = TAU * min(0.45, (f1 + (f0 - f1) * slide * exp(-t / ft)) * (1 + bend[i / 32]) * ratio / RATE)
						c, d = math.cos(w), sin(w)
						if t > lead then c, d = c * fade, d * fade end
					end
					x, y = x * c - y * d, x * d + y * c
					src[i] = src[i] + y
				end
			end
		end
	end
	local g = 1 / max(1e-6, total) ^ 0.5
	for i = 0, count - 1 do src[i] = src[i] * g end
	return s
end

-- wave = "wrench": an impact wrench. Air spins a motor up (f: its vanes going by
-- at full speed), free for spin seconds and then against a bolt. From there the
-- hammer is thrown at the anvil blows times a second until run is over: each blow
-- stops the motor nearly dead and it winds up again, which is most of what you
-- know it by. clank, body and air are how much of the steel, of what the bolt is
-- in and of the exhaust; tone moves the steel up or down. Nothing in it rings: a
-- blow is a crack and its rebound, all noise. With resonances, however many and
-- short, the same few notes 20 times a second are a xylophone.
local function wrench(src, count, l, s, pause)
	local spin, run, full, tone = l.spin or 0.12, l.run or 0.6, l.f / RATE, l.tone or 1
	local clank, body, air = l.clank or 1, l.body or 1, l.air or 1
	local speed, phase, next, blow, off = 0, 0, spin * RATE, 0, run * RATE
	local crack, steel, thud, puff, again, hard = 0, 0, 0, 0, -1, 1
	local dCrack, dSteel, dThud, dPuff = exp(-1 / (0.0012 * RATE)), exp(-1 / (0.0075 * RATE)), exp(-1 / (0.011 * RATE)), exp(-1 / (0.02 * RATE))
	local function band(f, q)
		local g, k = tan(pi * min(0.45, f / RATE)), 1 / q
		local a = 1 / (1 + g * (g + k))
		return a, g * a, g * g * a, k
	end
	local a1, a2, a3, ak = band(2500 * tone, 0.55)
	local b1, b2, b3, bk = band(165, 0.8)
	local c1, c2, c3, ck = band(1500, 0.5)
	local x1, x2, y1, y2, z1, z2 = 0, 0, 0, 0, 0, 0
	for i = 0, count - 1 do
		if pause and i % 8192 == 8191 then pause() end
		local on = i < off
		if on and i >= next then
			s = nextRandom(s); hard = (blow % 2 == 0 and 1 or 0.8) * (1 + 0.2 * s * NOISE)
			s = nextRandom(s); next = i + RATE / l.blows * (1 + 0.08 * s * NOISE) * (1 + 0.35 * exp(-blow / 1.5))
			s = nextRandom(s); again = i + floor((0.0065 + 0.002 * s * NOISE) * RATE)
			-- (no two land on the same spot: each has its own colour)
			s = nextRandom(s); a1, a2, a3, ak = band(2500 * tone * (1 + 0.22 * s * NOISE), 0.55)
			blow = blow + 1; crack, steel, thud, puff = hard, hard, hard, hard
			speed = speed * 0.18
		elseif i == again then crack, steel = crack + hard * 0.5, steel + hard * 0.45 end
		-- the motor winds up under air, and runs down without it
		speed = speed + ((on and 1 or 0) - speed) * (on and (blow > 0 and 0.0011 or 0.0007) or 0.0006)
		s = nextRandom(s); local n = s * NOISE
		phase = phase + full * speed * (1 + 0.25 * n); if phase >= 1 then phase = phase - 1 end
		s = nextRandom(s); local m = s * NOISE
		crack, steel, thud, puff = crack * dCrack, steel * dSteel, thud * dThud, puff * dPuff
		local t3 = n * (steel + crack * 1.5) - x2
		local t1 = a1 * x1 + a2 * t3
		local t2 = x2 + a2 * x1 + a3 * t3
		x1, x2 = 2 * t1 - x1, 2 * t2 - x2
		local hit = (ak * t1 + n * crack * 0.7) * clank
		t3 = m * thud - y2
		t1 = b1 * y1 + b2 * t3
		t2 = y2 + b2 * y1 + b3 * t3
		y1, y2 = 2 * t1 - y1, 2 * t2 - y2
		hit = hit + bk * t1 * body * 4
		-- each vane lets its bit of air go: a rasp, and a puff after every blow
		local vane = (1 - phase) ^ 3
		t3 = m * (vane * speed * 0.9 + speed * 0.15 + puff * 0.7) - z2
		t1 = c1 * z1 + c2 * t3
		t2 = z2 + c2 * z1 + c3 * t3
		z1, z2 = 2 * t1 - z1, 2 * t2 - z2
		src[i] = hit + (ck * t1 * 0.8 + (vane - 0.25) * speed * 0.16) * air
	end
	return s
end

-- wave = "grains": rate bits a second flying about, each a scrap of noise
-- len seconds long with a pitch of its own between lo and hi. Shrapnel,
-- gravel, sparks: many small things instead of one big one.
local function grains(src, count, l, long, cutoff, s, pause)
	local lo, hi, rate = l.lo * cutoff, l.hi * cutoff, l.rate / long
	local len, kq = (l.len or 0.004) * long * RATE, 1 / (l.q or 2)
	local at, done = 0, 0
	while true do
		s = nextRandom(s)
		at = at - math.log(max(1e-6, abs(s * NOISE))) / rate * RATE
		local first = floor(at)
		if first >= count then break end
		if pause and first - done > 4096 then done = first; pause() end
		s = nextRandom(s); local g = tan(pi * min(0.45, lo * (hi / lo) ^ abs(s * NOISE) / RATE))
		s = nextRandom(s); local tau = len * (0.35 + 1.3 * abs(s * NOISE))
		s = nextRandom(s); local amp = 0.25 + 0.75 * (s * NOISE) ^ 2
		local a1 = 1 / (1 + g * (g + kq)); local a2 = g * a1; local a3 = g * a2
		local fall, ic1, ic2 = exp(-1 / tau), 0, 0
		amp = amp * kq * g ^ -0.3
		for i = first, min(count - 1, first + floor(tau * 5)) do
			s = nextRandom(s)
			local v3 = s * NOISE * amp - ic2
			local v1 = a1 * ic1 + a2 * v3
			local v2 = ic2 + a2 * ic1 + a3 * v3
			ic1, ic2 = 2 * v1 - ic1, 2 * v2 - ic2
			amp = amp * fall
			src[i] = src[i] + v1
		end
	end
	return s
end

-- wave = "shock": pressure, not a note. A blast is one jump in pressure that
-- falls away and undershoots (Friedlander's curve), len seconds long. What
-- you hear is n of them: the first, then its echoes off everything around
-- and the smaller blasts inside it, spread over `spread` seconds. Later ones
-- are longer (roll) and have lost their edge (soft), which is all thunder is.
-- There's no noise in it and no oscillator.
local function shock(src, count, l, long, s, pause)
	local len, spread, sum = (l.len or 0.006) * long, (l.spread or 0.08) * long, 0
	for k = 1, l.n or 100 do
		if pause and k % 16 == 0 then pause() end
		local t, amp, T = 0, 1, len
		if k > 1 then
			s = nextRandom(s); t = -math.log(max(1e-5, abs(s * NOISE))) * spread
			s = nextRandom(s); amp = (0.15 + 0.6 * (s * NOISE) ^ 2) * (l.rest or 1)
			s = nextRandom(s); if s * NOISE < -0.4 then amp = -amp end
			s = nextRandom(s); T = len * 2 ^ (s * NOISE * 1.6) * (1 + (l.roll or 1) * t / spread)
		end
		local first, rise = floor(t * RATE), max(1, (0.00004 + (l.soft or 0.004) * t) * RATE)
		sum = sum + amp * amp * T
		local top = first + floor(rise)
		for i = first, min(count - 1, top - 1) do src[i] = src[i] + (0.5 - 0.5 * math.cos(pi * (i - first) / rise)) * amp end
		local q, step, e, fall = 0, 1 / (T * RATE), amp, exp(-1 / (T * RATE))
		for i = top, min(count - 1, top + floor(T * 8 * RATE)) do
			src[i] = src[i] + (1 - q) * e
			q, e = q + step, e * fall
		end
	end
	-- (what's under 35 Hz can't be heard, and would take the room of what can)
	local g, w = 0.8 * (len / max(1e-9, sum)) ^ 0.5, tan(pi * 35 / RATE)
	local a1 = 1 / (1 + w * (w + 1.41)); local a2 = w * a1; local a3 = w * a2
	local x1, x2 = 0, 0
	for i = 0, count - 1 do
		local v3 = src[i] - x2
		local v1 = a1 * x1 + a2 * v3
		local v2 = x2 + a2 * x1 + a3 * v3
		x1, x2 = 2 * v1 - x1, 2 * v2 - x2
		src[i] = (src[i] - 1.41 * v1 - v2) * g
	end
	return s
end

-- wave = "fire": noise in third-octave bands, each living its own life.
-- shape = { { Hz, dB, fade in, hold, fade out }, ... } low to high, and the
-- bands between two points are in between. gusts = { dB, shared }: how hard
-- the level tears about, at every speed from 12 to 200 times a second at
-- once (slower, and one bang is heard to pump up and down), and how much of that all the bands do together. One filter and one
-- fade over static is an old console's explosion.
local function fire(src, count, l, long, cutoff, s, pause)
	local shape, gusts, shared = l.shape, l.gusts and l.gusts[1] or 6, l.gusts and l.gusts[2] or 0.6
	local SLOT = 64
	local slots = floor(count / SLOT) + 2
	local function weather(to, depth)
		local speed, share = 12, 1
		while speed < 220 do
			local a, b, at, step = 0, 0, 1, speed * SLOT / RATE
			for i = 0, slots - 1 do
				if at >= 1 then at = at - 1; a = b; s = nextRandom(s); b = s * NOISE end
				to[i] = to[i] + (a + (b - a) * at) * share * depth
				at = at + step
			end
			speed, share = speed * 2.1, share * 0.88
		end
	end
	local all = ffi.new("float[?]", slots)
	weather(all, gusts * shared)
	local low, high = shape[1][1], shape[#shape][1]
	local bands = floor(math.log(high / low) / math.log(2) * 3 + 0.5)
	for b = 0, bands do
		if pause then pause() end
		local hz, k = low * 2 ^ (b / 3), 1
		while k < #shape - 1 and hz > shape[k + 1][1] do k = k + 1 end
		local p, q = shape[k], shape[k + 1]
		local m = max(0, min(1, math.log(hz / p[1]) / math.log(q[1] / p[1])))
		local function mix(i) return p[i] + (q[i] - p[i]) * m end
		local db, attack, hold, decay = mix(2), max(0.0005, mix(3) * long), mix(4) * long, mix(5) * long
		local own = ffi.new("float[?]", slots)
		weather(own, gusts * (1 - shared))
		local g = tan(pi * min(0.45, hz * cutoff / RATE))
		local kq = 1 / 3
		local a1 = 1 / (1 + g * (g + kq)); local a2 = g * a1; local a3 = g * a2
		local x1, x2, y1, y2 = 0, 0, 0, 0
		local up = 10 ^ (db / 20) * (RATE / 2 / hz) ^ 0.5 * 0.5
		local level, step = 0, 0
		for i = 0, min(count, floor((attack + hold + decay * 7) * RATE)) - 1 do
			if i % SLOT == 0 then
				local t, j = i / RATE, i / SLOT
				local e = t < attack and t / attack or t < attack + hold and 1 or exp(-(t - attack - hold) / decay)
				local to = up * e * 10 ^ ((all[j] + own[j]) / 20)
				step = (to - level) / SLOT
			end
			level = level + step
			s = nextRandom(s)
			local v3 = s * NOISE - x2
			local v1 = a1 * x1 + a2 * v3
			local v2 = x2 + a2 * x1 + a3 * v3
			x1, x2 = 2 * v1 - x1, 2 * v2 - x2
			v3 = kq * v1 - y2
			v1 = a1 * y1 + a2 * v3
			v2 = y2 + a2 * y1 + a3 * v3
			y1, y2 = 2 * v1 - y1, 2 * v2 - y2
			src[i] = src[i] + kq * v1 * level
		end
	end
	return s
end

-- wave = "tear": metal giving way. It sticks, strains and slips, f times a
-- second, never evenly (strain: how unevenly), each slip a tick. On its own
-- it's a rattle; through something solid, it groans.
local function tear(src, count, l, f0, f1, ft, s)
	local at, lean = 0, 0
	while at < count do
		s = nextRandom(s); lean = lean * 0.93 + s * NOISE * 0.37 * (l.strain or 0.5)
		s = nextRandom(s); local amp = (0.35 + 0.65 * abs(s * NOISE)) * (s < 0 and -1 or 1)
		local first = floor(at)
		for i = first, min(count - 1, first + 90) do src[i] = src[i] + amp; amp = amp * 0.93 end
		s = nextRandom(s)
		at = at + max(20, RATE / (f1 + (f0 - f1) * exp(-at / RATE / ft)) * 2 ^ (lean * 1.6) * (1 + 0.35 * (l.strain or 0.5) * s * NOISE))
	end
	return s
end

-- gate = { times a second, how open at first, how open at the end, seconds }:
-- the layer cut dead and let back at random, hard edges and all, less and
-- less of it getting through. An engine choking on what's left.
local function gate(buf, n, first, g, long, s)
	local level, to, wait = 1, 1, 0.5 / g[1] * RATE
	for i = first, n - 1 do
		wait = wait - 1
		if wait <= 0 then
			local t = min(1, (i - first) / RATE / (g[4] * long))
			s = nextRandom(s); to = abs(s * NOISE) < g[2] + (g[3] - g[2]) * t and 1 or 0
			s = nextRandom(s); wait = RATE / g[1] * (0.35 + 1.5 * (s * NOISE) ^ 2)
		end
		level = level + (to - level) * 0.035
		buf[i] = buf[i] * level
	end
	return s
end

-- through = { f, n, d, damp, mix }: the layer heard through a structure it
-- shakes: n resonances up from f, spaced the way a plate's are, each dead in
-- d seconds or less. Keep d short (0.01 to 0.06) and it's a hull; long, and
-- it's a gong.
local function through(buf, n, first, t, pitch, long, s, pause)
	-- (from where it starts to where it has died away)
	local quiet = 0
	for i = first, n - 1 do quiet = max(quiet, abs(buf[i])) end
	quiet = quiet * 0.001
	while n > first + 64 and abs(buf[n - 1]) < quiet do n = n - 1 end
	local wet, before = ffi.new("float[?]", n), 1e-9
	for i = first, n - 1 do before = before + buf[i] * buf[i] end
	local hz = t[1] * pitch
	for k = 1, t[2] do
		if pause then pause() end
		s = nextRandom(s); local f = hz * (1 + 0.45 * s * NOISE * min(1, (k - 1) / 3))
		s = nextRandom(s); local amp = (0.5 + 0.5 * abs(s * NOISE)) * (s < 0 and -1 or 1)
		hz = hz + t[1] * pitch * 0.8
		if f < RATE * 0.42 then
			local w, r = TAU * f / RATE, exp(-1 / (t[3] * long * (t[1] * pitch / f) ^ (t[4] or 0.5) * RATE))
			local b1, b2, g, y1, y2 = 2 * r * math.cos(w), -r * r, (1 - r) * amp, 0, 0
			for i = first, n - 1 do
				local y = buf[i] * g + b1 * y1 + b2 * y2
				y2, y1 = y1, y
				wet[i] = wet[i] + y
			end
		end
	end
	local after = 1e-9
	for i = first, n - 1 do after = after + wet[i] * wet[i] end
	local mix, g = t[5] or 0.8, (before / after) ^ 0.5
	for i = first, n - 1 do buf[i] = buf[i] * (1 - mix) + wet[i] * g * mix end
	return s
end

-- comb = { f, back, lp }: the layer heard down a pipe f Hz long. Noise comes
-- out with a note and all its harmonics, the way a barrel or a tank gives one
-- to a blast. back: how much comes round again, below 0 for a pipe with one
-- end shut (odd harmonics). lp: what the walls soak up.
local function comb(buf, n, first, f, back, lp)
	local size = max(2, RATE / f - 0.5)
	local whole = floor(size)
	local part = size - whole
	local k = exp(-TAU * min(lp or 4000, 18000) / RATE)
	local z, g = 0, (1 - back * back) ^ 0.5
	for i = first + whole + 1, n - 1 do
		local late = buf[i - whole] + (buf[i - whole - 1] - buf[i - whole]) * part
		z = late + (z - late) * k
		buf[i] = buf[i] + z * back
	end
	for i = first, n - 1 do buf[i] = buf[i] * g end
end

-- One layer, added into out. The filter is a state variable filter, which
-- stays steady while its cutoff sweeps.
local function addLayer(out, n, l, scale, s, vary, pause)
	local function stray()
		s = nextRandom(s)
		return 1 + s * NOISE * vary
	end
	local long = scale ^ LENGTH * stray()
	local f0, f1, ft = sweep(l.f or 440, scale ^ PITCH * stray())
	local c0, c1, ct = sweep(l.lp or l.bp or l.hp or 20000, scale ^ CUTOFF * stray())
	local gain = (l.gain or 1) * stray()
	local mode = l.lp and 1 or l.bp and 2 or l.hp and 3 or 0
	local wave = l.wave or "noise"
	local kind = Synth.WAVES[wave] or error("unknown wave " .. tostring(wave))
	ft, ct = ft * long, ct * long
	local first = floor((l.at or 0) * long * RATE)
	local attack, hold = max(0.0004, (l.a or 0) * long), (l.h or 0) * long
	local decay = (l.d or 0.1) * long
	local count = (wave == "fire" or wave == "struck" or wave == "shock" and not l.d) and n - first or min(n - first, floor(((l.a or 0) + (l.h or 0) + max(l.d or 0.1, l.tail and l.tail[1] or 0) * 6.9) * long * RATE))
	-- Struck things and stacks are worked out first, then shaped like the
	-- rest; a struck one fades by itself.
	local src
	if kind == 7 and count > 0 then
		src = ffi.new("float[?]", count)
		if wave == "ring" then
			s = ring(src, count, l, f0, long, scale ^ CUTOFF, s, pause); hold = count
		elseif wave == "wrench" then
			s = wrench(src, count, l, s, pause)
		elseif wave == "grains" then
			s = grains(src, count, l, long, scale ^ CUTOFF, s, pause)
		elseif wave == "struck" then
			s = struck(src, count, l, long, scale ^ PITCH * (l.pitch or 1), s, pause); hold = count
		elseif wave == "shock" then
			s = shock(src, count, l, long, s, pause); hold = l.d and hold or count
		elseif wave == "beam" then
			-- the beam laser itself (fetched here: voices.lua needs this file)
			local v, beam = { rng = s, scale = scale, char = 0.5, bend = 1, p1 = 1, p2 = l.hit or 0, dies = true }, require("src.sound.voices").beam
			for i = 0, count - 1, 128 do
				beam(v, src + i, min(128, count - i))
				if pause and i % 4096 == 0 then pause() end
			end
			s = v.rng
		elseif wave == "tear" then
			s = tear(src, count, l, f0, f1, ft, s)
		elseif wave == "fire" then
			s = fire(src, count, l, long, scale ^ CUTOFF, s, pause); hold = count
		else
			s = stack(src, count, l, f0, f1, ft, long, s, pause)
		end
	end
	-- rough = { times a second, depth }: the level jumps about like a torn
	-- flame or a bad contact
	local rough, roughDepth, torn, tornTo, nextTear = l.rough and l.rough[1] or 0, l.rough and l.rough[2] or 0, 1, 1, 0
	local tear = 1 - exp(-rough * 5 / RATE)
	local kq = 1 / (l.q or 0.8)
	local drive = l.drive or 0
	local ratio, index, indexTau = l.ratio or 1.5, l.index or 2, (l.indexDecay or l.d or 0.1) * long
	local trem, tremDepth = (l.trem and l.trem[1] or 0) / RATE, l.trem and l.trem[2] or 0
	local phase, mod, tphase, ic1, ic2 = 0, 0, 0, 0, 0
	local a1, a2, a3, f, step, idx = 0, 0, 0, f0, 0, index
	local spark = 0
	-- Filtering noise takes most of its energy away, more the lower it's
	-- cut: give a share of that back, so gain means about the same loudness
	-- for a rumble as for a hiss.
	local thin, makeup = (kind == 0 or kind == 6) and (mode == 1 or mode == 2), 1
	-- Pitch, cutoff and level move once every 16 samples; the level is
	-- drawn as a straight line between those.
	local level, levelStep = 0, 0
	-- tail = { seconds, level }: most of it dies in d, and this share of it
	-- hangs on for longer
	local tail, tailShare = (l.tail and l.tail[1] or 1) * long, l.tail and l.tail[2] or 0
	local function envelope(t)
		if t < attack then return t / attack end
		if t < attack + hold then return 1 end
		t = t - attack - hold
		if tailShare > 0 then return exp(-t / decay) * (1 - tailShare) + exp(-t / tail) * tailShare end
		return exp(-t / decay)
	end
	for i = 0, count - 1 do
		if i % 16 == 0 then
			if pause and i % 4096 == 0 then pause() end
			local t = i / RATE
			f = f1 + (f0 - f1) * exp(-t / ft)
			step = min(0.45, f / RATE)
			idx = index * exp(-t / indexTau)
			if mode > 0 then
				local c = c1 + (c0 - c1) * exp(-t / ct)
				local g = tan(pi * min(0.45, max(10, c) / RATE))
				a1 = 1 / (1 + g * (g + kq)); a2 = g * a1; a3 = g * a2
				if thin then makeup = max(1, 7000 / max(40, c)) ^ 0.38 end
			end
			level = envelope(t)
			levelStep = (envelope(t + 16 / RATE) - level) / 16
		end
		local x
		if kind == 0 then
			s = nextRandom(s); x = s * NOISE
		elseif kind == 1 then
			x = sin(phase * TAU)
		elseif kind == 2 then
			x = 2 * phase - 1 - blep(phase, step)
		elseif kind == 3 then
			local q = phase + 0.5; if q >= 1 then q = q - 1 end
			x = (phase < 0.5 and 1 or -1) + blep(phase, step) - blep(q, step)
		elseif kind == 4 then
			x = 4 * abs(phase - 0.5) - 1
		elseif kind == 5 then
			mod = mod + step * ratio; if mod >= 1 then mod = mod - floor(mod) end
			x = sin(phase * TAU + idx * sin(mod * TAU))
		elseif kind == 7 then
			x = src[i]
		else
			-- random clicks, f of them a second, that each die in about a millisecond
			s = nextRandom(s)
			if abs(s * NOISE) < f / RATE then s = nextRandom(s); spark = s * NOISE * 3 end
			x = spark
			spark = spark * 0.975
		end
		phase = phase + step; if phase >= 1 then phase = phase - 1 end
		if mode > 0 then
			local v3 = x - ic2
			local v1 = a1 * ic1 + a2 * v3
			local v2 = ic2 + a2 * ic1 + a3 * v3
			ic1, ic2 = 2 * v1 - ic1, 2 * v2 - ic2
			if mode == 1 then x = v2 elseif mode == 2 then x = kq * v1 else x = x - kq * v1 - v2 end
			x = x * makeup
		end
		if drive > 0 then
			x = x * (1 + drive)
			x = x / (1 + abs(x))
		end
		if tremDepth > 0 then
			tphase = tphase + trem; if tphase >= 1 then tphase = tphase - 1 end
			x = x * (1 - tremDepth * (0.5 + 0.5 * sin(tphase * TAU)))
		end
		if rough > 0 then
			if i >= nextTear then
				s = nextRandom(s); tornTo = 1 - roughDepth * abs(s * NOISE)
				s = nextRandom(s); nextTear = i + RATE / rough * (1 + 0.7 * s * NOISE)
			end
			torn = torn + (tornTo - torn) * tear
			x = x * torn
		end
		out[first + i] = out[first + i] + x * level * gain
		level = level + levelStep
	end
	return s
end

-- Echoes that can't ring. Anything that feeds back into itself has notes of
-- its own, and puts the same metal pipe on the end of every sound. These
-- are only copies: a dozen close together, each of those a dozen times
-- again, all at random moments, which is what a real space sends back.
-- taps(count, seconds, tau, s): when each copy comes and how loud.
function Synth.taps(count, seconds, tau, s)
	local late, level, sum = {}, {}, 0
	for i = 1, count do
		s = nextRandom(s)
		local t = (i - 1 + abs(s * NOISE)) / count * seconds
		s = nextRandom(s)
		late[i], level[i] = floor(t * RATE), (s < 0 and -1 or 1) * exp(-t / tau)
		sum = sum + level[i] * level[i]
	end
	for i = 1, count do level[i] = level[i] / sum ^ 0.5 end
	return late, level, s
end

local function copies(from, to, n, late, level, gain)
	for i = 1, #late do
		local d, g = late[i], level[i] * gain
		for j = d, n - 1 do to[j] = to[j] + from[j - d] * g end
	end
end

-- room = { seconds, how much, lp }: the space it goes off in, a different one
-- in each ear. The later half of it is duller, as it has been round more walls.
local function room(L, R, n, long, r, pause)
	local s, tau = Synth.seedState(floor(r[1] * 1000) + 11), r[1] * long
	for ear = 1, 2 do
		local buf = ear == 1 and L or R
		local a, b = ffi.new("float[?]", n), ffi.new("float[?]", n)
		local late, level
		late, level, s = Synth.taps(11, 0.013, 0.02, s); copies(buf, a, n, late, level, 1)
		if pause then pause() end
		late, level, s = Synth.taps(13, 0.071, 0.06, s); copies(a, b, n, late, level, 1)
		if pause then pause() end
		for half = 1, 2 do
			local k, z = exp(-TAU * (r[3] or 3500) / (half == 2 and 2.2 or 1) / RATE), 0
			for i = 0, n - 1 do z = b[i] + (z - b[i]) * k; b[i] = z end
			late, level, s = Synth.taps(16, tau * 1.5, tau, s)
			if half == 2 then for i = 1, #late do late[i] = late[i] + floor(tau * 1.5 * RATE) end end
			copies(b, buf, n, late, level, r[2] * (half == 2 and 0.3 or 1))
			if pause then pause() end
		end
	end
end

-- shell = { seconds, how much, lp }: the inside of something struck. This one
-- does feed back, so it rings, and on one plate that's the point. Use it on
-- one sound: on all of them it's one bell tolling through the whole game.
local ROOM = { 1021, 1277, 1481, 1693, 1933, 2179, 2411, 2689 }
local function shell(L, R, n, long, r, pause)
	local mix, k = r[2], exp(-TAU * (r[3] or 3500) / RATE)
	local size = min(1.6, max(0.45, r[1] * long * 1.4))
	local line, len, back, at, damp = {}, ffi.new("int[8]"), ffi.new("double[8]"), ffi.new("int[8]"), ffi.new("double[8]")
	for j = 0, 7 do
		len[j] = floor(ROOM[j + 1] * size)
		back[j] = exp(-len[j] / RATE / (r[1] * long))
	end
	local most = len[7] + 1
	line = ffi.new("float[?]", most * 8)
	local x = ffi.new("double[8]")
	for i = 0, n - 1 do
		if pause and i % 2048 == 0 then pause() end
		local sum = 0
		for j = 0, 7 do
			local y = line[j * most + at[j]]
			damp[j] = y + (damp[j] - y) * k
			x[j] = damp[j]; sum = sum + damp[j]
		end
		sum = sum * 0.25
		local l, q = L[i], R[i]
		for j = 0, 7 do
			line[j * most + at[j]] = (j % 2 == 0 and l or q) + (x[j] - sum) * back[j]
			local a = at[j] + 1; at[j] = a == len[j] and 0 or a
		end
		L[i] = l + (x[0] - x[2] + x[4] - x[6]) * mix
		R[i] = q + (x[1] - x[3] + x[5] - x[7]) * mix
	end
end

-- Does anything in it differ from ear to ear?
function Synth.stereo(recipe)
	if recipe.room or recipe.shell then return true end
	for _, l in ipairs(recipe.layers) do if l.wide or l.pan then return true end end
	return false
end

function Synth.render(recipe, scale, seed, pause)
	scale = scale or 1
	local n = max(64, floor(Synth.length(recipe, scale) * 1.1 * RATE))
	local out, right = ffi.new("float[?]", n), Synth.stereo(recipe) and ffi.new("float[?]", n)
	local s, vary, pitch = Synth.seedState(seed or 1), recipe.vary or 0.06, scale ^ PITCH
	for _, l in ipairs(recipe.layers) do
		if l.comb or l.pan or l.wide or l.through or l.gate then
			-- (wide: each ear hears its own noise)
			for side = 1, l.wide and right and 2 or 1 do
				local part = ffi.new("float[?]", n)
				s = addLayer(part, n, l, scale, s, vary, pause)
				if l.comb then comb(part, n, floor((l.at or 0) * scale ^ LENGTH * RATE), l.comb[1] * pitch, l.comb[2], l.comb[3]) end
				if l.gate then s = gate(part, n, floor((l.at or 0) * scale ^ LENGTH * RATE), l.gate, scale ^ LENGTH, s) end
				if l.through then s = through(part, n, floor((l.at or 0) * scale ^ LENGTH * RATE), l.through, pitch, scale ^ LENGTH, s, pause) end
				local pan = l.wide and side * 2 - 3 or l.pan or 0
				local a, b = l.wide and (side == 1 and 1 or 0.15) or min(1, 1 - pan), l.wide and (side == 2 and 1 or 0.15) or min(1, 1 + pan)
				for i = 0, n - 1 do
					out[i] = out[i] + part[i] * a
					if right then right[i] = right[i] + part[i] * b end
				end
				if pause then pause() end
			end
		elseif right then
			local part = ffi.new("float[?]", n)
			s = addLayer(part, n, l, scale, s, vary, pause)
			for i = 0, n - 1 do out[i], right[i] = out[i] + part[i], right[i] + part[i] end
		else
			s = addLayer(out, n, l, scale, s, vary, pause)
		end
	end
	-- The layers together push into a soft ceiling, then the whole thing is
	-- set to the recipe's level: by its peak, or by its loudest 50 ms if
	-- that's what stands out, so gain means the same in every recipe.
	local drive = 1 + (recipe.drive or 0)
	local function push(b)
		if pause then pause() end
		for i = 0, n - 1 do local x = b[i] * drive; b[i] = x / (1 + abs(x) * 0.5) end
	end
	push(out)
	if right then push(right) end
	-- lp: a lid on the whole sound, after everything that adds harmonics.
	-- Pushing low noise hard is what makes it heavy, but it leaves fizz on top.
	if recipe.lp then
		local c0, c1, ct = sweep(recipe.lp, scale ^ CUTOFF)
		ct = ct * scale ^ LENGTH
		for ear = 1, right and 2 or 1 do
			local b, x1, x2, y1, y2, a1, a2, a3, b1, b2, b3 = ear == 1 and out or right, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
			if pause then pause() end
			for i = 0, n - 1 do
				if i % 32 == 0 then
					local g = tan(pi * min(0.45, (c1 + (c0 - c1) * exp(-i / RATE / ct)) / RATE))
					a1 = 1 / (1 + g * (g + 1.848)); a2 = g * a1; a3 = g * a2
					b1 = 1 / (1 + g * (g + 0.765)); b2 = g * b1; b3 = g * b2
				end
				local v3 = b[i] - x2
				local v1 = a1 * x1 + a2 * v3
				local v2 = x2 + a2 * x1 + a3 * v3
				x1, x2 = 2 * v1 - x1, 2 * v2 - x2
				v3 = v2 - y2
				v1 = b1 * y1 + b2 * v3
				v2 = y2 + b2 * y1 + b3 * v3
				y1, y2 = 2 * v1 - y1, 2 * v2 - y2
				b[i] = v2
			end
		end
	end
	if recipe.shell then shell(out, right, n, scale ^ LENGTH, recipe.shell, pause) end
	if recipe.room then room(out, right, n, scale ^ LENGTH, recipe.room, pause) end
	local window, peak = floor(RATE * 0.05), 1e-6
	local function loudest(b)
		if pause then pause() end
		local sum = 0
		for i = 0, n - 1 do
			local x = b[i]
			sum = sum + x * x
			if i >= window then sum = sum - b[i - window] * b[i - window] end
			peak = max(peak, abs(x), 2.2 * sqrt(max(0, sum) / window))
		end
	end
	loudest(out)
	if right then loudest(right) end
	local g = (recipe.gain or 0.8) / peak
	-- (what's too quiet to hear at the end is only memory)
	local floorLevel = right and 0.0025 or 0.0012
	while n > 64 and abs(out[n - 1]) * g < floorLevel and (not right or abs(right[n - 1]) * g < floorLevel) do n = n - 1 end
	local fade = min(n, right and 4096 or 512)
	local function trim(b)
		if pause then pause() end
		for i = 0, n - 1 do
			local left = n - 1 - i
			b[i] = b[i] * g * (left < fade and left / fade or 1)
		end
	end
	trim(out)
	if right then trim(right) end
	return out, n, right or nil
end

return Synth
