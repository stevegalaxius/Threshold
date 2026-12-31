--[[
	Entry point. LÖVE calls the love.* functions below; the game itself
	lives in src/, and all content (hulls, modules, ammo, enemies) in data/.

	The simulation runs on a fixed 120 Hz step so physics behaves the same
	at any frame rate; drawing happens once per frame.
]]

-- A busy simulation fills LuaJIT's default trace cache and recompiles hot
-- paths after each flush. Both limits are ceilings, allocated as needed.
if jit and jit.status() then
	require("jit.opt").start("maxtrace=16384", "maxmcode=32768")
end

io.stdout:setvbuf("no")  -- print() shows up immediately in the console
love.graphics.setDefaultFilter("nearest", "nearest")

-- The seed a run was given, or the fixed one test runs start from, so a
-- failure happens again on the next run; --seed N picks another (probes
-- stay random unless given one). Worked out before anything else loads: a
-- seeded run also needs pairs to go in a fixed order (src/ordered.lua).
local seed
for i, a in ipairs(arg or {}) do
	if a == "--seed" then seed = tonumber(arg[i + 1]) end
	if not seed and (a == "--test" or a:match("^%-%-%a+test$") or a == "--soak" or a == "--econhealth") then seed = 1 end
end
if seed then require("src.ordered").install() end

local data = require("src.data")
local T = require("src.tuning")
local Game = require("src.game")
local Input = require("src.input")
local Render = require("src.render")
local HUD = require("src.hud")
local Debug = require("src.debugui")
local Cargo = require("src.ui.cargo")
local CommsUI = require("src.ui.comms")
local SquadUI = require("src.ui.squad")
local GateWarning = require("src.ui.gate_warning")
local GateList = require("src.ui.gate_list")
local LocalMap = require("src.ui.localmap")
local Hotbar = require("src.hotbar")
local Traffic=require("src.ui.npc_traffic")
local Pause = require("src.ui.pause")
local Editor = require("src.editor")
local Intro = require("src.ui.intro")
local MainMenu = require("src.ui.mainmenu")

local STEP = 1 / 120
local accumulator = 0
local game
local lastIntent = { aimX = 0, aimY = 0 }
local camAimX, camAimY, camAimHeld  -- what the camera leads toward (see love.update)

local PerfSnap = require("src.perfsnap")
local Bridge = require("src.debug_bridge")
local Pose = require("src.render_pose")

