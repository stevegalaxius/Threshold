#!/usr/bin/env python3
"""Build new hulls from working assemblies cut from data/ships at their native scale.

python tools/shipgen/framegen.py
python tools/shipgen/framegen.py --role hauler -n 12 --seed 41 --out ./previews

Count is per role. Each batch contains Lua hulls and a PNG contact sheet.
Pass an explicit seed to replay a batch in an empty output folder. With existing
output, the generator skips previously used IDs and similar saved outlines.
"""
import argparse
from itertools import chain
import os
from pathlib import Path
import random
import tempfile
from datetime import datetime

import design
import generate
import geom
import render
import shipgen
import validate
from PIL import Image, ImageDraw, ImageFont


def clip_section(poly, cut, aft):
    """Cut a plate at a transverse bulkhead, retaining the original outer edges."""
    clipped = []
    for i, (x, y) in enumerate(poly):
        px, py = poly[i-1]
        if (px < cut < x) or (x < cut < px):
            clipped.append((cut, py + (y-py)*(cut-px)/(x-px)))
        if (x <= cut if aft else x >= cut):
            clipped.append((x, y))
    return geom.dedupe(clipped)


def fleet_sections(templates):
    """Keep complete assemblies of plates, lights and fittings in native ship units."""
    result = [[], []]
    for hull in templates.values():
        if hull.get("playable") is False or hull.get("class") in ("drone", "pod"):
            continue
        parts = validate.expand(hull["_parts"])
        left, _, right, _ = geom.bounds([p["poly"] for p in parts])
        for end, aft in enumerate((True, False)):
            for fraction in (.30, .46, .62, .75):
                cut = round(left + fraction*(right-left))
                assembly = []
                joints = []
                for part in parts:
                    poly = clip_section(part["poly"], cut, aft)
                    if len(poly) < 3 or geom.area(poly) < 12:
                        continue
                    plate = {k:v for k,v in part.items() if k in shipgen.luatable_fields
                             and k not in ("shape", "mirror", "lights")}
                    plate["poly"] = [(x-cut,y) for x,y in poly]
                    lights = []
                    for light in part.get("lights", []):
                        x, y = light["x"], light["y"]
                        if part.get("twin"):
                            y = -y
                        if (x <= cut if aft else x >= cut):
                            lights.append(dict(light, x=x-cut, y=y))
                    plate["lights"] = lights
                    assembly.append(plate)
                    if plate.get("layer") is None and plate.get("collide") is not False:
                        seam = [y for x,y in poly if x == cut]
                        if len(seam) >= 2:
                            joints.append((min(seam), max(seam)))
                if not joints:
                    continue
                # Only join where a load-bearing plate actually meets the bulkhead.
                joint = max(joints, key=lambda span: span[1]-span[0])
                if joint[1]-joint[0] < 5:
                    continue
                slots = [dict(family=s["family"], x=s["x"]-cut,y=s["y"])
                         for s in hull["slots"] if s.get("family") in ("engine","hardpoint","bay")
                         and "x" in s and (s["x"] <= cut if aft else s["x"] >= cut)]
                _, bottom, _, top = geom.bounds([p["poly"] for p in assembly])
                result[end].append(dict(source=hull["id"], parts=assembly, slots=slots,
                                        joint=joint, name=hull["name"],
                                        beam=top-bottom,
                                        length=cut-left if aft else right-cut))
    return result


