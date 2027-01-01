class_name BuildYard
extends Node3D

## Player-built light pods, paths, and the production bay. A click marks a site
## and spends ore. Miners then construct it. Lights must stand near the Tool
## Store, a finished light pod, or a finished bay. Finished paths speed miners
## up. A finished bay can produce miners, haulers, drones, quads, and hovers.

signal unit_ready(tile: Vector2i, kind: String)

const LIGHT := "light"
const PATH := "path"
const WORKS := "works"
const MINER := "miner"
const HAULER := "hauler"
const DRONE := "drone"
const QUAD := "quad"
const HOVER := "hover"
const LIGHT_RANGE := 3
const PATH_SPEED := 1.3
const LIGHT_COST := 3
const PATH_COST := 1
const WORKS_COST := 8
const MINER_COST := 4
const HAULER_COST := 6
const DRONE_COST := 5
const QUAD_COST := 7
const HOVER_COST := 8
const LIGHT_TIME := 3.2
const PATH_TIME := 1.4
const WORKS_TIME := 5.5
const MINER_TIME := 4.0
const HAULER_TIME := 5.0
const DRONE_TIME := 4.5
const QUAD_TIME := 5.5
const HOVER_TIME := 5.5

var cave: CaveWorld
var store_tiles: Array[Vector2i] = []

## Finished builds. tile -> "light" or "path"
var _built: Dictionary = {}
## Unfinished sites. tile -> {kind, progress, cost}
var _sites: Dictionary = {}
## Production jobs. tile -> {kind, left, cost}
var _jobs: Dictionary = {}
var selected_works: Vector2i = Vector2i(-1, -1)
var _nodes: Dictionary = {}
var _ghost: Node3D
var _ghost_kind: String = ""
var _ghost_tile: Vector2i = Vector2i(-1, -1)
var _ghost_ok: bool = false


func setup(p_cave: CaveWorld, p_store_tiles: Array[Vector2i]) -> void:
	cave = p_cave
	store_tiles = p_store_tiles.duplicate()
	cave.tile_blocked.connect(_on_tile_blocked)
	_ghost = Node3D.new()
	_ghost.name = "BuildGhost"
	_ghost.visible = false
	add_child(_ghost)


func cost_of(kind: String) -> int:
	if kind == LIGHT:
		return LIGHT_COST
	if kind == WORKS:
		return WORKS_COST
	if kind == MINER:
		return MINER_COST
	if kind == HAULER:
		return HAULER_COST
	if kind == DRONE:
		return DRONE_COST
	if kind == QUAD:
		return QUAD_COST
	if kind == HOVER:
		return HOVER_COST
	return PATH_COST


func build_time(kind: String) -> float:
	if kind == LIGHT:
		return LIGHT_TIME
	if kind == WORKS:
		return WORKS_TIME
	if kind == MINER:
		return MINER_TIME
	if kind == HAULER:
		return HAULER_TIME
	if kind == DRONE:
		return DRONE_TIME
	if kind == QUAD:
		return QUAD_TIME
	if kind == HOVER:
		return HOVER_TIME
	return PATH_TIME


func has_path(tile: Vector2i) -> bool:
	return str(_built.get(tile, "")) == PATH


func has_works(tile: Vector2i) -> bool:
	return str(_built.get(tile, "")) == WORKS


func has_light(tile: Vector2i) -> bool:
	return str(_built.get(tile, "")) == LIGHT


## Finished buildings that robots must walk around. Paths stay open floor.
func holds_building(tile: Vector2i) -> bool:
	var kind := str(_built.get(tile, ""))
	return kind == LIGHT or kind == WORKS


## Shortest flat step that takes a robot clear of a finished light or bay.
func push_clear(world_pos: Vector3, radius: float) -> Vector3:
	if cave == null:
		return Vector3.ZERO
	var push := Vector3.ZERO
	for tile in _built:
		var kind := str(_built[tile])
		if kind != LIGHT and kind != WORKS:
			continue
		var center := cave.tile_to_world(tile)
		if kind == LIGHT:
			var offset := Vector2(world_pos.x - center.x, world_pos.z - center.z)
			var need := 0.48 + radius + ToolStore.CLEARANCE
			var dist := offset.length()
			if dist < need:
				var dir := offset / dist if dist > 0.001 else Vector2(1, 0)
				push += Vector3(dir.x, 0, dir.y) * (need - dist)
		else:
			push += _box_push(world_pos, center, Vector2(1.24, 1.24), radius + ToolStore.CLEARANCE)
	return push


