class_name RockFactory
extends RefCounted

## Procedural low-poly sci-fi mining meshes and materials. No imported art.

const VARIANTS := 5

static var _rock_meshes: Dictionary = {}
static var _floor_mesh: ArrayMesh
static var _crystal_mesh: ArrayMesh
static var _ore_mesh: ArrayMesh
static var _materials: Dictionary = {}


static func rock_mesh(kind: String, variant: int) -> ArrayMesh:
	var key := "%s:%d" % [kind, variant % VARIANTS]
	if not _rock_meshes.has(key):
		_rock_meshes[key] = _make_rock(kind, variant % VARIANTS)
	return _rock_meshes[key]


static func floor_mesh() -> ArrayMesh:
	if _floor_mesh == null:
		_floor_mesh = _make_floor()
	return _floor_mesh


static func crystal_mesh() -> ArrayMesh:
	if _crystal_mesh == null:
		_crystal_mesh = _make_crystal_shard()
	return _crystal_mesh


static func ore_mesh() -> ArrayMesh:
	if _ore_mesh == null:
		_ore_mesh = _make_ore_nugget()
	return _ore_mesh


static func material_for(kind: String) -> StandardMaterial3D:
	if _materials.has(kind):
		return _materials[kind]
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.86
	mat.metallic = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	match kind:
		"loose":
			mat.albedo_color = Color(0.62, 0.48, 0.32)
			mat.roughness = 0.94
		"hard":
			mat.albedo_color = Color(0.40, 0.38, 0.36)
			mat.roughness = 0.8
		"solid":
			mat.albedo_color = Color(0.18, 0.17, 0.18)
			mat.roughness = 0.72
		"ore":
			mat.albedo_color = Color(0.50, 0.36, 0.22)
		"crystal":
			mat.albedo_color = Color(0.32, 0.42, 0.40)
		"unstable":
			mat.albedo_color = Color(0.52, 0.34, 0.24)
		"rubble":
			mat.albedo_color = Color(0.40, 0.32, 0.24)
			mat.roughness = 0.96
		"floor":
			mat.albedo_color = Color(0.34, 0.27, 0.20)
			mat.roughness = 0.95
		"base_floor":
			mat.albedo_color = Color(0.28, 0.30, 0.31)
			mat.metallic = 0.15
			mat.roughness = 0.7
		"ore_vein":
			mat.albedo_color = Color(0.78, 0.52, 0.18)
			mat.metallic = 0.62
			mat.roughness = 0.32
			mat.emission_enabled = true
			mat.emission = Color(0.45, 0.26, 0.06)
			mat.emission_energy_multiplier = 0.25
		"crystal_glow":
			mat.albedo_color = Color(0.22, 0.78, 0.72)
			mat.emission_enabled = true
			mat.emission = Color(0.12, 0.72, 0.62)
			mat.emission_energy_multiplier = 1.7
			mat.roughness = 0.22
		"suit":
			mat.albedo_color = Color(0.38, 0.42, 0.36)
			mat.roughness = 0.7
		"suit_dark":
			mat.albedo_color = Color(0.18, 0.20, 0.19)
			mat.roughness = 0.65
		"helmet":
			mat.albedo_color = Color(0.55, 0.58, 0.52)
			mat.metallic = 0.2
			mat.roughness = 0.4
		"visor":
			mat.albedo_color = Color(0.08, 0.14, 0.16)
			mat.metallic = 0.4
			mat.roughness = 0.18
		"lamp":
			mat.albedo_color = Color(0.95, 0.88, 0.62)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.86, 0.5)
			mat.emission_energy_multiplier = 1.1
		"prefab":
			mat.albedo_color = Color(0.34, 0.37, 0.38)
			mat.metallic = 0.35
			mat.roughness = 0.48
		"prefab_dark":
			mat.albedo_color = Color(0.16, 0.18, 0.19)
			mat.metallic = 0.4
			mat.roughness = 0.5
		"hazard":
			mat.albedo_color = Color(0.72, 0.48, 0.16)
			mat.roughness = 0.55
		_:
			mat.albedo_color = Color(0.5, 0.5, 0.5)
	_materials[kind] = mat
	return mat


static func variant_for(tile: Vector2i) -> int:
	return absi(tile.x * 19 + tile.y * 37)


