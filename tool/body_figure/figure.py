"""Sculpt -> posed, painted, symmetric figure. Everything a BodyMesh needs, per sex."""

import sys, os

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, layout as t2, muscles as mu

fine = np.load(t2.D + "fine.npz")
# The sculpt's face sets that carry muscles: these faces are split in four.
SUB = {1, 8, 11, 12, 15, 16, 18, 19, 20, 21, 23, 24}
# In the order of BodyRegion (lib/body/body_region.dart)
REGIONS = "chest shoulders rearDelts traps lats lowerBack abs obliques biceps triceps forearms glutes quads hamstrings adductors calves shins".split()
ease = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0, 1))


class Topo:
    def __init__(s, all=False):
        fld = np.clip(mu.paint(t2.P["male"].astype(float), fine["male_n"].astype(float)), -0.8, 0.8)
        tris, seam = t2.layout(
            (
                (lambda i: True)
                if all
                else (lambda i: t2.fset[i] in SUB or (t2.fset[i] == 17 and t2.cen[i, 1] < 154))
            ),
            fld,
        )
        face = t2.layout.face
        lips = []
        if not all:
            tris, face, seam, lips = sew_lips(tris, face)
        s.ids = np.unique(tris)
        re = -np.ones(s.ids.max() + 1, int)
        re[s.ids] = np.arange(len(s.ids))
        L = re[tris]
        s.seam = re[seam]
        s.face = face
        # seam first, so that the mirrored half can leave it out
        order = np.r_[s.seam, np.setdiff1d(np.arange(len(s.ids)), s.seam)]
        inv = np.empty(len(order), int)
        inv[order] = np.arange(len(order))
        s.ids = s.ids[order]
        s.L = inv[L]
        # each point of the seam between the lips, and the upper lip's point it takes its colour from
        s.lips = {int(inv[re[a]]): int(inv[re[b]]) for a, b in lips}
        s.ns = len(s.seam)
        s.h = len(s.ids)
        s.half = s.h
        s.mir = np.r_[np.arange(s.ns), s.h + np.arange(s.h - s.ns)]
        s.I = np.concatenate([s.L, s.mir[s.L][:, ::-1]])
        s.V = 2 * s.h - s.ns
        e = np.concatenate([s.I[:, [0, 1]], s.I[:, [1, 2]], s.I[:, [2, 0]]])
        e = np.unique(np.sort(e, 1), axis=0)
        s.e = np.r_[e, e[:, ::-1]]

    def full(s, a, flip=True):
        """half -> whole; vectors have x mirrored"""
        b = a[s.ns :].copy()
        if a.ndim == 2 and flip:
            b[:, 0] *= -1
        return np.concatenate([a, b])

    def lap(s, p, val, it, mask=None, lam=0.6):
        w = 1 / np.maximum(np.linalg.norm(p[s.e[:, 0]] - p[s.e[:, 1]], axis=1), 0.15)
        W = np.bincount(s.e[:, 0], w, s.V)
        v = val.astype(float).copy()
        one = v.ndim == 1
        if one:
            v = v[:, None]
        for _ in range(it):
            a = (
                np.stack([np.bincount(s.e[:, 0], w * v[s.e[:, 1], k], s.V) for k in range(v.shape[1])], 1)
                / W[:, None]
            )
            d = lam * (a - v)
            v += d if mask is None else d * mask[:, None]
        return v[:, 0] if one else v

    def normals(s, p):
        a, b, c = p[s.I[:, 0]], p[s.I[:, 1]], p[s.I[:, 2]]
        f = np.cross(b - a, c - a)
        n = np.zeros_like(p)
        for k in range(3):
            for j in range(3):
                n[:, j] += np.bincount(s.I[:, k], f[:, j], s.V)
        return n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)


unit = lambda n: n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)


def rotz(p, c, a):
    q = p - c
    x = q[:, 0] * np.cos(a) - q[:, 1] * np.sin(a)
    y = q[:, 0] * np.sin(a) + q[:, 1] * np.cos(a)
    return np.stack([x, y, q[:, 2]], 1) + c


