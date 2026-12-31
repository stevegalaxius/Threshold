#!/usr/bin/env python3
"""Author hardpoints (`turrets`) into station designs that have none.

python3 tools/stations/hardpoints.py [design ...]

Writes a `turrets` list into each data/stations/<design>.lua with no
turrets yet: up to N points on the corners of the design's solid parts,
spread out, clear of its berths. The result is ordinary design data, to
move or delete in the Shipyard's station editor (F2) like any hardpoint.
The module written on each is the hardpoint's kind (a turret gun); what a
station actually mounts there is its own (src/station_arms.lua).
Designs that already have turrets are left alone.
"""
import math, re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2] / "data" / "stations"
NUM = r"-?\d+(?:\.\d+)?"

def parts(text):
    out = []
    for m in re.finditer(r"\{ name = \"[^\"]*\", shape = \{([^}]*)\}([^\n]*)", text):
        rest = m.group(2)
        if 'layer = "detail"' in rest or "rotor =" in rest or "collide = false" in rest:
            continue
        v = [float(x) for x in re.findall(NUM, m.group(1))]
        out.append(list(zip(v[0::2], v[1::2])))
    return out

def berths(text):
    m = re.search(r"\n\tberths = \{(.*?)\n\t\},", text, re.S)
    if not m:
        return []
    pts = []
    for b in re.finditer(r"\{([^}]*)\}", m.group(1)):
        x = re.search(r"x = (" + NUM + ")", b.group(1)); y = re.search(r"y = (" + NUM + ")", b.group(1))
        if x and y:
            pts.append((float(x.group(1)), float(y.group(1))))
    return pts

def author(path, want):
    text = path.read_text()
    if re.search(r"\n\tturrets = \{", text):
        return None
    shapes = parts(text)
    if not shapes:
        return 0
    docks = berths(text)
    cand = [p for s in shapes for p in s if all((p[0]-b[0])**2 + (p[1]-b[1])**2 > 350**2 for b in docks)]
    cand = sorted(set((round(x), round(y)) for x, y in cand))
    if not cand:
        return 0
    reach = max(math.hypot(x, y) for x, y in cand)
    n = max(2, min(want, round(reach / 400)))
    chosen = [max(cand, key=lambda p: math.hypot(*p))]
    while len(chosen) < min(n, len(cand)):
        chosen.append(max(cand, key=lambda p: min((p[0]-q[0])**2 + (p[1]-q[1])**2 for q in chosen)))
    lines = ["\tturrets = {"]
    for x, y in chosen:
        d = math.hypot(x, y) or 1
        k = max(0, d - 24) / d  # a little in from the corner, on the hull
        lines.append('\t\t{ module = "gun_m_base", turn = 120, x = %d, y = %d },' % (round(x * k), round(y * k)))
    lines.append("\t},")
    text = re.sub(r"(\n\tcolor = \{[^}]*\},)", lambda m: m.group(1) + "\n" + "\n".join(lines), text, count=1)
    path.write_text(text)
    return len(chosen)

names = sys.argv[1:] or sorted(p.stem for p in ROOT.glob("*.lua"))
for name in names:
    got = author(ROOT / (name + ".lua"), 10)
    if got is not None:
        print(f"{name}: {got} hardpoints")
