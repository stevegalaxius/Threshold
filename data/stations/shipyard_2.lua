-- Made in the Shipyard (F2).
station {
	id = "shipyard_2", name = "Industrial Shipard",
	-- (the two inner berths beside the yard block have no room for the
	-- longest hulls to turn in: maxLength keeps them off)
	berths = {
		{ heading = 270, size = 200, x = -100, y = -868 },
		{ heading = 270, size = 200, x = 350, y = -868 },
		{ heading = 270, size = 200, x = 800, y = -868 },
		{ heading = 270, size = 200, x = 1250, y = -868 },
		{ heading = 90, size = 200, x = -100, y = -312, maxLength = 320 },
		{ heading = 90, size = 200, x = 350, y = -312 },
		{ heading = 90, size = 200, x = 800, y = -312 },
		{ heading = 90, size = 200, x = 1250, y = -312 },
		{ heading = 270, size = 200, x = -100, y = 312, maxLength = 320 },
		{ heading = 270, size = 200, x = 350, y = 312 },
		{ heading = 270, size = 200, x = 800, y = 312 },
		{ heading = 270, size = 200, x = 1250, y = 312 },
		{ heading = 90, size = 200, x = -100, y = 868 },
		{ heading = 90, size = 200, x = 350, y = 868 },
		{ heading = 90, size = 200, x = 800, y = 868 },
		{ heading = 90, size = 200, x = 1250, y = 868 },
	},
	color = { 0.55, 0.52, 0.48 },
	role = "shipyard",
	rotors = {
		beacon = { over = true, spin = 1.6, x = -600, y = -750 },
		crane_n = { over = true, spin = 0.1, x = 300, y = -590 },
		crane_s = { over = true, spin = -0.1, x = 300, y = 590 },
	},
	services = { "market", "shipyard", "hangar", "repair" },
	parts = {
		{ name = "delivery dock", shape = { -806, -120, -606, -120, -606, 120, -806, 120 }, lights = {
			{ color = { 1, 0.35, 0.3 }, kind = "strobe", rate = 0.8, size = 6, x = -796, y = -110 },
			{ color = { 1, 0.35, 0.3 }, kind = "strobe", rate = 0.8, size = 6, x = -796, y = 110 },
		}, dock = true, dockHeading = 180 },
		{ name = "aft core", shape = { -750, -450, -400, -450, -400, 450, -750, 450 }, shade = 0.85 },
		{ name = "aft core detail", shape = { -720, -420, -430, -420, -430, 420, -720, 420 }, shade = 1.1, layer = "detail", collide = false },
		{ name = "central bridge", shape = { -650, -180, -320, -180, -320, 180, -650, 180 }, shade = 1.25, tint = { 0.05, 0.02, -0.02 }, lights = {
			{ h = 12, kind = "window", w = 8, x = -608, y = -144 },
			{ h = 12, kind = "window", w = 8, x = -608, y = -72 },
			{ h = 12, kind = "window", w = 8, x = -608, y = 0 },
			{ h = 12, kind = "window", w = 8, x = -608, y = 72 },
			{ h = 12, kind = "window", w = 8, x = -608, y = 144 },
			{ h = 12, kind = "window", w = 8, x = -352, y = -152 },
			{ h = 12, kind = "window", w = 8, x = -352, y = -78 },
			{ h = 12, kind = "window", w = 8, x = -352, y = -4 },
			{ h = 12, kind = "window", w = 8, x = -352, y = 70 },
			{ h = 12, kind = "window", w = 8, x = -352, y = 144 },
		} },
		{ name = "north arm", shape = { -400, -640, 1500, -640, 1500, -540, -400, -540 }, shade = 0.75 },
		{ name = "north stripe", shape = { -380, -600, 1480, -600, 1480, -580, -380, -580 }, shade = 1.2, layer = "detail", collide = false },
		{ name = "north tip gantry", shape = { 1500, -670, 1560, -670, 1560, -510, 1500, -510 }, shade = 1.1, lights = {
			{ color = { 1, 0.4, 0.3 }, kind = "strobe", rate = 1, size = 8, x = 1550, y = -660 },
			{ color = { 1, 0.4, 0.3 }, kind = "strobe", rate = 1, size = 8, x = 1550, y = -520 },
		} },
		{ name = "south arm", shape = { -400, 540, 1500, 540, 1500, 640, -400, 640 }, shade = 0.75 },
		{ name = "south stripe", shape = { -380, 580, 1480, 580, 1480, 600, -380, 600 }, shade = 1.2, layer = "detail", collide = false },
		{ name = "south tip gantry", shape = { 1500, 510, 1560, 510, 1560, 670, 1500, 670 }, shade = 1.1, lights = {
			{ color = { 1, 0.4, 0.3 }, kind = "strobe", rate = 1, size = 8, x = 1550, y = 520 },
			{ color = { 1, 0.4, 0.3 }, kind = "strobe", rate = 1, size = 8, x = 1550, y = 660 },
		} },
		{ name = "crane mast n", shape = { 280, -605, 320, -605, 320, -575, 280, -575 } },
		{ name = "crane jib n", shape = { 230, -600, 580, -600, 580, -580, 230, -580 }, shade = 0.95, lights = {
			{ color = { 1, 0.8, 0.2 }, kind = "strobe", rate = 0.6, size = 6, x = 575, y = -590 },
		}, rotor = "crane_n" },
		{ name = "crane mast s", shape = { 280, 575, 320, 575, 320, 605, 280, 605 } },
		{ name = "crane jib s", shape = { 230, 580, 580, 580, 580, 600, 230, 600 }, shade = 0.95, lights = {
			{ color = { 1, 0.8, 0.2 }, kind = "strobe", rate = 0.6, size = 6, x = 575, y = 590 },
		}, rotor = "crane_s" },
		{ name = "beacon mast", shape = { -615, -740, -585, -740, -585, -450, -615, -450 }, shade = 0.9 },
		{ name = "beacon rotor", shape = { -670, -760, -530, -760, -530, -740, -670, -740 }, shade = 1.3, lights = {
			{ color = { 1, 0.7, 0.2 }, kind = "strobe", rate = 2, size = 12, x = -660, y = -750 },
			{ color = { 1, 0.7, 0.2 }, kind = "strobe", rate = 2, size = 12, x = -540, y = -750 },
		}, rotor = "beacon" },
		{ name = "part 17", shape = { -720, -720, -400, -720, -400, -448, -720, -448 } },
		{ name = "part 18", shape = { -704, 448, -400, 448, -400, 768, -704, 768 } },
	},
}
