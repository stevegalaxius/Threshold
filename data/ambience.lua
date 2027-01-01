--[[
	What there is to hear round you besides engines and guns: the layers of a
	station's hum and of open space (src/sound/around.lua puts them together).

	  layers   steady sounds (src/sound/voices.lua, textures.lua) and how loud
	  events   things heard now and then: { id, every = { least, most } seconds
	           apart, scale = { from, to }, gain, far = 0..1 how far off,
	           run = { least, most }: that many of them, tumbling after each other }
	           id is a recipe (data/sounds.lua), or "talk": someone on the
	           station's speakers, too far down the corridor to follow, or
	           "chat": two people passing the time, round a corner

	  hum      { level, size } of the station's hum, where it isn't { 1, 1 }. Big
	           ones hum lower
	  move     true: comes up to four times as often as you go faster

	ship is added to every space there is: open space is only that, and quiet,
	so that everything else has room. Ice is there only while you move. Keep
	hiss out of space: it drowns everything else there (src/sound.lua).

	stations[role] is by what a station is for (its role in
	src/world_layout.lua); people[place] is added to it, by whose sound the
	place has (data/music.lua), at any of theirs. space[planet] is by system;
	`open` is for a system that isn't here.
]]
return {
stations = {
	-- Three places full of people. The voices are what says so: the speakers,
	-- and somebody talking round the corner. (A crowd of them at once was heard as
	-- random beeps, and steps and chairs made of struck things as tunes.)
	-- Where they live: pipes, doors, and mostly each other.
	residential = { hum = { 0.9, 0.5 }, layers = { vents = 0.2, hall = 0.26, racks = 0.12 }, events = {
		{ "amb_door", every = { 11, 28 }, scale = { 0.8, 1.2 }, gain = 0.36, far = 0.5 },
		{ "amb_air", every = { 24, 60 }, scale = { 0.7, 1 }, gain = 0.2, far = 0.55 },
		{ "chat", every = { 12, 30 }, gain = 0.26, far = 0.6 },
		{ "talk", every = { 40, 90 }, gain = 0.24, far = 0.6 } } },
	-- a port: loads set down, hoists, the speakers
	trade = { layers = { motor = 0.34, hall = 0.34 }, events = {
		{ "amb_load", every = { 7, 20 }, scale = { 0.8, 2 }, gain = 0.42, far = 0.5 },
		{ "amb_hoist", every = { 16, 38 }, scale = { 0.9, 1.5 }, gain = 0.34, far = 0.45 },
		{ "chat", every = { 30, 75 }, gain = 0.2, far = 0.65 },
		{ "talk", every = { 28, 62 }, gain = 0.27, far = 0.55 } } },
	-- a checkpoint: banks of machines, doors and their bolts, and orders given
	customs = { hum = { 1, 0.75 }, layers = { racks = 0.34, motor = 0.12, hall = 0.16 }, events = {
		{ "amb_door", every = { 9, 24 }, scale = { 0.8, 1.3 }, gain = 0.38, far = 0.45 },
		{ "amb_bolts", every = { 14, 36 }, scale = { 1, 1.5 }, gain = 0.5, far = 0.4 },
		{ "chat", every = { 22, 55 }, gain = 0.22, far = 0.55 },
		{ "talk", every = { 22, 50 }, gain = 0.27, far = 0.5 } } },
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
	pluto = { strain = 0.16 },
},
-- Your own ship, out in space: a relay, the frame settling far aft, metal
-- giving a little. At speed it works harder. Under it is the music (`space` in
-- data/music.lua).
ship = {
	{ "amb_hull", every = { 16, 48 }, scale = { 0.8, 1.8 }, gain = 0.75, far = 0.7, move = true },
	{ "amb_creak", every = { 20, 56 }, scale = { 0.8, 1.7 }, gain = 0.5, far = 0.6, move = true },
	{ "amb_relay", every = { 22, 60 }, scale = { 0.9, 1.3 }, gain = 0.36, far = 0.35, move = true },
	{ "amb_tick", every = { 20, 60 }, scale = { 0.7, 1.3 }, gain = 0.26, far = 0.3, move = true },
},
space = {
	open = { layers = {} },
	-- close to the Sun the hull is always swelling or shrinking
	mercury = { layers = {}, events = { { "amb_tick", every = { 4, 13 }, scale = { 0.6, 1.4 }, gain = 0.3, far = 0.25 } } },
	venus = { layers = {}, events = { { "amb_tick", every = { 9, 26 }, scale = { 0.7, 1.3 }, gain = 0.26, far = 0.28 } } },
	-- the belts: rocks finding each other, near and far
	belt = { layers = {}, events = {
		{ "hit_rock", every = { 3, 11 }, scale = { 1, 3 }, gain = 0.46, far = 0.5 },
		{ "hit_rock", every = { 17, 44 }, scale = { 0.8, 2 }, gain = 0.42, far = 0.65, run = { 2, 5 } },
		{ "rock_break", every = { 26, 70 }, scale = { 1.4, 2.6 }, gain = 0.44, far = 0.7 } } },
	saturn = { layers = { ice = 0.6 } },
},
-- systems that sound like another
like = { ring = "belt", shoals = "belt", earth = "open", mars = "open", antichthon = "open", jupiter = "open", uranus = "open", neptune = "open", pluto = "open" },
-- What the speakers say. Nobody can make it out. Often or loud, it is the only
-- thing you hear; without it nobody lives here.
talk = {
	'"Bay four, clear the floor. Bay four."', '"Would the captain at berth nineteen report to the harbour office."',
	'"Second shift, second shift."', '"Passengers for the outbound cycler, please have your papers ready."',
	'"Pressure test on the lower ring in ten minutes."', '"Lost child at the east lift."',
},
-- What people say to each other.
chat = {
	{ '"You coming down later?"', '"If the shift lets me."' },
	{ '"They raised the water again."', '"Again? Since when?"', '"Since this morning."' },
	{ '"Mind your back."', '"Sorry. Go on."' },
	{ '"Is that the Ceres boat?"', '"No, that one is late."' },
	{ '"How is your mother?"', '"Better. She asks about you."' },
	{ '"Two days on that lane, and then they send me back."', '"That is how it goes."' },
	{ '"Did you eat?"', '"Not yet."' },
},
}
