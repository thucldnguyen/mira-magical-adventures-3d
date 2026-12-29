extends MiraAnimator

# The studio's cast T-pose has identity local rotations and +Z forward.
# Leave model loading, the hammer socket, banking and effect state to MiraAnimator.
const LIBRARY: AnimationLibrary = preload("res://assets/motion/cartoon.res")
var _indices := PackedInt32Array()
var _pose: Array[Quaternion] = []
var _arm_tracks := PackedByteArray()
var _height := 0.0
var _phase := 0.0
var _moving := 0.0
var current_clip := ""

func _ready() -> void:
	super()
	if not skeleton:
		return
	var clip := LIBRARY.get_animation("idle")
	for i in range(clip.get_track_count()):
		var id := skeleton.find_bone(clip.track_get_path(i).get_subname(0))
		if id < 0:
			_indices.clear()
			return
		_indices.append(id)
		var q := skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
		_pose.append(q)
		var joint := skeleton.get_bone_name(id)
		_arm_tracks.append(int(joint.begins_with("clav") or joint.contains("arm") or joint.begins_with("wrist") or joint.begins_with("hand")))
	_height = skeleton.get_bone_rest(_indices[0]).origin.y

	# Use the embedded clips only as fallback when the skeleton is incompatible.
	if anim_player:
		anim_player.active = false

func _animate_skeleton(delta: float) -> void:
	var moving := move_speed_ratio > 0.08
	_moving = _moving + delta if moving and not is_flying else 0.0
	var next := "idle"
	if is_flying:
		next = "fly" if moving and not GameState.reduced_motion else "hover"
	elif is_taking_off or is_landing:
		next = "hover"
	elif moving:
		next = "walk" if _moving < 0.45 or move_speed_ratio < 0.72 else "run"
	elif _celebrate_timer > 0:
		next = "cheer"
	if next != current_clip:
		if not (current_clip == "walk" and next == "run"):
			_phase = 0.0
		current_clip = next
	var motion := LIBRARY.get_animation(next)
	_phase = fposmod(_phase + delta / motion.length, 1.0)
	var t := _phase * motion.length
	var blend := 1.0 - exp(-delta * 18.0)
	var hip := motion.position_track_interpolate(0,t)
	_height = lerpf(_height,hip.y,blend)
	hip.y = _height
	skeleton.set_bone_pose_position(_indices[0],hip)
	var action: Animation
	if _hammer_state == "charge":
		action = LIBRARY.get_animation("charge")
	elif _hammer_state == "swing":
		action = LIBRARY.get_animation("strike")
	var cast_blend := 1.0 - exp(-delta * 30.0)
	for i in range(1,_indices.size()):
		var track := motion
		# Only override arms during a cast so legs keep moving.
		if action and _arm_tracks[i]:
			track = action
		var q := track.rotation_track_interpolate(i,t)
		q = _pose[i].slerp(q, cast_blend if track == action else blend).normalized()
		_pose[i] = q
		skeleton.set_bone_pose_rotation(_indices[i],q)

func _process(delta: float) -> void:
	super(delta)
	if not _indices.is_empty():
		_animate_skeleton(delta)
		# The sampled hips already contain vertical travel and superhero pitch.
		model_root.position.y = 0.0
		if is_flying:
			model_root.rotation.x = 0.0
