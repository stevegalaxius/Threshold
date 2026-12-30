#!/usr/bin/env python3
"""Bake the whale at Pluto for the game (docs/world/whale/README.md).

Runs the design's own generator (docs/world/whale/source/), which works the
skin out as a fine grid of points with a slope and a colour each, and writes
that grid as what it is, a texture:

  data/whale/color.png    the hide's colour; opacity 1 everywhere
  data/whale/normal.png   its slope (rgb), and how much bare metal shows (alpha),
                          dithered, so the shading doesn't band in 8 bits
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
SIZE = 2 / 3   # of the design's size (about 4,000 units long in the game)
# How many more points than the design's generator works out (1300 along by
# 220 across the skin): its noise is worked out at the design's own size and
# smoothly blown up, so from afar it's the picture that was settled, and a
# fine wrinkle of the hide is added at this size, so close up there's detail
# and not blur.
RES = 2
GAP = 10   # rows between the two, repeating the edges, so neither bleeds into the other


def run():
    # (the generator has its scratch folder written in)
    tmp = tempfile.mkdtemp()
    for f in ("ribs.py", "trace.py"):
        with open(os.path.join(SRC, f)) as i, open(os.path.join(tmp, f), "w") as o:
            o.write(i.read().replace("/tmp/whale", tmp))
    src = open(os.path.join(SRC, "ribbed_generator.py")).read().replace("/tmp/whale", tmp)
    for a, b in (
        ("NU,NV=1300,220", "NU,NV=1300*RES,220*RES"),
        ("    a=GF(rng.normal(size=(NU,NV)),(su,sv),mode='nearest');return a/a.std()",
         "    a=GF(rng.normal(size=(1300,220)),(su,sv),mode='nearest');a=a/a.std()\n"
         "    return zoom(a,(NU/1300,NV/220),order=3)"),
        ("H+=(1.5*g1+.55*g2)*np.clip(W/160,.2,1)*(1-.5*throat)",
         "H+=(1.5*g1+.55*g2)*np.clip(W/160,.2,1)*(1-.5*throat)\n"
         "fine=GF(np.random.default_rng(11).normal(size=(NU,NV)),(1.4,1.0),mode='nearest');fine/=fine.std()\n"
         "H+=.45*fine*np.clip(W/160,.2,1)*(1-.4*throat)"),
        # the lip's folds carry on the throat pleats that run into it (each
        # taken where the body meets the rim: about CUT rows of the design's
        # in from the end of the head in the middle, none at the sides;
        # fold where a pleat meets the rim; plain where the back is plain),
        # and no metal teeth inside it
        ("puck=np.abs(np.sin(An*NP+.35*np.sin(An*3)))**.5",
         "rr=np.round(CUT*RES*np.sqrt(np.clip(1-vv**2,0,1))).astype(int);jj=np.arange(NV)\n"
         "puck=np.interp(np.cos(An),vv,pleat[rr,jj]*throat[rr,jj]+(1-throat[rr,jj]))"),
        ("h+=.05*ring*(1-gap)+.035*ring2*(1-seg2)", ""),
        # (the pleats' grooves run on out over the lip to where it folds in,
        # as deep as they are on the body, not stopping at a smooth roll)
        # (and the hide's own bumps over it, as rough as the body's)
        # The folds and bumps shade the lip but don't move it: moved, its
        # grooves folded the surface over itself and flickered.
        ("h+=.075*(puck-1)*ss(.50,.62,Q)*(1-.5*ss(.9,1,Q))",
         "hd=h.copy();lr=np.random.default_rng(12)\n"
         "bn=lambda a,b:(lambda z:z/z.std())(GF(lr.normal(size=Q.shape),(a,b),mode='wrap'))\n"
         "h=h+.085*(puck-1)*ss(.50,.62,Q)+(1.5*bn(2.5*RES,5*RES)+.55*bn(1.2*RES,2.4*RES)+.45*bn(1.4,1.0))/Re*ss(.3,.6,Q)"),
        ("nn=np.cross(np.gradient(E3,axis=0),np.gradient(E3,axis=1));nn/=np.linalg.norm(nn,axis=-1)[...,None]+1e-9",
         "nn=np.cross(np.gradient(E3,axis=0),np.gradient(E3,axis=1));nn/=np.linalg.norm(nn,axis=-1)[...,None]+1e-9\n"
         "E3=C0+(nv*(Ro*np.cos(An))[...,None]+bv*(Ro*np.sin(An))[...,None]+ax*hd[...,None])*Re"),
        ("EM=.85*np.clip(ring*(1-gap),0,1)+.8*ring2*(1-seg2)", "EM=np.zeros_like(Q)"),
        ("ro=np.linspace(1,0.02,150);an=np.linspace(0,2*np.pi,361)",
         "ro=np.linspace(1,0.02,150*RES);an=np.linspace(0,2*np.pi,360*RES+1)"),
    ):
        assert src.count(a) == 1, a
        src = src.replace(a, b)
    argv, sys.argv = sys.argv, ["ribbed_generator.py", "belly"]
    from scipy.ndimage import zoom
    g = {"__name__": "whale", "RES": RES, "zoom": zoom, "CUT": 30.7}
    exec(compile(src, "ribbed_generator.py", "exec"), g)
    sys.argv = argv
    return g


def pick(n, k):
    """k + 1 grid lines out of n, evenly, both ends kept."""
    return np.unique(np.round(np.linspace(0, n - 1, k + 1)).astype(int))


def lua(a):
    return "{" + ",".join("%d" % round(v) for v in np.asarray(a).ravel()) + "}"


# The rib ends where they come through the skin: every one the same, the rib
# itself carrying on out of the hide, straight along its own line, wide at
# the skin and worn blunt at the end (the design's tips were hooks of
# different lengths, which read as greebles in the game). World px.
RIB_OUT, RIB_W, RIB_END = 70, 26, 11


def rib_ends(g, S, c0):
    at, lean, ribs = g["at"], g["lean"], g["RIBS"]
    out = []
    for a in ribs:
        for side in (-1, 1):
            p = (np.array(at(lean(a, 1), side)) - c0) * S          # where it leaves the skin
            q = (np.array(at(lean(a, .9), side * .9)) - c0) * S    # back along the rib
            d = (p - q) / np.hypot(*(p - q))
            n = np.array([-d[1], d[0]])
            root = p - d * RIB_W * .6                              # (from just under the hide)
            k = [root + n * RIB_W / 2, p + n * RIB_W / 2,
                 p + d * RIB_OUT * .55 + n * RIB_W * .42, p + d * RIB_OUT + n * RIB_END / 2,
                 p + d * RIB_OUT - n * RIB_END / 2, p + d * RIB_OUT * .55 - n * RIB_W * .42,
                 p - n * RIB_W / 2, root - n * RIB_W / 2]
            out.append(np.array(k))
    return out


def one_surface(g, place, c0, S):
    """The body and its opening as one surface: each line down the body
    (one `v` across it) runs from the tail to where it meets the lip, over
    the lip and down the throat to the middle, and back out over the lower
    lip to its edge. The generator makes the opening as a disc of its own;
    here it's sampled along the body's own lines, so the two meet exactly,
    line for line, and the lip starts from the body's own skin there."""
    X, Y, N, C, M, vv = g["X"], g["Y"], g["N"], g["C"], g["M"], g["vv"]
    E3, nn, EC, EM, Q = g["E3"], g["nn"], g["EC"], g["EM"], g["Q"]
    NU, NV = X.shape
    NR, NA = Q.shape
    ss = g["ss"]
    # (the disc's angle where it meets each line: the rim is at nv*cos +
    # bv*sin round the end of the head, and nv is across the body, so
    # cos = v; the half that leans back over the head is the upper lip)
    # (vv stops a hair short of the edges; the two halves must meet exactly
    # on the disc's diameter there, so it's stretched to them)
    th = np.arccos(np.clip(vv / np.abs(vv).max(), -1, 1))
    back = np.dot(g["bv"][:2], g["P"][40] - g["P"][0]) > 0
    up, low = (th, -th) if back else (-th, th)
    def disc(A, ang):
        f = (np.mod(ang, 2 * np.pi) / (2 * np.pi)) * (NA - 1)
        k = np.clip(np.floor(f).astype(int), 0, NA - 2); t = f - k
        t = t.reshape((1, -1) + (1,) * (A.ndim - 2))
        return A[:, k] * (1 - t) + A[:, k + 1] * t
    lip = {}
    for name, ang in (("up", up), ("low", low)):
        lip[name] = dict(p=(disc(E3, ang)[..., :2] - c0) * S, n=disc(nn, ang), c=disc(EC, ang), m=disc(EM, ang), q=disc(Q, ang))
    # Where each line of the body meets the upper lip's rim: the body is cut
    # there, and its line resampled from there back to the tail.
    rim = lip["up"]["p"][0]
    bp = place(X, Y)
    # (to a fraction of a row, and smooth across: cut on whole rows, each
    # line started a step off its neighbour and the pleats there kinked)
    def near(j):
        d = np.hypot(*(bp[:, j] - rim[j]).T); k = int(np.clip(np.argmin(d), 1, NU - 2))
        a, b, c = d[k - 1], d[k], d[k + 1]; den = a - 2 * b + c
        return k + (np.clip(.5 * (a - c) / den, -.5, .5) if den > 1e-12 else 0)
    from scipy.ndimage import gaussian_filter1d
    cut = gaussian_filter1d(np.array([near(j) for j in range(NV)]), 4, mode="nearest")
    rows = np.linspace(0, 1, NU)
    def body(A):
        out = np.empty_like(A)
        for j in range(NV):
            uu = cut[j] + (NU - 1 - cut[j]) * rows
            if A.ndim == 2: out[:, j] = np.interp(uu, np.arange(NU), A[:, j])
            else:
                for k in range(A.shape[2]): out[:, j, k] = np.interp(uu, np.arange(NU), A[:, j, k])
        return out
    b = dict(p=body(bp), n=body(N), c=body(C), m=body(M))
    # (the body's line meets the rim exactly; what it's off by is taken up
    # over its first stretch, not all in the first row, which kinked)
    fall = np.clip(1 - np.arange(NU) / 120, 0, 1) ** 2
    b["p"] = b["p"] + (rim - b["p"][0])[None] * fall[:, None, None]
    # The lip starts as the body's own skin where they meet and turns to its
    # own flesh going in (by Q .70). Over that band it carries on the skin
    # the body has past the rim, line by line, from where the body was cut
    # on toward the end of the head; not the body's last row drawn out
    # (that smeared into streaks and kinked the pleats at the sides).
    colsI = np.arange(NV)[None]
    for name in ("up", "low"):
        q = lip[name]
        f = np.clip((1 - q["q"]) / .30, 0, 1)
        u = cut[None] * (1 - f)
        k = np.clip(np.floor(u).astype(int), 0, NU - 2); t = (u - k)[..., None]
        skin = lambda A: A[k, colsI] * (1 - t) + A[k + 1, colsI] * t
        # (toward the sides the body has hardly any skin past the rim to give,
        # and drawn out over the band it stretched; there the lip is its own)
        w = (1 - f) * ss(8, 45, cut)[None]
        w = (w * w * (3 - 2 * w))[..., None]
        q["c"] = q["c"] * (1 - w) + skin(C) * w
        n = q["n"] * (1 - w) + skin(N) * w
        q["n"] = n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)
    # In drawing order (later on top): the lower lip from its edge into the
    # middle, the throat and upper lip back out to the rim, the body to the tail.
    lo, hi = lip["low"], lip["up"]
    cat = lambda k: np.concatenate([lo[k], hi[k][::-1], b[k]], 0)
    # (the mesh: finer over the opening, which is round; coarse down the body)
    rows = np.unique(np.concatenate([pick(NR, 75), NR + pick(NR, 75), 2 * NR + pick(NU, 260)]))
    return dict(p=cat("p"), n=cat("n"), c=cat("c"), m=cat("m"), rows=rows, cut=180)


