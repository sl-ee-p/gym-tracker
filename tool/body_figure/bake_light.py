"""Blender: the lit body as textures. The light is the same from every side, so it holds while the figure turns."""

import sys, os, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *

a = sys.argv[sys.argv.index("--") + 1 :]
flat = a[0] == "flat"
a = a[1:] if flat else a
size = int(a[0])
spp = int(a[1])
jobs = a[2:]


def dome():
    w = bpy.data.worlds.new("w")
    bpy.context.scene.world = w
    w.use_nodes = True
    t = w.node_tree
    bg = t.nodes["Background"]
    tc = t.nodes.new("ShaderNodeTexCoord")
    sp = t.nodes.new("ShaderNodeSeparateXYZ")
    r = t.nodes.new("ShaderNodeValToRGB")
    t.links.new(tc.outputs["Generated"], sp.inputs[0])
    m = t.nodes.new("ShaderNodeMapRange")
    t.links.new(sp.outputs[2], m.inputs[0])
    m.inputs[1].default_value = -1
    t.links.new(m.outputs[0], r.inputs[0])
    t.links.new(r.outputs[0], bg.inputs[0])
    e = r.color_ramp.elements
    e[0].position = 0.0
    e[0].color = (0.10, 0.11, 0.12, 1)
    e[1].position = 1.0
    e[1].color = (1, 0.98, 0.95, 1)
    for p, c in (
        (0.46, (0.22, 0.235, 0.25, 1)),
        (0.56, (0.52, 0.535, 0.54, 1)),
        (0.72, (0.95, 0.94, 0.92, 1)),
    ):
        x = e.new(p)
        x.color = c
    bg.inputs[1].default_value = 1.7


for job in jobs:
    sex, kind, soft = (job.split("-") + ["lean"])[:3]
    t0 = time.time()
    reset()
    dome()
    look = dict(
        base=(0.40, 0.345, 0.305),
        tendon=(0.56, 0.50, 0.44),
        hot=(0.56, 0.045, 0.022),
        cloth=(0.03, 0.038, 0.043),
        fibre=1.0 if soft == "lean" else 0.22,
    )
    o = body(sex, {k: 1.0 for k in REG} if kind == "worked" else None, soft=soft == "soft", pack=True)
    mat = material(**look)
    o.data.materials.append(mat)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = spp
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 5
    img = bpy.data.images.new("b", size, size, float_buffer=True, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    n = mat.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = img
    mat.node_tree.nodes.active = n
    if kind == "worked":  # muscles overlap where two regions meet: all on, by the outline alone
        for x in mat.node_tree.nodes:
            if x.type == "ATTRIBUTE" and x.attribute_name == "worked":
                x.attribute_name = "one"
        b = o.data.attributes.new("one", "FLOAT", "POINT")
        b.data.foreach_set("value", np.ones(len(o.data.vertices), np.float32))
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    b = s.render.bake
    b.use_pass_direct = b.use_pass_indirect = not flat
    b.use_pass_color = True
    b.margin = max(4, size // 128)
    b.margin_type = "EXTEND"
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"} if flat else {"DIRECT", "INDIRECT", "COLOR"})
    px = np.empty(size * size * 4, np.float32)
    img.pixels.foreach_get(px)
    np.save(
        D + ("col" if flat else "tex") + f"_{sex}_{kind}_{soft}.npy",
        px.reshape(size, size, 4)[::-1].astype(np.float16),
    )
    print(
        "INFO",
        job,
        round(time.time() - t0),
        "s max",
        px.max(),
        "mean",
        px.reshape(-1, 4)[:, :3].mean(),
        flush=True,
    )
