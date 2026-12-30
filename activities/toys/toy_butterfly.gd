extends Node3D

# Cheerful fluttering butterfly released once when Mira opens an empty basket.
# Reuses the same lightweight multi-sphere wing style as Rainbow Valley's guide butterfly.

var _wings: Array[Node3D] = []
var _start_pos: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _life: float = 2.6
var _drift_dir: float = 1.0
var _vfx: VFXManager = null
var _sparkle_timer: float = 0.0

func setup(origin: Vector3, vfx_ref: VFXManager, drift_sign: float = 1.0) -> void:
	_start_pos = origin
	_vfx = vfx_ref
	_drift_dir = -1.0 if drift_sign < 0.0 else 1.0
	position = origin

func _ready() -> void:
	var palettes := [
		[Color("ff6eb4"), Color("ffd65c")],
		[Color("5ec8ff"), Color("fff08a")],
		[Color("a878ff"), Color("ff8fc4")],
	]
	var pal: Array = palettes[int(absf(_start_pos.x * 10.0)) % palettes.size()]
	for side in [-1, 1]:
		var pivot := Node3D.new()
		add_child(pivot)
		_wings.append(pivot)
		for i in range(2):
			var x: float = side * (0.20 if i == 0 else 0.14)
			var y := 0.14 if i == 0 else -0.11
			var r := 0.21 if i == 0 else 0.14
			_piece(pivot, Vector3(x, y, 0.0), Vector3(r, r * 1.15, 0.045), Color("5b2f82"))
			_piece(pivot, Vector3(x, y, 0.025), Vector3(r * 0.80, r * 0.94, 0.04), pal[i])
			_piece(pivot, Vector3(x * 1.25, y * 1.18, 0.06), Vector3.ONE * 0.042, Color.WHITE)
	_piece(self, Vector3.ZERO, Vector3(0.055, 0.19, 0.065), Color("4a2568"))
	rotation.x = -0.35

func _piece(parent: Node3D, pos: Vector3, sz: Vector3, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 10
	shape.rings = 5
	shape.radius = 1.0
	shape.height = 2.0
	part.mesh = shape
	part.scale = sz
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	part.material_override = mat
	parent.add_child(part)

func _process(delta: float) -> void:
	_elapsed += delta
	var t := _elapsed / _life
	if t >= 1.0:
		queue_free()
		return
	var calm := GameState.reduced_motion
	var rise := ease(t, 0.55) * 3.8
	var sway_x := _drift_dir * (0.35 * t + (0.0 if calm else sin(t * TAU * 1.5) * 0.65))
	var sway_z := -0.45 * t + (0.0 if calm else cos(t * TAU * 1.25) * 0.45)
	position = _start_pos + Vector3(sway_x, rise, sway_z)
	rotation.y = atan2(sway_x, maxf(0.1, -sway_z))
	var flap := 0.18 if calm else sin(_elapsed * 16.0) * 0.78
	if _wings.size() == 2:
		_wings[0].rotation.y = flap
		_wings[1].rotation.y = -flap
	if t > 0.72:
		var fade_s := maxf(0.05, 1.0 - (t - 0.72) / 0.28)
		scale = Vector3.ONE * fade_s
	_sparkle_timer -= delta
	if _sparkle_timer <= 0.0 and not calm and _vfx != null and t < 0.75:
		_sparkle_timer = 0.22
		_vfx.spawn_glitter_dot(global_position - Vector3.UP * 0.15)
