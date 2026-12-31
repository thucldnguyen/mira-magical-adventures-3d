extends Node3D

# Identical woven basket with hinged lid for Missing Toys.
# Fairness invariant: every basket shares the exact same mesh, materials,
# scale, shadows, lid geometry, and trigger radius. Zero target-specific cues!

const BASKET_MODEL := preload("res://activities/toys/assets/wicker.glb")
const BASKET_SCALE := 0.34
const OPEN_ANGLE_RAD := 0.94
const ENTRY_RADIUS := 1.48
const EXIT_RADIUS := 2.08

var basket_id: int = 0
var slot_index: int = 0
var is_open: bool = false
var opened_during_search: bool = false
var needs_fresh_approach: bool = false

var _visual_root: Node3D
var _hinges: Array[Node3D] = []
var _toy_anchor: Node3D
var _lid_tween: Tween = null
var _wiggle_tween: Tween = null

func setup(id: int, slot: int) -> void:
	basket_id = id
	slot_index = slot
	name = "ToyBasket_%d" % id

func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Poly by Google. The original basket has two lids hinged beside the handle.
	var body := BASKET_MODEL.instantiate() as Node3D
	body.scale = Vector3(1, 1.18, 1.15) * BASKET_SCALE
	body.rotation_degrees.y = 48
	_visual_root.add_child(body)
	for side in [-1, 1]:
		var panel := body.get_node("LeftLid" if side < 0 else "RightLid") as MeshInstance3D
		var hinge := Node3D.new()
		body.add_child(hinge)
		hinge.position = Vector3(0.19 * side, 2.63, 0)
		panel.reparent(hinge, false)
		panel.position = -hinge.position
		# The source asset ships with the left lid partially open.
		if side < 0:
			panel.transform = Transform3D(Basis(Vector3.BACK, 0.30), Vector3.ZERO) * panel.transform
		_hinges.append(hinge)

	_toy_anchor = Node3D.new()
	_toy_anchor.name = "ToyAnchor"
	_toy_anchor.position = Vector3(-1.45, 2.68, 0)
	body.add_child(_toy_anchor)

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

func _pose_lids(angle: float) -> void:
	_hinges[0].rotation.z = -angle
	_hinges[1].rotation.z = angle

func set_lid_open(open: bool, instant: bool = false, duration: float = 0.38) -> void:
	is_open = open
	if is_instance_valid(_lid_tween):
		_lid_tween.kill()
		_lid_tween = null
	if _hinges.is_empty():
		return
	var angle := OPEN_ANGLE_RAD if open else 0.0
	if instant or duration <= 0.01:
		_pose_lids(angle)
		return
	var dur := duration * (1.25 if GameState.reduced_motion else 1.0)
	_lid_tween = create_tween()
	_lid_tween.set_trans(Tween.TRANS_BACK if open and not GameState.reduced_motion else Tween.TRANS_SINE)
	_lid_tween.set_ease(Tween.EASE_OUT if open else Tween.EASE_IN_OUT)
	_lid_tween.tween_method(_pose_lids, _hinges[1].rotation.z, angle, dur)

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
