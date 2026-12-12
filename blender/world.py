"""blender -b -P blender/world.py  ->  models/world.glb (everything but the characters).
Positions are pixels on ref/chapter1.png."""
import json
import math
import random
import sys
from contextlib import contextmanager
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, str(Path(__file__).parent))
from lib import ROOT, Builder, export, ground, height, material, on_plane, pixel, shade  # noqa: E402
from room import room  # noqa: E402

random.seed(11)
b = Builder()
rnd = random.uniform
fading, roofing, indoors = {}, {}, {}     # parts of the house house.gd treats differently


@contextmanager
def into(parts):
    """Send what b builds to another set of meshes."""
    before, b.parts = b.parts, parts
    yield
    b.parts = before

trees = []      # every tree is its own object, so it can be chopped down
solids = []     # footprints you cannot walk through, as [x, z, x, z, radius] in Godot


def solid(a, c=None, radius=0.1):
    p, q = b.frame @ Vector(a), b.frame @ Vector(a if c is None else c)
    solids.append([round(v, 3) for v in (p.x, -p.y, q.x, -q.y, radius * b.frame.to_scale().x)])


CUT = 0.7       # metres up the trunk where it is cut; the stump stays below
PALE = (232, 200, 150)


def plant(stump, trunk, crown, foot, kind, tall, radius):
    """Makes one tree's meshes, with their origin at its foot (the trunk and crown at the cut).
    trees.json says where each stands."""
    before, index = b.parts, len(trees)
    hinge = foot + Vector((0, 0, CUT))
    for group, name, origin in ((stump, "stump", foot), (trunk, "trunk", hinge), (crown, "crown", hinge)):
        b.parts = group
        for obj in b.finish(f"Tree_{index}_{name}_"):
            obj.data.transform(Matrix.Translation(-origin))
            obj.location = origin
    b.parts = before
    trees.append({"kind": kind, "x": round(foot.x, 3), "z": round(-foot.y, 3), "tall": round(tall, 2),
                  "radius": round(radius, 3)})


DIRT = [(1000, 452), (1085, 478), (1170, 520), (1105, 600), (1050, 700), (975, 790), (900, 835),
        (790, 805), (725, 720), (750, 620), (800, 540), (700, 470), (600, 430), (590, 385),
        (690, 340), (800, 325), (850, 390), (905, 435)]


