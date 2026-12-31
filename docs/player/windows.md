# Windows

How the game's screens open, move and share the mouse and keyboard with the world behind them. Your hold, jobs, messages and most of a station's tabs are windows you can drag about while you fly or look around. The market and the ships screen are big windows that fill the view above the service bar. The big map fills the screen.

| File | What it does |
|---|---|
| `src/ui/windows.lua` | Frames, order, dragging, snapping, resizing, pins, scrolling, places kept in the settings file. Knows nothing about what a window shows. |
| `src/ui/desk.lua` | Registers every window, the service bar, the two big windows, the docked camera, and who gets each click and key. `main.lua` talks only to this. |
| `src/ui/cargo.lua` | The goods: hold, storage, parked ship, wreck and container windows, and the market. Owns the stack in hand. |
| `src/ui/kit.lua` | `Kit.mouse` (the pointer, or nowhere when another window is in front), `Kit.clip` (nested clipping), text and scroll helpers |

## Rules

- Drag a window by its title bar, resize it from a bottom corner. Edges snap to the screen's edges and to windows beside it. A window too small for what's in it scrolls; inventory cells are always 50 px.
- **Esc** closes the front window. With none left it pauses. **A pinned window** ignores Esc, and comes back open the next time you start the game.
- **Tab** opens and closes your hold, flying or docked. **V** is your squad, **C** hails or answers, **Shift+M** the small local map.
- The front window gets a key only if it uses it; flight gets the rest. Clicking out in the world takes the keys away from it, except from a call or a gate's list.
- Places, sizes and pins are kept in the settings file with the screen size they were set on. On a smaller screen a window moves back into view; on the old one it goes back. **Reset window layout** is in the pause menu.
- Goods drag between any two windows. Let go over open space in flight and they're ejected (EJECT shows at the cursor first). Let go anywhere else that won't take them and they go back.

## Flying with windows open

The ship follows the mouse and the guns fire as usual. With the pointer over a window, the bar or the hotbar while the hold is open, clicks and the wheel belong to that and the ship holds its last heading (`Desk.blocksMouse`). A button pressed on a window stays the window's until it is let go, wherever the pointer goes. A notification takes a click (it opens Messages) but not the aim.

A gamepad flies and aims with windows open, but can't work the windows.

## Docked

The ship is parked and the camera is free: drag or W A S D to look around (as far as `T.dockPan`), wheel to zoom, Home to come back. Click a ship or station to see who it is. The same goes for a cycler.

The service bar above the hotbar has the station's name, your credits, the station's tabs, Undock, and your own windows. It is the only place tabs are picked, and it stays put whatever is open. Clicking an open tab closes it. In flight only your own are there, and only while a window is open. Undocking closes the station's windows, pinned or not, and the ones that were open come back when you next dock. Yours stay.

| Tab | Kind | What's in it |
|---|---|---|
| Market | big window | Shops, your stall here, ordering goods to here |
| Jobs | window | Your jobs, requests, freight, bounties |
| Storage | window | Your storage here (a forward base's locker) |
| Ships | big window | Hangar, repair, shipyard, ordering a ship, moorings |
| Captains | window | Captains docked here, notables who stay here, your squad |
| Station | window | Who runs it and how they see you; industry; supplies; buying a stake; the clone bay |
| Departures | window | Cycler times, or the stops ahead when aboard one |
| News | window | Headlines, the ticker, the press desk |

Market and Ships show one at a time, with their panes and a line of help in the title bar. Opening one puts your other windows away, except pinned ones, and closing it (its x, Esc, or its button on the bar) brings them back. Anything else you open meanwhile goes on top of it. At the shops, Hold and Storage on the bar pick what the market's own left panel shows.

A tab a station has nothing for isn't shown. An offer laid out in the market stays on the counter while you're docked, whatever else you open, and goes home when you undock, save or change shop.

## Open anywhere

| Window | What's in it |
|---|---|
| Hold | The ship you fly: goods and equipment |
| Jobs | The jobs you hold |
| Business | Satellites, stalls and their sales, stakes, orders on the way, parked ships, storage, where you wake if you die |
| Squad | Your hires, where they are, their orders, the ones you lost |
| Standing | What the factions think of you, and the papers |
| News | The papers you subscribe to |
| Messages | Notices and demands |
| Map | A small local map; the wheel zooms it |

Wreck, container, parked ship, call, gate list, gate warning and contact windows open by themselves and go when what they show does.

## Adding a window

`WM.define(id, def)` in `desk.lua` (`big` there for one that fills the view); the fields are listed at the top of `windows.lua`. Draw inside the rect you're given (or `Station.body()`, which points at the same place), use `Kit.mouse()` and `Kit.clip()` instead of LÖVE's own, and return the height you needed if the frame should scroll it. For a button on the bar add it to `OWN` or `Desk.TABS`.

Tests: `tests/windows.lua` (`love . --test ui`) drives the mouse; `love . --test screens` and `love . --screenstest` draw every tab and window at every station, the second in a 960x540 and a 1920x1080 window by turns.
