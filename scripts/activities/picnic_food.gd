class_name PicnicFood
extends Node3D

enum State {
	ON_GROUND,
	CARRIED,
	DELIVERING,
	DELIVERED,
}

var food_id: String = "apple"
var state: int = State.ON_GROUND
var home_pos: Vector3 = Vector3.ZERO

var _visual: Node3D
var _shadow: MeshInstance3D
var _carry_anchor: Node3D = null
var _deliver_start: Vector3 = Vector3.ZERO
var _deliver_end: Vector3 = Vector3.ZERO
var _deliver_t: float = 0.0
var _deliver_callback: Callable = Callable()
var _time: float = 0.0
var _pickup_lockout: float = 0.0 # Prevents instant re-pickup right after returning to basket

func setup(p_food_id: String, p_home_pos: Vector3) -> void:
	food_id = p_food_id
	home_pos = p_home_pos
	name = "PicnicFood_" + food_id
	position = home_pos

	var model_path := "res://assets/models/apple.glb" if food_id == "apple" else "res://assets/models/picnic_banana.glb"
	var scl := 1.85 if food_id == "apple" else 1.65
	var packed := load(model_path) as PackedScene
	if packed:
		_visual = packed.instantiate() as Node3D
		_visual.scale = Vector3.ONE * scl
		add_child(_visual)

	# Soft ground contact ring so food pops cleanly off the picnic blanket
	_shadow = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.36
	cyl.bottom_radius = 0.38
	cyl.height = 0.02
	_shadow.mesh = cyl
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.14, 0.12, 0.10, 0.24)
	_shadow.material_override = smat
	_shadow.position = Vector3(0.0, 0.055, 0.0)
	add_child(_shadow)

func can_be_picked_up() -> bool:
	return state == State.ON_GROUND and _pickup_lockout <= 0.0

func pick_up(anchor: Node3D) -> void:
	state = State.CARRIED
	_carry_anchor = anchor
	if _shadow:
		_shadow.visible = false
	if _visual:
		_visual.position = Vector3.ZERO

func return_to_ground(lockout_sec: float = 0.85) -> void:
	state = State.ON_GROUND
	_carry_anchor = null
	_pickup_lockout = lockout_sec
	global_position = home_pos
	rotation = Vector3.ZERO
	if _visual:
		_visual.position = Vector3.ZERO
		_visual.rotation = Vector3.ZERO
	if _shadow:
		_shadow.visible = true

func place_delivered_instant(plate_pos: Vector3) -> void:
	state = State.DELIVERED
	_carry_anchor = null
	global_position = plate_pos
	rotation = Vector3.ZERO
	if _visual:
		_visual.position = Vector3(0.0, 0.06, 0.0)
		_visual.rotation = Vector3.ZERO
	if _shadow:
		_shadow.visible = false

func fly_to_plate(plate_pos: Vector3, on_arrived: Callable = Callable()) -> void:
	state = State.DELIVERING
	_carry_anchor = null
	_deliver_start = global_position
	_deliver_end = plate_pos
	_deliver_t = 0.0
	_deliver_callback = on_arrived
	if _shadow:
		_shadow.visible = false

func _process(delta: float) -> void:
	_time += delta
	if _pickup_lockout > 0.0:
		_pickup_lockout = maxf(0.0, _pickup_lockout - delta)

	match state:
		State.ON_GROUND:
			global_position = home_pos
			if _visual:
				var bob := 0.0 if GameState.reduced_motion else (0.04 + sin(_time * 3.0 + home_pos.x) * 0.04)
				_visual.position = Vector3(0.0, 0.08 + bob, 0.0)
				if not GameState.reduced_motion:
					_visual.rotation.y += delta * 0.65
		State.CARRIED:
			if is_instance_valid(_carry_anchor):
				global_position = global_position.lerp(_carry_anchor.global_position, clampf(delta * 20.0, 0.0, 1.0))
				if _visual:
					_visual.position = Vector3(0.0, -0.10, 0.0)
					_visual.rotation.y = _carry_anchor.global_rotation.y
		State.DELIVERING:
			_deliver_t = minf(1.0, _deliver_t + delta * 2.6)
			var ease_t := ease(_deliver_t, 0.5)
			var pos := _deliver_start.lerp(_deliver_end, ease_t)
			pos.y += sin(_deliver_t * PI) * 1.15
			global_position = pos
			if _deliver_t >= 1.0:
				place_delivered_instant(_deliver_end)
				if _deliver_callback.is_valid():
					_deliver_callback.call()
		State.DELIVERED:
			pass
