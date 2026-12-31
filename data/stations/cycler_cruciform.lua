-- The cycler hull (data/cyclers.lua layout): the Cruciform Fleet Pavilion
-- with its piers run out a third berth pair further, 24 berths in all, for
-- the busiest loops (docs/world/cyclers.md, sizing).
station {
	id = "cycler_cruciform", name = "Cruciform Cycler",
	role = "shipyard",
	color = { 0.72, 0.70, 0.66 },
	turrets = {
		{ module = "gun_m_base", turn = 120, x = -2006, y = -158 },
		{ module = "gun_m_base", turn = 120, x = 2006, y = 158 },
		{ module = "gun_m_base", turn = 120, x = -158, y = 2006 },
		{ module = "gun_m_base", turn = 120, x = 158, y = -2006 },
		{ module = "gun_m_base", turn = 120, x = 116, y = 273 },
	},
	services = { "market", "shipyard", "hangar", "repair" },
	rotors = {
		center_beacon = { over = true, spin = 0.8, x = 0, y = 0 },
	},
	berths = {
		-- North Pier Berths (facing East / 0 and West / 180)
		{ heading = 180, size = 200, x = -280, y = -1200 },
		{ heading = 0,   size = 200, x = 280,  y = -1200 },
		{ heading = 180, size = 200, x = -280, y = -1650 },
		{ heading = 0,   size = 200, x = 280,  y = -1650 },
		{ heading = 180, size = 200, x = -280, y = -750 },
		{ heading = 0,   size = 200, x = 280,  y = -750 },
		-- South Pier Berths
		{ heading = 180, size = 200, x = -280, y = 750 },
		{ heading = 0,   size = 200, x = 280,  y = 750 },
		{ heading = 180, size = 200, x = -280, y = 1200 },
		{ heading = 0,   size = 200, x = 280,  y = 1200 },
		{ heading = 180, size = 200, x = -280, y = 1650 },
		{ heading = 0,   size = 200, x = 280,  y = 1650 },
		-- West Pier Berths (facing North / 270 and South / 90)
		{ heading = 270, size = 200, x = -1200, y = -280 },
		{ heading = 90,  size = 200, x = -1200, y = 280 },
		{ heading = 270, size = 200, x = -750,  y = -280 },
		{ heading = 90,  size = 200, x = -750,  y = 280 },
		{ heading = 270, size = 200, x = -1650, y = -280 },
		{ heading = 90,  size = 200, x = -1650, y = 280 },
		-- East Pier Berths
		{ heading = 270, size = 200, x = 750,  y = -280 },
		{ heading = 90,  size = 200, x = 750,  y = 280 },
		{ heading = 270, size = 200, x = 1200, y = -280 },
		{ heading = 90,  size = 200, x = 1200, y = 280 },
		{ heading = 270, size = 200, x = 1650, y = -280 },
		{ heading = 90,  size = 200, x = 1650, y = 280 },
	},
	parts = {
		-- Central Octagonal Atrium Pavilion
		{ name = "central atrium", shape = { -300, -120, -120, -300, 120, -300, 300, -120, 300, 120, 120, 300, -120, 300, -300, 120 }, shade = 1.1, tint = { 0.04, 0.02, -0.02 }, lights = {
			{ color = { 1, 0.95, 0.85 }, kind = "window", size = 8, x = -180, y = -180 },
			{ color = { 1, 0.95, 0.85 }, kind = "window", size = 8, x = 180, y = -180 },
			{ color = { 1, 0.95, 0.85 }, kind = "window", size = 8, x = 180, y = 180 },
			{ color = { 1, 0.95, 0.85 }, kind = "window", size = 8, x = -180, y = 180 },
		} },

		-- North Promenade Pier
		{ name = "north pier", shape = { -70, -1950, 70, -1950, 70, -300, -70, -300 }, shade = 0.85 },
		{ name = "north pier head", shape = { -160, -2030, 160, -2030, 160, -1950, -160, -1950 }, shade = 1.15, lights = {
			{ color = { 1, 0.75, 0.3 }, kind = "strobe", rate = 1.0, size = 10, x = 0, y = -2020 },
		} },

		-- South Promenade Pier
		{ name = "south pier", shape = { -70, 300, 70, 300, 70, 1950, -70, 1950 }, shade = 0.85 },
		{ name = "south pier head", shape = { -160, 1950, 160, 1950, 160, 2030, -160, 2030 }, shade = 1.15, lights = {
			{ color = { 1, 0.75, 0.3 }, kind = "strobe", rate = 1.0, size = 10, x = 0, y = 2020 },
		} },

		-- West Promenade Pier
		{ name = "west pier", shape = { -1950, -70, -300, -70, -300, 70, -1950, 70 }, shade = 0.85 },
		{ name = "west pier head", shape = { -2030, -160, -1950, -160, -1950, 160, -2030, 160 }, shade = 1.15, lights = {
			{ color = { 1, 0.75, 0.3 }, kind = "strobe", rate = 1.0, size = 10, x = -2020, y = 0 },
		} },

		-- East Promenade Pier
		{ name = "east pier", shape = { 300, -70, 1950, -70, 1950, 70, 300, 70 }, shade = 0.85 },
		{ name = "east pier head", shape = { 1950, -160, 2030, -160, 2030, 160, 1950, 160 }, shade = 1.15, lights = {
			{ color = { 1, 0.75, 0.3 }, kind = "strobe", rate = 1.0, size = 10, x = 2020, y = 0 },
		} },

		-- Central Rotating Radar / Beacon Array
		{ name = "central beacon hub", shape = { -45, -45, 45, -45, 45, 45, -45, 45 }, shade = 1.25, rotor = "center_beacon", lights = {
			{ color = { 0.4, 0.85, 1.0 }, kind = "strobe", rate = 2.0, size = 10, x = -40, y = 0 },
			{ color = { 0.4, 0.85, 1.0 }, kind = "strobe", rate = 2.0, size = 10, x = 40, y = 0 },
		} },

		-- Delivery Dock, on the atrium's south-east face between the south
		-- and east piers, so the way in is clear of both (it used to sit at
		-- the foot of the south pier, which ran straight across its mouth)
		{ name = "delivery dock", shape = { 295, 125, 125, 295, 238, 408, 408, 238 }, shade = 0.7, lights = {
			{ color = { 1, 0.35, 0.3 }, kind = "strobe", rate = 0.7, size = 6, x = 240, y = 396 },
			{ color = { 1, 0.35, 0.3 }, kind = "strobe", rate = 0.7, size = 6, x = 396, y = 240 },
		}, dock = true, dockHeading = 45 },
	},
}