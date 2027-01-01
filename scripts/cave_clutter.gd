class_name CaveClutter
extends Node3D

## Mining clutter: crates, drums, tools, cables, work lights and loose stone.
## Everything is decoration. It never blocks paths, and it stays out of the tile
## centres that miners walk through. Placement is seeded by tile, so a level
## always looks the same. Each chunk merges into one mesh plus one glow mesh.

const BIG := ["crates", "drums", "spool", "terminal", "cart", "bottles"]
const SMALL := ["pickaxe", "shovel", "toolbox", "hose", "bits", "jerrycan", "planks", "hard_hat"]

var cave: CaveWorld
var terrain: CaveTerrain

## tile -> Array of { kind, pos, yaw, seed, support }. `support` is the wall tile
## an item hangs on, or (-1, -1) when it stands on the floor.
var _items: Dictionary = {}
var _chunks: Dictionary = {}
var _pending: Array[Vector2i] = []
## Work lights wait here until their room is opened. Each entry is a corner tile.
var _waiting_lights: Array[Vector2i] = []

const OIL := Palette.SLATE
const NO_SUPPORT := Vector2i(-1, -1)


func setup(p_cave: CaveWorld, p_terrain: CaveTerrain) -> void:
	cave = p_cave
	terrain = p_terrain
	_dress_rooms()
	_lay_track()
	for chunk in terrain.all_chunks():
		_rebuild_chunk(chunk)


func item_count() -> int:
	var total := 0
	for tile in _items:
		total += (_items[tile] as Array).size()
	return total


func on_tile_opened(tile: Vector2i) -> void:
	_drop_supported_by(tile)
	var roll := _rand(tile, 3)
	if roll < 0.30:
		_add(tile, "stones", _side_spot(tile, 4), 5)
	elif roll < 0.42:
		_add(tile, "bits", _side_spot(tile, 4), 5)
	_light_explored_rooms()
	_refresh(tile)


func on_tile_blocked(tile: Vector2i) -> void:
	_items.erase(tile)
	_refresh(tile)


func _refresh(tile: Vector2i) -> void:
	for chunk in terrain.chunks_around(tile):
		if not _pending.has(chunk):
			_pending.append(chunk)


func _process(_delta: float) -> void:
	if not _pending.is_empty():
		_rebuild_chunk(_pending.pop_front())


func _drop_supported_by(wall: Vector2i) -> void:
	for tile in _items:
		_items[tile] = (_items[tile] as Array).filter(func(item): return item["support"] != wall)


func _dress_rooms() -> void:
	var seen: Dictionary = {}
	var big_index := 0
	for y in cave.level.height:
		for x in cave.level.width:
			var start := Vector2i(x, y)
			if cave.is_blocked(start) or seen.has(start):
				continue
			var room := _flood(start, seen)
			var corners: Array[Vector2i] = []
			for tile in room:
				if _corner_dir(tile) != Vector2i.ZERO and not cave.is_base_deck(tile):
					corners.append(tile)
			# The back corner comes first, so its work light faces the default camera.
			corners.sort_custom(func(a, b): return _corner_rank(a) < _corner_rank(b))
			var explored := _room_explored(room)
			for i in corners.size():
				# The first corner is kept for the work light, which waits until the room is opened.
				if i == 0 and not explored:
					_waiting_lights.append(corners[i])
					continue
				var kind := "work_light"
				if i > 0:
					kind = BIG[big_index % BIG.size()]
					big_index += 1
				var dir := _corner_dir(corners[i])
				# Large items keep clear of the walkway through the tile centre.
				var spot := Vector3(dir.x, 0, dir.y) * 0.52
				_add(corners[i], kind, spot, 2, atan2(-dir.x, -dir.y) + (_rand(corners[i], 6) - 0.5) * 0.5)
			for tile in room:
				if not corners.has(tile):
					_dress_tile(tile)
				_hang_on_walls(tile)


