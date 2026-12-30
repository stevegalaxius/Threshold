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
# (texels of the flat picture to a world px)
TEXEL = .7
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
    tmp = os.environ.get("WHALE_TMP") or tempfile.mkdtemp()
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
        # fold where a pleat meets the rim; plain where the back is plain),
        # and no metal teeth inside it
        ("puck=np.abs(np.sin(An*NP+.35*np.sin(An*3)))**.5",
         "puck=np.interp(np.cos(An),vv,pleat[0]*throat[0]+(1-throat[0]))"),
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
        # no seam where the lip meets the head: toward its rim the lip takes
        # the hide's own colour and slope at that spot, so the skin carries
        # straight on into it
        ("EC=EC*(1-EM[...,None])+mc*EM[...,None]",
         "EC=EC*(1-EM[...,None])+mc*EM[...,None]\n"
         "sv=np.cos(An);wq=ss(.70,.97,Q)[...,None]\n"
         "EC=EC*(1-wq)+np.stack([np.interp(sv,vv,C[6*RES,:,k]) for k in range(3)],-1)*wq\n"
         "nn=nn*(1-.5*wq)+np.stack([np.interp(sv,vv,N[6*RES,:,k]) for k in range(3)],-1)*.5*wq;nn/=np.linalg.norm(nn,axis=-1)[...,None]+1e-9"),
        ("EM=.85*np.clip(ring*(1-gap),0,1)+.8*ring2*(1-seg2)", "EM=np.zeros_like(Q)"),
        ("ro=np.linspace(1,0.02,150);an=np.linspace(0,2*np.pi,361)",
         "ro=np.linspace(1,0.02,150*RES);an=np.linspace(0,2*np.pi,360*RES+1)"),
    ):
        assert src.count(a) == 1, a
        src = src.replace(a, b)
    argv, sys.argv = sys.argv, ["ribbed_generator.py", "belly"]
    from scipy.ndimage import zoom
    g = {"__name__": "whale", "RES": RES, "zoom": zoom}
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


