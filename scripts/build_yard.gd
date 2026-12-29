class_name BuildYard
extends Node3D

## Player-built light pods and paths. A click marks a site and spends ore.
## Miners then construct it. Lights must stand near the Tool Store or a
## finished light pod. Finished paths speed miners up.

const LIGHT := "light"
const PATH := "path"
const LIGHT_RANGE := 3
const PATH_SPEED := 1.3
const LIGHT_COST := 3
const PATH_COST := 1
const LIGHT_TIME := 3.2
const PATH_TIME := 1.4

var cave: CaveWorld
var store_tiles: Array[Vector2i] = []

## Finished builds. tile -> "light" or "path"
var _built: Dictionary = {}
## Unfinished sites. tile -> {kind, progress, cost}
var _sites: Dictionary = {}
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
	return LIGHT_COST if kind == LIGHT else PATH_COST


func build_time(kind: String) -> float:
	return LIGHT_TIME if kind == LIGHT else PATH_TIME


func has_path(tile: Vector2i) -> bool:
	return str(_built.get(tile, "")) == PATH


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
	if cave.is_blocked(tile) or not cave.is_explored(tile):
		return "Build on floor the crew can reach"
	if _built.has(tile) or _sites.has(tile):
		return "Something is already built there"
	if kind == LIGHT:
		if cave.is_base_deck(tile):
			return "Light pods cannot stand on the Tool Store deck"
		if not _near_building(tile):
			return "Light pods must be near a building"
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
		if _built[other] == LIGHT and _chebyshev(tile, other) <= LIGHT_RANGE:
			return true
	return false


func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _on_tile_blocked(tile: Vector2i) -> void:
	if _sites.has(tile):
		Game.add_ore(int(_sites[tile]["cost"]))
		_sites.erase(tile)
	elif _built.has(tile):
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
	else:
		_draw_light(root, false)


func _rebuild_ghost(kind: String, ok: bool) -> void:
	for child in _ghost.get_children():
		child.queue_free()
	if kind == PATH:
		_draw_path(_ghost, true, ok)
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
