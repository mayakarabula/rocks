class_name BrickFactory
extends RefCounted

## Shared low-poly brick meshes and materials. No imported art.

static var _brick_mesh: ArrayMesh
static var _floor_mesh: ArrayMesh
static var _stud_mesh: ArrayMesh
static var _materials: Dictionary = {}


static func brick_mesh() -> ArrayMesh:
	if _brick_mesh == null:
		_brick_mesh = _make_brick(Vector3(1.82, 1.55, 1.82), true)
	return _brick_mesh


static func floor_mesh() -> ArrayMesh:
	if _floor_mesh == null:
		_floor_mesh = _make_brick(Vector3(1.92, 0.18, 1.92), false)
	return _floor_mesh


static func material_for(kind: String) -> StandardMaterial3D:
	if _materials.has(kind):
		return _materials[kind]
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.72
	mat.metallic = 0.0
	match kind:
		"loose":
			mat.albedo_color = Color(0.78, 0.55, 0.28)
		"hard":
			mat.albedo_color = Color(0.42, 0.45, 0.50)
		"solid":
			mat.albedo_color = Color(0.16, 0.15, 0.18)
			mat.roughness = 0.9
		"ore":
			mat.albedo_color = Color(0.86, 0.52, 0.12)
			mat.metallic = 0.25
			mat.roughness = 0.45
		"crystal":
			mat.albedo_color = Color(0.28, 0.82, 0.95)
			mat.emission_enabled = true
			mat.emission = Color(0.15, 0.55, 0.75)
			mat.emission_energy_multiplier = 0.55
			mat.roughness = 0.28
		"unstable":
			mat.albedo_color = Color(0.70, 0.32, 0.20)
		"rubble":
			mat.albedo_color = Color(0.38, 0.28, 0.20)
		"floor":
			mat.albedo_color = Color(0.30, 0.23, 0.16)
		"base_floor":
			mat.albedo_color = Color(0.22, 0.38, 0.42)
		_:
			mat.albedo_color = Color(0.7, 0.7, 0.7)
	_materials[kind] = mat
	return mat


static func miner_material(selected: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.18) if not selected else Color(0.45, 0.95, 0.42)
	mat.roughness = 0.55
	return mat


static func _make_brick(size: Vector3, with_studs: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3.ZERO, size)
	if with_studs:
		var stud_r := 0.16
		var stud_h := 0.16
		var y := size.y * 0.5 + stud_h * 0.5
		var ox := size.x * 0.22
		var oz := size.z * 0.22
		for sx in [-ox, ox]:
			for sz in [-oz, oz]:
				_add_cylinder(st, Vector3(sx, y, sz), stud_r, stud_h, 8)
	st.generate_normals()
	return st.commit()


static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var p := [
		center + Vector3(-hx, -hy, -hz),
		center + Vector3(hx, -hy, -hz),
		center + Vector3(hx, hy, -hz),
		center + Vector3(-hx, hy, -hz),
		center + Vector3(-hx, -hy, hz),
		center + Vector3(hx, -hy, hz),
		center + Vector3(hx, hy, hz),
		center + Vector3(-hx, hy, hz),
	]
	_quad(st, p[0], p[1], p[2], p[3]) # -Z
	_quad(st, p[5], p[4], p[7], p[6]) # +Z
	_quad(st, p[4], p[0], p[3], p[7]) # -X
	_quad(st, p[1], p[5], p[6], p[2]) # +X
	_quad(st, p[3], p[2], p[6], p[7]) # +Y
	_quad(st, p[4], p[5], p[1], p[0]) # -Y


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)


static func _add_cylinder(st: SurfaceTool, center: Vector3, radius: float, height: float, sides: int) -> void:
	var hh := height * 0.5
	var top: Array[Vector3] = []
	var bot: Array[Vector3] = []
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var x := cos(ang) * radius
		var z := sin(ang) * radius
		top.append(center + Vector3(x, hh, z))
		bot.append(center + Vector3(x, -hh, z))
	var top_c := center + Vector3(0, hh, 0)
	var bot_c := center + Vector3(0, -hh, 0)
	for i in sides:
		var j := (i + 1) % sides
		_quad(st, bot[i], bot[j], top[j], top[i])
		st.add_vertex(top_c)
		st.add_vertex(top[i])
		st.add_vertex(top[j])
		st.add_vertex(bot_c)
		st.add_vertex(bot[j])
		st.add_vertex(bot[i])
