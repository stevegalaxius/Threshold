--[[
	Crash net (B-132): one bad entity or subsystem shouldn't end a session.
	In play, Game:step runs each ship's update and a few whole-world updates
	through Net.run; an error there is logged with the entity, its map and
	the stack, and the ship is taken out of the step (marked dead, so the
	usual reaping clears it). Tests, soaks and probes turn T.crashNet off in
	main.lua so the same error still fails them hard.
]]
local T = require("src.tuning")

local Net = { log = {}, seen = {} }
local MAX_LOG = 50

local function describe(e)
	if type(e) ~= "table" then return tostring(e) end
	local hull = e.def and (e.def.id or e.def.name) or e.hull and e.hull.id
	return string.format("%s %s%s", tostring(e.kind or "?"), tostring(e.id or e.npcId or "?"),
		hull and (" (" .. tostring(hull) .. ")") or "")
end

-- Keep the first copy of each distinct error; a subsystem that fails every
-- step would otherwise flood the log.
local function record(game, where, e, err, trace)
	local key = where .. "|" .. tostring(err)
	local hit = Net.seen[key]
	if hit then hit.count = hit.count + 1; return end
	hit = { where = where, who = e and describe(e), map = game and game.fieldId,
		clock = game and game.universe and game.universe.clock, err = tostring(err), trace = trace, count = 1 }
	Net.seen[key] = hit
	if #Net.log < MAX_LOG then Net.log[#Net.log + 1] = hit end
	print(string.format("[crash net] %s%s on map %s: %s\n%s", where, hit.who and (" / " .. hit.who) or "",
		tostring(hit.map), hit.err, trace or ""))
	pcall(function()
		love.filesystem.append("crash_net.log", string.format("%s | %s | %s | %s\n%s\n\n",
			os.date("%Y-%m-%d %H:%M:%S"), where, tostring(hit.who), hit.err, trace or ""))
	end)
end

-- Run fn(...) under the net. With the net off this is a plain call, so tests
-- see the original error and stack. e, when given, is the entity at fault:
-- it is dropped from the step unless it is the player.
function Net.run(game, where, e, fn, ...)
	if not T.crashNet then return fn(...) end
	local ok, err = xpcall(fn, debug.traceback, ...)
	if ok then return end
	local msg, trace = tostring(err):match("^(.-)\n(.*)$")
	record(game, where, e, msg or err, trace)
	if e and e ~= (game and game.player) then e.dead = true; e.crashed = true end
end

-- Every distinct error caught this session, one line each (also kept in
-- crash_net.log in the save folder).
function Net.report()
	local out = {}
	for _, h in ipairs(Net.log) do
		out[#out + 1] = string.format("%s x%d %s: %s", h.where, h.count, tostring(h.who), h.err)
	end
	return out
end

return Net
