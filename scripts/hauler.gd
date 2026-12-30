class_name Hauler
extends Miner

## Wheeled collector. It can be selected and moved, and it hauls ore and
## crystals back to the Tool Store. It does not dig or build.


func setup(p_cave: CaveWorld, p_store: ToolStore, p_board: TaskBoard, world_pos: Vector3, variant: int = 0) -> void:
	super.setup(p_cave, p_store, p_board, world_pos, variant)
	scale = Vector3.ONE * 1.18
	_speed = 3.6
	if _name_label:
		_name_label.position.y = _name_height()


func display_name() -> String:
	if unit_name != "":
		return unit_name
	return "Hauler"


func body_radius() -> float:
	return 0.80


func _name_height() -> float:
	return 1.50


func _build_visual() -> void:
	_rig = HaulerRig.new()
	_rig.name = "Rig"
	add_child(_rig)
	_rig.build()
	_apply_selection_look()


func can_dig() -> bool:
	return false


func can_build() -> bool:
	return false


func accepts_job(kind: String) -> bool:
	return kind.begins_with("collect")


func order_dig(_tile: Vector2i) -> void:
	pass


func order_build(_tile: Vector2i) -> void:
	pass


func assign_job(job: Dictionary) -> void:
	if job.is_empty() or not accepts_job(str(job.get("kind", ""))):
		return
	super.assign_job(job)
