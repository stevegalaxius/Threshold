--[[
	Puts together what there is to hear round you (data/ambience.lua): which
	steady layers, how loud, and when the next door slams. No LÖVE calls and
	no game state, so tools/sound can play it too.

	  Around.layers(where)            -> { texture = level, ... }, a fresh table
	  Around.events(where, now, play) calls play(id, scale, gain, pan, far, rate)
	                                  for whatever goes off now

	where: { role, people } at a station, or { home } out in a system's space.
	key: a name for it, so each has its own clock.
]]
local Synth = require("src.sound.synth")
local Babble = require("src.sound.babble")
local Data = require("data.ambience")

local Around = {}
local max, min = math.max, math.min
local seed = 4711

-- (its own dice: LÖVE's are the simulation's)
local function random()
	seed = Synth.nextRandom(seed)
	return (seed % 1000003) / 1000003
end
function Around.seed(s) seed = Synth.seedState(s) end

local function place(where)
	if where.role then return Data.stations[where.role] or Data.stations.trade end
	return Data.space[Data.like[where.home] or where.home] or Data.space.open
end

function Around.layers(where)
	local out = {}
	for id, level in pairs(place(where).layers) do out[id] = level end
	for id, level in pairs(where.role and Data.people[where.people] or {}) do out[id] = (out[id] or 0) + level end
	return out
end

-- How loud and how big a station's hum is.
function Around.hum(where)
	local h = place(where).hum
	return h and h[1] or 1, h and h[2] or 1
end

-- When each thing next happens, by place, forgotten once you've been gone a
-- while; and the line being read out, if one is.
-- where.going: how fast your ship is, 0..1.
local clocks, line = {}, nil
local function events(where)
	local own = place(where).events or {}
	if where.role then return own end
	local all = {}
	for _, e in ipairs(own) do all[#all + 1] = e end
	for _, e in ipairs(Data.ship) do all[#all + 1] = e end
	return all
end
function Around.events(where, now, play)
	local c = clocks[where.key]
	if not c or now - c.at > 20 then c = {}; clocks[where.key] = c end
	local hurry = (now - (c.at or now)) * 3 * (where.going or 0)
	c.at = now
	for i, e in ipairs(events(where)) do
		if e.move and c[i] then c[i] = c[i] - hurry end
		local wait = e.every[1] + (e.every[2] - e.every[1]) * random()
		-- (the first comes a little sooner)
		if not c[i] then c[i] = now + wait * (0.3 + 0.7 * random())
		elseif now >= c[i] then
			c[i] = now + wait
			local pan = random() * 1.4 - 0.7
			if e[1] == "talk" or e[1] == "chat" then
				if not line then
					local lines = Data[e[1]]
					lines = lines[1 + math.floor(random() * #lines)]
					-- (the speakers always have the same voice; people passing have any)
					local said, t = {}, 0
					for n, words in ipairs(type(lines) == "table" and lines or { lines }) do
						local out, took = Babble.line(words, e[1] == "talk" and where.key or where.key .. n % 2 .. math.floor(now))
						for k = 1, #out, Babble.STEP do
							said[#said + 1], said[#said + 2], said[#said + 3], said[#said + 4] = t + out[k], out[k + 1], out[k + 2], out[k + 3]
						end
						t = t + took + 0.3
					end
					if #said > 0 then line = { said = said, i = 1, from = now, pan = pan, gain = e.gain, far = e.far } end
				end
			elseif e.run then
				local at = now
				for _ = 1, e.run[1] + math.floor((e.run[2] - e.run[1] + 1) * random()) do
					c.due = c.due or {}
					c.due[#c.due + 1] = { at, e[1], e.scale[1] + (e.scale[2] - e.scale[1]) * random(), e.gain * (0.35 + 0.65 * random()), pan, e.far }
					at, pan = at + 0.12 + 0.5 * random(), max(-0.9, min(0.9, pan + 0.3 * random() - 0.15))
				end
			else
				play(e[1], e.scale[1] + (e.scale[2] - e.scale[1]) * random(), e.gain * (0.6 + 0.4 * random()), pan, e.far, 1)
			end
		end
	end
	for i = c.due and #c.due or 0, 1, -1 do
		local d = c.due[i]
		if now >= d[1] then table.remove(c.due, i); play(d[2], d[3], d[4], d[5], d[6], 1) end
	end
	while line and now >= line.from + line.said[line.i] do
		local s, i = line.said, line.i
		if now < line.from + 20 then play(s[i + 1], 1, s[i + 3] * line.gain, line.pan, line.far, s[i + 2]) end
		line.i = i + Babble.STEP
		if line.i > #s then line = nil end
	end
end

return Around