func _box_push(world_pos: Vector3, center: Vector3, half: Vector2, radius: float) -> Vector3:
	var x := world_pos.x - center.x
	var z := world_pos.z - center.z
	var over := half + Vector2.ONE * radius - Vector2(absf(x), absf(z))
	if over.x <= 0.0 or over.y <= 0.0:
		return Vector3.ZERO
	if over.x < over.y:
		return Vector3(over.x if x >= 0.0 else -over.x, 0, 0)
	return Vector3(0, 0, over.y if z >= 0.0 else -over.y)


func job_kind(tile: Vector2i) -> String:
	return str(_jobs[tile]["kind"]) if _jobs.has(tile) else ""


func start_job(tile: Vector2i, kind: String) -> String:
	if not has_works(tile):
		return "Build the production bay first"
	if kind != MINER and kind != HAULER and kind != DRONE and kind != QUAD and kind != HOVER:
		return "The bay builds miners, haulers, drones, quads, and hovers"
	if _jobs.has(tile):
		return "The bay is already building"
	var cost := cost_of(kind)
	if Game.ore < cost:
		return "Need %d ore" % cost
	if not Game.spend_ore(cost):
		return "Need %d ore" % cost
	_jobs[tile] = {"kind": kind, "left": build_time(kind), "cost": cost}
	return ""


func _process(delta: float) -> void:
	if _jobs.is_empty():
		return
	var finished: Array[Vector2i] = []
	for tile in _jobs:
		_jobs[tile]["left"] = float(_jobs[tile]["left"]) - delta
		if float(_jobs[tile]["left"]) <= 0.0:
			finished.append(tile)
	for tile in finished:
		var kind := str(_jobs[tile]["kind"])
		_jobs.erase(tile)
		unit_ready.emit(tile, kind)


func is_site(tile: Vector2i) -> bool:
	return _sites.has(tile)


func site_kind(tile: Vector2i) -> String:
	return str(_sites[tile]["kind"]) if _sites.has(tile) else ""


func site_progress(tile: Vector2i) -> float:
	return float(_sites[tile]["progress"]) if _sites.has(tile) else 0.0


func move_scale(tile: Vector2i) -> float:
	return PATH_SPEED if has_path(tile) else 1.0


func built_count(kind: String) -> int:
	var total := 0
	for tile in _built:
		if _built[tile] == kind:
			total += 1
	return total


## Empty string when the tile can take this build.
func reject_reason(kind: String, tile: Vector2i) -> String:
	if cave == null or not cave.level.in_bounds(tile):
		return "Build on open floor"
	if cave.is_blocked(tile) or cave.is_water(tile) or not cave.is_explored(tile):
		return "Build on floor the crew can reach"
	if _built.has(tile) or _sites.has(tile):
		return "Something is already built there"
	if kind == LIGHT:
		if cave.is_base_deck(tile):
			return "Light pods cannot stand on the Tool Store deck"
		if not _near_building(tile):
			return "Light pods must be near a building"
	if kind == WORKS and cave.is_base_deck(tile):
		return "The production bay cannot stand on the Tool Store deck"
	return ""


## Placement rules plus the ore the site will spend.
func commit_reason(kind: String, tile: Vector2i) -> String:
	var reason := reject_reason(kind, tile)
	if reason != "":
		return reason
	var cost := cost_of(kind)
	if Game.ore < cost:
		return "Need %d ore" % cost
	return ""


## Mark a site and spend its ore. A miner still has to construct it.
func queue_site(kind: String, tile: Vector2i) -> bool:
	if commit_reason(kind, tile) != "":
		return false
	var cost := cost_of(kind)
	if not Game.spend_ore(cost):
		return false
	_sites[tile] = {"kind": kind, "progress": 0.0, "cost": cost}
	_spawn_site(kind, tile)
	return true


## Finish a site immediately. Used by construction and by screenshot hooks.
func finish(tile: Vector2i) -> bool:
	if not _sites.has(tile):
		return false
	var kind := str(_sites[tile]["kind"])
	_sites.erase(tile)
	if _nodes.has(tile):
		(_nodes[tile] as Node).queue_free()
		_nodes.erase(tile)
	_built[tile] = kind
	_spawn(kind, tile)
	if cave != null and (kind == LIGHT or kind == WORKS):
		cave.refresh_walk_blocks()
	return true


