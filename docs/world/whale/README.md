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
- **The opening:** changed from the design: no metal teeth inside it, and the folds of its lip carry on the throat pleats that run into it, one fold where each pleat meets the rim, plain where the back is plain. Toward its rim the lip takes on the hide's colour and slope where it meets the head, with the same bumps, and where it lies over the head its outer rings (the lip's top, as far as ring 10, blended out by ring 14) show the body's own skin from under it in the bake, so the head's pleats run straight into the opening; against space it stays as it is; its folds and bumps shade it without moving it (moved, the grooves folded the surface over itself and flickered).
- **Rib ends:** changed from the design. Its tips were hooks of different lengths, which read as greebles in the game; now every rib comes out of the skin the same, straight along its own line, wide at the hide and worn blunt (`rib_ends` in the bake).
- **Art:** `python3 tools/whale/bake.py` runs the generator at twice its points (`RES`: its noise worked out at the design's size and smoothly blown up, so from afar it's the settled picture, plus a fine wrinkle of the hide for up close) draws the generator's two surfaces (the body, then the opening over it) once, flat, with `tools/whale/flatten` (LÖVE, so it's drawn exactly as the game would), and writes that one picture as a colour texture (alpha: what's covered) and a dithered normal map, 0.7 texels to a world px (2835 x 1917), with where it lies: `data/whale/`; beyond a few texels of the edge the maps are left plain, so it costs nothing. The whale only turns, so the game draws it on one quad and nothing overlaps. Don't edit those by hand. Don't edit those by hand.
- **Sampling:** the shader samples both textures with a cubic B-spline (four bilinear taps), so magnified they don't show bilinear's soft texel diamonds.
- **Drawing:** `src/whale_look.lua`: smooth shading, as hulls have (the mockup's six steps of light banded badly up close), the outline, and the rib ends as bare-metal hull parts.
- **Solid in exactly its drawn shape:** the outline is the edge of the very triangles the skin is drawn with, and the rib ends are the polygons drawn; `Game:spawnWhale` (`src/game_scenery.lua`) collides with those same points, as chains, on one kinematic body. It can't be damaged, mined or salvaged. Routes on the nav mesh keep out of the circle it turns in (`blocks` in `data/whale/shape.lua`, `Fields.inWhale`), and NPC bases keep off it.
- **Test:** `love . --whaletest` (ships held against it all round touch within a pixel of the drawn edge; three hulls flown round it); a quick part is in the fast suite.
