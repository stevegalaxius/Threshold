-- The audio thread (src/sound.lua starts it): runs the mixer and keeps a
-- few hundredths of a second of sound queued up ahead of what's playing, so
-- a slow frame in the game is never heard.
local inbox, outbox, recipes = ...
require("love.audio")
require("love.sound")
require("love.timer")
local ffi = require("ffi")
local Synth = require("src.sound.synth")
local Mixer = require("src.sound.mixer")

local CHUNK, QUEUED = Mixer.BLOCK * 4, 5   -- 5 x 11.6 ms
local mixer = Mixer.new(recipes)
mixer.music = require("src.sound.music").new(os.time())     -- (so no two sessions play the same)
local source = love.audio.newQueueableSource(Synth.RATE, 16, 2, QUEUED)
local data = love.sound.newSoundData(CHUNK, Synth.RATE, 16, 2)
local samples = ffi.cast("int16_t*", data:getFFIPointer())
local report = { gaps = 0, busy = 0, time = 0 }
local started

local function fill()
	while source:getFreeBufferCount() > 0 do
		for i = 0, 3 do mixer:block(samples, i * Mixer.BLOCK) end
		source:queue(data)
		report.time = report.time + CHUNK / Synth.RATE
	end
	if not source:isPlaying() then
		if started then report.gaps = report.gaps + 1 end
		started = true
		source:play()
	end
end

while true do
	local t = love.timer.getTime()
	local m = inbox:pop()
	while m do
		if m == "quit" then source:stop() return end
		mixer:receive(m)
		m = inbox:pop()
	end
	fill()
	local rendering = mixer:prepare()
	report.busy = report.busy + love.timer.getTime() - t
	if report.time >= 1 then
		-- for the F1 panel and the tests: how hard it's working
		outbox:clear()
		outbox:push({ load = report.busy / report.time, gaps = report.gaps, voices = #mixer.order, shots = #mixer.shots,
			mb = mixer.bytes / 1048576, waiting = #mixer.wanted, peak = mixer.limit })
		report.busy, report.time = 0, 0
	end
	if not rendering then love.timer.sleep(0.003) end
end
