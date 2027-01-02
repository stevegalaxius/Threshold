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
	         wrench an impact wrench, f = its motor's whine, blows = a second,
	                spin = seconds free before the bolt takes, run = seconds in
	                all (h a little more), tone, clank, body, air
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
	  backwards = seconds: that much of it, played backwards and cut off: air
	         rushing in, for an implosion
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

-- Two hulls meeting. (It had crackle after it, which sounded like the audio clipping.)
sound { id = "ram", gain = 1, drive = 0.2, takes = 4, vary = 0.12, room = { 0.5, 0.16, 3000 }, layers = {
	{ wave = "noise", lp = { 5200, 240, 0.05 }, d = 0.085, tail = { 0.34, 0.12 }, drive = 1, gain = 1 },
	{ wave = "noise", hp = 1400, d = 0.006, gain = 0.5 },
	{ wave = "sine", f = { 95, 36, 0.05 }, d = 0.09, gain = 0.5 },
	{ wave = "fm", f = 183, ratio = 1.57, index = 4, indexDecay = 0.22, d = 0.24, gain = 0.36 },
	{ wave = "fm", f = 431, ratio = 1.41, index = 2, indexDecay = 0.16, at = 0.006, d = 0.17, gain = 0.18 },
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

-- Flak bursting: a small explosion, and splinters.
sound { id = "airburst", gain = 0.68, drive = 0.8, takes = 4, vary = 0.13, layers = {
	{ wave = "shock", len = 0.0028, n = 70, spread = 0.018, roll = 0.5, soft = 0.001, gain = 1 },
	{ wave = "fire", shape = { { 80, -4, 0.002, 0.03, 0.05 }, { 200, 0, 0.002, 0.03, 0.06 }, { 1000, -9, 0.001, 0.02, 0.06 }, { 4000, -11, 0.001, 0.015, 0.07 }, { 11000, -18, 0.001, 0.01, 0.05 } }, gusts = { 7, 0.85 }, gain = 0.6, wide = true },
	{ wave = "shock", len = 0.0004, n = 14, spread = 0.09, at = 0.05, roll = 0.2, soft = 0, through = { 700, 18, 0.006, 0.3, 0.6 }, gain = 0.2, wide = true },
} }

-- A big one (the heaviest shells and torpedoes): longer, and what it broke tumbles away.
sound { id = "explosion_large", gain = 1, big = true, drive = 1.2, takes = 2, vary = 0.1, max = 6, layers = {
	{ wave = "shock", len = 0.009, n = 460, spread = 0.11, roll = 0.7, soft = 0.0012, gain = 1 },
	{ wave = "fire", shape = { { 40, -1, 0.006, 0.6, 0.5 }, { 90, 0, 0.004, 0.55, 0.45 }, { 250, -7, 0.003, 0.3, 0.3 }, { 1000, -14, 0.002, 0.2, 0.26 }, { 4000, -14, 0.002, 0.16, 0.24 }, { 11000, -20, 0.002, 0.1, 0.16 } }, gusts = { 7, 0.85 }, gain = 0.9, wide = true },
	{ wave = "shock", len = 0.0012, n = 40, spread = 0.35, at = 0.14, roll = 0.4, soft = 0.0002, through = { 170, 34, 0.025, 0.35, 0.8 }, gain = 0.3, wide = true },
} }

-- Things coming apart. A ship always implodes and a wreck folds, and none of it is
-- metal: with the collision (ram) under them, a ship dying was heard as a bump. Strings
-- of knocks, and real crashes rebuilt out of noise, were both heard as garble.
-- A ship and a wreck take turns between two (APART in src/sound.lua).
-- A ship: a crack, the air rushes in, and it slams shut.
sound { id = "ship_death", gain = 1, big = true, drive = 0.3, takes = 2, vary = 0.08, max = 6, room = { 0.9, 0.22, 2600 }, layers = {
	{ wave = "shock", len = 0.004, n = 70, spread = 0.02, roll = 0.6, soft = 0.001, gain = 0.45 },
	{ wave = "fire", at = 0.04, backwards = 0.62, shape = { { 45, -6, 0.004, 0.01, 0.186 }, { 220, 0, 0.004, 0.01, 0.186 }, { 700, -3, 0.003, 0.01, 0.174 }, { 2500, -6, 0.003, 0.005, 0.149 }, { 9000, -12, 0.003, 0.005, 0.112 } }, gusts = { 3, 0.8 }, gain = 0.75, wide = true },
	{ wave = "shock", len = 0.0136, n = 85, spread = 0.0285, at = 0.67, roll = 1, soft = 0.0022, gain = 1 },
	{ wave = "shock", len = 0.0026, n = 26, spread = 0.008, at = 0.67, roll = 0.5, soft = 0.0007, gain = 0.6 },
	{ wave = "fire", at = 0.67, shape = { { 32, 1, 0.004, 0.095, 0.522 }, { 65, 2, 0.003, 0.0855, 0.427 }, { 150, -3, 0.003, 0.0475, 0.247 }, { 500, -8, 0.002, 0.02, 0.152 }, { 2000, -14, 0.001, 0.008, 0.133 }, { 9000, -20, 0.001, 0.005, 0.095 } }, gusts = { 5, 0.85 }, gain = 0.9, wide = true },
} }

-- A ship, blown up first: the explosion, and it falls in on itself.
sound { id = "ship_death_2", gain = 1, big = true, drive = 0.3, takes = 2, vary = 0.1, max = 6, room = { 0.9, 0.22, 2600 }, layers = {
	{ wave = "shock", len = 0.0075, n = 340, spread = 0.075, roll = 0.7, soft = 0.0012, gain = 0.55 },
	{ wave = "fire", shape = { { 40, -1, 0.006, 0.26, 0.34 }, { 90, 0, 0.004, 0.24, 0.3 }, { 250, -7, 0.003, 0.12, 0.24 }, { 1000, -14, 0.002, 0.08, 0.24 }, { 4000, -14, 0.002, 0.06, 0.2 }, { 11000, -20, 0.002, 0.04, 0.14 } }, gusts = { 7, 0.85 }, gain = 0.4, wide = true },
	{ wave = "fire", at = 0.3, backwards = 0.42, shape = { { 45, -6, 0.004, 0.01, 0.126 }, { 220, 0, 0.004, 0.01, 0.126 }, { 700, -3, 0.003, 0.01, 0.118 }, { 2500, -6, 0.003, 0.005, 0.101 }, { 9000, -12, 0.003, 0.005, 0.0756 } }, gusts = { 3, 0.8 }, gain = 0.7, wide = true },
	{ wave = "shock", len = 0.0143, n = 94, spread = 0.0315, at = 0.73, roll = 1, soft = 0.0022, gain = 1.05 },
	{ wave = "shock", len = 0.0026, n = 26, spread = 0.008, at = 0.73, roll = 0.5, soft = 0.0007, gain = 0.63 },
	{ wave = "fire", at = 0.73, shape = { { 32, 1, 0.004, 0.105, 0.578 }, { 65, 2, 0.003, 0.0945, 0.473 }, { 150, -3, 0.003, 0.0525, 0.273 }, { 500, -8, 0.002, 0.02, 0.168 }, { 2000, -14, 0.001, 0.008, 0.147 }, { 9000, -20, 0.001, 0.005, 0.105 } }, gusts = { 5, 0.85 }, gain = 0.945, wide = true },
} }

-- A wreck breaking up, the same but small: it folds (1), or bursts and its air gets out (2).
sound { id = "breakup", gain = 0.9, drive = 0.3, takes = 3, vary = 0.12, room = { 0.8, 0.2, 2600 }, layers = {
	{ wave = "fire", at = 0, backwards = 0.3, shape = { { 45, -6, 0.004, 0.01, 0.09 }, { 308, 0, 0.004, 0.01, 0.09 }, { 700, -3, 0.003, 0.01, 0.084 }, { 2500, -6, 0.003, 0.005, 0.072 }, { 9000, -12, 0.003, 0.005, 0.054 } }, gusts = { 3, 0.8 }, gain = 0.6, wide = true },
	{ wave = "shock", len = 0.0104, n = 49, spread = 0.0165, at = 0.305, roll = 1, soft = 0.0022, gain = 1 },
	{ wave = "shock", len = 0.0026, n = 26, spread = 0.008, at = 0.305, roll = 0.5, soft = 0.0007, gain = 0.6 },
	{ wave = "fire", at = 0.305, shape = { { 32, 1, 0.004, 0.055, 0.303 }, { 65, 2, 0.003, 0.0495, 0.248 }, { 150, -3, 0.003, 0.0275, 0.143 }, { 500, -9, 0.002, 0.02, 0.088 }, { 2000, -15, 0.001, 0.008, 0.077 }, { 9000, -21, 0.001, 0.005, 0.055 } }, gusts = { 5, 0.85 }, gain = 0.9, wide = true },
} }

sound { id = "breakup_2", gain = 0.9, drive = 0.3, takes = 3, vary = 0.1, room = { 0.8, 0.2, 2600 }, layers = {
	{ wave = "shock", len = 0.0104, n = 49, spread = 0.0165, at = 0, roll = 1, soft = 0.0022, gain = 1 },
	{ wave = "shock", len = 0.0026, n = 26, spread = 0.008, at = 0, roll = 0.5, soft = 0.0007, gain = 0.6 },
	{ wave = "fire", at = 0, shape = { { 32, 1, 0.004, 0.055, 0.303 }, { 65, 2, 0.003, 0.0495, 0.248 }, { 150, -3, 0.003, 0.0275, 0.143 }, { 500, -9, 0.002, 0.02, 0.088 }, { 2000, -15, 0.001, 0.008, 0.077 }, { 9000, -21, 0.001, 0.005, 0.055 } }, gusts = { 5, 0.85 }, gain = 0.9, wide = true },
	{ wave = "fire", at = 0.05, shape = { { 300, -8, 0.05, 0.05, 0.16 }, { 1200, 0, 0.06, 0.06, 0.24 }, { 4000, -4, 0.06, 0.06, 0.2 }, { 10000, -12, 0.06, 0.04, 0.14 } }, gusts = { 3, 0.7 }, gain = 0.3, wide = true },
} }

-- A container bursting open: small enough to be a hit on metal, higher than a collision.
sound { id = "burst", gain = 0.75, drive = 0.2, takes = 4, vary = 0.12, room = { 0.4, 0.16, 3200 }, layers = {
	{ wave = "noise", lp = { 6760, 348, 0.0375 }, d = 0.0638, tail = { 0.255, 0.12 }, drive = 1, gain = 1 },
	{ wave = "noise", hp = 2030, d = 0.006, gain = 0.5 },
	{ wave = "sine", f = { 95, 36, 0.0375 }, d = 0.0675, gain = 0.5 },
	{ wave = "fm", f = 265, ratio = 1.57, index = 4, indexDecay = 0.165, d = 0.18, gain = 0.36 },
	{ wave = "fm", f = 624, ratio = 1.41, index = 2, indexDecay = 0.12, at = 0.0045, d = 0.128, gain = 0.18 },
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
-- A hatch swung to by hand: it lands in its frame, and the bolts after it.
sound { id = "amb_hatch", gain = 0.5, drive = 0.4, takes = 3, vary = 0.1, layers = {
	{ wave = "shock", len = 0.009, n = 12, spread = 0.03, soft = 0.03, through = { 55, 24, 0.05, 0.5, 0.5 }, gain = 1 },
	{ wave = "shock", len = 0.0020, n = 7, spread = 0.008, at = 0.3, through = { 190, 22, 0.022, 0.4, 0.75 }, gain = 0.5, pan = -0.3 },
	{ wave = "shock", len = 0.0022, n = 7, spread = 0.008, at = 0.43, through = { 165, 22, 0.022, 0.4, 0.75 }, gain = 0.6, pan = 0.3 },
} }
-- A gate that works itself: the catch lets go, it slides, and it meets its stop.
sound { id = "amb_gate", gain = 0.45, takes = 3, vary = 0.07, max = 5, layers = {
	{ wave = "struck", object = "latch", pitch = 0.8, from = 27, upto = 70, gain = 0.6 },
	{ wave = "noise", bp = 520, q = 0.8, at = 0.16, a = 0.12, h = 0.5, d = 0.1, gain = 0.07, wide = true },
	{ wave = "grains", lo = 110, hi = 620, rate = 34, len = 0.012, at = 0.16, a = 0.1, h = 0.5, d = 0.12, gain = 0.16 },
	{ wave = "shock", len = 0.004, n = 8, spread = 0.012, at = 0.9, through = { 120, 22, 0.03, 0.5, 0.6 }, gain = 0.8 },
	{ wave = "struck", object = "latch", at = 1.04, pitch = 0.6, from = 27, upto = 70, gain = 0.5 },
} }
-- The machine that takes your papers: it feeds them in, stamps, and hands them back.
sound { id = "amb_stamp", gain = 0.42, takes = 4, vary = 0.08, layers = {
	{ wave = "struck", object = "knock", pitch = 1.1, long = 0.6, gain = 0.4 },
	{ wave = "struck", object = "knock", at = 0.11, pitch = 1.14, long = 0.6, gain = 0.4 },
	{ wave = "struck", object = "knock", at = 0.22, pitch = 1.1, long = 0.6, gain = 0.45 },
	{ wave = "shock", len = 0.005, n = 9, spread = 0.014, at = 0.5, soft = 0.01, through = { 95, 24, 0.03, 0.5, 0.6 }, gain = 1 },
	{ wave = "struck", object = "latch", at = 0.82, pitch = 0.85, from = 27, upto = 70, gain = 0.35 },
} }
-- A turnstile letting one through: one soft note, the bar goes round, and it locks.
sound { id = "amb_turnstile", gain = 0.36, takes = 3, vary = 0.04, max = 5, layers = {
	{ wave = "sine", f = 440, a = 0.012, h = 0.02, d = 0.26, gain = 0.24 },
	{ wave = "struck", object = "latch", at = 0.5, pitch = 0.75, from = 27, upto = 70, gain = 0.6 },
	{ wave = "struck", object = "latch", at = 0.68, pitch = 0.7, from = 27, upto = 70, gain = 0.5 },
	{ wave = "shock", len = 0.003, n = 7, spread = 0.01, at = 0.9, through = { 150, 22, 0.026, 0.5, 0.7 }, gain = 0.7 },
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
-- A lift, quiet and well kept: it arrives with one soft note, the doors slide,
-- and it goes off again on a low purr.
sound { id = "amb_lift", gain = 0.36, takes = 3, vary = 0.05, max = 6, layers = {
	{ wave = "sine", f = 587, a = 0.012, h = 0.02, d = 0.34, gain = 0.3 },
	{ wave = "sine", f = 1174, a = 0.012, d = 0.12, gain = 0.05 },
	{ wave = "noise", bp = 620, q = 0.8, at = 0.75, a = 0.25, h = 0.45, d = 0.16, gain = 0.05, wide = true },
	{ wave = "noise", lp = 160, at = 1.62, a = 0.006, d = 0.05, drive = 2, gain = 0.5 },
	{ wave = "noise", bp = 560, q = 0.8, at = 2.5, a = 0.2, h = 0.45, d = 0.14, gain = 0.045, wide = true },
	{ wave = "noise", lp = 170, at = 3.28, a = 0.006, d = 0.05, drive = 2, gain = 0.5 },
	{ wave = "stack", f = 88, n = 6, slope = 1.8, voices = 2, detune = 0.002, lp = 380, at = 3.4, a = 0.6, h = 0.8, d = 0.25, gain = 0.3 },
} }
-- A cart on soft wheels: a low roll, and both axles over each joint in the floor.
sound { id = "amb_cart", gain = 0.4, takes = 4, vary = 0.1, max = 5, layers = {
	{ wave = "grains", lo = 90, hi = 480, rate = 40, len = 0.016, a = 0.7, h = 1.8, d = 0.8, gain = 0.22 },
	{ wave = "noise", lp = 240, at = 0.55, a = 0.004, d = 0.035, drive = 2, gain = 0.5, pan = -0.4 },
	{ wave = "noise", lp = 210, at = 0.78, a = 0.004, d = 0.035, drive = 2, gain = 0.45, pan = -0.3 },
	{ wave = "noise", lp = 250, at = 1.5, a = 0.004, d = 0.035, drive = 2, gain = 0.75, pan = 0 },
	{ wave = "noise", lp = 215, at = 1.74, a = 0.004, d = 0.035, drive = 2, gain = 0.65, pan = 0.1 },
	{ wave = "noise", lp = 235, at = 2.45, a = 0.004, d = 0.035, drive = 2, gain = 0.45, pan = 0.4 },
	{ wave = "noise", lp = 205, at = 2.69, a = 0.004, d = 0.035, drive = 2, gain = 0.36, pan = 0.5 },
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

-- In a fight: what you need to know ------------------------------------------

-- A missile after you: one stab of the armour klaxon, pitched up.
-- src/sound.lua sends them faster the closer it is.
sound { id = "missile_warning", gain = 0.28, drive = 1.5, vary = 0, takes = 1, lp = 2800, layers = {
	{ wave = "stack", f = { 170, 265, 0.015 }, n = 24, slope = 0.3, voices = 2, wobble = { 60, 0.02 }, bp = 760, q = 1, a = 0.004, h = 0.05, d = 0.01, drive = 3, gain = 0.7 },
	{ wave = "stack", f = { 170, 265, 0.015 }, n = 24, slope = 0.3, voices = 2, wobble = { 60, 0.02 }, bp = 1550, q = 2.2, a = 0.004, h = 0.05, d = 0.01, drive = 3, gain = 0.4 },
} }

-- Flares: three pops out of the hull, and nothing after: hiss sounded like fire.
sound { id = "flares", gain = 0.42, drive = 0.6, vary = 0.03, layers = {
	{ wave = "shock", n = 5, len = 0.0022, spread = 0.005, through = { 150, 18, 0.02, 0.5, 0.6 }, gain = 1 },
	{ wave = "struck", object = "crate", pitch = 1.1, from = 30, gain = 0.45 },
	{ wave = "shock", n = 5, len = 0.001964, spread = 0.005, at = 0.11, through = { 168, 18, 0.02, 0.5, 0.6 }, gain = 0.9 },
	{ wave = "struck", object = "crate", at = 0.11, pitch = 1.232, from = 30, gain = 0.405 },
	{ wave = "shock", n = 5, len = 0.002366, spread = 0.005, at = 0.235, through = { 139.5, 18, 0.02, 0.5, 0.6 }, gain = 0.95 },
	{ wave = "struck", object = "crate", at = 0.235, pitch = 1.023, from = 30, gain = 0.4275 },
} }

-- The trigger, and a breech with nothing in it: ka-chk.
sound { id = "dry_fire", gain = 0.26, vary = 0.03, layers = {
	{ wave = "struck", object = "latch", pitch = 0.7, from = 27, upto = 55, gain = 0.8 },
	{ wave = "struck", object = "knock", at = 0.004, pitch = 1.1, gain = 0.4 },
	{ wave = "struck", object = "latch", at = 0.085, pitch = 0.55, from = 27, gain = 1 },
	{ wave = "struck", object = "crate", at = 0.088, pitch = 1.3, from = 30, gain = 0.35 },
} }

-- Something from the hold being used: a ratchet pulled, let back and pulled,
-- a second of it at a time. Then a plate pressed home, or the tool dropped.
sound { id = "mend", gain = 0.34, vary = 0.03, layers = {
	{ wave = "struck", object = "latch", from = 27, upto = 45, long = 0.6, rattle = { 16.8, 24, 0.05, 0.3 }, gain = 0.5 },
	{ wave = "struck", object = "click", pitch = 0.9, from = 80, upto = 100, long = 0.6, rattle = { 16.8, 24, 0.05, 0.3 }, gain = 0.5 },
	{ wave = "struck", object = "latch", at = 0.44, from = 27, upto = 45, long = 0.6, rattle = { 29.4, 42, 0.05, 0.16 }, gain = 0.225 },
	{ wave = "struck", object = "click", at = 0.44, pitch = 0.9, from = 80, upto = 100, long = 0.6, rattle = { 29.4, 42, 0.05, 0.16 }, gain = 0.225 },
	{ wave = "struck", object = "latch", at = 0.68, from = 27, upto = 45, long = 0.6, rattle = { 16.8, 24, 0.05, 0.24 }, gain = 0.45 },
	{ wave = "struck", object = "click", at = 0.68, pitch = 0.9, from = 80, upto = 100, long = 0.6, rattle = { 16.8, 24, 0.05, 0.24 }, gain = 0.45 },
} }

sound { id = "mend_done", gain = 0.34, vary = 0.03, layers = {
	{ wave = "struck", object = "plate", pitch = 1.3, upto = 40, long = 0.35, gain = 0.6 },
	{ wave = "struck", object = "knock", pitch = 0.7, gain = 0.8 },
	{ wave = "struck", object = "latch", at = 0.08, pitch = 0.6, from = 27, gain = 0.9 },
} }

sound { id = "mend_off", gain = 0.24, vary = 0.03, layers = {
	{ wave = "struck", object = "latch", from = 27, upto = 50, gain = 0.6 },
	{ wave = "struck", object = "drop", at = 0.07, pitch = 0.9, gain = 0.9 },
} }

-- Out in space --------------------------------------------------------------

-- A drone back in its bay: it drops in its cradle and the door shuts.
sound { id = "drone_back", gain = 0.24, vary = 0.03, layers = {
	{ wave = "struck", object = "tray", gain = 0.8 },
	{ wave = "struck", object = "latch", at = 0.07, pitch = 0.9, from = 27, gain = 0.5 },
	{ wave = "struck", object = "knock", at = 0.2, pitch = 0.9, gain = 0.8 },
	{ wave = "struck", object = "latch", at = 0.21, pitch = 0.65, from = 27, gain = 0.6 },
} }

-- At the station ------------------------------------------------------------

-- Your ship being repaired, for as long as it takes: someone with an impact
-- wrench, a bolt at a time. src/sound.lua keeps it in the background, off around
-- the hull.
sound { id = "wrench_1", gain = 0.34, drive = 1.4, vary = 0.05, layers = {
	{ wave = "wrench", f = 520, blows = 15, spin = 0.16, run = 0.85, tone = 0.75, clank = 1, body = 1.5, air = 0.8, a = 0.004, h = 0.91, d = 0.07, gain = 1 },
} }

sound { id = "wrench_2", gain = 0.34, drive = 1.4, vary = 0.05, layers = {
	{ wave = "wrench", f = 520, blows = 15, spin = 0.16, run = 0.5, tone = 0.75, clank = 1, body = 1.5, air = 0.8, a = 0.004, h = 0.56, d = 0.07, gain = 1 },
} }

sound { id = "wrench_3", gain = 0.34, drive = 1.4, vary = 0.05, layers = {
	{ wave = "wrench", f = 520, blows = 15, spin = 0.16, run = 1.2, tone = 0.75, clank = 1, body = 1.5, air = 0.8, a = 0.004, h = 1.26, d = 0.07, gain = 1 },
} }

-- A module fitted: along its rails, home, and two bolts. Taken out: the bolts, and
-- the rails.
sound { id = "fit", gain = 0.3, vary = 0.03, room = { 0.3, 0.2, 2400 }, layers = {
	{ wave = "struck", object = "tray", pitch = 0.8, long = 0.4, rattle = { 60, 95, 0.1, 0.24 }, gain = 0.35 },
	{ wave = "struck", object = "knock", at = 0.3, pitch = 0.62, gain = 1 },
	{ wave = "struck", object = "crate", at = 0.3, pitch = 0.8, from = 30, gain = 0.5 },
	{ wave = "struck", object = "latch", at = 0.47, pitch = 0.5, from = 27, long = 1.4, gain = 0.7 },
	{ wave = "struck", object = "latch", at = 0.62, pitch = 0.45, from = 27, long = 1.4, gain = 0.8 },
} }

sound { id = "unfit", gain = 0.28, vary = 0.03, room = { 0.3, 0.2, 2400 }, layers = {
	{ wave = "struck", object = "latch", pitch = 0.5, from = 27, long = 1.4, gain = 0.75 },
	{ wave = "struck", object = "latch", at = 0.13, pitch = 0.56, from = 27, long = 1.3, gain = 0.65 },
	{ wave = "struck", object = "tray", at = 0.27, pitch = 0.75, long = 0.4, rattle = { 95, 55, 0.1, 0.26 }, gain = 0.4 },
} }

-- Your hands in a hold: a strap off something, and a crate set down. By how big it
-- is, as with the pickups, and quieter: you hear these most of all.
sound { id = "up_tiny", gain = 0.108, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "strap", pitch = 2.08, long = 0.35, hp = 1170, gain = 1 },
} }

sound { id = "up_small", gain = 0.15, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "strap", pitch = 1.6, long = 0.5, hp = 900, gain = 1 },
} }

sound { id = "up_medium", gain = 0.1875, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "strap", pitch = 1.152, long = 0.7, hp = 648, gain = 1 },
} }

sound { id = "up_large", gain = 0.2325, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "strap", pitch = 0.832, long = 0.95, hp = 468, gain = 1 },
} }

