-- Station docking, one check per behaviour: love . --docktest (also in --test).
-- The runway and berth code was rewritten three times in a day and each
-- rewrite quietly lost something (runway-to-berth taxi, the no-berth
-- refusal, the wedged-ship release). Every docking feature gets a check here
-- so the next rewrite can't drop one without a failing test.
-- tests/tractor_flow.lua covers capture, escape, hangar, pad and taxi runs;
-- tests/dock_traffic.lua the queue, old saves and runway towing.
return function()
	local Game = require("src.game")
	local Ship = require("src.ship")
	local Queue = require("src.queue")
	local game = Game.new({ preview = true })
	game.autosaveOff = true
	game.world:destroy()
	game.world = love.physics.newWorld()
	game.entities, game.player, game.well, game.alifeOnline = {}, nil, nil, {}
	local station = game:spawnStation("shipyard_1", 0, 0, 0, false, "station:earth_3")
	station.body:setAngularVelocity(0)
	station.body:setLinearVelocity(0, 0)
	local dock = station.dock
	local dt = 1/120
	local outward = game.dockAngle(station, 1, dock)
	local toasts = {}
	local toast = game.toast
	game.toast = function(g, text, ...) toasts[text] = true; return toast(g, text, ...) end

	local function shipAt(lx, ly, player, hull)
		local x, y = game.dockWorld(station, 1, lx, ly, dock)
		local e = Ship.new(game, { hull = hull or "intaki_wisp", x = x, y = y, angle = outward + math.pi })
		e.isPlayer = player
		if player then game.player = e else e.route = { station } end
		game.entities[#game.entities + 1] = e
		return e
	end
	local function clear()
		for i = #game.entities, 1, -1 do
			local e = game.entities[i]
			if e.kind == "ship" then game:remove(e) end
		end
		game.player = nil
		for k in pairs(toasts) do toasts[k] = nil end
	end
	local function step(seconds, until_)
		for _ = 1, math.floor(seconds / dt) do
			game.time = game.time + dt
			for _, e in ipairs(game.entities) do
				if e.kind == "ship" and e.dockState then game:updateDockedShip(e, dt) end
			end
			game:updateRunwayPush(dt)
			game.world:update(dt)
			if until_ and until_() then return true end
		end
	end
	local onRunway = dock.x2 + dock.runway * 0.8

	-- 1. Only one ship works a runway at a time; the second waits, and the
	-- player is told why rather than left guessing.
	local first = shipAt(onRunway, 0, false)
	game:updateDocking(dt)
	assert(first.dockState and first.dockState.phase == "tractor", "NPC on the runway was not caught")
	assert(Queue.dockBusy(game, station, dock), "a ship in the beam did not hold the runway")
	local second = shipAt(onRunway + 400, 0, false)
	game:updateDocking(dt)
	assert(not second.dockState, "a second NPC was caught onto a busy runway")
	local player = shipAt(onRunway + 400, 150, true)
	game:updateDocking(dt)
	assert(not player.dockState and toasts["DOCK BUSY: WAIT FOR THE RUNWAY"],
		"the player was refused a busy runway without being told")
	clear()

	-- 2. Too fast over the runway: no catch.
	local fast = shipAt(onRunway, 0, false)
	local svx, svy = station.body:getLinearVelocityFromWorldPoint(fast.body:getPosition())
	fast.body:setLinearVelocity(svx + 700, svy)
	game:updateDocking(dt)
	assert(not fast.dockState, "a ship crossing the runway at speed was caught")
	clear()

	-- 3. No room inside and no berth that fits: refused, with a toast for the
	-- player and a cooldown for an NPC (it would otherwise retry every tick).
	local fit, free = game.hangarFit, game.freeBerth
	game.hangarFit = function() return nil end
	game.freeBerth = function() return nil end
	local refused = shipAt(onRunway, 0, false)
	refused.alifeId = "npc/dock_refused"
	local rejected = require("src.upkeep").rejected
	local wasRejected
	require("src.upkeep").rejected = function() wasRejected = true end
	game:updateDocking(dt)
	require("src.upkeep").rejected = rejected
	assert(not refused.dockState and refused.dockCooldown > 0 and wasRejected,
		"an NPC with nowhere to park was not turned away")
	clear()
	player = shipAt(onRunway, 0, true)
	game:updateDocking(dt)
	assert(not player.dockState and toasts["NO SUITABLE FREE BERTH"], "player with nowhere to park was not told")
	game.hangarFit, game.freeBerth = fit, free
	clear()

	-- 4. Caught for a berth on the runway: that berth is held from the catch,
	-- so a second ship can't be given it before the taxi starts.
	game.hangarFit = function() return nil end
	local a = shipAt(onRunway, 0, false)
	game:updateDocking(dt)
	assert(a.dockState and a.dockState.toBerth, "hangar-less catch did not pick a berth")
	local held = a.dockState.toBerth.berth
	local b = shipAt(onRunway + 600, 600, false)
	assert(game:freeBerth(station, b) ~= held, "the berth a runway catch was taxiing to was handed out again")
	game.hangarFit = fit
	clear()

	-- 5. A hull too wide for the door goes to a berth over the runway.
	-- (stubbed: the shipyard's door is wider than any hull that fits its pads)
	local fitsDock = game.fitsDock
	game.fitsDock = function() return false end
	local big = shipAt(onRunway, 0, false)
	game:updateDocking(dt)
	game.fitsDock = fitsDock
	assert(big.dockState and big.dockState.toBerth and not big.bay,
		"a ship too wide for the door was not taken to a berth")
	clear()

	-- 6. An NPC the beam can't bring in lets go after a while, so the ships
	-- queued behind it get the runway.
	local stuck = shipAt(onRunway, 0, false)
	game:updateDocking(dt)
	assert(stuck.dockState, "stuck test ship was not caught")
	stuck.dockState.blocked = true
	stuck.dockState.checkAt = math.huge
	step(40, function() return not stuck.dockState end)
	assert(not stuck.dockState and stuck.dockCooldown > 0 and not Queue.dockBusy(game, station, dock),
		"a wedged NPC kept the runway for ever")
	clear()

	-- 7. Launch: the player comes out at the door, flying, with a cooldown so
	-- the beam doesn't catch it straight back; a ship in the beam holds the launch.
	player = shipAt(onRunway, 0, true)
	assert(game:dockInstantly(player, station), "player could not dock instantly")
	game.state = "docked"
	local incoming = shipAt(dock.x2 + player.halfLength + 120, 0, false)
	game:beginDocking(incoming, station, 1, dock)
	game:undock()
	assert(player.dockState and toasts["CAN'T LAUNCH: TRAFFIC ON THE RUNWAY"], "launched into a ship being docked")
	game:remove(incoming)
	game:undock()
	assert(not player.dockState and player.body:isActive() and player.dockCooldown > 0 and game.state == "playing",
		"player did not launch")
	local lx = game.dockLocal(station, 1, player.body:getX(), player.body:getY(), dock)
	assert(lx > dock.x2, "player launched inside the station")
	game:updateDocking(dt)
	assert(not player.dockState, "the beam caught a ship that had just launched")
	clear()

	-- 8. An NPC leaving an exterior berth advances its route, and one leaving
	-- a hangar does not get the bay-exit routine.
	local npc = shipAt(onRunway, 0, false)
	npc.route = { station, station }
	assert(game:dockInstantly(npc, station))
	npc.dockState.done = true
	local berthed = npc.dockState.berth or npc.dockState.mooring
	game:undockShip(npc)
	assert(not npc.dockState and npc.routeIndex == 2 and npc.body:isActive(), "NPC did not launch on to its next stop")
	assert(not npc.bayExit or berthed, "a hangar launch was given a berth exit")
	clear()

	game.world:destroy()
	print("ok  docking: busy runway, speed, refusal, berth hold, wide hull, wedged release, launch")
end
