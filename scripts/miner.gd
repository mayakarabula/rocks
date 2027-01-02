class_name Miner
extends Node3D

enum State { IDLE, MOVE, DIG, COLLECT, RETURN, BUILD }

var cave: CaveWorld
var store: ToolStore
var board: TaskBoard

var selected: bool = false
var player_locked: bool = false
## A player move leaves the robot where it was sent. Empty robots stay put.
var holding_position: bool = false
var carrying: String = ""
var unit_name: String = ""
var state: State = State.IDLE

var _path: Array[Vector3] = []
## Set while this miner is driving a quad or hover. The vehicle places the rider each frame.
var riding = null
var mount_target = null
var _speed: float = 4.4
var _dig_tile: Vector2i = Vector2i(-1, -1)
var _dig_left: float = 0.0
var _build_tile: Vector2i = Vector2i(-1, -1)
var _target_pickup: Pickup = null
## Held while sliding around a building, so the robot does not reverse every step.
var _slide_sign: float = 0.0
var _rig: Node
var _name_label: Label3D
var _variant: int = 0


func setup(p_cave: CaveWorld, p_store: ToolStore, p_board: TaskBoard, world_pos: Vector3, variant: int = 0) -> void:
	cave = p_cave
	store = p_store
	board = p_board
	_variant = variant
	position = world_pos + Vector3(0, 0.0, 0)
	# Keep miners small relative to the cave.
	scale = Vector3.ONE * 1.12
	_build_visual()
	_build_name()


func _build_visual() -> void:
	_rig = MinerRig.new()
	_rig.name = "Rig"
	add_child(_rig)
	_rig.build(_suit_color(), _variant * 100)
	_apply_selection_look()


func _suit_color() -> Color:
	return Palette.AMBER.lightened(0.22)


func display_name() -> String:
	if unit_name != "":
		return unit_name
	return "Miner %d" % (_variant + 1)


func _name_height() -> float:
	return 1.42


func _build_name() -> void:
	_name_label = Label3D.new()
	_name_label.name = "Name"
	_name_label.text = display_name()
	_name_label.font = load("res://assets/fonts/JetBrainsMono-Bold.ttf")
	_name_label.font_size = 48
	_name_label.pixel_size = 0.006
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position = Vector3(0, _name_height(), 0)
	_name_label.modulate = Palette.BONE
	_name_label.outline_modulate = Palette.BLACK
	_name_label.outline_size = 10
	_name_label.no_depth_test = true
	_name_label.layers = 1 | MinerRig.KEY_LIGHT_LAYER
	add_child(_name_label)


func set_selected(value: bool) -> void:
	selected = value
	_apply_selection_look()


func _apply_selection_look() -> void:
	if _rig:
		_rig.set_selected(selected)
	if _name_label:
		_name_label.modulate = Palette.ORANGE if selected else Palette.BONE


func current_tile() -> Vector2i:
	return cave.world_to_tile(global_position)


func dig_target() -> Vector2i:
	if state == State.DIG and cave != null and cave.is_diggable(_dig_tile):
		return _dig_tile
	return Vector2i(-1, -1)


func is_idle() -> bool:
	return state == State.IDLE and not player_locked and carrying == "" and riding == null


## Walking back to the stand. A job can interrupt this; a player move cannot.
func is_gathering() -> bool:
	return state == State.MOVE and not player_locked and not holding_position and carrying == ""


func order_move(tile: Vector2i) -> void:
	if riding != null:
		return
	_cancel_job()
	holding_position = true
	player_locked = true
	_start_move_to_tile(tile, false)


## Walk to a quad or hover and climb on when close enough. A hauler or drone cannot drive.
func order_mount(vehicle) -> void:
	if riding != null or vehicle == null or self is Hauler:
		return
	if not vehicle.has_method("try_mount"):
		return
	_cancel_job()
	mount_target = vehicle
	holding_position = true
	player_locked = true
	_start_move_to_tile(vehicle.current_tile(), true)


func begin_ride(vehicle) -> void:
	_cancel_job()
	riding = vehicle
	mount_target = null
	player_locked = true
	holding_position = true
	state = State.IDLE
	_path.clear()
	if _name_label:
		_name_label.visible = false
	# The seated pose is built on the vehicle's own seat points, so scales must match.
	scale = vehicle.scale
	if _rig and _rig.has_method("set_ride_points") and vehicle._rig:
		_rig.set_ride_points(vehicle._rig.ride_seat(), vehicle._rig.ride_peg(), vehicle._rig.ride_grip())
	set_selected(false)


