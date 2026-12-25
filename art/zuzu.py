#!/usr/bin/env python3
"""Draws Zuzu, an original buddy, straight from shapes. Standard library only.

    python3 art/zuzu.py skins/zuzu

Every shape is tested per art pixel, so the eight roll frames are redrawn at
each angle (not a rotated bitmap) and keep hard edges. So are the walk frames.
"""
import json, math, os, struct, sys, zlib

N = 40
C = dict(line="#241a33", hair="#7a3f9d", hairhi="#a565c9", skin="#e0a276", blush="#e87f78",
         freckle="#b06f4c", eye="#241a33", white="#fff8ec", mouth="#8e2f45", tongue="#f08a8a",
         hood="#23a69a", hoodhi="#63d3c1", short="#37477e", boot="#f2705a", strap="#4b3a63",
         hoodlo="#1a7f77", shortlo="#28295c", bootlo="#b94b43", skinlo="#bd8159",
         lens="#8fdcff", gold="#ffc94a", water="#4db8ff", tear="#6cc8ff")


class Pic:
    def __init__(self, angle=0):
        self.px, self.fx = {}, {}
        self.cos, self.sin = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        self.shift = (0, 0)

    def paint(self, inside, color, fx=False):
        layer = self.fx if fx else self.px
        dx, dy = self.shift
        for y in range(N):
            for x in range(N):
                u, v = x + .5 - 20, y + .5 - 20
                a, b = u * self.cos + v * self.sin + 20 - dx, -u * self.sin + v * self.cos + 20 - dy
                if inside(a, b):
                    layer[x, y] = C[color]

    def oval(self, cx, cy, rx, ry, color, fx=False):
        self.paint(lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1, color, fx)

    def box(self, x0, y0, w, h, color, fx=False):
        self.paint(lambda x, y: x0 <= x < x0 + w and y0 <= y < y0 + h, color, fx)

    def limb(self, x0, y0, x1, y1, r, color):
        d = (x1 - x0) ** 2 + (y1 - y0) ** 2 or 1

        def near(x, y):
            t = max(0, min(1, ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / d))
            return (x - x0 - t * (x1 - x0)) ** 2 + (y - y0 - t * (y1 - y0)) ** 2 <= r * r
        self.paint(near, color)

    def dots(self, points, color, fx=False):
        for x, y in points:
            self.box(x, y, 1, 1, color, fx)

    def save(self, path):
        out = dict(self.fx)
        for (x, y) in self.px:
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q not in self.px:
                    out[q] = C["line"]
        out.update(self.px)
        raw = b""
        for y in range(N):
            raw += b"\0"
            for x in range(N):
                c = out.get((x, y))
                raw += bytes.fromhex(c[1:]) + b"\xff" if c else b"\0\0\0\0"

        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def head(p, dx=0, dy=0, eyes="open", mouth="grin", turn=0):
    p.shift = (dx, dy)
    for x, y, r in ((12, 13, 5), (28, 13, 5), (14, 8, 5), (26, 8, 5), (20, 6, 5.2), (11, 18, 3.6), (29, 18, 3.6), (20, 12, 9)):
        p.oval(x, y, r, r, "hair")
    for x, y in ((14, 6), (20, 3), (26, 6), (10, 13)):
        p.box(x - 1, y, 3, 1, "hairhi")
        p.box(x - 2, y + 1, 1, 2, "hairhi")
    p.shift = (dx + turn, dy)                            # the face looks to the side
    p.oval(20, 19, 8.2, 6.6, "skin")
    p.box(12, 11, 16, 2, "strap")
    for x in (16, 24):                                   # goggles pushed up
        p.oval(x, 11.5, 3.4, 2.9, "gold")
        p.oval(x, 11.5, 2.3, 1.8, "lens")
        p.box(x - 1, 10, 1, 1, "white")
    for x in (16, 23):
        if eyes == "open":
            p.box(x - 1, 16, 3, 4, "eye")
            p.box(x - 1, 16, 1, 2, "white")
        elif eyes == "wide":
            p.box(x - 1, 15, 3, 5, "eye")
            p.box(x - 1, 15, 2, 2, "white")
        elif eyes == "happy":
            p.dots(((x - 2, 18), (x - 1, 17), (x, 17), (x + 1, 17), (x + 2, 18)), "eye")
        elif eyes == "shut":
            p.dots(((x - 2, 18), (x - 1, 19), (x, 19), (x + 1, 19), (x + 2, 18)), "eye")
        elif eyes == "sad":
            p.box(x - 1, 17, 3, 3, "eye")
            p.box(x - 1, 17, 1, 1, "white")
    p.box(12, 20, 2, 2, "blush")
    p.box(26, 20, 2, 2, "blush")
    p.dots(((15, 21), (24, 21)), "freckle")
    if mouth == "grin":                                  # gap in the teeth
        p.box(17, 21, 6, 1, "white")
        p.box(19, 21, 1, 1, "mouth")
        p.box(18, 22, 4, 2, "mouth")
        p.box(19, 23, 2, 1, "tongue")
    elif mouth == "smile":
        p.dots(((17, 21), (18, 22), (19, 22), (20, 22), (21, 22), (22, 21)), "mouth")
    elif mouth == "oh":
        p.box(19, 21, 2, 3, "mouth")
    elif mouth == "sad":
        p.dots(((17, 23), (18, 22), (19, 22), (20, 22), (21, 22), (22, 23)), "mouth")
    p.shift = (0, 0)


