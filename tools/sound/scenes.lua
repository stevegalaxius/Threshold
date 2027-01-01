--[[
	Steady sounds and mixtures for tools/sound/render.lua: each is played
	through the game's mixer with the messages the game would send.
	frame(t, dt) returns one message.
]]
local function between(t, a, b) return t >= a and t < b end
local function ramp(t, a, b) return math.max(0, math.min(1, (t - a) / (b - a))) end

-- id, kind, scale, char, gain, pan, cutoff, echo, bend, p1, p2, p3, far
local function voice(list, ...) for i = 1, 13 do list[#list + 1] = (select(i, ...)) or 0 end end
local function shot(list, id, scale, gain, pan, cutoff, echo) for _, x in ipairs({ id, scale, gain, pan or 0, cutoff or 18000, echo or 0.12, 1, 0 }) do list[#list + 1] = x end end

-- Somewhere on the map: x across and y down in half screens from you. The
-- same sums as heard() in src/sound.lua.
local function place(x, y, reach)
	local d = math.sqrt(x * x + y * y)
	local pan, behind = x / math.sqrt(d * d + 0.09), math.max(0, y / math.sqrt(d * d + 0.09))
	d = d / (reach or 1)
	local far = d / (d + 0.9)
	return math.max(0, 1 - d * d / 16) / (1 + 1.7 * d * d), pan, (400 + 17600 * math.exp(-1.2 * d)) * (1 - 0.45 * behind), 0.1 + 0.6 * far, far
end
local function at(list, id, scale, gain, x, y, reach)
	local g, pan, cutoff, echo, far = place(x, y, reach)
	for _, v in ipairs({ id, scale, g * gain, pan, cutoff, echo, 1, far }) do list[#list + 1] = v end
end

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
	-- a crate taken in tow, pulled along, let go
	{ name = "tow", length = 8.5, frame = function(t)
		local v, pull = {}, 0.9 * (ramp(t, 2.5, 3.6) - ramp(t, 4.9, 5.8))
		voice(v, "me", "engine", 0.75, 0.6, 0.39, 0, 18000, 0.08, 1, ramp(t, 2.3, 2.7) - ramp(t, 5, 5.3), 0, 0)
		for ear = -1, 1, 2 do if between(t, 0.6, 6.6) then voice(v, "tow" .. ear, "tow", 1, 0.5 + 0.4 * ear, 0.4, 0.55 * ear, 20000, 0.3, 1, 1, pull, 0) end end
		return { voices = v }
	end },
	{ name = "scan", length = 7.5, frame = function(t)
		local v, turn = {}, (t - 0.3) / 1.5 * math.pi
		local at = 0.5 - 0.5 * math.cos(turn)
		if between(t, 0.3, 6.3) then
			for ear = -1, 1, 2 do voice(v, "scan" .. ear, "scan", 1, 0.5 + 0.4 * ear, 0.2, 0.55 * ear, 20000, 0.3, 1, 1, 0, 0) end
			voice(v, "sweep", "sweep", 1, 0.5, 0.34, (at - 0.5) * 1.3, 20000, 0.22, 1, 1, at, math.abs(math.sin(turn)))
		end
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
	-- The same three sounds beside you, off to the right, and far behind to
	-- the left.
	{ name = "places", length = 11.5, frame = function(t)
		local s = {}
		for i, p in ipairs({ { 0, 0.05 }, { 1.1, -0.2 }, { -1.6, 1.5 } }) do
			local t0 = 0.2 + (i - 1) * 3.6
			for k = 0, 2 do if t >= t0 + k * 0.22 and every(fight, "pg" .. i .. k, t, 99) then at(s, "fire_gun", 1, 0.8, p[1], p[2], 1.25) end end
			if t >= t0 + 0.9 and every(fight, "ph" .. i, t, 99) then at(s, "hit_metal", 1.1, 0.7, p[1], p[2]) end
			if t >= t0 + 1.5 and every(fight, "pe" .. i, t, 99) then at(s, "explosion", 1, 0.8, p[1], p[2], 1.8) end
		end
		return { shots = s }
	end },
	-- You in a medium ship with an autocannon and missiles, one circling
	-- you, two more trading shots a long way off, and one that doesn't make it.
	{ name = "fight", length = 18, frame = function(t)
		local v, s = {}, {}
		voice(v, "space", "space", 1, 0.4, 0.5, 0, 18000, 0.5, 1, 1, 0, 0)
		voice(v, "me", "engine", 1.2, 0.5, 0.42, 0, 18000, 0.08, 1, 0.5 + 0.5 * math.abs(math.sin(t * 0.7)), between(t, 3, 5) and 1 or 0, math.sin(t * 2.3) > 0.5 and 1 or 0)
		local x, y = 0.95 * math.sin(t * 0.8), 0.7 * math.cos(t * 0.8)
		if t < 11.2 then
			local g, pan, cutoff, _, far = place(x, y)
			voice(v, "them", "engine", 0.9, 0.9, 0.4 * g, pan, cutoff, 0.12 + 0.2 * far, 1 - 0.12 * math.cos(t * 0.8), 1, 0, 0, far)
			if between(t % 3, 0.5, 1.6) and every(fight, "theirs", t, 0.34) then at(s, "fire_pulse", 0.8, 0.6, x, y, 1.2); if t % 0.7 < 0.35 then shot(s, "hit_burn", 1, 0.6, pan * 0.5) end end
		end
		if between(t % 4, 0.4, 1.8) and every(fight, "away1", t, 0.29) then at(s, "fire_gun", 1.4, 0.7, -1.7, -0.9, 1.35) end
		if between(t % 5, 2.4, 3.2) and every(fight, "away2", t, 0.8) then at(s, "fire_artillery", 1.2, 0.8, 1.9, 0.8, 1.3) end
		if between(t % 5, 3, 3.6) and every(fight, "away3", t, 0.9) then at(s, "explosion", 0.7, 0.8, -1.6, -0.8, 1.6) end
		if (between(t, 1, 3) or between(t, 5, 6.6) or between(t, 9, 11.1)) and every(fight, "mine", t, 0.25) then
			shot(s, "fire_gun", 1, 0.75, t % 0.5 < 0.25 and -0.16 or 0.16)
			if t % 0.75 < 0.5 then at(s, "hit_metal", 1.1, 0.5, x, y) end
		end
		if between(t, 7, 8.2) and every(fight, "rack", t, 0.4) then shot(s, "fire_missile", 1, 0.7, t % 0.8 < 0.4 and -0.2 or 0.2) end
		if between(t, 8.3, 9.6) and every(fight, "boom", t, 0.41) then at(s, "explosion", 0.8, 0.75, x, y, 1.6) end
		if t > 11.2 and every(fight, "death", t, 99) then at(s, "ship_death", 1.2, 0.9, x, y, 2.2) end
		if t > 16 and every(fight, "loot", t, 0.6) then shot(s, "pickup_medium", 1, 0.9, 0, 20000, 0) end
		return { voices = v, shots = s }
	end },
}
