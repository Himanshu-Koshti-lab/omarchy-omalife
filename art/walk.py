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


# ---- Drip, a running drop: blobs of water that melt together where they meet

WATER, DEEP, NAVY = (133, 205, 252, 255), (74, 179, 244, 255), (2, 7, 50, 255)
FLOOR = 40                      # the ground, just under the last filled row
FLOW = 32                       # frames: twice as long as a step, water takes its time


def melt(a, b, k):
    """Union of two distances with a soft neck, k pixels wide."""
    h = max(0, k - abs(a - b)) / k
    return min(a, b) - h * h * k / 4


def swing(t, late, times=1):
    return math.sin(2 * math.pi * (times * t - late))


def water(size, belly, neck, lips):
    """A drop: the belly, circles up to its tip, and circles where it wets the ground."""
    cx, cy, rx, ry = belly

    def depth(x, y):
        """Distance to the surface, below 0 = inside."""
        d = (math.hypot((x - cx) / rx, (y - cy) / ry) - 1) * min(rx, ry)
        for i, j, r in neck:
            d = melt(d, math.hypot(x - i, y - j) - r, 2)
        for i, j, r in lips:
            d = melt(d, math.hypot((x - i) / 1.2, y - j) - r, 5)
        return d

    drop = {(x, y) for x in range(1, size[0] - 1) for y in range(1, FLOOR) if depth(x + .5, y + .5) < 0}
    drop |= {(x, y) for x in range(round(cx) - 6, round(cx) + 7) for y in range(FLOOR - 4, FLOOR)}
    # no lone pixels sticking out
    drop -= {(x, y) for x, y in drop
             if sum(q in drop for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))) == 1}
    pic = Image.new("RGBA", size)
    paint(pic, outline(drop), NAVY)
    paint(pic, drop, WATER)
    paint(pic, {(x, y) for x, y in drop if depth(x + 2.3, y + 1.7) > 0 and y > 9}, DEEP)
    return pic


def face(pic, pose, xs, ys, to):
    """Copies what is not plain water: eyes, mouth, cheeks; above the eyes only the shine."""
    for y in ys:
        for x in xs:
            p = pose.getpixel((x, y))
            plain = abs(p[0] - WATER[0]) + abs(p[1] - WATER[1]) + abs(p[2] - WATER[2]) < 60
            if (y > 21 or p[0] > 170) and not plain and pic.getpixel(to(x, y)) in (WATER, DEEP):
                pic.putpixel(to(x, y), p)


def drip(pose, t):
    cx, cy = 18.3 + .8 * swing(t, .1), 28.3 + .8 * swing(t, .25)
    belly = cx, cy, 12 + .7 * swing(t, .25), 11 - .8 * swing(t, .25)
    # From the belly up to the tip, each link swings a little later than the one below.
    neck = []
    for i in range(1, 13):
        u = i / 12
        neck.append((cx + 1.5 * u + 5 * u ** 2.5 + 3 * u ** 1.5 * swing(t, .1 + .4 * u),
                     cy - 2 - (15.5 + 1.3 * swing(t, .65)) * u, .8 + 9 * (1 - u) ** 1.25))
    # The front lip reaches out and draws the rest along.
    lips = [(cx - 6.5 - 1.8 * swing(t, .75), FLOOR - 1.6, 2.6), (cx + 6, FLOOR - 2.2, 3.4)]
    # The tail stays on the ground where it is, thins out and breaks up.
    for i in range(4):
        gone = (t * FLOW + 8 * i) % FLOW
        size = (4.6, 3.6, 4.2, 3.2)[i] * max(0, 1 - gone / 18.5) ** .8
        if size > .6:
            lips.append((22 + gone, FLOOR - size * .55, size))
    pic = water(pose.size, belly, neck, lips)
    dx, dy = round(cx - 19.6), round(cy - 26.4)         # the pose looks right: turned round
    face(pic, pose, range(14, 31), range(13, 30), lambda x, y: (41 - x + dx - (2 if y < 21 else 0), y + dy))
    return pic


REST = 24                       # frames: two slow wobbles and one blink


def rest(idle, blink, n):
    """Drip standing still, facing you."""
    t = n / REST
    cx, cy, wobble = 20, 28.4 + .5 * swing(t, 0, 2), swing(t, 0, 2)
    neck = []
    for i in range(1, 13):
        u = i / 12
        neck.append((cx + .5 + 2 * u ** 2 * swing(t, .3 * u), cy - 2 - (16 - .9 * wobble) * u, .8 + 9 * (1 - u) ** 1.25))
    pic = water(idle.size, (cx + .5, cy, 12.2 + .7 * wobble, 11 - .7 * wobble), neck,
                [(cx - 4 - .8 * wobble, FLOOR - 1.6, 2.2), (cx + 5 + .8 * wobble, FLOOR - 1.6, 2.2)])
    dy = round(cy - 26.8)
    face(pic, blink if n == REST - 4 else idle, range(10, 31), range(15, 32), lambda x, y: (x, y + dy))
    return pic


DRAW = dict(mochi=mochi, sprout=sprout, drip=drip)

if __name__ == "__main__":
    for name in sys.argv[1:] or DRAW:
        out = os.path.join(ROOT, name)
        with Image.open(os.path.join(out, "walk.png")) as im:
            pose = im.convert("RGBA")
        with open(os.path.join(out, "skin.json")) as f:
            skin = json.load(f)
        count = FLOW if name == "drip" else STEPS
        skin.update(stride=count, steps=["step%d.png" % n for n in range(count)])
        for n, file in enumerate(skin["steps"]):
            DRAW[name](pose, n / count).save(os.path.join(out, file), optimize=True)
        if name == "drip":
            skin.update(roll=False, rest=["rest%d.png" % n for n in range(REST)])
            idle, blink = (Image.open(os.path.join(out, f)).convert("RGBA") for f in ("idle.png", "blink.png"))
            for n, file in enumerate(skin["rest"]):
                rest(idle, blink, n).save(os.path.join(out, file), optimize=True)
        with open(os.path.join(out, "skin.json"), "w") as f:
            json.dump(skin, f, indent=2)
            f.write("\n")
