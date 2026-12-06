# MCP debug bridge

Lets Claude (or any MCP client) look at and drive the game while it runs:
read NPC records and live bodies, run Lua against the live `game`, pause and
step the sim, press keys and take screenshots. It exists for bugs that only
show up in a real session, such as rocks left behind after a mid-ride map load
or NPCs parked in empty space, which headless tests and probes miss.

It has two pieces:

- **`src/debug_bridge.lua`**, inside the game. A non-blocking LuaSocket server
  on `127.0.0.1:7777`, polled once per frame from `love.update`, so every
  command runs on the main thread between sim steps. It is **off** unless the
  game is started with `--bridge`, and it only listens on localhost, because
  `eval` runs any Lua it is sent.
- **`tools/mcp_bridge/server.js`**, outside the game. A small MCP server (stdio,
  plain Node 18+, no npm packages) that turns tool calls into one JSON line
  each on that socket. `.mcp.json` at the repo root registers it for Claude
  Code as `threshold`.

## Setup on Windows

1. Install [Node.js](https://nodejs.org) 18 or newer (`node --version` in a terminal to check).
2. Start the game with the bridge on, from the repo folder:

   ```
   cd C:\Users\alek\Documents\GitHub\Threshold
   "C:\Program Files\LOVE\love.exe" . --bridge
   ```

   Use `--port 7778` to pick another port (then set `THRESHOLD_BRIDGE_PORT=7778`
   for the MCP server too). Windows may ask whether LÖVE can use the network;
   the bridge only needs localhost, so "Private networks" or even denying it is fine.
   `--bridge` skips the title intro and loads the newest save, like the other `--` flags.
3. Claude Code started in the repo folder picks up `.mcp.json` and asks once
   whether to enable the `threshold` server. To add it by hand instead:

   ```
   claude mcp add threshold -- node C:\Users\alek\Documents\GitHub\Threshold\tools\mcp_bridge\server.js
   ```

4. In Claude Code, `/mcp` should list `threshold` as connected. Ask for
   `game_status` to check that it reaches the game.

## Using it from a cloud thread

The socket is only open on the PC that runs the game, so a cloud thread works
through a Remote Control session in the repo folder on that PC. A quick check
that everything is up, without the Claude Code MCP setup:

```
node tools/mcp_bridge/server.js
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"game_status","arguments":{}}}
```

(type or pipe the two JSON lines in). "Game not reachable" means the game
isn't running with `--bridge`. `game_eval` and `game_key` change the user's
live world, and through autosave their save, so look first and change only
what the task needs.

## Tools

| Tool | What it does |
|---|---|
| `game_status` | Sim time, map (`game.fieldId`), player position and hull, docked station, entity counts by kind, pause state, fps |
| `game_eval` | Runs Lua with `game`, `data` and `dump(v, depth)` in scope; `require` works. An expression is returned as is, statements need `return`. `print` output comes back too. Returned tables are dumped to `depth` (default 3); Box2D bodies come back as position, velocity and angle |
| `game_entities` | Live entities in the current map, nearest the player first (filters: `kind`, `x`/`y`, `radius`, `limit`) |
| `game_npcs` | A-Life records with label, ship, state, area and controller (from `src/alife_trace.lua`), and whether each has a body; `npc` returns one record in full |
| `game_pause`, `game_resume` | Freeze or unfreeze the sim; drawing goes on |
| `game_step` | Pauses and advances exactly N fixed 120 Hz steps with the last player input held |
| `game_screenshot` | PNG of the next drawn frame, scaled to `maxWidth` (default 1280) |
| `game_key` | Presses and releases a key through `love.keypressed` |

Examples for `game_eval`:

```lua
-- where is every cycler hull right now
local C = require("src.cyclers"); local t = game.universe.clock
local out = {} for _, l in ipairs(C.loops()) do out[l.id] = C.state(l, 1, t) end return out
-- rocks in the current map
local n = 0 for _, e in ipairs(game.entities) do if e.kind == "asteroid" then n = n + 1 end end return n
```

## Live smoke test

`python3 tools/smoke/live_smoke.py [--seed N]` starts the game on a fresh
world (a temporary save folder, under `xvfb-run` when there's no display),
then drives it over the bridge: Earth, out into Earth system space, into
Luna, Pluto and down the lane to Milliways, then back to Earth system space
to wait for a cycler and fly beside it. Throughout it checks that no A-Life
ship is awake in two live maps (`Live.maps`), that no mid-trip ship sits
still for `--still` game seconds, and that the game doesn't error. It runs at
`T.timeScale` 4 and takes about five minutes. Run it after changes to map
handoffs, side scenes, lanes or cyclers; `love . --test` doesn't cover the
real frame loop.

Eval globals last one call: the script keeps its state in
`package.loaded.threshold_smoke`.

## Protocol

One JSON object per line each way, so `nc 127.0.0.1 7777` works for poking at it:

```
{"id":1,"cmd":"eval","code":"return game.fieldId"}
{"id":1,"ok":true,"result":{"output":[],"value":"earth_orbit"}}
```

Commands are the functions in `Bridge.commands`; a new one there needs a
matching entry in `TOOLS` in `server.js`. Keep the bridge out of test runs and
release builds: it only starts on `--bridge`.
