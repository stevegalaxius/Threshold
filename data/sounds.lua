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
	  seed = holds the takes to one rendering, for a sound picked by ear (with takes = 1)
	  max = 6 (never longer than this many seconds)
	  layers = { ... } }

	  big = true: a blast. Heard up front, over nearer small things,
	       anywhere on the screen, and muted hard by distance
	  muted = true: only the muting, for guns

	  lp = a low-pass on the whole thing, after drive. It takes the fizz off
	       a hard-driven sound, and the life too: use it sparingly
	  room = { seconds, how much, lp }   the space it goes off in, in stereo
	  shell = the same, but it rings like the inside of a hull. One sound
	          uses it (a round on armour). Two would be a tune

	A layer:
	  wave   noise, crackle (random clicks, f of them a second), sine, tri,
	         saw, square, fm (metallic: ratio and index set how clangy,
	         indexDecay how fast it turns pure), or one of these:
	         ring   something struck: n resonances of a metal plate up from
	                f, the high ones dying first (damp), strike = how hard
	                the thing that hit it (Hz), burst = how long it touched,
	                tilt = how much weaker the high ones start. modes = {..}
	                gives your own set of ratios (a bell, a bar)
	         grains many small scraps of noise, rate a second, each len
	                seconds long somewhere between lo and hi Hz: gravel, sizzle
	         stack  n harmonics of a low note, slope = how fast they fall
	                away, voices and detune thicken it, fan lets them slide
	                apart, damp kills the high ones first, odd, stretch.
	                wobble = { times a second, depth }: the pitch strays
	         shock  a blast as pressure: n jumps of it, len seconds each, over
	                spread seconds. roll = how much longer the late ones are,
	                soft = how fast they lose their edge. The base of any bang
	         beam   the beam laser (voices.lua) sinking away from the moment
	                it starts: on for h seconds, then out over d.
	                hit = 0..1, how much it is burning something
	         struck a real thing struck or set down: object = one of data/struck.lua
	                (latch, click, strap, crate, tray, knock, drop, door, sack,
	                plate, hull), pitch = 1 as measured, long = 1 (how long it rings), stray = how far takes differ,
	                from and upto = only what starts between those ms
	         tear   metal sticking and slipping, f times a second, strain =
	                how unevenly. Put it through something and it groans
	         fire   noise in some 25 bands, each with its own rise and fall:
	                shape = { { Hz, dB, a, h, d }, ... }, gusts = { dB, shared }
	  f      pitch in Hz. { from, to, seconds } slides, as do the filters
	  lp, bp, hp   low-pass, band-pass or high-pass filter in Hz, q = how sharp
	  at     when it starts      a  fade in      h  hold      d  fade out
	  tail = { seconds, share }   part of the fade that hangs on for longer
	  gain, drive, trem = { times a second, depth 0..1 }
	  rough = { times a second, depth 0..1 }   the level tears about at random
	  comb = { f, back, lp }   heard down a pipe f Hz long: noise comes out
	         with a note and its harmonics. back = how much rings on (0..0.95,
	         below 0 for a pipe shut at one end), lp = what the walls soak up
	  gate = { times a second, open at first, open at the end, seconds }
	         cut dead and let back at random, less and less of it
	  through = { f, n, d, damp, mix }   heard through something solid that it
	         shakes: n resonances up from f, dead in d seconds. 0.01 is a
	         latch, 0.035 a hull, 0.2 a gong
	  pan = -1..1, wide = true (each ear gets its own version)

	What went wrong before, so it needn't again (docs/sound.md has more):
	  beeps     one bare tone or a fast pitch slide on its own
	  bells     ring, comb or shell on everything. They all have notes of
	            their own, and so then does every sound
	  tinny     weight is 80 to 400 Hz, and a heavy sound needs some
	  underwater   a lid (lp) over a whole sound takes the snap off its front
	            with the fizz. What works is a deep kick, 10 to 20 ms of
	            snap at 1 to 3 kHz, and moving air: see fire_missile, ram,
	            rock_break. Distance does the dulling, not the recipe
	  taps      a blast that is loudest at the start and dies at once was
	            hit with a stick. Hold it (h), and let it be ragged (rough)
	  mud       everything between 250 and 1000 Hz. A blast is lows and highs
	  samey     give each its own rhythm, length and texture

	Everything is written for scale 1 (a medium gun, a small ship). The game
	asks for other scales and pitch and length follow, so don't write a
	small, medium and large version of a sound.

	A weapon module picks its own firing sound with weapon.sound = id. Left
	out, it goes by the weapon's kind and ammo (src/sound.lua, Sound.fireSound).
]]

-- Weapons ---------------------------------------------------------------------

-- Autocannon: a small sharp blast and a puff of gas.
sound { id = "fire_gun", gain = 0.72, muted = true, drive = 1.6, takes = 5, vary = 0.08, layers = {
	{ wave = "shock", len = 0.0024, n = 80, spread = 0.015, roll = 0.5, soft = 0.0008, gain = 1 },
	{ wave = "fire", shape = { { 60, -3, 0.001, 0.025, 0.05 }, { 140, 0, 0.001, 0.025, 0.045 }, { 500, -7, 0.001, 0.012, 0.03 }, { 2000, -9, 0.0005, 0.006, 0.03 }, { 9000, -14, 0.0005, 0.004, 0.022 } }, gusts = { 5, 0.8 }, gain = 0.7, wide = true },
} }

-- Explosive shells: a big one.
sound { id = "fire_artillery", gain = 0.92, muted = true, drive = 1.6, takes = 3, vary = 0.08, layers = {
	{ wave = "shock", len = 0.0055, n = 200, spread = 0.035, roll = 0.6, soft = 0.0009, gain = 1 },
	{ wave = "fire", shape = { { 40, -2, 0.002, 0.08, 0.14 }, { 90, 0, 0.002, 0.08, 0.12 }, { 300, -7, 0.001, 0.04, 0.1 }, { 1500, -12, 0.001, 0.02, 0.09 }, { 9000, -17, 0.001, 0.01, 0.06 } }, gusts = { 6, 0.85 }, gain = 0.75, wide = true },
} }

