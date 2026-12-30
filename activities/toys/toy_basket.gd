extends Node3D

# Identical woven basket with hinged lid for Missing Toys.
# Fairness invariant: every basket shares the exact same mesh, materials,
# scale, shadows, lid geometry, and trigger radius. Zero target-specific cues!

const BASKET_MODEL := "res://assets/models/picnic_basket.glb"
const BASKET_SCALE := 1.18
const RIM_Y := 0.715
const LID_RADIUS := 0.80
const OPEN_ANGLE_RAD := -2.38 # Folds neatly back (~-136 deg) so it never blocks the rabbit!
const ENTRY_RADIUS := 1.48
const EXIT_RADIUS := 2.08

var basket_id: int = 0
var slot_index: int = 0
var is_open: bool = false
var opened_during_search: bool = false
var needs_fresh_approach: bool = false

var _visual_root: Node3D
var _lid_pivot: Node3D
var _toy_anchor: Node3D
var _lid_tween: Tween = null
var _wiggle_tween: Tween = null
var _shared_lid_mat: StandardMaterial3D
var _shared_rim_mat: StandardMaterial3D
var _shared_inner_mat: StandardMaterial3D

func setup(id: int, slot: int, lid_mat: StandardMaterial3D, rim_mat: StandardMaterial3D, inner_mat: StandardMaterial3D) -> void:
	basket_id = id
	slot_index = slot
	_shared_lid_mat = lid_mat
	_shared_rim_mat = rim_mat
	_shared_inner_mat = inner_mat
	name = "ToyBasket_%d" % id

func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# 1. Identical woven basket base (existing project asset picnic_basket.glb)
	var packed := load(BASKET_MODEL) as PackedScene
	if packed:
		var body := packed.instantiate() as Node3D
		body.name = "BasketMesh"
		body.scale = Vector3.ONE * BASKET_SCALE
		body.position = Vector3(0.0, 0.28 * BASKET_SCALE, 0.0)
		_visual_root.add_child(body)

	# 2. Dark cozy interior disc above basket top so open baskets unmistakably read as hollow on WebGL & Mac!
	var inner := MeshInstance3D.new()
	inner.name = "BasketInterior"
	var inner_cyl := CylinderMesh.new()
	inner_cyl.top_radius = 0.68
	inner_cyl.bottom_radius = 0.64
	inner_cyl.height = 0.03
	inner_cyl.radial_segments = 24
	inner.mesh = inner_cyl
	inner.material_override = _shared_inner_mat
	inner.position = Vector3(0.0, 0.70, 0.0)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(inner)

	# 3. Toy anchor inside the basket (hidden completely when lid is closed)
	_toy_anchor = Node3D.new()
	_toy_anchor.name = "ToyAnchor"
	_toy_anchor.position = Vector3(0.0, 0.72, 0.0)
	_visual_root.add_child(_toy_anchor)

	# 4. Hinged woven lid pivoted at back rim (-Z) so it tilts cleanly open toward the back
	_lid_pivot = Node3D.new()
	_lid_pivot.name = "LidPivot"
	_lid_pivot.position = Vector3(0.0, RIM_Y, -LID_RADIUS * 0.92)
	_visual_root.add_child(_lid_pivot)

	var lid_offset := Node3D.new()
	lid_offset.name = "LidBody"
	lid_offset.position = Vector3(0.0, 0.0, LID_RADIUS * 0.92)
	_lid_pivot.add_child(lid_offset)

	# Main opaque lid cap (completely covers basket opening with zero gaps!)
	var cap := MeshInstance3D.new()
	cap.name = "LidCap"
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = LID_RADIUS * 0.96
	cap_cyl.bottom_radius = LID_RADIUS * 1.03
	cap_cyl.height = 0.14
	cap_cyl.radial_segments = 28
	cap.mesh = cap_cyl
	cap.material_override = _shared_lid_mat
	cap.position = Vector3(0.0, 0.06, 0.0)
	lid_offset.add_child(cap)

	# Braided rim band around lid edge
	var rim := MeshInstance3D.new()
	rim.name = "LidRim"
	var rim_torus := TorusMesh.new()
	rim_torus.inner_radius = LID_RADIUS * 0.88
	rim_torus.outer_radius = LID_RADIUS * 1.04
	rim_torus.rings = 24
	rim_torus.ring_segments = 10
	rim.mesh = rim_torus
	rim.material_override = _shared_rim_mat
	rim.position = Vector3(0.0, 0.04, 0.0)
	rim.scale = Vector3(1.0, 0.55, 1.0)
	lid_offset.add_child(rim)

	# Rounded wooden handle knob on top of lid
	var knob := MeshInstance3D.new()
	knob.name = "LidKnob"
	var knob_sphere := SphereMesh.new()
	knob_sphere.radius = 0.19
	knob_sphere.height = 0.30
	knob_sphere.radial_segments = 14
	knob_sphere.rings = 8
	knob.mesh = knob_sphere
	knob.material_override = _shared_rim_mat
	knob.position = Vector3(0.0, 0.24, 0.0)
	lid_offset.add_child(knob)

	# 5. Soft static collision cylinder so Mira walks smoothly around and behind baskets
	var body_col := StaticBody3D.new()
	body_col.name = "BasketCollider"
	body_col.collision_layer = 1
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.64
	cyl.height = 1.4
	col.shape = cyl
	col.position = Vector3(0.0, 0.7, 0.0)
	body_col.add_child(col)
	add_child(body_col)

