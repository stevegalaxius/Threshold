--[[
	Content loader.

	Every hull, module, ammo type, salvage item and enemy is defined in a
	plain Lua file under data/, or under mods/<modname>/data/. Those files
	run in a sandbox: all they can do is call the registration functions
	below (hull, module, ammo, salvage, container, enemy, market) and use basic math, string
	and table helpers. They cannot touch files, globals or game state.

	The base game loads its own content through exactly the same path a mod
	would, and anything a mod defines with an existing id replaces the base
	definition. So "modding support" is just this file.
]]

local data = {
	hulls = {}, modules = {}, items = {}, enemies = {}, npcProfiles = {}, markets = {}, wrecks = {}, stations = {}, lootTables = {}, spawnSets = {}, sites = {}, icons = {}, satellites = {}, cyclerLoops = {}, sounds = {},
	-- definition order, so menus list things the way the data files do
	list = { hulls = {}, modules = {}, items = {}, enemies = {}, npcProfiles = {}, wrecks = {}, stations = {}, lootTables = {}, spawnSets = {}, sites = {}, icons = {}, cyclerLoops = {}, sounds = {} },
}

-- Slot families. A hardpoint takes a gun, artillery piece or laser; a bay
-- takes a launcher (missiles, torpedoes, drones). Which trigger fires each
-- is set per slot (see Ship.triggerFor).
local FAMILIES = { hardpoint = true, bay = true, engine = true, reactor = true, utility = true }
-- Module families. A "weapon" (gun, artillery, laser) fits a hardpoint;
-- every other family fits the slot of the same name.
local MODULE_FAMILIES = { weapon = true, bay = true, engine = true, reactor = true, utility = true }
local SIZES = { S = 1, M = 2, L = 3, any = 0 }   -- "any": shared slots every hull class uses alike
local WEAPON_KINDS = { cannon = true, laser = true, drill = true, missile = true, drone = true }
-- The ammo families a weapon chambers when it doesn't list its own
-- (weapon.chambers = { "artillery" }, { "artillery", "gun" }). A cannon is any
-- hardpoint weapon that fires ammo: what it chambers makes it a gun
-- or artillery. Lasers and drills take none.
data.CHAMBERS = { cannon = { "gun" }, missile = { "missile", "torpedo" }, drone = { "drone" } }
-- Older weapon kinds: a gun or artillery piece is a cannon that
-- chambers that ammo; a torpedo tube is a missile rack.
-- One laser kind with two ways to fire: a pulse (per-shot damage and
-- power, fireRate shots a second) or, with beam = true, a beam (per-second
-- damage and power while held). They fire down separate paths in Weapons.fire.
data.LASERS = { laser = true }
local MOUNTS = { fixed = true, gimbal = true, turret = true }
data.FAMILIES, data.SIZES = FAMILIES, SIZES

-- Every hull lists its slots in one order, so slot numbers mean the same
-- thing on every ship: weapons first (numbered as on the hull outline),
-- then bays, engines, reactors and computers. Within a family the authored
-- order stands.
data.SLOT_ORDER = { "hardpoint", "bay", "engine", "reactor", "utility" }
local SLOT_RANK = {}
for i, f in ipairs(data.SLOT_ORDER) do SLOT_RANK[f] = i end
function data.slotRank(slot) return SLOT_RANK[slot.family] or #data.SLOT_ORDER + 1 end

-- The canonical order of a slot list, as a permutation: perm[old] = new.
-- Returns nil when the list is already in order.
function data.slotPermutation(slots)
	local idx = {}
	for i = 1, #slots do idx[i] = i end
	table.sort(idx, function(a, b)
		local ra, rb = data.slotRank(slots[a]), data.slotRank(slots[b])
		if ra ~= rb then return ra < rb end
		return a < b
	end)
	local perm, moved = {}, false
	for new, old in ipairs(idx) do perm[old] = new; if old ~= new then moved = true end end
	return moved and perm or nil
end

-- A table keyed by slot number (loadout, triggers, loads) under a permutation.
function data.permuteSlots(t, perm)
	if type(t) ~= "table" or not perm then return t end
	local out = {}
	for k, v in pairs(t) do
		if type(k) == "number" and perm[k] then out[perm[k]] = v else out[k] = v end
	end
	return out
end

-- Put a slot list (and the loadout that goes with it) in canonical order,
-- in place. Returns the permutation used, or nil if nothing moved.
function data.sortSlots(slots, loadout)
	local perm = data.slotPermutation(slots)
	if not perm then return nil end
	local s = {}
	for old, new in pairs(perm) do s[new] = slots[old] end
	for i = 1, #s do slots[i] = s[i] end
	if loadout then
		local l = data.permuteSlots(loadout, perm)
		for k in pairs(loadout) do loadout[k] = nil end
		for k, v in pairs(l) do loadout[k] = v end
	end
	return perm
end

-- Does a module fit a hull slot?
function data.fits(slot, m)
	-- a module sized "any" fits a slot of any size (computers and utilities)
	if m.size ~= slot.size and m.size ~= "any" then return false end
	if m.family == "weapon" then return slot.family == "hardpoint" end
	-- computers, pods, tug beams and flares all go in utility slots
	return m.family == slot.family
end

