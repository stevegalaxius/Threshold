--[[
	What there is to hear round you besides engines and guns: the layers of a
	station's hum and of open space (src/sound/around.lua puts them together).

	  layers   steady sounds (src/sound/voices.lua, textures.lua) and how loud
	  events   things heard now and then: { id, every = { least, most } seconds
	           apart, scale = { from, to }, gain, far = 0..1 how far off,
	           run = { least, most }: that many of them, tumbling after each other }
	           id is a recipe (data/sounds.lua), or "talk": someone on the
	           station's speakers, too far down the corridor to follow, or
	           "chat": two people passing the time, round a corner, or "radio":
	           somebody else's call on the open channel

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
	-- Three places that must not blur together. None of them has `hall` or a hum
	-- at full: both hold a low chord, which is an organ with a key held down.
	-- Where they live: people, and only what is soft. A concourse in the distance,
	-- somebody talking nearer by, the speakers, lifts, carts, and the music from
	-- the lifts. Nothing that clangs.
	residential = { hum = { 0.25, 0.5 }, layers = { crowd = 0.75, air = 0.3, muzak = 0.3 }, events = {
		{ "chat", every = { 16, 40 }, gain = 0.24, far = 0.6 },
		{ "talk", every = { 38, 85 }, gain = 0.25, far = 0.6 },
		{ "amb_lift", every = { 14, 38 }, scale = { 0.9, 1.2 }, gain = 0.4, far = 0.5 },
		{ "amb_cart", every = { 16, 44 }, scale = { 0.8, 1.2 }, gain = 0.42, far = 0.5 } } },
	-- a port: loads set down, hoists, rollers, the speakers
	trade = { hum = { 0.25, 1.4 }, layers = { rollers = 0.6, air = 0.8 }, events = {
		{ "amb_load", every = { 6, 18 }, scale = { 0.8, 2 }, gain = 0.5, far = 0.5 },
		{ "amb_hoist", every = { 15, 36 }, scale = { 0.9, 1.5 }, gain = 0.34, far = 0.45 },
		{ "amb_bolts", every = { 20, 50 }, scale = { 1, 1.7 }, gain = 0.4, far = 0.5 },
		{ "talk", every = { 28, 62 }, gain = 0.27, far = 0.55 } } },
	-- a checkpoint: banks of machines, doors and their bolts, and orders given
	customs = { hum = { 0.35, 0.75 }, layers = { racks = 0.34, air = 0.3 }, events = {
		{ "amb_door", every = { 9, 24 }, scale = { 0.8, 1.3 }, gain = 0.38, far = 0.45 },
		{ "amb_bolts", every = { 14, 36 }, scale = { 1, 1.5 }, gain = 0.5, far = 0.4 },
		{ "chat", every = { 30, 75 }, gain = 0.2, far = 0.55 },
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
-- Out in space, everywhere. No music, so that a planet's means something when it
-- comes up; no chords, no held tones, no wind. What is left is quiet: your ship
-- running itself (a pump that comes and goes, relays), its frame giving more
-- the faster you go, something very big a very long way off, and other people's
-- radio.
ship = {
	{ "amb_far", every = { 18, 55 }, scale = { 0.9, 2.4 }, gain = 0.55, far = 0.9 },
	{ "radio", every = { 40, 110 }, gain = 0.13, far = 0.7 },
	{ "amb_hull", every = { 16, 48 }, scale = { 0.8, 1.8 }, gain = 0.6, far = 0.7, move = true },
	{ "amb_creak", every = { 20, 56 }, scale = { 0.8, 1.7 }, gain = 0.5, far = 0.6, move = true },
	{ "amb_relay", every = { 22, 60 }, scale = { 0.9, 1.3 }, gain = 0.36, far = 0.35, move = true },
	{ "amb_tick", every = { 20, 60 }, scale = { 0.7, 1.3 }, gain = 0.26, far = 0.3, move = true },
},
space = {
	open = { layers = { pump = 0.5 } },
	-- close to the Sun the hull is always swelling or shrinking
	mercury = { layers = { pump = 0.42 }, events = { { "amb_tick", every = { 4, 13 }, scale = { 0.6, 1.4 }, gain = 0.3, far = 0.25 } } },
	venus = { layers = { pump = 0.46 }, events = { { "amb_tick", every = { 9, 26 }, scale = { 0.7, 1.3 }, gain = 0.26, far = 0.28 } } },
	-- the belts: rocks finding each other, near and far
	belt = { layers = { pump = 0.34 }, events = {
		{ "hit_rock", every = { 3, 11 }, scale = { 1, 3 }, gain = 0.46, far = 0.5 },
		{ "hit_rock", every = { 17, 44 }, scale = { 0.8, 2 }, gain = 0.42, far = 0.65, run = { 2, 5 } },
		{ "rock_break", every = { 26, 70 }, scale = { 1.4, 2.6 }, gain = 0.44, far = 0.7 } } },
	saturn = { layers = { pump = 0.4, ice = 0.6 } },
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
-- What ships say to each other, out of earshot.
radio = {
	{ '"Ceres approach, Mule four, holding at the outer marker."', '"Mule four, hold."' },
	{ '"Anyone on this channel?"' },
	{ '"Passing you to port. Keep your line."', '"Seen you."' },
	{ '"Station, we are two hours out and short of water."', '"Understood. Berth nine."' },
	{ '"Say again? You are breaking up."' },
},
}
