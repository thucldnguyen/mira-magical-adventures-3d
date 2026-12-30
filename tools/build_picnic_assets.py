import bpy
import math
import os

OUT_DIR = "/Users/thucnguyen/Documents/GitHub/mira-magical-adventures-3d/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_lin(c):
    return (c[0] ** 2.2, c[1] ** 2.2, c[2] ** 2.2)


def make_mat(name, color, roughness=0.62, metallic=0.0, emission=None, emission_strength=0.0):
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
    return mat


def smooth_obj(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True


def add_empty(name, loc=(0, 0, 0), parent=None):
    emp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(emp)
    emp.location = loc
    if parent:
        emp.parent = parent
    return emp


def add_uv_sphere(name, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), segs=18, rings=14, mat=None, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_cylinder(name, loc=(0, 0, 0), radius=0.5, depth=1.0, rot=(0, 0, 0), verts=16, mat=None, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_cone(name, loc=(0, 0, 0), r1=0.5, r2=0.1, depth=1.0, rot=(0, 0, 0), verts=16, mat=None, parent=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_cube(name, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), bevel=0.04, mat=None, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_torus(name, loc=(0, 0, 0), major=0.5, minor=0.08, rot=(0, 0, 0), mat=None, parent=None):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major,
        minor_radius=minor,
        major_segments=22,
        minor_segments=10,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    smooth_obj(obj)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_materials="EXPORT",
        export_yup=True,
        export_extras=False,
    )
    print("Exported:", path)


# ===========================================================================
# 1. STORYBOOK ARTICULATED BABY ELEPHANT (picnic_elephant.glb)
# Blender -Y faces Godot +Z (towards the camera). Z is up in Blender -> Y in Godot.
# ===========================================================================
reset_scene()

m_skin = make_mat("ElephantBlue", (0.52, 0.72, 0.90), roughness=0.56)
m_skin_dark = make_mat("ElephantBlueDark", (0.40, 0.58, 0.78), roughness=0.58)
m_belly = make_mat("ElephantBelly", (0.86, 0.92, 0.97), roughness=0.62)
m_ear_pink = make_mat("ElephantEarPink", (0.98, 0.74, 0.80), roughness=0.62)
m_cheek = make_mat("ElephantCheek", (0.98, 0.60, 0.68), roughness=0.55)
m_nail = make_mat("ElephantNail", (0.97, 0.94, 0.86), roughness=0.45)
m_tusk = make_mat("ElephantTusk", (0.99, 0.97, 0.90), roughness=0.35)
m_eye_w = make_mat("EyeWhite", (0.99, 0.99, 1.0), roughness=0.18)
m_eye_iris = make_mat("EyeIris", (0.12, 0.10, 0.14), roughness=0.12)
m_eye_spec = make_mat("EyeSpec", (1.0, 1.0, 1.0), roughness=0.05, emission=(1.0, 1.0, 1.0), emission_strength=0.6)
m_brow = make_mat("ElephantBrow", (0.28, 0.42, 0.60), roughness=0.60)
m_trunk_tip = make_mat("TrunkTipPink", (0.94, 0.68, 0.76), roughness=0.58)

root = add_empty("ElephantRoot", (0, 0, 0))
body = add_empty("BodyPivot", (0, 0, 0.92), parent=root)

# Plump rounded torso + cream tummy
add_uv_sphere("Torso", loc=(0, 0.10, 0.05), scale=(0.74, 0.88, 0.68), segs=22, rings=16, mat=m_skin, parent=body)
add_uv_sphere("Belly", loc=(0, -0.18, -0.16), scale=(0.54, 0.64, 0.44), segs=18, rings=12, mat=m_belly, parent=body)

# 4 sturdy chunky legs with rounded feet & cute cream toenails
leg_coords = [
    ("LegFL", -0.40, -0.42),
    ("LegFR",  0.40, -0.42),
    ("LegBL", -0.40,  0.48),
    ("LegBR",  0.40,  0.48),
]
for lname, lx, ly in leg_coords:
    add_cylinder(lname, loc=(lx, ly, -0.46), radius=0.22, depth=0.76, verts=16, mat=m_skin, parent=body)
    add_uv_sphere(f"{lname}_Foot", loc=(lx, ly, -0.80), scale=(0.24, 0.26, 0.14), segs=14, rings=10, mat=m_skin_dark, parent=body)
    for ni, nx in enumerate((-0.10, 0.0, 0.10)):
        add_uv_sphere(
            f"{lname}_Nail_{ni}",
            loc=(lx + nx, ly - 0.22, -0.83),
            scale=(0.055, 0.045, 0.045),
            segs=10,
            rings=8,
            mat=m_nail,
            parent=body,
        )

# Cute wagging tail at +Y (back)
tail = add_empty("TailPivot", (0, 0.94, 0.06), parent=body)
add_cone("TailStem", loc=(0, 0.18, -0.14), r1=0.07, r2=0.035, depth=0.42, rot=(0.85, 0, 0), verts=10, mat=m_skin, parent=tail)
add_uv_sphere("TailTuft", loc=(0, 0.34, -0.30), scale=(0.09, 0.12, 0.09), segs=10, rings=8, mat=m_skin_dark, parent=tail)

# Expressive HeadPivot at front (-Y)
head = add_empty("HeadPivot", (0, -0.74, 0.42), parent=body)
add_uv_sphere("HeadMain", loc=(0, -0.12, 0.04), scale=(0.62, 0.58, 0.56), segs=22, rings=16, mat=m_skin, parent=head)
# Cute crown fluff tuft
add_uv_sphere("HairTuft1", loc=(0, -0.10, 0.60), scale=(0.11, 0.10, 0.14), rot=(0.25, 0, 0), segs=10, rings=8, mat=m_skin_dark, parent=head)
add_uv_sphere("HairTuft2", loc=(0.09, -0.06, 0.58), scale=(0.08, 0.08, 0.11), rot=(0.15, -0.35, 0), segs=10, rings=8, mat=m_skin_dark, parent=head)

# Eyes, sparkling pupils, eyebrows, rosy cheeks, tiny ivory tusks, smiling mouth
for side, tag in ((-1, "L"), (1, "R")):
    add_uv_sphere(f"EyeW_{tag}", loc=(side * 0.25, -0.60, 0.14), scale=(0.13, 0.09, 0.15), segs=14, rings=10, mat=m_eye_w, parent=head)
    add_uv_sphere(f"EyeP_{tag}", loc=(side * 0.25, -0.67, 0.13), scale=(0.075, 0.055, 0.09), segs=12, rings=10, mat=m_eye_iris, parent=head)
    add_uv_sphere(f"EyeS_{tag}", loc=(side * 0.22, -0.71, 0.18), scale=(0.028, 0.025, 0.028), segs=8, rings=6, mat=m_eye_spec, parent=head)
    add_cube(f"Brow_{tag}", loc=(side * 0.25, -0.62, 0.32), scale=(0.18, 0.05, 0.055), rot=(0, -side * 0.14, 0), bevel=0.015, mat=m_brow, parent=head)
    add_uv_sphere(f"Cheek_{tag}", loc=(side * 0.38, -0.54, -0.03), scale=(0.11, 0.06, 0.075), segs=10, rings=8, mat=m_cheek, parent=head)
    # Cute tiny rounded baby tusks
    add_cone(f"Tusk_{tag}", loc=(side * 0.22, -0.64, -0.18), r1=0.055, r2=0.018, depth=0.22, rot=(-1.25, side * 0.25, 0), verts=10, mat=m_tusk, parent=head)

# Big floppy pink-lined ears (individually pivoted so they flap joyfully!)
for side, tag in ((-1, "L"), (1, "R")):
    ear_p = add_empty(f"Ear{tag}Pivot", (side * 0.52, -0.02, 0.08), parent=head)
    add_uv_sphere(
        f"EarOuter_{tag}",
        loc=(side * 0.36, 0.06, -0.06),
        scale=(0.48, 0.12, 0.52),
        rot=(0.08, side * 0.14, side * 0.26),
        segs=18,
        rings=12,
        mat=m_skin,
        parent=ear_p,
    )
    add_uv_sphere(
        f"EarInner_{tag}",
        loc=(side * 0.34, -0.02, -0.07),
        scale=(0.35, 0.075, 0.38),
        rot=(0.08, side * 0.14, side * 0.26),
        segs=16,
        rings=10,
        mat=m_ear_pink,
        parent=ear_p,
    )

# 3-Segment Articulated Trunk (TrunkBase -> TrunkMid -> TrunkTip -> WaterSprayOrigin)
# Positioned directly in front of the snout (-Y), curving naturally forward & slightly down at rest
trunk_base = add_empty("TrunkBase", (0, -0.62, -0.06), parent=head)
add_uv_sphere("TrunkSeg0Joint", loc=(0, -0.04, 0.0), scale=(0.20, 0.20, 0.20), segs=14, rings=10, mat=m_skin, parent=trunk_base)
add_cone("TrunkSeg0", loc=(0, -0.22, -0.10), r1=0.20, r2=0.15, depth=0.42, rot=(1.12, 0, 0), verts=16, mat=m_skin, parent=trunk_base)

trunk_mid = add_empty("TrunkMid", (0, -0.40, -0.20), parent=trunk_base)
add_uv_sphere("TrunkSeg1Joint", loc=(0, 0, 0), scale=(0.155, 0.155, 0.155), segs=14, rings=10, mat=m_skin, parent=trunk_mid)
add_cone("TrunkSeg1", loc=(0, -0.18, -0.15), r1=0.15, r2=0.115, depth=0.42, rot=(0.88, 0, 0), verts=16, mat=m_skin, parent=trunk_mid)

trunk_tip = add_empty("TrunkTip", (0, -0.34, -0.28), parent=trunk_mid)
add_uv_sphere("TrunkSeg2Joint", loc=(0, 0, 0), scale=(0.118, 0.118, 0.118), segs=14, rings=10, mat=m_skin, parent=trunk_tip)
add_cone("TrunkSeg2", loc=(0, -0.17, -0.06), r1=0.115, r2=0.095, depth=0.34, rot=(1.28, 0, 0), verts=16, mat=m_skin, parent=trunk_tip)
add_torus("TrunkTipRim", loc=(0, -0.33, -0.10), major=0.088, minor=0.032, rot=(1.28, 0, 0), mat=m_skin_dark, parent=trunk_tip)
add_uv_sphere("TrunkNozzle", loc=(0, -0.34, -0.10), scale=(0.062, 0.04, 0.062), segs=10, rings=8, mat=m_trunk_tip, parent=trunk_tip)

# Exact water spray anchor at trunk opening!
add_empty("WaterSprayOrigin", (0, -0.38, -0.11), parent=trunk_tip)

export_glb("picnic_elephant.glb")


# ===========================================================================
# 2. STORYBOOK GOLDEN BANANA (picnic_banana.glb)
# Bright yellow crescent banana, unmistakable from elevated camera & in hands
# ===========================================================================
reset_scene()
m_ban = make_mat("BananaYellow", (1.0, 0.85, 0.18), roughness=0.36)
m_ban_hi = make_mat("BananaGold", (0.98, 0.78, 0.12), roughness=0.38)
m_tip = make_mat("BananaTip", (0.36, 0.22, 0.10), roughness=0.72)

# Build a chunky, unmistakable curved banana using smoothly overlapping tapered segments along an arc
arc_pts = [
    (-0.26, 0.0, 0.22, 0.055),
    (-0.18, 0.0, 0.14, 0.082),
    (-0.07, 0.0, 0.10, 0.095),
    ( 0.05, 0.0, 0.11, 0.095),
    ( 0.17, 0.0, 0.16, 0.082),
    ( 0.26, 0.0, 0.25, 0.055),
]
for i, (x, y, z, r) in enumerate(arc_pts):
    add_uv_sphere(f"BanSeg_{i}", loc=(x, y, z), scale=(r * 1.35, r * 0.92, r * 0.98), segs=14, rings=10, mat=m_ban if i % 2 == 0 else m_ban_hi)

# Stem on right end and dark nub on left end
add_cylinder("BanStem", loc=(0.31, 0.0, 0.31), radius=0.030, depth=0.11, rot=(0, -0.75, 0), verts=10, mat=m_tip)
add_uv_sphere("BanNub", loc=(-0.30, 0.0, 0.25), scale=(0.038, 0.032, 0.032), segs=8, rings=6, mat=m_tip)

export_glb("picnic_banana.glb")


# ===========================================================================
# 3. WOVEN RETURN PICNIC BASKET (picnic_basket.glb)
# Warm open wicker basket with arched handle and red/cream rim
# ===========================================================================
reset_scene()
m_wicker = make_mat("WickerMain", (0.78, 0.54, 0.28), roughness=0.78)
m_wicker_d = make_mat("WickerDark", (0.60, 0.38, 0.18), roughness=0.82)
m_cloth_r = make_mat("BasketClothRed", (0.92, 0.26, 0.26), roughness=0.68)
m_cloth_w = make_mat("BasketClothCream", (0.99, 0.95, 0.86), roughness=0.70)

add_cone("BasketBody", loc=(0, 0, 0.28), r1=0.46, r2=0.62, depth=0.56, verts=20, mat=m_wicker)
# Decorative woven bands
add_torus("BandLow", loc=(0, 0, 0.16), major=0.50, minor=0.045, mat=m_wicker_d)
add_torus("BandMid", loc=(0, 0, 0.34), major=0.55, minor=0.045, mat=m_wicker_d)
# Cozy red & cream rim + hollow dark interior base
add_torus("RimCloth", loc=(0, 0, 0.55), major=0.61, minor=0.068, mat=m_cloth_r)
add_cylinder("BasketInner", loc=(0, 0, 0.44), radius=0.52, depth=0.08, verts=18, mat=m_cloth_w)

# Arched handle over the top (12 segments along semicircle in X-Z)
for i in range(13):
    t = i / 12.0
    ang = math.pi * t
    hx = math.cos(ang) * 0.58
    hz = 0.54 + math.sin(ang) * 0.56
    add_uv_sphere(f"Handle_{i}", loc=(hx, 0, hz), scale=(0.065, 0.065, 0.065), segs=10, rings=8, mat=m_wicker_d)

export_glb("picnic_basket.glb")


# ===========================================================================
# 4. RED & CREAM GINGHAM PICNIC BLANKET (picnic_blanket.glb)
# Warm flat cozy blanket (4.6m x 3.8m) with cream stitched border
# ===========================================================================
reset_scene()
m_cream = make_mat("BlanketCream", (0.99, 0.95, 0.87), roughness=0.82)
m_red = make_mat("BlanketRed", (0.92, 0.30, 0.30), roughness=0.80)
m_pink = make_mat("BlanketPink", (0.96, 0.62, 0.60), roughness=0.80)

# Cream base border
add_cube("BlanketBase", loc=(0, 0, 0.025), scale=(4.6, 3.8, 0.045), bevel=0.02, mat=m_cream)

# Crisp woven gingham grid tiles slightly proud of base
cols = 8
rows = 6
tile_w = 4.24 / cols
tile_d = 3.44 / rows
for r in range(rows):
    for c in range(cols):
        cx = -2.12 + (c + 0.5) * tile_w
        cy = -1.72 + (r + 0.5) * tile_d
        if (r % 2 == 0) and (c % 2 == 0):
            mat = m_red
        elif (r % 2 == 0) or (c % 2 == 0):
            mat = m_pink
        else:
            continue
        add_cube(f"Tile_{r}_{c}", loc=(cx, cy, 0.052), scale=(tile_w * 0.99, tile_d * 0.99, 0.012), bevel=0.0, mat=mat)

export_glb("picnic_blanket.glb")


# ===========================================================================
# 5. COZY PICNIC PLATE (picnic_plate.glb)
# Cream wooden/ceramic plate with gold rim in front of animal friend
# ===========================================================================
reset_scene()
m_plate = make_mat("PlateCream", (0.99, 0.96, 0.88), roughness=0.35)
m_gold = make_mat("PlateGold", (0.98, 0.78, 0.24), roughness=0.30)
add_cylinder("PlateBase", loc=(0, 0, 0.03), radius=0.46, depth=0.06, verts=22, mat=m_plate)
add_torus("PlateRim", loc=(0, 0, 0.065), major=0.44, minor=0.042, mat=m_gold)
export_glb("picnic_plate.glb")

print("ALL PICNIC 3D ASSETS GENERATED SUCCESSFULLY!")
