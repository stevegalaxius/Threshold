-- Ways in to stations, checked as behaviour.
--
-- 1. Every berth and dock of every station layout has a clear way in for
--    every hull that may park there (src/dock_route.lua). Providence
--    (Providence) had all twenty berths facing into its own wall: no ship
--    could ever reach one, and the old circle planner never noticed.
-- 2. Ships arriving at Providence from all round it, behind the closed back
--    of the horseshoe included, all get in: each within a bounded time,
--    none giving up a final straight more than once (the jiggle off the pad
--    that a fight between the route and local avoidance made), and none
--    bound for a berth held behind the runway's line.
-- 1 runs in the fast suite; 2 flies real ships for a game minute and a
-- half: love . --dockroutes (also in the soak checks).
local R = {}

local HULLS = { "intaki_wisp", "ferrous_freighter", "intaki_archangel", "mack_longhorn" }

function R.lanes()
	local Game = require("src.game")
	local Ship = require("src.ship")
	local DA = require("src.docking")
	local data = require("src.data")
	local game = Game.new({ preview = true })
	game.autosaveOff = true
	game.world:destroy()
	game.world = love.physics.newWorld()
	game.entities, game.player, game.well, game.alifeOnline = {}, nil, nil, {}
	local ids = {}
	for id in pairs(data.stations) do ids[#ids + 1] = id end
	table.sort(ids)
	local checked, blocked, missed = 0, {}, {}
	for _, id in ipairs(ids) do
		local st = game:spawnStation(id, 0, 0, 0, false, nil)
		st.body:setAngularVelocity(0)
		for _, hull in ipairs(HULLS) do
			local e = Ship.new(game, { hull = hull, x = 1e6, y = 1e6, angle = 0 })
			for di, d in ipairs(st.docks or { st.dock }) do
				if game:fitsDock(e, d) then
					checked = checked + 1
					if not DA.laneFor(game, e, st, nil, d) then blocked[#blocked + 1] = ("%s dock %d (%s)"):format(id, di, hull) end
				end
			end
			for i in ipairs(st.def.berths or {}) do
				if game:mooringFits(st, i, hull) then
					checked = checked + 1
					local fx, fy, ex, ey = DA.laneFor(game, e, st, i)
					if not fx then blocked[#blocked + 1] = ("%s berth %d (%s)"):format(id, i, hull)
					elseif hull == HULLS[1] and st.dock then
						-- The player, sitting still on that lane between the start
						-- of the last straight and the pad, is caught at every
						-- station alike (for that berth, or a twin beside it
						-- sharing the lane). Only the nearest free berth used to
						-- be tried, so it worked or not by where the pads sat.
						local p = Ship.new(game, { hull = hull, x = 0, y = 0, angle = 0 })
						p.isPlayer = true
						game.player = p
						game.entities[#game.entities + 1] = p
						p.body:setPosition(st.body:getWorldPoint((fx + ex) / 2, (fy + ey) / 2))
						p.berthCheckAt = nil
						local caught = DA.playerBerth(game, p)
						if not caught then
							missed[#missed + 1] = ("%s berth %d"):format(id, i)
						end
						game:remove(p)
						game.player = nil
					end
				end
			end
			game:remove(e)
		end
		game:remove(st)
		-- (each layout is spawned at the same spot: leave none behind)
		for _, b in ipairs(game.world:getBodies()) do b:destroy() end
	end
	game.world:destroy()
	assert(#blocked == 0, "no clear way in (a berth's heading must point out into open space): " .. table.concat(blocked, ", "))
	assert(#missed == 0, "the player on a berth's lane was not caught for it: " .. table.concat(missed, ", "))
	print(("ok  dock routes: %d berth and dock lanes clear in %d layouts"):format(checked, #ids))
end

function R.arrivals(fieldId, stationId, label)
	fieldId, stationId, label = fieldId or "ring", stationId or "station:ring_1", label or "Providence (Providence)"
	local Game = require("src.game")
	local Ship = require("src.ship")
	local ALife = require("src.alife")
	local Queue = require("src.queue")
	local game = Game.new({ preview = true })
	game.autosaveOff = true
	game:loadField(fieldId)
	local st = assert(game:locationEntity(stationId), label .. " missing")
	local clock = game.universe.clock
	local sx, sy = st.body:getPosition()
	local ships = {}
	local hulls = { "intaki_wisp", "ferrous_freighter", "intaki_wisp", "ferrous_bison", "intaki_wisp", "ferrous_freighter" }
	for k = 1, #hulls do
		local a = (k - 1) / #hulls * 2 * math.pi + 0.3
		local x, y = sx + math.cos(a) * 4200, sy + math.sin(a) * 4200
		local probe = Ship.new(game, { hull = hulls[k], x = 1e6, y = 1e6, angle = 0 })
		local shipRecord = Ship.record(probe)
		probe.body:destroy()
		local id = "npc/dockroute" .. k
		local r = {
			id = id, state = "travel", area = fieldId, home = fieldId,
			route = { stationId, stationId }, index = 2,
			depart = clock - 30, arrive = clock + 60, speed = 400, ship = shipRecord,
			action = { kind = "dock", target = { provider = "location", id = stationId } },
			pose = { clock = clock, x = x, y = y, a = a + math.pi },
			-- (no service visit on the way: this is about the way in)
			nextServiceAt = clock + 1e6,
		}
		game.universe.npcs[id] = r
		local e = assert(ALife.wake(game, r), "could not wake " .. id)
		assert(e.route[e.routeIndex] == st, id .. " woke bound somewhere other than " .. label)
		game.alifeOnline[id] = e
		ships[#ships + 1] = { e = e, id = id, attempts = 0, final = false }
	end
	local dt, limit = 1 / 120, 90
	local heldForBerth = {}
	for step = 1, limit / dt do
		game:step(dt)
		local left = 0
		for _, s in ipairs(ships) do
			local e = s.e
			if not s.docked then
				if e.dockState and e.dockState.station == st then
					s.docked = game.time
				elseif e.dead or e.removed then
					error(s.id .. " was lost on its way in to " .. label)
				else
					left = left + 1
					local ap = e.dockApproach
					local final = ap and ap.stop == st and ap.final or false
					if s.final and not final then s.attempts = s.attempts + 1 end
					s.final = final
					assert(not (ap and ap.pts and ap.pts.fallback), s.id .. " fell back to the circle path at " .. label)
					if ap and ap.berth and Queue.holding(game, e, st) then heldForBerth[s.id] = true end
				end
			end
		end
		if os.getenv("DOCKTRACE") and step % 60 == 0 then
			for _, s in ipairs(ships) do
				local e, ap = s.e, s.e.dockApproach
				if not s.docked and e.body then
					local lx, ly = st.body:getLocalPoint(e.body:getPosition())
					local vx, vy = e.body:getLinearVelocity()
					print(("%5.1f %s %s %.0f,%.0f v=%.0f ap=%s berth=%s fin=%s cross=%s want=%s aim=%s held=%s"):format(game.time, s.id, e.hull.id, lx, ly, math.sqrt(vx*vx+vy*vy),
						ap and ("%.0f/%.0f"):format(ap.s or 0, ap.len) or "-", tostring(ap and ap.berth), tostring(ap and ap.final), tostring(ap and ap.crossing),
						ap and ("%.0f"):format(ap.want or -1) or "-", e.navAim and ("%.0f,%.0f stop=%.0f,%.0f det=%s"):format(select(1, st.body:getLocalPoint(e.navAim.x, e.navAim.y)), select(2, st.body:getLocalPoint(e.navAim.x, e.navAim.y)), select(1, st.body:getLocalPoint(e.navAim.sx, e.navAim.sy)), select(2, st.body:getLocalPoint(e.navAim.sx, e.navAim.sy)), tostring(e.detour ~= nil)) or "-", tostring(Queue.holding(game, e, st) ~= nil)) .. (" flags egress=%s space=%s cyc=%s lane=%s stopkind=%s ri=%s"):format(tostring(e.alifeEgress), tostring(e.alifeSpace), tostring(e.alifeCycler), tostring(e.alifeLane), tostring(e.route and e.route[e.routeIndex or 1] and e.route[e.routeIndex or 1].locationId), tostring(e.routeIndex)))
				end
			end
		end
		if left == 0 then break end
	end
	local slow, jiggles = {}, {}
	for _, s in ipairs(ships) do
		if not s.docked then
			local e, ap = s.e, s.e.dockApproach
			local lx, ly = st.body:getLocalPoint(e.body:getPosition())
			slow[#slow + 1] = ("%s (%s at %.0f,%.0f in the station's frame, %s, berth %s, held %s)"):format(s.id, e.hull.id, lx, ly,
				ap and ("%.0f of %.0f along"):format(ap.s or 0, ap.len) or "no route", tostring(ap and ap.berth), tostring(Queue.holding(game, e, st) ~= nil))
				.. (" stop %s, record %s/%s, foe %s"):format(tostring(e.route and e.route[e.routeIndex or 1] and e.route[e.routeIndex or 1].locationId),
				tostring(game.universe.npcs[s.id] and game.universe.npcs[s.id].state), tostring(game.universe.npcs[s.id] and game.universe.npcs[s.id].action and game.universe.npcs[s.id].action.kind),
				tostring(e.aggressor or e.combatTarget))
		end
		if s.attempts > 1 then jiggles[#jiggles + 1] = ("%s (%d)"):format(s.id, s.attempts) end
	end
	assert(#slow == 0, ("not in at %s after %ds: %s"):format(label, limit, table.concat(slow, ", ")))
	assert(#jiggles == 0, "gave up the final straight more than once: " .. table.concat(jiggles, ", "))
	assert(not next(heldForBerth), "a ship bound for a berth was held for the runway")
	local last = 0
	for _, s in ipairs(ships) do last = math.max(last, s.docked) end
	print(("ok  dock arrivals: %d ships in at %s within %.0fs, none jiggling"):format(#ships, label, last))
end

-- love . --dockroutes: both.
return setmetatable(R, { __call = function()
	R.lanes()
	R.arrivals()
	-- boarding a cycler: Ring loop 2 (PR 228 saw a ship circle it for 40 s)
	R.arrivals("cyc_ring_2", "station:cyc_ring_2", "Ring loop 2")
end })
