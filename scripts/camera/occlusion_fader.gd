class_name OcclusionFader
extends Node

var camera: Camera3D
var target: Node3D
var _occluders: Array[Dictionary] = []
var _ghosts := {}

func register_occluder(root_node: Node3D, radius: float = 2.6, height: float = 3.5) -> void:
	var parts := []
	for mesh in root_node.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or mesh.material_override:
			continue
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i) as StandardMaterial3D
			# Cutout foliage keeps its own shader. Never hide a whole tree or rock.
			if not original or original.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			if not _ghosts.has(original):
				var translucent := original.duplicate() as StandardMaterial3D
				translucent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				translucent.albedo_color.a = 0.36
				if original.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					translucent.cull_mode = BaseMaterial3D.CULL_BACK
				_ghosts[original] = translucent
			parts.append([mesh,i,mesh.get_surface_override_material(i),_ghosts[original]])
	_occluders.append({"node":root_node,"blocked":false,"parts":parts,"radius":radius,"height":height})

func _process(_delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(target):
		return
	var eye := camera.global_position
	var aim := target.global_position + Vector3.UP
	for entry in _occluders:
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var p := node.global_position
		var t := (p.z - aim.z) / maxf(0.01, eye.z - aim.z)
		var ray := aim.lerp(eye, clampf(t,0,1))
		var margin := 0.22 if entry.blocked else 0.0
		var blocked: bool = t > -0.025 and t < 1.0 and absf(p.x-ray.x) < entry.radius+margin and ray.y < entry.height+0.9+margin
		if entry.blocked == blocked:
			continue
		entry.blocked = blocked
		for part in entry.parts:
			part[0].set_surface_override_material(part[1],part[3] if blocked else part[2])
