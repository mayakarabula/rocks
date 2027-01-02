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
## Widest robot body. A path tile has to be one every robot can stand on.
const WALK_RADIUS := 1.32

var level: LevelData
var astar := AStarGrid2D.new()
## Flying units use a second grid. Water is open to them and solid to walkers.
var air_astar := AStarGrid2D.new()
var tile_size: float = 2.0

var _pickups_root: Node3D
var _base_center: Vector3 = Vector3.ZERO
var terrain: CaveTerrain
var clutter: CaveClutter
var yard: BuildYard
var _detail_root: Node3D
var _marker_root: Node3D
var _queued_digs: Array[Vector2i] = []
var _rumble_on: bool = false
## Open tiles the crew can walk to from the base. Rebuilt when the cave changes.
var _explored: Dictionary = {}
## wall tile -> seam meshes and lights grown on its exposed faces
var _seams: Dictionary = {}
## miner -> {tile, amount}
var _dig_notes: Dictionary = {}
var _wear_shown: Dictionary = {}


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
	_refresh_explored()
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
	_setup_grid(astar)
	_setup_grid(air_astar)
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			astar.set_point_solid(tile, walk_blocked(tile))
			air_astar.set_point_solid(tile, fly_blocked(tile))


func _setup_grid(grid: AStarGrid2D) -> void:
	grid.region = Rect2i(0, 0, level.width, level.height)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()


func _rebuild_seam_details() -> void:
	for child in _detail_root.get_children():
		child.queue_free()
	_seams.clear()
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			var kind := wall_kind(tile)
			if kind != "ore" and kind != "crystal":
				continue
			for dir in CaveTerrain.SIDES:
				var open_tile := tile - dir
				# Sealed caves stay dark until the crew opens them.
				if not is_blocked(open_tile) and is_explored(open_tile):
					_grow_seam(open_tile, dir, kind)
	_apply_seam_wear()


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
		_remember_seam(open_tile + dir, piece)
	# Every other face is lit: enough glow without exceeding the per-mesh light cap.
	if (open_tile.x + open_tile.y) % 2 == 0:
		var pos := terrain.face_point(open_tile, dir, 0.0, 0.0) + outward * 0.35
		pos.y = 1.0
		_add_seam_light(pos, Palette.GREEN if crystal else Palette.AMBER, 1.5 if crystal else 0.9, 4.4, open_tile + dir)


func _add_seam_light(pos: Vector3, color: Color, energy: float, light_range: float, wall: Vector2i) -> void:
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = light_range
	glow.shadow_enabled = false
	glow.position = pos
	_detail_root.add_child(glow)
	_remember_seam(wall, glow)


func _remember_seam(wall: Vector2i, node: Node) -> void:
	if not _seams.has(wall):
		_seams[wall] = []
	_seams[wall].append(node)


func set_queued_digs(tiles: Array[Vector2i]) -> void:
	if _same_tiles(tiles, _queued_digs):
		return
	_queued_digs = tiles.duplicate()
	_rebuild_dig_markers()


func _same_tiles(a: Array[Vector2i], b: Array[Vector2i]) -> bool:
	if a.size() != b.size():
		return false
	for tile in a:
		if not b.has(tile):
			return false
	return true


func _rebuild_dig_markers() -> void:
	if _marker_root == null:
		return
	for child in _marker_root.get_children():
		child.queue_free()
	for tile in _queued_digs:
		if not is_mineable_now(tile):
			continue
		var mesh := terrain.selection_outline(tile)
		if mesh == null:
			continue
		var mark := MeshInstance3D.new()
		mark.mesh = mesh
		mark.material_override = RockFactory.material_for("select")
		_marker_root.add_child(mark)


## Called while a miner is drilling. The wall darkens with the deepest bite.
func note_dig_progress(miner: Object, tile: Vector2i, amount: float) -> void:
	_dig_notes[miner] = {"tile": tile, "amount": clampf(amount, 0.0, 1.0)}
	_refresh_wear()


func clear_dig_progress(miner: Object) -> void:
	if not _dig_notes.has(miner):
		return
	_dig_notes.erase(miner)
	_refresh_wear()


func _refresh_wear() -> void:
	var next: Dictionary = {}
	for miner in _dig_notes:
		var note: Dictionary = _dig_notes[miner]
		var tile: Vector2i = note["tile"]
		next[tile] = maxf(float(next.get(tile, 0.0)), float(note["amount"]))
	for tile in _wear_shown:
		if not next.has(tile):
			terrain.clear_wear(tile)
	for tile in next:
		terrain.set_wear(tile, float(next[tile]))
	_wear_shown = next
	_apply_seam_wear()


