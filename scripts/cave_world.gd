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

const ROOF_Y := 2.55
const RUBBLE_Y := 1.05

var level: LevelData
var astar := AStarGrid2D.new()
var tile_size: float = 2.0

var _pickups_root: Node3D
var _base_center: Vector3 = Vector3.ZERO
var terrain: CaveTerrain
var clutter: CaveClutter
var _detail_root: Node3D
var _marker_root: Node3D
var _queued_digs: Array[Vector2i] = []
var _rumble_on: bool = false


func setup(p_level: LevelData, pickups_root: Node3D) -> void:
	level = p_level
	tile_size = level.tile_size
	_pickups_root = pickups_root
	_detail_root = Node3D.new()
	_detail_root.name = "SeamDetails"
	add_child(_detail_root)
	_marker_root = Node3D.new()
	_marker_root.name = "DigMarkers"
	add_child(_marker_root)
	_build_pathfinding()
	_compute_base_center()
	terrain = CaveTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.setup(self)
	clutter = CaveClutter.new()
	clutter.name = "Clutter"
	add_child(clutter)
	clutter.setup(self, terrain)
	_rebuild_seam_details()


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


func _rebuild_seam_details() -> void:
	for child in _detail_root.get_children():
		child.queue_free()
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			var kind := wall_kind(tile)
			if kind != "ore" and kind != "crystal":
				continue
			for dir in CaveTerrain.SIDES:
				if not is_blocked(tile - dir):
					_grow_seam(tile - dir, dir, kind)


## Crystals or ore lumps set into the face that `dir` points at.
func _grow_seam(open_tile: Vector2i, dir: Vector2i, kind: String) -> void:
	var crystal := kind == "crystal"
	var outward := Vector3(-dir.x, 0, -dir.y)
	for i in 3:
		var r := float(absi(hash(Vector4i(open_tile.x, open_tile.y, dir.x * 3 + dir.y, i))) % 1009) / 1009.0
		var depth: float = [0.05, 0.42, 0.16][i]
		var at := terrain.face_point(open_tile, dir, -0.6 + 0.6 * i + (r - 0.5) * 0.3, depth)
		var piece := MeshInstance3D.new()
		piece.mesh = RockFactory.crystal_mesh() if crystal else RockFactory.ore_mesh()
		piece.material_override = RockFactory.material_for("crystal_glow" if crystal else "ore_vein")
		# Crystals lean out of the wall; +Y is their growth axis.
		var up := (Vector3.UP + outward * (0.5 + r * 0.7)).normalized()
		var side := up.cross(outward).normalized()
		piece.basis = Basis(side, up, side.cross(up)).rotated(up, r * TAU).scaled(Vector3.ONE * (1.5 + r * 1.1 if crystal else 0.9 + r * 0.7))
		piece.position = at - Vector3(0, 0.06, 0)
		_detail_root.add_child(piece)
	# Every other face is lit: enough glow without exceeding the per-mesh light cap.
	if (open_tile.x + open_tile.y) % 2 == 0:
		var pos := terrain.face_point(open_tile, dir, 0.0, 0.0) + outward * 0.35
		pos.y = 1.0
		_add_seam_light(pos, Palette.ORANGE if crystal else Palette.AMBER, 1.5 if crystal else 0.9, 4.4)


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
		# A striped frame on top of the rock, clear of the uneven surface.
		for i in 4:
			var bar := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(1.5, 0.10, 0.18)
			bar.mesh = mesh
			bar.material_override = RockFactory.material_for("hazard")
			var turn := Basis.from_euler(Vector3(0, i * PI * 0.5, 0))
			bar.transform = Transform3D(turn, tile_to_world(tile) + Vector3(0, ROOF_Y + 0.16, 0) + turn * Vector3(0, 0, 0.66))
			_marker_root.add_child(bar)


## Steel decking laid around the Tool Store.
func is_base_deck(tile: Vector2i) -> bool:
	for base in level.base_tiles:
		if absi(tile.x - base.x) <= 1 and absi(tile.y - base.y) <= 1:
			return true
	return false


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
	terrain.rebuild_around(tile)
	clutter.on_tile_opened(tile)
	_rebuild_seam_details()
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
	_set_rumble(false)
	terrain.rebuild_around(tile)
	clutter.on_tile_blocked(tile)
	_rebuild_seam_details()
	_burst_debris(tile, kind if kind != "" else "rubble")
	if was_open:
		tile_blocked.emit(tile)


func rumble_tile(on: bool) -> void:
	if _rumble_on != on:
		_set_rumble(on)


## Unstable rock pulses while it is about to give way.
func _set_rumble(on: bool) -> void:
	_rumble_on = on
	RockFactory.material_for("unstable").emission_energy_multiplier = 1.6 if on else RockFactory.UNSTABLE_GLOW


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
	mat.albedo_color = RockFactory.tone(kind)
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
