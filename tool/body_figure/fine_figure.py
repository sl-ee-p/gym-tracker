"""The fine sculpt in the app's pose, with relief, fibre directions and masks. Left half only."""

import sys
import figure as bk
from figure import *

F = dict(
    pec=("fan", (19.5, 133, 3)),
    delt=("fan", (26.8, 125.5, 0)),
    rdelt=("fan", (26.8, 125.5, -1)),
    trapU=("fan", (17.5, 144.5, -1)),
    trapM=("fan", (12.5, 142, -9)),
    infra=("fan", (21, 137, -4)),
    lat=("fan", (19.5, 132, -3)),
    erect=("line", (3, 96, -7), (3, 118, -9)),
    abs1=("line", (4, 84, 9), (4, 122, 12)),
    abs2=("line", (4, 84, 9), (4, 122, 12)),
    abs3=("line", (4, 84, 9), (4, 122, 12)),
    abs4=("line", (3, 84, 9), (4, 122, 12)),
    serr=("line", (9, 116, 10), (15, 126, 2)),
    obl=("line", (8, 98, 10), (15, 114, 2)),
    gmed=("fan", (18, 85, 0)),
    gmax=("line", (3, 95, -9), (18, 79, -3)),
    rfem=("line", (12, 88, 8), (14, 52, 6)),
    vlat=("line", (18.5, 86, 2), (15.5, 50, 5)),
    vmed=("fan", (13, 48, 6)),
    add=("fan", (3, 85, 4)),
    bfem=("line", (12, 79, -6), (17.5, 49, -4)),
    semi=("line", (9, 79, -6), (8.5, 48, -3)),
    gastL=("line", (18.5, 46, -6), (17.5, 22, -8)),
    gastM=("line", (13.5, 46, -6), (16, 22, -8)),
    sol=("fan", (17.2, 8, -9)),
    tib=("line", (17, 43, 1), (16.8, 12, 0)),
    per=("line", (19.5, 43, -3), (19, 12, -5)),
    bic=("line", (20.5, 131, 3), (28.5, 114, 3)),
    brach=("line", (25.5, 128, 1), (31, 116, 2)),
    triL=("fan", (30.5, 115.5, -4.5)),
    triM=("fan", (29, 114.5, -4.5)),
    brad=("line", (30.6, 118, 1), (40, 95, 7)),
    flex=("fan", (38.5, 90, 6.5)),
    ext=("fan", (40, 90, 5)),
)


