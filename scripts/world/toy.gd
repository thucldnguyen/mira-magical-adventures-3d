extends RigidBody3D

var toy_kind := "ball"
var _spawn: Transform3D
var _cooldown := 0.0
var _radius := 0.42

func setup(kind: String) -> void:
	toy_kind = kind
	var ball := kind == "ball"
	_radius = 0.425 if ball else 0.31
	var model := (load("res://assets/models/%s.glb" % kind) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * (1.25 if ball else 1.45)
	model.position.y = -_radius
	add_child(model)
	var collider := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = _radius
	collider.shape = sphere
	add_child(collider)
	position.y += _radius
	# Only contact static scenery. Neither Mira nor tree assist sees the toy.
	collision_layer = 0
	collision_mask = 1
	continuous_cd = true
	linear_damp = 0.85 if ball else 1.35
	angular_damp = 1.2
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.66 if ball else 0.29
	physics_material_override.friction = 0.65

func _ready() -> void:
	_spawn = global_transform

func _physics_process(delta: float) -> void:
	_cooldown = maxf(0, _cooldown - delta)
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if not hero or _cooldown > 0 or hero.global_position.y > 0.8 or global_position.y > 1.1:
		return
	var offset := global_position - hero.global_position
	offset.y = 0
	if offset.length_squared() > 1.15 * 1.15:
		return
	var direction := offset.normalized() if offset.length_squared() > 0.001 else Vector3.RIGHT
	var ball := toy_kind == "ball"
	linear_velocity = direction * (7.5 if ball else 4.8)
	if not GameState.reduced_motion:
		linear_velocity.y = 2.5 if ball else 1.15
	angular_velocity = Vector3.UP.cross(direction) * (4.0 / _radius)
	_cooldown = 0.45
	AudioManager.play_sfx("impact_soft_medium_000", 0.65, 1.15 if ball else 1.35)
	GameState.register_reaction("kick_ball" if ball else "roll_apple")

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var pos := state.transform.origin
	var half := preload("res://scripts/world/valley_layout.gd").HALF
	if pos.y < -1 or absf(pos.x) > half.x or absf(pos.z) > half.y:
		state.transform = _spawn
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
	else:
		state.linear_velocity = state.linear_velocity.limit_length(9)