func end_ride(world_pos: Vector3) -> void:
	riding = null
	mount_target = null
	player_locked = false
	holding_position = false
	state = State.IDLE
	_path.clear()
	global_position = world_pos
	scale = Vector3.ONE * 1.12
	if _name_label:
		_name_label.visible = true


## Walk back toward the stand without taking a player lock, so a job can interrupt.
## Stops short of the stand centre so the flock can keep robots spaced apart.
func order_gather(tile: Vector2i, arrive_radius: float = 2.4) -> void:
	if riding != null or player_locked or carrying != "" or holding_position:
		return
	if state != State.IDLE and state != State.MOVE:
		return
	var dest := cave.tile_to_world(tile)
	var flat := Vector2(global_position.x - dest.x, global_position.z - dest.z).length()
	if flat <= arrive_radius:
		if state == State.MOVE:
			_path.clear()
			state = State.IDLE
			player_locked = false
		return
	# Spacing can push a parked robot a little past the edge. Leave it there,
	# or the walk back and the push would trade it back and forth.
	if state == State.IDLE and flat <= arrive_radius + 0.6:
		return
	if state == State.MOVE and not _path.is_empty():
		var goal := cave.world_to_tile(_path[_path.size() - 1])
		if goal == tile:
			return
	_start_move_to_tile(tile, false)


func can_flock() -> bool:
	return state == State.IDLE and riding == null


## Room the body needs beside a building when parked.
func body_radius() -> float:
	return 0.92


## Slide away from nearby robots. Stay on open floor, sliding along a wall if needed.
func nudge_apart(step: Vector3) -> void:
	if cave == null or step.length() < 0.0001:
		return
	var height := global_position.y
	var next := global_position + Vector3(step.x, 0.0, step.z)
	next.y = height
	if _can_stand(next):
		global_position = next
		keep_clear()
		return
	# The store edge can block the direct step. Step onto open floor before sliding along the wall.
	var reach := maxf(step.length(), 0.2)
	var away := Vector3.ZERO
	if store != null:
		away = Vector3(global_position.x - store.global_position.x, 0.0, global_position.z - store.global_position.z)
	var open_step := Vector3(step.x, 0.0, step.z) + away
	if open_step.length() > 0.001:
		var outward := global_position + open_step.normalized() * reach
		outward.y = height
		if _can_stand(outward):
			global_position = outward
			keep_clear()
			return
	var slide_x := Vector3(global_position.x + step.x, height, global_position.z)
	if _can_stand(slide_x):
		global_position = slide_x
		keep_clear()
		return
	var slide_z := Vector3(global_position.x, height, global_position.z + step.z)
	if _can_stand(slide_z):
		global_position = slide_z
		keep_clear()
		return
	# Last resort: any clear direction that still opens a gap.
	var dirs: Array[Vector3] = [
		Vector3(step.x, 0.0, step.z),
		Vector3(-step.z, 0.0, step.x),
		Vector3(step.z, 0.0, -step.x),
		away,
		Vector3(step.x, 0.0, step.z) + away,
	]
	for dir in dirs:
		if dir.length() < 0.001:
			continue
		var escape := global_position + dir.normalized() * reach
		escape.y = height
		if _can_stand(escape):
			global_position = escape
			keep_clear()
			return


## Step out of the Tool Store and finished buildings. Paths stay walkable.
func keep_clear() -> void:
	if cave == null or riding != null:
		return
	# A miner has to stand on a site while building it.
	if state == State.BUILD:
		return
	var height := global_position.y
	for _i in 8:
		var push := cave.building_push(global_position, body_radius(), store)
		if push.length() < 0.001:
			return
		var options: Array[Vector3] = [
			Vector3(push.x, 0.0, push.z),
			Vector3(push.length(), 0.0, 0.0),
			Vector3(-push.length(), 0.0, 0.0),
			Vector3(0.0, 0.0, push.length()),
			Vector3(0.0, 0.0, -push.length()),
			Vector3(push.length(), 0.0, push.length()),
			Vector3(-push.length(), 0.0, push.length()),
			Vector3(push.length(), 0.0, -push.length()),
			Vector3(-push.length(), 0.0, -push.length()),
		]
		var moved := false
		for option in options:
			var next := global_position + option
			next.y = height
			if not _can_stand(next):
				continue
			global_position = next
			moved = true
			break
		if not moved:
			# The first push can still land inside. Take it only when nothing else is open.
			var fallback := global_position + Vector3(push.x, 0.0, push.z)
			fallback.y = height
			if _can_stand(fallback):
				global_position = fallback
			return