func _apply_seam_wear() -> void:
	for wall in _seams:
		var wear := float(_wear_shown.get(wall, 0.0))
		var factor := lerpf(1.0, 0.26, wear)
		for node in _seams[wall]:
			if node is MeshInstance3D:
				var piece := node as MeshInstance3D
				if wear <= 0.001:
					var kind := wall_kind(wall)
					piece.material_override = RockFactory.material_for("crystal_glow" if kind == "crystal" else "ore_vein")
				else:
					var mat := StandardMaterial3D.new()
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mat.vertex_color_use_as_albedo = true
					mat.vertex_color_is_srgb = true
					mat.albedo_color = Color(factor, factor, factor)
					if wall_kind(wall) != "crystal":
						mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
						mat.albedo_color = Palette.AMBER * factor
						mat.metallic = 0.55
						mat.roughness = 0.28
						mat.emission_enabled = true
						mat.emission = Palette.ORANGE * factor
						mat.emission_energy_multiplier = 0.95
					piece.material_override = mat
			elif node is OmniLight3D:
				var glow := node as OmniLight3D
				var base := 1.5 if wall_kind(wall) == "crystal" else 0.9
				glow.light_energy = base * factor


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
	var glyph := level.glyph(tile)
	return glyph != "." and glyph != "~"


## Standing water. Open space, but miners and ground vehicles cannot cross it.
func is_water(tile: Vector2i) -> bool:
	if level == null or not level.in_bounds(tile):
		return false
	return level.glyph(tile) == "~"


## Walls, water, plus floor a robot cannot stand on beside the Tool Store or a finished building.
func walk_blocked(tile: Vector2i) -> bool:
	if is_blocked(tile) or is_water(tile):
		return true
	if level == null:
		return true
	return building_push(tile_to_world(tile), WALK_RADIUS, null).length() > 0.001


## Walls and buildings. Flying units can cross water.
func fly_blocked(tile: Vector2i) -> bool:
	if is_blocked(tile):
		return true
	if level == null:
		return true
	return building_push(tile_to_world(tile), WALK_RADIUS, null).length() > 0.001


## Mark building tiles solid after the Tool Store or a yard building appears.
func refresh_walk_blocks() -> void:
	if level == null:
		return
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			astar.set_point_solid(tile, walk_blocked(tile))
			air_astar.set_point_solid(tile, fly_blocked(tile))


## Tiles covered by the Tool Store pad, plus any finished light or production bay.
func holds_building(tile: Vector2i) -> bool:
	var pos := tile_to_world(tile)
	var center := base_center()
	if absf(pos.x - center.x) < ToolStore.FOOTPRINT.x and absf(pos.z - center.z) < ToolStore.FOOTPRINT.y:
		return true
	return yard != null and yard.holds_building(tile)


## Flat push that moves a robot out of the Tool Store and finished buildings.
func building_push(world_pos: Vector3, radius: float, store: ToolStore) -> Vector3:
	var push := Vector3.ZERO
	if store != null:
		push += store.push_clear(world_pos, radius)
	else:
		push += _store_push(world_pos, radius)
	if yard != null:
		push += yard.push_clear(world_pos, radius)
	return push


## Same keep-out as the Tool Store, used before the store node is passed in.
func _store_push(world_pos: Vector3, radius: float) -> Vector3:
	var center := base_center()
	var x := world_pos.x - center.x
	var z := world_pos.z - center.z
	var half := ToolStore.FOOTPRINT + Vector2.ONE * (radius + ToolStore.CLEARANCE)
	var over := half - Vector2(absf(x), absf(z))
	if over.x <= 0.0 or over.y <= 0.0:
		return Vector3.ZERO
	if over.x < over.y:
		return Vector3(over.x if x >= 0.0 else -over.x, 0, 0)
	return Vector3(0, 0, over.y if z >= 0.0 else -over.y)


func is_diggable(tile: Vector2i) -> bool:
	if not level.in_bounds(tile):
		return false
	var glyph := level.glyph(tile)
	return glyph in ["#", "H", "O", "C", "L"]


## A wall can be mined only when it touches floor the crew can already reach.
func is_mineable_now(tile: Vector2i) -> bool:
	if not is_diggable(tile):
		return false
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var next: Vector2i = tile + d
		if _explored.has(next):
			return true
	return false


func is_explored(tile: Vector2i) -> bool:
	return _explored.has(tile)


