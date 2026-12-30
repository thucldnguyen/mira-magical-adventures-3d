extends Node

# Only give feedback when Mira pushes past the edge of the landscape.
const ARROW := preload("res://assets/ui/arrow_up.svg")
var hero: Node3D
var direction := Vector2.ZERO
var _arrow: Control
var _cooldown := 0.0

func setup(actor: Node3D) -> void:
	hero = actor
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
