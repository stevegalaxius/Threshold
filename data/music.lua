--[[
	What each place sounds like (src/sound/music.lua plays it). There is no
	score: a place is a handful of numbers, and its music is worked out from
	them as it plays, so it never loops. Out in a system's space there is none,
	only the ship and the dark (Voices.deep); coming up on a planet, a moon or
	a belt, that place's tones start to show through.

	places[id], where id is the planet's, or brand, deadspace, menu:
	  key       the home note, in semitones up from A
	  scale     the notes it may use, in semitones up from the home note
	  chords    the scale steps its chords are built on, in the order they come
	  stack     the scale steps above a chord's root that make up the chord, up
	            to five, lowest first (the first ones come through first)
	  change    seconds a chord lasts, at least and at most
	  from, to  the lowest and highest its chords reach (Hz)
	  pad       how loud the chord is
	  hollow    0 a full, stringlike tone .. 1 a hollow, reedlike one
	  bright    how many of each note's harmonics come through (1: barely any)
	  ring      resonance at the top of them (0.7 none .. 2 a lot)
	  beat      how far the two halves of each note are apart (cents)
	  shimmer   a pure octave over each note, how loud, trembling by itself
	  rise      seconds a note takes to come in; it takes as long again, and
	            half more, to go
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
	-- The Estates. Old, correct and a little mournful: full strings, wide
	-- chords, unhurried.
	earth = { key = 5, scale = DORIAN, chords = { 0, 3, 5, 6, 0, 2, 3, 4 }, stack = { 0, 4, 2, 8, 6 }, change = { 20, 30 }, from = 98, to = 520,
		pad = 0.55, hollow = 0.1, bright = 3.2, ring = 1, beat = 5, shimmer = 0.12, rise = 6, low = 0.3, lead = 0.2, gap = 22, air = 0.05, airAt = 900 },
	-- The Garden, kept alive by hand: the sweetest chords there are, and a
	-- little too far out of tune.
	venus = { key = 0, scale = LYDIAN, chords = { 0, 1, 0, 4, 5, 1 }, stack = { 0, 4, 2, 6, 8 }, change = { 22, 32 }, from = 130, to = 620,
		pad = 0.55, hollow = 0.25, bright = 2.4, ring = 0.9, beat = 11, shimmer = 0.3, rise = 7, low = 0.22, lead = 0.12, gap = 26, air = 0.1, airAt = 1400 },
	-- The automated forge next to the Sun: thin, high, glassy, nobody there.
	mercury = { key = 4, scale = LYDIAN, chords = { 0, 4, 1, 0, 5 }, stack = { 0, 4, 8, 11 }, change = { 18, 26 }, from = 165, to = 880,
		pad = 0.42, hollow = 0.55, bright = 2.2, ring = 1.5, beat = 4, shimmer = 0.5, rise = 4, low = 0.16, air = 0.12, airAt = 2600 },
	-- Zhuhai. Five notes, low and heavy, and the works turning over
	-- underneath.
	mars = { key = 2, scale = { 0, 3, 5, 7, 10 }, chords = { 0, 2, 3, 0, 4, 2 }, stack = { 0, 3, 5, 2 }, change = { 18, 26 }, from = 73, to = 330,
		pad = 0.55, hollow = 0.8, bright = 3.4, ring = 1, beat = 6, shimmer = 0.03, rise = 4.5, low = 0.42, pulse = 0.1, tempo = 36, gate = 0.3, accent = { 1, 0.5 }, air = 0.08, airAt = 500 },
	-- The Concern at Ceres. Open fourths and no third, so it never says
	-- whether the news is good.
	belt = { key = 9, scale = MIXOLYDIAN, chords = { 0, 6, 3, 0, 4, 6 }, stack = { 0, 3, 6, 4 }, change = { 16, 24 }, from = 98, to = 440,
		pad = 0.48, hollow = 0.6, bright = 2.6, ring = 1.2, beat = 5, shimmer = 0.08, rise = 4.5, low = 0.3, air = 0.12, airAt = 700 },
	-- Providence, neutral ground: plain fifths and ninths, warm, settled.
	ring = { key = 7, scale = MIXOLYDIAN, chords = { 0, 3, 4, 0, 5, 3 }, stack = { 0, 4, 8, 2 }, change = { 20, 28 }, from = 110, to = 520,
		pad = 0.5, hollow = 0.3, bright = 2.7, ring = 0.9, beat = 5, shimmer = 0.15, rise = 5.5, low = 0.3, lead = 0.12, gap = 24, air = 0.06, airAt = 900 },
	-- Jove. Enormous, open and glad to see you: broad major chords over the
	-- deepest floor of any of them.
	jupiter = { key = 10, scale = MIXOLYDIAN, chords = { 0, 6, 3, 0, 4, 3 }, stack = { 0, 4, 2, 7, 8 }, change = { 20, 30 }, from = 82, to = 470,
		pad = 0.58, hollow = 0, bright = 4, ring = 1.1, beat = 8, shimmer = 0.06, rise = 5.5, low = 0.5, air = 0.08, airAt = 400 },
	-- The Diwan. One root held under everything, the flat second leaning on
	-- it, and the rings as a glitter on top.
	saturn = { key = 3, scale = { 0, 1, 4, 5, 7, 8, 10 }, chords = { 0, 0, 1, 0, 6, 0, 3 }, stack = { 0, 4, 2, 7, 9 }, change = { 22, 34 }, from = 104, to = 620,
		pad = 0.48, hollow = 0.45, bright = 2.8, ring = 1.2, beat = 6, shimmer = 0.42, rise = 7, low = 0.34, lead = 0.16, gap = 20, air = 0.06, airAt = 3000 },
	-- Bowman Atmospherics. Clean, calm, mostly breath: a hymn through a vent.
	uranus = { key = 8, scale = { 0, 2, 4, 5, 7, 9, 11 }, chords = { 0, 3, 0, 4, 5, 3 }, stack = { 0, 4, 2, 7 }, change = { 20, 28 }, from = 131, to = 560,
		pad = 0.46, hollow = 0.9, bright = 1.8, ring = 0.8, beat = 3, shimmer = 0.25, rise = 6.5, low = 0.24, air = 0.3, airAt = 1100 },
	-- Black Hexagon. Cold, few words, everything low and far apart.
	neptune = { key = 1, scale = { 0, 2, 3, 5, 7, 8, 11 }, chords = { 0, 5, 0, 3, 4 }, stack = { 0, 4, 2, 8 }, change = { 26, 38 }, from = 69, to = 370,
		pad = 0.52, hollow = 0.35, bright = 2.2, ring = 1.3, beat = 9, shimmer = 0.18, rise = 8, low = 0.45, air = 0.16, airAt = 350 },
	-- The end of the line: two or three notes and a long wait.
	pluto = { key = 6, scale = AEOLIAN, chords = { 0, 5, 0, 2 }, stack = { 0, 4, 8 }, change = { 32, 46 }, from = 92, to = 415,
		pad = 0.45, hollow = 0.7, bright = 1.7, ring = 1, beat = 7, shimmer = 0.3, rise = 10, low = 0.3, lead = 0.14, gap = 40, air = 0.18, airAt = 600 },
	-- The Brand. Late, warm and not to be trusted: thick minor sevenths and
	-- ninths, close together and low.
	brand = { key = 11, scale = DORIAN, chords = { 0, 3, 0, 1, 4, 3 }, stack = { 0, 2, 6, 4, 8 }, change = { 16, 24 }, from = 87, to = 390,
		pad = 0.5, hollow = 0.2, bright = 2.3, ring = 1.4, beat = 12, shimmer = 0.05, rise = 4.5, low = 0.38, air = 0.08, airAt = 700 },

	-- A deadspace complex: no key to hold on to, voices a semitone apart.
	deadspace = { key = 0, scale = { 0, 1, 3, 4, 6, 8, 9 }, chords = { 0, 3, 1, 5, 2 }, stack = { 0, 4, 1, 5 }, change = { 24, 38 }, from = 73, to = 350,
		pad = 0.45, hollow = 0.5, bright = 2.2, ring = 1.4, beat = 14, shimmer = 0.1, rise = 9, low = 0.4, air = 0.22, airAt = 450 },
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