## Add construction time. Returns true when the site is finished.
func add_progress(tile: Vector2i, delta: float) -> bool:
	if not _sites.has(tile):
		return false
	var kind := str(_sites[tile]["kind"])
	var next := float(_sites[tile]["progress"]) + delta / maxf(build_time(kind), 0.001)
	_sites[tile]["progress"] = clampf(next, 0.0, 1.0)
	_show_progress(tile)
	if float(_sites[tile]["progress"]) >= 1.0:
		finish(tile)
		return true
	return false


func place(kind: String, tile: Vector2i) -> bool:
	if reject_reason(kind, tile) != "":
		return false
	_built[tile] = kind
	_spawn(kind, tile)
	if cave != null and (kind == LIGHT or kind == WORKS):
		cave.refresh_walk_blocks()
	return true


func show_ghost(kind: String, tile: Vector2i) -> void:
	if kind == "" or tile.x < 0:
		_ghost.visible = false
		_ghost_kind = ""
		return
	var ok := commit_reason(kind, tile) == ""
	_ghost.position = cave.tile_to_world(tile)
	if kind != _ghost_kind or tile != _ghost_tile or ok != _ghost_ok:
		_rebuild_ghost(kind, ok)
		_ghost_kind = kind
		_ghost_tile = tile
		_ghost_ok = ok
	_ghost.visible = true


func hide_ghost() -> void:
	_ghost.visible = false
	_ghost_kind = ""


func _near_building(tile: Vector2i) -> bool:
	for base in store_tiles:
		if _chebyshev(tile, base) <= LIGHT_RANGE:
			return true
	for other in _built:
		if (_built[other] == LIGHT or _built[other] == WORKS) and _chebyshev(tile, other) <= LIGHT_RANGE:
			return true
	return false


func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _on_tile_blocked(tile: Vector2i) -> void:
	if _sites.has(tile):
		Game.add_ore(int(_sites[tile]["cost"]))
		_sites.erase(tile)
	elif _built.has(tile):
		if _jobs.has(tile):
			Game.add_ore(int(_jobs[tile]["cost"]))
			_jobs.erase(tile)
		if selected_works == tile:
			selected_works = Vector2i(-1, -1)
		_built.erase(tile)
	else:
		return
	if _nodes.has(tile):
		(_nodes[tile] as Node).queue_free()
		_nodes.erase(tile)


func _spawn_site(kind: String, tile: Vector2i) -> void:
	var root := Node3D.new()
	root.position = cave.tile_to_world(tile)
	add_child(root)
	_nodes[tile] = root
	if kind == PATH:
		_draw_path(root, true, true)
	elif kind == WORKS:
		_draw_works(root, true, true)
	else:
		_draw_light(root, true, true)
	_show_progress(tile)


func _show_progress(tile: Vector2i) -> void:
	if not _nodes.has(tile) or not _sites.has(tile):
		return
	var root := _nodes[tile] as Node3D
	var amount := float(_sites[tile]["progress"])
	root.scale = Vector3(1.0, lerpf(0.28, 1.0, amount), 1.0)


func _spawn(kind: String, tile: Vector2i) -> void:
	var root := Node3D.new()
	root.position = cave.tile_to_world(tile)
	add_child(root)
	_nodes[tile] = root
	if kind == PATH:
		_draw_path(root, false)
	elif kind == WORKS:
		_draw_works(root, false)
	else:
		_draw_light(root, false)


func _rebuild_ghost(kind: String, ok: bool) -> void:
	for child in _ghost.get_children():
		child.queue_free()
	if kind == PATH:
		_draw_path(_ghost, true, ok)
	elif kind == WORKS:
		_draw_works(_ghost, true, ok)
	else:
		_draw_light(_ghost, true, ok)