def rotx(p, c, a):
    q = p - c
    y = q[:, 1] * np.cos(a) - q[:, 2] * np.sin(a)
    z = q[:, 1] * np.sin(a) + q[:, 2] * np.cos(a)
    return np.stack([q[:, 0], y, z], 1) + c


def roty(p, c, a):
    q = p - c
    x = q[:, 0] * np.cos(a) + q[:, 2] * np.sin(a)
    z = -q[:, 0] * np.sin(a) + q[:, 2] * np.cos(a)
    return np.stack([x, q[:, 1], z], 1) + c


def drum(p, faces, free):
    """[free] points of a surface pulled flat like a drum skin between the others: folds open, nothing overlaps"""
    e = np.concatenate([faces[:, [i, (i + 1) % faces.shape[1]]] for i in range(faces.shape[1])])
    e = e[free[e].any(1)]
    e = np.unique(np.sort(e, 1), axis=0)
    e = np.r_[e, e[:, ::-1]]
    at = np.full(len(p), -1)
    f = np.where(free)[0]
    at[f] = np.arange(len(f))
    e = e[at[e[:, 0]] >= 0]
    a, b = at[e[:, 0]], at[e[:, 1]]
    inner = b >= 0
    deg = np.bincount(a, minlength=len(f)).astype(float)
    out = p.astype(float).copy()
    A = lambda v: deg * v - np.bincount(a[inner], v[b[inner]], len(f))
    for k in range(3):
        rhs = np.bincount(a[~inner], out[e[~inner, 1], k], len(f))
        x = np.full(len(f), rhs.sum() / max(1, (~inner).sum()))
        r = rhs - A(x)
        d = r / deg
        z = r @ d
        for _ in range(4000):
            q = A(d)
            t = z / (d @ q)
            x += t * d
            r -= t * q
            if np.abs(r).max() < 1e-6:
                break
            h = r / deg
            z, old = r @ h, z
            d = h + z / old * d
        out[f, k] = x
    return out


def spread(p, faces, free):
    """a drum skin crowds a deep pocket's points in its middle: the same skin with them spread out"""
    e = np.concatenate([faces[:, [i, (i + 1) % faces.shape[1]]] for i in range(faces.shape[1])])
    e = np.r_[e, e[:, ::-1]]
    e = e[free[e[:, 0]]]
    size = np.bincount(e[:, 0], np.linalg.norm(p[e[:, 0]] - p[e[:, 1]], axis=1), len(p))
    f = np.where(free)[0]
    rim = np.unique(e[~free[e[:, 1]], 1])
    c = p[f[size[f].argmin()], :2]
    polar = lambda i: (np.arctan2(*(p[i, :2] - c).T), np.linalg.norm(p[i, :2] - c, axis=1))
    a, r = polar(rim)
    o = np.argsort(a)
    way, far = polar(f)
    edge = np.interp(way, a[o], r[o], period=2 * np.pi)
    s = np.clip(far / edge, 1e-6, 1)
    q = p.copy()
    q[f, :2] = c + (p[f, :2] - c) * (s ** (SPREAD - 1))[:, None]
    # on the same skin: its depth there, from a small plane through the nearest old points
    known = np.r_[f, rim]
    for i in f:
        d = p[known, :2] - q[i, :2]
        r2 = (d * d).sum(1)
        n = np.argpartition(r2, 14)[:14]
        w = np.exp(-r2[n] / (r2[n].mean() + 1e-12) * 2)
        A = np.c_[np.ones(14), d[n]]
        q[i, 2] = np.linalg.solve((A * w[:, None]).T @ A + np.diag([0, 1e-5, 1e-5]), (A * w[:, None]).T @ p[known[n], 2])[0]
    return q


def soften(p, faces, how, times):
    """points drawn towards their neighbours, [how] (0 to 1) much each"""
    e = np.concatenate([faces[:, [i, (i + 1) % faces.shape[1]]] for i in range(faces.shape[1])])
    e = np.r_[e, e[:, ::-1]]
    e = e[how[e[:, 0]] > 0]
    n = np.maximum(np.bincount(e[:, 0], minlength=len(p)), 1)
    p = p.copy()
    for _ in range(times):
        mean = np.stack([np.bincount(e[:, 0], p[e[:, 1], k], len(p)) for k in range(3)], 1) / n[:, None]
        p += (mean - p) * how[:, None] * 0.7
    return p


