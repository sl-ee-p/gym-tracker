"""The mesh's layout: left half of the sculpt, body faces split in four, everything as triangles."""

import numpy as np, os

D = os.environ["BODY_BUILD"] + "/"
r = np.load(D + "raw.npz")
f = np.load(D + "fine.npz")
N = int(r["N"])
edges = r["edges"]
E = len(edges)
ls, lt, lv, fset = r["ls"], r["lt"], r["lv"], r["fset"]
ekey = {tuple(sorted(e)): i for i, e in enumerate(edges.tolist())}
faces = [lv[a : a + b].tolist() for a, b in zip(ls, lt)]
P = {s: np.concatenate([r[s + "_v"], r[s + "_e"], r[s + "_f"]]) for s in ("male", "female")}
cen = np.array([P["male"][q].mean(0) for q in faces])
left = [i for i in range(len(faces)) if cen[i, 0] > 0]


def layout(fine, field=None):
    """fine(face index) -> bool. Returns triangles over level-1 ids, and which ids lie on the seam."""
    sub = {i for i in left if fine(i)}
    mid = set()
    for i in sub:
        q = faces[i]
        for a, b in zip(q, q[1:] + q[:1]):
            mid.add(ekey[tuple(sorted((a, b)))])
    tris = []
    face = []
    pm = P["male"]

    def quad(a, b, c, d):
        # the diagonal along the muscle's edge, else the shorter one
        u, w = np.linalg.norm(pm[a] - pm[c]), np.linalg.norm(pm[b] - pm[d])
        if field is not None:
            u = u * 0.35 + np.abs(field[a] - field[c]).sum()
            w = w * 0.35 + np.abs(field[b] - field[d]).sum()
        if u <= w:
            tris.extend([(a, b, c), (a, c, d)])
        else:
            tris.extend([(a, b, d), (b, c, d)])

    for i in left:
        q = faces[i]
        k = len(q)
        em = [ekey[tuple(sorted((q[j], q[(j + 1) % k])))] for j in range(k)]
        if i in sub:
            for j in range(k):
                quad(q[j], N + em[j], N + E + i, N + em[j - 1])
        elif any(e in mid for e in em):
            ring = []
            first = None
            for j in range(k):
                ring.append(q[j])
                if em[j] in mid:
                    if first is None:
                        first = len(ring)
                    ring.append(N + em[j])
            ring = ring[first:] + ring[:first]
            for j in range(1, len(ring) - 1):
                tris.append((ring[0], ring[j], ring[j + 1]))
        elif k == 4:
            quad(*q)
        else:
            for j in range(1, k - 1):
                tris.append((q[0], q[j], q[j + 1]))
        face += [i] * (len(tris) - len(face))
    layout.face = np.array(face)
    tris = np.array(tris)
    # seam: edges used once
    cnt = {}
    for t in tris.tolist():
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            cnt[(min(a, b), max(a, b))] = cnt.get((min(a, b), max(a, b)), 0) + 1
    seam = sorted({v for e, c in cnt.items() if c == 1 for v in e})

    return tris, seam
