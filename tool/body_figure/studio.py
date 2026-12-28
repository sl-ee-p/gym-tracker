"""Blender: the fine figure in a studio. Shared by the look tests and the bake."""

import bpy, numpy as np, os, math
from mathutils import Vector

D = os.environ["BODY_BUILD"] + "/"
REG = "chest shoulders rearDelts traps lats lowerBack abs obliques biceps triceps forearms glutes quads hamstrings adductors calves shins".split()


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def body(sex, heat=None, name="body", soft=False, pack=False):
    h = np.load(D + f'hi_{sex}{"_soft" if soft else ""}.npz')
    p = h["pos"].copy()
    q = h["quads"]
    n = len(p)
    e = np.sort(np.concatenate([q[:, [0, 1]], q[:, [1, 2]], q[:, [2, 3]], q[:, [3, 0]]]), 1).astype(np.int64)
    u, c = np.unique(e[:, 0] * n + e[:, 1], return_counts=True)
    rim = u[c == 1]
    seam = np.zeros(n, bool)
    seam[rim // n] = 1
    seam[rim % n] = 1
    p[seam, 0] = 0
    p[~seam, 0] = np.maximum(p[~seam, 0], 0.001)
    mir = np.arange(n)
    rest = np.where(~seam)[0]
    mir[rest] = n + np.arange(len(rest))
    P = np.concatenate([p, p[rest] * [-1, 1, 1]])
    Q = np.concatenate([q, mir[q][:, ::-1]])
    both = lambda a: np.concatenate([a, a[rest]])
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(P))
    me.vertices.foreach_set("co", np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).astype(np.float32).ravel() / 100)
    me.loops.add(len(Q) * 4)
    me.loops.foreach_set("vertex_index", Q.astype(np.int32).ravel())
    me.polygons.add(len(Q))
    me.polygons.foreach_set("loop_start", np.arange(0, len(Q) * 4, 4, dtype=np.int32))
    me.update(calc_edges=True)
    me.shade_smooth()
    u = h["uv"]
    u = packed(u, sex) if pack else u
    uv = np.concatenate([u, u[:, ::-1] + (3 if pack else 0)])
    l = me.uv_layers.new(name="UVMap")
    l.data.foreach_set("uv", uv.astype(np.float32).ravel())
    ht = np.zeros(17)
    for k, v in (heat or {}).items():
        ht[REG.index(k)] = v
    y, x = h["mb"][:, 1], np.abs(h["mb"][:, 0])
    W = h["W"]
    tot = W.sum(1) + 1e-6
    hv = (W * ht).sum(1) / np.maximum(tot, 1)
    ez = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    top = 97.5 - 1.5 * np.clip(1 - x / 9, 0, 1)
    leg = 70.5 + 0.12 * x
    edge = np.minimum(top - y, y - leg)
    arm = h["arm"] > 0.4
    edge = np.where(arm, -9, edge)
    if sex == "female":
        z = h["mb"][:, 2]
        dip = np.where(z > 2, 131.5, 137.0)
        neck = 6.4 * np.sqrt(np.clip((y - dip) / (145 - dip), 0, 1))
        arm_ = 14.6 - 0.33 * np.clip(y - 126, 0, 99) + 9 * np.clip((126.5 - y) / 2, 0, 1)
        tp = np.minimum(
            np.minimum(y - 119.3, arm_ - x), np.where(y > dip, (x - neck) * np.where(neck > 0.5, 1, 1), 9)
        )
        tp = np.where((y > dip - 1.2) & (y <= dip), np.minimum(tp, np.hypot(x, dip - y)), tp)
        tp = np.where(y > 150, -9, np.minimum(tp, (0.45 - h["arm"]) * 7))
        edge = np.maximum(edge, tp)
    at = dict(
        sd=h["s"],
        fib=h["fib"],
        along=h["along"],
        mid=h["own"].astype(np.float32),
        worked=hv,
        cover=np.clip(W.max(1), 0, 1),
        lash=h["lash"],
        cloth=edge,
        occ=h["occ"],
        soft=ez((y - 150) / 4) + ez((13 - y) / 4) + ez((93 - y) / 3) * (h["arm"] > 0.5),
    )
    for k, v in at.items():
        a = me.attributes.new(k, "FLOAT", "POINT")
        a.data.foreach_set("value", both(np.asarray(v, np.float32)))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def packed(u, sex):
    """the sculpt's texture layout -> the left half packed in one square"""
    d = np.load(D + "uv_male.npz")
    pk = np.load(D + "pack.npz")
    f = pk["faces"]
    key = {}
    fc = np.array([d["uv"][d["ls"][i] : d["ls"][i] + d["lt"][i]].mean(0) for i in f])
    # islands sit in separate cells: tell them apart by the nearest face
    c = u.mean(1)
    from mathutils.kdtree import KDTree

    k = KDTree(len(f))
    [k.insert((*x, 0), i) for i, x in enumerate(fc.tolist())]
    k.balance()
    isl = np.array([pk["island"][k.find((*x, 0))[1]] for x in c.tolist()])
    A = pk["A"][isl]
    return np.einsum("nij,njk->nik", np.concatenate([u, np.ones((*u.shape[:2], 1))], 2), A)


