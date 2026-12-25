#!/usr/bin/env python3
"""Draws Mochi's walk cycle from the single walk pose. Needs pillow.

    python art/mochi_walk.py skins/mochi

Head, back and tail are the pixels of walk.png; the four legs are drawn anew
for each step. A paw on the ground moves back one art pixel per frame while the
buddy moves on by one, so it stays planted. Like walk.png, the steps face left.
"""
import math, os, sys
from PIL import Image

STEPS = 16                      # frames per cycle, one art pixel of ground each
REACH = STEPS // 4              # how far a paw gets in front of and behind its hip
LIFT = 3
SOLE = 40                       # last filled row of a paw on the ground
FUR, SHADE, LINE = (253, 246, 223, 255), (236, 218, 194, 255), (13, 5, 4, 255)
FORE, HIND = 15, 27             # hips
# the order cats step in: hind, fore, other hind, other fore
NEAR = ((HIND, 0), (FORE, .25))
FAR = ((HIND + 1, .5), (FORE + 1, .75))

# Last column of the head per row; the rest of a row is back and tail.
HEAD = {**{y: 30 for y in range(11, 29)}, 29: 28, 30: 28, 31: 27, 32: 25, 33: 11}
BODY = {29: (13, 28), 30: (13, 29), 31: (12, 29), 32: (12, 30), 33: (12, 30), 34: (12, 30),
        35: (13, 29)}


def leg(hip, phase, rise):
    """The pixels of one leg, `phase` 0..1 through its step."""
    if phase < .5:              # on the ground, moving back
        foot, lift = hip - REACH + phase * STEPS, 0
    else:                       # swinging forward
        t = (phase - .5) * 2
        foot = hip + REACH - (1 - math.cos(math.pi * t)) * REACH
        lift = round(LIFT * math.sin(math.pi * t))
    top, sole = 34 - rise, SOLE - lift
    out = set()
    for y in range(top, sole + 1):
        x = math.floor(hip + (foot - hip) * (y - top) / (sole - top) + .5)
        toe = 1 if y >= sole - 1 else 0
        out |= {(i, y) for i in range(x - 2 - toe, x + 2)}
    return out


def outline(shape):
    return {(x + i, y + j) for x, y in shape for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))} - shape


def step(pose, n):
    t = n / STEPS
    # the back is highest over a hind leg, the head over a front leg
    rise = 1 if math.cos(4 * math.pi * (t - .25)) > 0 else 0
    nod = 1 if math.cos(4 * math.pi * t) > 0 else 0
    sway = round(1 + math.sin(2 * math.pi * t))         # 0, 1 or 2: the tail's tip bends outward
    pic = Image.new("RGBA", pose.size)

    def paint(shape, color):
        for p in shape:
            pic.putpixel(p, color)

    for hip, at in FAR:
        shape = leg(hip, (t + at) % 1, rise)
        paint(outline(shape), LINE)
        paint(shape, SHADE)
    body = {(x, y - rise) for y, (a, b) in BODY.items() for x in range(a, b + 1)}
    for hip, at in NEAR:
        body |= leg(hip, (t + at) % 1, rise)
    paint(outline(body), LINE)
    paint(body, FUR)

    def copy(rows, inside, dx, dy):
        for y in rows:
            for x in range(pose.width):
                p = pose.getpixel((x, y))
                if p[3] and inside(x, y):
                    pic.putpixel((x + dx(y), y - dy), p)

    copy(range(23, 35), lambda x, y: x > HEAD.get(y, 28), lambda y: (sway > 0 and y < 28) + (sway > 1 and y < 26), rise)
    copy(HEAD, lambda x, y: x <= HEAD[y], lambda y: 0, nod)
    # walk.png lost its outline on the cheek
    paint({(3, y - nod) for y in range(22, 29)}, LINE)
    return pic


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "skins/mochi"
    with Image.open(os.path.join(out, "walk.png")) as im:
        pose = im.convert("RGBA")
    for n in range(STEPS):
        step(pose, n).save(os.path.join(out, "step%d.png" % n), optimize=True)