## A short haulage line from the deck to the nearest wall on the +X side, ending
## in a loaded cart.
func _lay_track() -> void:
	if cave.level.base_tiles.is_empty():
		return
	var tile: Vector2i = cave.level.base_tiles[0]
	while cave.level.in_bounds(tile) and cave.is_base_deck(tile):
		tile.x += 1
	var last := NO_SUPPORT
	while not cave.is_blocked(tile) and not cave.is_water(tile):
		_items.erase(tile)
		_add(tile, "rails", Vector3.ZERO, 5, 0.0)
		last = tile
		tile.x += 1
	if last != NO_SUPPORT:
		_add(last, "cart", Vector3(0.30, 0.04, 0), 5, 0.0)


func _corner_rank(tile: Vector2i) -> float:
	return _rand(tile, 1) - (1.0 if _corner_dir(tile) == Vector2i(-1, -1) else 0.0)


func _dress_tile(tile: Vector2i) -> void:
	if cave.is_base_deck(tile) or cave.is_water(tile):
		return
	var roll := _rand(tile, 3)
	if _rock_sides(tile).is_empty():
		if roll < 0.22:
			_add(tile, "oil", _side_spot(tile, 4), 5)
		elif roll < 0.42:
			_add(tile, "stones", _side_spot(tile, 4), 5)
		return
	if roll < 0.62:
		_add(tile, SMALL[int(_rand(tile, 7) * SMALL.size()) % SMALL.size()], _side_spot(tile, 4), 5)
	elif roll < 0.80:
		_add(tile, "stones", _side_spot(tile, 4), 5)


## Cables and steel props go on the walls that face the default camera.
func _hang_on_walls(tile: Vector2i) -> void:
	if cave.is_water(tile):
		return
	for dir in [Vector2i(0, -1), Vector2i(-1, 0)]:
		var wall: Vector2i = tile + dir
		if not cave.is_blocked(wall) or cave.wall_kind(wall) in ["ore", "crystal"]:
			continue
		var yaw := atan2(-dir.x, -dir.y)
		var edge := Vector3(dir.x, 0, dir.y) * (cave.tile_size * 0.5)
		_add(tile, "cable", edge, 8, yaw, wall)
		if (tile.x + tile.y) % 2 == 0:
			_add(tile, "steel_prop", edge * 0.93, 9, yaw, wall)


func _add(tile: Vector2i, kind: String, offset: Vector3, salt: int, yaw := INF, support := NO_SUPPORT) -> void:
	if not _items.has(tile):
		_items[tile] = []
	(_items[tile] as Array).append({
		"kind": kind,
		"pos": cave.tile_to_world(tile) + offset + Vector3(0, CaveTerrain.FLOOR_Y, 0),
		"yaw": _rand(tile, salt) * TAU if is_inf(yaw) else yaw,
		"seed": int(_rand(tile, salt + 20) * 9999.0),
		"support": support,
	})


## A spot in one quadrant of the tile, towards a wall when there is one.
func _side_spot(tile: Vector2i, salt: int) -> Vector3:
	var spot := Vector3(
		0.62 if _rand(tile, salt) < 0.5 else -0.62, 0,
		0.62 if _rand(tile, salt + 1) < 0.5 else -0.62)
	var sides := _rock_sides(tile)
	if not sides.is_empty():
		var dir := sides[int(_rand(tile, salt + 2) * sides.size()) % sides.size()]
		if dir.x != 0:
			spot.x = 0.62 * dir.x
		else:
			spot.z = 0.62 * dir.y
	return spot


