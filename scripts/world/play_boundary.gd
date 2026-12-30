extends Node3D

# Reuse one fence kit. Instance each part across the perimeter in one draw batch.
const FENCE := preload("res://assets/models/fence.glb")
const ARROW := preload("res://assets/ui/arrow_up.svg")
var hero: Node3D
var direction := Vector2.ZERO
var _arrow: Control
var _cooldown := 0.0

func setup(actor: Node3D, lo: Vector2, hi: Vector2, picnic: bool) -> void:
	hero = actor
	var a := lo - Vector2(0.48,0.6)
	var b := hi + Vector2(0.48,0.6)
	var frames: Array[Transform3D] = []
	for z in [a.y,b.y]:
		_row(frames, Vector3(a.x,0,z),Vector3(b.x,0,z),picnic)
	for x in [a.x,b.x]:
		_row(frames, Vector3(x,0,a.y),Vector3(x,0,b.y),picnic)
	var kit := FENCE.instantiate()
	for piece in kit.find_children("*","MeshInstance3D",true,false):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = piece.mesh
		batch.instance_count = frames.size()
		for i in frames.size():
			batch.set_instance_transform(i, frames[i] * piece.transform)
		var row := MultiMeshInstance3D.new()
		row.multimesh = batch
		row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(row)
	kit.free()
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_arrow = Control.new()
	_arrow.size = Vector2(74,74)
	_arrow.pivot_offset = _arrow.size/2
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.hide()
	layer.add_child(_arrow)
	_arrow.draw.connect(_backdrop)

func _row(frames: Array[Transform3D], start: Vector3, finish: Vector3, picnic: bool) -> void:
	var length := start.distance_to(finish)
	var count := ceili(length/2.3)
	var yaw := 0.0 if start.z == finish.z else PI/2
	var basis_row := Basis(Vector3.UP,yaw).scaled_local(Vector3(length/(count*2),0.32 if picnic else 0.57,0.74))
	for i in count:
		frames.append(Transform3D(basis_row,start.lerp(finish,(i+0.5)/count)))

func _backdrop() -> void:
	_arrow.draw_circle(_arrow.pivot_offset,35,Color("ffcf4f"))
	_arrow.draw_circle(_arrow.pivot_offset,30,Color("146961"))
	_arrow.draw_texture_rect(ARROW,Rect2(0,0,74,74),false)

func contact(pos: Vector3, lo: Vector2, hi: Vector2, intent: Vector2) -> void:
	var inward := Vector2.ZERO
	if pos.x <= lo.x+0.01 and intent.x < 0: inward.x = 1
	if pos.x >= hi.x-0.01 and intent.x > 0: inward.x = -1
	if pos.z <= lo.y+0.01 and intent.y < 0: inward.y = 1
	if pos.z >= hi.y-0.01 and intent.y > 0: inward.y = -1
	if inward == Vector2.ZERO:
		if intent.dot(direction) > 0 or _cooldown <= 0:
			direction = Vector2.ZERO
			_arrow.hide()
		return
	if direction == Vector2.ZERO and _cooldown <= 0:
		AudioManager.play_sfx("land_soft",0.52,1.16)
	direction = inward.normalized()
	_cooldown = 0.65
	_arrow.rotation = Vector2.UP.angle_to(direction)
	_arrow.show()

func _process(delta: float) -> void:
	_cooldown = maxf(0,_cooldown-delta)
	if not _arrow.visible: return
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var center := cam.unproject_position(hero.global_position + Vector3.UP)
	var point := center + direction * 98
	var pad := _arrow.pivot_offset + Vector2.ONE*5
	_arrow.position = point.clamp(pad,get_viewport().get_visible_rect().size-pad)-_arrow.pivot_offset

func clear_contact() -> void:
	direction = Vector2.ZERO
	_cooldown = 0
	_arrow.hide()
