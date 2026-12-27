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
	_build_visual()


func _build_visual() -> void:
	_body = MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.55, 0.7, 0.4)
	_body.mesh = body_mesh
	_body.position = Vector3(0, 0.55, 0)
	add_child(_body)

	_head = MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.38, 0.38, 0.38)
	_head.mesh = head_mesh
	_head.position = Vector3(0, 1.08, 0)
	add_child(_head)

	var helmet := MeshInstance3D.new()
	var helm_mesh := BoxMesh.new()
	helm_mesh.size = Vector3(0.44, 0.16, 0.44)
	helmet.mesh = helm_mesh
	helmet.position = Vector3(0, 1.28, 0)
	var helm_mat := StandardMaterial3D.new()
	helm_mat.albedo_color = Color(0.9, 0.25, 0.15)
	helmet.material_override = helm_mat
	add_child(helmet)

	_carry_mesh = MeshInstance3D.new()
	var carry_box := BoxMesh.new()
	carry_box.size = Vector3(0.28, 0.28, 0.28)
	_carry_mesh.mesh = carry_box
	_carry_mesh.position = Vector3(0.0, 1.45, 0.28)
	_carry_mesh.visible = false
	add_child(_carry_mesh)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.5
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.08, 0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.4, 1.0, 0.45)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.2, 0.8, 0.3)
	ring_mat.emission_energy_multiplier = 0.4
	_ring.material_override = ring_mat
	_ring.visible = false
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.92, 0.7)
	_light.light_energy = 1.15
	_light.omni_range = 6.5
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.4, 0)
	add_child(_light)

	_apply_selection_look()


func set_selected(value: bool) -> void:
	selected = value
	_apply_selection_look()


func _apply_selection_look() -> void:
	var mat := BrickFactory.miner_material(selected)
	_body.material_override = mat
	_head.material_override = mat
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
		_body.position.y = 0.55 + (0.04 * sin(_bob * 8.0) if _is_walking() else 0.0)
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
	var mat := StandardMaterial3D.new()
	if carrying == "ore":
		mat.albedo_color = Color(0.95, 0.62, 0.12)
	else:
		mat.albedo_color = Color(0.35, 0.9, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.7, 0.95)
		mat.emission_energy_multiplier = 0.7
	_carry_mesh.material_override = mat