func _rock_sides(tile: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dir in CaveTerrain.SIDES:
		if cave.is_blocked(tile + dir):
			result.append(dir)
	return result


## Diagonal towards the first corner formed by two walls, or zero.
func _corner_dir(tile: Vector2i) -> Vector2i:
	for dir in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		if cave.is_blocked(tile + Vector2i(dir.x, 0)) and cave.is_blocked(tile + Vector2i(0, dir.y)):
			return dir
	return Vector2i.ZERO


func _room_explored(room: Array[Vector2i]) -> bool:
	for tile in room:
		if cave.is_explored(tile):
			return true
	return false


## Work lights appear only after the crew opens that cave.
func _light_explored_rooms() -> void:
	var still_waiting: Array[Vector2i] = []
	for corner in _waiting_lights:
		if not cave.is_explored(corner):
			still_waiting.append(corner)
			continue
		var dir := _corner_dir(corner)
		var spot := Vector3(dir.x, 0, dir.y) * 0.52
		_add(corner, "work_light", spot, 2, atan2(-dir.x, -dir.y) + (_rand(corner, 6) - 0.5) * 0.5)
		_refresh(corner)
	_waiting_lights = still_waiting


func _flood(start: Vector2i, seen: Dictionary) -> Array[Vector2i]:
	var room: Array[Vector2i] = [start]
	seen[start] = true
	var i := 0
	while i < room.size():
		for dir in CaveTerrain.SIDES:
			var next := room[i] + dir
			if not seen.has(next) and not cave.is_blocked(next):
				seen[next] = true
				room.append(next)
		i += 1
	return room


func _rand(tile: Vector2i, salt: int) -> float:
	return float(absi(hash(Vector3i(tile.x, tile.y, salt * 7919))) % 10007) / 10007.0


func _rebuild_chunk(chunk: Vector2i) -> void:
	if _chunks.has(chunk):
		(_chunks[chunk] as Node3D).queue_free()
	var root := Node3D.new()
	add_child(root)
	_chunks[chunk] = root
	var body := BodyMesh.new(chunk.x * 31 + chunk.y)
	body.grime = 1.7
	var glow := BodyMesh.new()
	glow.grime = 0.0
	var size := CaveTerrain.CHUNK
	for y in range(chunk.y * size, mini((chunk.y + 1) * size, cave.level.height)):
		for x in range(chunk.x * size, mini((chunk.x + 1) * size, cave.level.width)):
			var tile := Vector2i(x, y)
			if cave.is_blocked(tile) or cave.is_water(tile):
				continue
			_scree(body, tile)
			for item in _items.get(tile, []):
				var turn := Basis.from_euler(Vector3(0, item["yaw"], 0))
				var place := Transform3D(turn.scaled(Vector3.ONE * _scale_of(item["kind"])), item["pos"])
				body.place = place
				glow.place = place
				_draw_item(item["kind"], body, glow, int(item["seed"]))
				if item["kind"] == "work_light":
					_add_light(root, place * Vector3(0, 1.12, 0.30))
	_commit(root, body, MinerRig.worn_material())
	_commit(root, glow, RockFactory.material_for("glow"))


## Slightly oversized, so clutter still reads at the default zoom.
func _scale_of(kind: String) -> float:
	if kind in ["cable", "steel_prop", "rails"]:
		return 1.0
	return 1.35 if kind in SMALL else 1.2


func _commit(root: Node3D, body: BodyMesh, material: Material) -> void:
	if body.triangle_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = body.commit()
	mi.material_override = material
	root.add_child(mi)


func _add_light(root: Node3D, pos: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.35)
	light.light_energy = 3.0
	light.omni_range = 6.5
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.position = pos
	root.add_child(light)


## Broken stone along the foot of every wall, tinted like the wall above it.
func _scree(m: BodyMesh, tile: Vector2i) -> void:
	m.place = Transform3D.IDENTITY
	for s in CaveTerrain.SIDES.size():
		var dir := CaveTerrain.SIDES[s]
		if not cave.is_blocked(tile + dir):
			continue
		var tone := RockFactory.tone(cave.wall_kind(tile + dir))
		for i in 4:
			var r := _rand(tile, 40 + s * 10 + i)
			var r2 := _rand(tile, 90 + s * 10 + i)
			if r2 < 0.25:
				continue
			var along := Vector3(-dir.y, 0, dir.x) * ((i + r) / 4.0 * 2.0 - 1.0)
			var out := Vector3(dir.x, 0, dir.y) * (1.0 - 0.16 * r2)
			var width := 0.09 + 0.17 * r * r2
			_stone(m, cave.tile_to_world(tile) + along + out, width, tone, r * TAU)


func _stone(m: BodyMesh, pos: Vector3, size: float, color: Color, spin: float) -> void:
	var squash := 0.65 + 0.35 * sin(spin * 5.0)
	m.box(pos + Vector3(0, size * 0.28, 0), Vector3(size * 1.25, size * squash, size), color, 0.25,
		Basis.from_euler(Vector3(sin(spin * 3.0) * 0.5, spin, cos(spin * 2.0) * 0.45)))


func _draw_item(kind: String, m: BodyMesh, glow: BodyMesh, item_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = item_seed
	match kind:
		"crates":
			_crate(m, Vector3(0.05, 0, 0), 0.50, 0.0, Palette.GUNMETAL.lerp(Palette.CONCRETE, 0.35))
			_crate(m, Vector3(-0.02, 0.45, 0.02), 0.36, 0.35, _leather())
			_crate(m, Vector3(-0.42, 0, 0.14), 0.30, -0.3, Palette.ORANGE_DIM)
		"drums":
			_drum(m, Transform3D(Basis.IDENTITY, Vector3(0.12, 0, -0.08)), Palette.ORANGE_DIM)
			_drum(m, Transform3D(Basis.IDENTITY, Vector3(-0.32, 0, -0.02)), Palette.GUNMETAL.lerp(Palette.GRAY, 0.5))
			_drum(m, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.5, 0)), Vector3(0.10, 0.19, 0.18)), Palette.CONCRETE)
			m.disc(Vector3(0.05, 0.014, 0.45), 0.34, OIL)
		"cart":
			_cart(m, rng)
		"spool":
			_spool(m)
		"bottles":
			for i in 3:
				var x := (i - 1) * 0.20
				var tone: Color = [Palette.CONCRETE, Palette.ORANGE_DIM, Palette.GRAY][i]
				m.loft([[0.86, 0.022, 0.022, x, 0], [0.76, 0.030, 0.030, x, 0], [0.68, 0.085, 0.085, x, 0], [0.0, 0.088, 0.088, x, 0]], tone, 0.05, 0.5, 7, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
			m.box(Vector3(0, 0.44, 0.0), Vector3(0.62, 0.05, 0.20), Palette.BLACK, 0.1)
		"terminal":
			_terminal(m, glow)
		"work_light":
			_work_light(m, glow)
		"pickaxe":
			m.tube([Vector3(-0.32, 0.03, 0), Vector3(0.30, 0.05, 0)], 0.020, _leather())
			m.tube([Vector3(0.22, 0.03, -0.22), Vector3(0.31, 0.06, 0), Vector3(0.22, 0.03, 0.22)], 0.028, Palette.CONCRETE)
		"shovel":
			m.tube([Vector3(-0.38, 0.03, 0), Vector3(0.16, 0.04, 0)], 0.018, _leather())
			m.box(Vector3(0.28, 0.035, 0), Vector3(0.26, 0.018, 0.19), Palette.GRAY, 0.35, Basis.from_euler(Vector3(0, 0, 0.12)))
			m.box(Vector3(-0.39, 0.03, 0), Vector3(0.03, 0.03, 0.13), Palette.BLACK, 0.1)
		"toolbox":
			m.box(Vector3(0, 0.095, 0), Vector3(0.38, 0.19, 0.19), Palette.ORANGE_DIM, 0.3)
			m.box(Vector3(0, 0.198, 0), Vector3(0.40, 0.022, 0.21), Palette.GUNMETAL, 0.2)
			m.tube([Vector3(-0.11, 0.20, 0), Vector3(-0.09, 0.26, 0), Vector3(0.09, 0.26, 0), Vector3(0.11, 0.20, 0)], 0.012, Palette.BLACK)
			m.tube([Vector3(0.25, 0.022, 0.05), Vector3(0.36, 0.022, 0.24)], 0.016, Palette.CONCRETE)
		"hose":
			for ring in 2:
				var loop := []
				for i in 11:
					var a := TAU * i / 9.0
					var radius := 0.24 - 0.05 * ring + 0.02 * sin(a * 2.0)
					loop.append(Vector3(cos(a) * radius, 0.028 + 0.035 * ring, sin(a) * radius))
				m.tube(loop, 0.024, Palette.ORANGE_DIM if ring == 0 else Palette.ORANGE)
		"bits":
			for i in 3:
				var at := Vector3(rng.randf_range(-0.2, 0.2), 0.026, rng.randf_range(-0.2, 0.2))
				var dir := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
				m.tube([at, at + dir * 0.17], 0.026, Palette.CONCRETE if i > 0 else Palette.AMBER)
				m.tube([at + dir * 0.17, at + dir * 0.27], 0.012, Palette.GRAY)
			_stone(m, Vector3(0.12, 0, 0.18), 0.10, Palette.GRAY, 1.3)
		"jerrycan":
			m.box(Vector3(0, 0.17, 0), Vector3(0.25, 0.34, 0.12), Palette.GUNMETAL.lerp(Palette.ORANGE_DIM, 0.35), 0.35)
			m.box(Vector3(0, 0.17, 0), Vector3(0.17, 0.24, 0.135), Palette.GUNMETAL, 0.3)
			m.tube([Vector3(-0.08, 0.34, 0), Vector3(-0.06, 0.39, 0), Vector3(0.06, 0.39, 0)], 0.013, Palette.BLACK)
			m.disc(Vector3(0.16, 0.013, 0.10), 0.20, OIL)
		"planks":
			for i in 3:
				m.box(Vector3(0.02 * i, 0.022 + 0.040 * i, (i - 1) * 0.07), Vector3(0.78 - 0.1 * i, 0.036, 0.12), _leather().lerp(Palette.CONCRETE, 0.15 * i), 0.35, Basis.from_euler(Vector3(0, 0.16 * (i - 1), 0)))
		"hard_hat":
			m.loft([[0.150, 0.045, 0.055, 0, 0], [0.110, 0.105, 0.125, 0, 0], [0.020, 0.125, 0.150, 0, 0]], Palette.AMBER, 0.15, 0.5, 9, 0.0, Transform3D(Basis.from_euler(Vector3(0.12, 0, 0.18)), Vector3.ZERO), BodyMesh.TOP)
			m.loft([[0.030, 0.125, 0.150, 0, 0], [0.012, 0.155, 0.190, 0, 0.012]], Palette.AMBER.darkened(0.3), 0.2, 0.4, 9)
		"stones":
			for i in 6:
				_stone(m, Vector3(rng.randf_range(-0.28, 0.28), 0, rng.randf_range(-0.28, 0.28)), rng.randf_range(0.06, 0.20), Palette.GRAY.lerp(Palette.CONCRETE, rng.randf()), rng.randf() * TAU)
		"oil":
			m.disc(Vector3(0, 0.013, 0), 0.34, OIL)
			m.disc(Vector3(0.33, 0.012, 0.18), 0.13, OIL)
		"cable":
			# Ends sit at a fixed height, so runs join up from tile to tile.
			var line := []
			for i in 6:
				var t := i / 5.0
				line.append(Vector3(lerpf(-1.0, 1.0, t), 0.92 - 0.20 * sin(t * PI), 0.06))
			m.tube(line, 0.026, Palette.BLACK)
			m.box(Vector3(-1.0, 0.93, 0.03), Vector3(0.09, 0.12, 0.10), Palette.GRAY, 0.3)
		"steel_prop":
			_steel_prop(m)
		"rails":
			for i in 5:
				m.box(Vector3(-0.8 + 0.4 * i, 0.016, 0), Vector3(0.15, 0.032, 0.86), _leather(), 0.45)
			for z in [-0.28, 0.28]:
				m.box(Vector3(0, 0.055, z), Vector3(2.0, 0.05, 0.045), Palette.CONCRETE, 0.45)


func _leather() -> Color:
	return Palette.SLATE.lerp(Palette.AMBER, 0.45)


func _crate(m: BodyMesh, foot: Vector3, size: float, yaw: float, color: Color) -> void:
	var turn := Basis.from_euler(Vector3(0, yaw, 0))
	var center := foot + Vector3(0, size * 0.45, 0)
	m.box(center, Vector3(size, size * 0.9, size * 0.8), color, 0.25, turn)
	for x in [-0.32, 0.32]:
		m.box(center + turn * Vector3(size * x, 0, 0), Vector3(size * 0.10, size * 0.93, size * 0.85), color.darkened(0.45), 0.1, turn)
	m.box(center + turn * Vector3(0, size * 0.12, size * 0.405), Vector3(size * 0.34, size * 0.20, 0.012), Palette.ORANGE if color != Palette.ORANGE_DIM else Palette.BONE, 0.3, turn)


func _drum(m: BodyMesh, at: Transform3D, color: Color) -> void:
	m.loft([[0.56, 0.175, 0.175, 0, 0], [0.535, 0.19, 0.19, 0, 0], [0.0, 0.19, 0.19, 0, 0]], color, 0.05, 0.55, 9, 0.0, at, BodyMesh.BOTH)
	for y in [0.37, 0.18]:
		m.loft([[y + 0.014, 0.202, 0.202, 0, 0], [y - 0.014, 0.202, 0.202, 0, 0]], color.darkened(0.35), 0.1, 0.1, 9, 0.0, at)
	m.loft([[0.575, 0.03, 0.03, 0.09, 0], [0.555, 0.03, 0.03, 0.09, 0]], Palette.BLACK, 0, 0, 5, 0.0, at, BodyMesh.TOP)


func _cart(m: BodyMesh, rng: RandomNumberGenerator) -> void:
	for x in [-0.26, 0.26]:
		for z in [-0.23, 0.23]:
			m.loft([[0.03, 0.095, 0.095, 0, 0], [-0.03, 0.095, 0.095, 0, 0]], Palette.SLATE, 0.1, 0.1, 8, 0.0, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3(x, 0.100, z)), BodyMesh.BOTH)
	m.box(Vector3(0, 0.205, 0), Vector3(0.78, 0.06, 0.34), Palette.BLACK, 0.2)
	m.loft([[0.62, 0.44, 0.33, 0, 0], [0.24, 0.31, 0.22, 0, 0]], Palette.ORANGE_DIM, 0.15, 0.6, 8, 0.8)
	m.loft([[0.645, 0.46, 0.35, 0, 0], [0.595, 0.46, 0.35, 0, 0]], Palette.GUNMETAL, 0.1, 0.3, 8, 0.8)
	m.loft([[0.60, 0.42, 0.31, 0, 0], [0.59, 0.42, 0.31, 0, 0]], Palette.SLATE, 0.0, 0.0, 8, 0.8, Transform3D.IDENTITY, BodyMesh.TOP)
	for i in 8:
		_stone(m, Vector3(rng.randf_range(-0.28, 0.28), 0.58, rng.randf_range(-0.18, 0.18)), rng.randf_range(0.14, 0.24), Palette.AMBER if i % 3 == 0 else Palette.GRAY, rng.randf() * TAU)


