"""The clean bakes as one picture per figure: at rest on the left, worked on the right."""

import numpy as np, os, sys
from PIL import Image, ImageFilter

B = os.environ["BODY_BUILD"] + "/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "body", "")
enc = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 1e-9, None) ** (1 / 2.4) - 0.055)


GAIN = 1.6  # exposure: the resting body peaks at a mid clay, so the app's lamps have room above it


def grow(a, m, it):
    # the islands' edges carried outwards, so that smaller copies never mix in the empty part
    for _ in range(it):
        s = np.zeros_like(a)
        w = np.zeros(m.shape)
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            s += np.roll(a * m[..., None], (dy, dx), (0, 1))
            w += np.roll(m, (dy, dx), (0, 1))
        new = (m == 0) & (w > 0)
        a = np.where(new[..., None], s / np.maximum(w, 1)[..., None], a)
        m = np.where(new, 1.0, m)
    return a, m


for f in sys.argv[1:]:
    sex, soft = f.split("_")
    light = np.load(B + f"light_{f}.npy").astype(float)
    light /= np.percentile(light[light.sum(2) > 0.3].mean(1), 97)
    light = 0.10 + 0.90 * light**1.3  # no crease goes black: the lips, the ears
    t = []
    for k in ("neutral", "worked"):
        col = np.load(B + f"col_{sex}_{k}_{soft}.npy").astype(float)
        m = (col[..., 3] > 0) * 1.0
        a = col[..., :3]
        if len(light) != len(a):
            r = len(a) // len(light)
            a = a * light.repeat(r, 0).repeat(r, 1)
        else:
            a = a * light
        n = len(a) // 1024
        w = m.reshape(1024, n, 1024, n).sum((1, 3))
        a = (a * m[..., None]).reshape(1024, n, 1024, n, 3).sum((1, 3)) / np.maximum(w, 1)[..., None]
        a, _ = grow(a, (w > 0) * 1.0, 24)
        t.append(np.clip(enc(a * GAIN), 0, 1))
    im = Image.fromarray((np.concatenate(t, 1) * 255 + 0.5).astype(np.uint8))
    # a hole of a few pixels, such as a navel, reads as a speck of dirt at this size
    px = np.asarray(im).astype(float)
    around = np.asarray(im.filter(ImageFilter.MedianFilter(13))).astype(float)
    hole = (px.sum(2) < 0.72 * around.sum(2)) & (around[..., 2] > 90)
    im = Image.fromarray(np.where(hole[..., None], around, px).astype(np.uint8))
    p = OUT + f"{sex}_{soft}.webp"
    im.save(p, quality=90, method=6)
    print(p, os.path.getsize(p) // 1024, "KB")
