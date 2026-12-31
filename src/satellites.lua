--[[
	Satellites: owned, persistent props in a planet's orbit (data/satellite_orbits.lua).

	Each is a satellite design from data/satellites/ built the way a wreck is
	(Game:spawnWreck), then given its own kind, "satellite" (Sat.adopt): it
	flies, takes hits and is saved with its area like a placed wreck
	(src/persistence.lua), but wreck lists, salvage and bounties skip it. On top of that it carries:

	  e.sat = id    stable id, <field>_sat_<n>, for quests to name

	and the universe keeps one record per satellite (universe.satellites):

	  { id, field, kind, name, owner, dock, actions, vend, lost,
	    fuel, fuelAt, dryAt }

	  owner is set only on the player's own ("player"); every other
	  satellite answers to whoever holds its planet (Sat.faction).

	The record is the truth for what the satellite is and what it allows; the
	husk is only where it is. Two levers, read through Sat.levers:

	  dock     who may lock on: "none" | "owner" | "rep" | "anyone" | "player"
	  actions  what you can do while locked: { "vend", "quest", ... }

	Kinds set the defaults; quests override them per satellite with
	Sat.allow / Sat.revoke, and the override is saved with the record.
]]

local data = require("src.data")
local T = require("src.tuning")

local Sat = {}
local berthOffsetFor

Sat.kinds = {
	-- a communications satellite: faction infrastructure, the many that
	-- orbit each planet. Closed; its refuel and replacement jobs go to the
	-- owner's technicians first, then spill over to any hauler and to a
	-- player in good standing with the owner (src/sat_jobs.lua,
	-- src/sat_quests.lua). ("passive" is the saved kind name.)
	passive = { design = "sat_comms", dock = "none", actions = {} },
	-- a hub: a larger satellite with a shop, a mini station for ships
	-- passing through (placed per planet: data/satellite_orbits.lua, hubs)
	hub = { design = "sat_hub", dock = "anyone", actions = { "vend" },
		vend = { "deuterium_canister", "rounds_s", "rounds_m", "shell_s", "patch_kit" } },
	-- a forward base: one the player puts up with a Forward base kit
	-- (Sat.deploy). Only its owner docks; it keeps a storage locker (the
	-- station storage at key "sat:<id>") and moors spare hulls on the
	-- moorings its design has (Sat.moorings: edited in the Shipyard).
	fob = { design = "sat_fob", dock = "self", actions = { "storage", "moorings" } },
	-- a news satellite: one by each trade buoy of a held system
	-- (Sat.newsSlots), on the buoy's inner side (buoyOffset, toward the
	-- planet). It broadcasts: hails passing ships with its owner's news and
	-- price watch (src/dialogs/sat_broadcast.lua).
	news = { design = "sat_broadcast", dock = "none", actions = { "broadcast" }, buoyOffset = -900 },
}
-- Kinds that used to orbit on their own: their records become the slot's
-- new kind and the old husk is taken away (Sat.populate).
Sat.retired = { fuel = true, vendor = true, comms = true }

local function copy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in pairs(t) do o[k] = copy(v) end
	return o
end

-- Broadcasts ---------------------------------------------------------------
--
-- A news satellite (kind "news") hails the player when they pass within
-- Sat.broadcastRange (src/dialogs/sat_broadcast.lua). What it plays is its
-- owner's paper (src/news.lua): the outlet's latest headlines and its
-- ticker lines for the area, spin and all. In unclaimed space it carries
-- the papers read everywhere. Each satellite hails again only after
-- Sat.broadcastCooldown (r.hailedAt, saved with the record).
Sat.broadcastRange, Sat.broadcastCooldown = 1800, 600
Sat.broadcastLines = 5      -- items in one broadcast, at most

local function areaName(f) local F = require("src.fields")[f]; return F and F.name or f end
local function ownerName(r)
	local f = Sat.faction(r)
	local d = f and require("src.reputation").FACTIONS[f]
	return d and d.name or "the local traffic authority"
end

