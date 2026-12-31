--[[
	Sound recipes (src/sound/synth.lua renders them). There are no audio
	files: each sound is a few simple layers added together, worked out when
	the game starts. A recipe with an existing id replaces it, so a mod can
	change a sound the same way it changes a gun.

	sound {
	  id, gain = 0..1 (how loud, 0.8 if left out)
	  drive = 0 or more (pushes the layers together: louder, rougher)
	  vary = 0.06 (how far each take strays in pitch, length and level)
	  takes = 3 (how many takes are made; one is picked at random each time)
	  max = 6 (never longer than this many seconds)
	  layers = { ... } }

	  room = { seconds, how much, lp }   the space it goes off in, in stereo
	                  (about a third of the echo's full length)

	A layer:
	  wave   noise, crackle (random clicks, f of them a second), sine, tri,
	         saw, square, fm (metallic: ratio and index set how clangy,
	         indexDecay how fast it turns pure), or one of the two that do
	         most of the work for anything solid or electric:
	         ring   something struck: n resonances of a metal plate up from
	                f, the high ones dying first (damp), strike = how hard
	                the thing that hit it (Hz), burst = how long it touched,
	                tilt = how much weaker the high ones start. modes = {..}
	                gives your own set of ratios (a bell, a bar)
	         stack  n harmonics of a low note, slope = how fast they fall
	                away, voices and detune thicken it, fan lets them slide
	                apart, damp kills the high ones first, odd, stretch
	  f      pitch in Hz. { from, to, seconds } slides, as do the filters
	  lp, bp, hp   low-pass, band-pass or high-pass filter in Hz, q = how sharp
	  at     when it starts      a  fade in      h  hold      d  fade out
	  gain, drive, trem = { times a second, depth 0..1 }
	  rough = { times a second, depth 0..1 }   the level tears about at random
	  comb = { f, back, lp }   heard down a pipe f Hz long: noise comes out
	         with a note and its harmonics. back = how much rings on (0..0.95,
	         below 0 for a pipe shut at one end), lp = what the walls soak up
	  pan = -1..1, wide = true (each ear gets its own version)

	What keeps a sound from being a beep: never let one bare tone or a fast
	pitch slide be heard on its own above a few hundred Hz. Use a stack or a
	ring there, push it with drive (which adds harmonics), and give it time:
	a recorded gun takes 0.2 to 1 s to fall by 10 dB.
	What keeps them apart: each has one thing of its own (a gun its barrel,
	a hit its plate, a laser its hum). crackle is for rock; leave it there.

	Everything is written for scale 1 (a medium gun, a small ship). The game
	asks for other scales and pitch and length follow, so don't write a
	small, medium and large version of a sound.

	A weapon module picks its own firing sound with weapon.sound = id. Left
	out, it goes by the weapon's kind and ammo (src/sound.lua, Sound.fireSound).
]]

-- Weapons ---------------------------------------------------------------------

-- Autocannon: a clipped blast down a barrel (the comb gives it the barrel's
-- note and all its harmonics), then the bolt running home.
sound { id = "fire_gun", gain = 0.6, drive = 2, takes = 4, vary = 0.07, room = { 0.16, 0.3, 2600 }, layers = {
	{ wave = "noise", lp = { 11000, 2500, 0.004 }, d = 0.004, drive = 2, gain = 0.8 },
	{ wave = "noise", lp = { 5200, 420, 0.03 }, d = 0.05, drive = 5, gain = 0.8, wide = true },
	{ wave = "noise", lp = { 1500, 210, 0.05 }, h = 0.02, d = 0.05, drive = 6, gain = 0.8, comb = { 82, 0.72, 1400 } },
	{ wave = "stack", f = { 74, 47, 0.05 }, n = 7, slope = 1.3, voices = 1, h = 0.02, d = 0.05, drive = 3, gain = 0.55 },
	{ wave = "ring", f = 270, n = 26, d = 0.06, damp = 0.5, strike = 3200, at = 0.055, gain = 0.2, pan = 0.35 },
	{ wave = "ring", f = 205, n = 26, d = 0.07, damp = 0.5, strike = 2400, at = 0.1, gain = 0.16, pan = -0.2 },
} }

-- Explosive shells: mostly pressure. The breech closes after.
sound { id = "fire_artillery", gain = 0.85, drive = 3, vary = 0.08, room = { 0.4, 0.3, 1500 }, layers = {
	{ wave = "noise", lp = { 7000, 900, 0.01 }, d = 0.014, drive = 3, gain = 0.7 },
	{ wave = "noise", lp = { 1300, 120, 0.11 }, h = 0.08, d = 0.13, drive = 7, gain = 1, wide = true },
	{ wave = "noise", lp = { 420, 85, 0.2 }, h = 0.1, d = 0.2, drive = 6, gain = 0.8, comb = { 41, 0.6, 700 } },
	{ wave = "stack", f = { 52, 33, 0.12 }, n = 6, slope = 1.2, voices = 1, h = 0.06, d = 0.14, drive = 3, gain = 0.7 },
	{ wave = "ring", f = 92, n = 36, d = 0.16, damp = 0.6, strike = 1500, at = 0.36, gain = 0.2, pan = -0.3 },
	{ wave = "ring", f = 118, n = 36, d = 0.13, damp = 0.6, strike = 1900, at = 0.45, gain = 0.16, pan = 0.25 },
} }

-- Scatter shells: a handful of blasts spilling out across both ears.
sound { id = "fire_scatter", gain = 0.72, drive = 2.5, vary = 0.1, room = { 0.24, 0.32, 2800 }, layers = {
	{ wave = "noise", lp = { 8500, 700, 0.018 }, d = 0.022, drive = 5, gain = 0.8 },
	{ wave = "noise", lp = { 6500, 600, 0.02 }, at = 0.016, d = 0.024, drive = 5, gain = 0.7, pan = -0.7 },
	{ wave = "noise", lp = { 5600, 500, 0.02 }, at = 0.031, d = 0.026, drive = 5, gain = 0.7, pan = 0.7 },
	{ wave = "noise", lp = { 4600, 420, 0.03 }, at = 0.05, d = 0.03, drive = 5, gain = 0.6, pan = -0.4 },
	{ wave = "noise", lp = { 3600, 360, 0.03 }, at = 0.072, d = 0.04, drive = 5, gain = 0.5, pan = 0.4 },
	{ wave = "noise", lp = { 800, 130, 0.07 }, h = 0.05, d = 0.08, drive = 6, gain = 0.9, comb = { 58, -0.6, 900 } },
	{ wave = "ring", f = 150, n = 30, d = 0.08, damp = 0.55, strike = 2200, at = 0.27, gain = 0.2, pan = 0.3 },
	{ wave = "ring", f = 126, n = 30, d = 0.09, damp = 0.55, strike = 1800, at = 0.34, gain = 0.22, pan = 0.1 },
} }

-- Pulse laser: a capacitor bank let go at once. Forty harmonics of a low
-- hum, each sagging by its own amount, torn up by the arc; no one of them
-- stands out, so there's no "pew".
sound { id = "fire_pulse", gain = 0.5, drive = 2, takes = 4, vary = 0.05, room = { 0.3, 0.34, 3600 }, layers = {
	{ wave = "stack", f = { 131, 78, 0.09 }, n = 48, slope = 0.12, damp = 0.05, fan = 0.9, detune = 0.012, lp = { 7000, 1500, 0.1 }, h = 0.03, d = 0.1, rough = { 170, 0.6 }, drive = 2, gain = 1 },
	{ wave = "stack", f = { 74, 52, 0.1 }, n = 12, odd = true, slope = 0.6, voices = 1, h = 0.02, d = 0.045, drive = 4, gain = 0.38 },
	{ wave = "noise", bp = { 2600, 700, 0.05 }, q = 0.7, d = 0.05, rough = { 260, 1 }, drive = 3, gain = 0.45, wide = true },
	{ wave = "noise", lp = { 900, 160, 0.02 }, d = 0.03, drive = 4, gain = 0.7 },
} }

-- Missile: kicked out of the tube, then the motor lights.
sound { id = "fire_missile", gain = 0.6, drive = 1.2, layers = {
	{ wave = "sine", f = { 170, 55, 0.03 }, d = 0.036, gain = 0.62 },
	{ wave = "noise", bp = 1100, d = 0.012, gain = 0.6 },
	{ wave = "noise", bp = { 380, 2400, 0.16 }, q = 1.4, at = 0.05, a = 0.05, d = 0.2, gain = 0.9 },
	{ wave = "noise", lp = { 200, 900, 0.1 }, at = 0.05, a = 0.03, d = 0.22, drive = 2, gain = 0.5 },
} }

-- Torpedo: air slams it down a tube, the tube booms, and its drive takes hold.
sound { id = "fire_torpedo", gain = 0.8, drive = 2, vary = 0.06, room = { 0.38, 0.28, 1700 }, layers = {
	{ wave = "noise", lp = { 2400, 260, 0.05 }, d = 0.08, drive = 4, gain = 0.8, comb = { 46, 0.88, 1100 } },
	{ wave = "ring", f = 64, n = 40, d = 0.24, damp = 0.7, strike = 1300, gain = 0.5 },
	{ wave = "noise", bp = { 1700, 600, 0.2 }, q = 0.6, a = 0.015, d = 0.1, gain = 0.3, wide = true },
	{ wave = "stack", f = { 37, 58, 0.3 }, n = 30, slope = 0.9, voices = 3, detune = 0.012, lp = { 160, 800, 0.35 }, at = 0.12, a = 0.2, h = 0.1, d = 0.16, rough = { 38, 0.5 }, drive = 2, gain = 0.5 },
	{ wave = "noise", lp = { 240, 850, 0.3 }, at = 0.12, a = 0.18, h = 0.1, d = 0.2, drive = 2, gain = 0.45, wide = true },
} }

-- Drone: two latches let go, one each side, then its rotor catches.
sound { id = "fire_drone", gain = 0.5, drive = 1, vary = 0.06, room = { 0.14, 0.28, 3000 }, layers = {
	{ wave = "ring", f = 118, n = 46, d = 0.075, damp = 0.35, strike = 2300, tilt = -0.2, gain = 0.7, pan = -0.6 },
	{ wave = "ring", f = 97, n = 46, d = 0.085, damp = 0.35, strike = 1900, tilt = -0.2, at = 0.075, gain = 0.8, pan = 0.6 },
	{ wave = "noise", lp = { 700, 150, 0.02 }, d = 0.03, drive = 3, gain = 0.5 },
	{ wave = "noise", lp = 2200, at = 0.13, a = 0.08, h = 0.1, d = 0.12, rough = { 46, 0.9 }, gain = 0.5, comb = { 74, 0.82, 1800 } },
} }

-- Hits ------------------------------------------------------------------------

-- A round on armour plate: it bites, the plate booms, and forty resonances
-- of it die away, the high ones first.
sound { id = "hit_metal", gain = 0.52, drive = 2, takes = 5, vary = 0.16, room = { 0.13, 0.3, 3200 }, layers = {
	{ wave = "noise", lp = { 7000, 600, 0.008 }, d = 0.014, drive = 5, gain = 0.8 },
	{ wave = "ring", f = 83, n = 60, d = 0.13, damp = 0.3, strike = 2300, tilt = -0.35, burst = 0.005, drive = 1.5, gain = 0.85 },
	{ wave = "ring", f = 187, n = 40, d = 0.12, damp = 0.35, strike = 3600, tilt = 0, burst = 0.002, at = 0.004, gain = 0.3, wide = true },
	{ wave = "noise", lp = { 520, 110, 0.03 }, d = 0.04, drive = 5, gain = 0.65 },
} }

-- A round into rock: a dull thud and grit running off it. Nothing rings.
sound { id = "hit_rock", gain = 0.46, drive = 2, takes = 4, vary = 0.16, room = { 0.12, 0.2, 1300 }, layers = {
	{ wave = "noise", lp = { 2600, 260, 0.012 }, d = 0.03, drive = 5, gain = 1 },
	{ wave = "noise", lp = { 330, 90, 0.04 }, h = 0.01, d = 0.045, drive = 5, gain = 0.8 },
	{ wave = "noise", bp = { 1100, 500, 0.1 }, q = 1.1, at = 0.03, d = 0.075, rough = { 95, 1 }, gain = 0.5, wide = true },
	{ wave = "noise", bp = { 620, 340, 0.1 }, q = 1.4, at = 0.07, d = 0.09, rough = { 42, 1 }, gain = 0.4, pan = 0.4 },
} }

-- A laser on plate: metal boiling. It spits and gutters, and the plate
-- hums under it.
sound { id = "hit_burn", gain = 0.4, drive = 1.5, takes = 4, vary = 0.15, room = { 0.12, 0.22, 2600 }, layers = {
	{ wave = "noise", bp = { 3000, 1000, 0.07 }, q = 0.6, h = 0.02, d = 0.07, rough = { 130, 1 }, drive = 3, gain = 0.7, wide = true },
	{ wave = "noise", lp = { 900, 170, 0.03 }, d = 0.045, drive = 4, gain = 0.7 },
	{ wave = "ring", f = 96, n = 44, d = 0.11, damp = 0.4, strike = 1400, tilt = -0.1, burst = 0.02, gain = 0.45 },
} }

-- Two hulls meeting.
sound { id = "ram", gain = 0.85, drive = 3, takes = 4, vary = 0.12, layers = {
	{ wave = "noise", lp = { 1700, 220, 0.06 }, d = 0.13, drive = 4, gain = 1 },
	{ wave = "sine", f = { 95, 36, 0.05 }, d = 0.108, gain = 0.74 },
	{ wave = "fm", f = 183, ratio = 1.57, index = 4, indexDecay = 0.15, d = 0.28, gain = 0.35 },
	{ wave = "fm", f = 431, ratio = 1.41, index = 2, indexDecay = 0.1, at = 0.012, d = 0.16, gain = 0.16 },
	{ wave = "crackle", f = 120, bp = 1700, at = 0.05, d = 0.2, gain = 0.3 },
} }

-- Rock giving way: dry and gritty, with no ring to it.
sound { id = "rock_break", gain = 0.6, drive = 1.5, takes = 4, vary = 0.14, layers = {
	{ wave = "noise", lp = { 1500, 180, 0.07 }, d = 0.13, drive = 2, gain = 1 },
	{ wave = "sine", f = { 85, 38, 0.05 }, d = 0.078, gain = 0.5 },
	{ wave = "crackle", f = 170, bp = 950, q = 1.5, at = 0.02, d = 0.24, gain = 0.9 },
	{ wave = "crackle", f = 60, bp = 480, q = 2, at = 0.08, d = 0.32, gain = 0.8 },
} }

-- Explosions ------------------------------------------------------------------

-- One long push of pressure, clipped, falling into a rumble, with what's
-- left of the target coming down on either side.
sound { id = "explosion", gain = 0.88, drive = 3, takes = 4, vary = 0.1, room = { 0.5, 0.26, 1300 }, layers = {
	{ wave = "noise", lp = { 9000, 1200, 0.008 }, d = 0.012, drive = 4, gain = 0.6 },
	{ wave = "noise", lp = { 2300, 130, 0.12 }, h = 0.1, d = 0.17, drive = 7, gain = 1, wide = true },
	{ wave = "noise", lp = { 300, 62, 0.35 }, a = 0.015, h = 0.16, d = 0.3, drive = 6, gain = 1 },
	{ wave = "stack", f = { 47, 27, 0.2 }, n = 6, slope = 1.1, voices = 2, detune = 0.03, h = 0.08, d = 0.2, drive = 3, gain = 0.6 },
	{ wave = "noise", lp = { 900, 240, 0.4 }, at = 0.12, a = 0.08, d = 0.3, rough = { 17, 1 }, drive = 3, gain = 0.4, wide = true },
	{ wave = "ring", f = 143, n = 30, d = 0.1, damp = 0.6, strike = 1500, at = 0.42, gain = 0.07, pan = -0.8 },
	{ wave = "ring", f = 188, n = 30, d = 0.09, damp = 0.6, strike = 1700, at = 0.61, gain = 0.055, pan = 0.8 },
} }

-- Flak bursting: a hollow pop, then its own echo off to each side.
sound { id = "airburst", gain = 0.52, drive = 2.5, takes = 4, vary = 0.13, room = { 0.42, 0.4, 1900 }, layers = {
	{ wave = "noise", lp = { 6000, 500, 0.012 }, d = 0.022, drive = 6, gain = 0.9 },
	{ wave = "noise", lp = { 900, 150, 0.04 }, h = 0.01, d = 0.05, drive = 5, gain = 1, comb = { 88, -0.75, 1200 } },
	{ wave = "noise", lp = { 1500, 260, 0.03 }, at = 0.09, d = 0.045, drive = 3, gain = 0.22, pan = -0.9 },
	{ wave = "noise", lp = { 1200, 220, 0.03 }, at = 0.15, d = 0.05, drive = 3, gain = 0.17, pan = 0.9 },
} }

-- A ship coming apart: the blast, the reactor going inside it, then the
-- frame groaning as it tears and plates falling away around you.
sound { id = "ship_death", gain = 1, drive = 3, takes = 3, vary = 0.1, max = 6, room = { 0.7, 0.28, 1400 }, layers = {
	{ wave = "noise", lp = { 10000, 1500, 0.01 }, d = 0.014, drive = 4, gain = 0.6 },
	{ wave = "noise", lp = { 2600, 150, 0.14 }, h = 0.08, d = 0.16, drive = 7, gain = 0.9, wide = true },
	{ wave = "noise", lp = { 3200, 95, 0.2 }, at = 0.3, h = 0.14, d = 0.32, drive = 7, gain = 1, wide = true },
	{ wave = "noise", lp = { 260, 55, 0.5 }, h = 0.4, d = 0.42, drive = 6, gain = 0.9 },
	{ wave = "stack", f = { 44, 23, 0.4 }, n = 7, slope = 1.1, voices = 2, detune = 0.03, at = 0.28, h = 0.15, d = 0.3, drive = 3, gain = 0.6 },
	{ wave = "ring", f = { 39, 39, 1 }, n = 40, d = 0.75, damp = 0.45, strike = 750, tilt = 0.1, burst = 0.3, at = 0.35, rough = { 11, 0.8 }, drive = 3, gain = 0.42, wide = true },
	{ wave = "stack", f = { 83, 49, 0.9 }, n = 20, slope = 0.7, stretch = 0.004, voices = 2, detune = 0.03, bp = { 420, 190, 0.8 }, q = 1.6, at = 0.5, a = 0.3, h = 0.2, d = 0.3, rough = { 23, 0.9 }, drive = 3, gain = 0.4 },
	{ wave = "ring", f = 121, n = 34, d = 0.14, damp = 0.6, strike = 1500, at = 0.8, gain = 0.1, pan = -0.9 },
	{ wave = "ring", f = 87, n = 34, d = 0.18, damp = 0.6, strike = 1200, at = 1.12, gain = 0.1, pan = 0.8 },
	{ wave = "ring", f = 160, n = 34, d = 0.12, damp = 0.6, strike = 1700, at = 1.35, gain = 0.06, pan = -0.4 },
} }

-- Ship and station ------------------------------------------------------------

-- Something drawn into the hold: a hum closing in, and it lands.
sound { id = "pickup", gain = 0.36, drive = 0.8, vary = 0.04, room = { 0.13, 0.25, 1800 }, layers = {
	{ wave = "stack", f = { 82, 104, 0.05 }, n = 16, slope = 0.55, voices = 3, detune = 0.007, lp = { 350, 1100, 0.08 }, a = 0.07, d = 0.035, gain = 0.55 },
	{ wave = "ring", f = 91, n = 44, d = 0.08, damp = 0.4, strike = 1300, tilt = -0.2, at = 0.1, gain = 0.8 },
	{ wave = "noise", lp = { 600, 130, 0.03 }, at = 0.1, d = 0.035, drive = 4, gain = 0.55 },
} }

-- Out of the hold: the hatch kicks and the air goes with it.
sound { id = "eject", gain = 0.45, drive = 1.2, vary = 0.08, room = { 0.18, 0.25, 1700 }, layers = {
	{ wave = "ring", f = 82, n = 44, d = 0.09, damp = 0.4, strike = 1500, tilt = -0.2, gain = 0.7 },
	{ wave = "noise", lp = { 700, 120, 0.03 }, d = 0.045, drive = 4, gain = 0.7 },
	{ wave = "noise", lp = { 3400, 380, 0.13 }, at = 0.02, a = 0.012, d = 0.12, gain = 0.5, wide = true, comb = { 63, 0.55, 1500 } },
} }

-- Two clamps the size of doors, one each side, in a big dark room; then
-- the air comes in.
sound { id = "dock", gain = 0.75, drive = 2, vary = 0.05, max = 5, room = { 0.75, 0.42, 1500 }, layers = {
	{ wave = "ring", f = 47, n = 44, d = 0.42, damp = 0.5, strike = 1100, tilt = -0.05, burst = 0.012, drive = 1.5, gain = 0.8, pan = -0.4 },
	{ wave = "noise", lp = { 900, 90, 0.05 }, h = 0.02, d = 0.08, drive = 5, gain = 0.8 },
	{ wave = "ring", f = 61, n = 44, d = 0.36, damp = 0.5, strike = 1300, tilt = -0.05, burst = 0.01, drive = 1.5, at = 0.34, gain = 0.7, pan = 0.45 },
	{ wave = "noise", lp = { 700, 85, 0.05 }, at = 0.34, h = 0.01, d = 0.07, drive = 5, gain = 0.6 },
	{ wave = "ring", f = 176, n = 26, d = 0.06, damp = 0.5, strike = 2100, at = 0.52, gain = 0.12, pan = 0.5 },
	{ wave = "noise", lp = { 1900, 420, 0.5 }, at = 0.62, a = 0.12, h = 0.2, d = 0.22, rough = { 28, 0.45 }, gain = 0.17, wide = true, comb = { 52, 0.5, 1300 } },
} }

-- The other way round: the air goes, a motor strains, the clamps let go.
sound { id = "undock", gain = 0.7, drive = 1.8, vary = 0.05, max = 5, room = { 0.65, 0.38, 1500 }, layers = {
	{ wave = "noise", lp = { 500, 1700, 0.2 }, a = 0.05, h = 0.14, d = 0.07, rough = { 34, 0.5 }, gain = 0.22, wide = true, comb = { 52, 0.5, 1300 } },
	{ wave = "stack", f = { 48, 71, 0.15 }, n = 26, slope = 0.5, voices = 2, detune = 0.01, lp = { 260, 620, 0.2 }, at = 0.05, a = 0.12, h = 0.12, d = 0.03, rough = { 30, 0.5 }, drive = 2, gain = 0.4 },
	{ wave = "ring", f = 58, n = 44, d = 0.34, damp = 0.5, strike = 1300, tilt = -0.05, burst = 0.01, drive = 1.5, at = 0.33, gain = 0.7, pan = 0.4 },
	{ wave = "ring", f = 49, n = 44, d = 0.4, damp = 0.5, strike = 1100, tilt = -0.05, burst = 0.012, drive = 1.5, at = 0.43, gain = 0.8, pan = -0.4 },
	{ wave = "noise", lp = { 800, 85, 0.05 }, at = 0.43, h = 0.02, d = 0.08, drive = 5, gain = 0.8 },
	{ wave = "noise", bp = { 260, 700, 0.4 }, q = 0.7, at = 0.5, a = 0.3, d = 0.24, drive = 1, gain = 0.3, wide = true },
} }

-- The player's own hull is nearly gone: a klaxon, two low horns that don't
-- agree, bolted to a bulkhead.
sound { id = "alarm", gain = 0.42, drive = 2, vary = 0, takes = 1, room = { 0.2, 0.3, 1900 }, layers = {
	{ wave = "stack", f = { 96, 116, 0.03 }, n = 30, slope = 0.55, voices = 2, detune = 0.004, bp = { 520, 760, 0.08 }, q = 0.8, a = 0.02, h = 0.17, d = 0.025, drive = 3, gain = 0.8 },
	{ wave = "stack", f = { 104, 123, 0.03 }, n = 30, slope = 0.55, voices = 2, detune = 0.004, bp = 1250, q = 1.6, a = 0.02, h = 0.17, d = 0.02, drive = 2, gain = 0.4 },
	{ wave = "stack", f = 58, n = 8, slope = 0.8, voices = 1, a = 0.015, h = 0.17, d = 0.03, drive = 3, gain = 0.4 },
} }

-- Shot at while flying: a gate or mass driver letting go.
sound { id = "launch", gain = 0.95, drive = 2.5, vary = 0.04, takes = 2, layers = {
	{ wave = "sine", f = { 60, 25, 0.3 }, d = 0.3, gain = 0.93 },
	{ wave = "saw", f = { 55, 420, 0.35 }, lp = { 300, 3200, 0.3 }, a = 0.03, d = 0.3, gain = 0.5 },
	{ wave = "noise", bp = { 300, 2600, 0.35 }, a = 0.04, d = 0.4, gain = 1 },
} }

-- Screens ---------------------------------------------------------------------

sound { id = "ui_click", gain = 0.2, vary = 0.03, layers = {
	{ wave = "sine", f = { 1700, 900, 0.006 }, d = 0.008, gain = 1 },
	{ wave = "noise", bp = 3200, d = 0.003, gain = 0.6 },
} }

-- Windows are shutters: a relay drops and something heavy slides on a rail.
-- Shutting one runs it backwards.
sound { id = "ui_open", gain = 0.2, drive = 0.5, vary = 0.05, room = { 0.09, 0.22, 1700 }, layers = {
	{ wave = "ring", f = 112, n = 40, d = 0.028, damp = 0.35, strike = 1500, tilt = -0.1, gain = 0.8 },
	{ wave = "noise", lp = { 420, 1500, 0.06 }, a = 0.045, d = 0.022, gain = 0.45, wide = true, comb = { 88, 0.6, 1500 } },
	{ wave = "noise", lp = { 380, 120, 0.02 }, d = 0.02, drive = 3, gain = 0.5 },
} }

sound { id = "ui_close", gain = 0.2, drive = 0.5, vary = 0.05, room = { 0.09, 0.22, 1500 }, layers = {
	{ wave = "noise", lp = { 1500, 380, 0.03 }, a = 0.01, d = 0.022, gain = 0.4, wide = true, comb = { 80, 0.6, 1300 } },
	{ wave = "ring", f = 89, n = 40, d = 0.036, damp = 0.35, strike = 1250, tilt = -0.1, at = 0.05, gain = 0.8 },
	{ wave = "noise", lp = { 340, 100, 0.02 }, at = 0.05, d = 0.026, drive = 3, gain = 0.6 },
} }

-- A bell, but one that weighs a few tons, a long way down. modes: the notes
-- a cast bell really has, its hum below and its minor third in the middle.
sound { id = "notify", gain = 0.32, vary = 0.01, takes = 2, max = 4, room = { 0.6, 0.35, 1500 }, layers = {
	{ wave = "ring", f = 98, modes = { 1, 2, 2.4, 3, 4, 5.02, 5.35, 6.03, 8.1, 10.4, 11.3, 13.2 }, d = 0.55, damp = 0.5, strike = 1000, tilt = 0, burst = 0.012, gain = 0.9 },
	{ wave = "noise", lp = { 450, 140, 0.04 }, a = 0.004, d = 0.05, gain = 0.35 },
	{ wave = "stack", f = 98, n = 12, slope = 1.2, voices = 3, detune = 0.004, lp = { 200, 520, 0.2 }, a = 0.16, d = 0.2, gain = 0.3 },
} }

-- Someone opening a channel: a carrier hum locks on, with a voice's shape
-- in it but no words, chopped up by the scrambler.
sound { id = "comms", gain = 0.32, drive = 1.5, vary = 0.05, room = { 0.16, 0.25, 2200 }, layers = {
	{ wave = "noise", bp = { 700, 1500, 0.03 }, q = 1.2, a = 0.006, h = 0.03, d = 0.015, drive = 3, gain = 0.4 },
	{ wave = "stack", f = { 81, 92, 0.03 }, n = 34, slope = 0.4, voices = 1, bp = { 480, 820, 0.05 }, q = 2.2, at = 0.05, a = 0.01, h = 0.13, d = 0.015, rough = { 38, 1 }, drive = 3, gain = 0.7, pan = -0.2 },
	{ wave = "stack", f = { 81, 92, 0.03 }, n = 34, slope = 0.4, voices = 1, bp = { 1500, 1050, 0.06 }, q = 2.5, at = 0.05, a = 0.01, h = 0.13, d = 0.015, rough = { 31, 1 }, drive = 3, gain = 0.5, pan = 0.2 },
	{ wave = "noise", bp = { 1300, 800, 0.03 }, q = 1.2, at = 0.23, h = 0.05, d = 0.02, rough = { 60, 0.8 }, drive = 3, gain = 0.35, wide = true },
} }

-- Trade done: a heavy stamp, twice, and the works behind it turning over.
sound { id = "cash", gain = 0.36, drive = 1, vary = 0.04, room = { 0.22, 0.28, 1900 }, layers = {
	{ wave = "ring", f = 121, n = 44, d = 0.05, damp = 0.35, strike = 2100, tilt = -0.1, gain = 0.6, pan = -0.25 },
	{ wave = "noise", lp = { 500, 130, 0.02 }, d = 0.025, drive = 4, gain = 0.4 },
	{ wave = "noise", lp = 1300, at = 0.03, a = 0.02, h = 0.05, d = 0.012, rough = { 70, 1 }, gain = 0.3, comb = { 96, 0.7, 1500 } },
	{ wave = "ring", f = 79, n = 46, d = 0.1, damp = 0.4, strike = 1500, tilt = -0.2, at = 0.13, gain = 0.9, pan = 0.15 },
	{ wave = "noise", lp = { 560, 100, 0.03 }, at = 0.13, d = 0.045, drive = 5, gain = 0.6 },
	{ wave = "stack", f = 98, n = 10, slope = 1.1, voices = 3, detune = 0.005, lp = 620, at = 0.14, a = 0.05, d = 0.11, gain = 0.3 },
} }