-- Scatter shells: one blast with a hundred ragged little ones round it.
sound { id = "fire_scatter", gain = 0.8, muted = true, drive = 1.8, takes = 4, vary = 0.1, layers = {
	{ wave = "shock", len = 0.0032, n = 60, spread = 0.02, roll = 0.5, soft = 0.0008, gain = 1 },
	{ wave = "shock", len = 0.0011, n = 110, spread = 0.028, roll = 0.6, soft = 0.0006, rest = 1.4, gain = 0.6, wide = true },
	{ wave = "fire", shape = { { 70, -2, 0.001, 0.03, 0.06 }, { 200, 0, 0.001, 0.03, 0.06 }, { 800, -6, 0.001, 0.025, 0.055 }, { 3000, -8, 0.0005, 0.02, 0.05 }, { 10000, -14, 0.0005, 0.01, 0.04 } }, gusts = { 8, 0.8 }, gain = 0.6, wide = true },
} }

-- Pulse laser: the beam laser, struck once and left to die. The buzz sinking
-- as its filter closes is what makes it a monitor degaussing, so let it hang on
-- under the next shot (a small one fires every 0.63 s): hurried out, it's lost.
sound { id = "fire_pulse", gain = 0.75, muted = true, takes = 4, vary = 0.04, layers = {
	{ wave = "beam", h = 0.6, d = 0.45, gain = 1 },
} }

-- Missile: kicked out of the tube, then the motor lights.
sound { id = "fire_missile", gain = 0.6, drive = 1.2, layers = {
	{ wave = "sine", f = { 170, 55, 0.03 }, d = 0.036, gain = 0.62 },
	{ wave = "noise", bp = 1100, d = 0.012, gain = 0.6 },
	{ wave = "noise", bp = { 380, 2400, 0.16 }, q = 1.4, at = 0.05, a = 0.05, d = 0.2, gain = 0.9 },
	{ wave = "noise", lp = { 200, 900, 0.1 }, at = 0.05, a = 0.03, d = 0.22, drive = 2, gain = 0.5 },
} }

-- Torpedo: a blast of air throws it out, there's a gap, and the motor lights
-- (the missile's motor, bigger).
sound { id = "fire_torpedo", gain = 0.78, drive = 1.2, layers = {
	{ wave = "noise", bp = { 3200, 1100, 0.09 }, q = 0.8, a = 0.002, d = 0.075, gain = 0.6, wide = true },
	{ wave = "sine", f = { 120, 42, 0.05 }, d = 0.07, gain = 0.85 },
	{ wave = "noise", bp = 700, d = 0.014, gain = 0.6 },
	{ wave = "noise", bp = 1300, at = 0.34, d = 0.009, gain = 0.5 },
	{ wave = "noise", bp = { 340, 2300, 0.2 }, q = 1.4, at = 0.36, a = 0.05, d = 0.3, gain = 0.95 },
	{ wave = "noise", lp = { 170, 850, 0.13 }, at = 0.36, a = 0.03, d = 0.34, drive = 2, gain = 0.65 },
} }

-- Drone: nothing is fired. Two latches let it go and it drifts out of its bay.
sound { id = "fire_drone", gain = 0.2, drive = 0.2, layers = {
	{ wave = "shock", len = 0.0005, n = 5, spread = 0.004, through = { 620, 14, 0.010, 0.4, 0.85 }, pan = -0.3, gain = 0.8 },
	{ wave = "shock", len = 0.0009, n = 6, spread = 0.006, at = 0.07, through = { 390, 16, 0.013, 0.4, 0.85 }, pan = 0.25, gain = 1 },
} }

-- Hits ------------------------------------------------------------------------

-- A round on armour plate: it bites, the plate booms, and forty resonances
-- of it die away, the high ones first.
sound { id = "hit_metal", gain = 0.52, drive = 2, takes = 5, vary = 0.16, shell = { 0.13, 0.3, 3200 }, layers = {
	{ wave = "noise", lp = { 7000, 600, 0.008 }, d = 0.014, drive = 5, gain = 0.8 },
	{ wave = "ring", f = 83, n = 60, d = 0.13, damp = 0.3, strike = 2300, tilt = -0.35, burst = 0.005, drive = 1.5, gain = 0.85 },
	{ wave = "ring", f = 187, n = 40, d = 0.12, damp = 0.35, strike = 3600, tilt = 0, burst = 0.002, at = 0.004, gain = 0.3, wide = true },
	{ wave = "noise", lp = { 520, 110, 0.03 }, d = 0.04, drive = 5, gain = 0.65 },
} }

-- A round into rock: a dull chop, and gravel running off it.
sound { id = "hit_rock", gain = 0.55, drive = 2, takes = 4, vary = 0.16, lp = { 1500, 800, 0.03 }, layers = {
	{ wave = "noise", lp = { 1300, 330, 0.012 }, d = 0.013, drive = 4, gain = 0.9 },
	{ wave = "noise", lp = 130, h = 0.008, d = 0.03, drive = 3, gain = 0.9 },
	{ wave = "grains", lo = 180, hi = 900, rate = 90, len = 0.006, at = 0.018, a = 0.012, h = 0.06, d = 0.11, gain = 0.6, wide = true },
} }

-- A laser cooking someone else's plate: only a sizzle. Light doesn't hit
-- anything, so there's no strike to it, and it fades in.
sound { id = "hit_burn", gain = 0.46, takes = 4, vary = 0.12, layers = {
	{ wave = "grains", lo = 500, hi = 3000, rate = 420, len = 0.003, a = 0.03, h = 0.16, d = 0.06, gain = 0.9, wide = true },
	{ wave = "fire", shape = { { 300, -8, 0.03, 0.15, 0.06 }, { 1200, 0, 0.03, 0.15, 0.06 }, { 5000, -6, 0.03, 0.15, 0.05 } }, gusts = { 9, 0.35 }, gain = 0.4, wide = true },
} }

-- A round on someone else's ship: a soft double thud, no metal in it.
sound { id = "hit_other", gain = 0.5, takes = 5, vary = 0.14, lp = 1100, layers = {
	{ wave = "noise", bp = { 900, 190, 0.035 }, q = 0.7, a = 0.006, d = 0.024, gain = 0.8, wide = true },
	{ wave = "noise", bp = 170, q = 0.8, at = 0.05, d = 0.022, drive = 2, gain = 0.6 },
} }

-- A round and a laser on your own ship: right by your ear, so crisp and thin
-- where a hit on someone else is dull (src/sound.lua, onHit).
sound { id = "hit_own", gain = 0.6, drive = 1.8, takes = 5, vary = 0.16, layers = {
	{ wave = "noise", hp = 1500, d = 0.005, drive = 3, gain = 0.8 },
	{ wave = "ring", f = 140, n = 60, d = 0.075, damp = 0.25, strike = 5200, tilt = -0.35, burst = 0.003, drive = 1.5, gain = 0.8 },
	{ wave = "noise", bp = { 2600, 900, 0.01 }, q = 0.7, d = 0.022, drive = 3, gain = 0.5 },
	{ wave = "noise", lp = 260, d = 0.02, drive = 3, gain = 0.35 },
} }

sound { id = "burn_own", gain = 0.42, takes = 4, vary = 0.12, layers = {
	{ wave = "grains", lo = 1800, hi = 9000, rate = 520, len = 0.0014, a = 0.03, h = 0.16, d = 0.06, gain = 0.9, wide = true },
	{ wave = "fire", shape = { { 900, -12, 0.03, 0.15, 0.05 }, { 3500, 0, 0.03, 0.15, 0.05 }, { 12000, -4, 0.03, 0.15, 0.04 } }, gusts = { 9, 0.35 }, gain = 0.4, wide = true },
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

-- An explosion: pressure (shock) and torn gas (fire). This is the blast right
-- on top of you. Nearly all of them are far off, and the mixer mutes those by
-- how far (big). Don't do it here with a closing filter (lp = { high, low,
-- fast }): that's a laser gun. Nor with a falling sine: that's an arcade.
sound { id = "explosion", gain = 0.97, big = true, drive = 1.2, takes = 4, vary = 0.1, layers = {
	{ wave = "shock", len = 0.0075, n = 340, spread = 0.075, roll = 0.7, soft = 0.0012, gain = 1 },
	{ wave = "fire", shape = { { 40, -1, 0.006, 0.26, 0.34 }, { 90, 0, 0.004, 0.24, 0.3 }, { 250, -7, 0.003, 0.12, 0.2 }, { 1000, -14, 0.002, 0.08, 0.16 }, { 4000, -14, 0.002, 0.06, 0.14 }, { 11000, -20, 0.002, 0.04, 0.1 } }, gusts = { 7, 0.85 }, gain = 0.85, wide = true },
} }

-- Flak bursting: a small one of those, and splinters.
sound { id = "airburst", gain = 0.68, drive = 0.8, takes = 4, vary = 0.13, layers = {
	{ wave = "shock", len = 0.0028, n = 70, spread = 0.018, roll = 0.5, soft = 0.001, gain = 1 },
	{ wave = "fire", shape = { { 80, -4, 0.002, 0.03, 0.05 }, { 200, 0, 0.002, 0.03, 0.06 }, { 1000, -9, 0.001, 0.02, 0.06 }, { 4000, -11, 0.001, 0.015, 0.07 }, { 11000, -18, 0.001, 0.01, 0.05 } }, gusts = { 7, 0.85 }, gain = 0.6, wide = true },
	{ wave = "shock", len = 0.0004, n = 14, spread = 0.09, at = 0.05, roll = 0.2, soft = 0, through = { 700, 18, 0.006, 0.3, 0.6 }, gain = 0.2, wide = true },
} }

-- A ship coming apart, the same way: longer, and its plates tumble away.
sound { id = "ship_death", gain = 1, big = true, drive = 1.2, takes = 2, vary = 0.1, max = 6, layers = {
	{ wave = "shock", len = 0.009, n = 460, spread = 0.11, roll = 0.7, soft = 0.0012, gain = 1 },
	{ wave = "fire", shape = { { 40, -1, 0.006, 0.6, 0.5 }, { 90, 0, 0.004, 0.55, 0.45 }, { 250, -7, 0.003, 0.3, 0.3 }, { 1000, -14, 0.002, 0.2, 0.26 }, { 4000, -14, 0.002, 0.16, 0.24 }, { 11000, -20, 0.002, 0.1, 0.16 } }, gusts = { 7, 0.85 }, gain = 0.9, wide = true },
	{ wave = "shock", len = 0.0012, n = 40, spread = 0.35, at = 0.14, roll = 0.4, soft = 0.0002, through = { 170, 34, 0.025, 0.35, 0.8 }, gain = 0.3, wide = true },
} }

-- Ship and station ------------------------------------------------------------

-- Into the hold, by how big it is (Sound.cargo): one latch, lower, longer and
-- louder the bigger it is, and nothing laid over it: a shared knock on top was
-- all you heard. Quiet: you hear these a lot.
sound { id = "pickup_tiny", gain = 0.19, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "latch", from = 27, pitch = 1, long = 1, gain = 1 },
} }
sound { id = "pickup_small", gain = 0.22, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "latch", from = 27, pitch = 0.74, long = 1.25, gain = 1 },
} }
sound { id = "pickup_medium", gain = 0.26, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "latch", from = 27, pitch = 0.55, long = 1.6, gain = 1 },
} }
sound { id = "pickup_large", gain = 0.3, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "latch", from = 27, pitch = 0.4, long = 2.1, gain = 1 },
} }

