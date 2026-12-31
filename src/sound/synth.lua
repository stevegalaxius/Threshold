--[[
	Renders a sound recipe (data/sounds.lua) into samples. Plain LuaJIT with
	no LÖVE calls, so the audio thread (src/sound/mixer.lua) and the command
	line tool (tools/sound/render.lua) share it.

	  Synth.render(recipe, scale, seed[, pause])  ->  float array, length in samples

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

local Synth = { RATE = 44100, WAVES = { noise = 0, sine = 1, saw = 2, square = 3, tri = 4, fm = 5, crackle = 6 } }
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

local function layerLength(l, long)
	return (l.at or 0) * long + ((l.a or 0) + (l.h or 0) + (l.d or 0.1) * 6.9) * long
end

function Synth.length(recipe, scale)
	local long, t = (scale or 1) ^ LENGTH, 0
	for _, l in ipairs(recipe.layers) do t = max(t, layerLength(l, long)) end
	return min(t, recipe.max or 6)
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
	local count = min(n - first, floor(((l.a or 0) + (l.h or 0) + (l.d or 0.1) * 6.9) * long * RATE))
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
	local function envelope(t)
		if t < attack then return t / attack end
		if t < attack + hold then return 1 end
		return exp(-(t - attack - hold) / decay)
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
		out[first + i] = out[first + i] + x * level * gain
		level = level + levelStep
	end
	return s
end

function Synth.render(recipe, scale, seed, pause)
	scale = scale or 1
	local n = max(64, floor(Synth.length(recipe, scale) * 1.1 * RATE))
	local out = ffi.new("float[?]", n)
	local s = Synth.seedState(seed or 1)
	for _, l in ipairs(recipe.layers) do s = addLayer(out, n, l, scale, s, recipe.vary or 0.06, pause) end
	-- The layers together push into a soft ceiling, then the whole thing is
	-- set to the recipe's level: by its peak, or by its loudest 50 ms if
	-- that's what stands out, so gain means the same in every recipe.
	local drive, peak, sum = 1 + (recipe.drive or 0), 1e-6, 0
	local window = floor(RATE * 0.05)
	for i = 0, n - 1 do
		local x = out[i] * drive
		x = x / (1 + abs(x) * 0.5)
		out[i] = x
		sum = sum + x * x
		if i >= window then sum = sum - out[i - window] * out[i - window] end
		peak = max(peak, abs(x), 2.2 * sqrt(max(0, sum) / window))
	end
	local g = (recipe.gain or 0.8) / peak
	-- (what's too quiet to hear at the end is only memory)
	while n > 64 and abs(out[n - 1]) * g < 0.0012 do n = n - 1 end
	local fade = min(n, 512)
	for i = 0, n - 1 do
		local left = n - 1 - i
		out[i] = out[i] * g * (left < fade and left / fade or 1)
	end
	return out, n
end

return Synth
