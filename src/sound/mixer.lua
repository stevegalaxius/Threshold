--[[
	The mixer: everything heard, summed into one stereo stream. Runs in the
	audio thread (src/sound/thread.lua); no LÖVE calls, so the command line
	tool and the tests can run it too.

	The game sends one message a frame (src/sound.lua):
	  voices   a flat list, VOICE numbers each: what is making a steady noise
	           now and how (src/sound/voices.lua). One left out fades away.
	  shots    a flat list, SHOT numbers each: one-off sounds starting now
	  volume, room (0 open space .. 1 inside a station), quiet (0..1: hold
	           the world's sounds down, for the pause menu)

	One-off sounds are rendered from their recipe the first time they're
	needed and kept (Mixer:take); the game has most of them made while it
	loads. Everything else is worked out as it plays.
]]
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Voices = require("src.sound.voices")
local RATE = Synth.RATE
local abs, min, max, exp, floor, cos, sin, pi = math.abs, math.min, math.max, math.exp, math.floor, math.cos, math.sin, math.pi

local Mixer = { BLOCK = 128, VOICE = 12, SHOT = 7, MAX_SHOTS = 40, KEEP = 48 * 1024 * 1024 }
Mixer.__index = Mixer
local BLOCK = Mixer.BLOCK

-- The echo: four delays feeding each other. Prime lengths, so it doesn't ring.
local DELAYS = { 1559, 1949, 2389, 2903 }

function Mixer.new(recipes)
	local self = setmetatable({ recipes = recipes or {}, bank = {}, bytes = 0, clock = 0, wanted = {},
		voices = {}, order = {}, shots = {}, volume = 0.8, room = 0, quiet = 0, seed = 7,
		vol = 0, hush = 0, roomNow = 0, limit = 0, duck = 0 }, Mixer)
	self.mono = ffi.new("float[?]", BLOCK)
	for _, k in ipairs({ "voiceL", "voiceR", "shotL", "shotR", "echoL", "echoR" }) do self[k] = ffi.new("float[?]", BLOCK) end
	self.lines, self.at, self.damp = {}, { 0, 0, 0, 0 }, ffi.new("float[4]")
	for i, n in ipairs(DELAYS) do self.lines[i] = ffi.new("float[?]", n) end
	return self
end

-- One-off sounds ---------------------------------------------------------------

-- Scales are rounded to a third of an octave, so a hundred slightly
-- different explosions share a handful of renders.
function Mixer.step(scale) return floor(math.log(max(0.25, min(8, scale))) / math.log(2) * 3 + 0.5) end

local function entry(self, id, step)
	local key = id .. ":" .. step
	local e = self.bank[key]
	if not e then e = { id = id, step = step, takes = {} }; self.bank[key] = e end
	e.used = self.clock
	return e, key
end

local function renderTake(self, e, pause)
	local i = #e.takes + 1
	local buf, n = Synth.render(self.recipes[e.id], 2 ^ (e.step / 3), i * 7919 + #e.id * 131 + e.id:byte(-1), pause)
	-- (kept in 16 bits: half the memory)
	local kept = ffi.new("int16_t[?]", n)
	for j = 0, n - 1 do kept[j] = buf[j] * 32767 end
	e.takes[i] = { buf = kept, n = n }
	self.bytes = self.bytes + n * 2
	-- over the budget: drop what hasn't been heard for longest
	while self.bytes > self.KEEP do
		local oldest, key
		for k, o in pairs(self.bank) do
			if o ~= e and #o.takes > 0 and (not oldest or o.used < oldest.used) then oldest, key = o, k end
		end
		if not oldest then break end
		for _, t in ipairs(oldest.takes) do self.bytes = self.bytes - t.n * 2 end
		self.bank[key] = nil
	end
end

local function queue(self, e, first)
	if e.queued then return end
	e.queued = true
	if first then table.insert(self.wanted, 1, e) else self.wanted[#self.wanted + 1] = e end
end

-- A take of a sound to play now, and how much to speed it up. If this size
-- isn't ready yet, the nearest size that is stands in for it: rendering a
-- long one here would leave a gap in what's playing.
function Mixer:take(id, scale)
	local r = self.recipes[id]
	if not r then return nil end
	local step = Mixer.step(scale)
	local e, rate = entry(self, id, step), 1
	if #e.takes == 0 then
		queue(self, e, true)
		for away = 1, 6 do
			local near = self.bank[id .. ":" .. step - away] or self.bank[id .. ":" .. step + away]
			if near and #near.takes > 0 then e, rate = near, 2 ^ ((near.step - step) / 3 * 0.6) break end
		end
		if #e.takes == 0 then renderTake(self, e) end
	elseif #e.takes < (r.takes or 3) then queue(self, e) end
	self.seed = Synth.nextRandom(self.seed)
	return e.takes[1 + self.seed % #e.takes], rate
end

-- Ask for a sound to be ready before it's needed.
function Mixer:want(id, scale)
	if not self.recipes[id] then return end
	local e = entry(self, id, Mixer.step(scale))
	if #e.takes == 0 then queue(self, e) end
end

-- A little of the rendering still to do (well under a millisecond, but for
-- the end of a long sound). False when there's nothing left.
function Mixer:prepare()
	if not self.job then
		local e = self.wanted[1]
		if not e then return false end
		if #e.takes >= (self.recipes[e.id].takes or 3) then e.queued = nil; table.remove(self.wanted, 1) return true end
		self.job = coroutine.create(function() renderTake(self, e, coroutine.yield) end)
	end
	local ok, err = coroutine.resume(self.job)
	if not ok then error(err, 0) end
	if coroutine.status(self.job) == "dead" then self.job = nil end
	return true
end

-- Messages -----------------------------------------------------------------------

-- Equal power: something crossing the screen doesn't dip in the middle.
local function sides(pan)
	local a = (max(-1, min(1, pan)) + 1) * pi / 4
	return cos(a), sin(a)
end

-- How much of the old value a one-pole filter keeps for a cutoff.
local function keep(cutoff) return exp(-2 * pi * min(cutoff, 20000) / RATE) end

function Mixer:play(id, scale, gain, pan, cutoff, echo, rate)
	if #self.shots >= self.MAX_SHOTS then
		-- full: the quietest one makes way, if it's quieter than this
		local q, qi
		for i, s in ipairs(self.shots) do
			local left = s.gain * (1 - s.pos / s.take.n)
			if not q or left < q then q, qi = left, i end
		end
		if q >= gain then return end
		self.shots[qi] = self.shots[#self.shots]; self.shots[#self.shots] = nil
	end
	local take, bend = self:take(id, scale)
	if not take then return end
	local l, r = sides(pan)
	self.seed = Synth.nextRandom(self.seed)
	self.shots[#self.shots + 1] = { take = take, pos = 0, gain = gain, l = l * gain, r = r * gain, echo = echo, keep = keep(cutoff), z = 0,
		rate = rate * bend * (1 + 0.025 * self.seed / 2147483648) }
end

function Mixer:receive(m)
	self.volume, self.room, self.quiet = m.volume or self.volume, m.room or self.room, m.quiet or self.quiet
	local list = m.voices
	if list then
		for _, v in ipairs(self.order) do v.goal = 0 end
		for i = 1, #list, Mixer.VOICE do
			local id, kind = list[i], list[i + 1]
			local v = self.voices[id]
			if not v and Voices[kind] then
				self.seed = Synth.nextRandom(self.seed)
				v = { id = id, fill = Voices[kind], g = 0, p1 = 0, p2 = 0, p3 = 0, rng = Synth.seedState(self.seed % 65536 + 1), z = 0, slow = Mixer.SLOW[kind] or 1 }
				self.voices[id] = v; self.order[#self.order + 1] = v
			end
			if v then
				v.scale, v.char, v.goal, v.pan = list[i + 2], list[i + 3], list[i + 4], list[i + 5]
				v.keep, v.echo, v.bendGoal = keep(list[i + 6]), list[i + 7], list[i + 8]
				v.t1, v.t2, v.t3 = list[i + 9], list[i + 10], list[i + 11]
				v.bend = v.bend or v.bendGoal
			end
		end
	end
	list = m.shots
	for i = 1, list and #list or 0, Mixer.SHOT do
		self:play(list[i], list[i + 1], list[i + 2], list[i + 3], list[i + 4], list[i + 5], list[i + 6])
	end
	list = m.want
	for i = 1, list and #list or 0, 2 do self:want(list[i], list[i + 1]) end
end

-- Mixing ------------------------------------------------------------------------

local SMOOTH = 1 - exp(-BLOCK / RATE / 0.022)
-- What's around you comes and goes over a second or two instead.
Mixer.SLOW = { space = 0.012, station = 0.03, wind = 0.12 }

local function addVoice(mono, L, R, EL, ER, n, z, k, l0, r0, l1, r1, echo)
	local dl, dr = (l1 - l0) / n, (r1 - r0) / n
	for i = 0, n - 1 do
		z = mono[i] + (z - mono[i]) * k
		l0, r0 = l0 + dl, r0 + dr
		local a, b = z * l0, z * r0
		L[i], R[i] = L[i] + a, R[i] + b
		EL[i], ER[i] = EL[i] + a * echo, ER[i] + b * echo
	end
	return z
end

local function addShot(buf, count, L, R, EL, ER, n, pos, rate, z, k, l, r, echo)
	for i = 0, n - 1 do
		local j = floor(pos)
		if j + 1 >= count then return pos, z, true end
		local f = pos - j
		local x = (buf[j] + (buf[j + 1] - buf[j]) * f) * (1 / 32767)
		z = x + (z - x) * k
		local a, b = z * l, z * r
		L[i], R[i] = L[i] + a, R[i] + b
		EL[i], ER[i] = EL[i] + a * echo, ER[i] + b * echo
		pos = pos + rate
	end
	return pos, z, false
end

-- In place: takes the sends in L and R, leaves the echo there.
local function reverb(self, L, R, n)
	local d1, d2, d3, d4 = self.lines[1], self.lines[2], self.lines[3], self.lines[4]
	local n1, n2, n3, n4 = DELAYS[1], DELAYS[2], DELAYS[3], DELAYS[4]
	local i1, i2, i3, i4 = self.at[1], self.at[2], self.at[3], self.at[4]
	-- a hall inside a station; outside, longer and much duller
	local back, k = 0.86 - 0.1 * self.roomNow, 0.72 - 0.42 * self.roomNow
	local z = self.damp
	local z1, z2, z3, z4 = z[0], z[1], z[2], z[3]
	for i = 0, n - 1 do
		local a, b, c, d = d1[i1], d2[i2], d3[i3], d4[i4]
		z1, z2, z3, z4 = a + (z1 - a) * k, b + (z2 - b) * k, c + (z3 - c) * k, d + (z4 - d) * k
		local half = (z1 + z2 + z3 + z4) * 0.5
		-- (the tiny constant keeps a dying echo out of denormals, which are slow)
		d1[i1] = L[i] + (z1 - half) * back + 1e-18
		d2[i2] = R[i] + (z2 - half) * back + 1e-18
		d3[i3] = L[i] + (z3 - half) * back + 1e-18
		d4[i4] = R[i] + (z4 - half) * back + 1e-18
		i1 = i1 + 1; if i1 == n1 then i1 = 0 end
		i2 = i2 + 1; if i2 == n2 then i2 = 0 end
		i3 = i3 + 1; if i3 == n3 then i3 = 0 end
		i4 = i4 + 1; if i4 == n4 then i4 = 0 end
		L[i], R[i] = z1 + z3 * 0.7, z2 + z4 * 0.7
	end
	z[0], z[1], z[2], z[3] = z1, z2, z3, z4
	self.at[1], self.at[2], self.at[3], self.at[4] = i1, i2, i3, i4
end

-- The last step: volume, engines giving way under explosions, and a limiter
-- (it turns down at once for a peak and recovers over a fifth of a second),
-- so a big fight gets dense rather than breaking up. Out in 16 bits.
local function finish(out, at, vL, vR, sL, sR, eL, eR, n, vol0, vol1, limit, duck)
	local dv = (vol1 - vol0) / n
	local release, duckRelease = exp(-1 / (RATE * 0.2)), exp(-1 / (RATE * 0.25))
	for i = 0, n - 1 do
		vol0 = vol0 + dv
		local loud = max(abs(sL[i]), abs(sR[i]))
		duck = max(loud, duck * duckRelease)
		local g = 1 / (1 + 0.9 * duck)
		local l, r = (vL[i] * g + sL[i] + eL[i]) * vol0, (vR[i] * g + sR[i] + eR[i]) * vol0
		limit = max(abs(l), abs(r), limit * release)
		if limit > 0.92 then local d = 0.92 / limit; l, r = l * d, r * d end
		out[at + i * 2] = l * 32767
		out[at + i * 2 + 1] = r * 32767
	end
	return limit, duck
end

-- Write BLOCK frames of stereo into out (int16), starting at frame `at`.
function Mixer:block(out, at)
	local n = BLOCK
	self.clock = self.clock + n / RATE
	local size = n * 4
	for _, b in ipairs({ self.voiceL, self.voiceR, self.shotL, self.shotR, self.echoL, self.echoR }) do ffi.fill(b, size) end
	self.hush = self.hush + (self.quiet - self.hush) * SMOOTH * 0.4
	self.roomNow = self.roomNow + (self.room - self.roomNow) * SMOOTH * 0.1
	local world = 1 - self.hush
	local i = 1
	while i <= #self.order do
		local v = self.order[i]
		v.p1, v.p2, v.p3 = v.p1 + (v.t1 - v.p1) * SMOOTH, v.p2 + (v.t2 - v.p2) * SMOOTH, v.p3 + (v.t3 - v.p3) * SMOOTH
		v.bend = v.bend + (v.bendGoal - v.bend) * SMOOTH * 0.5
		v.g = v.g + (v.goal * world - v.g) * SMOOTH * (self.hush > 0.05 and 1 or v.slow)
		if v.goal == 0 and v.g < 0.0004 then
			self.voices[v.id] = nil
			self.order[i] = self.order[#self.order]; self.order[#self.order] = nil
		else
			if v.g > 0.0004 then
				v.fill(v, self.mono, n)
				local l, r = sides(v.pan)
				l, r = l * v.g, r * v.g
				v.z = addVoice(self.mono, self.voiceL, self.voiceR, self.echoL, self.echoR, n, v.z, v.keep, v.l or 0, v.r or 0, l, r, v.echo)
				v.l, v.r = l, r
			end
			i = i + 1
		end
	end
	i = 1
	while i <= #self.shots do
		local s, done = self.shots[i], nil
		s.pos, s.z, done = addShot(s.take.buf, s.take.n, self.shotL, self.shotR, self.echoL, self.echoR, n, s.pos, s.rate, s.z, s.keep, s.l, s.r, s.echo)
		if done then self.shots[i] = self.shots[#self.shots]; self.shots[#self.shots] = nil else i = i + 1 end
	end
	reverb(self, self.echoL, self.echoR, n)
	local vol = self.vol + (self.volume - self.vol) * SMOOTH
	self.limit, self.duck = finish(out, at * 2, self.voiceL, self.voiceR, self.shotL, self.shotR, self.echoL, self.echoR, n, self.vol, vol, self.limit, self.duck)
	self.vol = vol
end

return Mixer
