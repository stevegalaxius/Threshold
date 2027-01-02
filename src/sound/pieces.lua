--[[
	Places that aren't a chord giving way to another chord (src/sound/music.lua),
	but are composed some way of their own. A place names its piece in
	data/music.lua (`piece`).

	  one   one note that never changes. Only which of its overtones you can hear
	        does, as two slow hands wander up and down them (Pluto)
	  tape  a warm phrase going round on a loop of tape. Spots of it wear thin and the
	        top goes dull, until somebody puts on a fresh copy (Venus)

	  Pieces.new(name, random)     random(): 0..1
	  Pieces.fill(p, n, L, R)      n samples into L and R (over what's there)

	What either is made of is worked out as it plays, or a little at a time before it
	starts (Pieces.fill is silent until then), since this is the audio thread.
]]
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Tail = require("src.sound.tail")
local sin, cos, tan, abs, min, max, pi, exp, floor = math.sin, math.cos, math.tan, math.abs, math.min, math.max, math.pi, math.exp, math.floor
local RATE, TAU = Synth.RATE, 2 * math.pi

local Pieces, KINDS = {}, {}

local function smooth(t, a, b)
	local u = max(0, min(1, (t - a) / (b - a)))
	return u * u * (3 - 2 * u)
end

-- ---- one note ------------------------------------------------------------
-- D. Each overtone as it stands in one big room, heard from two places in it: how
-- loud, and how far round its turn.
local NOTE, TONES = 73.42, 20
local STANDS = {
	{ { 1.00, 4.09, 6.83, 4.63, 2.87, 1.98, 3.04, 6.01, 0.98, 2.13, 1.75, 1.80, 2.42, 2.16, 1.45, 3.00, 2.95, 1.61, 4.03, 1.42 },
	  { 1.79, 0.43, 0.16, 1.00, -0.13, -2.03, -1.17, -0.24, -0.47, -2.14, 0.22, -0.36, 0.26, 0.13, -2.64, 0.62, 0.28, -0.19, 0.50, 0.20 } },
	{ { 1.76, 3.44, 5.51, 4.45, 4.85, 3.64, 2.97, 1.62, 1.74, 2.94, 4.28, 2.57, 1.23, 2.22, 0.59, 2.39, 0.84, 0.97, 2.04, 1.52 },
	  { -0.10, -2.34, 1.91, -0.34, 0.27, 0.20, 0.01, -2.81, -2.05, 0.74, 0.77, 0.18, 0.60, 1.71, -2.69, -0.81, -0.24, 1.49, -0.17, 0.80 } },
}
-- The two hands: the overtones they go between, and the seconds they take.
local HANDS = { { at = 2, 2, 12, 11, 18 }, { at = 3, 3, 7, 14, 20 } }

KINDS.one = {
	new = function(p)
		p.hands, p.tone = {}, {}
		for i, h in ipairs(HANDS) do p.hands[i] = { at = h.at, from = h.at, to = h.at, left = 0, whole = 1 } end
		for ear = 1, 2 do
			for h = 1, TONES do
				local a = h * h + STANDS[ear][2][h]
				p.tone[(ear - 1) * TONES + h] = { cos(a), sin(a), 0 }
			end
		end
	end,
	fill = function(p, n, L, R)
		local t, dt = p.t, n / RATE
		for i, s in ipairs(HANDS) do
			local h = p.hands[i]
			h.left = h.left - dt
			if h.left <= 0 then
				-- (a good way off, or nothing is heard to move)
				local to, far = h.to, (s[2] - s[1]) * 0.3
				while abs(to - h.to) < far do to = s[1] + p.random() * (s[2] - s[1]) end
				h.from, h.to, h.whole = h.to, to, s[3] + p.random() * (s[4] - s[3])
				h.left = h.whole
			end
			h.at = h.at + (h.to + (h.from - h.to) * h.left / h.whole - h.at) * min(1, dt * 0.75)
		end
		local a1, a2, side = p.hands[1].at, p.hands[2].at, sin(t * TAU / 37)
		for h = 1, TONES do
			local d1, d2 = (h - a1) / 0.95, (h - a2) / 0.8
			local a = exp(-d1 * d1) * 0.8 / h ^ 0.28 + exp(-d2 * d2) * 0.9 / h ^ 0.2 + (h == 1 and 0.55 or h == 2 and 0.5 or 0.03)
			a = a * (1 + 0.25 * sin(t * TAU / (5 + h * 0.73 % 4) + h)) * 0.026
			local lean = 0.55 * side * (h % 2 == 0 and 1 or -1) * min(1, h / 5)
			for ear = 1, 2 do
				local o, out = p.tone[(ear - 1) * TONES + h], ear == 1 and L or R
				local w = (h * NOTE + (ear - 1.5) * 0.09 * h) * TAU / RATE
				local goal = a * (1 + (ear == 1 and -lean or lean)) * STANDS[ear][1][h]
				local co, si, x, y, g, d = cos(w), sin(w), o[1], o[2], o[3], (goal - o[3]) / n
				for i = 0, n - 1 do
					g = g + d
					x, y = x * co - y * si, x * si + y * co
					out[i] = out[i] + y * g
				end
				local fix = 1.5 - 0.5 * (x * x + y * y)
				o[1], o[2], o[3] = x * fix, y * fix, goal
			end
		end
	end,
}

-- ---- a worn tape ----------------------------------------------------------
local LOOP = 8.4                         -- seconds round
local LONG = floor(LOOP * RATE)
-- The phrase: swells of a section of players, each { notes (MIDI), starts, lasts,
-- where its harmonics go (Hz), how loud }.
local PHRASE = {
	{ { 53, 60, 64 }, 0, 4.6, 900, 1 }, { { 57, 64, 67 }, 2.6, 4.4, 1100, 0.8 },
	{ { 53, 57, 60, 72 }, 4.9, 5, 1300, 0.75 }, { { 41, 48 }, 0, 7.5, 300, 1.1 },
}
local PLAYERS, CYCLE = 6, 2048
-- How much more of the room there is than of the players: where the phrase was
-- recorded, and where the tape is being played.
local HALL, HERE = 2.9, 1.5
local WEAR = 26                          -- spots that wear on one copy

-- Play the phrase onto the tape, a little at a time.
local function record(p)
	local yield, random, L, R = coroutine.yield, p.random, p.tapeL, p.tapeR
	local wave = ffi.new("float[?]", CYCLE + 1)
	for _, s in ipairs(PHRASE) do
		local first, count, gain = floor(s[2] * RATE), floor(s[3] * RATE), s[5] / PLAYERS ^ 0.5
		for _, note in ipairs(s[1]) do
			local f = 440 * 2 ^ ((note - 69) / 12)
			for player = 1, PLAYERS do
				-- one turn of this player's string, with every harmonic where it likes
				ffi.fill(wave, (CYCLE + 1) * 4)
				for h = 1, min(26, floor(4500 / f)) do
					local a, turn = 1 / h / (1 + (f * h / s[4]) ^ 4), random() * TAU
					for i = 0, CYCLE do wave[i] = wave[i] + a * sin(h * i * TAU / CYCLE + turn) end
					yield()
				end
				local off, lean = (random() + random() + random() - 1.5) * 8.4, ((player - 0.5) / PLAYERS * 1.5 - 0.75) / 2
				local l, r, at, now = gain * (0.5 - lean) ^ 0.5, gain * (0.5 + lean) ^ 0.5, random(), (random() - 0.5) * 12
				local goal, left, turn = now, 0, 1
				for i = 0, count - 1 do
					-- (nobody holds a note dead still: another few cents every second and a half)
					if left == 0 then now, goal, left, turn = goal, (random() - 0.5) * 12, floor(1.43 * RATE), 0 end
					left, turn = left - 1, turn + 1 / (1.43 * RATE)
					local cents = off + now + (goal - now) * turn * turn * (3 - 2 * turn)
					at = at + f / RATE * (1 + cents * 0.00057779)
					at = at - floor(at)
					local c = at * CYCLE
					local k = floor(c)
					local t = i / RATE
					local y = (wave[k] + (wave[k + 1] - wave[k]) * (c - k)) * smooth(t, 0, s[3] * 0.38) * (1 - smooth(t, s[3] * 0.45, s[3]))
					local j = (first + i) % LONG
					L[j], R[j] = L[j] + y * l, R[j] + y * r
					if i % 4096 == 4095 then yield() end
				end
			end
		end
	end
	-- in its room, three times round so that the end runs into the start
	local STEP = 256
	local room, sum, wet = Tail.new(4, 3200), 0, 0
	local wl, wr = ffi.new("float[?]", LONG + STEP), ffi.new("float[?]", LONG + STEP)
	local il, ir, ol, orr = ffi.new("float[?]", STEP), ffi.new("float[?]", STEP), ffi.new("float[?]", STEP), ffi.new("float[?]", STEP)
	local at = 0
	while at < LONG * 3 do
		for i = 0, STEP - 1 do local j = (at + i) % LONG; il[i], ir[i] = L[j], R[j] end
		Tail.fill(room, il, ir, STEP, ol, orr)
		for i = 0, STEP - 1 do local j = (at + i) % LONG; wl[j], wr[j] = ol[i], orr[i] end
		at = at + STEP
		if at % 1024 == 0 then yield() end
	end
	for i = 0, LONG - 1 do
		sum, wet = sum + L[i] * L[i] + R[i] * R[i], wet + wl[i] * wl[i] + wr[i] * wr[i]
		if i % 16384 == 0 then yield() end
	end
	local g, all = HALL * (sum / wet) ^ 0.5, 0
	p.here = HERE * (sum / wet) ^ 0.5
	for i = 0, LONG - 1 do
		L[i], R[i] = L[i] + wl[i] * g, R[i] + wr[i] * g
		all = all + L[i] * L[i] + R[i] * R[i]
		if i % 16384 == 0 then yield() end
	end
	local level = 0.07 / (all / LONG / 2) ^ 0.5
	for i = 0, LONG - 1 do L[i], R[i] = L[i] * level, R[i] * level; if i % 16384 == 0 then yield() end end
end

-- A fresh copy: where it will wear, and when.
local function copy(p, born)
	local c = { born = born, g = 1 }
	for i = 1, WEAR do c[i] = { p.random() * LOOP, 6 + p.random() ^ 0.7 * 36, 0.12 + 0.5 * p.random() } end
	return c
end
-- How much of it is left here, this long after it was put on.
local function left(c, t, at)
	local e, age = 1, t - c.born
	for i = 1, WEAR do
		local s = c[i]
		if age > s[2] then
			local d = abs((at - s[1] + LOOP / 2) % LOOP - LOOP / 2)
			if d < s[3] then e = e * (1 - 0.85 * (1 - smooth(d, s[3] * 0.3, s[3])) * smooth(age, s[2], s[2] + LOOP)) end
		end
	end
	return e
end
local function lowpass(f)
	local g = tan(pi * f / RATE)
	local a1 = 1 / (1 + g * (g + 1.41421))
	return g * a1, g * g * a1, a1
end
local wetL, wetR = ffi.new("float[?]", 4096), ffi.new("float[?]", 4096)

KINDS.tape = {
	new = function(p)
		p.tapeL, p.tapeR = ffi.new("float[?]", LONG + 1), ffi.new("float[?]", LONG + 1)
		p.ready = coroutine.create(record)
		p.room, p.at, p.x = Tail.new(3, 3000), 0, {}
		for i = 1, 8 do p.x[i] = 0 end
		p.old, p.next = copy(p, 0), 44 + p.random() * 10
	end,
	fill = function(p, n, L, R)
		if p.ready then
			for _ = 1, 6 do
				local ok, err = coroutine.resume(p.ready, p)
				if not ok then error(err, 0) end
				if coroutine.status(p.ready) == "dead" then break end
			end
			if coroutine.status(p.ready) ~= "dead" then p.t = 0 return end
			p.ready = nil
			p.tapeL[LONG], p.tapeR[LONG] = p.tapeL[0], p.tapeR[0]
		end
		local t, dt = p.t, n / RATE
		if not p.new and t > p.next then p.new = copy(p, p.next + 12) end
		local swap = p.new and smooth(t, p.next, p.next + 18) or 0
		if swap >= 1 then p.old, p.new, p.next, swap = p.new, nil, p.next + 50 + p.random() * 14, 0 end
		-- the motor isn't quite steady
		local was, now = p.at, t + dt
		local goal = now + 0.0022 * sin(TAU * 0.55 * now) + 0.0009 * sin(TAU * 1.7 * now + 1)
		if was == 0 then was = goal - dt end
		p.at = goal
		local place = goal % LOOP
		local dull = smooth(t - p.old.born, 0, 45)
		local a = left(p.old, t, place) * (1 - swap)
		local b = p.new and left(p.new, t, place) * swap or 0
		local toMid, toDull = a * (1 - dull) + b, a * dull
		local m, d = p.mid or 0, p.dull or 0
		-- (from nothing, the first time)
		local open = smooth(t, 0, 3)
		toMid, toDull = toMid * open, toDull * open
		local ms, ds = (toMid - m) / n, (toDull - d) / n
		p.mid, p.dull = toMid, toDull
		local b2, b3, b1 = lowpass(2300)
		local c2, c3, c1 = lowpass(700)
		local step, x = (goal - was) * RATE / n, p.x
		for ear = 0, 1 do
			local tape, out, g, h, at = ear == 0 and p.tapeL or p.tapeR, ear == 0 and L or R, m, d, was % LOOP * RATE
			local j = ear * 4
			local x1, x2, y1, y2 = x[j + 1], x[j + 2], x[j + 3], x[j + 4]
			for i = 0, n - 1 do
				at = at + step; if at >= LONG then at = at - LONG end
				local k = floor(at)
				local v = tape[k] + (tape[k + 1] - tape[k]) * (at - k)
				g, h = g + ms, h + ds
				local v3 = v - x2
				local v1 = b1 * x1 + b2 * v3
				local v2 = x2 + b2 * x1 + b3 * v3
				x1, x2 = 2 * v1 - x1, 2 * v2 - x2
				v3 = v - y2
				v1 = c1 * y1 + c2 * v3
				local w2 = y2 + c2 * y1 + c3 * v3
				y1, y2 = 2 * v1 - y1, 2 * w2 - y2
				out[i] = v2 * g + w2 * h
			end
			x[j + 1], x[j + 2], x[j + 3], x[j + 4] = x1, x2, y1, y2
		end
		Tail.fill(p.room, L, R, n, wetL, wetR)
		local here = p.here
		for i = 0, n - 1 do L[i], R[i] = L[i] + wetL[i] * here, R[i] + wetR[i] * here end
	end,
}

-- ----------------------------------------------------------------------------
function Pieces.new(name, random)
	local p = { kind = assert(KINDS[name], name), t = 0, random = random }
	p.kind.new(p)
	return p
end

function Pieces.fill(p, n, L, R)
	ffi.fill(L, n * 4); ffi.fill(R, n * 4)
	p.kind.fill(p, n, L, R)
	p.t = p.t + n / RATE
end

return Pieces
