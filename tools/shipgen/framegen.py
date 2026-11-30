#!/usr/bin/env python3
"""Generate Shipyard hulls around pressure bodies, payloads and flight decks.

python tools/shipgen/framegen.py
python tools/shipgen/framegen.py --role hauler -n 12 --seed 41 --out ./previews

Count is per role. Each batch contains Lua hulls and a PNG contact sheet.
The layout seed identifies the accepted design, including its equipment.
"""
import argparse
from collections import Counter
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


# Coordinates run from the engine face (0) to the bow (100). Width is set
# independently by each arrangement. Structural plate and overlay geometry
# are kept separate so a marking can never provide a collision surface.
class Hull:
    def __init__(self, scale, role):
        self.role = role
        self.scale = scale
        self.parts = []
        self.engines = []
        self.mounts = []
        self.berths = []

    def plate(self, name, points, paint="primary", **fields):
        part = dict(name=name, poly=geom.dedupe([(x*self.scale, y*self.scale)
                                                 for x,y in points]), **fields)
        if paint:
            part["paint"] = paint
        self.parts.append(part)

    def section(self, name, stations, y=0, **fields):
        # Each station describes one transverse section of this single plate.
        edge = [(x,y-w) for x,w in stations]
        edge.extend((x,y+w) for x,w in reversed(stations))
        self.plate(name, edge, **fields)

    def pair(self, name, points, **fields):
        self.plate(name, points, **fields)
        self.plate(name, geom.mirror(points), **fields)

    def marking(self, name, points, color):
        self.plate(name, points, paint=None, color=color, layer="detail", collide=False)

    def bridge(self, x, y, length, width):
        self.section("bridge coaming", [(x,width*.65),(x+length*.22,width),
                     (x+length*.77,width*.85),(x+length,width*.44)], y,
                     paint="secondary", core=True, breakable=False, role="cockpit")
        self.marking("forward windows", [(x+length*.52,y-width*.76),(x+length*.77,y-width*.68),
                     (x+length*.96,y-width*.34),(x+length*.96,y+width*.34),
                     (x+length*.77,y+width*.68),(x+length*.52,y+width*.76)],
                     [.23,.43,.50])

    def drive(self, x, y, length, width):
        self.section("engine cowl", [(x,width*.75),(x+length*.24,width),
                     (x+length*.8,width),(x+length,width*.52)], y,
                     paint="secondary",role="engine",core=True,breakable=False)
        self.section("exhaust collar", [(x-.8,width*.7),(x+length*.15,width*.79)], y,
                     paint=None,shade=.60,role="engine",layer="detail",collide=False)
        self.engines.append((x,y))


def lifting_body(h, rng):
    # Blended wing roots, a continuous pressure cabin and trailing engine bays.
    tip = rng.uniform(8,45)
    span = rng.uniform(23,40)
    waist = rng.uniform(7,12)
    h.pair("swept lifting surface", [(14,4),(19,15),(tip-5,span-2),(tip+1,span),
           (64,19),(84,7),(76,3)], paint="primary")
    h.section("ventral keel", [(5,6),(17,waist),(58,waist+2),(82,8),(100,1.5)],
              core=True,breakable=False)
    h.pair("wing root fairing", [(11,7),(15,13),(32,15),(72,7),(82,4),(51,6)],
           paint="secondary")
    for sign in [-1,1]:
        h.drive(0,sign*7,22,4.8)
        h.mounts.append((45,sign*12))
    h.bridge(54,0,23,waist*.58)
    h.mounts += [(81,0),(32,0)]


def split_bow(h, rng):
    # Recessed command cabin between two continuous forward weapon chines.
    spread = rng.uniform(10,18)
    mouth = rng.uniform(42,71)
    h.section("armoured citadel", [(4,8),(18,spread+3),(35,spread+1),
              (mouth,spread*.62),(mouth+7,4)],core=True,breakable=False)
    h.pair("forward chine", [(9,spread-3),(16,spread+5),(37,spread+9),
           (83,spread+3),(100,spread-2),(98,spread-5),(mouth,spread-5),(38,4)])
    h.pair("chine armour", [(25,spread+2),(32,spread+6),(74,spread+2),
           (91,spread-1),(54,spread-1)],paint="secondary")
    for sign in [-1,1]:
        h.drive(0,sign*7,22,5)
        h.mounts.extend([(92,sign*spread),(58,sign*spread)])
    h.bridge(mouth-22,0,21,4.5)
    h.mounts += [(26,0),(38,0)]


