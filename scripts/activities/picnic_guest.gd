extends Node3D

# Imported animal clips only. Never pose the animal or keyframe its bones.
var player: AnimationPlayer
var clips := {}
var plate: Node3D
var reward: String
var idle: String
var _serial := 0

func setup(model: String, size: float, yaw: float, response: String) -> void:
	var animal := (load("res://assets/%s.glb" % model) as PackedScene).instantiate() as Node3D
	add_child(animal)
	animal.scale = Vector3.ONE * size
	animal.rotation.y = yaw
	player = animal.find_children("*","AnimationPlayer",true,false)[0]
	for clip in player.get_animation_list():
		clips[clip.get_slice("|",clip.count("|"))] = clip
	idle = clips.get("Idle", clips.get("Idle_A",""))
	assert(not idle.is_empty() and clips.has(response))
	reward = response
	plate = preload("res://assets/models/picnic_plate.glb").instantiate()
	add_child(plate)
	plate.position = Vector3(0,0.01,1.42)
	player.animation_finished.connect(_repeat_idle)
	player.play(idle)

func _repeat_idle(clip: StringName) -> void:
	if clip == idle:
		player.play(idle)

func plate_position() -> Vector3:
	return plate.global_position + Vector3.UP * 0.075

func respond(accepted: bool) -> void:
	var clip := reward if accepted else "No"
	if not clips.has(clip):
		return
	player.play(clips[clip],0.12)
	# Some vendor actions loop. Return after one authored cycle.
	var cycle := player.get_animation(clips[clip]).length
	var serial := _serial + 1
	_serial = serial
	await get_tree().create_timer(cycle).timeout
	if _serial == serial:
		player.play(idle,0.12)

func reset_guest() -> void:
	_serial += 1
	player.play(idle)

# Map the existing Monkey No clip's single head-yaw track to the rabbit.
# Keep the supplied timing, interpolation and rotations intact and scene-local.
func share_refusal(source: Node) -> void:
	var supplied: Animation = source.player.get_animation(source.clips["No"])
	var anim := Animation.new()
	anim.length = supplied.length
	for track in supplied.get_track_count():
		if supplied.track_get_type(track) == Animation.TYPE_ROTATION_3D and str(supplied.track_get_path(track)).ends_with("/HeadPivot"):
			supplied.copy_track(track, anim)
			break
	if anim.get_track_count() != 1:
		push_error("Missing supplied head refusal clip")
		return
	anim.track_set_path(0, NodePath("Person/Skeleton3D:head"))
	var lib := AnimationLibrary.new()
	lib.add_animation("No", anim)
	player.add_animation_library("picnic", lib)
	clips["No"] = "picnic/No"