sound { id = "down_tiny", gain = 0.1224, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "crate", pitch = 1.95, long = 0.35, gain = 1 },
} }

sound { id = "down_small", gain = 0.17, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "crate", pitch = 1.5, long = 0.5, gain = 1 },
} }

sound { id = "down_medium", gain = 0.2125, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "crate", pitch = 1.08, long = 0.7, gain = 1 },
} }

sound { id = "down_large", gain = 0.2635, vary = 0.05, takes = 4, layers = {
	{ wave = "struck", object = "crate", pitch = 0.78, long = 0.95, gain = 1 },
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

-- A job done, and one that fell through, along the line of EVE Online's message
-- notice: one almost pure tone struck softly, and echoes that swell in under its fade,
-- each a fifth further up (done) or down (failed). A plain ding with a bent pitch
-- was turned down, and so was everything on the pocket radio of message.
sound { id = "job_done", gain = 0.2, vary = 0, takes = 1, room = { 0.9, 0.24, 2400 }, lp = 1800, layers = {
	{ wave = "sine", f = 415, a = 0.01, d = 0.36, gain = 0.62 },
	{ wave = "sine", f = 416.66, a = 0.014, d = 0.252, gain = 0.16 },
	{ wave = "sine", f = 493.85, a = 0.01, d = 0.324, gain = 0.045 },
	{ wave = "sine", f = 971.1, a = 0.004, d = 0.18, gain = 0.03 },
	{ wave = "sine", f = 1801.1, a = 0.003, d = 0.126, gain = 0.014 },
	{ wave = "noise", bp = 477.25, q = 1.1, a = 0.004, d = 0.011, gain = 0.2 },
	{ wave = "sine", f = 415, at = 0.55, a = 0.06, d = 0.13, gain = 0.16 },
	{ wave = "sine", f = 417.075, at = 0.57, a = 0.072, d = 0.13, gain = 0.08 },
	{ wave = "sine", f = 622.5, at = 0.5, a = 0.1, d = 0.2, gain = 0.17 },
	{ wave = "sine", f = 625.6125, at = 0.52, a = 0.12, d = 0.2, gain = 0.085 },
	{ wave = "sine", f = 622.5, at = 1, a = 0.13, d = 0.24, gain = 0.12 },
	{ wave = "sine", f = 625.6125, at = 1.02, a = 0.156, d = 0.24, gain = 0.06 },
	{ wave = "sine", f = 933.75, at = 1.3, a = 0.12, d = 0.22, gain = 0.05 },
	{ wave = "sine", f = 938.4187, at = 1.32, a = 0.144, d = 0.22, gain = 0.025 },
} }

sound { id = "job_failed", gain = 0.2, vary = 0, takes = 1, room = { 0.9, 0.24, 2400 }, lp = 1800, layers = {
	{ wave = "sine", f = 415, a = 0.01, d = 0.36, gain = 0.62 },
	{ wave = "sine", f = 416.66, a = 0.014, d = 0.252, gain = 0.16 },
	{ wave = "sine", f = 493.85, a = 0.01, d = 0.324, gain = 0.045 },
	{ wave = "sine", f = 971.1, a = 0.004, d = 0.18, gain = 0.03 },
	{ wave = "sine", f = 1801.1, a = 0.003, d = 0.126, gain = 0.014 },
	{ wave = "noise", bp = 477.25, q = 1.1, a = 0.004, d = 0.011, gain = 0.2 },
	{ wave = "sine", f = 415, at = 0.55, a = 0.06, d = 0.13, gain = 0.12 },
	{ wave = "sine", f = 417.075, at = 0.57, a = 0.072, d = 0.13, gain = 0.06 },
	{ wave = "sine", f = 276.6667, at = 0.5, a = 0.1, d = 0.2, gain = 0.24 },
	{ wave = "sine", f = 278.05, at = 0.52, a = 0.12, d = 0.2, gain = 0.12 },
	{ wave = "sine", f = 276.6667, at = 1, a = 0.13, d = 0.24, gain = 0.17 },
	{ wave = "sine", f = 278.05, at = 1.02, a = 0.156, d = 0.24, gain = 0.085 },
	{ wave = "sine", f = 184.4444, at = 1.3, a = 0.12, d = 0.22, gain = 0.12 },
	{ wave = "sine", f = 185.3667, at = 1.32, a = 0.144, d = 0.22, gain = 0.06 },
} }

-- A bounty paid out: coins counted onto a tray.
sound { id = "bounty", gain = 0.25, vary = 0.02, layers = {
	{ wave = "struck", object = "coins", pitch = 1.1, gain = 0.55 },
	{ wave = "struck", object = "coins", at = 0.16, gain = 0.6 },
	{ wave = "struck", object = "coins", at = 0.33, pitch = 0.94, gain = 0.75 },
	{ wave = "struck", object = "knock", at = 0.335, gain = 0.35 },
	{ wave = "struck", object = "tray", at = 0.5, pitch = 0.75, gain = 0.55 },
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
