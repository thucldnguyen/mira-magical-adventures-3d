extends Node3D

func _ready():
	SaveManager.save_enabled = false
	var stage = Node3D.new()
	add_child(stage)
	var lighting = WorldEnvironment.new()
	lighting.environment = Environment.new()
	lighting.environment.background_mode = Environment.BG_COLOR
	lighting.environment.background_color = Color("b9deed")
	lighting.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.environment.ambient_light_color = Color("fff3ef")
	lighting.environment.ambient_light_energy = 0.68
	add_child(lighting)
	var sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-32,-31,0)
	sun.light_energy=0.91
	var camera=Camera3D.new()
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.3
	camera.position=Vector3(0,0.91,6)
	camera.current=true
	var hero=MiraAnimator.new()
	stage.add_child(hero)
	hero.position.x=-0.85
	var rear=MiraAnimator.new()
	stage.add_child(rear)
	rear.position.x=0.93
	rear.rotation.y=PI*0.84
	await shot("10_costume")
	stage.hide()
	for i in 3:
		var bunny=load("res://assets/models/rabbit_%s.glb"%["white","golden","gray"][i]).instantiate()
		add_child(bunny)
		bunny.position.x=(i-1)*1.28
		bunny.scale=Vector3.ONE*0.82
	camera.position.y=1.12
	camera.size=2.74
	await shot("11_rabbits")
	get_tree().quit()

func shot(id):
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/m23/"+id+".png")
