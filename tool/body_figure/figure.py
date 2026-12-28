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
        s.ids = np.unique(tris)
        re = -np.ones(s.ids.max() + 1, int)
        re[s.ids] = np.arange(len(s.ids))
        L = re[tris]
        s.seam = re[seam]
        s.face = t2.layout.face
        # seam first, so that the mirrored half can leave it out
        order = np.r_[s.seam, np.setdiff1d(np.arange(len(s.ids)), s.seam)]
        inv = np.empty(len(order), int)
        inv[order] = np.arange(len(order))
        s.ids = s.ids[order]
        s.L = inv[L]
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


def socket(sex):
    """the sculpt's own points in and around the open eye sockets"""
    p = t2.P[sex].astype(float)
    ex, ey, ez, _ = t2.r[sex + "_eye"]
    rho = np.hypot(np.abs(p[:, 0]) - ex, (p[:, 1] - ey) * 1.12)
    return (rho < 1.75) & (p[:, 2] > ez - 6) & (p[:, 2] < ez + 2.6)


def lid(sex, x, y):
    """a closed eye over the drum skin: how far it bulges (cm), and its lash line (0 to 1)"""
    ex, ey, _, _ = t2.r[sex + "_eye"]
    u, v = (np.abs(x) - ex) / 1.75, (y - ey) * 1.12 / 1.75
    r2 = np.clip(u * u + v * v * 1.25, 0, 1)
    line = v + 0.34 - 0.30 * u * u
    lash = np.exp(-((line / 0.08) ** 2)) * ease((0.86 - np.abs(u)) / 0.18)
    return 0.42 * (1 - r2) ** 2, lash


T = Topo()
CFG = dict(
    male=dict(arm=14.5, foot=12.5, toe=14, amp=1.0, rel=1.0),
    female=dict(arm=14, foot=10.2, toe=10, amp=0.45, rel=0.6),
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
    # a calm face: eyes closed
    eye = socket(sex)[ids]
    ph = spread(drum(ph, T.L, eye), T.L, eye)
    ph[eye, 2] += lid(sex, ph[eye, 0], ph[eye, 1])[0]
    calm = T.full(eye * 1.0)
    S = T.full(mu.paint(pm, nm), False)
    p0 = T.full(ph)
    hi = T.full(nh)
    P = p0.copy()
    male = T.full(pm)
    x, y, z = male.T
    ax = np.abs(x)
    y_ = p0[:, 1]
    lab = mu.part(male)
    # a mannequin's plain finish: pelvis and bust smoothed
    pelvis = (
        ease((8.5 - ax) / 4)
        * ease((y - 72) / 4)
        * ease((99 - y) / 4)
        * np.where(z > 0, ease((95 - y) / 5), 1.0)
    )
    P = T.lap(P, P, 26, pelvis)
    if sex == "female":
        kp = mu.NAMES.index("pec")
        bust = ease((S[:, kp] + 2.5) / 2.5) * ease((139 - y) / 5)
        P = T.lap(P, P, 34, bust)
    else:
        # the sculpt's chest has a dent under each collarbone that reads as a stain
        kp = mu.NAMES.index("pec")
        bust = ease((S[:, kp] - 0.4) / 1.6)
        P = T.lap(P, P, 26, bust)
    face = (y > 152) * 1.0
    P = T.lap(P, P, 2, ease((y - 151) / 3) * 0.5)
    hands = ((lab == "arm") & (y < 91)) * 1.0
    feet = (y < 10) * 1.0
    body = np.clip(1 - ease((y - 150) / 5) - ease((92 - y) / 3) * (lab == "arm") - ease((14 - y) / 5), 0, 1)
    # shorts close lower down than the body does
    dn = ease((3.6 - ax) / 2.8) * ease((86 - y) / 5) * ease((y - 74.5) / 4) * (lab != "arm")
    P[:, 1] -= 3.2 * dn
    P = T.lap(P, P, 6, ease((4.5 - ax) / 2) * ease((84 - y) / 4) * ease((y - 70) / 3) * (lab != "arm"))
    n0 = T.normals(P)
    # the sculpt's own forms, stronger
    sm = T.lap(P, P, 22)
    d = ((P - sm) * n0).sum(1)
    d -= T.lap(P, d, 40)
    d = T.lap(P, d, 1)
    detail = np.clip(d, -0.6, 0.6) * body * (1 - pelvis)
    # relief: every muscle a little fuller, a groove at its edge
    if sex == "female":
        S[:, kp] = np.minimum(S[:, kp], (y - (126.2 - 0.12 * (ax - 8))) * 0.8)
    own = S.argmax(1)
    s = S.max(1)
    deep = np.array(
        [max(0.8, np.percentile(S[own == k, k], 97)) if (own == k).any() else 1 for k in range(S.shape[1])]
    )[own]
    name = np.array(mu.NAMES)[own]
    g = np.where(np.char.startswith(name.astype(str), "abs"), 0.62, 0.28)
    g = np.where(np.isin(name, ["pec", "lat", "infra", "trapU", "gmax"]), 0.2, g)
    b = np.where(
        np.char.startswith(name.astype(str), "abs"),
        0.55,
        np.where(
            np.isin(name, ["delt", "rdelt", "bic", "triL", "triM", "gastL", "gastM", "vmed", "vlat", "rfem"]),
            0.34,
            0.2,
        ),
    )
    relief = b * np.sqrt(np.clip(s / deep, 0, 1)) * (s > 0) - g * np.exp(-((s / 0.75) ** 2))
    mid = ease((1.4 - ax) / 1.4) * ease((y - 100) / 4) * ease((124 - y) / 3) * (z > 5)
    relief -= 0.25 * mid
    relief = T.lap(P, relief, 1) * body * (1 - pelvis * 0.8)
    if sex == "female":
        relief *= 1 - 0.8 * bust
    D = c["amp"] * detail * 1.1 + c["rel"] * relief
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
        P = turn(P, lw, fl)
        n_ = turn(n_, lw, lambda q: rotz(q, np.zeros(3), -r(c["leg"])))
        for k in ("elbow", "wrist"):
            J[k] = fa(J[k][None])[0]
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
    keep = (0.75 * (1 - pelvis) * (1 - bust) * (1 - T.lap(P, calm, 1)))[:, None]
    nrm = unit(n1 + (hi - ng) * keep)
    # glow: how much each region covers each vertex, fading at its own edge
    reg = np.array([REGIONS.index(r) + 1 for r in mu.REGION])
    k_ = 0.55
    R = np.stack([k_ * np.log(np.exp(S[:, reg == r] / k_).sum(1)) for r in range(1, 18)], 1)
    ro = R.argmax(1)
    rs = R.max(1)
    W = np.zeros_like(R)
    for r in range(17):
        o = np.delete(R, r, 1).max(1)
        W[:, r] = ease((R[:, r] + 1.25) / 0.8) * ease((R[:, r] - o + 0.55) / 1.1)
    # the crotch stays unpainted; behind, only under the fold, or it cuts into the glutes
    behind = ease((-z - 1) / 4)
    top = 86 - 6.5 * behind
    W *= (1 - ease((ease((7 - ax) / 3) * ease((top - y) / 3) * ease((y - 74) / 2)) * 1.6))[:, None]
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
