--[[
	Work on the sounds without starting the game. From the repo root:

	  luajit tools/sound/render.lua bench          what rendering and mixing cost
	  luajit tools/sound/render.lua <folder>       every recipe to <folder>/<id>.wav
	  luajit tools/sound/render.lua <folder> <id> [scale]

	The scenes (tools/sound/scenes.lua) are steady sounds and mixtures played
	through the game's own mixer: <folder> scenes.
]]
package.path = "./?.lua;" .. package.path
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Mixer = require("src.sound.mixer")

local recipes, order = {}, {}
_G.sound = function(r) recipes[r.id] = r; order[#order + 1] = r.id end
dofile("data/sounds.lua")
_G.sound = nil

local function wav(path, samples, frames, channels)
	local bytes = frames * channels * 2
	local function u32(n) return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256) end
	local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
	local f = assert(io.open(path, "wb"))
	f:write("RIFF", u32(36 + bytes), "WAVEfmt ", u32(16), u16(1), u16(channels), u32(Synth.RATE), u32(Synth.RATE * channels * 2), u16(channels * 2), u16(16), "data", u32(bytes))
	f:write(ffi.string(samples, bytes))
	f:close()
end

-- Played through the mixer, so it's what you'd hear from your own ship.
local function shot(folder, id, scale)
	local t = os.clock()
	local _, n = Synth.render(recipes[id], scale, 1)
	local took = (os.clock() - t) * 1000
	local mixer = Mixer.new(recipes)
	mixer:receive({ volume = 1, shots = { id, scale, 0.85, 0, 20000, 0.12, 1, 0 } })
	mixer.vol = 1
	local blocks = math.ceil((n / Synth.RATE + 0.25) * Synth.RATE / Mixer.BLOCK)
	local out, peak = ffi.new("int16_t[?]", blocks * Mixer.BLOCK * 2), 0
	for b = 0, blocks - 1 do mixer:block(out, b * Mixer.BLOCK) end
	for i = 0, blocks * Mixer.BLOCK * 2 - 1 do peak = math.max(peak, math.abs(out[i]) / 32767) end
	wav(("%s/%s%s.wav"):format(folder, id, scale ~= 1 and "_x" .. scale or ""), out, blocks * Mixer.BLOCK, 2)
	print(("%-16s x%-4g %.2f s  peak %.2f  rendered in %.1f ms"):format(id, scale, n / Synth.RATE, peak, took))
end

local function scene(folder, name, s)
	local mixer = Mixer.new(recipes)
	local blocks = math.floor(s.length * Synth.RATE / Mixer.BLOCK)
	local out = ffi.new("int16_t[?]", blocks * Mixer.BLOCK * 2)
	local nextFrame, frame = 0, 1 / 60
	for b = 0, blocks - 1 do
		local t = b * Mixer.BLOCK / Synth.RATE
		if t >= nextFrame then mixer:receive(s.frame(nextFrame, frame)); nextFrame = nextFrame + frame end
		mixer:block(out, b * Mixer.BLOCK)
	end
	wav(("%s/%s.wav"):format(folder, name), out, blocks * Mixer.BLOCK, 2)
	print(("%-16s %.1f s"):format(name, s.length))
end

local function bench()
	local total, count, t = 0, 0, os.clock()
	for _, id in ipairs(order) do
		for take = 1, recipes[id].takes or 3 do local _, n = Synth.render(recipes[id], 1, take); total = total + n; count = count + 1 end
	end
	print(("every one-off sound: %d takes, %.1f s of audio, %.1f MB, rendered in %.0f ms"):format(count, total / Synth.RATE, total * 4 / 1e6, (os.clock() - t) * 1000))
	local out = ffi.new("int16_t[?]", Mixer.BLOCK * 2)
	local function run(label, voices, shots)
		local mixer = Mixer.new(recipes)
		mixer:receive({ voices = voices, shots = {} })
		local seconds = 20
		local blocks = math.floor(seconds * Synth.RATE / Mixer.BLOCK)
		for _ = 1, 400 do mixer:block(out, 0) end
		local t0, worst = os.clock(), 0
		for b = 1, blocks do
			if shots and b % 8 == 0 then mixer:receive({ shots = { "explosion", 1, 0.4, -0.5, 9000, 0.4, 1, 0.5, "fire_gun", 1, 0.4, 0.3, 9000, 0.4, 1, 0.5 } }) end
			local a = os.clock()
			mixer:block(out, 0)
			worst = math.max(worst, os.clock() - a)
		end
		local took = os.clock() - t0
		print(("%-44s %5.2f%% of one core  (worst block %.2f ms of %.2f)"):format(label, took / seconds * 100, worst * 1000, Mixer.BLOCK / Synth.RATE * 1000))
	end
	local function many(kind, n)
		local v = {}
		for i = 1, n do for _, x in ipairs({ kind .. i, kind, 1, i / n, 0.3, i / n - 0.5, 9000, 0.2, 1, 1, 0.5, 0.5, 0.4 }) do v[#v + 1] = x end end
		return v
	end
	run("silence (the echo and limiter alone)", {})
	for _, kind in ipairs({ "engine", "beam", "drill", "tractor", "tow", "scan", "missile", "wind", "station", "deep", "hall", "motor", "racks", "vents", "strain", "ice", "grit", "crowd", "passing", "muzak" }) do run("8 x " .. kind, many(kind, 8)) end
	run("40 one-off sounds at once", {}, true)
	local busy = many("engine", 12)
	for _, k in ipairs({ { "beam", 4 }, { "drill", 2 }, { "missile", 6 }, { "station", 1 }, { "deep", 1 }, { "wind", 1 }, { "tractor", 1 } }) do
		for _, x in ipairs(many(k[1], k[2])) do busy[#busy + 1] = x end
	end
	run("a full fight: 28 steady + 40 one-off sounds", busy, true)
end

local folder, id, scale = arg[1], arg[2], tonumber(arg[3])
if folder == "bench" then bench()
elseif not folder then print("luajit tools/sound/render.lua bench | <folder> [id [scale] | scenes]")
elseif id == "scenes" then
	for _, s in ipairs(dofile("tools/sound/scenes.lua")) do scene(folder, s.name, s) end
elseif id then shot(folder, id, scale or 1)
else for _, i in ipairs(order) do shot(folder, i, 1) end end