func get_toy_rest_world_pos() -> Vector3:
	if is_instance_valid(_toy_anchor):
		return _toy_anchor.global_position
	return global_position + Vector3(0.0, 0.46, 0.0)

func get_lid_angle() -> float:
	return _lid_pivot.rotation.x if is_instance_valid(_lid_pivot) else 0.0

func set_lid_open(open: bool, instant: bool = false, duration: float = 0.38) -> void:
	is_open = open
	if is_instance_valid(_lid_tween):
		_lid_tween.kill()
		_lid_tween = null
	if not is_instance_valid(_lid_pivot):
		return
	var target_x := OPEN_ANGLE_RAD if open else 0.0
	if instant or duration <= 0.01:
		_lid_pivot.rotation.x = target_x
		return
	var dur := duration * (1.25 if GameState.reduced_motion else 1.0)
	_lid_tween = create_tween()
	_lid_tween.set_trans(Tween.TRANS_BACK if open and not GameState.reduced_motion else Tween.TRANS_SINE)
	_lid_tween.set_ease(Tween.EASE_OUT if open else Tween.EASE_IN_OUT)
	_lid_tween.tween_property(_lid_pivot, "rotation:x", target_x, dur)

func play_gentle_hint_bob() -> void:
	# Identical subtle bob played on ALL closed baskets when Labrador gives a nonverbal search cue.
	if is_instance_valid(_wiggle_tween):
		_wiggle_tween.kill()
		_wiggle_tween = null
	if not is_instance_valid(_visual_root):
		return
	_visual_root.scale = Vector3.ONE
	if GameState.reduced_motion:
		_wiggle_tween = create_tween()
		_wiggle_tween.tween_property(_visual_root, "scale", Vector3(1.04, 1.04, 1.04), 0.25)
		_wiggle_tween.tween_property(_visual_root, "scale", Vector3.ONE, 0.25)
	else:
		_wiggle_tween = create_tween()
		_wiggle_tween.tween_property(_visual_root, "scale", Vector3(1.06, 0.96, 1.06), 0.14)
		_wiggle_tween.tween_property(_visual_root, "scale", Vector3(0.97, 1.07, 0.97), 0.16)
		_wiggle_tween.tween_property(_visual_root, "scale", Vector3.ONE, 0.16)

func stop_animations() -> void:
	if is_instance_valid(_lid_tween):
		_lid_tween.kill()
		_lid_tween = null
	if is_instance_valid(_wiggle_tween):
		_wiggle_tween.kill()
		_wiggle_tween = null
	if is_instance_valid(_visual_root):
		_visual_root.scale = Vector3.ONE