def build(role, seed, pool):
    rng = random.Random("bulkheads/%s/%d" % (role,seed))
    spec = design.ROLE_SPEC[role]
    brief = design.plan(rng,role)
    length = rng.uniform(*spec["L"])
    # The midship mission section determines how much room remains for machinery
    # and accommodation. Each end is selected independently at its authored scale.
    share = rng.uniform(.27,.52) if role in ("carrier","hauler") else rng.uniform(.12,.40)
    gap = round(length*share)
    aft_length = (length-gap)*rng.uniform(.32,.68)
    parts, slots, joints, sources = [], [], [], []
    paired_end = rng.choice([None, None, 0, 1])
    labels = []
    for end, (sections, target, offset) in enumerate(zip(
            pool, (aft_length, length-gap-aft_length), (0, gap))):
        paired = end == paired_end
        fits = [s for s in sections if .75*target <= s["length"] <= 1.25*target
                and s["source"] not in sources and (not paired or s["beam"] < length*.29)]
        if not fits:
            return
        section = rng.choice(fits)
        sources.append(section["source"])
        labels.append(("paired " if paired else "") + section["name"])
        # A pair of complete machinery or forward hulls shares a transverse
        # bulkhead. Mirror the fittings as well as the plates on its second side.
        center = sum(section["joint"])/2
        separation = section["beam"]*.55 + rng.uniform(2,7)
        axes = [(1,separation),(-1,-separation)] if paired else [(1,0)]
        faces = []
        for sign, axis in axes:
            def lateral(y):
                return round(axis + sign*(y-center), 1)
            for p in section["parts"]:
                parts.append(dict(p, poly=[(x+offset,lateral(y)) for x,y in p["poly"]],
                                  lights=[dict(l,x=l["x"]+offset,y=lateral(l["y"]))
                                          for l in p["lights"]]))
            slots.extend(dict(s,x=s["x"]+offset,y=lateral(s["y"])) for s in section["slots"])
            faces.extend(lateral(y) for y in section["joint"])
        joints.append((min(faces),max(faces)))
    if not any(s["family"] == "engine" for s in slots):
        return
    if not any(l["kind"]=="window" and l.get("w") and l.get("h")
               for p in parts for l in p["lights"]):
        return
    (a,b),(c,d) = joints
    # Loft two dissimilar bulkheads together. Machinery, holds and landing
    # decks change both the middle cross-section and the fittings it carries.
    mid = round((a+b+c+d)/4)
    half = max(5,round((b-a+d-c)/4))
    berths = []
    waist = round(half*rng.uniform(.48,1.35))
    if role == "carrier":
        if gap < 74:
            return
        # A centred, side-mounted or double landing bay gets a clear
        # rectangular footprint between the bulkheads, measured in game units.
        centers = rng.choice([[mid], [mid-12], [mid+12], [mid-18,mid+18]])
        low, high = min(centers)-20, max(centers)+20
        berths = [dict(x=gap/2,y=y,heading=0,size=52,maxWidth=30) for y in centers]
    else:
        low, high = mid-waist, mid+waist
    deck = [(0,a),(gap*.14,low),(gap*.86,low),(gap,c),
            (gap,d),(gap*.86,high),(gap*.14,high),(0,b)]
    parts.insert(0,dict(name="landing deck" if berths else "midship structure",
                        poly=geom.dedupe(deck),paint="secondary",core=True,breakable=False))
    if role == "hauler":
        storage = rng.choice(["internal hold","transverse containers","saddle tanks","sidecar"])
        if storage == "internal hold":
            parts[0].update(name="enclosed hold",cargo=True,paint="primary")
        else:
            # Short crosswise containers stack along a keel. Saddle tanks
            # run lengthwise on either side, or only to port on a sidecar.
            if storage == "transverse containers":
                stations = rng.randint(1,max(1,min(4,gap//18)))
                pitch = gap/stations
                width = min(waist+12, length*.19)
                boxes = [(i*pitch+1.5,mid-width,(i+1)*pitch-1.5,mid+width)
                         for i in range(stations)]
            else:
                sides = [-1,1] if storage == "saddle tanks" else [rng.choice([-1,1])]
                beam = rng.uniform(7, min(19,length*.10))
                boxes = []
                for side in sides:
                    inner = mid+side*(waist-2)
                    boxes.append((gap*.10,inner,gap*.90,inner+side*beam))
            for box in boxes:
                parts.append(dict(name=storage,cargo=True,paint="primary",poly=geom.box(*box,ch=4)))
    # Blueprint mounts are available locations. Fit only the role's battery.
    available = slots
    slots = [s for s in available if s["family"] == "engine"]
    for family in ("hardpoint","bay"):
        required = brief["n_hard" if family=="hardpoint" else "n_bay"]
        mounted = sorted((s for s in available if s["family"] == family),
                         key=lambda s: -s["x"])[:required]
        slots.extend(mounted)
        # Fill the planned battery along the central equipment spine.
        for i in range(max(0,required-len(mounted))):
            x = gap*(.25+.5*(i+.5)/required)
            slots.append(dict(family=family,x=x,y=mid + (0 if family=="hardpoint" else waist*.5)))
    slots.append(dict(family="reactor"))
    slots.extend(dict(family="utility") for _ in range(brief["n_util"]))
    return dict(role=role,seed=seed,plan=brief,name=generate.ship_name(rng),
                parts=parts,slots=slots,berths=berths,sym=False,asym=" + ".join(labels),
                L_range=spec["L"],aspect=spec["aspect"])


def outline_key(signature):
    # Discard length AND beam. A widened or port/starboard-flipped copy should
    # still count as the same outline. Bit masks keep history comparisons cheap.
    mask = signature.crop(signature.getbbox()).resize((48,32),Image.Resampling.NEAREST)
    return int.from_bytes(mask.tobytes(),"big")


# The original tool supports Python 3.8; int.bit_count arrived in 3.10.
popcount = getattr(int, "bit_count", lambda mask: bin(mask).count("1"))


def overlaps(a,b):
    return popcount(a & b) / popcount(a | b)


def contact_sheet(kept, path):
    # Align on the drawn bounds. On a tractor or a hammerhead the centre of
    # mass can be well away from the middle of the outline.
    scale = render.SCALE
    cells = []
    for ship, _, hull in kept:
        points = [point for part in validate.expand(ship["parts"]) for point in part["poly"]]
        xs, ys = zip(*points)
        cells.append((ship, hull, min(xs), max(xs), min(ys), max(ys)))
    width = max(230, int(max(c[3]-c[2] for c in cells)*scale)+64)
    height = int(max(c[5]-c[4] for c in cells)*scale)+80
    cols = min(len(cells), max(1, 1800//width))
    rows = (len(cells)+cols-1)//cols
    sheet = Image.new("RGB", (cols*width, rows*height), render.BG)
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("DejaVuSans.ttf", 15)
    except OSError:
        font = ImageFont.load_default()
    for i, (ship, hull, x0, x1, y0, y1) in enumerate(cells):
        left, top = (i%cols)*width, (i//cols)*height
        ox = left+(width-(x0+x1)*scale)/2
        oy = top+(height-42-(y0+y1)*scale)/2
        # The shared sketch renderer draws all lights as dots. Leave native
        # panes out of that pass and draw them at their authored dimensions.
        preview_parts = [dict(p, lights=[l for l in p.get("lights", []) if l["kind"] != "window"])
                         for p in ship["parts"]]
        render.draw_ship(draw, dict(ship, parts=preview_parts), hull, ox, oy, scale)
        for part in ship["parts"]:
            for light in part.get("lights", []):
                if light["kind"] == "window":
                    x, y = ox + light["x"]*scale, oy + light["y"]*scale
                    w, h = light.get("w", 2)*scale, light.get("h", 1.5)*scale
                    draw.rectangle((x-w/2, y-h/2, x+w/2, y+h/2),
                                   fill=render.rgb(light.get("color", [1,.95,.85])))
        draw.text((left+10, top+height-41), hull["name"], fill=(230,230,236), font=font)
        label = "%s / %s / seed %d" % (ship["role"], ship["asym"], ship["seed"])
        draw.text((left+10, top+height-22), label, fill=(155,164,180), font=font)
    sheet.save(path)


def default_output():
    existing = Path(shipgen.default_out())
    if existing.name == "shipgen":
        return existing.with_name("framegen")
    data_home = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    save = data_home / "love" / "spacegame_proto"
    if save.is_dir():
        return save / "mods" / "shipyard" / "data" / "framegen"
    return existing.with_name("framegen_out")


def main():
    parser = argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--role",choices=["all", *design.ROLE_SPEC],default="all")
    parser.add_argument("-n","--count",type=int,default=3,help="ships per role")
    parser.add_argument("--seed",type=int,help="first candidate seed (default picks a fresh random starting seed)")
    parser.add_argument("--out",type=Path,help="parent of the new batch folder")
    args = parser.parse_args()
    if args.count < 1 or (args.seed is not None and args.seed < 0):
        parser.error("count must be positive and seeds nonnegative")
    root = args.out or default_output()
    root.mkdir(parents=True,exist_ok=True)
    data = next((p for p in (root,*root.parents) if p.parts[-3:]==("mods","shipyard","data")),root)
    found = shipgen.scan_existing(data)
    templates = shipgen.load_templates()
    modules = shipgen.load_modules()
    yardstick = [design.perf_of(t,modules) for t in templates.values()
                 if t.get("playable") is not False and "price" in t and t.get("loadout")]
    silhouettes = [(key,validate.signature({"parts":t["_parts"]})) for key,t in templates.items()]
    silhouettes.extend((key,sig) for key,(_,sig) in found.items() if sig is not None)
    pool = fleet_sections(templates)
    history = [outline_key(sig) for _,sig in silhouettes]
    batch = Path(tempfile.mkdtemp(prefix=datetime.now().strftime("batch_%Y%m%d_%H%M%S_"),dir=root))
    kept = []
    for role in design.ROLE_SPEC if args.role=="all" else [args.role]:
        prefix = "frame"+role
        seed = args.seed if args.seed is not None else random.SystemRandom().randrange(1, 1_000_000_000)
        count = 0
        for attempt in range(3000*args.count):
            while "gen_%s_%d" % (prefix,seed) in found:
                seed += 1
            sid = "gen_%s_%d" % (prefix,seed)
            candidate = seed
            seed += 1
            ship = build(role,candidate,pool)
            if ship is None:
                continue
            shipgen.recentre(ship)
            # Compare and validate exactly the coordinates the Lua writer stores.
            for part in ship["parts"]:
                part["poly"] = geom.dedupe([(shipgen.r1(x),shipgen.r1(y)) for x,y in part["poly"]])
                for light in part.get("lights", []):
                    light["x"],light["y"] = shipgen.r1(light["x"]),shipgen.r1(light["y"])
            if any(len(p["poly"]) < 3 for p in ship["parts"]):
                continue
            for fitting in chain(ship["slots"],ship["berths"]):
                if "x" in fitting:
                    fitting["x"],fitting["y"] = shipgen.r1(fitting["x"]),shipgen.r1(fitting["y"])
            sig = validate.signature(ship)
            key = outline_key(sig)
            reflected = outline_key(sig.transpose(Image.Transpose.FLIP_TOP_BOTTOM))
            if any(max(overlaps(key,other),overlaps(reflected,other)) > .78 for other in history):
                continue
            problems,metrics = validate.check(ship)
            if problems:
                continue
            if any(validate.iou(metrics["sig"], previous) > .84
                   for _, previous in silhouettes):
                continue
            design.finish(ship,metrics,modules,random.Random(sid))
            if design.balance(ship["perf"],yardstick):
                continue
            hull = shipgen.to_hull(ship,metrics)
            hull.update(id=sid,maker="Framegen")
            hull["description"] = "%s frame, %s." % (ship["asym"],shipgen.describe(ship))
            (batch/(sid+".lua")).write_text(shipgen.hull_source(hull,ship,metrics),encoding="utf-8")
            kept.append((ship,metrics,hull))
            silhouettes.append((sid,metrics["sig"]))
            history.append(key)
            count += 1
            if count==args.count:
                break
        print("%s: %d/%d" % (role,count,args.count))
    if kept:
        contact_sheet(kept, batch/"sheet.png")
    print(batch)
    expected=args.count*(len(design.ROLE_SPEC) if args.role=="all" else 1)
    return int(len(kept)!=expected)


if __name__ == "__main__":
    raise SystemExit(main())
