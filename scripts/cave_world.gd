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

const WALL_KINDS := ["loose", "hard", "solid", "ore", "crystal", "unstable", "rubble"]
const ROOF_Y := 2.55
const FLOOR_Y := 0.0
const RUBBLE_Y := 1.05

var level: LevelData
var astar := AStarGrid2D.new()
var tile_size: float = 2.0

var _pickups_root: Node3D
var _base_center: Vector3 = Vector3.ZERO
var _terrain_root: Node3D
var _detail_root: Node3D
var _marker_root: Node3D
var _queued_digs: Array[Vector2i] = []
var _rumble_on: bool = false


func setup(p_level: LevelData, pickups_root: Node3D) -> void:
	level = p_level
	tile_size = level.tile_size
	_pickups_root = pickups_root
	_terrain_root = Node3D.new()
	_terrain_root.name = "Terrain"
	add_child(_terrain_root)
	_detail_root = Node3D.new()
	_detail_root.name = "SeamDetails"
	add_child(_detail_root)
	_marker_root = Node3D.new()
	_marker_root.name = "DigMarkers"
	add_child(_marker_root)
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
	rebuild_terrain()


func rebuild_terrain() -> void:
	for child in _terrain_root.get_children():
		child.queue_free()
	for child in _detail_root.get_children():
		child.queue_free()

	var floor_st := _begin_surface()
	var roof_st := _begin_surface()
	var wall_tools: Dictionary = {}
	for kind in WALL_KINDS:
		wall_tools[kind] = _begin_surface()

	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			if is_blocked(tile):
				_emit_wall_tile(tile, wall_tools, roof_st)
			else:
				_emit_floor_tile(tile, floor_st)

	_commit_surface(floor_st, "floor")
	_commit_surface(roof_st, "roof")
	for kind in WALL_KINDS:
		var mat_kind: String = kind
		if kind == "unstable" and _rumble_on:
			mat_kind = "unstable"
		_commit_surface(wall_tools[kind], mat_kind)
	_rebuild_seam_details()


func _begin_surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _commit_surface(st: SurfaceTool, kind: String) -> void:
	st.generate_normals()
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = RockFactory.material_for(kind)
	_terrain_root.add_child(mi)


func _emit_floor_tile(tile: Vector2i, st: SurfaceTool) -> void:
	var x0 := float(tile.x) * tile_size
	var z0 := float(tile.y) * tile_size
	var x1 := x0 + tile_size
	var z1 := z0 + tile_size
	var y := 0.02
	_quad(st, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1))


func _emit_wall_tile(tile: Vector2i, wall_tools: Dictionary, roof_st: SurfaceTool) -> void:
	var kind := wall_kind(tile)
	if kind == "":
		kind = "loose"
	var st: SurfaceTool = wall_tools.get(kind, wall_tools["loose"])
	var h00 := _corner_height(tile.x, tile.y)
	var h10 := _corner_height(tile.x + 1, tile.y)
	var h01 := _corner_height(tile.x, tile.y + 1)
	var h11 := _corner_height(tile.x + 1, tile.y + 1)
	var peak := RUBBLE_Y if kind == "rubble" else ROOF_Y
	if kind == "rubble":
		h00 = minf(h00, RUBBLE_Y)
		h10 = minf(h10, RUBBLE_Y)
		h01 = minf(h01, RUBBLE_Y)
		h11 = minf(h11, RUBBLE_Y)

	var x0 := float(tile.x) * tile_size
	var z0 := float(tile.y) * tile_size
	var x1 := x0 + tile_size
	var z1 := z0 + tile_size
	var c00 := Vector3(x0, h00, z0)
	var c10 := Vector3(x1, h10, z0)
	var c01 := Vector3(x0, h01, z1)
	var c11 := Vector3(x1, h11, z1)
	var center := Vector3((x0 + x1) * 0.5, peak, (z0 + z1) * 0.5)

	var flat_roof := kind != "rubble" and is_equal_approx(h00, ROOF_Y) and is_equal_approx(h10, ROOF_Y) and is_equal_approx(h01, ROOF_Y) and is_equal_approx(h11, ROOF_Y)
	if flat_roof:
		_quad(roof_st, c00, c10, c11, c01)
	else:
		_tri(st, center, c00, c10)
		_tri(st, center, c10, c11)
		_tri(st, center, c11, c01)
		_tri(st, center, c01, c00)

	# Vertical skirts where a neighbour is open floor, so carved tunnels read as solid rock.
	_skirt_if_open(st, tile + Vector2i(0, -1), c00, c10)
	_skirt_if_open(st, tile + Vector2i(1, 0), c10, c11)
	_skirt_if_open(st, tile + Vector2i(0, 1), c11, c01)
	_skirt_if_open(st, tile + Vector2i(-1, 0), c01, c00)


