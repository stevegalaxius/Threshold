--[[
	What there is to hear round you besides engines and guns: the layers of a
	station's hum and of open space (src/sound/around.lua puts them together).

	  layers   steady sounds (src/sound/voices.lua, textures.lua) and how loud
	  events   things heard now and then: { id, every = { least, most } seconds
	           apart, scale = { from, to }, gain, far = 0..1 how far off,
	           run = { least, most }: that many of them, tumbling after each other }
	           id is a recipe (data/sounds.lua), or "talk": someone on the
	           station's speakers, too far down the corridor to follow,
	           "orders": the same at a trade hub, short and clipped, or
	           "chat": two people passing the time, round a corner

	  hum      { level, size } of the station's hum, where it isn't { 1, 1 }. Big
	           ones hum lower
	  alone    nothing from people is added: a motor there would be all you hear
	  move     how much more often it comes flat out: 1.5 is two and a half times

	ship is out in space everywhere, and fields is added when you go through one.
	Keep anything steady out of space: it drowns everything else there.

	stations[role] is by what a station is for (its role in
	src/world_layout.lua); people[place] is added to it, by whose sound the
	place has (data/music.lua), at any of theirs.
]]
return {
stations = {
	-- Three places that must not blur together. None of them has `hall` or a hum
	-- at full: both hold a low chord, which is an organ with a key held down. And
	-- none has any steady noise added: it is wind, and a run of small knocks is ice.
	-- Where they live: people, and only what is soft. A concourse in the distance,
	-- somebody talking nearer by, the speakers, lifts, carts, and the music from
	-- the lifts. Nothing that clangs. The crowd and the music stay well behind the
	-- speakers and the lifts: up close, that many voices are a hive of bees.
	residential = { alone = true, hum = { 0.25, 0.5 }, layers = { crowd = 0.5, muzak = 0.2 }, events = {
		{ "chat", every = { 16, 40 }, gain = 0.24, far = 0.6 },
		{ "talk", every = { 38, 85 }, gain = 0.25, far = 0.6 },
		{ "amb_lift", every = { 14, 38 }, scale = { 0.9, 1.2 }, gain = 0.4, far = 0.5 },
		{ "amb_cart", every = { 16, 44 }, scale = { 0.8, 1.2 }, gain = 0.42, far = 0.5 } } },
	-- a port that runs itself: gates, turnstiles and the machine that stamps your
	-- papers, hatches and their bolts, and orders over the speakers, often but quiet
	trade = { alone = true, hum = { 0.2, 0.75 }, layers = {}, events = {
		{ "amb_hatch", every = { 9, 24 }, scale = { 0.8, 1.3 }, gain = 0.34, far = 0.45 },
		{ "amb_bolts", every = { 14, 36 }, scale = { 1, 1.5 }, gain = 0.5, far = 0.4 },
		{ "amb_press", every = { 24, 56 }, scale = { 0.6, 0.9 }, gain = 0.22, far = 0.6 },
		{ "amb_door", every = { 70, 160 }, scale = { 0.8, 1.3 }, gain = 0.12, far = 0.6 },
		{ "amb_gate", every = { 10, 24 }, scale = { 0.9, 1.2 }, gain = 0.5, far = 0.45 },
		{ "amb_stamp", every = { 8, 22 }, scale = { 0.9, 1.2 }, gain = 0.44, far = 0.45 },
		{ "amb_turnstile", every = { 12, 30 }, scale = { 0.95, 1.1 }, gain = 0.4, far = 0.5 },
		{ "chat", every = { 30, 75 }, gain = 0.2, far = 0.55 },
		{ "orders", every = { 12, 26 }, gain = 0.16, far = 0.55 } } },
	-- a checkpoint: cargo opened up and set down again, carts, presses, tools, the
	-- speakers, and people going by. The same work goes on further off as well,
	-- under the near ones, so that it is never silent between them. Nothing in it
	-- or at a trade hub runs steadily: a motor or a rack of fans holds a note, and
	-- with this little over it that is an organ. The hoist here and the motor door
	-- there are one long rising pull: rare and faint, or it is all you hear.
	customs = { alone = true, hum = { 0.25, 1.4 }, layers = { passing = 0.4 }, events = {
		{ "amb_load", every = { 5, 13 }, scale = { 0.8, 2 }, gain = 0.5, far = 0.5 },
		{ "amb_cart", every = { 8, 20 }, scale = { 1.1, 1.8 }, gain = 0.42, far = 0.5 },
		{ "amb_press", every = { 13, 30 }, scale = { 0.9, 1.4 }, gain = 0.3, far = 0.6 },
		{ "amb_wrench", every = { 13, 32 }, scale = { 0.9, 1.3 }, gain = 0.3, far = 0.5 },
		{ "amb_bolts", every = { 15, 36 }, scale = { 1, 1.7 }, gain = 0.4, far = 0.5 },
		{ "amb_load", every = { 3, 8 }, scale = { 1, 2.6 }, gain = 0.24, far = 0.75 },
		{ "amb_cart", every = { 5, 12 }, scale = { 1.2, 2 }, gain = 0.26, far = 0.7 },
		{ "amb_wrench", every = { 9, 22 }, scale = { 1, 1.6 }, gain = 0.17, far = 0.7 },
		{ "amb_hoist", every = { 70, 160 }, scale = { 0.9, 1.5 }, gain = 0.12, far = 0.6 },
		{ "talk", every = { 28, 62 }, gain = 0.27, far = 0.55 } } },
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
-- Out in space, everywhere: your ship's hum (Voices.deep), and a soft click or
-- clack now and then, more of them the faster you go. Nothing else. No music, so
-- that a planet's means something when it comes up, no wind, nobody's voice, and
-- nothing loud.
ship = {
	{ "amb_relay", every = { 18, 50 }, scale = { 0.9, 1.3 }, gain = 0.36, far = 0.35, move = 1.5 },
	{ "amb_tick", every = { 18, 50 }, scale = { 0.7, 1.3 }, gain = 0.26, far = 0.3, move = 1.5 },
	{ "amb_creak", every = { 30, 80 }, scale = { 0.8, 1.7 }, gain = 0.34, far = 0.6, move = 1.5 },
	{ "amb_hull", every = { 34, 90 }, scale = { 0.8, 1.4 }, gain = 0.28, far = 0.7, move = 1.5 },
},
-- Going through a field of rock or of ring ice, wherever there is one, by how
-- thick it is round you (src/sound.lua counts it): it ticks off your hull as you
-- move, stone low and crumbling, ice fine and bright.
fields = {
	rock = { layers = { grit = 0.8 } },
	ice = { layers = { ice = 0.8 } },
},
-- What the speakers say. Nobody can make it out. Often or loud, it is the only
-- thing you hear; without it nobody lives here.
talk = {
	'"Bay four, clear the floor. Bay four."', '"Would the captain at berth nineteen report to the harbour office."',
	'"Second shift, second shift."', '"Passengers for the outbound cycler, please have your papers ready."',
	'"Pressure test on the lower ring in ten minutes."', '"Lost child at the east lift."',
},
-- What they say at a trade hub.
orders = {
	'"Next, please."', '"Lane two is open. Lane two."', '"Have your manifest ready."', '"Keep behind the line."',
	'"Inspection at berth six."', '"Hold for clearance."', '"All cargo must be declared."', '"Papers out, please. Papers out."',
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