class N:
    """small helper for shader trees"""

    def __init__(s, mat):
        mat.use_nodes = True
        s.t = mat.node_tree
        s.b = s.t.nodes["Principled BSDF"]

    def new(s, k, **a):
        n = s.t.nodes.new(k)
        for x, v in a.items():
            setattr(n, x, v)
        return n

    def attr(s, name):
        n = s.new("ShaderNodeAttribute")
        n.attribute_name = name
        return n.outputs["Fac"]

    def m(s, op, a, b=None, c=None, clamp=False):
        n = s.new("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                s.t.links.new(v, n.inputs[i])
        return n.outputs[0]

    def smooth(s, v, a, b):
        n = s.new("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        s.t.links.new(v, n.inputs[0])
        n.inputs[1].default_value = a
        n.inputs[2].default_value = b
        return n.outputs[0]

    def mix(s, f, a, b, mode="MIX"):
        n = s.new("ShaderNodeMix", data_type="RGBA", blend_type=mode)
        for i, v in ((0, f), (6, a), (7, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            elif isinstance(v, tuple):
                n.inputs[i].default_value = (*v, 1)
            else:
                s.t.links.new(v, n.inputs[i])
        return n.outputs[2]

    def vec(s, x, y, z):
        n = s.new("ShaderNodeCombineXYZ")
        for i, v in enumerate((x, y, z)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                s.t.links.new(v, n.inputs[i])
        return n.outputs[0]

    def noise(s, v, scale, detail=2, rough=0.5):
        n = s.new("ShaderNodeTexNoise")
        s.t.links.new(v, n.inputs["Vector"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        return n.outputs[0]

    def set(s, k, v):
        if isinstance(v, (int, float)):
            s.b.inputs[k].default_value = v
        elif isinstance(v, tuple):
            s.b.inputs[k].default_value = (*v, 1) if len(v) == 3 and s.b.inputs[k].type == "RGBA" else v
        else:
            s.t.links.new(v, s.b.inputs[k])


def material(base, tendon, hot, cloth, fibre=1.0, tendons=1.0, groove=0.2, rough=0.6, sss=0.12, plain=None, name="m"):
    """the figure's one material. [plain]: one tone everywhere, for baking the light by itself"""
    mat = bpy.data.materials.new(name)
    n = N(mat)
    sd = n.attr("sd")
    fib = n.attr("fib")
    al = n.attr("along")
    mid = n.attr("mid")
    heat = n.attr("worked")
    soft = n.attr("soft")
    inside = n.smooth(sd, -0.25, 0.4)
    body = n.m("SUBTRACT", 1.0, soft, clamp=True)
    v = n.vec(
        n.m("MULTIPLY", fib, 1.0), n.m("MULTIPLY", al, 0.045), n.m("ADD", n.m("MULTIPLY", mid, 7.3), 3.37)
    )
    st = n.noise(v, 2.3, 3, 0.55)
    fine_ = n.noise(v, 6.5, 2, 0.5)
    stri = n.m("ADD", n.m("MULTIPLY", st, 0.65), n.m("MULTIPLY", fine_, 0.35))
    line = n.smooth(stri, 0.34, 0.64)
    calm = n.smooth(sd, 0.1, 0.7)
    line = n.m(
        "ADD", n.m("MULTIPLY", line, calm), n.m("MULTIPLY", n.m("SUBTRACT", 1.0, calm), 0.55)
    )  # 0 groove .. 1 strand
    str_ = n.m("MULTIPLY", inside, body)
    edge = n.m("MULTIPLY", n.m("SUBTRACT", 1.0, n.smooth(n.m("ABSOLUTE", sd), 0.0, 0.55)), body)
    c = n.mix(
        n.m("MULTIPLY", n.m("MULTIPLY", n.m("SUBTRACT", 1.0, inside), body), 0.8 * tendons), base, tendon
    )
    c = n.mix(
        n.m("MULTIPLY", n.m("MULTIPLY", n.m("SUBTRACT", 1.0, line), str_), 0.32 * fibre),
        c,
        tuple(x * 0.55 for x in base),
    )
    hc = n.mix(n.m("SUBTRACT", 1.0, n.m("MULTIPLY", n.m("SUBTRACT", 1.0, line), fibre)), tuple(x * 0.5 for x in hot), hot)
    edgy = n.smooth(sd, -0.35, 0.05)
    c = n.mix(n.m("MULTIPLY", n.m("MINIMUM", n.m("MULTIPLY", heat, 1.15), 1.0, clamp=True), edgy), c, hc)
    c = n.mix(n.m("MULTIPLY", edge, groove), c, (0.14, 0.08, 0.06))
    c = n.mix(n.m("MULTIPLY", n.attr("lash"), 0.8), c, tuple(x * 0.35 for x in base))
    # clothes: their own weave; a worked muscle only glows through them, with no outline of its own
    e = n.attr("cloth")
    k = n.smooth(e, -0.03, 0.06)
    hem = n.m("MULTIPLY", k, n.m("SUBTRACT", 1.0, n.smooth(e, 0.9, 1.02)))
    weave = n.noise(n.vec(n.m("MULTIPLY", fib, 5.0), n.m("MULTIPLY", al, 5.0), 0), 6, 2)
    under = n.m("MULTIPLY", n.m("MINIMUM", heat, n.attr("cover")), n.smooth(sd, -1.6, 0.8))
    cc = n.mix(n.m("MULTIPLY", weave, 0.35), cloth, tuple(x * 0.6 for x in cloth))
    cc = n.mix(n.m("MULTIPLY", under, 0.55), cc, tuple(x * 0.75 for x in hot))
    cc = n.mix(n.m("MULTIPLY", hem, 0.35), cc, tuple(x * 1.7 + 0.01 for x in cloth))
    c = n.mix(k, c, cc)
    h = n.m("MULTIPLY", n.m("MULTIPLY", line, str_), fibre)
    h = n.mix(k, h, n.m("ADD", n.m("MULTIPLY", weave, 0.25), n.m("ADD", 0.9, n.m("MULTIPLY", hem, 0.8))))
    n.set("Base Color", plain or c)
    n.set("Roughness", rough)
    n.set("Subsurface Weight", sss)
    n.b.inputs["Subsurface Radius"].default_value = (1, 0.7, 0.55)
    n.b.inputs["Subsurface Scale"].default_value = 0.006
    n.set("Specular IOR Level", 0.3)
    bp = n.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.55
    bp.inputs["Distance"].default_value = 0.0009
    n.t.links.new(h, bp.inputs["Height"])
    n.t.links.new(bp.outputs[0], n.b.inputs["Normal"])
    return mat


def light(kind, loc, to, power, size, color=(1, 1, 1), sy=None):
    l = bpy.data.lights.new(kind, "AREA")
    l.energy = power
    l.size = size
    l.color = color
    if sy:
        l.shape = "RECTANGLE"
        l.size_y = sy
    o = bpy.data.objects.new(kind, l)
    o.location = loc
    o.rotation_euler = (Vector(to) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def world(c, k=1.0):
    w = bpy.data.worlds.new("w")
    bpy.context.scene.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*c, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = k


def camera(x, h, scale):
    c = bpy.data.cameras.new("c")
    c.type = "ORTHO"
    c.ortho_scale = scale
    o = bpy.data.objects.new("c", c)
    o.location = (x, -12, h + 1.0)
    o.rotation_euler = (math.pi / 2 - math.atan2(1.0, 12), 0, 0)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.scene.camera = o


def render(path, w, h, samples=48):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
