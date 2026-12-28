class_name OcclusionFader
extends Node

var camera: Camera3D
var target: Node3D
var _occluders: Array[Dictionary] = []

func register_occluder(root_node: Node3D, radius: float = 2.6, height: float = 3.5) -> void:
	var parts := []
	for mesh in root_node.find_children("*", "MeshInstance3D", true, false):
		parts.append([mesh, mesh.name.to_lower().contains("trunk")])
	_occluders.append({"node":root_node, "state":0, "parts":parts, "radius":radius, "height":height})

func _process(_delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(target):
		return
	# Test the line of sight at each obstacle, including the lower reunion camera.
	var eye := camera.global_position
	var aim := target.global_position + Vector3.UP
	for entry in _occluders:
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var p := node.global_position
		var t := (p.z - aim.z) / maxf(0.01, eye.z - aim.z)
		var ray := aim.lerp(eye, clampf(t, 0, 1))
		var blocked: bool = t > -0.08 and t < 1.25 and absf(p.x - ray.x) < entry.radius and ray.y < entry.height + 1.6
		# Avoid writing hundreds of unchanged mesh visibility flags per frame.
		var state := (2 if ray.y > 2.5 else 1) if blocked else 0
		if entry.state == state:
			continue
		entry.state = state
		for part in entry.parts:
			part[0].visible = state == 0 or (state == 2 and part[1])