def freight_body(h, rng):
    # Transverse cargo cells bolted to a continuous keel. An armoured
    # bulkhead at each end protects the hold from bow and engine damage.
    fore = rng.uniform(67,80)
    width = rng.uniform(11,20)
    h.section("load keel", [(4,7),(13,10),(fore,9),(93,7),(99,3)],
              paint="secondary",core=True,breakable=False)
    h.section("aft bulkhead", [(6,8),(12,width+2),(19,width),(21,9)])
    count = rng.randint(2,5)
    pitch = (fore-18)/count
    rounded = rng.choice([True,False])
    for i in range(count):
        x = 18+pitch*i
        bevel = pitch*(.23 if rounded else .09)
        h.section("freight cell", [(x,width*.70),(x+bevel,width),
                  (x+pitch*.80-bevel*.45,width),(x+pitch*.84,width*.75)],cargo=True)
        h.section("retaining band", [(x+pitch*.4,width*.99),(x+pitch*.48,width*.99)],
                  paint="secondary",layer="detail",collide=False)
    h.section("forward bulkhead", [(fore-1,width),(fore+4,width+1),(90,10),(99,5)])
    h.bridge(fore+3,0,14,5)
    if width >= 15 and count <= 3:
        for sign in [-1,1]:
            h.drive(0,sign*6.3,17,4.5)
    else:
        h.drive(0,0,15,7)
    h.mounts += [(93,0),(13,-8),(13,8)]


def hammerhead(h, rng):
    # Wide transverse bow on converging shoulders, with a recessed waist.
    span = rng.uniform(17,29)
    brow = rng.uniform(66,80)
    h.section("machinery hull", [(5,7),(16,14),(29,14),(50,7),(brow+9,9)],
              core=True,breakable=False)
    h.section("transverse bow", [(brow-10,5),(brow,span-3),(brow+7,span),
              (94,span-1),(100,span*.58)],cargo=True)
    h.pair("shoulder armour", [(15,9),(20,15),(35,12),(brow+3,9),
           (brow+6,5),(37,7)],paint="secondary")
    h.drive(0,0,19,7)
    h.bridge(brow+1,0,16,5.5)
    h.mounts += [(91,-span*.68),(91,span*.68),(33,-7),(33,7),(53,0)]


def offset_cabin(h, rng):
    # A full-length payload body and a shorter, integrated command blister.
    side = rng.choice([-1,1])
    start = rng.uniform(25,47)
    width = rng.uniform(9,15)
    h.section("payload casing", [(5,6),(17,width),(73,width),(91,width*.72),(99,4)],
              cargo=True,core=True,breakable=False)
    h.plate("command blister", [(start,side*4),(start+4,side*17),
            (start+15,side*23),(73,side*23),(90,side*14),(91,side*5)])
    h.bridge(56,side*16,18,4.3)
    h.section("dorsal access trunk", [(19,3),(30,4),(76,4),(86,2)],
              -side*3,paint="secondary")
    for x in [32,46,60]:
        h.marking("service hatch", [(x,-side*6),(x+8,-side*6),
                  (x+7,-side*9),(x+1,-side*9)], [.30,.32,.32])
    h.drive(0,0,18,6)
    h.mounts += [(88,0),(74,side*15),(32,0)]


def flight_deck(h, rng):
    # A single broad landing deck with clear centreline, an offset island,
    # and engines beneath the stern. Berth dimensions stay in game units.
    width = rng.uniform(15,23)
    side = rng.choice([-1,1])
    end = rng.uniform(79,94)
    h.section("engineering hull", [(5,6),(14,width*.78),(69,width*.7),(100,3)],
              core=True,breakable=False,paint="secondary")
    h.section("landing deck", [(10,width*.70),(18,width),(end-7,width),
              (end,width*.69)],role="dock")
    for sign in [-1,1]:
        h.section("deck edge", [(19,1),(end-9,1)], sign*(width-2),
                  layer="detail",collide=False,paint="secondary")
        h.drive(0,sign*6,18,4.8)
    h.bridge(end-29,side*(width-5),17,3.4)
    if h.scale >= 2:
        for x in [32,59]:
            h.berths.append(dict(x=x*h.scale,y=0,size=52,maxWidth=32,heading=0))
    h.mounts += [(92,0),(20,side*(width-5)),(end-7,-side*(width-4))]


