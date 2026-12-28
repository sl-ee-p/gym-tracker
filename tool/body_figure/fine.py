"""Blender (for its KD-tree and BVH): normals, creases and occlusion of the fine sculpt at every level-1 vertex."""

import numpy as np, os, time
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree
from mathutils import Vector

D = os.environ["BODY_BUILD"] + "/"
r = np.load(D + "raw.npz")
out = {}
rng = np.random.default_rng(3)
ls, lt, lv = r["ls"], r["lt"], r["lv"]
for s in ("male", "female"):
    t0 = time.time()
    p = np.concatenate([r[s + "_v"], r[s + "_e"], r[s + "_f"]])
    hi = r[s + "_hi"]
    hn = r[s + "_hin"]
    # the hi mesh thinned where it is needlessly dense
    keep = np.arange(len(hi))
    kd = KDTree(len(keep))
    for i in keep:
        kd.insert(hi[i], int(i))
    kd.balance()
    print("INFO kd", time.time() - t0)
    n = np.zeros_like(p)
    cav = np.zeros(len(p), np.float32)
    cavw = np.zeros(len(p), np.float32)
    for i, q in enumerate(p):
        idx = [x[1] for x in kd.find_range(q, 0.45)] or [kd.find(q)[1]]
        m = hn[idx].sum(0)
        m /= np.linalg.norm(m) + 1e-9
        n[i] = m
        j = [x[1] for x in kd.find_range(q, 1.3)][::3] or idx
        cav[i] = ((hi[j] - q) @ m).mean()
    print("INFO normals", time.time() - t0)
    # occlusion against the coarse surface
    N = len(r[s + "_v"])
    faces = [lv[a : a + b].tolist() for a, b in zip(ls, lt)]
    bvh = BVHTree.FromPolygons([Vector(x) for x in r[s + "_v"].tolist()], faces)
    ao = np.zeros(len(p), np.float32)
    K = 72
    for i, (q, m) in enumerate(zip(p, n)):
        d = rng.normal(size=(K, 3))
        d /= np.linalg.norm(d, axis=1)[:, None]
        d = d + m
        d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9
        o = Vector(q + m * 0.35)
        a = 0.0
        for w in d:
            h = bvh.ray_cast(o, Vector(w), 30)
            a += 1 if h[0] is None else min(1, (h[3] / 30) ** 0.7)
        ao[i] = a / K
    print("INFO ao", time.time() - t0)
    out[s + "_n"] = n
    out[s + "_cav"] = cav
    out[s + "_ao"] = ao
np.savez(D + "fine.npz", **out)
