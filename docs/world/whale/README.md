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
- **Size:** 2/3 of the design's, about 4,000 units long (`SIZE` in `tools/whale/bake.py`).
- **Motion:** it tumbles slowly where it lies, once round in 10 minutes (`T.whaleSpin`); its angle follows the clock, so it's where it should be whenever the map is built.
- **The opening:** changed from the design: no metal teeth inside it, and the folds of its lip carry on the throat pleats that run into it, one fold where each pleat meets the rim, plain where the back is plain. The body, lip and throat are one surface: each line down the body runs from the tail to where it meets the lip, over the lip and down the throat to the middle, and back out over the lower lip (`one_surface` in `tools/whale/bake.py` samples the generator's disc along the body's own lines). Over its outer band the lip carries on the skin the body has past the rim, line by line (the body cut at a smoothed fraction of a row, so neighbouring lines don't jog), turning to its own flesh going in, so the pleats carry straight over the rim; toward the sides, where the body has hardly any skin past the rim, the lip is its own flesh; its folds and bumps shade it without moving it.
- **Rib ends:** changed from the design. Its tips were hooks of different lengths, which read as greebles in the game; now every rib comes out of the skin the same, straight along its own line, wide at the hide and worn blunt (`rib_ends` in the bake).
- **Art:** `python3 tools/whale/bake.py` runs the generator at twice its points (`RES`: its noise worked out at the design's size and smoothly blown up, so from afar it's the settled picture, plus a fine wrinkle of the hide for up close) and bakes the grid into a colour texture and a dithered normal map (3200 x 440, one strip from the lower lip through the throat and down the body to the tail), with one mesh to hang them on, finer over the opening: `data/whale/`. Don't edit those by hand.
- **Sampling:** the shader samples both textures with a cubic B-spline (four bilinear taps), so magnified they don't show bilinear's soft texel diamonds.
- **Drawing:** `src/whale_look.lua`: smooth shading, as hulls have (the mockup's six steps of light banded badly up close), the outline, and the rib ends as bare-metal hull parts.
- **Solid in exactly its drawn shape:** the outline is the edge of the very triangles the skin is drawn with, and the rib ends are the polygons drawn; `Game:spawnWhale` (`src/game_scenery.lua`) collides with those same points, as chains, on one kinematic body. It can't be damaged, mined or salvaged. Routes on the nav mesh keep out of the circle it turns in (`blocks` in `data/whale/shape.lua`, `Fields.inWhale`), and NPC bases keep off it.
- **Test:** `love . --whaletest` (ships held against it all round touch within a pixel of the drawn edge; three hulls flown round it); a quick part is in the fast suite.
