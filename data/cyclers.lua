--[[
	Cycler loops (src/cyclers.lua, docs/world/cyclers.md).

	A cycler is a huge station on a permanent loop between planets. It goes
	round its loop one way forever, calling at every stop in turn: a pass
	through the planet's system space, then a ride to the next stop.

	cyclerLoop {
	  id, name
	  owner    the faction that runs it (Rep.FACTIONS)
	  stops    planet ids (Fields.orbits) in the order the loop calls at them
	  cadence  seconds between departures from any one stop; every stop
	           sees a departure this often, so it also sets how many hulls
	           the loop needs
	  layout   the hull's station design (data/stations/cycler_*.lua, one per
	           owner; default cycler_cruciform, 24 berths). A list is
	           shared out among the loop's hulls in turn
	  berths   ships a hull carries on any one leg, riding through or just
	           boarded (default 12). Sized from love . --probe cyclers
	           (berth demand with no cap): about the busiest 1 in 100 legs,
	           so a ship is rarely turned away to wait a whole cadence
	}

	The loops are a working draft (see the cycler map in the design plan),
	to be tuned once cyclers run.
]]

-- The Estates' home loop, out to the cartel's farm on the far side of the Sun.
cyclerLoop { id = "estates", name = "Estates loop", owner = "estates", layout = { "cycler_estates_orrery", "cycler_estates" },
	stops = { "earth", "venus", "mercury", "antichthon" }, cadence = 480, berths = 20 }

-- The two powers that built Ring Station, and their port.
cyclerLoop { id = "ring", name = "Ring loop", owner = "providence", layout = { "cycler_providence_wedge", "cycler_providence" },
	stops = { "earth", "mars", "ring" }, cadence = 360, berths = 20 }

-- Bowman's charter route to its customers.
cyclerLoop { id = "corporate", name = "Bowman charter", owner = "bowman", layout = { "cycler_bowman_sphere", "cycler_bowman" },
	stops = { "earth", "ring", "uranus" }, cadence = 600 }

-- Belt nitrates and Jovian goods into Mars's industry.
cyclerLoop { id = "works", name = "Zhuhai works loop", owner = "zhuhai", layout = { "cycler_zhuhai_yard", "cycler_zhuhai" },
	stops = { "mars", "belt", "shoals", "jupiter" }, cadence = 480, berths = 24 }

-- The clearing house to the factories and the port.
cyclerLoop { id = "jovian", name = "Jovian loop", owner = "jove", layout = "cycler_jove",
	stops = { "jupiter", "mars", "ring" }, cadence = 480, berths = 24 }

-- Estates technology out, Saturn's chemistry back in.
cyclerLoop { id = "venus_saturn", name = "Garden run", owner = "diwan", layout = { "cycler_diwan_crescent", "cycler_diwan" },
	stops = { "venus", "saturn", "ring" }, cadence = 600, berths = 16 }

-- Triton's bonded cargo to and from the inner port.
cyclerLoop { id = "saturn_neptune", name = "Trust run", owner = "diwan", layout = { "cycler_diwan_crescent", "cycler_diwan" },
	stops = { "saturn", "neptune", "ring" }, cadence = 600 }

-- The clearing house to the outer system.
cyclerLoop { id = "jupiter_uranus", name = "Accord outer run", owner = "jove", layout = { "cycler_jove_fork", "cycler_jove" },
	stops = { "jupiter", "neptune", "uranus" }, cadence = 600 }

-- Pluto's only service: one hull, run by the cartel.
cyclerLoop { id = "outer", name = "Pluto run", owner = "milliways", layout = "cycler_brand_pack",
	stops = { "uranus", "pluto", "neptune" }, cadence = 1200, hulls = 1, berths = 6 }