-- Out of the hold: a strap let go, in the same four sizes.
sound { id = "eject_tiny", gain = 0.21, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "strap", pitch = 1.3, hp = 1000, long = 0.8, gain = 1 },
} }
sound { id = "eject_small", gain = 0.25, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "strap", pitch = 1, long = 1, gain = 1 },
} }
sound { id = "eject_medium", gain = 0.29, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "strap", pitch = 0.76, long = 1.25, gain = 1 },
} }
sound { id = "eject_large", gain = 0.34, takes = 4, vary = 0.04, layers = {
	{ wave = "struck", object = "strap", pitch = 0.57, long = 1.6, gain = 1 },
} }

-- Docking is the airlock: the air goes across, two bolts draw, left and right,
-- and a motor runs the door back against its stop. A motor is a pitched thing,
-- harmonics of one shaft with the gear teeth eleven to a turn on top; filtered
-- noise in its place was only wind. seed holds it to the one take that was
-- picked by ear; in others the bolts come out weak.
sound { id = "dock", gain = 0.66, drive = 0.4, takes = 1, seed = 9064, vary = 0.05, max = 5, layers = {
	{ wave = "fire", shape = { { 200, -12, 0.004, 0.1, 0.12 }, { 1000, 0, 0.003, 0.16, 0.12 }, { 4000, -4, 0.002, 0.2, 0.1 }, { 11000, -10, 0.002, 0.16, 0.08 } }, gusts = { 5, 0.5 }, gain = 0.03, wide = true },
	{ wave = "shock", len = 0.0020, n = 7, spread = 0.008, at = 0.36, through = { 190, 22, 0.022, 0.4, 0.75 }, gain = 0.6, pan = -0.5 },
	{ wave = "shock", len = 0.0022, n = 7, spread = 0.008, at = 0.47, through = { 165, 22, 0.022, 0.4, 0.75 }, gain = 0.65, pan = 0.5 },
	{ wave = "shock", len = 0.009, n = 12, spread = 0.03, at = 1.12, soft = 0.03, through = { 55, 24, 0.05, 0.5, 0.5 }, gain = 1 },
	{ wave = "tear", f = { 75, 22, 0.25 }, strain = 0.9, at = 1.14, a = 0.05, h = 0.15, d = 0.18, through = { 150, 26, 0.03, 0.4, 0.9 }, gain = 0.3, wide = true },
	{ wave = "stack", f = { 38, 96, 0.1 }, n = 28, slope = 0.9, voices = 1, detune = 0, wobble = { 14, 0.012 }, trem = { 24, 0.25 }, lp = 1900, at = 0.56, a = 0.03, h = 0.53, d = 0.012, gain = 0.02 },
	{ wave = "stack", f = { 418, 1056, 0.1 }, n = 5, slope = 1.2, voices = 1, detune = 0, wobble = { 14, 0.012 }, trem = { 24, 0.35 }, lp = 3200, at = 0.56, a = 0.05, h = 0.51, d = 0.012, gain = 0.0044 },
} }

