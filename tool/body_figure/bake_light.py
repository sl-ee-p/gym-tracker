"""Blender: the body as textures, the light and the colours apart.

  light  <size> <samples> <sex>-<softness> ...          the room's light on a plain body
  colour <size> <sex>-<neutral|worked>-<softness> ...   the material without any light

The light is the same from every side, so it holds while the figure turns. Baked
on one plain tone it stays clean: dark cloth next to skin only gives noise."""

import sys, os, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *

a = sys.argv[sys.argv.index("--") + 1 :]
flat = a[0] == "colour"
size = int(a[1])
spp = 1 if flat else int(a[2])
jobs = a[2 if flat else 3 :]
PLAIN = 0.5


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
    e[0].color = (0.50, 0.51, 0.52, 1)
    e[1].position = 1.0
    e[1].color = (1.0, 0.99, 0.975, 1)
    for p, c in (
        (0.42, (0.58, 0.585, 0.59, 1)),
        (0.55, (0.76, 0.76, 0.755, 1)),
        (0.75, (0.96, 0.955, 0.945, 1)),
    ):
        x = e.new(p)
        x.color = c
    bg.inputs[1].default_value = 1.65


for job in jobs:
    sex, *kind, soft = job.split("-")
    kind = kind[0] if kind else "neutral"
    t0 = time.time()
    reset()
    dome()
    lean = soft == "lean"
    o = body(sex, {k: 1.0 for k in REG} if kind == "worked" else None, soft=not lean, pack=True)
    # under fat neither fibres nor hollows show, and a muscle's edge is softer
    mat = material(
        base=(0.485, 0.430, 0.382),
        hot=(0.50, 0.054, 0.040),
        cloth=(0.070, 0.078, 0.086),
        fibre=1.0 if lean else 0.0,
        hollow=0.7 if lean else 0.0,
        edge=(-0.3, 0.1) if lean else (-0.4, 0.3),
        groove=0.28 if lean else 0.08,
        plain=None if flat else (PLAIN,) * 3,
    )
    o.data.materials.append(mat)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = spp
    s.cycles.use_adaptive_sampling = not flat
    s.cycles.adaptive_threshold = 0.02
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 3
    s.cycles.diffuse_bounces = 2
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
    b.margin = max(6, size // 96)
    b.margin_type = "EXTEND"
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"} if flat else {"DIRECT", "INDIRECT", "COLOR"})
    px = np.empty(size * size * 4, np.float32)
    img.pixels.foreach_get(px)
    np.save(
        D + (f"col_{sex}_{kind}_{soft}.npy" if flat else f"raw_{sex}_{soft}.npy"),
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
