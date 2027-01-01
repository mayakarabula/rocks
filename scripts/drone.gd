class_name Drone
extends Hauler

## Small flying collector. It hovers above open floor, flies to ore and crystals,
## and carries them to the Tool Store. Walls still block it. It does not dig or build.

const HOVER := 1.18


func setup(p_cave: CaveWorld, p_store: ToolStore, p_board: TaskBoard, world_pos: Vector3, variant: int = 0) -> void:
	super.setup(p_cave, p_store, p_board, world_pos, variant)
	scale = Vector3.ONE * 1.05
	_speed = 5.4
	_lift()
	if _rig and _rig.has_method("place_ring"):
		_rig.place_ring(HOVER / scale.y)
	if _name_label:
		_name_label.position.y = _name_height()


func display_name() -> String:
	if unit_name != "":
		return unit_name
	return "Drone"


func can_fly() -> bool:
	return true


func body_radius() -> float:
	return 0.90


func _name_height() -> float:
	return 1.05


func _build_visual() -> void:
	_rig = DroneRig.new()
	_rig.name = "Rig"
	add_child(_rig)
	_rig.build(HOVER / maxf(scale.y, 0.001))
	_apply_selection_look()


func _process(delta: float) -> void:
	_lift()
	super._process(delta)
	_lift()


func _start_move_to_tile(tile: Vector2i, keep_lock: bool) -> void:
	super._start_move_to_tile(tile, keep_lock)
	if _path.is_empty() or cave == null:
		return
	var dest := cave.world_to_tile(_path[_path.size() - 1])
	if _line_open(current_tile(), dest):
		var goal := cave.tile_to_world(dest)
		goal.y = HOVER
		_path.clear()
		_path.append(goal)
		return
	for i in _path.size():
		_path[i].y = HOVER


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
		global_position = Vector3(target.x, HOVER, target.z)
		_path.remove_at(0)
		if _path.is_empty():
			_arrive()
		return
	var step := minf(_speed * _move_scale() * delta, dist)
	var dir := offset.normalized()
	_step_clear(dir, step)
	global_position.y = HOVER
	keep_clear()
	global_position.y = HOVER
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)


func _lift() -> void:
	if absf(global_position.y - HOVER) > 0.001:
		global_position.y = HOVER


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
