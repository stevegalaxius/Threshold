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

-- Autocannon: a small sharp blast and a puff of gas. Only the shot: the brass
-- it throws out is a sound of its own (casing).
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

-- Spent brass: a thin cup, shut at one end, bouncing off the hull closer and
-- closer together. It rings the way a tube does as it's squeezed out of round
-- (1, 2.83, 5.42, 8.77), each note split in two because no case is quite round,
-- with the bending of the whole tube in between. The upper ones are the clang:
-- let the lowest lead and it's a bloop.
sound { id = "casing", gain = 0.3, takes = 6, vary = 0.09, layers = {
	{ wave = "ring", f = 1650, modes = { 1, 1.02, 1.58, 1.94, 2.41, 2.83, 2.89, 3.37, 4.1, 5.42, 5.51, 7.2, 8.77 }, n = 13, d = 0.085, damp = 0.12, tilt = -0.75, strike = 14000, burst = 0.0006, gain = 1 },
	{ wave = "shock", len = 0.0003, n = 4, spread = 0.001, gain = 0.35 },
	{ wave = "ring", at = 0.115, f = 1700, modes = { 1, 1.02, 1.58, 1.94, 2.41, 2.83, 2.89, 3.37, 4.1, 5.42, 5.51, 7.2, 8.77 }, n = 13, d = 0.06, damp = 0.12, tilt = -0.75, strike = 14000, burst = 0.0006, gain = 0.62 },
	{ wave = "shock", at = 0.115, len = 0.0003, n = 4, spread = 0.001, gain = 0.22 },
	{ wave = "ring", at = 0.195, f = 1630, modes = { 1, 1.02, 1.58, 1.94, 2.41, 2.83, 2.89, 3.37, 4.1, 5.42, 5.51, 7.2, 8.77 }, n = 13, d = 0.05, damp = 0.12, tilt = -0.75, strike = 14000, burst = 0.0006, gain = 0.42 },
	{ wave = "ring", at = 0.245, f = 1720, modes = { 1, 1.02, 1.58, 1.94, 2.41, 2.83, 2.89, 3.37, 4.1, 5.42, 5.51, 7.2, 8.77 }, n = 13, d = 0.04, damp = 0.12, tilt = -0.75, strike = 14000, burst = 0.0006, gain = 0.27 },
	{ wave = "ring", at = 0.278, f = 1675, modes = { 1, 1.02, 1.58, 1.94, 2.41, 2.83, 2.89, 3.37, 4.1, 5.42, 5.51, 7.2, 8.77 }, n = 13, d = 0.035, damp = 0.12, tilt = -0.75, strike = 14000, burst = 0.0006, gain = 0.17 },
} }

