--[[
	Market profiles: station placements select a catalogue by its explicit ID.
	Profiles can be reused without coupling shops to station names or regions.
	Every station buys anything.

	market { id = <profile id>, station = <display label>, sells = { entries } }. A mod can replace a
	station's whole list by using the same profile ID.

	Several shops instead of one list: shops = { { name = "...",
	description = "...", sells = { entries } }, ... }. Each shop has its own
	stockpile and restock; the Market tab lists them as buttons. NPC haulers
	and miners use the first shop that lists an item (src/stockpile.lua).

	Each entry: { item id, max [, restock seconds] }.
	  max      how much the station keeps on its shelf, in stacks (a stack
	           of ammo is its full stack, a module is one)
	  restock  seconds of game time for one more stack to come in while
	           it's under max. Left out, it comes from the item: ammo
	           T.restockAmmo, small modules T.restockS, and so on.

	dealer = { ... } (optional): the station's ship dealership, a lot of
	specific ships in limited number, each with its own trim, paint and
	price, refilled over time (or built from hull frames, for a
	manufacturer). src/dealers.lua has the fields.

	Prices are the items' own (data/items.lua, data/modules.lua). Anything
	you sell a station sits on its shelf as resale for T.resaleTime
	seconds, then it's sold on.
]]

-- Unspecified stations get ordinary supplies, never another station's dealer.
local generalStore = {
	{ "rounds_s", 6 }, { "airburst_s", 4 }, { "rounds_m", 4 }, { "airburst_m", 3 }, { "gun_s_base", 2 }, { "flit_engine", 1 },
	{ "ember_reactor", 1 }, { "hold_pod_s", 1 }, { "climate_pod_s", 1 }, { "cargo_container", 2 },
}
market { id = "market:general", station = "General store", sells = generalStore }
market { id = "market:jupiter_1", station = "Olympus", sells = generalStore }
market { id = "market:jupiter_2", station = "Kyrakos Naval Yard",
	dealer = { name = "Kyrakos Naval Yard", hulls = {}, lots = 0,
		service = "jove", civilianExchange = "station:jupiter_1" }, sells = {} }