func _spool(m: BodyMesh) -> void:
	var lay := Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3(0, 0.34, 0))
	for y in [-0.20, 0.17]:
		m.loft([[y + 0.03, 0.34, 0.34, 0, 0], [y, 0.34, 0.34, 0, 0]], _leather(), 0.2, 0.3, 10, 0.0, lay, BodyMesh.BOTH)
	m.loft([[0.17, 0.24, 0.24, 0, 0], [0.09, 0.26, 0.26, 0, 0], [0.0, 0.235, 0.235, 0, 0], [-0.09, 0.26, 0.26, 0, 0], [-0.17, 0.24, 0.24, 0, 0]], Palette.ORANGE, 0.25, 0.4, 9, 0.0, lay)
	m.tube([Vector3(0.05, 0.10, 0.22), Vector3(0.08, 0.026, 0.38), Vector3(0.30, 0.026, 0.46), Vector3(0.42, 0.026, 0.34)], 0.022, Palette.ORANGE)


func _terminal(m: BodyMesh, glow: BodyMesh) -> void:
	m.box(Vector3(0, 0.17, 0), Vector3(0.52, 0.34, 0.36), Palette.GUNMETAL, 0.3)
	m.box(Vector3(0, 0.395, 0.03), Vector3(0.50, 0.10, 0.36), Palette.BONE.lerp(Palette.CONCRETE, 0.5), 0.2)
	var tilt := Basis.from_euler(Vector3(-0.28, 0, 0))
	m.box(Vector3(0, 0.60, -0.12), Vector3(0.46, 0.34, 0.12), Palette.BONE.lerp(Palette.CONCRETE, 0.5), 0.25, tilt)
	m.box(Vector3(0, 0.61, -0.055), Vector3(0.38, 0.26, 0.02), Palette.BLACK, 0.0, tilt)
	for i in 4:
		var width: float = [0.26, 0.17, 0.29, 0.10][i]
		glow.box(Vector3(-0.15 + width * 0.5, 0.69 - i * 0.05, -0.066 + i * 0.0145), Vector3(width, 0.020, 0.012), Palette.AMBER if i != 2 else Palette.ORANGE, 0.0, tilt)
	for i in 3:
		m.box(Vector3(0, 0.45, 0.06 + i * 0.05), Vector3(0.38, 0.016, 0.034), Palette.SLATE, 0.0)
	# A tape left on the case.
	m.box(Vector3(0.19, 0.352, 0.24), Vector3(0.12, 0.022, 0.08), Palette.ORANGE, 0.2, Basis.from_euler(Vector3(0, 0.4, 0)))
	m.tube([Vector3(-0.26, 0.10, -0.05), Vector3(-0.40, 0.026, 0.05), Vector3(-0.46, 0.026, 0.30)], 0.018, Palette.BLACK)


