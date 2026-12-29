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
    y = h["mb"][:, 1]
    W = h["W"]
    tot = W.sum(1) + 1e-6
    hv = (W * ht).sum(1) / np.maximum(tot, 1)
    ez = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    at = dict(
        sd=h["s"],
        fib=h["fib"],
        along=h["along"],
        mid=h["own"].astype(np.float32),
        worked=hv,
        bare=h["bare"],
        lash=h["lash"],
        hollow=h["hollow"],
        cloth=h["cloth"],
        band=h["band"],
        hem=h["hem"],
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


def material(base, hot, cloth, fibre=1.0, hollow=0.7, edge=(-0.3, 0.1), groove=0.28, rough=0.52, sss=0.06, plain=None, name="m"):
    """the figure's one material: plain matte stone at rest, red fibres where a muscle works, matte clothes.
    [edge]: where a muscle's red begins and is full, in cm inside its outline. The app fades a worked muscle out
    from 0.45 cm outside it, across whole triangles, so any red out there would show them as a ragged edge.
    [hollow]: how much of the shade between the muscles shows.
    [plain]: one tone everywhere, for baking the light by itself"""
    mat = bpy.data.materials.new(name)
    n = N(mat)
    sd = n.attr("sd")
    fib = n.attr("fib")
    al = n.attr("along")
    mid = n.attr("mid")
    heat = n.m("MINIMUM", n.attr("worked"), 1.0, clamp=True)
    heat = n.m("MULTIPLY", heat, n.m("SUBTRACT", 1.0, n.attr("bare"), clamp=True))
    body = n.m("SUBTRACT", 1.0, n.attr("soft"), clamp=True)
    obj = n.new("ShaderNodeTexCoord").outputs["Object"]
    # 0 groove .. 1 strand
    v = n.vec(
        n.m("MULTIPLY", fib, 1.0), n.m("MULTIPLY", al, 0.045), n.m("ADD", n.m("MULTIPLY", mid, 7.3), 3.37)
    )
    st = n.noise(v, 2.3, 3, 0.55)
    fine_ = n.noise(v, 6.5, 2, 0.5)
    line = n.smooth(n.m("ADD", n.m("MULTIPLY", st, 0.65), n.m("MULTIPLY", fine_, 0.35)), 0.34, 0.64)
    calm = n.smooth(sd, 0.1, 0.7)
    line = n.m("ADD", n.m("MULTIPLY", line, calm), n.m("MULTIPLY", n.m("SUBTRACT", 1.0, calm), 0.55))
    grain = n.noise(obj, 180.0, 2, 0.5)
    c = n.mix(n.m("MULTIPLY", grain, 0.035), base, tuple(x * 0.94 for x in base))
    c = n.mix(n.m("MULTIPLY", n.attr("lash"), 0.5), c, tuple(x * 0.45 for x in base))
    hollows = n.m("MULTIPLY", n.m("MULTIPLY", n.attr("hollow"), body), hollow)
    c = n.mix(hollows, c, tuple(x * y for x, y in zip(base, (0.52, 0.50, 0.485))))
    # a worked muscle: darker between its strands and just inside its outline
    hc = n.mix(n.m("MULTIPLY", n.m("SUBTRACT", 1.0, line), 0.8 * fibre), hot, tuple(x * 0.5 for x in hot))
    rim = n.m("SUBTRACT", 1.0, n.smooth(sd, 0.05, 0.6))
    hc = n.mix(n.m("MULTIPLY", rim, groove), hc, tuple(x * 0.42 for x in hot))
    red = n.m("MULTIPLY", n.m("MULTIPLY", heat, n.smooth(sd, *edge)), body)
    c = n.mix(red, c, hc)
    # clothes: a worked muscle only glows through them, with no outline of its own
    k = n.smooth(n.attr("cloth"), -0.08, 0.10)
    # the lines are drawn here, not on the vertices: they are thinner than the mesh
    stitch = lambda d: n.m("SUBTRACT", 1.0, n.smooth(n.m("ABSOLUTE", d), 0.06, 0.26))
    band = n.smooth(n.attr("band"), -0.1, 0.1)
    seam = n.m("MAXIMUM", stitch(n.attr("band")), stitch(n.attr("hem")))
    weave = n.noise(obj, 260.0, 3, 0.55)
    cc = n.mix(n.m("MULTIPLY", weave, 0.14), cloth, tuple(x * 0.84 for x in cloth))
    cc = n.mix(n.m("MULTIPLY", band, 0.65), cc, tuple(x * 0.76 for x in cloth))
    cc = n.mix(n.m("MULTIPLY", seam, 0.30), cc, tuple(x * 1.45 + 0.015 for x in cloth))
    under = n.m("MULTIPLY", heat, n.smooth(sd, -0.45, 1.1))
    cc = n.mix(n.m("MULTIPLY", under, 0.5), cc, tuple(x * 0.8 for x in hot))
    c = n.mix(k, c, cc)
    h = n.m("MULTIPLY", n.m("MULTIPLY", line, red), 0.35 * fibre)
    woven = n.m("SUBTRACT", n.m("MULTIPLY", band, 0.25), n.m("MULTIPLY", seam, 0.35))
    h = n.mix(k, h, n.m("ADD", n.m("MULTIPLY", weave, 0.18), woven))
    n.set("Base Color", plain or c)
    n.set("Roughness", rough)
    n.set("Subsurface Weight", sss)
    n.b.inputs["Subsurface Radius"].default_value = (1.0, 0.75, 0.62)
    n.b.inputs["Subsurface Scale"].default_value = 0.004
    n.set("Specular IOR Level", 0.35)
    bp = n.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.30
    bp.inputs["Distance"].default_value = 0.0007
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