static func yaw_for(tile: Vector2i) -> float:
	return float(variant_for(tile) % 12) * (TAU / 12.0)


static func _make_rock(kind: String, variant: int) -> ArrayMesh:
	var size := Vector3(2.04, 1.68, 2.04)
	var jitter := 0.12
	var subdiv := 3
	match kind:
		"loose":
			size = Vector3(2.00, 1.52, 2.00)
			jitter = 0.20
		"hard":
			size = Vector3(2.06, 1.82, 2.06)
			jitter = 0.08
		"solid":
			size = Vector3(2.08, 2.08, 2.08)
			jitter = 0.05
			subdiv = 2
		"ore", "crystal":
			size = Vector3(2.02, 1.70, 2.02)
			jitter = 0.11
		"unstable":
			size = Vector3(2.00, 1.60, 2.00)
			jitter = 0.16
		"rubble":
			size = Vector3(1.92, 0.92, 1.92)
			jitter = 0.22
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_faceted_block(st, size, jitter, subdiv, variant * 131 + kind.hash())
	if kind == "loose" or kind == "rubble":
		_add_faceted_block(
			st,
			Vector3(0.62, 0.38, 0.54),
			0.16,
			2,
			variant * 17 + 9,
			Vector3(0.42, size.y * 0.15, -0.28)
		)
	st.generate_normals()
	return st.commit()


static func _make_floor() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_faceted_block(st, Vector3(2.08, 0.16, 2.08), 0.012, 2, 11)
	st.generate_normals()
	return st.commit()


static func _make_crystal_shard() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 0.42, 0.0)
	var bot := Vector3(0.0, -0.18, 0.0)
	var ring := [
		Vector3(0.12, 0.06, 0.0),
		Vector3(0.0, 0.04, 0.11),
		Vector3(-0.11, 0.05, 0.0),
		Vector3(0.0, 0.03, -0.12),
	]
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		_tri(st, top, a, b)
		_tri(st, bot, b, a)
	st.generate_normals()
	return st.commit()


static func _make_ore_nugget() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_faceted_block(st, Vector3(0.28, 0.18, 0.22), 0.06, 2, 23)
	st.generate_normals()
	return st.commit()


static func _add_faceted_block(
	st: SurfaceTool,
	size: Vector3,
	jitter: float,
	subdiv: int,
	seed: int,
	offset: Vector3 = Vector3.ZERO
) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	for fi in 6:
		var grid: Array[Vector3] = []
		for iy in subdiv + 1:
			for ix in subdiv + 1:
				var p := _face_point(fi, float(ix) / float(subdiv), float(iy) / float(subdiv), hx, hy, hz)
				var edge := ix == 0 or iy == 0 or ix == subdiv or iy == subdiv
				var amp := jitter * (0.35 if edge else 1.0)
				p += Vector3(
					(_hash01(seed + fi * 91 + ix * 13 + iy * 7) - 0.5) * amp,
					(_hash01(seed + fi * 53 + ix * 17 + iy * 11) - 0.5) * amp,
					(_hash01(seed + fi * 29 + ix * 19 + iy * 5) - 0.5) * amp
				)
				grid.append(p + offset)
		for iy in subdiv:
			for ix in subdiv:
				var i00 := iy * (subdiv + 1) + ix
				var i10 := i00 + 1
				var i01 := i00 + (subdiv + 1)
				var i11 := i01 + 1
				_tri(st, grid[i00], grid[i10], grid[i11])
				_tri(st, grid[i00], grid[i11], grid[i01])


static func _face_point(face: int, u: float, v: float, hx: float, hy: float, hz: float) -> Vector3:
	var x := lerpf(-hx, hx, u)
	var y := lerpf(-hy, hy, v)
	var z := lerpf(-hz, hz, u)
	match face:
		0:
			return Vector3(x, hy, lerpf(-hz, hz, v))
		1:
			return Vector3(x, -hy, lerpf(hz, -hz, v))
		2:
			return Vector3(x, y, -hz)
		3:
			return Vector3(lerpf(hx, -hx, u), y, hz)
		4:
			return Vector3(-hx, y, lerpf(hz, -hz, u))
		_:
			return Vector3(hx, y, lerpf(-hz, hz, u))


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _hash01(n: int) -> float:
	var x := (n * 1103515245 + 12345) & 0x7fffffff
	return float(x) / 2147483647.0