def body(p, left=(11, 31), right=(29, 31), feet=((16, 0), (24, 0))):
    for x, lift in feet:
        p.box(x - 1.5, 33, 3, 4 - lift, "short")
        p.box(x - 2, 36 - lift, 5 if x > 20 else 4, 3, "boot")
    p.limb(20, 28, 20, 31, 5.4, "hood")
    p.box(15, 34, 10, 2, "short")
    p.box(15, 30, 10, 2, "hoodhi")
    for sx, (hx, hy) in ((16, left), (24, right)):
        p.limb(sx, 27, hx, hy, 1.9, "hood")
        p.oval(hx, hy, 1.9, 1.9, "skin")


STEPS = 16                                               # walk frames, one art pixel of ground each


def foot(phase, high=3):
    """How far a foot is behind its hip, and off the ground, 0..1 through its step.
    On the ground it moves back one pixel per frame, so it stays planted."""
    phase %= 1
    reach = STEPS // 4
    if phase < .5:
        return round(phase * STEPS) - reach, 0
    t = (phase - .5) * 2
    return round(math.cos(math.pi * t) * reach), round(high * math.sin(math.pi * t))


def step(n):
    """Walking left, seen a little from the front."""
    p, t = Pic(), n / STEPS
    rise = 1 if math.cos(4 * math.pi * (t - .25)) > 0 else 0

    def leg(hip, at, short, boot):
        back, lift = foot(t + at)
        p.limb(hip, 33 - rise, hip + back, 35 - lift, 1.9, short)
        p.box(hip + back - 3, 36 - lift, 5, 3, boot)

    def arm(x, at, sleeve, edge, hand):
        swing = math.cos(2 * math.pi * (t + at)) * 5     # opposite to the leg on its side
        hx, hy = x + swing, 32 - rise - abs(swing) * .3
        p.limb(x, 27 - rise, hx, hy, 2.5, edge)
        p.limb(x, 27 - rise, hx, hy, 1.7, sleeve)
        p.oval(hx, hy + .5, 1.9, 1.9, hand)

    arm(17, .5, "hoodlo", "hoodlo", "skinlo")
    leg(19, .5, "shortlo", "bootlo")
    p.shift = (0, -rise)
    p.limb(20, 28, 20, 31, 5.4, "hood")
    p.box(15, 30, 10, 2, "hoodhi")
    p.box(15, 34, 10, 2, "short")
    p.shift = (0, 0)
    leg(21, 0, "short", "boot")
    arm(22, 0, "hood", "hoodlo", "skin")
    head(p, 0, -rise, turn=-2)
    return p


def star(p, x, y, big=False):
    r = 2 if big else 1
    p.box(x - r, y, 2 * r + 1, 1, "gold", True)
    p.box(x, y - r, 1, 2 * r + 1, "gold", True)
    if big:
        p.box(x - 1, y - 1, 3, 3, "gold", True)


