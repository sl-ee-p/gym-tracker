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


NAVEL = 105.7
# how much darker the skin is in the hollows round each muscle, the others 0.2. The app's mesh is too coarse to
# show them, and the room's light too even
HOLLOW = dict(abs1=1, abs2=1, abs3=1, abs4=0.4, pec=0.6, delt=0.5, rdelt=0.4)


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
    # by the sculpt's own faces, 16 quads to a corner: her midline wanders, and a quad left out lets the dark
    # inside of the body into the light
    ours = np.zeros(len(t2.faces), bool)
    ours[t2.left] = True
    keep = np.repeat(ours, t2.lt * 16)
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
    # eyes and mouth closed, as in bake()
    k = 175 / (m["raw_top"] - m["raw_low"])
    b = hb[ids]
    eye = (socket(sex)[Tr] * W).sum(1) > 0.5
    mouth = inside_mouth(sex, b, quads, (mouth_bag()[Tr] * W).sum(1) > 0.5)
    ear = (ear_mask()[Tr] * W).sum(1) > 0.5
    H = spread(drum(H, quads, eye), quads, eye)
    H = close_lips(H, quads, mouth)
    ex, ey, ez, _ = t2.r[sex + "_eye"]
    rim = np.hypot(b[:, 0] - ex, (b[:, 1] - ey) * 1.12)
    front = (b[:, 2] > ez - 6) & (b[:, 2] < ez + 2.6)
    H = soften(H, quads, np.where(eye, 1.0, ease((2.4 - rim) / 0.6) * front), 65)
    swell, lash = lid(sex, H[:, 0] / k, H[:, 1] / k + m["raw_low"])
    lash = lash * eye
    H[:, 2] += swell * eye * k
    # the lips' fold, the nostrils, the ears and the whole face, simpler
    nose = b[b[:, 1] > 155, 2].max()
    fold = ease((2.8 - np.abs(b[:, 0])) / 0.6) * ease((0.6 - np.abs(b[:, 1] - LIPS[sex])) / 0.4) * (b[:, 2] > nose - 5)
    H = soften(H, quads, np.maximum(mouth * 1.0, fold), 15)
    nostril = ease((1.9 - np.abs(b[:, 0])) / 0.8) * ease((1.4 - np.abs(b[:, 1] - 158.5)) / 0.65) * ease((b[:, 2] - nose + 3.4) / 1.3)
    H = soften(H, quads, nostril * 0.9, 36)
    H = soften(H, quads, ear * 0.72, 28)
    H = soften(H, quads, ease((b[:, 1] - 151.5) / 3.2) * 0.42, 16)
    H[:, 2] -= 0.05 * lash * k
    # the navel is a pit two centimetres deep and a few pixels wide: a speck of dirt. Left as a dimple
    pit = ease((2.2 - np.hypot(H[:, 0], H[:, 1] - NAVEL)) / 1.2) * (H[:, 2] > 8)
    H = soften(H, quads, pit, 30)

    # male bind position of every fine vertex, where the muscles were traced
    if sex == "male":
        mb = hb[ids]
    else:
        mb = (t2.P["male"].astype(float)[Tr] * W[..., None]).sum(1)
    mn = unit((fine["male_n"].astype(float)[Tr] * W[..., None]).sum(1))
    S = mu.paint(mb, mn)
    if sex == "female":
        under_bust(S, mb)
    own = S.argmax(1)
    s = S.max(1)

    # clothes have a thickness, their elastic bands a little more
    arm = ip(m["arm"])
    cloth, band, hem = clothes(sex, H, arm)
    c = [H[quads[:, i]] for i in range(4)]
    fn = np.cross(c[2] - c[0], c[3] - c[1])
    hn = np.stack([np.bincount(quads.T.ravel(), np.tile(fn[:, i], 4), len(H)) for i in range(3)], 1)
    hn[H[:, 0] < 0.05, 0] = 0
    H = H + unit(hn) * (0.14 * ease((cloth + 0.18) / 0.42) + 0.065 * ease((cloth + 0.1) / 0.3) * ease((band + 0.15) / 0.3))[:, None]

    # one soft valley from belly to belly, and only where two of them meet: an outline would look drawn on. On the
    # midline the other one is the same muscle's twin
    twin = np.maximum(np.sort(S, 1)[:, -2], s - 2 * np.abs(mb[:, 0]))
    near = np.exp(S / 0.3)
    hollow = (near * [HOLLOW.get(k, 0.2) for k in mu.NAMES]).sum(1) / near.sum(1)
    hollow *= ease((1.1 - s) / 1.4) * ease((s + 1.6) / 1.3) * ease((twin + 1.8) / 1.2) * (1 if sex == "male" else 0.5)
    hollow = soften(np.repeat(hollow[:, None], 3, 1), quads, np.ones(len(s)), 9)[:, 0]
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
    # where two of the app's areas meet, skin between them too: one may be at rest, and the app's fade from one to
    # the other is as wide as its triangles
    two = np.sort(by_region(S), 1)[:, -2:]
    s = np.minimum(s, (two[:, 1] - two[:, 0]) / 2 - 0.3)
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
        arm=arm,
        lash=lash,
        hollow=hollow,
        cloth=cloth,
        band=band,
        hem=hem,
        bare=crotch(mb, 1.2),
    )


if __name__ == "__main__":
    for name in sys.argv[1:] or [f"{a}-{b}" for a in ("male", "female") for b in ("lean", "soft")]:
        sex, soft = name.split("-")
        soft = soft == "soft"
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
        print(name, len(h["pos"]), len(h["quads"]), h["pos"].min(0), h["pos"].max(0))
