--[[
	Acceleration gates and deadspace (docs/world/deadspace.md).

	A gate is a fixed structure in the open space round a planet, one each,
	in the same spot in every world (data/gates.lua). Fly into its approach
	and it holds you at the breech and lists the destinations you know at it
	(src/ui/gate_list.lua). Pick one and it swings round to it and fires you,
	the same machine as a site's acceleration gates (src/transit_drivers.lua),
	down the same gate lane (Game:throughGate in src/sites.lua) into the
	complex's first pocket. The gates inside a complex are a site's own, and
	its way out is a lane home that comes out at the planet map's edge.

	A complex (data/sites.lua, deep = true) is a site (src/sites.lua) on no
	map: inst.deep, with no spot in its planet's space, all of its pockets
	maps of their own. Stations post an open contract on each one, several
	crews race for it, and it is gone for good once cleared (below).

	Added to Game by src/game.lua: require("src.deadspace").install(Game).
]]

local T = require("src.tuning")
local Fields = require("src.fields")
local Gates = require("data.gates")

local D = {}
local cos, sin, pi, sqrt = math.cos, math.sin, math.pi, math.sqrt
local random = function(...) return love.math.random(...) end

-- The gates' own colour, on the map, the HUD and the machine itself.
D.COLOR = { 0.74, 0.62, 1 }

local function Sites() return require("src.sites") end
local function Wildcats() return require("src.wildcats") end
local function Tasks() return require("src.tasks") end
local function L() return require("src.locations") end
local function Live() return require("src.live_ships") end

-- Gates ------------------------------------------------------------------------

-- Where planet's gate stands (x, y in its map's frame) and which way it
-- fires; nil if it has none.
function D.gateSpot(planet)
	local g = planet and Gates[planet]
	if not g then return end
	local a = math.rad(g.angle)
	return cos(a) * g.dist, sin(a) * g.dist, a
end
-- The gate's place on the travel graph.
function D.gateNode(planet) return Gates[planet] and planet .. "/gate" or nil end

