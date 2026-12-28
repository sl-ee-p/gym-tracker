"""Blender: packs the left half's texture islands into one square; writes each island's move."""

import bpy, numpy as np, os, sys

D = os.environ["BODY_BUILD"] + "/"
d = np.load(D + "uv_male.npz")
r = np.load(D + "raw.npz")
uv, lv, ls, lt = d["uv"], d["lv"], d["ls"], d["lt"]
cen = np.array([r["male_v"][lv[a : a + b]].mean(0) for a, b in zip(ls, lt)])
left = np.where(cen[:, 0] > 0)[0]
# islands: corners joined by faces and by shared (vertex, uv)
key = {}
par = list(range(len(left)))


def find(i):
    while par[i] != i:
        par[i] = par[par[i]]
        i = par[i]
    return i


for k, f in enumerate(left):
    for c in range(ls[f], ls[f] + lt[f]):
        q = (lv[c], round(uv[c, 0] * 4096), round(uv[c, 1] * 4096))
        if q in key:
            par[find(k)] = find(key[q])
        else:
            key[q] = k
isl = np.array([find(k) for k in range(len(left))])
ids = np.unique(isl)
print("INFO islands", len(ids), [int((isl == i).sum()) for i in ids])
bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("u")
P = []
F = []
U = []
for f in left:
    F.append(list(range(len(P), len(P) + lt[f])))
    for c in range(ls[f], ls[f] + lt[f]):
        P.append(tuple(r["male_v"][lv[c]]))
        U.append(uv[c])
# weld the uv islands: one vertex per (vertex,uv)
uk = {}
F2 = []
P2 = []
n = 0
for f in F:
    g = []
    for i in f:
        q = (P[i], round(U[i][0] * 4096), round(U[i][1] * 4096))
        if q not in uk:
            uk[q] = len(P2)
            P2.append(P[i])
        g.append(uk[q])
    F2.append(g)
me.from_pydata(P2, [], F2)
l = me.uv_layers.new(name="UVMap")
U = np.array(U, np.float32)
# even texel density: scale every island to its real size first, the head a little more
off = np.cumsum([0] + [len(f) for f in F])
ar3 = np.zeros(len(F))
me.polygons.foreach_get("area", ar3)
aru = np.array(
    [
        0.5
        * abs(
            sum(
                U[f[j], 0] * U[f[(j + 1) % len(f)], 1] - U[f[(j + 1) % len(f)], 0] * U[f[j], 1]
                for j in range(len(f))
            )
        )
        for f in F
    ]
)
V = U.copy()
sc = {}
for i in ids:
    g = isl == i
    k = np.sqrt(ar3[g].sum() / aru[g].sum())
    y = np.array([r["male_v"][lv[ls[left[j]]]][1] for j in np.where(g)[0]]).mean()
    k *= 1.35 if y > 150 else 1.0
    k *= 0.5 if (ar3[g].sum() < 60 and y > 150) else 1
    sc[i] = k
    c = np.concatenate([F[j] for j in np.where(g)[0]])
    V[c] = (U[c] - U[c].mean(0)) * k / 200 + 0.5
l.data.foreach_set("uv", V.ravel())
o = bpy.data.objects.new("u", me)
bpy.context.scene.collection.objects.link(o)
bpy.context.view_layer.objects.active = o
o.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
print(
    "INFO",
    bpy.ops.uv.pack_islands(
        rotate=True,
        rotate_method="CARDINAL",
        scale=True,
        margin_method="FRACTION",
        margin=0.006,
        shape_method="CONCAVE",
    ),
)
bpy.ops.object.mode_set(mode="OBJECT")
W = np.empty(len(U) * 2, np.float32)
o.data.uv_layers["UVMap"].data.foreach_get("uv", W)
W = W.reshape(-1, 2)
print("INFO packed", W.min(0), W.max(0))
A = []
reg = []
fi = np.concatenate([[k] * len(f) for k, f in enumerate(F)])
for i in ids:
    c = np.isin(fi, np.where(isl == i)[0])
    X = np.c_[U[c].astype(float), np.ones(c.sum())]
    M, res, _, _ = np.linalg.lstsq(X, W[c].astype(float), rcond=None)
    e = np.abs(X @ M - W[c]).max()
    A.append(M)
    print("INFO island", i, "fit err px", e * 1024)
fill = 0
np.savez(D + "pack.npz", faces=left, island=np.searchsorted(ids, isl), A=np.array(A))
from math import fsum

print(
    "INFO texels used %.2f"
    % sum(
        0.5
        * abs(
            sum(
                W[f[j], 0] * W[f[(j + 1) % len(f)], 1] - W[f[(j + 1) % len(f)], 0] * W[f[j], 1]
                for j in range(len(f))
            )
        )
        for f in F
    )
)
