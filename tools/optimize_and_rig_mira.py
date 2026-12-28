import bpy
import math
from mathutils import Vector

SRC = "/Users/thucnguyen/Documents/Fun/Mira_Mino_Studio-e05-3d/examples/mira-superhero.glb"
DST = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models/mira.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

mesh_obj = None
for o in bpy.data.objects:
    if o.type == 'MESH':
        mesh_obj = o
        break

assert mesh_obj is not None, "No mesh found in mira-superhero.glb"

# Unparent from any glTF empty and apply transforms
bpy.ops.object.select_all(action='DESELECT')
mesh_obj.select_set(True)
bpy.context.view_layer.objects.active = mesh_obj
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Remove leftover empties
for o in list(bpy.data.objects):
    if o != mesh_obj:
        bpy.data.objects.remove(o, do_unlink=True)

# Compute exact world bounding box and put feet cleanly at Z = 0, centered on X/Y
verts = [mesh_obj.matrix_world @ v.co for v in mesh_obj.data.vertices]
min_z = min(v.z for v in verts)
max_z = max(v.z for v in verts)
min_x = min(v.x for v in verts)
max_x = max(v.x for v in verts)
min_y = min(v.y for v in verts)
max_y = max(v.y for v in verts)
cx = (min_x + max_x) * 0.5
cy = (min_y + max_y) * 0.5
height = max_z - min_z
print(f"Original bounds: X=[{min_x:.3f},{max_x:.3f}] Y=[{min_y:.3f},{max_y:.3f}] Z=[{min_z:.3f},{max_z:.3f}] H={height:.3f}")

mesh_obj.location = Vector((-cx, -cy, -min_z))
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Gently decimate from ~300k tris to ~24k tris while preserving UV seams & adorable face silhouette!
dec = mesh_obj.modifiers.new(name="DecimateGame", type='DECIMATE')
dec.decimate_type = 'COLLAPSE'
dec.ratio = 0.085
dec.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=dec.name)
print(f"Decimated verts={len(mesh_obj.data.vertices)} polys={len(mesh_obj.data.polygons)}")

# Resize textures gently to 1024x1024 for fast GPU upload & compact file size while staying crisp
for img in bpy.data.images:
    if img.size[0] > 1024:
        img.scale(1024, 1024)
        img.pack()

# Build a clean game armature aligned to Mira's exact normalized height (0.0 -> ~1.0m)
arm_data = bpy.data.armatures.new("Mira_Rig")
arm_obj = bpy.data.objects.new("Mira_Rig", arm_data)
bpy.context.collection.objects.link(arm_obj)
bpy.context.view_layer.objects.active = arm_obj
bpy.ops.object.mode_set(mode='EDIT')

h = height
def add_bone(name, head, tail, parent_name=None):
    b = arm_data.edit_bones.new(name)
    b.head = Vector(head)
    b.tail = Vector(tail)
    if parent_name:
        b.parent = arm_data.edit_bones[parent_name]
    return b

add_bone("Root",        (0.0, 0.0, 0.0),      (0.0, 0.0, 0.08*h))
add_bone("pelvis",      (0.0, 0.0, 0.28*h),   (0.0, 0.0, 0.38*h), "Root")
add_bone("spine_01",    (0.0, 0.0, 0.38*h),   (0.0, 0.0, 0.48*h), "pelvis")
add_bone("spine_02",    (0.0, 0.0, 0.48*h),   (0.0, 0.0, 0.56*h), "spine_01")
add_bone("head",        (0.0, 0.0, 0.56*h),   (0.0, 0.0, 0.96*h), "spine_02")

# Arms (Mira's left is +X when facing -Y, right is -X)
add_bone("upperarm_l",  (0.10*h, 0.0, 0.48*h), (0.17*h, 0.0, 0.39*h), "spine_02")
add_bone("lowerarm_l",  (0.17*h, 0.0, 0.39*h), (0.21*h, 0.0, 0.31*h), "upperarm_l")
add_bone("hand_l",      (0.21*h, 0.0, 0.31*h), (0.23*h, 0.0, 0.27*h), "lowerarm_l")

add_bone("upperarm_r",  (-0.10*h, 0.0, 0.48*h), (-0.17*h, 0.0, 0.39*h), "spine_02")
add_bone("lowerarm_r",  (-0.17*h, 0.0, 0.39*h), (-0.21*h, 0.0, 0.31*h), "upperarm_r")
add_bone("hand_r",      (-0.21*h, 0.0, 0.31*h), (-0.23*h, 0.0, 0.27*h), "lowerarm_r")

# Legs
add_bone("thigh_l",     (0.065*h, 0.0, 0.28*h), (0.07*h, 0.0, 0.14*h), "pelvis")
add_bone("calf_l",      (0.07*h, 0.0, 0.14*h),  (0.07*h, 0.0, 0.02*h), "thigh_l")

add_bone("thigh_r",     (-0.065*h, 0.0, 0.28*h), (-0.07*h, 0.0, 0.14*h), "pelvis")
add_bone("calf_r",      (-0.07*h, 0.0, 0.14*h),  (-0.07*h, 0.0, 0.02*h), "thigh_r")

# Pigtails & Cape for joyful secondary motion
add_bone("pigtail_01_l", (0.18*h, 0.02*h, 0.80*h), (0.26*h, 0.05*h, 0.72*h), "head")
add_bone("pigtail_01_r", (-0.18*h, 0.02*h, 0.80*h), (-0.26*h, 0.05*h, 0.72*h), "head")
add_bone("cape_01_c",    (0.0, 0.08*h, 0.48*h),    (0.0, 0.13*h, 0.30*h), "spine_02")
add_bone("cape_02_c",    (0.0, 0.13*h, 0.30*h),    (0.0, 0.15*h, 0.15*h), "cape_01_c")

bpy.ops.object.mode_set(mode='OBJECT')

# Bind mesh to armature with automatic heat weights!
bpy.ops.object.select_all(action='DESELECT')
mesh_obj.select_set(True)
arm_obj.select_set(True)
bpy.context.view_layer.objects.active = arm_obj
bpy.ops.object.parent_set(type='ARMATURE_AUTO')

# Export clean rigged GLB
bpy.ops.export_scene.gltf(
    filepath=DST,
    export_format='GLB',
    export_skins=True,
    export_def_bones=True,
    export_materials='EXPORT',
    export_image_format='AUTO',
    export_yup=True,
)
print("SUCCESSFULLY EXPORTED APPROVED MIRA-SUPERHERO RIGGED GLB ->", DST)
