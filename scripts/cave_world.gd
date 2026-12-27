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

var _wall_nodes: Dictionary = {} # Vector2i -> Node3D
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
		_add_floor(tile, "floor")
		_floor_nodes[tile].visible = false


func _add_floor(tile: Vector2i, kind: String) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = RockFactory.floor_mesh()
	mi.material_override = RockFactory.material_for(kind)
	mi.position = tile_to_world(tile) + Vector3(0, 0.08, 0)
	add_child(mi)
	_floor_nodes[tile] = mi


func _add_wall(tile: Vector2i, kind: String) -> void:
	var root := Node3D.new()
	root.position = tile_to_world(tile)
	var variant := RockFactory.variant_for(tile)
	var rock := MeshInstance3D.new()
	rock.name = "Rock"
	rock.mesh = RockFactory.rock_mesh(kind, variant)
	rock.material_override = RockFactory.material_for(kind)
	rock.position.y = 0.18 + _wall_half_height(kind)
	rock.rotation.y = RockFactory.yaw_for(tile)
	root.add_child(rock)
	if kind == "ore":
		_add_ore_veins(root, variant)
	elif kind == "crystal":
		_add_crystal_seams(root, variant)
	root.set_meta("kind", kind)
	add_child(root)
	_wall_nodes[tile] = root


func _wall_half_height(kind: String) -> float:
	match kind:
		"solid":
			return 1.04
		"hard":
			return 0.91
		"rubble":
			return 0.46
		"loose":
			return 0.76
		_:
			return 0.85


func _add_ore_veins(root: Node3D, variant: int) -> void:
	for i in 4:
		var nugget := MeshInstance3D.new()
		nugget.mesh = RockFactory.ore_mesh()
		nugget.material_override = RockFactory.material_for("ore_vein")
		var ang := float((variant + i * 3) % 12) * (TAU / 12.0)
		nugget.position = Vector3(cos(ang) * 0.78, 0.55 + float(i % 3) * 0.28, sin(ang) * 0.78)
		nugget.scale = Vector3.ONE * 1.35
		nugget.rotation = Vector3(0.3 * float(i), ang, 0.2)
		root.add_child(nugget)


func _add_crystal_seams(root: Node3D, variant: int) -> void:
	for i in 3:
		var shard := MeshInstance3D.new()
		shard.mesh = RockFactory.crystal_mesh()
		shard.material_override = RockFactory.material_for("crystal_glow")
		var ang := float((variant + i * 4) % 12) * (TAU / 12.0)
		shard.position = Vector3(cos(ang) * 0.62, 0.95 + float(i) * 0.16, sin(ang) * 0.62)
		shard.rotation = Vector3(0.45, ang, 0.2 * float(i - 1))
		shard.scale = Vector3.ONE * (1.35 + 0.18 * float(i))
		root.add_child(shard)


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
	var kind := wall_kind(tile)
	level.set_glyph(tile, ".")
	astar.set_point_solid(tile, false)
	if _wall_nodes.has(tile):
		_wall_nodes[tile].queue_free()
		_wall_nodes.erase(tile)
	if _floor_nodes.has(tile):
		_floor_nodes[tile].visible = true
	_burst_debris(tile, kind)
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
	var kind := wall_kind(tile)
	level.set_glyph(tile, "R")
	astar.set_point_solid(tile, true)
	if _wall_nodes.has(tile):
		_wall_nodes[tile].queue_free()
		_wall_nodes.erase(tile)
	_add_wall(tile, "rubble")
	if _floor_nodes.has(tile):
		_floor_nodes[tile].visible = was_open
	_burst_debris(tile, kind if kind != "" else "rubble")
	if was_open:
		tile_blocked.emit(tile)


func rumble_tile(tile: Vector2i, on: bool) -> void:
	if _wall_nodes.has(tile):
		var node: Node3D = _wall_nodes[tile]
		node.position.y = 0.05 if on else 0.0
		var rock := node.get_node_or_null("Rock") as MeshInstance3D
		if rock:
			rock.material_override = RockFactory.material_for("unstable" if on else wall_kind(tile))


func _burst_debris(tile: Vector2i, kind: String) -> void:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.amount = 12
	particles.lifetime = 0.55
	particles.explosiveness = 0.92
	particles.randomness = 0.4
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 70.0
	particles.initial_velocity_min = 1.4
	particles.initial_velocity_max = 3.2
	particles.gravity = Vector3(0, -6.5, 0)
	particles.scale_amount_min = 0.06
	particles.scale_amount_max = 0.14
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 0.08, 0.1)
	particles.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = RockFactory.material_for(kind if kind != "" else "loose").albedo_color
	mat.roughness = 0.9
	particles.material_override = mat
	particles.position = tile_to_world(tile) + Vector3(0, 0.9, 0)
	add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


func _spawn_pickup(tile: Vector2i, kind: String) -> void:
	var pickup := Pickup.new()
	pickup.setup(kind, tile, tile_to_world(tile) + Vector3(0, 0.45, 0))
	_pickups_root.add_child(pickup)
	pickup_spawned.emit(pickup)


func wall_node(tile: Vector2i) -> Node3D:
	return _wall_nodes.get(tile, null)
