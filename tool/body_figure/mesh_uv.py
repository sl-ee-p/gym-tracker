"""Blender: texture coordinates at level 1, per coarse face and vertex, in the packed square."""

import bpy, numpy as np, os

D = os.environ["BODY_BUILD"] + "/"
r = np.load(D + "raw.npz")
pk = np.load(D + "pack.npz")
o = bpy.data.objects["GEO-body_male_realistic"]
for m in o.modifiers:
    m.levels = 1
dg = bpy.context.evaluated_depsgraph_get()
dg.update()
q = o.evaluated_get(dg).to_mesh()
lv = np.empty(len(q.loops), np.int32)
q.loops.foreach_get("vertex_index", lv)
uv = np.empty(len(q.loops) * 2, np.float32)
q.uv_layers[0].data.foreach_get("uv", uv)
uv = uv.reshape(-1, 4, 2)
lv = lv.reshape(-1, 4)
face = np.repeat(np.arange(len(r["lt"])), r["lt"])
assert len(face) == len(lv)
isl = -np.ones(len(r["lt"]), int)
isl[pk["faces"]] = pk["island"]
keep = isl[face] >= 0
face, lv, uv = face[keep], lv[keep], uv[keep]
P = np.einsum("nij,njk->nik", np.concatenate([uv, np.ones((*uv.shape[:2], 1))], 2), pk["A"][isl[face]])
np.savez(D + "uv1.npz", face=np.repeat(face, 4), vert=lv.ravel(), uv=P.reshape(-1, 2))
print("INFO", len(face), P.min(), P.max())
