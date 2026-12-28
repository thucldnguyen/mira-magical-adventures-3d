extends SceneTree

# Run after bake_motion.mjs. Store poses as a native offline Godot resource.
func _init() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://motion.json"))
	var library := AnimationLibrary.new()
	for name in data.clips:
		var clip = data.clips[name]
		var motion := Animation.new()
		motion.length = clip.length
		motion.loop_mode = Animation.LOOP_LINEAR
		var hip := motion.add_track(Animation.TYPE_POSITION_3D)
		motion.track_set_path(hip, ^".:hips")
		for joint in data.names:
			var index := motion.add_track(Animation.TYPE_ROTATION_3D)
			motion.track_set_path(index, NodePath(".:" + joint))
		for i in range(clip.frames.size()):
			var frame = clip.frames[i]
			var t: float = motion.length*i/(clip.frames.size()-1.0)
			motion.position_track_insert_key(hip,t,Vector3(0,frame[0],0))
			for j in range(data.names.size()):
				var off := j*4+1
				var q := Quaternion(frame[off],frame[off+1],frame[off+2],frame[off+3]).normalized()
				motion.rotation_track_insert_key(j+1,t,q)
		library.add_animation(name,motion)
	quit(ResourceSaver.save(library,"res://assets/motion/cartoon.res",ResourceSaver.FLAG_COMPRESS))
