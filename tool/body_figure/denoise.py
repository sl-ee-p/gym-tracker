"""Blender: cleans the baked textures with Open Image Denoise."""

import bpy, numpy as np, os, sys

D = os.environ["BODY_BUILD"] + "/"
for f in sys.argv[sys.argv.index("--") + 1 :]:
    a = np.load(D + f"tex_{f}.npy").astype(np.float32)
    n = len(a)
    c = np.load(D + f"col_{f}.npy").astype(np.float32)[..., :3]
    hole = a[..., 3] <= 0
    a[..., :3] = np.where(c > 0.002, a[..., :3] / np.maximum(c, 0.002), 0)
    a[..., :3] = np.minimum(a[..., :3], 3)
    a[..., 3] = 1
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.resolution_x = s.render.resolution_y = n
    s.render.resolution_percentage = 100
    s.view_settings.view_transform = "Raw"
    img = bpy.data.images.new("a", n, n, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(a[::-1].ravel())
    tmp = D + "_in.exr"
    img.filepath_raw = tmp
    img.file_format = "OPEN_EXR"
    img.save()
    img = bpy.data.images.load(tmp)
    img.colorspace_settings.name = "Non-Color"
    s.use_nodes = True
    t = s.node_tree
    t.nodes.clear()
    i = t.nodes.new("CompositorNodeImage")
    i.image = img
    d = t.nodes.new("CompositorNodeDenoise")
    d.prefilter = "NONE"
    d.use_hdr = True
    o = t.nodes.new("CompositorNodeComposite")
    t.links.new(i.outputs[0], d.inputs[0])
    t.links.new(d.outputs[0], o.inputs[0])
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    s.collection.objects.link(cam)
    s.camera = cam
    s.render.engine = "CYCLES"
    s.cycles.samples = 1
    s.render.image_settings.file_format = "OPEN_EXR"
    s.render.image_settings.color_depth = "32"
    s.render.filepath = D + "_out.exr"
    bpy.ops.render.render(write_still=True)
    r = bpy.data.images.load(D + "_out.exr")
    r.colorspace_settings.name = "Non-Color"
    px = np.empty(n * n * 4, np.float32)
    r.pixels.foreach_get(px)
    np.save(D + f"dn_{f}.npy", (px.reshape(n, n, 4)[::-1, :, :3].clip(0) * c).astype(np.float16))
    print("INFO", f, px.max())
