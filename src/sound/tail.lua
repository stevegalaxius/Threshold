--[[
	The space a place's music hangs in (`tail` in data/music.lua): a long, dark,
	even reverb, where one chord is still going as the next comes in. Only music
	goes through it. A shot or a knock put through a reverb takes on its notes
	(docs/sound.md); held chords have plenty of their own.

	  Tail.new()
	  Tail.fill(t, L, R, n, outL, outR)   n samples of L and R in, the tail alone out
	  Tail.clear(t)
]]
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local sin, floor, exp, pi = math.sin, math.floor, math.exp, math.pi
local RATE = Synth.RATE
local Tail = {}

-- Seconds it takes to die away by 60 dB, and what of it is left of the top
-- and the bottom: the treble goes first, as it does in any big place, and the
-- lows are kept out so that they don't pile up.
local LONG, TOP, BOTTOM = 6.5, 2600, 130
-- Lengths with no common measure, so that no note of its own stands out.
local LINES = { 4127, 4799, 5471, 6263, 7013, 7919, 8623, 9463 }
local SPREAD = { 241, 557, 1049, 1733 }      -- (blurs what comes in, first)
local SIZE = 16384

function Tail.new()
	local t = { at = 0, t = 0, low = ffi.new("double[8]"), inL = 0, inR = 0, line = {}, blur = {} }
	for i = 1, 8 do t.line[i] = ffi.new("float[?]", SIZE) end
	for i = 1, 8 do t.blur[i] = ffi.new("float[?]", SIZE / 8) end
	return t
end
function Tail.clear(t)
	for i = 1, 8 do ffi.fill(t.line[i], SIZE * 4); ffi.fill(t.blur[i], SIZE / 8 * 4); t.low[i - 1] = 0 end
	t.inL, t.inR, t.quiet = 0, 0, true
end

local wet = ffi.new("double[8]")
local back, ago, step = ffi.new("double[8]"), ffi.new("double[8]"), ffi.new("double[8]")
local lines, blurs = ffi.new("float*[8]"), ffi.new("float*[8]")
local spread = ffi.new("int[4]", SPREAD)
for i = 1, 8 do back[i - 1] = 10 ^ (-3 * LINES[i] / RATE / LONG) end
local band = require("bit").band
local damp, cut = 1 - exp(-2 * pi * TOP / RATE), 1 - exp(-2 * pi * BOTTOM / RATE)

function Tail.fill(t, L, R, n, outL, outR)
	t.quiet = false
	local was = t.t
	t.t = was + n / RATE
	for i = 0, 7 do
		lines[i], blurs[i] = t.line[i + 1], t.blur[i + 1]
		-- (each line's length breathes by a few samples, far too little and too slow
		-- to hear as pitch: it keeps any one note from ringing on)
		local w, p = 2 * pi * (0.11 + 0.037 * i), i * 1.7
		ago[i] = LINES[i + 1] + 9 * sin(was * w + p)
		step[i] = (LINES[i + 1] + 9 * sin(t.t * w + p) - ago[i]) / n
	end
	local at, low, inL, inR = t.at, t.low, t.inL, t.inR
	for k = 0, n - 1 do
		local l, r = L[k] + 1e-18, R[k] + 1e-18
		inL, inR = inL + (l - inL) * cut, inR + (r - inR) * cut
		l, r = l - inL, r - inR
		for b = 0, 3 do
			local d, from, to = blurs[b], band(at - spread[b], 2047), band(at, 2047)
			local y = d[from] - 0.6 * l
			d[to] = l + 0.6 * y; l = y
			d, from = blurs[b + 4], band(at - spread[b] - 29 - 6 * b, 2047)
			y = d[from] - 0.6 * r
			d[to] = r + 0.6 * y; r = y
		end
		local sum = 0
		for i = 0, 7 do
			local a = ago[i]; ago[i] = a + step[i]
			local whole = floor(a)
			local part, line = a - whole, lines[i]
			local x = line[band(at - whole, 16383)]
			x = x + (line[band(at - whole - 1, 16383)] - x) * part
			low[i] = low[i] + (x - low[i]) * damp
			x = low[i] * back[i]
			wet[i] = x; sum = sum + x
		end
		sum = sum * 0.25
		for i = 0, 7 do lines[i][band(at, 16383)] = wet[i] - sum + (i % 2 == 0 and l or r) * 0.35 end
		outL[k] = wet[0] - wet[2] + wet[4] - wet[6]
		outR[k] = wet[1] - wet[3] + wet[5] - wet[7]
		at = at + 1
	end
	t.at, t.inL, t.inR = band(at, 0x3fffffff), inL, inR
end

return Tail
