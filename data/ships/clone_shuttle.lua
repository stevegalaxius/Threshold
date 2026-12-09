-- The shuttle a clone bay hands you when you wake with no ship parked at
-- that station (Game:respawn). Not built or sold by any maker: it's
-- station issue, slow and fragile, enough to fly out and fetch your wreck.
hull {
	id = "clone_shuttle", name = "Clone Shuttle",
	armor = 80,
	bonuses = {},
	class = "Shuttle",
	drag = 0.2,
	hold = 16,
	loadout = { "gun_s_base", "flit_engine", "ember_reactor", "nav_computer" },
	maker = "Station issue",
	frame = "steel",
	turnSpeed = 180,
	spoolTime = 0.15,
	description = "A bare station shuttle issued to freshly revived clones. One engine, one small gun and a little hold.",
	mass = 60,
	mount = "fixed",
	paints = { "Champagne", "Signal" },
	price = 4000,
	retroThrust = 300,
	sideThrust = 360,
	turn = 600,
	turnResponse = 0.25,
	slots = {
		{ family = "hardpoint", size = "S", x = 22, y = 0 },
		{ family = "engine", size = "S", x = -24, y = 0 },
		{ family = "reactor", size = "S" },
		{ family = "utility", size = "any" },
	},
	parts = {
		{ name = "body", shape = { -22, -10, 14, -10, 26, -4, 26, 4, 14, 10, -22, 10 }, paint = "primary", lights = {
			{ h = 1.5, kind = "window", w = 2, x = 20, y = -3 },
			{ h = 1.5, kind = "window", w = 2, x = 20, y = 3 },
			{ kind = "nav", x = -18, y = -9 },
			{ kind = "nav", x = -18, y = 9 },
		} },
		{ name = "nozzle", shape = { -28, -6, -22, -6, -22, 6, -28, 6 } },
	},
}
