class_name CaveGenerator
extends RefCounted

## Seeded cave layout for a first pass we can keep tuning.
## Rock starts solid-rimmed and loose. Rooms are carved apart so the crew has
## to dig between them. A river cuts a water channel, ore and crystals sit on
## cavern walls, and the Tool Store starts in its own sealed pocket.

const WIDTH := 32
const HEIGHT := 32
const CRYSTAL_COUNT := 10
const ORE_COUNT := 14
const ATTEMPTS := 20

const SIDE := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func generate(seed: int) -> LevelData:
	for attempt in ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed + attempt * 7919
		var rows := _build(rng)
		var level := _level_from_rows(rows, seed)
		if level != null and _valid(level):
			return level
	return _level_from_rows(_fallback(), seed)


static func dump(level: LevelData) -> String:
	var lines: PackedStringArray = []
	for y in level.height:
		var line := ""
		for x in level.width:
			var tile := Vector2i(x, y)
			if tile in level.base_tiles:
				line += "B"
			else:
				line += level.glyph(tile)
		lines.append(line)
	return "\n".join(lines)


static func _build(rng: RandomNumberGenerator) -> Array:
	var grid := _rock_field(rng)
	var start := _carve_start(grid, rng)
	_carve_rooms(grid, rng, start)
	_carve_river(grid, rng, start)
	_seal_start(grid, start)
	_sprinkle_walls(grid, rng, start)
	return _rows_of(grid)


static func _rock_field(rng: RandomNumberGenerator) -> Array:
	var grid: Array = []
	for y in HEIGHT:
		var row: Array[String] = []
		for x in WIDTH:
			if x == 0 or y == 0 or x == WIDTH - 1 or y == HEIGHT - 1:
				row.append("S")
			else:
				row.append("#")
		grid.append(row)
	for _blob in 8:
		var x := rng.randi_range(2, WIDTH - 3)
		var y := rng.randi_range(2, HEIGHT - 3)
		for _step in rng.randi_range(6, 14):
			if _inside(Vector2i(x, y)):
				grid[y][x] = "H"
			var dir: Vector2i = SIDE[rng.randi_range(0, 3)]
			x = clampi(x + dir.x, 1, WIDTH - 2)
			y = clampi(y + dir.y, 1, HEIGHT - 2)
	return grid


static func _carve_start(grid: Array, rng: RandomNumberGenerator) -> Vector2i:
	var center := Vector2i(rng.randi_range(12, 19), rng.randi_range(23, 26))
	_carve_blob(grid, center, 3.1, 2.3, rng)
	for y in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 3):
			if _inside(Vector2i(x, y)):
				grid[y][x] = "."
	grid[center.y][center.x] = "B"
	grid[center.y][center.x + 1] = "B"
	return center


static func _carve_rooms(grid: Array, rng: RandomNumberGenerator, start: Vector2i) -> void:
	# One room per coarse cell keeps caverns apart, with rock left to dig through.
	for gy in 4:
		for gx in 4:
			var center := Vector2i(4 + gx * 7 + rng.randi_range(-1, 1), 4 + gy * 7 + rng.randi_range(-1, 1))
			center.x = clampi(center.x, 4, WIDTH - 5)
			center.y = clampi(center.y, 4, HEIGHT - 5)
			if center.distance_to(start) < 8.0:
				continue
			var radius := rng.randf_range(1.8, 2.45)
			_carve_blob(grid, center, radius, radius * rng.randf_range(0.78, 1.0), rng)
	for _pocket in 3:
		var center := Vector2i(rng.randi_range(3, WIDTH - 4), rng.randi_range(3, HEIGHT - 4))
		if center.distance_to(start) < 7.5:
			continue
		_carve_blob(grid, center, rng.randf_range(1.3, 1.8), rng.randf_range(1.2, 1.7), rng)


static func _carve_blob(grid: Array, center: Vector2i, rx: float, ry: float, rng: RandomNumberGenerator) -> void:
	var reach := int(ceil(maxf(rx, ry))) + 1
	for y in range(center.y - reach, center.y + reach + 1):
		for x in range(center.x - reach, center.x + reach + 1):
			var tile := Vector2i(x, y)
			if not _inside(tile):
				continue
			var nx := float(x - center.x) / rx
			var ny := float(y - center.y) / ry
			var wobble := (rng.randf() - 0.5) * 0.16
			if nx * nx + ny * ny <= 1.0 + wobble:
				grid[y][x] = "."


static func _carve_river(grid: Array, rng: RandomNumberGenerator, start: Vector2i) -> void:
	var horizontal := rng.randf() < 0.5
	_carve_channel(grid, rng, start, horizontal, 1, (WIDTH - 2) if horizontal else (HEIGHT - 2))
	# A shorter second stream, so the cave is not built around one canal.
	var branch_start := rng.randi_range(6, 12)
	var branch_end := branch_start + rng.randi_range(8, 12)
	_carve_channel(grid, rng, start, not horizontal, branch_start, branch_end)


