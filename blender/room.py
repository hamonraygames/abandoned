"""The furniture inside the house, in the house's own frame: x along the front from the
left corner, y towards the back. Spots must match house.gd."""
import math
import random

from lib import shade

TIMBER, STONE, CLOTH = (170, 142, 140), (170, 170, 190), (112, 84, 86)
rnd = random.uniform


def floor(b, w, d, level):
    b.box("paint", (w - 0.1, d - 0.1, 0.06), (w / 2, d / 2, level - 0.14), (14, 12, 18), 0)
    y = 0.1
    while y < d - 0.15:
        x = 0.1
        while x < w - 0.15:
            long = min(rnd(0.9, 2.0), w - 0.1 - x)
            b.box("wood", (long - 0.025, 0.23, 0.08), (x + long / 2, y + 0.12, level - 0.045 + rnd(-0.006, 0.006)),
                  shade((150, 126, 122), 0.2), 0.005)
            x += long
        y += 0.245


def fireplace(b, x, back):
    y = back - 0.24
    for row in range(5):
        z = 0.1 + row * 0.2
        for dx in (-0.54, -0.28, 0.0, 0.28, 0.54):
            if abs(dx) < 0.4 and row < 3:
                continue
            b.box("stone", (0.27, 0.3, 0.18), (x + dx, y, z), shade(STONE, 0.15), 0.02)
    b.box("paint", (0.6, 0.06, 0.6), (x, y + 0.12, 0.3), (8, 6, 10), 0)
    b.box("wood", (1.4, 0.38, 0.09), (x, y - 0.02, 1.12), (160, 128, 118))
    for i in range(7):
        b.rock((x + rnd(-0.22, 0.22), y - 0.12 + rnd(-0.08, 0.04), 0.03), (0.14, 0.12, 0.06), (60, 56, 62))
    for i in range(3):
        b.tube("post", [(x - 0.2, y - 0.18 + i * 0.05, 0.06), (x + 0.2, y - 0.1, 0.09 + i * 0.03)], [0.03, 0.027], (45, 36, 38), 6)


def bed(b, x, y):
    for dx in (-0.4, 0.4):
        for dy, tall in ((-0.85, 0.45), (0.85, 0.75)):
            b.box("post", (0.11, 0.11, tall), (x + dx, y + dy, tall / 2), (150, 125, 130))
        b.box("wood", (0.07, 1.7, 0.12), (x + dx, y, 0.3), TIMBER)
    b.box("wood", (0.8, 0.07, 0.26), (x, y + 0.85, 0.55), TIMBER)
    b.box("paint", (0.76, 1.6, 0.14), (x, y, 0.4), (120, 112, 110), 0.025)
    b.box("paint", (0.5, 0.3, 0.11), (x - 0.03, y + 0.58, 0.52), (150, 142, 138), 0.035)
    b.box("paint", (0.82, 0.95, 0.05), (x + 0.04, y - 0.3, 0.5), CLOTH, 0.04, yaw=0.07)
    b.box("paint", (0.05, 0.72, 0.28), (x + 0.43, y - 0.4, 0.35), shade(CLOTH), 0.04)


def table(b, x, y):
    for dx in (-0.45, 0.45):
        for dy in (-0.26, 0.26):
            b.box("post", (0.08, 0.08, 0.68), (x + dx, y + dy, 0.34), (160, 132, 130))
    for i in range(3):
        b.box("wood", (1.1, 0.21, 0.06), (x, y - 0.22 + i * 0.22, 0.71), shade(TIMBER, 0.15))
    for dx, dy, r, tall in ((-0.25, 0.08, 0.065, 0.17), (0.2, -0.1, 0.1, 0.06), (0.33, 0.13, 0.045, 0.09)):
        b.tube("stone", [(x + dx, y + dy, 0.74), (x + dx, y + dy, 0.74 + tall)], [r, r * 0.85], (150, 140, 150), 9)


def chair(b, x, y):
    """Knocked over onto its back."""
    with b.at((x, y, 0.05), 0.9, 0.85):
        b.box("wood", (0.44, 0.06, 0.42), (0, 0, 0.22), TIMBER)
        for dx in (-0.19, 0.19):
            b.box("post", (0.06, 0.9, 0.06), (dx, 0.22, 0.02), (150, 124, 126))
            b.box("post", (0.05, 0.4, 0.05), (dx, -0.2, 0.4), (150, 124, 126))
        for dy in (0.45, 0.62):
            b.box("wood", (0.4, 0.09, 0.03), (0, dy, 0.04), TIMBER)


def shelves(b, x, back):
    for z in (1.2, 1.62):
        b.box("wood", (1.1, 0.22, 0.045), (x, back - 0.2, z), TIMBER, roll=0.0 if z < 1.4 else 0.05)
        at = x - 0.45
        while at < x + 0.5:
            if rnd(0, 1) < 0.6:
                b.tube("stone", [(at, back - 0.21, z + 0.025), (at, back - 0.21, z + 0.025 + rnd(0.11, 0.23))],
                       [0.06, 0.045], shade((120, 130, 140), 0.25), 8)
            at += rnd(0.16, 0.27)


