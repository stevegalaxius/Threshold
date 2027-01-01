--[[
	What each place sounds like (src/sound/music.lua plays it). There is no
	score: a place is a handful of numbers, and its music is worked out from
	them as it plays, so it never loops. Out in open space it is `space`, quiet
	and slow, in the key of the nearest planet; coming up on a planet, a moon or
	a belt, that place's own takes over.

	places[id], where id is the planet's, or space, brand, deadspace, menu:
	  key       the home note, in semitones up from A
	  scale     the notes it may use, in semitones up from the home note
	  chords    the scale steps its chords are built on, in the order they come
	  stack     the scale steps above a chord's root that make up the chord, up
	            to five, lowest first (the first ones come through first)
	  change    seconds a chord lasts, at least and at most
	  from, to  the lowest and highest its chords reach (Hz)
	  pad       how loud the chord is
	  tone      what plays the chord (src/sound/tones.lua): strings if left out, or
	            choir, brass, organ, glass, breath, reeds, metal
	  drops     notes of the chord struck now and then: { tone = felt, wire or
	            tines, level, from (Hz), gap seconds between, up to `most` at a
	            time, `pace` seconds apart }
	  hollow    0 a full, stringlike tone .. 1 a hollow, reedlike one
	  bright    how many of each note's harmonics come through (1: barely any)
	  ring      resonance at the top of them (0.7 none .. 2 a lot)
	  beat      how far the two halves of each note are apart (cents)
	  shimmer   a pure octave over each note, how loud, trembling by itself
	  rise      seconds a note takes to come in; it takes as long again, and
	            half more, to go
	  sway      how much each voice swells and sinks by itself (1 if left out)
	  low       the chord's root an octave or two down, how loud
	  lead      one held note over it all, how loud, `gap` seconds apart at most
	  pulse     a low gated note, how loud; `tempo` steps a minute, `gate` how
	            much of each step it holds, `accent` how hard each step is hit
	  air       breath: filtered noise, how loud, and `airAt` how high (Hz)

	like[id]: a moon or a port that shares a place's sound. key moves the home
	note and turn starts its chords elsewhere, so it's the same people
	somewhere else. An outpost is its planet's.
]]
local AEOLIAN, DORIAN = { 0, 2, 3, 5, 7, 8, 10 }, { 0, 2, 3, 5, 7, 9, 10 }
local LYDIAN, MIXOLYDIAN = { 0, 2, 4, 6, 7, 9, 11 }, { 0, 2, 4, 5, 7, 9, 10 }

