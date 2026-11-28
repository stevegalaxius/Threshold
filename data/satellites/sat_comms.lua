-- Communications satellite (data/satellites/sat_comms.lua): the faction
-- comms satellite by a held system's trade buoy (kind "comms"), half the
-- size of sat_fob (the forward base).
-- Edit in the Shipyard (F2). Panel strips are sensors; the truss is drawn only.
satellite {
	id = "sat_comms", name = "Communications satellite",
	armor = 150, mass = 800,
	parts = {
		{ name = "bus", shape = { -21, -21, 21, -21, 21, 21, -21, 21 }, color = { 0.29, 0.3, 0.33 }, core = true },
		{ name = "equipment", shape = { -16.5, -16.5, -1.5, -16.5, -1.5, -1.5, -16.5, -1.5 }, color = { 0.36, 0.37, 0.41 }, layer = "detail", collide = false },
		{ name = "equipment", shape = { 1.5, 1.5, 16.5, 1.5, 16.5, 16.5, 1.5, 16.5 }, color = { 0.36, 0.37, 0.41 }, layer = "detail", collide = false },
		{ name = "owner stripe", shape = { -21, 13.5, 21, 13.5, 21, 21, -21, 21 }, color = { 0.75, 0.59, 0.24 }, layer = "detail", collide = false },
		-- large dish antenna (the defining feature)
		{ name = "dish mast", shape = { -0.75, -54, 0.75, -54, 0.75, -27, -0.75, -27 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "dish", shape = { -21, -66, 21, -66, 15, -57, -15, -57 }, color = { 0.8, 0.82, 0.85 }, layer = "detail", collide = false, lights = { { color = { 1, 0.2, 0.2 }, kind = "strobe", phase = 0, rate = 1, size = 4, x = 0, y = -66 } } },
		{ name = "feed horn", shape = { -2, -60, 2, -60, 2, -54, -2, -54 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		-- smaller secondary dish
		{ name = "dish mast 2", shape = { 0.75, -36, -0.75, -36, -0.75, -21, 0.75, -21 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "dish 2", shape = { -10.5, -42, 10.5, -42, 7, -37.5, -7, -37.5 }, color = { 0.72, 0.74, 0.77 }, layer = "detail", collide = false },
		{ name = "truss", shape = { -42, -4.5, 42, -4.5, 42, -2.25, -42, -2.25 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "truss", shape = { -42, 2.25, 42, 2.25, 42, 4.5, -42, 4.5 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "truss", shape = { -42, -2.25, -39.75, -2.25, -39.75, 2.25, -42, 2.25 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "truss", shape = { 39.75, -2.25, 42, -2.25, 42, 2.25, 39.75, 2.25 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "spar", shape = { -162, -1.125, -42, -1.125, -42, 1.125, -162, 1.125 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "spar", shape = { 42, -1.125, 162, -1.125, 162, 1.125, 42, 1.125 }, color = { 0.67, 0.69, 0.74 }, layer = "detail", collide = false },
		{ name = "panel", shape = { -162, -67.5, -135.375, -67.5, -135.375, -3, -162, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -162, 3, -135.375, 3, -135.375, 67.5, -162, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -130.875, -67.5, -104.25, -67.5, -104.25, -3, -130.875, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -130.875, 3, -104.25, 3, -104.25, 67.5, -130.875, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -99.75, -67.5, -73.125, -67.5, -73.125, -3, -99.75, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -99.75, 3, -73.125, 3, -73.125, 67.5, -99.75, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -68.625, -67.5, -42, -67.5, -42, -3, -68.625, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { -68.625, 3, -42, 3, -42, 67.5, -68.625, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 42, -67.5, 68.625, -67.5, 68.625, -3, 42, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 42, 3, 68.625, 3, 68.625, 67.5, 42, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 73.125, -67.5, 99.75, -67.5, 99.75, -3, 73.125, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 73.125, 3, 99.75, 3, 99.75, 67.5, 73.125, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 104.25, -67.5, 130.875, -67.5, 130.875, -3, 104.25, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 104.25, 3, 130.875, 3, 130.875, 67.5, 104.25, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 135.375, -67.5, 162, -67.5, 162, -3, 135.375, -3 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
		{ name = "panel", shape = { 135.375, 3, 162, 3, 162, 67.5, 135.375, 67.5 }, color = { 0.09, 0.14, 0.29 }, sensor = true, mass = 0.2 },
	},
}
