class_name LevelData
extends RefCounted

var id: String = ""
var name: String = ""
var width: int = 24
var height: int = 24
var tile_size: float = 2.0
var win_crystals: int = 5
var miner_count: int = 3
var landslide_delay_sec: float = 28.0
var tiles: Array = [] # Array of PackedStringArray-like rows as Array[String]
var base_tiles: Array[Vector2i] = []
var unstable_tiles: Array[Vector2i] = []


static func load_json(path: String) -> LevelData:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open level: %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Level JSON is not an object: %s" % path)
		return null
	return from_dict(parsed)


static func from_dict(data: Dictionary) -> LevelData:
	var level := LevelData.new()
	level.id = str(data.get("id", "level"))
	level.name = str(data.get("name", "Cave"))
	level.width = int(data.get("width", 24))
	level.height = int(data.get("height", 24))
	level.tile_size = float(data.get("tile_size", 2.0))
	level.win_crystals = int(data.get("win_crystals", 5))
	level.miner_count = int(data.get("miner_count", 3))
	level.landslide_delay_sec = float(data.get("landslide_delay_sec", 28.0))
	var rows: Array = data.get("rows", [])
	if rows.size() != level.height:
		push_error("Level height mismatch")
		return null
	for y in level.height:
		var row := str(rows[y])
		if row.length() != level.width:
			push_error("Level row %d width mismatch" % y)
			return null
		var cells: Array[String] = []
		for x in level.width:
			var ch := row.substr(x, 1)
			if ch == "B":
				level.base_tiles.append(Vector2i(x, y))
				ch = "."
			elif ch == "L":
				level.unstable_tiles.append(Vector2i(x, y))
			cells.append(ch)
		level.tiles.append(cells)
	return level


func in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < width and tile.y < height


func glyph(tile: Vector2i) -> String:
	return tiles[tile.y][tile.x]


func set_glyph(tile: Vector2i, ch: String) -> void:
	tiles[tile.y][tile.x] = ch