-- A loadout made to fit the hull's slots. A module in a slot it doesn't fit
-- (the hull's slot layout changed, as with the Shipyard redesigns) moves to
-- the first empty slot it does fit instead of being dropped; unknown ids and
-- modules with no room go.
function data.fitLoadout(hull, loadout)
	local out, misfits = {}, {}
	local n = #hull.slots
	for i, id in pairs(loadout or {}) do
		local m = id and data.modules[id]
		if type(i) == "number" and m then
			if i <= n and data.fits(hull.slots[i], m) then out[i] = id else misfits[#misfits + 1] = { i = i, id = id } end
		end
	end
	table.sort(misfits, function(a, b) return a.i < b.i end)
	for _, f in ipairs(misfits) do
		for i, slot in ipairs(hull.slots) do
			if not out[i] and data.fits(slot, data.modules[f.id]) then out[i] = f.id; break end
		end
	end
	for i = 1, n do out[i] = out[i] or false end
	return out
end

local currentFile = "?"
-- Game content and workspace. The base game's data/ is all game content.
-- In a mod's data folder, only files under a namesake folder (data.NAMESAKE:
-- mods/shipyard/data/ships/, .../stations/, ...) are game content; every
-- other file, top level or any other folder, is workspace. That's where the
-- Shipyard saves by default and where tools/shipgen writes.
--
-- Workspace designs (hull, station, wreck, container, prop, satellite, icon)
-- load with workspace = true so the Shipyard can open them and the debug menu
-- (F1) can fly or park them, but nothing in the simulation uses them:
--   - they never replace a game definition with the same id (skipped, with a
--     warning), and a workspace icon doesn't resize its item's grid cells;
--   - dealers, factory lineups and enemies that name a workspace hull fail
--     to load (crossCheck);
--   - everything else in a workspace file (module, ammo, salvage, item,
--     enemy, market, site, spawn set, loot table, satellite orbits) is left
--     out entirely.
-- Moving a file into its namesake folder puts it in the game.
data.NAMESAKE = { ships = true, stations = true, wrecks = true, satellites = true, icons = true, modules = true, weapons = true,
	items = true, enemies = true, markets = true, sites = true, spawn_sets = true, loot_tables = true, sounds = true }
local workspace = false

-- Is the file at this path (in the save folder or the game) game content?
function data.inGame(path)
	local seg = path:match("^mods/[^/]+/data/(.*)$")
	if not seg then return true end
	local first, rest = seg:match("^([^/]+)/(.+)$")
	return first ~= nil and data.NAMESAKE[first] == true and rest ~= nil
end

local function fail(msg)
	error(("%s: %s"):format(currentFile, msg), 0)
end

local function need(def, field, kind)
	if def[field] == nil then fail(("%s '%s' is missing '%s'"):format(kind, tostring(def.id), field)) end
end

local function register(category, kind, def)
	if type(def) ~= "table" then fail(kind .. " expects a table, like " .. kind .. " { id = ... }") end
	need(def, "id", kind)
	need(def, "name", kind)
	if not data[category][def.id] then table.insert(data.list[category], def.id) end
	def.source = currentFile
	data[category][def.id] = def
	if category == "hulls" or category == "modules" or category == "items" then
		data.fittingRevision = (data.fittingRevision or 0) + 1
	end
	return def
end

-- The functions data files are allowed to call ---------------------------

local HullShape = require("src.hullshape")

local api = {}

local function prepareHull(def)
	if type(def) ~= "table" then fail("hull expects a table") end
	def.agility = nil   -- derived handling (Ship.agility) is redone from the stats
	need(def, "id", "hull"); need(def, "name", "hull")
	for _, f in ipairs({ "mass", "armor", "hold", "drag", "slots" }) do need(def, f, "hull") end
	if not def.shape and not def.parts then fail(("hull '%s' needs a shape or parts"):format(def.id)) end
	local LAYERS = { hull = true, detail = true, glow = true }
	for i, part in ipairs(def.parts or {}) do
		local function bad(what) fail(("hull '%s' part %d: %s"):format(def.id, i, what)) end
		if part.layer ~= nil and not LAYERS[part.layer] then bad("unknown layer '" .. tostring(part.layer) .. "' (use hull, detail or glow)") end
		if part.color ~= nil and (type(part.color) ~= "table" or #part.color < 3) then bad("color should be { r, g, b }") end
		if part.tint ~= nil and (type(part.tint) ~= "table" or #part.tint < 3) then bad("tint should be { r, g, b }") end
		if part.paint ~= nil and part.paint ~= "primary" and part.paint ~= "secondary" then bad("paint should be primary or secondary (leave it out for bare metal)") end
		if part.armor ~= nil and type(part.armor) ~= "number" then bad("armor should be a number") end
		if part.shade ~= nil and type(part.shade) ~= "number" then bad("shade should be a number") end
		if part.mass ~= nil and type(part.mass) ~= "number" then bad("mass should be a number") end
		if part.lights ~= nil then
			if type(part.lights) ~= "table" then bad("lights should be a list") end
			for j, l in ipairs(part.lights) do
				if type(l.x) ~= "number" or type(l.y) ~= "number" then bad(("light %d needs x and y"):format(j)) end
				if (l.w ~= nil and type(l.w) ~= "number") or (l.h ~= nil and type(l.h) ~= "number") then bad(("light %d: w and h should be numbers"):format(j)) end
				if l.kind ~= nil and l.kind ~= "window" and l.kind ~= "nav" and l.kind ~= "strobe" then bad(("light %d has unknown kind '%s' (use window, nav or strobe)"):format(j, tostring(l.kind))) end
			end
		end
	end
	local ok, err = pcall(HullShape.prepare, def)
	if not ok then fail(err) end
	-- radius: half the hull's width, unless it says. Ships collide in their
	-- drawn shape; radius is for the spine, distances and thruster size.
	if not def.radius then
		local w = 0
		for k = 2, #def.shape, 2 do w = math.max(w, math.abs(def.shape[k])) end
		def.radius = math.max(4, math.floor(w + 0.5))
	end
	-- spinRadius: what turning inertia is worked out from (m * r^2 / 2).
	-- Half the width alone made a ship wider than it is long spin like a
	-- huge disc; take the smaller of half the width and half the length, so
	-- long ships turn as before and wide ones turn like a long ship turned
	-- sideways.
	local nose, tail = 0, 0
	for k = 1, #def.shape, 2 do nose, tail = math.max(nose, def.shape[k]), math.min(tail, def.shape[k]) end
	def.spinRadius = math.max(4, math.min(def.radius, (nose - tail) / 2))
	def.turn = def.turn or 0
	def.bonuses = def.bonuses or {}
	def.mount = def.mount or "gimbal"
	if def.paints ~= nil then
		if type(def.paints) ~= "table" then fail(("hull '%s': paints should be a list of preset names"):format(def.id)) end
		for _, n in ipairs(def.paints) do
			if not require("src.paint").find(n) then fail(("hull '%s' has unknown paint '%s' (see src/paint.lua)"):format(def.id, tostring(n))) end
		end
	end
	if def.helm and def.helm ~= "strafe" and def.helm ~= "turn" then fail(("hull '%s' has unknown helm '%s' (use strafe or turn)"):format(def.id, tostring(def.helm))) end
	if not MOUNTS[def.mount] then fail(("hull '%s' has unknown mount '%s' (use fixed, gimbal or turret)"):format(def.id, tostring(def.mount))) end
	for i, slot in ipairs(def.slots) do
		if slot.mount and not MOUNTS[slot.mount] then fail(("hull '%s' slot %d has unknown mount '%s'"):format(def.id, i, tostring(slot.mount))) end
		if not FAMILIES[slot.family] then fail(("hull '%s' slot %d has unknown family '%s'"):format(def.id, i, tostring(slot.family))) end
		if slot.trigger and slot.trigger ~= "primary" and slot.trigger ~= "secondary" and slot.trigger ~= "tertiary" then fail(("hull '%s' slot %d has unknown trigger '%s' (use primary, secondary or tertiary)"):format(def.id, i, tostring(slot.trigger))) end
		if not SIZES[slot.size] then fail(("hull '%s' slot %d has unknown size '%s' (use S, M, L or any)"):format(def.id, i, tostring(slot.size))) end
		-- weapon slots always sit on the hull (an unplaced one fires from
		-- the centre, so that's where its marker goes)
		if (slot.family == "hardpoint" or slot.family == "bay") and not slot.x then slot.x, slot.y = 0, 0 end
	end
	-- canonical slot order; the file's own order is kept as slotRemap
	-- (file index -> slot number) so other data and old saves can follow
	def.slotRemap = data.sortSlots(def.slots, def.loadout)
	if def.slotRemap then
		for _, v in ipairs(def.variants or {}) do v.loadout = data.permuteSlots(v.loadout, def.slotRemap) end
	end
end

function api.hull(def)
	prepareHull(def)
	return register("hulls", "hull", def)
end

-- Validate and prepare an isolated preview without replacing a catalogue hull.
function data.prepareHull(def)
	local ok, err = pcall(prepareHull, def)
	if not ok then return nil, err end
	return def
end

-- A wreck: a derelict built from parts, placed in the world rather than
-- left by a ship. It drifts, can be looted, and breaks apart part by part
-- like a ship's wreck (src/game.lua, Game:spawnWreck).
--   parts   as for hulls (src/hullshape.lua)
--   armor   toughness (default 200)    hold  m3 for its loot (default 20)
--   mass    tonnes (default 100)
--   loot    what it can turn up: { { item, min, max, chance }, ... }
-- A prop is the same with no loot: debris, beacons, scenery.
local function wreckLike(kind, def)
	register("wrecks", kind, def)
	if not def.parts then fail(("%s '%s' needs parts"):format(kind, def.id)) end
	local ok, err = pcall(HullShape.prepare, def)
	if not ok then fail(err) end
	def.kind = kind
	def.armor, def.hold, def.mass = def.armor or 200, def.hold or 20, def.mass or 100
	def.loot = def.loot or {}
	def.slots = {}
	for i, l in ipairs(def.loot) do
		if type(l) ~= "table" or type(l[1]) ~= "string" then fail(("%s '%s' loot %d should be { item, min, max, chance }"):format(kind, def.id, i)) end
	end
	-- radius: half its width, as for hulls
	local w = 0
	for k = 2, #def.shape, 2 do w = math.max(w, math.abs(def.shape[k])) end
	def.radius = def.radius or math.max(4, math.floor(w + 0.5))
end

-- A container: an object drawn in parts (Shipyard) that holds loot, filled
-- by its loot table (lootTable = id, or an inline loot list) when placed.
-- Kept in data.wrecks with the props; "wreck" is the old name and loads as
-- a container.
local function objectContainer(def) wreckLike("container", def) end
api.wreck = objectContainer

-- Loot tables (src/loot_tables.lua): what containers and crates hold.
--   loot_table { id, rolls = { min, max }, guaranteed = { entry, ... },
--                entries = { { item = id, min, max, weight } or
--                            { table = id, weight }, ... },
--                areas = { area = true, ... }? (only there) }
function api.loot_table(def)
	def.name = def.name or def.id
	register("lootTables", "loot_table", def)
	def.rolls = def.rolls or { 1, 1 }
	def.entries, def.guaranteed = def.entries or {}, def.guaranteed or {}
end
-- Spawn sets (src/spawn.lua): what gets placed in an area, once per save.
--   spawn_set { id, area = id or areas = { ... }, place = {
--     { container = object id | item = crate item id, count = { min, max },
--       loot = table id, zone = "field" | "lanes" | { x, y, r } }, ... } }
function api.spawn_set(def)
	def.name = def.name or def.id
	register("spawnSets", "spawn_set", def)
	def.place = def.place or {}
end
-- Sites (src/sites.lua): instanced places a mass driver can fire you to,
-- each a chain of pockets joined by acceleration gates. See data/sites.lua.
function api.site(def)
	def.name = def.name or def.id
	register("sites", "site", def)
	def.pockets = def.pockets or {}
	def.color = def.color or { 0.6, 0.8, 1 }
end
function api.prop(def) def.loot = {}; wreckLike("prop", def) end
-- A satellite design (data/satellites/): built and spawned like a prop, but
-- listed on its own in the Shipyard. src/satellites.lua places and runs them.
function api.satellite(def) def.loot = {}; wreckLike("satellite", def) end

-- Satellites in a field's orbit (src/satellites.lua, data/satellite_orbits.lua).
-- One entry per field; a later one (a mod) replaces it.
function api.satellites(def)
	if type(def) ~= "table" or type(def.field) ~= "string" then fail("satellites expects { field = id, ... }") end
	def.source = currentFile
	data.satellites[def.field] = def
end

-- A cycler loop (data/cyclers.lua, src/cyclers.lua): the planets its
-- cyclers call at, in order, and how often each stop sees a departure.
function api.cyclerLoop(def)
	register("cyclerLoops", "cyclerLoop", def)
	if type(def.stops) ~= "table" or #def.stops < 2 then fail(("cycler loop '%s' needs at least two stops"):format(def.id)) end
	if type(def.cadence) ~= "number" or def.cadence <= 0 then fail(("cycler loop '%s' needs a cadence in seconds"):format(def.id)) end
	def.berths = def.berths or 12
	def.cargo = def.cargo or 600
	return def
end

-- A sound recipe (data/sounds.lua, src/sound/synth.lua): layers added up.
function api.sound(def)
	if type(def) == "table" then def.name = def.name or def.id end
	register("sounds", "sound", def)
	if type(def.layers) ~= "table" or #def.layers == 0 then fail(("sound '%s' needs layers"):format(def.id)) end
	for i, l in ipairs(def.layers) do
		if type(l) ~= "table" then fail(("sound '%s' layer %d should be a table"):format(def.id, i)) end
		if l.wave ~= nil and not require("src.sound.synth").WAVES[l.wave] then fail(("sound '%s' layer %d has unknown wave '%s'"):format(def.id, i, tostring(l.wave))) end
	end
	return def
end

-- A wreck or prop made at runtime (the Shipyard's test spawn).
function data.defineWreck(def)
	local was = currentFile
	currentFile = "shipyard"
	local ok, err = pcall(def.kind == "prop" and api.prop or def.kind == "satellite" and api.satellite or api.wreck, def)
	currentFile = was
	if not ok then return nil, err end
	return def
end

-- A station layout (src/stations.lua has the format and the generated
-- wheels). One part says dock = true: its box is the docking module, door
-- at its +x end.
local STATION_ROLES = { habitat = true, shipyard = true, customs = true, mine = true }
function api.station(def)
	if not def.name then def.name = def.id end
	register("stations", "station", def)
	if not def.parts then fail(("station '%s' needs parts"):format(def.id)) end
	-- role: which A-Life smart terrain the station is (habitat, shipyard,
	-- customs, mine). Left out, it's a plain station.
	if def.role ~= nil and not STATION_ROLES[def.role] then
		fail(("station '%s' has unknown role '%s' (use habitat, shipyard, customs or mine)"):format(def.id, tostring(def.role)))
	end
	local ok, err = pcall(HullShape.prepare, def)
	if not ok then fail(err) end
	-- every part tagged dock is a docking module. Its frame points from the
	-- station's centre out through the part by default; authored heading,
	-- entrance and dimensions override that geometry for any station shape.
	-- dockBoth opens both ends of the same frame.
	def.docks = {}
	for _, part in ipairs(def.parts) do
		if part.dock then
			local ok,d=pcall(require("src.dock_geometry").build,part)
			if not ok then fail(("station '%s': %s"):format(def.id,d)) end
			table.insert(def.docks, d)
		end
	end
	if #def.docks == 0 then fail(("station '%s' needs a part with dock = true"):format(def.id)) end
	-- berths: parking spots outside, { x, y, heading (degrees, the way the
	-- parked ship faces), size (the longest ship half-length that fits) }.
	-- Arriving ships take a free one that fits; the rest go inside.
	if def.berths ~= nil and type(def.berths) ~= "table" then fail(("station '%s': berths should be a list"):format(def.id)) end
	-- rotors: parts that turn on their own, apart from the station's core
	-- (where the docks and berths are). rotors = { name = { x, y (the
	-- pivot, default 0, 0), spin (radians a second; left out, the
	-- location's spin), over (drawn on top of the core instead of under
	-- it) } }, and each turning part says rotor = "name".
	-- Every part without a rotor is the core, which holds still.
	if def.rotors ~= nil and type(def.rotors) ~= "table" then fail(("station '%s': rotors should be a table"):format(def.id)) end
	def.staticParts, def.rotorParts = nil, nil
	if def.rotors and next(def.rotors) then
		def.staticParts, def.rotorParts = {}, {}
		for name, r in pairs(def.rotors) do
			if type(r) ~= "table" then fail(("station '%s': rotor '%s' should be a table"):format(def.id, tostring(name))) end
			if r.over ~= nil and type(r.over) ~= "boolean" then fail(("station '%s': rotor '%s' over should be true or false"):format(def.id, tostring(name))) end
			for _, f in ipairs({ "x", "y", "spin" }) do
				if r[f] ~= nil and type(r[f]) ~= "number" then fail(("station '%s': rotor '%s' %s should be a number"):format(def.id, tostring(name), f)) end
			end
			def.rotorParts[name] = {}
		end
		for _, part in ipairs(def.parts) do
			if part.rotor ~= nil then
				local list = def.rotorParts[part.rotor]
				if not list then fail(("station '%s': part '%s' names unknown rotor '%s'"):format(def.id, tostring(part.name), tostring(part.rotor))) end
				if part.dock then fail(("station '%s': dock part '%s' can't be on a rotor"):format(def.id, tostring(part.name))) end
				table.insert(list, part)
			else
				table.insert(def.staticParts, part)
			end
		end
	end
	-- turrets: the design's hardpoints { x, y, module, turn (degrees a
	-- second, default 90) }. The module says what kind of mount it is (a
	-- turret gun or a bay); what each station mounts there, and its rounds,
	-- are its own (src/station_arms.lua).
	if def.turrets ~= nil and type(def.turrets) ~= "table" then fail(("station '%s': turrets should be a list"):format(def.id)) end
	for j, t in ipairs(def.turrets or {}) do
		if type(t.x) ~= "number" or type(t.y) ~= "number" then fail(("station '%s': turret %d needs x and y"):format(def.id, j)) end
		local m = data.modules[t.module]
		if not (m and m.weapon) then
			fail(("station '%s': turret %d: '%s' isn't a weapon module"):format(def.id, j, tostring(t.module)))
		end
		t.turn = t.turn or 90
		if t.heading ~= nil and type(t.heading) ~= "number" then fail(("station '%s': turret %d heading should be a number"):format(def.id, j)) end
	end
	for j, b in ipairs(def.berths or {}) do
		if type(b.x) ~= "number" or type(b.y) ~= "number" then fail(("station '%s': berth %d needs x and y"):format(def.id, j)) end
		b.heading = b.heading or 0
		b.size = b.size or 80
		if type(b.heading) ~= "number" or type(b.size) ~= "number" then fail(("station '%s': berth %d heading and size should be numbers"):format(def.id, j)) end
	end
	def.dock = def.docks[1]
	local reach = 0
	for k = 1, #def.shape, 2 do reach = math.max(reach, math.sqrt(def.shape[k] ^ 2 + def.shape[k + 1] ^ 2)) end
	def.radius = reach
	def.slots = {}
end

function data.defineStation(def)
	local was = currentFile
	currentFile = "stations"
	local ok, err = pcall(api.station, def)
	currentFile = was
	if not ok then return nil, err end
	return def
end

function api.module(def)
	register("modules", "module", def)
	need(def, "family", "module"); need(def, "size", "module"); need(def, "mass", "module")
	if not MODULE_FAMILIES[def.family] then fail(("module '%s' has unknown family '%s'"):format(def.id, tostring(def.family))) end
	if not SIZES[def.size] then fail(("module '%s' has unknown size '%s'"):format(def.id, tostring(def.size))) end
	if def.computer then
		for _,field in ipairs({"radarRange","uplinkRange","lookahead","predictionTime","lockCone","controlLimit"}) do
			local value=def[field]
			if value~=nil and (type(value)~="number" or value~=value or value<=0 or value==math.huge) then
				fail(("computer '%s': %s must be a positive finite number"):format(def.id,field))
			end
		end
		if def.lockCone and def.lockCone>180 then fail(("computer '%s': lockCone must be at most 180 degrees"):format(def.id)) end
		if def.controlLimit and def.controlLimit%1~=0 then fail(("computer '%s': controlLimit must be an integer"):format(def.id)) end
	end
	if def.weapon and def.weapon.chambers ~= nil and type(def.weapon.chambers) ~= "table" then
		fail(("module '%s': chambers should be a list of ammo families, like { \"gun\", \"artillery\" }"):format(def.id))
	end
	if def.weapon and not WEAPON_KINDS[def.weapon.kind] then
		fail(("module '%s' has unknown weapon kind '%s'"):format(def.id, tostring(def.weapon.kind)))
	end
end

function api.ammo(def)
	register("items", "ammo", def)
	need(def, "family", "ammo"); need(def, "size", "ammo"); need(def, "volume", "ammo"); need(def, "mass", "ammo")
	need(def, "shot", "ammo")
	def.kind = "ammo"
end

function api.salvage(def)
	register("items", "salvage", def)
	need(def, "volume", "salvage"); need(def, "mass", "salvage"); need(def, "price", "salvage")
	def.kind = "salvage"
end

-- A container: an item you can stow in a hold when it's empty, and a
-- floating box with a grid of its own (grid = { w, h }) when it isn't.
-- lootTable names what a loaded one holds (data/loot_tables.lua); an
-- older fill list ({ item, min, max, chance }) still works.
-- A container with parts is instead an object drawn in the Shipyard (above).
function api.container(def)
	if type(def) == "table" and def.parts then return objectContainer(def) end
	register("items", "container", def)
	for _, f in ipairs({ "volume", "mass", "price", "w", "h", "grid", "hp", "body" }) do need(def, f, "container") end
	def.kind, def.stack = "container", 1
	def.fill = def.fill or {}
end

-- Item art (src/icons.lua): drawn in the Shipyard's Icons tab, keyed by the
-- item it's for. A later file for the same item replaces the earlier one.
local function prepareIcon(def)
	if type(def) ~= "table" then fail("icon expects a table, like icon { id = ..., item = ..., parts = { ... } }") end
	need(def, "item", "icon")
	def.id = def.id or ("icon_" .. def.item)
	def.parts = def.parts or (def.boxes and {}) or nil
	if type(def.parts) ~= "table" then fail(("icon '%s' needs parts or boxes"):format(def.id)) end
	if def.boxes ~= nil then
		if type(def.boxes) ~= "table" then fail(("icon '%s': boxes should be a list"):format(def.id)) end
		for i, b in ipairs(def.boxes) do
			for _, f in ipairs({ "x", "y", "z", "w", "d", "h" }) do
				if b[f] ~= nil and type(b[f]) ~= "number" then fail(("icon '%s' box %d: %s should be a number"):format(def.id, i, f)) end
			end
			for _, f in ipairs({ "w", "d", "h" }) do
				if b[f] ~= nil and b[f] <= 0 then fail(("icon '%s' box %d: %s should be above 0"):format(def.id, i, f)) end
			end
		end
	end
	local LAYERS = { hull = true, detail = true, glow = true }
	for i, part in ipairs(def.parts) do
		local function bad(what) fail(("icon '%s' part %d: %s"):format(def.id, i, what)) end
		if type(part.shape) ~= "table" or #part.shape < 6 or #part.shape % 2 ~= 0 then bad("shape should be at least three x, y points") end
		if part.layer ~= nil and not LAYERS[part.layer] then bad("unknown layer '" .. tostring(part.layer) .. "' (use hull, detail or glow)") end
		if part.color ~= nil and (type(part.color) ~= "table" or #part.color < 3) then bad("color should be { r, g, b }") end
		if part.tint ~= nil and (type(part.tint) ~= "table" or #part.tint < 3) then bad("tint should be { r, g, b }") end
		if part.paint ~= nil and part.paint ~= "primary" and part.paint ~= "secondary" then bad("paint should be primary or secondary") end
	end
	for _, f in ipairs({ "w", "h" }) do
		local v = def[f]
		if v ~= nil and (type(v) ~= "number" or v < 1 or v % 1 ~= 0) then fail(("icon '%s': %s should be a whole number of cells"):format(def.id, f)) end
	end
	-- stats: the item's numbers set in the Shipyard (price, stack, mass ...,
	-- and shot = { damage ... } for ammo), laid over data/items.lua
	if def.stats ~= nil then
		if type(def.stats) ~= "table" then fail(("icon '%s': stats should be a table"):format(def.id)) end
		for k, v in pairs(def.stats) do
			if k == "shot" then
				if type(v) ~= "table" then fail(("icon '%s': stats.shot should be a table"):format(def.id)) end
				for sk, sv in pairs(v) do
					if type(sv) ~= "number" and type(sv) ~= "boolean" then fail(("icon '%s': stats.shot.%s should be a number"):format(def.id, sk)) end
				end
			elseif k == "id" or k == "kind" or k == "w" or k == "h" then fail(("icon '%s': stats can't set %s"):format(def.id, k))
			elseif type(v) ~= "number" and type(v) ~= "string" and type(v) ~= "boolean" then fail(("icon '%s': stats.%s should be a number or text"):format(def.id, k)) end
		end
		if def.stats.price ~= nil and (type(def.stats.price) ~= "number" or def.stats.price < 0) then fail(("icon '%s': price should be 0 or more"):format(def.id)) end
		if def.stats.stack ~= nil and (type(def.stats.stack) ~= "number" or def.stats.stack < 1 or def.stats.stack % 1 ~= 0) then fail(("icon '%s': stack should be a whole number, 1 or more"):format(def.id)) end
	end
	def.reach = nil
	if def.boxes then require("src.icons").syncBoxes(def) end
	return def
end

function api.icon(def)
	prepareIcon(def)
	def.source = currentFile
	-- the icon's footprint (from the editor's size boxes) is the item's grid size
	local item = data.items[def.item]
	if item and def.w and def.h and not workspace then
		item.w, item.h = def.w, def.h
		if package.loaded["src.inventory.shapes"] then package.loaded["src.inventory.shapes"].reset() end
	end
	if item and def.stats and not workspace then
		for k, v in pairs(def.stats) do
			if k == "shot" then
				item.shot = item.shot or {}
				for sk, sv in pairs(v) do item.shot[sk] = sv end
			else item[k] = v end
		end
		if package.loaded["src.inventory.shapes"] then package.loaded["src.inventory.shapes"].reset() end
	end
	if not data.icons[def.item] then table.insert(data.list.icons, def.item) end
	data.icons[def.item] = def
	return def
end

-- Register an icon from the Shipyard now: def, or nil, error.
function data.defineIcon(def)
	local ok, err = pcall(api.icon, def)
	if not ok then return nil, err end
	return def
end

-- Market profiles have their own identity; station placements reference them explicitly.
function api.market(def)
	if type(def) ~= "table" then fail("market expects a table, like market { station = ..., sells = { ... } }") end
	if type(def.id or def.location) ~= "string" then fail("market needs an explicit id") end
 def.station=def.station or def.id or def.location
	if def.location ~= nil and type(def.location) ~= "string" then fail("market location must be an ID string") end
	if def.shops ~= nil then
		if type(def.shops) ~= "table" or #def.shops == 0 then fail(("market '%s': shops must be a list"):format(def.station)) end
		for i, shop in ipairs(def.shops) do
			if type(shop.name) ~= "string" then fail(("market '%s' shop %d is missing 'name'"):format(def.station, i)) end
			if type(shop.sells) ~= "table" then fail(("market '%s' shop '%s' is missing 'sells'"):format(def.station, shop.name)) end
		end
	elseif type(def.sells) ~= "table" then fail(("market '%s' is missing 'sells' (or 'shops')"):format(def.station)) end
	if def.ships ~= nil then fail(("market '%s': ships is gone; use dealer = { name, hulls, lots, ... } (src/dealers.lua)"):format(def.station)) end
	if def.dealer ~= nil then
		local d = def.dealer
		-- A maker's yard leaves hulls out: data/manufacturers.lua fills them in.
		if type(d) ~= "table" or (d.hulls ~= nil and type(d.hulls) ~= "table") then fail(("market '%s': dealer needs a hulls list"):format(def.station)) end
		-- A reserved service yard can exist before its faction has an authored fleet.
		if d.hulls and #d.hulls == 0 and not (type(d.service) == "string" and d.lots == 0 and not d.assembly) then
			fail(("market '%s': dealer needs at least one hull"):format(def.station))
		end
		d.name = d.name or (def.station .. " shipyard")
		d.lots = d.lots or 6
	end
	def.source = currentFile
	data.markets[def.id or def.location] = def
end

-- How a persistent NPC flies and fights, picked by its job
-- (src/npc_profile.lua). The same shape as an enemy, minus waves.
function api.npc_profile(def)
	register("npcProfiles", "npc_profile", def)
	need(def, "hull", "npc_profile"); need(def, "ai", "npc_profile")
end

function api.enemy(def)
	register("enemies", "enemy", def)
	need(def, "hull", "enemy"); need(def, "ai", "enemy")
	if def.livery ~= nil and (type(def.livery) ~= "table" or type(def.livery.primary) ~= "table") then
		error(("enemy '%s': livery should be { primary = { r, g, b }, secondary = { r, g, b }? }"):format(tostring(def.id)), 0)
	end
end

-- A hull made at runtime (the F2 editor's test flight). Errors come back
-- as nil, message instead of being thrown.
function data.defineHull(def)
	local was = currentFile
	currentFile = "shipyard"
	local ok, err = pcall(api.hull, def)
	currentFile = was
	if not ok then return nil, err end
	return def
end

local addModuleItems
-- A weapon module made at runtime (the Shipyard's Weapons tab). Errors
-- come back as nil, message instead of being thrown.
function data.defineModule(def)
	local was = currentFile
	currentFile = "shipyard"
	local ok, err = pcall(api.module, def)
	currentFile = was
	if not ok then return nil, err end
	addModuleItems()
	return def
end

-- Loading ------------------------------------------------------------------

local function sandbox()
	local env = {
		math = math, string = string, table = table,
		pairs = pairs, ipairs = ipairs, tostring = tostring, tonumber = tonumber,
		type = type, unpack = unpack, select = select, print = print,
	}
	for k, fn in pairs(api) do env[k] = fn end
	return env
end

-- What a workspace file may define: designs, kept apart from the game's.
-- kind -> where a game definition with the same id would be, and its id.
local DESIGNS = {
	hull = { "hulls", "id" }, station = { "stations", "id" }, icon = { "icons", "item" },
	wreck = { "wrecks", "id" }, container = { "wrecks", "id" }, prop = { "wrecks", "id" }, satellite = { "wrecks", "id" },
}
local workspaceEnv
local function workspaceSandbox()
	if workspaceEnv then return workspaceEnv end
	local env = sandbox()
	for kind, fn in pairs(api) do
		local where = DESIGNS[kind]
		if where then
			env[kind] = function(def)
				local key = type(def) == "table" and def[where[2]]
				local old = key and data[where[1]][key]
				if old and not old.workspace then
					print(("[data] %s: skipped workspace %s '%s'; the game's (%s) keeps that id"):format(currentFile, kind, tostring(key), old.source or "?"))
					return def
				end
				local out = fn(def)
				def.workspace = true
				return out
			end
		else
			env[kind] = function()
				print(("[data] %s: %s left out (workspace; move the file into a namesake folder to load it)"):format(currentFile, kind))
			end
		end
	end
	workspaceEnv = env
	return env
end

local function loadFile(path)
	currentFile = path
	local source = love.filesystem.read(path)
	local chunk, err = loadstring(source, "@" .. path)
	if not chunk then error(err, 0) end
	workspace = not data.inGame(path)
	setfenv(chunk, workspace and workspaceSandbox() or sandbox())
	chunk()
	workspace = false
end

local loadFolder
function loadFolder(folder)
	local files = love.filesystem.getDirectoryItems(folder)
	table.sort(files)
	-- files first, then subfolders (the Shipyard lets you sort designs into folders)
	local n = 0
	for _, name in ipairs(files) do
		if name:match("%.lua$") then loadFile(folder .. "/" .. name); n = n + 1 end
	end
	if folder:sub(1, 5) == "mods/" then print(("[data] %s: %d file%s"):format(folder, n, n == 1 and "" or "s")) end
	for _, name in ipairs(files) do
		local sub = folder .. "/" .. name
		if love.filesystem.getInfo(sub, "directory") then loadFolder(sub) end
	end
end

-- The ammo families a weapon chambers (see data.CHAMBERS).
function data.chambers(w)
	return w and (w.chambers or data.CHAMBERS[w.kind]) or {}
end

-- Every ammo a weapon module can load: a family it chambers, in its exact
-- caliber (hardpoint weapons) or its size or smaller (bay launchers). Its
-- first chambered family comes first, then biggest and standard rounds first.
function data.ammoOptions(module)
	local w = module.weapon
	local out = {}
	local rank = {}
	for i, fam in ipairs(data.chambers(w)) do rank[fam] = i end
	for _, id in ipairs(data.list.items) do
		local item = data.items[id]
		if item.kind == "ammo" and rank[item.family] then
			-- a gun's caliber is its size unless it says otherwise (twin mounts)
			local fits = item.size == (w.caliber or module.size)
			if module.family == "bay" then fits = SIZES[item.size] <= SIZES[module.size] end
			if fits then table.insert(out, id) end
		end
	end
	table.sort(out, function(a, b)
		local ia, ib = data.items[a], data.items[b]
		if ia.family ~= ib.family then return rank[ia.family] < rank[ib.family] end
		if ia.size ~= ib.size then return SIZES[ia.size] > SIZES[ib.size] end
		if not not ia.default ~= not not ib.default then return not not ia.default end
		if (ia.price or 0) ~= (ib.price or 0) then return (ia.price or 0) < (ib.price or 0) end   -- price breaks remaining ties
		return a < b
	end)
	return out
end

-- The ammo a weapon fires by default (its biggest option).
function data.ammoFor(module)
	return data.ammoOptions(module)[1]
end

-- Modules that fit a slot (size matching is strict).
function data.modulesFor(slot)
	local out = {}
	for _, id in ipairs(data.list.modules) do
		local m = data.modules[id]
		if data.fits(slot, m) then table.insert(out, id) end
	end
	return out
end

-- A manufacturer's yard dealer sells what it builds (data/manufacturers.lua):
-- its hulls, its assembly hall, and for a military yard the faction it
-- serves. Each listed hull must exist and name the maker in its own file.
-- The game's own data must agree; a mod's design (the Shipyard's, say)
-- may name another maker, which only gets a warning.
local function makerMismatch(source, message)
	if source and source:sub(1, 5) == "mods/" then print("[data] warning: " .. message) return end
	error(message, 0)
end
local function fillYards()
	local W = require("src.world_layout")
	local makers = require("data.manufacturers")
	for _, l in ipairs(makers.modules or {}) do
		for _, id in ipairs(l.modules) do
			local def = data.modules[id]
			if not def then error(("data/manufacturers.lua: %s line lists unknown module '%s'"):format(l.line, id), 0) end
			if l.name and def.maker ~= l.name then
				makerMismatch(def.source, ("%s: maker is '%s' but data/manufacturers.lua has the %s line by '%s'"):format(def.source or id, tostring(def.maker), l.line, l.name))
			end
		end
	end
	for _, m in ipairs(makers) do
		for _, id in ipairs(m.hulls) do
			local h = data.hulls[id]
			if not h then error(("data/manufacturers.lua: %s lists unknown hull '%s'"):format(m.id, id), 0) end
			if h.maker ~= m.name then
				makerMismatch(h.source, ("%s: maker is '%s' but data/manufacturers.lua has it built by '%s'"):format(h.source or id, tostring(h.maker), m.name))
			end
		end
		local station = W.find(m.yard)
		local mk = station and data.markets[station.marketId]
		if not (mk and mk.dealer) then error(("data/manufacturers.lua: %s's yard %s has no dealer"):format(m.id, tostring(m.yard)), 0) end
		mk.dealer.hulls = m.hulls
		mk.dealer.assembly = m.id .. "_assembly"
		if m.service then mk.dealer.service = m.faction end
	end
	for name, mk in pairs(data.markets) do
		if mk.dealer and not mk.dealer.hulls then
			error(("%s: market '%s' dealer has no hulls and is no maker's yard in data/manufacturers.lua"):format(mk.source, name), 0)
		end
	end
end

local function crossCheck()
	-- workspace hulls stay out of the simulation
	local function noDraft(where, id)
		local h = data.hulls[id]
		if h and h.workspace then
			error(("%s uses workspace hull '%s' (%s); move it into a ships/ folder to use it in the game"):format(where, id, h.source or "?"), 0)
		end
	end
	for name, mk in pairs(data.markets) do
		for _, id in ipairs(mk.dealer and mk.dealer.hulls or {}) do noDraft(("%s: market '%s' dealer"):format(mk.source, name), id) end
	end
	for id, e in pairs(data.enemies) do noDraft(("enemy '%s'"):format(id), e.hull) end
	local okInd, ind = pcall(require, "data.industry")
	if okInd and type(ind) == "table" then
		for maker, hulls in pairs(ind.lineups or {}) do
			for _, id in ipairs(hulls) do noDraft(("data/industry.lua: lineup '%s'"):format(maker), id) end
		end
	end
	for name, mk in pairs(data.markets) do
		for _, id in ipairs(mk.ships or {}) do
			if not data.hulls[id] or data.hulls[id].playable == false then
				error(("%s: market '%s' sells unknown or unplayable ship '%s'"):format(mk.source, name, tostring(id)), 0)
			end
		end
		for _, shop in ipairs(mk.shops or { { sells = mk.sells } }) do
			for _, e in ipairs(shop.sells) do
				if not data.items[e[1]] then
					error(("%s: market '%s' sells unknown item '%s'"):format(mk.source, name, tostring(e[1])), 0)
				end
			end
		end
	end
	local function checkLoadout(owner, hull, loadout)
		for i, slot in ipairs(hull.slots) do
			local id = loadout and loadout[i]
			if id and id ~= false then
				local m = data.modules[id]
				if not m then error(("%s: loadout slot %d uses unknown module '%s'"):format(owner, i, id), 0) end
				if not data.fits(slot, m) then
					error(("%s: module '%s' (%s %s) doesn't fit slot %d (%s %s)"):format(
						owner, id, m.family, m.size, i, slot.family, slot.size), 0)
				end
			end
		end
	end
	for id, h in pairs(data.hulls) do checkLoadout("hull '" .. id .. "'", h, h.loadout) end
	-- Grid shapes: whole cells, and a stack can't hold more than its cells.
	for id, item in pairs(data.items) do
		if item.w or item.h or item.stack then
			local w, h, stack = item.w or 0, item.h or 0, item.stack or 1
			for _, v in ipairs({ w, h, stack }) do
				if v < 1 or v % 1 ~= 0 then
					error(("item '%s': w, h and stack must be whole numbers of 1 or more"):format(id), 0)
				end
			end
			if w * h < item.volume * stack - 1e-6 then
				error(("item '%s': a stack of %d is %.2f m3 but its %d x %d cells only hold %d"):format(
					id, stack, item.volume * stack, w, h, w * h), 0)
			end
		end
	end
	for id, item in pairs(data.items) do
		if item.kind == "container" then
			for _, f in ipairs(item.fill) do
				if not data.items[f[1]] then error(("container '%s' fills with unknown item '%s'"):format(id, tostring(f[1])), 0) end
			end
			if item.lootTable and not data.lootTables[item.lootTable] then error(("container '%s' uses unknown loot table '%s'"):format(id, item.lootTable), 0) end
		end
	end
	for id, w in pairs(data.wrecks) do
		if w.lootTable and not data.lootTables[w.lootTable] then error(("container '%s' uses unknown loot table '%s'"):format(id, w.lootTable), 0) end
	end
	-- loot tables and spawn sets point at things that exist
	for id, t in pairs(data.lootTables) do
		for _, list in ipairs({ t.entries, t.guaranteed }) do
			for _, e in ipairs(list) do
				if e.item and not data.items[e.item] then error(("loot table '%s' lists unknown item '%s'"):format(id, e.item), 0) end
				if e.table and not data.lootTables[e.table] then error(("loot table '%s' nests unknown table '%s'"):format(id, e.table), 0) end
			end
		end
	end
	for id, s in pairs(data.spawnSets) do
		for _, p in ipairs(s.place) do
			if p.container and not data.wrecks[p.container] then error(("spawn set '%s' places unknown container '%s'"):format(id, p.container), 0) end
			if p.item and not data.items[p.item] then error(("spawn set '%s' places unknown item '%s'"):format(id, p.item), 0) end
			if p.loot and not data.lootTables[p.loot] then error(("spawn set '%s' uses unknown loot table '%s'"):format(id, p.loot), 0) end
		end
	end
	for id, s in pairs(data.sites) do
		if #s.pockets == 0 then error(("site '%s' has no pockets"):format(id), 0) end
		for n, pk in ipairs(s.pockets) do
			for _, pc in ipairs(pk.pieces or {}) do
				local what = ("site '%s' pocket %d"):format(id, n)
				if pc.type == "station" and not data.stations[pc.station] then error(("%s places unknown station '%s'"):format(what, tostring(pc.station)), 0) end
				if pc.type == "spawnSet" and not data.spawnSets[pc.id] then error(("%s uses unknown spawn set '%s'"):format(what, tostring(pc.id)), 0) end
				if pc.type == "containers" and pc.loot and not data.lootTables[pc.loot] then error(("%s uses unknown loot table '%s'"):format(what, pc.loot), 0) end
				if pc.type == "enemies" then
					for _, g in ipairs(pc.groups or {}) do
						if not data.enemies[g[1]] then error(("%s spawns unknown enemy '%s'"):format(what, tostring(g[1])), 0) end
					end
				end
				if pc.type == "gate" and pc.to ~= "exit" and not s.pockets[pc.to] then error(("%s has a gate to missing pocket '%s'"):format(what, tostring(pc.to)), 0) end
			end
		end
	end
	for _, kind in ipairs({ "enemies", "npcProfiles" }) do
		for id, e in pairs(data[kind]) do
			local h = data.hulls[e.hull]
			if not h then error(("%s '%s' uses unknown hull '%s'"):format(kind, id, e.hull), 0) end
			checkLoadout(kind .. " '" .. id .. "'", h, e.loadout or h.loadout)
		end
	end
	for id, m in pairs(data.modules) do
		if m.weapon and not data.LASERS[m.weapon.kind] and m.weapon.kind ~= "drill" and not data.ammoFor(m) then
			error(("module '%s' fires %s %s ammo, but no ammo with that family and size exists"):format(
				id, m.weapon.kind, m.size), 0)
		end
	end
end

-- Every module is also an item, so spares can sit in a hold, in station
-- storage or in a husk. Its footprint (w x h hold cells) depends on what it
-- is and its size: S about 8-10 cells, M 15-20, L 20-30. Guns are long
-- and skinny. Its volume matches the shape and its mass is the module's own.
-- Module items stay out of data.list.items so they don't show up in ammo lists.
local MODULE_SHAPES = {
	gun     = { S = { 5, 2 }, M = { 8, 2 }, L = { 10, 3 } },
	laser   = { S = { 4, 2 }, M = { 6, 3 }, L = { 8, 3 } },
	bay     = { S = { 3, 3 }, M = { 5, 3 }, L = { 6, 4 } },
	engine  = { S = { 4, 2 }, M = { 5, 3 }, L = { 7, 4 } },
	reactor = { S = { 3, 3 }, M = { 4, 4 }, L = { 5, 5 } },
	utility = { S = { 4, 2 }, M = { 6, 3 }, L = { 6, 4 } },
}
local function moduleShape(m)
	local kind = m.family
	if m.family == "weapon" then kind = data.LASERS[m.weapon and m.weapon.kind] and "laser" or "gun"
	elseif not MODULE_SHAPES[m.family] then kind = "utility" end
	return MODULE_SHAPES[kind][m.size] or { 3, 3 }
end
function addModuleItems()
	for _, id in ipairs(data.list.modules) do
		local m = data.modules[id]
		local existing = data.items[id]
		if existing and existing.kind ~= "module" then
			error(("module '%s' has the same id as an item"):format(id), 0)
		end
		local shape = moduleShape(m)
		data.items[id] = {
			id = id, kind = "module", module = id, name = m.name, maker = m.maker, size = m.size,
			w = shape[1], h = shape[2], stack = 1, volume = shape[1] * shape[2], mass = m.mass, price = m.price or 0,
		}
	end
end

data.renamedModules = {
	px2_autogun = "gun_s_base", rk7_autocannon = "gun_m_base", rk14_twin = "gun_l_base",
	pip_mortar = "artillery_s_base", thumper_m = "artillery_m_base", long_tom = "artillery_l_base",
	sparrow_rack = "missile_s_base", hornet_pod = "missile_m_base", trident_bay = "missile_l_base",
	artilllery_S_base = "artillery_s_base",
	thread_beam = "beam_s_base", searing_ray = "beam_m_base", furnace_beam = "beam_l_base",
	bore_drill = "drill_s_base", rockbiter = "drill_m_base", deep_core_drill = "drill_l_base",
	wasp_bay = "drone_s_base", hive_bay = "drone_m_base", carrier_deck = "drone_l_base",
	glint_laser = "pulse_s_base", lumen_lance = "pulse_m_base", sunder_beam = "pulse_l_base",
	-- torpedo tubes are gone: torpedoes are missile-rack ammo now
	maul_tube = "missile_s_base", breaker_tube = "missile_m_base", leviathan_tube = "missile_l_base",
}
-- the first _base ids had upper-case sizes (gun_S_base)
for _, kind in ipairs({ "gun", "artillery", "missile", "pulse", "beam", "drill", "drone" }) do
	for _, size in ipairs({ "S", "M", "L" }) do
		data.renamedModules[kind .. "_" .. size .. "_base"] = kind .. "_" .. size:lower() .. "_base"
	end
end

-- Hulls that took new ids (lower case, or a new maker), so saves still load.
data.renamedHulls = {
	halcyon_wisp = "intaki_wisp", ferrous_bastion = "estates_bastion", brute_praetor = "intaki_praetor",
	Intaki_Archangel = "intaki_archangel", Intaki_wisp = "intaki_wisp", ferrous_Bison = "ferrous_bison",
	ferrous_runner = "ferrous_pony", ferrous_freighter = "ferrous_bison",   -- retired designs
}

function data.load()
	loadFolder("data")
	if love.filesystem.getInfo("mods", "directory") then
		local mods = love.filesystem.getDirectoryItems("mods")
		table.sort(mods)
		for _, mod in ipairs(mods) do
			local folder = "mods/" .. mod .. "/data"
			if love.filesystem.getInfo(folder, "directory") then loadFolder(folder) end
		end
	end
	addModuleItems()
	-- enemy loadouts were written against the hull files' slot order
	for _, kind in ipairs({ "enemies", "npcProfiles" }) do
		for _, e in pairs(data[kind]) do
			local h = data.hulls[e.hull]
			if h and h.slotRemap and e.loadout and not e.slotsSorted then
				e.loadout, e.slotsSorted = data.permuteSlots(e.loadout, h.slotRemap), true
			end
		end
	end
	-- Enemy loadouts name modules by slot number, which breaks whenever a
	-- hull is redesigned. Fit each one to its hull by what fits where
	-- (data.fitLoadout keeps modules already in a fitting slot and moves the
	-- rest); a module with no room left is dropped with a warning, not a crash.
	for id, e in pairs(data.enemies) do e.fitKind = "enemy" end
	for id, e in pairs(data.npcProfiles) do e.fitKind = "npc_profile" end
	local fitting = {}
	for id, e in pairs(data.enemies) do fitting[#fitting + 1] = { id, e } end
	for id, e in pairs(data.npcProfiles) do fitting[#fitting + 1] = { id, e } end
	for _, pair in ipairs(fitting) do
		local id, e = pair[1], pair[2]
		local h = data.hulls[e.hull]
		if h and e.loadout then
			local fitted, want, have = data.fitLoadout(h, e.loadout), {}, {}
			for _, m in pairs(e.loadout) do if m and data.modules[m] then want[m] = (want[m] or 0) + 1 end end
			for _, m in pairs(fitted) do have[m] = (have[m] or 0) + 1 end
			for m, n in pairs(want) do
				if (have[m] or 0) < n then print(("[data] " .. e.fitKind .. " '%s': no room for %s on %s, left off"):format(id, m, e.hull)) end
			end
			for i = 1, #h.slots do if fitted[i] == nil then fitted[i] = false end end
			e.loadout = fitted
		end
	end
	-- Old weapon ids (before the Shipyard <kind>_<size>_base designs) still
	-- resolve, so saves holding them load. Lookup only: not in the lists.
	for old, new in pairs(data.renamedModules) do
		if data.modules[new] and not data.modules[old] then
			data.modules[old], data.items[old] = data.modules[new], data.items[new]
		end
	end
	for old, new in pairs(data.renamedHulls) do
		if data.hulls[new] and not data.hulls[old] then data.hulls[old] = data.hulls[new] end
	end
	fillYards()
	-- Made goods' prices from their recipes (data/pricing.lua, src/pricing.lua).
	require("src.pricing").load(data)
	crossCheck()
end

return data
