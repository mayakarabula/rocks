class_name CaveTerrain
extends Node3D

## Craggy rock walls and dressed floors, meshed in chunks. A dig rebuilds its own
## chunk at once and any neighbours on the following frames, to avoid a hitch. Heights depend on the distance to the nearest open
## tile, so neighbouring tiles always meet without cracks.

const CHUNK := 4
const ROCK_CELLS := 6
const FLOOR_CELLS := 4
const FLOOR_Y := 0.02
const CREST := 1.3
## Unexplored caves stay this dark: dim, and still readable as rock rather than black.
const UNLIT := 0.36
## Wall profile as [distance into the rock, height]: a cut face, a ledge, then
## a second face up to the roof.
const PROFILE := [
	[0.00, 0.70], [0.16, 1.22], [0.52, 1.36], [0.68, 2.20], [1.00, 2.55], [9.00, 2.55],
]
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
	Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


class Surface:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()


var cave: CaveWorld
var _chunks: Dictionary = {}
var _pending: Array[Vector2i] = []
var _bulk := FastNoiseLite.new()
var _chip := FastNoiseLite.new()
## tile -> wear 0..1. Darkens that wall while it is being drilled.
var _wear: Dictionary = {}
## tile -> Array of {mi, start, count, base}
var _spans: Dictionary = {}
## chunk -> {kind: MeshInstance3D}
var _chunk_meshes: Dictionary = {}


func setup(p_cave: CaveWorld) -> void:
	cave = p_cave
	_bulk.seed = 11
	_bulk.frequency = 0.55
	_chip.seed = 47
	_chip.frequency = 1.9
	for chunk in all_chunks():
		_rebuild_chunk(chunk)


func all_chunks() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cy in ceili(float(cave.level.height) / CHUNK):
		for cx in ceili(float(cave.level.width) / CHUNK):
			result.append(Vector2i(cx, cy))
	return result


## Chunks whose geometry depends on this tile.
func chunks_around(tile: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			var t := tile + Vector2i(ox, oy)
			if cave.level.in_bounds(t) and not result.has(t / CHUNK):
				result.append(t / CHUNK)
	return result


func rebuild_around(tile: Vector2i) -> void:
	var own := tile / CHUNK
	_rebuild_chunk(own)
	_pending.erase(own)
	for chunk in chunks_around(tile):
		if chunk != own and not _pending.has(chunk):
			_pending.append(chunk)


## Relight every chunk after a dig or collapse changes which caves are explored.
func relight() -> void:
	_pending.clear()
	for chunk in all_chunks():
		_rebuild_chunk(chunk)


func _process(_delta: float) -> void:
	if not _pending.is_empty():
		_rebuild_chunk(_pending.pop_front())


## Point on the rock face, reached by going `depth` into the wall from an open
## tile's edge. `lateral` runs -1..1 along that edge.
func face_point(open_tile: Vector2i, dir: Vector2i, lateral: float, depth: float) -> Vector3:
	var half := cave.tile_size * 0.5
	var along := Vector3(-dir.y, 0, dir.x)
	var p := cave.tile_to_world(open_tile) + Vector3(dir.x, 0, dir.y) * (half + depth) + along * lateral * half
	p.y = _height(p, depth)
	return p


func _rebuild_chunk(chunk: Vector2i) -> void:
	_drop_chunk_spans(chunk)
	if _chunks.has(chunk):
		(_chunks[chunk] as Node3D).queue_free()
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [chunk.x, chunk.y]
	add_child(root)
	_chunks[chunk] = root

	var surfaces: Dictionary = {}
	var pending_spans: Dictionary = {}
	for y in range(chunk.y * CHUNK, mini((chunk.y + 1) * CHUNK, cave.level.height)):
		for x in range(chunk.x * CHUNK, mini((chunk.x + 1) * CHUNK, cave.level.width)):
			var tile := Vector2i(x, y)
			var before := _surface_sizes(surfaces)
			if cave.is_water(tile):
				_emit_water(tile, _surface(surfaces, "water"))
			elif not cave.is_blocked(tile):
				_emit_floor(tile, _surface(surfaces, "base_floor" if cave.is_base_deck(tile) else "floor"))
			elif cave.wall_kind(tile) == "rubble":
				_emit_rubble(tile, _surface(surfaces, "rubble"))
			else:
				_emit_rock(tile, surfaces)
				pending_spans[tile] = _new_spans(surfaces, before)

	var meshes: Dictionary = {}
	for kind in surfaces:
		var surface: Surface = surfaces[kind]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.vertices
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_COLOR] = surface.colors
		arrays[Mesh.ARRAY_TEX_UV] = surface.uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = RockFactory.material_for(kind)
		root.add_child(mi)
		meshes[kind] = mi
	_chunk_meshes[chunk] = meshes

	for tile in pending_spans:
		var spans: Array = []
		for span in pending_spans[tile]:
			var kind: String = span["kind"]
			var mi: MeshInstance3D = meshes[kind]
			var surface: Surface = surfaces[kind]
			var start: int = span["start"]
			var count: int = span["count"]
			spans.append({
				"mi": mi,
				"start": start,
				"count": count,
				"base": surface.colors.slice(start, start + count),
			})
		_spans[tile] = spans
		if _wear.has(tile):
			_paint_wear(tile)