def forward_drive(h, rng):
    # MACK's useful inversion: engines at the head, freight behind them.
    # The exhaust tracks run outside the payload for its entire length.
    width = rng.uniform(7,13)
    cab = rng.uniform(57,70)
    h.section("load bearing keel", [(1,4),(8,6),(cab,7),(94,5),(100,2)],
              paint="secondary",core=True,breakable=False)
    count = rng.randint(2,4)
    pitch = (cab-5)/count
    for i in range(count):
        x = 3+i*pitch
        h.section("sealed cargo module",[(x,width*.7),(x+2,width),
                  (x+pitch*.73,width),(x+pitch*.81,width*.75)],cargo=True)
    h.pair("drive saddle",[(cab,2),(cab+9,15),(cab+12,width+12),
           (cab+22,width+10),(90,7),(96,3)],paint="secondary")
    for sign in [-1,1]:
        h.drive(cab+3,sign*(width+10),18,4.3)
    h.section("tractor body",[(cab-2,7),(cab+5,12),(88,12),(99,6)])
    h.bridge(81,0,15,5)
    h.mounts += [(94,-6),(94,6),(cab+12,-16),(cab+12,16)]


def twin_hull(h, rng):
    # Two full pressure hulls share a short armoured command section.
    # On the tender the flat tops are two real landing strips.
    sep = rng.uniform(13,20)
    joint = rng.uniform(31,57)
    beam = rng.uniform(7.5,10)
    h.section("command traverse",[(joint-9,sep),(joint+5,sep+1),
              (joint+19,sep*.68),(joint+24,4)],paint="secondary",
              core=True,breakable=False)
    stagger = rng.choice([0, rng.uniform(9,22)]) if h.role!="carrier" else 0
    for sign in [-1,1]:
        y=sign*sep
        bow = 100 - (stagger if sign>0 else 0)
        h.section("port hull" if sign<0 else "starboard hull",
                  [(4,beam*.65),(14,beam),(bow-31,beam),(bow-14,beam*.76),
                   (bow,beam*.21)],y,cargo=True)
        h.drive(0,y,18,beam*.79)
        if h.role=="carrier":
            h.section("landing strip",[(23,beam*.8),(69,beam*.8),(74,beam*.64)],
                      y,role="dock",paint="secondary")
            h.berths.append(dict(x=48*h.scale,y=y*h.scale,size=58,
                                 maxWidth=min(34,beam*h.scale),heading=0))
        else:
            h.section("dorsal plating",[(24,beam*.56),(35,beam*.73),
                      (bow-28,beam*.62),(bow-15,beam*.29)],y,paint="secondary")
        h.mounts.extend([(bow-15,y),(26,y),(bow-34,y)])
    h.bridge(joint-5,0,19,4.5)


def escort(h, rng):
    # A long forward gun housing with the machinery concentrated abaft it.
    sweep = rng.uniform(4,25)
    span = rng.uniform(15,26)
    bow = rng.uniform(6,10)
    h.pair("drive shoulder",[(9,span-5),(11+sweep,span+2),(49,11),
           (65,4),(42,2),(24,span-8)],paint="secondary")
    h.section("forward battery housing",[(14,4),(31,9),(53,bow),
              (89,bow*.75),(100,bow*.38)],core=True,breakable=False)
    for sign in [-1,1]:
        y=span*sign
        h.section("machinery nacelle",[(4,4),(11,6),(19+sweep,5),
                  (28+sweep,2)],y)
        h.drive(0,y,14,4.2)
    h.section("armoured barbette",[(59,bow*.76),(66,bow*.9),(87,bow*.7),
              (94,bow*.46)],paint="secondary")
    h.bridge(30,0,18,4)
    h.mounts += [(91,0),(71,0),(18,-span),(18,span),(47,3)]


def packet(h, rng):
    # Passenger accommodation takes the widest, uninterrupted part of the
    # hull. The propulsion fins run back from this body in one sweep.
    waist = rng.uniform(12,18)
    shoulder = rng.uniform(37,58)
    tip = rng.uniform(0,18)
    h.pair("swept stern",[(tip,waist+6),(tip+7,waist+8),(shoulder+15,waist*.66),
           (69,4),(39,3),(20,waist*.68)],paint="secondary")
    h.section("passenger saloon",[(5,4),(15,waist*.7),(shoulder,waist),
              (74,waist*.72),(96,5),(100,2)],core=True,breakable=False)
    h.section("observation gallery",[(24,2),(38,waist*.52),(63,waist*.54),
              (81,3),(84,1)],paint="secondary")
    for x in range(39,66,5):
        for sign in [-1,1]:
            y=sign*waist*.34
            h.marking("saloon window",[(x,y-1),(x+3,y-1),(x+3,y+1),(x,y+1)],
                      [.49,.68,.70])
    h.drive(0,0,18,5)
    h.bridge(73,0,17,4.5)
    h.mounts += [(87,0),(32,-8),(32,8)]