def main():
    g = run()
    S, c0 = g["S"] * SIZE, g["c0"]
    place = lambda x, y: np.stack([(x - c0[0]) * S, (y - c0[1]) * S], -1)
    whole = one_surface(g, place, c0, S)
    W, H = whole["m"].shape

    color, normal = np.zeros((H, W, 4)), np.zeros((H, W, 4))
    color[..., 3] = 1
    grids, row, drawn = [], 0, []
    for q in (whole,):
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
        i, j = q["rows"], pick(h, q["cut"])
        v = [(*q["p"][a, b], (a + .5) / W, (b + row + .5) / H) for a in i for b in j]
        grids.append((len(i), len(j), v))
        # (the triangles exactly as the game draws them, src/whale_look.lua)
        k = np.round(np.array([x[:2] for x in v])).reshape(len(i), len(j), 2)   # (as written)
        for a in range(len(i) - 1):
            for b in range(len(j) - 1):
                for t in ((k[a, b], k[a + 1, b], k[a + 1, b + 1]), (k[a, b], k[a + 1, b + 1], k[a, b + 1])):
                    t = Polygon(t)
                    if t.area > 1e-6: drawn.append(t.buffer(0))
        row += h + GAP
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(np.round(np.clip(color, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "color.png"), optimize=True)
    # (a slope rounded to 8 bits steps visibly over a smooth swell; a
    # dither of a step either way hides it, looking as 16 bits did at a
    # third of the size)
    rng = np.random.default_rng(5)
    d = rng.random(normal.shape) - rng.random(normal.shape)
    n8 = np.clip(np.round(normal * 255 + d), 0, 255).astype(np.uint8)
    Image.fromarray(n8, "RGBA").save(os.path.join(OUT, "normal.png"), optimize=True)

    # The outline: the edge of exactly what's drawn, so what ships hit is
    # what you see (src/game_scenery.lua collides with it as it is). The
    # skin's triangles overlap a hair at their seams, so they're merged
    # with a sliver of slack that's taken back off.
    body = unary_union(drawn).buffer(.05, join_style=2).buffer(-.05, join_style=2)
    body = max(getattr(body, "geoms", [body]), key=lambda s: s.area)
    outline = np.array(body.simplify(.05).exterior.coords)[:-1]
    if Polygon(outline).exterior.is_ccw: outline = outline[::-1]
    tips = [np.round(t) for t in rib_ends(g, S, c0)]
    # (Box2D refuses chain points nearer than about a third of a px: the
    # drawn line and the chain both use what's left)
    def apart(p, d=1.0):
        out = [p[0]]
        for q in p[1:]:
            if np.hypot(*(q - out[-1])) >= d: out.append(q)
        while len(out) > 3 and np.hypot(*(out[0] - out[-1])) < d: out.pop()
        return np.array(out)
    outline = apart(outline)
    tips = [apart(k) for k in tips]

    # The circle it turns in, for whoever plans a way round it without the
    # physics (src/space_nav.lua, Fields.inWhale).
    reach = max(np.hypot(*p) for p in np.concatenate([outline] + tips))
    blocks = [[0, 0, reach]]

    with open(os.path.join(OUT, "shape.lua"), "w") as f:
        f.write("-- The whale at Pluto (docs/world/whale/README.md). Generated by\n"
                "-- tools/whale/bake.py from the design; don't edit by hand.\n"
                "-- Units are world px, round the whale's middle, which it turns about.\n"
                "-- grids: points across the skin and the opening, `w` by `h`, each\n"
                "-- x, y and where it is on the texture (in 1/100000).\n"
                "return {\n\tgrids = {\n")
        for k, (w, h, v) in enumerate(grids):
            f.write("\t\t{ w = %d, h = %d, " % (w, h) + ("rings = true, " if k else "") + "v = {%s} },\n" % (",".join("%d,%d,%d,%d" % (round(x), round(y), round(s * 1e5), round(t * 1e5)) for x, y, s, t in v)))
        f.write("\t},\n\t-- the circle it turns in: x, y, radius\n\tblocks = { %s },\n" % ", ".join("{ %d, %d, %d }" % tuple(round(v) for v in b) for b in blocks))
        f.write("\t-- the edge of what's drawn, and the metal tips, as drawn: what ships hit\n")
        f.write("\toutline = {%s},\n\ttips = {\n" % ",".join("%.2f" % v for v in outline.ravel()))
        for k in tips: f.write("\t\t%s,\n" % lua(k))
        f.write("\t},\n}\n")
    print("outline", len(outline), "reach", round(reach), "points", [len(v) for _, _, v in grids], "size", W, H)
    print("bounds", outline.min(0), outline.max(0))


main()
