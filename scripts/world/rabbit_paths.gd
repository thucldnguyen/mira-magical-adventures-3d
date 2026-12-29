extends RefCounted

# Bake just the playable floor and collision footprints. Reading visual meshes
# back from the GPU would include foliage, roofs and decorative hills.
static func bake(world: Node3D) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.25
	mesh.agent_max_climb = 0.25
	mesh.edge_max_error = 0.5
	var source := NavigationMeshSourceGeometryData3D.new()
	var half := preload("res://scripts/world/valley_layout.gd").HALF
	var a := Vector3(-half.x,0,-half.y)
	var b := Vector3(half.x,0,-half.y)
	var c := Vector3(half.x,0,half.y)
	var d := Vector3(-half.x,0,half.y)
	source.add_faces(PackedVector3Array([a,b,c,a,c,d]),Transform3D.IDENTITY)
	for col in world.find_children("*","CollisionShape3D",true,false):
		if col.disabled or not col.get_parent() is StaticBody3D or col.get_parent().name == "Ground":
			continue
		var shape: Shape3D = col.shape
		var outline := PackedVector3Array()
		if shape is CylinderShape3D:
			for i in 16:
				outline.append(Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.0)*shape.radius)
		elif shape is BoxShape3D:
			var r: Vector3 = shape.size * 0.5
			outline = PackedVector3Array([Vector3(-r.x,0,-r.z),Vector3(-r.x,0,r.z),Vector3(r.x,0,r.z),Vector3(r.x,0,-r.z)])
		else:
			continue
		var local: Transform3D = world.global_transform.affine_inverse() * col.global_transform
		source.add_projected_obstruction(local * outline, -1, 4, false)
	NavigationServer3D.bake_from_source_geometry_data(mesh,source)
	# Recast lifts this flat floor to the voxel surface. Keep waypoints at paw height.
	var vertices := mesh.vertices
	for i in vertices.size():
		vertices[i].y = 0.0
	mesh.vertices = vertices
	return mesh
