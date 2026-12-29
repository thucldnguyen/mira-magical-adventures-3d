import bpy
import os

MODELS_DIR = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models"

TARGETS = [
    ("mira.glb",          0.11), # 373k -> ~40k polys (crisp face + 9x faster!)
    ("mother_rabbit.glb", 0.08), # 195k -> ~15k polys (12x faster!)
    ("rabbit_white.glb",  0.08),
    ("rabbit_golden.glb", 0.08),
    ("rabbit_gray.glb",   0.08),
]

for fn, ratio in TARGETS:
    path = os.path.join(MODELS_DIR, fn)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    before = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    for o in bpy.data.objects:
        if o.type == 'MESH' and len(o.data.polygons) > 1200:
            # Keep face/eye detail slightly higher on small meshes, decimate heavy SDF body/head cleanly
            local_ratio = max(ratio, 0.22) if len(o.data.polygons) < 6000 else ratio
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new(name="GameDecimate", type='DECIMATE')
            mod.decimate_type = 'COLLAPSE'
            mod.ratio = local_ratio
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)
    after = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_animations=True,
        export_skins=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    size_mb = os.path.getsize(path) / (1024 * 1024)
    print(f"OPTIMIZED {fn:20s}: {before:7d} -> {after:6d} polys | {size_mb:.2f} MB | actions={len(bpy.data.actions)}")
