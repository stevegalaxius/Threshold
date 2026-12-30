# Adding content

Content is plain Lua tables. To add a gun, put this in any file in `data/`:

```lua
module {
	id = "scatter_s", name = "Scatterbox", maker = "Brute Industries",
	family = "primary", size = "S", mass = 5, powerDraw = 1, price = 2600,
	weapon = { kind = "gun", fireRate = 4, damage = 2, speed = 2200, range = 600,
	           spread = 12, gimbal = 10, knockback = 150, recoil = 60 },
}
```

The comments at the top of each data file list every field. If something's
wrong (a missing field, a module in a slot it doesn't fit), the game stops
with an error naming the file and the problem.

Mods work the same way, from `mods/<modname>/data/*.lua`. A mod can add new
things or replace base ones by reusing their id. Data files run in a sandbox,
so they can only define content.

See also `mods/README.md` for mod folder layout.

## Billboards

- **Where ads show:** `data/billboards.lua`. It lists the ads for each faction's
  buoy lanes and the stations with one beside them, and sets their size and spacing.
- **What an ad looks like:** each is a prop, `data/wrecks/ad_*.lua`. In the
  Shipyard (F2), pick Containers, then open it from the built-in designs. Select a
  part to change its shape, colour or **Text**; the words are sized to fill the part.
- **Saving from F2:** save into the `wrecks` folder. That copy (in
  `mods/shipyard/data/wrecks/`) is used instead of the one in `data/wrecks/`.
  Restart to see it.
- **A new ad:** copy an `ad_*.lua` file, or make a New prop, give it its own id,
  and add that id to `data/billboards.lua`.
