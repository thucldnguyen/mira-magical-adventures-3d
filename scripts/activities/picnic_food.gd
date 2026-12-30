class_name PicnicFood
extends Node3D

# Tested M23 Kenney Food Kit 2.0 picnic foods with neutral camera-aligned wrapper,
# broadside readability, gentle sway (no full 360 spin), and basket-dip return arc.

enum State {
	ON_GROUND,
	CARRIED,
	RETURNING_BASKET,
	DELIVERING,
	DELIVERED,
}

const SIZES := {"apple":4.05,"banana":2.12,"corn":2.7,"watermelon":1.88,"carrot":1.9}
const APPLE_TINT := Color(0.97, 0.37, 0.56)

var food_id: String = "apple"
var state: int = State.ON_GROUND
var home_pos: Vector3 = Vector3.ZERO

var _visual: Node3D
var _prop: Node3D
var _shadow: MeshInstance3D
var _carry_anchor: Node3D = null
var _carrier: Node3D = null

var _deliver_start: Vector3 = Vector3.ZERO
var _deliver_end: Vector3 = Vector3.ZERO
var _deliver_t: float = 0.0
var _deliver_callback: Callable = Callable()

var _basket_start: Vector3 = Vector3.ZERO
var _basket_pos: Vector3 = Vector3.ZERO
var _basket_t: float = 0.0
var _basket_dip_fired: bool = false
var _basket_dip_callback: Callable = Callable()

var _time: float = 0.0
var _pickup_lockout: float = 0.0 # Prevents instant re-pickup right after returning to basket

func setup(p_food_id: String, p_home_pos: Vector3) -> void:
	food_id = p_food_id
	home_pos = p_home_pos
	name = "PicnicFood_" + food_id
	position = home_pos

	# Neutral camera-aligned wrapper so the banana crescent & apple stem stay clearly readable!
	_visual = Node3D.new()
	_visual.name = "FoodWrapper"
	add_child(_visual)

	var model_path := "res://assets/models/picnic_m23/%s.glb" % food_id
	var scl: float = SIZES[food_id]
	var packed := load(model_path) as PackedScene
	if packed:
		_prop = packed.instantiate() as Node3D
		_prop.scale = Vector3.ONE * scl
		if food_id == "banana":
			# Keep curved crescent broadside toward the elevated camera!
			_prop.rotation_degrees.y = 90.0
		elif food_id == "carrot":
			_prop.rotation_degrees.z = -65
			_prop.position = Vector3(-0.60,0.10,0)
		elif food_id == "apple":
			# Local tint on duplicated material so the apple reads rich crimson under the sun
			# without modifying any shared Valley apple material!
			for mesh in _prop.find_children("*", "MeshInstance3D", true, false):
				var mi := mesh as MeshInstance3D
				if mi == null or mi.mesh == null:
					continue
				for s in range(mi.mesh.get_surface_count()):
					var orig := mi.get_active_material(s)
					if orig is StandardMaterial3D:
						var dup := orig.duplicate() as StandardMaterial3D
						dup.albedo_color = dup.albedo_color * APPLE_TINT
						mi.set_surface_override_material(s, dup)
		_visual.add_child(_prop)

	# Soft ground contact shadow ring so food pops cleanly off the picnic blanket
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

func pick_up(anchor: Node3D, carrier: Node3D = null) -> void:
	state = State.CARRIED
	_carry_anchor = anchor
	_carrier = carrier
	if _shadow:
		_shadow.visible = false
	if _visual:
		_visual.global_rotation = Vector3.ZERO

func dip_into_basket_and_return(p_basket_pos: Vector3, on_dip_peak: Callable = Callable()) -> void:
	# Visibly dip the carried food into the handled wicker basket before gently returning it to the blanket!
	state = State.RETURNING_BASKET
	_carry_anchor = null
	_carrier = null
	_basket_start = global_position
	_basket_pos = p_basket_pos
	_basket_t = 0.0
	_basket_dip_fired = false
	_basket_dip_callback = on_dip_peak
	_pickup_lockout = 1.25
	if _shadow:
		_shadow.visible = false

func return_to_ground(lockout_sec: float = 0.85) -> void:
	state = State.ON_GROUND
	_deliver_callback = Callable()
	_basket_dip_callback = Callable()
	_carry_anchor = null
	_carrier = null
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
	_carrier = null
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
	_carrier = null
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
				var bob := 0.0 if GameState.reduced_motion else (0.035 + sin(_time * 2.8 + home_pos.x) * 0.035)
				_visual.position = Vector3(0.0, 0.06 + bob, 0.0)
				# Gentle rocking motion only — keep banana crescent & apple stem always broadside!
				var rock := 0.0 if GameState.reduced_motion else sin(_time * 2.2 + home_pos.x) * 5.0
				_visual.rotation_degrees = Vector3(0.0, 0.0, rock)

		State.CARRIED:
			if is_instance_valid(_carry_anchor):
				var target_pos := _carry_anchor.global_position
				# Keep the carried fruit clearly visible from all 4 walking directions:
				# when Mira walks away from the camera (-Z), shift slightly side & up so her back/cape
				# never hides the banana or apple!
				var side_shift := Vector3(-0.18, -0.14, 0.0) if food_id == "apple" else Vector3(-0.20, 0.02, 0.0)
				if is_instance_valid(_carrier):
					var fwd := _carrier.global_basis.z
					if fwd.z < -0.25:
						side_shift.x = -0.36 if food_id == "apple" else -0.40
						side_shift.y += 0.14
				global_position = global_position.lerp(target_pos + side_shift, clampf(delta * 20.0, 0.0, 1.0))
				if _visual:
					_visual.position = Vector3.ZERO
					_visual.global_rotation = Vector3.ZERO

		State.RETURNING_BASKET:
			# Phase 1 (0.0..0.48): arc into open wicker basket rim & dip inside
			# Phase 2 (0.48..1.0): arc cleanly out of basket back onto the picnic blanket!
			var speed := 1.45 if GameState.reduced_motion else 1.25
			_basket_t = minf(1.0, _basket_t + delta * speed)
			var dip_point := _basket_pos + Vector3(0.0, 0.34, 0.0)
			if _basket_t < 0.48:
				var u := _basket_t / 0.48
				var p := _basket_start.lerp(dip_point, ease(u, 0.45))
				p.y += sin(u * PI) * 0.72
				global_position = p
			else:
				if not _basket_dip_fired:
					_basket_dip_fired = true
					if _basket_dip_callback.is_valid():
						_basket_dip_callback.call()
				var v := (_basket_t - 0.48) / 0.52
				var p := dip_point.lerp(home_pos, ease(v, 0.5))
				p.y += sin(v * PI) * 0.85
				global_position = p
			if _visual:
				_visual.position = Vector3.ZERO
				_visual.global_rotation = Vector3.ZERO
			if _basket_t >= 1.0:
				return_to_ground(0.75)

		State.DELIVERING:
			_deliver_t = minf(1.0, _deliver_t + delta * 2.6)
			var ease_t := ease(_deliver_t, 0.5)
			var pos := _deliver_start.lerp(_deliver_end, ease_t)
			pos.y += sin(_deliver_t * PI) * 1.15
			global_position = pos
			if _visual:
				_visual.position = Vector3.ZERO
				_visual.global_rotation = Vector3.ZERO
			if _deliver_t >= 1.0:
				place_delivered_instant(_deliver_end)
				if _deliver_callback.is_valid():
					_deliver_callback.call()

		State.DELIVERED:
			if _visual:
				_visual.global_rotation = Vector3.ZERO