SPREAD = 0.4
LIPS = dict(male=156.1, female=156.3)  # where they meet


def fset_mask(inside, but=()):
    """the sculpt's points on the face sets [inside], less those that also touch [but]"""
    n1 = t2.N + t2.E + len(t2.faces)
    a, b = np.zeros(n1, bool), np.zeros(n1, bool)
    for i, q in enumerate(t2.faces):
        fs = int(t2.fset[i])
        if fs not in inside and fs not in but:
            continue
        k = len(q)
        vs = q + [t2.N + t2.ekey[tuple(sorted((q[j], q[(j + 1) % k])))] for j in range(k)] + [t2.N + t2.E + i]
        (a if fs in inside else b)[vs] = True
    return a & ~b


def socket(sex):
    """the sculpt's own points in and around the open eye sockets"""
    p = t2.P[sex].astype(float)
    ex, ey, ez, _ = t2.r[sex + "_eye"]
    rho = np.hypot(np.abs(p[:, 0]) - ex, (p[:, 1] - ey) * 1.12)
    return (rho < 1.75) & (p[:, 2] > ez - 6) & (p[:, 2] < ez + 2.6)


def mouth_bag():
    """the inside of the mouth, up to the lips"""
    return fset_mask({7, 8}, {17, 22})


def ear_mask():
    return fset_mask({4, 5})


def inside_mouth(sex, p, faces, bag):
    """[bag] and everything else the lips close off: their own inner sides, with another part of the lips in
    front, and what lies deeper. One point left out pins the skin over the mouth to the throat"""
    y0 = LIPS[sex]
    near = lambda a, m: (np.abs(a[:, 0]) < 3 + m) & (np.abs(a[:, 1] - y0) < 1.7 + m) & (a[:, 2] > 11)
    t = np.concatenate([faces[:, [0, i, i + 1]] for i in range(1, faces.shape[1] - 1)])
    t = t[near(p, 0.6)[t].all(1)]
    a, u, v = p[t[:, 0]], p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]
    det = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    ok = np.abs(det) > 1e-9
    a, u, v, det = a[ok], u[ok], v[ok], det[ok]
    free = bag.copy()
    for i in np.where(near(p, 0) & ~bag)[0]:
        hit = []
        for dy in (0, 0.2, -0.2):
            ex, ey = max(p[i, 0], 1e-3) - a[:, 0], p[i, 1] + dy - a[:, 1]
            f = (ex * v[:, 1] - ey * v[:, 0]) / det
            g = (u[:, 0] * ey - u[:, 1] * ex) / det
            z = a[:, 2] + f * u[:, 2] + g * v[:, 2]
            hit.append(((f >= 0) & (g >= 0) & (f + g <= 1) & (z > p[i, 2] + 0.35)).any())
        free[i] = hit[0] or hit[1] and hit[2]
    # from outside the head's front inwards, as far as the lips let through
    e = np.concatenate([faces[:, [i, (i + 1) % faces.shape[1]]] for i in range(faces.shape[1])])
    e = np.r_[e, e[:, ::-1]]
    e = e[~free[e].any(1)]
    out = ~free & ~((np.abs(p[:, 0]) < 4.5) & (np.abs(p[:, 1] - 157) < 5) & (p[:, 2] > 3))
    while True:
        new = e[out[e[:, 0]] & ~out[e[:, 1]], 1]
        if not len(new):
            return ~out
        out[new] = True