function love.load(args)
	for _, a in ipairs(args or {}) do
		if a == "--nodev" then require("src.tuning").devTools = false end
	end
	-- --bridge [--port N]: open the localhost debug bridge for tools/mcp_bridge
	-- (docs/tools/mcp-bridge.md). Off unless asked for, since it runs any Lua sent to it.
	for i, a in ipairs(args or {}) do
		-- --plainsave: write saves as readable Lua, not gzip (src/save.lua)
		if a == "--plainsave" then require("src.save").PLAIN = true end
		if a == "--bridge" then
			local port
			for j, b in ipairs(args) do if b == "--port" then port = tonumber(args[j + 1]) end end
			Bridge.start(port)
		end
	end
	-- Headless test runs: print an error and quit instead of showing the
	-- error screen, which waits for a click and never exits.
	for _, a in ipairs(args or {}) do
		if (a == "--test" or a == "--probe" or a:match("^%-%-%a+test$")) then
			love.errorhandler = function(msg)
				print("Error: " .. tostring(msg) .. "\n" .. debug.traceback("", 2))
				os.exit(1)
			end
		end
	end
	-- A plain launch opens the main menu under the THRESHOLD title. Picking
	-- a game runs the intro's zoom, and the slow start-up (content, universe,
	-- save) happens behind it; test runs load straight away.
	local plain = true
	for _, a in ipairs(args or {}) do
		if a:match("^%-%-") then plain = false end
	end
	if plain then
		require("src.settings").load()
		MainMenu.open(function(slot)
			Intro.start(function()
				data.load()
				Debug.init()
				game = Game.new()
				require("src.worker").start()   -- the background thread (not for test runs: they stay on one)
				if slot then game:loadFrom(slot) end
				game.resetClock = true
			end)
		end)
		return
	end
	for _, a in ipairs(args or {}) do
		-- (the same run every time: nothing stops early on the wall clock)
		if a == "--test" or a:match("^%-%-%a+test$") or a == "--soak" or a == "--econhealth" or a == "--probe" then require("src.tuning").wallClockBudgets = false; require("src.tuning").crashNet = false end
	end
	if seed then
		love.math.setRandomSeed(seed)
		math.randomseed(seed)
		print("random seed " .. seed)
	end
	data.load()
	Debug.init()
	game = Game.new()
	-- Test run: love . --test (tests/fast.lua, about half a minute).
	local suites = { ["--test"] = "tests.fast", ["--commstest"] = "tests.comms_run", ["--commsshot"] = "tests.comms_shot", ["--soak"] = "tests.soak", ["--dockprobe"] = "tools.probes.dock", ["--playerdock"] = "tools.probes.player_dock", ["--docktest"] = "tests.docking", ["--dockroutes"] = "tests.dock_routes", ["--cyclercrowd"] = "tests.cycler_crowd", ["--hirecycler"] = "tests.hire_cycler", ["--spacenavtest"] = "tests.space_nav", ["--spacerocktest"] = "tests.space_rock", ["--mergedtest"] = "tests.merged_space", ["--navlocaltest"] = "tests.nav_local", ["--wreckhaul"] = "tests.wreck_haul", ["--whaletest"] = "tests.whale", ["--repeattest"] = "tests.repeat", ["--econhealth"] = "tests.econ_health", ["--deadspacetest"] = "tests.deadspace", ["--screenstest"] = "tests.screens", ["--editortest"] = "tests.editor_content" }
	-- Economy model (src/economy_model.lua): --econmodel prints it, --econcapture
	-- measures the service demand it uses (data/economy_baseline.lua).
	for _, a in ipairs(args or {}) do
		if a == "--econmodel" or a == "--econcapture" then
			game.autosaveOff = true
			local M = require("src.economy_model")
			local ok, err = xpcall(function() if a == "--econmodel" then M.run(game) else M.capture(game) end end, debug.traceback)
			if not ok then print(err) end
			love.event.quit(ok and 0 or 1)
			return
		end
	end
 for _,a in ipairs(args or {}) do
  if a=='--prices' then local P=require('src.pricing');print(P.report(data));P.writeViewer(data);love.event.quit();return end
  if a=='--industrycatalogue' then print(require('src.industry_catalogue').markdown());love.event.quit();return end
 end
	-- Probes (tools/probes/README.md): love . --probe <name> [--hours N].
	-- They print measurements for tuning; they don't pass or fail.
	local probe
	for i, a in ipairs(args or {}) do
		if a == "--probe" then probe = args[i + 1] end
		if a == "--hours" then _G.PROBE_HOURS = tonumber(args[i + 1]) end
	end
	if probe == "leak" then
		-- Watches a live session instead: it hooks love.update, spawns waves and quits itself.
		_G.__game = game
		require("tools.probes.leak")
	elseif probe then
		game.autosaveOff = true
		local ok, err = xpcall(function() require("tools.probes." .. probe)(game) end, debug.traceback)
		if not ok then print(err) end
		love.event.quit(ok and 0 or 1)
		return
	end
	for i, a in ipairs(args or {}) do
		if suites[a] then
			game.autosaveOff = true
			-- love . --test <area>: only that area's test files (tests/areas.lua).
			local area = a == "--test" and args[i + 1] and not args[i + 1]:match("^%-%-") and args[i + 1]
			local ok, err = xpcall(function()
				if not area then return require(suites[a])(game) end
				-- love . --test slow: the whole suite with its slow checks, then the
				-- long live runs (whale, belt, docking routes, cyclers). Before a merge.
				if area == "slow" then
					_G.TEST_SLOW = true
					require("tests.fast")(game)
					-- Each long run gets a launch of its own, as from its own flag: run
					-- after the suite in the same game they inherited its leftovers and
					-- failed now and then for reasons that weren't theirs (B-127).
					local exe, source = arg[-2], love.filesystem.getSource()
					local failed = {}
					for _, flag in ipairs({ "--whaletest", "--spacerocktest", "--dockroutes", "--cyclercrowd", "--hirecycler", "--deadspacetest", "--screenstest", "--repeattest" }) do
						print("== love . " .. flag)
						local command = ('"%s" "%s" %s'):format(exe, source, flag)
						-- (cmd.exe drops the outer quotes of a line that starts with one)
						if love.system.getOS() == "Windows" then command = '"' .. command .. '"' end
						local r = os.execute(command)
						if not (r == 0 or r == true) then failed[#failed + 1] = flag end
					end
					assert(#failed == 0, "slow runs failed: " .. table.concat(failed, ", "))
					print("SLOW TESTS PASSED")
					return
				end
				local areas = require("tests.areas")
				if not areas[area] then
					local names = {}
					for k in pairs(areas) do names[#names + 1] = k end
					table.sort(names)
					print("areas: " .. table.concat(names, ", "))
					assert(area == "list", "no test area " .. area)
					return
				end
				for _, t in ipairs(areas[area]) do t(game) end
				print("AREA " .. area .. " PASSED")
			end, debug.traceback)
			if not ok then print(err) end
			love.event.quit(ok and 0 or 1)
			return
		end
	end
	love.mouse.setVisible(false)
	require("src.worker").start()
	if require("src.save").newest() then
		game:loadFrom()                    -- carry on from the latest save
	else
		game:giveStartKit()
	end
end

-- Closing the game saves it (unless you're dead).
function love.quit()
	require("src.worker").stop("quit")
	if game and game.player and not game.player.dead then
		Cargo.clearTrade(game)          -- goods out on the trade grid go home first
		game:autosave()
	end
end

function love.update(dt, trace)
	Pose.beginFrame()
	dt = math.min(dt, 1 / 15)
	require("src.worker").update()   -- answers from the background thread
	Debug.update(dt, game)
	Bridge.update(game)
	LocalMap.update(game)
	if Editor.isOpen() then
		-- the Shipyard pauses the game while it's up
		Editor.update(dt)
		love.mouse.setVisible(true)
		return
	end
	-- the fade to white after pressing R is done: wake as the clone
	if game.state == "dead" and game.wakeStart and game.time - game.wakeStart >= T.wakeOut then game:respawn() end
	if Pause.isOpen() then
		love.mouse.setVisible(true)
		return
	end

	local intent
	do
		intent = Input.read(game, Debug.blocksMouse() or CommsUI.blocksMouse(game) or SquadUI.blocksMouse(game) or Cargo.isOpen(game) or GateWarning.isOpen(game) or GateList.isOpen(game) or LocalMap.isOpen(game) or Traffic.isOpen(game), Debug.blocksKeyboard() or LocalMap.isOpen(game) or Traffic.isOpen(game))
		-- With the cargo screen up the mouse is busy, so hold the aim
		-- straight ahead instead of chasing the cursor. The camera keeps
		-- the lead it had when the screen opened, so the view doesn't jump.
		local p = game.player
		if (Cargo.isOpen(game) or LocalMap.isOpen(game) or Traffic.isOpen(game)) and p and not p.dead then
			local x, y = p.body:getPosition()
			local a = p.body:getAngle()
			intent.aimX, intent.aimY = x + math.cos(a) * 700, y + math.sin(a) * 700
			local held = camAimHeld or { 0, 0 }
			camAimX, camAimY = x + held[1], y + held[2]
		elseif p and not p.dead and intent.aimX then
			local x, y = p.body:getPosition()
			camAimHeld = { intent.aimX - x, intent.aimY - y }
			camAimX, camAimY = intent.aimX, intent.aimY
		else
			camAimX, camAimY = intent.aimX, intent.aimY
		end
	end
	lastIntent = intent
	game:setPlayerIntent(intent)

	-- the bridge can freeze the sim and step it by hand (Bridge.runSteps)
	if not Bridge.paused then accumulator = accumulator + dt * T.timeScale end
	if trace then trace.accumulator = accumulator * 1000 end
	while accumulator >= STEP do
		Pose.remember(game)
		local before=game.inputTranslation
		local sample = trace and { start = love.timer.getTime() }
		game:step(STEP, sample)
		if sample then
			sample.total = (love.timer.getTime() - sample.start) * 1000
			trace.steps[#trace.steps + 1] = sample
		end
		if game.resetClock then
			-- a level was just loaded: don't catch up on the time it took
			game.resetClock = nil
			accumulator = STEP
		end
		if game.inputTranslation~=before then
			local shift=game.inputTranslation
			if intent.aimX then intent.aimX=intent.aimX+shift.x end
			if intent.aimY then intent.aimY=intent.aimY+shift.y end
			if camAimX then camAimX, camAimY = camAimX + shift.x, camAimY + shift.y end
		end
		accumulator = accumulator - STEP
	end
	Pose.interpolate(game, accumulator / STEP)
	game:frame(dt, camAimX, camAimY)
	Cargo.update(game)
	love.mouse.setVisible(Debug.blocksMouse() or CommsUI.wantsCursor(game) or SquadUI.isOpen(game) or Cargo.isOpen(game) or GateWarning.isOpen(game) or GateList.isOpen(game) or LocalMap.isOpen(game) or Traffic.isOpen(game))
end

-- Bridge "step": advance the paused sim n fixed steps with the last input.
function Bridge.runSteps(g, n)
	for _ = 1, n do
		Pose.remember(g)
		g:step(STEP)
		g.resetClock = nil
	end
	Pose.interpolate(g, 1)
	g:frame(0, camAimX, camAimY)
end

function love.draw()
	if Traffic.isOpen(game) then Traffic.draw(game);return end
	if Editor.isOpen() then
		Editor.draw()
		Debug.draw()
		return
	end
	if LocalMap.isOpen(game) then
		LocalMap.draw(game)
		Pause.draw(game)
		Debug.draw()
		return
	end
	Render.world(game)
	if game.state ~= "docked" then
		HUD.draw(game, lastIntent.aimX, lastIntent.aimY, Cargo.isOpen(game))
	end
	if game.state ~= "docked" then Cargo.drawPickupTooltip(game); Cargo.drawSatTooltip(game); Cargo.drawShipTooltip(game); Cargo.drawAdTooltip(game) end
	if Cargo.isOpen(game) then
		Cargo.draw(game)
		HUD.drawToasts(game, Cargo.toastY(game))
	end
	if game.state ~= "docked" then CommsUI.draw(game); SquadUI.draw(game) end
	if game.state ~= "docked" then GateWarning.draw(game); GateList.draw(game) end
	HUD.drawWake(game)
	Pause.draw(game)
	Debug.draw()
end

-- R on the death screen: fade to white, then wake (Game:step calls
-- respawn once the fade is done)
local function relaunch()
	if game.state == "dead" then game.wakeStart = game.wakeStart or game.time end
end

function love.textinput(text)
 Cargo.textinput(game,text)
end

-- Switch the player's helm between strafe (nose on the aim, A/D strafe) and
-- turn (A/D turn the hull, the mouse aims only the turrets).
local function toggleHelm()
	local p = game.player
	local mode = require("src.ship").toggleHelm(p)
	game.universe.helmModes = game.universe.helmModes or {}
	game.universe.helmModes[p.hull.id] = mode
	game:toast(mode == "turn" and "HELM: TURN (A/D TURN, MOUSE AIMS TURRETS)" or "HELM: STRAFE", 1.5)
end

function love.keypressed(key)
	local dev = require("src.tuning").devTools
	if dev and key == "f1" then Debug.toggle(); return end
	if dev and key == "f6" then Debug.toggleALife(); return end
	if key == "f7" then require("src.profiler").toggle(require("src.game")); return end
	if dev and key=="f4" then Traffic.toggle(game);return end
	if Traffic.keypressed(game,key) then return end
	if Editor.keypressed(key) then return end
	if Debug.blocksKeyboard() then return end
	if Pause.keypressed(game, key) then return end
	if LocalMap.isOpen(game) and LocalMap.keypressed(game, key) then return end
	if GateWarning.keypressed(game, key) or GateList.keypressed(game, key) then return end
	if LocalMap.keypressed(game, key) then return end
	if key == "f8" then PerfSnap.snap(game, love.keyboard.isDown("lshift", "rshift")); return end
	if Cargo.keypressed(game, key) then return end
	if CommsUI.keypressed(game, key) then return end
	if SquadUI.keypressed(game, key) then return end
	if game.state ~= "docked" and Hotbar.slotFor(key) then Hotbar.activate(game, Hotbar.slotFor(key)); return end
	if game.state == "docked" and (key == "e" or key == "return" or key == "kpenter") then game:undock(); return end
	if key == "escape" then Pause.toggle(game)
	elseif key == "h" then HUD.showHelp = not HUD.showHelp
	elseif key == "t" then HUD.cycleNav(love.keyboard.isDown("lshift", "rshift") and -1 or 1)
	elseif key == "r" then relaunch()
	elseif key == "g" then game:toggleDroneControl()
	elseif key == "x" and game.player and not game.player.dead then toggleHelm()
	elseif key == "q" and game.player and not game.player.dead then
		local ok, why = require("src.item_use").quick(game, game.player, "repair")
		if not ok and why then game:toast(why, 1.5) end
	elseif key == "f2" and dev then Editor.toggle(game)
	elseif key == "f5" then Cargo.clearTrade(game); game:saveTo("quick")
	elseif key == "f9" then Cargo.close(game); game:loadFrom()
	end
end

function love.gamepadpressed(_, button)
	if button == "start" and game.state ~= "dead" then Pause.toggle(game) return end
	if Pause.isOpen() or Editor.isOpen() or LocalMap.isOpen(game) or Traffic.isOpen(game) then return end
	if game.state == "docked" and button == "a" then game:undock(); return end
	if button == "start" then relaunch()
	elseif button == "back" and require("src.tuning").devTools then Debug.toggle()
	elseif button == "leftstick" and game.player and not game.player.dead then toggleHelm()
	end
end

function love.mousepressed(x, y, button)
	if Traffic.mousepressed(game,x,y,button) then return end
	if Editor.mousepressed(x, y, button) then return end
	if Debug.blocksMouse() then return end
	if Pause.mousepressed(game, x, y, button) then return end
	if LocalMap.mousepressed(game, x, y, button) then return end
	if GateWarning.mousepressed(game, x, y, button) or GateList.mousepressed(game, x, y, button) then return end
	if CommsUI.mousepressed(game, x, y, button) then return end
	if SquadUI.mousepressed(game, x, y, button) then return end
	Cargo.mousepressed(game, x, y, button)
end

function love.mousereleased(x, y, button)
	if Traffic.isOpen(game) then return end
	if Editor.mousereleased(x, y, button) then return end
	if Debug.blocksMouse() then return end
	if LocalMap.mousereleased(game) then return end
	Cargo.mousereleased(game, x, y, button)
end

function love.wheelmoved(x, y)
	if Traffic.wheelmoved(game,y) then return end
	if Editor.wheelmoved(x, y) then return end
	if Debug.blocksMouse() then return end
	if Pause.isOpen() then return end
	if LocalMap.wheelmoved(game, y) then return end
	if CommsUI.wheelmoved(game, y) then return end
	if Cargo.wheelmoved(game,y,x) then return end
	if y > 0 then game.camera:zoomBy(1.1) elseif y < 0 then game.camera:zoomBy(1 / 1.1) end
end

-- While the main menu or the title intro is up there's no game yet: they
-- get the screen and input to themselves, then the intro's doors open on play.
do
	local update, draw = love.update, love.draw
	function love.update(dt)
		if MainMenu.isOpen() then return end
		if Intro.blocking() then Intro.update(math.min(dt, 1 / 15)) return end
		local trace = PerfSnap.profiling and PerfSnap.beginUpdate(dt)
		update(dt, trace)
		Intro.update(math.min(dt, 1 / 15))
		if trace then trace.update = (love.timer.getTime() - trace.start) * 1000 end
	end
	function love.draw()
		if MainMenu.isOpen() then MainMenu.draw() return end
		if Intro.blocking() then Intro.draw() return end
		draw()
		Intro.draw()
	end
	local menu = { keypressed = MainMenu.keypressed, mousepressed = function(x, y, b) MainMenu.mousepressed(x, y, b) end }
	for _, name in ipairs({ "textinput", "keypressed", "gamepadpressed", "mousepressed", "mousereleased", "wheelmoved" }) do
		local f = love[name]
		love[name] = function(...)
			if MainMenu.isOpen() then if menu[name] then menu[name](...) end return end
			if not Intro.blocking() then return f(...) end
		end
	end
end

-- F7 frame profiler: counts frames and draws on top of everything
do
	local draw = love.draw
	function love.draw()
		local start = PerfSnap.profiling and love.timer.getTime()
		draw()
		local P = require("src.profiler"); P.frame(); P.draw()
		if start then PerfSnap.afterDraw(game, start) end
	end
end

-- LÖVE 11.5 sleeps after present even when VSync already paces the window.
-- At 144 Hz that extra millisecond consumes part of the next 6.94 ms frame.
function love.run()
	if love.load then love.load(love.arg.parseGameArguments(arg), arg) end
	love.timer.step()
	return function()
		love.event.pump()
		for name, a, b, c, d, e, f in love.event.poll() do
			if name == "quit" and (not love.quit or not love.quit()) then return a or 0 end
			love.handlers[name](a, b, c, d, e, f)
		end
		love.update(love.timer.step())
		local active = love.graphics.isActive()
		if active then
			love.graphics.origin()
			love.graphics.clear(love.graphics.getBackgroundColor())
			love.draw()
			local start = PerfSnap.profiling and love.timer.getTime()
			love.graphics.present()
			if start then PerfSnap.presented(start) end
		end
		if not active or not love.window.hasFocus() or love.window.getVSync() == 0 then
			love.timer.sleep(0.001)
		end
	end
end
