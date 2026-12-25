#!/usr/bin/env python3
"""Draws walk cycles from the single walk pose of the painted buddies. Needs pillow.

    python art/walk.py mochi sprout drip

The pose keeps its own pixels; only the legs are drawn anew for each step. A
foot on the ground moves back one art pixel per frame while the buddy moves on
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


# ---- Sprout and Drip, on two; their pose looks right, so it is turned round last

TWO = {
    "sprout": dict(ink=(3, 5, 3, 255), near=(73, 187, 100, 255), far=(48, 140, 78, 255),
                   hips=(18, 21), sole=35, last=32, hem=[(33, 12, 23)], tip=7,
                   hands=((0, 8, 26, 30), (29, 37, 26, 29))),
    "drip": dict(ink=(2, 7, 50, 255), near=(74, 179, 244, 255), far=(48, 134, 200, 255),
                 hips=(20, 23), sole=39, last=35, hem=[(36, 14, 26), (37, 17, 23)], tip=9,
                 hands=((0, 12, 30, 34), (29, 41, 30, 34))),
}


def two(pose, t, b):
    rise = 1 + up(t, 0)
    top = Image.new("RGBA", pose.size)
    for y, a, z in b["hem"]:                            # close the body where the feet were
        paint(top, {(x, y - rise) for x in range(a, z + 1)}, b["ink"])
    if len(b["hem"]) > 1:
        y, a, z = b["hem"][-1]
        paint(top, {(x, y - 1 - rise) for x in range(a, z + 1)}, pose.getpixel((20, y - 2)))
    sway = round(math.sin(2 * math.pi * t))
    held = []
    for y in range(b["last"] + 1):
        for x in range(pose.width):
            p = pose.getpixel((x, y))
            if not p[3]:
                continue
            side = next((i for i, (a, z, c, d) in enumerate(b["hands"]) if a <= x <= z and c <= y <= d), -1)
            if side < 0:
                top.putpixel((x + (sway if y <= b["tip"] else 0), y - rise), p)
            else:                                       # hands take turns going up
                held.append((x, y - rise - (1 if (t < .5) == (side == 0) else 0), p))
    for x, y, p in held:
        top.putpixel((x, y), p)
    pic = Image.new("RGBA", pose.size)
    for hip, at, color in ((b["hips"][1], .5, b["far"]), (b["hips"][0], 0, b["near"])):
        shape = leg(hip, b["last"] - 3, b["sole"], t + at, 2)
        paint(pic, outline(shape), b["ink"])
        paint(pic, shape, color)
    pic.alpha_composite(top.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    return pic


if __name__ == "__main__":
    for name in sys.argv[1:] or ["mochi", *TWO]:
        out = os.path.join(ROOT, name)
        with Image.open(os.path.join(out, "walk.png")) as im:
            pose = im.convert("RGBA")
        with open(os.path.join(out, "skin.json")) as f:
            skin = json.load(f)
        skin.update(stride=STEPS, steps=["step%d.png" % n for n in range(STEPS)])
        for n, file in enumerate(skin["steps"]):
            t = n / STEPS
            pic = mochi(pose, t) if name == "mochi" else two(pose, t, TWO[name])
            pic.save(os.path.join(out, file), optimize=True)
        with open(os.path.join(out, "skin.json"), "w") as f:
            json.dump(skin, f, indent=2)
            f.write("\n")