def roll(angle):
    """Tucked into a ball, hugging the knees; radius 13 around the centre."""
    p = Pic(angle)
    p.oval(20, 20, 12.5, 12.5, "hood")
    for x, y, r in ((20, 14, 7), (13, 15, 5), (27, 15, 5), (16, 11.5, 4), (24, 11.5, 4), (10.5, 20, 3), (29.5, 20, 3)):
        p.oval(x, y, r, r, "hair")
    p.box(15, 8, 3, 1, "hairhi")
    p.box(23, 8, 3, 1, "hairhi")
    p.oval(20, 20, 7.4, 5.8, "skin")
    p.box(13, 13, 14, 2, "strap")
    for x in (16.5, 23.5):
        p.oval(x, 14, 3, 2.5, "gold")
        p.oval(x, 14, 1.9, 1.5, "lens")
    for x in (16, 23):
        p.dots(((x - 1, 19), (x, 18), (x + 1, 19)), "eye")
    p.box(18, 21, 4, 1, "white")
    p.box(18, 22, 4, 2, "mouth")
    p.box(13, 20, 2, 2, "blush")
    p.box(25, 20, 2, 2, "blush")
    p.limb(11, 25, 18, 28, 1.7, "hoodhi")
    p.limb(29, 25, 22, 28, 1.7, "hoodhi")
    p.oval(20, 28, 2.4, 1.6, "skin")
    p.oval(16, 31, 3, 1.8, "boot")
    p.oval(24, 31, 3, 1.8, "boot")
    # sit the ball on the same floor as the feet
    p.px = {(x, y + 6): c for (x, y), c in p.px.items()}
    return p


def poses():
    def make(fn):
        p = Pic()
        fn(p)
        return p

    def call(p):
        body(p, right=(33, 23)); head(p)
        p.box(36, 5, 2, 6, "gold", True); p.box(36, 13, 2, 2, "gold", True)

    def alert(p):
        body(p); head(p, eyes="wide", mouth="oh")
        for x, y in ((3, 6), (4, 7), (2, 12), (3, 12), (36, 6), (35, 7), (36, 12), (37, 12)):
            p.box(x, y, 1, 1, "gold", True)

    def drink(p):
        body(p, (17, 28), (23, 28)); head(p, eyes="happy", mouth="none")
        p.box(17, 22, 6, 7, "white"); p.box(18, 24, 4, 4, "water")
        p.oval(16, 27, 1.7, 1.7, "skin"); p.oval(24, 27, 1.7, 1.7, "skin")

    def neck(p):
        body(p)
        p.cos, p.sin = math.cos(math.radians(16)), math.sin(math.radians(16))
        head(p, 1, 1, "shut", "smile")
        p.cos, p.sin = 1, 0

    def reach(p):
        body(p, (7, 12), (33, 12)); head(p, 0, 1, "happy")
        p.limb(8, 22, 7, 14, 1.9, "hood"); p.limb(32, 22, 33, 14, 1.9, "hood")
        p.oval(7, 12, 1.9, 1.9, "skin"); p.oval(33, 12, 1.9, 1.9, "skin")

    def cheer(p):
        body(p, (8, 23), (32, 23), ((14, 1), (26, 1))); head(p, 0, -1, "happy")
        star(p, 3, 8, True); star(p, 36, 6, True); star(p, 3, 28); star(p, 36, 29)

    def sad(p):
        body(p, (13, 33), (27, 33)); head(p, 0, 2, "sad", "sad")
        p.box(26, 22, 1, 3, "tear")

    def sleep(p):
        p.limb(24, 33, 31, 34, 4.4, "hood"); p.box(27, 30, 2, 8, "hoodhi")
        p.oval(35, 36.5, 2.4, 2.3, "boot")
        head(p, -4, 13, "shut", "smile")

    def proud(p):
        body(p, (14, 31), (26, 31)); head(p, eyes="happy"); star(p, 36, 7, True)

    return {
        "idle": make(lambda p: (body(p), head(p))),
        "blink": make(lambda p: (body(p), head(p, eyes="happy"))),
        "call": make(call), "alert": make(alert), "drink": make(drink), "neck": make(neck),
        "reach": make(reach), "cheer": make(cheer), "sad": make(sad), "sleep": make(sleep), "proud": make(proud),
        "walk": make(lambda p: (body(p, (12, 29), (29, 28), ((15, 0), (25, 2))), head(p))),
    }


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "skins/zuzu"
    os.makedirs(out, exist_ok=True)
    frames = {}
    for name, pic in poses().items():
        frames[name] = name + ".png"
        pic.save(os.path.join(out, frames[name]))
    rolls = []
    for i in range(8):
        rolls.append("roll%d.png" % i)
        roll(i * 45).save(os.path.join(out, rolls[i]))
    steps = []
    for i in range(STEPS):
        steps.append("step%d.png" % i)
        step(i).save(os.path.join(out, steps[i]))
    skin = dict(name="Zuzu", author="Himanshu Koshti", license="MIT", size=N, accent="#a565c9",
                frames=frames, roll=rolls, stride=STEPS, steps=steps)
    with open(os.path.join(out, "skin.json"), "w") as f:
        json.dump(skin, f, indent=2)
        f.write("\n")
