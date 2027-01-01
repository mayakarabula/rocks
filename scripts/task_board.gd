class_name TaskBoard
extends Node

## Job queue for idle miners. Direct player orders bypass this board.

signal jobs_changed

var cave: CaveWorld
var jobs: Array[Dictionary] = []
var _next_id: int = 1


func setup(p_cave: CaveWorld) -> void:
	cave = p_cave
	cave.pickup_spawned.connect(_on_pickup_spawned)
	cave.tile_dug.connect(_on_tile_dug)
	cave.tile_blocked.connect(_on_tile_blocked)


func enqueue_build(tile: Vector2i) -> void:
	if cave.yard == null or not cave.yard.is_site(tile):
		return
	if _has_build(tile):
		return
	jobs.append({
		"id": _next_id,
		"kind": "build",
		"tile": tile,
		"pickup": null,
		"claimed_by": null,
	})
	_next_id += 1
	jobs_changed.emit()


func enqueue_dig(tile: Vector2i) -> void:
	if not cave.is_mineable_now(tile):
		return
	if _has_dig(tile):
		return
	jobs.append({
		"id": _next_id,
		"kind": "dig",
		"tile": tile,
		"pickup": null,
		"claimed_by": null,
	})
	_next_id += 1
	jobs_changed.emit()


func _on_pickup_spawned(pickup: Node3D) -> void:
	jobs.append({
		"id": _next_id,
		"kind": pickup.job_kind(),
		"tile": pickup.tile,
		"pickup": pickup,
		"claimed_by": null,
	})
	_next_id += 1
	jobs_changed.emit()


func _on_tile_dug(tile: Vector2i, _previous: String) -> void:
	_remove_digs_at(tile)


func _on_tile_blocked(tile: Vector2i) -> void:
	_remove_digs_at(tile)
	# Drop unreachable collect jobs targeting this tile; miners will repath later.
	for i in range(jobs.size() - 1, -1, -1):
		var kind := str(jobs[i]["kind"])
		if jobs[i]["tile"] == tile and (kind.begins_with("collect") or kind == "build"):
			jobs.remove_at(i)
	jobs_changed.emit()


func _has_build(tile: Vector2i) -> bool:
	for job in jobs:
		if job["kind"] == "build" and job["tile"] == tile:
			return true
	return false


func _has_dig(tile: Vector2i) -> bool:
	for job in jobs:
		if job["kind"] == "dig" and job["tile"] == tile:
			return true
	return false


func _remove_digs_at(tile: Vector2i) -> void:
	var changed := false
	for i in range(jobs.size() - 1, -1, -1):
		if jobs[i]["kind"] == "dig" and jobs[i]["tile"] == tile:
			jobs.remove_at(i)
			changed = true
	if changed:
		jobs_changed.emit()


func release_claim(miner: Node) -> void:
	for job in jobs:
		if job["claimed_by"] == miner:
			job["claimed_by"] = null


func drop_pickup_job(pickup: Node) -> void:
	var changed := false
	for i in range(jobs.size() - 1, -1, -1):
		if jobs[i]["pickup"] == pickup:
			jobs.remove_at(i)
			changed = true
	if changed:
		jobs_changed.emit()


func complete_job_for(miner: Node) -> void:
	for i in range(jobs.size() - 1, -1, -1):
		if jobs[i]["claimed_by"] == miner:
			jobs.remove_at(i)
			jobs_changed.emit()
			return


func claim_best_job(miner: Node3D) -> Dictionary:
	release_claim(miner)
	var from_tile := cave.world_to_tile(miner.global_position)
	var best: Dictionary = {}
	var best_rank := 99
	var best_dist := 1_000_000
	for job in jobs:
		if job["claimed_by"] != null:
			continue
		if miner.has_method("accepts_job") and not miner.accepts_job(str(job["kind"])):
			continue
		if job["kind"] == "dig" and not cave.is_diggable(job["tile"]):
			continue
		if job["kind"] == "build" and (cave.yard == null or not cave.yard.is_site(job["tile"])):
			continue
		if str(job["kind"]).begins_with("collect"):
			var pickup = job["pickup"]
			if pickup == null or not is_instance_valid(pickup) or pickup.collected:
				continue
		if not _reachable(from_tile, job, miner):
			continue
		var rank := Game.priority_rank(job["kind"])
		var dist := absi(from_tile.x - job["tile"].x) + absi(from_tile.y - job["tile"].y)
		if rank < best_rank or (rank == best_rank and dist < best_dist):
			best_rank = rank
			best_dist = dist
			best = job
	if best.is_empty():
		_cleanup_stale()
		return {}
	best["claimed_by"] = miner
	return best


func _reachable(from_tile: Vector2i, job: Dictionary, miner: Node3D) -> bool:
	if job["kind"] == "dig":
		return cave.is_reachable_stand(from_tile, job["tile"])
	var tile: Vector2i = job["tile"]
	if cave.is_blocked(tile):
		tile = cave.nearest_open(tile)
	if tile.x < 0:
		return false
	var flying: bool = miner.has_method("can_fly") and miner.can_fly()
	return not cave.find_path(from_tile, tile, false, flying).is_empty()


func _cleanup_stale() -> void:
	var changed := false
	for i in range(jobs.size() - 1, -1, -1):
		var job: Dictionary = jobs[i]
		if job["kind"] == "dig" and not cave.is_diggable(job["tile"]):
			jobs.remove_at(i)
			changed = true
		elif job["kind"] == "build" and (cave.yard == null or not cave.yard.is_site(job["tile"])):
			jobs.remove_at(i)
			changed = true
		elif str(job["kind"]).begins_with("collect"):
			var pickup = job["pickup"]
			if pickup == null or not is_instance_valid(pickup) or pickup.collected:
				jobs.remove_at(i)
				changed = true
	if changed:
		jobs_changed.emit()
