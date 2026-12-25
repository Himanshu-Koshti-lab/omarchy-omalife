#!/usr/bin/env python3
"""Draws walk cycles from the single walk pose of the painted buddies. Needs pillow.

    python art/walk.py mochi sprout drip

The pose keeps its own pixels; only the legs are drawn anew for each step. Drip
is water, so it flows instead: only its face is kept. A foot (or puddle edge) on the ground moves back one art pixel per frame while the buddy moves on
by one, so it stays planted. Steps face left. Zuzu's are in zuzu.py.
"""
import json, math, os, sys
from PIL import Image
from zuzu import STEPS, foot

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "skins")


def leg(hip, top, sole, phase, high):
    """The pixels of one leg from its hip to a sole with the toe to the left."""
    back, lift = foot(phase, high)
    sole -= lift
    out = set()
    for y in range(top, sole + 1):
        x = math.floor(hip + back * (y - top) / (sole - top) + .5)
        toe = 1 if y >= sole - 1 else 0
        out |= {(i, y) for i in range(x - 2 - toe, x + 2)}
    return out


def outline(shape):
    return {(x + i, y + j) for x, y in shape for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))} - shape


def paint(pic, shape, color):
    for p in shape:
        pic.putpixel(p, color)


def up(t, at):
    """1 while a foot that lands at `at` carries the weight, 0 as the next one lands."""
    return 1 if math.cos(4 * math.pi * (t - at - .25)) > 0 else 0


# ---- Mochi, on four legs, already facing left

FUR, SHADE, INK = (253, 246, 223, 255), (236, 218, 194, 255), (13, 5, 4, 255)
FORE, HIND = 15, 27             # hips
# Last column of the head per row; the rest of a row is back and tail.
HEAD = {**{y: 30 for y in range(11, 29)}, 29: 28, 30: 28, 31: 27, 32: 25, 33: 11}
BODY = {29: (13, 28), 30: (13, 29), 31: (12, 29), 32: (12, 30), 33: (12, 30), 34: (12, 30), 35: (13, 29)}


def mochi(pose, t):
    pic = Image.new("RGBA", pose.size)
    rise, nod = up(t, 0), up(t, .25)                    # the back over a hind leg, the head over a front leg
    sway = round(1 + math.sin(2 * math.pi * t))         # 0, 1 or 2: the tail's tip bends outward
    # the order cats step in: hind, fore, other hind, other fore
    for hip, at in ((HIND + 1, .5), (FORE + 1, .75)):
        shape = leg(hip, 34 - rise, 40, t + at, 3)
        paint(pic, outline(shape), INK)
        paint(pic, shape, SHADE)
    body = {(x, y - rise) for y, (a, b) in BODY.items() for x in range(a, b + 1)}
    for hip, at in ((HIND, 0), (FORE, .25)):
        body |= leg(hip, 34 - rise, 40, t + at, 3)
    paint(pic, outline(body), INK)
    paint(pic, body, FUR)
    for y in range(23, 35):
        for x in range(HEAD.get(y, 28) + 1, pose.width):
            if pose.getpixel((x, y))[3]:
                bend = (sway > 0 and y < 28) + (sway > 1 and y < 26)
                pic.putpixel((x + bend, y - rise), pose.getpixel((x, y)))
    for y, end in HEAD.items():
        for x in range(end + 1):
            if pose.getpixel((x, y))[3]:
                pic.putpixel((x, y - nod), pose.getpixel((x, y)))
    paint(pic, {(3, y - nod) for y in range(22, 29)}, INK)     # walk.png lost its outline on the cheek
    return pic


# ---- Sprout, on two; its pose looks right, so it is turned round last

LEAF, STEM, BARK = (73, 187, 100, 255), (48, 140, 78, 255), (3, 5, 3, 255)
HANDS = ((0, 8, 26, 30), (29, 37, 26, 29))              # x from, to, y from, to


