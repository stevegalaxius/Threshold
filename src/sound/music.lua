--[[
	The music: each place's own tones, worked out as they play from the
	numbers in data/music.lua, so nothing repeats or loops. Runs in the audio
	thread beside the mixer (src/sound/mixer.lua); no LÖVE calls, so the command
	line tool can render it too.

	  Music.new()                      a player, silent until told where it is
	  Music.set(m, id, near, fight)    the place you're at (a planet or moon's id, or
	                                   menu or deadspace), how near it you are, 0..1,
	                                   and how much of a fight is on, 0..1
	  Music.fill(m, L, R, n, gain)     add n stereo samples to L and R

	What it's made of, all from one chord at a time:
	  pad    the chord. Nothing ever slides from one note to the next: that is
	         a siren, whatever it's made of. A new note comes in while the old
	         one is still going, so the chords bleed into each other. Every
	         voice also swells and sinks by itself, and far from a place only
	         the tops of the swells show through, which is how it comes up out of
	         the sound of the ship as you get near
	  low    the chord's root, nearly a sine
	         a place's `tone` is what plays it: strings, choir, brass, organ,
	         glass, breath, reeds or metal (src/sound/tones.lua)
	  lead   now and then one held note over it
	  drops  now and then a few notes of the chord struck and left to die:
	         felt (a soft piano), tines (an electric one) or wire (a string)
	  theme  a place with a `score` has its chords written out note by note, and a
	         tune that goes with them, a phrase at a time and not with every chord
	  run    the chord's notes plucked one after another in time, coming up and
	         going again with each chord
	  tail   the space it all hangs in (src/sound/tail.lua)
	  pulse  a low note gated on every step: a fight's drive, or Mars's works
	  air    breath of noise, gated by the pulse when it's strong
	The pad, lead and pulse go through an echo that crosses from ear to ear.
	Places melt into each other: every number is a blend of all of them,
	weighted by how far each has come in or gone out. Chords wait for that:
	the place that weighs most picks the next one.
]]
local bit = require("bit")
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Data = require("data.music")
local Tones = require("src.sound.tones")
local Tail = require("src.sound.tail")
local bxor, lshift, rshift = bit.bxor, bit.lshift, bit.rshift
local sin, tan, abs, min, max, pi, exp, floor = math.sin, math.tan, math.abs, math.min, math.max, math.pi, math.exp, math.floor
local RATE, TAU, NOISE = Synth.RATE, 2 * math.pi, 1 / 2147483648
local blep = Synth.blep

