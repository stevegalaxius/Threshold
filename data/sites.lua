--[[
	Sites (src/sites.lua): instanced places off the map that a mass driver
	can fire you to. Each one is a chain of pockets (small instanced maps)
	joined by acceleration gates: drivers with one fixed target.

	site {
	  id, name,
	  kind     = "raid" | "dungeon" | "meetup" | "station" | anything (a label)
	  color    = { r, g, b }      its diamond on the driver's orrery
	  home     = planet id or { ... } (picked at random when spawned)
	  lifetime = game-clock seconds before it closes (nil: never)
	  hidden   = true             off the orrery until discovered
	  wild     = true             a wildcat site: spawns on its own near a
	                              planet with traffic and closes once its
	                              crew is gone (src/wildcats.lua)
	  hideout  = true             lives in one of a planet's hideout maps
	                              (Fields.hideouts) instead of pockets of
	                              its own: one pocket, no gates
	  fare     = cr to be fired there (else T.siteFare)
	  warning  = text on the popup at a gate with warning = true
	  pockets  = {
	    { name, radius = map radius, spawn = { x, y } where you arrive,
	      pieces = {
	        { type = "rocks", count = n, minD = d }
	        { type = "giant", x, y, r }                 a huge rock
	        { type = "station", station = id, x, y, spin, name }   dockable
	        { type = "enemies", crew = { min, max }, x, y, r,
	          tag = "boss" }                            wildcat posts, rolled once
	                                                    when the site spawns
	        { type = "containers", item = crate id | container = object id,
	          count = { min, max }, loot = table id, x, y, r }
	        { type = "spawnSet", id = set id, minD = d }
	        { type = "gate", to = pocket number | "exit", x, y, name,
	          unlock = nil | "clear" | "site" (the whole crew beaten)
	                 | { kill = tag } | { item = id },
	          warning = true (asks first, with the site's warning) }
	      } },
	  },
	}

	Every pocket 1 also gets a way home: if none of its gates goes to
	"exit", a return gate is added beside the spawn point.
]]

-- The key the raid's vault gate wants: carried by the warden.
salvage { id = "vault_key", name = "Vault key", volume = 0.1, mass = 0.1, price = 400, w = 1, h = 1, stack = 1 }

loot_table {
	id = "site_cache", rolls = { 2, 3 },
	entries = {
		{ item = "patch_kit", min = 1, max = 2, weight = 3 },
		{ item = "steel_plate", min = 2, max = 6, weight = 3 },
		{ item = "missile_m", min = 4, max = 10, weight = 2 },
		{ item = "shell_m", min = 3, max = 9, weight = 1 },
	},
}

loot_table {
	id = "warden_key", rolls = { 0, 0 },
	guaranteed = { { item = "vault_key", min = 1, max = 1 } },
}

loot_table {
	id = "vault_hoard", rolls = { 4, 6 },
	entries = {
		{ item = "patch_kit", min = 2, max = 4, weight = 3 },
		{ item = "torp_s", min = 1, max = 2, weight = 1 },
		{ item = "missile_l", min = 2, max = 4, weight = 2 },
	},
}

-- A quiet spot to meet someone: one pocket, a few rocks, nothing else.
site {
	id = "quiet_meet", name = "Quiet rendezvous", kind = "meetup",
	color = { 0.45, 0.75, 1 }, home = { "earth", "mars", "venus" }, lifetime = 900,
	pockets = {
		{ name = "Rendezvous", radius = 15000, spawn = { 0, 4500 },
			pieces = { { type = "rocks", count = 225, minD = 2700 } } },
	},
}

-- A station that isn't on any chart: warp in, dock, warp out.
site {
	id = "dark_dock", name = "Unlisted dock", kind = "station", hidden = true,
	color = { 0.6, 0.9, 0.85 }, home = { "jupiter", "saturn", "belt" },
	pockets = {
		{ name = "Unlisted dock", radius = 21000, spawn = { 0, 9600 },
			pieces = {
				{ type = "station", station = "customs_1", x = 0, y = 0, spin = 0.02, name = "Unlisted dock" },
				{ type = "rocks", count = 270, minD = 6000 },
			} },
	},
}

-- A wildcat site's first pocket: a few rocks, the gate home beside you,
-- and the gate in (with the site's warning) ahead.
local function approach(name)
	return { name = name, radius = 14000, spawn = { 0, 6000 }, approach = true,
		pieces = {
			{ type = "rocks", count = 120, minD = 3000 },
			{ type = "gate", to = "exit", x = 900, y = 6300 },
			{ type = "gate", to = 2, x = 0, y = -6000, warning = true },
		} }
end

-- Wildcat sites open on an approach: a quiet pocket with a gate back to
-- the planet and the gate in. The gate in warns you first (its text is
-- the template's `warning`): past it there's no way out until the whole
-- crew is beaten, when the deepest pocket's return gate opens.

-- A wildcat hideout: the crew's own small map off a planet (src/fields.lua
-- Fields.hideouts), in by mass driver, out by the lane back to the planet.
-- The crew's forward base holds its hoard (src/wildcats.lua).
site {
	id = "wildcat_hideout", name = "Wildcat hideout", kind = "hideout", wild = true, hideout = true,
	color = { 1, 0.75, 0.3 },
	pockets = {
		{ name = "Hideout", radius = 16000, spawn = { 0, 6000 },
			pieces = {
				{ type = "enemies", crew = { 3, 5 }, x = 0, y = -3600, r = 2200 },
			} },
	},
}

-- Dungeon sites (below): chains of pockets for another kind of combat site.
-- They no longer spawn on their own (not wild); wildcats live in hideouts.

-- A wildcat camp in a rock field.
site {
	id = "wildcat_nest", name = "Wildcat nest", kind = "nest",
	color = { 1, 0.75, 0.3 }, home = { "earth", "mars", "venus", "belt" },
	warning = "Drive plumes and hot reactor signatures behind the gate: a wildcat camp, dug in among the rocks. Whoever runs it has spiked the gate behind you.",
	pockets = {
		approach("Nest approach"),
		{ name = "Nest", radius = 18000, spawn = { 0, 7800 },
			pieces = {
				{ type = "rocks", count = 420, minD = 2400 },
				{ type = "giant", x = 0, y = -1500, r = 900 },
				{ type = "enemies", crew = { 3, 5 }, x = 0, y = -3600, r = 2200 },
				{ type = "gate", to = "exit", x = 6600, y = 6600, unlock = "site" },
			} },
	},
}

-- A guarded field, then a gate that opens once it's quiet.
site {
	id = "smugglers_hollow", name = "Smugglers' hollow", kind = "dungeon",
	color = { 1, 0.6, 0.25 }, home = { "belt", "mars" },
	warning = "The gate's transponder answers with a smugglers' handshake. Two chambers of hollowed rock beyond, and somebody's cache at the back of it. The way out is at the far end.",
	pockets = {
		approach("Hollow approach"),
		{ name = "Hollow mouth", radius = 21000, spawn = { 0, 9000 },
			pieces = {
				{ type = "rocks", count = 540, minD = 2400 },
				{ type = "enemies", crew = { 3, 4 }, x = 0, y = -3600, r = 1800 },
				{ type = "gate", to = 3, x = 0, y = -11400, unlock = "clear" },
			} },
		{ name = "Hollow cache", radius = 18000, spawn = { 0, 7800 },
			pieces = {
				{ type = "giant", x = 0, y = -1800, r = 900 },
				{ type = "enemies", crew = { 2, 3 }, x = 0, y = -6600, r = 1200 },
				{ type = "containers", item = "cargo_container", count = { 2, 3 }, loot = "site_cache", x = 0, y = -7200, r = 700 },
				{ type = "gate", to = "exit", x = 6600, y = 6600, unlock = "site" },
			} },
	},
}

-- A picket, a yard, the warden with the vault key, the vault.
site {
	id = "iron_vault", name = "Iron vault", kind = "raid",
	color = { 1, 0.3, 0.3 }, home = { "saturn", "jupiter", "uranus" }, fare = 600,
	warning = "An armoured gate chain, four links deep, and a picket already turning to meet you. Whatever the warden keeps in the vault, the only gate home is inside it.",
	pockets = {
		approach("Vault approach"),
		{ name = "Picket", radius = 24000, spawn = { 0, 10500 },
			pieces = {
				{ type = "rocks", count = 360, minD = 3600 },
				{ type = "enemies", crew = { 4, 5 }, x = 0, y = -3000, r = 2000 },
				{ type = "gate", to = 3, x = 0, y = -13500, unlock = "clear" },
			} },
		{ name = "Breaker yard", radius = 24000, spawn = { 0, 10500 },
			pieces = {
				{ type = "rocks", count = 720, minD = 2700 },
				{ type = "enemies", crew = { 4, 6 }, x = 0, y = -4500, r = 2500 },
				{ type = "containers", item = "cargo_container", count = { 1, 2 }, loot = "site_cache", x = 9000, y = 0, r = 800 },
				{ type = "gate", to = 4, x = 0, y = -14400, unlock = "clear" },
			} },
		{ name = "Warden's post", radius = 21000, spawn = { 0, 9000 },
			pieces = {
				{ type = "giant", x = 0, y = 0, r = 1200 },
				{ type = "enemies", crew = { 1, 1 }, x = 0, y = -7200, r = 300, tag = "warden" },
				{ type = "enemies", crew = { 2, 2 }, x = 0, y = -7800, r = 900 },
				{ type = "containers", container = "derelict_tug", count = 1, loot = "warden_key", x = 7200, y = -7200, r = 200 },
				{ type = "gate", to = 5, x = 0, y = -12600, unlock = { item = "vault_key" } },
			} },
		{ name = "The vault", radius = 15000, spawn = { 0, 7200 },
			pieces = {
				{ type = "containers", item = "cargo_container", count = { 3, 4 }, loot = "vault_hoard", x = 0, y = -2400, r = 900 },
				{ type = "gate", to = "exit", x = 0, y = -9000, unlock = "site" },
			} },
	},
}
