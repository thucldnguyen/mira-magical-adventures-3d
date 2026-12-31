extends CanvasLayer

# One instance per activity. All animation and delayed effects die with this scene.
const Selector = preload("res://scripts/ui/activity_selector.gd")
const Confetti = preload("res://scripts/ui/celebration.gd")
var showpiece := Confetti.new()
var selector
var activity

func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(showpiece)
	activity = get_parent()
	activity.ready.connect(_bind, CONNECT_ONE_SHOT)

func _bind() -> void:
	if activity.has_signal("joy"):
		activity.joy.connect(celebrate)
	if activity.has_method("select_rule") or activity.has_method("select_variant"):
		selector = Selector.new()
		add_child(selector)
		selector.setup(activity,activity.has_method("select_rule"))
	# The five fixed cameras have no perspective falloff. One shadow map
	# covers the whole board without rendering it in overlapping cascades.
	for light in activity.get_children():
		if light is DirectionalLight3D:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# Web and desktop Compatibility use the same lighting path. Preserve the
	# native Mobile renderer's art direction and tame only the brighter path.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		for child in activity.get_children():
			if child is DirectionalLight3D:
				child.light_energy = clampf(child.light_energy * 0.61,0.41,0.51)
				child.shadow_opacity = minf(0.40,child.shadow_opacity)
			elif child is WorldEnvironment and child.environment:
				child.environment.ambient_light_energy = minf(child.environment.ambient_light_energy,0.32)

func celebrate(pos: Vector3, finale: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		# Garden milestones already launch a full 3D show.
		var local_festival: bool = finale and activity.has_method("has_local_finale") and activity.has_local_finale()
		showpiece.start(cam.unproject_position(pos),finale and not local_festival)

func clear() -> void:
	showpiece.clear()
