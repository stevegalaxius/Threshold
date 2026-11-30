#!/usr/bin/env python3
"""Generate original hull contours and fit their compartments, drives and equipment.

python tools/shipgen/framegen.py
python tools/shipgen/framegen.py --role hauler -n 12 --seed 41 --out ./previews

Count is per role. Each batch contains Lua hulls and a PNG contact sheet.
Pass an explicit seed to replay a batch in an empty output folder. With existing
output, the generator skips previously used IDs and similar saved outlines.
"""
import argparse
import math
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


def outline(rng, length, beam, machinery, payload, loads):
    """Lay out the pressure hull on transverse buttock lines.

    Forward reach and aft reach have independent centres and slopes. Where
    several runs of plating meet, their shared boundary is a chine. Sampling
    both reaches on the same lines keeps adjacent plates watertight.
    """
    symmetric = rng.random() < .63
    # A ridge sets a region of maximum reach, its flat width and how quickly
    # the neighbouring structure falls back. Two ridges can leave an open bow.
    def ridges():
        count = rng.choice((1, 1, 2, 2, 3)) if not symmetric else rng.choice((1, 1, 2))
        peaks = []
        for _ in range(count):
            position = rng.uniform(-.88, .88)
            if symmetric and rng.random() < .5:
                position = 0
            flat = rng.uniform(.02, .34)
            slope = rng.uniform(.6, 5.5)
            curvature = rng.choice((.6, 1, 1, 1.8, 3))
            reach = rng.uniform(.32, 1)
            peaks.append((position, flat, slope, reach, curvature))
            if symmetric and position:
                peaks.append((-position, flat, slope, reach, curvature))
        return peaks

    stern, bow = ridges(), ridges()
    # A loaded hold needs a run of parallel side plating; a lightly built
    # hull can taper out much farther between its major compartments.
    floor = rng.uniform(.10,.18) + payload*.13
    lines = {-1, 0, 1}
    for y, width, slope, height, curvature in stern + bow:
        shoulder = (0, .5, 1) if curvature != 1 else (0, 1)
        for offset in (sign*(width+t*height/slope) for sign in (-1,1) for t in shoulder):
            lines.add(max(-1, min(1, y+offset)))
    # Snap nearby chines to a single construction line. This also prevents
    # hairline plates at small hull scales.
    stations = [-1]
    for value in sorted(lines):
        if min(value-stations[-1], 1-value)*beam/2 >= 3:
            stations.append(value)
    stations.append(1)

    def reach(peaks, y):
        return max(h*(1-min(1,k*max(0,abs(y-c)-w)/h)**curve)
                   for c,w,k,h,curve in peaks)

    sweep = rng.uniform(-.40,.40)*(1-.4*payload)
    skew = 0 if symmetric else rng.uniform(-.35,.35)
    chords = []
    for y in stations:
        center = sweep*abs(y) + skew*y
        back = center - floor - machinery*reach(stern, y)
        front = center + floor + reach(bow, y)
        chords.append((y*beam/2, back, front))
    left = min(back for _,back,_ in chords)
    scale = length/(max(front for _,_,front in chords)-left)
    hull = [(y,(back-left)*scale,(front-left)*scale) for y,back,front in chords]
    for x0,x1,y0,y1 in loads:
        # Plate over the load envelope and tie its corners into neighbouring
        # chines. Straight flanks around long holds are a consequence of the
        # space inside them, independently of the extremities' shape.
        tie = max(3,beam*.08)
        lines = sorted({line[0] for line in hull} |
                       {max(-beam/2,y0-tie),y0,y1,min(beam/2,y1+tie)})
        enlarged = []
        for y in lines:
            back,front = chord_at(hull,y)
            weight = max(0,1-max(y0-y,y-y1,0)/tie)
            enlarged.append((y,back-weight*max(0,back-x0),front+weight*max(0,x1-front)))
        hull = enlarged
    return hull


def chord_at(chords, y):
    for (a, back, front), (b, next_back, next_front) in zip(chords, chords[1:]):
        if a <= y <= b:
            t = (y-a)/(b-a)
            return back+t*(next_back-back), front+t*(next_front-front)
    raise ValueError("line outside hull")


