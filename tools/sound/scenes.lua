--[[
	Steady sounds and mixtures for tools/sound/render.lua: each is played
	through the game's mixer with the messages the game would send.
	frame(t, dt) returns one message.
]]
local function between(t, a, b) return t >= a and t < b end
local function ramp(t, a, b) return math.max(0, math.min(1, (t - a) / (b - a))) end

-- id, kind, scale, char, gain, pan, cutoff, echo, bend, p1, p2, p3
local function voice(list, ...) for i = 1, 12 do list[#list + 1] = (select(i, ...)) end end
local function shot(list, id, scale, gain, pan, cutoff, echo) for _, x in ipairs({ id, scale, gain, pan or 0, cutoff or 18000, echo or 0.15, 1 }) do list[#list + 1] = x end end

-- Idle, throttle up, afterburner, off, then the maneuvering jets.
local function engine(name, scale, char, spool)
	local thr = 0
	return { name = name, length = 11, frame = function(t, dt)
		local want = between(t, 1, 7.5) and 1 or 0
		thr = thr + math.max(-2 * dt / spool, math.min(dt / spool, want - thr))
		local jets = (between(t, 8.6, 8.9) or between(t, 9.1, 9.3) or between(t, 9.5, 10.2)) and 1 or 0
		local v = {}
		voice(v, "me", "engine", scale, char, 0.5, 0, 18000, 0.08, 1, thr, between(t, 4, 7.5) and 1 or 0, jets)
		return { voices = v }
	end }
end

local function every(state, key, t, period)
	if t >= (state[key] or 0) then state[key] = t + period; return true end
end

local fight = {}
return {
	engine("engine_light", 0.75, 0.8, 0.15),
	engine("engine_medium", 1.5, 0.35, 0.35),
	engine("engine_heavy", 3.4, 0.1, 1.1),
	{ name = "drill", length = 7, frame = function(t)
		local v = {}
		voice(v, "d", "drill", 1, 0.5, 0.6, 0, 18000, 0.12, 1, ramp(t, 0.3, 0.8) - ramp(t, 6, 6.4), between(t, 1.8, 3.4) and 1 or between(t, 4, 5.8) and 1 or 0, 0)
		return { voices = v }
	end },
	{ name = "beam_laser", length = 5, frame = function(t)
		local v = {}
		if between(t, 0.4, 2) or between(t, 2.6, 4.4) then
			voice(v, "b", "beam", 1, 0.4, 0.55, 0, 18000, 0.12, 1, 1, (between(t, 1.1, 2) or between(t, 3.2, 4.4)) and 1 or 0, 0)
		end
		return { voices = v }
	end },
	{ name = "tractor_beam", length = 6, frame = function(t)
		local v = {}
		if between(t, 0.4, 5.2) then voice(v, "t", "tractor", 1, 0.5, 0.5, 0, 18000, 0.25, 1, 1, between(t, 2.4, 5.2) and 1 or 0, 0) end
		return { voices = v }
	end },
	{ name = "clouds", length = 9, frame = function(t)
		local v = {}
		voice(v, "w", "wind", 1, 0.5, 0.7, 0, 18000, 0.1, 1, 0.15 + 0.85 * ramp(t, 1, 5) - 0.6 * ramp(t, 6.5, 8.5), 0.15, 0)
		return { voices = v }
	end },
	{ name = "lane", length = 7, frame = function(t)
		local v, s = {}, {}
		voice(v, "w", "wind", 1, 0.5, 0.7, 0, 18000, 0.2, 1, ramp(t, 0.6, 1.6) - 0.9 * ramp(t, 5.4, 6.2), 0.9, 0)
		if every(fight, "launch", t, 99) then shot(s, "launch", 1.4, 0.9) end
		return { voices = v, shots = s }
	end },
	{ name = "station_docked", length = 12, frame = function()
		local v = {}
		voice(v, "s", "station", 1, 0.4, 0.6, 0, 18000, 0.3, 1, 1, 0, 0)
		return { voices = v, room = 1 }
	end },
	{ name = "open_space", length = 30, frame = function()
		local v = {}
		voice(v, "s", "space", 1, 0.4, 0.8, 0, 18000, 0.5, 1, 1, 0, 0)
		return { voices = v }
	end },
	-- You in a medium ship with an autocannon and missiles, two others, one
	-- of which doesn't make it.
	{ name = "fight", length = 16, frame = function(t)
		local v, s = {}, {}
		voice(v, "space", "space", 1, 0.4, 0.5, 0, 18000, 0.5, 1, 1, 0, 0)
		voice(v, "me", "engine", 1.2, 0.5, 0.42, 0, 18000, 0.08, 1, 0.5 + 0.5 * math.abs(math.sin(t * 0.7)), between(t, 3, 5) and 1 or 0, math.sin(t * 2.3) > 0.5 and 1 or 0)
		local pan = math.sin(t * 0.8)
		if t < 11.2 then
			voice(v, "them", "engine", 0.9, 0.9, 0.3, pan, 3500, 0.2, 1 - 0.12 * math.cos(t * 0.8), 1, 0, 0)
			if between(t % 3, 0.5, 1.6) and every(fight, "theirs", t, 0.34) then shot(s, "fire_pulse", 0.8, 0.3, pan, 4200, 0.25); if t % 0.7 < 0.35 then shot(s, "hit_burn", 1, 0.5) end end
		end
		if (between(t, 1, 3) or between(t, 5, 6.6) or between(t, 9, 11.1)) and every(fight, "mine", t, 0.25) then
			shot(s, "fire_gun", 1, 0.55)
			if t % 0.75 < 0.5 then shot(s, "hit_metal", 1.1, 0.25, pan, 3500, 0.25) end
		end
		if between(t, 7, 8.2) and every(fight, "rack", t, 0.4) then shot(s, "fire_missile", 1, 0.55) end
		if between(t, 8.3, 9.6) and every(fight, "boom", t, 0.41) then shot(s, "explosion", 0.8, 0.5, pan, 3800, 0.35) end
		if t > 11.2 and every(fight, "death", t, 99) then shot(s, "ship_death", 1.2, 0.85, pan * 0.7, 6000, 0.4) end
		if t > 14 and every(fight, "loot", t, 0.5) then shot(s, "pickup", 1, 0.7) end
		return { voices = v, shots = s }
	end },
}