func can_fly() -> bool:
	return false


func _can_stand(world_pos: Vector3) -> bool:
	if cave == null:
		return false
	var tile := cave.world_to_tile(world_pos)
	if cave.is_blocked(tile):
		return false
	if not can_fly() and cave.is_water(tile):
		return false
	return state == State.BUILD or not _point_in_building(world_pos)


func _point_in_building(world_pos: Vector3) -> bool:
	if cave == null:
		return false
	return cave.building_push(world_pos, body_radius(), store).length() > 0.001


func set_name_lift(steps: int) -> void:
	if _name_label:
		_name_label.position.y = _name_height() + float(steps) * 0.32


func can_dig() -> bool:
	return true


func can_build() -> bool:
	return true


func accepts_job(kind: String) -> bool:
	return kind != ""


func order_dig(tile: Vector2i) -> void:
	if riding != null or not can_dig() or not cave.is_mineable_now(tile):
		return
	_cancel_job()
	player_locked = true
	_begin_dig(tile)


func order_collect(pickup: Pickup) -> void:
	if riding != null:
		return
	_cancel_job()
	player_locked = true
	_begin_collect(pickup)


func order_build(tile: Vector2i) -> void:
	if riding != null or not can_build() or cave.yard == null or not cave.yard.is_site(tile):
		return
	_cancel_job()
	player_locked = true
	_begin_build(tile)


func assign_job(job: Dictionary) -> void:
	if job.is_empty() or riding != null:
		return
	player_locked = false
	holding_position = false
	if not accepts_job(str(job["kind"])):
		return
	if job["kind"] == "dig":
		_begin_dig(job["tile"])
	elif job["kind"] == "build":
		_begin_build(job["tile"])
	else:
		_begin_collect(job["pickup"])


func notify_world_changed() -> void:
	if state == State.MOVE or state == State.DIG or state == State.COLLECT or state == State.RETURN or state == State.BUILD:
		# Repath if the current destination became blocked.
		if state == State.DIG and cave.is_diggable(_dig_tile):
			_begin_dig(_dig_tile)
		elif state == State.BUILD and cave.yard != null and cave.yard.is_site(_build_tile):
			_begin_build(_build_tile)
		elif state == State.BUILD:
			_finish_build()
		elif state == State.COLLECT and _target_pickup and is_instance_valid(_target_pickup):
			_begin_collect(_target_pickup)
		elif state == State.RETURN:
			_begin_return()
		elif not _path.is_empty():
			var dest := cave.world_to_tile(_path[_path.size() - 1])
			_start_move_to_tile(dest, player_locked)


func _cancel_job() -> void:
	board.release_claim(self)
	mount_target = null
	_path.clear()
	_dig_tile = Vector2i(-1, -1)
	_build_tile = Vector2i(-1, -1)
	_target_pickup = null
	_dig_left = 0.0
	state = State.IDLE
	holding_position = false
	if cave:
		cave.clear_dig_progress(self)


func _begin_dig(tile: Vector2i) -> void:
	_dig_tile = tile
	var stand := cave.adjacent_open(tile, current_tile())
	if stand.x < 0:
		_fail_order()
		return
	state = State.DIG
	_start_move_to_tile(stand, player_locked)
	state = State.DIG


func _begin_build(tile: Vector2i) -> void:
	if cave.yard == null or not cave.yard.is_site(tile):
		_fail_order()
		return
	_build_tile = tile
	state = State.BUILD
	_start_move_to_tile(tile, player_locked)
	state = State.BUILD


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
	var dest := _drop_tile()
	_start_move_to_tile(dest, player_locked)
	state = State.RETURN


## Nearest floor beside the Tool Store where this robot can stand and unload.
func _drop_tile() -> Vector2i:
	var origin := cave.world_to_tile(store.global_position)
	var best := Vector2i(-1, -1)
	var best_d := 1_000_000.0
	for radius in range(1, 7):
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var tile := Vector2i(x, y)
				if not _stand_tile_clear(tile):
					continue
				var pos := cave.tile_to_world(tile)
				if not store.is_in_drop_range(pos):
					continue
				var d := Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
				if d < best_d:
					best_d = d
					best = tile
		if best.x >= 0:
			return best
	return _clear_tile(origin)


