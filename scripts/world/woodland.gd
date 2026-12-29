extends Node

const ROOT := "res://assets/quaternius/"
const SIZES := {"CommonTree_3":0.58,"CommonTree_5":0.73,"Pine_4":0.58,"CherryBlossom_5":0.39}
var foliage := {}
var player: Node3D

func _ready() -> void:
	player = get_parent().mira
	GameState.settings_changed.connect(_settings)

func _settings() -> void:
	for mat in foliage.values():
		mat.set_shader_parameter("breeze",0.0 if GameState.reduced_motion else 1.0)

func tree(kind: String, size: float, yaw: float) -> Node3D:
	var root := (load(ROOT+kind+".gltf") as PackedScene).instantiate() as Node3D
	var mesh: MeshInstance3D = root.find_children("*","MeshInstance3D",true,false)[0]
	if not foliage.has(kind):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/canopy.gdshader")
		mat.set_shader_parameter("leaves",mesh.get_active_material(1).albedo_texture)
		foliage[kind] = mat
		_settings()
	mesh.set_surface_override_material(1,foliage[kind])
	root.scale = Vector3.ONE * SIZES[kind] * size
	root.rotation.y = yaw
	return root

func _process(_delta: float) -> void:
	for mat in foliage.values():
		mat.set_shader_parameter("hero",player.global_position+Vector3.UP)