def close_lips(p, faces, free):
    """the lips joined by a skin with a shallow fold. A drum skin alone gathers in the middle and sinks towards
    the corners of the mouth: only its heights are used. Sideways every point keeps its place, and the depth
    comes from the lips right above and below"""
    e = np.concatenate([faces[:, [i, (i + 1) % faces.shape[1]]] for i in range(faces.shape[1])])
    e = np.r_[e, e[:, ::-1]]
    e = e[free[e[:, 0]]]
    rim = np.unique(e[~free[e[:, 1]], 1])
    f = np.where(free)[0]
    q = drum(p, faces, free)
    own = p[:, 0] * min(1, p[rim, 0].max() / p[f, 0].max())
    x = np.where(free, own, p[:, 0])
    n = np.maximum(np.bincount(e[:, 0], minlength=len(p)), 1)
    for _ in range(60):
        x = np.where(free, 0.3 * own + 0.7 * np.bincount(e[:, 0], x[e[:, 1]], len(p)) / n, x)
    q[f, 0] = x[f]
    w = np.exp(-(((x[f][:, None] - p[rim, 0]) / 0.15) ** 2)) + 1e-12
    q[f, 2] = (w * p[rim, 2]).sum(1) / w.sum(1) - 0.08
    return q


def sew_lips(tris, face):
    """the app's mesh without the inside of the mouth: a strip of triangles joins the lips instead (face -1)"""
    ids = np.unique(tris)
    L = np.searchsorted(ids, tris)
    bag = mouth_bag()[ids]
    free = inside_mouth("male", t2.P["male"][ids].astype(float), L, bag)
    free |= inside_mouth("female", t2.P["female"][ids].astype(float), L, bag)
    keep = ~free[L].any(1)
    edges = lambda t: {(a, b) for x in t.tolist() for a, b in zip(x, x[1:] + x[:1])}
    kept = edges(tris[keep])
    gone = edges(tris[~keep])
    after = {b: a for a, b in kept if (b, a) in gone}
    way = [next(a for a in after if a not in after.values())]
    while way[-1] in after:
        way.append(after[way[-1]])
    assert len(way) == len(after) + 1, "more than one hole"
    p = t2.P["male"]
    far = lambda a, b: np.linalg.norm(p[a] - p[b])
    strip = []
    i, j = 0, len(way) - 1
    while j - i > 1:
        if far(way[i + 1], way[j]) <= far(way[i], way[j - 1]):
            strip.append((way[i], way[i + 1], way[j]))
            i += 1
        else:
            strip.append((way[i], way[j - 1], way[j]))
            j -= 1
    corner = int(np.argmax(p[way, 0]))
    upper = way[: corner + 1] if p[way[0], 1] > p[way[-1], 1] else way[corner:]
    lips = [(a, min(upper, key=lambda b: abs(p[a, 0] - p[b, 0]))) for a in way]
    tris = np.r_[tris[keep], strip]
    count = {}
    for a, b in edges(tris):
        count[(min(a, b), max(a, b))] = count.get((min(a, b), max(a, b)), 0) + 1
    seam = sorted({v for e, c in count.items() if c == 1 for v in e})
    return tris, np.r_[face[keep], np.full(len(strip), -1)], seam, lips


def lid(sex, x, y):
    """a closed eye over the drum skin: how far it bulges (cm), and its lash line (0 to 1)"""
    ex, ey, _, _ = t2.r[sex + "_eye"]
    u, v = (np.abs(x) - ex) / 1.75, (y - ey) * 1.12 / 1.75
    r2 = np.clip(u * u + v * v * 1.25, 0, 1)
    line = v + 0.34 - 0.30 * u * u
    lash = np.exp(-((line / 0.08) ** 2)) * ease((0.86 - np.abs(u)) / 0.18)
    return 0.42 * (1 - r2) ** 2, lash


def turned(p, c, axis, a):
    """points [p] turned about an axis through [c], by an angle each"""
    u = axis / np.linalg.norm(axis)
    q = p - c
    k, s = np.cos(a)[:, None], np.sin(a)[:, None]
    return c + q * k + np.cross(u[None], q) * s + u[None] * (q @ u)[:, None] * (1 - k)


# per finger: the face sets of its three bones, how far each joint bends (degrees), and how far it closes up (cm)
FINGERS = [
    (({76}, {77}, {78, 79}), (11, 15, 11), -0.35),
    (({72}, {73}, {74, 75}), (15, 19, 13), -0.15),
    (({68}, {69}, {70, 71}), (19, 23, 15), 0.10),
    (({64}, {65}, {66, 67}), (23, 26, 16), 0.45),
]


