"""Writes assets/body/<sex>.bin, read by lib/body/body_template.dart."""

from figure import *
import struct, zlib

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "body", "")
os.makedirs(OUT, exist_ok=True)
TAPE = dict(
    male=dict(neck=151.5, tilt=0.3, chest=127, waist=105, hips=87, thigh=74, calf=35, arm=14),
    female=dict(neck=151.5, tilt=0.3, chest=127, waist=111, hips=87, thigh=74.5, calf=35, arm=14.5),
)
# where the texture's islands meet, a point is drawn once per island
u = np.load(t2.D + "uv1.npz")
UV = {
    (f, v): tuple(np.round(np.array([x[0], 1 - x[1]]) * 65535).astype(int))
    for f, v, x in zip(u["face"].tolist(), u["vert"].tolist(), u["uv"].tolist())
}

# the strip between the lips (face -1) takes the upper lip's colour: the picture has none for it
outer = {}
for tri, f in zip(T.L.tolist(), T.face.tolist()):
    for p in tri:
        if f >= 0:
            outer.setdefault(p, UV[(f, int(T.ids[p]))])
first = {}
extra = []
uvs = [None] * T.h
D_ = T.L.copy()
for t, (tri, f) in enumerate(zip(T.L.tolist(), T.face.tolist())):
    for c, p in enumerate(tri):
        q = UV[(f, int(T.ids[p]))] if f >= 0 else outer[T.lips[p]]
        k = (p, q[0] // 24, q[1] // 24)
        if k not in first:
            if uvs[p] is None:
                uvs[p] = q
                first[k] = p
            else:
                first[k] = T.h + len(extra)
                extra.append(p)
                uvs.append(q)
        D_[t, c] = first[k]
src = np.r_[np.arange(T.h), extra].astype(int)
for sex in ("male", "female"):
    m = bake(sex, 1.0)
    h = T.h
    base = m["base"]
    ng = T.normals(base)
    q = m["pos"]
    nq = T.normals(q)
    show = unit(ng + (m["nrm"] - nq))
    W = m["W"]
    g = []
    for r in range(17):
        t = D_[(W[src[D_]][:, :, r] > 0).any(1)]
        g += [(int(v), r, int(round(W[src[v], r] * 255))) for v in np.unique(t)]
    J = m["joints"]
    f = [
        *J["shoulder"],
        *J["elbow"],
        *J["wrist"],
        *J["hip"],
        *J["knee"],
        *J["ankle"],
        *[TAPE[sex][k] for k in ("neck", "tilt", "chest", "waist", "hips", "thigh", "calf", "arm")],
    ]
    u8 = lambda a: np.clip(np.round(a[:h] * 255), 0, 255).astype(np.uint8).tobytes()
    b = (
        struct.pack("<4sHHHHHH", b"PLB2", h, T.ns, len(extra), len(D_), len(g), len(f))
        + np.array(f, "<f4").tobytes()
        + D_.astype("<u2").tobytes()
        + np.array(extra, "<u2").tobytes()
    )
    b += (
        np.round(base[:h] * 100).astype("<i2").tobytes()
        + np.array(uvs).astype("<u2").tobytes()
        + np.array([x[0] for x in g], "<u2").tobytes()
    )
    b += (
        np.clip(np.round(show[:h] * 127), -127, 127).astype(np.int8).tobytes()
        + np.clip(np.round(m["define"][:h] * 80), -127, 127).astype(np.int8).tobytes()
        + u8(m["arm"])
        + u8(m["leg"])
        + m["region"][:h].astype(np.uint8).tobytes()
        + bytes(x[1] for x in g)
        + bytes(x[2] for x in g)
    )
    open(OUT + sex + ".bin", "wb").write(b)
    print(
        sex,
        "points",
        h,
        "extra",
        len(extra),
        "drawn",
        2 * len(src) - T.ns,
        "patches",
        2 * len(g) - sum(x[0] < T.ns for x in g),
        "bytes",
        len(b),
        "zipped",
        len(zlib.compress(b, 9)),
    )
