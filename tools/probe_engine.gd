extends SceneTree

func _init() -> void:
	print("=== ENGINE PROBE ===")
	print("Godot version: ", Engine.get_version_info().string)
	print("Rendering method: ", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	print("Physics 3D engine: ", ProjectSettings.get_setting("physics/3d/physics_engine"))
	print("RenderingDevice available: ", RenderingServer.get_rendering_device() != null)
	print("EffekseerEmitter3D class exists: ", ClassDB.class_exists("EffekseerEmitter3D"))
	print("EffekseerEffect class exists: ", ClassDB.class_exists("EffekseerEffect"))
	quit(0)