-- Residential services do not grant ship sales; passenger refits stay available.
market { id = "market:venus_1", station = "Cytheria", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:luna_3", station = "Tranquility Commons", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:mars_5", station = "Ziwei Huan", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:mercury_5", station = "Daybreak Commons", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:saturn_2", station = "Shiloh", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:mercury_2", station = "Haephestus Logistics", sells = {   -- logistics equipment store
	{ "rounds_m", 4 }, { "shell_m", 3 }, { "artillery_s_base", 1 }, { "cinder_drive", 1 }, { "forge_reactor", 1 }, { "hold_pod_s", 1 }, { "climate_pod_s", 1 },
} }
-- Logistics hubs: trunk-freight terminals, one per hubbed planet system.
market { id = "market:belt_3", station = "Broken Ridge Logistics Complex", sells = {
	{ "rounds_m", 4 }, { "shell_m", 3 }, { "hold_pod_s", 1 }, { "cargo_container", 2 }, { "satellite_package", 4 }, { "fob_kit", 1 },
} }
market { id = "market:jupiter_3", station = "Caudecus Prime", sells = {
	{ "rounds_m", 4 }, { "airburst_m", 3 }, { "hold_pod_s", 1 }, { "cargo_container", 2 }, { "satellite_package", 4 }, { "fob_kit", 1 },
} }
market { id = "market:uranus_3", station = "UAE-L", sells = {
	{ "rounds_m", 4 }, { "airburst_m", 3 }, { "hold_pod_s", 1 }, { "cargo_container", 2 }, { "satellite_package", 4 }, { "fob_kit", 1 },
} }
market { id = "market:triton_3", station = "Triton Logistics", sells = {
	{ "rounds_m", 4 }, { "shell_m", 3 }, { "hold_pod_s", 1 }, { "cargo_container", 2 }, { "satellite_package", 4 }, { "fob_kit", 1 },
} }
market { id = "market:venus_2", station = "Cloudline Station", sells = {
	{ "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:venus_4", station = "Venus Logistics", sells = {
	{ "rounds_s", 4 }, { "shell_s", 3 }, { "hold_pod_s", 1 }, { "cargo_container", 2 }, { "satellite_package", 4 }, { "fob_kit", 1 },
} }
-- Specialized shelves take their stock from production and freight.
market { id = "market:saturn_1", station = "Zebulun's Bounty", sells = {
	{ "food_crate", 0 }, { "fertilizer", 0 },
} }
market { id = "market:saturn_3", station = "Mitan Hyrum-Cohen", sells = {
	{ "rounds_m", 4 }, { "shell_m", 3 }, { "hold_pod_s", 1 }, { "cargo_container", 2 }, { "satellite_package", 4 }, { "fob_kit", 1 },
} }
-- Moon customs: each moon's exports leave, and its imports arrive, here.
market { id = "market:io_3", station = "Io Customs", sells = {
	{ "rounds_m", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:europa_3", station = "Port Nemo", sells = {
	{ "rounds_m", 4 }, { "hold_pod_s", 1 }, { "mule_engine", 1 }, { "cargo_container", 2 },
} }
market { id = "market:ganymede_3", station = "Marius Logistics", sells = {
	{ "rounds_m", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:callisto_3", station = "Aesir's Bridge", sells = {
	{ "rounds_m", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:mars_1", station = "Red Furnace Shipyard", dealer = { name = "Red Furnace Shipyard", lots = 6, markup = 0.90, trims = { "stripped", "stock" } }, sells = {
	{ "mule_engine", 1 },
} }
market { id = "market:mars_3", station = "Heaven-Ladder", sells = {
	{ "gun_s_base", 0 }, { "gun_m_base", 0 }, { "gun_l_base", 0 },
	{ "artillery_s_base", 0 }, { "artillery_m_base", 0 }, { "artillery_l_base", 0 },
	{ "iron_ore", 4 }, { "water_ice", 4 },
} }
market { id = "market:mars_2", station = "Zhongke Intelligent Manufacturing", dealer = { name = "Zhongke Intaki Atelier", lots = 5, markup = 1.2, trims = { "stock" } }, sells = {   -- missiles and drones
	{ "missile_s", 4 }, { "missile_m", 3 }, { "missile_s_base", 2 }, { "missile_m_base", 1 },
	{ "drone_s", 2 }, { "drone_m", 1 }, { "drone_s_base", 1 }, { "drone_m_base", 1 }, { "tug_beam", 1 }, { "flare_pod", 1 }, { "flare", 6 }, { "scanner", 1 }, { "armor_repairer", 1 }, { "nanite_paste", 8 },
} }
market { id = "market:mars_mine", station = "Mars mining supplies", sells = {
	{ "drill_s_base", 2 }, { "drill_m_base", 1 }, { "drill_l_base", 1 },
} }
market { id = "market:earth_1", station = "Jita Orbital Logistics", shops = {   -- heavy weapons
	{ name = "Kinetic armory", description = "Guns, artillery, solid and airburst rounds, explosive and scatter shells.", sells = {
		{ "gun_m_base", 2 }, { "gun_l_base", 1 }, { "artillery_l_base", 1 }, { "shell_l", 4 },
		{ "rounds_s", 6 }, { "rounds_m", 4 }, { "airburst_s", 4 }, { "airburst_m", 3 },
		{ "shot_s", 4 }, { "shot_m", 4 }, { "shot_l", 3 },
	} },
	{ name = "Beam works", description = "Lasers and beam weapons. No ammo needed, just power.", sells = {
		{ "pulse_s_base", 2 }, { "pulse_m_base", 1 }, { "pulse_l_base", 1 },
		{ "beam_s_base", 2 }, { "beam_m_base", 1 }, { "beam_l_base", 1 },
	} },
} }
market { id = "market:earth_2", station = "Elysium", sells = {   -- passenger fittings and capital gear
	{ "climate_pod_s", 1 },
	{ "missile_l", 2 }, { "missile_l_base", 1 }, { "torp_m", 2 }, { "missile_m_base", 1 },
	{ "torp_l", 1 }, { "drone_l", 1 }, { "drone_l_base", 1 },
	{ "cinder_drive", 1 }, { "kiln_reactor", 1 }, { "hold_pod_s", 1 }, { "forge_reactor", 1 }, { "nav_computer", 2 }, { "fire_computer", 1 }, { "guidance_computer", 1 }, { "drone_uplink", 1 },
} }

-- Moon stations. Each sells its own few things.
market { id = "market:luna_1", station = "Thule Prime", sells = {   -- miners' supply
	{ "rounds_s", 6 }, { "shell_s", 4 }, { "hold_pod_s", 2 }, { "tug_beam", 1 },
} }
market { id = "market:luna_2", station = "The Apollo Heritage Foundation", sells = {   -- polar depot
	{ "cargo_container", 3 }, { "nav_computer", 1 },
} }
market { id = "market:luna_4", station = "Kepler Avionics Works", sells = {
	{ "guidance_computer", 1 }, { "drone_uplink", 1 },
} }
market { id = "market:ganymede_5", station = "Huygens Station", sells = {
	{ "hold_pod_s", 1 }, { "climate_pod_s", 1 },
} }
market { id = "market:europa_2", station = "Kelvin Outpost", sells = {
	{ "pulse_s_base", 1 }, { "missile_s", 4 }, { "missile_s_base", 1 },
} }
market { id = "market:ganymede_1", station = "Galileo Regio", sells = {   -- Jovian Accord yard
	{ "gun_m_base", 1 }, { "shell_m", 4 }, { "artillery_m_base", 1 },
} }
market { id = "market:ganymede_2", station = "Lister Medical", sells = {
	{ "drone_s", 2 }, { "drone_s_base", 1 }, { "ember_reactor", 1 },
} }
market { id = "market:titan_1", station = "Ephraim's Bounty", sells = {   -- Caliphate refinery
	{ "kiln_reactor", 1 }, { "torp_s", 3 }, { "missile_s_base", 1 },
} }
market { id = "market:titan_2", station = "Abaddon", sells = {
	{ "missile_m", 3 }, { "missile_m_base", 1 }, { "fire_computer", 1 },
} }
market { id = "market:titan_3", station = "Gilgal Arsenal", sells = {   -- Diwan missile works
	{ "missile_s_base", 1 }, { "missile_m_base", 1 }, { "guidance_computer", 1 },
} }
market { id = "market:mercury_4", station = "Ashgrove Drone Foundry", sells = {   -- Estates drone works
	{ "drone_s_base", 1 }, { "drone_m_base", 1 },
} }
market { id = "market:triton_2", station = "Red Meridian Shipyard", sells = {
	{ "composites", 2 }, { "pulse_m_base", 1 }, { "guidance_computer", 1 }, { "drone_m", 1 },
} }

-- Expanded destinations: modest working catalogues using existing equipment.
market { id = "market:io_1", station = "Pele Works", sells = {
	{ "kiln_reactor", 1 }, { "shell_m", 4 }, { "artillery_m_base", 1 },
} }
market { id = "market:io_2", station = "Svarog Laboratories", sells = {
	{ "pulse_s_base", 1 }, { "ember_reactor", 1 }, { "nav_computer", 1 },
} }
market { id = "market:callisto_1", station = "Valhalla Port", sells = {
	{ "hold_pod_s", 1 }, { "cargo_container", 3 }, { "rounds_m", 4 },
} }
market { id = "market:callisto_2", station = "Asgard Station", sells = {
	{ "drone_s", 2 }, { "drone_s_base", 1 }, { "tug_beam", 1 },
} }
market { id = "market:enceladus_1", station = "Sinai Deep", sells = {
	{ "guidance_computer", 1 }, { "pulse_s_base", 1 }, { "ember_reactor", 1 },
} }
market { id = "market:enceladus_2", station = "Rephidim", sells = {
	{ "hold_pod_s", 2 }, { "cargo_container", 3 }, { "flit_engine", 1 },
} }
market { id = "market:pluto_1", station = "Milliways Freeport", sells = {   -- the cartel's counting house
	{ "fentanyl", 4 }, { "amphetamines", 4 }, { "cannabinoid_moss", 2 }, { "rounds_s", 4 }, { "artillery_s_base", 1 }, { "nav_computer", 1 },
} }
market { id = "market:pluto_2", station = "Sputnik Port", sells = {
	{ "missile_s", 4 }, { "missile_s_base", 1 },
} }

market { id = "market:titania_1", station = "UAE-3", sells = {
	{ "cargo_container", 3 }, { "hold_pod_s", 2 }, { "rounds_s", 4 },
} }
market { id = "market:titania_2", station = "UAE-6", sells = {
	{ "food_crate", 0 }, { "fertilizer", 0 },
} }

-- Providence and its Quarry.
market { id = "market:ring_1", station = "Providence", dealer = { name = "Providence Ship Sales", hulls = { "mack_mustang", "mack_burro", "mack_longhorn", "ferrous_mule" }, lots = 5, restock = 12, markup = 0.85, trims = { "stripped" } }, sells = {   -- belt crossroads
	{ "iron_ore", 4 },
	{ "rounds_s", 6 }, { "rounds_m", 4 }, { "shell_s", 3 }, { "gun_s_base", 2 },
	{ "hold_pod_s", 2 }, { "cargo_container", 3 }, { "nav_computer", 1 },
} }
market { id = "market:ring_2", station = "Lumen Fabrication", sells = {   -- electronics fab
	{ "electronics", 4 }, { "silicon", 2 }, { "industrial_acids", 2 }, { "nav_computer", 1 },
} }
market { id = "market:quarry_1", station = "Keystone Yard Incorporated", sells = {   -- drill crews' supply
	{ "iron_ore", 4 },
	{ "rounds_s", 4 }, { "tug_beam", 1 }, { "hold_pod_s", 2 }, { "mule_engine", 1 },
} }
-- dark stations (src/dark.lua)
market { id = "market:shoals_1", station = "Fuchs Slag Works", sells = {   -- pirate ore depot
	{ "iron_ore", 4 }, { "steel_plate", 3 }, { "empty_canister", 2 }, { "rounds_s", 4 }, { "drill_s_base", 1 },
} }
market { id = "market:shoals_2", station = "Halloway Fire Works", sells = {   -- cartel lab and munitions
	{ "fentanyl", 6 }, { "amphetamines", 6 }, { "rounds_s", 6 }, { "shell_s", 4 }, { "steel_plate", 2 },
} }
market { id = "market:shoals_3", station = "Charterhouse", sells = {
	{ "rounds_s", 4 }, { "shell_s", 2 }, { "artillery_s_base", 1 }, { "hold_pod_s", 1 },
} }
market { id = "market:antichthon_1", station = "Antichthon Gardens", sells = {   -- moss beds and farm
	{ "cannabinoid_moss", 4 }, { "food_crate", 6 }, { "fertilizer", 2 }, { "water", 2 },
} }
market { id = "market:cordelia_1", station = "Cordelia Freeport", sells = {
	{ "rounds_s", 4 }, { "missile_s", 2 }, { "deuterium_canister", 4 }, { "nav_computer", 1 },
} }
market { id = "market:ceres_quarry_1", station = "Ontonagon Campus", sells = {   -- drill crews' supply
	{ "iron_ore", 4 }, { "rounds_s", 4 }, { "shell_s", 3 }, { "hold_pod_s", 2 }, { "tug_beam", 1 },
} }
market { id = "market:ceres_quarry_2", station = "Bluejacket Campus", sells = {   -- canister press and deuterium cracker
	{ "deuterium_canister", 6 }, { "empty_canister", 4 },
} }
market { id = "market:belt_1", station = "Horizon Campus", sells = {   -- ice and water works
	{ "deuterium_canister", 6 }, { "empty_canister", 2 }, { "water_ice", 2 },
	{ "rounds_s", 4 }, { "drill_s_base", 1 },
} }
market { id = "market:belt_2", station = "MACK Industrial Works", dealer = { name = "MACK Industrial Works", lots = 7, markup = 0.95 }, sells = {   -- belt freight forwarder
	{ "iron_ore", 4 }, { "cargo_container", 4 }, { "hold_pod_s", 2 }, { "mule_engine", 1 },
} }

market { id = "market:venus_3", station = "Angelmaschinenwerft Atelier", dealer = { name = "Angelmaschinenwerft Atelier", lots = 5, markup = 1.25, trims = { "stock" } }, sells = {
 { "nav_computer", 1 }, { "flare_pod", 1 },
} }
market { id = "market:mercury_3", station = "Brute Industries Shipyard", dealer = { name = "Brute Industries Works", lots = 6, markup = 0.95 }, sells = {
 { "cargo_container", 2 }, { "nav_computer", 1 },
} }

-- Military yards: service = the faction whose police and couriers draw
-- their ships from this lot. Nobody else can buy from it.
market { id = "market:earth_5", station = "Estates Naval Yards", dealer = { name = "Estates Naval Yards", lots = 8 }, sells = {
 { "cargo_container", 2 }, { "nav_computer", 1 },
} }
market { id = "market:saturn_4", station = "Ezion-Geber", dealer = { name = "Diwan Military Yards", lots = 8 }, sells = {
 { "cargo_container", 2 }, { "nav_computer", 1 },
} }

market { id = "market:earth_3", station = "Ferrous Collective Shipyard", dealer = { name = "Ferrous Collective Works", lots = 7 }, sells = {
 { "cargo_container", 2 }, { "nav_computer", 1 },
} }

-- Satellites (src/satellites.lua): small fixed vending lists, no extra
-- shops (bare). The hub sells fuel and supplies; fuel and vendor are retired
-- kinds, kept so old saves still open.
-- Stations from the 2026-12 station review.
market { id = "market:earth_6", station = "Gilligrass Orbital Logistics", sells = {
	{ "food_crate", 0 }, { "medical_supplies", 0 }, { "rounds_m", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:luna_5", station = "Luna Customs", sells = {
	{ "rounds_m", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:belt_4", station = "Clearwater Campus", sells = {   -- ice, water and the heavy works
	{ "deuterium_canister", 2 }, { "empty_canister", 4 }, { "water_ice", 2 }, { "steel_plate", 2 },
	{ "rounds_s", 4 }, { "drill_s_base", 1 },
} }
market { id = "market:belt_5", station = "Ceres Commons", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:ceres_quarry_3", station = "Ahuna Watch", sells = {   -- Concern police post
	{ "rounds_m", 4 }, { "shell_m", 2 }, { "patch_kit", 2 },
} }
market { id = "market:ring_3", station = "Providence Shipyard", dealer = { name = "Providence Shipyard", hulls = { "mack_mustang", "mack_burro", "ferrous_mule" }, lots = 4, restock = 12, markup = 0.9, trims = { "stripped", "stock" } }, sells = {
	{ "hold_pod_s", 1 }, { "tug_beam", 1 }, { "flit_engine", 1 },
} }
market { id = "market:shoals_4", station = "Marlowe Chemical Works", sells = {   -- the Brand's drug lab
	{ "fentanyl", 6 }, { "amphetamines", 6 }, { "medical_supplies", 2 },
} }
market { id = "market:antichthon_2", station = "Gor", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 }, { "cannabinoid_moss", 2 },
} }
market { id = "market:antichthon_3", station = "Mondas", sells = {   -- farms
	{ "food_crate", 6 }, { "fertilizer", 2 },
} }
market { id = "market:antichthon_4", station = "Scalehouse", sells = {   -- the harvest's way out
	{ "food_crate", 4 }, { "cannabinoid_moss", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 3 },
} }
market { id = "market:europa_4", station = "Bowman's Folly (UAE-1)", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:callisto_4", station = "Loki Laboratories", sells = {
	{ "nav_computer", 1 }, { "pulse_s_base", 1 },
} }
market { id = "market:saturn_6", station = "Amud Anan", sells = {} }
market { id = "market:enceladus_3", station = "Jotbathah", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:titan_4", station = "Hazeroth", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:triton_4", station = "Harland House", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:neptune_1", station = "Meridian Platform", sells = {} }

-- Outposts (Fields.outposts).
market { id = "market:perihelion_1", station = "Perihelion Observatory", sells = {
	{ "nav_computer", 1 }, { "pulse_s_base", 1 },
} }
market { id = "market:hollows_1", station = "Hollows Breakers", sells = {
	{ "rounds_s", 4 }, { "patch_kit", 2 }, { "cargo_container", 2 },
} }
market { id = "market:ishtar_1", station = "Ishtar Watch", sells = {
	{ "exotic_plants", 0 }, { "fertilizer", 0 },
} }
market { id = "market:garde_1", station = "Garde du Corps", sells = {
	{ "rounds_s", 2 }, { "patch_kit", 1 },
} }
market { id = "market:lagrangian_1", station = "The Lagrangian", sells = {
	{ "climate_pod_s", 1 }, { "nav_computer", 1 },
} }
market { id = "market:fukasawa_1", station = "Fukasawa Institute", sells = {
	{ "nav_computer", 1 }, { "guidance_computer", 1 },
} }
market { id = "market:graveyard_1", station = "Graveyard Breakers", sells = {
	{ "rounds_s", 4 }, { "tug_beam", 1 }, { "cargo_container", 2 },
} }
market { id = "market:liberty_1", station = "Liberty Gate", sells = {
	{ "rounds_s", 4 }, { "shell_s", 2 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:wanglou_1", station = "Wanglou", sells = {
	{ "shell_m", 2 }, { "missile_s", 2 }, { "patch_kit", 2 },
} }
market { id = "market:shubian_1", station = "Shubian", sells = {
	{ "shell_m", 2 }, { "patch_kit", 2 },
} }
market { id = "market:tianwen_1", station = "Tianwen Station", sells = {
	{ "nav_computer", 1 }, { "drill_s_base", 1 },
} }
market { id = "market:okafor_1", station = "Okafor Laboratory", sells = {
	{ "nav_computer", 1 },
} }
market { id = "market:amalgamation_1", station = "Amalgamation", sells = {
	{ "deuterium_canister", 4 }, { "water", 2 }, { "drill_s_base", 1 },
} }
market { id = "market:tylers_1", station = "Tyler's Guard", sells = {
	{ "rounds_m", 4 }, { "patch_kit", 2 },
} }
market { id = "market:temperance_1", station = "Temperance Bay", sells = {
	{ "hold_pod_s", 1 }, { "tug_beam", 1 }, { "flit_engine", 1 },
} }
market { id = "market:spur_1", station = "Spur Salvage", sells = {
	{ "rounds_s", 4 }, { "steel_plate", 2 }, { "cargo_container", 2 },
} }
market { id = "market:spur_2", station = "Spur Yard", sells = {
	{ "hold_pod_s", 1 }, { "artillery_s_base", 1 },
} }
market { id = "market:ark_1", station = "The Ark", sells = {
	{ "fertilizer", 2 }, { "nav_computer", 1 },
} }
market { id = "market:backporch_1", station = "The Back Porch", sells = {
	{ "rounds_s", 4 }, { "cannabinoid_moss", 2 },
} }
market { id = "market:kalachakra_1", station = "Kalachakra", sells = {
	{ "nav_computer", 1 }, { "pulse_s_base", 1 },
} }
market { id = "market:upaya_1", station = "Upaya", sells = {
	{ "deuterium_canister", 4 }, { "drill_s_base", 1 },
} }
market { id = "market:mahakala_1", station = "Mahakala", sells = {
	{ "rounds_m", 4 }, { "missile_s", 2 },
} }
market { id = "market:elim_1", station = "Elim", sells = {
	{ "water_ice", 4 }, { "deuterium_canister", 2 },
} }
market { id = "market:mizpah_1", station = "Mizpah", sells = {
	{ "missile_s", 2 }, { "patch_kit", 2 },
} }
market { id = "market:raziel_1", station = "Raziel", sells = {
	{ "guidance_computer", 1 },
} }
market { id = "market:ragbone_1", station = "Rag and Bone", sells = {
	{ "rounds_s", 4 }, { "cargo_container", 3 }, { "tug_beam", 1 },
} }
market { id = "market:noquarter_1", station = "No Quarter", sells = {
	{ "rounds_s", 4 }, { "missile_s", 2 }, { "artillery_s_base", 1 },
} }
market { id = "market:deadreckoning_1", station = "Dead Reckoning", sells = {
	{ "composites", 1 }, { "nav_computer", 1 },
} }
market { id = "market:longitude_1", station = "Longitude", sells = {
	{ "rounds_s", 4 }, { "hold_pod_s", 1 }, { "cargo_container", 2 },
} }
market { id = "market:joint_1", station = "Joint Research Station", sells = {
	{ "nav_computer", 1 },
} }

market { id = "sat:fuel", station = "Fuel buoy", bare = true, shops = { { name = "Fuel", description = "", sells = { { "deuterium_canister", 6 } } } } }
market { id = "sat:vendor", station = "Vending satellite", bare = true, shops = { { name = "Vending", description = "", sells = {
	{ "rounds_s", 4 }, { "rounds_m", 3 }, { "shell_s", 2 }, { "patch_kit", 3 }, { "deuterium_canister", 3 },
} } } }
market { id = "sat:hub", station = "Trade hub", bare = true, shops = { { name = "Hub stores", description = "Fuel and ammunition for ships passing through.", sells = {
	{ "deuterium_canister", 8 }, { "rounds_s", 4 }, { "rounds_m", 3 }, { "shell_s", 2 }, { "patch_kit", 3 },
} } } }
market { id = "sat:passive", station = "Satellite", bare = true, sells = {} }