-- The planets with a gate, in a fixed order.
D.planets = {}
for id in pairs(Gates) do D.planets[#D.planets + 1] = id end
table.sort(D.planets)

-- Put the gate up in the space round its planet (src/system_space.lua).
function D.spawnGate(game, planet)
	local x, y, a = D.gateSpot(planet)
	if not x then return end
	local body = love.physics.newBody(game.world, x, y, "kinematic")
	local g = { kind = "driver", invulnerable = true, id = game:nextId(), body = body, angle = a,
		radius = T.gateRadius, barrel = T.gateBarrel, hw = T.gateHalfWidth,
		zone = T.gateZone, zoneWidth = T.gateZoneWidth,
		rest = a, color = D.COLOR, gate = { deep = planet }, locationId = D.gateNode(planet), name = Gates[planet].name }
	body:setUserData(g)
	table.insert(game.entities, g)
	return g
end

-- The live gate entity in this map, if it's here.
function D.findGate(game, planet)
	for _, e in ipairs(game.entities) do
		if e.kind == "driver" and e.gate and e.gate.deep and (not planet or e.gate.deep == planet) then return e end
	end
end

-- Complexes --------------------------------------------------------------------

-- Every open complex, oldest first.
function D.open(u)
	local out = {}
	for _, inst in pairs(Sites().list(u)) do
		if inst.deep and not inst.done then out[#out + 1] = inst end
	end
	table.sort(out, function(a, b)
		if a.spawned ~= b.spawned then return a.spawned < b.spawned end
		return a.id < b.id
	end)
	return out
end

-- A new complex behind planet's gate, crew and all (its crew is rolled once,
-- like any wildcat site's: src/wildcats.lua). opts: template, giver (the
-- station that posts and pays the contract), life (seconds it stays open).
function D.create(u, planet, opts)
	assert(Gates[planet], "no gate at " .. tostring(planet))
	opts = opts or {}
	local template = opts.template or "complex"
	local clock = u.clock or 0
	u.nextSiteId = (u.nextSiteId or 0) + 1
	local inst = { id = ("%s_%d"):format(template, u.nextSiteId), template = template, home = planet, deep = true,
		bearing = random() * pi * 2, spawned = clock, expires = clock + (opts.life or T.deepSiteLife), discovered = false,
		pockets = {}, hoard = {}, layout = Sites().LAYOUT, crews = {},
		giver = opts.giver or D.giver(planet), pay = T.deepPay }
	Sites().list(u)[inst.id] = inst
	Sites().register(inst)
	-- every ship in there has a bounty on it, whoever shoots it
	inst.bounty = inst.giver and { station = inst.giver, postedAt = clock } or nil
	Wildcats().roll(u, inst)
	inst.size = Wildcats().posted(u, inst.id)
	D.offer(u, inst)
	return inst
end

-- Who posts the contracts: any trade station in the gate's system, for now
-- (docs/world/deadspace.md leaves who and why open).
function D.giver(planet)
	local list = {}
	for _, area in ipairs(Fields.systemBodies(planet)) do
		for _, id in ipairs(L().stations(area, "trade")) do list[#list + 1] = id end
	end
	return list[1] and list[random(#list)]
end

-- The contract -------------------------------------------------------------------
--
-- An open offer on the task board (src/tasks.lua) that up to T.deepCrews
-- crews hold at once. inst.crews remembers each of them past the offer, for
-- who did what in there. A wildcat hideout under bounty has the same
-- contract (src/wildcats.lua W.postBounty), posted as site_bounty at its
-- door instead of complex at the gate:
--   inst.crews[holder] = { at, members = { [npc id] = true }, kills, lost,
--                          entered, here }
-- holder is 'player' (its hires fly on its contract) or the record id of the
-- hunter who signed.

-- The task kinds of the one who signed and of its crewmates.
function D.kinds(inst)
	if inst.deep then return "complex", "complex_crew" end
	return "site_bounty", "site_crew"
end
-- Where the contract is picked up and flown to: the gate, or the hideout's door.
function D.target(u, inst)
	if inst.deep then return D.gateNode(inst.home) end
	return (Wildcats().door(u, inst.home, inst.id))
end

-- The contract's offer, posted again if something swept it off the board.
function D.offer(u, inst)
	if inst.done or not inst.giver then return end
	local Tasks = Tasks()
	local o = inst.offer and Tasks.state(u).offers[inst.offer]
	if not o then
		o = Tasks.post(u, { kind = (D.kinds(inst)), source = inst.giver, target = D.target(u, inst), site = inst.id,
			open = true, cap = inst.deep and T.deepCrews or T.hideoutCrews, holders = {}, cooldown = 60, amount = 1, creditsPerUnit = inst.pay })
		inst.offer = o.id
		for id, c in pairs(inst.crews) do if not c.off then Tasks.sign(o, id, c.at) end end
	end
	return o
end

-- A crew signs on: it knows the way there from now on, and everyone has
-- T.deepSiteLife from here.
function D.sign(u, inst, id, clock)
	if not Tasks().sign(D.offer(u, inst), id, clock) then return false end
	local c = inst.crews[id] or { members = {}, kills = 0, lost = 0 }
	c.at, c.off = clock, nil
	inst.crews[id] = c
	-- (a hideout has no hour: it stays till it's cleared)
	if inst.deep then inst.expires = math.max(inst.expires or 0, clock + T.deepSiteLife) end
	if id == "player" then inst.known = true end
	return true
end
-- And off again (dropped it, pulled out, or all dead).
function D.drop(u, inst, id)
	local o = inst.offer and Tasks().state(u).offers[inst.offer]
	Tasks().unsign(o, id)
	if inst.crews[id] then inst.crews[id].off = true end
	-- (its hour counts from the last crew still on it)
	if not inst.deep then return end
	local last = inst.spawned
	for _, c in pairs(inst.crews) do if not c.off then last = math.max(last, c.at) end end
	inst.expires = math.min(inst.expires, last + T.deepSiteLife)
	if id == "player" then inst.known = nil end
end
function D.knows(u, inst) return inst.known == true end

-- Which sites the player knows at planet's gate.
function D.known(u, planet)
	local out = {}
	for _, inst in ipairs(D.open(u)) do
		if inst.home == planet and D.knows(u, inst) then out[#out + 1] = inst end
	end
	return out
end
function D.timeLeft(u, inst) return inst.expires and math.max(0, inst.expires - (u.clock or 0)) end

-- The player is in there, or on the way between its pockets.
function D.playerIn(game, inst)
	if not game or not game.player or game.player.dead then return false end
	-- (or on the lane in or between its pockets)
	local trip = game.lane and game.trip
	if trip and (Sites().of(trip.to) == inst.id or Sites().of(trip.from) == inst.id) then return true end
	return Sites().of(game.fieldId) == inst.id
end
-- Is somebody in there that a closing complex would drop?
function D.busy(u, inst, game)
	return D.playerIn(game, inst) or #Wildcats().hunters(u, inst.id) > 0
end

-- Whose crew a ship is on, of those on this contract: the player for itself
-- and its hires, a hunter's crew for its members.
function D.crewOf(u, inst, id)
	if id == "player" then return inst.crews.player and "player" or nil end
	local r = id and u.npcs and u.npcs[id]
	if not r then return end
	if inst.crews.player and require("src.squads").hiredBy(u, r) then return "player" end
	if inst.crews[id] then return id end
	for holder, c in pairs(inst.crews) do if c.members[id] then return holder end end
end

-- One of its crew died (src/wildcats.lua W.death).
function D.killed(u, inst, r, killer)
	local holder = D.crewOf(u, inst, killer)
	inst.lastKill = holder
	if holder then inst.crews[holder].kills = inst.crews[holder].kills + 1 end
end

-- The last of them is dead: the crew that shot it is paid, everyone else's
-- contract ends, and the way out opens. (src/wildcats.lua W.cleared)
function D.cleared(game, u, inst)
	if inst.done then return end
	local clock = u.clock or 0
	-- (nobody's kill, a rock or the clock: whoever in there shot the most)
	local winner = D.winner(u, inst)
	inst.done, inst.clearedAt, inst.clearedBy = true, clock, winner
	for n = 1, #Sites().template(inst).pockets do
		inst.pockets[n] = inst.pockets[n] or {}
		inst.pockets[n].cleared = true
	end
	D.settle(game, u, inst, winner)
	if winner == "player" then D.grudges(game, u, inst)
	elseif winner then D.beside(u, inst, winner) end
	require("src.simulation_history").note(u, "complex_cleared", clock, inst.home, {}, { site = inst.id, by = winner }, inst.giver)
end
-- The crew that cleared it is paid the contract, split among those of it
-- still alive; everyone else's contract ends with nothing. Complexes and
-- hideouts both (src/wildcats.lua W.cleared).
function D.winner(u, inst)
	local winner = inst.lastKill
	if not winner then
		local best = 0
		for id, c in pairs(inst.crews or {}) do
			if not c.off and c.kills > best then winner, best = id, c.kills end
		end
	end
	if winner and inst.crews[winner].off then winner = nil end
	return winner
end
function D.settle(game, u, inst, winner)
	local Q = require("src.quests")
	local what = inst.deep and "complex" or "hideout"
	if winner == "player" then
		Q.complexOver(u, inst, "done", nil, game)
	else
		Q.complexOver(u, inst, "failed", winner and ("Another crew cleared the " .. what .. " first") or ("The " .. what .. " was cleared"), game)
		if winner then
			local crew = D.aliveCrew(u, inst, winner)
			for _, r in ipairs(crew) do
				require("src.wreck_bounty").payTo(u, inst.giver, inst.pay / #crew, "head", r)
				if inst.crews.player and not inst.crews.player.off then require("src.npc_history").note(u, r, "outraced_you") end
			end
		end
	end
	Tasks().state(u).offers[inst.offer or ""] = nil
end

-- It closes with its crew still in it: nobody came, or they ran out of time.
-- (src/sites.lua Sites.close; harmless after D.cleared)
function D.closing(u, inst, game)
	if not inst.done then
		inst.done = true
		require("src.quests").complexOver(u, inst, "failed", inst.deep and "The complex closed before anyone cleared it" or "The hideout was abandoned", game)
	end
	Tasks().state(u).offers[inst.offer or ""] = nil
	for _, r in pairs(u.npcs or {}) do
		if r.task and r.task.site == inst.id and not r.assault then Tasks().release(u, r, "site gone", u.clock or 0) end
	end
end

-- New complexes, and the ones whose time is up.
local function keepStocked(game, u, clock)
	local s = u.deadspace or {}
	u.deadspace = s
	local open, at = 0, {}
	for _, inst in ipairs(D.open(u)) do
		if clock >= inst.expires and not D.busy(u, inst, game) then Sites().close(u, inst, game)
		else
			D.offer(u, inst)
			open = open + 1; at[inst.home] = true
		end
	end
	if clock < (s.next or 0) then return end
	-- (a new world, or a save from before the gates, gets its share at once,
	-- some of them part of the way through their hour)
	local fresh = s.next == nil
	s.next = clock + T.deepEvery * (0.7 + 0.6 * random())
	for _ = 1, fresh and T.deepMax or 1 do
		if open >= T.deepMax then return end
		local free = {}
		for _, planet in ipairs(D.planets) do if not at[planet] then free[#free + 1] = planet end end
		if #free == 0 then return end
		local planet = free[random(#free)]
		D.create(u, planet, { life = fresh and T.deepSiteLife * (0.5 + 0.5 * random()) or nil })
		open = open + 1; at[planet] = true
	end
end

-- Bounty hunters ---------------------------------------------------------------
--
-- A hunter (src/wildcats.lua) takes the contract off the same board, like a
-- site bounty. If it leads a squad (src/squads.lua) its squad comes too: they
-- wait at the gate for each other, and go in.
--
--   r.task      complex (the one who signed) or complex_crew (its mates)
--   r.assault   { site, pocket, x, y, since, deep = true, hop, out }
--               inside, as in any site. hop is when the shot it's on lands
--               (in that pocket, or home if out); it is on no map till then.
--
-- Offline each hop takes as long as yours does and D.tick fights the pockets
-- round by round (W.round). Where you can see them they fly into the gates
-- themselves (e.gateRun, D.steer), and fight as live ships.

local function alive(r) return r and r.state ~= "dead" and r.state ~= "escaped" end
-- From the gate taking a ship to its flash into the lane.
local function shotTime(shot) return T.driverAlign + T.driverFire + shot.time end
local function armorShare(r)
	local hull = r.ship and require("src.data").hulls[r.ship.hull]
	local full = hull and require("src.stats").compute(hull, r.ship.loadout).armor or 1
	return (r.ship and r.ship.armor or 0) / math.max(1, full)
end

-- The living members of holder's crew, the holder first.
function D.aliveCrew(u, inst, holder)
	local out, ids = {}, {}
	local c = inst.crews[holder]
	if not c then return out end
	if alive(u.npcs[holder]) then out[1] = u.npcs[holder] end
	for id in pairs(c.members) do if id ~= holder then ids[#ids + 1] = id end end
	table.sort(ids)
	for _, id in ipairs(ids) do if alive(u.npcs[id]) then out[#out + 1] = u.npcs[id] end end
	return out
end

local function join(u, inst, r, holder, clock)
	local _, crewKind = D.kinds(inst)
	r.task = { id = crewKind .. "/" .. r.id .. "/" .. math.floor(clock), kind = crewKind, site = inst.id, boss = holder,
		source = inst.giver, target = D.target(u, inst), phase = "hunting", assigned = clock }
	r.taskStatus = nil
	inst.crews[holder].members[r.id] = true
end
-- Off the job. A holder who dies in there leaves it to its crew.
local function released(u, r, t, reason, clock)
	local inst = Sites().list(u)[t.site]
	-- (a hideout's hunter from a save before its contract: no crews)
	if not inst or not inst.crews then return end
	local holder = t.boss or r.id
	local c = inst.crews[holder]
	if not c then return end
	if not alive(r) then c.lost = c.lost + 1 end
	if r.id == holder then
		local next_
		for _, m in ipairs(D.aliveCrew(u, inst, holder)) do
			if m ~= r and not next_ and m.task and m.task.kind == select(2, D.kinds(inst)) then next_ = m end
		end
		if next_ and not inst.done and (not alive(r) or next_.assault) then
			local o = D.offer(u, inst)
			Tasks().unsign(o, r.id)
			inst.crews[holder], inst.crews[next_.id] = nil, c
			c.members[r.id], c.members[next_.id] = nil, true
			if alive(r) then inst.quit = inst.quit or {}; inst.quit[r.id] = true end
			next_.task.kind, next_.task.boss, next_.task.id = (D.kinds(inst)), nil, o.id
			Tasks().sign(o, next_.id, c.at)
			for _, m in ipairs(D.aliveCrew(u, inst, next_.id)) do if m.task and m.task.boss == holder then m.task.boss = next_.id end end
			if inst.lastKill == holder then inst.lastKill = next_.id end
		elseif not inst.done then
			D.drop(u, inst, holder)
			-- (it gave up on it: so do the ones it signed on, unless they're in)
			for _, m in ipairs(D.aliveCrew(u, inst, holder)) do
				if m ~= r and m.task and m.task.boss == holder and not m.assault then Tasks().release(u, m, "job over", clock) end
			end
		end
	elseif not inst.done then c.members[r.id] = nil end
end

D.join, D.released = join, released

function D.registerTasks(Tasks)
	local G = function() return require("src.travelgraph") end
	local function onward(c)
		local t = c.r.task
		local inst = Sites().list(c.u)[t.site]
		if not inst or inst.done then Tasks.release(c.u, c.r, "site gone", c.clock) return end
		if L().canonical(c.node) ~= L().canonical(t.target) then
			local path = G().live(c.node, t.target, c.clock)
			if path and #path > 1 then return { route = path } end
		end
		return { wait = 2 }
	end
	local shared = {
		plan = function(t, node, clock) return G().live(node, t.target, clock) end,
		docks = function() return false end,
		stay = function() return 2 end,
		complete = function() return false end,
		continue = onward,
		release = released,
	}
	local function kind(extra)
		local out = {}
		for k, v in pairs(shared) do out[k] = v end
		for k, v in pairs(extra) do out[k] = v end
		return out
	end
	-- The one who signs: a complex's contract, or a hideout's (its crew
	-- under bounty, inst.crews made when it was posted).
	local function contract(deep)
		return kind({
		requires = { capabilities = { "armed" } },
		eligible = function(u, r, o, node, clock)
			local inst = Sites().list(u)[o.site]
			if not inst or not inst.crews or not inst.deep ~= not deep or not deep and not inst.bounty then return false end
			-- (once a crew has given up on one it doesn't go back)
			if inst.done or inst.crews[r.id] or inst.quit and inst.quit[r.id] then return false end
			local q = require("src.squads").of(u, r)
			if q and q.leader ~= r.id then return false end
			if Wildcats().hunterDistance(r, inst, clock) > T.hunterRangeAU then return false end
			if require("src.encounters").profile(r).dps <= 0 then return false end
			return armorShare(r) >= T.hunterReadyHealth
		end,
		feasible = function(u, r, o, node, clock) return G().live(node, o.target, clock) ~= nil end,
		score = function(u, r, o, node, clock)
			local inst = Sites().list(u)[o.site]
			return -(inst and Wildcats().hunterDistance(r, inst, clock) or 0) * 10 - Tasks.holderCount(o)
		end,
		prepare = function(u, r, t, node, clock)
			local inst = Sites().list(u)[t.site]
			if not inst or not D.sign(u, inst, r.id, clock) then return false end
			t.phase = "hunting"
			inst.crews[r.id].members[r.id] = true
			return true
		end,
		})
	end
	Tasks.register("complex_crew", kind({}))
	Tasks.register("complex", contract(true))
	Tasks.register("site_crew", kind({}))
	Tasks.register("site_bounty", contract(false))
end

-- r is on a shot: into pocket `to` of inst, or "exit". lane: when it flashes
-- into the lane (now, for a ship a gate in sight of you just fired). It is on
-- no map but the lane's (A.laneSample: a ship on your lane is woken there as
-- traffic) until it comes out of the far end of it.
local function shoot(game, u, r, inst, to, clock, lane)
	Live().release(game, r.id)
	local was = r.assault
	local n = to == "exit" and was.pocket or to
	local f = Fields[Sites().fieldId(inst.id, n)]
	local shot = D.gateShot(u, inst, was and was.pocket, was and to or nil, clock)
	lane = lane or clock + shotTime(shot)
	r.gateShot = D.ride(was and Sites().fieldId(inst.id, was.pocket) or inst.home,
		to == "exit" and inst.home or Sites().fieldId(inst.id, to), lane, r.id, shot.v)
	r.assault = { site = inst.id, pocket = n, deep = true, x = f.spawn[1], y = f.spawn[2],
		since = was and was.since or clock, hop = D.rideEnd(r.gateShot), out = to == "exit" or nil, reason = was and was.reason,
		beside = was and was.beside, saved = was and was.saved }
	r.area = Sites().fieldId(inst.id, n); r.state = "assault"
	r.route = {}; r.index = 1; r.node = nil; r.transit = nil; r.encounter = nil; r.driverState = nil; r.queue = nil
	r.pose, r.offset, r.savedOnline, r.docking, r.action = nil, nil, nil, nil, nil
	r.taskStatus = "in deadspace"
	require("src.alife_trace").note(r, clock, "wildcat", "shot to " .. inst.id .. " " .. tostring(to))
end

-- A hunter out of the far end of its lane: in the pocket (or home). where:
-- the spot it came out at, when it flew the end of the lane in sight; else
-- it comes out where the lane does.
local function landed(game, u, r, inst, clock, where)
	local g = r.assault
	r.gateShot = nil
	local field = Sites().fieldId(inst.id, g.pocket)
	if g.out then
		Wildcats().endAssault(game, u, r, g.reason or "completed")
		return
	end
	local x, y = D.arrival(u, { site = inst.id, pocket = g.pocket })
	if where then x, y = where.x, where.y end
	g.hop, g.x, g.y, g.landed = nil, x, y, clock
	r.taskStatus = "clearing a complex"
	local c = inst.crews[D.crewOf(u, inst, r.id) or ""]
	if c then c.entered = c.entered or clock end
	-- (nobody saw it come in: by now it's in among them)
	if not where and not Fields.holds(game, field) and Wildcats().held(u, field) then g.x, g.y = Wildcats().assaultSpot(u, inst, g.pocket, r) end
end

-- The shot lands with nobody on its lane to see it. In a map you're in it
-- comes out of the end of the lane the way you do, short of the edge and
-- coming in.
local function land(game, u, r, inst, clock)
	local g = r.assault
	local to = g.out and { planet = inst.home, from = inst.id } or { site = inst.id, pocket = g.pocket }
	local pose = D.comeOut(u, to, r.id, clock)
	local here = pose and Fields.holds(game, D.fieldOf(to)) and not game.lane
	if here and g.out and game.player and not game.player.dead then
		local px, py = game.player.body:getPosition()
		here = (px - pose.x) ^ 2 + (py - pose.y) ^ 2 < T.deepSeen ^ 2
	end
	landed(game, u, r, inst, clock)
	if here then require("src.alife").wake(game, r, pose) end
end

-- Send r at a gate of this map, live, or just through it when it isn't here.
-- Offline the flight across to it takes T.deepGateTime.
local function through(game, u, r, inst, to, clock)
	local e = Live().here(game, r.id)
	if not e then
		local g = r.assault
		if g and not g.moveAt then g.moveAt = clock + T.deepGateTime return end
		if g and clock < g.moveAt then return end
		return shoot(game, u, r, inst, to, clock)
	end
	if e.gateRun then
		-- (something kept it from the gate: it's gone through all the same)
		if clock - e.gateRun.at > T.deepGateGiveUp and not e.launch then shoot(game, u, r, inst, to, clock) end
		return
	end
	local gate
	for _, o in ipairs(game.entities) do
		if o.kind == "driver" and o.gate then
			if not r.assault and o.gate.deep == inst.home then gate = o end
			if r.assault and o.gate.site == inst.id and o.gate.to == to then gate = o end
		end
	end
	if not gate then return shoot(game, u, r, inst, to, clock) end
	e.gateRun = { gate = gate, to = to, site = inst.id, at = clock }
end

-- Fly live ship e into the gate it's bound for: round to behind the breech,
-- then up the middle until the beam has it. True while it's doing that.
function D.steer(game, e)
	local run = e.gateRun
	local g = run.gate
	if g.removed or g.body:isDestroyed() then e.gateRun = nil return false end
	local AI, Nav = require("src.ai"), require("src.local_navigation")
	local x, y = e.body:getPosition()
	local lx, ly = game:driverLocal(g, x, y)
	local zl, zw = g.zone, g.zoneWidth
	local tx, ty
	if g.driverShip and g.driverShip ~= e then
		-- its turn comes: wait to one side behind the way in
		local k = (tonumber(tostring(e.alifeId):match("%d+$")) or 0) % 4
		tx, ty = -zl - 900 - k * 350, (k % 2 == 0 and 1 or -1) * (zw + 500)
	elseif lx < 0 and lx > -zl and math.abs(ly) < zw * 0.7 then
		if game:requestDriver(e, g, run.to) then return true end
		tx, ty = 0, 0
	elseif lx < -zl * 0.5 then tx, ty = -zl * 0.6, 0
	elseif math.abs(ly) < zw + 400 then tx, ty = lx, (ly >= 0 and 1 or -1) * (zw + 700)
	else tx, ty = -zl * 1.3, (ly >= 0 and 1 or -1) * (zw + 500) end
	local bx, by = game:driverBreech(g)
	local c, s = cos(g.angle), sin(g.angle)
	local hx, hy = bx + c * tx - s * ty, by + s * tx + c * ty
	local wx, wy = Nav.waypoint(game, e, hx, hy)
	wx, wy = wx or hx, wy or hy
	local dx, dy = wx - x, wy - y
	local d = math.max(1, sqrt(dx * dx + dy * dy))
	local want = math.min(e.npcCruise or 600, math.max(80, sqrt((hx - x) ^ 2 + (hy - y) ^ 2) * 0.5))
	local mx, my, scale = Nav.steer(game, e, dx / d, dy / d, want, 0, 0, { distance = d })
	e.intent.aimX, e.intent.aimY = x + mx * 400, y + my * 400
	AI.driveVelocity(e, mx * want * scale, my * want * scale, mx, my, 1)
	return true
end

-- A hunter's ship ran for the edge of its pocket: out by the return gate if
-- it's in the first (src/wildcats.lua W.fled; its ship is already off the map).
function D.fled(game, u, r)
	local inst = r.assault.deep and Sites().list(u)[r.assault.site]
	if not inst then return false end
	r.assault.reason = "retreated"
	shoot(game, u, r, inst, "exit", u.clock or 0)
	return true
end

-- Crews waiting at a gate for the last of them.
local function muster(game, u, inst, clock)
	local gate = L().canonical(D.gateNode(inst.home))
	local holders = {}
	for id, c in pairs(inst.crews) do if id ~= "player" and not c.off and not c.entered and alive(u.npcs[id]) then holders[#holders + 1] = id end end
	table.sort(holders)
	for _, id in ipairs(holders) do
		local c, boss = inst.crews[id], u.npcs[id]
		local function there(r) return (r.state == "idle" or r.state == "docked") and r.node and L().canonical(r.node) == gate and not r.assault end
		if c.go then
			-- on their way in, one after another
			for _, r in ipairs(D.aliveCrew(u, inst, id)) do if there(r) then through(game, u, r, inst, 1, clock) end end
		elseif there(boss) then
			c.here = c.here or clock
			-- (its own squad flies with it already: whoever is here comes too)
			local S = require("src.squads")
			local q = S.of(u, boss)
			if q then
				for _, r in pairs(u.npcs) do
					if r ~= boss and alive(r) and S.of(u, r) == q and there(r) and not c.members[r.id] then
						Tasks().release(u, r, "into the complex", clock)
						if not r.task then join(u, inst, r, id, clock) end
					end
				end
			end
			local waiting = false
			for _, r in ipairs(D.aliveCrew(u, inst, id)) do if not there(r) then waiting = true end end
			if not waiting or clock - c.here >= T.deepMuster then
				c.go = true
				for _, r in ipairs(D.aliveCrew(u, inst, id)) do
					if not there(r) then Tasks().release(u, r, "left behind", clock) end
				end
			end
		end
	end
end

-- Is r holding by the way in for the rest of its crew? They come through one
-- at a time, and whoever goes in alone against the lot of them is dead
-- before the next one lands.
local function waiting(u, inst, r, clock)
	local g = r.assault
	if clock - (g.landed or 0) > T.deepGateGiveUp then return false end
	for _, m in ipairs(D.aliveCrew(u, inst, D.crewOf(u, inst, r.id))) do
		if m ~= r and m.task and m.task.site == inst.id then
			local a = m.assault
			if not a and inst.crews[m.task.boss or m.id] and inst.crews[m.task.boss or m.id].go then return true end
			if a and not a.out and (a.hop or a.pocket < g.pocket) then return true end
		end
	end
	return false
end

-- The hunters inside: shots landing, fights nobody's watching, and on to the
-- next pocket.
local function inside(game, u, inst, clock, round)
	local W = Wildcats()
	local by, last = {}, #Sites().template(inst).pockets
	for _, r in ipairs(W.hunters(u, inst.id)) do
		local g = r.assault
		if g.hop then
			-- (one flying the lane in sight comes out of it by itself)
			if clock >= g.hop and not Live().awake(game, r.id) then land(game, u, r, inst, clock) end
		else by[g.pocket] = by[g.pocket] or {}; table.insert(by[g.pocket], r) end
	end
	for n = 1, last do
		local field = Sites().fieldId(inst.id, n)
		local list = by[n]
		if list and inst.done then
			for _, r in ipairs(list) do through(game, u, r, inst, "exit", clock) end
		elseif list and not W.held(u, field) then
			if n < last then for _, r in ipairs(list) do through(game, u, r, inst, n + 1, clock) end end
		elseif list then
			for _, r in ipairs(list) do r.assault.moveAt = nil end
			if round and not Fields.holds(game, field) then
				local away = {}
				for _, r in ipairs(list) do
					if not Live().awake(game, r.id) and not waiting(u, inst, r, clock) then away[#away + 1] = r end
				end
				if #away > 0 then W.round(game, u, inst, n, away, clock) end
			end
			-- locked in with nothing left to fight with
			for _, r in ipairs(list) do
				if n > 1 and alive(r) and r.assault and require("src.encounters").profile(r).dps <= 0 then
					r.assault.dry = r.assault.dry or clock
					if clock - r.assault.dry >= T.deepStuckTime and not Live().awake(game, r.id) then W.kill(u, r, clock) end
				end
			end
		end
	end
	-- who fought beside the player, and who it found on their last legs
	local p = game.player and not game.player.dead and Sites().of(game.fieldId) == inst.id and select(2, Sites().of(game.fieldId))
	if p and not inst.done and W.held(u, Sites().fieldId(inst.id, p)) then
		for _, r in ipairs(by[p] or {}) do
			if alive(r) and r.assault then
				r.assault.beside = true
				local e = Live().here(game, r.id)
				if e and e.stats and e.armor / math.max(1, e.stats.armor) < T.deepHurt then r.assault.saved = true end
			end
		end
	end
end

-- A hire that was somewhere else when you went in flies to the gate by itself
-- (Hires.place) and is fired after you, into the pocket you're in.
local function lateHires(game, u, clock)
	local p = game.player
	local home = not game.lane and p and not p.dead and D.homeOf(game)
	if not home or not Sites().of(game.fieldId) then return end
	local gate = L().canonical(D.gateNode(home))
	for _, r in ipairs(require("src.squads").hires(u)) do
		if alive(r) and not r.escort and not r.gateShot and (r.hireOrder or "follow") == "follow" and (r.state == "idle" or r.state == "docked")
			and r.node and L().canonical(r.node) == gate and not Live().awake(game, r.id) then
			local inst = Sites().list(u)[Sites().of(game.fieldId)]
			local shot = D.gateShot(u, inst, nil, nil, clock)
			D.board(r, home, game.fieldId, clock + shotTime(shot), shot.v)
		end
	end
end

-- Hires on a shot that nobody saw come out of the end of the lane: out where
-- the lane comes out, in the map you're in, flying with you again.
local function hiresIn(game, u, clock)
	for _, r in ipairs(require("src.squads").hires(u)) do
		local s = r.gateShot
		if s and alive(r) and clock >= D.rideEnd(s) and not Live().awake(game, r.id) then
			r.gateShot = nil
			local p = game.player
			local pose = D.comeOut(u, D.placeOf(s.to, s.from), r.id, clock)
			if pose and p and not p.dead and Fields.holds(game, s.to) and not game.lane and require("src.alife").wake(game, r, pose) then
				local px, py = p.body:getPosition()
				r.escort, r.escortOffset = true, { x = pose.x - px, y = pose.y - py, a = pose.a }
			end
		end
	end
end

-- Each A-Life tick (src/alife_game.lua).
function D.tick(game, clock)
	if game.preview or game.sideScene then return end
	local u = game.universe
	keepStocked(game, u, clock)
	lateHires(game, u, clock)
	hiresIn(game, u, clock)
	local s = u.deadspace
	local round = clock >= (s.fightNext or 0)
	if round then s.fightNext = clock + T.offlineCombatTick end
	local list = {}
	for _, inst in pairs(Sites().list(u)) do if inst.deep then list[#list + 1] = inst end end
	table.sort(list, function(a, b) return a.id < b.id end)
	for _, inst in ipairs(list) do
		if not inst.done then muster(game, u, inst, clock) end
		inside(game, u, inst, clock, round)
		if not inst.done and Wildcats().posted(u, inst.id) == 0 then D.cleared(game, u, inst) end
	end
end

-- Whose side --------------------------------------------------------------------

-- Is ship o the player's, for a complex's crew: a hire of its?
function D.withPlayer(game, o)
	return o ~= nil and o.alifeRecord ~= nil and require("src.squads").hiredBy(game.universe, o.alifeRecord) or false
end
-- Rival crews leave each other alone, unless the player (or a hire) has shot
-- this one, or it came in with a grudge it means to settle.
function D.quarrel(game, e, o)
	if not (o.isPlayer or D.withPlayer(game, o)) then return false end
	if e.aggressor and (e.aggressor == o or e.aggressor == game.player or D.withPlayer(game, e.aggressor)) then return true end
	local r = e.alifeId and game.universe.npcs[e.alifeId]
	return o.isPlayer and r and r.raceGrudge and D.vengeful(game.universe, r) or false
end

-- What losing a race to the player does to each captain on it. It is about
-- that captain only, never its faction. Nothing if it hadn't gone in yet;
-- otherwise what the job had cost it, more if it was ambitious, and less if
-- you were on good terms, or fought through it side by side.
function D.grudges(game, u, inst)
	local Rep, H, P = require("src.reputation"), require("src.npc_history"), require("src.personality")
	for holder, c in pairs(inst.crews) do
		if holder ~= "player" and not c.off then
			for _, r in ipairs(D.aliveCrew(u, inst, holder)) do
				local live = game and Live().here(game, r.id)
				local health = live and live.armor / math.max(1, live.stats.armor) or armorShare(r)
				local g = r.assault
				H.note(u, r, "outraced")
				if g and not g.out then
					local by = 0
					local had = Rep.goodwill(u, r)
					local loss = T.deepLossInside * (0.5 + P.ensure(r).ambition)
					if c.lost > 0 or health < T.deepHurt then loss = loss * T.deepLossBad end
					by = -loss * math.max(0.3, math.min(1.7, 1 - had / 100))
					if g.beside then by = by + T.deepBeside; H.note(u, r, "fought_beside") end
					if g.saved then by = by + T.deepSaved; H.note(u, r, "pulled_out") end
					-- (one race alone never makes an enemy)
					if by < 0 then by = math.min(0, math.max(by, T.deepLossFloor - had)) end
					Rep.addGoodwill(u, r, by)
				end
				r.raceGrudge = true
			end
		end
	end
end
-- Won by the others: a crew you fought beside, or pulled out, remembers that.
function D.beside(u, inst, winner)
	local Rep, H = require("src.reputation"), require("src.npc_history")
	for holder in pairs(inst.crews) do
		for _, r in ipairs(holder ~= "player" and D.aliveCrew(u, inst, holder) or {}) do
			local g = r.assault
			if g and g.beside then Rep.addGoodwill(u, r, T.deepBeside * 0.5); H.note(u, r, "fought_beside") end
			if g and g.saved then Rep.addGoodwill(u, r, T.deepSaved); H.note(u, r, "pulled_out") end
		end
	end
end
-- Does a captain you've beaten to one come after you? Only one that has come
-- to hate you, over more than that race, and has the temper for it. The
-- calmer ones keep it to how they answer a hail.
function D.vengeful(u, r)
	local Rep = require("src.reputation")
	return require("src.personality").ensure(r).aggression >= T.deepHothead and Rep.hostile(Rep.goodwill(u, r))
end

-- The planet whose gate leads to where you are, if you're in a complex or on
-- a lane in or out of one.
function D.homeOf(game)
	local trip = game.lane and game.trip
	if trip then
		for _, f in ipairs({ trip.to, trip.from }) do
			local inst = Sites().of(f) and Sites().list(game.universe)[Sites().of(f)]
			if inst and inst.deep then return inst.home end
		end
	end
	local id = Sites().of(game.fieldId)
	local inst = id and Sites().list(game.universe)[id]
	return inst and inst.deep and inst.home or nil
end

-- The gate's shot ------------------------------------------------------------

-- A destination is { site = id, pocket = n } or { planet = id }: the field it
-- is in, or nil once it's gone.
function D.fieldOf(to)
	local id = to.site and Sites().fieldId(to.site, to.pocket) or to.planet
	return Fields[id] and id or nil
end

-- The bearing a planet's gate fires down into a complex: the way its first
-- pocket is laid out to be come into (Sites.pocket turns it to inst.bearing;
-- data/sites.lua lays each pocket out as if from y > 0).
function D.bearing(inst) return (inst.bearing or 0) - pi / 2 end

-- Where a planet's gate points (src/transit_drivers.lua): at the complex
-- the ship in it is being fired to, else back where it stands.
function D.aim(game, g, p)
	local L = p and p.launch
	local site = L and L.driver == g and L.to
	if p and p.gateRun and p.gateRun.gate == g then site = p.gateRun.site end
	if not L and not (p and p.driverTractor and p.driverTractor.driver == g) then site = nil end
	local inst = site and game.universe and Sites().list(game.universe)[site]
	if inst then return D.bearing(inst) end
	return g.rest or g.angle
end

-- How far from the middle of map `id` a deadspace lane comes out: into a
-- pocket, deepStandOff px short of its edge; home, deepHomeIn px inside the
-- edge of the planet's whole system space (its map holds that space too).
function D.arrivalRadius(id)
	if Sites().of(id) then return (Fields[id] and Fields[id].radius or 10000) + T.deepStandOff end
	local sys = T.systemSpace[id]
	if sys and Fields.merged(id) then return sys.radius - T.deepHomeIn end
	return Fields[id] and (Fields[id].radius or 10000) - 1500
end

-- Where a lane comes out on the far side: x, y and the heading it comes in on.
-- Into a pocket, deepStandOff px short of its edge and heading in, on the
-- line the gate fires down; home, just inside the edge of the planet's system
-- space (D.arrivalRadius).
function D.arrival(u, to)
	if to.site then
		local f = Fields[Sites().fieldId(to.site, to.pocket)]
		if not f then return end
		local x, y = f.spawn[1], f.spawn[2]
		local d = math.max(1, sqrt(x * x + y * y))
		local out = (f.radius or 10000) + T.deepStandOff
		return x / d * out, y / d * out, math.atan2(-y, -x)
	end
	-- (home down the lane out of the complex to.from: its return gates point
	-- back the way its pockets are come into)
	local inst = to.from and Sites().list(u)[to.from]
	local h = (inst and inst.bearing or 0) + pi / 2
	local d = D.arrivalRadius(to.planet)
	if not d then return end
	return -cos(h) * d, -sin(h) * d, h
end

-- Where a map's field id is, as a destination; from: the field the lane
-- set out from (a lane home comes out on the bearing of the complex it
-- left).
function D.placeOf(field, from)
	local site, n = Sites().of(field)
	if site then return { site = site, pocket = n } end
	return { planet = field, from = from and Sites().of(from) }
end

-- The pose ship `id` comes out of the end of a lane in: where the lane comes
-- out, on its own line across it, at the lane's end speed.
function D.comeOut(u, to, id, clock)
	local x, y, a = D.arrival(u, to)
	if not x then return end
	local n = D.lineOf(id)
	local v = T.deepLaneEnd
	return { x = x - sin(a) * n, y = y + cos(a) * n, a = a, vx = cos(a) * v, vy = sin(a) * v, w = 0, clock = clock }
end

-- Each ship to its own line across a lane, so a crew fired one after another
-- doesn't fly one inside another.
function D.lineOf(id)
	return ((tonumber(tostring(id):match("%d+$")) or 0) % 5 - 2) * 260
end

-- The lane every gate in deadspace fires down (Game:launchTrip).
function D.lane(bearing, v0)
	return { bearing = bearing, length = D.laneLength(v0), gate = true, deep = true, shot = v0 }
end

-- Is gate entity g one of deadspace's: a planet's, or one inside a complex?
function D.isDeep(game, g)
	local gate = g and g.gate
	if not gate then return false end
	if gate.deep then return true end
	local inst = gate.site and Sites().list(game.universe)[gate.site]
	return inst ~= nil and inst.deep == true
end

-- How far a gate's shot has to carry a ship to cross the map it's fired in
-- (field, at the clock): from (x, y) along (dx, dy) to the far side of the
-- planet's system (out past its furthest moon or outpost, and its gate), or
-- of a pocket.
function D.reach(field, x, y, dx, dy, clock)
	local F = Fields[field]
	local R = F and F.radius or 10000
	local planet = Fields.systemOf and Fields.systemOf(field)
	if planet == field and T.systemSpace[planet] then
		-- (its moons and outposts, not a cycler going by)
		for _, id in ipairs(Fields.systemBodies(planet, true)) do
			local cx, cy = Fields.bodyCenter(id, clock)
			R = math.max(R, sqrt(cx * cx + cy * cy) + (Fields[id] and Fields[id].radius or 0))
		end
		R = math.max(R, sqrt(x * x + y * y))
	end
	R = R + T.deepShotMargin
	local b, c = x * dx + y * dy, x * x + y * y - R * R
	local disc = b * b - c
	return disc > 0 and math.max(0, -b + sqrt(disc)) or 0
end

-- The shot out of a deadspace gate (src/transit_drivers.lua) from (x, y) in
-- field along (dx, dy): the speed it holds across the system and how long
-- that takes. The further the crossing, the faster, and the longer.
function D.shot(field, x, y, dx, dy, clock)
	local reach = D.reach(field, x, y, dx, dy, clock)
	local v = T.deepShotSpeed * sqrt(reach / T.deepShotReach)
	v = math.max(T.deepShotMin, math.min(T.deepShotMax, v))
	-- (out of the muzzle it's straight into the lane, under the gun's flash:
	-- at that speed there's nothing on the map to see go by)
	return { x = x, y = y, dx = dx, dy = dy, v = v, time = 0 }
end

-- The lane, for a shot that came in at v0: its first stretch slows steadily
-- from v0 to deepLaneEnd, its last deepLaneFree px are flown at deepLaneEnd
-- (by you, at what speed you like), and the whole of it takes deepLaneTime.
function D.laneLength(v0)
	local v1, free = T.deepLaneEnd, T.deepLaneFree
	local carried = math.max(1, T.deepLaneTime - free / v1)
	return carried * (v0 + v1) / 2 + free
end
-- How long it takes, and when the free stretch starts.
function D.laneTime(len, v0)
	local free = math.min(T.deepLaneFree, len)
	local carried = 2 * (len - free) / (v0 + T.deepLaneEnd)
	return carried + free / T.deepLaneEnd, carried
end
-- How far along it a ship is t s after it came in, and how fast it's going.
function D.laneAlong(t, len, v0)
	local v1 = T.deepLaneEnd
	local _, carried = D.laneTime(len, v0)
	if t <= carried then
		local a = carried > 0 and (v0 - v1) / carried or 0
		return v0 * t - a * t * t / 2, v0 - a * t
	end
	return len - math.min(T.deepLaneFree, len) + v1 * (t - carried), v1
end
-- The lane's speed d px along it; mine: the player's (nothing in the free
-- stretch, where you fly yourself).
function D.laneSpeed(d, len, v0, mine)
	local free = math.min(T.deepLaneFree, len)
	local v1 = T.deepLaneEnd
	if d >= len - free then return mine and 0 or v1 end
	local u = math.max(0, d / math.max(1, len - free))
	return sqrt(v0 * v0 * (1 - u) + v1 * v1 * u)
end

-- Where a gate of inst fires from and which way: the planet's (pocket nil) or
-- the one in pocket `pocket` to `to`. field, x, y, dx, dy.
function D.gateLine(u, inst, pocket, to)
	if not pocket then
		local x, y = D.gateSpot(inst.home)
		local a = D.bearing(inst)
		return inst.home, x, y, cos(a), sin(a)
	end
	local field = Sites().fieldId(inst.id, pocket)
	for _, pc in ipairs(Sites().pocket(inst, pocket).pieces or {}) do
		if pc.type == "gate" and pc.to == to then
			local a = pc.angle or 0
			return field, pc.x or 0, pc.y or 0, cos(a), sin(a)
		end
	end
	local f = Fields[field]
	local x, y = f and f.spawn[1] or 0, f and f.spawn[2] or 0
	local d = math.max(1, sqrt(x * x + y * y))
	return field, x, y, -x / d, -y / d
end
-- The shot that gate gives a ship (D.shot), at the clock.
function D.gateShot(u, inst, pocket, to, clock)
	local field, x, y, dx, dy = D.gateLine(u, inst, pocket, to)
	return D.shot(field, x or 0, y or 0, dx, dy, clock)
end

-- A ship's ride down a deadspace lane, from field `from` to `to`: in at
-- `depart`, on its own line across it (D.lineOf).
function D.ride(from, to, depart, id, v0)
	return { from = from, to = to, depart = depart, v0 = v0, len = D.laneLength(v0), n = D.lineOf(id) }
end
-- When a ride comes out of the far end of its lane.
function D.rideEnd(s) return s.depart + D.laneTime(s.len, s.v0) end

-- Hire r is fired after you through the planet's gate, or a gate in a
-- complex: on no map but the lane's till it comes out of it (A.laneSample).
function D.board(r, from, to, depart, v0)
	r.gateShot = D.ride(from, to, depart, r.id, v0)
	r.gateShot.hire = true
	r.escort, r.escortOffset = nil, nil
	-- (nothing for it to decide till it's out)
	r.nextDecisionAt = D.rideEnd(r.gateShot) + 5
end

-- Your hires on this map that are flying with you, close by as the gate
-- fires you: they go through it right behind you (D.boardHires).
function D.hiresAtGate(game)
	local H = require("src.hires")
	local p = game.player
	local list = {}
	if not p or p.dead then return list end
	local px, py = p.body:getPosition()
	for _, e in ipairs(H.online(game)) do
		local r = H.record(game, e)
		if r and not e.dockState and (r.hireOrder or "follow") == "follow" then
			local x, y = e.body:getPosition()
			if (x - px) ^ 2 + (y - py) ^ 2 < T.hireEscortRange ^ 2 then list[#list + 1] = r.id end
		end
	end
	table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
	return list
end
-- As the flash takes you into the lane to `to`, the hires that were with you
-- at the gate are fired after you, one after another.
function D.boardHires(game, to, v0)
	local list = game.deepHires or D.hiresAtGate(game)
	game.deepHires = nil
	local u = game.universe
	local clock = u.clock or 0
	for i, id in ipairs(list) do
		local r = u.npcs[id]
		if r and alive(r) and require("src.squads").hiredBy(u, r) then
			Live().release(game, id)
			D.board(r, game.fieldId, to, clock + i * T.deepHireGap, v0)
		end
	end
end

-- A ship flying a deadspace lane (A.wake's deepShot) is out of its far end:
-- its record off the lane and into the map ahead. at: where it came out, in
-- that map. Returns true if it's a hire, to fly with you again.
function D.offLane(game, r, at, clock)
	local s = r.gateShot
	if not s then return end
	local u = game.universe
	if s.hire then r.gateShot = nil return true end
	local inst = r.assault and Sites().list(u)[r.assault.site]
	if inst then landed(game, u, r, inst, clock, at) else r.gateShot = nil end
end

function D.install(Game)

-- Each step (src/game.lua): ships the gates fired.
function Game:deepStep()
	self:takeDeepFired()
end

-- NPCs a gate has just fired (src/transit_drivers.lua): off this map and
-- into the lane.
function Game:takeDeepFired()
	if not self.deepFired then return end
	self.deepFired = nil
	local u = self.universe
	for i = #self.entities, 1, -1 do
		local e = self.entities[i]
		local run = e.deepFired and e.gateRun
		if run then
			local r, inst = u.npcs[e.alifeId], Sites().list(u)[run.site]
			if r and inst then shoot(self, u, r, inst, run.to, u.clock or 0, u.clock or 0)
			else self:remove(e) end
		end
	end
end

end

return D
