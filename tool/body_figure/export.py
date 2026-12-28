"""Blender: both sculpts -> npz. Coordinates: cm at 175 tall, x figure's left, y up, z to the viewer."""

import bpy, numpy as np, os

OUT = os.environ["BODY_BUILD"] + "/"
os.makedirs(OUT, exist_ok=True)


def arr(coll, name, k, t=np.float32):
    a = np.empty(len(coll) * k, t)
    coll.foreach_get(name, a)
    return a.reshape(-1, k) if k > 1 else a


me = bpy.data.objects["GEO-body_male_realistic"].data
N = len(me.vertices)
edges = arr(me.edges, "vertices", 2, np.int32)
ls = arr(me.polygons, "loop_start", 1, np.int32)
lt = arr(me.polygons, "loop_total", 1, np.int32)
lv = arr(me.loops, "vertex_index", 1, np.int32)
fset = arr(me.attributes[".sculpt_face_set"].data, "value", 1, np.int32)
out = dict(N=N, edges=edges, ls=ls, lt=lt, lv=lv, fset=fset)
key = {tuple(sorted(e)): i for i, e in enumerate(edges.tolist())}
mfaces = {frozenset(lv[s : s + t].tolist()): i for i, (s, t) in enumerate(zip(ls, lt))}
for name in ("male", "female"):
    o = bpy.data.objects[f"GEO-body_{name}_realistic"]
    m = o.data
    # this mesh's own edge and face order, mapped to the male's
    e2 = arr(m.edges, "vertices", 2, np.int32)
    emap = np.array([key[tuple(sorted(e))] for e in e2.tolist()])
    s2 = arr(m.polygons, "loop_start", 1, np.int32)
    t2 = arr(m.polygons, "loop_total", 1, np.int32)
    v2 = arr(m.loops, "vertex_index", 1, np.int32)
    fmap = np.array([mfaces[frozenset(v2[s : s + t].tolist())] for s, t in zip(s2, t2)])

    def ev(lv_):
        for mo in o.modifiers:
            mo.levels = lv_
        dg = bpy.context.evaluated_depsgraph_get()
        dg.update()
        x = o.evaluated_get(dg)
        q = x.to_mesh()
        p = arr(q.vertices, "co", 3).copy()
        n = arr(q.vertices, "normal", 3).copy()
        x.to_mesh_clear()
        return p, n

    p1, _ = ev(1)
    p3, n3 = ev(3)
    E = len(edges)
    edge = np.empty((E, 3), np.float32)
    edge[emap] = p1[N : N + E]
    face = np.empty((len(ls), 3), np.float32)
    face[fmap] = p1[N + E : N + E + len(ls)]
    c = p1[:N]
    mid = (c[edges[:, 0]] + c[edges[:, 1]]) / 2
    print(
        "INFO",
        name,
        "edge-mid err mm",
        1000 * np.linalg.norm(edge - mid, axis=1).mean(),
        1000 * np.linalg.norm(edge - mid, axis=1).max(),
    )
    f3, _ = None, None
    k = 175 / ((c[:, 2].max() - c[:, 2].min()) * 100) * 100
    base = c[:, 2].min()

    def conv(p):
        return np.stack([p[:, 0] * k, (p[:, 2] - base) * k, -p[:, 1] * k], 1)

    out[name + "_v"] = conv(c)
    out[name + "_e"] = conv(edge)
    out[name + "_f"] = conv(face)
    out[name + "_hi"] = conv(p3)
    out[name + "_hin"] = np.stack([n3[:, 0], n3[:, 2], -n3[:, 1]], 1)
    ey = bpy.data.objects[f"GEO-body_{name}_realistic.eye.L"]
    w = ey.matrix_local if ey.parent else ey.matrix_world
    ep = arr(ey.data.vertices, "co", 3)
    print(
        "INFO eye",
        name,
        ey.parent and ey.parent.name,
        list(ey.location),
        ep.min(0),
        ep.max(0),
        "scale",
        k / 100,
    )
    M = np.array(w)
    ep = (M[:3, :3] @ ep.T).T + M[:3, 3]
    q = conv(ep)
    out[name + "_eye"] = np.r_[(q.min(0) + q.max(0)) / 2, (q.max(0) - q.min(0)).max() / 2]
    print("INFO eye cm", out[name + "_eye"])
np.savez(OUT + "/raw.npz", **out)

# the sculpts' texture layout, the same on both
me = bpy.data.objects["GEO-body_male_realistic"].data
uv = np.empty(len(me.loops) * 2, np.float32)
me.uv_layers["UVMap"].data.foreach_get("uv", uv)
start, total = (np.empty(len(me.polygons), np.int32) for _ in range(2))
me.polygons.foreach_get("loop_start", start)
me.polygons.foreach_get("loop_total", total)
vert = np.empty(len(me.loops), np.int32)
me.loops.foreach_get("vertex_index", vert)
np.savez(OUT + "/uv_male.npz", uv=uv.reshape(-1, 2), lv=vert, ls=start, lt=total)