func _work_light(m: BodyMesh, glow: BodyMesh) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		m.tube([Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.26), Vector3(0, 0.62, 0)], 0.018, Palette.GRAY)
	m.tube([Vector3(0, 0.55, 0), Vector3(0, 1.05, 0)], 0.022, Palette.CONCRETE)
	m.box(Vector3(0, 1.12, 0), Vector3(0.40, 0.20, 0.10), Palette.ORANGE_DIM, 0.25)
	for x in [-0.095, 0.095]:
		glow.box(Vector3(x, 1.12, 0.054), Vector3(0.145, 0.13, 0.012), Palette.AMBER.lerp(Palette.WHITE, 0.65), 0.0)
	m.tube([Vector3(0, 0.55, -0.03), Vector3(0.10, 0.05, -0.16), Vector3(0.34, 0.026, -0.10)], 0.014, Palette.BLACK)


func _steel_prop(m: BodyMesh) -> void:
	var steel := Palette.GRAY.lerp(Palette.ORANGE_DIM, 0.18)
	var lean := Basis.from_euler(Vector3(0.10, 0, 0))
	m.box(Vector3(0, 0.03, 0.14), Vector3(0.30, 0.06, 0.24), Palette.GUNMETAL, 0.4)
	m.box(Vector3(0, 0.95, 0.05), Vector3(0.05, 1.86, 0.13), steel, 0.35, lean)
	for z in [-0.065, 0.065]:
		m.box(Vector3(0, 0.95, 0.05) + lean * Vector3(0, 0, z), Vector3(0.16, 1.86, 0.022), steel, 0.35, lean)
	for i in 3:
		m.box(Vector3(0, 0.95, 0.05) + lean * Vector3(0, -0.12 + i * 0.13, 0.078), Vector3(0.155, 0.065, 0.006), Palette.ORANGE, 0.25, lean)
	m.box(Vector3(0, 1.90, -0.06), Vector3(0.34, 0.07, 0.30), Palette.GUNMETAL, 0.3)