-- What a satellite plays now: a list of { text, kind } ('news', 'market',
-- 'traffic'), newest stories first, then the area's prices.
function Sat.broadcastItems(universe, r)
	local N = require("src.news")
	local items = {}
	local outlets = N.carried(nil, r.field)
	local clock = universe.clock or 0
	for _, o in ipairs(outlets) do
		for _, st in ipairs(N.find(universe, { outlet = o, within = N.T.storyLife }, 4)) do
			if #items >= 3 then break end
			if st.clock <= clock and not st.notice then items[#items + 1] = { text = N.headline(st), kind = (st.kind == "crowded" or st.kind == "full") and "traffic" or "news" } end
		end
	end
	local mine = outlets[1]
	if mine then
		local local_, wire = {}, {}
		for _, line in ipairs(N.tickerLines(universe, mine)) do
			local t = line.area == r.field and not line.wire and local_ or wire
			t[#t + 1] = line
		end
		for _, line in ipairs(#local_ > 0 and local_ or wire) do
			if #items >= Sat.broadcastLines - 1 then break end
			items[#items + 1] = { text = "Price watch: " .. N.tickerText(line), kind = "market" }
		end
	end
	return items
end

-- Whether a satellite would hail now.
function Sat.mayHail(universe, r)
	if r.kind ~= "news" or r.lost or Sat.dry(r) then return false end
	local clock = universe.clock or 0
	return not r.hailedAt or clock - r.hailedAt >= Sat.broadcastCooldown
end

-- Open a broadcast from satellite husk e to ship (the player). Returns the
-- channel, or false and why.
function Sat.broadcast(game, e, ship)
	local u = game.universe
	local r = e and e.sat and Sat.get(u, e.sat)
	if not r or not ship then return false, "no target" end
	if not Sat.mayHail(u, r) then return false, "quiet" end
	if ship.comms or e.comms then return false, "already in comms" end
	local items = Sat.broadcastItems(u, r)
	r.hailedAt = u.clock or 0
	if not r.freq then
		local h = 0
		for i = 1, #r.id do h = (h * 31 + r.id:byte(i)) % 9973 end
		r.freq = 400 + (h % 900) / 10
	end
	return require("src.comms").open(game, "sat_broadcast", e, ship,
		{ sat = r.id, satName = r.name, area = areaName(r.field), owner = ownerName(r),
			freq = ("%.1f"):format(r.freq), items = items, idx = 0 })
end

local function store(universe)
	universe.satellites = universe.satellites or {}
	return universe.satellites
end

-- Satellites stay out of the station orbits: no slot within Sat.trackClear
-- of a station track (field.stationTrack, field.stationTrack2), so
-- stations sweeping round never ram one.
Sat.trackClear = 2500
function Sat.tracks(field)
	local t = {}
	for _, r in ipairs({ field.stationTrack or false, field.stationTrack2 or false }) do if r then t[#t + 1] = r end end
	return t
end
function Sat.onTrack(field, alt)
	for _, r in ipairs(Sat.tracks(field)) do if math.abs(alt - r) < Sat.trackClear then return true end end
	return false
end
-- The altitude at fraction u (0..1) of the band [lo, hi] once the
-- station-track gaps are cut out of it, so the satellites spread evenly
-- over what's left.
local function bandAlt(field, lo, hi, u)
	local cuts = {}
	for _, r in ipairs(Sat.tracks(field)) do cuts[#cuts + 1] = { r - Sat.trackClear, r + Sat.trackClear } end
	table.sort(cuts, function(a, b) return a[1] < b[1] end)
	local segs, at = {}, lo
	for _, c in ipairs(cuts) do
		if c[1] > at then segs[#segs + 1] = { at, math.min(c[1], hi) } end
		at = math.max(at, c[2])
		if at >= hi then break end
	end
	if at < hi then segs[#segs + 1] = { at, hi } end
	local total = 0
	for _, sg in ipairs(segs) do total = total + math.max(0, sg[2] - sg[1]) end
	if total <= 0 then return lo + (hi - lo) * u end
	local want = u * total
	for _, sg in ipairs(segs) do
		local len = math.max(0, sg[2] - sg[1])
		if want <= len then return sg[1] + want end
		want = want - len
	end
	return segs[#segs][2]
end

-- News satellite slots for a field: one by each trade buoy, in civilized
-- space only (a system some faction holds, Sat.faction). Not rolled, so
-- they never move the field's other satellites.
function Sat.newsSlots(fieldId, field)
	local out = {}
	local F = require("src.fields")[fieldId]
	if not F or not F.planetR or not require("src.npc_access").owner(fieldId) then return out end
	for n, buoy in ipairs(F.buoyIds or {}) do
		local place = require("src.locations").byId[buoy]
		out[#out + 1] = { id = ("%s_news_%d"):format(fieldId, n), n = n, kind = "news", buoy = buoy,
			name = ("%s news satellite"):format(place and place.name or ((field and field.name or fieldId) .. " " .. n)) }
	end
	return out
end

-- A rolled, seeded list of { id, kind, alt, angle } for a field: the same
-- every time, so a field always has the same satellites.
function Sat.layout(fieldId, field)
	local def = data.satellites[fieldId]
	if not field then return {} end
	if not def or not field.planetR then return Sat.newsSlots(fieldId, field) end
	local seed = 0
	for i = 1, #fieldId do seed = seed * 31 + fieldId:byte(i) end
	local rng = love.math.newRandomGenerator(seed % 2147483647 + 1)
	local count = def.count or 12
	if type(count) == "table" then count = rng:random(count[1], count[2]) end
	local kinds, total = {}, 0
	for k, w in pairs(def.mix or { passive = 1 }) do
		if Sat.kinds[k] then kinds[#kinds + 1] = { k, w }; total = total + w end
	end
	table.sort(kinds, function(a, b) return a[1] < b[1] end)
	local band = def.band or { 0.08, 0.85 }
	local R, edge = field.planetR, field.radius or field.planetR * 3
	local out = {}
	for n = 1, count do
		local r, kind = rng:random() * total, kinds[1] and kinds[1][1] or "passive"
		for _, kw in ipairs(kinds) do
			if r < kw[2] then kind = kw[1]; break end
			r = r - kw[2]
		end
		local alt = bandAlt(field, R + (edge - R) * band[1], R + (edge - R) * band[2], rng:random())
		out[n] = { id = ("%s_sat_%02d"):format(fieldId, n), n = n, kind = kind,
			alt = alt, angle = rng:random() * math.pi * 2,
			name = ("%s comms sat %02d"):format(def.names or field.name or fieldId, n) }
	end
	-- hubs: their own slots (ids <field>_hub_<n>), after the mix,
	-- so adding hubs never reshuffles a field's other satellites
	for n = 1, def.hubs or 0 do
		local hubAlt = bandAlt(field, R + (edge - R) * 0.3, R + (edge - R) * 0.6, rng:random())
		-- each hub keeps station by one of the field's trade buoys, where the
		-- routes already pass (Sat.hubPoint); none left: a plain slot
		local buoys = require("src.fields")[fieldId] and require("src.fields")[fieldId].buoyIds or {}
		out[#out + 1] = { id = ("%s_hub_%d"):format(fieldId, n), n = n, kind = "hub", buoy = buoys[n],
			alt = hubAlt, angle = rng:random() * math.pi * 2,
			name = ("%s trade hub%s"):format(def.names or field.name or fieldId, (def.hubs or 0) > 1 and (" " .. n) or "") }
	end
	-- news satellites (kind "news") by a held system's trade buoys
	-- (Sat.newsSlots), on the buoy's inner side so a hub on the same buoy
	-- keeps the outer
	for _, slot in ipairs(Sat.newsSlots(fieldId, field)) do out[#out + 1] = slot end
	return out
end

-- The record for a satellite, made from its layout slot the first time.
function Sat.record(universe, slot, fieldId)
	local all = store(universe)
	local r = all[slot.id]
	if not r then
		local K = Sat.kinds[slot.kind]
		r = { id = slot.id, field = fieldId, kind = slot.kind, name = slot.name, buoy = slot.buoy }
		all[slot.id] = r
		r.design = K.design
	elseif Sat.retired[r.kind] and r.kind ~= slot.kind then
		r.kind, r.design, r.dock, r.actions, r.vend, r.retiredHusk = slot.kind, Sat.kinds[slot.kind].design, nil, nil, nil, true
	end
	-- a kind whose design changed since this record was made (older saves)
	-- gets the new one, and its old husk is taken away
	local K = Sat.kinds[r.kind]
	if K and r.design ~= K.design and r.owner ~= "player" then
		r.design, r.name, r.retiredHusk = K.design, slot.name or r.name, true
	end
	return r
end

function Sat.get(universe, id) return universe and universe.satellites and universe.satellites[id] end

-- The faction a satellite answers to: whoever holds its planet (nil in
-- unclaimed space). Not authored per satellite: it follows the area.
function Sat.faction(r)
	if Sat.npcOwned(r) then return nil end
	return r and r.field and require("src.npc_access").owner(r.field) or nil
end
-- An NPC's own satellite (a forward base, src/npc_assets.lua).
function Sat.npcOwned(r) return r and r.owner ~= nil and r.owner ~= "player" end
-- Whose money a satellite runs on: its planet's faction account
-- ('faction:<id>'), not any one station's. That pays the player's income,
-- buys the hauler runs and banks a hub's shelf sales. Unclaimed space
-- falls back to the area's trade station, and nil if there's none.
function Sat.account(r)
	if not r then return nil end
	local f = Sat.faction(r)
	if f then return "faction:" .. f end
	return r.field and require("src.locations").station(r.field, "trade") or nil
end

-- What it allows right now: the quest override if there is one, else its kind's.
-- Out of fuel it still docks, but its shelf is shut until it's refuelled.
function Sat.levers(r)
	local K = Sat.kinds[r.kind] or Sat.kinds.passive
	return {
		dock = r.dock or K.dock,
		actions = r.actions or K.actions,
		vend = Sat.dry(r) and {} or (r.vend or K.vend),
	}
end

-- Fuel ---------------------------------------------------------------------
--
-- Every satellite burns station-keeping fuel: r.fuel runs 1 -> 0 over
-- Sat.fuelLife game seconds. It's worked out from elapsed time when looked
-- at (Sat.fuel), so nothing steps per frame. Below Sat.refuelAt its system
-- posts a "satrefuel" job (src/sat_jobs.lua) that ordinary haulers take as
-- part of their usual work; the player can take the same job from the
-- station board. One open job per satellite, no other limit.
--
-- Running dry is soft: the satellite goes to low power (dim lights, shelf
-- shut, "Low power" on its tooltip) but is never lost, and r.dryAt says how
-- long it has been neglected for anything bigger (the director) to read.
-- Refuelling brings it straight back.
Sat.fuelLife, Sat.refuelAt, Sat.checkEvery = 2400, 1 / 3, 30

function Sat.fuel(universe, r)
	local clock = universe and universe.clock or 0
	if r.fuel == nil or r.fuelAt == nil then r.fuel, r.fuelAt = r.fuel or 1, clock end
	local f = math.max(0, r.fuel - math.max(0, clock - r.fuelAt) / Sat.fuelLife)
	if f <= 0 and r.fuel > 0 then r.dryAt = r.fuelAt + r.fuel * Sat.fuelLife end
	r.fuel, r.fuelAt = f, clock
	if f <= 0 and not r.dryAt then r.dryAt = clock end
	return f
end

-- Out of fuel, as of the last look.
function Sat.dry(r) return r.fuel ~= nil and r.fuel <= 0 and not r.lost end

function Sat.refuel(universe, id, by)
	local r = Sat.get(universe, id)
	if not r or r.lost then return false end
	Sat.fuel(universe, r)
	r.fuel, r.fuelAt, r.dryAt, r.refuelOrdered = 1, universe.clock or 0, nil, nil
	require("src.events").emit("sat_refuelled", id, by)
	require("src.sat_jobs").clear(universe, id, "satrefuel")
	return true
end

-- A base tops itself up from a deuterium canister in its locker (the
-- storage you see docked there, keyed "sat:<id>"). Only looks at a locker
-- that exists, so it makes none.
function Sat.selfRefuel(universe, r)
	local rec = universe.stations and universe.stations["sat:" .. r.id]
	local h = rec and rec.storage
	if not h then return false end
	local Hold = require("src.inventory.hold")
	if Hold.count(h, "deuterium_canister") < 1 then return false end
	if (Hold.take(h, "deuterium_canister", 1)) < 1 then return false end
	return Sat.refuel(universe, r.id, "locker")
end

-- Called from the A-Life director: every Sat.checkEvery game seconds, bring
-- each satellite's fuel up to date and post refuel jobs for the low ones.
function Sat.tick(universe)
	local all, clock = universe and universe.satellites, universe and universe.clock
	if not all or not clock then return end
	if universe.satCheckAt and clock < universe.satCheckAt and universe.satCheckAt <= clock + Sat.checkEvery then return end
	universe.satCheckAt = clock + Sat.checkEvery
	-- the bases' nodes before any job names one: right after a load this
	-- runs before Sites.tick binds them, and a refuel posted then had no
	-- place to fly to (Sat.node nil)
	Sat.bindNodes(universe)
	if not universe.satFuelV then
		-- saves from before fuel: drop the retired repair work
		universe.satFuelV = 1
		local offers = require("src.tasks").state(universe).offers
		for oid, o in pairs(offers) do if o.kind == "satrepair" then offers[oid] = nil end end
		local qs = universe.quests
		if qs then
			for _, list in ipairs({ qs.offers or {}, qs.active or {} }) do
				for qid, q in pairs(list) do if q.kind == "sat_repair" then list[qid] = nil end end
			end
		end
	end
	-- (NPC bases go on being seeded for a while after the start)
	require("src.npc_assets").seedBases(universe)
	local open = require("src.sat_jobs").open(universe, "satrefuel")
	for id, r in pairs(all) do
		if r.owner == "player" and not r.lost and r.kind ~= "fob" then Sat.earn(universe, r) end
		-- dry long enough to have come down (on the map now, the physics
		-- brings it down instead)
		if not r.lost and Sat.fuel(universe, r) <= 0 and r.dryAt and clock - r.dryAt >= Sat.deorbit
			and not (r.seenAt and clock - r.seenAt < 5) then
			Sat.markLost(universe, r)
		end
		-- low on its own fuel, or (a hub) its shelf nearly out of canisters
		local low = not r.lost and (Sat.fuel(universe, r) < Sat.refuelAt or Sat.hubLow(universe, r))
		-- a forward base burns a canister from its own locker first, so a
		-- stocked base doesn't wait on a free hauler
		if low and r.kind == "fob" and not Sat.hubLow(universe, r) and Sat.selfRefuel(universe, r) then low = false end
		-- an NPC's own base: its owner pays for the fuel, no board job
		if low and Sat.npcOwned(r) then
			require("src.npc_assets").baseUpkeep(universe, r)
			low = false
		end
		if low and not open[id] then
			require("src.sat_jobs").post(universe, r, "satrefuel")
		end
	end
end

-- The player's own satellites --------------------------------------------------
--
-- A satellite package (data/items.lua), used in orbit away from any job
-- site, puts up a basic satellite of the player's own right there
-- (Sat.deploy): the planet's owners must think well enough of the player
-- (Sat.deployRep, standing with the area's faction; unclaimed space needs
-- no one's leave), and the player may have Sat.playerCap up at once. It's
-- an ordinary satellite after that: it burns fuel and keeps station, posts
-- refuel jobs for haulers (the player pays the hauler's fee, Sat.bill), and
-- if it's neglected it comes down and is gone. While it's fuelled it earns
-- Sat.income credits an hour (Sat.earn, every Sat.tick; r.earned is the
-- running total).
Sat.playerCap, Sat.deployRep, Sat.income = 3, 15, 2400
Sat.minGap = 600   -- from any other satellite

function Sat.mine(universe)
	local out = {}
	for _, r in pairs(store(universe)) do
		if r.placed and r.owner == "player" and not r.lost and r.kind ~= "fob" then out[#out + 1] = r end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end
-- Whether a field is a system space (src/system_space.lua): the open
-- space between a planet's map and its moons', with no orbit to keep.
function Sat.inSpace(fieldId)
	local F = fieldId and require("src.fields")[fieldId]
	return F ~= nil and F.space ~= nil
end

-- The player's forward bases (they don't count toward Sat.playerCap). In
-- orbit inside the maps and out in system space are counted apart, so
-- bases out in the space are worth putting up as well.
Sat.fobCap = 2
function Sat.fobs(universe, where)
	local out = {}
	for _, r in pairs(store(universe)) do
		if r.placed and r.owner == "player" and not r.lost and r.kind == "fob"
			and (where == nil or (where == "space") == Sat.inSpace(r.field)) then out[#out + 1] = r end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- The planet whose system space (x, y) in this map is out in, or nil: the
-- whole map, in a space's own map; past the planet's edge, in a planet's
-- map with its space built round it (T.mergedPlanetSpace). That edge is
-- where the planet's current dies out (its reach, Game:currentSpeed), so
-- nothing is drawn for it: past it there's no orbit to keep, a base holds
-- itself still, nobody claims the space, and it has bases of its own
-- (T.fobSpaceCap).
function Sat.spaceOf(game, x, y)
	if not game.field then return end
	if game.field.space then return game.field.space end
	local Fields = require("src.fields")
	local planet = Fields.merged(game.fieldId)
	if planet and x and x * x + y * y > (game.field.radius or 0) ^ 2
		-- (not inside a moon built into this map: that's the moon's orbit)
		and not (game.regions and game:areaAt(x, y) ~= game.fieldId) then return planet end
end
-- The well a field's satellites circle in this map: the map's own, or a
-- merged moon's (T.mergedMoons), with the moon's centre when it has none.
local function wellOf(game, field)
	local reg = game.regions and game.regions[field]
	if reg then return reg.well, reg.cx, reg.cy end
	if game.fieldId == field and game.well then return game.well, game.well.x, game.well.y end
	return nil, 0, 0
end
Sat.wellOf = wellOf

-- The field a base out in planet's space belongs to.
local function spaceField(planet) return "space_" .. planet end

-- Whether the player may put one up here, now; false and why if not.
function Sat.canDeploy(game, ship, kind)
	local u = game.universe
	local space = game.field and ship and ship.body and Sat.spaceOf(game, ship.body:getPosition())
	if game.preview or not u or not game.field then return false, "Not in orbit" end
	-- (out in a system space a forward base holds its place on its own
	-- thrusters; a satellite needs an orbit)
	if space and kind ~= "fob" then return false, "Not in orbit: satellites go up inside a planet's or moon's space" end
	if not space and (game.field.transit or not (ship and ship.body and game:wellAt(ship.body:getPosition()))) then return false, "Not in orbit" end
	if ship ~= game.player then return false, "Not your ship" end
	if ship.dockState then return false, "Undock first" end
	if kind == "fob" then
		local cap = space and T.fobSpaceCap or Sat.fobCap
		if #Sat.fobs(u, space and "space" or "orbit") >= cap then
			return false, ("You already have %d forward bases up %s"):format(cap, space and "out in system space" or "in orbit")
		end
	elseif #Sat.mine(u) >= Sat.playerCap then return false, ("You already have %d satellites up"):format(Sat.playerCap) end
	local Rep = require("src.reputation")
	local f = Rep.ofArea(space and spaceField(space) or game:areaAt(ship.body:getPosition()))
	if f and Rep.standing(u, f) < Sat.deployRep then return false, "The local authorities won't allow it (need Friendly standing)" end
	-- the first of the drop points (behind, either side, ahead) that makes
	-- a good orbit; the reason the best one fails otherwise
	local why
	for _, pt in ipairs(Sat.dropPoints(ship, Sat.kinds[kind or "passive"].design)) do
		if space then why = Sat.badSpaceSpot(game, pt[1], pt[2], space) else why = Sat.badOrbit(game, pt[1], pt[2], kind) end
		if not why then return true, nil, pt[1], pt[2] end
	end
	return false, why
end

local function tooNearSat(game, x, y)
	for _, e in ipairs(game.entities) do
		if e.sat and not e.removed and e.body then
			local ex, ey = e.body:getPosition()
			if (ex - x) ^ 2 + (ey - y) ^ 2 < Sat.minGap ^ 2 then return "Too close to another satellite" end
		end
	end
end

-- Why a satellite can't be put up at x, y (nil when it can). A forward
-- base also keeps T.fobStationClear from every station, so the bases
-- don't crowd the stations' own space.
function Sat.badOrbit(game, x, y, kind)
	-- (round the body it's over: a merged moon's region, T.mergedMoons)
	local area = game:areaAt(x, y)
	local w = wellOf(game, area)
	if not w then return "Not in orbit" end
	local reg = game.regions and game.regions[area]
	local field, R = reg and reg.field or game.field, reg and reg.R or game.arenaRadius
	local d = math.sqrt((x - w.x) ^ 2 + (y - w.y) ^ 2)
	if d < (field.planetR or 0) * 1.25 then return "Too low: climb higher first" end
	if R and d > R - 600 then return "Too far out for an orbit" end
	if Sat.onTrack(field, d) then return "In the station orbit: move above or below it" end
	if kind == "fob" then
		for _, e in ipairs(game.entities) do
			if e.kind == "station" and not e.removed and e.body then
				local ex, ey = e.body:getPosition()
				if (ex - x) ^ 2 + (ey - y) ^ 2 < (T.fobStationClear + (e.radius or 0)) ^ 2 then
					return "Too close to a station: forward bases go up away from them"
				end
			end
		end
	end
	return tooNearSat(game, x, y)
end

-- Why a forward base can't be put up at x, y out in a system space. The
-- planet is at the space's origin. The moons (and hideouts) turn round the
-- planet and the base turns with them (r.wheel, Sat.slotPoint), so being
-- clear of each map and buoy chain where they are now keeps it clear.
function Sat.badSpaceSpot(game, x, y, planet)
	return Sat.spaceSpotWhy(game.universe, planet or Sat.spaceOf(game, x, y) or game.field.space or require("src.fields").merged(game.fieldId), x, y) or tooNearSat(game, x, y)
end
-- The same with no map loaded (an NPC putting its base up): the bases
-- already out there are kept apart by their records instead.
function Sat.spaceSpotWhy(universe, planet, x, y, gap)
	local Fields = require("src.fields")
	local sys = T.systemSpace[planet]
	local clock = universe.clock or 0
	local d = math.sqrt(x * x + y * y)
	local pad = T.fobSpaceClear
	if d < Fields[planet].radius + pad then return "Too close to " .. Fields[planet].name .. ": move further out" end
	if sys and d > sys.radius - pad then return "Too far out: the edge of the system" end
	for _, id in ipairs(Fields.systemBodies(planet, true)) do
		local F = Fields[id]
		if id ~= planet and F and F.radius then
			local bx, by = Fields.bodyCenter(id, clock)
			if (bx - x) ^ 2 + (by - y) ^ 2 < (F.radius + pad) ^ 2 then return "Too close to " .. (F.name or id) end
		end
	end
	-- (off the buoy chains, which run edge to edge between the maps)
	for _, l in ipairs(Fields.spaceLinks(planet)) do
		local ax, ay = Fields.bodyCenter(l[1], clock)
		local bx, by = Fields.bodyCenter(l[2], clock)
		local dx, dy = bx - ax, by - ay
		local t = math.max(0, math.min(1, ((x - ax) * dx + (y - ay) * dy) / math.max(1, dx * dx + dy * dy)))
		if (ax + dx * t - x) ^ 2 + (ay + dy * t - y) ^ 2 < (T.spaceCorridor + pad) ^ 2 then
			return "On a buoy chain: move off the traffic lane"
		end
	end
	if gap then
		for _, r in pairs(store(universe)) do
			local F = Fields[r.field]
			if not r.lost and F and F.space == planet then
				local sx, sy = Sat.slotPoint(universe, r, clock)
				if sx and (sx - x) ^ 2 + (sy - y) ^ 2 < gap ^ 2 then return "Too close to another satellite" end
			end
		end
	end
end

-- Put one up where the player's ship is. Returns its record.
-- Using a satellite package or forward base kit takes a few seconds: say
-- so, since the cast bar can be under an open cargo window.
require("src.events").on("use_begin", function(e, id)
	local game = require("src.item_use").game
	if game and e == game.player and (id == "satellite_package" or id == "fob_kit") and e.casting then
		game:toast(id == "fob_kit" and "DEPLOYING FORWARD BASE: HOLD STEADY" or "DEPLOYING SATELLITE: HOLD STEADY", e.casting.time)
	end
end)

-- Where a deployed satellite comes out: behind the ship, its far side
-- clear of the hull, so it never appears on top of the ship.
function Sat.dropPoints(ship, design)
	local x, y = ship.body:getPosition()
	local bx, by = Sat.dropPoint(ship, design)
	local dx, dy = bx - x, by - y
	return { { bx, by }, { x - dy, y + dx }, { x + dy, y - dx }, { x - dx, y - dy } }
end
function Sat.dropPoint(ship, design)
	local x, y = ship.body:getPosition()
	local def = data.wrecks[design]
	local reach = 150
	if def and def.shape then
		reach = 0
		for k = 1, #def.shape, 2 do reach = math.max(reach, math.sqrt(def.shape[k] ^ 2 + def.shape[k + 1] ^ 2)) end
	end
	local a = ship.body:getAngle()
	local d = reach + (ship.halfLength or ship.radius or 40) + 80
	return x - math.cos(a) * d, y - math.sin(a) * d
end

function Sat.deploy(game, ship, kind)
	kind = kind or "passive"
	local ok, why, x, y = Sat.canDeploy(game, ship, kind)
	if not ok then return nil, why end
	local u, w = game.universe, game.well
	local all = store(u)
	u.satSeq = (u.satSeq or 0) + 1
	local id = ("player_sat_%d"):format(u.satSeq)
	local space = Sat.spaceOf(game, x, y)
	if space then
		-- out in system space: held where it was put among the moons,
		-- turning with them (r.wheel: x, y on the wheel at clock 0), with
		-- a travel-graph node of its own there (Sat.syncNodes)
		local Fields = require("src.fields")
		local clock = u.clock or 0
		x, y = Sat.toWheel(space, x, y, clock)
		local r = { id = id, field = spaceField(space), kind = kind, design = Sat.kinds[kind].design,
			name = ("%s forward base %d"):format(Fields[space].name, u.satSeq),
			owner = "player", placed = true, fixed = true, wheel = true, x = x, y = y,
			fuel = 1, fuelAt = clock, paidAt = clock, earned = 0 }
		all[id] = r
		Sat.populate(game)
		Sat.syncNodes(u)
		require("src.events").emit("sat_deployed", id, "player")
		return r
	end
	local area = game:areaAt(x, y)
	w = wellOf(game, area)
	local alt = math.sqrt((x - w.x) ^ 2 + (y - w.y) ^ 2)
	local rate = game:currentSpeed(alt, w) / math.max(1, alt)
	local clock = u.clock or 0
	local Fields = require("src.fields")
	local planet = Fields[area] and Fields[area].name or area
	local r = { id = id, field = area, kind = kind, design = Sat.kinds[kind].design,
		name = kind == "fob" and ("%s forward base %d"):format(planet, u.satSeq) or ("Your %s satellite %d"):format(planet, u.satSeq),
		owner = "player", placed = true,
		alt = alt, rate = rate, angle = math.atan2(y - w.y, x - w.x) - rate * clock,
		fuel = 1, fuelAt = clock, paidAt = clock, earned = 0 }
	all[id] = r
	Sat.populate(game)
	require("src.events").emit("sat_deployed", id, "player")
	return r
end

-- Income: Sat.income an hour for the fuelled time since it was last paid.
function Sat.earn(universe, r)
	local clock = universe.clock or 0
	local from = r.paidAt or clock
	local to = clock
	Sat.fuel(universe, r)
	if r.dryAt then to = math.min(to, r.dryAt) end
	r.paidAt = clock
	local n = math.floor(math.max(0, to - from) * Sat.income / 3600 + (r.carry or 0))
	r.carry = math.max(0, (to - from) * Sat.income / 3600 + (r.carry or 0) - n)
	-- (the planet's faction pays for the service, out of its account)
	local payer = Sat.account(r)
	if n > 0 then n = payer and require("src.accounts").pay(universe, payer, n, "bought", "satellite service") or 0 end
	if n > 0 then
		universe.credits = (universe.credits or 0) + n
		r.earned = (r.earned or 0) + n
	end
end

-- The player sends for a hauler to refuel one of theirs now (the Manage
-- tab), whatever its fuel: its refuel job goes on the board (or the one
-- already there opens to haulers at once), and the player pays the
-- hauler's fee when it's done (Sat.bill). Returns true, or false and why.
function Sat.orderRefuel(universe, id)
	local r = Sat.get(universe, id)
	if not r or r.lost or r.owner ~= "player" then return false, "Not your satellite" end
	if Sat.fuel(universe, r) >= 0.95 then return false, "Its tank is already full" end
	local J = require("src.sat_jobs")
	if (universe.credits or 0) < J.pay then return false, "Not enough credits for the hauler's fee" end
	r.refuelOrdered = true
	local o = J.offer(universe, "satrefuel", id)
	if o then o.npcClaimAt = math.min(o.npcClaimAt or 0, universe.clock or 0)
	elseif not J.post(universe, r, "satrefuel") then r.refuelOrdered = nil; return false, "No station nearby can send a hauler" end
	return true
end

-- A hauler refuelled one of the player's: the player pays its fee (what
-- they have, at most).
function Sat.bill(universe, r, amount)
	if r.owner ~= "player" then return 0 end
	local paid = math.min(amount, math.max(0, universe.credits or 0))
	universe.credits = (universe.credits or 0) - paid
	r.spent = (r.spent or 0) + paid
	return paid
end

-- Quest scripting: open a satellite up (or change what it offers) and
-- close it again. Fields left out keep their current value.
function Sat.allow(universe, id, levers)
	local r = Sat.get(universe, id)
	if not r then return false end
	if levers.dock ~= nil then r.dock = levers.dock end
	if levers.actions ~= nil then r.actions = copy(levers.actions) end
	if levers.vend ~= nil then r.vend = copy(levers.vend) end
	return true
end

function Sat.revoke(universe, id)
	local r = Sat.get(universe, id)
	if not r then return false end
	r.dock, r.actions, r.vend = nil, nil, nil
	return true
end

-- Every satellite in a field, for quests to pick from.
function Sat.inField(universe, fieldId)
	local list = {}
	for _, r in pairs(store(universe)) do
		if r.field == fieldId and not r.lost then list[#list + 1] = r end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

-- After a field is built and its saved objects restored: spawn every
-- satellite that isn't already there. A satellite already in the area's
-- save comes back through Game:restoreArea with its sat id; one that was
-- destroyed is marked lost and stays gone.
local function populateField(game, fieldId, field)
	local present = {}
	for _, e in ipairs(game.entities) do
		if e.sat and not e.removed then present[e.sat] = e end
	end
	-- (a merged moon's things are saved with its planet's map)
	local areas = game.universe.areas
	local saved = areas and (areas[fieldId] or areas[require("src.fields").mapOf(fieldId)])
	local w, cx, cy = wellOf(game, fieldId)
	local slots = field.space and {} or Sat.layout(fieldId, field)
	-- and the ones the player put up here (Sat.deploy): their records are
	-- their slots
	local mine = {}
	for _, r in pairs(store(game.universe)) do
		if r.placed and r.field == fieldId and not r.lost then mine[#mine + 1] = r end
	end
	table.sort(mine, function(a, b) return a.id < b.id end)
	for _, r in ipairs(mine) do slots[#slots + 1] = { id = r.id, kind = r.kind, alt = r.alt, angle = r.angle, name = r.name } end
	for _, slot in ipairs(slots) do
		local r = Sat.record(game.universe, slot, fieldId)
		local e = present[slot.id]
		if e and r.retiredHusk then game:remove(e); e = nil end
		r.retiredHusk = nil
		-- a satellite saved in this area but not restored was destroyed
		if not e and not r.lost and r.spawnedAt and saved and (saved.capturedAt or 0) >= r.spawnedAt then Sat.markLost(game.universe, r) end
		r.buoy = r.buoy or slot.buoy
		-- the field's own satellites follow their slot (an old save's one
		-- left on a station track moves off it, and relearns its rate)
		if not r.placed and slot.alt and r.alt ~= slot.alt then r.alt, r.rate = slot.alt, nil end
		r.alt = r.alt or slot.alt
		if not r.rate and not r.buoy and not r.anchor and not r.fixed and game.currentSpeed then
			-- first visit: learn the current's turn rate at its altitude, and
			-- phase the slot so it's where it is now (an old save's satellite
			-- where it was left, a new one at its seeded angle)
			r.rate = w and game:currentSpeed(r.alt, w) / math.max(1, r.alt) or 0
			local a = r.angle or slot.angle
			if e and e.body and not e.body:isDestroyed() then
				local ex, ey = e.body:getPosition()
				a = math.atan2(ey - cy, ex - cx)
			end
			r.angle = a - r.rate * (game.universe.clock or 0)
		end
		if not e and not r.lost and data.wrecks[r.design] then
			local x, y = Sat.restPoint(game.universe, r)
			local nx, ny = Sat.slotPoint(game.universe, r, (game.universe.clock or 0) + 1)
			local sx, sy = Sat.slotPoint(game.universe, r, game.universe.clock or 0)
			if x then
				local vx, vy = nx - sx, ny - sy
				e = game:spawnWreck(r.design, cx + x, cy + y, math.atan2(y, x) + math.pi / 2, vx, vy)
			end
			if e then
				r.spawnedAt = game.universe.clock or 0
				game:stepOutOfStations(e)
			end
		end
		if e then Sat.adopt(e, r) end
	end
end

-- One region just built into this map (a hideout that opened while it was
-- loaded: Game:syncRegions).
function Sat.populateRegion(game, id)
	if game.preview or not game.universe then return end
	local F = require("src.fields")[id]
	if F then populateField(game, id, F) end
end

function Sat.populate(game)
	if game.preview or not game.universe or not game.field or (game.field.transit and not game.field.space) then return end
	populateField(game, game.fieldId, game.field)
	-- and each moon built into this map, round its own centre
	for id in pairs(game.regions or {}) do
		local F = require("src.fields")[id]
		if F then populateField(game, id, F) end
	end
	-- and the bases out in the system space, built round this planet's map
	-- (T.mergedPlanetSpace)
	local F = require("src.fields")
	if F.merged(game.fieldId) then populateField(game, "space_" .. game.fieldId, F["space_" .. game.fieldId]) end
end

-- NPCs and hubs ---------------------------------------------------------------
--
-- A working hub (kind "hub") sells fuel and supplies off its own shelf to the
-- player and NPCs alike. An NPC short of fuel or ammunition (src/upkeep.lua's
-- needs) with a working hub nearby flies out to it with the same work action
-- the refuel haulers use (src/sat_jobs.lua, operation "hubservice"), holds on
-- its berth, buys what it needs and carries on. One ship at a time, like any
-- satellite berth. Each ship served burns a little of the hub's own fuel
-- (Sat.hubServeCost), so busy hubs ask for refuels sooner, and a hub low on
-- canisters gets a refuel job too; that hauler restocks the shelf. No repairs.
Sat.hubServeCost, Sat.hubLowStock = 0.02, 4

-- Its shelf, as the stockpile sees it (the same key the docked screen uses).
function Sat.shelf(r) return { key = "sat:" .. r.id, marketId = "sat:" .. r.kind } end

function Sat.hubWorking(universe, r)
	return r and r.kind == "hub" and not r.lost and Sat.fuel(universe, r) > 0 or false
end

-- A ship was served: the hub's own fuel pays for it.
function Sat.hubServed(universe, r)
	Sat.fuel(universe, r)
	r.fuel = math.max(0, r.fuel - Sat.hubServeCost)
	if r.fuel <= 0 and not r.dryAt then r.dryAt = universe.clock or 0 end
	r.served = (r.served or 0) + 1
end

-- Low on canisters to sell.
function Sat.hubLow(universe, r)
	return r.kind == "hub" and require("src.stockpile").available(universe, Sat.shelf(r),
		require("src.reactor_fuel").item()) < Sat.hubLowStock
end

-- What a hub's shelf is short of: each listed good up to half its listed
-- amount. The refuel hauler brings it from its trade station's stock
-- (src/sat_jobs.lua) and Sat.stockHub puts it on the shelf.
function Sat.hubShortfall(universe, r)
	local out = {}
	if r.kind ~= "hub" then return out end
	local Stock, Shapes = require("src.stockpile"), require("src.inventory.shapes")
	local shelf = Sat.shelf(r)
	for i, shop in ipairs(Stock.shops(shelf)) do
		local stock = Stock.stock(universe, shelf, i)
		for _, e in ipairs(shop.sells or {}) do
			local _, _, cap = Shapes.of(e[1])
			local want = math.floor(e[2] * cap / 2) - (stock and stock[e[1]] or 0)
			if want > 0 then out[e[1]] = want end
		end
	end
	return out
end
function Sat.stockHub(universe, r, item, n)
	if r.kind ~= "hub" or n <= 0 then return end
	require("src.stockpile").add(universe, Sat.shelf(r), item, n)
end

-- The nearest working hub on a map to (x, y). Hubs are only placed where
-- markets are sparse, so any hub on the same map is worth the trip.
function Sat.nearestHub(universe, area, x, y)
	local best, bestD
	for _, r in pairs(store(universe)) do
		if r.field == area and Sat.hubWorking(universe, r) then
			local hx, hy = Sat.home(universe, r)
			if hx then
				local d = (hx - x) ^ 2 + (hy - y) ^ 2
				if not bestD or d < bestD then best, bestD = r, d end
			end
		end
	end
	return best
end

-- Tag a husk as this satellite.
function Sat.adopt(e, r)
	-- its own kind: built and hit like a wreck (src/game_wrecks.lua), but not
	-- one, so wreck lists, salvage and bounties leave it alone
	e.kind, e.sat, e.name = "satellite", r.id, r.name
	if e.body and not e.body:isDestroyed() then
		e.body:setAngularVelocity(0)
		e.body:setAngularDamping(2)
	end
end

-- Station-keeping -------------------------------------------------------------
--
-- What the fuel is for. A fuelled satellite holds its slot: its own
-- altitude, and its place along the orbit (the slot's angle, turning at the
-- current's rate there, r.rate, learnt the first time the field is
-- visited), so a bump only pushes it away for a while. A hub's slot is
-- Sat.hubOffset outward from its trade buoy, so it travels with the buoy.
-- Dry, it stops correcting: it rides the current wherever it was knocked
-- and its orbit decays, sinking steadily enough to reach the planet
-- Sat.deorbit seconds after it ran dry. A refuel before then brings it
-- climbing back; otherwise it burns up in the atmosphere (or hits the
-- ground) and is lost, and its system posts the launch job for a
-- replacement (Sat.markLost). Offline, Sat.tick does the same by the clock.
Sat.hubOffset, Sat.deorbit = 1100, 1800
Sat.keepGain, Sat.keepMax, Sat.keepBlend = 0.4, 80, 2

-- Where the slot is at `clock`, about the planet (the map's origin).
function Sat.slotPoint(universe, r, clock)
	-- an NPC's forward base: held off a node of its field, moving with it
	-- one fixed in its field (a wildcat site's hideout, src/wildcats.lua)
	if r.fixed and r.wheel then
		-- (out in a system space: turning with the moons, Sat.toWheel)
		local F = require("src.fields")[r.field]
		return Sat.fromWheel(F and F.space, r.x or 0, r.y or 0, clock)
	end
	if r.fixed then return r.x or 0, r.y or 0 end
	-- (round its own body: a merged moon's places are kept in its planet's
	-- map, T.mergedMoons, and L.position would put it out there twice)
	if r.anchor then
		local x, y = require("src.locations").localPosition(r.anchor, clock)
		if r.dr then
			local m = math.max(1, math.sqrt(x * x + y * y))
			return x * (m + r.dr) / m, y * (m + r.dr) / m
		end
		return x + (r.ox or 0), y + (r.oy or 0)
	end
	if r.buoy then
		local x, y = require("src.locations").localPosition(r.buoy, clock)
		local d = math.max(1, math.sqrt(x * x + y * y))
		local off = r.kind == "hub" and Sat.hubOffset or Sat.buoyOffset(r)
		return x + x / d * off, y + y / d * off
	end
	if not r.alt then
		local Fields = require("src.fields")
		for _, slot in ipairs(Sat.layout(r.field, Fields[r.field])) do
			if slot.id == r.id then r.alt, r.angle = slot.alt, slot.angle end
		end
		if not r.alt then return end
	end
	local a = r.angle + (r.rate or 0) * clock
	return math.cos(a) * r.alt, math.sin(a) * r.alt
end
-- How far out from its buoy a buoy satellite that isn't a hub sits (a
-- news satellite): its kind's buoyOffset (toward the planet) unless that
-- puts it in the way of a station orbiting the same planet, when the
-- nearest offset clear of every station's orbit by Sat.trackClear, and of
-- the hub spot, is used instead. Worked out once per satellite.
local offsets = {}
Sat.buoyOffsets = { -900, -1500, 1900, -2200, 2600, -3000, 3400, -4000, 4200, -5000, 5200 }
function Sat.buoyOffset(r)
	if offsets[r.id] then return offsets[r.id] end
	local L, Fields = require("src.locations"), require("src.fields")
	local F = Fields[r.field]
	local base = (Sat.kinds[r.kind] or {}).buoyOffset or Sat.hubOffset
	if not F then return base end
	local bx, by = L.localPosition(r.buoy, 0)
	local br = math.sqrt(bx * bx + by * by)
	-- each station's orbit, as the range of distances it keeps from the planet
	local rings = {}
	for _, id in ipairs(F.stationIds or {}) do
		local lo, hi = math.huge, 0
		for k = 0, 7 do
			local x, y = L.localPosition(id, k * 997)
			local d = math.sqrt(x * x + y * y)
			lo, hi = math.min(lo, d), math.max(hi, d)
		end
		rings[#rings + 1] = { lo, hi }
	end
	local function gap(off)
		local d, g = br + off, math.huge
		for _, ring in ipairs(rings) do
			g = math.min(g, d < ring[1] and ring[1] - d or d > ring[2] and d - ring[2] or 0)
		end
		return g
	end
	local list = { base }
	for _, o in ipairs(Sat.buoyOffsets) do if o ~= base then list[#list + 1] = o end end
	local best, bestGap
	for _, off in ipairs(list) do
		local d = br + off
		if d > (F.planetR or 0) * 1.25 and math.abs(off - Sat.hubOffset) >= Sat.minGap then
			local g = gap(off)
			if g >= Sat.trackClear then best = off; break end
			if not bestGap or g > bestGap then best, bestGap = off, g end
		end
	end
	offsets[r.id] = best or base
	return offsets[r.id]
end
function Sat.hubPoint(universe, r) return Sat.slotPoint(universe, r, universe.clock or 0) end

function Sat.planetR(r)
	local F = require("src.fields")[r.field]
	return F and F.planetR or 0
end

-- Where it is offline: on its slot, or (dry) sunk below it by now.
function Sat.restPoint(universe, r)
	local x, y = Sat.slotPoint(universe, r, universe.clock or 0)
	if not x then return end
	if Sat.dry(r) and r.dryAt and not Sat.inSpace(r.field) then
		local d = math.max(1, math.sqrt(x * x + y * y))
		local t = math.min(1, math.max(0, (universe.clock or 0) - r.dryAt) / Sat.deorbit)
		local to = d - (d - Sat.planetR(r)) * t
		x, y = x / d * to, y / d * to
	end
	return x, y
end

-- Forward bases out in a system space are travel-graph nodes of their
-- planet's map (Fields.setBaseNodes: the planet sits at the space's origin
-- and its map doesn't turn, so a point in the space is a point in that
-- map), each where its base is, so haulers, deliveries and refuels route
-- out to them like to any node. The same list goes to the route thread.
function Sat.syncNodes(universe)
	local Fields = require("src.fields")
	local list = {}
	for _, r in pairs(store(universe)) do
		local F = Fields[r.field]
		if r.placed and r.kind == "fob" and not r.lost and F and F.space and r.x then
			-- (on the wheel at clock 0: the node turns with the moons;
			-- an old one held still is put on the wheel where it is now)
			if not r.wheel then r.x, r.y = Sat.toWheel(F.space, r.x, r.y, universe.clock); r.wheel = true end
			r.nodeX, r.nodeY = r.x, r.y
			list[#list + 1] = { r.id, F.space, r.x, r.y, r.name }
		end
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	Sat.nodesFor = universe
	Fields.setBaseNodes(list)
	require("src.worker").ask("baseNodes", { list }, function() end)
	-- a ship left at or bound for a node that's gone (its base lost or
	-- moved off): back to its planet's trade station, its job dropped
	local L = require("src.locations")
	local function gone(id) return type(id) == "string" and id:find("/base/", 1, true) and not L.byId[id] end
	for _, r in pairs(universe.npcs or {}) do
		local stale = gone(r.node)
		for _, id in ipairs(r.route or {}) do if gone(id) then stale = true end end
		if stale and r.state ~= "transit" and r.state ~= "dead" then
			if r.task then require("src.tasks").release(universe, r, "forward base gone", universe.clock or 0) end
			local home = L.station(r.area, "trade") or (L.stations(r.area) or {})[1]
			if home then
				r.node, r.route, r.index, r.action, r.state = home, { home }, 1, nil, "idle"
			end
		elseif stale and r.state == "transit" and r.transit then
			-- riding between planets: it can't turn round, so it goes on to
			-- the trade station of the planet its base was at
			if r.task then require("src.tasks").release(universe, r, "forward base gone", universe.clock or 0) end
			local function instead(id)
				local area = id:match("^(.-)/base/")
				return L.station(area, "trade") or (L.stations(area) or {})[1] or L.station(r.home, "trade")
			end
			local bound = r.route[r.index % #r.route + 1]
			local route = {}
			for i, id in ipairs(r.route) do route[i] = gone(id) and instead(id) or id end
			r.route = route
			if gone(r.node) then r.node = instead(r.node) end
			if gone(bound) and r.transit.kind == "cycler" then
				require("src.npc_cycler").redirect(r, universe.clock or 0, instead(bound))
			end
		end
	end
end
function Sat.bindNodes(universe) if Sat.nodesFor ~= universe then Sat.syncNodes(universe) end end
-- A point in a system space to the wheel the moons turn on (where it
-- would be at clock 0), and back. A space that holds still doesn't turn.
function Sat.fromWheel(planet, x, y, clock)
	local a = planet and require("src.fields").systemTurn(clock or 0, planet) or 0
	return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
end
function Sat.toWheel(planet, x, y, clock)
	local a = planet and -require("src.fields").systemTurn(clock or 0, planet) or 0
	return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
end
-- A base's node out in the space (Sat.syncNodes), or nil when it has none.
function Sat.node(r)
	local Fields = require("src.fields")
	local F = r and Fields[r.field]
	if not (F and F.space) then return nil end
	local id = Fields.baseNodeId(F.space, r.id)
	return require("src.locations").byId[id] and id or nil
end

-- Out in a system space a base holds no orbit: while it's fuelled it
-- keeps its place on the wheel on its own thrusters, turning with the
-- moons (Sat.slotPoint). Towed somewhere and let go, that's its place from
-- then on, and its node follows it once it's that far from the old one.
-- Dry, it drifts, and it's lost after Sat.deorbit, as one in orbit would
-- come down.
local function keepInSpace(game, u, dt, planet, only)
	local clock = u.clock or 0
	planet = planet or game.field.space
	local towing = game.player and not game.player.dead and game.player.towTarget
	local moved
	for _, e in ipairs(game.entities) do
		local r = e.sat and not e.removed and not e.dead and Sat.get(u, e.sat)
		if r and only and r.field ~= only then r = nil end
		local b = r and e.body
		if b and not b:isDestroyed() then
			r.seenAt = clock
			Sat.fuel(u, r)
			local x, y = b:getPosition()
			if Sat.dry(r) and r.dryAt and clock - r.dryAt >= Sat.deorbit then
				game:addEffect({ kind = "explosion", x = x, y = y, r = 120, life = 0.4, t = 0, dust = true })
				Sat.lost(game, e)
				game:remove(e)
			elseif r.fixed and towing == e then
				e.spaceTowed = true
			elseif r.fixed and e.spaceTowed then
				-- let go: its new place on the wheel
				e.spaceTowed = nil
				if not r.wheel then r.wheel = true end
				local wx, wy = Sat.toWheel(planet, x, y, clock)
				local ox, oy = r.nodeX or r.x or wx, r.nodeY or r.y or wy
				r.x, r.y = wx, wy
				if (wx - ox) ^ 2 + (wy - oy) ^ 2 > T.fobNodeMove ^ 2 then moved = true end
			elseif r.fixed and r.wheel and not Sat.dry(r) and b:getType() == "dynamic" then
				local tx, ty = Sat.slotPoint(u, r, clock)
				local nx, ny = Sat.slotPoint(u, r, clock + 1)
				local ex, ey = (tx - x) * Sat.keepGain, (ty - y) * Sat.keepGain
				local m = math.sqrt(ex * ex + ey * ey)
				if m > Sat.keepMax then ex, ey = ex / m * Sat.keepMax, ey / m * Sat.keepMax end
				local vx, vy = b:getLinearVelocity()
				local k = math.min(1, dt * Sat.keepBlend)
				local wx, wy = nx - tx + ex, ny - ty + ey
				b:setLinearVelocity(vx + (wx - vx) * k, vy + (wy - vy) * k)
			end
		end
	end
	if moved then Sat.syncNodes(u) end
end

-- Every step, for each satellite on the map (Game:update, after the current).
function Sat.keep(game, dt)
	local u, w = game.universe, game.well
	if u and game.field and game.field.space and dt > 0 then return keepInSpace(game, u, dt) end
	-- (the bases out in the space round a planet's map, T.mergedPlanetSpace)
	local planet = game.field and require("src.fields").merged(game.fieldId)
	local outThere = planet and spaceField(planet)
	if u and outThere and dt > 0 then keepInSpace(game, u, dt, planet, outThere) end
	if not u or not (w or game.regions) or dt <= 0 then return end
	local clock = u.clock or 0
	for _, e in ipairs(game.entities) do
		local r = e.sat and not e.removed and not e.dead and Sat.get(u, e.sat)
		if r and outThere and r.field == outThere then r = nil end
		-- (round its own body's well: a merged moon's, T.mergedMoons)
		w = r and wellOf(game, r.field)
		local b = w and e.body
		if b and not b:isDestroyed() and b:getType() == "dynamic" then
			local x, y = b:getPosition()
			local vx, vy = b:getLinearVelocity()
			local wx, wy, k = vx, vy, math.min(1, dt * Sat.keepBlend)
			r.seenAt = clock
			if Sat.fuel(u, r) > 0 then
				local tx, ty = Sat.slotPoint(u, r, clock)
				local nx, ny = Sat.slotPoint(u, r, clock + 1)
				if tx then
					tx, ty, nx, ny = tx + w.x, ty + w.y, nx + w.x, ny + w.y
					local ex, ey = (tx - x) * Sat.keepGain, (ty - y) * Sat.keepGain
					local m = math.sqrt(ex * ex + ey * ey)
					if m > Sat.keepMax then ex, ey = ex / m * Sat.keepMax, ey / m * Sat.keepMax end
					wx, wy = nx - tx + ex, ny - ty + ey
				end
			else
				-- dry: its radial motion settles into the decay (the
				-- atmosphere takes over once it's down there)
				local dx, dy = x - w.x, y - w.y
				local d = math.max(1, math.sqrt(dx * dx + dy * dy))
				local ux, uy = dx / d, dy / d
				local vr = vx * ux + vy * uy
				local alt = r.alt
				if r.buoy then local sx, sy = Sat.slotPoint(u, r, clock); alt = sx and math.sqrt(sx * sx + sy * sy) or d end
				local want = -math.max(0, (alt or d) - Sat.planetR(r)) / Sat.deorbit
				if d <= Sat.planetR(r) + 40 then
					-- down: burnt up (a planet with no air or solid
					-- surface to do it, a gas giant's cloud tops)
					game:addEffect({ kind = "explosion", x = x, y = y, r = 120, life = 0.4, t = 0, dust = true })
					Sat.lost(game, e)
					game:remove(e)
				end
				wx, wy = vx + (want - vr) * ux, vy + (want - vr) * uy
			end
			if not e.removed then b:setLinearVelocity(vx + (wx - vx) * k, vy + (wy - vy) * k) end
		end
	end
	-- News satellites hail the player as they pass (in flight only).
	local p = game.player
	local pb = p and not p.dead and not p.removed and not p.comms and not p.dockState and game.state ~= "docked" and p.body
	if pb and not pb:isDestroyed() then
		local px, py = pb:getPosition()
		local R2 = Sat.broadcastRange * Sat.broadcastRange
		for _, e in ipairs(game.entities) do
			local r = e.sat and not e.removed and not e.dead and e.body and Sat.get(u, e.sat)
			if r and r.kind == "news" and not e.body:isDestroyed() then
				local sx, sy = e.body:getPosition()
				if (sx - px) ^ 2 + (sy - py) ^ 2 < R2 and Sat.mayHail(u, r) then
					if Sat.broadcast(game, e, p) then break end
				end
			end
		end
	end
end

-- Forward bases ------------------------------------------------------------
--
-- A forward base (kind "fob") is a station record of its own at key
-- "sat:<id>" (Game:stationRecord): its storage is the locker the Storage
-- tab shows, and its hangar list holds the moored hulls as plain ship
-- records (the same a station hangar keeps), each with rec.fobBerth, the
-- mooring it's on. Moorings are the satellite design's berths (Sat.moorings,
-- placed with the Shipyard's Moorings tool, the same as a hull's ship
-- berths: src/berths.lua), and a hull goes only on one it fits. Moored
-- hulls are drawn there, not flown; the Moorings tab (src/ui/fob.lua)
-- swaps into one, unloads a carried ship onto a free mooring, or loads
-- one onto your own berths.

local function fobKey(r) return "sat:" .. r.id end
-- A satellite's moorings: its design's berths.
function Sat.moorings(r)
	local def = r and data.wrecks[r.design]
	return def and def.berths or {}
end
-- The first free mooring of r that fits hullId (`except`: a moored record
-- whose own mooring counts as free), or nil.
function Sat.freeMooring(r, list, hullId, except)
	local B = require("src.berths")
	for i, b in ipairs(Sat.moorings(r)) do
		local taken = false
		for _, rec in ipairs(list) do if rec ~= except and rec.fobBerth == i then taken = true end end
		if not taken and B.fitsSize(b, hullId) then return i end
	end
end
-- The moored hulls of forward base r (universe u), each on its mooring
-- (an older record without one, or on one the design no longer has, is
-- given a free one it fits).
function Sat.moored(u, r)
	u.stations = u.stations or {}
	local rec = require("src.stockpile").record(u, fobKey(r))
	rec.hangar = rec.hangar or {}
	local n = #Sat.moorings(r)
	for _, ship in ipairs(rec.hangar) do
		if not ship.fobBerth or ship.fobBerth > n then ship.fobBerth = nil; ship.fobBerth = Sat.freeMooring(r, rec.hangar, ship.hull, ship) end
	end
	return rec.hangar
end
-- The moored hulls of a docked forward base station st.
function Sat.fobShips(game, st) return Sat.moored(game.universe, Sat.get(game.universe, st.sat)) end

-- Fly moored hull i; the ship you're in takes its place.
function Sat.fobSwap(game, i)
	local p = game.player
	local ds = p and p.dockState
	local st = ds and ds.done and ds.station
	if not st or not st.fob then return false, "NOT DOCKED AT A FORWARD BASE" end
	local list = Sat.fobShips(game, st)
	local rec = list[i]
	if not rec then return false, "NO SHIP ON THAT MOORING" end
	local r = Sat.get(game.universe, st.sat)
	local berth = Sat.freeMooring(r, list, p.hull.id, rec)
	if not berth then return false, "YOUR SHIP DOESN'T FIT A MOORING HERE" end
	local old = require("src.ship").record(p)
	old.fobBerth = berth
	local x, y = p.body:getPosition()
	local a = p.body:getAngle()
	local ship = game:spawnPlayer(rec)
	list[i] = old
	ship.body:setPosition(x, y); ship.body:setAngle(a)
	game.camera.x, game.camera.y = x, y
	local e = st.entity
	local idx = ds.satBerthIndex or 1
	local bx, by = Sat.berthOffset(e, ship, idx)
	ship.dockState = { station = st, phase = "done", done = true, t = 0, satBerth = { bx, by }, satBerthIndex = idx }
	if e then e.berthHeld = e.berthHeld or {}; e.berthHeld[idx] = ship end
	game.state = "docked"
	require("src.events").emit("swapship", ship, st)
	return true
end

-- Moor the ship on your berth `slot` (the last carried, if nil) here.
function Sat.fobUnload(game, st, slot)
	local p = game.player
	local carried = p.carried or {}
	if not slot then for k in pairs(carried) do slot = math.max(slot or 0, k) end end
	local rec = slot and carried[slot]
	if not rec then return false, "NOTHING ON YOUR BERTHS" end
	local list = Sat.fobShips(game, st)
	local berth = Sat.freeMooring(Sat.get(game.universe, st.sat), list, rec.hull)
	if not berth then return false, "NO FREE MOORING FITS THAT SHIP" end
	carried[slot] = nil
	rec.bay, rec.mooring, rec.fobBerth = nil, nil, berth
	list[#list + 1] = rec
	require("src.ship").updateMass(p)
	return true
end

-- Take moored hull i aboard one of your own berths.
function Sat.fobLoad(game, st, i)
	local p = game.player
	local B = require("src.berths")
	local list = Sat.fobShips(game, st)
	local rec = list[i]
	if not rec then return false, "NO SHIP ON THAT MOORING" end
	if B.count(p.hull) == 0 then return false, "YOUR SHIP HAS NO BERTHS" end
	local slot = B.free(p, rec.hull)
	if not slot then return false, "NO BERTH FITS THAT SHIP" end
	table.remove(list, i)
	rec.fobBerth = nil
	p.carried = p.carried or {}
	p.carried[slot] = rec
	require("src.ship").updateMass(p)
	return true
end

-- A forward base is gone: its locker spills as a container where it was
-- (when it's on the loaded map), and its moored hulls go with it.
function Sat.fobLost(universe, r)
	local game = Sat.game
	local rec = universe.stations and universe.stations[fobKey(r)]
	if not rec then return end
	local x, y
	local at = Sat.lostAt
	if game and game.universe == universe and at and at.id == r.id then x, y = at.x, at.y end
	if x and rec.storage and next(require("src.inventory.hold").totals(rec.storage)) then
		local c = game:spawnContainer(x, y, nil, false, rec.storage)
		c.loot = require("src.inventory.hold").totals(rec.storage)
	end
	local n = #(rec.hangar or {})
	universe.stations[fobKey(r)] = nil
	if r.owner ~= "player" then return end
	require("src.notify").post(universe, { kind = "alert", title = r.name .. " destroyed",
		text = n > 0 and ("%d moored ship%s lost with it"):format(n, n > 1 and "s" or "") or "Its locker spilled into space",
		key = "fob:" .. r.id })
end

-- Mark destroyed satellites: called when a husk with a sat id dies.
function Sat.lost(game, e)
	Sat.game = game
	if e.body and not e.body:isDestroyed() then
		local x, y = e.body:getPosition()
		Sat.lostAt = { id = e.sat, x = x, y = y }
	end
	local r = e.sat and Sat.get(game.universe, e.sat)
	if r then Sat.markLost(game.universe, r) end
end

-- Gone for good: its system posts a job to launch a replacement (free for
-- now). The replacement keeps the id, name and kind, so quests still find it.
function Sat.markLost(universe, r)
	if r.lost then return end
	r.lost = true
	if r.placed and r.kind == "fob" then Sat.fobLost(universe, r) end
	if r.placed then
		-- one the player put up: gone, no replacement (that's another package)
		require("src.sat_jobs").clear(universe, r.id, "satrefuel")
		store(universe)[r.id] = nil
		if Sat.inSpace(r.field) then Sat.syncNodes(universe) end
		require("src.events").emit("sat_lost", r.id, "player")
		return
	end
	require("src.sat_jobs").clear(universe, r.id, "satrefuel")
	require("src.sat_jobs").post(universe, r, "satlaunch")
end

-- The launch job is done: the slot is live again, and the next load of its
-- field spawns a fresh satellite at its home orbit.
function Sat.relaunch(universe, id, by)
	local r = Sat.get(universe, id)
	if not r or not r.lost then return false end
	r.lost, r.hp, r.spawnedAt = nil, nil, nil
	r.fuel, r.fuelAt, r.dryAt = 1, universe.clock or 0, nil
	require("src.events").emit("sat_launched", id, by)
	require("src.sat_jobs").clear(universe, id, "satlaunch")
	return true
end

-- Damage to a working satellite: off its own armor (the record's hp), the
-- whole thing at once. At zero it's knocked out: it goes dark and becomes an
-- ordinary wreck, which then breaks apart part by part when shot.
function Sat.damage(game, e, amount)
	local r = Sat.get(game.universe, e.sat)
	-- (knocked out, it's an ordinary wreck from now on: Sat.adopt made it
	-- its own kind, so it goes back to a husk)
	if not r then e.sat, e.kind = nil, "husk"; return end
	local def = data.wrecks[r.design]
	r.hp = (r.hp or (def and def.armor or 200)) - amount
	e.flash = 0.08
	if r.hp <= 0 then
		Sat.markLost(game.universe, r)
		e.sat, e.name, e.kind = nil, nil, "husk"
		game:spark(e.body:getX(), e.body:getY(), 24, { 1, 0.7, 0.35 })
		game:explode(e.body:getX(), e.body:getY(), (e.radius or 100) * 0.3, 0, 0)
	end
end

-- Where things are, for NPC work out at a satellite (src/sat_jobs.lua) ------

-- The live husk of a satellite on the loaded map.
function Sat.entity(game, id)
	for _, e in ipairs(game.entities or {}) do
		if e.sat == id and not e.removed and not e.dead and e.body and not e.body:isDestroyed() then return e end
	end
end

-- Its home position: its seeded layout slot, about the planet (the map's
-- origin). Online, Sat.entity gives where it has actually drifted to.
function Sat.home(universe, r, game)
	local x, y = Sat.restPoint(universe, r)
	if not x then return end
	if not game then return x, y end
	local _, cx, cy = wellOf(game, r.field)
	return cx + x, cy + y
end

-- The berth beside a satellite for `ship`, in world space, with the
-- berth's velocity (it turns and drifts with the satellite).
function Sat.berthPoint(e, ship, i)
	local bx, by = berthOffsetFor(e, ship, i)
	local x, y = e.body:getWorldPoint(bx, by)
	local vx, vy = e.body:getLinearVelocityFromWorldPoint(x, y)
	return x, y, vx, vy
end

-- Berths -------------------------------------------------------------------
--
-- A satellite's berths come from its design: every part ticked "Docking
-- module" in the editor has one berth, just off that part's outer side
-- (away from the satellite's centre). No runway, no tractor zone: a ship
-- locks on and is pulled to the berth. A design without one can't be
-- docked at. Each berth is claimed on its own: an NPC through its work
-- action's claim on the berth record (r.berths[i], saved with the
-- satellite), the player through the live husk's e.berthHeld[i] while
-- locked on. Neither takes a berth the other holds.
local dockCache = setmetatable({}, { __mode = "k" })
-- The design's docking parts: { cx, cy (part centre), ux, uy (outward),
-- reach (how far the part extends that way from its centre) }.
function Sat.docks(def)
	if not def then return {} end
	if dockCache[def] then return dockCache[def] end
	local out = {}
	for _, part in ipairs(def.parts or {}) do
		if part.dock and part.shape then
			local sh, cx, cy, n = part.shape, 0, 0, #part.shape / 2
			for k = 1, #sh, 2 do cx, cy = cx + sh[k], cy + sh[k + 1] end
			cx, cy = cx / n, cy / n
			local d = math.sqrt(cx * cx + cy * cy)
			local ux, uy = d > 1 and cx / d or 0, d > 1 and cy / d or 1
			local reach = 0
			for k = 1, #sh, 2 do reach = math.max(reach, (sh[k] - cx) * ux + (sh[k + 1] - cy) * uy) end
			out[#out + 1] = { cx = cx, cy = cy, ux = ux, uy = uy, reach = reach }
		end
	end
	dockCache[def] = out
	return out
end
function Sat.berthCount(r) return #Sat.docks(data.wrecks[r.design]) end
function Sat.berth(r, i)
	r.berths = r.berths or {}
	r.berths[i] = r.berths[i] or {}
	return r.berths[i]
end
-- The live player on berth i, if any.
function Sat.playerOn(e, i)
	local p = e and e.berthHeld and e.berthHeld[i]
	if p and not p.dead and not p.removed and p.dockState and p.dockState.station and p.dockState.station.entity == e then return p end
	if e and e.berthHeld then e.berthHeld[i] = nil end
end
-- An NPC's live claim on berth i.
function Sat.npcOn(universe, r, i)
	local b = r.berths and r.berths[i]
	local owner = b and b.actionOwner and universe.npcs and universe.npcs[b.actionOwner]
	local a = owner and owner.action
	return owner and owner.state ~= "dead" and a and not a.pausedAt and a.key == b.actionKey or false
end

-- Docking ------------------------------------------------------------------
--
-- A satellite docks like a small station: tap the tractor key on it in
-- range and, if its dock lever lets you in, the tractor beam (src/beam.lua)
-- pulls you to a berth beside the bus. Arrived, you're docked
-- (game.state = "docked") and the usual station screen opens with only the
-- tabs its services give. Launch leaves the berth. One ship at a time.

-- The satellite's services, as station service ids (Game.stationServices).
Sat.services = { vend = "market", repair = "repair" }

function Sat.permits(game, r, ship)
	local L = Sat.levers(r)
	local player = ship == game.player
	if L.dock == "anyone" then return true end
	if L.dock == "player" then return player end
	-- (or a captain carrying a ship out to this base for its owner)
	if L.dock == "self" then return player and (r.owner == "player" or require("src.player_contracts").deliveringTo(game.universe, r.id)) end
	if L.dock == "rep" and player and Sat.faction(r) then
		return (require("src.reputation").standing(game.universe, Sat.faction(r)) or 0) >= (r.minRep or 10)
	end
	if L.dock == "owner" then return not player and ship.faction ~= nil and ship.faction == Sat.faction(r) end
	return false
end

-- The station the docked screen sees: the satellite's own name, storage
-- key and services, with its body as the station's.
function Sat.station(game, e)
	local r = Sat.get(game.universe, e.sat)
	if not r then return nil end
	local L = Sat.levers(r)
	local services = {}
	for _, a in ipairs(L.actions or {}) do
		if Sat.services[a] then services[#services + 1] = Sat.services[a] end
	end
	e.satStation = e.satStation or {}
	local st = e.satStation
	st.sat, st.key, st.name, st.body, st.entity = r.id, "sat:" .. r.id, r.name, e.body, e
	st.marketId = "sat:" .. r.kind
	-- someone else's base: you're only here to hand over a ship, so no
	-- locker or moorings, just the Jobs tab (src/ui/cargo.lua)
	st.fob = r.kind == "fob" and r.owner == "player" or nil
	st.fobGuest = r.kind == "fob" and r.owner ~= "player" or nil
	st.def = { services = services, marketId = st.marketId, repairRate = 2 }
	return st
end

-- Where the berth is, in the satellite's frame: off the side of the bus the
-- ship came from.
-- side: -1 or 1, which berth; nil picks the one nearer the ship. A hub has
-- a berth pad off each docking arm; other satellites, either side of the bus.
-- Berth i, in the satellite's frame: off the outer side of its docking
-- part, far enough out for this ship's hull.
local function berthOffset(e, ship, i)
	local d = Sat.docks(e.hull)[i or 1]
	-- (no docking module: a service ship holds just off the bus)
	if not d then return 0, (e.radius or 300) * 0.25 + (ship.halfLength or 40) + 40 end
	local out = d.reach + (ship.halfLength or 40) + 30
	return d.cx + d.ux * out, d.cy + d.uy * out
end
berthOffsetFor = berthOffset

function Sat.request(game, e)
	local r = Sat.get(game.universe, e.sat)
	local p = game.player
	if not r or not p or p.dead or p.dockState then return false end
	-- the nearest free berth: neither an NPC's nor already the player's
	local count = Sat.berthCount(r)
	if count == 0 then game:toast("NO BERTH", 1.4); return false end
	local free, best
	for i = 1, count do
		if not Sat.playerOn(e, i) and not Sat.npcOn(game.universe, r, i) then
			local bx, by = e.body:getWorldPoint(berthOffset(e, p, i))
			local px, py = p.body:getPosition()
			local d = (bx - px) ^ 2 + (by - py) ^ 2
			if not best or d < best then free, best = i, d end
		end
	end
	if not free then game:toast("BERTH OCCUPIED", 1.4); return false end
	if not Sat.permits(game, r, p) then game:toast("DOCKING REFUSED", 1.6); return false end
	local st = Sat.station(game, e)
	local bx, by = berthOffset(e, p, free)
	p.dockState = { station = st, phase = "tractor", t = 0, satBerth = { bx, by }, satBerthIndex = free }
	p.intent.firePrimary, p.intent.fireSecondary, p.intent.fireTertiary = false, false, false
	e.berthHeld = e.berthHeld or {}
	e.berthHeld[free] = p
	game:toast("TRACTOR LOCK", 1.4)
	return true
end

-- One step of a ship docking at or docked beside a satellite.
function Sat.updateDock(game, ship, dt)
	local ds = ship.dockState
	local st = ds.station
	local e = st.entity
	if not e or e.removed or e.dead or not e.sat or not e.body or e.body:isDestroyed() then
		ship.dockState = nil
		if ship == game.player and game.state == "docked" then game.state = "playing" end
		return
	end
	ds.t = ds.t + dt
	local b, sb = ship.body, e.body
	local wx, wy = sb:getWorldPoint(ds.satBerth[1], ds.satBerth[2])
	local fvx, fvy = sb:getLinearVelocityFromWorldPoint(wx, wy)
	if ds.phase == "tractor" then
		local x, y = b:getPosition()
		local dx, dy = wx - x, wy - y
		local d = math.sqrt(dx * dx + dy * dy)
		if d > (e.radius or 300) * 2.5 then
			if e.berthHeld and ds.satBerthIndex then e.berthHeld[ds.satBerthIndex] = nil end
			ship.dockState, ship.dockCooldown = nil, 3
			game:toast("TRACTOR LOST", 1.4)
			return
		end
		local speed = math.min(260, math.max(40, d * 0.8))
		local near = 1 - math.min(1, d / ((e.radius or 300) * 2))
		require("src.beam").hold(game, ship, { t = ds.t, near = near, fvx = fvx, fvy = fvy,
			wx = dx / math.max(d, 1) * speed, wy = dy / math.max(d, 1) * speed,
			nose = sb:getAngle(), spin = sb:getAngularVelocity(), dt = dt })
		local vx, vy = b:getLinearVelocity()
		if d < 30 and (vx - fvx) ^ 2 + (vy - fvy) ^ 2 < 60 ^ 2 then
			ds.phase, ds.done, ds.t = "done", true, 0
			if ship == game.player then game.state = "docked" end
			require("src.events").emit("dock", ship, st)
		end
	else
		-- moored: ride along at the berth
		b:setPosition(wx, wy)
		b:setLinearVelocity(fvx, fvy)
		b:setAngularVelocity(sb:getAngularVelocity())
	end
end

Sat.berthOffset = berthOffset

-- Launch from a satellite berth: a gentle push away from the bus.
function Sat.undock(game, ship)
	local ds = ship.dockState
	local e = ds and ds.station.entity
	ship.dockState, ship.dockCooldown = nil, 2
	if e then
		if e.berthHeld and ds.satBerthIndex then e.berthHeld[ds.satBerthIndex] = nil end
		if e.body and not e.body:isDestroyed() then
			local x, y = ship.body:getPosition()
			local cx, cy = e.body:getPosition()
			local dx, dy = x - cx, y - cy
			local d = math.max(1, math.sqrt(dx * dx + dy * dy))
			local vx, vy = e.body:getLinearVelocityFromWorldPoint(x, y)
			ship.body:setLinearVelocity(vx + dx / d * 60, vy + dy / d * 60)
		end
	end
	require("src.events").emit("undock", ship, ds and ds.station)
end

return Sat
