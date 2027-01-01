--[[
	What there is to hear round you besides engines and guns: the layers of a
	station's hum and of open space (src/sound/around.lua puts them together).

	  layers   steady sounds (src/sound/voices.lua, textures.lua) and how loud
	  events   things heard now and then: { id, every = { least, most } seconds
	           apart, scale = { from, to }, gain, far = 0..1 how far off }
	           id is a recipe (data/sounds.lua), or "talk": someone on the
	           station's speakers, too far down the corridor to follow

	stations[role] is by what a station is for (its role in
	src/world_layout.lua); people[place] is added to it, by whose sound the
	place has (data/music.lua), at any of theirs. space[planet] is by system;
	`open` is for a system that isn't here.
]]
return {
stations = {
	-- where people live: a crowd through the walls, fans, doors
	residential = { layers = { crowd = 0.5, hall = 0.3, racks = 0.14 }, events = {
		{ "amb_door", every = { 14, 34 }, scale = { 0.8, 1.2 }, gain = 0.3, far = 0.5 },
		{ "talk", every = { 24, 60 }, gain = 0.34, far = 0.6 } } },
	-- a port: loads set down, hoists, the speakers always on
	trade = { layers = { crowd = 0.26, motor = 0.34, hall = 0.34 }, events = {
		{ "amb_load", every = { 7, 20 }, scale = { 0.8, 2 }, gain = 0.4, far = 0.5 },
		{ "amb_hoist", every = { 16, 38 }, scale = { 0.9, 1.5 }, gain = 0.3, far = 0.45 },
		{ "talk", every = { 18, 44 }, gain = 0.38, far = 0.55 } } },
	customs = { layers = { crowd = 0.16, motor = 0.24, racks = 0.2, hall = 0.3 }, events = {
		{ "amb_door", every = { 10, 26 }, scale = { 0.8, 1.3 }, gain = 0.34, far = 0.45 },
		{ "talk", every = { 14, 36 }, gain = 0.38, far = 0.5 } } },
	-- a factory floor below you
	industrial = { layers = { motor = 0.45, vents = 0.26, hall = 0.2 }, events = {
		{ "amb_press", every = { 5, 9 }, scale = { 1, 1.5 }, gain = 0.5, far = 0.5 },
		{ "amb_air", every = { 11, 28 }, scale = { 0.8, 1.4 }, gain = 0.3, far = 0.5 } } },
	-- a yard: tools, hoists, plate
	shipyard = { layers = { motor = 0.36, hall = 0.42, strain = 0.3 }, events = {
		{ "amb_wrench", every = { 8, 22 }, scale = { 0.9, 1.3 }, gain = 0.32, far = 0.5 },
		{ "amb_hoist", every = { 13, 30 }, scale = { 1, 1.9 }, gain = 0.36, far = 0.45 },
		{ "amb_load", every = { 12, 34 }, scale = { 1.5, 2.6 }, gain = 0.42, far = 0.55 } } },
	mining = { layers = { motor = 0.4, strain = 0.34, vents = 0.16 }, events = {
		{ "amb_press", every = { 9, 20 }, scale = { 1.4, 2.2 }, gain = 0.46, far = 0.6 },
		{ "hit_rock", every = { 9, 24 }, scale = { 1.2, 2.4 }, gain = 0.3, far = 0.55 } } },
	-- racks of machines and nobody talking
	research = { layers = { racks = 0.5, hall = 0.4 }, events = {
		{ "amb_door", every = { 26, 60 }, scale = { 0.6, 0.9 }, gain = 0.24, far = 0.45 },
		{ "amb_air", every = { 24, 55 }, scale = { 0.6, 0.9 }, gain = 0.2, far = 0.45 } } },
	patrol = { layers = { racks = 0.3, motor = 0.3, hall = 0.28 }, events = {
		{ "amb_bolts", every = { 15, 36 }, scale = { 1, 1.5 }, gain = 0.36, far = 0.45 },
		{ "talk", every = { 16, 40 }, gain = 0.36, far = 0.5 } } },
	-- old metal being taken apart
	salvage = { layers = { strain = 0.6, hall = 0.34, vents = 0.14 }, events = {
		{ "amb_load", every = { 8, 24 }, scale = { 1.2, 2.8 }, gain = 0.42, far = 0.5 },
		{ "amb_wrench", every = { 13, 36 }, scale = { 1, 1.6 }, gain = 0.3, far = 0.55 } } },
},
people = {
	mars = { motor = 0.14 },      -- Zhuhai: there is always a shift on
	uranus = { racks = 0.1, vents = 0.1 },
	brand = { strain = 0.2 },     -- bought second hand
	jupiter = { crowd = 0.08 },
	pluto = { strain = 0.16 },
},
space = {
	open = { layers = { hall = 0.36 }, events = { { "amb_tick", every = { 25, 70 }, scale = { 0.7, 1.3 }, gain = 0.2, far = 0.3 } } },
	-- close to the Sun the hull is always swelling or shrinking
	mercury = { layers = { hall = 0.28 }, events = { { "amb_tick", every = { 4, 13 }, scale = { 0.6, 1.4 }, gain = 0.26, far = 0.25 } } },
	venus = { layers = { hall = 0.32 }, events = { { "amb_tick", every = { 9, 26 }, scale = { 0.7, 1.3 }, gain = 0.22, far = 0.28 } } },
	-- the belts: grit on the hull, and the big ones finding each other
	belt = { layers = { rubble = 0.62, hall = 0.06 }, events = {
		{ "hit_rock", every = { 3, 11 }, scale = { 1, 3 }, gain = 0.42, far = 0.5 },
		{ "rock_break", every = { 26, 70 }, scale = { 1.4, 2.6 }, gain = 0.4, far = 0.7 } } },
	-- the giants: a roar under everything
	jupiter = { layers = { roar = 0.6, hall = 0.12 } },
	saturn = { layers = { roar = 0.34, ice = 0.34, hall = 0.14 } },
	uranus = { layers = { roar = 0.22, hall = 0.34 } },
	neptune = { layers = { roar = 0.42, strain = 0.14, hall = 0.18 } },
	-- nothing out here, and it's cold
	pluto = { layers = { hall = 0.44, strain = 0.22 }, events = { { "amb_tick", every = { 14, 40 }, scale = { 1, 1.8 }, gain = 0.22, far = 0.35 } } },
},
-- systems that sound like another
like = { ring = "belt", shoals = "belt", earth = "open", mars = "open", antichthon = "open" },
-- The whale is dead: cold, hollow, and now and then a rib settles.
whale = { layers = { hollow = 0.55 }, events = { { "amb_rib", every = { 9, 30 }, scale = { 0.9, 1.7 }, gain = 0.5, far = 0.3 } } },
-- What the speakers say. Nobody can make it out.
talk = {
	'"Bay four, clear the floor. Bay four."', '"Would the captain at berth nineteen report to the harbour office."',
	'"Second shift, second shift."', '"Passengers for the outbound cycler, please have your papers ready."',
	'"Pressure test on the lower ring in ten minutes."', '"Lost child at the east lift."',
},
}
