--[[
	What there is to hear round you besides engines and guns: the layers of a
	station's hum and of open space (src/sound/around.lua puts them together).

	  layers   steady sounds (src/sound/voices.lua, textures.lua) and how loud
	  events   things heard now and then: { id, every = { least, most } seconds
	           apart, scale = { from, to }, gain, far = 0..1 how far off,
	           run = { least, most }: that many of them, tumbling after each other }
	           id is a recipe (data/sounds.lua), or "talk": someone on the
	           station's speakers, too far down the corridor to follow

	  hum      { level, size } of the station's hum, where it isn't { 1, 1 }. Big
	           ones hum lower

	Ice is there only while you move, and space's tones open up with speed
	(src/sound.lua). Keep noise out of space: it drowns everything else there.

	stations[role] is by what a station is for (its role in
	src/world_layout.lua); people[place] is added to it, by whose sound the
	place has (data/music.lua), at any of theirs. space[planet] is by system;
	`open` is for a system that isn't here.
]]
return {
stations = {
	-- Three places people pass through, which must not blur together.
	-- Where they live: small and soft. Air from a duct, a lift going by, steps on
	-- a grating, a pipe knocking, a galley. (There was a crowd here and in the
	-- ports. Talk with the words taken out is heard as random beeps.)
	residential = { hum = { 0.6, 0.4 }, layers = { air = 0.5 }, events = {
		{ "amb_steps", every = { 11, 30 }, scale = { 0.8, 1.2 }, gain = 0.4, far = 0.5 },
		{ "amb_lift", every = { 18, 44 }, scale = { 0.9, 1.2 }, gain = 0.34, far = 0.5 },
		{ "amb_galley", every = { 14, 40 }, scale = { 0.8, 1.2 }, gain = 0.3, far = 0.6 },
		{ "amb_pipe", every = { 25, 70 }, scale = { 0.9, 1.3 }, gain = 0.34, far = 0.55 },
		{ "amb_door", every = { 24, 60 }, scale = { 0.7, 0.9 }, gain = 0.22, far = 0.55 } } },
	-- a port: loads set down, hoists, now and then the speakers
	trade = { layers = { motor = 0.34, hall = 0.38, racks = 0.08 }, events = {
		{ "amb_load", every = { 7, 20 }, scale = { 0.8, 2 }, gain = 0.4, far = 0.5 },
		{ "amb_hoist", every = { 16, 38 }, scale = { 0.9, 1.5 }, gain = 0.3, far = 0.45 },
		{ "talk", every = { 80, 180 }, gain = 0.15, far = 0.6 } } },
	-- a checkpoint: machines, a gate, a scanner, bags put up on a counter
	customs = { hum = { 0.7, 0.6 }, layers = { racks = 0.5 }, events = {
		{ "amb_scan", every = { 9, 24 }, scale = { 0.9, 1.2 }, gain = 0.34, far = 0.4 },
		{ "amb_gate", every = { 14, 34 }, scale = { 0.9, 1.3 }, gain = 0.42, far = 0.45 },
		{ "amb_bag", every = { 8, 24 }, scale = { 0.8, 1.3 }, gain = 0.36, far = 0.45 },
		{ "talk", every = { 80, 180 }, gain = 0.15, far = 0.6 } } },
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
space = {
	-- your own ship, mostly: a relay, the frame settling far aft
	open = { layers = { open = 0.42 }, events = {
		{ "amb_hull", every = { 16, 48 }, scale = { 0.8, 1.8 }, gain = 0.75, far = 0.7 },
		{ "amb_relay", every = { 22, 60 }, scale = { 0.9, 1.3 }, gain = 0.36, far = 0.35 },
		{ "amb_tick", every = { 25, 70 }, scale = { 0.7, 1.3 }, gain = 0.2, far = 0.3 } } },
	-- close to the Sun the hull is always swelling or shrinking
	mercury = { layers = { open = 0.32 }, events = { { "amb_tick", every = { 4, 13 }, scale = { 0.6, 1.4 }, gain = 0.26, far = 0.25 } } },
	venus = { layers = { open = 0.38 }, events = { { "amb_tick", every = { 9, 26 }, scale = { 0.7, 1.3 }, gain = 0.22, far = 0.28 } } },
	-- the belts: rocks finding each other, near and far, and nothing else much
	belt = { layers = { open = 0.24 }, events = {
		{ "hit_rock", every = { 3, 11 }, scale = { 1, 3 }, gain = 0.5, far = 0.5 },
		{ "hit_rock", every = { 17, 44 }, scale = { 0.8, 2 }, gain = 0.46, far = 0.65, run = { 2, 5 } },
		{ "amb_boulder", every = { 12, 34 }, scale = { 0.9, 2 }, gain = 0.75, far = 0.7 },
		{ "rock_break", every = { 26, 70 }, scale = { 1.4, 2.6 }, gain = 0.46, far = 0.7 } } },
	-- the giants, each its own chord (src/sound/textures.lua)
	jupiter = { layers = { jovian = 0.42 }, events = { { "amb_hull", every = { 14, 40 }, scale = { 1.4, 2.6 }, gain = 0.75, far = 0.7 } } },
	saturn = { layers = { ringed = 0.4, ice = 0.85 } },
	uranus = { layers = { pale = 0.42 }, events = { { "amb_tick", every = { 25, 70 }, scale = { 0.7, 1.3 }, gain = 0.2, far = 0.3 } } },
	neptune = { layers = { cold = 0.36 }, events = { { "amb_hull", every = { 24, 60 }, scale = { 1, 2 }, gain = 0.6, far = 0.8 } } },
},
-- systems that sound like another
like = { ring = "belt", shoals = "belt", earth = "open", mars = "open", antichthon = "open", pluto = "open" },
-- What the speakers say. Nobody can make it out, and it
-- is rare: often or loud, it is the only thing you hear.
talk = {
	'"Bay four, clear the floor. Bay four."', '"Would the captain at berth nineteen report to the harbour office."',
	'"Second shift, second shift."', '"Passengers for the outbound cycler, please have your papers ready."',
	'"Pressure test on the lower ring in ten minutes."', '"Lost child at the east lift."',
},
}
