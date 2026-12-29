class_name FixedTopDownCamera
extends Camera3D

var target: Node3D
var focus := Vector3.ZERO
var distance := 11.9
var pitch := 39.0
var reunion := 0.0
var greeting := 0.0

func _ready() -> void:
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = 40
	near = 0.3
	far = 140
	GameState.reunion_triggered.connect(func(): reunion = 4.5)
	GameState.rabbit_state_changed.connect(func(_id, state):
		if state == GameState.RabbitState.FOLLOWING:
			greeting = 1.6
	)

func set_target(node: Node3D, snap: bool = false) -> void:
	target = node
	if snap:
		focus = target.global_position + Vector3.UP
		_apply_transform()

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	reunion = maxf(0, reunion - delta)
	greeting = maxf(0, greeting - delta)
	var pos := target.global_position
	var calm := GameState.reduced_motion
	var desired := Vector3(pos.x, 1.0 + pos.y * 0.62, pos.z)
	var zoom := 11.9 + pos.y * 1.15
	var angle := 39.0
	if not calm and pos.y < 0.2:
		if reunion > 0 and pos.distance_to(Vector3(0,0,-3)) < 5:
			desired = Vector3(0, 1.15, -2.4)
			# The last rabbit can arrive while Mira is still on the front path.
			zoom = 10.8 + maxf(0.0,pos.z+0.5)*1.15
			angle = 24
		elif greeting > 0:
			zoom = 11.7
			angle = 31
	var blend := 1.0 - exp(-delta * 3.6)
	focus = focus.lerp(desired, 1.0 - exp(-delta * 8.0))
	distance = lerpf(distance, zoom, blend)
	pitch = lerpf(pitch, angle, blend)
	_apply_transform()

func _apply_transform() -> void:
	rotation_degrees = Vector3(-pitch, 0, 0)
	global_position = focus + basis.z * distance
