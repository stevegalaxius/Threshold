#!/usr/bin/env python3
"""Bake the whale at Pluto for the game (docs/world/whale/README.md).

Runs the design's own generator (docs/world/whale/source/), which works the
skin out as a fine grid of points with a slope and a colour each, and writes
that grid as what it is, a texture:

  data/whale/color.png    the hide's colour; opacity 1 everywhere
  data/whale/normal.png   its slope (rgb), and how much bare metal shows (alpha)
  data/whale/shape.lua    a coarse mesh to hang them on, the outline, the rib
                          tips and the outline ships bump into

The skin is the top rows of the texture (along the body, by across it); the
opening is the rows under it (round the ring, by in toward the middle).

Usage: python3 tools/whale/bake.py   (needs numpy, scipy, shapely, pillow)
"""
import os, sys, tempfile
import numpy as np
from PIL import Image
from shapely.geometry import Polygon
from shapely.ops import unary_union

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs/world/whale/source")
OUT = os.path.join(ROOT, "data/whale")
GAP = 10   # rows between the two, repeating the edges, so neither bleeds into the other


def run():
    # (the generator has its scratch folder written in)
    tmp = tempfile.mkdtemp()
    for f in ("ribs.py", "trace.py"):
        with open(os.path.join(SRC, f)) as i, open(os.path.join(tmp, f), "w") as o:
            o.write(i.read().replace("/tmp/whale", tmp))
    src = open(os.path.join(SRC, "ribbed_generator.py")).read().replace("/tmp/whale", tmp)
    argv, sys.argv = sys.argv, ["ribbed_generator.py", "belly"]
    g = {"__name__": "whale"}
    exec(compile(src, "ribbed_generator.py", "exec"), g)
    sys.argv = argv
    return g


def pick(n, k):
    """k + 1 grid lines out of n, evenly, both ends kept."""
    return np.unique(np.round(np.linspace(0, n - 1, k + 1)).astype(int))


def lua(a):
    return "{" + ",".join("%d" % round(v) for v in np.asarray(a).ravel()) + "}"


def main():
    g = run()
    S, c0 = g["S"], g["c0"]
    place = lambda x, y: np.stack([(x - c0[0]) * S, (y - c0[1]) * S], -1)
    skin = dict(p=place(g["X"], g["Y"]), n=g["N"], c=g["C"], m=g["M"], cut=(260, 20))
    # (the opening's first line is its rim: along the texture is round the ring)
    t = lambda a: np.swapaxes(a, 0, 1)
    hole = dict(p=t((g["E3"][..., :2] - c0) * S), n=t(g["nn"]), c=t(g["EC"]), m=t(g["EM"]), cut=(180, 75))
    W = max(skin["m"].shape[0], hole["m"].shape[0])
    H = skin["m"].shape[1] + GAP + hole["m"].shape[1]
    color, normal = np.zeros((H, W, 4)), np.zeros((H, W, 4))
    color[..., 3] = 1
    grids, row = [], 0
    for q in (skin, hole):
        w, h = q["m"].shape
        for img, rgb, a in ((color, q["c"], None), (normal, q["n"] * .5 + .5, q["m"])):
            img[row:row + h, :w, :3] = np.swapaxes(rgb, 0, 1)
            if a is not None: img[row:row + h, :w, 3] = a.T
            img[row:row + h, w:] = img[row:row + h, w - 1:w]
        if row == 0:
            for img in (color, normal):
                img[h:h + GAP // 2] = img[h - 1]
        else:
            for img in (color, normal):
                img[row - GAP // 2:row] = img[row]
        i, j = pick(w, q["cut"][0]), pick(h, q["cut"][1])
        v = [(*q["p"][a, b], (a + .5) / W, (b + row + .5) / H) for a in i for b in j]
        grids.append((len(i), len(j), v))
        row += h + GAP
    os.makedirs(OUT, exist_ok=True)
    for name, img in (("color", color), ("normal", normal)):
        Image.fromarray(np.round(np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)

    # The outline: round everything that's drawn, the folds of the lip
    # included (the concept's ran round a plain ellipse there).
    p = skin["p"]
    ring = Polygon(np.concatenate([p[:, 0], p[::-1, -1]])).buffer(0)
    q = hole["p"]
    lip = [Polygon([q[a, b], q[a + 1, b], q[a + 1, b + 1], q[a, b + 1]]).buffer(.5)
           for a in range(q.shape[0] - 1) for b in range(q.shape[1] - 1)]
    body = unary_union([ring.buffer(1)] + lip).buffer(2).buffer(-3)
    body = max(getattr(body, "geoms", [body]), key=lambda s: s.area)
    outline = np.array(body.exterior.simplify(1.5).coords)[:-1]
    tips = [(k - c0) * S for k, _, _ in g["metal"]]
    solid = unary_union([body] + [Polygon(k).buffer(1) for k in tips]).simplify(12)
    solid = max(getattr(solid, "geoms", [solid]), key=lambda s: s.area)
    solid = np.array(solid.exterior.coords)[:-1]

    # Circles down its length that hold all of it, for whoever plans a way
    # round it without the physics (src/space_nav.lua).
    r, P, L = g["r"], g["P"], len(g["r"])
    at = np.linspace(0, L - 1, 13)
    blocks, whole = [], unary_union([body] + [Polygon(k).buffer(1) for k in tips])
    from shapely.geometry import LineString, Point
    for a, b in zip(at, at[1:]):
        k = np.linspace(a, b, 9).round().astype(int)
        q = (P[k] - c0) * S
        mid = q[4]
        near = max(np.hypot(*(p - mid)) + w * S for p, w in zip(q, r[k]))
        blocks.append([mid[0], mid[1], near])
    # (grown to take in the rib tips)
    for k in tips:
        for p in k:
            d = [np.hypot(p[0] - x, p[1] - y) - w for x, y, w in blocks]
            if min(d) > 0: blocks[int(np.argmin(d))][2] += min(d)
    left = whole.difference(unary_union([Point(x, y).buffer(w + 5, 64) for x, y, w in blocks]))
    assert left.area < 1e4, left.area

    with open(os.path.join(OUT, "shape.lua"), "w") as f:
        f.write("-- The whale at Pluto (docs/world/whale/README.md). Generated by\n"
                "-- tools/whale/bake.py from the design; don't edit by hand.\n"
                "-- grids: points across the skin and the opening, `w` by `h`, each\n"
                "-- x, y and where it is on the texture (in 1/100000).\n"
                "return {\n\tgrids = {\n")
        for k, (w, h, v) in enumerate(grids):
            f.write("\t\t{ w = %d, h = %d, " % (w, h) + ("rings = true, " if k else "") + "v = {%s} },\n" % (",".join("%d,%d,%d,%d" % (round(x), round(y), round(s * 1e5), round(t * 1e5)) for x, y, s, t in v)))
        f.write("\t},\n\t-- circles that hold it: x, y, radius\n\tblocks = { %s },\n" % ", ".join("{ %d, %d, %d }" % tuple(round(v) for v in b) for b in blocks))
        f.write("\toutline = %s,\n\tsolid = %s,\n\ttips = {\n" % (lua(outline), lua(solid)))
        for k in tips: f.write("\t\t%s,\n" % lua(k))
        f.write("\t},\n}\n")
    print("outline", len(outline), "solid", len(solid), "points", [len(v) for _, _, v in grids], "size", W, H)
    print("blocks", [[round(v) for v in b] for b in blocks])
    print("bounds", solid.min(0), solid.max(0))


main()