def plate_between(chords, y0, y1, start, end):
    lines = [(y0,*chord_at(chords,y0))]
    lines.extend(line for line in chords if y0 < line[0] < y1)
    lines.append((y1,*chord_at(chords,y1)))
    def boundary(t):
        # An internal bulkhead runs straight until it meets the outer skin.
        # Keeping a share of the local chord on each side avoids slivers.
        target = sum((a+(b-a)*t) for _,a,b in lines)/len(lines)
        return [(max(a+t*.38*(b-a),min(b-(1-t)*.38*(b-a),target)),y)
                if 0 < t < 1 else (a if t == 0 else b,y) for y,a,b in lines]
    return geom.dedupe(boundary(start) + list(reversed(boundary(end))))

def fitted_room(poly):
    """Find a usable rectangular floor inside an angled compartment.

    Every intermediate chine is tested: checking only the corners could put
    a cargo hatch or landing berth across a recess in the hull.
    """
    levels = sorted({y for _,y in poly})
    bottom, top = levels[0], levels[-1]
    candidates = sorted(set(levels + [bottom+(top-bottom)*i/8 for i in range(1,8)]))
    spans = {}
    for y in candidates:
        xs = [x for x,v in poly if v == y]
        for (x0,y0),(x1,y1) in zip(poly,poly[1:]+poly[:1]):
            if min(y0,y1) < y < max(y0,y1):
                xs.append(x0+(x1-x0)*(y-y0)/(y1-y0))
        spans[y] = (min(xs),max(xs))
    best_area, best = 0, None
    for i,y0 in enumerate(candidates):
        x0,x1 = spans[y0]
        for y1 in candidates[i+1:]:
            left,right = spans[y1]
            x0,x1 = max(x0,left),min(x1,right)
            area = (x1-x0)*(y1-y0)
            if area > best_area:
                best_area,best = area,(x0,x1,(y0+y1)/2,y1-y0)
    return best


