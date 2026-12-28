class_name FixedTopDownCamera
extends Camera3D

@export var pitch_degrees: float = -54.0
@export var ortho_size: float = 15.2
@export var follow_speed: float = 6.5
@export var camera_distance: float = 34.0
@export var world_min := Vector2(-36.0, -32.0)
@export var world_max := Vector2(36.0, 32.0)

var target: Node3D = null
var _focus_xz: Vector2 = Vector2.ZERO

func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = ortho_size
	near = 0.5
	far = 140.0
	rotation_degrees = Vector3(pitch_degrees, 0.0, 0.0)
	_apply_transform()

func set_target(node: Node3D, snap: bool = false) -> void:
	target = node
	if snap and target:
		_focus_xz = Vector2(target.global_position.x, target.global_position.z)
		_apply_transform()

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	# Keep ground framing completely calm during flight (follow XZ only, ignore Y!)
	var desired := Vector2(
		clampf(target.global_position.x, world_min.x, world_max.x),
		clampf(target.global_position.z, world_min.y, world_max.y)
	)
	_focus_xz = _focus_xz.lerp(desired, clampf(delta * follow_speed, 0.0, 1.0))
	_apply_transform()

func _apply_transform() -> void:
	var pitch_rad := deg_to_rad(-pitch_degrees)
	var back_z := cos(pitch_rad) * camera_distance
	var up_y := sin(pitch_rad) * camera_distance
	global_position = Vector3(_focus_xz.x, up_y, _focus_xz.y + back_z)
	rotation_degrees = Vector3(pitch_degrees, 0.0, 0.0)
