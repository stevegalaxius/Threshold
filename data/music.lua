--[[
	The music's moods (src/sound/music.lua plays them). There is no score:
	each mood is a handful of numbers, and the music is worked out from them
	as it plays, so it never loops. Where you are picks the mood
	(src/sound.lua), and one mood melts into the next over several seconds.

	  scale      the notes it may use, in semitones up from the key's root
	  chords     the scale steps its chords are built on, in the order they come
	  stack      the scale steps above a chord's root that make up the chord
	  change     seconds a chord lasts, at least and at most
	  pad        how loud the held chord is; bright: how far its filter opens (Hz)
	  drift      how far the pad's voices wander off pitch (cents)
	  low        the root an octave under the chord, how loud
	  lead       a slow bowed line over it: how loud, and a new note every
	             `gap` seconds at most (0: none)
	  pulse      a low gated note on every beat of `tempo`, how loud; `gate` is how
	             much of each step it holds (0..1); `accent` pattern, 1 per step
	  air        breath: filtered noise under it, how loud and how high (Hz)
	  tempo      steps a minute
]]
return {
	-- Out in open space: slow, wide, nearly still.
	space = {
		scale = { 0, 2, 3, 5, 7, 8, 10 },
		chords = { 0, 5, 2, 6, 3, 0, 4, 5 },
		stack = { 0, 2, 4, 6 },
		change = { 18, 30 },
		pad = 0.55, bright = 700, drift = 7,
		low = 0.35,
		lead = 0.3, gap = 14,
		pulse = 0, gate = 0.5, tempo = 60,
		air = 0.12, airAt = 900,
	},
	-- Docked: warmer and a little closer, a soft pulse under it like the
	-- station's own machinery keeping time.
	station = {
		scale = { 0, 2, 4, 5, 7, 9, 10 },
		chords = { 0, 3, 5, 4, 0, 6, 3, 4 },
		stack = { 0, 2, 4, 6, 8 },
		change = { 12, 20 },
		pad = 0.5, bright = 1100, drift = 4,
		low = 0.3,
		lead = 0.22, gap = 10,
		pulse = 0.18, gate = 0.35, tempo = 144,
		accent = { 1, 0.35, 0.6, 0.35 },
		air = 0.05, airAt = 1800,
	},
	-- A fight near you: the low pulse takes over, gated hard, and the pad
	-- goes dark and close.
	combat = {
		scale = { 0, 1, 3, 5, 7, 8, 10 },
		chords = { 0, 0, 5, 1, 0, 0, 6, 5 },
		stack = { 0, 2, 4 },
		change = { 6, 9 },
		pad = 0.45, bright = 520, drift = 10,
		low = 0.5,
		lead = 0, gap = 0,
		pulse = 0.55, gate = 0.55, tempo = 384,
		accent = { 1, 0.45, 0.7, 0.45, 0.9, 0.45, 0.7, 0.6 },
		air = 0.1, airAt = 2600,
	},
	-- A deadspace complex: no key to hold on to, voices a semitone apart,
	-- pulling slowly against each other.
	deadspace = {
		scale = { 0, 1, 3, 4, 6, 8, 9 },
		chords = { 0, 3, 1, 5, 2, 0 },
		stack = { 0, 1, 3, 5 },
		change = { 20, 34 },
		pad = 0.5, bright = 480, drift = 22,
		low = 0.4,
		lead = 0.2, gap = 18,
		pulse = 0, gate = 0.5, tempo = 60,
		air = 0.22, airAt = 500,
	},
}
