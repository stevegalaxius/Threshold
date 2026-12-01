# Threshold

Threshold is a 2D physics space game about making a living between the planets.
Fly a ship you fitted yourself across a living solar system: trade between
stations, haul freight, mine, salvage wrecks, run contraband past the police, or
hunt pirates for bounties. Everyone else is doing the same work. Haulers, miners,
patrols, pirates and traders follow the same rules you do, on the same job board,
whether you are nearby or not, and the economy moves with them.

> **Pre-alpha.** Threshold is under active development. Things change, saves may
> break between versions, and there is no release build yet.

## The game

- **Flight that feels physical.** Thrust and torque only, with drag instead of a speed
  cap. Light hulls strafe; heavy haulers can only turn. Everything in your hold has mass.
- **Ships you build.** 36 hulls with slot layouts, modules that must fit their slots, and
  a grid cargo hold where every item has a shape.
- **A whole solar system.** Mercury to Pluto, with moons, mass drivers that fire you
  between planets on their real orbits, and about 70 stations belonging to rival powers:
  the Estates, Zhuhai, the Diwan, Jove and smaller players.
- **A real economy.** Stations make, use and run out of things. Prices follow stock,
  shortages ripple outward, and freight has to actually be carried by someone.
- **Your own business.** Take contracts, rent a market stall, place buy orders, put up
  satellites, buy and sell ships.
- **Consequences.** Standing with each faction, heat at each station, and memory of you
  in each NPC. Pirates hail you, police scan your hold, and notable figures can die.

## Running it

Install [LÖVE 11.5](https://love2d.org), then from this folder run `love .`

## Controls

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Main engine / retro thrusters | W / S | Left stick up / down |
| Side thrusters | A / D | Left stick left / right |
| Aim | Mouse | Right stick |
| Primary weapons | Left button | Right trigger |
| Missiles | Right button | Left trigger or right bumper |
| Afterburner | Shift | A |
| Tractor beam (tap to open a wreck, hold to reel in or tow) | E | X |
| Cargo hold, or station screen when docked | Tab | |
| Answer a hail | C | |
| Patch kit | Q | |
| Local map | M | |
| Zoom | Mouse wheel | |
| Save / load newest | F5 / F9 | |
| New ship after death | R | Start |
| Pause menu | Esc | Start |

## For developers

Start with [`CLAUDE.md`](CLAUDE.md) (architecture map, commands, conventions),
then [`docs/`](docs/README.md): [status](docs/status.md), [backlog](docs/backlog.md)
and the [station registry](docs/stations.md). Content is plain Lua in `data/`
([adding content](docs/content.md)); mods go in [`mods/`](mods/README.md).