-- Undocking is only the air and the door. The two bolts are silent (they were
-- cut by ear) but stay in the recipe: without their rolls of the dice the door
-- would be another door.
sound { id = "undock", gain = 0.46, drive = 0.4, takes = 1, seed = 9064, vary = 0.05, max = 5, layers = {
	{ wave = "fire", shape = { { 200, -12, 0.004, 0.1, 0.12 }, { 1000, 0, 0.003, 0.16, 0.12 }, { 4000, -4, 0.002, 0.2, 0.1 }, { 11000, -10, 0.002, 0.16, 0.08 } }, gusts = { 5, 0.5 }, gain = 0.03, wide = true },
	{ wave = "shock", len = 0.0020, n = 7, spread = 0.008, at = 0.36, through = { 190, 22, 0.022, 0.4, 0.75 }, gain = 0 },
	{ wave = "shock", len = 0.0022, n = 7, spread = 0.008, at = 0.47, through = { 165, 22, 0.022, 0.4, 0.75 }, gain = 0 },
	{ wave = "shock", len = 0.009, n = 12, spread = 0.03, at = 0.62, soft = 0.03, through = { 55, 24, 0.05, 0.5, 0.5 }, gain = 1 },
	{ wave = "tear", f = { 75, 22, 0.25 }, strain = 0.9, at = 0.64, a = 0.05, h = 0.15, d = 0.18, through = { 150, 26, 0.03, 0.4, 0.9 }, gain = 0.3, wide = true },
} }