def sprout(pose, t):
    rise, sway = 1 + up(t, 0), round(math.sin(2 * math.pi * t))
    top = Image.new("RGBA", pose.size)
    paint(top, {(x, 33 - rise) for x in range(12, 24)}, BARK)      # close the body where the feet were
    held = []
    for y in range(33):
        for x in range(pose.width):
            p = pose.getpixel((x, y))
            if not p[3]:
                continue
            side = next((i for i, (a, z, c, d) in enumerate(HANDS) if a <= x <= z and c <= y <= d), -1)
            if side < 0:
                top.putpixel((x + (sway if y <= 7 else 0), y - rise), p)
            else:                                       # hands take turns going up
                held.append((x, y - rise - (1 if (t < .5) == (side == 0) else 0), p))
    for x, y, p in held:
        top.putpixel((x, y), p)
    pic = Image.new("RGBA", pose.size)
    for hip, at, color in ((21, .5, STEM), (18, 0, LEAF)):
        shape = leg(hip, 29, 35, t + at, 2)
        paint(pic, outline(shape), BARK)
        paint(pic, shape, color)
    pic.alpha_composite(top.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    return pic


# ---- Drip, a running drop

WATER, DEEP, NAVY = (133, 205, 252, 255), (74, 179, 244, 255), (2, 7, 50, 255)
FLOOR = 39                      # last filled row


def drip(pose, t):
    # Front and rear edge of the puddle move like two feet: one holds on while
    # the other runs ahead, so the drop spreads out and gathers itself in turn.
    front, rear = 8 + foot(t, 0)[0], 32 + foot(t + .5, 0)[0]
    wide = (rear - front - 24) / 8                      # 1 spread out, -1 gathered
    tip, belly, girth = 7.5 + 2.5 * wide, 25 + 1.5 * wide, 11.7 + .8 * wide
    lag = math.sin(2 * math.pi * (t - .15))

    def middle(y):                                      # the higher, the further it trails
        return 20.5 + (2.8 + 2.4 * lag) * (max(0, 31 - y) / 24) ** 2

    edges = {}
    for y in range(math.ceil(tip), FLOOR + 1):
        if y < belly:
            u = (y + .6 - tip) / (belly + .6 - tip)
            half = girth * math.sin(math.pi / 2 * u) ** 1.1 * min(1, .45 + 2 * u)
        else:
            half = girth * math.sqrt(1 - ((y - belly) / (FLOOR + 1.5 - belly)) ** 2)
        run = max(0, (y - FLOOR + 4) / 4) ** 1.5         # the puddle under it
        a = (middle(y) - half) * (1 - run) + front * run
        b = (middle(y) + half) * (1 - run) + rear * run
        edges[y] = round(a), round(b)
    drop = set()
    for y, (a, b) in edges.items():
        if y - 1 in edges and y + 1 in edges:           # no lone pixels sticking out
            a = max(a, min(edges[y - 1][0], edges[y + 1][0]))
            b = min(b, max(edges[y - 1][1], edges[y + 1][1]))
        drop |= {(x, y) for x in range(a, b + 1)}
    pic = Image.new("RGBA", pose.size)
    paint(pic, outline(drop), NAVY)
    paint(pic, drop, WATER)
    # deep water along the rear, and ripples that stay where they are on the ground
    paint(pic, {(x, y) for x, y in drop if y > 12 and (x + 1, y) not in drop or y == FLOOR}, DEEP)
    n = round(t * STEPS)
    paint(pic, {(x, y) for x, y in drop if y == FLOOR - 1 and (x - n) % 8 < 4
                and (x - 1, y) in drop}, DEEP)
    # its face and shine, from the pose turned round
    dy, dx = round(1 + 1.2 * wide), round(middle(24) - 19.8)
    for y in range(13, 30):
        for x in range(14, 32 if y < 29 else 31):
            p = pose.getpixel((x, y))
            water = abs(p[0] - 133) + abs(p[1] - 205) + abs(p[2] - 252) < 60
            if (y > 21 or p[0] > 170) and not water:
                at = (pose.width - 1 - x + dx, y + dy)
                if at in drop:
                    pic.putpixel(at, p)
    # a bead stays behind where the rear edge let go
    left = (t - .5) * STEPS
    if 1 <= left <= 6:
        x = 36 + round(left) - 1
        bead = {(i, y) for i in range(x, x + 2) for y in ((FLOOR - 1, FLOOR) if left < 4 else (FLOOR,))}
        bead = {(i, y) for i, y in bead if i < pose.width - 1} - drop
        paint(pic, {q for q in outline(bead) if q not in drop and q[0] < pose.width}, NAVY)
        paint(pic, bead, WATER)
    return pic


DRAW = dict(mochi=mochi, sprout=sprout, drip=drip)

if __name__ == "__main__":
    for name in sys.argv[1:] or DRAW:
        out = os.path.join(ROOT, name)
        with Image.open(os.path.join(out, "walk.png")) as im:
            pose = im.convert("RGBA")
        with open(os.path.join(out, "skin.json")) as f:
            skin = json.load(f)
        skin.update(stride=STEPS, steps=["step%d.png" % n for n in range(STEPS)])
        for n, file in enumerate(skin["steps"]):
            DRAW[name](pose, n / STEPS).save(os.path.join(out, file), optimize=True)
        with open(os.path.join(out, "skin.json"), "w") as f:
            json.dump(skin, f, indent=2)
            f.write("\n")