static func _carve_channel(grid: Array, rng: RandomNumberGenerator, start: Vector2i, horizontal: bool, along0: int, along1: int) -> void:
	var along := along0
	var span_min := 8
	var span := 20 if horizontal else 23
	var across := rng.randi_range(span_min, span)
	var limit := mini(along1, (WIDTH - 2) if horizontal else (HEIGHT - 2))
	while along <= limit:
		across = clampi(_steer_river(across, along, start, horizontal), span_min, span)
		var tile := Vector2i(along, across) if horizontal else Vector2i(across, along)
		if tile.distance_to(start) >= 6.5:
			_paint_water(grid, tile)
		along += 1
		if rng.randf() < 0.2:
			across += rng.randi_range(-1, 1)
		across = clampi(across, span_min, span)


## Bend the channel around the starting pocket instead of cutting it open.
static func _steer_river(across: int, along: int, start: Vector2i, horizontal: bool) -> int:
	if horizontal and absi(across - start.y) < 5 and along > start.x - 6 and along < start.x + 7:
		return start.y - 6 if start.y > HEIGHT / 2 else start.y + 6
	if not horizontal and absi(across - start.x) < 5 and along > start.y - 6 and along < start.y + 7:
		return start.x - 6 if start.x > WIDTH / 2 else start.x + 6
	return across


static func _paint_water(grid: Array, tile: Vector2i) -> void:
	if not _inside(tile):
		return
	if grid[tile.y][tile.x] == "B":
		return
	grid[tile.y][tile.x] = "~"


## Put rock back if the river or a room brushed the starting pocket.
static func _seal_start(grid: Array, start: Vector2i) -> void:
	for y in range(start.y - 4, start.y + 5):
		for x in range(start.x - 4, start.x + 6):
			var tile := Vector2i(x, y)
			if not _inside(tile):
				continue
			if grid[y][x] != "~" and grid[y][x] != ".":
				continue
			if absi(x - start.x) <= 2 and absi(y - start.y) <= 2:
				continue
			if tile.distance_to(start) < 5.2 or tile.distance_to(start + Vector2i(1, 0)) < 5.2:
				grid[y][x] = "#"


static func _sprinkle_walls(grid: Array, rng: RandomNumberGenerator, start: Vector2i) -> void:
	var sites := _wall_sites(grid)
	_shuffle(sites, rng)
	_paint_clusters(grid, sites, "C", CRYSTAL_COUNT, rng)
	sites = _wall_sites(grid)
	_shuffle(sites, rng)
	_paint_clusters(grid, sites, "O", ORE_COUNT, rng)
	_paint_unstable(grid, start, rng)


static func _wall_sites(grid: Array) -> Array[Vector2i]:
	var sites: Array[Vector2i] = []
	for y in range(1, HEIGHT - 1):
		for x in range(1, WIDTH - 1):
			var tile := Vector2i(x, y)
			var glyph: String = grid[y][x]
			if glyph != "#" and glyph != "H":
				continue
			if _touches_open(grid, tile):
				sites.append(tile)
	return sites


static func _paint_clusters(grid: Array, sites: Array[Vector2i], glyph: String, target: int, rng: RandomNumberGenerator) -> void:
	var painted := 0
	for site in sites:
		if painted >= target:
			return
		if grid[site.y][site.x] != "#" and grid[site.y][site.x] != "H":
			continue
		grid[site.y][site.x] = glyph
		painted += 1
		if rng.randf() < 0.55:
			for dir in SIDE:
				var next: Vector2i = site + dir
				if painted >= target or not _inside(next):
					continue
				var current: String = grid[next.y][next.x]
				if (current == "#" or current == "H") and _touches_open(grid, next):
					grid[next.y][next.x] = glyph
					painted += 1
					break


static func _paint_unstable(grid: Array, start: Vector2i, rng: RandomNumberGenerator) -> void:
	var near: Array[Vector2i] = []
	for dir in SIDE:
		var step: Vector2i = dir
		var tile := start + step * 3
		if _inside(tile) and (grid[tile.y][tile.x] == "#" or grid[tile.y][tile.x] == "H"):
			near.append(tile)
	if near.is_empty():
		for dir in SIDE:
			var step: Vector2i = dir
			var tile := start + step * 2
			if _inside(tile) and grid[tile.y][tile.x] != "B" and grid[tile.y][tile.x] != ".":
				near.append(tile)
	if not near.is_empty():
		var pick: Vector2i = near[rng.randi_range(0, near.size() - 1)]
		grid[pick.y][pick.x] = "L"
	var far := Vector2i(rng.randi_range(3, WIDTH - 4), rng.randi_range(3, 16))
	if grid[far.y][far.x] == "#" or grid[far.y][far.x] == "H":
		grid[far.y][far.x] = "L"