func _start_move_to_tile(tile: Vector2i, keep_lock: bool) -> void:
	player_locked = keep_lock
	if cave.is_blocked(tile) or (not can_fly() and cave.is_water(tile)):
		tile = cave.nearest_flyable(tile) if can_fly() else cave.nearest_walkable(tile)
	# Walk up to a building, not through it. A build order still stands on its site.
	if state != State.BUILD and (_tile_blocked(tile) or _point_in_building(cave.tile_to_world(tile))):
		tile = _clear_tile(tile)
	var ids := cave.find_path(current_tile(), tile, state == State.BUILD, can_fly())
	_path.clear()
	for id in ids:
		_path.append(cave.tile_to_world(id) + Vector3(0, 0, 0))
	if _path.is_empty():
		if state == State.MOVE:
			_arrive()
		return
	if state != State.DIG and state != State.COLLECT and state != State.RETURN and state != State.BUILD:
		state = State.MOVE


func _fail_order() -> void:
	player_locked = false
	holding_position = false
	state = State.IDLE
	board.release_claim(self)


func _process(delta: float) -> void:
	if riding != null:
		if _rig:
			_rig.tick(delta, "ride", 1.0)
		if is_instance_valid(riding):
			riding.seat_driver()
		return
	if _rig:
		_rig.tick(delta, _pose_name(), _move_scale() if _is_walking() else 1.0)
	if Game.mission_locked():
		keep_clear()
		return
	if mount_target != null:
		_tick_mount(delta)
		keep_clear()
		return
	if _is_walking():
		_follow_path(delta)
		keep_clear()
		# Unload as soon as the store is in reach, even if the path ends beside the wall.
		if state == State.RETURN and carrying != "" and store.is_in_drop_range(global_position):
			_tick_return()
		return
	match state:
		State.DIG:
			_tick_dig(delta)
		State.BUILD:
			_tick_build(delta)
		State.COLLECT:
			_tick_collect()
		State.RETURN:
			_tick_return()
		State.IDLE:
			if carrying != "" and not player_locked:
				_begin_return()
	keep_clear()


func _pose_name() -> String:
	if _is_walking():
		return "walk" if carrying == "" else "carry"
	if state == State.DIG and _dig_left > 0.0:
		return "dig"
	if state == State.BUILD:
		return "dig"
	return "idle"


func _is_walking() -> bool:
	return not _path.is_empty()


func _move_scale() -> float:
	if cave == null or cave.yard == null:
		return 1.0
	return cave.yard.move_scale(current_tile())


func _follow_path(delta: float) -> void:
	# Tile centres beside a building can sit inside the keep-out. Skip those points.
	if state != State.BUILD and _point_in_building(_path[0]):
		if _path.size() > 1:
			_path.remove_at(0)
			return
		_path.clear()
		_arrive()
		return
	var target: Vector3 = _path[0]
	var pos := global_position
	var flat := Vector3(target.x, pos.y, target.z)
	var offset := flat - pos
	offset.y = 0
	var dist := offset.length()
	if dist < 0.12:
		if state != State.BUILD and _point_in_building(flat):
			_path.remove_at(0)
			if _path.is_empty():
				_arrive()
			return
		global_position = Vector3(target.x, 0.0, target.z)
		_path.remove_at(0)
		if _path.is_empty():
			_arrive()
		return
	var step := minf(_speed * _move_scale() * delta, dist)
	var dir := offset.normalized()
	_step_clear(dir, step)
	keep_clear()
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)


## Walk toward the path, sliding around the Tool Store and finished buildings.
func _step_clear(dir: Vector3, step: float) -> void:
	var next := global_position + dir * step
	next.y = global_position.y
	if _can_stand(next) and (state == State.BUILD or not _point_in_building(next)):
		_slide_sign = 0.0
		global_position = next
		return
	var side := Vector3(-dir.z, 0.0, dir.x)
	if _slide_sign == 0.0:
		var goal := Vector3(_path[0].x, global_position.y, _path[0].z) if not _path.is_empty() else global_position
		var best_d := INF
		for sign in [1.0, -1.0]:
			var probe: Vector3 = global_position + side * sign * step
			probe.y = global_position.y
			if not _can_stand(probe) or (state != State.BUILD and _point_in_building(probe)):
				continue
			var d := Vector2(probe.x - goal.x, probe.z - goal.z).length()
			if d < best_d:
				best_d = d
				_slide_sign = sign
		if _slide_sign == 0.0:
			_slide_sign = 1.0
	for attempt in 2:
		var slide: Vector3 = global_position + side * _slide_sign * step
		slide.y = global_position.y
		var push := cave.building_push(slide, body_radius(), store)
		slide += Vector3(push.x, 0.0, push.z)
		if _can_stand(slide) and (state == State.BUILD or not _point_in_building(slide)):
			global_position = slide
			return
		_slide_sign = -_slide_sign


