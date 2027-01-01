extends Node3D

var valley: RainbowValley
var wings: Array[Node3D] = []
var elapsed := 0.0
var sparkle := 0.0
var idle := 0.0
var destination := ""
var returning := false
const Layout := preload("res://scripts/world/valley_layout.gd")
var _refresh := 0.0
var _waypoint := Vector3.ZERO
var _route := ""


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
	# Let Mira choose freely when she approaches a different den.
	if best > 14.0:
		for index in GameState.rescue_route:
			var id: String = GameState.RABBIT_IDS[index]
			if GameState.get_rabbit_state(id) in [GameState.RabbitState.GUARDED, GameState.RabbitState.AVAILABLE]:
				destination = id
				return valley.rabbits[id].position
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
	var distance := pos.distance_to(point)
	if pos.y < 0.3:
		_refresh -= delta
		if _refresh <= 0 or old != destination:
			_refresh = 0.14
			_waypoint = _next_step(pos,point)
		point = _waypoint
	var diff := Vector3(point.x-pos.x,0,point.z-pos.z)
	var lead := diff.normalized()*minf(distance,3.3)
	# When the spell pops the bubble, leave the baby's face visible.
	if not returning and distance < 5.2 and GameState.get_rabbit_state(destination)==GameState.RabbitState.AVAILABLE:
		var rabbit: Node3D = valley.rabbits[destination]
		var side := 1.35 if destination=="golden" else -1.35
		lead = (rabbit.position-pos+Vector3.RIGHT*side).slide(Vector3.UP).limit_length(4.6)
	elif distance < 2:
		lead = Vector3(1.4,0,-0.4)
	var hover := Vector3(0,1.35 + (0.0 if calm else sin(elapsed*3.0)*0.18),0)
	position = position.lerp(pos+lead+hover, 1.0-exp(-delta*8))
	var flap := 0.15 if calm else sin(elapsed*12)*0.72
	wings[0].rotation.y = flap
	wings[1].rotation.y = -flap
	sparkle -= delta
	if sparkle <= 0 and not calm:
		sparkle = 0.25
		valley.vfx.spawn_glitter_dot(position - Vector3.UP*0.24)
	idle = idle + delta if hero.velocity.length() < 0.1 else 0.0
	if idle > 6.0 and AudioManager.current_line.is_empty():
		idle = 0
		if returning:
			AudioManager.queue_dialogue("mira_home",1,25)
		elif distance > 6:
			AudioManager.queue_dialogue("guide_" + destination,1,24)
			AudioManager.queue_dialogue("discovery_" + destination,1,24)

# Prefer a few metres of the painted trail. Off the trail, ask the same
# navigation map the rabbits use so the guide never leads into a ridge.
func _next_step(pos: Vector3, target: Vector3) -> Vector3:
	var here := Vector2(pos.x,pos.z)
	var aim := target
	var best := 5.0
	if returning:
		if _route.is_empty() or not GameState.get_following_rabbits().has(_route):
			_route = GameState.get_following_rabbits().back()
	else:
		_route = destination
	if Layout.TRAILS.has(_route) and (not returning or here.length()>4):
		var line: Array = Layout.TRAILS[_route]
		for i in range(1,line.size()):
			var a: Vector2 = line[i-1]
			var b: Vector2 = line[i]
			var near := Geometry2D.get_closest_point_to_segment(here,a,b)
			if near.distance_to(here) >= best:
				continue
			best = near.distance_to(here)
			var end := a if returning else b
			var next := i-2 if returning else i+1
			if near.distance_to(end)<1.85 and next>=0 and next<line.size():
				end = line[next]
			aim = Layout.ground(near.move_toward(end,4.2))
	# Recast can return tiny intermediate edges even on a clear straight.
	if best < 2.35:
		return aim
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map)>0:
		var path := NavigationServer3D.map_get_path(map,pos,aim,true)
		for step in path:
			if step.distance_to(pos)>0.72:
				return step
	return aim
