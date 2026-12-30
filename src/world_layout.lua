-- World authoring: stable station identities and navigation topology.
-- Station designs/services live in data/stations/<id>.lua. Special construction stays
-- in its existing adapter; ordinary layout changes belong here.
local W={}
local T_SHOALS=math.pi*2/1800   -- rad/s: the Shoals' stations lap their centre every 30 min
W.stations = {

	-- Planetary industry (refining, acids, nitrates, ocean water) ships up to
	-- each system's logistics hub by rocket: it appears there, not at the
	-- station that used to make it. Every system has one (the Ring's is Providence
	-- itself; small moons go through their customs depot instead), so every cross-system trade goes hub to hub.
	-- surface=true marks a facility down on the planet or moon.
	mercury = {
		-- the Estates' Mercury court: finishing work only; its ore comes up
		-- through Haephestus Logistics
		{ id = "station:mercury_1", role = "residential", size = "major", facilities={roll_steel={capacity=288},shipworks={capacity=2},titanium_shipworks={capacity=4},actuator_works={capacity=7}}, services = { "market", "shipyard", "hangar" }, spin = 0.05, phase = -0.8, primary = true, name = "Terminator Station", layout = "estates_palace" },
		{ id = "station:mercury_2", role = "trade", size = "major", facilities={ceramic_works={capacity=6},silicon_refinery={capacity=53,surface=true},siloxane_works={capacity=7,surface=true},titanium_mine={capacity=50,surface=true},titanium_refinery={capacity=40,surface=true},iron_works={name="Mercury iron pits",capacity=240,surface=true}}, marketId = "market:mercury_2", services = { "market", "shipyard", "hangar" }, spin = -0.05, phase = 1.82, name = "Haephestus Logistics", layout = "customs_1", hub = true  },
		{ id = "station:mercury_3", role = "shipyard", size = "major", facilities={engines_works={capacity=2}}, marketId = "market:mercury_3", services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, phase = 2.86, name = "Brute Industries Shipyard", layout = "shipyard_1" },
		{ id = "station:mercury_4", role = "industrial", size = "major", facilities={bays_works={capacity=2},utility_works={capacity=2},drones={capacity=8}}, marketId = "market:mercury_4", services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.70, name = "Ashgrove Drone Foundry", layout = "estates_manor" },
		{ id = "station:mercury_5", role = "residential", size = "major", marketId = "market:mercury_5", services = { "market", "hangar" }, spin = 0.04, phase = -0.01, name = "Daybreak Commons", layout = "estates_chandelier",
		  -- Mercury is automated: only a skeleton crew of engineers lives here
		  residential = { population = 600, homes = 1, routes = {
			{ to = "station:mercury_1", kind = "work", weight = 3 },
			{ to = "station:mercury_2", kind = "work", weight = 2 },
			{ to = "station:mercury_3", kind = "work", weight = 2 },
			{ to = "station:mercury_4", kind = "work", weight = 3 },
			{ to = "station:venus_1", kind = "visit", weight = 2 },
			{ to = "station:earth_2", kind = "visit", weight = 2 } } } },
	},
	venus = {
		{ id = "station:venus_1", role = "residential", size = "major", services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:venus_1", name = "Cytheria", layout = "estates_quadrangle",
		  residential = { population = 3000, homes = 7, routes = {
			{ to = "station:venus_2", kind = "work", weight = 3 },
			{ to = "station:venus_3", kind = "work", weight = 1 },
			{ to = "station:venus_4", kind = "work", weight = 2 },
			{ to = "station:earth_2", kind = "visit", weight = 2 },
			{ to = "station:mercury_5", kind = "visit", weight = 1 } } } },
		-- the Estates' terraforming institute: its farm went down to the
		-- surface (Venus Logistics) as the planet below greened
		{ id = "station:venus_2", role = "research", size = "major", food = {use=64}, facilities={burn_hydrogen={capacity=-120},terraform_water={name="Terraforming water intake",capacity=-480}}, marketId = "market:venus_2", services = { "market", "hangar" }, spin = -0.05, phase = 2.3415926535897933, name = "Cloudline Station", layout = "estates_palace"   },
		{ id = "station:venus_3", role = "shipyard", size = "major", marketId = "market:venus_3", services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, phase = 4.7, name = "Angelmaschinenwerft Atelier", layout = "shipyard_1" },
		{ id = "station:venus_4", role = "trade", size = "major", orbit = 2, facilities={acid_works={capacity=44,surface=true},farm={name="Surface farms",capacity=640,surface=true}}, services = { "market", "hangar", "repair" }, spin = -0.04, phase = 1.0, marketId = "market:venus_4", name = "Venus Logistics", layout = "customs_1", hub = true },
	},
	earth = {
		{ id = "station:earth_1", role = "trade", size = "major", food = {use=96}, facilities={silicon_refinery={capacity=123,surface=true},electronics={capacity=48,surface=true},siloxane_works={capacity=5,surface=true},composite_works={capacity=38,surface=true}}, services = { "market", "shipyard", "hangar" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:earth_1", name = "Jita Orbital Logistics", layout = "customs_1", hub = true },
		-- Earth's second dock for its bulk exports: food and medicine from the
		-- surface, so not all of Earth's freight queues at Jita
		{ id = "station:earth_6", role = "customs", size = "major", food = {use=96}, facilities={make_medical={capacity=10,surface=true},surface_food={name="Surface food terminal",capacity=960,surface=true}}, services = { "market", "hangar", "repair" }, spin = -0.04, phase = 4.45, marketId = "market:earth_6", name = "Gilligrass Orbital Logistics", layout = "customs_1", customs = true },
		{ id = "station:earth_2", role = "residential", size = "major", uses = { fence = true }, facilities={use_fentanyl={capacity=-6},use_moss={capacity=-6}}, food = {use=64}, services = { "market", "hangar" }, marketId = "market:earth_2", spin = -0.05, phase = 1.2943951023931953, name = "Elysium", layout = "estates_palace",
		  residential = { population = 5000, homes = 8, routes = {
			{ to = "station:earth_1", kind = "work", weight = 3 },
			{ to = "station:earth_6", kind = "work", weight = 2 },
			{ to = "station:earth_3", kind = "work", weight = 3 },
			{ to = "station:earth_5", kind = "work", weight = 1 },
			{ to = "station:mars_5", kind = "visit", weight = 2 },
			{ to = "station:venus_1", kind = "visit", weight = 2 } } } },
		{ id = "station:earth_3", role = "shipyard", size = "major", marketId = "market:earth_3", services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, phase = 3.3887902047863905, name = "Ferrous Collective Shipyard", layout = "shipyard_1" },
		-- the Estates' military yards: builds its police and courier hulls (data/manufacturers.lua)
		{ id = "station:earth_5", role = "shipyard", size = "major", orbit = 2, uses = { military = true }, marketId = "market:earth_5", services = { "market", "hangar", "repair" }, spin = 0.03, phase = 2.35, name = "Estates Naval Yards", layout = "shipyard_2" },
	},
	
	luna = {
		-- low-gravity heavy work: titanium plates and hull sections, coils; it
		-- sells parts, not ships. Its ore comes up through Luna Customs.
		{ id = "station:luna_1", role = "industrial", size = "major", facilities={titanium_refinery={capacity=27},titanium_shipworks={capacity=2},coil_works={capacity=12}}, services = { "market", "hangar" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:luna_1", name = "Thule Prime", layout = "estates_palace"   },
		-- research only: the old landing sites and lost early tech
		{ id = "station:luna_2", role = "research", size = "major", services = { "market", "hangar" }, marketId = "market:luna_2", spin = -0.05, phase = 2.3415926535897933, name = "The Apollo Heritage Foundation", layout = "estates_palace"   },
		-- residential (src/passengers.lua): housing only, no industry or ship sales
		{ id = "station:luna_3", role = "residential", size = "major", marketId = "market:luna_3", services = { "market", "hangar" }, spin = 0.04, phase = 4.7, name = "Tranquility Commons", layout = "estates_quadrangle",
		  residential = { population = 3000, homes = 8, routes = {
			{ to = "station:luna_1", kind = "work", weight = 3 },
			{ to = "station:luna_2", kind = "work", weight = 1 },
			{ to = "station:earth_1", kind = "work", weight = 2 },
			{ to = "station:mars_5", kind = "visit", weight = 2 },
			{ to = "station:venus_1", kind = "visit", weight = 1 } } } },
		{ id = "station:luna_4", role = "industrial", size = "major", name = "Kepler Avionics Works", layout = "utility_exchange",
		  marketId = "market:luna_4", services = { "market", "hangar" }, phase = 1.55, spin = -0.03, facilities = {
			guidance_works = { type = "avionics_works", name = "Missile guidance works", capacity = 1, recipes = { "make_guidance_computer" } },
			uplink_works = { type = "avionics_works", name = "Drone uplink works", capacity = 1, recipes = { "make_drone_uplink" } },
		  } },
		-- Luna's link to its surface: ilmenite from the regolith and polar ice
		{ id = "station:luna_5", role = "customs", size = "major", facilities={titanium_mine={capacity=34,surface=true},ice_wells={capacity=300,surface=true}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 3.5, marketId = "market:luna_5", name = "Luna Customs", layout = "customs_1", customs = true },
	},
	mars = {
		{ id = "station:mars_1", role = "shipyard", size = "major", services = { "market", "shipyard", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, layout = "shipyard_1", marketId = "market:mars_1", name = "Red Furnace Shipyard" },
		{ id = "station:mars_2", role = "shipyard", size = "major", services = { "market", "shipyard", "hangar", "repair" }, marketId = "market:mars_2", spin = -0.05, phase = 2.3415926535897933, layout = "shipyard_1",   name = "Zhongke Intelligent Manufacturing" },
		-- residential: Zhuhai's workforce lives here, not on the shipyards
		-- Ziwei Huan (紫微环, the Purple Forbidden Ring): also the seat of
		-- the Zhuhai court that sat at the old logistics station, and its actuator works
		{ id = "station:mars_5", role = "residential", size = "major", facilities={actuator_works={capacity=12},use_amphetamines={capacity=-24},use_moss={capacity=-6}}, marketId = "market:mars_5", services = { "market", "hangar" }, spin = -0.03, phase = 3.12, name = "Ziwei Huan", layout = "zhuhai_tulou",
		  residential = { population = 4000, homes = 10, routes = {
			{ to = "station:mars_3", kind = "work", weight = 4 },
			{ to = "station:mars_1", kind = "work", weight = 3 },
			{ to = "station:mars_2", kind = "work", weight = 3 },
			{ to = "station:ring_1", kind = "visit", weight = 2 },
			{ to = "station:luna_3", kind = "visit", weight = 2 },
			{ to = "station:saturn_2", kind = "visit", weight = 1 } } } },
	},
	phobos = {
		-- Suixing Kuang (碎星矿, the Star-Breaking Mine)
		{ id = "station:phobos_1", role = "mining", size = "major", facilities={titanium_mine={capacity=34,surface=true}}, marketId = "market:mars_mine", services = { "market", "hangar", "repair" }, primary = true, name = "Suixing Kuang", adapter = "surface_mine", layout = "zhuhai_strip_mine" },
	},
	deimos = {
		-- Tunyue Chang (吞月场, the Moon-Swallowing Yard): iron for the ladder's roll steel
		{ id = "station:deimos_1", role = "mining", size = "major", facilities={iron_works={name="Deimos iron pits",capacity=240,surface=true}}, marketId = "market:mars_mine", services = { "market", "hangar", "repair" }, primary = true, name = "Tunyue Chang", adapter = "surface_mine", layout = "zhuhai_strip_mine" },
	},
	
	belt = {
		-- Ceres Dock split in two: Horizon Campus the high-tech works (same id,
		-- so its seat and saves carry over), Clearwater Campus the heavy ones
		{ id = "station:belt_1", role = "industrial", size = "major", facilities={reactors_works={capacity=1},actuator_works={capacity=5}}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:belt_1", name = "Horizon Campus" },
		{ id = "station:belt_4", role = "industrial", size = "major", facilities={ice_wells={capacity=900,surface=true},drills_works={capacity=2},water_melter={capacity=450},roll_steel={capacity=120},press_canisters={capacity=1200}}, services = { "market", "hangar", "repair" }, spin = -0.04, phase = 0.3, marketId = "market:belt_4", name = "Clearwater Campus", layout = "customs_1" },
		-- the cracking works, moved in from the quarry to sit by the ice wells
		-- (it keeps its old id, so saves carry over)
		{ id = "station:ceres_quarry_2", role = "industrial", size = "major", facilities={crack_ice={capacity=1200}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 1.3, marketId = "market:ceres_quarry_2", name = "Bluejacket Campus", layout = "customs_1" },
		-- Ceres had nowhere for its workers to live. Name still open.
		{ id = "station:belt_5", role = "residential", size = "major", marketId = "market:belt_5", services = { "market", "hangar" }, spin = -0.03, phase = 3.3, name = "Ceres Commons", layout = "estates_quadrangle",
		  residential = { population = 2000, homes = 6, routes = {
			{ to = "station:belt_1", kind = "work", weight = 3 },
			{ to = "station:belt_4", kind = "work", weight = 3 },
			{ to = "station:belt_3", kind = "work", weight = 2 },
			{ to = "station:belt_2", kind = "work", weight = 2 },
			{ to = "station:ring_1", kind = "visit", weight = 2 },
			{ to = "station:mars_5", kind = "visit", weight = 1 } } } },
		-- MACK: a tenant in Concern space, owned by nobody but itself (Rep.NODES)
		{ id = "station:belt_2", role = "shipyard", size = "major", services = { "market", "shipyard", "hangar" }, spin = -0.05, phase = 2.3415926535897933, marketId = "market:belt_2", name = "MACK Industrial Works", layout = "shipyard_2" },
		{ id = "station:belt_3", role = "trade", size = "major", facilities={chemicals_explosives={type='chemicals',name='Explosives plant',recipes={'make_explosives'},capacity=192,surface=true}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.45, marketId = "market:belt_3", name = "Broken Ridge Logistics Complex", layout = "customs_1", hub = true },
	},
	jupiter = {
		-- Olympus: homes and a small farm as well as the skimmers
		{ id = "station:jupiter_1", role = "residential", size = "major", food = {use=64}, facilities={skim_deuterium={capacity=4800},skim_hydrogen={capacity=20},skim_ammonia={capacity=100},skim_gases={capacity=5},farm={capacity=200}}, services = { "market", "shipyard", "hangar" }, primary = true, marketId = "market:jupiter_1", name = "Olympus", adapter = "cloud",
		  residential = { population = 2000, homes = 6, routes = {
			{ to = "station:jupiter_3", kind = "work", weight = 3 },
			{ to = "station:jupiter_2", kind = "work", weight = 2 },
			{ to = "station:io_1", kind = "work", weight = 1 },
			{ to = "station:ring_1", kind = "visit", weight = 1 },
			{ to = "station:saturn_2", kind = "visit", weight = 1 } } } },
		{ id = "station:jupiter_2", role = "shipyard", size = "major", uses = { military = true },
		  services = { "shipyard", "hangar" }, spin = 0.05, phase = -0.8, marketId = "market:jupiter_2", name = "Kyrakos", layout = "jovian_shipyard" },
		{ id = "station:jupiter_3", role = "trade", size = "major", facilities={use_medical={capacity=-4}}, services = { "market", "hangar", "repair" }, spin = -0.04, phase = 2.3415926535897933, marketId = "market:jupiter_3", name = "Caudecus Prime", layout = "customs_1", hub = true },
	},

	-- Io is a hazard area: nobody lives there, crews commute
	io = {
		{ id = "station:io_1", role = "industrial", size = "major", facilities={ceramic_works={capacity=10},coil_works={capacity=5},press_canisters={capacity=2000}}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:io_1", name = "Pele Works", layout = "jovian_works" },
		{ id = "station:io_2", role = "research", size = "major", facilities={lasers_works={capacity=2}}, services = { "market", "hangar", "repair" }, marketId = "market:io_2", spin = -0.05, phase = 2.3415926535897933, name = "Svarog Laboratories", layout = "jovian_observatory" },
		{ id = "station:io_3", role = "customs", size = "major", facilities = { iron_works = { name = "Io iron pits", capacity = 240, surface = true }, acid_works={capacity=44,surface=true} }, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.45, marketId = "market:io_3", name = "Io Customs", layout = "customs_1", customs = true },
	},
	europa = {
		-- Bowman Atmospherics' first station, from before they moved to
		-- Uranus; they still own it (Rep.NODES)
		{ id = "station:europa_4", role = "residential", size = "major", food = {use=32}, marketId = "market:europa_4", services = { "market", "hangar" }, spin = 0.05, phase = -0.8, primary = true, name = "Bowman's Folly (UAE-1)", layout = "jovian_stack",
		  residential = { population = 1000, homes = 4, routes = {
			{ to = "station:europa_3", kind = "work", weight = 3 },
			{ to = "station:europa_2", kind = "work", weight = 1 },
			{ to = "station:jupiter_3", kind = "work", weight = 1 },
			{ to = "station:uranus_3", kind = "visit", weight = 2 },
			{ to = "station:ring_1", kind = "visit", weight = 2 } } } },
		-- Pwyll's lab: the subsurface ocean
		{ id = "station:europa_2", role = "research", size = "major", services = { "market", "hangar", "repair" }, marketId = "market:europa_2", spin = -0.05, phase = 2.3415926535897933, name = "Kelvin Outpost", layout = "jovian_works" },
		-- Europa's link to its surface: the water and ice wells and the
		-- alkali works that were Conamara Station's and Pwyll's
		{ id = "station:europa_3", role = "customs", size = "major", facilities={water_wells={capacity=500,surface=true},alkali_works={capacity=40,surface=true},ice_wells={capacity=600,surface=true},water_melter={capacity=430}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.45, marketId = "market:europa_3", name = "Port Nemo", layout = "customs_1", customs = true },
	},
	ganymede = {
		{ id = "station:ganymede_1", role = "residential", size = "major", food = {use=32}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:ganymede_1", name = "Galileo Regio", layout = "jovian_works",
		  residential = { population = 1000, homes = 4, routes = {
			{ to = "station:ganymede_3", kind = "work", weight = 2 },
			{ to = "station:ganymede_2", kind = "work", weight = 2 },
			{ to = "station:ganymede_5", kind = "work", weight = 2 },
			{ to = "station:ring_1", kind = "visit", weight = 2 },
			{ to = "station:saturn_2", kind = "visit", weight = 1 } } } },
		{ id = "station:ganymede_2", role = "industrial", size = "major", facilities={make_medical={capacity=10}}, services = { "market", "hangar", "repair" }, marketId = "market:ganymede_2", spin = -0.05, phase = 2.3415926535897933, name = "Lister Medical", layout = "jovian_dingus" },
		-- Ganymede's crust is ice over rock: ice wells, a silicate mine and its
		-- silicon refinery, and the fertilizer plant from Galileo Regio
		{ id = "station:ganymede_3", role = "customs", size = "major", facilities={chemicals_fertilizer={type='chemicals',name='Fertilizer plant',recipes={'make_fertilizer'},capacity=192,surface=true},ice_wells={capacity=300,surface=true},silicon_refinery={name="Silicate mine and refinery",capacity=30,surface=true}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.45, marketId = "market:ganymede_3", name = "Marius Logistics", layout = "customs_1", customs = true },
		{ id = "station:ganymede_5", role = "industrial", size = "major", name = "Huygens Station", layout = "jovian_works",
		  marketId = "market:ganymede_5", services = { "market", "hangar" }, phase = 3.15, spin = 0.03, facilities = {
			cargo_pod_works = { type = "pods_works", name = "Cargo pod works", capacity = 1, recipes = { "make_hold_pod_s" } },
			climate_pod_works = { type = "pods_works", name = "Climate pod works", capacity = 1, recipes = { "make_climate_pod_s" } },
		  } },
	},
	callisto = {
		{ id = "station:callisto_1", role = "trade", size = "major", food = {use=64}, facilities={use_fentanyl={capacity=-18},use_amphetamines={capacity=-4},use_moss={capacity=-8}}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:callisto_1", name = "Valhalla Port", layout = "jovian_freeport" },
		{ id = "station:callisto_2", role = "residential", size = "major", food = {use=32}, services = { "market", "hangar", "repair" }, marketId = "market:callisto_2", spin = -0.05, phase = 2.3415926535897933, name = "Asgard Station", layout = "jovian_works",
		  residential = { population = 1000, homes = 4, routes = {
			{ to = "station:callisto_1", kind = "work", weight = 2 },
			{ to = "station:callisto_3", kind = "work", weight = 2 },
			{ to = "station:callisto_4", kind = "work", weight = 1 },
			{ to = "station:ring_1", kind = "visit", weight = 2 },
			{ to = "station:saturn_2", kind = "visit", weight = 1 } } } },
		-- Callisto's food comes up from the surface farms through its customs
		{ id = "station:callisto_3", role = "customs", size = "major", facilities={farm={name="Surface farms",capacity=800,surface=true}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.45, marketId = "market:callisto_3", name = "Aesir's Bridge", layout = "customs_1", customs = true },
		-- old, quiet and far from the radiation: a good place for a lab
		{ id = "station:callisto_4", role = "research", size = "major", services = { "market", "hangar", "repair" }, spin = -0.03, phase = 1.0, marketId = "market:callisto_4", name = "Loki Laboratories", layout = "jovian_observatory" },
	},
	saturn = {
		{ id = "station:saturn_1", role = "industrial", size = "major", facilities={farm={capacity=240}}, marketId = "market:saturn_1", services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, name = "Zebulun's Bounty", layout = "diwan_court"   },
		{ id = "station:saturn_2", role = "residential", size = "major", marketId = "market:saturn_2", services = { "market", "hangar", "repair" }, spin = -0.05, phase = 2.3415926535897933, name = "Shiloh", layout = "diwan_quarter",
		  residential = { population = 3000, homes = 6, routes = {
			{ to = "station:saturn_1", kind = "work", weight = 3 },
			{ to = "station:saturn_3", kind = "work", weight = 3 },
			{ to = "station:saturn_4", kind = "work", weight = 1 },
			{ to = "station:saturn_6", kind = "work", weight = 1 },
			{ to = "station:mars_5", kind = "visit", weight = 2 },
			{ to = "station:ring_1", kind = "visit", weight = 1 } } } },
		-- the logistics hub, home of the Hyrum & Cohen merchant house; its
		-- hydrogen comes from Amud Anan now
		{ id = "station:saturn_3", role = "trade", size = "major", services = { "market", "hangar", "repair" }, spin = 0.04, phase = 4.45, marketId = "market:saturn_3", name = "Mitan Hyrum-Cohen", layout = "customs_1", hub = true },
		-- the Diwan's military yards, named for the old Ezion-Geber, whose
		-- frame works went to Gilgal Arsenal (Enceladus)
		{ id = "station:saturn_4", role = "shipyard", size = "major", orbit = 2, uses = { military = true }, marketId = "market:saturn_4", services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, phase = 0.9, name = "Ezion-Geber", layout = "diwan_works" },
		-- Amud Anan (the pillar of cloud): a small unmanned skimming platform
		-- in the cloud tops; shift crews only, nobody lives aboard
		{ id = "station:saturn_6", role = "industrial", size = "major", food = {use=0}, water = {use=0}, drugs = false, facilities={skim_hydrogen={capacity=20}}, services = { "market", "hangar" }, marketId = "market:saturn_6", name = "Amud Anan", adapter = "cloud" },
	},
	enceladus = {
		{ id = "station:enceladus_1", role = "customs", size = "major", facilities={alkali_works={capacity=24,surface=true},ice_wells={capacity=600,surface=true},water_wells={capacity=380,surface=true},water_melter={capacity=320}}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:enceladus_1", name = "Sinai Deep" , layout = "diwan_hall"   },
		-- swapped with Rephidim; also took the old Ezion-Geber's frame works
		-- and Abaddon's reactors, so hulls and engines are built by the weapons
		{ id = "station:titan_3", role = "industrial", size = "major", facilities={launchers_works={capacity=2},guided_missiles={type='guided_munitions',name='Missile line',recipes={'make_missile_s','make_missile_m','make_missile_l'},capacity=48},guided_torpedoes={type='guided_munitions',name='Torpedo line',recipes={'make_torp_s','make_torp_m','make_torp_l'},capacity=48},composite_shipworks={capacity=4},titanium_shipworks={capacity=1},reactors_works={capacity=1}}, marketId = "market:titan_3", services = { "market", "hangar", "repair" }, spin = -0.05, phase = 2.3415926535897933, name = "Gilgal Arsenal", layout = "diwan_works" },
		{ id = "station:enceladus_3", role = "residential", size = "major", food = {use=32}, marketId = "market:enceladus_3", services = { "market", "hangar" }, spin = 0.04, phase = 4.45, name = "Jotbathah", layout = "diwan_quarter",
		  residential = { population = 1000, homes = 4, routes = {
			{ to = "station:enceladus_1", kind = "work", weight = 3 },
			{ to = "station:titan_3", kind = "work", weight = 3 },
			{ to = "station:saturn_3", kind = "work", weight = 1 },
			{ to = "station:jupiter_1", kind = "visit", weight = 2 },
			{ to = "station:mars_5", kind = "visit", weight = 1 } } } },
	},
	titan = {
		{ id = "station:titan_1", role = "customs", size = "major", food = {use=64}, facilities={use_medical={capacity=-4},produce_nitrates={capacity=120,surface=true},extract_hydrocarbons={capacity=25,surface=true},farm={capacity=960}}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:titan_1", name = "Ephraim's Bounty", layout = "diwan_court"   },
		{ id = "station:titan_2", role = "industrial", size = "major", facilities={chemicals_fertilizer={type='chemicals',name='Fertilizer plant',recipes={'make_fertilizer'},capacity=320},chemicals_explosives={type='chemicals',name='Explosives plant',recipes={'make_explosives'},capacity=320},pyrotechnics={capacity=24},plastic_works={capacity=40}}, services = { "market", "hangar" }, marketId = "market:titan_2", spin = -0.05, phase = 2.3415926535897933, name = "Abaddon", layout = "diwan_works"   },
		-- swapped with Gilgal Arsenal
		{ id = "station:enceladus_2", role = "industrial", size = "major", facilities={siloxane_works={capacity=12},composite_works={capacity=10}}, services = { "market", "hangar", "repair" }, marketId = "market:enceladus_2", spin = 0.04, phase = 4.45, name = "Rephidim", layout = "diwan_terminal"   },
		{ id = "station:titan_4", role = "residential", size = "major", food = {use=32}, marketId = "market:titan_4", services = { "market", "hangar" }, spin = -0.03, phase = 1.0, name = "Hazeroth", layout = "diwan_quarter",
		  residential = { population = 1000, homes = 4, routes = {
			{ to = "station:titan_1", kind = "work", weight = 3 },
			{ to = "station:titan_2", kind = "work", weight = 3 },
			{ to = "station:enceladus_2", kind = "work", weight = 2 },
			{ to = "station:jupiter_1", kind = "visit", weight = 2 },
			{ to = "station:ring_1", kind = "visit", weight = 1 } } } },
	},
	titania = {
		{ id = "station:titania_1", role = "customs", size = "major", facilities={ice_wells={capacity=600,surface=true},process_nitrates={capacity=28},chemicals_fertilizer={type='chemicals',name='Fertilizer plant',recipes={'make_fertilizer'},capacity=128},chemicals_explosives={type='chemicals',name='Explosives plant',recipes={'make_explosives'},capacity=64}}, services = { "market", "hangar", "repair" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:titania_1", name = "UAE-3" },
		-- the farm that feeds the Uranus crews
		{ id = "station:titania_2", role = "industrial", size = "major", food = {use=32}, facilities={farm={capacity=480}}, services = { "market", "hangar", "repair" }, spin = -0.05, phase = 2.3415926535897933, marketId = "market:titania_2", name = "UAE-6", layout = "estates_gear_farm" },
	},
	uranus = {
		-- Bowman's centre of operations, and all of Uranus's skimming
		{ id = "station:uranus_1", role = "industrial", size = "major", facilities={skim_deuterium={capacity=4800},skim_hydrogen={capacity=200},skim_ammonia={capacity=42},skim_methane={capacity=15},skim_gases={capacity=11}}, services = { "market", "hangar" }, primary = true, name = "UAE-4", marketId = "market:uranus_1", adapter = "cloud" },
		{ id = "station:uranus_2", role = "shipyard", size = "major", facilities={engines_works={capacity=1},hydrogen_plastic_works={capacity=24}}, services = { "market", "shipyard", "hangar" }, spin = 0.05, phase = -0.8, primary = true, marketId = "market:uranus_2", name = "UAE-5", layout = "caliphate_chemworks" },
		{ id = "station:uranus_3", role = "trade", size = "major", services = { "market", "hangar", "repair" }, spin = -0.04, phase = 2.3415926535897933, marketId = "market:uranus_3", name = "UAE-L", layout = "customs_1", hub = true },
		},
	triton = {
		-- Black Hexagon's headquarters and cold store; took in Neptune's Bounty
		{ id = "station:triton_3", role = "trade", size = "major", uses = { fence = true }, facilities={use_moss={capacity=-4},extract_hydrocarbons={capacity=10,surface=true}}, services = { "market", "hangar", "repair" }, spin = 0.04, phase = -0.8, primary = true, marketId = "market:triton_3", name = "Triton Logistics", layout = "customs_1", hub = true },
		-- Red Meridian's own small, inefficient yard
		{ id = "station:triton_2", role = "shipyard", size = "major", facilities={composite_works={capacity=6},composite_shipworks={capacity=2}}, services = { "market", "shipyard", "hangar", "repair" }, spin = -0.05, phase = 2.3415926535897933, marketId = "market:triton_2", name = "Red Meridian Shipyard", layout = "shipyard_2" },
		{ id = "station:triton_4", role = "residential", size = "major", food = {use=32}, marketId = "market:triton_4", services = { "market", "hangar" }, spin = 0.03, phase = 4.45, name = "Harland House", layout = "estates_quadrangle",
		  residential = { population = 1000, homes = 4, routes = {
			{ to = "station:triton_3", kind = "work", weight = 3 },
			{ to = "station:triton_2", kind = "work", weight = 2 },
			{ to = "station:uranus_3", kind = "visit", weight = 2 },
			{ to = "station:pluto_1", kind = "visit", weight = 1 } } } },
	},
	neptune = {
		-- Meridian Platform: unmanned, like Amud Anan (Saturn)
		{ id = "station:neptune_1", role = "industrial", size = "major", food = {use=0}, water = {use=0}, drugs = false, facilities={skim_hydrogen={capacity=20},skim_methane={capacity=8}}, services = { "market", "hangar" }, primary = true, marketId = "market:neptune_1", name = "Meridian Platform", adapter = "cloud" },
	},
	-- Milliways moved off Pluto onto its own grid, a bubble in Pluto's
	-- system space (Fields.moons). Same station id, so saves and reputation carry over.
	-- It is the dark network's logistics hub (src/economy.lua hubRoot): every
	-- dark grid trades with the white systems only through it.
	milliways = {
		{ id = "station:pluto_1", role = "trade", size = "major", fullMarket = true, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.05, primary = true, uses = { pirateBase = true }, layout = "jovian_kink", marketId = "market:pluto_1", name = "Milliways Freeport", hub = true },
	},
	ring = {
		{ id = "station:ring_1", role = "residential", size = "major", services = { "market", "shipyard", "hangar", "repair" }, spin = 0.04, primary = true, name = "Providence", marketId = "market:ring_1", layout = "ring_horseshoe",
		  -- the big ring is a town as well as a market (src/passengers.lua)
		  residential = { population = 7000, homes = 16, routes = {
			{ to = "station:ring_2", kind = "work", weight = 3 },
			{ to = "station:ring_3", kind = "work", weight = 2 },
			{ to = "station:mars_5", kind = "visit", weight = 2 },
			{ to = "station:earth_2", kind = "visit", weight = 2 } } } },
		-- An electronics fab off Providence: silicon and acids in, boards out.
		{ id = "station:ring_2", role = "industrial", size = "major", position = { x = 7000, y = -2500 }, facilities={coil_works={capacity=7},electronics={capacity=12}}, services = { "market", "hangar", "repair" }, spin = 0.03, marketId = "market:ring_2", name = "Lumen Fabrication", layout = "utility_exchange" },
		-- an independent yard beside the port (generic name for now)
		{ id = "station:ring_3", role = "shipyard", size = "major", position = { x = -7000, y = 2500 }, services = { "market", "shipyard", "hangar", "repair" }, spin = -0.03, marketId = "market:ring_3", name = "Providence Shipyard", layout = "shipyard_2" },
	},
	-- Dark stations (src/dark.lua): pirate-run, off the public charts.
	-- The Shoals has no planet: its three stations slowly circle their common
	-- centre along the cleared channel through the rock (Fields.shoalsShape),
	-- 13,000 px out and 120 degrees apart (~22,500 px from each other), one
	-- lap every 30 minutes.
	shoals = {
		{ id = "station:shoals_1", role = "industrial", size = "major", position = { x = 0, y = -13000, rate = T_SHOALS }, facilities={roll_steel={capacity=120},press_canisters={capacity=800},water_melter={capacity=340},plastic_works={capacity=16}}, services = { "market", "hangar", "repair" }, spin = 0, primary = true, marketId = "market:shoals_1", name = "Fuchs Slag Works", layout = "jovian_works" },
		{ id = "station:shoals_2", role = "industrial", size = "major", facilities={ammo_solid={type='ammunition',name='Solid rounds line',recipes={'make_rounds_s','make_rounds_m'},capacity=12},ammo_airburst={type='ammunition',name='Airburst rounds line',recipes={'make_airburst_s','make_airburst_m'},capacity=12},ammo_shells={type='ammunition',name='Shell line',recipes={'make_shell_s','make_shell_m','make_shell_l'},capacity=12},ammo_shot={type='ammunition',name='Shot line',recipes={'make_shot_s','make_shot_m','make_shot_l'},capacity=12},ammo_patch={type='ammunition',name='Patch kit line',recipes={'make_patch_kit','make_nanite_paste'},capacity=12},chemicals_explosives={type='chemicals',name='Explosives plant',recipes={'make_explosives'},capacity=64}}, services = { "market", "hangar", "repair" }, position = { x = 11258, y = 6500, rate = T_SHOALS }, spin = 0.04, marketId = "market:shoals_2", name = "Halloway Fire Works", layout = "caliphate_chemworks" },
		{ id = "station:shoals_3", role = "trade", size = "major", fullMarket = true, services = { "market", "shipyard", "hangar", "repair" }, position = { x = -11258, y = 6500, rate = T_SHOALS }, spin = -0.05, uses = { pirateBase = true }, marketId = "market:shoals_3", name = "Charterhouse", layout = "jovian_freeport",
		  residential = { population = 400, homes = 2, routes = {
			{ to = "station:shoals_1", kind = "work", weight = 3 },
			{ to = "station:shoals_2", kind = "work", weight = 3 },
			{ to = "station:shoals_4", kind = "work", weight = 1 },
			{ to = "station:antichthon_2", kind = "visit", weight = 2 } } } },
		-- the Brand's drug research and production, out of Halloway's lab
		{ id = "station:shoals_4", role = "research", size = "major", facilities={drug_lab={name='Brand lab',capacity=36}}, services = { "market", "hangar", "repair" }, position = { x = 0, y = 13000, rate = T_SHOALS }, spin = 0.03, marketId = "market:shoals_4", name = "Marlowe Chemical Works", layout = "caliphate_chemworks" },
	},
	-- Antichthon: the Brand's farm country, on Earth's orbit behind the Sun.
	-- Started as a business venture, it grew into a real settlement that is
	-- slipping out of the Brand's hands.
	antichthon = {
		{ id = "station:antichthon_1", role = "industrial", size = "major", food = {use=32}, facilities={farm={capacity=300},moss_beds={name="Moss beds",capacity=24}}, services = { "market", "hangar", "repair" }, spin = 0.04, primary = true, marketId = "market:antichthon_1", name = "Antichthon Gardens", layout = "estates_manor" },
		{ id = "station:antichthon_2", role = "residential", size = "major", position = { x = 6500, y = 0 }, food = {use=64}, marketId = "market:antichthon_2", services = { "market", "hangar", "repair" }, spin = -0.03, name = "Gor", layout = "estates_quadrangle",
		  residential = { population = 3000, homes = 8, routes = {
			{ to = "station:antichthon_1", kind = "work", weight = 3 },
			{ to = "station:antichthon_3", kind = "work", weight = 3 },
			{ to = "station:antichthon_4", kind = "work", weight = 2 },
			{ to = "station:shoals_3", kind = "visit", weight = 2 },
			{ to = "station:pluto_1", kind = "visit", weight = 1 } } } },
		{ id = "station:antichthon_3", role = "industrial", size = "major", position = { x = -3250, y = 5630 }, food = {use=32}, facilities={farm={capacity=600},water_melter={capacity=160},chemicals_fertilizer={type='chemicals',name='Fertilizer plant',recipes={'make_fertilizer'},capacity=64}}, marketId = "market:antichthon_3", services = { "market", "hangar", "repair" }, spin = 0.03, name = "Mondas", layout = "estates_gear_farm" },
		{ id = "station:antichthon_4", role = "trade", size = "major", position = { x = -3250, y = -5630 }, fullMarket = true, marketId = "market:antichthon_4", services = { "market", "hangar", "repair" }, spin = -0.04, name = "Scalehouse", layout = "customs_1" },
	},
	cordelia = {
		{ id = "station:cordelia_1", role = "trade", size = "major", fullMarket = true, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.05, primary = true, uses = { pirateBase = true }, marketId = "market:cordelia_1", name = "Cordelia Freeport", layout = "jovian_spur" },
	},
	ceres_quarry = {
		{ id = "station:ceres_quarry_1", role = "mining", size = "major", facilities={metal_extraction={capacity=24},roll_steel={capacity=120},shipworks={capacity=3}}, services = { "market", "shipyard", "hangar", "repair" }, spin = 0, primary = true, marketId = "market:ceres_quarry_1", name = "Ontonagon Campus", layout = "jovian_works" },
		-- the Concern's police post on the quarry
		{ id = "station:ceres_quarry_3", position = { x = -4600, y = 2600 }, size = "minor", role = "patrol", services = { "market", "hangar", "repair" }, spin = -0.03, marketId = "market:ceres_quarry_3", name = "Ahuna Watch", layout = "jovian_spur" },
	},
	quarry = {
		{ id = "station:quarry_1", role = "mining", size = "major", facilities={metal_extraction={capacity=24},roll_steel={capacity=120},shipworks={capacity=3}}, services = { "market", "shipyard", "hangar", "repair" }, spin = 0, primary = true, marketId = "market:quarry_1", name = "Keystone Yard Incorporated", layout = "jovian_works" },
	},
	-- Outposts (Fields.outposts): minor stations out in system space.
	joint = {
		-- Providence's lab at Pluto, where all four powers study the whale beside it
		{ id = "station:joint_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:joint_1", name = "Joint Research Station", layout = "jovian_observatory" },
	},
	perihelion = {
		-- solar-physics lab, far out sunward
		{ id = "station:perihelion_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:perihelion_1", name = "Perihelion Observatory", layout = "estates_gatehouse" },
	},
	hollows = {
		-- breakers' yard off the night side; a fence the Estates would rather not see
		{ id = "station:hollows_1", size = "minor", role = "salvage", food = {use=8}, water = {use=4}, uses = { fence = true }, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:hollows_1", name = "Hollows Breakers", layout = "utility_exchange" },
	},
	ishtar = {
		-- exotic plants for the terraformed surface below, and the luxury trade
		{ id = "station:ishtar_1", size = "minor", role = "industrial", food = {use=8}, water = {use=4}, facilities={greenhouse={name='Exotic plant houses',capacity=12}}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:ishtar_1", name = "Ishtar Watch", layout = "estates_gear_farm" },
	},
	garde = {
		-- a small, neglected patrol post: nobody funds it
		{ id = "station:garde_1", size = "minor", role = "patrol", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:garde_1", name = "Garde du Corps", layout = "estates_gatehouse" },
	},
	lagrangian = {
		-- an old, faded habitat from the first wave of settlement, at L5
		{ id = "station:lagrangian_1", size = "minor", role = "residential", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:lagrangian_1", name = "The Lagrangian", layout = "estates_chandelier",
		  residential = { population = 300, homes = 2, routes = {
			{ to = "station:earth_1", kind = "work", weight = 2 },
			{ to = "station:luna_1", kind = "work", weight = 2 },
			{ to = "station:mars_5", kind = "visit", weight = 2 } } } },
	},
	fukasawa = {
		-- a small independent lab at L4
		{ id = "station:fukasawa_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:fukasawa_1", name = "Fukasawa Institute", layout = "jovian_observatory" },
	},
	graveyard = {
		-- strips centuries of dead satellites
		{ id = "station:graveyard_1", size = "minor", role = "salvage", food = {use=8}, water = {use=4}, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:graveyard_1", name = "Graveyard Breakers", layout = "utility_exchange" },
	},
	liberty = {
		-- officially independent, plainly Zhuhai's: where belt traffic meets Mars
		{ id = "station:liberty_1", size = "minor", role = "trade", food = {use=8}, water = {use=4}, fullMarket = true, uses = { fence = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:liberty_1", name = "Liberty Gate", layout = "zhuhai_open_yard" },
	},
	wanglou = {
		-- Zhuhai patrol post watching the belt approach (望楼, watchtower)
		{ id = "station:wanglou_1", size = "minor", role = "patrol", food = {use=8}, water = {use=4}, uses = { military = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:wanglou_1", name = "Wanglou", layout = "zhuhai_pinwheel" },
	},
	shubian = {
		-- Zhuhai post on the quiet side, where wildcats hide (戍边, guarding the frontier)
		{ id = "station:shubian_1", size = "minor", role = "patrol", food = {use=8}, water = {use=4}, uses = { military = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:shubian_1", name = "Shubian", layout = "zhuhai_fingers" },
	},
	tianwen = {
		-- areology lab (天问, questions to heaven)
		{ id = "station:tianwen_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:tianwen_1", name = "Tianwen Station", layout = "zhuhai_ucourt" },
	},
	okafor = {
		-- a secret Concern lab, off the books
		{ id = "station:okafor_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:okafor_1", name = "Okafor Laboratory", layout = "jovian_observatory" },
	},
	amalgamation = {
		-- independent prospectors' camp: buys ore, sells fuel and water
		{ id = "station:amalgamation_1", size = "minor", role = "mining", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:amalgamation_1", name = "Amalgamation", layout = "jovian_spur" },
	},
	tylers = {
		-- Providence police on the cyclers' approach
		{ id = "station:tylers_1", size = "minor", role = "patrol", food = {use=8}, water = {use=4}, uses = { military = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:tylers_1", name = "Tyler's Guard", layout = "jovian_spur" },
	},
	temperance = {
		-- a small independent yard: repairs, refits, a used lot
		{ id = "station:temperance_1", size = "minor", role = "shipyard", food = {use=8}, water = {use=4}, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:temperance_1", name = "Temperance Bay", layout = "jovian_works" },
	},
	spur = {
		-- name open: breaks raided and repossessed hulls
		{ id = "station:spur_1", position = { x = -2600, y = 0 }, size = "minor", role = "salvage", food = {use=8}, water = {use=4}, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:spur_1", name = "Spur Salvage", layout = "utility_exchange" },
		-- name open: rebuilds what the salvage yard next door breaks
		{ id = "station:spur_2", position = { x = 2600, y = 0 }, size = "minor", role = "shipyard", food = {use=8}, water = {use=4}, services = { "market", "shipyard", "hangar", "repair" }, spin = -0.03, marketId = "market:spur_2", name = "Spur Yard", layout = "jovian_works" },
	},
	ark = {
		-- agronomy lab and seed bank
		{ id = "station:ark_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:ark_1", name = "The Ark", layout = "jovian_observatory" },
	},
	backporch = {
		-- where Brand crews lie low between raids
		{ id = "station:backporch_1", size = "minor", role = "residential", food = {use=8}, water = {use=4}, uses = { pirateBase = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:backporch_1", name = "The Back Porch", layout = "jovian_kink" },
	},
	kalachakra = {
		-- magnetosphere lab in the radiation belts
		{ id = "station:kalachakra_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:kalachakra_1", name = "Kalachakra", layout = "jovian_observatory" },
	},
	upaya = {
		-- rock camp among the outer moons
		{ id = "station:upaya_1", size = "minor", role = "mining", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:upaya_1", name = "Upaya", layout = "jovian_spur" },
	},
	mahakala = {
		-- Jove's hired guns, beyond Callisto
		{ id = "station:mahakala_1", size = "minor", role = "patrol", food = {use=8}, water = {use=4}, uses = { military = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:mahakala_1", name = "Mahakala", layout = "jovian_dingus" },
	},
	elim = {
		-- ice camp in the thick of the E ring
		{ id = "station:elim_1", size = "minor", role = "mining", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:elim_1", name = "Elim", layout = "diwan_temple" },
	},
	mizpah = {
		-- Diwan watchtower toward the wildcats
		{ id = "station:mizpah_1", size = "minor", role = "patrol", food = {use=8}, water = {use=4}, uses = { military = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:mizpah_1", name = "Mizpah", layout = "diwan_hall" },
	},
	raziel = {
		-- a hidden Diwan lab, far out beyond Titan
		{ id = "station:raziel_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:raziel_1", name = "Raziel", layout = "diwan_terminal" },
	},
	ragbone = {
		-- independent breakers' yard
		{ id = "station:ragbone_1", size = "minor", role = "salvage", food = {use=8}, water = {use=4}, services = { "market", "shipyard", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:ragbone_1", name = "Rag and Bone", layout = "utility_exchange" },
	},
	noquarter = {
		-- a pirates' market outside both Bowman and the Brand
		{ id = "station:noquarter_1", size = "minor", role = "trade", food = {use=8}, water = {use=4}, fullMarket = true, uses = { pirateBase = true }, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:noquarter_1", name = "No Quarter", layout = "jovian_freeport" },
	},
	deadreckoning = {
		-- where Red Meridian trials its odd hulls
		{ id = "station:deadreckoning_1", size = "minor", role = "research", food = {use=8}, water = {use=4}, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:deadreckoning_1", name = "Dead Reckoning", layout = "jovian_observatory" },
	},
	longitude = {
		-- an unaffiliated freeport in unpoliced space
		{ id = "station:longitude_1", size = "minor", role = "trade", food = {use=8}, water = {use=4}, fullMarket = true, services = { "market", "hangar", "repair" }, spin = 0.03, primary = true, marketId = "market:longitude_1", name = "Longitude", layout = "jovian_freeport" },
	},
	station = {
		-- Debug instance only (Fields.station): no lanes, no market, nothing
		-- eaten or drunk, no work, so the economy never counts it. Not Venus's
		-- Hub Station (station:venus_1).
		{ id = "station:station_1", services = { "shipyard", "hangar" }, spin = 0.04, phase = -0.8, primary = true, name = "Test Hub", wheel = { 1400, 160 },
		  food = { use = 0 }, water = { use = 0 }, uses = { trade = false, mining = false, patrol = false } },
	},

}
-- IDs are "<home area>_<n>" slugs, assigned once. They never change when a
-- station is renamed, retuned or moved; markets reuse their station's slug.
W.defaults={marketId='market:general',waterUse=16,foodUse=32,foodReserveHours=4,
 -- drugs every crewed market station takes, per food crate it eats an hour
 -- (src/crisis.lua: stims and fentanyl at their crisis peak, moss at its
 -- steady rate). An entry's own use_* facility overrides; drugs = false
 -- opts it out. The cartel's own areas don't buy their product.
 drugUse={use_amphetamines=.02,use_fentanyl=.02,use_moss=.01},
 drugFreeAreas={milliways=true,shoals=true,antichthon=true,cordelia=true,spur=true,ark=true,backporch=true,station=true}}
-- The Heaven-Ladder is also Mars's logistics hub (hub=true): it took over from Zhuhai Logistics.
W.specials={heavenLadder={area='mars',id='station:mars_3',role='customs',size='major',name='Heaven-Ladder',marketId='market:mars_3',hub=true,food={use=96},facilities={ammo_solid={type='ammunition',name='Solid rounds line',recipes={'make_rounds_s','make_rounds_m'},capacity=24},ammo_airburst={type='ammunition',name='Airburst rounds line',recipes={'make_airburst_s','make_airburst_m'},capacity=24},ammo_shells={type='ammunition',name='Shell line',recipes={'make_shell_s','make_shell_m','make_shell_l'},capacity=24},ammo_shot={type='ammunition',name='Shot line',recipes={'make_shot_s','make_shot_m','make_shot_l'},capacity=24},ammo_patch={type='ammunition',name='Patch kit line',recipes={'make_patch_kit','make_nanite_paste'},capacity=24},guns_works={capacity=3},press_canisters={capacity=10000},roll_steel={capacity=480},shipworks={capacity=7},titanium_shipworks={capacity=3},titanium_refinery={capacity=34}},
 access={'station:mars_3','access:mars_3_2','access:mars_3_3','access:mars_3_4'}}}

-- Every rotating region declares its actual buoy placements here. Optional
-- radius overrides the track; phase/heading/spin use radians. prop selects an
-- F2 prop ID; scale changes its visual size. A region-wide buoyProp or
-- defaults.buoyProp can supply the prop for entries without one.
-- A numeric buoys count is also accepted for evenly spaced generated rings.
W.navigation={
 mercury={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 venus={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 earth={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 mars={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 belt={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 -- Providence keeps its own police (the commission's), and patrols need
 -- buoys; it has no planet, so they ring the hub inside the rock
 ring={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2, radius=7000},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi, radius=7000},
 }},
 jupiter={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+1*math.pi*2/3},
  {id='trade_buoy_c', phase=-.8+math.pi/2+2*math.pi*2/3},
 }, corridor='buoys', population={hauler=0}},
 saturn={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 uranus={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+1*math.pi*2/3},
  {id='trade_buoy_c', phase=-.8+math.pi/2+2*math.pi*2/3},
 }, corridor='buoys', population={hauler=0}},
 -- (Meridian Platform, its one station, floats in the cloud tops: traffic
 -- keeps to the buoys, as at Jupiter and Uranus)
 neptune={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+1*math.pi*2/3},
  {id='trade_buoy_c', phase=-.8+math.pi/2+2*math.pi*2/3},
 }, corridor='buoys'},
 luna={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 phobos={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+1*math.pi*2/4},
  {id='trade_buoy_c', phase=-.8+math.pi/2+2*math.pi*2/4},
  {id='trade_buoy_d', phase=-.8+math.pi/2+3*math.pi*2/4},
 }, corridor='buoys'},
 deimos={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+1*math.pi*2/4},
  {id='trade_buoy_c', phase=-.8+math.pi/2+2*math.pi*2/4},
  {id='trade_buoy_d', phase=-.8+math.pi/2+3*math.pi*2/4},
 }, corridor='buoys'},
 io={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 callisto={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 enceladus={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 pluto={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 europa={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 ganymede={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 titan={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 titania={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }},
 -- Tombstone's Spur: the salvage yard and the shipyard sit side by side
 spur={links={{'station:spur_1','station:spur_2'}}},
 -- Red Meridian keeps a single patrol: all it can afford.
 triton={buoys={
  {id='trade_buoy_a', phase=-.8+math.pi/2},
  {id='trade_buoy_b', phase=-.8+math.pi/2+math.pi},
 }, population={patrol=1}},
}

-- Billboards. Each ad is a small pixel picture in data/billboards/ (80 by
-- 40; edit it in any paint program, or drop in a new .png and name it
-- here), shown in a frame that is an ordinary F2 prop (data/wrecks/
-- billboard.lua). They're scenery: nothing hits them and nothing saves.
-- What shows says who holds the space: the Estates show no soda (they ban
-- it), Zhuhai only quota notices, the Diwan nothing.
--
-- W.ads: every ad, by the name of its picture. text is its copy, shown on
-- the hover card; powers are the faction ids (src/reputation.lua) whose
-- space runs it ('independent' for space nobody holds). Every billboard in a
-- power's space shows one of the ads that power runs, the same one at the
-- same spot each time. To add an ad: drop its .png in data/billboards/ and
-- add a line here. A power with no ads (the Diwan) has bare space.
--
-- In system space, one stands in the gap after every billboardEvery-th buoy
-- of each highway, halfway to the next, billboardSide px off the lane.
W.defaults.billboardEvery,W.defaults.billboardSide=2,0
W.ads={
 atelier={text="Angelmaschinenwerft. Made by hand, Venus.",powers={'estates','jove','providence'}},
 auction={text="Impound auction, daily. Bring a deposit. Yours may be in it.",powers={'jove'}},
 beauty={text="TIMELESS. Paris - Venus.",powers={'estates','providence'}},
 beltway={text="The Beltway. Tomorrow's war today. Free at every station.",powers={'ceres','jove','providence','independent','bowman'}},
 bison={text="The Ferrous Bison. It gets there.",powers={'estates','ceres','providence','independent'}},
 body_view={text="Milliways, Pluto. The body is included. Window tables are extra.",powers={'milliways','independent'}},
 bowman={text="Bowman's No. 14. It is our pleasure to serve you.",powers={'estates','ceres','jove','bowman','providence'}},
 bowman_bucket={text="Bowman's No. 6. The family bucket. Please thank the person who hands it to you.",powers={'bowman','ceres','providence','jove'}},
 bowman_checks={text="Bowman hydrogen. Checked twice, and then by someone else.",powers={'bowman','ceres','providence'}},
 bowman_family={text="We look after our own. Bowman Atmospherics, Uranus.",powers={'bowman','providence'}},
 bowman_homes={text="Company housing. A good home for the length of your contract.",powers={'bowman'}},
 bowman_shake={text="Bowman's No. 3. A milkshake. There is one flavour and it is a good one.",powers={'bowman','ceres','jove','providence'}},
 bowman_smile={text="Good conduct is noticed. Bowman Atmospherics.",powers={'bowman'}},
 casino={text="Everybody wins. Credit available at the door.",powers={'jove','providence'}},
 cellstock={text="Cell stock, by appointment. Supplier to every clone bay you have used.",powers={'estates','providence','jove'}},
 charterhouse={text="Charterhouse, Tombstone. Open market. Everything here has had an owner.",powers={'milliways','ceres','independent'}},
 coldstore={text="Cold storage, Triton. We can wait.",powers={'hexagon','independent'}},
 concern_both={text="Ceres Concern. We supplied the war. Ask about the repairs.",powers={'ceres','providence','independent'}},
 concern_drill={text="Concern drills. The rock has stopped complaining.",powers={'ceres','independent'}},
 concern_hiring={text="Ceres Concern is hiring. Start today, paid in due course.",powers={'ceres','providence','independent'}},
 concern_ice={text="Ceres ice. Older than you and cleaner than your station's.",powers={'ceres','jove','hexagon','providence','independent'}},
 coverage={text="Protection agreements. The terms are clear.",powers={'milliways','independent'}},
 credit={text="Credit in four minutes. You can always say no.",powers={'jove'}},
 debt={text="We buy debt. Yours may already be here.",powers={'hexagon','jove','providence'}},
 deckchair={text="Neptune. You'll have the deck to yourself.",powers={'hexagon'}},
 dice={text="Luck is free. Chips are not.",powers={'jove','providence'}},
 duck={text="Europa water park. The kids have already seen this sign.",powers={'jove','providence','bowman'}},
 estates_loop={text="The Estates loop. Earth, Venus, Mercury. Also Antichthon.",powers={'estates'}},
 fruit={text="Fruit. Grown in the Garden, Venus. Accept no fruit-style product.",powers={'estates','providence'}},
 garden={text="The Garden, Venus. Visits by introduction.",powers={'estates'}},
 gazette={text="The Inner Worlds Gazette. We heard.",powers={'estates'}},
 hexagon={text="We have some left.",powers={'hexagon','providence','independent'}},
 hotel={text="Rooms available. Neptune, every night of the year.",powers={'hexagon'}},
 insurance={text="Hull insurance. Read it before you need it.",powers={'jove','providence','independent'}},
 jupiter_fuel={text="Olympus fuel, Jupiter. You were stopping here anyway.",powers={'jove','independent'}},
 lastfuel={text="Last fuel for a long way. Longer than you think.",powers={'independent'}},
 ledger={text="The Jovian Ledger. Know what it's worth before they do.",powers={'jove','providence'}},
 liquor={text="State Reserve. The approved choice.",powers={'jove'}},
 loki={text="Loki Optics. Accurate to the invoice.",powers={'jove','ceres','hexagon','independent'}},
 longhorn={text="The MACK Longhorn. Room for everything you own and a bit you don't.",powers={'ceres','providence','independent','hexagon'}},
 lumen={text="Lumen Fabrication, Providence. Made here, by people from here.",powers={'providence','ceres'}},
 milliways={text="Milliways. Dinner with a view, Pluto.",powers={'milliways','independent'}},
 moss={text="Moss. For quiet evenings. Grown at Antichthon.",powers={'milliways'}},
 neutral={text="Neutral ground. All parties have approved this notice.",powers={'providence'}},
 noodles={text="Noodles. This is how they are. Providence, all hours.",powers={'providence'}},
 open_door={text="Milliways Freeport, Pluto. Open. Nobody at the door will ask.",powers={'milliways','independent'}},
 pluto_run={text="The Pluto run. There is one hull, so be early.",powers={'milliways','hexagon','bowman','independent'}},
 quota={text="Steel quota 104%. The Mandate thanks you for your contribution.",powers={'zhuhai'}},
 quota_frames={text="Frame quota 106%. The Mandate thanks the yards. The next quota is 112%.",powers={'zhuhai'}},
 quota_hand={text="The quota is in your hands. So is the shortfall.",powers={'zhuhai'}},
 quota_hulls={text="Hull quota 104%. Lifted by all of us at the Heaven-Ladder.",powers={'zhuhai'}},
 quota_night={text="Night shift quota 109%. The day shift has been informed.",powers={'zhuhai'}},
 quota_rest={text="Quota exceeded. Two days of rest are awarded. Attendance is recorded.",powers={'zhuhai'}},
 quota_shells={text="Shell quota 103%. Every one of them was somebody's shift.",powers={'zhuhai'}},
 quota_short={text="Ammunition quota 97%. Who benefits from the shortage? We ask the question.",powers={'zhuhai'}},
 quota_titanium={text="Titanium quota 101%. Phobos is smaller and history is larger.",powers={'zhuhai'}},
 redmeridian={text="Red Meridian. Laid by hand. Delivery is estimated.",powers={'hexagon','jove','providence'}},
 ring_loop={text="The Ring loop. Earth, Mars, Providence, and round again.",powers={'providence','estates'}},
 season={text="The Season. You would know if you were invited.",powers={'estates'}},
 -- (no soda in the Estates: they ban it)
 soda={text="Soda. It's only soda.",powers={'ceres','jove','bowman','hexagon','milliways','providence','independent'}},
 soda_cap={text="Soda. Sold wherever it's allowed.",powers={'milliways','jove','ceres','providence','independent'}},
 soda_glass={text="Soda. Cold. It doesn't claim to be anything else.",powers={'milliways','ceres','bowman','providence','independent'}},
 soda_pop={text="Soda. The same soda, in three colours.",powers={'milliways','jove','bowman','hexagon','independent'}},
 summit={text="Summit week. Berths are limited. Residents are thanked again.",powers={'providence'}},
 tag={text="Everything has a price. This billboard, for example. Ask.",powers={'jove','independent'}},
 timeless={text="TIMELESS. You look exactly as you did.",powers={'estates','providence'}},
 waterpark={text="Bring the kids! Europa. All major debts accepted.",powers={'jove'}},
 wrecks={text="Dead ships bought. No need to tidy up first.",powers={'independent','milliways','ceres'}},
}
-- Round the planets and moons, in orbit with the stations' current:
-- orbitAds.near of them on a ring nearAt px outside the station track, and
-- orbitAds.far on a ring farAt of the way from the station track out to the
-- map's edge (0.5 = halfway). Give an area its own orbitAds to change any
-- of these there (W.navigation.earth.orbitAds={near=4,far=10,farAt=0.7}),
-- phase (radians) turns its rings round to move them off a station.
W.defaults.orbitAds={near=6,far=8,nearAt=1500,farAt=0.5,phase=0}
-- Round every station, a scatter of ads that grows with how busy it is,
-- worked out from its entry in W.stations: its role (W.defaults.stationAds,
-- by role), +hub if it's a logistics hub, +perHome for each 1000 people
-- living there, +perRoute for each commuter or visitor route (weight) that
-- leads to it from elsewhere, all halved at a minor station, rounded down
-- and capped at max. They stand ring px from its middle, plus ringEach px
-- per ad past the first few, so a busy one gets a wider cloud. W.stationAds
-- sets one station's count by hand: W.stationAds['station:earth_1']=12, or 0
-- for none.
W.defaults.stationAds={residential=1.5,trade=2,customs=1.5,shipyard=1,industrial=0.5,research=0.5,mining=0.5,
 hub=3,perHome=0.6,perRoute=0.15,minor=0.5,max=12,ring=3800,ringEach=250}
W.stationAds={}
-- How many ads stand round a station (see above), by area: { [id]=n }.
function W.stationAdCounts()
 local d,entries,routesTo=W.defaults.stationAds,{},{}
 for area,list in pairs(W.stations) do
  for _,e in ipairs(list) do
   entries[e.id]={e=e,area=area}
   for _,r in ipairs(((e.residential or {}).routes) or {}) do routesTo[r.to]=(routesTo[r.to] or 0)+(r.weight or 1) end
  end
 end
 if W.specials.heavenLadder then local h=W.specials.heavenLadder;entries[h.id]={e=h,area=h.area} end
 local out={}
 for id,x in pairs(entries) do
  local e=x.e
  local n=(d[e.role] or 0)+(e.hub and d.hub or 0)+((e.residential or {}).population or 0)/1000*d.perHome+(routesTo[id] or 0)*d.perRoute
  if e.size~='major' then n=n*d.minor end
  n=W.stationAds[id] or math.min(d.max,math.floor(n))
  if n>0 then out[x.area]=out[x.area] or {};out[x.area][id]=n end
 end
 return out
end

-- Placement operations change this definition; WorldAuthoring applies/reloads it.
function W.find(id)
 for area,entries in pairs(W.stations) do
  for index,entry in ipairs(entries) do if entry.id==id then return entry,area,index end end
 end
 for _,entry in pairs(W.specials) do if entry.id==id then return entry,entry.area end end
end
function W.addStation(area,definition)
 assert(require('src.fields')[area],'unknown region '..tostring(area))
 local entry=require('src.persistence').copy(definition)
 if not entry.id then
  repeat entry.id=('station:%08x%08x'):format(love.math.random(0,2147483646),love.math.random(0,2147483646)) until not W.find(entry.id)
 end
 assert(not W.find(entry.id),'station id already exists: '..entry.id)
 assert(type(entry.name)=='string','station needs a name')
 if entry.spin==nil then entry.spin=.04 end
 if not entry.position and not entry.motion and not entry.phase then
  local phases={}
  for _,existing in ipairs(W.stations[area] or {}) do
   phases[#phases+1]=(existing.phase or 0)%(math.pi*2)
  end
  table.sort(phases);local gap,phase=-1,0
  for i,value in ipairs(phases) do
   local nextValue=phases[i%#phases+1]+(i==#phases and math.pi*2 or 0)
   if nextValue-value>gap then gap,phase=nextValue-value,(nextValue+value)/2 end
  end
  entry.phase=phase
 end
 W.stations[area]=W.stations[area] or {}
 table.insert(W.stations[area],entry)
 return entry.id
end
function W.moveStation(id,area,position)
 local entry,oldArea,index=W.find(id);assert(entry,'unknown station '..tostring(id))
 assert(index,'special station placement belongs to its construction adapter')
 assert(require('src.fields')[area],'unknown region '..tostring(area))
 table.remove(W.stations[oldArea],index)
 W.stations[area]=W.stations[area] or {};table.insert(W.stations[area],entry)
 if position then entry.position=require('src.persistence').copy(position);entry.motion=nil;entry.phase=nil;entry.radius=nil end
 return id
end
function W.removeStation(id)
 local entry,area,index=W.find(id);assert(entry,'unknown station '..tostring(id))
 if index then table.remove(W.stations[area],index) else entry.enabled=false end
 return entry
end
function W.setStationEnabled(id,enabled)
 local entry=assert(W.find(id),'unknown station '..tostring(id));entry.enabled=not not enabled
end
function W.export()
 return 'return '..require('src.save').encode({stations=W.stations,navigation=W.navigation,specials=W.specials,defaults=W.defaults})
end
function W.signature()
 local h=0;local compiled={}
 local Fields=require('src.fields')
 for _,area in ipairs(Fields.list) do compiled[area]={locations=Fields[area].locations,links=Fields[area].travelLinks} end
 local text=W.export()..require('src.save').encode(compiled)
 for i=1,#text do h=(h*31+text:byte(i))%2147483647 end
 return h
end

-- Build corridor connections by bearing; surface/cloud destinations are spurs.
function W.connect(f)
 local byId={};for _,p in ipairs(f.locations) do byId[p.id]=p end
 local config=f.navigation or {}
 local corridor={}
 local orbiting=false
 for _,id in ipairs(f.stationIds) do if byId[id].motion.type=='orbit' then orbiting=true end end
 local buoyOnly=config.corridor=='buoys' or (not config.corridor and not orbiting)
 for _,id in ipairs(f.buoyIds) do corridor[#corridor+1]=id end
 if not buoyOnly then
  for _,id in ipairs(f.stationIds) do
   if byId[id].motion.type=='orbit' then corridor[#corridor+1]=id end
  end
 end
 table.sort(corridor,function(a,b)
  local aa,bb=byId[a].motion.phase or 0,byId[b].motion.phase or 0
  return aa==bb and a<b or aa<bb
 end)
 -- Start the local circuit at its explicitly designated primary port.
 local start=1
 for i,id in ipairs(corridor) do if byId[id].primary then start=i;break end end
 local ordered={};for i=1,#corridor do ordered[i]=corridor[(start+i-2)%#corridor+1] end
 corridor=ordered
 f.buoyCorridor=buoyOnly
 f.buoyCircuit={}
 for _,id in ipairs(corridor) do if byId[id].kind=='buoy' then f.buoyCircuit[#f.buoyCircuit+1]=id end end
-- Raid legs are worked out from where the buoys are now (security.lua).
 f.travelLinks={};local seen={}
 local function link(a,b)
  if not a or not b or a==b then return end
  assert(byId[a] and byId[b],'unknown world connection '..tostring(a)..' -> '..tostring(b))
  local key=a<b and a..'|'..b or b..'|'..a
  if not seen[key] then seen[key]=true;f.travelLinks[#f.travelLinks+1]={a,b} end
 end
-- Ordinary nodes need no authored links: NPCs fly straight between them,
 -- round the planet (travelgraph.lua, G.neighbours). Only gates, drivers,
 -- ladders and authored extras are linked here.
 local onCorridor={};for _,id in ipairs(corridor) do onCorridor[id]=true end
 local attachments=#corridor>0 and corridor or f.holdingId and {f.holdingId} or f.stationIds
 -- With three or more buoys, something off the ring joins only the two
 -- buoys either side of it; a link to a far buoy would cut across the planet.
 local function bearing(node)
  local m=byId[node].motion
  if m.type=='fixed' then return math.atan2(m.y or 0,m.x or 0) end
  return m.type=='cloud' and m.a or m.phase or 0
 end
 local function nearBuoys(id)
  if #f.buoyIds<3 then return f.buoyIds end
  local a=bearing(id);local list={}
  for _,b in ipairs(f.buoyIds) do
   local d=math.abs((bearing(b)-a+math.pi)%(2*math.pi)-math.pi);list[#list+1]={b,d}
  end
  table.sort(list,function(x,y) return x[2]==y[2] and x[1]<y[1] or x[2]<y[2] end)
  return {list[1][1],list[2][1]}
 end
 for _,id in ipairs(f.drillIds) do link(byId[id].motion.home,id) end
 for _,driver in ipairs(f.driverIds or {}) do
  for _,id in ipairs(buoyOnly and #f.buoyIds>0 and nearBuoys(driver) or {f.tradeHome or f.holdingId}) do link(driver,id) end
  -- and straight to the planet's logistics hub: trunk freight lands there,
  -- and routing it all past the primary port jammed traffic at that one station
  for _,id in ipairs(f.stationIds) do if byId[id].hub then link(driver,id) end end
 end
 local anchors={}
 for _,id in ipairs(f.ladderIds or {}) do anchors[#anchors+1]=id end
 do
  for k,id in ipairs(anchors) do
   -- each anchor is its own way in from the buoys; anchors are not linked
   -- to each other (that ring ran straight through the ladder's cables)
   for _,to in ipairs(f.buoyIds) do link(id,to) end
   -- and straight to the region's other stations and its mass driver, so
   -- traffic leaves an anchor outward instead of skirting the ladder
   for _,to in ipairs(f.stationIds) do if not byId[to].accessOf and to~=(f.ladderIds and f.ladderIds[1]) and to~=id then link(id,to) end end
   for _,driver in ipairs(f.driverIds or {}) do link(id,driver) end
  end
 end
 for _,p in ipairs(f.locations) do
  if p.kind=='moon_gate' then for _,id in ipairs(buoyOnly and #f.buoyIds>0 and nearBuoys(p.id) or attachments) do link(p.id,id) end end
 end
 for _,pair in ipairs(config.links or {}) do link(pair[1],pair[2]) end
 -- traders start docked at home and take work from the board
 local home=f.tradeHome or f.stationIds[1]
 f.traderRoute=home and {home,home} or {}
 f.navigationVersion=(f.navigationVersion or 0)+1
end
-- Every station drinks water like it eats food: defaults.waterUse tanks a
-- game hour, or the entry's own water = { use = n } (0 for none).
local function drinks(entry)
 local use=(entry.water or {}).use or W.defaults.waterUse
 if use>0 then entry.facilities=entry.facilities or {};entry.facilities.water=entry.facilities.water or {capacity=-use} end
end
-- Every crewed market station takes the cartel's drugs (defaults.drugUse).
local function takesDrugs(entry,area)
 if entry.drugs==false or W.defaults.drugFreeAreas[area or entry.area] then return end
 local market=false
 for _,s in ipairs(entry.services or {}) do if s=='market' then market=true end end
 if not market then return end
 local food=(entry.food or {}).use or W.defaults.foodUse
 entry.facilities=entry.facilities or {}
 for id,per in pairs(W.defaults.drugUse) do
  if not entry.facilities[id] and food*per>0 then entry.facilities[id]={capacity=-food*per} end
 end
end
-- Each manufacturer's assembly hall sits at its yard (data/manufacturers.lua).
local function installYards()
 for _,m in ipairs(require('data.manufacturers')) do
  local entry=W.find(m.yard) or error('data/manufacturers.lua: no yard station '..tostring(m.yard))
  entry.facilities=entry.facilities or {}
  entry.facilities[m.id..'_assembly']={capacity=m.capacity}
 end
end
function W.applyDefaults()
 installYards()
 for area,entries in pairs(W.stations) do for _,entry in ipairs(entries) do drinks(entry);takesDrugs(entry,area) end end
 for _,entry in pairs(W.specials) do if entry.id then drinks(entry);takesDrugs(entry) end end
end
W.applyDefaults()
return W