func _skirt_if_open(st: SurfaceTool, neighbour: Vector2i, a: Vector3, b: Vector3) -> void:
	if _tile_is_rock(neighbour):
		return
	var a0 := Vector3(a.x, FLOOR_Y, a.z)
	var b0 := Vector3(b.x, FLOOR_Y, b.z)
	if a.y <= FLOOR_Y + 0.01 and b.y <= FLOOR_Y + 0.01:
		return
	_quad(st, a0, a, b, b0)


func _rebuild_seam_details() -> void:
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			var kind := wall_kind(tile)
			if kind != "ore" and kind != "crystal":
				continue
			if not _tile_is_exposed(tile):
				continue
			var origin := tile_to_world(tile)
			if kind == "ore":
				for i in 3:
					var nugget := MeshInstance3D.new()
					nugget.mesh = RockFactory.ore_mesh()
					nugget.material_override = RockFactory.material_for("ore_vein")
					var ang := float((x * 3 + y + i * 2) % 8) * (TAU / 8.0)
					nugget.position = origin + Vector3(cos(ang) * 0.55, 0.7 + float(i) * 0.35, sin(ang) * 0.55)
					nugget.rotation = Vector3(0.2, ang, 0.15)
					nugget.scale = Vector3.ONE * 1.25
					_detail_root.add_child(nugget)
				_add_seam_light(origin + Vector3(0, 1.05, 0), Palette.AMBER, 0.85, 4.2)
			else:
				for i in 3:
					var shard := MeshInstance3D.new()
					shard.mesh = RockFactory.crystal_mesh()
					shard.material_override = RockFactory.material_for("crystal_glow")
					var ang := float((x * 5 + y + i * 3) % 8) * (TAU / 8.0)
					shard.position = origin + Vector3(cos(ang) * 0.48, 0.85 + float(i) * 0.28, sin(ang) * 0.48)
					shard.rotation = Vector3(0.4, ang, 0.2)
					shard.scale = Vector3.ONE * (1.45 + 0.16 * float(i))
					_detail_root.add_child(shard)
				_add_seam_light(origin + Vector3(0, 1.15, 0), Palette.ORANGE, 1.25, 4.8)


func _add_seam_light(pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = light_range
	glow.shadow_enabled = false
	glow.position = pos
	_detail_root.add_child(glow)


func set_queued_digs(tiles: Array[Vector2i]) -> void:
	_queued_digs = tiles.duplicate()
	_rebuild_dig_markers()


func _rebuild_dig_markers() -> void:
	if _marker_root == null:
		return
	for child in _marker_root.get_children():
		child.queue_free()
	for tile in _queued_digs:
		if not is_diggable(tile):
			continue
		var marker := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.15, 0.14, 1.15)
		marker.mesh = mesh
		marker.material_override = RockFactory.material_for("hazard")
		marker.position = tile_to_world(tile) + Vector3(0, 0.16, 0)
		_marker_root.add_child(marker)


func _tile_is_exposed(tile: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not _tile_is_rock(tile + d):
			return true
	return false


func _tile_is_rock(tile: Vector2i) -> bool:
	if not level.in_bounds(tile):
		return true
	return level.glyph(tile) != "."


func _corner_height(cx: int, cy: int) -> float:
	for oy in [-1, 0]:
		for ox in [-1, 0]:
			if not _tile_is_rock(Vector2i(cx + ox, cy + oy)):
				return FLOOR_Y
	return ROOF_Y


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(a.x, a.z) * 0.35)
	st.add_vertex(a)
	st.set_uv(Vector2(b.x, b.z) * 0.35)
	st.add_vertex(b)
	st.set_uv(Vector2(c.x, c.z) * 0.35)
	st.add_vertex(c)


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
	rebuild_terrain()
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
	rebuild_terrain()
	_burst_debris(tile, kind if kind != "" else "rubble")
	if was_open:
		tile_blocked.emit(tile)


func rumble_tile(tile: Vector2i, on: bool) -> void:
	if wall_kind(tile) != "unstable" and wall_kind(tile) != "loose":
		# Unstable walls keep glyph L until they collapse.
		pass
	if _rumble_on == on:
		return
	_rumble_on = on
	rebuild_terrain()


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