func _surface(surfaces: Dictionary, kind: String) -> Surface:
	if not surfaces.has(kind):
		surfaces[kind] = Surface.new()
	return surfaces[kind]


func _emit_rock(tile: Vector2i, surfaces: Dictionary) -> void:
	var size := cave.tile_size
	var origin := Vector3(tile.x * size, 0, tile.y * size)
	var open: Array[Rect2] = []
	var open_tiles: Array[Vector2i] = []
	for n in NEIGHBOURS:
		if not cave.is_blocked(tile + n):
			open.append(Rect2(Vector2(tile + n) * size, Vector2.ONE * size))
			open_tiles.append(tile + n)
	if open.is_empty():
		var roof := _surface(surfaces, "roof")
		var y := CaveWorld.ROOF_Y
		_quad(roof,
			origin + Vector3(0, y, 0), origin + Vector3(size, y, 0),
			origin + Vector3(size, y, size), origin + Vector3(0, y, size),
			Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE)
		return

	var surface := _surface(surfaces, cave.wall_kind(tile))
	var n := ROCK_CELLS + 1
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	var depths := PackedFloat32Array()
	for iz in n:
		for ix in n:
			var p := origin + Vector3(ix, 0, iz) * (size / ROCK_CELLS)
			var d := size
			var nearest := open_tiles[0]
			for i in open.size():
				var rect: Rect2 = open[i]
				var dx := maxf(maxf(rect.position.x - p.x, p.x - rect.end.x), 0.0)
				var dz := maxf(maxf(rect.position.y - p.z, p.z - rect.end.y), 0.0)
				var dist := sqrt(dx * dx + dz * dz)
				if dist < d:
					d = dist
					nearest = open_tiles[i]
			p.y = _height(p, d)
			var tint := _rock_tint(p, d)
			if not cave.is_explored(nearest):
				tint = Color(tint.r * UNLIT, tint.g * UNLIT, tint.b * UNLIT, tint.a)
			tints.append(tint)
			depths.append(d)
			# Break up the grid, except on the cut line and where the roof is flat.
			var loose := smoothstep(0.0, 0.3, d) * (1.0 - smoothstep(1.4, 1.95, d)) * 0.24
			p.x += _chip.get_noise_2d(p.x + 40.0, p.z) * loose
			p.z += _chip.get_noise_2d(p.x, p.z + 40.0) * loose
			points.append(p)
	for iz in ROCK_CELLS:
		for ix in ROCK_CELLS:
			var a := iz * n + ix
			var b := a + 1
			var c := a + n + 1
			var e := a + n
			# Behind the crest the rock is roof, whatever it is made of.
			if minf(minf(depths[a], depths[b]), minf(depths[c], depths[e])) >= CREST:
				var roof := _surface(surfaces, "roof")
				_quad(roof, points[a], points[b], points[c], points[e], Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE)
			# Alternate the diagonal so facets do not line up into stripes.
			elif (ix + iz + tile.x + tile.y) % 2 == 0:
				_facet(surface, points, tints, a, b, c)
				_facet(surface, points, tints, a, c, e)
			else:
				_facet(surface, points, tints, a, b, e)
				_facet(surface, points, tints, b, c, e)

	for s in SIDES.size():
		var other := tile + SIDES[s]
		if cave.is_blocked(other) and cave.wall_kind(other) != "rubble":
			continue
		for i in ROCK_CELLS:
			var ends := _side_indices(s, i, n)
			_skirt(surface, points[ends.x], points[ends.y], tints[ends.x], tints[ends.y])


## One broken face of rock. Each gets its own shade, so the wall reads as cut stone.
func _facet(surface: Surface, points: PackedVector3Array, tints: PackedColorArray, a: int, b: int, c: int) -> void:
	var middle := (points[a] + points[b] + points[c]) / 3.0
	var shade := 0.80 + 0.32 * float(absi(hash(Vector3i(middle * 50.0))) % 101) / 100.0
	_tri(surface, points[a], points[b], points[c], tints[a] * shade, tints[b] * shade, tints[c] * shade)


