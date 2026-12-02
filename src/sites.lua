--[[
	Sites: instanced places off the map (data/sites.lua).

	A site is spawned from a template into universe.sites under its own
	instance id, near a home planet. Each of its pockets becomes a field
	(Fields["site/<inst>/<n>"], instance = true) built from the template's
	pieces. A mass driver can fire you to pocket 1 (the orrery shows the
	site as a diamond in the site's colour, src/ui/orrery.lua); inside,
	acceleration gates fire you from pocket to pocket, and an exit gate
	sends you back out of the driver you came from.

	Saved per site: which pockets are cleared, where you came in from, and
	when it closes. Containers and wrecks in each pocket persist like any
	other area's (src/persistence.lua).

	Added to Game by src/game.lua: require("src.sites").install(Game).
]]

local data = require("src.data")
local Fields = require("src.fields")
local T = require("src.tuning")

local Sites = {}
local cos, sin, pi, sqrt, random = math.cos, math.sin, math.pi, math.sqrt, love.math.random


function Sites.fieldId(instId, n) return ("site/%s/%d"):format(instId, n) end
-- A hideout site's one pocket is also a body of its planet's system space,
-- at the spot it picked when it opened (inst.spot: bearing at clock 0 and
-- distance; Fields.hideoutSpot). Fields is shared by every universe this
-- run opens (a new game, a load, the tests' fresh worlds), so the hideouts
-- in it are put right for u's sites whenever u changes or a site opens or
-- closes, and the route thread is told the same.
local function hideoutList(u)
	local list = {}
	for _, inst in pairs(Sites.list(u)) do
		local def = Sites.template(inst)
		if def and def.hideout and inst.spot and T.systemSpace[inst.home] then
			list[#list + 1] = { Sites.fieldId(inst.id, 1), inst.home, inst.spot[1], inst.spot[2], inst.id, Sites.name(inst) }
		end
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	return list
end
function Sites.syncHideouts(u)
	Sites.boundFor = u
	local list = hideoutList(u)
	Fields.setHideouts(list)
	require("src.worker").ask("hideouts", { list }, function() end)
end
function Sites.bindHideouts(u)
	if Sites.boundFor ~= u then Sites.syncHideouts(u) end
end
-- The hideout spots taken off planet home in u.
local function taken(u, home)
	local out = {}
	for _, inst in pairs(Sites.list(u)) do
		if inst.home == home and inst.spot then out[#out + 1] = inst.spot end
	end
	return out
end
-- Is there room for another hideout off planet home in u?
function Sites.freeHideout(u, home)
	return Fields.hideoutSpot(home, random, taken(u, home)) ~= nil
end
-- A site in a hideout out in its planet's system space: flown to, not
-- fired to by the mass driver.
function Sites.flown(inst)
	local def = Sites.template(inst)
	return def ~= nil and def.hideout == true
end

-- The site and pocket a field id belongs to.
function Sites.of(fieldId)
	local f = Fields[fieldId]
	return f and f.site, f and f.pocket
end

function Sites.list(u)
	u.sites = u.sites or {}
	return u.sites
end

function Sites.template(inst) return data.sites[inst.template] end

-- Make the fields for one site's pockets.
function Sites.register(inst)
	local def = Sites.template(inst)
	if not def then return false end
	if def.hideout then
		-- (its map comes and goes with the space: Sites.syncHideouts)
		return true
	end
	for n, pk in ipairs(def.pockets) do
		local id = Sites.fieldId(inst.id, n)
		local field = {
			instance = true, site = inst.id, pocket = n,
			name = pk.name or def.name, radius = pk.radius or 21000,
			spawn = pk.spawn or { 0, (pk.radius or 21000) * 0.4 },
			stationIds = {}, buoyIds = {}, locations = {},
		}
		field.build = function(game) Sites.build(game, inst, n) end
		Fields[id] = field
	end
	return true
end

function Sites.unregister(inst)
	local def = Sites.template(inst)
	if def and def.hideout then return end
	for n = 1, def and #def.pockets or 0 do Fields[Sites.fieldId(inst.id, n)] = nil end
end

-- Put every saved site's fields back (after loading a save). Sites from
-- before wildcat crews (no inst.crew) close: their garrisons are gone.
-- Bumped when wild templates change shape (2: an approach pocket first).
Sites.LAYOUT = 3   -- 3: wildcats live in hideouts
function Sites.restore(u)
	-- (a hideout from before they were picked spots: one of the fixed
	-- hideout maps, inst.area. It gets a spot, and its crew and pocket move
	-- with it.)
	for _, inst in pairs(Sites.list(u)) do
		local def = Sites.template(inst)
		if def and def.hideout and not inst.spot then
			local a, d = Fields.hideoutSpot(inst.home, random, taken(u, inst.home))
			if a then
				inst.spot = { a, d }
				local old, new = inst.area, Sites.fieldId(inst.id, 1)
				if old then
					local function moved(id)
						if type(id) ~= "string" then return id end
						if id == old then return new end
						if id:sub(1, #old + 1) == old .. "/" then return new .. id:sub(#old + 1) end
						return id
					end
					if u.areas and u.areas[old] then u.areas[new], u.areas[old] = u.areas[old], nil end
					for _, r in pairs(u.npcs or {}) do
						if r.garrison then r.garrison.field = moved(r.garrison.field) end
						r.area, r.node = moved(r.area), moved(r.node)
						for i, id in ipairs(r.route or {}) do r.route[i] = moved(id) end
					end
					for _, w in pairs(u.alifeWrecks or {}) do w.area = moved(w.area) end
				end
				inst.area = nil
			else
				inst.done = true
			end
		end
	end
	Sites.syncHideouts(u)
	for _, inst in pairs(Sites.list(u)) do Sites.register(inst) end
	for _, inst in pairs(Sites.list(u)) do
		local def = Sites.template(inst)
		-- (a wild site from before approaches: its crew sits in the wrong pockets)
		if not inst.crew and Sites.hasCrew(inst) then Sites.close(u, inst)
		elseif def and inst.crew and inst.layout ~= Sites.LAYOUT and not inst.done then
			-- (a wild site from before approaches: its crew sits in the wrong
			-- pockets. It's finished, and closes once you're not in it.)
			inst.done = true
		end
	end
end

-- Does a template put a crew in it (any enemies piece)?
function Sites.hasCrew(inst)
	local def = Sites.template(type(inst) == "table" and inst or { template = inst })
	for _, pk in ipairs(def and def.pockets or {}) do
		for _, pc in ipairs(pk.pieces or {}) do if pc.type == "enemies" then return true end end
	end
	return false
end

-- A new site from template `templateId`. opts: home, lifetime, discovered.
function Sites.spawn(u, templateId, opts)
	opts = opts or {}
	local def = assert(data.sites[templateId], "unknown site " .. tostring(templateId))
	local home = opts.home or def.home
	if type(home) == "table" then home = home[random(1, #home)] end
	home = Fields.orbits[home] and home or "earth"
	-- (a hideout site needs a spot out in its planet's system space)
	local spot
	if def.hideout then
		local a, d = Fields.hideoutSpot(home, random, taken(u, home))
		if not a then return nil end
		spot = { a, d }
	end
	u.nextSiteId = (u.nextSiteId or 0) + 1
	local id = ("%s_%d"):format(templateId, u.nextSiteId)
	local life = opts.lifetime or def.lifetime
	local inst = { id = id, template = templateId, home = home, bearing = random() * pi * 2,
		spawned = u.clock or 0, expires = life and (u.clock or 0) + life or nil,
		discovered = opts.discovered or not def.hidden, pockets = {}, hoard = {}, layout = Sites.LAYOUT, spot = spot }
	Sites.list(u)[id] = inst
	Sites.register(inst)
	if spot then Sites.syncHideouts(u) end
	-- its wildcat crew, rolled once (src/wildcats.lua)
	require("src.wildcats").roll(u, inst)
	return inst
end

-- Close a site: its fields and saved pockets go.
-- Ships whose place or route runs through a hideout about to close. Its
-- locations go with it, so each one drops its work while they still exist
-- (stranded), then starts over from its planet the way a changed world
-- layout is reconciled (rehome, src/world_reconcile.lua).
local function stranded(u, h)
	local inside, door = h .. "/", "/to_" .. h
	local function gone(id)
		return type(id) == "string" and (id == h or id:sub(1, #inside) == inside or id:sub(-#door) == door)
	end
	local out, clock = {}, u.clock or 0
	for _, r in pairs(u.npcs or {}) do
		local hit = r.area == h or gone(r.node)
		for _, id in ipairs(r.route or {}) do hit = hit or gone(id) end
		-- (a ship off for fuel or repairs comes back to the route it saved)
		local saved = r.service and r.service.saved
		if saved then
			local stale = gone(saved.node)
			for _, id in ipairs(saved.route or {}) do stale = stale or gone(id) end
			if stale then r.service, hit = nil, true end
		end
		if hit then
			out[#out + 1] = r
			if r.state ~= "dead" and r.state ~= "escaped" then
				require("src.tasks").release(u, r, "site closed", clock)
				require("src.npc_actions").cancel({ u = u, r = r, clock = clock }, "site closed")
			end
		end
	end
	return out
end
local function rehome(u, list, h, planet)
	for _, r in ipairs(list) do
		if r.area == h then r.area = planet end
		if r.state ~= "dead" and r.state ~= "escaped" then
			r.pose, r.offset = nil, nil
			require("src.world_reconcile").begin(u, r, u.clock or 0, require("src.alife").start)
		end
	end
end

function Sites.close(u, inst, game)
	require("src.wildcats").disband(u, inst.id, game)
	require("src.wildcats").closeSalvage(u, inst)
	for n = 1, #(Sites.template(inst) or { pockets = {} }).pockets do
		if u.areas then u.areas[Sites.fieldId(inst.id, n)] = nil end
	end
	local h = inst.spot and Sites.fieldId(inst.id, 1)
	local strays = h and stranded(u, h)
	Sites.unregister(inst)
	Sites.list(u)[inst.id] = nil
	if h then
		Sites.syncHideouts(u)
		rehome(u, strays, h, inst.home)
	end
end

-- Close expired and finished sites, except the one you're in (it closes
-- once you leave).
function Sites.prune(u, here, game)
	local inside = Sites.of(here)
	-- (nor one whose hideout is loaded beside you out in its system space)
	local sides = game and game.space and game.space.sides or {}
	for id, inst in pairs(Sites.list(u)) do
		-- (a cleared site stays open while it's a salvage area: src/wildcats.lua)
		local W = require("src.wildcats")
		local gone = not Sites.template(inst) or (inst.expires and (u.clock or 0) >= inst.expires)
			or inst.done and not W.salvageOpen(u, inst)
		if gone and id ~= inside and not sides[Sites.fieldId(id, 1)] then Sites.close(u, inst, game) end
	end
end

-- Wildcat sites come and go on their own (src/wildcats.lua): every
-- T.siteSpawnEvery one may open near a planet with traffic and a station
-- to pay for it, up to T.sitesPerPlanet each and T.sitesMax in all. They
-- open on the driver from the start.
function Sites.wildTemplates()
	local out = {}
	for _, id in ipairs(data.list.sites) do if data.sites[id].wild then out[#out + 1] = id end end
	return out
end
function Sites.homes()
	local out = {}
	local Dark = require("src.dark")
	for _, area in ipairs(Fields.list) do
		local f = Fields[area]
		if Fields.orbits[area] and not Dark.isDarkArea(area) and f.driverId and f.alifeSecurity
			and require("src.wreck_bounty").payer(area) then out[#out + 1] = area end
	end
	return out
end
-- How many more wildcats the sites need for their share of the population.
-- (Hunters are counted on their own: they follow the wildcats, so they
-- must not crowd sites out. src/wildcats.lua hunter budget)
function Sites.shortfall(u)
	local living, wild = 0, 0
	for _, r in pairs(u.npcs or {}) do
		if r.state ~= "dead" and r.state ~= "escaped" then
			if r.populationGroup ~= "hunter" then living = living + 1 end
			if r.wildcat then wild = wild + 1 end
		end
	end
	return math.ceil(T.siteShare * living) - wild
end
function Sites.tick(game, clock)
	local u = game.universe
	if game.preview or game.sideScene then return end
	Sites.bindHideouts(u)
	if clock >= (u.sitePruneNext or 0) then
		u.sitePruneNext = clock + 30
		Sites.prune(u, game.fieldId, game)
	end
	-- (a save from before sites were public: show its hidden ones)
	if not u.sitesPublic then
		u.sitesPublic = true
		for _, inst in pairs(Sites.list(u)) do
			local def = Sites.template(inst)
			if def and def.wild and not inst.done then inst.discovered = true end
		end
	end
	if clock < (u.siteSpawnNext or 0) then return end
	-- the first look (a new world or a save without them) fills the share
	-- at once; after that one site at a time
	local burst = u.siteSpawnNext == nil and T.sitesMax or 1
	u.siteSpawnNext = clock + T.siteSpawnEvery * (0.7 + 0.6 * random())
	local made
	for _ = 1, burst do
		if Sites.shortfall(u) <= 0 then break end
		local open, per = 0, {}
		for _, inst in pairs(Sites.list(u)) do
			local def = Sites.template(inst)
			if def and def.wild and not inst.done then open = open + 1; per[inst.home] = (per[inst.home] or 0) + 1 end
		end
		if open >= T.sitesMax then break end
		local homes = {}
		for _, area in ipairs(Sites.homes()) do if (per[area] or 0) < T.sitesPerPlanet and Sites.freeHideout(u, area) then homes[#homes + 1] = area end end
		local wild = Sites.wildTemplates()
		if #homes == 0 or #wild == 0 then break end
		made = Sites.spawn(u, wild[random(#wild)], { home = homes[random(#homes)] }) or made
	end
	return made
end

function Sites.timeLeft(u, inst)
	if not inst.expires then return nil end
	return math.max(0, inst.expires - (u.clock or 0))
end

-- What the orrery shows: open, discovered sites, sorted by name.
function Sites.visible(u)
	local out = {}
	for _, inst in pairs(Sites.list(u)) do
		local def = Sites.template(inst)
		if def and inst.discovered and not inst.done and (Sites.timeLeft(u, inst) or 1) > 0 then out[#out + 1] = inst end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- Mark a hidden site found (a mission, a scan, a tip-off): it joins the
-- driver's Destinations pane and the orrery. Returns true if it was new.
function Sites.discover(u, inst)
	if inst.discovered then return false end
	inst.discovered, inst.discoveredAt = true, u.clock or 0
	return true
end

-- The driver's Destinations pane: open sites split into instances (on
-- the public list) and discoveries (hidden templates the player found).
function Sites.destinations(u)
	local instances, found = {}, {}
	for _, inst in ipairs(Sites.visible(u)) do
		local def = Sites.template(inst)
		if not Sites.flown(inst) then table.insert(def.hidden and found or instances, inst) end
	end
	return instances, found
end

-- Where a site is, in AU from the Sun: a little way off its home planet,
-- riding round with it.
function Sites.position(inst, clock)
	local x, y = Fields.orbitPos(inst.home, clock)
	return x + cos(inst.bearing) * 0.25, y + sin(inst.bearing) * 0.25
end

-- Where any map is, in AU from the Sun: a planet on its orbit, a moon on
-- its planet, a site's pocket wherever its site is.
function Sites.mapPosition(u, id, clock)
	if Fields.orbits[id] then return Fields.orbitPos(id, clock) end
	local moon = Fields.moons and Fields.moons[id]
	if moon then return Fields.orbitPos(moon.parent, clock) end
	local inst = Sites.of(id) and Sites.list(u)[Sites.of(id)]
	if inst then return Sites.position(inst, clock) end
end

-- How long the lane is between a site and map `from`: the same length a
-- planet-to-planet lane of that distance gets (Fields.laneLength), so a
-- site across the system is a longer trip than one next door. Also the
-- distance, in AU, for the lane's progress bar.
function Sites.laneLength(u, inst, from, clock)
	local ax, ay = Sites.mapPosition(u, from, clock)
	if not ax then return T.siteLaneLength, 0 end
	local bx, by = Sites.position(inst, clock)
	local au = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
	return Fields.laneLength(au), au
end

function Sites.fare(inst)
	local def = Sites.template(inst)
	return def and def.fare or T.siteFare or 200
end

function Sites.name(inst)
	local def = Sites.template(inst)
	return def and def.name or inst.id
end

function Sites.color(inst)
	local def = Sites.template(inst)
	return def and def.color or { 0.6, 0.8, 1 }
end

-- Building a pocket ------------------------------------------------------------

local function around(piece, game)
	if piece.x then
		local r = piece.r or 0
		local a, d = random() * pi * 2, random() * r
		return piece.x + cos(a) * d, piece.y + sin(a) * d
	end
	return game:spawnPoint(900, game.arenaRadius - 1500)
end

local builders = {}

function builders.rocks(game, pc) game:spawnAsteroids(pc.count or 40, pc.minD) end

function builders.giant(game, pc) game:spawnGiantAsteroid(pc.x or 0, pc.y or 0, pc.r or 1200) end

function builders.station(game, pc, ctx)
	local st = game:spawnStation(pc.station, pc.x or 0, pc.y or 0, pc.spin or 0.02, false)
	if pc.name then st.name = pc.name end
end

-- Site enemies are the site's wildcat crew (src/wildcats.lua), rolled
-- when it spawned: whoever is at their posts in this pocket comes online
-- through A-Life like any other NPC. Nobody new is placed here.
function builders.enemies(game, pc, ctx)
	if ctx.n and not ctx.settled then
		ctx.settled = true
		require("src.wildcats").settle(game, ctx.inst, ctx.n)
	end
end

function builders.containers(game, pc, ctx)
	-- containers persist with the pocket, so only the first visit places them
	if ctx.restored then return end
	local zone = pc.x and { x = pc.x, y = pc.y, r = pc.r or 400 } or "field"
	require("src.spawn").entry(game, { item = pc.item, container = pc.container, count = pc.count, loot = pc.loot, zone = zone })
end

function builders.spawnSet(game, pc, ctx)
	if ctx.restored then return end
	require("src.spawn").place(game, pc.id, pc.minD)
end

-- A gate's place round its pocket: the template's spot, swung round the
-- centre to a bearing of its own for this site and pocket. Each pocket
-- turns a golden angle (about 137 degrees) on from the last, from the
-- site's own bearing, give or take a little, so a site's gates never all
-- face one way and no two sites lay out alike.
local GOLDEN = pi * (3 - math.sqrt(5))
local function gateBearing(inst, n, k)
	local h = 0
	for i = 1, #inst.id do h = (h * 31 + inst.id:byte(i)) % 2147483647 end
	local rng = love.math.newRandomGenerator(h + n * 7919 + k * 104729)
	return inst.bearing + n * GOLDEN + (rng:random() - 0.5) * 0.6
end
function builders.gate(game, pc, ctx)
	local x, y = pc.x or 0, pc.y or 0
	local d = math.sqrt(x * x + y * y)
	if d > 0 and not pc.angle then
		ctx.gates = (ctx.gates or 0) + 1
		local a = gateBearing(ctx.inst, ctx.n, ctx.gates)
		local q = {}
		for k, v in pairs(pc) do q[k] = v end
		q.x, q.y = cos(a) * d, sin(a) * d
		pc = q
	end
	return game:spawnSiteGate(ctx.inst, ctx.n, pc)
end

function Sites.builders() return builders end

function Sites.build(game, inst, n)
	local def = Sites.template(inst)
	local pk = def.pockets[n]
	inst.pockets[n] = inst.pockets[n] or {}
	local ctx = { inst = inst, n = n, state = inst.pockets[n], restored = game.restoringArea ~= nil }
	local exit = false
	for _, pc in ipairs(pk.pieces or {}) do
		local b = builders[pc.type]
		local made = b and b(game, pc, ctx)
		if pc.type == "gate" and pc.to == "exit" then
			exit = true
			-- (pocket 1's way home goes beside you as you arrive: Game:updateSites)
			if n == 1 and type(made) == "table" then made.autoExit = true end
		end
	end
	if n == 1 and not exit and not def.hideout then
		local sx, sy = game.field.spawn[1], game.field.spawn[2]
		local g = game:spawnSiteGate(inst, n, { to = "exit", x = sx + 900, y = sy + 300 })
		g.autoExit = true
	end
end

-- Debug panel: spawn a site from any template, warp into an open one.
function Sites.panel(game, Slab)
	local u = game.universe
	Slab.Text("Spawn a site (shows on the driver's orrery)")
	for _, id in ipairs(data.list.sites) do
		local def = data.sites[id]
		if Slab.Button(("Spawn %s (%s)"):format(def.name, def.kind or "site"), { W = 290 }) then
			local inst = Sites.spawn(u, id, { discovered = true })
			game:toast(("%s NEAR %s"):format(def.name:upper(), Fields[inst.home].name:upper()), 2)
		end
	end
	Slab.Separator()
	for _, inst in ipairs(Sites.visible(u)) do
		if Slab.Button(("Warp into %s near %s"):format(Sites.name(inst), Fields[inst.home].name), { W = 290 }) then game:enterSite(inst.id) end
	end
	local id, n = Sites.of(game.fieldId)
	if id then
		Slab.Text(("In %s, pocket %d"):format(id, n))
		if Slab.Button("Clear pocket enemies", { W = 290 }) then game:clearEnemies() end
	end
end

-- Gates ------------------------------------------------------------------------

function Sites.install(Game)

-- An acceleration gate: a small mass driver with one target, pre-aimed
-- (the piece's angle, else pointing out from the pocket's middle). Fly
-- up its runway and it tractors you in and fires you down a short lane to
-- the next pocket, or back to the driver you came in by. A locked one
-- won't take you (Game:gateOpen).
function Game:spawnSiteGate(inst, n, pc)
	local x, y = pc.x or 0, pc.y or 0
	local a = pc.angle or ((x ~= 0 or y ~= 0) and math.atan2(y, x) or -pi / 2)
	local barrel = T.gateBarrel
	-- the piece's x, y is the breech; the body sits mid-barrel
	local body = love.physics.newBody(self.world, x + cos(a) * barrel / 2, y + sin(a) * barrel / 2, "kinematic")
	local def = Sites.template(inst)
	local g = { kind = "driver", invulnerable = true, id = self:nextId(), body = body, angle = a,
		radius = T.gateRadius, barrel = barrel, hw = T.gateHalfWidth, zone = T.gateZone, zoneWidth = T.gateZoneWidth,
		color = def.color, site = inst.id, pocket = n, unlock = pc.unlock,
		warning = pc.warning and (def.warning or "No way back through this gate until every hostile beyond it is beaten.") or nil,
		gate = { site = inst.id, pocket = n, to = pc.to },
		name = pc.name or (pc.to == "exit" and "Return gate" or "Acceleration gate") }
	body:setUserData(g)
	table.insert(self.entities, g)
	return g
end

-- Is a gate open? Says why not, if it isn't.
function Game:gateOpen(g)
	local u = g.unlock
	if not u then return true end
	local state = (Sites.list(self.universe)[g.site] or { pockets = {} }).pockets[g.pocket] or {}
	if u == "clear" then
		if state.cleared then return true end
		return false, "CLEAR THE HOSTILES"
	end
	if u == "site" then
		local inst = Sites.list(self.universe)[g.site]
		if not inst or inst.done or require("src.wildcats").posted(self.universe, g.site) == 0 then return true end
		return false, "BEAT THE WHOLE CREW"
	end
	if type(u) == "table" and u.kill then
		for _, e in ipairs(self.entities) do
			if e.kind == "ship" and e.siteTag == u.kill and not e.dead and not e.removed then return false, "DESTROY THE " .. u.kill:upper() end
		end
		return true
	end
	if type(u) == "table" and u.item then
		local p = self.player
		local have = p and p.hold and require("src.inventory.hold").count(p.hold, u.item) or 0
		if have > 0 then return true end
		local item = data.items[u.item]
		return false, "NEEDS " .. (item and item.name or u.item):upper()
	end
	return true
end

-- Fired from a gate (its launch is done): down a short lane to the next
-- pocket, or to the planet you came in from.
function Game:throughGate(gate)
	local u = self.universe
	local inst = Sites.list(u)[gate.site]
	local g = self:findGate(gate)
	local bearing = g and g.angle or 0
	if gate.to == "exit" or not inst then
		local back = inst and inst.from or Fields.start
		-- (a wildcat site closes only once its crew is beaten: W.cleared)
		local def = inst and Sites.template(inst)
		if def and not def.wild and gate.pocket == #def.pockets then inst.done = true end
		local length, au = T.siteLaneLength, 0
		if inst then length, au = Sites.laneLength(u, inst, back, u.clock) end
		self:launchTrip(back, nil, { bearing = bearing, length = length, au = au, gate = true })
		return
	end
	self:launchTrip(Sites.fieldId(inst.id, gate.to), nil, { bearing = bearing, length = T.gateLaneLength, gate = true })
end

function Game:findGate(gate)
	for _, e in ipairs(self.entities) do
		if e.gate == gate then return e end
	end
end

-- Into a site's first pocket, fired off a mass driver on `bearing` (else
-- straight there: the debug warp).
function Game:enterSite(instId, bearing)
	local inst = Sites.list(self.universe)[instId]
	if not inst then return false end
	if not Sites.of(self.fieldId) then inst.from = self.fieldId end
	local id = Sites.fieldId(inst.id, 1)
	if bearing then
		local length, au = Sites.laneLength(self.universe, inst, self.fieldId, self.universe.clock)
		self:launchTrip(id, nil, { bearing = bearing, length = length, au = au })
		return true
	end
	local rec = require("src.ship").record(self.player)
	local f = Fields[id]
	self.flash = { t = 0, life = 0.6 }
	self:loadField(id, { player = rec, at = { x = f.spawn[1], y = f.spawn[2], angle = -pi / 2, vx = 0, vy = -500 } })
	return true
end

-- Each step in a pocket: mark it cleared, and work the gates.
function Game:updateSites(dt)
	local siteId, n = Sites.of(self.fieldId)
	-- finished and expired sites close once you're out of them (not on the
	-- lane, where turning back would need the pocket you left)
	if not siteId then
		self.siteSettled = nil
		if not self.field.transit and self.sitesPrunedIn ~= self.fieldId then
			self.sitesPrunedIn = self.fieldId
			Sites.prune(self.universe, self.fieldId, self)
		end
		return
	end
	self.sitesPrunedIn = nil
	local inst = Sites.list(self.universe)[siteId]
	if not inst then return end
	local state = inst.pockets[n] or {}
	inst.pockets[n] = state
	if self.siteSettled ~= self.fieldId and self.player and not self.player.dead then
		self.siteSettled = self.fieldId
		-- nobody comes up inside a rock (rocks may be laid after they woke)
		require("src.wildcats").unstick(self)
		-- the way home is where you came in: off the driver you arrive on
		-- the far side from the planet's bearing, not at the map's spawn
		local px, py = self.player.body:getPosition()
		for _, g in ipairs(self.entities) do
			if g.autoExit then
				local gx, gy = g.body:getPosition()
				if (gx - px) ^ 2 + (gy - py) ^ 2 > 3000 ^ 2 then
					local d = math.sqrt(px * px + py * py)
					local ux, uy = d > 0 and px / d or 0, d > 0 and py / d or 1
					-- beside you, a little further in, pointing back out
					local bx, by = px - ux * 700 - uy * 900, py - uy * 700 + ux * 900
					local a = math.atan2(by, bx)
					g.angle = a
					g.body:setPosition(bx + math.cos(a) * g.barrel / 2, by + math.sin(a) * g.barrel / 2)
				end
			end
		end
	end
	if not state.cleared and (Sites.template(inst).pockets[n] or {}).approach then state.cleared = true end
	if not state.cleared then
		local left = require("src.wildcats").held(self.universe, self.fieldId)
		for _, e in ipairs(self.entities) do
			if left then break end
			if e.kind == "ship" and e.siteEnemy and not e.dead and not e.removed then left = true end
		end
		if not left then
			state.cleared = true
			self:toast("POCKET CLEAR", 1.6)
			-- the last of the crew died here: the hoard is yours
			if inst.crew and not inst.done and require("src.wildcats").posted(self.universe, siteId) == 0 then
				-- (the hideout's locker spills where it stood: W.cleared)
				require("src.wildcats").cleared(self, self.universe, inst, "player")
				self:toast("SITE CLEARED", 2.5)
			end
		end
	end

end

end

return Sites
