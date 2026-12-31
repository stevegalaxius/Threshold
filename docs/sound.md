# Sound

There are no audio files. Every sound is worked out from numbers, by code small
enough to read in one sitting:

- **One-off sounds** (shots, hits, blasts, clicks) are recipes in
  [`data/sounds.lua`](../data/sounds.lua): a few layers (torn noise, struck plate, stacks of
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
| A full fight: 28 steady sounds and 40 one-offs at once | about 13% |
| Making every one-off sound at scale 1, once, at start | 3.4 s |
| Memory, with every weapon's sounds ready | about 65 MB, never more than 96 |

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
- **Giving way:** near sounds push far ones down for a moment, engines duck under
  blasts, and far things leave the lowest notes to near ones.
- **Screens** have no place: no echo, no direction. That keeps them apart from the
  world.

## What makes one sound real

The first set sounded like an old console, for reasons worth not repeating
(measured beside recorded effects from an open-source game, as a yardstick only):

- **Length.** A recorded gun takes 0.2 to 1 s to fall by 10 dB. Ours took 0.07.
- **Bare tones.** One sine, square or triangle above a few hundred Hz is a beep,
  and one sliding down fast is a "pew". Use `stack` (dozens of harmonics) or
  `ring` (dozens of resonances of a plate), and `drive` them: distortion is what
  fills in the harmonics.
- **Thumps** are clipped low noise or a driven stack, not a sine sweeping down.
- **Sameness.** Give each sound one thing no other has. `crackle` is for rock.

## Adding or changing a sound

- **A one-off:** add a `sound { }` to `data/sounds.lua` (the layer format is at
  the top of it), then play it: `Sound.ui(id)` for a screen, `Sound.at(id,
  scale, gain, x, y)` in the world, or a new line in `listeners` in
  `src/sound.lua` for an event.
- **A weapon:** nothing to do. To give one its own sound, set `weapon.sound = id`
  on its module.
- **A mod:** a `sound { }` with an existing id replaces it. Put it in the mod's
  `data/sounds/` folder.
- **A steady sound:** a function in `voices.lua` and a `voice(...)` line in
  `src/sound.lua`.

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
