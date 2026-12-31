class_name Quad
extends Miner

## Four-wheel car with a small rear hauler bed. A miner can mount it and drive.
## The bed carries one ore lump or crystal back to the Tool Store. The quad does
## not dig or build, and it stays parked until a miner is aboard.

var driver: Miner = null


func setup(p_cave: CaveWorld, p_store: ToolStore, p_board: TaskBoard, world_pos: Vector3, variant: int = 0) -> void:
	super.setup(p_cave, p_store, p_board, world_pos, variant)
	scale = Vector3.ONE * 1.06
	_speed = 6.0
	if _name_label:
		_name_label.position.y = _name_height()


func display_name() -> String:
	if unit_name != "":
		return unit_name
	return "Quad"


func _name_height() -> float:
	return 1.80


func _build_visual() -> void:
	_rig = QuadRig.new()
	_rig.name = "Rig"
	add_child(_rig)
	_rig.build()
	_apply_selection_look()


func body_radius() -> float:
	return 1.32


func can_dig() -> bool:
	return false


func can_build() -> bool:
	return false


func accepts_job(kind: String) -> bool:
	# A mounted quad collects on its own, the same way the hauler does.
	return driver != null and kind.begins_with("collect")


func can_flock() -> bool:
	# A parked quad stays where it was left. Idle miners step away from it.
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
	# An empty quad stays parked. A driven quad stays where it stopped unless it is carrying.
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
	miner.end_ride(side)
	miner.keep_clear()
	_path.clear()
	state = State.IDLE
	player_locked = false
	holding_position = false
	return miner


func seat_driver() -> void:
	if driver == null or not is_instance_valid(driver):
		driver = null
		return
	driver.global_position = global_position
	driver.rotation = rotation


func _process(delta: float) -> void:
	super._process(delta)
	seat_driver()