def build(role, seed):
    rng = random.Random("chines/%s/%d" % (role,seed))
    spec = design.ROLE_SPEC[role]
    brief = design.plan(rng,role)
    length = rng.uniform(*spec["L"])
    beam = length*rng.uniform(*spec["aspect"])
    cargo_fraction = rng.uniform(.35,1) if role in ("hauler","carrier") else rng.uniform(0,.35)
    machinery = rng.uniform(.65,1.15) * (1+.12*(brief["n_eng"]-1))
    loads = []
    bulk = False
    if role == "hauler":
        # Determine the load line before drawing the shell. Wide dry holds,
        # long tanks and deck freight require different clear widths and lengths.
        bulk = rng.random() < .37
        span = beam*rng.uniform(.20,.42) if bulk else beam*rng.uniform(.34,.78)
        run = length*rng.uniform(.46,.80) if bulk else length*rng.uniform(.23,.66)
        x0 = rng.uniform(.06*length,.94*length-run)
        y0 = rng.uniform(-.45*beam,.45*beam-span)
        loads.append((x0,x0+run,y0,y0+span))
    chords = outline(rng, length, beam, machinery, cargo_fraction, loads)
    parts, slots, berths = [], [], []
    # The subdivision follows the designed outline. Split the shell where the
    # holds, machinery or an open well require separate structural plates.
    low, high = chords[0][0], chords[-1][0]
    rails = [low, high]
    # Reserve clearance for a loading opening, a recessed drive or a through
    # bay. The opening can meet either side, the bow or the stern. The same
    # plating operation then forms a fork, a side pocket or an enclosed well.
    well = None
    if beam > 30 and rng.random() < .52:
        width = rng.uniform(.18,.44)*beam
        center = rng.uniform(low+width/2,high-width/2)
        side_access = rng.random() < .43
        if side_access:
            center = rng.choice([low+width/2,high-width/2])
        y0,y1 = max(low,center-width/2),min(high,center+width/2)
        rails.extend(y for y in (y0,y1) if low+3 < y < high-3)
        opening = rng.uniform(.22,.56)
        begin = rng.uniform(.12, .88-opening)
        if not side_access and rng.random() < .63:
            begin = rng.choice([0,1-opening])
        well = (center,begin,begin+opening)
    elif rng.random() < .68:
        rails.append(rng.uniform(-.28,.28)*beam)
    # An opening may border a hold. Route it away from reserved cargo space.
    if well and loads:
        x0,x1,y0,y1 = loads[0]
        if y0-width/2 < well[0] < y1+width/2:
            well = None
            rails = [low,high] + [y for y in (y0,y1) if low+4 < y < high-4]
    rails.sort()
    for y0,y1 in zip(rails,rails[1:]):
        cuts = [0,1]
        if well and y0 < well[0] < y1:
            cuts.extend(well[1:])
        else:
            n = rng.randint(1,3) if role in ("hauler","heavy","carrier") else rng.randint(1,2)
            cuts.extend((i+rng.uniform(-.25,.25))/n for i in range(1,n))
        cuts = sorted(set(cuts))
        for a,b in zip(cuts,cuts[1:]):
            if well and y0 < well[0] < y1 and (a,b) == well[1:]:
                continue
            poly = plate_between(chords,y0,y1,a,b)
            parts.append(dict(name="pressure hull",poly=poly,paint="primary"))

    # Fit the bridge and batteries inside actual closed compartments. Inset
    # from both chines so the fittings stay on their parent plates.
    rooms = []
    for part in parts:
        floor = fitted_room(part["poly"])
        if floor:
            rooms.append((*floor,part))
    if not rooms:
        return
    command = max(rooms,key=lambda r: min(r[1]-r[0],32)*min(r[3],18)*rng.uniform(.65,1))
    x0,x1,y,height,bridge = command
    bridge.update(name="command hull",core=True,breakable=False)
    # Coaming follows the available floor. Pane dimensions stay constant
    # across size classes; a wider bridge accommodates more crew stations.
    cabin_width = min(height*.64, max(5, length*.085))
    cabin_length = min((x1-x0)*.8, max(9, length*.14))
    cabin_front = x1-(x1-x0)*.13
    cabin = dict(name="bridge",paint="secondary",layer="detail",collide=False,
                 poly=geom.section(cabin_front-cabin_length,cabin_front,cabin_width*.5,
                                   cabin_width*.37,cabin_width*.18,cabin_width*.15,y))
    parts.append(cabin)
    wx = cabin_front-min(2.5,cabin_length*.28)
    windows = []
    for i in range(-2,3):
        wy = y+4*i
        if all(geom.point_in(cabin["poly"],wx+dx,wy+dy)
               for dx in (-1,1) for dy in (-.75,.75)):
            windows.append(dict(kind="window",x=wx,y=wy,w=2,h=1.5))
    if not windows:
        return
    cabin["lights"] = windows

    if role == "carrier":
        deck_spots = []
        for x0,x1,y,h,part in rooms:
            for fraction in (.35,.5,.65):
                x = x0+(x1-x0)*fraction
                if part is not bridge and all(geom.point_in(part["poly"],x+dx,y+dy)
                                              for dx in (-27,0,27) for dy in (-16,0,16)):
                    deck_spots.append((x,y,part))
                    break
        if not deck_spots:
            return
        for x,y,part in deck_spots:
            part.update(name="landing deck",role="dock",paint="secondary")
            berths.append(dict(x=x,y=y,heading=0,size=52,maxWidth=30))
    if role == "hauler":
        holds = [r for r in rooms if r[-1] is not bridge] or [command]
        # Distribute the required hold area first. Remaining compartments
        # carry machinery and accommodation, each with a different footprint.
        holds.sort(key=lambda r: (r[1]-r[0])*r[3], reverse=True)
        target = sum(geom.area(r[-1]["poly"]) for r in holds)*cargo_fraction
        for x0,x1,y,h,part in holds:
            if target <= 0:
                break
            target -= geom.area(part["poly"])
            part.update(cargo=True,name="cargo hold" if part is not bridge else "crewed cargo hull")
            if part is bridge or x1-x0 < 12 or h < 6:
                continue
            # Doors follow the handling axis of the compartment. Subdivide
            # long holds into separately accessible bays at ship scale.
            count = max(1,int((x1-x0)/(max(18,h)*rng.uniform(1.05,2))))
            pitch = (x1-x0)/count
            if bulk:
                # Faceted pressure vessel and retaining bands follow the clear
                # length of each hold. Keep the vessel at its designed beam.
                hw = min(h*.39,(x1-x0)*.25)
                center = (x0+x1)/2
                run = (x1-x0)*.44
                tank = [(center+run*math.cos(i*math.pi/6), y+hw*math.sin(i*math.pi/6))
                        for i in range(12)]
                parts.append(dict(name="pressure vessel",poly=tank,paint="secondary",
                                  layer="detail",collide=False))
                for side in (-1,1):
                    x = center+side*run*.39
                    parts.append(dict(name="retaining band",poly=geom.box(x-1,y-hw*.86,x+1,y+hw*.86),
                                      shade=.75,layer="detail",collide=False))
            else:
                for index in range(count):
                    start = x0+index*pitch+max(1,pitch*.08)
                    end = x0+(index+1)*pitch-max(1,pitch*.08)
                    hatch = geom.box(start,y-h*.34,end,y+h*.34,min(4,h*.15))
                    parts.append(dict(name="hold hatch",poly=hatch,paint="secondary",
                                      layer="detail",collide=False))
    else:
        for x0,x1,y,h,part in rooms:
            if part is bridge or part.get("role") == "dock" or x1-x0 < 20 or h < 8:
                continue
            # Armoured covers over the battery; yachts have a lit cabin row.
            panel = dict(name="accommodation" if role == "yacht" else "armour belt",
                         paint="secondary",layer="detail",collide=False,
                         poly=geom.section(x0+3,x1-3,h*.24,h*.15,2,2,y))
            if role == "yacht":
                panel["lights"] = [dict(kind="window",w=2,h=1.5,x=x,y=y)
                                   for x in range(round(x0+7),round(x1-6),6)]
            parts.append(panel)

    # Take exhaust from the aft-facing skin. The full nozzle width determines
    # the exit plane; engines recessed into a fork must also pass the plume test.
    n = brief["n_eng"]
    spacing = rng.uniform(.22,.38)*beam
    for i in range(n):
        y = (i-(n-1)/2)*spacing
        radius = min(beam/(4*n),max(3.5,length*.033))
        if not low < y-radius < y+radius < high:
            return
        across = [y-radius,y,y+radius] + [t for t,_,_ in chords if abs(t-y)<radius]
        lip = min(chord_at(chords,t)[0] for t in across)-3
        join = max(chord_at(chords,t)[0] for t in across)+4
        if join-lip > max(12,radius*4.5):
            return
        if not any(geom.point_in(r[-1]["poly"],join-1,y) for r in rooms):
            return
        parts.append(dict(name="drive casing",poly=geom.section(lip,join,radius*.76,radius,1,2,y),
                          paint="secondary",role="engine",kind="engine",core=True))
        parts.append(dict(name="exhaust flange",poly=geom.box(lip-2,y-radius*.58,lip+2,y+radius*.58,1),
                          layer="detail",collide=False,shade=.55))
        slots.append(dict(family="engine",x=lip,y=y))

    mounts = []
    for x0,x1,y,h,part in rooms:
        if part.get("role") == "dock":
            continue
        for fraction in (.86,.32,.55):
            x = x0+(x1-x0)*fraction
            if all((x-l["x"])**2+(y-l["y"])**2 > 16 for l in windows):
                mounts.append((x,y))
    mounts.sort(reverse=True)
    used = []
    for kind in ("hardpoint","bay"):
        for _ in range(brief["n_hard" if kind=="hardpoint" else "n_bay"]):
            while mounts and any((mounts[0][0]-x)**2+(mounts[0][1]-y)**2 < 25 for x,y in used):
                mounts.pop(0)
            if not mounts:
                return
            x,y = mounts.pop(0)
            used.append((x,y))
            slots.append(dict(family=kind,x=x,y=y))
    slots.append(dict(family="reactor"))
    slots.extend(dict(family="utility") for _ in range(brief["n_util"]))
    ship = dict(role=role,seed=seed,plan=brief,name=generate.ship_name(rng),
                parts=parts,slots=slots,berths=berths,sym=False,asym=brief["brief"],
                L_range=spec["L"],aspect=spec["aspect"])
    generate.add_lights(ship)
    return ship