func _draw_path(root: Node3D, ghost: bool, ok: bool = true) -> void:
	if ghost:
		var slab := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.72, 0.06, 1.72)
		slab.mesh = mesh
		slab.position = Vector3(0, 0.05, 0)
		slab.material_override = _path_material(true, ok)
		root.add_child(slab)
		var stripe := MeshInstance3D.new()
		var stripe_mesh := BoxMesh.new()
		stripe_mesh.size = Vector3(1.45, 0.02, 0.22)
		stripe.mesh = stripe_mesh
		stripe.position = Vector3(0, 0.09, 0)
		stripe.material_override = _path_material(true, ok, true)
		root.add_child(stripe)
		return
	# Same plate language as the Tool Store deck: seams, corner bolts, tread.
	# The orange line runs across the plate and stays readable at gameplay zoom.
	var body := BodyMesh.new(tile_seed(root.position))
	body.grime = 1.05
	var plate := Palette.SLATE.lerp(Palette.GUNMETAL, 0.55)
	body.box(Vector3(0, 0.035, 0), Vector3(1.78, 0.05, 1.78), plate, 0.4)
	body.box(Vector3(0, 0.062, 0), Vector3(1.62, 0.02, 1.62), plate.lightened(0.08), 0.3)
	for x in [-0.84, 0.84]:
		body.box(Vector3(x, 0.05, 0), Vector3(0.05, 0.04, 1.78), Palette.BLACK, 0.2)
	for z in [-0.84, 0.84]:
		body.box(Vector3(0, 0.05, z), Vector3(1.78, 0.04, 0.05), Palette.BLACK, 0.2)
	for x in [-0.68, 0.68]:
		for z in [-0.68, 0.68]:
			body.box(Vector3(x, 0.078, z), Vector3(0.08, 0.02, 0.08), Palette.CONCRETE, 0.25)
	for i in 5:
		var z := -0.52 + float(i) * 0.26
		body.box(Vector3(-0.42, 0.076, z), Vector3(0.28, 0.012, 0.05), plate.lightened(0.16), 0.2)
		body.box(Vector3(0.42, 0.076, z), Vector3(0.28, 0.012, 0.05), plate.lightened(0.16), 0.2)
	body.box(Vector3(0, 0.082, 0), Vector3(1.48, 0.018, 0.20), Palette.ORANGE.lerp(Palette.ORANGE_DIM, 0.35), 0.22)
	var mi := MeshInstance3D.new()
	mi.mesh = body.commit()
	mi.material_override = MinerRig.worn_material()
	root.add_child(mi)


func _draw_light(root: Node3D, ghost: bool, ok: bool = true) -> void:
	var body := BodyMesh.new(tile_seed(root.position))
	body.grime = 0.0 if ghost else 0.7
	var glow := BodyMesh.new()
	glow.grime = 0.0
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		body.tube([Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.26), Vector3(0, 0.62, 0)], 0.018, Palette.GRAY)
	body.tube([Vector3(0, 0.55, 0), Vector3(0, 1.05, 0)], 0.022, Palette.CONCRETE)
	body.box(Vector3(0, 1.12, 0), Vector3(0.40, 0.20, 0.10), Palette.ORANGE_DIM, 0.25)
	for x in [-0.095, 0.095]:
		glow.box(Vector3(x, 1.12, 0.054), Vector3(0.145, 0.13, 0.012), Palette.AMBER.lerp(Palette.WHITE, 0.65), 0.0)
	var body_mi := MeshInstance3D.new()
	body_mi.mesh = body.commit()
	body_mi.material_override = _light_material(ghost, ok)
	root.add_child(body_mi)
	var glow_mi := MeshInstance3D.new()
	glow_mi.mesh = glow.commit()
	glow_mi.material_override = RockFactory.material_for("glow")
	root.add_child(glow_mi)
	if ghost:
		return
	var lamp := OmniLight3D.new()
	lamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.35)
	lamp.light_energy = 3.0
	lamp.omni_range = 6.5
	lamp.omni_attenuation = 1.2
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, 1.12, 0.18)
	root.add_child(lamp)