## Vertex index pair along one side, ordered so the skirt faces outwards.
func _side_indices(side: int, i: int, n: int) -> Vector2i:
	match side:
		0:
			return Vector2i(i, i + 1)
		1:
			return Vector2i(i * n + n - 1, (i + 1) * n + n - 1)
		2:
			return Vector2i((n - 1) * n + n - 1 - i, (n - 1) * n + n - 2 - i)
		_:
			return Vector2i((n - 1 - i) * n, (n - 2 - i) * n)


func _skirt(surface: Surface, a: Vector3, b: Vector3, ca: Color, cb: Color) -> void:
	var foot := Color(0.30, 0.29, 0.28)
	_quad(surface, Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), b, a, foot, foot, cb, ca)


func _emit_rubble(tile: Vector2i, surface: Surface) -> void:
	var size := cave.tile_size
	var origin := Vector3(tile.x * size, 0, tile.y * size)
	var n := ROCK_CELLS + 1
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	for iz in n:
		for ix in n:
			var p := origin + Vector3(ix, 0, iz) * (size / ROCK_CELLS)
			var inset := minf(minf(ix, ROCK_CELLS - ix), minf(iz, ROCK_CELLS - iz)) / (ROCK_CELLS * 0.5)
			var lump := _chip.get_noise_2d(p.x * 1.4, p.z * 1.4)
			p.y = maxf(0.05, lerpf(0.18, CaveWorld.RUBBLE_Y, sqrt(inset)) + lump * 0.42)
			var shade := clampf(0.55 + p.y * 0.35 + lump * 0.35, 0.3, 1.0)
			if not _touches_explored(tile):
				shade *= UNLIT
			points.append(p)
			tints.append(Color(shade, shade, shade))
	for iz in ROCK_CELLS:
		for ix in ROCK_CELLS:
			var a := iz * n + ix
			_quad(surface, points[a], points[a + 1], points[a + n + 1], points[a + n],
				tints[a], tints[a + 1], tints[a + n + 1], tints[a + n])
	for s in SIDES.size():
		for i in ROCK_CELLS:
			var ends := _side_indices(s, i, n)
			_skirt(surface, points[ends.x], points[ends.y], tints[ends.x], tints[ends.y])


func _emit_water(tile: Vector2i, surface: Surface) -> void:
	var size := cave.tile_size
	var origin := Vector3(tile.x * size, FLOOR_Y - 0.03, tile.y * size)
	var n := FLOOR_CELLS + 1
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	for iz in n:
		for ix in n:
			var p := origin + Vector3(ix, 0, iz) * (size / FLOOR_CELLS)
			var ripple := _chip.get_noise_2d(p.x * 1.6, p.z * 1.6)
			# Blue cave water, clearly below the floor, with lighter ripple highlights.
			var shade := clampf(0.86 + ripple * 0.08 + _bulk.get_noise_2d(p.x, p.z) * 0.04, 0.76, 0.98)
			if ripple > 0.42:
				shade = minf(1.0, shade + 0.06)
			var tint := Color(shade * 0.62, shade * 0.82, shade)
			# A pale rim on the shoreline, so the pool edge reads at a glance.
			if _water_shore(tile, ix, iz):
				tint = Color(0.78, 0.88, 0.98)
			if not cave.is_explored(tile):
				tint = Color(tint.r * UNLIT, tint.g * UNLIT, tint.b * UNLIT, tint.a)
			points.append(p)
			tints.append(tint)
	for iz in FLOOR_CELLS:
		for ix in FLOOR_CELLS:
			var a := iz * n + ix
			_quad(surface, points[a], points[a + 1], points[a + n + 1], points[a + n],
				tints[a], tints[a + 1], tints[a + n + 1], tints[a + n])


func _water_shore(tile: Vector2i, ix: int, iz: int) -> bool:
	if ix == 0 and _dry_floor(tile + Vector2i(-1, 0)):
		return true
	if ix == FLOOR_CELLS and _dry_floor(tile + Vector2i(1, 0)):
		return true
	if iz == 0 and _dry_floor(tile + Vector2i(0, -1)):
		return true
	if iz == FLOOR_CELLS and _dry_floor(tile + Vector2i(0, 1)):
		return true
	return false


func _dry_floor(tile: Vector2i) -> bool:
	return cave.level.in_bounds(tile) and not cave.is_blocked(tile) and not cave.is_water(tile)


