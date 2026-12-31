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

	A layer:
	  wave   noise, crackle (random clicks, f of them a second), sine, tri,
	         saw, square, or fm (metallic: ratio and index set how clangy,
	         indexDecay how fast it turns pure)
	  f      pitch in Hz. { from, to, seconds } slides, as do the filters
	  lp, bp, hp   low-pass, band-pass or high-pass filter in Hz, q = how sharp
	  at     when it starts      a  fade in      h  hold      d  fade out
	  gain, drive, trem = { times a second, depth 0..1 }

	Everything is written for scale 1 (a medium gun, a small ship). The game
	asks for other scales and pitch and length follow, so don't write a
	small, medium and large version of a sound.

	A weapon module picks its own firing sound with weapon.sound = id. Left
	out, it goes by the weapon's kind and ammo (src/sound.lua, Sound.fireSound).
]]

-- Weapons ---------------------------------------------------------------------

-- Autocannon: a hard crack over a short thump, and the bolt.
sound { id = "fire_gun", gain = 0.62, drive = 1.5, takes = 4, layers = {
	{ wave = "noise", hp = 1800, d = 0.007, gain = 0.7 },
	{ wave = "noise", lp = { 4200, 420, 0.03 }, d = 0.045, drive = 2, gain = 0.9 },
	{ wave = "sine", f = { 210, 58, 0.022 }, d = 0.036, gain = 0.68 },
	{ wave = "fm", f = 1350, ratio = 1.41, index = 2, at = 0.04, d = 0.012, gain = 0.1 },
	{ wave = "noise", bp = { 900, 350, 0.1 }, d = 0.09, gain = 0.16 },
} }

-- Explosive shells: slower and far heavier, with the breech closing after.
sound { id = "fire_artillery", gain = 0.85, drive = 2.5, layers = {
	{ wave = "noise", hp = 1200, d = 0.012, gain = 0.6 },
	{ wave = "noise", lp = { 2600, 170, 0.07 }, d = 0.18, drive = 3, gain = 1 },
	{ wave = "sine", f = { 130, 34, 0.06 }, d = 0.144, gain = 0.93 },
	{ wave = "noise", lp = { 700, 120, 0.3 }, d = 0.36, gain = 0.4 },
	{ wave = "fm", f = 410, ratio = 1.53, index = 3, indexDecay = 0.03, at = 0.3, d = 0.05, gain = 0.13 },
	{ wave = "noise", bp = 1500, at = 0.3, d = 0.015, gain = 0.2 },
} }

-- Scatter shells: several cracks on top of each other.
sound { id = "fire_scatter", gain = 0.72, drive = 2, layers = {
	{ wave = "noise", hp = 1500, d = 0.01, gain = 0.8 },
	{ wave = "noise", hp = 1300, at = 0.011, d = 0.012, gain = 0.6 },
	{ wave = "noise", hp = 1100, at = 0.025, d = 0.018, gain = 0.45 },
	{ wave = "noise", lp = { 3800, 300, 0.06 }, d = 0.11, drive = 3, gain = 1 },
	{ wave = "sine", f = { 160, 45, 0.04 }, d = 0.066, gain = 0.68 },
	{ wave = "crackle", f = 260, bp = 2600, at = 0.02, d = 0.08, gain = 0.3 },
} }

-- Pulse laser: a discharge, not a "pew": the slide is quick and there's a
-- low knock from the capacitor under it.
sound { id = "fire_pulse", gain = 0.5, drive = 1, takes = 4, vary = 0.04, layers = {
	{ wave = "fm", f = { 1500, 240, 0.045 }, ratio = 0.5, index = 3, indexDecay = 0.06, d = 0.075, gain = 0.8 },
	{ wave = "saw", f = { 1120, 180, 0.05 }, lp = { 6000, 700, 0.06 }, d = 0.065, gain = 0.45 },
	{ wave = "sine", f = { 240, 70, 0.02 }, d = 0.06, gain = 0.8 },
	{ wave = "noise", hp = 5000, d = 0.012, gain = 0.4 },
	{ wave = "crackle", f = 400, hp = 3500, d = 0.07, gain = 0.2 },
} }