def build(sex, define=1.0):
    q = np.load(t2.D + "interp.npz")
    bk.T = T = Topo(True)
    m = bake(sex, define)
    n1 = t2.N + t2.E + len(t2.faces)
    at = -np.ones(n1, int)
    at[T.ids] = np.arange(T.h)
    quads, quv = (q["quads"], q["quv"]) if sex == "male" else (q["fquads"], q["fquv"])
    Tr, W = q[sex + "_T"], q[sex + "_W"].astype(float)
    Tm, Wm = q["male_T"], q["male_W"].astype(float)
    hb = t2.r[sex + "_hi"].astype(float)
    keep = hb[quads].mean(1)[:, 0] > 0
    quads, quv = quads[keep], quv[keep]
    ids = np.unique(quads)
    re = -np.ones(len(hb), int)
    re[ids] = np.arange(len(ids))
    quads = re[quads]
    Tr, W = Tr[ids], W[ids]
    bind = t2.P[sex].astype(float)
    nb = fine[sex + "_n"].astype(float)
    # a corner of the other half: stay on the seam
    ok = at[Tr] >= 0
    W = np.where(ok, W, 0)
    W /= W.sum(1, keepdims=True) + 1e-9
    A = np.where(ok, at[Tr], 0)
    ip = lambda a: (a[A] * (W[..., None] if a.ndim == 2 else W)).sum(1)
    pb = (bind[Tr] * W[..., None]).sum(1)
    off = ((hb[ids] - pb) * unit((nb[Tr] * W[..., None]).sum(1))).sum(1)
    pos, ng = m["pos"], T.normals(m["pos"])
    smooth = np.abs(m["base"] - 0).sum(1) * 0
    H = ip(pos) + unit(ip(ng)) * np.clip(off, -0.4, 0.4)[:, None]
    # eyes closed, as in bake()
    k = 175 / (m["raw_top"] - m["raw_low"])
    eye = (socket(sex)[Tr] * W).sum(1) > 0.5
    H = spread(drum(H, quads, eye), quads, eye)
    swell, lash = lid(sex, H[:, 0] / k, H[:, 1] / k + m["raw_low"])
    lash = lash * eye
    H[:, 2] += swell * eye * k
    b = hb[ids]
    ex, ey, ez, _ = t2.r[sex + "_eye"]
    rim = np.hypot(b[:, 0] - ex, (b[:, 1] - ey) * 1.12)
    front = (b[:, 2] > ez - 6) & (b[:, 2] < ez + 2.6)
    H = soften(H, quads, np.where(eye, ease((np.hypot(H[:, 0] / k - ex, H[:, 1] / k + m["raw_low"] - ey) - 1) / 0.5), ease((2.15 - rim) / 0.35) * front), 60)
    H[:, 2] -= 0.05 * lash * k
    # male bind position of every fine vertex, where the muscles were traced
    if sex == "male":
        mb = hb[ids]
    else:
        mb = (t2.P["male"].astype(float)[Tr] * W[..., None]).sum(1)
    mn = unit((fine["male_n"].astype(float)[Tr] * W[..., None]).sum(1))
    S = mu.paint(mb, mn)
    own = S.argmax(1)
    s = S.max(1)
    fib = np.zeros(len(mb))
    alo = np.zeros(len(mb))
    for k, name in enumerate(mu.NAMES):
        g = own == k
        if not g.any():
            continue
        p = mb[g]
        core = g & (s > 0.3)
        mp = mb[core].mean(0)
        nm = unit(mn[core].mean(0)[None])[0]
        f = F[name]
        if f[0] == "fan":
            c = np.array(f[1], float)
            d = p - c
            ax = mp - c
            ax -= nm * (ax @ nm)
            ax /= np.linalg.norm(ax)
            sd = np.cross(nm, ax)
            R = np.median(np.linalg.norm(d, axis=1))
            fib[g] = np.arctan2(d @ sd, d @ ax) * R * 1.0
            alo[g] = np.linalg.norm(d, axis=1)
        else:
            a, b = np.array(f[1], float), np.array(f[2], float)
            u = (b - a) / np.linalg.norm(b - a)
            nn = nm - u * (nm @ u)
            nn /= np.linalg.norm(nn)
            sd = np.cross(u, nn)
            c = mp - nn * 5
            d = p - c
            fib[g] = np.arctan2(d @ sd, d @ nn) * 5.0
            alo[g] = d @ u
    R = np.stack([ip(m["W"][:, r]) for r in range(17)], 1)
    return dict(
        pos=H,
        quads=quads,
        uv=quv,
        s=s,
        own=own,
        fib=fib,
        along=alo,
        W=R,
        mb=mb,
        occ=ip(m["occ"]),
        arm=ip(m["arm"]),
        lash=lash,
    )


if __name__ == "__main__":
    for sex, soft in [(a, b) for a in ("male", "female") for b in (0, 1)]:
        h = build(sex, -0.45 if soft else 1.0)
        np.savez(
            t2.D + f'hi_{sex}{"_soft" if soft else ""}.npz',
            **{
                k: (
                    v.astype(np.float32)
                    if v.dtype == float
                    else v.astype(np.int32) if v.dtype != np.float32 else v
                )
                for k, v in h.items()
            },
        )
        print(sex, len(h["pos"]), len(h["quads"]), h["pos"].min(0), h["pos"].max(0))