def flank_deck(h, rng):
    # A tender carries a wide apron beside its long, narrow service hull.
    side=rng.choice([-1,1])
    h.section("service hull",[(2,4),(12,8),(63,9),(90,6),(100,2)],
              core=True,breakable=False)
    end=rng.uniform(71,85)
    outer=rng.uniform(24,31)
    h.plate("landing apron",[(14,side*4),(18,side*(outer-3)),(25,side*outer),
            (end-6,side*outer),(end,side*(outer-5)),(end+6,side*5)])
    for x in [32,58]:
        h.berths.append(dict(x=x*h.scale,y=side*outer*.59*h.scale,
                             heading=0,size=52,maxWidth=30))
    h.section("outer deck rail",[(26,.7),(end-7,.7)],side*(outer-1.5),
              paint="secondary",layer="detail",collide=False)
    h.bridge(64,-side*2,20,4)
    h.drive(0,0,22,5)
    h.mounts += [(89,0),(22,-side*5),(55,-side*5)]


FAMILIES = {
    "fighter": (lifting_body,split_bow,escort,offset_cabin),
    "gunship": (split_bow,hammerhead,lifting_body,escort,twin_hull),
    "hauler": (freight_body,offset_cabin,hammerhead,forward_drive,twin_hull),
    "heavy": (hammerhead,split_bow,lifting_body,escort,twin_hull),
    "yacht": (offset_cabin,lifting_body,packet),
    "carrier": (flight_deck,twin_hull,flank_deck),
}


def build(role, seed):
    rng = random.Random("frame/%s/%s" % (role,seed))
    families = list(FAMILIES[role])
    random.Random("order/%s/%s" % (role,seed//len(families))).shuffle(families)
    family = families[seed % len(families)]
    spec = design.ROLE_SPEC[role]
    brief = design.plan(rng,role)
    h = Hull(rng.uniform(*spec["L"])/100,role)
    family(h,rng)
    slots = [dict(family="engine",x=x*h.scale,y=y*h.scale) for x,y in h.engines]
    # The cabin and fitted weapons occupy actual geometry in each plan.
    slots.append(dict(family="reactor"))
    for kind, count in [("hardpoint",brief["n_hard"]),("bay",brief["n_bay"])]:
        for _ in range(min(count,len(h.mounts))):
            x,y = h.mounts.pop(0)
            slots.append(dict(family=kind,x=x*h.scale,y=y*h.scale))
    slots.extend(dict(family="utility") for _ in range(brief["n_util"]))
    return dict(role=role,seed=seed,plan=brief,name=generate.ship_name(rng),
                parts=h.parts,slots=slots,berths=h.berths,sym=False,
                asym=family.__name__.replace("_"," "),L_range=spec["L"],aspect=(.20,.83))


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
        render.draw_ship(draw, ship, hull, ox, oy, scale)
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
    parser.add_argument("--seed",type=int,help="first candidate seed (default continues previous batches)")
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
    batch = Path(tempfile.mkdtemp(prefix=datetime.now().strftime("batch_%Y%m%d_%H%M%S_"),dir=root))
    kept = []
    for role in design.ROLE_SPEC if args.role=="all" else [args.role]:
        prefix = "frame"+role
        seed = args.seed if args.seed is not None else shipgen.next_seed(found,prefix)
        count = 0
        seen_layouts = Counter()
        for attempt in range(100*args.count):
            while "gen_%s_%d" % (prefix,seed) in found:
                seed += 1
            sid = "gen_%s_%d" % (prefix,seed)
            candidate = seed
            seed += 1
            ship = build(role,candidate)
            # Sample across the role before repeating a successful layout.
            # Relax late in the search if a stock or earlier hull rules one out.
            if attempt < 60*args.count and seen_layouts[ship["asym"]] > min(
                    seen_layouts[f.__name__.replace("_"," ")] for f in FAMILIES[role]):
                continue
            shipgen.recentre(ship)
            generate.add_lights(ship)
            problems,metrics = validate.check(ship,silhouettes)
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
            hull["description"] = "%s frame, %s." % (ship["asym"].capitalize(),shipgen.describe(ship))
            (batch/(sid+".lua")).write_text(shipgen.hull_source(hull,ship,metrics),encoding="utf-8")
            kept.append((ship,metrics,hull))
            silhouettes.append((sid,metrics["sig"]))
            seen_layouts[ship["asym"]] += 1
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
