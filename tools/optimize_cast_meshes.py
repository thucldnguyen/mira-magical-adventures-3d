import bpy
import os

MODELS_DIR = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models"

TARGETS = [
    ("mira.glb",          0.32), # 61k -> ~19k polys (super crisp, 20x lighter than original 373k!)
    ("mother_rabbit.glb", 0.28), # 35k -> ~10k polys
    ("rabbit_white.glb",  0.28),
    ("rabbit_golden.glb", 0.28),
    ("rabbit_gray.glb",   0.28),
]

for fn, ratio in TARGETS:
    path = os.path.join(MODELS_DIR, fn)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    before = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    for o in bpy.data.objects:
        if o.type == 'MESH' and len(o.data.polygons) > 800:
            local_ratio = max(ratio, 0.45) if len(o.data.polygons) < 3500 else ratio
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new(name="GameDecimate2", type='DECIMATE')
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
    print(f"OPTIMIZED {fn:20s}: {before:6d} -> {after:5d} polys | {size_mb:.2f} MB | actions={len(bpy.data.actions)}")
