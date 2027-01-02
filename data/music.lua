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
	  score     in place of chords, stack and to: the chords written out, one after
	            another, each { bass, up to five notes, say = { note, beats, ... } }.
	            Notes are scale steps from the home note that is first at or over
	            `from`. Keep what two chords share on the same place in the list, and
	            move the rest by a step: that is how they melt into each other. say
	            is what the theme has to say over that chord; give some none
	  theme     what plays it: { tone, level, pace = seconds a beat, and unless
	            it's a struck tone, rise, beat and bright for its notes }
	  run       the chord plucked note by note, in time: { tone (a struck one),
	            level, from (Hz), pace = seconds apart, order = which of its notes }
	  under     what plays a chord's two lowest notes, where it isn't tone
	  tail      the space round it all: how much of it hangs in the air for
	            seconds after (none if left out)
	  tone      what plays the chord (src/sound/tones.lua): strings if left out, or
	            choir, brass, halo, organ, glass, breath, reeds, metal (and bow, for
	            a theme)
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
	-- Zhuhai: the greatest works there are, and proud of every rivet. An erhu over
	-- a great choir and deep strings, on the five notes, and it only ever climbs: the
	-- chords are all major or open, and go up under it from the one it starts on.
	mars = { key = 5, scale = MIXOLYDIAN, change = { 17, 22 }, from = 73,
		tone = "choir", under = "strings", pad = 0.62, hollow = 0, bright = 3.6, ring = 0.9, beat = 7, sway = 0.7, rise = 4.5, low = 0.45, pulse = 0.11, tempo = 54, gate = 0.3, accent = { 1, 0.3, 0.6, 0.3 }, tail = 0.5,
		theme = { tone = "bow", level = 0.2, pace = 1.15, rise = 0.28 },
		score = {
			{ bass = 0, 4, 7, 11, 14, 9, say = { 14, 1, 15, 0.5, 16, 0.5, 18, 2, 19, 0.5, 18, 0.5, 21, 4 } },
			{ bass = 3, 3, 7, 10, 14, 12, say = { 22, 1, 21, 0.5, 19, 0.5, 21, 4 } },
			{ bass = -1, 3, 6, 10, 15, 13, say = { 18, 0.5, 19, 0.5, 21, 1, 22, 4 } },
			{ bass = 0, 4, 7, 11, 16, 14, say = { 21, 1, 22, 1, 23, 1.5, 22, 0.5, 23, 4 } },
			{ bass = 5, 5, 7, 10, 17, 14 },
			{ bass = 6, 3, 6, 10, 17, 15, say = { 22, 1.5, 21, 0.5, 19, 1, 22, 4 } },
			{ bass = 4, 4, 8, 11, 15, 14, say = { 21, 1, 19, 0.5, 18, 0.5, 19, 1, 21, 1, 22, 3 } } } },
	-- The Concern at Ceres: hearty, and always on to the next order. Bright
	-- chords over a bass that won't sit down, and a plucked run that never stops
	-- for long. One chord in seven has a second thought.
	belt = { key = 7, scale = LYDIAN, change = { 15, 20 }, from = 82,
		tone = "halo", pad = 0.7, beat = 5, sway = 0.6, rise = 4, low = 0.26, tail = 0.5,
		run = { tone = "mute", level = 0.11, from = 200, pace = 0.42, order = { 2, 3, 5, 4, 3, 5, 4, 3 } },
		score = {
			{ bass = 0, 0, 4, 9, 11, 15 },
			{ bass = 1, 1, 5, 8, 10, 15 },
			{ bass = 4, 4, 8, 11, 13, 15 },
			{ bass = 0, 0, 4, 9, 14, 16 },
			{ bass = -2, 5, 7, 9, 14, 18 },
			{ bass = 4, 4, 8, 12, 13, 18 },
			{ bass = 1, 1, 4, 8, 12, 14 } } },
	-- Providence, neutral ground, where the powers meet and keep their word: wide
	-- brass and a horn a long way off with something of an oath about it. Glad
	-- chords, with two that stop and think (the sixth and the seventh) before the
	-- way home.
	ring = { key = 9, scale = MIXOLYDIAN, change = { 14, 20 }, from = 92,
		tone = "brass", pad = 0.66, bright = 4, beat = 6, sway = 0.8, rise = 4, low = 0.34, tail = 0.55,
		theme = { tone = "brass", level = 0.085, pace = 1.15, rise = 0.35, beat = 2, bright = 4.5 },
		score = {
			{ bass = 0, 0, 4, 9, 11, 14, say = { 7, 1.5, 11, 0.5, 14, 4 } },
			{ bass = -1, -1, 3, 8, 10, 13, say = { 10, 1, 11, 1, 13, 4 } },
			{ bass = 3, 3, 7, 10, 12, 14 },
			{ bass = 2, 2, 7, 11, 14, 8, say = { 11, 1, 12, 1, 14, 4 } },
			{ bass = 3, 3, 7, 10, 12, 15, say = { 14, 1, 15, 1, 12, 1, 14, 4 } },
			{ bass = -1, -1, 3, 7, 13, 15 },
			{ bass = 1, 1, 5, 10, 12, 14, say = { 10, 1, 12, 1, 15, 4 } },
			{ bass = 4, 4, 7, 8, 11, 14, say = { 14, 1, 15, 0.5, 14, 0.5, 11, 4 } } } },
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