-- Missile: kicked out of the tube, then the motor lights.
sound { id = "fire_missile", gain = 0.6, drive = 1.2, layers = {
	{ wave = "sine", f = { 170, 55, 0.03 }, d = 0.036, gain = 0.62 },
	{ wave = "noise", bp = 1100, d = 0.012, gain = 0.6 },
	{ wave = "noise", bp = { 380, 2400, 0.16 }, q = 1.4, at = 0.05, a = 0.05, d = 0.2, gain = 0.9 },
	{ wave = "noise", lp = { 200, 900, 0.1 }, at = 0.05, a = 0.03, d = 0.22, drive = 2, gain = 0.5 },
} }

-- Torpedo: a pneumatic shove and a drive that winds up as it leaves.
sound { id = "fire_torpedo", gain = 0.8, drive = 2, layers = {
	{ wave = "sine", f = { 110, 32, 0.05 }, d = 0.12, gain = 0.87 },
	{ wave = "noise", hp = 2500, a = 0.01, d = 0.09, gain = 0.35 },
	{ wave = "saw", f = { 60, 210, 0.25 }, lp = { 300, 1500, 0.25 }, at = 0.06, a = 0.1, d = 0.2, gain = 0.5 },
	{ wave = "noise", bp = { 260, 1300, 0.3 }, at = 0.06, a = 0.08, d = 0.3, gain = 0.8 },
} }

-- Drone: clamps let go, then a small motor spins up.
sound { id = "fire_drone", gain = 0.5, layers = {
	{ wave = "fm", f = 300, ratio = 1.47, index = 3, indexDecay = 0.02, d = 0.04, gain = 0.6 },
	{ wave = "noise", bp = 900, d = 0.02, gain = 0.7 },
	{ wave = "saw", f = { 90, 520, 0.18 }, lp = 1600, at = 0.08, a = 0.06, h = 0.1, d = 0.09, gain = 0.35 },
	{ wave = "noise", hp = 3000, at = 0.08, a = 0.05, d = 0.12, gain = 0.12 },
} }

-- Hits ------------------------------------------------------------------------

-- A round on armour plate.
sound { id = "hit_metal", gain = 0.5, drive = 1, takes = 5, vary = 0.16, layers = {
	{ wave = "noise", bp = 2300, d = 0.008, gain = 1 },
	{ wave = "fm", f = 470, ratio = 1.47, index = 3, indexDecay = 0.03, d = 0.05, gain = 0.5 },
	{ wave = "fm", f = 1130, ratio = 2.76, index = 1, d = 0.025, gain = 0.2 },
	{ wave = "sine", f = { 150, 70, 0.02 }, d = 0.04, gain = 0.8 },
} }

-- A round into rock: a dull chip.
sound { id = "hit_rock", gain = 0.45, drive = 1, takes = 4, vary = 0.16, layers = {
	{ wave = "noise", bp = { 1500, 600, 0.02 }, d = 0.022, gain = 1 },
	{ wave = "sine", f = { 120, 60, 0.02 }, d = 0.03, gain = 0.6 },
	{ wave = "crackle", f = 220, bp = 1300, at = 0.015, d = 0.07, gain = 0.5 },
} }