def export_polygon(points):
    """Quantize before checking topology, as the Lua writer does.

    Two nearby chines can land on the same line after rounding. LÖVE rejects
    an edge that doubles back on itself, even if its filled area looks fine.
    """
    poly = geom.dedupe([(shipgen.r1(x),shipgen.r1(y)) for x,y in points])
    if len(set(poly)) != len(poly):
        return []
    i = 0
    while len(poly) >= 3 and i < len(poly):
        a,b,c = poly[i-1],poly[i],poly[(i+1)%len(poly)]
        if geom._ccw(a,b,c) != 0:
            i += 1
        elif (b[0]-a[0])*(c[0]-b[0]) + (b[1]-a[1])*(c[1]-b[1]) <= 0:
            return []
        else:
            poly.pop(i)
            i = 0
    for i,a in enumerate(poly):
        b = poly[(i+1)%len(poly)]
        for p in poly:
            if p != a and p != b and geom._ccw(a,b,p) == 0:
                if min(a[0],b[0]) <= p[0] <= max(a[0],b[0]) and min(a[1],b[1]) <= p[1] <= max(a[1],b[1]):
                    return []
    return poly


def outline_key(signature):
    # Discard length AND beam. A widened or port/starboard-flipped copy should
    # still count as the same outline. Bit masks keep history comparisons cheap.
    mask = signature.crop(signature.getbbox()).resize((48,32),Image.Resampling.NEAREST)
    return int.from_bytes(mask.tobytes(),"big")