def curl_hands(p, ids):
    """the sculpt's splayed fingers at rest. Worked out on the left hand, then mirrored"""
    out = p.copy()

    def on(sets):
        w = np.zeros(len(p))
        w[: T.h] = fset_mask(sets)[ids]
        return w

    for (a, b, c), (d1, d2, d3), close in FINGERS:
        w = np.clip(T.lap(out, on(a | b | c), 2), 0, 1)
        out[:, 2] += close * w * np.clip((85 - out[:, 1]) / 8, 0, 1)
        across = (0.08, 0.05, 1.0)
        pivots = [out[on(k) > 0.5].mean(0) for k in (a, b, c)]
        for at, up, moves, deg in zip(pivots, ((-0.3, 1.4, 0), (-0.2, 1.1, 0), (-0.15, 0.8, 0)), (a | b | c, b | c, c), (d1, d2, d3)):
            out = turned(out, at + up, np.array(across), -np.radians(deg) * np.clip(T.lap(out, on(moves), 2), 0, 1))
    along = (0.1, 0.92, -0.35)
    pivots = [out[on({k}) > 0.5].mean(0) for k in (80, 82)]
    for at, up, moves, deg in zip(pivots, ((0, 1.0, -0.8), (0, 0.6, -0.5)), ({80, 81, 82, 83}, {82, 83}), (14, 15)):
        out = turned(out, at + up, np.array(along), -np.radians(deg) * np.clip(T.lap(out, on(moves), 2), 0, 1))
    out[T.h :] = out[T.ns : T.h] * [-1, 1, 1]
    return out


def arch(x, y, cx, cy, rx, ry):
    """cm outside a hole with a rounded bottom: half an ellipse, straight up from [cy]"""
    u, v = (x - cx) / rx, np.minimum(y - cy, 0) / ry
    g = np.hypot(u, v)
    far = (g - 1) * rx
    return np.where(g < 0.3, far, (g - 1) * g / (np.hypot(u / rx, v / ry) + 1e-9))


def clothes(sex, p, arm):
    """the shorts, and her bra, on the posed figure, in cm: how far inside the cloth, how far inside its elastic
    bands, and how far from the hems' stitches. No edge may follow the arm's weight: it is only as fine as the
    coarse mesh, and frays"""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    back = ease((1 - z) / 6)
    top = 95.8 + 1.8 * back - 0.9 * (1 - back) * ease(1 - x / 10)
    leg = (73.2 if sex == "female" else 71.4) + 0.08 * x
    cloth = np.where(arm > 0.35, -9.0, np.minimum(top - y, y - leg))
    band = 3.0 - (top - y)
    hem = y - leg - 1.15
    if sex == "female":
        low = 119.5
        neck = arch(x, y, 0, 144.5, 8.4, 8.5 + 3.6 * ease((z + 1.2) / 4.5))
        # the armhole stops 2 cm under the fold of the armpit; below it the cloth goes all the way round
        side = arch(np.minimum(x, 15.2), y, 15.2, 139.0, 3.9, 13.4)
        bra = np.minimum(np.minimum(y - low, neck), side)
        bra = np.where((y > 150) | (y < 127) & (arm > 0.35), -9.0, bra)
        cloth = np.maximum(cloth, bra)
        band = np.where(y > 108, 2.3 - (y - low), band)
    return cloth, band, hem


def under_bust(S, p):
    """her chest muscle ends at the bust's fold, not where his does"""
    k = mu.NAMES.index("pec")
    S[:, k] = np.minimum(S[:, k], (p[:, 1] - (126.2 - 0.12 * (np.abs(p[:, 0]) - 8))) * 0.8)


def by_region(S):
    """distance inside each of the app's 17 areas, from that inside each muscle"""
    k = 0.55
    reg = np.array([REGIONS.index(r) for r in mu.REGION])
    return np.stack([k * np.log(np.exp(S[:, reg == r] / k).sum(1)) for r in range(17)], 1)


def crotch(p, more=0.0):
    """where no muscle is painted: behind, only under the fold, or it cuts into the glutes"""
    ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    top = 86 - 6.5 * ease((-z - 1) / 4) + more
    return ease((ease((7 + more - ax) / 3) * ease((top - y) / 3) * ease((y - 74 + more) / 2)) * 1.6)


