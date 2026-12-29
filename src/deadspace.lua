--[[
	Acceleration gates and deadspace (docs/world/deadspace.md).

	A gate is a fixed structure in the open space round a planet, one each,
	in the same spot in every world (data/gates.lua). Fly into its approach
	and it holds you at the breech and lists the destinations you know at it
	(src/ui/gate_list.lua). Pick one and it fires you, with the mass drivers'
	own breech and shot (src/transit_drivers.lua), into the coast: T.gateCoast
	seconds of open stars (Fields.coast, game.coast) on a course and at a
	speed the gate sets, with only your heading left to you. Then you arrive
	in the pocket, still moving, along the line its layout keeps clear.
	Every gate inside a complex works the same way, and the way out puts you
	down beside the planet's gate.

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
		radius = T.deepGateRadius, barrel = T.deepGateBarrel, hw = T.deepGateHalfWidth,
		zone = T.deepGateZone, zoneWidth = T.deepGateZoneWidth,
		color = D.COLOR, gate = { deep = planet }, locationId = D.gateNode(planet), name = Gates[planet].name }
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
-- who did what in there:
--   inst.crews[holder] = { at, members = { [npc id] = true }, kills, lost,
--                          entered, here }
-- holder is 'player' (its hires fly on its contract) or the record id of the
-- hunter who signed.

-- The contract's offer, posted again if something swept it off the board.
function D.offer(u, inst)
	if inst.done or not inst.giver then return end
	local Tasks = Tasks()
	local o = inst.offer and Tasks.state(u).offers[inst.offer]
	if not o then
		o = Tasks.post(u, { kind = "complex", source = inst.giver, target = D.gateNode(inst.home), site = inst.id,
			open = true, cap = T.deepCrews, holders = {}, cooldown = 60, amount = 1, creditsPerUnit = inst.pay })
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
	inst.expires = math.max(inst.expires or 0, clock + T.deepSiteLife)
	if id == "player" then inst.known = true end
	return true
end
-- And off again (dropped it, pulled out, or all dead).
function D.drop(u, inst, id)
	local o = inst.offer and Tasks().state(u).offers[inst.offer]
	Tasks().unsign(o, id)
	if inst.crews[id] then inst.crews[id].off = true end
	-- (its hour counts from the last crew still on it)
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
	local c = game.coast
	if c then return c.to.site == inst.id end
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
	local winner = inst.lastKill
	-- (nobody's kill, a rock or the clock: whoever in there shot the most)
	if not winner then
		local best = 0
		for id, c in pairs(inst.crews) do
			if not c.off and c.kills > best then winner, best = id, c.kills end
		end
	end
	if winner and inst.crews[winner].off then winner = nil end
	inst.done, inst.clearedAt, inst.clearedBy = true, clock, winner
	for n = 1, #Sites().template(inst).pockets do
		inst.pockets[n] = inst.pockets[n] or {}
		inst.pockets[n].cleared = true
	end
	local Q = require("src.quests")
	if winner == "player" then
		Q.complexOver(u, inst, "done", nil, game)
		D.grudges(game, u, inst)
	else
		Q.complexOver(u, inst, "failed", winner and "Another crew cleared the complex first" or "The complex was cleared", game)
		if winner then
			local crew = D.aliveCrew(u, inst, winner)
			for _, r in ipairs(crew) do
				require("src.wreck_bounty").payTo(u, inst.giver, inst.pay / #crew, "head", r)
				if inst.crews.player and not inst.crews.player.off then require("src.npc_history").note(u, r, "outraced_you") end
			end
			D.beside(u, inst, winner)
		end
	end
	Tasks().state(u).offers[inst.offer or ""] = nil
	require("src.simulation_history").note(u, "complex_cleared", clock, inst.home, {}, { site = inst.id, by = winner }, inst.giver)
end

-- It closes with its crew still in it: nobody came, or they ran out of time.
-- (src/sites.lua Sites.close; harmless after D.cleared)
function D.closing(u, inst, game)
	if not inst.done then
		inst.done = true
		require("src.quests").complexOver(u, inst, "failed", "The complex closed before anyone cleared it", game)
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
-- A hunter (src/wildcats.lua) takes the contract off the same board and signs
-- on up to T.deepCrewMax - 1 others nearby (its own squad's, if it leads
-- one). They fly to the gate, wait there for each other, and go in.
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
local function hopTime() return T.driverAlign + T.driverFire + T.driverCoast + T.gateCoast end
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

-- Fit for the job: armed, whole, free, and not on somebody else's payroll.
-- (A job it has only set out for doesn't count: this pays better.)
local function ready(u, r)
	local t = r.task
	local loose = not t or t.kind == "site_bounty" or t.kind == "salvage" and t.phase == "prepare"
	return alive(r) and r.workProfile == "bounty_hunter" and loose and not r.suspendedTask and not r.assault and not r.encounter
		and not r.service and not r.worldRecovery and (r.state == "idle" or r.state == "docked" or r.state == "travel")
		and armorShare(r) >= T.hunterReadyHealth and require("src.encounters").profile(r).dps > 0
end
local function join(u, inst, r, holder, clock)
	if r.task then Tasks().release(u, r, "joined a crew", clock) end
	r.task = { id = "complex_crew/" .. r.id .. "/" .. math.floor(clock), kind = "complex_crew", site = inst.id, boss = holder,
		source = inst.giver, target = D.gateNode(inst.home), phase = "hunting", assigned = clock }
	r.taskStatus = nil
	inst.crews[holder].members[r.id] = true
end
-- How much of a fight a list of ships has in it: what it can deal times what
-- it can take. A crew goes in only if it has T.deepDare of the complex's.
local function strength(list)
	local dps, armor = 0, 0
	for _, r in ipairs(list) do
		dps = dps + require("src.encounters").profile(r).dps
		armor = armor + (r.ship and r.ship.armor or 0)
	end
	return dps * armor
end
function D.upTo(u, inst, crew)
	local need = 0
	for n = 1, #Sites().template(inst).pockets do
		need = need + strength(Wildcats().members(u, Sites().fieldId(inst.id, n)))
	end
	return strength(crew) >= need * T.deepDare
end
-- Who boss would take along to inst: itself, then its squad or the nearest
-- free hunters, until they're enough for it. Nil if it can't get enough.
local function raiseCrew(u, inst, boss, clock)
	local S = require("src.squads")
	local crew = { boss }
	if D.upTo(u, inst, crew) then return crew end
	local mine, free = S.of(u, boss), {}
	for _, r in pairs(u.npcs) do
		if r ~= boss and ready(u, r) and (not S.of(u, r) or S.of(u, r) == mine) then
			local far = S.of(u, r) and -1 or Wildcats().hunterDistance(r, inst, clock)
			if far <= T.hunterRangeAU then free[#free + 1] = { r = r, far = far } end
		end
	end
	table.sort(free, function(a, b) return a.far < b.far or a.far == b.far and a.r.id < b.r.id end)
	for _, f in ipairs(free) do
		if #crew >= T.deepCrewMax then return end
		crew[#crew + 1] = f.r
		if D.upTo(u, inst, crew) then return crew end
	end
end

-- Off the job. A holder who dies in there leaves it to its crew.
local function released(u, r, t, reason, clock)
	local inst = Sites().list(u)[t.site]
	if not inst then return end
	local holder = t.boss or r.id
	local c = inst.crews[holder]
	if not c then return end
	if not alive(r) then c.lost = c.lost + 1 end
	if r.id == holder then
		local next_
		for _, m in ipairs(D.aliveCrew(u, inst, holder)) do
			if m ~= r and not next_ and m.task and m.task.kind == "complex_crew" then next_ = m end
		end
		if next_ and not inst.done and (not alive(r) or next_.assault) then
			local o = D.offer(u, inst)
			Tasks().unsign(o, r.id)
			inst.crews[holder], inst.crews[next_.id] = nil, c
			c.members[r.id], c.members[next_.id] = nil, true
			if alive(r) then inst.quit = inst.quit or {}; inst.quit[r.id] = true end
			next_.task.kind, next_.task.boss, next_.task.id = "complex", nil, o.id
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
	Tasks.register("complex_crew", kind({}))
	Tasks.register("complex", kind({
		requires = { capabilities = { "armed" } },
		eligible = function(u, r, o, node, clock)
			local inst = Sites().list(u)[o.site]
			-- (once a crew has given up on one it doesn't go back)
			if not inst or inst.done or inst.crews[r.id] or inst.quit and inst.quit[r.id] then return false end
			if (r.deepLook or 0) > clock then return false end
			local q = require("src.squads").of(u, r)
			if q and q.leader ~= r.id then return false end
			if Wildcats().hunterDistance(r, inst, clock) > T.hunterRangeAU then return false end
			if require("src.encounters").profile(r).dps <= 0 then return false end
			return armorShare(r) >= T.hunterReadyHealth
		end,
		feasible = function(u, r, o, node, clock) return G().live(node, o.target, clock) ~= nil end,
		score = function(u, r, o, node, clock)
			local inst = Sites().list(u)[o.site]
			-- (one another crew is after looks worth having: it's a race)
			return -(inst and Wildcats().hunterDistance(r, inst, clock) or 0) * 10 + Tasks.holderCount(o) * T.deepRivalPull
		end,
		prepare = function(u, r, t, node, clock)
			local inst = Sites().list(u)[t.site]
			if not inst then return false end
			local crew = raiseCrew(u, inst, r, clock)
			if not crew then r.deepLook = clock + T.deepLookAgain return false end
			if not D.sign(u, inst, r.id, clock) then return false end
			t.phase = "hunting"
			inst.crews[r.id].members[r.id] = true
			for i = 2, #crew do
				local m = crew[i]
				join(u, inst, m, r.id, clock)
				m.nextDecisionAt = nil
				if m.state ~= "travel" then m.untilTime = clock end
			end
			return true
		end,
	}))
end

-- r is on a shot: into pocket `to` of inst, or "exit". It is on no map until
-- D.land puts it down.
local function shoot(game, u, r, inst, to, clock)
	Live().release(game, r.id)
	local was = r.assault
	local n = to == "exit" and was.pocket or to
	local f = Fields[Sites().fieldId(inst.id, n)]
	r.assault = { site = inst.id, pocket = n, deep = true, x = f.spawn[1], y = f.spawn[2],
		since = was and was.since or clock, hop = clock + hopTime(), out = to == "exit" or nil, reason = was and was.reason,
		beside = was and was.beside, saved = was and was.saved }
	r.area = Sites().fieldId(inst.id, n); r.state = "assault"
	r.route = {}; r.index = 1; r.node = nil; r.transit = nil; r.encounter = nil; r.driverState = nil; r.queue = nil
	r.pose, r.offset, r.savedOnline, r.docking, r.action = nil, nil, nil, nil, nil
	r.taskStatus = "in deadspace"
	require("src.alife_trace").note(r, clock, "wildcat", "shot to " .. inst.id .. " " .. tostring(to))
end

-- The shot lands. In a map you're in it comes out of the coast in sight of
-- you, the way you do.
local function land(game, u, r, inst, clock)
	local g = r.assault
	local to = g.out and { planet = inst.home } or { site = inst.id, pocket = g.pocket }
	local x, y, a = D.arrival(u, to)
	-- (each to its own line)
	local k = (tonumber(tostring(r.id):match("%d+$")) or 0) % 5 - 2
	x, y = x - sin(a) * k * 260, y + cos(a) * k * 260
	local field = D.fieldOf(to)
	local here = Fields.holds(game, field) and not game.coast
	if g.out then
		local reason = g.reason or "completed"
		Wildcats().endAssault(game, u, r, reason)
		if here and game.player and not game.player.dead then
			local px, py = game.player.body:getPosition()
			here = (px - x) ^ 2 + (py - y) ^ 2 < T.deepSeen ^ 2
		end
	else
		g.hop, g.x, g.y, g.landed = nil, x, y, clock
		r.taskStatus = "clearing a complex"
		local c = inst.crews[D.crewOf(u, inst, r.id) or ""]
		if c then c.entered = c.entered or clock end
		-- (nobody saw it come in: by now it's in among them)
		if not here and Wildcats().held(u, field) then g.x, g.y = Wildcats().assaultSpot(u, inst, g.pocket, r) end
	end
	if here then
		local v = T.deepArriveSpeed
		require("src.alife").wake(game, r, { x = x, y = y, a = a, vx = cos(a) * v, vy = sin(a) * v, w = 0, clock = clock })
	end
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
					if r ~= boss and alive(r) and S.of(u, r) == q and there(r) and not c.members[r.id] and #D.aliveCrew(u, inst, id) < T.deepCrewMax then
						Tasks().release(u, r, "into the complex", clock)
						if not r.task then join(u, inst, r, id, clock) end
					end
				end
			end
			local here, waiting = {}, false
			for _, r in ipairs(D.aliveCrew(u, inst, id)) do
				if there(r) then here[#here + 1] = r else waiting = true end
			end
			local late = clock - c.here >= T.deepMuster
			if (late or not waiting) and D.upTo(u, inst, here) then
				c.go = true
				for _, r in ipairs(D.aliveCrew(u, inst, id)) do
					if not there(r) then Tasks().release(u, r, "left behind", clock) end
				end
			elseif late then
				-- (nobody else came, and it won't try this on its own)
				Tasks().release(u, boss, "too few for it", clock)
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
			if clock >= g.hop then land(game, u, r, inst, clock) end
		else by[g.pocket] = by[g.pocket] or {}; table.insert(by[g.pocket], r) end
	end
	for n = 1, last do
		local field = Sites().fieldId(inst.id, n)
		local list = by[n]
		if list and inst.done then
			for _, r in ipairs(list) do through(game, u, r, inst, "exit", clock) end
		elseif list and not W.held(u, field) then
			-- (they reload out of the wrecks before going on: a full load of
			-- rounds is less than one pocket's fight offline)
			for _, r in ipairs(list) do
				if not r.assault.moveAt and not Live().awake(game, r.id) then require("src.supplies").provision(r) end
			end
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
-- (Hires.place) and comes in after you.
local function lateHires(game, u, clock)
	local p = game.player
	local home = not game.coast and p and not p.dead and D.homeOf(game)
	if not home then return end
	local gate = L().canonical(D.gateNode(home))
	for _, r in ipairs(require("src.squads").hires(u)) do
		if alive(r) and not r.escort and (r.hireOrder or "follow") == "follow" and (r.state == "idle" or r.state == "docked")
			and r.node and L().canonical(r.node) == gate and not Live().awake(game, r.id) then
			r.gateHop = r.gateHop or clock + hopTime()
			if clock >= r.gateHop then
				local id, n = Sites().of(game.fieldId)
				local x, y, a = D.arrival(u, { site = id, pocket = n })
				local px, py = p.body:getPosition()
				local v = T.deepArriveSpeed
				if require("src.alife").wake(game, r, { x = x, y = y, a = a, vx = cos(a) * v, vy = sin(a) * v, w = 0, clock = clock }) then
					r.escort, r.escortOffset = true, { x = x - px, y = y - py, a = a }
				end
				r.gateHop = nil
			end
		else r.gateHop = nil end
	end
end

-- Each A-Life tick (src/alife_game.lua).
function D.tick(game, clock)
	if game.preview or game.sideScene then return end
	local u = game.universe
	keepStocked(game, u, clock)
	lateHires(game, u, clock)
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
-- a gate's shot.
function D.homeOf(game)
	local c = game.coast
	if c then
		local inst = c.to.site and Sites().list(game.universe)[c.to.site]
		return c.to.planet or inst and inst.home or c.from
	end
	local id = Sites().of(game.fieldId)
	local inst = id and Sites().list(game.universe)[id]
	return inst and inst.deep and inst.home or nil
end

-- A pocket keeps rock off the line you come in on and away from its gates.
function D.keepOut(game, pk)
	local list = game.rockKeepOut or {}
	game.rockKeepOut = list
	local x, y = pk.spawn[1], pk.spawn[2]
	local d = sqrt(x * x + y * y)
	-- (from outside the edge to a little past the middle)
	for s = -2000, d + 2500, 700 do list[#list + 1] = { x * (1 - s / d), y * (1 - s / d), 900 } end
	for _, pc in ipairs(pk.pieces or {}) do
		if pc.type == "gate" then
			-- (its approach is behind the breech)
			local c, s = cos(pc.angle or 0), sin(pc.angle or 0)
			for back = -600, T.gateZone + 900, 500 do list[#list + 1] = { pc.x - c * back, pc.y - s * back, 700 } end
		end
	end
end

-- The coast --------------------------------------------------------------------

-- A destination is { site = id, pocket = n } or { planet = id }: the field it
-- is in, or nil once it's gone.
function D.fieldOf(to)
	local id = to.site and Sites().fieldId(to.site, to.pocket) or to.planet
	return Fields[id] and id or nil
end

-- Where you come out: x, y and the heading you arrive on. A pocket: in from
-- its edge along the line kept clear. A planet: down past the side of its
-- gate, clear of the way in, so it doesn't catch you again.
function D.arrival(u, to)
	if to.site then
		local f = Fields[Sites().fieldId(to.site, to.pocket)]
		if not f then return end
		local x, y = f.spawn[1], f.spawn[2]
		return x, y, math.atan2(-y, -x)
	end
	local x, y, a = D.gateSpot(to.planet)
	if not x then return end
	local out, side = T.deepGateReturn, T.deepGateReturnSide
	return x + cos(a) * out - sin(a) * side, y + sin(a) * out + cos(a) * side, a + pi
end

-- What a save made mid-coast says: the place it's firing you to, as if you
-- had just come out there (src/world.lua).
function D.saveFrame(game)
	local c = game.coast
	if not c then return end
	local to = D.fieldOf(c.to) and c.to or { planet = c.from }
	local x, y, a = D.arrival(game.universe, to)
	if not x then return end
	local v = T.deepArriveSpeed * 0.3
	return D.fieldOf(to), { x = x, y = y, angle = a, vx = cos(a) * v, vy = sin(a) * v }
end

function D.install(Game)

-- Your hires on this map that are following you go through the gate behind
-- you, however far back they are, and come out on your wing
-- (src/hires.lua wakes them there: r.escortOffset).
local function bringHires(game)
	local H = require("src.hires")
	local p, n = game.player, 0
	local a = p.body:getAngle()
	for _, e in ipairs(H.online(game)) do
		local r = H.record(game, e)
		if r and not e.dockState and (r.hireOrder or "follow") == "follow" then
			n = n + 1
			local side = (n % 2 == 1 and 1 or -1) * math.ceil(n / 2) * 420
			local back = -math.ceil(n / 2) * 320
			r.escort = true
			r.escortOffset = { x = cos(a) * back - sin(a) * side, y = sin(a) * back + cos(a) * side, a = a }
		end
	end
end

-- Fired from a gate (its launch is done): out into the coast toward `to`.
-- The map there is built a slice at a time while you fly (Game:stageField).
function Game:startDeepCoast(to)
	local u = self.universe
	local here = require("src.sites").of(self.fieldId)
	local from = self.fieldId
	if here then local inst = Sites().list(u)[here]; from = inst and inst.home or to.planet or Fields.start end
	if not D.fieldOf(to) then to = { planet = Gates[from] and from or "earth" } end
	local _, _, heading = D.arrival(u, to)
	local p = self.player
	bringHires(self)
	local rec = require("src.ship").record(p)
	local carry = self:carryFlight(p)
	local v = T.gateCoastSpeed
	-- (the white-out off the muzzle hides the cut, and that the course out
	-- there is already the one you'll arrive on)
	self.flash = { t = 0, life = 0.8, peak = 1 }
	self:loadField("coast", { player = rec, quiet = true,
		at = { x = 0, y = 0, angle = heading, vx = cos(heading) * v, vy = sin(heading) * v } })
	p = self.player
	self:restoreFlight(p, carry, 0, 0)
	p.coasting, p.driverProtected = true, true
	self.coast = { to = to, from = from, heading = heading, t = 0, stage = self:stageField(D.fieldOf(to)) }
end

-- Each step of the coast: the gate has your course and speed, you have your
-- heading. It runs a little long if the map ahead isn't built yet.
function Game:updateDeepCoast(dt)
	self:takeDeepFired()
	local c = self.coast
	if not c or self.sideScene then return end
	local p = self.player
	c.t = c.t + dt
	local ready = Game.advanceStage(c.stage, T.laneStageBudget)
	if not p or p.dead then return end
	local v = T.gateCoastSpeed
	p.body:setLinearVelocity(cos(c.heading) * v, sin(c.heading) * v)
	p.coasting = true
	-- (your hires went in with you: the same shot carries them)
	for _, e in ipairs(require("src.hires").online(self)) do
		e.body:setLinearVelocity(cos(c.heading) * v, sin(c.heading) * v)
		e.coasting = true
	end
	if c.t >= T.gateCoast and (ready or c.t >= T.gateCoast + T.gateCoastWait) then self.pendingCoastEnd = true end
end

-- NPCs a gate has just fired (src/transit_drivers.lua): off this map.
function Game:takeDeepFired()
	if not self.deepFired then return end
	self.deepFired = nil
	local u = self.universe
	for i = #self.entities, 1, -1 do
		local e = self.entities[i]
		local run = e.deepFired and e.gateRun
		if run then
			local r, inst = u.npcs[e.alifeId], Sites().list(u)[run.site]
			local gx, gy = e.body:getPosition()
			self:spark(gx, gy, 16, D.COLOR)
			if r and inst then shoot(self, u, r, inst, run.to, u.clock or 0)
			else self:remove(e) end
		end
	end
end

-- Out of the coast and into the map ahead.
function Game:endDeepCoast()
	local c = self.coast
	local p = self.player
	if not c or not p or p.dead then return end
	local u = self.universe
	local to = c.to
	local scene
	if D.fieldOf(to) then
		while not Game.advanceStage(c.stage, 1) do end
		scene = c.stage.scene
	else
		-- it closed while you were on your way: back to the gate you left
		to = { planet = c.from }
	end
	local x, y, a = D.arrival(u, to)
	local v = T.deepArriveSpeed
	local at = { x = x, y = y, angle = a + (p.body:getAngle() - c.heading), vx = cos(a) * v, vy = sin(a) * v }
	local spin = p.body:getAngularVelocity()
	bringHires(self)
	local rec = require("src.ship").record(p)
	local carry = self:carryFlight(p)
	local bx, by = self.camera.backgroundX or 0, self.camera.backgroundY or 0
	local cx, cy = self.camera.x, self.camera.y
	if scene then scene.time = self.time end
	self.flash = { t = 0, life = 0.6, peak = 0.85 }
	self:loadField(D.fieldOf(to), { player = rec, at = at, prepared = scene })
	p = self.player
	p.body:setAngularVelocity(spin)
	self:restoreFlight(p, carry, 0, 0)
	-- (the stars stay where they were behind you)
	self.camera.backgroundX = bx + cx - self.camera.x
	self.camera.backgroundY = by + cy - self.camera.y
	self:shake(0.5)
	p.coasting, p.glide = true, T.deepGlide
	p.driverCooldown = T.driverCooldown
end

end

return D
