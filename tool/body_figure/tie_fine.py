"""Blender: where every fine vertex of the left half lies on the level-1 mesh (3 corners, weights), for both sexes the same corners."""

import bpy, numpy as np, os
from mathutils.bvhtree import BVHTree
from mathutils import Vector

D = os.environ["BODY_BUILD"] + "/"
r = np.load(D + "raw.npz")
out = {}
o = bpy.data.objects["GEO-body_male_realistic"]
f = bpy.data.objects["GEO-body_female_realistic"]


def ev(o, l):
    for m in o.modifiers:
        m.levels = l
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    return o.evaluated_get(dg).to_mesh()


def arr(c, n, k, t):
    a = np.empty(len(c) * k, t)
    c.foreach_get(n, a)
    return a.reshape(-1, k) if k > 1 else a


q = ev(o, 3)
lv = arr(q.loops, "vertex_index", 1, np.int32).reshape(-1, 4)
uv = arr(q.uv_layers[0].data, "uv", 2, np.float32).reshape(-1, 4, 2)
out["quads"] = lv
out["quv"] = uv
print("INFO quads", len(lv))
for s, ob in (("male", o), ("female", f)):
    # level-1 triangles in the shared numbering
    N = len(r[s + "_v"])
    E = len(r["edges"])
    p = np.concatenate([r[s + "_v"], r[s + "_e"], r[s + "_f"]])
    key = {tuple(sorted(e)): i for i, e in enumerate(r["edges"].tolist())}
    tr = []
    for i, (a, b) in enumerate(zip(r["ls"], r["lt"])):
        c = r["lv"][a : a + b].tolist()
        em = [key[tuple(sorted((c[j], c[(j + 1) % b])))] for j in range(b)]
        for j in range(b):
            tr += [(c[j], N + em[j], N + E + i), (c[j], N + E + i, N + em[j - 1])]
    bvh = BVHTree.FromPolygons([Vector(x) for x in p.tolist()], tr)
    hi = r[s + "_hi"]
    T = np.zeros((len(hi), 3), np.int32)
    W = np.zeros((len(hi), 3), np.float32)
    T3 = np.array(tr)
    ids = np.zeros(len(hi), np.int32)
    loc = np.zeros((len(hi), 3))
    for i, x in enumerate(hi.tolist()):
        l, _, k, _ = bvh.find_nearest(Vector(x))
        ids[i] = k
        loc[i] = l
    T = T3[ids]
    a, b, c = p[T[:, 0]], p[T[:, 1]], p[T[:, 2]]
    v0, v1, v2 = b - a, c - a, loc - a
    d00 = (v0 * v0).sum(1)
    d01 = (v0 * v1).sum(1)
    d11 = (v1 * v1).sum(1)
    d20 = (v2 * v0).sum(1)
    d21 = (v2 * v1).sum(1)
    den = d00 * d11 - d01 * d01 + 1e-12
    vv = (d11 * d20 - d01 * d21) / den
    w = (d00 * d21 - d01 * d20) / den
    W = np.stack([1 - vv - w, vv, w], 1).astype(np.float32)
    out[s + "_T"] = T
    out[s + "_W"] = W
    print(
        "INFO",
        s,
        "offset cm mean",
        np.linalg.norm(hi - loc, axis=1).mean(),
        "max",
        np.linalg.norm(hi - loc, axis=1).max(),
    )
# the female's quads: same surface, her own order
q = ev(f, 3)
out["fquads"] = arr(q.loops, "vertex_index", 1, np.int32).reshape(-1, 4)
out["fquv"] = arr(q.uv_layers[0].data, "uv", 2, np.float32).reshape(-1, 4, 2)
np.savez(D + "interp.npz", **out)