func _tick_mount(delta: float) -> void:
	if mount_target == null or not is_instance_valid(mount_target) or mount_target.driver != null:
		mount_target = null
		player_locked = false
		holding_position = false
		state = State.IDLE
		_path.clear()
		return
	var gap := Vector2(global_position.x - mount_target.global_position.x, global_position.z - mount_target.global_position.z).length()
	# Idle robots keep about 1.95 apart, so the climb-on range has to reach past that.
	if gap <= 2.4:
		var vehicle = mount_target
		mount_target = null
		vehicle.try_mount(self)
		return
	if _path.is_empty():
		var dest: Vector3 = mount_target.global_position
		var flat := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
		if current_tile() == mount_target.current_tile() and flat.length() > 0.05:
			var step := minf(_speed * delta, flat.length())
			var next := global_position + flat.normalized() * step
			next.y = 0.0
			if _can_stand(next):
				global_position = next
			look_at(Vector3(dest.x, global_position.y, dest.z), Vector3.UP)
			return
		_start_move_to_tile(mount_target.current_tile(), true)
		if _path.is_empty():
			return
	_follow_path(delta)


func _arrive() -> void:
	if mount_target != null:
		_tick_mount(get_process_delta_time())
		return
	match state:
		State.MOVE:
			state = State.IDLE
			player_locked = false
		State.BUILD:
			_tick_build(0.0)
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
	var total := cave.dig_time(_dig_tile)
	cave.note_dig_progress(self, _dig_tile, 1.0 - clampf(_dig_left / maxf(total, 0.001), 0.0, 1.0))
	var wall := cave.tile_to_world(_dig_tile)
	var face := Vector3(wall.x, global_position.y, wall.z)
	if face.distance_to(global_position) > 0.05:
		look_at(face, Vector3.UP)
	if _dig_left <= 0.0:
		cave.dig_tile(_dig_tile)
		_finish_dig_success_or_abort()


func _finish_dig_success_or_abort() -> void:
	board.complete_job_for(self)
	_dig_tile = Vector2i(-1, -1)
	state = State.IDLE
	player_locked = false
	cave.clear_dig_progress(self)
	if carrying != "":
		_begin_return()


func _tick_build(delta: float) -> void:
	if cave.yard == null or not cave.yard.is_site(_build_tile):
		_finish_build()
		return
	if current_tile() != _build_tile:
		_begin_build(_build_tile)
		return
	var site := cave.tile_to_world(_build_tile)
	var face := Vector3(site.x, global_position.y, site.z)
	if face.distance_to(global_position) > 0.05:
		look_at(face, Vector3.UP)
	if delta > 0.0:
		cave.yard.add_progress(_build_tile, delta)
	if cave.yard == null or not cave.yard.is_site(_build_tile):
		_finish_build()


func _finish_build() -> void:
	board.complete_job_for(self)
	_build_tile = Vector2i(-1, -1)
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
	if dist > _collect_reach():
		_begin_collect(_target_pickup)
		return
	carrying = _target_pickup.kind
	_target_pickup.collected = true
	board.drop_pickup_job(_target_pickup)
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


func _clear_tile(tile: Vector2i) -> Vector2i:
	if _stand_tile_clear(tile):
		return tile
	var best := Vector2i(-1, -1)
	var best_d := 1_000_000
	for y in cave.level.height:
		for x in cave.level.width:
			var candidate := Vector2i(x, y)
			if not _stand_tile_clear(candidate):
				continue
			var d := absi(candidate.x - tile.x) + absi(candidate.y - tile.y)
			if d < best_d:
				best_d = d
				best = candidate
	if best.x >= 0:
		return best
	return cave.nearest_flyable(tile) if can_fly() else cave.nearest_walkable(tile)


func _tile_blocked(tile: Vector2i) -> bool:
	if cave == null:
		return true
	return cave.fly_blocked(tile) if can_fly() else cave.walk_blocked(tile)


func _stand_tile_clear(tile: Vector2i) -> bool:
	if _tile_blocked(tile):
		return false
	return not _point_in_building(cave.tile_to_world(tile))


## A pickup beside a building can sit on floor the robot has to stop short of.
func _collect_reach() -> float:
	if _target_pickup != null and cave != null and _tile_blocked(_target_pickup.tile):
		return 2.45
	return 0.85


func _show_carry() -> void:
	if _rig:
		_rig.show_carry(carrying)
