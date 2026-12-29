# The whale at Pluto

Design record copied from the planning project's mockups. **Concept only: nothing is in the game.**


Settled 25 December 2026. Concept only; nothing is in the game. Picture: `whale-final.jpg`
(number 1 in `whale-ribbed.jpg`, which also shows the opening up close).

- **Shape:** one body, thick at the head, curled like something that dried out, tapering to a pointed tail. About 6,000 units long.
- **Ribs:** eight metal ribs under the skin. The skin is tight over each and sinks in between, which gives the outline its scallops. Dull steel shows along the crests where the skin is worn; bare metal tips poke out, longer on the back.
- **Skin:** wrinkled brown and slate hide, the same colour on both sides. No panels.
- **Ribbing:** blue whale throat pleats along the head and the whole underside. The back stays plain hide.
- **The opening:** the head ends in a puckered ring of flesh round a dark hole, with two broken rings of dull metal segments inside. It must stay unclear whether it is a mouth, a thruster or an anus. No mouth line, no eyes.
- **Rejected:** a tear in the side, long or many spines, uneven sides, a darker belly, flippers, ribbing over the whole body.

To build it: the skin is a mesh with its own small lighting shader (stepped shading, plus the usual outline); the rib tips are ordinary hull parts drawn as bare metal.
Still to tidy: the outline does not quite follow the folds on the lip up close.

Generator: `ribbed_generator.py belly` (reads `ribs.py` and `trace.py` from `/tmp/whale/`, writes `belly.lua` and `belly.bin` there). `ribbed_preview.py` shows how they are drawn in the game; it needs scratch scripts that were not kept.

Files: generator scripts are in `source/` (`whale-parts.lua` is the parts file kept from the 25 December round; regenerate with the generator if it disagrees with the picture). Earlier variants (simple, skin, vector, sketch, many spines) were rejected and are not included. Backlog: B-124.
