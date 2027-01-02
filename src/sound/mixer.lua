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

	Where a sound is: the last number in each is how far off it is, 0 at your
	own ship to 1 at the edge of earshot, and pan is its direction, -1..1.
	Something to one side reaches the far ear a little later and duller
	(ears), and something far off is mostly heard as the space it's in: its
	own sound sinks and its reflections come up (outside), so a dozen things
	at once stay a dozen things in different places. Screen sounds have no
	place at all, which is what keeps them apart from the world.

	One-off sounds are rendered from their recipe the first time they're
	needed and kept (Mixer:take); the game has most of them made while it
	loads. Everything else is worked out as it plays.
]]
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Voices = require("src.sound.voices")
local Music = require("src.sound.music")
local RATE = Synth.RATE
local abs, min, max, exp, floor, cos, sin, pi = math.abs, math.min, math.max, math.exp, math.floor, math.cos, math.sin, math.pi

local Mixer = { BLOCK = 128, VOICE = 13, SHOT = 8, MAX_SHOTS = 40, KEEP = 96 * 1024 * 1024 }
Mixer.__index = Mixer
local BLOCK = Mixer.BLOCK

-- The echo: four delays feeding each other. Prime lengths, so it doesn't ring.
local DELAYS = { 1559, 1949, 2389, 2903 }
-- The space one-off sounds go off in: copies at random moments and nothing
-- fed back (Synth.taps says why), one set for open space and one for the
-- inside of a station. close: how each echo is made of many. far: when they come.
local MEMORY = 65536
local function space(seed, first, seconds, tau, count)
	local set, s = {}, Synth.seedState(seed)
	for ear = 1, 2 do
		local e = {}
		e.closeLate, e.closeLevel, s = Synth.taps(12, 0.035, 0.05, s)
		e.late, e.level, s = Synth.taps(count, seconds, tau, s)
		for i = 1, count do e.late[i] = e.late[i] + floor((first + (ear - 1) * 0.019) * RATE) end
		set[ear] = e
	end
	return set
end
local OPEN, HALL = space(5, 0.07, 1.05, 0.3, 26), space(9, 0.018, 0.75, 0.22, 26)
local BUSES = { "voiceL", "voiceR", "shotL", "shotR", "farL", "farR", "echoL", "echoR", "fieldL", "fieldR" }