-- A laser on plate: it spits instead of ringing.
sound { id = "hit_burn", gain = 0.38, takes = 4, vary = 0.15, layers = {
	{ wave = "crackle", f = 900, hp = 2200, d = 0.06, gain = 1 },
	{ wave = "noise", bp = { 5200, 1800, 0.05 }, d = 0.05, gain = 0.5 },
	{ wave = "sine", f = { 190, 80, 0.02 }, d = 0.035, gain = 0.5 },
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

sound { id = "explosion", gain = 0.9, drive = 3, takes = 4, vary = 0.1, layers = {
	{ wave = "noise", hp = 900, d = 0.014, gain = 0.7 },
	{ wave = "noise", lp = { 3200, 110, 0.13 }, d = 0.3, drive = 4, gain = 1 },
	{ wave = "sine", f = { 82, 27, 0.13 }, d = 0.252, gain = 0.93 },
	{ wave = "noise", lp = { 520, 75, 0.4 }, at = 0.03, a = 0.05, d = 0.5, gain = 0.8 },
	{ wave = "crackle", f = 85, bp = { 2100, 700, 0.4 }, at = 0.08, d = 0.38, gain = 0.35 },
} }

-- Flak bursting: all crack, hardly any body.
sound { id = "airburst", gain = 0.5, drive = 2, takes = 4, vary = 0.12, layers = {
	{ wave = "noise", bp = { 2600, 900, 0.03 }, d = 0.035, drive = 2, gain = 1 },
	{ wave = "sine", f = { 180, 60, 0.02 }, d = 0.03, gain = 0.5 },
	{ wave = "noise", lp = 1100, at = 0.01, d = 0.1, gain = 0.3 },
} }

-- A ship coming apart: the blast, a second one inside it, and the frame
-- groaning as it goes.
sound { id = "ship_death", gain = 1, drive = 3.5, takes = 3, vary = 0.1, max = 5, layers = {
	{ wave = "noise", hp = 800, d = 0.02, gain = 0.7 },
	{ wave = "noise", lp = { 3400, 95, 0.18 }, d = 0.45, drive = 4, gain = 1 },
	{ wave = "sine", f = { 76, 24, 0.18 }, d = 0.36, gain = 0.99 },
	{ wave = "noise", lp = { 2300, 130, 0.1 }, at = 0.21, d = 0.32, drive = 3, gain = 0.65 },
	{ wave = "sine", f = { 98, 31, 0.08 }, at = 0.21, d = 0.156, gain = 0.5 },
	{ wave = "fm", f = { 96, 58, 0.6 }, ratio = 1.37, index = 5, indexDecay = 0.7, lp = 1500, at = 0.12, a = 0.12, d = 0.5, gain = 0.32 },
	{ wave = "crackle", f = 65, bp = { 1900, 600, 0.6 }, at = 0.15, d = 0.6, gain = 0.4 },
} }

-- Ship and station ------------------------------------------------------------

sound { id = "pickup", gain = 0.34, vary = 0.02, layers = {
	{ wave = "tri", f = 587, a = 0.003, d = 0.035, gain = 0.8 },
	{ wave = "tri", f = 880, at = 0.055, a = 0.003, d = 0.06, gain = 0.8 },
	{ wave = "noise", bp = 700, d = 0.01, gain = 0.4 },
} }

sound { id = "eject", gain = 0.4, vary = 0.08, layers = {
	{ wave = "noise", bp = { 1900, 700, 0.1 }, a = 0.005, d = 0.09, gain = 0.6 },
	{ wave = "sine", f = { 140, 70, 0.03 }, d = 0.06, gain = 0.9 },
} }

-- Clamps closing on the hull, then the air equalising.
sound { id = "dock", gain = 0.75, drive = 1.5, vary = 0.05, layers = {
	{ wave = "sine", f = { 88, 40, 0.05 }, d = 0.108, gain = 0.81 },
	{ wave = "noise", lp = { 900, 200, 0.04 }, d = 0.07, drive = 2, gain = 0.8 },
	{ wave = "fm", f = 142, ratio = 1.51, index = 4, indexDecay = 0.1, d = 0.25, gain = 0.3 },
	{ wave = "sine", f = { 105, 50, 0.04 }, at = 0.26, d = 0.072, gain = 0.5 },
	{ wave = "fm", f = 236, ratio = 1.41, index = 3, indexDecay = 0.05, at = 0.26, d = 0.12, gain = 0.25 },
	{ wave = "noise", bp = { 5200, 2400, 0.5 }, at = 0.42, a = 0.05, h = 0.15, d = 0.25, gain = 0.16 },
} }

sound { id = "undock", gain = 0.7, drive = 1, vary = 0.05, layers = {
	{ wave = "noise", bp = { 2600, 5200, 0.3 }, a = 0.02, h = 0.12, d = 0.12, gain = 0.2 },
	{ wave = "fm", f = 205, ratio = 1.47, index = 3, indexDecay = 0.05, at = 0.2, d = 0.1, gain = 0.4 },
	{ wave = "sine", f = { 120, 42, 0.05 }, at = 0.2, d = 0.096, gain = 0.74 },
	{ wave = "noise", bp = { 300, 1300, 0.3 }, at = 0.24, a = 0.15, d = 0.24, gain = 0.45 },
} }

-- The player's own hull is nearly gone.
sound { id = "alarm", gain = 0.36, vary = 0, takes = 1, layers = {
	{ wave = "square", f = 622, lp = 2100, a = 0.004, h = 0.09, d = 0.012, gain = 0.6 },
	{ wave = "square", f = 466, lp = 1900, at = 0.15, a = 0.004, h = 0.09, d = 0.012, gain = 0.6 },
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

sound { id = "ui_open", gain = 0.2, vary = 0.02, takes = 1, layers = {
	{ wave = "tri", f = { 392, 587, 0.03 }, a = 0.004, d = 0.04, gain = 1 },
	{ wave = "noise", bp = { 1200, 3600, 0.05 }, a = 0.02, d = 0.025, gain = 0.25 },
} }

sound { id = "ui_close", gain = 0.2, vary = 0.02, takes = 1, layers = {
	{ wave = "tri", f = { 587, 370, 0.03 }, a = 0.004, d = 0.035, gain = 1 },
	{ wave = "noise", bp = { 3200, 1100, 0.04 }, a = 0.01, d = 0.02, gain = 0.25 },
} }

sound { id = "notify", gain = 0.3, vary = 0, takes = 1, layers = {
	{ wave = "fm", f = 784, ratio = 2, index = 0.8, indexDecay = 0.1, a = 0.003, d = 0.12, gain = 0.8 },
	{ wave = "fm", f = 1175, ratio = 2, index = 0.7, indexDecay = 0.1, at = 0.1, a = 0.003, d = 0.17, gain = 0.7 },
} }

-- Someone opening a channel: squelch, two tones, squelch.
sound { id = "comms", gain = 0.3, vary = 0.04, layers = {
	{ wave = "noise", bp = 1900, q = 2, a = 0.004, h = 0.03, d = 0.01, gain = 0.6 },
	{ wave = "square", f = 930, bp = 1500, q = 1.5, at = 0.05, a = 0.003, h = 0.04, d = 0.008, gain = 0.5 },
	{ wave = "square", f = 1240, bp = 1700, q = 1.5, at = 0.115, a = 0.003, h = 0.05, d = 0.01, gain = 0.5 },
	{ wave = "noise", bp = 2200, q = 2, at = 0.19, h = 0.05, d = 0.015, gain = 0.45 },
} }

sound { id = "cash", gain = 0.3, vary = 0.02, layers = {
	{ wave = "fm", f = 1319, ratio = 1.41, index = 1, indexDecay = 0.03, a = 0.002, d = 0.06, gain = 0.6 },
	{ wave = "fm", f = 1760, ratio = 1.41, index = 1, indexDecay = 0.04, at = 0.06, a = 0.002, d = 0.13, gain = 0.6 },
	{ wave = "noise", hp = 4500, at = 0.06, d = 0.015, gain = 0.2 },
} }