-- Around a station, and on a cooling hull (data/ambience.lua says where and how
-- often). Always far off, so the mixer dulls them and fills in the echo. Made
-- of the parts of the airlock and the cargo sounds.
-- A door down the corridor: its motor, then the stop.
sound { id = "amb_door", gain = 0.5, drive = 0.4, takes = 3, vary = 0.08, layers = {
	{ wave = "stack", f = { 40, 92, 0.15 }, n = 26, slope = 0.9, voices = 1, detune = 0, wobble = { 14, 0.012 }, trem = { 24, 0.25 }, lp = 1800, a = 0.05, h = 0.7, d = 0.03, gain = 0.3 },
	{ wave = "stack", f = { 440, 1012, 0.15 }, n = 4, slope = 1.3, voices = 1, detune = 0, wobble = { 14, 0.012 }, trem = { 24, 0.35 }, lp = 2800, a = 0.07, h = 0.68, d = 0.03, gain = 0.05 },
	{ wave = "shock", len = 0.009, n = 12, spread = 0.03, at = 0.78, soft = 0.03, through = { 55, 24, 0.05, 0.5, 0.5 }, gain = 1 },
} }
-- Two bolts going home.
sound { id = "amb_bolts", gain = 0.5, drive = 0.4, takes = 3, vary = 0.08, layers = {
	{ wave = "shock", len = 0.0020, n = 7, spread = 0.008, through = { 190, 22, 0.022, 0.4, 0.75 }, gain = 0.8, pan = -0.4 },
	{ wave = "shock", len = 0.0022, n = 7, spread = 0.008, at = 0.16, through = { 165, 22, 0.022, 0.4, 0.75 }, gain = 1, pan = 0.4 },
} }
-- A load set down: the crate, then whatever was on top of it.
sound { id = "amb_load", gain = 0.55, takes = 4, vary = 0.1, layers = {
	{ wave = "struck", object = "drop", pitch = 0.6, long = 1.3, gain = 1 },
	{ wave = "struck", object = "crate", at = 0.07, pitch = 0.5, from = 30, long = 1.4, gain = 0.7 },
	{ wave = "struck", object = "strap", at = 0.5, pitch = 0.7, gain = 0.25 },
} }
-- A hoist: a long pull on a heavy motor, and the brake.
sound { id = "amb_hoist", gain = 0.45, drive = 0.4, takes = 3, vary = 0.1, max = 6, layers = {
	{ wave = "stack", f = { 44, 61, 0.5 }, n = 30, slope = 0.8, voices = 2, detune = 0.004, wobble = { 9, 0.01 }, trem = { 15, 0.3 }, lp = 1500, a = 0.2, h = 2.1, d = 0.12, gain = 0.5 },
	{ wave = "stack", f = { 528, 732, 0.5 }, n = 4, slope = 1.2, voices = 1, detune = 0, wobble = { 9, 0.01 }, trem = { 15, 0.4 }, lp = 2600, a = 0.25, h = 2.05, d = 0.1, gain = 0.07 },
	{ wave = "struck", object = "latch", at = 2.42, pitch = 0.38, from = 27, long = 1.8, gain = 0.8 },
} }
-- A press: it comes down, holds, and lets its air go.
sound { id = "amb_press", gain = 0.6, drive = 0.5, takes = 3, vary = 0.06, layers = {
	{ wave = "shock", len = 0.014, n = 14, spread = 0.04, soft = 0.03, through = { 48, 24, 0.06, 0.5, 0.5 }, gain = 1 },
	{ wave = "struck", object = "crate", at = 0.01, pitch = 0.42, from = 30, long = 1.3, gain = 0.35 },
	{ wave = "fire", shape = { { 300, -8, 0.02, 0.2, 0.2 }, { 1200, 0, 0.01, 0.25, 0.25 }, { 4000, -8, 0.01, 0.2, 0.2 } }, gusts = { 4, 0.5 }, at = 0.6, gain = 0.1, wide = true },
} }
-- A line bled off.
sound { id = "amb_air", gain = 0.35, takes = 3, vary = 0.12, layers = {
	{ wave = "fire", shape = { { 250, -10, 0.02, 0.5, 0.5 }, { 1000, 0, 0.01, 0.6, 0.6 }, { 3800, -5, 0.01, 0.5, 0.5 }, { 9000, -14, 0.01, 0.4, 0.3 } }, gusts = { 4, 0.5 }, gain = 0.5, wide = true },
	{ wave = "struck", object = "latch", at = 1.1, pitch = 0.6, from = 27, gain = 0.3 },
} }
-- Somebody running a bolt down: the ratchet, uneven, and the last quarter turn.
sound { id = "amb_wrench", gain = 0.4, takes = 4, vary = 0.1, layers = {
	{ wave = "struck", object = "latch", pitch = 0.95, from = 27, upto = 70, gain = 0.6 },
	{ wave = "struck", object = "latch", at = 0.13, pitch = 0.97, from = 27, upto = 70, gain = 0.5 },
	{ wave = "struck", object = "latch", at = 0.27, pitch = 0.94, from = 27, upto = 70, gain = 0.65 },
	{ wave = "struck", object = "latch", at = 0.39, pitch = 0.98, from = 27, upto = 70, gain = 0.55 },
	{ wave = "struck", object = "latch", at = 0.54, pitch = 0.95, from = 27, upto = 70, gain = 0.6 },
	{ wave = "struck", object = "latch", at = 0.95, pitch = 0.62, from = 27, long = 1.5, gain = 1 },
} }
-- The hull taking up the heat, or losing it: one dry tick.
sound { id = "amb_tick", gain = 0.3, takes = 5, vary = 0.2, layers = {
	{ wave = "struck", object = "knock", pitch = 1.5, long = 0.7, gain = 1 },
	{ wave = "shock", len = 0.001, n = 3, spread = 0.004, through = { 240, 20, 0.03, 0.5, 0.8 }, gain = 0.5 },
} }
-- The frame settling, a long way aft: a soft blow, and the plates it runs through.
sound { id = "amb_hull", gain = 0.5, takes = 4, vary = 0.12, max = 5, layers = {
	{ wave = "shock", len = 0.012, n = 9, spread = 0.03, soft = 0.03, through = { 62, 9, 0.16, 0.6, 0.6 }, gain = 0.9 },
	{ wave = "struck", object = "hull", pitch = 0.42, long = 2.4, gain = 0.6 },
} }
-- A relay somewhere behind the panels: over, and back.
sound { id = "amb_relay", gain = 0.3, takes = 4, vary = 0.12, layers = {
	{ wave = "struck", object = "latch", pitch = 0.8, from = 27, upto = 70, gain = 0.8, pan = -0.2 },
	{ wave = "struck", object = "latch", at = 0.62, pitch = 0.72, from = 27, upto = 70, gain = 0.6, pan = -0.2 },
} }
-- The frame giving a little under the push: one short stick and slip, and the
-- bolt that lets it.
sound { id = "amb_creak", gain = 0.36, takes = 6, vary = 0.2, max = 3, layers = {
	{ wave = "tear", f = { 34, 21, 0.2 }, strain = 1, a = 0.09, h = 0.16, d = 0.16, through = { 170, 22, 0.05, 0.5, 0.9 }, gain = 0.8 },
	{ wave = "shock", len = 0.0016, n = 4, spread = 0.006, at = 0.4, through = { 210, 20, 0.04, 0.5, 0.8 }, gain = 0.35 },
} }
-- Somebody walking by on a grating, seven steps and never quite even.
sound { id = "amb_steps", gain = 0.42, takes = 4, vary = 0.1, max = 6, layers = {
	{ wave = "struck", object = "knock", pitch = 0.62, gain = 0.5, pan = -0.5 },
	{ wave = "struck", object = "tray", pitch = 0.5, gain = 0.14, pan = -0.5 },
	{ wave = "struck", object = "knock", at = 0.56, pitch = 0.57, gain = 0.6, pan = -0.35 },
	{ wave = "struck", object = "knock", at = 1.10, pitch = 0.63, gain = 0.66, pan = -0.18 },
	{ wave = "struck", object = "tray", at = 1.10, pitch = 0.47, gain = 0.16, pan = -0.18 },
	{ wave = "struck", object = "knock", at = 1.67, pitch = 0.58, gain = 0.7, pan = 0 },
	{ wave = "struck", object = "knock", at = 2.21, pitch = 0.61, gain = 0.62, pan = 0.18 },
	{ wave = "struck", object = "tray", at = 2.21, pitch = 0.52, gain = 0.14, pan = 0.18 },
	{ wave = "struck", object = "knock", at = 2.79, pitch = 0.56, gain = 0.5, pan = 0.35 },
	{ wave = "struck", object = "knock", at = 3.33, pitch = 0.62, gain = 0.36, pan = 0.5 },
} }
-- Somebody light, in a hurry, and gone.
sound { id = "amb_hurry", gain = 0.36, takes = 3, vary = 0.1, max = 4, layers = {
	{ wave = "struck", object = "knock", pitch = 0.9, gain = 0.4, pan = 0.6 },
	{ wave = "struck", object = "knock", at = 0.27, pitch = 0.84, gain = 0.52, pan = 0.42 },
	{ wave = "struck", object = "knock", at = 0.52, pitch = 0.92, gain = 0.62, pan = 0.24 },
	{ wave = "struck", object = "tray", at = 0.52, pitch = 0.6, gain = 0.1, pan = 0.24 },
	{ wave = "struck", object = "knock", at = 0.80, pitch = 0.85, gain = 0.7, pan = 0.05 },
	{ wave = "struck", object = "knock", at = 1.05, pitch = 0.9, gain = 0.62, pan = -0.14 },
	{ wave = "struck", object = "knock", at = 1.33, pitch = 0.83, gain = 0.5, pan = -0.33 },
	{ wave = "struck", object = "tray", at = 1.33, pitch = 0.56, gain = 0.09, pan = -0.33 },
	{ wave = "struck", object = "knock", at = 1.58, pitch = 0.9, gain = 0.36, pan = -0.5 },
	{ wave = "struck", object = "knock", at = 1.86, pitch = 0.86, gain = 0.22, pan = -0.65 },
} }
-- A chair pushed back on a steel floor, and whoever it was standing up.
sound { id = "amb_chair", gain = 0.34, takes = 5, vary = 0.14, max = 3, layers = {
	{ wave = "tear", f = { 130, 90, 0.2 }, strain = 1, a = 0.03, h = 0.22, d = 0.08, through = { 310, 18, 0.02, 0.5, 0.8 }, gain = 0.45 },
	{ wave = "grains", lo = 400, hi = 1900, rate = 160, len = 0.004, a = 0.03, h = 0.24, d = 0.07, gain = 0.35 },
	{ wave = "struck", object = "knock", at = 0.36, pitch = 0.75, gain = 0.5 },
	{ wave = "struck", object = "knock", at = 0.82, pitch = 0.58, gain = 0.55, pan = 0.1 },
	{ wave = "struck", object = "knock", at = 1.31, pitch = 0.62, gain = 0.45, pan = 0.2 },
} }
-- A cupboard: the catch, something taken out, and it is shut again.
sound { id = "amb_cupboard", gain = 0.4, takes = 4, vary = 0.14, max = 4, layers = {
	{ wave = "struck", object = "latch", pitch = 0.95, from = 27, upto = 80, gain = 0.5 },
	{ wave = "struck", object = "tray", at = 0.55, pitch = 1.2, gain = 0.25 },
	{ wave = "struck", object = "crate", at = 1.25, pitch = 0.95, from = 30, gain = 0.7 },
	{ wave = "struck", object = "latch", at = 1.31, pitch = 0.8, from = 27, upto = 90, gain = 0.5 },
} }
-- A loaded cart over the joints in the deck: each goes under both its axles.
sound { id = "amb_cart", gain = 0.44, takes = 4, vary = 0.1, max = 5, layers = {
	{ wave = "grains", lo = 90, hi = 520, rate = 60, len = 0.014, a = 0.5, h = 1.9, d = 0.5, gain = 0.5, pan = 0 },
	{ wave = "struck", object = "drop", at = 0.35, pitch = 0.7, gain = 0.4, pan = -0.4 },
	{ wave = "struck", object = "drop", at = 0.53, pitch = 0.64, gain = 0.36, pan = -0.4 },
	{ wave = "struck", object = "drop", at = 1.22, pitch = 0.72, gain = 0.6, pan = 0 },
	{ wave = "struck", object = "strap", at = 1.24, pitch = 0.8, gain = 0.14, pan = 0 },
	{ wave = "struck", object = "drop", at = 1.40, pitch = 0.66, gain = 0.52, pan = 0 },
	{ wave = "struck", object = "drop", at = 2.12, pitch = 0.7, gain = 0.4, pan = 0.4 },
	{ wave = "struck", object = "drop", at = 2.31, pitch = 0.65, gain = 0.34, pan = 0.4 },
} }
-- A lift going past: its motor pulling, the rollers on the rail, and the stop.
sound { id = "amb_lift", gain = 0.42, drive = 0.3, takes = 3, vary = 0.08, max = 6, layers = {
	{ wave = "stack", f = 52, n = 26, slope = 0.9, voices = 1, detune = 0, wobble = { 11, 0.014 }, trem = { 17, 0.35 }, lp = 1100, a = 0.7, h = 1.9, d = 0.2, gain = 0.28 },
	{ wave = "grains", lo = 140, hi = 900, rate = 44, len = 0.01, a = 0.7, h = 1.9, d = 0.2, gain = 0.5, wide = true },
	{ wave = "struck", object = "latch", at = 1.1, pitch = 0.5, from = 27, upto = 80, gain = 0.25 },
	{ wave = "struck", object = "latch", at = 1.9, pitch = 0.52, from = 27, upto = 80, gain = 0.3 },
	{ wave = "shock", len = 0.01, n = 9, spread = 0.03, at = 2.95, soft = 0.03, through = { 70, 20, 0.05, 0.5, 0.5 }, gain = 0.9 },
} }
-- A galley: a tray down, something off it, a crate pushed along.
sound { id = "amb_galley", gain = 0.4, takes = 4, vary = 0.14, max = 4, layers = {
	{ wave = "struck", object = "tray", pitch = 0.9, gain = 0.8, pan = -0.2 },
	{ wave = "struck", object = "knock", at = 0.31, pitch = 1.1, gain = 0.45, pan = 0.1 },
	{ wave = "struck", object = "tray", at = 0.92, pitch = 1.15, gain = 0.4, pan = 0.2 },
	{ wave = "struck", object = "drop", at = 1.5, pitch = 0.9, gain = 0.45, pan = 0 },
} }
-- A pipe knocking as the hot water reaches it. Dull: let it ring and it is a note.
sound { id = "amb_pipe", gain = 0.42, takes = 4, vary = 0.14, max = 4, layers = {
	{ wave = "struck", object = "drop", pitch = 1, long = 0.6, gain = 0.8 },
	{ wave = "struck", object = "drop", at = 0.34, pitch = 1.04, long = 0.6, gain = 0.5 },
	{ wave = "struck", object = "drop", at = 0.61, pitch = 0.97, long = 0.6, gain = 0.65 },
	{ wave = "struck", object = "drop", at = 1.22, pitch = 1.02, long = 0.6, gain = 0.3 },
} }
-- A scanner: the lid down, the belt drags something through on its rollers,
-- and the lid up.
sound { id = "amb_scan", gain = 0.42, drive = 0.4, takes = 3, vary = 0.08, max = 5, layers = {
	{ wave = "struck", object = "crate", pitch = 0.7, from = 30, gain = 0.7 },
	{ wave = "stack", f = { 40, 62, 0.15 }, n = 26, slope = 0.9, voices = 1, detune = 0, wobble = { 14, 0.014 }, trem = { 22, 0.4 }, lp = 1500, at = 0.2, a = 0.08, h = 1.3, d = 0.06, gain = 0.26 },
	{ wave = "grains", lo = 250, hi = 1600, rate = 38, len = 0.006, at = 0.22, a = 0.1, h = 1.25, d = 0.08, gain = 0.5 },
	{ wave = "struck", object = "latch", at = 1.68, pitch = 0.5, from = 27, gain = 0.8 },
	{ wave = "struck", object = "door", at = 1.78, pitch = 1.1, long = 0.8, gain = 0.4 },
} }
-- A barrier: the bolt drawn, a short heavy pull, and it lands in its stop.
sound { id = "amb_gate", gain = 0.52, drive = 0.5, takes = 3, vary = 0.08, max = 4, layers = {
	{ wave = "shock", len = 0.0022, n = 7, spread = 0.008, through = { 150, 22, 0.03, 0.4, 0.7 }, gain = 0.8 },
	{ wave = "stack", f = 58, n = 26, slope = 0.8, voices = 1, detune = 0, wobble = { 12, 0.012 }, trem = { 19, 0.35 }, lp = 1400, at = 0.22, a = 0.05, h = 0.62, d = 0.04, gain = 0.36 },
	{ wave = "struck", object = "door", at = 0.9, pitch = 0.7, long = 1.4, gain = 1 },
} }
-- A bag up on the counter, its straps after it.
sound { id = "amb_bag", gain = 0.5, takes = 4, vary = 0.12, max = 3, layers = {
	{ wave = "struck", object = "sack", pitch = 0.8, gain = 1 },
	{ wave = "struck", object = "strap", at = 0.16, pitch = 0.9, gain = 0.3 },
	{ wave = "struck", object = "latch", at = 0.95, pitch = 0.9, from = 27, upto = 90, gain = 0.25 },
} }
-- The player's own hull is nearly gone: a klaxon, its motor winding up and
-- running down behind a horn (the three bands are the horn's own notes).
sound { id = "alarm", gain = 0.46, drive = 1.5, vary = 0, takes = 1, lp = 2600, layers = {
	{ wave = "stack", f = { 95, 212, 0.07 }, n = 32, slope = 0.3, voices = 2, wobble = { 60, 0.03 }, bp = 520, q = 1, a = 0.012, h = 0.25, d = 0.014, trem = { 38, 0.3 }, drive = 3, gain = 0.8 },
	{ wave = "stack", f = { 95, 212, 0.07 }, n = 32, slope = 0.3, voices = 2, wobble = { 60, 0.03 }, bp = 1050, q = 2.2, a = 0.012, h = 0.25, d = 0.014, trem = { 38, 0.3 }, drive = 3, gain = 0.55 },
	{ wave = "stack", f = { 95, 212, 0.07 }, n = 32, slope = 0.3, voices = 2, wobble = { 60, 0.03 }, bp = 1750, q = 3, a = 0.012, h = 0.25, d = 0.014, trem = { 38, 0.3 }, drive = 3, gain = 0.25 },
	{ wave = "stack", f = { 205, 120, 0.05 }, n = 32, slope = 0.3, voices = 2, wobble = { 60, 0.03 }, at = 0.262, bp = 520, q = 1, a = 0.006, h = 0.06, d = 0.03, trem = { 38, 0.3 }, drive = 3, gain = 0.6 },
	{ wave = "noise", bp = 700, q = 0.6, a = 0.012, h = 0.28, d = 0.014, trem = { 23, 0.9 }, drive = 2, gain = 0.2 },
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

-- A window is a screen waking: a relay, and a brush of static behind it. To
-- shut, the static is pulled back in and the relay drops.
sound { id = "ui_open", gain = 0.17, vary = 0.03, layers = {
	{ wave = "struck", object = "latch", pitch = 0.62, from = 27, gain = 0.7 },
	{ wave = "noise", bp = { 900, 2600, 0.05 }, q = 0.6, at = 0.012, a = 0.01, h = 0.03, d = 0.03, gate = { 70, 0.5, 0.6, 0.5 }, gain = 0.12, wide = true },
} }

sound { id = "ui_close", gain = 0.17, vary = 0.03, layers = {
	{ wave = "noise", bp = { 2600, 700, 0.04 }, q = 0.6, a = 0.012, h = 0.025, d = 0.012, gate = { 70, 0.5, 0.6, 0.5 }, gain = 0.12, wide = true },
	{ wave = "struck", object = "latch", at = 0.06, pitch = 0.45, from = 27, gain = 0.8 },
} }

-- A message on a pocket radio: squelch, three quick notes from a small hard
-- speaker, squelch. A nod to the PDA in S.T.A.L.K.E.R.
sound { id = "message", gain = 0.17, vary = 0.02, lp = 4200, layers = {
	{ wave = "noise", bp = 1900, q = 0.7, at = 0, a = 0.002, h = 0.05, d = 0.012, rough = { 120, 0.95 }, drive = 2, gain = 0.35 },
	{ wave = "stack", f = 820, n = 7, slope = 0.8, voices = 1, detune = 0, wobble = { 140, 0.012 }, at = 0.07, a = 0.002, h = 0.035, d = 0.005, bp = 1650, q = 0.6, drive = 2, rough = { 160, 0.35 }, gain = 0.5 },
	{ wave = "stack", f = 615, n = 7, slope = 0.8, voices = 1, detune = 0, wobble = { 140, 0.012 }, at = 0.125, a = 0.002, h = 0.035, d = 0.005, bp = 1650, q = 0.6, drive = 2, rough = { 160, 0.35 }, gain = 0.5 },
	{ wave = "stack", f = 1030, n = 7, slope = 0.8, voices = 1, detune = 0, wobble = { 140, 0.012 }, at = 0.18, a = 0.002, h = 0.06, d = 0.005, bp = 1650, q = 0.6, drive = 2, rough = { 160, 0.35 }, gain = 0.5 },
	{ wave = "noise", bp = 1900, q = 0.7, at = 0.06, a = 0.002, h = 0.19, d = 0.012, rough = { 120, 0.95 }, drive = 2, gain = 0.07 },
	{ wave = "noise", bp = 1300, q = 0.7, at = 0.25, a = 0.002, h = 0.035, d = 0.012, rough = { 120, 0.95 }, drive = 2, gain = 0.22 },
} }

-- Anything else worth knowing, on the same radio: two dry bips, and the
-- crackle hangs on.
sound { id = "notify", gain = 0.17, vary = 0.02, lp = 3800, layers = {
	{ wave = "struck", object = "click", pitch = 1.2, from = 80, gain = 0.4 },
	{ wave = "stack", f = 940, n = 7, slope = 0.8, voices = 1, detune = 0, wobble = { 140, 0.012 }, at = 0.012, a = 0.002, h = 0.045, d = 0.005, bp = 1650, q = 0.6, drive = 2, rough = { 160, 0.35 }, gain = 0.55 },
	{ wave = "stack", f = 940, n = 7, slope = 0.8, voices = 1, detune = 0, wobble = { 140, 0.012 }, at = 0.11, a = 0.002, h = 0.045, d = 0.005, bp = 1650, q = 0.6, drive = 2, rough = { 160, 0.35 }, gain = 0.55 },
	{ wave = "noise", bp = 1900, q = 0.7, at = 0.01, a = 0.002, h = 0.15, d = 0.012, rough = { 120, 0.95 }, drive = 2, gain = 0.08 },
	{ wave = "noise", bp = 1500, q = 0.7, at = 0.165, a = 0.002, h = 0.11, d = 0.012, rough = { 120, 0.95 }, drive = 2, gain = 0.16 },
} }

-- A channel opens: the key, the squelch, and it settles to nothing.
sound { id = "comms", gain = 0.24, vary = 0.03, layers = {
	{ wave = "struck", object = "click", pitch = 0.8, from = 80, gain = 0.5 },
	{ wave = "noise", bp = { 2200, 1300, 0.06 }, q = 0.7, at = 0.03, a = 0.002, h = 0.1, d = 0.02, rough = { 90, 0.6 }, gain = 0.3 },
	{ wave = "noise", bp = 1200, q = 0.8, at = 0.17, a = 0.01, h = 0.12, d = 0.05, gate = { 45, 0.5, 0.7, 0.6 }, gain = 0.1 },
	{ wave = "struck", object = "click", at = 0.33, pitch = 0.65, from = 80, gain = 0.3 },
} }

-- What captains talk in: nobody's language, through a bad speaker, a
-- syllable to a sound (src/sound/babble.lua strings them together).
sound { id = "say_a", gain = 0.3, drive = 1, vary = 0.04, takes = 2, lp = 2000, layers = {
	{ wave = "stack", f = { 128, 108, 0.05 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 400, 920, 0.035 }, q = 1.3, a = 0.01, h = 0.055, d = 0.013, drive = 4, gain = 0.6 },
	{ wave = "noise", bp = 1500, q = 0.7, h = 0.075, d = 0.01, rough = { 50, 1 }, gain = 0.12 },
} }
sound { id = "say_e", gain = 0.3, drive = 1, vary = 0.04, takes = 2, lp = 2000, layers = {
	{ wave = "stack", f = { 122, 128, 0.05 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 560, 1250, 0.03 }, q = 1.3, a = 0.01, h = 0.045, d = 0.013, drive = 4, gain = 0.6 },
	{ wave = "noise", bp = 1500, q = 0.7, h = 0.065, d = 0.01, rough = { 50, 1 }, gain = 0.12 },
} }
sound { id = "say_i", gain = 0.3, drive = 1, vary = 0.04, takes = 2, lp = 2000, layers = {
	{ wave = "stack", f = { 130, 122, 0.05 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 1000, 1700, 0.03 }, q = 1.3, a = 0.01, h = 0.045, d = 0.013, drive = 4, gain = 0.6 },
	{ wave = "noise", bp = 1500, q = 0.7, h = 0.065, d = 0.01, rough = { 50, 1 }, gain = 0.12 },
} }
sound { id = "say_o", gain = 0.3, drive = 1, vary = 0.04, takes = 2, lp = 2000, layers = {
	{ wave = "stack", f = { 124, 112, 0.05 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 1000, 500, 0.045 }, q = 1.3, a = 0.01, h = 0.055, d = 0.013, drive = 4, gain = 0.6 },
	{ wave = "noise", bp = 1500, q = 0.7, h = 0.075, d = 0.01, rough = { 50, 1 }, gain = 0.12 },
} }
sound { id = "say_u", gain = 0.3, drive = 1, vary = 0.04, takes = 2, lp = 2000, layers = {
	{ wave = "stack", f = { 118, 104, 0.06 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 620, 330, 0.06 }, q = 1.3, a = 0.01, h = 0.055, d = 0.013, drive = 4, gain = 0.6 },
	{ wave = "noise", bp = 1500, q = 0.7, h = 0.075, d = 0.01, rough = { 50, 1 }, gain = 0.12 },
} }
-- what a syllable starts on: an s or an f, or a t or a k
sound { id = "say_s", gain = 0.12, vary = 0.06, lp = 3400, layers = {
	{ wave = "noise", bp = 2600, q = 0.8, a = 0.008, h = 0.025, d = 0.01, rough = { 120, 0.6 }, gain = 1 },
} }
sound { id = "say_t", gain = 0.14, vary = 0.06, lp = 3000, layers = {
	{ wave = "noise", bp = 1500, q = 0.8, h = 0.003, d = 0.006, drive = 2, gain = 1 },
} }
-- and they let go of the key
sound { id = "say_end", gain = 0.14, vary = 0.05, takes = 2, lp = 2200, layers = {
	{ wave = "noise", bp = 1100, q = 0.7, h = 0.05, d = 0.008, rough = { 120, 0.8 }, drive = 2, gain = 1 },
	{ wave = "struck", object = "click", at = 0.06, pitch = 0.65, from = 80, gain = 0.5 },
} }

-- Trade done: ka-ching. The lever's ratchet and the works dropping, a desk
-- bell left to ring out (a second, smaller one is its shimmer), and the drawer
-- running out to its stop with the coins in it.
sound { id = "cash", gain = 0.25, vary = 0.02, layers = {
	{ wave = "struck", object = "latch", pitch = 0.9, from = 27, upto = 60, gain = 0.5 },
	{ wave = "struck", object = "latch", at = 0.035, from = 27, upto = 60, gain = 0.6 },
	{ wave = "struck", object = "latch", at = 0.066, pitch = 1.1, from = 27, upto = 60, gain = 0.7 },
	{ wave = "struck", object = "crate", at = 0.1, pitch = 0.8, from = 30, gain = 1.1 },
	{ wave = "struck", object = "knock", at = 0.1, pitch = 0.7, gain = 0.9 },
	{ wave = "noise", bp = { 1800, 2600, 0.05 }, q = 0.6, a = 0.01, h = 0.07, d = 0.03, rough = { 60, 0.8 }, gain = 0.25 },
	{ wave = "struck", object = "bell2", at = 0.15, pitch = 1.15, long = 1.1, stray = 0.002, gain = 1 },
	{ wave = "struck", object = "bell", at = 0.15, pitch = 1.02, from = 38, upto = 140, long = 0.88, stray = 0.002, gain = 0.55 },
	{ wave = "noise", hp = 5000, at = 0.15, a = 0.001, h = 0.004, d = 0.02, gain = 0.3 },
	{ wave = "noise", bp = { 350, 650, 0.15 }, q = 0.7, at = 0.17, a = 0.03, h = 0.1, d = 0.03, rough = { 45, 0.8 }, gain = 0.35 },
	{ wave = "struck", object = "tray", at = 0.37, pitch = 0.6, gain = 1 },
	{ wave = "struck", object = "crate", at = 0.37, pitch = 0.65, from = 30, gain = 0.7 },
	{ wave = "struck", object = "coins", at = 0.37, gain = 0.8 },
} }
