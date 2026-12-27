class_name CaveWorld
extends Node3D

signal tile_dug(tile: Vector2i, previous: String)
signal tile_blocked(tile: Vector2i)
signal pickup_spawned(pickup: Node3D)

const WALL_GLYPHS := {
	"#": "loose",
	"H": "hard",
	"S": "solid",
	"O": "ore",
	"C": "crystal",
	"L": "unstable",
	"R": "rubble",
}

const DIG_TIMES := {
	"loose": 1.35,
	"hard": 3.1,
	"ore": 1.8,
	"crystal": 1.8,
	"unstable": 1.5,
}

var level: LevelData
var astar := AStarGrid2D.new()
var tile_size: float = 2.0

var _wall_nodes: Dictionary = {} # Vector2i -> MeshInstance3D
var _floor_nodes: Dictionary = {}
var _pickups_root: Node3D
var _base_center: Vector3 = Vector3.ZERO


func setup(p_level: LevelData, pickups_root: Node3D) -> void:
	level = p_level
	tile_size = level.tile_size
	_pickups_root = pickups_root
	_build_pathfinding()
	_build_visuals()
	_compute_base_center()


func _build_pathfinding() -> void:
	astar.region = Rect2i(0, 0, level.width, level.height)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			astar.set_point_solid(tile, is_blocked(tile))


func _build_visuals() -> void:
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			_spawn_tile_visual(tile)


func _spawn_tile_visual(tile: Vector2i) -> void:
	var glyph := level.glyph(tile)
	if glyph == ".":
		_add_floor(tile, "base_floor" if tile in level.base_tiles else "floor")
	else:
		_add_wall(tile, WALL_GLYPHS.get(glyph, "loose"))
		# Hidden floor under walls so dug tiles already have a ground mesh ready.
		_add_floor(tile, "floor")
		_floor_nodes[tile].visible = false


func _add_floor(tile: Vector2i, kind: String) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BrickFactory.floor_mesh()
	mi.material_override = BrickFactory.material_for(kind)
	mi.position = tile_to_world(tile) + Vector3(0, 0.09, 0)
	add_child(mi)
	_floor_nodes[tile] = mi


func _add_wall(tile: Vector2i, kind: String) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BrickFactory.brick_mesh()
	mi.material_override = BrickFactory.material_for(kind)
	mi.position = tile_to_world(tile) + Vector3(0, 0.18 + 0.775, 0)
	mi.set_meta("kind", kind)
	add_child(mi)
	_wall_nodes[tile] = mi


func _compute_base_center() -> void:
	if level.base_tiles.is_empty():
		_base_center = tile_to_world(Vector2i(level.width / 2, level.height / 2))
		return
	var acc := Vector3.ZERO
	for t in level.base_tiles:
		acc += tile_to_world(t)
	_base_center = acc / float(level.base_tiles.size())


func tile_to_world(tile: Vector2i) -> Vector3:
	return Vector3((float(tile.x) + 0.5) * tile_size, 0.0, (float(tile.y) + 0.5) * tile_size)


func world_to_tile(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / tile_size)), int(floor(pos.z / tile_size)))


func is_blocked(tile: Vector2i) -> bool:
	if not level.in_bounds(tile):
		return true
	return level.glyph(tile) != "."


func is_diggable(tile: Vector2i) -> bool:
	if not level.in_bounds(tile):
		return false
	var glyph := level.glyph(tile)
	return glyph in ["#", "H", "O", "C", "L"]


func wall_kind(tile: Vector2i) -> String:
	if not level.in_bounds(tile):
		return ""
	return WALL_GLYPHS.get(level.glyph(tile), "")


func dig_time(tile: Vector2i) -> float:
	return float(DIG_TIMES.get(wall_kind(tile), 1.5))


func base_center() -> Vector3:
	return _base_center


func find_path(from_tile: Vector2i, to_tile: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not level.in_bounds(from_tile) or not level.in_bounds(to_tile):
		return result
	if is_blocked(to_tile):
		return result
	var start := from_tile
	if is_blocked(start):
		start = nearest_open(from_tile)
		if start.x < 0:
			return result
	var ids: Array[Vector2i] = astar.get_id_path(start, to_tile)
	for id in ids:
		result.append(id)
	return result


func nearest_open(tile: Vector2i) -> Vector2i:
	if level.in_bounds(tile) and not is_blocked(tile):
		return tile
	var best := Vector2i(-1, -1)
	var best_d := 1_000_000
	for y in level.height:
		for x in level.width:
			var t := Vector2i(x, y)
			if is_blocked(t):
				continue
			var d := absi(t.x - tile.x) + absi(t.y - tile.y)
			if d < best_d:
				best_d = d
				best = t
	return best


func adjacent_open(tile: Vector2i, from_tile: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var n: Vector2i = tile + d
		if level.in_bounds(n) and not is_blocked(n):
			options.append(n)
	if options.is_empty():
		return Vector2i(-1, -1)
	var best: Vector2i = options[0]
	var best_d := 1_000_000
	for n in options:
		var path := find_path(from_tile, n)
		if path.is_empty():
			continue
		if path.size() < best_d:
			best_d = path.size()
			best = n
	if best_d == 1_000_000:
		return Vector2i(-1, -1)
	return best


func is_reachable_stand(from_tile: Vector2i, wall: Vector2i) -> bool:
	return adjacent_open(wall, from_tile).x >= 0


func dig_tile(tile: Vector2i) -> void:
	if not is_diggable(tile):
		return
	var previous := level.glyph(tile)
	level.set_glyph(tile, ".")
	astar.set_point_solid(tile, false)
	if _wall_nodes.has(tile):
		_wall_nodes[tile].queue_free()
		_wall_nodes.erase(tile)
	if _floor_nodes.has(tile):
		_floor_nodes[tile].visible = true
	tile_dug.emit(tile, previous)
	if previous == "O":
		_spawn_pickup(tile, "ore")
	elif previous == "C":
		_spawn_pickup(tile, "crystal")


func collapse_tile(tile: Vector2i) -> void:
	if not level.in_bounds(tile):
		return
	if level.glyph(tile) == "S":
		return
	var was_open := level.glyph(tile) == "."
	level.set_glyph(tile, "R")
	astar.set_point_solid(tile, true)
	if _wall_nodes.has(tile):
		_wall_nodes[tile].queue_free()
		_wall_nodes.erase(tile)
	_add_wall(tile, "rubble")
	if _floor_nodes.has(tile):
		_floor_nodes[tile].visible = was_open
	if was_open:
		tile_blocked.emit(tile)


func rumble_tile(tile: Vector2i, on: bool) -> void:
	if _wall_nodes.has(tile):
		var node: MeshInstance3D = _wall_nodes[tile]
		node.material_override = BrickFactory.material_for("unstable" if on else wall_kind(tile))
		if on:
			node.position.y += 0.04


func _spawn_pickup(tile: Vector2i, kind: String) -> void:
	var pickup := Pickup.new()
	pickup.setup(kind, tile, tile_to_world(tile) + Vector3(0, 0.45, 0))
	_pickups_root.add_child(pickup)
	pickup_spawned.emit(pickup)


func wall_node(tile: Vector2i) -> MeshInstance3D:
	return _wall_nodes.get(tile, null)
