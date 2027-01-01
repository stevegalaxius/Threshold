--[[
	Puts together what there is to hear round you (data/ambience.lua): which
	steady layers, how loud, and when the next door slams. No LÖVE calls and
	no game state, so tools/sound can play it too.

	  Around.layers(where)            -> { texture = level, ... }, a fresh table
	  Around.events(where, now, play) calls play(id, scale, gain, pan, far, rate)
	                                  for whatever goes off now

	where: { role, people } at a station, { home } out in a system's space, or
	{ whale = true }. key: a name for it, so each has its own clock.
]]
local Synth = require("src.sound.synth")
local Babble = require("src.sound.babble")
local Data = require("data.ambience")

local Around = {}
local seed = 4711

-- (its own dice: LÖVE's are the simulation's)
local function random()
	seed = Synth.nextRandom(seed)
	return (seed % 1000003) / 1000003
end
function Around.seed(s) seed = Synth.seedState(s) end

local function place(where)
	if where.whale then return Data.whale end
	if where.role then return Data.stations[where.role] or Data.stations.trade end
	return Data.space[Data.like[where.home] or where.home] or Data.space.open
end

function Around.layers(where)
	local out = {}
	for id, level in pairs(place(where).layers) do out[id] = level end
	for id, level in pairs(where.role and Data.people[where.people] or {}) do out[id] = (out[id] or 0) + level end
	return out
end

-- When each thing next happens, by place, forgotten once you've been gone a
-- while; and the line being read out, if one is.
local clocks, line = {}, nil
function Around.events(where, now, play)
	local c = clocks[where.key]
	if not c or now - c.at > 20 then c = {}; clocks[where.key] = c end
	c.at = now
	for i, e in ipairs(place(where).events or {}) do
		local wait = e.every[1] + (e.every[2] - e.every[1]) * random()
		-- (the first comes a little sooner)
		if not c[i] then c[i] = now + wait * random()
		elseif now >= c[i] then
			c[i] = now + wait
			local pan = random() * 1.4 - 0.7
			if e[1] == "talk" then
				if not line then line = { said = Babble.line(Data.talk[1 + math.floor(random() * #Data.talk)], where.key), i = 1, from = now, pan = pan, gain = e.gain, far = e.far } end
			else
				play(e[1], e.scale[1] + (e.scale[2] - e.scale[1]) * random(), e.gain * (0.6 + 0.4 * random()), pan, e.far, 1)
			end
		end
	end
	while line and now >= line.from + line.said[line.i] do
		local s, i = line.said, line.i
		if now < line.from + 20 then play(s[i + 1], 1, s[i + 3] * line.gain, line.pan, line.far, s[i + 2]) end
		line.i = i + Babble.STEP
		if line.i > #s then line = nil end
	end
end

return Around