local Music = {}
local Places, NAMES = Data.places, {}
for name in pairs(Places) do NAMES[#NAMES + 1] = name end
table.sort(NAMES)
local PADS = 5
local NUMBERS = { "pad", "hollow", "bright", "ring", "beat", "shimmer", "low", "lead", "gap", "pulse", "gate", "tempo", "air", "airAt", "sway", "tail" }
local USUAL = { gate = 0.5, tempo = 60, gap = 20, sway = 1 }      -- (for a place that leaves it out)
-- Shares a second: one place giving way to another, and a fight coming and going.
local FADE, FIGHT_IN, FIGHT_OUT = 0.15, 0.25, 0.08
local ECHO_L, ECHO_R = floor(RATE * 0.47), floor(RATE * 0.62)

local function filter(c, q)
	local g, k = tan(pi * min(0.45, max(12, c) / RATE)), 1 / q
	local a1 = 1 / (1 + g * (g + k))
	return a1, g * a1, g * g * a1, k
end

local function toward(x, goal, step) return x + max(-step, min(step, goal - x)) end

local function random(m)
	m.rng = Synth.nextRandom(m.rng)
	return (m.rng % 1000003) / 1000003
end

-- Whose sound a place has, its key, and where in the chords it starts.
function Music.place(id)
	local l = Data.like[id]
	local p = Places[l and l[1] or id]
	if not p then return nil end
	return l and l[1] or id, ((p.key or 0) + (l and l.key or 0)) % 12, l and l.turn or 0
end

function Music.new(seed)
	local m = { rng = Synth.seedState(seed or 11), weight = {}, near = 0, nearNow = 0, fight = 0, fightNow = 0, key = 0, t = 0,
		chord = 0, nextChord = 0, pads = {}, low = { p = 0, f = 55, g = 0 },
		lead = { f = 440, env = 0, goal = 0, p = 0, q = 0.3, x1 = 0, x2 = 0, rest = 9 },
		pulse = { p = 0, q = 0.5, f = 55, step = 0, at = 0, env = 0, x1 = 0, x2 = 0 },
		echoL = ffi.new("float[?]", ECHO_L), echoR = ffi.new("float[?]", ECHO_R), eAt = 0, eBt = 0, eL = 0, eR = 0, z1 = 0, z2 = 0, level = 0, how = {}, drops = {}, dropAt = 5,
		tail = Tail.new(), theme = {} }
	for k = 1, PADS do
		-- two notes a voice: the one coming in and the one on its way out
		local v = { w = random(m) * 100, wait = 0, now = 1 }
		for i = 1, 2 do v[i] = { f = 110 * k, g = 0, want = 0, p = random(m), q = random(m), o = random(m), x1 = 0, x2 = 0, y1 = 0, y2 = 0, a = 0 } end
		m.pads[k] = v
	end
	for _, name in ipairs(NAMES) do m.weight[name] = 0 end
	return m
end

function Music.set(m, id, near, fight)
	m.near, m.fight = near or m.near, fight or 0
	if id ~= m.id then
		local name, key, turn = Music.place(id)
		if name then
			-- (somewhere else: don't sit out the old chord)
			m.id, m.name, m.key, m.chord, m.nextChord = id, name, key, turn, min(m.nextChord, m.t + 4)
		else m.near = 0 end
	end
end

-- The place that leads, which picks the chords.
local function leading(m)
	local best, w = nil, 0
	for _, name in ipairs(NAMES) do if m.weight[name] > w then best, w = name, m.weight[name] end end
	return best
end

-- A scale step to a frequency, up from the key's home note.
local function note(m, place, step)
	local s = place.scale
	local oct = floor(step / #s)
	return 55 * 2 ^ ((m.key + s[step - oct * #s + 1]) / 12 + oct)
end
-- The octave of f that is first at or over lo.
local function over(f, lo)
	while f < lo do f = f * 2 end
	while f >= lo * 2 do f = f / 2 end
	return f
end
-- A step of a score, which is written from the home note nearest over `from`.
local function written(m, place, step)
	local home = note(m, place, 0)
	return over(home, place.from) * note(m, place, step) / home
end

local function nextChord(m, place)
	local score = place.score
	m.chord = m.chord % #(score or place.chords) + 1
	local line = score and score[m.chord]
	local base = line and line.bass or place.chords[m.chord]
	local root = line and written(m, place, base) or over(note(m, place, base), place.from)
	-- (tones: for the lead and the drops, which may come after the place has changed)
	m.root, m.tones = root, {}
	local at = m.t
	for k = 1, PADS do
		local v, step = m.pads[k], (line or place.stack)[k]
		local f = step and (line and written(m, place, step) or root * note(m, place, base + step) / note(m, place, base))
		while f and not line and f > place.to do f = f / 2 end
		m.tones[#m.tones + 1] = f
		v.tone = k <= 2 and place.under or place.tone or "strings"
		v.next, v.want, v.rise = f or 0, f and 1 / (1 + 0.28 * (k - 1)) or 0, place.rise
		-- (one after another, so there's never a moment when the chord changes)
		v.wait = at
		at = at + place.rise * (0.15 + 0.3 * random(m))
	end
	m.began = m.t
	m.nextChord = m.t + place.change[1] + random(m) * (place.change[2] - place.change[1])
	-- (the phrase that goes with this chord, once the chord is there; left out now and then)
	m.phrase = line and line.say and (not m.phrased or random(m) < 0.9) and { at = m.t + place.rise * 0.9, k = 1, say = line.say, of = place } or nil
	m.phrased = m.phrased or line ~= nil
end

-- A struck note: the one that has died away furthest makes room.
local function strike(m, o)
	local slot, oldest = 1, -1
	for i = 1, 5 do
		local d = m.drops[i]
		if not d or d.age > oldest then slot, oldest = i, d and d.age or 1e9 end
	end
	if oldest > 1.5 then m.drops[slot] = o end
end

-- The theme: the phrase's next note when it is due, and the ones still sounding.
local SUNG = 4
local function theme(m, place, n, L, R, near, c)
	local ph, th, dt = m.phrase, place.theme, n / RATE
	if ph and ph.of == place and near > 0.35 and m.t >= ph.at then      -- (not over somebody else's chords, or a fight's)
		local step, beats = ph.say[ph.k], ph.say[ph.k + 1]
		if not step then m.phrase = nil
		else
			local f, long = written(m, place, step), beats * th.pace * (0.94 + 0.12 * random(m))
			local hard = th.level * near * near * (0.8 + 0.2 * random(m))
			if Tones.struck[th.tone] then strike(m, { tone = th.tone, f = f, age = 0, side = random(m) * 0.9 - 0.45, hard = hard, p = {}, e = {} })
			else
				for i = 1, SUNG do
					local o = m.theme[i]
					-- (a bow goes on to its next note without leaving the string)
					if o and th.tone == "bow" and o.tone == "bow" and o.env > 0.3 then o.f, o.left, o.since = f, long, 0 break end
					if not o or o.env <= 0 then
						m.theme[i] = { f = f, tone = th.tone, env = 0, left = long, hard = hard, rise = th.rise, a = 0, since = 0, bright = th.bright, beat = 2 ^ ((th.beat or 0) / 1200),
							p = random(m), q = random(m), o = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0 }
						break
					end
				end
			end
			ph.k, ph.at = ph.k + 2, ph.at + long
		end
	end
	for i = 1, SUNG do
		local o = m.theme[i]
		if o and (o.env > 0 or o.left > 0) then
			o.left, o.since = o.left - dt, o.since + dt
			o.env = toward(o.env, o.left > 0 and 1 or 0, dt / (o.left > 0 and o.rise or o.rise * 2.2))
			local a = o.env * o.env * (3 - 2 * o.env) * o.hard
			c.beat, c.bright, c.g, c.swell, c.shine = o.beat, o.bright, o.env, 0.7, 0
			Tones[o.tone](o, n, L, R, o.a, a, c)
			o.a = a
		end
	end
end

-- The run: steady, and it swells and sinks over the length of the chord, so
-- that it is never there from one moment to the next.
local function run(m, place, near)
	local r = place.run
	if not r or near < 0.35 or m.t < (m.runAt or 0) then return end
	m.runAt = max(m.t - 0.02, m.runAt or 0) + r.pace
	m.runStep = (m.runStep or 0) % #r.order + 1
	local through = (m.t - m.began) / (m.nextChord - m.began)
	local hard = sin(pi * max(0, min(1, through))) ^ 1.5
	if hard < 0.03 then return end
	local f = over(m.tones[min(#m.tones, r.order[m.runStep])], r.from)
	strike(m, { tone = r.tone, f = f, age = 0, side = 0.55 * sin(m.runStep * 2.4), hard = hard * r.level * near * near * (m.runStep == 1 and 1 or 0.72 + 0.16 * random(m)), p = {}, e = {} })
end

-- The blend of every place's numbers as things stand.
local mix = {}
local function blend(m)
	local total = 0
	for _, name in ipairs(NAMES) do total = total + m.weight[name] end
	total = total / (1 - min(0.999, m.fightNow))
	for _, key in ipairs(NUMBERS) do mix[key] = 0 end
	for _, name in ipairs(NAMES) do
		local w = name == "combat" and m.fightNow or m.weight[name] / total
		if w > 0 then
			local place = Places[name]
			for _, key in ipairs(NUMBERS) do mix[key] = mix[key] + (place[key] or USUAL[key] or 0) * w end
		end
	end
	return mix
end

local padL, padR, dropL, dropR, sendL, sendR, tailL, tailR
function Music.fill(m, L, R, n, gain)
	local dt = n / RATE
	m.t = m.t + dt
	m.fightNow = toward(m.fightNow, m.fight, (m.fight > m.fightNow and FIGHT_IN or FIGHT_OUT) * dt)
	m.nearNow = toward(m.nearNow, m.near, 0.12 * dt)
	for _, name in ipairs(NAMES) do
		m.weight[name] = toward(m.weight[name], name == m.name and 1 or 0, FADE * dt)
	end
	local lead = leading(m)
	-- how much of it shows: all of a fight, and as much of a place as you're near
	local near = m.nearNow + (1 - m.nearNow) * m.fightNow
	local goal = lead and near > 0.001 and (gain or 1) or 0
	m.level = m.level + (goal - m.level) * min(1, dt * 2)
	if not lead or m.level < 0.0005 then
		m.level = goal > 0 and m.level or 0
		if not m.tail.quiet then Tail.clear(m.tail) end      -- (or the last place is still hanging there)
		return
	end
	local place = Places[lead]
	if m.fightNow > 0.5 then place = Places.combat end
	if m.fightNow > 0.5 ~= (m.fighting or false) then m.fighting = m.fightNow > 0.5; m.nextChord = m.t end
	if m.t >= m.nextChord or not m.root then nextChord(m, place) end
	local x, level = blend(m), m.level
	if not padL then
		padL, padR, dropL, dropR = ffi.new("float[?]", 4096), ffi.new("float[?]", 4096), ffi.new("float[?]", 4096), ffi.new("float[?]", 4096)
		sendL, sendR, tailL, tailR = ffi.new("float[?]", 4096), ffi.new("float[?]", 4096), ffi.new("float[?]", 4096), ffi.new("float[?]", 4096)
	end
	ffi.fill(padL, n * 4); ffi.fill(padR, n * 4)

	local c = m.how
	c.t, c.hollow, c.bright, c.ring = m.t, x.hollow, x.bright, x.ring
	for k = 1, PADS do
		local v = m.pads[k]
		if v.wait and m.t >= v.wait then
			local now, other = v[v.now], v[3 - v.now]
			v.wait = nil
			if v.want == 0 then now.want = 0
			elseif abs(now.f - v.next) < 0.01 and now.tone == v.tone then now.want = v.want      -- (the same note again just stays)
			elseif other.a > 0.0001 then now.want = 0; v.wait = m.t + 0.3  -- (the one before is still going)
			else
				now.want = 0
				v.now = 3 - v.now
				-- (another instrument: nothing of the last one's is any use to it)
				if other.tone ~= v.tone then other.v, other.x1, other.x2, other.y1, other.y2 = nil, 0, 0, 0, 0 end
				other.f, other.g, other.want, other.tone = v.next, 0, v.want, v.tone
			end
		end
		v.w = v.w + dt
		-- its own swell; only what stands clear of the distance is heard
		local swell = 0.6 + 0.4 * x.sway * sin(v.w * TAU / (13 + 3.1 * k))
		local show = max(0, swell - (1 - near))
		for i = 1, 2 do
			local e = v[i]
			e.g = toward(e.g, e.want, dt / (v.rise or 5) * (e.want > e.g and 1 or 0.65))
			-- (squared, so it slips in and out with no edge to either end)
			local a = e.g * e.g * show
			if a > 0.0001 or e.a > 0.0001 then
				c.beat, c.g, c.swell = 2 ^ (x.beat / 1200 * (0.8 + 0.2 * k / PADS)), e.g, swell
				c.shine = x.shimmer * (0.5 + 0.5 * sin(v.w * TAU / (3.1 + 0.7 * k)))
				Tones[e.tone or "strings"](e, n, padL, padR, e.a, a, c)
				e.a = a
			else e.a = 0 end
		end
	end

	-- the drops: one to four notes of the chord, one after another, then a rest
	if place.drops and near > 0.35 and m.t >= m.dropAt then
		local d = place.drops
		m.dropLeft = (m.dropLeft or 1 + floor(random(m) * (d.most or 3))) - 1
		local f = over(m.tones[1 + floor(random(m) * #m.tones)], d.from)
		if random(m) < 0.3 then f = f * 2 end
		strike(m, { tone = d.tone, f = f, age = 0, side = random(m) * 1.2 - 0.6, hard = (0.5 + 0.5 * random(m)) * d.level * near * near, p = {}, e = {} })
		if m.dropLeft <= 0 then m.dropLeft = nil; m.dropAt = m.t + d.gap * (0.5 + random(m))
		else m.dropAt = m.t + (d.pace or 0.6) * (1 + floor(random(m) * 3)) end
	end
	ffi.fill(dropL, n * 4); ffi.fill(dropR, n * 4)
	theme(m, place, n, dropL, dropR, near, c)
	run(m, place, near)
	for i = 1, 5 do
		local o = m.drops[i]
		if o and o.age < 14 then Tones.drop(o, n, dropL, dropR); o.age = o.age + dt end
	end

	-- what of it goes into the tail: the theme most of all, which is furthest off
	local tail = x.tail
	if tail > 0.001 then
		for i = 0, n - 1 do
			sendL[i], sendR[i] = (padL[i] * x.pad * 0.3 + dropL[i] * 1.6) * tail, (padR[i] * x.pad * 0.3 + dropR[i] * 1.6) * tail
		end
		Tail.fill(m.tail, sendL, sendR, n, tailL, tailR)
	elseif not m.tail.quiet then Tail.clear(m.tail); ffi.fill(tailL, n * 4); ffi.fill(tailR, n * 4) end

	-- the low root: it only changes note while it's silent
	local low = m.low
	local lowGoal = over(m.root, 41)
	low.g = toward(low.g, abs(low.f - lowGoal) < 0.01 and 1 or 0, dt / 3)
	if low.g <= 0 then low.f = lowGoal end
	local ls, lp = low.f / RATE, low.p
	local lg, lgWas = low.g * low.g * x.low * 0.15 * near * near, low.was or 0
	local lgStep = (lg - lgWas) / n
	low.was = lg

	-- the lead: a long rest, then one note of the chord held and let go
	local ld = m.lead
	ld.rest = ld.rest - dt
	if x.lead > 0.01 and near > 0.5 and ld.rest <= 0 and ld.goal == 0 and ld.env < 0.01 then
		ld.f = over(m.tones[1 + floor(random(m) * #m.tones)], 330)
		ld.goal, ld.left = 1, 4 + random(m) * 3
	end
	if ld.goal == 1 then
		ld.left = ld.left - dt
		if ld.left <= 0 then ld.goal = 0; ld.rest = x.gap * (0.45 + 0.55 * random(m)) end
	end
	ld.env = toward(ld.env, ld.goal, dt / (ld.goal == 1 and 3 or 4.5))
	local ls1, ls2 = ld.f / RATE, ld.f * 1.003 / RATE
	local b1, b2, b3 = filter(min(2400, ld.f * 2), 0.7)
	local leadGain, leadWas = x.lead * ld.env * ld.env * 0.3 * near, ld.was or 0
	local leadStep = (leadGain - leadWas) / n
	ld.was = leadGain

	-- the pulse: one step of the tempo at a time, on the key's home note or
	-- the chord's, changed between steps
	local pu = m.pulse
	local stepLen = 60 / max(30, x.tempo)
	local accent = place.accent or Places.combat.accent
	local pulseGain = x.pulse * near
	local ps1, ps2 = pu.f / RATE, pu.f * 2.004 / RATE
	local hold = x.gate * stepLen
	local decay = exp(-1 / (RATE * max(0.02, stepLen * 0.35)))
	local attack = 1 - exp(-1 / (RATE * min(0.06, 0.006 + stepLen * 0.03)))
	local since, count = pu.at, pu.step
	local pe, pp, pq, p1, p2 = pu.env, pu.p, pu.q, pu.x1, pu.x2
	local g2 = tan(pi * min(0.45, (90 + 1100 * pe * pe * min(1, x.pulse * 3)) / RATE))
	local hp = g2 / (1 + g2)

	local c1, c2, c3, ck = filter(x.airAt, 0.9)
	local airGain = x.air * 0.16 * near
	local z1, z2 = m.z1, m.z2
	local eL, eR, ea, eb = m.echoL, m.echoR, m.eAt, m.eBt
	local dampL, dampR = m.eL, m.eR
	local r = m.rng
	local padGain = x.pad * 0.3
	local gateBy = min(1, x.pulse * 1.6)
	local l1, l2, lx1, lx2 = ld.p, ld.q, ld.x1, ld.x2

	for i = 0, n - 1 do
		r = bxor(r, lshift(r, 13)); r = bxor(r, rshift(r, 17)); r = bxor(r, lshift(r, 5))
		local noise = r * NOISE
		lp = lp + ls; if lp >= 1 then lp = lp - 1 end
		lgWas = lgWas + lgStep
		local sub = (sin(lp * TAU) + 0.25 * sin(2 * lp * TAU) + 0.08 * sin(3 * lp * TAU)) * lgWas
		local song = 0
		leadWas = leadWas + leadStep
		if leadWas > 0.00001 then
			l1 = l1 + ls1; if l1 >= 1 then l1 = l1 - 1 end
			l2 = l2 + ls2; if l2 >= 1 then l2 = l2 - 1 end
			local t3 = l1 + l2 - 1 - 0.5 * (blep(l1, ls1) + blep(l2, ls2)) - lx2
			local t1 = b1 * lx1 + b2 * t3
			local t2 = lx2 + b2 * lx1 + b3 * t3
			lx1, lx2 = 2 * t1 - lx1, 2 * t2 - lx2
			song = t2 * leadWas
		end
		local beat = 0
		if pulseGain > 0.002 then
			since = since + 1 / RATE
			if since >= stepLen then since = since - stepLen; count = count + 1 end
			local want = since < hold and accent[count % #accent + 1] or 0
			if want > pe then pe = pe + (want - pe) * attack else pe = pe * decay end
			pp = pp + ps1; if pp >= 1 then pp = pp - 1 end
			pq = pq + ps2; if pq >= 1 then pq = pq - 1 end
			local raw = (2 * pp - 1 - blep(pp, ps1)) + 0.5 * (2 * pq - 1 - blep(pq, ps2))
			p1 = p1 + (raw - p1) * hp
			p2 = p2 + (p1 - p2) * hp
			beat = p2 * pe * pulseGain * 0.85
		end
		local t3 = noise - z2
		local t1 = c1 * z1 + c2 * t3
		local t2 = z2 + c2 * z1 + c3 * t3
		z1, z2 = 2 * t1 - z1, 2 * t2 - z2
		local breath = ck * t1 * airGain * (1 - gateBy * (1 - pe))
		local pl, pr = padL[i] * padGain, padR[i] * padGain
		local fromL, fromR = eL[ea], eR[eb]
		dampL = fromL + (dampL - fromL) * 0.6
		dampR = fromR + (dampR - fromR) * 0.6
		local send = song + beat * 0.3
		local dl, dr = dropL[i], dropR[i]
		eL[ea] = send + pl * 0.5 + dl * 0.8 + dampR * 0.5 + 1e-18
		eR[eb] = send * 0.6 + pr * 0.5 + dr * 0.8 + dampL * 0.5 + 1e-18
		ea = ea + 1; if ea == ECHO_L then ea = 0 end
		eb = eb + 1; if eb == ECHO_R then eb = 0 end
		local centre = sub + song + beat
		L[i] = L[i] + (pl + dl + centre + breath + dampL * 0.5 + tailL[i]) * level
		R[i] = R[i] + (pr + dr + centre - breath * 0.8 + dampR * 0.5 + tailR[i]) * level
	end
	m.rng = r
	low.p = lp
	ld.p, ld.q, ld.x1, ld.x2 = l1, l2, lx1, lx2
	m.z1, m.z2, m.eAt, m.eBt, m.eL, m.eR = z1, z2, ea, eb, dampL, dampR
	if count ~= pu.step then pu.f = over(m.root, 41) end
	pu.at, pu.step, pu.env, pu.p, pu.q, pu.x1, pu.x2 = since, count, pe, pp, pq, p1, p2
end

return Music
