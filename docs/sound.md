# Sound

There are no audio files. Every sound is worked out from numbers, by code small
enough to read in one sitting:

- **One-off sounds** (shots, hits, blasts, clicks) are recipes in
  [`data/sounds.lua`](../data/sounds.lua): a few layers (torn noise, grains, stacks of
  harmonics), each with a filter and a fade, and the room it goes off in. They're rendered once, a few takes each,
  while the game loads, then played back.
- **Steady sounds** (engines, beams, drills, tractor beams, missiles, wind,
  station hum, open space) follow what's happening, so they are worked out as
  they play (`src/sound/voices.lua`). An engine follows its throttle,
  afterburner and side jets; a drill bogs down when it bites.

## Why this way

Making it live is cheap. On the cloud container's CPU (`luajit
tools/sound/render.lua bench`), as a share of one core:

| | |
|---|---|
| One engine | 0.3% |
| An ordinary session (measured in the running game) | about 3% |
| A full fight: 28 steady sounds and 40 one-offs at once | about 9% |
| Making every one-off sound at scale 1, once, at start | 3 s |
| Memory, with every weapon's sounds ready | about 60 MB, never more than 96 |

A session's sounds are all ready about 12 s after the game opens; until then one
that isn't is made on the spot, or a near size stands in.

All of it runs in a thread of its own, so none of that comes out of the frame.
The one-offs are kept rather than remade per shot only because nothing about
them changes once they start.

What it buys: a sound's size is a number. Bigger things ring lower and longer
(`scale`), so one explosion recipe covers a drone and a freighter, and a new or
modded gun gets a fitting sound from its ammo and damage with nothing to author.

## How it fits together

| File | What it does |
|---|---|
| `src/sound.lua` | Game side. Listens to events (`fire`, `hit`, `kill`, `explosion`, ...), looks at the ships near you each frame, and sends one message a frame. Reads the game, never changes it |
| `src/sound/thread.lua` | The audio thread: keeps about 60 ms queued ahead of what's playing |
| `src/sound/mixer.lua` | Sums everything: direction, distance, echo, what gives way to what, a limiter |
| `src/sound/voices.lua` | The steady sounds |
| `src/sound/synth.lua` | Renders a recipe |

Rules:

1. **What you see is what you hear.** Distance is measured in half screens, so
   zooming out brings more into earshot and makes each thing quieter. Far
   things lose their treble and gain echo.
2. **Your own ship is loudest.** Other ships' engines are quieter and duller.
3. **The simulation doesn't know.** Nothing in `src/sound*` changes the world or
   calls `love.math.random` (LÖVE shares it between threads, so even the audio
   thread must not); `tests/sound.lua` checks. Tests, probes and tools run with
   the audio modules off (`conf.lua`).

## Where a sound is

A dozen sounds in one spot are mush, however good each is. `heard()` in
`src/sound.lua` turns a place on the map into a direction and a distance, and the
mixer makes them audible:

- **Direction:** the far ear hears it up to 0.66 ms later, quieter and duller.
  Your own guns sit where they're mounted; a hit on you comes from whoever fired.
- **Behind you** (below you on the screen) is duller.
- **Distance:** the sound itself sinks and loses treble while its reflections
  come up: one off to each side, then the open dark behind them. Inside a station
  they are shorter and brighter.
- **Whose hull:** a hit on you is crisp and thin (`hit_own`, `burn_own`). The same hit
  on anyone else is dull and mostly echo, however close (`murky` in `Sound.at`).
- **Giving way:** near sounds push far ones down for a moment, engines duck under
  blasts, and far things leave the lowest notes to near ones.
- **Screens** have no place: no echo, no direction. That keeps them apart from the
  world.

## What makes one sound real

Three sets of these were thrown out. What was wrong with them is worth not
repeating; `tools/sound/measure.py` puts numbers on it:

- **Beeps.** One sine, square or triangle above a few hundred Hz is a console
  game. Use noise, or a `stack` of harmonics pushed by `drive`.
- **Bells.** Anything that feeds back into itself (`shell`, `comb`, a `ring`, an
  ordinary reverb) has notes of its own. Put on every sound it gives them all the
  same metal tail. The echoes are now plain copies at random moments
  (`Synth.taps`), which can't ring. Only a round on armour still does.
- **Tinny.** Weight is 80 to 400 Hz, and treble is heard far louder than it
  measures. A heavy sound needs some of both.
- **Underwater.** The cure for tinny was a low-pass (`lp`) over whole recipes, and
  that was worse: it takes the front off a sound. The missile, which was liked from the
  start, has half of what you hear above 1.5 kHz; the lidded torpedo had 1%. Leave
  the recipe crisp and let distance dull it.
- **Mud.** A blast with most of its sound between 250 and 1000 Hz has neither weight
  nor crack. Recorded ones peak at 60 to 120 Hz, with a second, smaller hump at 2 to
  8 kHz. Make those as separate layers and leave the recipe's `drive` low: driving them
  together fills the middle.
- **One filter, one fade.** Static through a sliding filter with a fade on it is how an
  Atari did it, however many layers there are. In a recording every band moves by
  itself, the turbulence has every speed in it at once, and each scrap is its own
  impact. That's what `shock`, `fire` and `through` are for.
- **The opening note.** A sine dropping from 120 to 55 Hz under a blast is heard as a note.
  Use `shock` for weight.
- **Pumping.** Turbulence slower than about 12 times a second is heard as one bang getting
  louder and quieter.
- **Flat.** A blast rendered as loud as a bullet hit is heard 13 dB quieter, because the
  ear hardly counts its lows. Blasts are played louder and marked `big`, so they stay
  in front of small sounds nearer by. Check a fight, not only one sound at a time.
- **Lasers** are a monitor degaussing. The pulse is the beam's own voice (`wave = "beam"`)
  struck once and left to buzz out under the next shot: two models of its own
  sounded worse, and every shorter tail lost the degauss. The beam holds its strength for as long as it's on. A laser landing only sizzles: light doesn't strike anything.
- **Bass drum.** A near-pure hum under 100 Hz dying away is an 808. The beam's hum sits an
  octave up and rattles; the pulse keeps the low hum and has the rattle as a bite on its front.
- **Ray guns.** A low-pass closing fast on a blast is a laser gun, whatever is under it. A
  recipe is the blast up close; one marked `big` (blasts) or `muted` (guns) is muted by a filter the mixer sets from
  its distance and then leaves alone.
- **Taps.** A recorded blast swells and holds for half a second or more. One that
  is loudest at once and dies is something being hit.
- **Pipes and static.** Many small knocks heard through something around 100 to 200 Hz are PVC
  pipes, and `tear` or `grains` on top is digital noise, whatever it's meant to be scraping.
  Few knocks, each heavy (`through` from 45 to 80 Hz, with a quieter bright one on its front), and
  air for the movement. Taking the loudest layer out of a recipe turns up all the others:
  compare the levels before and after.
- **Small real things.** Latches, crates, doors: don't invent them out of `shock` and `tear`.
  A low `shock` is nearly a square wave, which is heard as clipped, and a longer ring to hide that is
  tubular bells. Use `wave = "struck"`, whose resonances are measured from real objects.
- **Clean.** The collision with less `drive`, a brighter front and a `room` lost all its character. These sounds are driven
  hard on purpose: leave it in.
- **Sameness.** Each sound has its own rhythm, length and texture: the scatter gun
  has a pump, the drone a rotor, a trade a counter and a stamp, and the lasers are
  a monitor degaussing.

## Adding or changing a sound

- **A one-off:** add a `sound { }` to `data/sounds.lua` (the layer format is at
  the top of it), then play it: `Sound.ui(id)` for a screen, `Sound.at(id,
  scale, gain, x, y)` in the world, or a new line in `listeners` in
  `src/sound.lua` for an event.
- **Blasts:** one explosion for everything that goes off, and `explosion_large` from a radius of 130. Which weapon it came
  from doesn't need its own.
- **Things coming apart:** nothing explodes. `ship_death` is something big breaking, and then the engine coughing, each time later and weaker, until it stops.
  `breakup` is one piece coming off something bigger, a snap and a knock, and does for wrecks, containers and dead satellites by size. Both are
  plainer and quieter than the collision (`ram`). Tried and turned down: strings of knocks, car crashes rebuilt from noise, anything with the
  collision's own metal in it (a ship dying was heard as a bump, and a small piece as a xylophone: 83% of it was one note), gusts of noise for
  the engine failing (wind), and implosions, which were far too dramatic.
- **Cargo:** `Sound.cargo` picks one of four sizes by volume times count. A pickup is one latch and a
  jettison is one strap, each lower, longer (`long`) and louder the bigger it is. One object in four sizes
  is what makes a set: four different objects didn't match, and one hit laid over them was all you heard.
- **Captains' voices:** `src/sound/babble.lua` turns a line into syllables (`say_*`, garbled vowels through
  a bad radio) from the letters on the screen. Pitch, pace and lilt come from the captain's id, so each
  keeps their own. Only what is in quotes is spoken, or a bulletin being read out. The call window says
  when a line shows (`said`); a new line or the end of the call cuts it off.
- **Alarm, notice, till:** the alarm is a klaxon, a low buzzer that winds up and runs down behind a horn's
  three bands. `message` (someone calling you) and `notify` (everything else)
  come from one pocket radio, after the PDA in S.T.A.L.K.E.R., and `comms` is the line opening; a pager's buzz was
  turned down twice. The till (`cash`) needs all of its parts to be heard as one: a ratchet, a bell
  around 2.4 kHz that rings for a second, and a drawer with coins. A short bell alone wasn't a cash register.
- **Jobs:** `job_done` and `job_failed` are one soft, low strike after EVE Online's message notice, with echoes
  that swell in a fifth further up or down each time, for quests and for what you carry on
  contract (`quest_completed`, `contract_done` and their failures). A bounty payout is a notice marked `paid`, and plays
  `bounty` instead of `notify`.
- **Where shots land:** `impact` is emitted for rounds and for pulse lasers (`cause == "laser"`) on anything that isn't a ship: `burn_rock`
  on rock, `hit_burn` on metal. A beam's own voice changes instead while it touches something.
- **Near misses:** `nearMisses` in `src/sound.lua` finds the moment somebody else's gun round or shell was closest to you and plays
  `near_miss` from that side, louder the closer it was. Nothing in the simulation knows about it.
- **In a fight:** `missile_warning` is one pulse; `missileWarning` in `src/sound.lua` sends them from the
  missile's side, every 0.5 s far off down to 0.075 s at the end. `dry` and `flare` are events for an empty
  gun and for flares. Using something from the hold plays `mend` once a second, then `mend_done` or `mend_off`.
- **Out in space:** both of these last as long as what they stand for, so they are steady sounds and not
  one-offs. `tow` is a magnet rumbling on one low note for as long as a beam holds something (yours, or a
  station's, gate's or mass driver's on you, which is bigger); getting louder with the load spoilt it. `scan` is a
  hospital's magnet scanner hammering through your hull: `scanned` in `src/sound.lua` moves it from end to end and
  back, and each stretch of the ship has its own beat.
  Neither may have a chord: one machine's note is fine, but two notes in tune are music, and the pads and
  the transporter's shimmer that came before these were turned down for it, however good they sounded.
- **At the station:** `repairs` in `src/sound.lua` runs an impact wrench (`wrench_1` to `wrench_3`) on a bolt
  every couple of seconds while your armor goes up. It is off around the hull, dull and
  quiet, with gaps: you hear it for minutes while you do something else. A wrench is the motor stopped by each
  blow and winding up again, and the puff of air. The blows are noise: with resonances, the same few notes 15
  times a second were a bone xylophone. `handled` is the event for your hands in a hold (`src/ui/cargo.lua`):
  `up_*` and `down_*` in four sizes, and `fit` and `unfit` for a module.
- **Airlock:** docking is air, two bolts and a motor driving the door to its stop; undocking is only the air
  and the door. Both hold one rendering (`seed`), because that take was approved by ear, and both are the
  same for every hull. A motor is pitched (`wave = "stack"`, one shaft speed and its gear teeth); filtered
  noise only sounds like wind.
- **A weapon:** nothing to do. To give one its own sound, set `weapon.sound = id`
  on its module.
- **A mod:** a `sound { }` with an existing id replaces it. Put it in the mod's
  `data/sounds/` folder.
- **A steady sound:** a function in `voices.lua` and a `voice(...)` line in
  `src/sound.lua`.

- **A new real object:** `tools/sound/struck.py` measures a short recording (140 resonances, each
  with its own start, pitch and decay) and prints a new `data/struck.lua` with it added. The game has the numbers, not
  the recording. Only use recordings that are free to use: the ones there now are CC0, from Kenney's packs and OpenGameArt (the bells).

Render to WAV without starting the game (needs `luajit`):

```
luajit tools/sound/render.lua out              every recipe
luajit tools/sound/render.lua out explosion 2  one, at twice the size
luajit tools/sound/render.lua out scenes       engines, drill, a fight...
```

To record the real game without a sound card, point OpenAL at a file: a config
with `drivers = wave` and `[wave] file = /tmp/game.wav`, named in `ALSOFT_CONF`,
then run `love . --bridge`. `require("src.sound").report` over the bridge says
how hard the thread is working and how many times it ran dry (`gaps`).

`love . --test sound` checks the recipes, the mixer and that every weapon has a
sound. `love . --nosound` plays without any.

## Ambiance and music

Out in open space there is no music, so that a planet's carries weight when it comes up. There is the ship's power bus
(`Voices.deep`) and a soft click or clack now and then (`ship` in `data/ambience.lua`), and that is all: no wind, no
voices, nothing loud. Going through a belt there is rock ticking off the hull, low and crumbling (`Voices.grit`), and through a
ring, ice (`fields`), by how much of it is within 4,000 px. A station is its hum (`Voices.station`, approved by ear and left
alone) with more laid over it. Both are put together in [`data/ambience.lua`](../data/ambience.lua) by
`src/sound/around.lua`:

- **Layers** are steady sounds (`src/sound/textures.lua`): a hall's hollow air, motors, racks of fans, gas in pipes,
  metal under strain, a distant crowd, the music from a lift, ring ice.
- **Motion**: a belt's rock and ring ice are there only while you move, and the ship's clicks come more often the faster you
  go (`move`).
- **Events** are one-offs heard now and then from far off: doors, hoists, presses, a wrench, loads set down, the
  station's speakers (`amb_*` in `data/sounds.lua`, made of the parts of the airlock and the cargo sounds, which were
  liked).

A station gets its mix from its `role` in `src/world_layout.lua`, and a little more from whose it is. To add a texture, write the function and give it a place in `data/ambience.lua` and in `PANS` (to
one side) or `WIDE` (all round you) in `src/sound.lua`.

Places have their own music. `Sound.closest` finds the nearest planet, moon or port and how near it is: full from well
inside its map, gone 35,000 px past the edge. Docked, there is none: even faint chords fight the station's hum,
so it steps back as you come up to a station.

`data/music.lua` gives each place its character as a few numbers (key, scale, chords, tone); moons and ports borrow
their planet's or their faction's in another key. `src/sound/music.lua` works the music out from them as it plays, so it
never loops. Each group of places has its own instrument as well (`tone`, `src/sound/tones.lua`): a choir on Mars, brass
at Ceres, an organ at Providence, glass at Mercury, pipes at Uranus, reeds for the Brand. A fight comes up over it in the same key as hits near you add up (`heat` in `src/sound.lua`), and goes again
about twenty seconds after they stop. Music is not under the pause menu's hush, and has its own level in Settings.

The style is the EYE Divine Cybermancy and EVE Online soundtracks: synth pads that bleed into each other. What was wrong
with the first set:

- **Tornado siren.** Each voice slid to its next note, through a resonant filter that swept by itself. Nothing may slide
  now: a new note fades in while the old one is still fading out (`tests/sound.lua` checks), and filters barely move.
- **Too loud and too pushy.** It drowned the station. Compare levels with the hum, not with silence.
- **The sea.** Noise that swells and sinks every few seconds is waves, whatever it was meant to be. Noise holds steady;
  what moves is small, quick, or a machine being switched on and off (`tests/sound.lua` checks open space).
- **A dozen pads that blur together.** Keys, chords and filter settings don't tell places apart by ear. A different way of
  making the sound does.
- **Wind.** Any steady noise, in space or in a station: air, a roar, a rush that follows your speed, a duct, breath in
  a crowd's voices. It covers everything else. Low noise also flutters, which is air buffeting. A run of small knocks is
  ring ice, so only ring ice may be one.
- **Music in space.** Pads out there, however quiet, take the weight from a planet's music.
- **Too much in space.** Booms, radio, a pump: the hum and an occasional click were right, and everything added was too
  much.
- **An organ in the station.** The hum is three pure tones, `hall` is a chord, and a motor or a rack of fans holds a
  note. Loud and steady they are an organ with a key held down. Where people pass through (residential, trade, customs)
  the hum is well down and nothing else runs: machinery there is single things happening, one after another.
- **BWOOOM.** The hoist and the motor door are one long rising pull. Rare and faint they are fine; as the sound you hear
  most, they are all there is.
- **Howling.** Many voices through narrow mouths, all of them in one octave, are a wind on a mountain pass. A crowd needs
  a buzz at the throat and loose formants, so that it is spread over the whole range of speech.
- **Tunes.** Footsteps made of struck things (seven knocks at seven pitches) were a tune.
- **Stations with nobody in them.** A crowd in the distance, somebody talking nearer by and the speakers say people live
  there. The first crowd was six voices of one vowel each: random beeps. This one is 32 people who each talk in phrases,
  too many and too far off to follow (`Voices.crowd`). Keep it well behind the speakers and the lifts: up close it is
  a hive of bees. At customs people only pass by now and then (`Voices.passing`).
- **Dead air.** With nothing steady running, a place falls silent between its noises. Customs has the same work
  going on further off, often and faintly, under the near ones.
- **Three stations that are one station.** Give each its own things. Where people live it is soft: lifts, carts on soft
  wheels, the lifts' music. Nothing clangs.

The whale at Pluto is silent. A groan, then cold hollow air, were both wrong for it.