T = Topo()
CFG = dict(
    male=dict(arm=13.5, foot=12.0, toe=10, amp=0.90, rel=0.42),
    female=dict(arm=12.5, foot=10.0, toe=8, amp=0.45, rel=0.28),
)


def bake(sex, define=1.0, posed=True):
    c = dict(CFG[sex])
    ids = T.ids
    ph = t2.P[sex][ids].astype(float)
    nh = fine[sex + "_n"][ids].astype(float)
    ph[: T.ns, 0] = 0
    nh[: T.ns, 0] = 0
    nh = unit(nh)
    pm = t2.P["male"][ids].astype(float)
    nm = fine["male_n"][ids].astype(float)
    # a calm face: eyes and mouth closed
    eye = socket(sex)[ids]
    mouth = np.zeros(len(ids), bool)
    if not T.lips:
        mouth = inside_mouth(sex, ph, T.L, mouth_bag()[ids])
    ear = ear_mask()[ids]
    ph = spread(drum(ph, T.L, eye), T.L, eye)
    if not T.lips:
        ph = close_lips(ph, T.L, mouth)
    ph[: T.ns, 0] = 0
    calm = T.full((eye | mouth | ear) * 1.0)
    S = T.full(mu.paint(pm, nm), False)
    p0 = T.full(ph)
    hi = T.full(nh)
    P = p0.copy()
    male = T.full(pm)
    x, y, z = male.T
    ax = np.abs(x)
    y_ = p0[:, 1]
    lab = mu.part(male)
    lips = mouth * 1.0
    lips[list(T.lips)] = 1
    lips = T.full(lips)
    P = T.lap(P, P, 14, T.full(eye * 1.0))
    P = T.lap(P, P, 3, np.clip(T.lap(P, lips, 1) * 1.5, 0, 1))
    P = T.lap(P, P, 8, T.full(ear * 1.0) * 0.7)
    # the whole face a little simpler
    P = T.lap(P, P, 6, ease((y - 151.5) / 3.0) * 0.45)
    P[:, 2] += T.full(lid(sex, P[: T.h, 0], P[: T.h, 1])[0] * eye)
    # a mannequin's plain finish: pelvis and bust smoothed
    pelvis = (
        ease((8.0 - ax) / 3.8)
        * ease((y - 73) / 4)
        * ease((98 - y) / 4)
        * np.where(z > 0, ease((94 - y) / 5), 1.0)
    )
    P = T.lap(P, P, 16, pelvis)
    if sex == "female":
        kp = mu.NAMES.index("pec")
        bust = ease((S[:, kp] + 1.8) / 2.2) * ease((136 - y) / 4) * ease((y - 120) / 3)
        P = T.lap(P, P, 10, bust)
    else:
        kp = mu.NAMES.index("pec")
        bust = ease((S[:, kp] - 0.5) / 1.5) * ease((y - 134) / 4)
        P = T.lap(P, P, 8, bust)
    hands = ((lab == "arm") & (y < 91)) * 1.0
    feet = (y < 10) * 1.0
    body = np.clip(1 - ease((y - 150) / 5) - ease((92 - y) / 3) * (lab == "arm") - ease((14 - y) / 5), 0, 1)
    # shorts close lower down than the body does
    dn = ease((3.2 - ax) / 2.4) * ease((84.5 - y) / 4.5) * ease((y - 75.0) / 3.5) * (lab != "arm")
    P[:, 1] -= 1.05 * dn
    P = T.lap(P, P, 5, ease((4.2 - ax) / 2.0) * ease((83.5 - y) / 4) * ease((y - 71.5) / 3) * (lab != "arm"))
    n0 = T.normals(P)
    # the sculpt's own forms
    sm = T.lap(P, P, 22)
    d = ((P - sm) * n0).sum(1)
    d -= T.lap(P, d, 40)
    d = T.lap(P, d, 1)
    detail = np.clip(d, -0.55, 0.55) * body * (1 - pelvis)
    # relief: every muscle a little fuller, a soft groove at its edge
    if sex == "female":
        under_bust(S, male)
    own = S.argmax(1)
    s = S.max(1)
    deep = np.array(
        [max(0.8, np.percentile(S[own == k, k], 97)) if (own == k).any() else 1 for k in range(S.shape[1])]
    )[own]
    name = np.array(mu.NAMES)[own]
    g = np.where(np.char.startswith(name.astype(str), "abs"), 0.24, 0.14)
    g = np.where(np.isin(name, ["pec", "lat", "infra", "trapU", "gmax"]), 0.10, g)
    b = np.where(
        np.char.startswith(name.astype(str), "abs"),
        0.28,
        np.where(
            np.isin(name, ["delt", "rdelt", "bic", "triL", "triM", "gastL", "gastM", "vmed", "vlat", "rfem"]),
            0.22,
            0.14,
        ),
    )
    relief = b * np.sqrt(np.clip(s / deep, 0, 1)) * (s > 0) - g * np.exp(-((s / 1.15) ** 2))
    mid = ease((1.4 - ax) / 1.4) * ease((y - 100) / 4) * ease((124 - y) / 3) * (z > 5)
    relief -= 0.14 * mid
    relief = T.lap(P, relief, 4) * body * (1 - pelvis * 0.8)
    if sex == "female":
        relief *= 1 - 0.75 * bust
    D = c["amp"] * detail * 1.0 + c["rel"] * relief
    # which bones move each vertex
    aw = ((ax > 17.6 + np.interp(y, [131, 145], [0.9, -1.0])) & (y >= 131) | (lab == "arm")) * 1.0
    aw = T.lap(P, aw, 30)
    aw = np.where((lab == "arm") & (y < 120), 1.0, aw)
    lw = (y < 76.5 + ax * 0.2) * (lab != "arm") * 1.0
    lw = T.lap(P, lw, 9) * (lab != "arm") * ease((86.3 - y) / 3)
    lw = np.where(y < 68, np.where(lab == "arm", 0, 1.0), lw)
    left = np.r_[np.ones(T.h, bool), np.zeros(T.V - T.h, bool)]
    J = {}
    mean = lambda m: P[m & left].mean(0)
    J["shoulder"] = mean((aw > 0.35) & (aw < 0.65) & (y > 128))
    J["elbow"] = mean((lab == "arm") & (np.abs(y - (113.5 + (ax - 29) * 0.45)) < 1.5))
    J["wrist"] = mean((lab == "arm") & (np.abs(y - (92 + (ax - 39) * 0.45)) < 1.2))
    J["hip"] = mean((lw > 0.35) & (lw < 0.65) & (ax > 3))
    J["knee"] = mean((lab != "arm") & (np.abs(y - 48) < 1.5))
    J["ankle"] = mean(np.abs(y - 9.5) < 1.2)
    if posed:
        P = curl_hands(P, ids)
        sg = np.where(left, 1, -1.0)

        def turn(P, w, f):  # f works on the left side
            Q = P.copy()
            Q[:, 0] *= sg
            R = f(Q)
            R[:, 0] *= sg
            return P * (1 - w[:, None]) + R * w[:, None]

        r = np.radians
        el = J["elbow"] - J["shoulder"]
        now = np.degrees(np.arctan2(el[0], -el[1]))
        c["arm"] = now - c["arm"] if c["arm"] > 12 else c["arm"]
        h, a = J["hip"], J["ankle"]
        c["leg"] = np.degrees(
            np.arctan2(a[0] - h[0], h[1] - a[1]) - np.arctan2(c["foot"] - h[0], h[1] - a[1])
        )
        print(sex, "arm hung at %.1f, turned %.1f; legs turned %.1f" % (now, c["arm"], c["leg"]))
        fa = lambda q: rotz(q, J["shoulder"], -r(c["arm"]))
        fl = lambda q: rotz(q, J["hip"], -r(c["leg"]))
        P = turn(P, aw, fa)
        n_ = turn(hi, aw, lambda q: rotz(q, np.zeros(3), -r(c["arm"])))
        for k in ("elbow", "wrist"):
            J[k] = fa(J[k][None])[0]
        # the elbows 5 degrees bent
        fw_el = ease((J["elbow"][1] - P[:, 1] + 3.0) / 7.0) * (aw > 0.85)
        bend = lambda q, o: rotx(q, o, r(5.0))
        P = turn(P, fw_el, lambda q: bend(q, J["elbow"]))
        n_ = turn(n_, fw_el, lambda q: bend(q, np.zeros(3)))
        J["wrist"] = bend(J["wrist"][None], J["elbow"])[0]
        P = turn(P, lw, fl)
        n_ = turn(n_, lw, lambda q: rotz(q, np.zeros(3), -r(c["leg"])))
        for k in ("knee", "ankle"):
            J[k] = fl(J[k][None])[0]
        # feet: level again, and turned in
        fw = ease((13 - P[:, 1]) / 7)
        P = turn(P, fw, lambda q: rotz(q, J["ankle"], r(c["leg"])))
        n_ = turn(n_, fw, lambda q: rotz(q, np.zeros(3), r(c["leg"])))
        tw = ease((40 - P[:, 1]) / 34)
        a = r(c["toe"])

        def sp(P, o):
            Q = P.copy()
            Q[:, 0] *= sg
            q = Q - o
            A = a * tw
            R = (
                np.stack(
                    [
                        q[:, 0] * np.cos(A) - q[:, 2] * np.sin(A),
                        q[:, 1],
                        q[:, 0] * np.sin(A) + q[:, 2] * np.cos(A),
                    ],
                    1,
                )
                + o
            )
            R[:, 0] *= sg
            return R

        P = sp(P, np.array([J["ankle"][0], 0, J["ankle"][2]]))
        n_ = sp(n_, np.zeros(3))
        hi = unit(n_)
    lo = P[:, 1].min()
    top_ = P[:, 1].max()
    k = 175 / (top_ - lo)
    P = (P - [0, lo, 0]) * k
    D = D * k
    J = {a: (b - [0, lo, 0]) * k for a, b in J.items()}
    ng = T.normals(P)
    Q = P + ng * (D * define)[:, None]
    n1 = T.normals(Q)
    # the sculpt's fine normals, but not on the head: its forms were smoothed
    head_calm = ease((y - 151.0) / 3.5)
    keep = (0.78 * (1 - pelvis * 0.8) * (1 - bust * 0.5) * (1 - T.lap(P, calm, 1)) * (1 - head_calm * 0.85))[:, None]
    nrm = unit(n1 + (hi - ng) * keep)
    # glow: how much each region covers each vertex, fading at its own edge
    R = by_region(S)
    ro = R.argmax(1)
    rs = R.max(1)
    W = np.zeros_like(R)
    for r in range(17):
        o = np.delete(R, r, 1).max(1)
        # this fades across whole triangles: studio.py paints no red where it is below 1
        W[:, r] = ease((R[:, r] + 1.25) / 0.8) * ease((R[:, r] - o + 0.55) / 1.1)
    W *= (1 - crotch(male))[:, None]
    W[W < 0.02] = 0
    core = ease((s / deep) / 1.0) * (s > 0)
    core = T.lap(P, core, 2)
    region = np.where(rs > -1.0, ro + 1, 0)
    heat = W.max(1)
    ao = T.full(fine[sex + "_ao"][ids])
    cav = T.full(fine[sex + "_cav"][ids])
    cav = np.where(y > 150, cav * 0.5, cav) * (1 - pelvis)
    occ = np.clip((ao - 0.12) / 0.72, 0, 1)
    occ = T.lap(P, occ, 1)
    edge = np.exp(-((s / 0.55) ** 2)) * body * np.where(s < 0, ease((s + 1.2) / 1.2), 1)
    line = np.clip(cav * 3.2, 0, 0.75)
    fib = np.clip(1 - np.maximum(line, edge * 0.5 * (c["rel"] * 0.5 + 0.5)), 0, 1)
    return dict(
        pos=Q,
        nrm=nrm,
        idx=T.I,
        region=region,
        heatw=heat,
        W=W,
        core=core,
        occ=occ,
        fibre=fib,
        base=P,
        define=D,
        arm=aw,
        leg=lw,
        joints=J,
        raw_low=lo,
        raw_top=top_,
        own=own,
        s=s,
        hi=hi,
    )