static func _touches_open(grid: Array, tile: Vector2i) -> bool:
	for dir in SIDE:
		var next: Vector2i = tile + dir
		if not _inside(next) and not _on_map(next):
			continue
		if not _on_map(next):
			continue
		var glyph: String = grid[next.y][next.x]
		if glyph == "." or glyph == "~" or glyph == "B":
			return true
	return false


static func _shuffle(items: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector2i = items[i]
		items[i] = items[j]
		items[j] = tmp


static func _rows_of(grid: Array) -> Array:
	var rows: Array = []
	for y in HEIGHT:
		var line := ""
		for x in WIDTH:
			line += str(grid[y][x])
		rows.append(line)
	return rows


static func _level_from_rows(rows: Array, seed: int) -> LevelData:
	return LevelData.from_dict({
		"id": "generated_%d" % seed,
		"name": "Generated Cave %d" % seed,
		"width": WIDTH,
		"height": HEIGHT,
		"tile_size": 2.0,
		"win_crystals": 5,
		"miner_count": 3,
		"landslide_delay_sec": 28.0,
		"rows": rows,
	})


static func _valid(level: LevelData) -> bool:
	if level.base_tiles.size() < 2:
		return false
	var crystals := 0
	var ore := 0
	var water := 0
	var floor_tiles := 0
	for y in level.height:
		for x in level.width:
			match level.glyph(Vector2i(x, y)):
				"C":
					crystals += 1
				"O":
					ore += 1
				"~":
					water += 1
				".":
					floor_tiles += 1
	if crystals < level.win_crystals or ore < 6 or water < 10 or floor_tiles < 24:
		return false
	var reached := _flood_open(level)
	if reached.size() < 8 or reached.size() > 36:
		return false
	var sealed := 0
	for y in level.height:
		for x in level.width:
			var tile := Vector2i(x, y)
			var glyph := level.glyph(tile)
			if (glyph == "." or glyph == "~") and not reached.has(tile):
				sealed += 1
	if sealed < 16:
		return false
	return _has_exit_wall(level, reached)


static func _flood_open(level: LevelData) -> Dictionary:
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = []
	for tile in level.base_tiles:
		queue.append(tile)
	var i := 0
	while i < queue.size():
		var tile: Vector2i = queue[i]
		i += 1
		if seen.has(tile) or not level.in_bounds(tile):
			continue
		var glyph := level.glyph(tile)
		if glyph != "." and glyph != "~":
			continue
		seen[tile] = true
		for dir in SIDE:
			queue.append(tile + dir)
	return seen


static func _has_exit_wall(level: LevelData, reached: Dictionary) -> bool:
	for tile in reached:
		for dir in SIDE:
			var next: Vector2i = tile + dir
			if not level.in_bounds(next):
				continue
			if level.glyph(next) in ["#", "H", "O", "C", "L"]:
				return true
	return false


static func _inside(tile: Vector2i) -> bool:
	return tile.x > 0 and tile.y > 0 and tile.x < WIDTH - 1 and tile.y < HEIGHT - 1


static func _on_map(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < WIDTH and tile.y < HEIGHT


static func _fallback() -> Array:
	var rows: Array = []
	for y in HEIGHT:
		var line := ""
		for x in WIDTH:
			var edge := x == 0 or y == 0 or x == WIDTH - 1 or y == HEIGHT - 1
			line += "S" if edge else "#"
		rows.append(line)
	_stamp(rows, 14, 24, [
		"#####",
		"#...#",
		"#.BB#",
		"#...#",
		"#####",
	])
	_stamp(rows, 4, 4, [
		"#######",
		"#CC...#",
		"#.....#",
		"#...OO#",
		"#######",
	])
	_stamp(rows, 20, 5, [
		"######",
		"#....#",
		"#.CC.#",
		"#....#",
		"######",
	])
	_stamp(rows, 6, 14, [
		"~~~~~~~~",
		"........",
	])
	_stamp(rows, 18, 12, [
		"#OO#",
		"#..#",
		"#CC#",
	])
	return rows


static func _stamp(rows: Array, x0: int, y0: int, stamp: Array) -> void:
	for y in stamp.size():
		var line := str(stamp[y])
		var row := str(rows[y0 + y])
		for x in line.length():
			var ch := line.substr(x, 1)
			if ch == "#":
				continue
			row = row.substr(0, x0 + x) + ch + row.substr(x0 + x + 1)
		rows[y0 + y] = row
