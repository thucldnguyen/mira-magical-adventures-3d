extends Node3D

var valley: RainbowValley
var wings: Array[Node3D] = []
var elapsed := 0.0
var sparkle := 0.0
var idle := 0.0
var destination := ""
var returning := false

func _ready() -> void:
	valley = get_parent()
	position = valley.mira.position + Vector3(1.2,1.4,0)
	for side in [-1, 1]:
		var pivot := Node3D.new()
		add_child(pivot)
		wings.append(pivot)
		for i in range(2):
			var x: float = side * (0.21 if i == 0 else 0.16)
			var y := 0.16 if i == 0 else -0.13
			var radius := 0.23 if i == 0 else 0.16
			_piece(pivot, Vector3(x,y,0), Vector3(radius,radius*1.2,0.055), Color("653490"))
			_piece(pivot, Vector3(x,y,0.035), Vector3(radius*0.82,radius,0.05), Color("ffad25") if i == 0 else Color("ff6187"))
			_piece(pivot, Vector3(x*1.3,y*1.25,0.08), Vector3.ONE*0.051,Color.WHITE)
	_piece(self,Vector3.ZERO,Vector3(0.065,0.22,0.075),Color("532d74"))
	rotation.x = -0.48

func _piece(parent: Node3D, pos: Vector3, size: Vector3, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 12
	shape.rings = 6
	shape.radius = 1
	shape.height = 2
	part.mesh = shape
	part.scale = size
	part.position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	part.material_override = mat
	parent.add_child(part)

func goal(pos: Vector3) -> Vector3:
	returning = not GameState.get_following_rabbits().is_empty()
	if returning:
		destination = "home"
		return valley.home_center
	var best := INF
	var point := pos
	var previous := destination
	destination = ""
	for rid in GameState.RABBIT_IDS:
		var state := GameState.get_rabbit_state(rid)
		if state not in [GameState.RabbitState.GUARDED, GameState.RabbitState.AVAILABLE]:
			continue
		var rabbit: Node3D = valley.rabbits[rid]
		var d := pos.distance_to(rabbit.position) - (2.0 if previous == rid else 0.0)
		if d < best:
			best = d
			point = rabbit.position
			destination = rid
	return point

func _process(delta: float) -> void:
	elapsed += delta
	var hero := valley.mira
	var pos := hero.position
	var old := destination
	var point := goal(pos)
	if old != destination and not old.is_empty():
		AudioManager.cancel_line("guide_" + old)
		AudioManager.cancel_line("discovery_" + old)
	visible = not destination.is_empty()
	if not visible:
		return
	var calm := GameState.reduced_motion
	if pos.y < 0.3 and ((pos.x < 15 and point.x > 15) or (pos.x > 9 and point.x < 9)):
		if absf(pos.z - 1.5) > 1.7 and (pos.x < 9 or pos.x > 15):
			point = Vector3(8 if point.x > 15 else 16, 0, 1.5)
		else:
			point = Vector3(16 if point.x > 15 else 8, 0, 1.5)
	var diff := Vector3(point.x-pos.x,0,point.z-pos.z)
	var lead := diff.limit_length(3.3)
	if diff.length() < 2:
		lead = Vector3(1.4,0,-0.4)
	var hover := Vector3(0,1.35 + (0.0 if calm else sin(elapsed*3.0)*0.18),0)
	position = position.lerp(pos+lead+hover, 1.0-exp(-delta*5))
	var flap := 0.15 if calm else sin(elapsed*12)*0.72
	wings[0].rotation.y = flap
	wings[1].rotation.y = -flap
	sparkle -= delta
	if sparkle <= 0 and not calm:
		sparkle = 0.25
		valley.vfx.spawn_flight_trail_dot(position - Vector3.UP*0.24)
	idle = idle + delta if hero.velocity.length() < 0.1 else 0.0
	if idle > 6.0 and AudioManager.current_line.is_empty():
		idle = 0
		if returning:
			AudioManager.queue_dialogue("mira_home",1,25)
		elif diff.length() > 6:
			AudioManager.queue_dialogue("guide_" + destination,1,24)
			AudioManager.queue_dialogue("discovery_" + destination,1,24)
