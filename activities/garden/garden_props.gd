extends RefCounted

# Helper builders & controllers for Little Garden props:
# - WateringCan (with SpoutTip droplet emitter, carry, pour tip, and auto-park arc)
# - HarvestBasket (reusing Poly by Google basket.glb + real harvested carrot/corn produce inside!)

const CAN_MODEL := "res://activities/garden/models/watering_can.glb"
const BASKET_MODEL := "res://activities/garden/models/harvest_basket.glb"
const CARROT_MODEL := "res://assets/models/picnic_m23/carrot.glb"
const CORN_MODEL := "res://assets/models/picnic_m23/corn.glb"
const POUCH_MODEL := "res://activities/garden/models/seed_pouch.glb"

class WateringCanProp extends Node3D:
	enum State { ON_STAND, CARRIED, POURING, PARKING }

	var state: int = State.ON_STAND
	var stand_pos: Vector3 = Vector3.ZERO
	var _visual: Node3D
	var _spout_tip: Node3D
	var _anchor: Node3D
	var _carrier: Node3D
	var _pour_target: Vector3 = Vector3.ZERO
	var _pour_timer: float = 0.0
	var _park_start: Vector3 = Vector3.ZERO
	var _park_t: float = 0.0
	var _time: float = 0.0

	# Pooled MultiMesh water droplets emitted directly from SpoutTip!
	var _drop_mm: MultiMesh
	var _drop_mmi: MultiMeshInstance3D
	var _drops: Array[Dictionary] = []
	var _emit_acc: float = 0.0
	var _rng := RandomNumberGenerator.new()

	func setup(p_stand_pos: Vector3) -> void:
		stand_pos = p_stand_pos
		name = "WateringCan"
		position = stand_pos
		_rng.randomize()

		var packed := load(CAN_MODEL) as PackedScene
		if packed:
			_visual = packed.instantiate() as Node3D
			_visual.scale = Vector3.ONE * 1.18
			add_child(_visual)
			_spout_tip = _visual.find_child("SpoutTip", true, false) as Node3D

		var sph := SphereMesh.new()
		sph.radial_segments = 8
		sph.rings = 5
		sph.radius = 1.0
		sph.height = 2.0
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/sparks.gdshader")
		sph.material = mat
		_drop_mm = MultiMesh.new()
		_drop_mm.transform_format = MultiMesh.TRANSFORM_3D
		_drop_mm.use_colors = true
		_drop_mm.mesh = sph
		_drop_mm.instance_count = 64
		_drop_mm.visible_instance_count = 0
		_drop_mmi = MultiMeshInstance3D.new()
		_drop_mmi.name = "CanDroplets"
		_drop_mmi.multimesh = _drop_mm
		_drop_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drop_mmi.top_level = true
		add_child(_drop_mmi)

	func pick_up(p_anchor: Node3D, p_carrier: Node3D) -> void:
		state = State.CARRIED
		_anchor = p_anchor
		_carrier = p_carrier
		_pour_timer = 0.0

	func start_pour(bed_pos: Vector3) -> void:
		state = State.POURING
		_pour_target = bed_pos
		_pour_timer = 0.72 if GameState.reduced_motion else 1.05
		_emit_acc = 0.0

	func park_on_stand(instant: bool = false) -> void:
		_pour_timer = 0.0
		if instant:
			state = State.ON_STAND
			_anchor = null
			_carrier = null
			global_position = stand_pos
			if _visual:
				_visual.rotation_degrees = Vector3(0.0, -18.0, 0.0)
			return
		state = State.PARKING
		_anchor = null
		_carrier = null
		_park_start = global_position
		_park_t = 0.0

	func cancel_effects() -> void:
		_pour_timer = 0.0
		_drops.clear()
		if _drop_mm:
			_drop_mm.visible_instance_count = 0

	func is_pouring() -> bool:
		return state == State.POURING and _pour_timer > 0.0

	func get_active_droplets() -> int:
		return _drops.size()

	func _process(delta: float) -> void:
		_time += delta
		var calm := GameState.reduced_motion

		match state:
			State.ON_STAND:
				global_position = stand_pos + Vector3(0.0, 0.0 if calm else sin(_time * 2.4) * 0.03, 0.0)
				if _visual:
					_visual.rotation_degrees = _visual.rotation_degrees.lerp(Vector3(0.0, -18.0, 0.0), clampf(delta * 8.0, 0.0, 1.0))

			State.CARRIED:
				if is_instance_valid(_anchor):
					var off := Vector3(-0.22, -0.10, 0.0)
					if is_instance_valid(_carrier) and _carrier.global_basis.z.z < -0.25:
						off = Vector3(-0.38, 0.04, 0.0)
					global_position = global_position.lerp(_anchor.global_position + off, clampf(delta * 18.0, 0.0, 1.0))
					if _visual:
						_visual.rotation_degrees = _visual.rotation_degrees.lerp(Vector3(0.0, 0.0, 0.0), clampf(delta * 10.0, 0.0, 1.0))

			State.POURING:
				_pour_timer -= delta
				var hover := Vector3(_pour_target.x - 0.58, 1.05, _pour_target.z + 0.12)
				global_position = global_position.lerp(hover, clampf(delta * 12.0, 0.0, 1.0))
				if _visual:
					# Tip spout downward toward the bed!
					_visual.rotation_degrees = _visual.rotation_degrees.lerp(Vector3(0.0, 0.0, -44.0), clampf(delta * 12.0, 0.0, 1.0))
				var interval := 0.055 if calm else 0.022
				_emit_acc += delta
				while _emit_acc >= interval and _pour_timer > 0.08:
					_emit_acc -= interval
					_spawn_droplet()
				if _pour_timer <= 0.0:
					state = State.CARRIED

			State.PARKING:
				_park_t = minf(1.0, _park_t + delta * 2.4)
				var p := _park_start.lerp(stand_pos, ease(_park_t, 0.5))
				p.y += sin(_park_t * PI) * 0.65
				global_position = p
				if _visual:
					_visual.rotation_degrees = _visual.rotation_degrees.lerp(Vector3(0.0, -18.0, 0.0), clampf(delta * 10.0, 0.0, 1.0))
				if _park_t >= 1.0:
					park_on_stand(true)

		_update_droplets(delta)

	func _spawn_droplet() -> void:
		var origin := _spout_tip.global_position if is_instance_valid(_spout_tip) else global_position + Vector3(0.45, 0.25, 0.0)
		_drops.append({
			"pos": origin + Vector3(_rng.randf_range(-0.04, 0.04), 0.0, _rng.randf_range(-0.04, 0.04)),
			"vel": Vector3(_rng.randf_range(0.55, 1.15), _rng.randf_range(-0.4, 0.15), _rng.randf_range(-0.28, 0.28)),
			"radius": _rng.randf_range(0.045, 0.072),
			"color": Color(0.52, 0.90, 1.0, 0.92) if _rng.randf() > 0.35 else Color(0.88, 0.98, 1.0, 0.95),
			"age": 0.0,
			"life": 0.52,
		})

	func _update_droplets(delta: float) -> void:
		if _drops.is_empty():
			if _drop_mm:
				_drop_mm.visible_instance_count = 0
			return
		var live := 0
		for d in _drops:
			d["age"] = float(d["age"]) + delta
			var t := float(d["age"]) / float(d["life"])
			if t >= 1.0:
				continue
			var vel: Vector3 = d["vel"]
			vel.y -= 6.8 * delta
			d["vel"] = vel
			var pos: Vector3 = d["pos"] + vel * delta
			if pos.y < 0.20:
				continue
			d["pos"] = pos
			var r: float = float(d["radius"]) * (1.0 - t * 0.45)
			var col: Color = d["color"]
			col.a *= (1.0 - t * 0.75)
			_drop_mm.set_instance_transform(live, Transform3D(Basis.IDENTITY.scaled(Vector3(r, r * 1.4, r)), pos))
			_drop_mm.set_instance_color(live, col)
			_drops[live] = d
			live += 1
		_drops.resize(live)
		_drop_mm.visible_instance_count = live


