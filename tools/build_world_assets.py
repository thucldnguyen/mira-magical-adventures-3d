import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

OUT_DIR = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def srgb_to_lin(c):
    return (c[0] ** 2.2, c[1] ** 2.2, c[2] ** 2.2)

def make_mat(name, color, roughness=0.65, metallic=0.0, emission=None, emission_strength=0.0, alpha=1.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    lc = srgb_to_lin(color)
    bsdf.inputs["Base Color"].default_value = (lc[0], lc[1], lc[2], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None:
        le = srgb_to_lin(emission)
        bsdf.inputs["Emission Color"].default_value = (le[0], le[1], le[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = 'BLEND'
    return mat

def smooth_obj(obj):
    if obj.type == 'MESH':
        for p in obj.data.polygons:
            p.use_smooth = True

def add_uv_sphere(name, loc=(0,0,0), scale=(1,1,1), rot=(0,0,0), segs=16, rings=12, mat=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj

def add_cylinder(name, loc=(0,0,0), radius=0.5, depth=1.0, rot=(0,0,0), verts=14, mat=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj

def add_cone(name, loc=(0,0,0), r1=1.0, r2=0.1, depth=1.5, rot=(0,0,0), verts=16, mat=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj

def add_cube(name, loc=(0,0,0), scale=(1,1,1), rot=(0,0,0), bevel=0.05, mat=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new(name="Bevel", type='BEVEL')
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj

def add_torus(name, loc=(0,0,0), major=0.5, minor=0.1, rot=(0,0,0), mat=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=18, minor_segments=10, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    return obj

def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        export_materials='EXPORT',
        export_yup=True,
    )
    print(f"EXPORTED {filename}")

# ---------------------------------------------------------------------------
# 1. RABBITS (Mother + White + Golden + Gray)
# ---------------------------------------------------------------------------
def build_rabbit(filename, fur_col, ear_inner_col, acc_type, acc_col, scale_mult=1.0):
    reset_scene()
    m_fur = make_mat("Fur", fur_col, roughness=0.78)
    m_belly = make_mat("Belly", (min(1.0, fur_col[0]+0.12), min(1.0, fur_col[1]+0.10), min(1.0, fur_col[2]+0.10)), roughness=0.82)
    m_pink = make_mat("Pink", ear_inner_col, roughness=0.6)
    m_eye = make_mat("Eye", (0.06, 0.04, 0.04), roughness=0.15)
    m_spec = make_mat("EyeSpec", (1.0, 1.0, 1.0), roughness=0.1, emission=(1,1,1), emission_strength=0.6)
    m_nose = make_mat("Nose", (0.92, 0.52, 0.58), roughness=0.45)
    m_acc = make_mat("Accessory", acc_col, roughness=0.55)

    s = scale_mult
    # Body
    add_uv_sphere("Body", loc=(0, 0, 0.34*s), scale=(0.24*s, 0.27*s, 0.28*s), mat=m_fur)
    add_uv_sphere("Belly", loc=(0, -0.10*s, 0.32*s), scale=(0.17*s, 0.18*s, 0.20*s), mat=m_belly)
    # Fluffy tail
    add_uv_sphere("Tail", loc=(0, 0.26*s, 0.25*s), scale=(0.11*s, 0.11*s, 0.11*s), mat=m_belly)
    # Feet
    for side in (-1, 1):
        add_uv_sphere(f"Foot_{side}", loc=(side*0.12*s, -0.06*s, 0.08*s), scale=(0.09*s, 0.15*s, 0.07*s), mat=m_fur)
        add_uv_sphere(f"Paw_{side}", loc=(side*0.18*s, -0.15*s, 0.38*s), scale=(0.06*s, 0.08*s, 0.06*s), mat=m_fur)
    # Head
    add_uv_sphere("Head", loc=(0, -0.04*s, 0.68*s), scale=(0.23*s, 0.22*s, 0.21*s), mat=m_fur)
    # Cheeks
    for side in (-1, 1):
        add_uv_sphere(f"Cheek_{side}", loc=(side*0.13*s, -0.16*s, 0.63*s), scale=(0.08*s, 0.07*s, 0.065*s), mat=m_belly)
    # Eyes + highlights (facing -Y in Blender -> +Z in Godot)
    for side in (-1, 1):
        add_uv_sphere(f"Eye_{side}", loc=(side*0.09*s, -0.22*s, 0.71*s), scale=(0.042*s, 0.032*s, 0.048*s), mat=m_eye)
        add_uv_sphere(f"EyeSpec_{side}", loc=(side*0.078*s, -0.245*s, 0.725*s), scale=(0.015*s, 0.012*s, 0.015*s), mat=m_spec)
    # Nose
    add_uv_sphere("Nose", loc=(0, -0.255*s, 0.655*s), scale=(0.036*s, 0.028*s, 0.025*s), mat=m_nose)
    # Long expressive ears
    for side in (-1, 1):
        tilt = side * 0.22 if acc_type != "shy" else side * 0.42
        add_uv_sphere(f"Ear_{side}", loc=(side*0.11*s, 0.0*s, 1.02*s), scale=(0.07*s, 0.05*s, 0.24*s), rot=(0.12, tilt, 0), mat=m_fur)
        add_uv_sphere(f"EarInner_{side}", loc=(side*0.11*s, -0.028*s, 1.01*s), scale=(0.04*s, 0.025*s, 0.18*s), rot=(0.12, tilt, 0), mat=m_pink)

    # Distinct accessories
    if acc_type == "apron":
        add_uv_sphere("Apron", loc=(0, -0.13*s, 0.29*s), scale=(0.20*s, 0.16*s, 0.20*s), mat=m_acc)
        add_torus("Scarf", loc=(0, -0.02*s, 0.50*s), major=0.18*s, minor=0.045*s, mat=m_acc)
    elif acc_type == "bow":
        add_uv_sphere("BowC", loc=(0, -0.19*s, 0.50*s), scale=(0.045*s, 0.035*s, 0.04*s), mat=m_acc)
        add_uv_sphere("BowL", loc=(-0.07*s, -0.18*s, 0.50*s), scale=(0.06*s, 0.03*s, 0.045*s), mat=m_acc)
        add_uv_sphere("BowR", loc=(0.07*s, -0.18*s, 0.50*s), scale=(0.06*s, 0.03*s, 0.045*s), mat=m_acc)
    elif acc_type == "daisy":
        m_y = make_mat("DaisyCenter", (1.0, 0.82, 0.2), roughness=0.5)
        add_uv_sphere("DaisyC", loc=(0.15*s, -0.10*s, 0.86*s), scale=(0.04*s, 0.04*s, 0.04*s), mat=m_y)
        for i in range(6):
            a = i * math.pi / 3.0
            add_uv_sphere(f"DaisyP_{i}", loc=(0.15*s + math.cos(a)*0.06*s, -0.11*s, 0.86*s + math.sin(a)*0.06*s), scale=(0.032*s, 0.02*s, 0.032*s), mat=m_acc)
    elif acc_type == "shy":
        add_torus("MintScarf", loc=(0, -0.02*s, 0.50*s), major=0.17*s, minor=0.045*s, mat=m_acc)
        add_cube("ScarfTail", loc=(0.12*s, -0.16*s, 0.41*s), scale=(0.08*s, 0.04*s, 0.16*s), rot=(0.2, 0, -0.3), bevel=0.015, mat=m_acc)

    export_glb(filename)

build_rabbit("mother_rabbit.glb", (0.96, 0.92, 0.86), (0.95, 0.65, 0.72), "apron", (0.30, 0.76, 0.72), scale_mult=1.35)
build_rabbit("rabbit_white.glb",  (0.98, 0.98, 0.99), (0.98, 0.58, 0.72), "bow",   (0.96, 0.42, 0.64), scale_mult=0.88)
build_rabbit("rabbit_golden.glb", (0.95, 0.76, 0.44), (0.96, 0.68, 0.62), "daisy", (1.00, 0.98, 0.92), scale_mult=0.86)
build_rabbit("rabbit_gray.glb",   (0.72, 0.74, 0.79), (0.90, 0.68, 0.74), "shy",   (0.46, 0.86, 0.74), scale_mult=0.84)

# ---------------------------------------------------------------------------
# 2. TREES (3 variants with separate Trunk and Canopy for camera occlusion!)
# ---------------------------------------------------------------------------
def build_tree(filename, trunk_h, trunk_r, canopy_colors, puffs):
    reset_scene()
    m_trunk = make_mat("Bark", (0.44, 0.28, 0.17), roughness=0.88)
    # Narrow trunk cylinder with slight flare at base
    add_cone("Trunk", loc=(0, 0, trunk_h*0.5), r1=trunk_r*1.25, r2=trunk_r*0.78, depth=trunk_h, verts=12, mat=m_trunk)
    for idx, (pos, scl, c_idx) in enumerate(puffs):
        m_leaf = make_mat(f"CanopyMat_{c_idx}", canopy_colors[c_idx], roughness=0.78)
        add_uv_sphere(f"Canopy_{idx}", loc=pos, scale=scl, segs=14, rings=10, mat=m_leaf)
    export_glb(filename)

build_tree("tree_oak.glb", 2.4, 0.34,
    [(0.28, 0.64, 0.26), (0.36, 0.72, 0.30), (0.22, 0.54, 0.22)],
    [
        ((0, 0, 3.0), (1.55, 1.50, 1.25), 0),
        ((-0.85, 0.45, 2.65), (1.05, 1.00, 0.92), 1),
        ((0.88, -0.35, 2.75), (1.10, 1.05, 0.95), 1),
        ((0.15, 0.75, 2.55), (0.95, 0.95, 0.85), 2),
        ((0.0, -0.1, 3.85), (1.05, 1.00, 0.85), 1),
    ])

build_tree("tree_round.glb", 2.1, 0.30,
    [(0.32, 0.70, 0.32), (0.44, 0.78, 0.34)],
    [
        ((0, 0, 2.75), (1.35, 1.35, 1.40), 0),
        ((-0.65, -0.45, 2.35), (0.92, 0.92, 0.88), 1),
        ((0.68, 0.42, 2.45), (0.90, 0.90, 0.86), 1),
    ])

build_tree("tree_blossom.glb", 2.2, 0.30,
    [(0.96, 0.66, 0.78), (0.99, 0.78, 0.86), (0.92, 0.54, 0.70)],
    [
        ((0, 0, 2.85), (1.45, 1.40, 1.15), 0),
        ((-0.80, 0.35, 2.55), (0.98, 0.95, 0.88), 1),
        ((0.80, -0.35, 2.60), (1.00, 0.95, 0.88), 1),
        ((0.0, 0.0, 3.60), (0.92, 0.92, 0.75), 2),
    ])

# ---------------------------------------------------------------------------
# 3. MOTHER RABBIT'S COTTAGE (Cozy storybook cottage with round door & chimney)
# ---------------------------------------------------------------------------
reset_scene()
m_wall = make_mat("CottageWall", (0.98, 0.93, 0.82), roughness=0.82)
m_roof = make_mat("CottageRoof", (0.82, 0.34, 0.26), roughness=0.72)
m_trim = make_mat("CottageTrim", (0.52, 0.33, 0.20), roughness=0.75)
m_door = make_mat("CottageDoor", (0.46, 0.68, 0.46), roughness=0.68)
m_win  = make_mat("CottageWindow", (1.0, 0.90, 0.58), roughness=0.25, emission=(1.0, 0.85, 0.45), emission_strength=0.9)
m_stone = make_mat("CottageStone", (0.68, 0.64, 0.60), roughness=0.88)
m_gold = make_mat("CottageKnob", (0.95, 0.78, 0.28), roughness=0.35, metallic=0.6)

# Base stone foundation
add_cylinder("Foundation", loc=(0, 0, 0.25), radius=3.05, depth=0.5, verts=20, mat=m_stone)
# Rounded main body
add_cylinder("Walls", loc=(0, 0, 1.75), radius=2.85, depth=2.6, verts=20, mat=m_wall)
# Cozy curved conical roof (named Roof for occlusion fading!)
add_cone("Roof_Main", loc=(0, 0, 4.15), r1=3.55, r2=0.35, depth=2.55, verts=20, mat=m_roof)
add_uv_sphere("Roof_Cap", loc=(0, 0, 5.42), scale=(0.42, 0.42, 0.30), mat=m_roof)
# Chimney
add_cube("Chimney", loc=(1.55, 0.75, 4.45), scale=(0.82, 0.82, 2.4), bevel=0.06, mat=m_stone)
add_cube("ChimneyTop", loc=(1.55, 0.75, 5.70), scale=(1.02, 1.02, 0.25), bevel=0.04, mat=m_stone)
# Round hobbit-style front door (facing -Y -> +Z in Godot)
add_cylinder("DoorFrame", loc=(0, -2.78, 1.25), radius=0.98, depth=0.28, rot=(math.pi/2, 0, 0), verts=18, mat=m_trim)
add_cylinder("Door", loc=(0, -2.84, 1.25), radius=0.84, depth=0.24, rot=(math.pi/2, 0, 0), verts=18, mat=m_door)
add_uv_sphere("DoorKnob", loc=(0.48, -2.98, 1.22), scale=(0.10, 0.10, 0.10), mat=m_gold)
# Porch step
add_cube("PorchStep", loc=(0, -3.22, 0.16), scale=(1.9, 0.85, 0.32), bevel=0.05, mat=m_stone)
# Round windows
for side in (-1, 1):
    ang = side * 0.78
    wx = math.sin(ang) * 2.82
    wy = -math.cos(ang) * 2.82
    add_cylinder(f"WinFrame_{side}", loc=(wx, wy, 1.85), radius=0.58, depth=0.22, rot=(math.pi/2, 0, ang), verts=16, mat=m_trim)
    add_cylinder(f"WinGlass_{side}", loc=(wx*1.015, wy*1.015, 1.85), radius=0.45, depth=0.20, rot=(math.pi/2, 0, ang), verts=16, mat=m_win)
export_glb("cottage.glb")

# ---------------------------------------------------------------------------
# 4. WINDMILL (Tower + separate WindmillBlades)
# ---------------------------------------------------------------------------
reset_scene()
m_wstone = make_mat("MillWall", (0.94, 0.90, 0.82), roughness=0.85)
m_wroof  = make_mat("MillRoof", (0.36, 0.56, 0.78), roughness=0.70)
m_wwood  = make_mat("MillWood", (0.50, 0.32, 0.18), roughness=0.78)
m_wsail  = make_mat("MillSail", (0.99, 0.95, 0.84), roughness=0.65)
add_cone("Tower", loc=(0, 0, 2.7), r1=1.85, r2=1.18, depth=5.4, verts=16, mat=m_wstone)
add_cone("Roof_Mill", loc=(0, 0, 6.1), r1=1.45, r2=0.15, depth=1.6, verts=16, mat=m_wroof)
add_cylinder("MillDoor", loc=(0, -1.72, 0.9), radius=0.55, depth=0.25, rot=(math.pi/2, 0, 0), verts=14, mat=m_wwood)
export_glb("windmill_tower.glb")

reset_scene()
m_wwood  = make_mat("MillWood", (0.50, 0.32, 0.18), roughness=0.78)
m_wsail  = make_mat("MillSail", (0.99, 0.95, 0.84), roughness=0.65)
add_cylinder("Hub", loc=(0, 0, 0), radius=0.32, depth=0.55, rot=(math.pi/2, 0, 0), verts=14, mat=m_wwood)
for i in range(4):
    a = i * math.pi / 2.0
    dx = math.cos(a)
    dz = math.sin(a)
    add_cube(f"Arm_{i}", loc=(dx*1.7, 0, dz*1.7), scale=(3.4, 0.14, 0.18), rot=(0, -a, 0), bevel=0.02, mat=m_wwood)
    add_cube(f"Sail_{i}", loc=(dx*2.05 - dz*0.26, -0.05, dz*2.05 + dx*0.26), scale=(2.2, 0.06, 0.62), rot=(0, -a, 0), bevel=0.01, mat=m_wsail)
export_glb("windmill_blades.glb")

# ---------------------------------------------------------------------------
# 5. WIDE WOODEN BRIDGE (spans X axis, 8m long, 5.2m wide)
# ---------------------------------------------------------------------------
reset_scene()
m_plank = make_mat("BridgePlank", (0.64, 0.44, 0.26), roughness=0.78)
m_post  = make_mat("BridgePost",  (0.46, 0.30, 0.17), roughness=0.82)
m_rope  = make_mat("BridgeRope",  (0.84, 0.74, 0.52), roughness=0.85)
num_planks = 14
length = 8.4
width = 5.0
for i in range(num_planks):
    t = (i / (num_planks - 1)) - 0.5
    x = t * length
    arch_z = math.cos(t * math.pi) * 0.22
    add_cube(f"Plank_{i}", loc=(x, 0, arch_z + 0.12), scale=(0.54, width, 0.18), bevel=0.025, mat=m_plank)
for side in (-1, 1):
    y = side * (width * 0.48)
    for px in (-3.9, -1.3, 1.3, 3.9):
        t = px / length
        arch_z = math.cos(t * math.pi) * 0.22
        add_cylinder(f"Post_{side}_{px}", loc=(px, y, arch_z + 0.65), radius=0.14, depth=1.15, verts=10, mat=m_post)
    add_cube(f"Rail_{side}", loc=(0, y, 1.15), scale=(length, 0.14, 0.14), bevel=0.02, mat=m_rope)
export_glb("bridge.glb")

# ---------------------------------------------------------------------------
# 6. PROPS: Mushroom, Sunflower, Magic Flower, Magic Stone, Rock, Bush, Fence, Log, Carrot, Apple, Ball
# ---------------------------------------------------------------------------
# Giant Wobbling Mushroom
reset_scene()
m_stem = make_mat("MushStem", (0.96, 0.91, 0.80), roughness=0.75)
m_cap  = make_mat("MushCap",  (0.88, 0.28, 0.30), roughness=0.55)
m_spot = make_mat("MushSpot", (0.99, 0.97, 0.90), roughness=0.60)
add_cone("Stem", loc=(0, 0, 0.55), r1=0.38, r2=0.26, depth=1.1, verts=14, mat=m_stem)
add_uv_sphere("Cap", loc=(0, 0, 1.15), scale=(0.95, 0.95, 0.58), segs=16, rings=10, mat=m_cap)
for i in range(6):
    a = i * math.pi / 3.0
    add_uv_sphere(f"Spot_{i}", loc=(math.cos(a)*0.56, math.sin(a)*0.56, 1.38), scale=(0.16, 0.16, 0.12), mat=m_spot)
add_uv_sphere("Spot_Top", loc=(0.1, -0.1, 1.66), scale=(0.18, 0.18, 0.10), mat=m_spot)
export_glb("mushroom_giant.glb")

# Sunflower
reset_scene()
m_sf_stem = make_mat("SFStem", (0.30, 0.66, 0.25), roughness=0.75)
m_sf_cent = make_mat("SFCenter", (0.36, 0.22, 0.12), roughness=0.85)
m_sf_pet  = make_mat("SFPetal", (1.0, 0.82, 0.14), roughness=0.55)
add_cylinder("Stem", loc=(0, 0, 0.9), radius=0.07, depth=1.8, verts=10, mat=m_sf_stem)
add_uv_sphere("Leaf_L", loc=(-0.22, 0, 0.8), scale=(0.24, 0.12, 0.08), rot=(0, 0.4, 0), mat=m_sf_stem)
add_uv_sphere("Leaf_R", loc=(0.22, 0, 1.05), scale=(0.24, 0.12, 0.08), rot=(0, -0.4, 0), mat=m_sf_stem)
add_uv_sphere("Center", loc=(0, -0.05, 1.85), scale=(0.30, 0.14, 0.30), mat=m_sf_cent)
for i in range(12):
    a = i * math.pi * 2.0 / 12.0
    add_uv_sphere(f"Petal_{i}", loc=(math.cos(a)*0.42, -0.06, 1.85 + math.sin(a)*0.42), scale=(0.16, 0.06, 0.11), rot=(0, -a, 0), mat=m_sf_pet)
export_glb("sunflower.glb")

# Magic Flower (Closed Bud & Open Bloom)
reset_scene()
m_mf_stem = make_mat("MFStem", (0.28, 0.70, 0.36), roughness=0.7)
m_mf_pet  = make_mat("MFPetal", (0.98, 0.48, 0.82), roughness=0.45, emission=(0.95, 0.45, 0.85), emission_strength=0.25)
m_mf_core = make_mat("MFCore", (1.0, 0.92, 0.35), roughness=0.35, emission=(1.0, 0.88, 0.30), emission_strength=0.8)
add_cylinder("Stem", loc=(0, 0, 0.32), radius=0.06, depth=0.64, verts=10, mat=m_mf_stem)
add_uv_sphere("Core", loc=(0, 0, 0.72), scale=(0.18, 0.18, 0.18), mat=m_mf_core)
for i in range(6):
    a = i * math.pi / 3.0
    add_uv_sphere(f"BudPetal_{i}", loc=(math.cos(a)*0.14, math.sin(a)*0.14, 0.78), scale=(0.14, 0.14, 0.28), rot=(0.25*math.sin(a), -0.25*math.cos(a), 0), mat=m_mf_pet)
export_glb("magic_flower_closed.glb")

reset_scene()
m_mf_stem = make_mat("MFStem", (0.28, 0.70, 0.36), roughness=0.7)
m_mf_pet  = make_mat("MFPetalOpen", (1.0, 0.56, 0.88), roughness=0.40, emission=(1.0, 0.55, 0.90), emission_strength=0.6)
m_mf_core = make_mat("MFCoreOpen", (1.0, 0.95, 0.42), roughness=0.30, emission=(1.0, 0.92, 0.38), emission_strength=1.4)
add_cylinder("Stem", loc=(0, 0, 0.35), radius=0.06, depth=0.70, verts=10, mat=m_mf_stem)
add_uv_sphere("Core", loc=(0, 0, 0.74), scale=(0.22, 0.22, 0.14), mat=m_mf_core)
for i in range(6):
    a = i * math.pi / 3.0
    add_uv_sphere(f"OpenPetal_{i}", loc=(math.cos(a)*0.36, math.sin(a)*0.36, 0.74), scale=(0.24, 0.16, 0.08), rot=(0, 0, a), mat=m_mf_pet)
export_glb("magic_flower_open.glb")

# Magic Standing Stone
reset_scene()
m_st = make_mat("MagicRock", (0.62, 0.65, 0.72), roughness=0.82)
m_rune = make_mat("MagicRune", (0.35, 0.88, 1.0), roughness=0.25, emission=(0.35, 0.90, 1.0), emission_strength=1.2)
add_cone("StoneBase", loc=(0, 0, 0.85), r1=0.62, r2=0.40, depth=1.7, verts=10, mat=m_st)
add_uv_sphere("StoneTop", loc=(0, 0, 1.70), scale=(0.40, 0.40, 0.25), mat=m_st)
add_uv_sphere("CrystalCore", loc=(0, -0.44, 1.05), scale=(0.18, 0.10, 0.32), mat=m_rune)
add_uv_sphere("CrystalCoreB", loc=(0, 0.44, 1.05), scale=(0.18, 0.10, 0.32), mat=m_rune)
export_glb("magic_stone.glb")

# Rock
reset_scene()
m_rk = make_mat("Rock", (0.64, 0.62, 0.58), roughness=0.88)
add_uv_sphere("RockMain", loc=(0, 0, 0.35), scale=(0.78, 0.64, 0.46), segs=10, rings=8, mat=m_rk)
add_uv_sphere("RockSide", loc=(0.45, 0.20, 0.22), scale=(0.42, 0.38, 0.28), segs=10, rings=7, mat=m_rk)
export_glb("rock.glb")

# Bush
reset_scene()
m_b1 = make_mat("Bush1", (0.28, 0.66, 0.28), roughness=0.78)
m_b2 = make_mat("Bush2", (0.38, 0.74, 0.32), roughness=0.78)
m_berry = make_mat("Berry", (0.96, 0.42, 0.52), roughness=0.45)
add_uv_sphere("B1", loc=(0, 0, 0.45), scale=(0.75, 0.72, 0.56), segs=12, rings=9, mat=m_b1)
add_uv_sphere("B2", loc=(-0.48, 0.22, 0.35), scale=(0.52, 0.50, 0.42), segs=12, rings=8, mat=m_b2)
add_uv_sphere("B3", loc=(0.46, -0.18, 0.36), scale=(0.50, 0.48, 0.40), segs=12, rings=8, mat=m_b2)
for p in [(0.3, -0.52, 0.52), (-0.25, -0.55, 0.45), (0.05, 0.55, 0.55)]:
    add_uv_sphere("Berry", loc=p, scale=(0.08, 0.08, 0.08), mat=m_berry)
export_glb("bush.glb")

# Fence Segment (2.4m wide along X)
reset_scene()
m_fw = make_mat("FenceWood", (0.76, 0.58, 0.38), roughness=0.80)
for px in (-1.0, 1.0):
    add_cylinder(f"Post_{px}", loc=(px, 0, 0.55), radius=0.11, depth=1.1, verts=10, mat=m_fw)
    add_uv_sphere(f"Cap_{px}", loc=(px, 0, 1.12), scale=(0.12, 0.12, 0.08), mat=m_fw)
add_cube("RailTop", loc=(0, 0, 0.85), scale=(2.3, 0.10, 0.14), bevel=0.02, mat=m_fw)
add_cube("RailBot", loc=(0, 0, 0.42), scale=(2.3, 0.10, 0.14), bevel=0.02, mat=m_fw)
export_glb("fence.glb")

# Hollow Log
reset_scene()
m_bark = make_mat("LogBark", (0.42, 0.27, 0.16), roughness=0.88)
m_moss = make_mat("LogMoss", (0.36, 0.68, 0.28), roughness=0.80)
add_cylinder("Log", loc=(0, 0, 0.45), radius=0.48, depth=2.6, rot=(0, math.pi/2, 0), verts=14, mat=m_bark)
add_uv_sphere("Moss1", loc=(-0.5, 0.1, 0.85), scale=(0.55, 0.36, 0.20), mat=m_moss)
add_uv_sphere("Moss2", loc=(0.6, -0.1, 0.82), scale=(0.45, 0.30, 0.18), mat=m_moss)
export_glb("hollow_log.glb")

# Carrot Bed
reset_scene()
m_soil = make_mat("Soil", (0.42, 0.28, 0.18), roughness=0.92)
m_car  = make_mat("Carrot", (0.96, 0.48, 0.14), roughness=0.55)
m_cgrn = make_mat("CarrotTop", (0.28, 0.72, 0.26), roughness=0.70)
add_cube("Bed", loc=(0, 0, 0.12), scale=(2.2, 1.1, 0.24), bevel=0.08, mat=m_soil)
for ix in (-0.65, 0.0, 0.65):
    for iy in (-0.25, 0.25):
        add_cone(f"Car_{ix}_{iy}", loc=(ix, iy, 0.24), r1=0.06, r2=0.12, depth=0.22, verts=10, mat=m_car)
        add_uv_sphere(f"Top_{ix}_{iy}", loc=(ix, iy, 0.44), scale=(0.14, 0.14, 0.18), mat=m_cgrn)
export_glb("carrot_bed.glb")

# Apple
reset_scene()
m_ap = make_mat("AppleRed", (0.92, 0.22, 0.22), roughness=0.35)
m_al = make_mat("AppleLeaf", (0.30, 0.74, 0.28), roughness=0.65)
add_uv_sphere("Apple", loc=(0, 0, 0.20), scale=(0.22, 0.22, 0.20), mat=m_ap)
add_uv_sphere("Leaf", loc=(0.08, 0, 0.40), scale=(0.10, 0.05, 0.04), rot=(0, 0.4, 0), mat=m_al)
export_glb("apple.glb")

# Kickable Striped Ball
reset_scene()
m_ball1 = make_mat("BallBlue", (0.26, 0.72, 0.98), roughness=0.35)
m_ball2 = make_mat("BallYellow", (1.0, 0.84, 0.24), roughness=0.35)
add_uv_sphere("Ball", loc=(0, 0, 0.34), scale=(0.34, 0.34, 0.34), segs=16, rings=12, mat=m_ball1)
add_torus("Stripe", loc=(0, 0, 0.34), major=0.32, minor=0.05, mat=m_ball2)
export_glb("ball.glb")

# ---------------------------------------------------------------------------
# 7. THREE GENTLE TROUBLEMAKERS
# ---------------------------------------------------------------------------
# 7A. Forest Puff (mossy bouncy puffball -> fluffy garden helper)
reset_scene()
m_fp = make_mat("PuffBody", (0.42, 0.66, 0.34), roughness=0.82)
m_fp2 = make_mat("PuffTuft", (0.60, 0.82, 0.36), roughness=0.75)
m_eye_w = make_mat("EyeW", (0.98, 0.98, 0.98), roughness=0.2)
m_eye_b = make_mat("EyeB", (0.10, 0.10, 0.12), roughness=0.15)
m_brow = make_mat("Brow", (0.24, 0.40, 0.18), roughness=0.7)
add_uv_sphere("PuffMain", loc=(0, 0, 0.72), scale=(0.76, 0.72, 0.68), segs=16, rings=12, mat=m_fp)
for i in range(6):
    a = i * math.pi / 3.0
    add_uv_sphere(f"Fluff_{i}", loc=(math.cos(a)*0.52, math.sin(a)*0.52, 0.62), scale=(0.34, 0.34, 0.32), mat=m_fp2)
add_uv_sphere("LeafSprout", loc=(0, 0, 1.48), scale=(0.24, 0.14, 0.28), rot=(0.2, 0, 0), mat=m_fp2)
for side in (-1, 1):
    add_uv_sphere(f"EyeW_{side}", loc=(side*0.24, -0.64, 0.82), scale=(0.14, 0.08, 0.16), mat=m_eye_w)
    add_uv_sphere(f"EyeP_{side}", loc=(side*0.24, -0.71, 0.82), scale=(0.07, 0.05, 0.08), mat=m_eye_b)
    add_cube(f"Brow_{side}", loc=(side*0.24, -0.68, 0.99), scale=(0.24, 0.07, 0.07), rot=(0, side*0.22, 0), bevel=0.015, mat=m_brow)
export_glb("forest_puff.glb")

# 7B. Bubble Mischief (iridescent playful bubble sprite)
reset_scene()
m_bub = make_mat("BubbleMain", (0.58, 0.88, 1.0), roughness=0.10, emission=(0.45, 0.82, 1.0), emission_strength=0.35, alpha=0.82)
m_bub2 = make_mat("BubbleMini", (0.84, 0.68, 1.0), roughness=0.10, emission=(0.75, 0.60, 1.0), emission_strength=0.45, alpha=0.85)
m_eye_w = make_mat("EyeW", (1, 1, 1), roughness=0.15)
m_eye_b = make_mat("EyeB", (0.08, 0.12, 0.24), roughness=0.15)
add_uv_sphere("BubbleBody", loc=(0, 0, 0.95), scale=(0.72, 0.72, 0.72), segs=18, rings=14, mat=m_bub)
add_uv_sphere("Mini1", loc=(-0.68, 0.1, 1.42), scale=(0.24, 0.24, 0.24), mat=m_bub2)
add_uv_sphere("Mini2", loc=(0.65, -0.1, 1.35), scale=(0.20, 0.20, 0.20), mat=m_bub2)
add_uv_sphere("Mini3", loc=(0.0, 0.35, 1.72), scale=(0.16, 0.16, 0.16), mat=m_bub)
for side in (-1, 1):
    add_uv_sphere(f"EyeW_{side}", loc=(side*0.22, -0.65, 1.02), scale=(0.13, 0.08, 0.15), mat=m_eye_w)
    add_uv_sphere(f"EyeP_{side}", loc=(side*0.22, -0.71, 1.02), scale=(0.065, 0.05, 0.075), mat=m_eye_b)
export_glb("bubble_mischief.glb")

# 7C. Grumpy Cloud (puffy lavender-blue storm cloud -> warm sunny cloud)
reset_scene()
m_cld = make_mat("CloudBody", (0.56, 0.60, 0.76), roughness=0.78)
m_eye_w = make_mat("EyeW", (1, 1, 1), roughness=0.2)
m_eye_b = make_mat("EyeB", (0.12, 0.12, 0.18), roughness=0.15)
m_cbrow = make_mat("CloudBrow", (0.34, 0.36, 0.52), roughness=0.75)
add_uv_sphere("CloudC", loc=(0, 0, 1.15), scale=(0.75, 0.58, 0.58), segs=16, rings=12, mat=m_cld)
add_uv_sphere("CloudL", loc=(-0.62, 0.04, 1.00), scale=(0.52, 0.48, 0.46), mat=m_cld)
add_uv_sphere("CloudR", loc=(0.62, 0.04, 1.00), scale=(0.52, 0.48, 0.46), mat=m_cld)
add_uv_sphere("CloudTop", loc=(0.08, 0.06, 1.52), scale=(0.48, 0.44, 0.42), mat=m_cld)
for side in (-1, 1):
    add_uv_sphere(f"EyeW_{side}", loc=(side*0.22, -0.52, 1.14), scale=(0.12, 0.08, 0.14), mat=m_eye_w)
    add_uv_sphere(f"EyeP_{side}", loc=(side*0.22, -0.58, 1.14), scale=(0.06, 0.05, 0.07), mat=m_eye_b)
    add_cube(f"Brow_{side}", loc=(side*0.22, -0.56, 1.30), scale=(0.24, 0.06, 0.07), rot=(0, side*0.28, 0), bevel=0.015, mat=m_cbrow)
export_glb("grumpy_cloud.glb")

print("ALL WORLD ASSETS GENERATED SUCCESSFULLY!")