def main():
    g = run()
    S, c0 = g["S"] * SIZE, g["c0"]
    place = lambda x, y: np.stack([(x - c0[0]) * S, (y - c0[1]) * S], -1)
    skin = dict(p=place(g["X"], g["Y"]), n=g["N"], c=g["C"], m=g["M"], cut=(260, 20))
    # (the opening's first line is its rim: along the texture is round the ring)
    t = lambda a: np.swapaxes(a, 0, 1)
    hole = dict(p=t((g["E3"][..., :2] - c0) * S), n=t(g["nn"]), c=t(g["EC"]), m=t(g["EM"]), cut=(360, 75))
    W = max(skin["m"].shape[0], hole["m"].shape[0])
    H = skin["m"].shape[1] + GAP + hole["m"].shape[1]
    color, normal = np.zeros((H, W, 4)), np.zeros((H, W, 4))
    color[..., 3] = 1
    grids, row, drawn = [], 0, []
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
        # (the triangles exactly as the game draws them, src/whale_look.lua)
        k = np.round(np.array([x[:2] for x in v])).reshape(len(i), len(j), 2)   # (as written)
        for a in range(len(i) - 1):
            for b in range(len(j) - 1):
                for t in ((k[a, b], k[a + 1, b], k[a + 1, b + 1]), (k[a, b], k[a + 1, b + 1], k[a, b + 1])):
                    t = Polygon(t)
                    if t.area > 1e-6: drawn.append(t.buffer(0))
        row += h + GAP
    # The two surfaces, drawn once and flat (tools/whale/flatten): the body,
    # the opening over it. The whale only turns, so the game draws that one
    # picture; nothing overlaps there, so there's no seam to hide.
    os.makedirs(OUT, exist_ok=True)
    tmp = os.environ.get("WHALE_TMP") or tempfile.mkdtemp()
    color[..., 3] = 1
    for name, img in (("color", color), ("normal", normal)):
        open(os.path.join(tmp, "atlas_%s.raw" % name), "wb").write(np.ascontiguousarray(img, dtype="<f2").tobytes())
    with open(os.path.join(tmp, "grids.lua"), "w") as f:
        f.write("return { size = { %d, %d }, grids = {\n" % (W, H))
        for k, (w, h, v) in enumerate(grids):
            f.write("{ w = %d, h = %d, " % (w, h) + ("rings = true, " if k else "") + "v = {%s} },\n" % ",".join("%d,%d,%.7f,%.7f" % (round(x), round(y), u, t) for x, y, u, t in v))
        f.write("} }\n")
    run_ = lambda *a: __import__("subprocess").run(a, check=True)
    run_("xvfb-run", "-a", "love", os.path.join(ROOT, "tools/whale/flatten"), tmp, tmp, str(TEXEL))
    fx, fy, fw, fh, FW, FH = [int(v) for v in open(os.path.join(tmp, "flat.lua")).read().split("{")[1].split("}")[0].split(",")]
    flat = lambda n: np.frombuffer(open(os.path.join(tmp, "flat_%s.raw" % n), "rb").read(), "<f2").reshape(FH, FW, 4).astype(np.float64)
    # The opening over the body. Its rim never matches the body's surface
    # where it lies on the head (the generator makes them as two surfaces),
    # so over its first rings it melts into the body there; against space
    # it's solid.
    bc, bn, mc, mn = flat("color1"), flat("normal1"), flat("color2"), flat("normal2")
    hasM = mc[..., 3] > 0
    w = np.where(bc[..., 3] > .5, np.clip((mc[..., 3] - 4 / 255) / (1 - 4 / 255), 0, 1), hasM.astype(float))[..., None]
    w[~hasM] = 0
    fc = bc * (1 - w) + mc * w
    fn = bn * (1 - w) + mn * w
    fc[..., 3] = np.maximum(bc[..., 3], hasM)
    fn[..., :3] = fn[..., :3] * 2 - 1
    fn[..., :3] /= np.linalg.norm(fn[..., :3], axis=-1, keepdims=True) + 1e-9
    fn[..., :3] = fn[..., :3] * .5 + .5
    # (off the edge, each texel takes its nearest drawn one's colour and
    # slope, so filtering at the edge doesn't pull in black; what's drawn
    # stops at the alpha)
    from scipy.ndimage import distance_transform_edt
    out = fc[..., 3] < .5
    dist, (iy, ix) = distance_transform_edt(out, return_indices=True)
    cov = fc[..., 3].copy()
    fc, fn = fc[iy, ix], fn[iy, ix]
    fc[..., 3] = cov
    # (beyond a few texels nothing is ever sampled: left plain, it costs
    # nothing in the file)
    far = dist > 4
    fc[far] = 0
    fn[far] = (.5, .5, 1, 0)
    Image.fromarray(np.round(np.clip(fc, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "color.png"), optimize=True)
    # (a slope rounded to 8 bits steps visibly over a smooth swell; a
    # dither of a step either way hides it, looking as 16 bits did at a
    # third of the size)
    rng = np.random.default_rng(5)
    d = (rng.random(fn.shape) - rng.random(fn.shape)) * ~far[..., None]
    n8 = np.clip(np.round(fn * 255 + d), 0, 255).astype(np.uint8)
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
                "-- image: where color.png and normal.png lie, x, y, w, h.\n"
                "return {\n\timage = { %d, %d, %d, %d },\n" % (fx, fy, fw, fh))
        f.write("\t-- the circle it turns in: x, y, radius\n\tblocks = { %s },\n" % ", ".join("{ %d, %d, %d }" % tuple(round(v) for v in b) for b in blocks))
        f.write("\t-- the edge of what's drawn, and the metal tips, as drawn: what ships hit\n")
        f.write("\toutline = {%s},\n\ttips = {\n" % ",".join("%.2f" % v for v in outline.ravel()))
        for k in tips: f.write("\t\t%s,\n" % lua(k))
        f.write("\t},\n}\n")
    print("outline", len(outline), "reach", round(reach), "image", FW, FH)
    print("bounds", outline.min(0), outline.max(0))


main()