class HarvestBasketProp extends Node3D:
	var _basket_mesh: Node3D
	var _produce_root: Node3D
	var _flying_crops: Array[Dictionary] = []
	var _wiggle_timer: float = 0.0
	var _stored_crops: Array[String] = []
	const BASKET_SCALE := 1.72

	const PRODUCE_SLOTS := [
		Vector3(-0.34, 0.58,  0.14), Vector3( 0.34, 0.60,  0.12), Vector3( 0.00, 0.60, -0.22),
		Vector3(-0.38, 0.64, -0.18), Vector3( 0.38, 0.64, -0.16), Vector3(-0.04, 0.66,  0.28),
		Vector3(-0.22, 0.72,  0.00), Vector3( 0.22, 0.72,  0.02), Vector3( 0.00, 0.76,  0.04),
		Vector3(-0.42, 0.78,  0.04), Vector3( 0.42, 0.78,  0.02), Vector3(-0.18, 0.80, -0.24),
		Vector3( 0.18, 0.80, -0.22), Vector3(-0.20, 0.82,  0.24), Vector3( 0.20, 0.82,  0.22),
		Vector3( 0.00, 0.88, -0.06), Vector3(-0.30, 0.90, -0.04), Vector3( 0.30, 0.90, -0.02),
		Vector3(-0.12, 0.94,  0.14), Vector3( 0.14, 0.94,  0.12), Vector3( 0.02, 0.98, -0.16),
		Vector3(-0.22, 1.00,  0.04), Vector3( 0.22, 1.00,  0.02), Vector3( 0.00, 1.06,  0.00),
	]

	func setup(p_pos: Vector3) -> void:
		name = "HarvestBasket"
		position = p_pos
		var packed := load(BASKET_MODEL) as PackedScene
		if packed:
			_basket_mesh = packed.instantiate() as Node3D
			_basket_mesh.scale = Vector3.ONE * BASKET_SCALE
			_basket_mesh.rotation_degrees.y = 18.0
			add_child(_basket_mesh)
		_produce_root = Node3D.new()
		_produce_root.name = "BasketProduce"
		add_child(_produce_root)

	func sync_contents(crops: Array) -> void:
		_stored_crops.clear()
		for c in _produce_root.get_children():
			c.queue_free()
		for item in crops:
			var cid := str(item)
			if cid == "carrot" or cid == "corn":
				_stored_crops.append(cid)
		# Show recent produce (up to 8 distinct 3D items nestled visibly inside basket — zero numerals!)
		var start_idx := maxi(0, _stored_crops.size() - PRODUCE_SLOTS.size())
		for i in range(start_idx, _stored_crops.size()):
			var slot_idx := i - start_idx
			_spawn_produce_in_slot(_stored_crops[i], slot_idx)

	func fly_crop_into_basket(crop_id: String, from_world_pos: Vector3, on_landed: Callable = Callable()) -> void:
		var visual := _make_crop_mesh(crop_id, 1.0)
		if visual == null:
			if on_landed.is_valid():
				on_landed.call()
			return
		visual.top_level = true
		add_child(visual)
		visual.global_position = from_world_pos
		var slot_idx := mini(_stored_crops.size(), PRODUCE_SLOTS.size() - 1)
		_flying_crops.append({
			"node": visual,
			"crop_id": crop_id,
			"start": from_world_pos,
			"end": global_position + PRODUCE_SLOTS[slot_idx],
			"t": 0.0,
			"cb": on_landed,
		})

	func pulse_wiggle() -> void:
		_wiggle_timer = 0.60

	func cancel_flying() -> void:
		for fc in _flying_crops:
			if is_instance_valid(fc["node"]):
				fc["node"].queue_free()
		_flying_crops.clear()

	func _spawn_produce_in_slot(crop_id: String, slot_idx: int) -> void:
		var m := _make_crop_mesh(crop_id, 0.88)
		if m == null:
			return
		m.position = PRODUCE_SLOTS[slot_idx % PRODUCE_SLOTS.size()]
		m.rotation_degrees = Vector3(12.0, float(slot_idx) * 42.0 - 25.0, -32.0 if crop_id == "carrot" else 22.0)
		_produce_root.add_child(m)

	func _make_crop_mesh(crop_id: String, mult: float) -> Node3D:
		var path := CARROT_MODEL if crop_id == "carrot" else CORN_MODEL
		var packed := load(path) as PackedScene
		if not packed:
			return null
		var node := packed.instantiate() as Node3D
		var base := 2.25 if crop_id == "carrot" else 2.75
		node.scale = Vector3.ONE * (base * mult)
		return node

	func _process(delta: float) -> void:
		if _wiggle_timer > 0.0 and is_instance_valid(_basket_mesh):
			_wiggle_timer = maxf(0.0, _wiggle_timer - delta)
			if GameState.reduced_motion:
				_basket_mesh.scale = Vector3.ONE * BASKET_SCALE
				_basket_mesh.rotation_degrees.z = 0.0
			elif _wiggle_timer > 0.0:
				var u := _wiggle_timer / 0.60
				_basket_mesh.scale = Vector3.ONE * (BASKET_SCALE * (1.0 + sin(u * PI) * 0.10))
				_basket_mesh.rotation_degrees.z = sin(u * TAU * 2.0) * 6.0
			else:
				_basket_mesh.scale = Vector3.ONE * BASKET_SCALE
				_basket_mesh.rotation_degrees.z = 0.0

		for i in range(_flying_crops.size() - 1, -1, -1):
			var fc: Dictionary = _flying_crops[i]
			var spd := 2.8 if GameState.reduced_motion else 1.85
			fc["t"] = minf(1.0, float(fc["t"]) + delta * spd)
			var u: float = float(fc["t"])
			var node: Node3D = fc["node"]
			if is_instance_valid(node):
				var p: Vector3 = (fc["start"] as Vector3).lerp(fc["end"] as Vector3, ease(u, 0.5))
				p.y += sin(u * PI) * (0.75 if GameState.reduced_motion else 1.65)
				node.global_position = p
				if not GameState.reduced_motion:
					node.rotation_degrees.y += delta * 240.0
			if u >= 1.0:
				if is_instance_valid(node):
					node.queue_free()
				_flying_crops.remove_at(i)
				pulse_wiggle()
				var cb: Callable = fc["cb"]
				if cb.is_valid():
					cb.call()
