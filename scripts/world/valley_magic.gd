extends Node3D

const FLOWER = preload("res://assets/models/magic_flower_open.glb")
const APPLE = preload("res://assets/models/apple.glb")
var valley: RainbowValley
var hero: MiraController
var stars: Array[Node3D] = []
var birds: Array[Node3D] = []
var age := 0.0
var boost := 0.0
var petals := 0.0

func _ready() -> void:
	valley = get_parent()
	hero = valley.mira
	hero.hammer.lightning_fired.connect(_strike)
	for point in [Vector3(5,3.5,1.5),Vector3(12,3.5,1.5),Vector3(19,3.5,1.5),Vector3(-10,3.5,-3),Vector3(-19,3.5,-7),Vector3(-6,3.5,12),Vector3(-10,3.5,18)]:
		var star := Node3D.new()
		add_child(star)
		star.position = point
		for i in range(5):
			var spoke := _oval(star,Vector3.ZERO,Vector3(0.15,0.32,0.1),Color("ffc136"))
			spoke.rotation.z = i*TAU/5
			spoke.position = spoke.basis.y.normalized()*0.21
		_oval(star,Vector3(0,0,0.08),Vector3.ONE*0.15,Color("fff5a0"))
		stars.append(star)
	for i in range(2):
		var bird := Node3D.new()
		add_child(bird)
		_oval(bird,Vector3.ZERO,Vector3(0.16,0.15,0.28),Color("3790ba"))
		_oval(bird,Vector3(0,0,0.26),Vector3(0.08,0.05,0.1),Color.ORANGE)
		for side in [-1,1]:
			_oval(bird,Vector3(side*0.24,0,0),Vector3(0.24,0.045,0.14),Color("77d4e7"))
		birds.append(bird)

func _oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1
	mesh.height = 2
	mesh.radial_segments = 10
	mesh.rings = 5
	part.mesh = mesh
	part.position = at
	part.scale = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	part.material_override = mat
	parent.add_child(part)
	return part

func _process(delta: float) -> void:
	age += delta
	var flying := hero.flight_state == MiraController.FlightState.FLYING
	for star in stars:
		if not star.visible:
			continue
		star.position.y = 3.5 if GameState.reduced_motion else 3.5 + sin(age*2+star.position.x)*0.15
		if flying and star.position.distance_to(hero.position) < 1.65:
			star.hide()
			GameState.register_reaction("sky_star")
			AudioManager.play_sfx("stone_chime",0.7)
			valley.vfx.spawn_burst(star.position,[Color.GOLD,Color.PINK],14,2,0.65,0.07,2)
			create_tween().tween_callback(star.show).set_delay(18)
	for i in range(birds.size()):
		var bird := birds[i]
		bird.visible = flying and not GameState.reduced_motion
		if bird.visible:
			bird.position = hero.position + Vector3((i*2-1)*1.6,0.7+sin(age*3+i)*0.2,1)
			bird.rotation.y = hero.rotation.y
			bird.get_child(2).rotation.z = sin(age*13)*0.6
			bird.get_child(3).rotation.z = -sin(age*13)*0.6
	if boost > 0:
		boost -= delta
		if not GameState.reduced_motion:
			valley.windmill_blades.rotation.z -= delta*boost
		petals -= delta
		if petals <= 0:
			petals = 0.4
			valley.vfx.spawn_burst(valley.windmill_blades.position,[Color.GOLD,Color.PINK],7,3,1,0.1,1)

func _strike(target: Node3D, point: Vector3) -> void:
	if target is Troublemaker and target.creature_id == "grumpy_cloud":
		_rain(point)
	if hero.position.distance_to(valley.windmill_blades.position) < 8:
		boost = 3.0
		GameState.register_reaction("windmill_petals")
	if hero._is_over_water(point) or hero._is_over_water(hero.position):
		var pool := Vector3(12,0.1,point.z)
		if absf(pool.z-1.5) < 3:
			pool.z = 5
		var fish := _oval(self,pool,Vector3(0.3,0.14,0.12),Color("ff7139"))
		_oval(fish,Vector3(-1,0,0),Vector3(0.4,1.4,0.6),Color.GOLD)
		var hop := create_tween()
		hop.tween_property(fish,"position",pool+Vector3(0.5,0.95,0),0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(fish,"position",pool+Vector3.RIGHT,0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		hop.tween_callback(fish.queue_free)
		valley.vfx.spawn_ring(pool,Color.AQUA)
		GameState.register_reaction("fish_jump")
		return
	for tree in get_tree().get_nodes_in_group("apple_trees"):
		if tree.position.distance_to(hero.position) < 5 or tree.position.distance_to(point) < 3:
			var apple := APPLE.instantiate() as Node3D
			add_child(apple)
			apple.position = tree.position + Vector3(0.8,2.7,0.4)
			var drop := create_tween()
			drop.tween_property(apple,"position:y",0.15,0.85).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			drop.tween_property(apple,"scale",Vector3.ONE*0.01,0.4).set_delay(4)
			drop.tween_callback(apple.queue_free)
			GameState.register_reaction("apple_rain")
			break
	if not is_instance_valid(target):
		for i in range(6):
			var flower := FLOWER.instantiate() as Node3D
			add_child(flower)
			flower.position = Vector3(point.x,0,point.z)+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)*1.25
			flower.scale = Vector3.ONE*0.01
			var bloom := create_tween()
			bloom.tween_property(flower,"scale",Vector3.ONE*0.65,0.4).set_delay(0.06*i)
			bloom.tween_property(flower,"scale",Vector3.ONE*0.01,0.5).set_delay(5)
			bloom.tween_callback(flower.queue_free)
		GameState.register_reaction("flower_garden")

func _rain(point: Vector3) -> void:
	GameState.register_reaction("rainbow_rain")
	for i in range(6 if GameState.reduced_motion else 24):
		var at := point + Vector3(randf_range(-2,2),2.0,randf_range(-1,1))
		var drop := _oval(self,at,Vector3(0.055,0.13,0.055),Color.from_hsv(i/24.0,0.68,1))
		var fall := create_tween()
		fall.tween_property(drop,"position:y",0.1,0.85).set_delay(i*0.05)
		fall.tween_callback(drop.queue_free)
