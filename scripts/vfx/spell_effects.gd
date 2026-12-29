extends Node3D

const LIGHTNING := "ef_lightning01"
const WIND := "ef_wind01"
const HIT := "ef_parts_hit01"
const FIREWORKS := "Simple_Turbulence_Fireworks"
var effects := {}
var active: Array[Dictionary] = []
var wake := preload("res://scripts/vfx/flight_ribbon.gd").new()
var flight: Node3D
var flight_time := 0.0
var flight_pos := Vector3.ZERO
var flight_delay := 0.0

func _ready() -> void:
	add_child(wake)
	if DisplayServer.get_name() == "headless" or not ClassDB.class_exists("EffekseerEmitter3D"):
		return
	for key in [LIGHTNING,WIND,HIT,FIREWORKS]:
		var path := "res://assets/spells/%s.efkefc" % key
		if ResourceLoader.exists(path):
			var resource := load(path)
			if resource:
				effects[key] = resource

# One bounded lifetime per emitter, even for looping sample assets.
func play(key: String, pos: Vector3, size: float, life: float, speed: float, tint: Color, anchor: Node3D = null) -> Node3D:
	if GameState.reduced_motion or not effects.has(key):
		return null
	var emitter: Node3D = ClassDB.instantiate("EffekseerEmitter3D")
	emitter.set("autoplay",false)
	emitter.set("effect",effects[key])
	emitter.set("speed",speed)
	emitter.set("color",tint)
	emitter.scale = Vector3.ONE * size
	add_child(emitter)
	emitter.global_position = pos
	emitter.call("play")
	active.append({"node":emitter,"left":life,"anchor":anchor})
	return emitter

func charge(source: Node3D, duration: float) -> void:
	play(LIGHTNING,source.global_position,0.16,duration,1.6,Color("97eaff"),source)
	var arcs := preload("res://scripts/vfx/hammer_arcs.gd").new()
	add_child(arcs)
	arcs.start(source,duration)

func impact(pos: Vector3) -> void:
	play(LIGHTNING,pos,0.43,0.72,1.6,Color("9beaff"))
	play(HIT,pos,0.58,0.52,1.15,Color("a7eaff"))

func takeoff(pos: Vector3) -> void:
	play(WIND,pos+Vector3.UP*0.65,0.78,0.85,1.55,Color("95fcff"))
	play(FIREWORKS,pos,0.15,0.94,1.5,Color("ffe692"))

func trail(pos: Vector3) -> void:
	if GameState.reduced_motion:
		return
	wake.sample(pos)
	flight_pos = pos
	flight_time = 0.14
	if flight_delay <= 0:
		flight = play(WIND,pos,0.23,0.52,2.1,Color("77dfff"))
		flight_delay = 0.5

func _process(delta: float) -> void:
	flight_time -= delta
	flight_delay -= delta
	if flight_time > 0 and is_instance_valid(flight):
		flight.global_position = flight_pos
	for i in range(active.size()-1,-1,-1):
		var entry := active[i]
		entry.left -= delta
		if GameState.reduced_motion or entry.left <= 0 or not is_instance_valid(entry.node):
			if is_instance_valid(entry.node):
				entry.node.queue_free()
			active.remove_at(i)
		elif is_instance_valid(entry.anchor):
			entry.node.global_position = entry.anchor.global_position