func _touches_explored(tile: Vector2i) -> bool:
	for dir in SIDES:
		var next := tile + dir
		if cave.level.in_bounds(next) and not cave.is_blocked(next) and cave.is_explored(next):
			return true
	return false


func _emit_floor(tile: Vector2i, surface: Surface) -> void:
	var size := cave.tile_size
	var origin := Vector3(tile.x * size, FLOOR_Y, tile.y * size)
	var rock: Array[Rect2] = []
	for n in NEIGHBOURS:
		if cave.is_blocked(tile + n):
			rock.append(Rect2(Vector2(tile + n) * size, Vector2.ONE * size))
	var n := FLOOR_CELLS + 1
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	for iz in n:
		for ix in n:
			var p := origin + Vector3(ix, 0, iz) * (size / FLOOR_CELLS)
			var d := size
			for rect in rock:
				var dx := maxf(maxf(rect.position.x - p.x, p.x - rect.end.x), 0.0)
				var dz := maxf(maxf(rect.position.y - p.z, p.z - rect.end.y), 0.0)
				d = minf(d, sqrt(dx * dx + dz * dz))
			# Soot gathers under the walls; traffic polishes the middle.
			var shade := lerpf(0.36, 0.74, smoothstep(0.0, 0.9, d)) + _bulk.get_noise_2d(p.x, p.z) * 0.24
			# Deck plates stay a little darker than the old clean pad, closer to the cave floor.
			if cave.is_base_deck(tile):
				shade *= 0.82
			shade = clampf(shade, 0.3, 1.0)
			if not cave.is_explored(tile):
				shade *= UNLIT
			points.append(p)
			tints.append(Color(shade * 0.92, shade * 0.96, shade))
	for iz in FLOOR_CELLS:
		for ix in FLOOR_CELLS:
			var a := iz * n + ix
			_quad(surface, points[a], points[a + 1], points[a + n + 1], points[a + n],
				tints[a], tints[a + 1], tints[a + n + 1], tints[a + n])


func _height(p: Vector3, d: float) -> float:
	if d >= cave.tile_size - 0.001:
		return CaveWorld.ROOF_Y
	var fade := 1.0 - smoothstep(1.3, 1.95, d)
	var bulk := _bulk.get_noise_2d(p.x, p.z)
	var chip := _chip.get_noise_2d(p.x, p.z)
	var reach := maxf(0.0, d + bulk * 0.22 * fade)
	var h := CaveWorld.ROOF_Y
	for i in PROFILE.size() - 1:
		if reach <= PROFILE[i + 1][0]:
			h = lerpf(PROFILE[i][1], PROFILE[i + 1][1], inverse_lerp(PROFILE[i][0], PROFILE[i + 1][0], reach))
			break
	return maxf(0.25, h + (chip * 0.46 + bulk * 0.12) * fade)


func _rock_tint(p: Vector3, d: float) -> Color:
	var chip := _chip.get_noise_2d(p.z + 9.0, p.x)
	var strata := 0.84 + 0.16 * sin(p.y * 9.0 + _bulk.get_noise_2d(p.x * 0.5, p.z * 0.5) * 5.0)
	var shade := lerpf(0.50, 1.0, clampf(p.y / 1.3, 0.0, 1.0)) * strata + chip * 0.26
	# Tops fall away into the dark roof; only the face stays readable.
	shade *= lerpf(1.0, 0.14, smoothstep(0.7, 1.4, d))
	shade = clampf(shade * 0.80, 0.10, 0.85)
	return Color(shade * 0.92, shade * 0.96, shade)


func _quad(s: Surface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_tri(s, a, b, c, ca, cb, cc)
	_tri(s, a, c, d, ca, cc, cd)


func _tri(s: Surface, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	s.vertices.append_array([a, b, c])
	s.normals.append_array([normal, normal, normal])
	s.colors.append_array([ca, cb, cc])
	s.uvs.append_array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])