function Mixer.new(recipes)
	local self = setmetatable({ recipes = recipes or {}, bank = {}, bytes = 0, clock = 0, wanted = {},
		voices = {}, order = {}, shots = {}, volume = 0.8, room = 0, quiet = 0, seed = 7,
		vol = 0, hush = 0, roomNow = 0, limit = 0, duck = 0 }, Mixer)
	self.mono = ffi.new("float[?]", BLOCK)
	for _, k in ipairs(BUSES) do self[k] = ffi.new("float[?]", BLOCK) end
	self.lines, self.at, self.damp = {}, { 0, 0, 0, 0 }, ffi.new("float[4]")
	for i, n in ipairs(DELAYS) do self.lines[i] = ffi.new("float[?]", n) end
	self.heard, self.heardAt, self.fieldDamp, self.low = {}, 0, ffi.new("double[4]"), ffi.new("double[2]")
	for i = 1, 4 do self.heard[i] = ffi.new("float[?]", MEMORY) end
	self.music, self.musicVolume = Music.new(), 0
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
	local buf, n, right = Synth.render(self.recipes[e.id], 2 ^ (e.step / 3), self.recipes[e.id].seed or i * 7919 + #e.id * 131 + e.id:byte(-1), pause)
	-- (kept in 16 bits: half the memory)
	local function keep(b)
		local kept = ffi.new("int16_t[?]", n)
		for j = 0, n - 1 do kept[j] = b[j] * 32767 end
		return kept
	end
	local kept = keep(buf)
	local take = { buf = kept, right = right and keep(right) or kept, n = n, bytes = n * (right and 4 or 2) }
	e.takes[i] = take
	self.bytes = self.bytes + take.bytes
	-- over the budget: drop what hasn't been heard for longest
	while self.bytes > self.KEEP do
		local oldest, key
		for k, o in pairs(self.bank) do
			if o ~= e and #o.takes > 0 and (not oldest or o.used < oldest.used) then oldest, key = o, k end
		end
		if not oldest then break end
		for _, t in ipairs(oldest.takes) do self.bytes = self.bytes - t.bytes end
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

-- What each ear gets from a direction: level, delay in samples, and how
-- much treble the head leaves (as a share of the cutoff).
local EAR = 0.00066 * RATE
local function ears(pan)
	pan = max(-1, min(1, pan))
	local a = (pan * 0.82 + 1) * pi / 4
	return cos(a), sin(a), max(0, pan) * EAR, max(0, -pan) * EAR, 1 - 0.8 * max(0, pan), 1 - 0.8 * max(0, -pan)
end

-- How much of the old value a one-pole filter keeps for a cutoff.
local function keep(cutoff) return exp(-2 * pi * min(cutoff, 20000) / RATE) end

-- What the space between leaves of a blast, in Hz: all of it on top of you,
-- only the weight from across the screen. It's set when the blast starts and
-- stays put, because a filter closing on a bang is a laser gun.
local function muting(far) return 260 + 19000 * exp(-13 * far) end

function Mixer:play(id, scale, gain, pan, cutoff, echo, rate, far)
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
	local l, r, dl, dr, kl, kr = ears(pan)
	self.seed = Synth.nextRandom(self.seed)
	local big, mutes = self.recipes[id].big, self.recipes[id].big or self.recipes[id].muted
	if mutes then gain = gain * (1 + 2 * far) end      -- (muting takes loudness too: give some back)
	self.shots[#self.shots + 1] = { take = take, big = big, mute = mutes and keep(muting(far)) or 0, muted = { 0, 0, 0, 0 }, pos = 0, gain = gain, l = l * gain, r = r * gain, lateL = dl, lateR = dr,
		far = far, echo = echo, keepL = keep(cutoff * kl), keepR = keep(cutoff * kr), z = 0, y = 0, rate = rate * bend * (1 + 0.025 * self.seed / 2147483648) }
end

function Mixer:receive(m)
	self.volume, self.room, self.quiet = m.volume or self.volume, m.room or self.room, m.quiet or self.quiet
	-- the music: a place, how near it you are, and a fight (src/sound/music.lua)
	if m.music then Music.set(self.music, m.music, m.near, m.fight) end
	self.musicVolume = m.musicVolume or self.musicVolume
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
				v.t1, v.t2, v.t3, v.far = list[i + 9], list[i + 10], list[i + 11], list[i + 12]
				v.bend = v.bend or v.bendGoal
			end
		end
	end
	list = m.shots
	for i = 1, list and #list or 0, Mixer.SHOT do
		self:play(list[i], list[i + 1], list[i + 2], list[i + 3], list[i + 4], list[i + 5], list[i + 6], list[i + 7])
	end
	list = m.want
	for i = 1, list and #list or 0, 2 do self:want(list[i], list[i + 1]) end
end

-- Mixing ------------------------------------------------------------------------

local SMOOTH = 1 - exp(-BLOCK / RATE / 0.022)
-- What's around you comes and goes over a second or two instead, and a tractor
-- beam over a quarter of one.
Mixer.SLOW = { deep = 0.02, station = 0.03, wind = 0.12, tow = 0.09 }
for _, id in ipairs({ "hall", "crowd", "passing", "muzak", "motor", "racks", "vents", "strain" }) do Mixer.SLOW[id] = 0.025 end      -- (what follows your speed is quicker)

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

-- The same for something off to a side: the far ear hears it late and dull.
-- tail holds the last 32 samples of the block before.
local function addAside(v, mono, L, R, EL, ER, FL, FR, n, l1, r1, dl, dr, kl, kr, echo, field)
	local tail = v.tail
	if not tail then tail = ffi.new("float[?]", 32 + BLOCK); v.tail = tail end
	ffi.copy(tail + 32, mono, n * 4)
	local l0, r0, z, y = v.l or 0, v.r or 0, v.z, v.y or 0
	local p0, q0 = v.dl or dl, v.dr or dr
	local sl, sr, sp, sq = (l1 - l0) / n, (r1 - r0) / n, (dl - p0) / n, (dr - q0) / n
	for i = 0, n - 1 do
		l0, r0, p0, q0 = l0 + sl, r0 + sr, p0 + sp, q0 + sq
		local at = 32 + i - p0
		local j = floor(at)
		local x = tail[j] + (tail[min(j + 1, 32 + i)] - tail[j]) * (at - j)
		z = x + (z - x) * kl
		at = 32 + i - q0; j = floor(at)
		x = tail[j] + (tail[min(j + 1, 32 + i)] - tail[j]) * (at - j)
		y = x + (y - x) * kr
		local a, b = z * l0, y * r0
		L[i], R[i] = L[i] + a, R[i] + b
		EL[i], ER[i] = EL[i] + a * echo, ER[i] + b * echo
		FL[i], FR[i] = FL[i] + a * field, FR[i] + b * field
	end
	ffi.copy(tail, tail + n, 32 * 4)
	v.z, v.y, v.dl, v.dr = z, y, dl, dr
end

local function addShot(left, right, count, L, R, FL, FR, n, pos, rate, z, y, kl, kr, lateL, lateR, l, r, dry, wet, k, m)
	local z1, z2, y1, y2 = m[1], m[2], m[3], m[4]
	for i = 0, n - 1 do
		if pos - max(lateL, lateR) >= count - 2 then return pos, z, y, true end
		local at, x = pos - lateL, 0
		local j = floor(at)
		if j >= 0 and j + 1 < count then x = (left[j] + (left[j + 1] - left[j]) * (at - j)) * (1 / 32767) end
		z = x + (z - x) * kl
		at, x = pos - lateR, 0
		j = floor(at)
		if j >= 0 and j + 1 < count then x = (right[j] + (right[j + 1] - right[j]) * (at - j)) * (1 / 32767) end
		y = x + (y - x) * kr
		z1 = z + (z1 - z) * k; z2 = z1 + (z2 - z1) * k
		y1 = y + (y1 - y) * k; y2 = y1 + (y2 - y1) * k
		local a, b = z2 * l, y2 * r
		L[i], R[i] = L[i] + a * dry, R[i] + b * dry
		FL[i], FR[i] = FL[i] + a * wet, FR[i] + b * wet
		pos = pos + rate
	end
	m[1], m[2], m[3], m[4] = z1, z2, y1, y2
	return pos, z, y, false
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

-- Add buf, `late` samples ago, to out.
local band = require("bit").band
local function copy(buf, w, late, g, out, n)
	local from = w - late
	for i = 0, n - 1 do out[i] = out[i] + buf[band(from + i, MEMORY - 1)] * g end
end

-- The same for what goes off outside: takes the sends in L and R, leaves
-- what comes back.
local function outside(self, L, R, n)
	local w, d, room = self.heardAt, self.fieldDamp, self.roomNow
	local k = 0.8 - 0.35 * room
	for ear = 1, 2 do
		local buf, sent, thick = ear == 1 and L or R, self.heard[ear], self.heard[ear + 2]
		local z = d[ear - 1]
		for i = 0, n - 1 do
			z = buf[i] + (z - buf[i]) * k
			sent[band(w + i, MEMORY - 1)] = z + 1e-18
			buf[i] = 0
		end
		d[ear - 1] = z
		local e = OPEN[ear]
		for i = 1, #e.closeLate do copy(sent, w, e.closeLate[i], e.closeLevel[i], buf, n) end
		-- (each time round loses more of its edge)
		z = d[ear + 1]
		for i = 0, n - 1 do z = buf[i] + (z - buf[i]) * k; thick[band(w + i, MEMORY - 1)] = z; buf[i] = 0 end
		d[ear + 1] = z
	end
	for ear = 1, 2 do
		local buf = ear == 1 and L or R
		for pass = 1, 2 do
			local e, g = (pass == 1 and OPEN or HALL)[ear], (pass == 1 and 1 - room or room) * 1.5
			if g > 0.01 then
				-- (every third one comes from the other side)
				for i = 1, #e.late do copy(self.heard[2 + (i % 3 == 0 and 3 - ear or ear)], w, e.late[i], e.level[i] * g, buf, n) end
			end
		end
	end
	self.heardAt = band(w + n, MEMORY - 1)
end

-- Far things give way to near ones, and leave the lowest notes to them:
-- a rumble has no direction, and a dozen of them are mud.
local function stepBack(self, sL, sR, fL, fR, eL, eR, n, duck)
	local low, k, release = self.low, 1 - exp(-2 * pi * 80 / RATE), exp(-1 / (RATE * 0.15))
	local a, b = low[0], low[1]
	for i = 0, n - 1 do
		duck = max(abs(sL[i]), abs(sR[i]), duck * release)
		local g = 1 / (1 + 1.4 * duck)
		local l, r = fL[i] + eL[i], fR[i] + eR[i]
		a, b = a + (l - a) * k, b + (r - b) * k
		sL[i], sR[i] = sL[i] + (l - a) * g, sR[i] + (r - b) * g
	end
	low[0], low[1] = a, b
	return duck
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
	for _, b in ipairs(BUSES) do ffi.fill(self[b], size) end
	self.hush = self.hush + (self.quiet - self.hush) * SMOOTH * 0.4
	self.roomNow = self.roomNow + (self.room - self.roomNow) * SMOOTH * 0.1
	local world = 1 - self.hush
	-- (the music has no place: it goes straight in, and keeps on under the
	-- pause menu)
	Music.fill(self.music, self.voiceL, self.voiceR, n, self.musicVolume)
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
				local l, r, dl, dr, kl, kr = ears(v.pan)
				l, r = l * v.g, r * v.g
				if v.pan == 0 and not v.tail then
					v.z = addVoice(self.mono, self.voiceL, self.voiceR, self.echoL, self.echoR, n, v.z, v.keep, v.l or 0, v.r or 0, l, r, v.echo)
				else
					addAside(v, self.mono, self.voiceL, self.voiceR, self.echoL, self.echoR, self.fieldL, self.fieldR, n, l, r, dl, dr, v.keep ^ (1 / kl), v.keep ^ (1 / kr), v.echo, v.far * 0.35)
				end
				v.l, v.r = l, r
			end
			i = i + 1
		end
	end
	i = 1
	while i <= #self.shots do
		local s, done = self.shots[i], nil
		-- (big: a blast on the screen is up front with your own guns, keeps
		-- its weight and pushes the rest down, however many hits are nearer)
		local near = s.far < (s.big and 0.5 or 0.12)
		s.pos, s.z, s.y, done = addShot(s.take.buf, s.take.right, s.take.n, near and self.shotL or self.farL, near and self.shotR or self.farR, self.fieldL, self.fieldR,
			n, s.pos, s.rate, s.z, s.y, s.keepL, s.keepR, s.lateL, s.lateR, s.l, s.r, 1 - 0.5 * s.far, s.echo, s.mute, s.muted)
		if done then self.shots[i] = self.shots[#self.shots]; self.shots[#self.shots] = nil else i = i + 1 end
	end
	reverb(self, self.echoL, self.echoR, n)
	outside(self, self.fieldL, self.fieldR, n)
	self.nearby = stepBack(self, self.shotL, self.shotR, self.farL, self.farR, self.fieldL, self.fieldR, n, self.nearby or 0)
	local vol = self.vol + (self.volume - self.vol) * SMOOTH
	self.limit, self.duck = finish(out, at * 2, self.voiceL, self.voiceR, self.shotL, self.shotR, self.echoL, self.echoR, n, self.vol, vol, self.limit, self.duck)
	self.vol = vol
end

return Mixer
