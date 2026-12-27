class_name RockFactory
extends RefCounted

## Procedural sci-fi mining materials, textures, and detail meshes.

static var _crystal_mesh: ArrayMesh
static var _ore_mesh: ArrayMesh
static var _materials: Dictionary = {}
static var _textures: Dictionary = {}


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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	match kind:
		"loose":
			mat.albedo_color = Color(0.70, 0.54, 0.36)
			mat.roughness = 0.94
			mat.albedo_texture = _texture_for("loose")
		"hard":
			mat.albedo_color = Color(0.46, 0.44, 0.42)
			mat.roughness = 0.8
			mat.albedo_texture = _texture_for("hard")
		"solid":
			mat.albedo_color = Color(0.20, 0.19, 0.20)
			mat.roughness = 0.7
			mat.albedo_texture = _texture_for("solid")
		"ore":
			mat.albedo_color = Color(0.58, 0.42, 0.26)
			mat.albedo_texture = _texture_for("ore")
		"crystal":
			mat.albedo_color = Color(0.38, 0.48, 0.46)
			mat.albedo_texture = _texture_for("crystal")
		"unstable":
			mat.albedo_color = Color(0.62, 0.38, 0.26)
			mat.albedo_texture = _texture_for("unstable")
			mat.emission_enabled = true
			mat.emission = Color(0.35, 0.12, 0.05)
			mat.emission_energy_multiplier = 0.35
		"rubble":
			mat.albedo_color = Color(0.46, 0.36, 0.26)
			mat.roughness = 0.96
			mat.albedo_texture = _texture_for("rubble")
		"roof":
			mat.albedo_color = Color(0.07, 0.065, 0.06)
			mat.roughness = 0.95
			mat.albedo_texture = _texture_for("roof")
			mat.uv1_triplanar = false
		"floor":
			mat.albedo_color = Color(0.36, 0.28, 0.20)
			mat.roughness = 0.95
			mat.albedo_texture = _texture_for("floor")
			mat.uv1_triplanar = false
		"base_floor":
			mat.albedo_color = Color(0.30, 0.32, 0.33)
			mat.metallic = 0.15
			mat.roughness = 0.7
			mat.uv1_triplanar = false
		"ore_vein":
			mat.albedo_color = Color(0.78, 0.52, 0.18)
			mat.metallic = 0.62
			mat.roughness = 0.32
			mat.emission_enabled = true
			mat.emission = Color(0.45, 0.26, 0.06)
			mat.emission_energy_multiplier = 0.25
			mat.uv1_triplanar = false
		"crystal_glow":
			mat.albedo_color = Color(0.22, 0.78, 0.72)
			mat.emission_enabled = true
			mat.emission = Color(0.12, 0.72, 0.62)
			mat.emission_energy_multiplier = 1.7
			mat.roughness = 0.22
			mat.uv1_triplanar = false
		"suit":
			mat.albedo_color = Color(0.38, 0.42, 0.36)
			mat.roughness = 0.7
			mat.uv1_triplanar = false
		"suit_dark":
			mat.albedo_color = Color(0.18, 0.20, 0.19)
			mat.roughness = 0.65
			mat.uv1_triplanar = false
		"helmet":
			mat.albedo_color = Color(0.55, 0.58, 0.52)
			mat.metallic = 0.2
			mat.roughness = 0.4
			mat.uv1_triplanar = false
		"visor":
			mat.albedo_color = Color(0.08, 0.14, 0.16)
			mat.metallic = 0.4
			mat.roughness = 0.18
			mat.uv1_triplanar = false
		"lamp":
			mat.albedo_color = Color(0.95, 0.88, 0.62)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.86, 0.5)
			mat.emission_energy_multiplier = 1.1
			mat.uv1_triplanar = false
		"prefab":
			mat.albedo_color = Color(0.34, 0.37, 0.38)
			mat.metallic = 0.35
			mat.roughness = 0.48
			mat.uv1_triplanar = false
		"prefab_dark":
			mat.albedo_color = Color(0.16, 0.18, 0.19)
			mat.metallic = 0.4
			mat.roughness = 0.5
			mat.uv1_triplanar = false
		"hazard":
			mat.albedo_color = Color(0.72, 0.48, 0.16)
			mat.roughness = 0.55
			mat.uv1_triplanar = false
		_:
			mat.albedo_color = Color(0.5, 0.5, 0.5)
			mat.uv1_triplanar = false
	_materials[kind] = mat
	return mat


static func _texture_for(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, _texel(kind, x, y))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	return tex


static func _texel(kind: String, x: int, y: int) -> Color:
	var n := _noise(x, y, kind.hash())
	var n2 := _noise(x * 2, y * 2, kind.hash() + 17)
	match kind:
		"loose":
			var c := Color(0.55, 0.42, 0.28).lerp(Color(0.78, 0.62, 0.40), n)
			if n2 > 0.72:
				c = c.darkened(0.18)
			return c
		"hard":
			return Color(0.28, 0.27, 0.26).lerp(Color(0.50, 0.48, 0.46), n * 0.7)
		"solid":
			var c := Color(0.08, 0.08, 0.09).lerp(Color(0.22, 0.21, 0.22), n * 0.55)
			if n2 > 0.8:
				c = c.lightened(0.08)
			return c
		"ore":
			var c := Color(0.40, 0.30, 0.20).lerp(Color(0.58, 0.42, 0.26), n)
			var vein := absf(sin(float(x) * 0.35 + float(y) * 0.18 + n * 4.0))
			if vein > 0.82:
				c = Color(0.82, 0.55, 0.18)
			return c
		"crystal":
			var c := Color(0.22, 0.30, 0.30).lerp(Color(0.34, 0.46, 0.44), n)
			if n2 > 0.78:
				c = Color(0.25, 0.85, 0.76)
			return c
		"unstable":
			return Color(0.42, 0.24, 0.16).lerp(Color(0.66, 0.40, 0.26), n)
		"rubble":
			return Color(0.30, 0.24, 0.18).lerp(Color(0.50, 0.38, 0.26), n)
		"roof":
			return Color(0.06, 0.055, 0.05).lerp(Color(0.14, 0.12, 0.11), n * 0.5)
		"floor":
			return Color(0.24, 0.19, 0.14).lerp(Color(0.40, 0.32, 0.22), n)
		_:
			return Color(0.5, 0.5, 0.5)


static func _noise(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 1274126177) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	return float(n & 0x7fffffff) / 2147483647.0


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
		st.add_vertex(top)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(bot)
		st.add_vertex(b)
		st.add_vertex(a)
	st.generate_normals()
	return st.commit()


static func _make_ore_nugget() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.16, 0.22)
	var st := SurfaceTool.new()
	st.create_from(box, 0)
	return st.commit()