func set_wear(tile: Vector2i, amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	var previous := float(_wear.get(tile, 0.0))
	if amount <= 0.001:
		if not _wear.has(tile):
			return
		_wear.erase(tile)
		_paint_wear(tile)
		return
	if _wear.has(tile) and absf(amount - previous) < 0.012:
		return
	_wear[tile] = amount
	_paint_wear(tile)


func clear_wear(tile: Vector2i) -> void:
	set_wear(tile, 0.0)


## Orange ribbon that follows the exposed faces of this wall.
func selection_outline(tile: Vector2i) -> ArrayMesh:
	var surface := Surface.new()
	var size := cave.tile_size
	var half := size * 0.5
	var center := cave.tile_to_world(tile)
	var drew := false
	for dir in SIDES:
		if cave.is_blocked(tile + dir):
			continue
		drew = true
		_outline_face(surface, center, dir, half)
	if not drew:
		_outline_roof(surface, tile)
	if surface.vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = surface.vertices
	arrays[Mesh.ARRAY_NORMAL] = surface.normals
	arrays[Mesh.ARRAY_COLOR] = surface.colors
	arrays[Mesh.ARRAY_TEX_UV] = surface.uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _outline_face(surface: Surface, center: Vector3, dir: Vector2i, half: float) -> void:
	var outward := Vector3(dir.x, 0, dir.y)
	var along := Vector3(-dir.y, 0, dir.x)
	var steps := 8
	var foot: Array[Vector3] = []
	var crest: Array[Vector3] = []
	# Chip noise pushes the rock out by about 0.24, so the ribbon sits in front of that.
	var clear := 0.18
	for i in steps + 1:
		var lateral := lerpf(-1.0, 1.0, float(i) / float(steps))
		var edge := center + outward * half + along * lateral * half
		var foot_p := edge + outward * clear
		foot_p.y = _height(edge, 0.04) + 0.02
		foot.append(foot_p)
		var crest_src := edge - outward * 0.92
		var crest_p := crest_src + outward * clear
		crest_p.y = minf(_height(crest_src, 0.92), CaveWorld.ROOF_Y) + 0.03
		crest.append(crest_p)
	_ribbon(surface, foot, outward, 0.09)
	_ribbon(surface, crest, outward, 0.09)
	_ribbon(surface, [foot[0], crest[0]], outward, 0.085)
	_ribbon(surface, [foot[steps], crest[steps]], outward, 0.085)


func _outline_roof(surface: Surface, tile: Vector2i) -> void:
	var size := cave.tile_size
	var origin := Vector3(tile.x * size, CaveWorld.ROOF_Y + 0.04, tile.y * size)
	var corners := [
		origin,
		origin + Vector3(size, 0, 0),
		origin + Vector3(size, 0, size),
		origin + Vector3(0, 0, size),
		origin,
	]
	_ribbon(surface, corners, Vector3.UP, 0.08)


func _ribbon(surface: Surface, points: Array, facing: Vector3, width: float) -> void:
	if points.size() < 2:
		return
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var tangent := b - a
		if tangent.length() < 0.001:
			continue
		tangent = tangent.normalized()
		var side := tangent.cross(facing)
		if side.length() < 0.001:
			side = tangent.cross(Vector3.UP)
		side = side.normalized() * width
		var lift := facing.normalized() * 0.012
		_quad(surface, a - side + lift, b - side + lift, b + side + lift, a + side + lift,
			Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE)


func _surface_sizes(surfaces: Dictionary) -> Dictionary:
	var sizes := {}
	for kind in surfaces:
		sizes[kind] = (surfaces[kind] as Surface).vertices.size()
	return sizes


func _new_spans(surfaces: Dictionary, before: Dictionary) -> Array:
	var spans: Array = []
	for kind in surfaces:
		var start := int(before.get(kind, 0))
		var count := (surfaces[kind] as Surface).vertices.size() - start
		if count > 0:
			spans.append({"kind": kind, "start": start, "count": count})
	return spans


func _drop_chunk_spans(chunk: Vector2i) -> void:
	var drop: Array[Vector2i] = []
	for tile in _spans:
		if tile / CHUNK == chunk:
			drop.append(tile)
	for tile in drop:
		_spans.erase(tile)
	_chunk_meshes.erase(chunk)


func _paint_wear(tile: Vector2i) -> void:
	if not _spans.has(tile):
		return
	var wear := float(_wear.get(tile, 0.0))
	# Rock Raiders walls sink toward black as the drill bites through.
	var factor := lerpf(1.0, 0.26, wear)
	var dirty: Dictionary = {}
	for span in _spans[tile]:
		var mi: MeshInstance3D = span["mi"]
		if mi == null or not is_instance_valid(mi) or mi.mesh == null:
			continue
		if not dirty.has(mi):
			dirty[mi] = (mi.mesh as ArrayMesh).surface_get_arrays(0)
		var arrays: Array = dirty[mi]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var base: PackedColorArray = span["base"]
		var start: int = span["start"]
		for i in base.size():
			var c: Color = base[i]
			colors[start + i] = Color(c.r * factor, c.g * factor, c.b * factor, c.a)
		arrays[Mesh.ARRAY_COLOR] = colors
		dirty[mi] = arrays
	for mi in dirty:
		var rebuilt := ArrayMesh.new()
		rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dirty[mi])
		(mi as MeshInstance3D).mesh = rebuilt