return {
places = {
	-- The Estates at home: the sweetest chords there are, soft and lush, and a
	-- little too far out of tune.
	earth = { key = 0, scale = LYDIAN, chords = { 0, 1, 0, 4, 5, 1 }, stack = { 0, 4, 2, 6, 8 }, change = { 22, 32 }, from = 130, to = 620,
		pad = 0.55, hollow = 0.25, bright = 2.4, ring = 0.9, beat = 11, shimmer = 0.3, rise = 7, low = 0.22, lead = 0.12, gap = 26, air = 0.1, airAt = 1400 },
	-- The Garden, kept alive by hand and failing: full strings, wide chords,
	-- unhurried and mournful.
	venus = { key = 5, scale = DORIAN, chords = { 0, 3, 5, 6, 0, 2, 3, 4 }, stack = { 0, 4, 2, 8, 6 }, change = { 20, 30 }, from = 98, to = 520,
		pad = 0.55, hollow = 0.1, bright = 3.2, ring = 1, beat = 5, shimmer = 0.12, rise = 6, low = 0.3, lead = 0.2, gap = 22, air = 0.05, airAt = 900 },
	-- The automated forge next to the Sun: wet glass, thin and high, and nobody
	-- there.
	mercury = { key = 4, scale = LYDIAN, chords = { 0, 4, 1, 0, 5 }, stack = { 0, 4, 8, 11 }, change = { 18, 26 }, from = 185, to = 900,
		tone = "glass", pad = 0.95, beat = 4, rise = 4, low = 0.16, air = 0.05, airAt = 2600 },
	-- Zhuhai. Five notes, low and heavy, sung by a great many people, and the
	-- works turning over underneath.
	mars = { key = 2, scale = { 0, 3, 5, 7, 10 }, chords = { 0, 2, 3, 0, 4, 2 }, stack = { 0, 3, 5, 2 }, change = { 16, 24 }, from = 82, to = 300,
		tone = "choir", pad = 0.95, beat = 9, rise = 4, low = 0.5, pulse = 0.34, tempo = 54, gate = 0.3, accent = { 1, 0.3, 0.6, 0.3 }, air = 0.05, airAt = 500 },
	-- The Concern at Ceres. Brass: bold, patriotic on everyone's behalf, with a
	-- drum somewhere behind it. Open fourths and no third, so it never says
	-- whether the news is good.
	belt = { key = 9, scale = MIXOLYDIAN, chords = { 0, 6, 3, 0, 4, 6 }, stack = { 0, 3, 6, 4 }, change = { 13, 20 }, from = 92, to = 400,
		tone = "brass", pad = 0.82, bright = 6, beat = 6, rise = 3, low = 0.34, pulse = 0.16, tempo = 76, gate = 0.2, accent = { 1, 0, 0.45, 0.3 }, air = 0.04, airAt = 700 },
	-- Providence, neutral ground: an organ for every faith at once, and someone
	-- idly at an electric piano.
	ring = { key = 7, scale = MIXOLYDIAN, chords = { 0, 3, 4, 0, 5, 3 }, stack = { 0, 4, 8, 2 }, change = { 18, 26 }, from = 110, to = 520,
		tone = "organ", pad = 0.85, beat = 5, rise = 4, low = 0.3, air = 0.03, airAt = 900,
		drops = { tone = "tines", level = 0.1, from = 260, gap = 9, most = 4, pace = 0.55 } },
	-- Jove. Enormous, open and glad to see you: broad major chords over the
	-- deepest floor of any of them.
	jupiter = { key = 10, scale = MIXOLYDIAN, chords = { 0, 6, 3, 0, 4, 3 }, stack = { 0, 4, 2, 7, 8 }, change = { 20, 30 }, from = 82, to = 470,
		pad = 0.58, hollow = 0, bright = 4, ring = 1.1, beat = 8, shimmer = 0.06, rise = 5.5, low = 0.5, air = 0.08, airAt = 400 },
	-- The Diwan. One root held under everything, the flat second leaning on
	-- it, and the rings as a glitter on top.
	saturn = { key = 3, scale = { 0, 1, 4, 5, 7, 8, 10 }, chords = { 0, 0, 1, 0, 6, 0, 3 }, stack = { 0, 4, 2, 7, 9 }, change = { 22, 34 }, from = 104, to = 620,
		pad = 0.48, hollow = 0.45, bright = 2.8, ring = 1.2, beat = 6, shimmer = 0.42, rise = 7, low = 0.34, lead = 0.16, gap = 20, air = 0.06, airAt = 3000 },
	-- Bowman Atmospherics. Calm: plain chords breathed through pipes, each held a
	-- long time, and nothing trembling.
	uranus = { key = 8, scale = { 0, 2, 4, 5, 7, 9, 11 }, chords = { 0, 3, 0, 4 }, stack = { 0, 4, 2, 7 }, change = { 30, 42 }, from = 110, to = 400,
		tone = "breath", pad = 0.95, sway = 0.25, beat = 2, rise = 6, low = 0.3, air = 0.06, airAt = 700 },
	-- Black Hexagon. Cold, few words, everything low and far apart.
	neptune = { key = 1, scale = { 0, 2, 3, 5, 7, 8, 11 }, chords = { 0, 5, 0, 3, 4 }, stack = { 0, 4, 2, 8 }, change = { 26, 38 }, from = 69, to = 370,
		pad = 0.52, hollow = 0.35, bright = 2.2, ring = 1.3, beat = 9, shimmer = 0.18, rise = 8, low = 0.45, air = 0.16, airAt = 350 },
	-- The end of the line: a cold note or two held very low, and a piano in an
	-- empty room, a long way off.
	pluto = { key = 6, scale = AEOLIAN, chords = { 0, 5, 0, 2 }, stack = { 0, 4, 8 }, change = { 32, 46 }, from = 92, to = 300,
		pad = 0.24, hollow = 0.7, bright = 1.6, ring = 1, beat = 7, shimmer = 0.1, rise = 10, low = 0.3, air = 0.08, airAt = 600,
		drops = { tone = "felt", level = 0.17, from = 196, gap = 8, most = 3, pace = 0.9 } },
	-- The Brand. Late, warm and not to be trusted: reeds leaning from side to
	-- side on thick minor sevenths, and a plucked wire.
	brand = { key = 11, scale = DORIAN, chords = { 0, 3, 0, 1, 4, 3 }, stack = { 0, 2, 6, 4, 8 }, change = { 16, 24 }, from = 87, to = 390,
		tone = "reeds", pad = 0.46, bright = 3, ring = 1.2, beat = 12, rise = 4, low = 0.38, air = 0.04, airAt = 700,
		drops = { tone = "wire", level = 0.11, from = 147, gap = 10, most = 4, pace = 0.42 } },

	-- Open space, anywhere far from a planet: slow, wide, nearly still. The first
	-- music made for the game, and liked from the start, with nothing sliding now
	-- and no breath in it: out here any hiss covers what else there is to hear.
	space = { key = 0, scale = AEOLIAN, chords = { 0, 5, 2, 6, 3, 0, 4, 5 }, stack = { 0, 2, 4, 6 }, change = { 18, 30 }, from = 98, to = 560,
		pad = 0.55, hollow = 0.1, bright = 2.6, ring = 1.1, beat = 7, shimmer = 0.14, rise = 7, low = 0.35, lead = 0.24, gap = 16 },
	-- A deadspace complex: bowed plate, no key to hold on to, a semitone apart.
	deadspace = { key = 0, scale = { 0, 1, 3, 4, 6, 8, 9 }, chords = { 0, 3, 1, 5, 2 }, stack = { 0, 4, 1, 5 }, change = { 24, 38 }, from = 73, to = 350,
		tone = "metal", pad = 0.85, beat = 14, rise = 9, low = 0.4, air = 0.08, airAt = 450 },
	-- The main menu.
	menu = { key = 3, scale = AEOLIAN, chords = { 0, 5, 2, 6, 3, 0, 4, 5 }, stack = { 0, 2, 4, 6, 8 }, change = { 18, 28 }, from = 98, to = 560,
		pad = 0.6, hollow = 0.1, bright = 3.2, ring = 1.3, beat = 7, shimmer = 0.15, rise = 6, low = 0.38, lead = 0.22, gap = 16, air = 0.1, airAt = 900 },

	-- A fight, wherever it is: it comes up over the place's own sound, in that
	-- place's key, as the hits add up, and goes again once they stop.
	combat = { scale = { 0, 1, 3, 5, 7, 8, 10 }, chords = { 0, 0, 5, 1, 0, 0, 6, 5 }, stack = { 0, 4, 2 }, change = { 7, 11 }, from = 73, to = 300,
		pad = 0.4, hollow = 0.1, bright = 2.6, ring = 1, beat = 8, shimmer = 0, rise = 2.5, low = 0.4,
		pulse = 0.42, tempo = 384, gate = 0.55, accent = { 1, 0.45, 0.7, 0.45, 0.9, 0.45, 0.7, 0.6 }, air = 0.06, airAt = 1800 },
},
like = {
	luna = { "earth", key = 7, turn = 2 },
	phobos = { "mars", key = 5, turn = 2 }, deimos = { "mars", key = 10, turn = 3 },
	ceres_quarry = { "belt", key = 7, turn = 2 }, quarry = { "ring", key = 7, turn = 2 },
	io = { "jupiter", key = 2, turn = 3 }, europa = { "jupiter", key = 7, turn = 1 },
	ganymede = { "jupiter", key = 5, turn = 2 }, callisto = { "jupiter", key = 9, turn = 4 },
	enceladus = { "saturn", key = 7, turn = 2 }, titan = { "saturn", key = 5, turn = 4 },
	titania = { "uranus", key = 7, turn = 3 }, triton = { "neptune", key = 5, turn = 2 },
	shoals = { "brand" }, antichthon = { "brand", key = 5, turn = 2 },
	cordelia = { "brand", key = 7, turn = 3 }, milliways = { "brand", key = 2, turn = 4 },
},
}
