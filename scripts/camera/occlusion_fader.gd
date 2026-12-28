class_name OcclusionFader
extends Node

var camera: Camera3D
var target: Node3D
var _occluders: Array[Dictionary] = []

func register_occluder(root_node: Node3D, radius: float = 2.6, height: float = 3.5) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_fade_meshes(root_node, meshes)
	if meshes.is_empty():
		return
	var mats: Array[StandardMaterial3D] = []
	for mi in meshes:
		for s in range(mi.get_surface_override_material_count()):
			var base := mi.get_active_material(s)
			if base is StandardMaterial3D:
				var dup := base.duplicate() as StandardMaterial3D
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.set_surface_override_material(s, dup)
				mats.append(dup)
	_occluders.append({
		"node": root_node,
		"mats": mats,
		"radius": radius,
		"height": height,
		"alpha": 1.0,
	})

func _collect_fade_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var nm := node.name.to_lower()
		if nm.contains("canopy") or nm.contains("roof"):
			out.append(node)
	for child in node.get_children():
		_collect_fade_meshes(child, out)

func _process(delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(target):
		return
	var tpos := target.global_position
	for entry in _occluders:
		var node: Node3D = entry["node"]
		if not is_instance_valid(node):
			continue
		var npos := node.global_position
		# Camera looks from +Z toward -Z at -55 deg: an occluder blocks Mira if it is
		# in front of Mira (+Z side) and horizontally within its canopy/roof radius.
		var dz := npos.z - tpos.z
		var dx := absf(npos.x - tpos.x)
		var r: float = entry["radius"]
		var is_blocking := dz > -0.4 and dz < r * 1.45 and dx < r * 1.05
		var target_alpha := 0.28 if is_blocking else 1.0
		var cur_alpha: float = entry["alpha"]
		if absf(cur_alpha - target_alpha) > 0.01:
			cur_alpha = lerpf(cur_alpha, target_alpha, clampf(delta * 9.0, 0.0, 1.0))
			entry["alpha"] = cur_alpha
			for mat in entry["mats"]:
				mat.albedo_color.a = cur_alpha
