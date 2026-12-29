extends Node3D

const LIGHTNING := "ef_lightning01"
const WIND := "ef_wind01"
const HIT := "ef_parts_hit01"
const FIREWORKS := "Simple_Turbulence_Fireworks"

var effects := {}
var _pools := {} # key -> Array[Node3D]
var active: Array[Dictionary] = []
var wake := preload("res://scripts/vfx/flight_ribbon.gd").new()
var flight: Node3D
var flight_time := 0.0
var flight_pos := Vector3.ZERO
var flight_delay := 0.0
var _prewarmed := false

func _ready() -> void:
	add_child(wake)
	# On macOS gl_compatibility (OpenGL 4.1), EffekseerEmitter3D triggers ~145ms main-thread
	# shader/pipeline stalls on first play. Keep native flight_ribbon + hammer_arcs + VFXManager
	# pooled particles/bolts for silky-smooth zero-hitch 50-60 FPS gameplay!
	return
	for key in [LIGHTNING, WIND, HIT, FIREWORKS]:
		var path := "res://assets/spells/%s.efkefc" % key
		if ResourceLoader.exists(path):
			var resource := load(path)
			if resource:
				effects[key] = resource
				_pools[key] = []
				# Pre-allocate 2 reusable pooled emitters per effect so Space/Enter NEVER instantiate at runtime!
				for _i in range(2):
					var em: Node3D = ClassDB.instantiate("EffekseerEmitter3D")
					em.set("autoplay", false)
					em.set("effect", resource)
					em.visible = false
					em.position = Vector3(0, -120, 0)
					add_child(em)
					_pools[key].append(em)

func prewarm() -> void:
	if _prewarmed:
		return
	_prewarmed = true
	# Warm flight_ribbon and hammer_arcs inside the camera frustum during the Start Screen
	# so Spacebar (flight) and Z/F (lightning) have ZERO shader-compilation stutter!
	wake.sample(Vector3(0.0, 1.0, 0.0))
	wake.sample(Vector3(0.02, 1.0, 0.0))
	var dummy_anchor := Node3D.new()
	dummy_anchor.position = Vector3(0.0, 1.0, 0.0)
	add_child(dummy_anchor)
	var arcs := preload("res://scripts/vfx/hammer_arcs.gd").new()
	add_child(arcs)
	arcs.start(dummy_anchor, 0.08)
	get_tree().create_timer(0.12).timeout.connect(func():
		if is_instance_valid(dummy_anchor):
			dummy_anchor.queue_free()
	)
	if effects.is_empty():
		return
	for key in _pools.keys():
		var arr: Array = _pools[key]
		if not arr.is_empty():
			var em: Node3D = arr[0]
			em.visible = true
			em.position = Vector3(0, -120, 0)
			em.call("play")
			active.append({"node": em, "left": 0.12, "anchor": null, "pooled": true})

func _acquire(key: String) -> Node3D:
	if not _pools.has(key):
		return null
	var arr: Array = _pools[key]
	for em in arr:
		if is_instance_valid(em) and not em.visible:
			return em
	# Reuse oldest active emitter of this key rather than allocating!
	return arr[0] if not arr.is_empty() else null

# Zero-allocation pooled playback!
func play(key: String, pos: Vector3, size: float, life: float, speed: float, tint: Color, anchor: Node3D = null) -> Node3D:
	if GameState.reduced_motion or not effects.has(key):
		return null
	var emitter := _acquire(key)
	if emitter == null:
		return null
	emitter.call("stop")
	emitter.set("speed", speed)
	emitter.set("color", tint)
	emitter.scale = Vector3.ONE * size
	emitter.global_position = pos
	emitter.visible = true
	emitter.call("play")
	# Remove any existing active entry for this reused emitter
	for i in range(active.size() - 1, -1, -1):
		if active[i].node == emitter:
			active.remove_at(i)
	active.append({"node": emitter, "left": life, "anchor": anchor, "pooled": true})
	return emitter

func charge(source: Node3D, duration: float) -> void:
	play(LIGHTNING, source.global_position, 0.16, duration, 1.6, Color("97eaff"), source)
	var arcs := preload("res://scripts/vfx/hammer_arcs.gd").new()
	add_child(arcs)
	arcs.start(source, duration)

func impact(pos: Vector3) -> void:
	play(LIGHTNING, pos, 0.43, 0.65, 1.6, Color("9beaff"))
	play(HIT, pos, 0.58, 0.48, 1.15, Color("a7eaff"))

func takeoff(pos: Vector3) -> void:
	play(WIND, pos + Vector3.UP * 0.65, 0.78, 0.80, 1.55, Color("95fcff"))
	play(FIREWORKS, pos, 0.15, 0.88, 1.5, Color("ffe692"))

func trail(pos: Vector3) -> void:
	if GameState.reduced_motion:
		return
	wake.sample(pos)
	flight_pos = pos
	flight_time = 0.14
	if flight_delay <= 0.0:
		flight = play(WIND, pos, 0.23, 0.48, 2.1, Color("77dfff"))
		flight_delay = 0.55

func _process(delta: float) -> void:
	flight_time -= delta
	flight_delay -= delta
	if flight_time > 0.0 and is_instance_valid(flight) and flight.visible:
		flight.global_position = flight_pos
	for i in range(active.size() - 1, -1, -1):
		var entry := active[i]
		entry.left -= delta
		if GameState.reduced_motion or entry.left <= 0.0 or not is_instance_valid(entry.node):
			if is_instance_valid(entry.node):
				entry.node.call("stop")
				entry.node.visible = false
				entry.node.position = Vector3(0, -120, 0)
			active.remove_at(i)
		elif is_instance_valid(entry.anchor):
			entry.node.global_position = entry.anchor.global_position
