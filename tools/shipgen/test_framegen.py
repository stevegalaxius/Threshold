"""Exercise consecutive Framegen runs through the CLI and its saved Lua files."""
import itertools
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from PIL import Image

import framegen
import luatable
import validate


class GeneratedHulls(unittest.TestCase):
    def test_quantized_plate_cannot_fold_back_along_a_chine(self):
        self.assertFalse(framegen.export_polygon([(42,33.5),(38.5,41),(36,41),(42,41),(45,41),(102,33.5)]))
        self.assertEqual(framegen.export_polygon([(0,0),(5,0),(10,0),(10,8),(0,8)]),
                         [(0,0),(10,0),(10,8),(0,8)])

    def test_second_batch_keeps_panes_and_changes_outline(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            command = [sys.executable, str(Path(framegen.__file__)), "--role", "hauler",
                       "-n", "3", "--seed", "27", "--out", folder]
            for _ in range(2):
                subprocess.run(command, check=True, capture_output=True)
            batches = list(root.glob("batch_*"))
            self.assertEqual(sorted(len(list(p.glob("*.lua"))) for p in batches), [3, 3])
            signatures = {}
            for path in root.rglob("*.lua"):
                hull = luatable.read_calls(path.read_text(encoding="utf-8"))[0][1]
                self.assertNotIn(hull["id"], signatures)
                self.assertTrue(any(light.get("w") and light.get("h") and light["kind"] == "window"
                                    for part in hull["parts"] for light in part.get("lights", [])))
                parts = [dict(p, poly=list(zip(p["shape"][::2], p["shape"][1::2])))
                         for p in hull["parts"]]
                signatures[hull["id"]] = validate.signature({"parts": parts})
            for left, right in itertools.combinations(signatures.values(), 2):
                for flipped in (left, left.transpose(Image.Transpose.FLIP_TOP_BOTTOM)):
                    overlap = framegen.overlaps(framegen.outline_key(flipped), framegen.outline_key(right))
                    self.assertLessEqual(overlap, .78)
                    exterior = framegen.overlaps(framegen.exterior_key(flipped), framegen.exterior_key(right))
                    self.assertLessEqual(exterior, .80)


if __name__ == "__main__":
    unittest.main()
