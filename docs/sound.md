# Sound

There are no audio files. Every sound is worked out from numbers, by code small
enough to read in one sitting:

- **One-off sounds** (shots, hits, blasts, clicks) are recipes in
  [`data/sounds.lua`](../data/sounds.lua): a few layers of noise or tone, each
  with a pitch, a filter and a fade. They're rendered once, a few takes each,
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
| One engine | 0.15% |
| An ordinary session (measured in the running game) | about 2% |
| A full fight: 28 steady sounds and 40 one-offs at once | about 8% |
| Making every one-off sound at scale 1, once, at start | 0.4 s |
| Memory, with every weapon's sounds ready | about 30 MB, never more than 48 |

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
| `src/sound/mixer.lua` | Sums everything: panning, distance, echo, engines ducking under blasts, a limiter |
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