## Used by the generator overview shot so the carved layout is visible.
func reveal_all() -> void:
	_explored.clear()
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			if not is_blocked(tile):
				_explored[tile] = true
	terrain.relight()
	clutter.refresh_all()
	_rebuild_seam_details()


func _refresh_explored() -> void:
	_explored.clear()
	var seeds: Array[Vector2i] = []
	for tile in level.base_tiles:
		if level.in_bounds(tile) and not is_blocked(tile):
			seeds.append(tile)
	if seeds.is_empty():
		var fallback := Vector2i(level.width / 2, level.height / 2)
		if level.in_bounds(fallback) and not is_blocked(fallback):
			seeds.append(fallback)
	var i := 0
	while i < seeds.size():
		var tile: Vector2i = seeds[i]
		i += 1
		if _explored.has(tile):
			continue
		_explored[tile] = true
		for dir in CaveTerrain.SIDES:
			var next: Vector2i = tile + dir
			if level.in_bounds(next) and not is_blocked(next) and not _explored.has(next):
				seeds.append(next)


func wall_kind(tile: Vector2i) -> String:
	if not level.in_bounds(tile):
		return ""
	return WALL_GLYPHS.get(level.glyph(tile), "")


func dig_time(tile: Vector2i) -> float:
	return float(DIG_TIMES.get(wall_kind(tile), 1.5))


func base_center() -> Vector3:
	return _base_center


func find_path(from_tile: Vector2i, to_tile: Vector2i, reach_site: bool = false, flying: bool = false) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not level.in_bounds(from_tile) or not level.in_bounds(to_tile):
		return result
	var grid := air_astar if flying else astar
	var blocked := fly_blocked(to_tile) if flying else walk_blocked(to_tile)
	var site_goal := reach_site and yard != null and yard.is_site(to_tile) and not is_blocked(to_tile)
	if blocked and not site_goal:
		return result
	var start := from_tile
	var opened_goal := false
	var start_blocked := fly_blocked(start) if flying else walk_blocked(start)
	if start_blocked:
		# The Tool Store keep-out can surround its own tile. Path from the nearest open floor.
		start = nearest_flyable(from_tile) if flying else nearest_walkable(from_tile)
		if start.x < 0:
			return result
	if site_goal and blocked:
		# A builder still has to reach an unfinished site beside a building.
		grid.set_point_solid(to_tile, false)
		opened_goal = true
	var ids: Array[Vector2i] = grid.get_id_path(start, to_tile)
	if opened_goal:
		grid.set_point_solid(to_tile, true)
	for id in ids:
		result.append(id)
	return result


## Nearest floor tile a robot can stand on, outside walls, water, and finished buildings.
func nearest_walkable(tile: Vector2i) -> Vector2i:
	return _nearest_clear(tile, false)


## Nearest tile a flying unit can occupy, including water.
func nearest_flyable(tile: Vector2i) -> Vector2i:
	return _nearest_clear(tile, true)


func _nearest_clear(tile: Vector2i, flying: bool) -> Vector2i:
	if level.in_bounds(tile) and not (fly_blocked(tile) if flying else walk_blocked(tile)):
		return tile
	var best := Vector2i(-1, -1)
	var best_d := 1_000_000
	for y in level.height:
		for x in level.width:
			var candidate := Vector2i(x, y)
			if flying:
				if fly_blocked(candidate):
					continue
			elif walk_blocked(candidate):
				continue
			var d := absi(candidate.x - tile.x) + absi(candidate.y - tile.y)
			if d < best_d:
				best_d = d
				best = candidate
	return best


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
		if level.in_bounds(n) and not is_blocked(n) and not is_water(n):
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
	astar.set_point_solid(tile, walk_blocked(tile))
	air_astar.set_point_solid(tile, fly_blocked(tile))
	_refresh_explored()
	terrain.clear_wear(tile)
	_wear_shown.erase(tile)
	terrain.rebuild_around(tile)
	terrain.relight()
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
	air_astar.set_point_solid(tile, true)
	_refresh_explored()
	_set_rumble(false)
	terrain.rebuild_around(tile)
	terrain.relight()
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


func pickup_at(tile: Vector2i) -> Pickup:
	if _pickups_root == null:
		return null
	for child in _pickups_root.get_children():
		var pickup := child as Pickup
		if pickup != null and not pickup.collected and pickup.tile == tile:
			return pickup
	return null


func _spawn_pickup(tile: Vector2i, kind: String) -> void:
	var pickup := Pickup.new()
	pickup.setup(kind, tile, tile_to_world(tile) + Vector3(0, 0.45, 0))
	_pickups_root.add_child(pickup)
	pickup_spawned.emit(pickup)
