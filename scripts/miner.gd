class_name Miner
extends Node3D

enum State { IDLE, MOVE, DIG, COLLECT, RETURN }

var cave: CaveWorld
var store: ToolStore
var board: TaskBoard

var selected: bool = false
var player_locked: bool = false
var carrying: String = ""
var state: State = State.IDLE

var _path: Array[Vector3] = []
var _speed: float = 4.4
var _dig_tile: Vector2i = Vector2i(-1, -1)
var _dig_left: float = 0.0
var _target_pickup: Pickup = null
var _body: MeshInstance3D
var _head: MeshInstance3D
var _carry_mesh: MeshInstance3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _bob: float = 0.0


func setup(p_cave: CaveWorld, p_store: ToolStore, p_board: TaskBoard, world_pos: Vector3) -> void:
	cave = p_cave
	store = p_store
	board = p_board
	position = world_pos + Vector3(0, 0.0, 0)
	scale = Vector3.ONE * 1.25
	_build_visual()


func _build_visual() -> void:
	var suit := RockFactory.material_for("suit")
	var dark := RockFactory.material_for("suit_dark")

	for side in [-0.12, 0.12]:
		var leg := MeshInstance3D.new()
		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(0.14, 0.42, 0.16)
		leg.mesh = leg_mesh
		leg.position = Vector3(side, 0.28, 0.0)
		leg.material_override = dark
		add_child(leg)

	_body = MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.42, 0.52, 0.28)
	_body.mesh = body_mesh
	_body.position = Vector3(0, 0.72, 0)
	_body.material_override = suit
	add_child(_body)

	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.44, 0.08, 0.30)
	stripe.mesh = stripe_mesh
	stripe.position = Vector3(0, 0.78, 0)
	stripe.material_override = RockFactory.material_for("hazard")
	add_child(stripe)

	var pack := MeshInstance3D.new()
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.28, 0.32, 0.14)
	pack.mesh = pack_mesh
	pack.position = Vector3(0, 0.74, 0.20)
	pack.material_override = dark
	add_child(pack)

	for side in [-0.28, 0.28]:
		var arm := MeshInstance3D.new()
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(0.12, 0.40, 0.12)
		arm.mesh = arm_mesh
		arm.position = Vector3(side, 0.70, 0.0)
		arm.material_override = suit
		add_child(arm)

	_head = MeshInstance3D.new()
	var helm := SphereMesh.new()
	helm.radius = 0.18
	helm.height = 0.34
	helm.radial_segments = 8
	helm.rings = 4
	_head.mesh = helm
	_head.position = Vector3(0, 1.16, 0)
	_head.material_override = RockFactory.material_for("helmet")
	add_child(_head)

	var visor := MeshInstance3D.new()
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.22, 0.10, 0.06)
	visor.mesh = visor_mesh
	visor.position = Vector3(0, 1.16, -0.15)
	visor.material_override = RockFactory.material_for("visor")
	add_child(visor)

	var lamp := MeshInstance3D.new()
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.08, 0.06, 0.06)
	lamp.mesh = lamp_mesh
	lamp.position = Vector3(0, 1.28, -0.16)
	lamp.material_override = RockFactory.material_for("lamp")
	add_child(lamp)

	_carry_mesh = MeshInstance3D.new()
	_carry_mesh.mesh = RockFactory.ore_mesh()
	_carry_mesh.position = Vector3(0.0, 1.02, -0.28)
	_carry_mesh.visible = false
	add_child(_carry_mesh)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.46
	torus.rings = 8
	torus.ring_segments = 10
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.06, 0)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.light_color = Palette.WHITE
	_light.light_energy = 2.05
	_light.omni_range = 8.5
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.28, -0.18)
	add_child(_light)

	_apply_selection_look()


func set_selected(value: bool) -> void:
	selected = value
	_apply_selection_look()


func _apply_selection_look() -> void:
	_ring.visible = selected


func current_tile() -> Vector2i:
	return cave.world_to_tile(global_position)


func is_idle() -> bool:
	return state == State.IDLE and not player_locked and carrying == ""


func order_move(tile: Vector2i) -> void:
	_cancel_job()
	player_locked = true
	_start_move_to_tile(tile, false)


func order_dig(tile: Vector2i) -> void:
	_cancel_job()
	player_locked = true
	_begin_dig(tile)


func order_collect(pickup: Pickup) -> void:
	_cancel_job()
	player_locked = true
	_begin_collect(pickup)


func assign_job(job: Dictionary) -> void:
	if job.is_empty():
		return
	player_locked = false
	if job["kind"] == "dig":
		_begin_dig(job["tile"])
	else:
		_begin_collect(job["pickup"])


func notify_world_changed() -> void:
	if state == State.MOVE or state == State.DIG or state == State.COLLECT or state == State.RETURN:
		# Repath if the current destination became blocked.
		if state == State.DIG and cave.is_diggable(_dig_tile):
			_begin_dig(_dig_tile)
		elif state == State.COLLECT and _target_pickup and is_instance_valid(_target_pickup):
			_begin_collect(_target_pickup)
		elif state == State.RETURN:
			_begin_return()
		elif not _path.is_empty():
			var dest := cave.world_to_tile(_path[_path.size() - 1])
			_start_move_to_tile(dest, player_locked)


func _cancel_job() -> void:
	board.release_claim(self)
	_path.clear()
	_dig_tile = Vector2i(-1, -1)
	_target_pickup = null
	_dig_left = 0.0
	state = State.IDLE


