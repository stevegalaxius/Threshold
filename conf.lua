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
	-- without it. Anything else plays with it, a flag we don't know
	-- included (--console is LÖVE's own), so a shortcut can't silence the
	-- game by accident. --nosound turns it off for a session.
	local quiet = { ["--nosound"] = true, ["--soak"] = true, ["--probe"] = true, ["--prices"] = true, ["--industrycatalogue"] = true,
		["--econhealth"] = true, ["--econmodel"] = true, ["--econcapture"] = true, ["--commsshot"] = true, ["--dockprobe"] = true,
		["--playerdock"] = true, ["--dockroutes"] = true, ["--cyclercrowd"] = true, ["--hirecycler"] = true, ["--wreckhaul"] = true }
	for _, a in ipairs(arg or {}) do
		if type(a) == "string" and (quiet[a] or a:match("^%-%-%a*test$")) then
			t.modules.audio, t.modules.sound = false, false
			NO_SOUND = a
		end
	end
end
