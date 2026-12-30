"""Run from repo root. Builds only an ignored Godot test scene. Never writes saves."""
from pathlib import Path
out=Path('build/m23')
out.mkdir(parents=True,exist_ok=True)
s=Path('tests/test_playground_slice.gd').read_text().replace('build/slice_', 'build/m23/')
def before(anchor, code):
    global s
    assert s.count(anchor)==1,anchor
    s=s.replace(anchor,code+'\n'+anchor)
before('	await _shot("02_picnic_start")','''	await _shot("02_original")
	_fit_models(picnic)
	await _wait_frames(3)''')
before('	# 2. Verify screen-aligned','''	var carrot := _read_prop("carrot",1.95)
	picnic.add_child(carrot)
	carrot.position = Vector3(-0.62,0.18,1.38)
	carrot.rotation_degrees.z = -66
	await _shot("02_carrot_preview")
	carrot.queue_free()''')
before('	var reqs_before_refusal','	await _shot("03_banana_carry")')
before('	_check(picnic2 != null,','	_fit_models(picnic2)')
before('	_check(picnic3 != null','''	_fit_models(picnic3)
	await _shot("07_restored")''')
before('	_check(picnic2.carried_food', '	await _shot("04_apple_carry")')
before('	# Mid-spray Esc','''	await _wait_frames(22)
	await _shot("06_reward")''')
before('	_check(GameState.get_rabbit_state("white")','''	picnic3.hud_layer.hide()
	var cam3 := picnic3.camera
	cam3.global_position = Vector3(2.9,1.7,2.2)
	cam3.look_at(picnic3.elephant.global_position+Vector3(0,1,0))
	await _shot("08_elephant")
	cam3.global_position = Vector3(0,1.25,6.5)
	cam3.look_at(picnic3.mira.global_position+Vector3(0,0.9,0))
	picnic3.mira.set_physics_process(false)
	picnic3.mira.animator.rotation.y += PI
	await _shot("09_mira")''')
s+='''
func _read_prop(id: String, factor: float) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var path := ProjectSettings.globalize_path("res://docs/handoff/M23/models/"+id+".glb")
	var err := doc.append_from_file(path, state)
	_check(err == OK, "Load prop "+id)
	var model := doc.generate_scene(state) as Node3D
	model.scale = Vector3.ONE * factor
	return model

var active: PicnicActivity
func _fit_models(p: PicnicActivity) -> void:
	active = p
	p._basket_node.hide()
	var basket := _read_prop("basket",0.36)
	p.add_child(basket)
	basket.position = p.BASKET_POS
	basket.rotation_degrees.y = -14
	process_priority = 120
	for id in ["apple","banana"]:
		var f: PicnicFood = p.foods[id]
		f._visual.queue_free()
		f._visual = Node3D.new()
		f.add_child(f._visual)
		var prop := _read_prop(id, 4.05 if id=="apple" else 2.12)
		f._visual.add_child(prop)
		if id=="banana":
			prop.rotation_degrees.y = 90
		else:
			for mesh in prop.find_children("*","MeshInstance3D",true,false):
				var mat := (mesh as MeshInstance3D).get_active_material(0).duplicate() as StandardMaterial3D
				mat.albedo_color = Color(0.97,0.37,0.56)
				mesh.material_override = mat
		if f.state == PicnicFood.State.DELIVERED:
			f.place_delivered_instant(p.elephant.get_plate_world_pos())
	p.elephant.plate_node.hide()
	var plate := _read_prop("plate",1.55)
	p.elephant.add_child(plate)
	plate.position = p.elephant.plate_node.position

func _process(_delta:float) -> void:
	if not is_instance_valid(active) or not active.is_inside_tree():
		return
	for id in ["banana","apple"]:
		var f: PicnicFood = active.foods[id]
		f._visual.global_rotation = Vector3.ZERO
		if f.state == PicnicFood.State.CARRIED:
			f._visual.position = Vector3(-0.18,-0.18,0.0) if id=="apple" else Vector3(-0.19,0.0,0.0)
		else:
			f._visual.position.x = 0.0
'''
(out/'preview.gd').write_text(s)
(out/'preview.tscn').write_text(Path('tests/PlaygroundSlice.tscn').read_text().replace('tests/test_playground_slice.gd','build/m23/preview.gd'))
