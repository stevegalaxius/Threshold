# Adding content

Content is plain Lua tables in `data/` (or `mods/<mod>/data/`), loaded by
`src/data.lua` in a sandbox: a data file can only define content. Reusing an
id replaces the base definition. If something's wrong (a missing field, a
module in a slot it doesn't fit), the game stops with an error naming the
file and the problem. The comments at the top of each data file list every
field: `data/ships/*.lua` for hulls, `data/modules.lua` for modules,
`data/items.lua` for goods and ammo.

Ships, weapons and icons are drawn in the Shipyard (F2). Other modules
(engines, reactors, utilities) are short hand-written files.

## The loop: make, save, reload, use

1. **Make it in F2.** Pick the tab (Hulls, Weapons, Icons), press *New hull*,
   *New weapon* or *New icon*, or open an existing one to start from. Set the
   id and name at the top.
   - A **hull** starts with the first hull's stats, slots and loadout; pick
     another *base hull* to start from its numbers. Draw parts, set slots and
     the default loadout in the panels.
   - A **weapon** starts as a small cannon with a base and a barrel. Its stats
     are in the module panel; muzzles are where shots leave.
   - An **icon** is art for one item (pick the item; module items are listed
     too). Add parametric shapes under *Parametric shapes*; see
     [tools/icon-builder.md](tools/icon-builder.md).
2. **Try it now.** *Test fly* registers the design straight away: you fly
   the hull, get the weapon fitted to your ship with a target ahead, or see the
   item dropped in front of you. No restart needed.
3. **Save it.** *Save* writes `<id>.lua` into the save folder,
   `mods/shipyard/data/<folder>/`. Each tab saves into its namesake folder by
   default (`ships/`, `weapons/`, `icons/`, `stations/`, `wrecks/`,
   `satellites/`), and only files under a namesake folder load into the game.
   Anywhere else is a workspace: it shows in the editor but never reaches the
   simulation, and the save message says so. The save folder is
   `%APPDATA%\LOVE\spacegame_proto` on Windows,
   `~/.local/share/love/spacegame_proto` on Linux.
4. **Reload.** Restart the game; it loads the saved files after the base game.
5. **Use it.** In F1, *Hull* swaps your ship to any loaded hull, and the slot
   list fits any module. The icon shows on the item in the cargo screen.

## Putting it in the base game

A saved file is already valid base-game content. To ship it with the game:

1. Copy it from the save folder into the repo: hulls to `data/ships/`,
   weapons and other modules to `data/modules/`, icons to `data/icons/`.
   Delete the save-folder copy, or it keeps replacing the repo one.
2. To have it **built and sold**, add it to its maker in
   `data/manufacturers.lua` (hulls under the maker's `hulls`, modules under a
   module line's `modules`) and make the file's `maker` match that name. A
   hull or module no maker lists is a draft: it flies from F1 and the editor,
   but no yard builds it and no dealer sells it. Then run
   `luajit tools/manufacturers_doc.lua` to rewrite `docs/manufacturers.md`.
3. Prices of made goods come from their recipes (`love . --prices`).
4. Run `love . --test` (it includes `--test editor`, the check that this
   whole loop still works).

## A module by hand

Engines, reactors and utilities have no editor tab. Put a file in
`data/modules/` (or a mod's `modules/` folder):

```lua
module {
	id = "kick_engine", name = "Kick Engine", maker = "Bowman Atmospherics",
	description = "A short-lived racing drive.",
	family = "engine", size = "S", mass = 6, powerDraw = 2,
	thrust = 440, turn = 250, price = 3200,
}
```

A weapon by hand looks the same with `family = "weapon"` and a `weapon`
table; ammo sets damage, speed and range (see the comments at the top of
`data/modules.lua`). Every module gets an item automatically, so it can be
carried, traded and given an icon.

## Goods with no icon yet

These items draw a plain placeholder. Open F2, Icons, pick the item and add
shapes (generated with `love . --probe` over `data.list.items`, December 2026):

| Kind | Items |
|---|---|
| Ammo | `drone_s`, `drone_m`, `drone_l` |
| Container | `cargo_container` |
| Hull frames | `titanium_frame`, `composite_frame` |
| Raw and refined | `titanium_ore`, `titanium_plate`, `heavy_metals`, `hydrocarbons`, `industrial_gases`, `alkalines` |
| Industrial goods | `superconducting_coils`, `industrial_plastics`, `siloxanes`, `composites`, `actuators`, `thermal_ceramics`, `industrial_tools`, `cell_stock` |
| Drugs | `amphetamines`, `fentanyl`, `cannabinoid_moss` |
| People | `passengers`, `vip`, `vip_remains` |
| Other | `exotic_plants`, `satellite_package`, `fob_kit`, `vault_key` |

## A quest

Quests are code, not data: each kind is a generator in a `src/*_quests.lua`
file. The smallest to copy is `src/ore_quests.lua` (about 60 lines). Before
writing one, check that every step it needs is a built lever in
[writing/levers.md](writing/levers.md); the story and voice go on a card in
[writing/cards/](writing/cards/README.md).

1. **The generator.** Add `Q.generators.<kind>` and append the kind to
   `Q.order`. It needs:
   - `label`: the name on the Jobs board.
   - `propose(u, station, clock, ctx)`: candidate quests for one station, each
     in the shared shape `{ kind, giver, item, amount, unit }` (or `subject` for
     one about a ship or place). Skip a candidate already taken:
     `ctx.taken[station .. '|' .. item]`. The arbiter in `src/quests.lua` picks
     which get posted (`T.questSlots`, `T.questKindMax`, `T.questWeights`).
   - `keep(u, q, clock)`: whether an offer nobody has taken still stands.
   - For a job done out in the world, `watch(game, q, clock)` (looks at the
     live map each step) and `resolve(game, q, clock)` (returns `'done'` or
     `'failed'` and a line of text). For a hand-in, add the kind to
     `Q.deliveries` instead and `Q.deliver` settles it at the giver.
   - Optional: `abandoned(u, q, clock)` to undo what accepting did.
2. **Load it.** `require` the file at the bottom of `src/quests.lua`, next to
   the others.
3. **Pay.** Deliveries pay per unit as they are handed in. A world job pays in
   `settle` in `src/quests.lua`, which today lists the kinds it pays by name
   (rescue, sites, complex, hideout): add yours there.
4. **Effects.** Put news and world changes on the record, not in code paths:
   `q.news` (the offer is withdrawn when it goes false), `q.onDone`,
   `q.onFailed` (applied by `src/news.lua`); standing moves by
   `T.questStanding` unless `q.quiet`.
5. **Rules.** Read and change the world only through levers the simulation
   already uses (stock, credits, records). Never reserve a freight-board
   offer. A quest about an NPC must work whether that ship is awake or not:
   find it with `Live.find`, and settle from its record.
6. **Test.** `love . --test editor` checks that every kind in `Q.order` has
   a generator (`tests/content_refs.lua`). Add a short check to
   `tests/fast.lua` that posts the quest at a station and settles it, as
   the ore-contract check there does, and run `love . --probe quests` to
   see how often it posts.

## Checking references

`love . --test editor` also runs `tests/content_refs.lua`. It checks that
stock loadouts name modules that exist and fit their slots, that icons,
recipes and markets name items that exist, that makers list hulls and modules
that exist, and that every quest kind on the board has a generator. A
loadout with a missing module would otherwise be quietly dropped
(`data.fitLoadout`).

## Mods

Mods work the same way, from `mods/<modname>/data/`, and only files under a
namesake folder load. See `mods/README.md` for the folder layout.