func _begin_dig(tile: Vector2i) -> void:
	_dig_tile = tile
	var stand := cave.adjacent_open(tile, current_tile())
	if stand.x < 0:
		_fail_order()
		return
	state = State.DIG
	_start_move_to_tile(stand, player_locked)
	state = State.DIG


func _begin_collect(pickup: Pickup) -> void:
	if pickup == null or not is_instance_valid(pickup) or pickup.collected:
		_fail_order()
		return
	_target_pickup = pickup
	pickup.claimed_by = self
	state = State.COLLECT
	var dest := pickup.tile
	if cave.is_blocked(dest):
		dest = cave.nearest_open(dest)
	_start_move_to_tile(dest, player_locked)
	state = State.COLLECT


func _begin_return() -> void:
	state = State.RETURN
	var dest := cave.world_to_tile(store.global_position)
	if cave.is_blocked(dest):
		dest = cave.nearest_open(dest)
	_start_move_to_tile(dest, player_locked)
	state = State.RETURN


func _start_move_to_tile(tile: Vector2i, keep_lock: bool) -> void:
	player_locked = keep_lock
	if cave.is_blocked(tile):
		tile = cave.nearest_open(tile)
	var ids := cave.find_path(current_tile(), tile)
	_path.clear()
	for id in ids:
		_path.append(cave.tile_to_world(id) + Vector3(0, 0, 0))
	if _path.is_empty():
		if state == State.MOVE:
			_arrive()
		return
	if state != State.DIG and state != State.COLLECT and state != State.RETURN:
		state = State.MOVE


func _fail_order() -> void:
	player_locked = false
	state = State.IDLE
	board.release_claim(self)


func _process(delta: float) -> void:
	_bob += delta
	if _body:
		_body.position.y = 0.72 + (0.03 * sin(_bob * 8.0) if _is_walking() else 0.0)
	if Game.mission_won:
		return
	if _is_walking():
		_follow_path(delta)
		return
	match state:
		State.DIG:
			_tick_dig(delta)
		State.COLLECT:
			_tick_collect()
		State.RETURN:
			_tick_return()
		State.IDLE:
			if carrying != "":
				_begin_return()


func _is_walking() -> bool:
	return not _path.is_empty()


func _follow_path(delta: float) -> void:
	var target: Vector3 = _path[0]
	var pos := global_position
	var flat := Vector3(target.x, pos.y, target.z)
	var offset := flat - pos
	offset.y = 0
	var dist := offset.length()
	if dist < 0.12:
		global_position = Vector3(target.x, 0.0, target.z)
		_path.remove_at(0)
		if _path.is_empty():
			_arrive()
		return
	var step := minf(_speed * delta, dist)
	var dir := offset.normalized()
	global_position += dir * step
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)


func _arrive() -> void:
	match state:
		State.MOVE:
			state = State.IDLE
			player_locked = false
		State.DIG:
			if cave.world_to_tile(global_position) == _dig_tile or not cave.is_diggable(_dig_tile):
				if not cave.is_diggable(_dig_tile):
					_finish_dig_success_or_abort()
				else:
					_dig_left = cave.dig_time(_dig_tile)
			else:
				_dig_left = cave.dig_time(_dig_tile)
		State.COLLECT:
			_tick_collect()
		State.RETURN:
			_tick_return()


func _tick_dig(delta: float) -> void:
	if not cave.is_diggable(_dig_tile):
		_finish_dig_success_or_abort()
		return
	# Must stand next to the wall.
	var here := current_tile()
	var delta_tile := _dig_tile - here
	if absi(delta_tile.x) > 1 or absi(delta_tile.y) > 1:
		_begin_dig(_dig_tile)
		return
	_dig_left -= delta
	if _body:
		_body.rotation.x = 0.25 * sin(_bob * 14.0)
	if _dig_left <= 0.0:
		if _body:
			_body.rotation.x = 0.0
		cave.dig_tile(_dig_tile)
		_finish_dig_success_or_abort()


func _finish_dig_success_or_abort() -> void:
	board.complete_job_for(self)
	_dig_tile = Vector2i(-1, -1)
	state = State.IDLE
	player_locked = false
	if carrying != "":
		_begin_return()


func _tick_collect() -> void:
	if _target_pickup == null or not is_instance_valid(_target_pickup) or _target_pickup.collected:
		board.complete_job_for(self)
		state = State.IDLE
		player_locked = false
		return
	var dist := Vector2(global_position.x - _target_pickup.global_position.x, global_position.z - _target_pickup.global_position.z).length()
	if dist > 0.85:
		_begin_collect(_target_pickup)
		return
	carrying = _target_pickup.kind
	_target_pickup.collected = true
	_target_pickup.queue_free()
	_target_pickup = null
	_show_carry()
	board.complete_job_for(self)
	player_locked = false
	_begin_return()


func _tick_return() -> void:
	if store.is_in_drop_range(global_position):
		if carrying == "ore":
			Game.add_ore(1)
		elif carrying == "crystal":
			Game.add_crystal(1)
		carrying = ""
		_show_carry()
		state = State.IDLE
		player_locked = false
		return
	_begin_return()


func _show_carry() -> void:
	_carry_mesh.visible = carrying != ""
	if carrying == "":
		return
	if carrying == "ore":
		_carry_mesh.mesh = RockFactory.ore_mesh()
		_carry_mesh.material_override = RockFactory.material_for("ore_vein")
	else:
		_carry_mesh.mesh = RockFactory.crystal_mesh()
		_carry_mesh.material_override = RockFactory.material_for("crystal_glow")
