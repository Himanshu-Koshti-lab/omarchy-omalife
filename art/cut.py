"""Cut an AI-generated sprite sheet into crisp, pixel-exact frames.

The generator draws pixel art scaled up (about 8 screen pixels per art pixel)
with soft glows and anti-aliased seams. This script:

1. splits the sheet into a cols x rows grid,
2. finds the art-pixel size and grid phase that best explain each cell,
3. samples one colour per art pixel (median of the block centre),
4. drops glow/haze (low alpha) and snaps colours to a small shared palette,
5. writes every frame on one shared canvas, feet on the same baseline.

Usage: python art/cut.py SHEET OUTDIR name1,name2,... [--cols 4 --rows 3]
"""
import argparse
import json
import os

import numpy as np
from PIL import Image


def best_grid(block, sizes=range(7, 11)):
    """Return (size, ox, oy) minimising colour variance inside art pixels."""
    rgb = block[..., :3].astype(float)
    best = None
    for s in sizes:
        for ox in range(s):
            for oy in range(s):
                h = (rgb.shape[0] - oy) // s
                w = (rgb.shape[1] - ox) // s
                if h < 4 or w < 4:
                    continue
                c = rgb[oy:oy + h * s, ox:ox + w * s].reshape(h, s, w, s, 3)
                v = c.var(axis=(1, 3)).mean()
                if best is None or v < best[0]:
                    best = (v, s, ox, oy)
    return best[1], best[2], best[3]


def sample(block, s, ox, oy):
    h = (block.shape[0] - oy) // s
    w = (block.shape[1] - ox) // s
    out = np.zeros((h, w, 4), np.uint8)
    m = max(1, s // 4)
    for y in range(h):
        for x in range(w):
            cy, cx = oy + y * s + s // 2, ox + x * s + s // 2
            patch = block[cy - m:cy + m + 1, cx - m:cx + m + 1].reshape(-1, 4)
            out[y, x] = np.median(patch, axis=0)
    return out


def palette_of(frames, k=16):
    px = np.concatenate([f[f[..., 3] > 0][:, :3] for f in frames]).astype(float)
    # simple k-means, deterministic start from the most common colours
    uniq, counts = np.unique((px // 8).astype(int), axis=0, return_counts=True)
    order = np.argsort(-counts)
    centres = (uniq[order[:k]] * 8 + 4).astype(float)
    for _ in range(20):
        d = ((px[:, None, :] - centres[None]) ** 2).sum(2)
        lab = d.argmin(1)
        for i in range(len(centres)):
            sel = px[lab == i]
            if len(sel):
                centres[i] = sel.mean(0)
    return np.round(centres).astype(np.uint8)


def snap(frame, pal):
    out = frame.copy()
    m = out[..., 3] > 0
    px = out[m][:, :3].astype(float)
    d = ((px[:, None, :] - pal[None].astype(float)) ** 2).sum(2)
    out[m, :3] = pal[d.argmin(1)]
    out[m, 3] = 255
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("outdir")
    ap.add_argument("names")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--rows", type=int, default=3)
    ap.add_argument("--alpha", type=int, default=170)
    ap.add_argument("--colors", type=int, default=16)
    ap.add_argument("--canvas", type=int, default=0, help="square canvas size in art px (0 = fit)")
    args = ap.parse_args()

    names = args.names.split(",")
    im = np.array(Image.open(args.sheet).convert("RGBA"))
    H, W = im.shape[:2]
    ch, cw = H // args.rows, W // args.cols
    frames = []
    for i, name in enumerate(names):
        if name in ("", "-"):
            frames.append(None)
            continue
        r, c = divmod(i, args.cols)
        cell = im[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw].copy()
        cell[cell[..., 3] < args.alpha] = 0
        ys, xs = np.nonzero(cell[..., 3])
        cell = cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        s, ox, oy = best_grid(cell)
        f = sample(cell, s, ox, oy)
        f[f[..., 3] < args.alpha] = 0
        # trim
        ys, xs = np.nonzero(f[..., 3])
        f = f[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        frames.append(f)
        print(f"{name}: grid {s}px, art {f.shape[1]}x{f.shape[0]}")

    real = [f for f in frames if f is not None]
    pal = palette_of(real, args.colors)
    size = args.canvas or (max(max(f.shape[:2]) for f in real) + 2)
    os.makedirs(args.outdir, exist_ok=True)
    meta = {}
    for name, f in zip(names, frames):
        if f is None:
            continue
        f = snap(f, pal)
        canvas = np.zeros((size, size, 4), np.uint8)
        h, w = f.shape[:2]
        x0 = (size - w) // 2
        y0 = size - 1 - h          # one row of air under the feet
        canvas[y0:y0 + h, x0:x0 + w] = f
        Image.fromarray(canvas).save(os.path.join(args.outdir, name + ".png"))
        meta[name] = {"w": int(w), "h": int(h)}
    print(json.dumps({"canvas": size, "frames": meta}))


if __name__ == "__main__":
    main()
