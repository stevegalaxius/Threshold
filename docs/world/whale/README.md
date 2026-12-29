# The whale at Pluto

Design record copied from the planning project's mockups. Built: see the end.

Settled 25 December 2026. Picture: `whale-final.jpg`
(number 1 in `whale-ribbed.jpg`, which also shows the opening up close).

- **Shape:** one body, thick at the head, curled like something that dried out, tapering to a pointed tail. About 6,000 units long.
- **Ribs:** eight metal ribs under the skin. The skin is tight over each and sinks in between, which gives the outline its scallops. Dull steel shows along the crests where the skin is worn; bare metal tips poke out, longer on the back.
- **Skin:** wrinkled brown and slate hide, the same colour on both sides. No panels.
- **Ribbing:** blue whale throat pleats along the head and the whole underside. The back stays plain hide.
- **The opening:** the head ends in a puckered ring of flesh round a dark hole, with two broken rings of dull metal segments inside. It must stay unclear whether it is a mouth, a thruster or an anus. No mouth line, no eyes.
- **Rejected:** a tear in the side, long or many spines, uneven sides, a darker belly, flippers, ribbing over the whole body.

Generator: `ribbed_generator.py belly` (reads `ribs.py` and `trace.py` from `/tmp/whale/`, writes `belly.lua` and `belly.bin` there). `ribbed_preview.py` shows how they are drawn in the game; it needs scratch scripts that were not kept.

Files: generator scripts are in `source/` (`whale-parts.lua` is the parts file kept from the 25 December round; regenerate with the generator if it disagrees with the picture). Earlier variants (simple, skin, vector, sketch, many spines) were rejected and are not included.

## In the game

- **Where:** in an outpost of its own with Joint Research Station (Pluto), straight across the planet from Milliways: `Fields.outposts.joint` (`src/fields.lua`). The mockup showed it beside Milliways Freeport (Milliways, Pluto).
- **Art:** `python3 tools/whale/bake.py` runs the generator and bakes its fine grid of points into a colour texture and a normal map (1300 x 380, the skin above and the opening below), with a coarse mesh to hang them on: `data/whale/`. Don't edit those by hand. The outline follows the folds of the lip, which the concept's didn't.
- **Drawing:** `src/whale_look.lua`: the stepped shading, the outline, and the rib tips as bare-metal hull parts.
- **Solid:** `Game:spawnWhale` (`src/game_scenery.lua`) makes one static body along its outline. It can't be damaged, mined or salvaged. Ships steer round it like any structure; routes on the nav mesh go round the circles that hold it (`blocks` in `data/whale/shape.lua`, `Fields.inWhale`), and NPC bases keep off them.
- **Test:** `love . --whaletest`; a quick part is in the fast suite.
