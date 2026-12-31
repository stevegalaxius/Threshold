-- LÖVE reads this before the window opens.
function love.conf(t)
	t.identity = "spacegame_proto"      -- save folder name (settings, Slab layout, screenshots)
	t.version = "11.5"
	t.console = false

	t.window.title = "Space Shooter Prototype - Flight Toy"
	t.window.width = 1280
	t.window.height = 720
	t.window.minwidth = 960
	t.window.minheight = 540
	t.window.resizable = true
	t.window.vsync = 1

	-- Sound (src/sound.lua) is for playing: tests, probes and tools run
	-- without it. --nosound turns it off for a session.
	local plays = { ["--nodev"] = true, ["--plainsave"] = true, ["--bridge"] = true, ["--port"] = true, ["--seed"] = true, ["--soundtest"] = true }
	for _, a in ipairs(arg or {}) do
		if type(a) == "string" and a:match("^%-%-") and not plays[a] then
			t.modules.audio, t.modules.sound = false, false
		end
	end
end