func _draw_works(root: Node3D, ghost: bool, ok: bool = true) -> void:
	var body := BodyMesh.new(tile_seed(root.position) + 9)
	body.grime = 0.0 if ghost else 0.85
	var steel := Palette.GUNMETAL.lerp(Palette.SLATE, 0.15)
	var plate := Palette.GRAY.lerp(Palette.CONCRETE, 0.2)
	# Open workshop: no front wall, a tall stack, and a crane that reaches out of the bay.
	body.box(Vector3(0, 0.05, 0), Vector3(1.90, 0.10, 1.90), Palette.SLATE, 0.45)
	body.box(Vector3(0, 0.11, 0.15), Vector3(1.42, 0.04, 1.35), Palette.BLACK.lerp(Palette.SLATE, 0.4), 0.2)
	body.box(Vector3(-0.82, 0.78, -0.06), Vector3(0.20, 1.44, 1.62), steel, 0.35)
	body.box(Vector3(0.82, 0.78, -0.06), Vector3(0.20, 1.44, 1.62), steel, 0.35)
	body.box(Vector3(0, 0.78, -0.82), Vector3(1.48, 1.44, 0.16), plate, 0.32)
	body.box(Vector3(0, 1.56, -0.10), Vector3(1.92, 0.12, 1.70), steel, 0.38)
	body.box(Vector3(0, 1.68, -0.10), Vector3(1.74, 0.08, 1.52), Palette.SLATE, 0.45)
	# Lintel and a rolled-up door leave the mouth open.
	body.box(Vector3(0, 1.42, 0.78), Vector3(1.48, 0.16, 0.10), Palette.ORANGE_DIM.lerp(Palette.ORANGE, 0.45), 0.22)
	for i in 3:
		body.box(Vector3(0, 1.28 - float(i) * 0.05, 0.74), Vector3(1.28, 0.03, 0.05), plate, 0.2)
	# Crane rail runs out past the mouth, with a hook hanging in the opening.
	body.box(Vector3(0.08, 1.46, 0.42), Vector3(0.10, 0.08, 1.35), Palette.CONCRETE, 0.22)
	body.box(Vector3(0.08, 1.38, 0.92), Vector3(0.22, 0.10, 0.16), steel, 0.25)
	body.tube([Vector3(0.08, 1.34, 0.92), Vector3(0.08, 0.78, 0.92)], 0.02, Palette.GRAY, 0.15)
	body.box(Vector3(0.08, 0.70, 0.92), Vector3(0.14, 0.12, 0.10), Palette.ORANGE, 0.18)
	# Stack and tank sit outside the shell so the silhouette stays unlike the Tool Store.
	body.tube([Vector3(-0.62, 1.70, -0.55), Vector3(-0.62, 2.72, -0.55)], 0.11, steel, 0.3)
	body.box(Vector3(-0.62, 2.78, -0.55), Vector3(0.30, 0.08, 0.30), Palette.ORANGE_DIM, 0.25)
	body.loft([[0.78, 0.18, 0.18, 1.02, -0.28], [0.16, 0.20, 0.20, 1.02, -0.28]], Palette.GUNMETAL.lerp(Palette.ORANGE_DIM, 0.35), 0.18, 0.45, 8, 0.15, Transform3D.IDENTITY, BodyMesh.BOTH)
	body.box(Vector3(1.02, 0.82, -0.28), Vector3(0.08, 0.08, 0.08), Palette.ORANGE, 0.2)
	var mi := MeshInstance3D.new()
	mi.mesh = body.commit()
	mi.material_override = _light_material(ghost, ok)
	root.add_child(mi)
	if ghost:
		return
	var lamp := OmniLight3D.new()
	lamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.35)
	lamp.light_energy = 2.6
	lamp.omni_range = 4.6
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, 1.15, 0.35)
	root.add_child(lamp)
	if selected_works == cave.world_to_tile(root.position):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.96
		torus.outer_radius = 1.08
		torus.rings = 12
		torus.ring_segments = 6
		ring.mesh = torus
		ring.position = Vector3(0, 0.04, 0)
		ring.scale = Vector3(1, 0.35, 1)
		ring.material_override = RockFactory.material_for("hazard")
		root.add_child(ring)


func set_selected_works(tile: Vector2i) -> void:
	var previous := selected_works
	selected_works = tile
	if previous.x >= 0 and has_works(previous) and _nodes.has(previous):
		_redraw_works(previous)
	if tile.x >= 0 and has_works(tile) and _nodes.has(tile):
		_redraw_works(tile)


func _redraw_works(tile: Vector2i) -> void:
	var root := _nodes[tile] as Node3D
	for child in root.get_children():
		root.remove_child(child)
		child.free()
	_draw_works(root, false)


func exit_tile(tile: Vector2i) -> Vector2i:
	var dirs: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
	for dir in dirs:
		var next := tile + dir
		if cave.level.in_bounds(next) and not cave.is_blocked(next) and not _built.has(next) and not _sites.has(next):
			return next
	return cave.nearest_open(tile)


func tile_seed(pos: Vector3) -> int:
	return int(pos.x * 13.0 + pos.z * 7.0)


func _path_material(ghost: bool, ok: bool, stripe: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.82
	mat.albedo_color = Palette.ORANGE if stripe else Palette.GUNMETAL.lerp(Palette.CONCRETE, 0.35)
	if ghost:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Palette.with_alpha(Palette.ORANGE if ok else Palette.SLATE, 0.55)
	return mat


func _light_material(ghost: bool, ok: bool) -> StandardMaterial3D:
	if not ghost:
		return MinerRig.worn_material()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Palette.with_alpha(Palette.ORANGE if ok else Palette.SLATE, 0.5)
	mat.vertex_color_use_as_albedo = true
	return mat