-- Pulse laser: a monitor degaussing, cut short. A relay thumps, the coil
-- slams on at full mains hum, and it sags away shuddering.
sound { id = "fire_pulse", gain = 0.62, drive = 2, takes = 3, vary = 0.03, lp = { 1900, 360, 0.12 }, layers = {
	{ wave = "noise", lp = 380, d = 0.014, drive = 4, gain = 0.8 },
	{ wave = "stack", f = { 63, 58, 0.12 }, n = 16, slope = 0.45, damp = 0.1, voices = 1, detune = 0, h = 0.06, d = 0.15, drive = 5, gain = 1 },
	{ wave = "stack", f = { 126, 116, 0.12 }, n = 9, slope = 0.5, damp = 0.15, voices = 2, detune = 0.022, h = 0.05, d = 0.17, trem = { 14, 0.55 }, drive = 3, gain = 0.7, wide = true },
	{ wave = "noise", bp = 230, q = 0.8, h = 0.03, d = 0.05, trem = { 116, 0.9 }, drive = 3, gain = 0.35 },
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

-- A laser on plate: fat in a hot pan. No strike to it at all.
sound { id = "hit_burn", gain = 0.42, takes = 4, vary = 0.15, lp = 2600, layers = {
	{ wave = "grains", lo = 700, hi = 3200, rate = 520, len = 0.0028, a = 0.006, h = 0.11, d = 0.075, gain = 0.8, wide = true },
	{ wave = "noise", bp = 1700, q = 0.6, a = 0.02, h = 0.09, d = 0.08, rough = { 55, 1 }, gain = 0.35, wide = true },
	{ wave = "noise", bp = 210, q = 0.6, a = 0.02, h = 0.08, d = 0.07, rough = { 27, 1 }, drive = 3, gain = 0.8 },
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

sound { id = "burn_own", gain = 0.46, takes = 4, vary = 0.15, layers = {
	{ wave = "grains", lo = 1800, hi = 8500, rate = 480, len = 0.0014, a = 0.003, h = 0.1, d = 0.05, gain = 0.9, wide = true },
	{ wave = "noise", hp = 2600, a = 0.004, h = 0.09, d = 0.05, rough = { 70, 1 }, gain = 0.3, wide = true },
	{ wave = "noise", bp = 420, q = 0.7, a = 0.006, h = 0.07, d = 0.04, rough = { 40, 1 }, drive = 2, gain = 0.3 },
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

-- Something drawn into the hold: a breath in, and it's caught.
sound { id = "pickup", gain = 0.42, drive = 1, vary = 0.05, lp = 1000, layers = {
	{ wave = "noise", bp = { 130, 720, 0.09 }, q = 0.7, a = 0.12, d = 0.004, gain = 0.6 },
	{ wave = "noise", bp = 150, q = 0.7, at = 0.121, d = 0.035, drive = 3, gain = 1 },
	{ wave = "noise", bp = 700, q = 1, at = 0.123, d = 0.006, gain = 0.5 },
} }

-- Out of the hold: a kick, and a long breath out.
sound { id = "eject", gain = 0.5, drive = 1.2, vary = 0.08, lp = { 2200, 700, 0.12 }, layers = {
	{ wave = "noise", bp = 140, q = 0.7, h = 0.015, d = 0.045, drive = 4, gain = 1 },
	{ wave = "noise", bp = 600, d = 0.008, gain = 0.5 },
	{ wave = "noise", bp = { 900, 330, 0.12 }, q = 0.5, at = 0.03, a = 0.05, h = 0.16, d = 0.15, gain = 0.6, wide = true },
} }

-- A motor winds down, half a ton of clamp lands, the ratchet takes up the
-- slack, and the air comes in.
sound { id = "dock", gain = 0.75, drive = 1.2, vary = 0.05, max = 5, lp = 1500, room = { 0.35, 0.35, 700 }, layers = {
	{ wave = "stack", f = { 92, 41, 0.3 }, n = 30, slope = 0.5, wobble = { 13, 0.03 }, lp = 850, a = 0.04, h = 0.32, d = 0.02, rough = { 24, 0.4 }, drive = 1, gain = 0.32 },
	{ wave = "noise", lp = { 900, 130, 0.03 }, at = 0.42, h = 0.02, d = 0.07, drive = 6, gain = 1 },
	{ wave = "noise", lp = 75, at = 0.42, h = 0.06, d = 0.14, drive = 4, gain = 1 },
	{ wave = "noise", bp = 700, q = 1, at = 0.78, d = 0.005, drive = 2, gain = 0.35, pan = 0.4 },
	{ wave = "noise", bp = 620, q = 1, at = 0.86, d = 0.005, drive = 2, gain = 0.33, pan = 0.4 },
	{ wave = "noise", bp = 540, q = 1, at = 0.96, d = 0.006, drive = 2, gain = 0.32, pan = 0.4 },
	{ wave = "noise", lp = 420, at = 1.1, d = 0.028, drive = 4, gain = 0.5, pan = 0.35 },
	{ wave = "noise", bp = { 1100, 600, 0.4 }, q = 0.4, at = 1.18, a = 0.05, h = 0.3, d = 0.25, gain = 0.17, wide = true },
} }

-- The air goes, two bolts draw, and the ship slides out along the rail.
sound { id = "undock", gain = 0.7, drive = 1.2, vary = 0.05, max = 5, lp = 1300, room = { 0.3, 0.3, 700 }, layers = {
	{ wave = "noise", bp = { 500, 1100, 0.2 }, q = 0.5, a = 0.01, h = 0.12, d = 0.05, gain = 0.26, wide = true },
	{ wave = "noise", bp = 420, q = 0.8, at = 0.34, d = 0.022, drive = 3, gain = 0.6, pan = -0.5 },
	{ wave = "noise", bp = 310, q = 0.8, at = 0.47, d = 0.028, drive = 3, gain = 0.6, pan = 0.5 },
	{ wave = "noise", lp = 170, at = 0.47, h = 0.01, d = 0.05, drive = 4, gain = 0.9 },
	{ wave = "noise", bp = { 240, 640, 0.6 }, q = 0.7, at = 0.55, a = 0.25, h = 0.3, d = 0.22, rough = { 21, 0.8 }, drive = 2, gain = 0.6, wide = true },
	{ wave = "stack", f = { 34, 71, 0.5 }, n = 20, slope = 0.5, wobble = { 13, 0.03 }, lp = 520, at = 0.55, a = 0.25, h = 0.3, d = 0.2, drive = 1, gain = 0.32 },
} }

-- The player's own hull is nearly gone: a buzzer with a torn cone.
sound { id = "alarm", gain = 0.46, drive = 1.5, vary = 0, takes = 1, lp = 1000, layers = {
	{ wave = "stack", f = { 104, 139, 0.05 }, n = 32, slope = 0.3, voices = 2, wobble = { 60, 0.03 }, bp = 430, q = 0.5, a = 0.012, h = 0.28, d = 0.014, trem = { 23, 0.6 }, drive = 3, gain = 0.8 },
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

-- Windows are paper-thin shutters: a flick up to open, a flick down to
-- shut.
sound { id = "ui_open", gain = 0.24, vary = 0.06, lp = 1100, layers = {
	{ wave = "noise", bp = { 180, 850, 0.05 }, q = 0.7, a = 0.055, d = 0.01, gain = 0.8, wide = true },
	{ wave = "noise", bp = 800, q = 1, at = 0.058, d = 0.006, gain = 0.4 },
} }

sound { id = "ui_close", gain = 0.24, vary = 0.06, lp = 1100, layers = {
	{ wave = "noise", bp = { 900, 190, 0.035 }, q = 0.7, a = 0.006, d = 0.024, gain = 0.8, wide = true },
	{ wave = "noise", bp = 170, q = 0.8, at = 0.05, d = 0.022, drive = 2, gain = 0.6 },
} }

-- Two soft notes with no edge to them, like something breathing on a pane
-- of glass.
sound { id = "notify", gain = 0.26, vary = 0.01, takes = 2, room = { 0.25, 0.25, 1500 }, layers = {
	{ wave = "stack", f = 147, n = 9, slope = 0.9, voices = 4, detune = 0.008, lp = { 350, 1300, 0.07 }, a = 0.05, h = 0.05, d = 0.09, gain = 0.7, pan = -0.3 },
	{ wave = "stack", f = 220, n = 8, slope = 0.9, voices = 4, detune = 0.008, lp = { 350, 1500, 0.09 }, at = 0.17, a = 0.06, h = 0.08, d = 0.16, gain = 0.7, pan = 0.3 },
	{ wave = "noise", bp = { 700, 1600, 0.2 }, q = 0.7, a = 0.12, h = 0.1, d = 0.12, gain = 0.12, wide = true },
} }

-- Someone opening a channel: static, three syllables of nobody's language
-- through a bad speaker, static.
sound { id = "comms", gain = 0.36, drive = 1, vary = 0.07, lp = 1700, layers = {
	{ wave = "noise", bp = 1100, q = 0.8, h = 0.035, d = 0.006, drive = 3, gain = 0.45 },
	{ wave = "stack", f = { 128, 106, 0.05 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 380, 900, 0.04 }, q = 1.3, at = 0.06, a = 0.012, h = 0.05, d = 0.014, drive = 4, gain = 0.6 },
	{ wave = "stack", f = { 118, 134, 0.05 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 1000, 500, 0.05 }, q = 1.3, at = 0.16, a = 0.01, h = 0.035, d = 0.012, drive = 4, gain = 0.6 },
	{ wave = "stack", f = { 124, 88, 0.1 }, n = 26, slope = 0.3, voices = 1, wobble = { 45, 0.06 }, bp = { 620, 330, 0.08 }, q = 1.3, at = 0.24, a = 0.012, h = 0.08, d = 0.02, drive = 4, gain = 0.65 },
	{ wave = "noise", bp = 1500, q = 0.7, at = 0.05, h = 0.3, d = 0.01, rough = { 50, 1 }, gain = 0.12 },
	{ wave = "noise", bp = 1100, q = 0.7, at = 0.38, h = 0.06, d = 0.008, rough = { 120, 0.8 }, drive = 3, gain = 0.4 },
} }

-- Trade done: a counter runs up, faster and faster, and a stamp comes down
-- on paper.
sound { id = "cash", gain = 0.44, drive = 1.2, vary = 0.04, lp = 1300, layers = {
	{ wave = "noise", bp = 520, q = 1, d = 0.008, drive = 2, gain = 0.45, pan = -0.4 },
	{ wave = "noise", bp = 570, q = 1, at = 0.05, d = 0.008, drive = 2, gain = 0.45, pan = -0.25 },
	{ wave = "noise", bp = 630, q = 1, at = 0.09, d = 0.008, drive = 2, gain = 0.45, pan = -0.1 },
	{ wave = "noise", bp = 700, q = 1, at = 0.122, d = 0.008, drive = 2, gain = 0.45, pan = 0.05 },
	{ wave = "noise", bp = 780, q = 1, at = 0.148, d = 0.008, drive = 2, gain = 0.45, pan = 0.2 },
	{ wave = "noise", bp = 145, q = 0.7, at = 0.215, h = 0.012, d = 0.045, drive = 4, gain = 1 },
	{ wave = "noise", bp = 1000, q = 0.6, at = 0.215, d = 0.008, drive = 2, gain = 0.5 },
	{ wave = "noise", hp = 3400, at = 0.25, a = 0.03, d = 0.035, gain = 0.1, wide = true },
} }
