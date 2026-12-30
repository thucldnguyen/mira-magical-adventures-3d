extends Node3D

const Layout := preload("res://scripts/world/valley_layout.gd")
const ROOT := "res://assets/quaternius/"
var rng := RandomNumberGenerator.new()
var batches := {}
var meshes := {}
var grass := ShaderMaterial.new()

func plant(world: Node3D, mask: Image) -> void:
	rng.seed = 87323
	grass.shader = preload("res://shaders/grass.gdshader")
	grass.set_shader_parameter("breeze",0.0 if GameState.reduced_motion else 1.0)
	GameState.settings_changed.connect(func():
		grass.set_shader_parameter("breeze",0.0 if GameState.reduced_motion else 1.0)
	)
	_ridges(world)
	_landmarks(world)
	# Scatter clusters, leaving the path, garden and water clear (budgeted for 60 FPS on Intel Mac & WebGL).
	for i in 1400:
		var p := Vector2(rng.randf_range(-63,63),rng.randf_range(-55,55))
		if absf(p.x-12)<4.1 or (absf(p.x)<8 and p.y<0 and p.y> -12):
			continue
		var coverage := mask.get_pixelv(Vector2i((p+Layout.HALF)*4)).r
		if coverage>0.53:
			continue
		var patch: String = ["Grass_Common_Short","Grass_Wide_Short","Grass_Wispy_Tall"][i%3]
		if p.y>26 and p.x<0 and i%2==0:
			patch = "Grass_Wheat"
		for j in rng.randi_range(2,3):
			var center := p + Vector2.from_angle(rng.randf()*TAU)*rng.randf()*0.8
			_put(patch,center,rng.randf_range(0.18,0.42))
		if i%3==0:
			_put(["Flower_1_Group","Clover_1","Flower_3_Group","Flower_4_Group","Fern_1"][i%5],p,0.16 if i%5==4 else rng.randf_range(0.24,0.49))
		if i%10==0 and coverage<0.05 and p.length()>10:
			_put("Bush_Common_Flowers",p,rng.randf_range(0.32,0.74))
	_outcrops()
	# Tile batches so a close camera doesn't draw the entire valley.
	for tile in batches:
		for key in batches[tile]:
			var transforms: Array = batches[tile][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _mesh(key)
			mm.instance_count = transforms.size()
			for index in transforms.size():
				mm.set_instance_transform(index,transforms[index])
			var chunk := MultiMeshInstance3D.new()
			chunk.multimesh = mm
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chunk.visibility_range_end = 42.0
			if key.begins_with("Grass"):
				chunk.material_override = grass
			add_child(chunk)
	batches.clear()
	meshes.clear()

func _mesh(key: String) -> Mesh:
	if not meshes.has(key):
		var scene := load(ROOT+key+".gltf") as PackedScene
		var node := scene.instantiate()
		var part = node if node is MeshInstance3D else node.find_children("*","MeshInstance3D",true,false)[0]
		meshes[key] = part.mesh
		node.free()
	return meshes[key]

func _put(key: String, p: Vector2, size: float) -> void:
	var tile := Vector2i((p/18.0).floor())
	if not batches.has(tile):
		batches[tile] = {}
	if not batches[tile].has(key):
		batches[tile][key] = []
	var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
	batches[tile][key].append(Transform3D(basis,Layout.ground(p)))

func _ridges(world: Node3D) -> void:
	for line in Layout.RIDGES:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var body := StaticBody3D.new()
		body.add_to_group("valley_ridges")
		body.position = Layout.ground((a+b)*0.5)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var span := (a-b).abs()
		box.size = Vector3(span.x+3.4,2.55,span.y+3.4)
		col.shape = box
		col.position.y = 1.275
		body.add_child(col)
		world.add_child(body)
		var count := ceili(a.distance_to(b)/2.55)
		for i in count+1:
			var p := a.lerp(b,float(i)/count)
			world._spawn_kaykit(ROOT+"Rock_Big_1.gltf",Layout.ground(p),rng.randf_range(0.62,0.81),rng.randf()*TAU)
			var side := a.direction_to(b).orthogonal()
			for sign_x in [-1,1]:
				_put("Bush_Long_1",p+side*sign_x*1.6,rng.randf_range(0.51,0.83))
			if i%3==0:
				world._spawn_kaykit(ROOT+"Pine_2.gltf",Layout.ground(p)+Vector3.UP*1.15,0.73,rng.randf()*TAU)

func _landmarks(world: Node3D) -> void:
	for rid in Layout.TRAILS:
		var trail: Array = Layout.TRAILS[rid]
		for i in range(1,trail.size()):
			var p: Vector2 = trail[i]
			if i < trail.size()-1 and p.length()>9:
				for j in 3:
					_put("RockPath_Round_Small_1",p+Vector2.from_angle(j*TAU/3)*0.68,0.65)
			if i==1:
				continue
			# Matching plants on the outward and return legs.
			var prev: Vector2 = trail[i-1]
			for j in range(2,int(p.distance_to(prev)),4):
				var side := prev.direction_to(p).orthogonal()
				var at := prev.move_toward(p,j)+side*(2.7 if j%8==2 else -2.7)
				if rid=="gray":
					world._spawn_prop_static("sunflower",Layout.ground(at),rng.randf_range(0.7,1.2))
				elif rid=="white":
					_put("Mushroom_RedCap",at,rng.randf_range(0.75,1.22))
				else:
					_put("Flower_4_Group",at,0.55)
		var den: Vector2 = trail.back()
		for i in 12:
			var at := den + Vector2.from_angle(i*PI/6)*6.6
			if absf(at.x-den.x)<2 or (at.y>den.y and absf(at.x-den.x)<4):
				continue
			world._spawn_tree(Layout.ground(at),"CherryBlossom_5" if rid=="golden" else ("Pine_4" if rid=="white" else "CommonTree_5"))
			_put("Rock_Medium_2",at+Vector2(1.4,0.6),0.68)
	for side in [-1,1]:
		for j in 10:
			var verge := Vector2(side*(2.25+j*0.53),-2.7+rng.randf_range(-0.35,0.25))
			_put("Flower_1_Group" if j%3==0 else "Grass_Wide_Short",verge,0.44)
			_put("Clover_1",verge+Vector2(0,0.25),0.26)
		for j in 11:
			var verge := Vector2(side*rng.randf_range(1.7,6.8),rng.randf_range(3.8,4.9))
			_put("Flower_3_Group" if j%4==0 else "Grass_Common_Short",verge,0.31)
	# Break up the outer meadows with KayKit copses and wooded hills (no shadows on distant hills).
	for p in [Vector2(-54,4),Vector2(-42,-5),Vector2(-14,-42),Vector2(0,-28),Vector2(23,-43),Vector2(55,-36),Vector2(28,39),Vector2(53,43),Vector2(-54,26),Vector2(-8,48)]:
		world._disable_shadows(world._spawn_kaykit("res://assets/kaykit/decoration/nature/hills_B_trees.gltf",Layout.ground(p),4.5,rng.randf()*TAU,true,2.5))
		for j in 2:
			world._spawn_tree(Layout.ground(p+Vector2.from_angle(j*3.14)*6),"CommonTree_3")

# Break up the feet of the existing mountain ranges. Keep the near bank low
# so the camera can see Mira without making the landscape transparent.
func _outcrops() -> void:
	for normal in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		var tangent: Vector2 = normal.orthogonal()
		var span := absf(tangent.dot(Layout.HALF))
		var offset := -span
		while offset < span:
			var base: Vector2 = normal * Layout.HALF + tangent * offset
			var near: bool = normal == Vector2.DOWN
			var depth := rng.randf_range(4.8, 6.1)
			var size := rng.randf_range(0.98, 1.35)
			if not near:
				_put("Rock_Big_1", base + normal * depth, size)
			_put("Rock_Big_1", base + normal * 2.0 + tangent * 1.4, rng.randf_range(0.24, 0.38) if near else 0.53)
			offset += rng.randf_range(3.3, 6.8)