def kitchen(b):
    """The front left corner: a counter, a cold iron stove, pans on the wall."""
    iron, brass = (46, 44, 54), (168, 124, 72)
    for y in (0.45, 0.95):
        b.box("wood", (0.46, 0.46, 0.7), (0.45, y, 0.35), shade((152, 124, 116), 0.12), 0.012)
        b.box("paint", (0.03, 0.07, 0.07), (0.69, y, 0.5), iron)
    b.box("wood", (0.56, 1.1, 0.07), (0.46, 0.7, 0.74), (182, 152, 138))
    b.tube("stone", [(0.45, 0.95, 0.78), (0.45, 0.95, 0.85)], [0.15, 0.2], (150, 156, 172), 10)      # basin
    b.tube("paint", [(0.4, 0.45, 0.78), (0.4, 0.45, 0.98)], [0.11, 0.12], iron, 10)                  # pot
    b.tube("paint", [(0.55, 0.62, 0.78), (0.55, 0.62, 0.81)], [0.09, 0.1], (196, 188, 176), 10)      # plate
    b.box("wood", (0.08, 1.0, 0.07), (0.2, 0.7, 1.55), TIMBER)                                      # rail
    for y, r in ((0.35, 0.13), (0.7, 0.1), (1.02, 0.08)):
        b.tube("paint", [(0.25, y, 1.52), (0.25, y, 1.34)], [0.012, 0.012], iron, 5)
        b.tube("paint", [(0.23, y, 1.34 - r), (0.29, y, 1.34 - r)], [r, r], brass if y == 0.7 else iron, 12)
    with b.at((1.15, 0.45, 0)):                                                                      # stove
        b.box("paint", (0.52, 0.42, 0.46), (0, 0, 0.35), iron, 0.01)
        b.box("paint", (0.58, 0.48, 0.05), (0, 0, 0.6), (70, 66, 78))
        for dx in (-0.2, 0.2):
            for dy in (-0.15, 0.15):
                b.box("paint", (0.06, 0.06, 0.14), (dx, dy, 0.07), iron)
        b.box("paint", (0.24, 0.02, 0.2), (0, 0.22, 0.34), (84, 76, 86))
        b.tube("paint", [(-0.18, -0.1, 0.62), (-0.18, -0.1, 1.5)], [0.06, 0.06], iron, 8)             # pipe
        b.tube("paint", [(0.1, 0, 0.62), (0.1, 0, 0.74), (0.1, 0, 0.79)], [0.1, 0.09, 0.03], brass, 10)  # kettle


def room(b, w, d, level, solid):
    floor(b, w, d, level)
    with b.at((0, 0, level)):
        fireplace(b, 4.15, d)
        kitchen(b)
        shelves(b, 2.3, d)
        bed(b, 0.62, 2.35)
        table(b, 4.2, 1.35)
        chair(b, 3.25, 1.05)
        b.box("wood", (0.5, 0.5, 0.4), (4.85, 2.85, 0.2), shade(TIMBER), 0.02, yaw=0.3)
        b.box("wood", (1.4, 0.12, 0.12), (4.4, 0.45, 0.12), (140, 114, 112), yaw=0.35, roll=0.12)
        for _ in range(14):  # what came down through the roof
            b.box("shingle", (rnd(0.14, 0.3), rnd(0.1, 0.2), 0.025), (rnd(3.9, 5.0), rnd(0.2, 0.75), rnd(0.02, 0.1)),
                  shade((150, 130, 140), 0.2), 0.025, yaw=rnd(0, 3), pitch=rnd(-0.4, 0.4))
        for _ in range(30):
            b.box("wood", (rnd(0.05, 0.18), 0.025, 0.012), (rnd(0.2, 5.1), rnd(0.2, 3.2), 0.008), shade((110, 92, 90), 0.3), yaw=rnd(0, 3))
        b.box("paint", (1.4, 0.95, 0.01), (2.35, 1.6, 0.008), (84, 56, 60), 0.025, yaw=0.1)  # rug
        b.box("paint", (1.1, 0.68, 0.01), (2.35, 1.6, 0.016), (104, 74, 68), 0.015, yaw=0.1)

    for a, c, radius in [((0.62, 1.78), (0.62, 3.0), 0.45), ((3.65, 3.15), (4.7, 3.15), 0.27),    # bed, fireplace
                         ((3.9, 1.35), (4.55, 1.35), 0.3), ((3.25, 1.05), (3.25, 1.05), 0.22),    # table, chair
                         ((4.85, 2.85), (4.85, 2.85), 0.3), ((4.1, 0.45), (4.8, 0.45), 0.28),     # crate, fallen roof
                         ((1.8, 3.2), (2.8, 3.2), 0.13),                                         # shelves
                         ((0.45, 0.4), (0.45, 1.0), 0.3), ((1.1, 0.45), (1.2, 0.45), 0.28)]:      # counter, stove
        solid((*a, 0), (*c, 0), radius)