def dirt_amount(px, py):
    """1 on the trodden path, 0 on grass, soft and ragged between."""
    inside, near = False, 1e9
    for (ax, ay), (bx, by) in zip(DIRT, DIRT[1:] + DIRT[:1]):
        if (ay > py) != (by > py) and px < (bx - ax) * (py - ay) / (by - ay) + ax:
            inside = not inside
        t = max(0, min(1, ((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
        near = min(near, math.hypot(px - ax - t * (bx - ax), py - ay - t * (by - ay)))
    signed = near if inside else -near
    ragged = noise.noise(Vector((px / 45, py / 30, 0))) * 55 + noise.noise(Vector((px / 12, py / 9, 3))) * 22
    return max(0.0, min(1.0, (signed + ragged) / 40 + 0.5))


def mix(a, c, t):
    return [x + (y - x) * t for x, y in zip(a, c)]


# --- ground ------------------------------------------------------------------
def terrain():
    x0, x1, y0, y1, step = -30.0, 30.0, -22.0, 34.0, 0.13
    nx, ny = int((x1 - x0) / step), int((y1 - y0) / step)
    verts, colours = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            p = Vector((x0 + i * step, y0 + j * step, 0))
            broad = noise.noise(p * 0.55)
            fine = noise.noise(p * 2.6)
            grass = mix((72, 80, 68), (102, 104, 74), max(0, min(1, broad * 1.6 + fine + 0.35)))
            earth = mix((94, 79, 78), (116, 96, 88), max(0, min(1, fine * 1.8 + 0.4)))
            colour = mix(grass, earth, dirt_amount(*pixel(p)))
            verts.append((p.x, p.y, noise.noise(p * 1.4) * 0.03 - 0.03))
            colours.append(shade(colour, 0.16))
    mesh = bpy.data.meshes.new("ground")
    faces = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i)
             for j in range(ny) for i in range(nx)]
    mesh.from_pydata(verts, [], faces)
    attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    attr.data.foreach_set("color", [c for rgb in colours for c in [(v / 255) ** 2.2 for v in rgb] + [1]])
    mesh.materials.append(material("ground"))
    bpy.context.collection.objects.link(bpy.data.objects.new("ground", mesh))


# --- plants ------------------------------------------------------------------
def tuft(at, size, colour):
    turn = rnd(0, math.pi)
    for k in range(2):
        a = turn + k * math.pi / 2
        b.card("grass", at + Vector((0, 0, size * 0.42)),
               (math.cos(a) * size, math.sin(a) * size, 0), (0, 0, size), colour)


def bush(px, py, radius_px, leaves=(110, 122, 76), dense=1.0):
    foot = ground(px, py)
    r = abs(on_plane(px + radius_px, py, foot.y).x - foot.x)
    for _ in range(int((170 if py < 720 else 110) * r * r * dense) + 25):
        d = Vector((rnd(-1, 1), rnd(-1, 1), rnd(0, 1)))
        if d.length > 1:
            continue
        at = foot + Vector((d.x * r, d.y * r * 0.8, d.z * r * 0.85 + 0.05))
        tone = mix((52, 66, 70), leaves, d.z) if random.random() > 0.18 * d.z + 0.03 else (146, 150, 92)
        leaf(at, rnd(0.24, 0.42) if py < 720 else rnd(0.3, 0.52), tone)


def leaf(at, size, colour):
    n = Vector((rnd(-0.7, 0.7), rnd(-1.0, 0.1), rnd(0.2, 1.0))).normalized()
    right = n.orthogonal().normalized()
    b.card("leaf", at, right * size, n.cross(right) * size, shade(colour, 0.15))


def vegetation():
    placed = 0
    while placed < 5200:
        px, py = rnd(-60, 1730), rnd(215, 1000)
        dirt = dirt_amount(px, py)
        if random.random() < dirt * 0.985:
            continue
        clump = noise.noise(Vector((px / 90, py / 60, 7)))
        size = rnd(0.12, 0.22) + max(0, clump) * 0.35
        tuft(ground(px, py), size, shade(mix((66, 80, 66), (118, 116, 74), random.random() ** 2), 0.1))
        placed += 1
        if random.random() < 0.018:  # little pale flowers
            c = ground(px + rnd(-9, 9), py + rnd(-6, 6))
            for _ in range(7):
                b.box("paint", (0.035, 0.035, 0.035), c + Vector((rnd(-.15, .15), rnd(-.12, .12), rnd(.07, .17))),
                      shade((150, 148, 168), 0.1))
    for px, py, r in [(105, 880, 150), (40, 770, 100), (230, 925, 110), (330, 950, 80), (20, 330, 80),
                      (60, 305, 60), (320, 430, 55), (340, 492, 30), (535, 492, 28), (300, 395, 50),
                      (560, 780, 55), (505, 800, 40), (655, 568, 40), (1020, 705, 45), (840, 355, 50),
                      (815, 385, 35), (1560, 440, 75), (1610, 400, 60), (1640, 520, 55), (1650, 900, 80),
                      (1600, 935, 90), (1200, 905, 55), (1075, 935, 70), (830, 925, 60), (700, 262, 40),
                      (560, 280, 55), (240, 300, 70), (150, 335, 45), (1480, 360, 60), (860, 230, 45),
                      (1250, 780, 35), (400, 770, 40)]:
        bush(px, py, r)
    bush(880, 215, 40, (150, 130, 60))
    for _ in range(260):  # fallen autumn leaves under the tree
        p = ground(rnd(300, 640), rnd(430, 540))
        b.box("paint", (0.09, 0.07, 0.012), p + Vector((0, 0, 0.02)), shade((168, 98, 52), 0.25), yaw=rnd(0, 3))
    for _ in range(420):  # pebbles
        s = rnd(0.05, 0.16)
        b.rock(ground(rnd(0, 1670), rnd(300, 940)), (s, s, s * 0.6), shade((140, 134, 142), 0.2))
    for px, py, s in [(95, 385, 1.0), (140, 400, 0.7), (60, 600, 0.9), (30, 640, 0.7), (120, 470, 0.55),
                      (170, 455, 0.45), (90, 500, 0.6), (425, 885, 0.9), (330, 850, 0.7), (745, 830, 0.55),
                      (700, 700, 0.35), (1605, 878, 0.7), (975, 885, 0.5), (1030, 905, 0.55),
                      (1455, 465, 0.5), (1495, 470, 0.4), (730, 255, 0.6), (595, 700, 0.3), (640, 695, 0.35)]:
        b.rock(ground(px, py) + Vector((0, 0, s * 0.18)), (s, s * 0.8, s * 0.55), (165, 168, 182))
        if s >= 0.45:
            solid(ground(px, py), radius=s * 0.35)
    for ax, ay, bx, by in [(0, 600, 200, 480), (380, 720, 600, 690), (600, 700, 720, 770),
                           (730, 800, 990, 870), (1140, 910, 1320, 840)]:
        for i in range(28):  # low rubble wall
            t = random.random()
            b.rock(ground(ax + (bx - ax) * t + rnd(-14, 14), ay + (by - ay) * t + rnd(-8, 8)) + Vector((0, 0, 0.05)),
                   (rnd(.18, .38), rnd(.18, .32), rnd(.12, .22)), shade((142, 144, 158), 0.15))


PINE = [(0, 0.36), (0.4, 0.2), (1.6, 0.15), (5.65, 0.02)]     # height, radius of the trunk


def pine_radius(z):
    for (z0, r0), (z1, r1) in zip(PINE, PINE[1:]):
        if z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return PINE[-1][1]


def pine(foot, tall, detail=1.0):
    green = random.choice([(196, 224, 232), (214, 240, 222), (180, 206, 232)])
    stump, trunk, crown = {}, {}, {}
    scale = tall / 6.2
    cut = CUT / scale
    below = [z for z, _ in PINE if z < cut] + [cut]
    above = [cut] + [z for z, _ in PINE if z > cut]
    with b.at(foot, rnd(0, 6.3), scale):
        with into(stump):
            b.tube("bark", [(0, 0, z) for z in below], [pine_radius(z) for z in below], sides=7,
                   caps=(False, True), cap_colour=PALE)
            if detail >= 1:
                for i in range(6):
                    a = i * math.tau / 6
                    b.tube("bark", [(0, 0, 0.35), (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.08),
                                    (math.cos(a) * 0.7, math.sin(a) * 0.7, 0)], [0.13, 0.08, 0.02], sides=5)
        with into(trunk), b.at((0, 0, cut)):
            b.tube("bark", [(0, 0, z - cut) for z in above], [pine_radius(z) for z in above], sides=7,
                   caps=(True, False), cap_colour=PALE)
        with into(crown), b.at((0, 0, cut)):
            tiers = int(15 * detail)
            for tier in range(tiers):
                t = tier / (tiers - 1)
                length, branches = 1.3 * (1 - t) + 0.28, int((9 if t < 0.7 else 6) * detail)
                for i in range(branches):
                    a = (i + random.random() * 0.6) * math.tau / branches + tier * 0.7
                    out = Vector((math.cos(a), math.sin(a), 0))
                    side = Vector((-out.y, out.x, 0)) * length * 0.45 / detail
                    root = Vector((0, 0, 1.55 - cut + t * 4.1 + rnd(-0.1, 0.1)))
                    tip = root + out * length * rnd(0.85, 1.12) + Vector((0, 0, -length * 0.4))
                    b.add("needles", [root - side, tip - side, tip + side, root + side], [(0, 1, 2, 3)],
                          [[(1, 0), (0, 0), (0, 1), (1, 1)]], shade(green, 0.1))
    plant(stump, trunk, crown, foot, "pine", tall, 0.36 * scale)


def forest():
    for px, py, top in [(105, 338, -5), (12, 292, 45), (300, 228, 25), (692, 238, 10), (790, 178, 15),
                        (990, 196, 8), (1165, 242, 18), (1372, 232, -5), (1562, 358, -10), (1648, 260, 40)]:
        foot = ground(px, py)
        pine(foot, height(foot, top))
    for row, (lo, hi) in enumerate([(150, 205), (100, 150), (62, 100), (30, 62)]):
        x = -260
        while x < 1950:
            py = rnd(lo - 14, hi + 8)
            foot = ground(x, py)
            pine(foot, height(foot, py - rnd(60, 200)), 0.7)
            x += rnd(30, 110) + row * 4


def surroundings():
    """Woods all around the painted view, so there is somewhere to walk to."""
    def painted(point):
        px, py = pixel(point)
        return -60 < px < 1730 and 30 < py < 1000

    def anywhere():
        while True:
            p = Vector((rnd(-29, 29), rnd(-21, 33), 0))
            if not painted(p):
                return p

    for _ in range(9000):
        tuft(anywhere(), rnd(0.12, 0.35), shade((84, 94, 70), 0.2))
    for _ in range(110):
        bush(*pixel(anywhere()), rnd(30, 70), dense=0.5)
    for _ in range(140):
        s = rnd(0.1, 0.35)
        b.rock(anywhere(), (s, s, s * 0.6), shade((142, 144, 158), 0.15))
    placed = 0
    while placed < 340:
        foot, tall = anywhere(), rnd(3.5, 6.0)
        px, py = pixel(foot + Vector((0, 0, tall)))
        # must not poke up into the painted view from outside it
        if foot.y > 15 or not -80 < pixel(foot)[0] < 1750 or py > 970:
            pine(foot, tall, 0.65)
            placed += 1


# --- the old fruit tree ------------------------------------------------------
def fruit_tree():
    foot = ground(440, 468)
    y = foot.y
    stump, trunk_parts, crown = {}, {}, {}

    def p(px, py, dy=0.0):
        return on_plane(px, py, y + dy)

    wood = (200, 175, 170)
    cut = foot + Vector((0, 0, CUT))
    trunk = [cut, p(436, 430), p(428, 375), p(425, 320), p(430, 270)]
    with into(stump):
        b.tube("bark", [foot - Vector((0, 0, 0.1)), cut], [0.62, 0.58], wood, 11, 0.12, caps=(False, True),
               cap_colour=PALE)
        for px, py in [(365, 482), (392, 495), (455, 498), (505, 488), (535, 476), (380, 450), (500, 452)]:
            tip = ground(px, py)
            b.tube("bark", [foot + Vector((0, 0, 0.55)), foot.lerp(tip, 0.45) + Vector((0, 0, 0.18)), tip],
                   [0.34, 0.2, 0.05], wood, 7, 0.15)
    with into(trunk_parts):
        b.tube("bark", trunk, [0.58, 0.43, 0.36, 0.34, 0.27], wood, 11, 0.12, caps=(True, False), cap_colour=PALE)
        for offset in (-0.2, 0.2):  # twisted ridges up the trunk
            b.tube("bark", [t + Vector((offset * math.cos(i * 1.3), -0.22 + offset * math.sin(i), 0))
                            for i, t in enumerate(trunk)], [0.26, 0.19, 0.15, 0.13, 0.08], shade(wood), 6, 0.2)

    clumps = [(385, 55, 105), (275, 105, 100), (190, 165, 68), (485, 80, 108), (585, 140, 88),
              (625, 200, 55), (360, 150, 118), (470, 190, 95), (255, 215, 68), (300, 38, 75),
              (430, 12, 80), (545, 65, 68), (205, 95, 60), (560, 215, 55), (320, 225, 60)]
    for px, py, _ in clumps:
        end = p(px, py, rnd(-0.5, 0.6))
        start = trunk[3] if px < 430 else trunk[4]
        with into(crown):
            b.tube("bark", [start, start.lerp(end, 0.5) + Vector((0, 0, 0.25)), end], [0.2, 0.1, 0.03], wood, 6, 0.1)
    wrap = into(crown)
    wrap.__enter__()
    for px, py, r in clumps:
        radius = abs(p(px + r, py).x - p(px, py).x)
        depth = rnd(-0.55, 0.55)
        centre = p(px, py, depth)
        for _ in range(int(r * r / 24)):
            d = Vector((rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)))
            if d.length > 1:
                continue
            light = d.z * 0.75 - d.y * 0.35 - d.x * 0.15 + (180 - py) / 330 + rnd(-0.2, 0.2)
            if light > 0.75:
                colour = random.choice([(210, 146, 66), (194, 164, 74), (182, 124, 58)])
            elif light > 0.25:
                colour = random.choice([(136, 132, 68), (156, 128, 64), (112, 122, 70)])
            else:
                colour = random.choice([(58, 78, 68), (72, 92, 66), (48, 64, 70)])
            leaf(centre + d * radius, rnd(0.27, 0.4), colour)
            if random.random() < 0.025:
                b.rock(centre + d * radius * 1.05, (0.11, 0.11, 0.12), (210, 92, 42), "paint")
    wrap.__exit__(None, None, None)
    plant(stump, trunk_parts, crown, foot, "oak", 5.0, 0.62)


# --- man-made ----------------------------------------------------------------
STONE = (190, 192, 205)
TIMBER = (188, 178, 184)
DARK = (140, 126, 146)


def post(px, py, top, thick=0.34):
    foot = ground(px, py)
    h = height(foot, top)
    solid(foot, radius=thick / 2 + 0.02)
    with b.at(foot, rnd(-0.25, 0.25), 1.0, rnd(-0.03, 0.03), rnd(-0.05, 0.05)):
        b.box("post", (thick, thick, h), (0, 0, h / 2), (176, 168, 170), 0.025)
        b.box("post", (thick * 0.8, thick * 0.8, 0.07), (0, 0, h + 0.02), (214, 204, 210), 0.02)
        for z in (h * 0.45, h * 0.75):
            b.box("paint", (0.07, 0.04, 0.07), (0, -thick / 2 - 0.01, z), (66, 62, 84))
    for _ in range(5):
        tuft(foot + Vector((rnd(-.3, .3), rnd(-.3, .15), 0)), rnd(0.2, 0.34), shade((106, 120, 82)))
    return foot, h


def rail(a, c, level, thick=0.17, part=(0.0, 1.0), droop=0.0):
    (pa, ha), (pc, hc) = a, c
    start = pa + Vector((0, 0, ha * level))
    end = pc + Vector((0, 0, hc * level - droop))
    p0, p1 = start.lerp(end, part[0]), start.lerp(end, part[1])
    along = p1 - p0
    solid(p0, p1, 0.06)
    b.box("wood", (along.length, 0.1, thick), (p0 + p1) / 2, shade(TIMBER, 0.1), 0.02,
          yaw=math.atan2(along.y, along.x), roll=-math.asin(along.z / along.length))


def fences():
    left = [post(*p) for p in [(38, 545, 430), (149, 608, 483), (240, 645, 539), (364, 695, 573),
                               (519, 742, 611), (729, 797, 661)]]
    for i, (a, c) in enumerate(zip(left, left[1:])):
        if i == 4:
            rail(a, c, 0.45, part=(0.35, 1.0))
            continue
        rail(a, c, 0.68, part=(0.0, 0.55) if i == 0 else (0.0, 1.0), droop=0.08 if i == 0 else 0)
        rail(a, c, 0.36)
        for t in (0.35, 0.65) if i in (2, 3) else ():
            q = a[0].lerp(c[0], t)
            b.box("post", (0.13, 0.12, a[1] * 0.6), q + Vector((0, 0, a[1] * 0.45)), TIMBER)
    gate = [post(*p) for p in [(992, 862, 747), (1141, 900, 770)]]
    rail(gate[0], gate[1], 0.7)
    rail(gate[0], gate[1], 0.38)
    for t in (0.36, 0.68):
        q = gate[0][0].lerp(gate[1][0], t)
        b.box("post", (0.16, 0.14, gate[0][1] * 0.78), q + Vector((0, 0, gate[0][1] * 0.42)), TIMBER)
    far = [post(*p) for p in [(1313, 900, 810), (1530, 910, 772), (1632, 797, 676), (1668, 690, 590)]]
    rail(far[0], far[1], 0.55, part=(0.0, 0.2))
    rail(far[1], far[2], 0.62)
    rail(far[1], far[2], 0.3)
    rail(far[2], far[3], 0.6)
    post(1254, 612, 547, 0.28)
    post(1293, 758, 634)
    post(1415, 808, 761, 0.32)


def well():
    foot = ground(1478, 718)
    with b.at(foot, math.radians(33), height(foot, 540) / 3.0):
        solid((0, 0, 0), radius=1.0)
        for row in range(4):
            for i in range(11):
                a = (i + 0.5 * (row % 2)) * math.tau / 11
                with b.at((0.8 * math.cos(a), 0.8 * math.sin(a), row * 0.27 + 0.13), a):
                    b.box("stone", (0.32, 0.46, 0.255), (0, 0, 0), shade((205, 210, 228), 0.08), 0.02)
        b.tube("paint", [(0, 0, 0.7), (0, 0, 0.72)], [0.66, 0.66], (20, 22, 40), 14)
        for side in (-1, 1):
            b.box("post", (0.2, 0.2, 2.3), (side * 0.8, 0, 1.15), TIMBER)
            b.box("post", (0.1, 0.1, 0.55), (side * 0.62, 0, 1.92), TIMBER, roll=side * math.radians(-45))
            for tilt in (-1, 1):  # gable timbers
                b.box("wood", (0.09, 0.95, 0.09), (side * 1.0, tilt * 0.35, 2.62), TIMBER,
                      pitch=-tilt * math.radians(38))
        b.tube("post", [(-0.87, 0, 1.65), (0.87, 0, 1.65)], [0.1, 0.1], (170, 140, 120))
        b.tube("post", [(0, 0, 1.6), (0, 0, 1.05)], [0.025, 0.025], (190, 160, 130), 5)
        b.tube("wood", [(0, 0, 0.82), (0, 0, 1.12)], [0.18, 0.22], (175, 140, 125))
        gable_roof((0, 0, 3.0), 2.4, 0.95, math.radians(38), 4, (140, 138, 158), odd=((150, 140, 150), (112, 112, 134)))
        for _ in range(26):
            a, r = rnd(0, 6.3), rnd(1.0, 1.25)
            b.rock((r * math.cos(a), r * math.sin(a), 0.05), (0.2, 0.18, 0.13), STONE)
    with b.at(ground(1570, 738), 0.3):  # bucket
        solid((0, 0, 0), radius=0.24)
        b.tube("wood", [(0, 0, 0), (0, 0, 0.25), (0, 0, 0.5)], [0.2, 0.25, 0.22], (185, 145, 115), 12)
        for z in (0.1, 0.4):
            b.tube("paint", [(0, 0, z), (0, 0, z + 0.04)], [0.255, 0.255], (60, 56, 76), 12)


def shingles(ridge_a, width, slope_len, pitch, rows, colour, holes=(), side=-1, odd=((196, 160, 148), (128, 122, 140))):
    """One roof slope: boards hanging from a ridge that starts at ridge_a and runs +X."""
    ax, ay, az = ridge_a
    step = slope_len / rows
    for row in range(rows):
        along = step * (row + 0.5)
        x = rnd(-0.08, 0)
        while x < width - 0.05:
            w = min(rnd(0.16, 0.3), width - x)
            hole = any((x + w / 2 - hx) ** 2 / rx ** 2 + (along - hz) ** 2 / rz ** 2 < rnd(0.6, 1.5) for hx, hz, rx, rz in holes)
            if not hole:
                tone = shade(random.choice([colour] * 6 + list(odd)), 0.18)
                long = step * rnd(1.35, 1.85)
                at = (ax + x + w / 2, ay + side * along * math.cos(pitch),
                      az - along * math.sin(pitch) + (rows - row) * 0.006 + rnd(-0.02, 0.055))
                with b.at(at, rnd(-0.05, 0.05), 1.0, -side * (pitch - 0.05)):
                    b.box("shingle", (w - 0.025, long, 0.07), (0, 0, 0), tone, 0.018)
                    b.box("paint", (w - 0.05, 0.035, 0.03), (0, side * (long / 2 - 0.01), 0.035),
                          shade((118, 106, 124), 0.18), 0.008)
            x += w
    if holes:  # bare rafters showing through the gaps
        x = 0.15
        while x < width:
            mid = slope_len / 2
            b.box("post", (0.09, slope_len, 0.09),
                  (ax + x, ay + side * mid * math.cos(pitch), az - mid * math.sin(pitch) - 0.1),
                  (214, 176, 158), pitch=-side * pitch, yaw=rnd(-0.1, 0.1))
            x += 0.55
        for k in (2, 5):
            if k < rows:
                along = k * step
                for hx, hz, rx, rz in holes:
                    if abs(along - hz) < rz:
                        b.box("wood", (rx * 2, 0.08, 0.07), (ax + hx, ay + side * along * math.cos(pitch), az - along * math.sin(pitch) - 0.05),
                              (196, 164, 150), roll=rnd(-0.06, 0.06))
        for hx, hz, rx, rz in holes:  # snapped boards lying across the gaps
            for _ in range(5):
                along = hz + rnd(-rz, rz)
                b.box("shingle", (rnd(0.12, 0.22), rnd(0.35, 0.65), 0.05),
                      (ax + hx + rnd(-rx, rx), ay + side * along * math.cos(pitch), az - along * math.sin(pitch)),
                      shade(colour, 0.2), 0.02, pitch=-side * pitch, yaw=rnd(-1.2, 1.2))


def gable_roof(centre, width, slope_len, pitch, rows, colour, holes=(), **style):
    cx, cy, cz = centre
    for side in (-1, 1):
        shingles((cx - width / 2, cy, cz), width, slope_len, pitch, rows, colour,
                 holes if side == -1 else (), side, **style)
    b.box("wood", (width + 0.1, 0.16, 0.12), (cx, cy, cz + 0.06), TIMBER)


def window(x, z, w=0.74, h=0.8):
    """A window on a wall facing -Y at y=0."""
    for dx in (-w / 2 - 0.2, w / 2 + 0.2):
        b.box("wood", (0.19, 0.06, h), (x + dx, -0.09, z + rnd(-0.03, 0.03)), shade((214, 190, 188), 0.1), roll=rnd(-0.04, 0.04))
    b.box("paint", (w, 0.06, h), (x, -0.05, z), (30, 36, 66), 0)
    for dx in (-w / 2, w / 2):
        b.box("paint", (0.09, 0.14, h + 0.16), (x + dx, -0.09, z), (124, 112, 132))
    for dz in (-h / 2, h / 2):
        b.box("paint", (w + 0.22, 0.18, 0.09), (x, -0.1, z + dz), (134, 122, 142))
    b.box("paint", (0.05, 0.08, h), (x, -0.1, z), (86, 78, 94))
    b.box("paint", (w, 0.08, 0.05), (x, -0.1, z), (110, 100, 114))


def plank_wall(width, base, tall, gable=0.0, door=None):
    """Horizontal logs on a wall facing -Y at y=0, from x=0. door: (from x, to x, top)."""
    z, step = base, 0.22
    while z < base + tall + gable - 0.05:
        over = max(0.0, z + step / 2 - base - tall)
        inset = width / 2 * over / gable if gable else 0.0
        deep, colour, seam = 0.14 + rnd(-0.02, 0.02), shade(TIMBER, 0.14), shade((104, 100, 128), 0.12)
        spans = [(inset, width - inset)]
        if door and z < door[2]:
            spans = [(inset, door[0]), (door[1], width - inset)]
        for a, c in spans:
            b.box("wood", (c - a, deep, step - 0.025), ((a + c) / 2, 0.02, z + step / 2), colour, 0.014)
            b.box("paint", (c - a - 0.05, 0.02, 0.022), ((a + c) / 2, -0.065, z + step - 0.04), seam, 0.008)
        z += step
    backing = [(0, width, base, base + tall)]
    if door:
        backing = [(0, door[0], base, base + tall), (door[1], width, base, base + tall), (door[0], door[1], door[2], base + tall)]
    for a, c, low, high in backing:
        b.box("paint", (c - a, 0.05, high - low), ((a + c) / 2, 0.1, (low + high) / 2), (30, 28, 46), 0)


def foundation(width, tall=0.42):
    for row in range(2):
        x = -0.05 - row * 0.12
        while x < width:
            w = rnd(0.28, 0.5)
            b.box("stone", (w - 0.03, rnd(0.26, 0.34), tall / 2 - 0.02),
                  (x + w / 2, -0.04, tall / 4 + row * tall / 2), shade(STONE, 0.12), 0.03)
            x += w


def chimney(x, y, base, top, size=0.55):
    z = base
    while z < top:
        for k in range(4):
            a = k * math.pi / 2
            for s in (-0.25, 0.25):
                with b.at((x, y, z + 0.09), a):
                    b.box("stone", (size / 2 - 0.02, 0.14, 0.165), (s * size, -size / 2 + 0.07, 0),
                          shade((225, 222, 240), 0.12), 0.015)
        z += 0.18
    b.box("stone", (size + 0.14, size + 0.14, 0.12), (x, y, z + 0.04), STONE)
    b.box("paint", (size - 0.18, size - 0.18, 0.04), (x, y, z + 0.11), (20, 20, 32))


def mark(name, at, yaw=0.0):
    point = bpy.data.objects.new(name, None)
    point.location = at
    point.rotation_euler.z = yaw
    bpy.context.collection.objects.link(point)


def door(hinge, tall, yaw):
    """Its own object, pivoting on the hinge, so main.gd can swing it open."""
    planks = Builder()
    for i in range(4):
        planks.box("post", (0.18, 0.06, tall), (0.09 + i * 0.19, 0, tall / 2 + 0.01), shade((205, 170, 160), 0.1))
    planks.box("post", (0.07, 0.07, 0.07), (0.62, -0.05, 0.9), (96, 82, 90))
    leaf, = planks.finish("Door")
    leaf.name = "Door"
    leaf.location = b.frame @ hinge
    leaf.rotation_euler.z = yaw


def house():
    front_right = ground(1330, 500)
    yaw = math.radians(-35)
    W, D, base, H = 5.3, 3.4, 0.42, 2.0
    rise = H - 1.65
    along = Vector((math.cos(yaw), math.sin(yaw), 0))
    origin = front_right - along * W
    pitch = math.radians(31)
    half = D / 2 + 0.45
    slope = half / math.cos(pitch)
    eave = base + H
    ridge = eave + (D / 2) * math.tan(pitch)

    with b.at(origin, yaw):
        # the back and the left end always stand
        foundation(W)
        with b.at((W, D, 0), math.pi):
            foundation(W)
            plank_wall(W, base, H)
        gable_ends = [((W, 0, 0), math.pi / 2, fading), ((0, D, 0), -math.pi / 2, b.parts)]
        for at, turn, parts in gable_ends:
            with b.at(at, turn):
                foundation(D)
                with into(parts):
                    plank_wall(D, base, H, ridge - eave - 0.1)
                    window(D / 2, base + 0.85)
                    for x in (0.05, D - 0.05):
                        b.box("post", (0.2, 0.2, H), (x, -0.06, base + H / 2), (170, 150, 165))
                    for s in (-1, 1):
                        b.box("wood", (D / 2 / math.cos(pitch), 0.1, 0.14),
                              (D / 2 + s * D / 4, -0.07, (eave + ridge) / 2 - 0.04), TIMBER, roll=s * pitch)
                    b.box("wood", (D, 0.12, 0.13), (D / 2, -0.07, eave), TIMBER)

        # the front and the roof turn see-through while he is under them
        with into(fading):
            plank_wall(W, base, H, door=(1.74, 2.57, base + 1.5 + rise))
            for x in (0.1, 2.7, W - 0.1):
                b.box("post", (0.2, 0.18, H), (x, -0.08, base + H / 2), (170, 150, 165))
            b.box("wood", (W, 0.16, 0.14), (W / 2, -0.08, eave), TIMBER)
            window(0.95, base + 1.05)
            window(3.9, base + 0.9, 0.85, 0.8)
            for x in (1.68, 2.62):
                b.box("post", (0.13, 0.14, 1.66 + rise), (x, -0.12, base + 0.8 + rise / 2), (190, 165, 175))
        door(Vector((1.76, -0.04, base)), 1.42 + rise, yaw)
        for a, c in [((0, D), (W, D)), ((0, 0), (0, D)), ((W, 0), (W, D)), ((0, 0.03), (1.58, 0.03)), ((2.72, 0.03), (W, 0.03))]:
            solid((*a, 0), (*c, 0), 0.19)        # thick, or his leading foot goes in
        for x in (1.68, 2.62):                               # door frame
            solid((x, -0.12, 0), radius=0.07)
        for a, c in [((-0.1, 0), (-0.1, -0.97)), ((-0.1, -0.97), (1.45, -0.97)),   # porch edge, open at the steps
                     ((2.85, -0.97), (3.2, -0.97)), ((3.2, -0.97), (3.2, 0))]:
            solid((*a, 0), (*c, 0), 0.03)
        for x in (0.05, 1.55, 3.1):                          # porch posts
            solid((x, -0.8, 0), radius=0.07)
        solid((0.35, -0.51, 0), (1.35, -0.51, 0), 0.22)      # firewood
        solid((4.6, -0.32, 0), (5.3, -0.32, 0), 0.12)        # wagon wheel

        with into(indoors):
            room(b, W, D, base - 0.02, solid)

        with into(roofing):
            # main roof, broken on the right
            for side, holes in [(-1, [(3.75, 1.05, 1.0, 0.65), (4.8, 1.55, 0.45, 0.4), (0.8, 0.55, 0.65, 0.32), (2.85, 0.4, 0.35, 0.25)]), (1, [])]:
                shingles((-0.4, D / 2, ridge + 0.12), W + 0.62, slope, pitch, 8, (172, 160, 172), holes, side)
            b.box("wood", (W + 0.7, 0.2, 0.16), (W / 2 - 0.08, D / 2, ridge + 0.2), TIMBER)
            chimney(4.15, D / 2 + 0.1, ridge - 0.4, ridge + 0.85)
            chimney(1.75, D / 2 + 0.45, ridge - 0.5, ridge + 0.25, 0.46)

        # porch: floor, posts, lean-to roof and the little gable over the door
        for i in range(5):
            b.box("wood", (3.15, 0.17, 0.08), (1.55, -0.12 - i * 0.17, base - 0.06), shade(TIMBER, 0.15))
        with b.at((0, -0.86, 0)):
            foundation(3.1, 0.34)
        with into(fading):
            for x in (0.05, 1.55, 3.1):
                b.box("post", (0.14, 0.14, 1.66 + rise), (x, -0.8, base + 0.82 + rise / 2), (190, 170, 182))
            b.box("wood", (3.3, 0.12, 0.12), (1.58, -0.8, base + 1.66 + rise), TIMBER)
        with into(roofing):
            shingles((-0.3, 0.1, eave + 0.3), 3.55, 0.98, math.radians(13), 3, (186, 168, 180),
                     [(0.7, 0.6, 0.3, 0.2)])
            with b.at((2.15, -0.4, base + 1.78 + rise), math.pi / 2):
                gable_roof((0, 0, 0.68), 0.95, 0.95, math.radians(40), 4, (208, 176, 170))
            for s in (-1, 1):
                b.box("wood", (0.9, 0.1, 0.1), (2.15 + s * 0.34, -0.86, base + 2.13 + rise), TIMBER, roll=s * math.radians(40))
            b.box("wood", (1.35, 0.1, 0.1), (2.15, -0.86, base + 1.85 + rise), TIMBER)
            b.box("wood", (0.1, 0.1, 0.55), (2.15, -0.86, base + 2.08 + rise), TIMBER)
            # small broken gable over the right window
            with b.at((4.45, -0.2, eave - 0.02), math.pi / 2):
                gable_roof((0, 0, 0.66), 1.05, 1.1, math.radians(36), 4, (200, 170, 166), [(0.3, 0.7, 0.22, 0.22)])

        # steps
        for i, w in enumerate((1.25, 1.45)):
            for k in range(3):
                b.box("stone", (w / 3 - 0.02, 0.3, 0.15), (2.15 - w / 2 + (k + 0.5) * w / 3, -1.05 - i * 0.28, 0.28 - i * 0.15),
                      shade(STONE, 0.1), 0.025)
        # firewood on the porch
        for row in range(3):
            for i in range(7 - row // 2):
                x = 0.28 + i * 0.17 + row * 0.04
                b.tube("post", [(x, -0.72, base + 0.09 + row * 0.14), (x, -0.3, base + 0.09 + row * 0.14)],
                       [0.08, 0.08], shade((235, 170, 120), 0.15), 7)
        # wagon wheel against the wall
        with b.at((4.95, -0.32, 0.46), 0, 1.0, -0.12):
            ring = [(0.42 * math.cos(i * math.tau / 14), 0, 0.42 * math.sin(i * math.tau / 14)) for i in range(15)]
            b.tube("post", ring, [0.055] * 15, (215, 165, 140), 6)
            for i in range(8):
                a = i * math.tau / 8
                b.tube("post", [(0, 0, 0), (0.42 * math.cos(a), 0, 0.42 * math.sin(a))], [0.035, 0.03], (205, 160, 140), 5)
            b.tube("post", [(0, -0.07, 0), (0, 0.07, 0)], [0.1, 0.1], (180, 140, 130), 8)
        for _ in range(40):  # stones and weeds along the foot of the wall
            x = rnd(-0.1, W + 0.1)
            y = rnd(-1.2, -0.95) if x < 3.2 else rnd(-0.55, -0.2)
            if 1.4 < x < 2.9:
                continue
            if random.random() < 0.4:
                b.rock((x, y, 0.06), (0.3, 0.25, 0.18), STONE)
            else:
                tuft(Vector((x, y, 0)), rnd(0.22, 0.4), shade((104, 118, 84)))
        chimney_top = b.frame @ Vector((4.15, D / 2 + 0.1, ridge + 1.05))

    mark("SmokePoint", chimney_top)    # where main.gd lets the smoke out
    mark("HouseOrigin", origin, yaw)   # house.gd measures from here

    for px, py, s in [(1465, 478, 0.75), (1495, 455, 0.6), (860, 372, 0.5)]:  # old crates and blocks
        solid(ground(px, py), radius=s * 0.42)
        b.box("stone" if px > 900 else "wood", (s, s * 0.7, s * 0.5), ground(px, py) + Vector((0, 0, s * 0.25)),
              STONE if px > 900 else TIMBER, 0.05, yaw=-0.35)
    for i in range(9):  # flat path stones in front of the steps
        b.rock(ground(1000 - i * 17 + rnd(-14, 14), 468 + i * 8 + rnd(-6, 6)), (0.42, 0.3, 0.06), (200, 190, 212))


def dog_house():
    foot = ground(552, 452)
    with b.at(foot, math.radians(-18), height(foot, 372) / 1.25):
        solid((-0.08, 0, 0), (0.08, 0, 0), 0.5)
        for i in range(4):
            b.box("wood", (0.78, 0.62, 0.16), (0, 0, 0.09 + i * 0.17), shade((205, 160, 135), 0.12))
        b.box("paint", (0.28, 0.04, 0.42), (0.08, -0.32, 0.22), (18, 16, 28), 0)
        for z, w in [(0.74, 0.62), (0.88, 0.36)]:
            b.box("wood", (w, 0.6, 0.15), (0, 0, z), (195, 150, 130))
        with b.at((0, 0, 0), math.pi / 2):
            gable_roof((0, 0, 1.17), 0.85, 0.62, math.radians(40), 3, (235, 195, 175))


def debris():
    c = ground(1092, 672)
    solid(c - Vector((0.65, 0, 0)), c + Vector((0.65, 0, 0)), 0.55)
    for i in range(13):  # collapsed wood pile
        a = rnd(-0.5, 0.5) + (1.35 if i % 4 == 0 else 0)
        mid = c + Vector((rnd(-0.55, 0.55), rnd(-0.3, 0.3), 0.1 + i * 0.035))
        d = Vector((math.cos(a), math.sin(a), rnd(-0.12, 0.12))) * rnd(0.35, 0.65)
        b.tube("post", [mid - d, mid + d], [0.09, 0.08], shade((195, 150, 140), 0.15), 7)
    b.tube("post", [ground(1078, 700), ground(1135, 660) + Vector((0, 0, 0.85))], [0.1, 0.09], (200, 160, 148), 7)
    for ax, ay, bx, by, z in [(1140, 562, 1210, 592, 0.12), (1185, 598, 1196, 556, 0.2), (1150, 590, 1215, 566, 0.07)]:
        b.tube("post", [ground(ax, ay) + Vector((0, 0, 0.05)), ground(bx, by) + Vector((0, 0, z))],
               [0.08, 0.07], (180, 145, 140), 6)


bpy.ops.wm.read_factory_settings(use_empty=True)
terrain()
vegetation()
forest()
surroundings()
fruit_tree()
fences()
well()
house()
dog_house()
debris()

b.finish()
for prefix, parts in (("Fade", fading), ("Roof", roofing), ("Room", indoors)):
    b.parts = parts
    b.finish(prefix)
export("world")
(ROOT / "models" / "solids.json").write_text(json.dumps(solids))
(ROOT / "models" / "trees.json").write_text(json.dumps(trees))