# The original tool supports Python 3.8; int.bit_count arrived in 3.10.
popcount = getattr(int, "bit_count", lambda mask: bin(mask).count("1"))


def exterior_key(signature):
    """Fill enclosed bays before comparing the outside edge of two hulls."""
    mask = signature.convert("L")
    ImageDraw.floodfill(mask, (0,0), 128)
    return outline_key(mask.point(lambda v: 0 if v == 128 else 255).convert("1"))


def overlaps(a,b):
    return popcount(a & b) / popcount(a | b)


def draw_ship(draw, ship, hull, ox, oy, scale):
    # The shared sketch renderer draws all lights as dots. Leave native
    # panes out of that pass and draw them at their authored dimensions.
    preview_parts = [dict(p, lights=[l for l in p.get("lights", []) if l["kind"] != "window"])
                     for p in ship["parts"]]
    render.draw_ship(draw, dict(ship, parts=preview_parts), hull, ox, oy, scale)
    for part in validate.expand(ship["parts"]):
        for light in part.get("lights", []):
            if light["kind"] == "window":
                x, y = ox + light["x"]*scale, oy + (-light["y"] if part.get("twin") else light["y"])*scale
                w, h = light.get("w", 2)*scale, light.get("h", 1.5)*scale
                draw.rectangle((x-w/2, y-h/2, x+w/2, y+h/2),
                               fill=render.rgb(light.get("color", [1,.95,.85])))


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
        draw_ship(draw, ship, hull, ox, oy, scale)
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
    history = [outline_key(sig) for _,sig in silhouettes]
    exteriors = [exterior_key(sig) for _,sig in silhouettes]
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
            ship = build(role,candidate)
            if ship is None:
                continue
            shipgen.recentre(ship)
            # Compare and validate exactly the coordinates the Lua writer stores.
            for part in ship["parts"]:
                part["poly"] = export_polygon(part["poly"])
                for light in part.get("lights", []):
                    light["x"],light["y"] = shipgen.r1(light["x"]),shipgen.r1(light["y"])
            if any(len(p["poly"]) < 3 for p in ship["parts"]):
                continue
            for fitting in chain(ship["slots"],ship["berths"]):
                if "x" in fitting:
                    fitting["x"],fitting["y"] = shipgen.r1(fitting["x"]),shipgen.r1(fitting["y"])
            sig = validate.signature(ship)
            key = outline_key(sig)
            mirrored = sig.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            reflected = outline_key(mirrored)
            if any(max(overlaps(key,other),overlaps(reflected,other)) > .78 for other in history):
                continue
            exterior = exterior_key(sig)
            reflected_exterior = exterior_key(mirrored)
            if any(max(overlaps(exterior,other),overlaps(reflected_exterior,other)) > .80
                   for other in exteriors):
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
            exteriors.append(exterior)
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
