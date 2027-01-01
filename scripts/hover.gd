class_name Hover
extends Miner

## Flying sled a miner can mount. It stays parked until a miner is aboard, then
## flies over floor and water, collects ore and crystals, and carries them home.
## Walls and buildings still block it. It does not dig or build.

const HOVER_Y := 0.96

var driver: Miner = null


func setup(p_cave: CaveWorld, p_store: ToolStore, p_board: TaskBoard, world_pos: Vector3, variant: int = 0) -> void:
	super.setup(p_cave, p_store, p_board, world_pos, variant)
	scale = Vector3.ONE * 1.08
	_speed = 5.8
	_lift()
	if _rig and _rig.has_method("place_ring"):
		_rig.place_ring(HOVER_Y / scale.y)
	if _name_label:
		_name_label.position.y = _name_height()


func display_name() -> String:
	if unit_name != "":
		return unit_name
	return "Hover"


func _name_height() -> float:
	return 1.55


func _build_visual() -> void:
	_rig = HoverRig.new()
	_rig.name = "Rig"
	add_child(_rig)
	_rig.build(HOVER_Y / maxf(scale.y, 0.001))
	_apply_selection_look()


func body_radius() -> float:
	return 1.18


func can_fly() -> bool:
	return true


func can_dig() -> bool:
	return false


func can_build() -> bool:
	return false


func accepts_job(kind: String) -> bool:
	return driver != null and kind.begins_with("collect")


func can_flock() -> bool:
	return false


func order_dig(_tile: Vector2i) -> void:
	pass


func order_build(_tile: Vector2i) -> void:
	pass


func order_move(tile: Vector2i) -> void:
	if driver == null:
		return
	super.order_move(tile)


func order_collect(pickup: Pickup) -> void:
	if driver == null:
		return
	super.order_collect(pickup)


func order_gather(_tile: Vector2i, _arrive_radius: float = 2.4) -> void:
	return


func try_mount(miner: Miner) -> bool:
	if driver != null or miner == null or miner is Hauler or miner.riding != null:
		return false
	driver = miner
	miner.begin_ride(self)
	seat_driver()
	return true


func dismount() -> Miner:
	if driver == null:
		return null
	var miner := driver
	driver = null
	var side := global_position + global_transform.basis.x * 1.35
	side.y = 0.0
	if cave != null and (cave.walk_blocked(cave.world_to_tile(side)) or cave.building_push(side, miner.body_radius(), store).length() > 0.001):
		var open := cave.nearest_walkable(current_tile())
		side = cave.tile_to_world(open) if open.x >= 0 else global_position
		side.y = 0.0
	miner.end_ride(side)
	miner.keep_clear()
	_path.clear()
	state = State.IDLE
	player_locked = false
	holding_position = false
	_lift()
	return miner


func seat_driver() -> void:
	if driver == null or not is_instance_valid(driver):
		driver = null
		return
	driver.global_position = global_position
	driver.rotation = rotation


func _process(delta: float) -> void:
	_lift()
	super._process(delta)
	_lift()
	seat_driver()


func _start_move_to_tile(tile: Vector2i, keep_lock: bool) -> void:
	super._start_move_to_tile(tile, keep_lock)
	if _path.is_empty() or cave == null:
		return
	var dest := cave.world_to_tile(_path[_path.size() - 1])
	if _line_open(current_tile(), dest):
		var goal := cave.tile_to_world(dest)
		goal.y = HOVER_Y
		_path.clear()
		_path.append(goal)
		return
	for i in _path.size():
		_path[i].y = HOVER_Y


func _follow_path(delta: float) -> void:
	if _point_in_building(_path[0]):
		if _path.size() > 1:
			_path.remove_at(0)
			return
		_path.clear()
		_arrive()
		return
	var target: Vector3 = _path[0]
	var pos := global_position
	var offset := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	var dist := offset.length()
	if dist < 0.12:
		global_position = Vector3(target.x, HOVER_Y, target.z)
		_path.remove_at(0)
		if _path.is_empty():
			_arrive()
		return
	var step := minf(_speed * _move_scale() * delta, dist)
	var dir := offset.normalized()
	_step_clear(dir, step)
	global_position.y = HOVER_Y
	keep_clear()
	global_position.y = HOVER_Y
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)


func _lift() -> void:
	if absf(global_position.y - HOVER_Y) > 0.001:
		global_position.y = HOVER_Y


func _line_open(from_tile: Vector2i, to_tile: Vector2i) -> bool:
	var start := cave.tile_to_world(from_tile)
	var goal := cave.tile_to_world(to_tile)
	var span := Vector2(goal.x - start.x, goal.z - start.z).length()
	var steps := maxi(1, int(ceil(span / 0.35)))
	for i in range(steps + 1):
		var point := start.lerp(goal, float(i) / float(steps))
		if cave.fly_blocked(cave.world_to_tile(point)):
			return false
	return true
