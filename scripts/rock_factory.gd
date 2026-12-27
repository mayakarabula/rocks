class_name RockFactory
extends RefCounted

## Procedural materials and detail meshes, all driven by Palette.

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
	mat.roughness = 0.88
	mat.metallic = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	match kind:
		"loose":
			mat.albedo_color = Palette.CONCRETE
			mat.albedo_texture = _texture_for("loose")
		"hard":
			mat.albedo_color = Palette.CONCRETE
			mat.roughness = 0.78
			mat.albedo_texture = _texture_for("hard")
		"solid":
			mat.albedo_color = Palette.GUNMETAL
			mat.roughness = 0.7
			mat.albedo_texture = _texture_for("solid")
		"ore":
			mat.albedo_color = Palette.CONCRETE
			mat.albedo_texture = _texture_for("ore")
		"crystal":
			mat.albedo_color = Palette.BONE
			mat.albedo_texture = _texture_for("crystal")
		"unstable":
			mat.albedo_color = Palette.ORANGE_DIM
			mat.albedo_texture = _texture_for("unstable")
			mat.emission_enabled = true
			mat.emission = Palette.ORANGE
			mat.emission_energy_multiplier = 0.28
		"rubble":
			mat.albedo_color = Palette.CONCRETE
			mat.roughness = 0.96
			mat.albedo_texture = _texture_for("rubble")
		"roof":
			mat.albedo_color = Palette.SLATE
			mat.roughness = 0.96
			mat.albedo_texture = _texture_for("roof")
			mat.uv1_triplanar = false
		"floor":
			mat.albedo_color = Palette.SLATE
			mat.albedo_texture = _texture_for("floor")
			mat.uv1_triplanar = false
		"base_floor":
			mat.albedo_color = Palette.GUNMETAL
			mat.metallic = 0.2
			mat.roughness = 0.62
			mat.albedo_texture = _texture_for("base_floor")
			mat.uv1_triplanar = false
		"ore_vein":
			mat.albedo_color = Palette.AMBER
			mat.metallic = 0.55
			mat.roughness = 0.28
			mat.emission_enabled = true
			mat.emission = Palette.ORANGE
			mat.emission_energy_multiplier = 0.95
			mat.uv1_triplanar = false
		"crystal_glow":
			mat.albedo_color = Palette.WHITE
			mat.emission_enabled = true
			mat.emission = Palette.ORANGE
			mat.emission_energy_multiplier = 2.6
			mat.roughness = 0.16
			mat.uv1_triplanar = false
		"suit":
			mat.albedo_color = Palette.BONE
			mat.roughness = 0.72
			mat.albedo_texture = _texture_for("suit")
			mat.uv1_triplanar = false
		"suit_dark":
			mat.albedo_color = Palette.GUNMETAL
			mat.roughness = 0.6
			mat.uv1_triplanar = false
		"helmet":
			mat.albedo_color = Palette.CONCRETE
			mat.metallic = 0.18
			mat.roughness = 0.42
			mat.uv1_triplanar = false
		"visor":
			mat.albedo_color = Palette.BLACK
			mat.metallic = 0.35
			mat.roughness = 0.16
			mat.uv1_triplanar = false
		"lamp":
			mat.albedo_color = Palette.WHITE
			mat.emission_enabled = true
			mat.emission = Palette.WHITE
			mat.emission_energy_multiplier = 2.4
			mat.uv1_triplanar = false
		"prefab":
			mat.albedo_color = Palette.BONE
			mat.metallic = 0.12
			mat.roughness = 0.55
			mat.albedo_texture = _texture_for("prefab")
			mat.uv1_triplanar = false
		"prefab_dark":
			mat.albedo_color = Palette.GUNMETAL
			mat.metallic = 0.35
			mat.roughness = 0.48
			mat.uv1_triplanar = false
		"hazard":
			mat.albedo_color = Palette.ORANGE
			mat.roughness = 0.5
			mat.albedo_texture = _texture_for("hazard")
			mat.uv1_triplanar = false
		"select":
			mat.albedo_color = Palette.ORANGE
			mat.emission_enabled = true
			mat.emission = Palette.ORANGE
			mat.emission_energy_multiplier = 0.55
			mat.uv1_triplanar = false
		_:
			mat.albedo_color = Palette.GRAY
			mat.uv1_triplanar = false
	_materials[kind] = mat
	return mat


static func hazard_texture() -> Texture2D:
	return _texture_for("hazard")


static func _texture_for(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, _texel(kind, x, y))
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	return tex


static func _texel(kind: String, x: int, y: int) -> Color:
	var n := _noise(x, y, kind.hash())
	var grit := _noise(x * 3, y * 3, kind.hash() + 9)
	match kind:
		"loose":
			var c := Palette.GRAY.lerp(Palette.CONCRETE, 0.45 + n * 0.4)
			if grit > 0.7:
				c = c.darkened(0.1)
			return c
		"hard":
			return Palette.GRAY.lerp(Palette.CONCRETE, 0.25 + n * 0.45)
		"solid":
			return Palette.SLATE.lerp(Palette.GUNMETAL, n * 0.55)
		"ore":
			var c := Palette.GRAY.lerp(Palette.CONCRETE, n)
			var vein := absf(sin(float(x) * 0.55 + float(y) * 0.27 + n * 3.0))
			if vein > 0.68:
				c = Palette.AMBER.lerp(Palette.ORANGE, grit)
			return c
		"crystal":
			var c := Palette.CONCRETE.lerp(Palette.BONE, n)
			if grit > 0.62:
				c = Palette.ORANGE.lerp(Palette.WHITE, 0.45)
			return c
		"unstable":
			return Palette.ORANGE_DIM.lerp(Palette.ORANGE, n * 0.7)
		"rubble":
			return Palette.GUNMETAL.lerp(Palette.CONCRETE, n)
		"roof":
			var c := Palette.BLACK.lerp(Palette.SLATE, n * 0.55)
			if grit > 0.72:
				c = c.darkened(0.08)
			return c
		"floor":
			return Palette.BLACK.lerp(Palette.GUNMETAL, 0.42 + n * 0.38)
		"base_floor":
			var c := Palette.GUNMETAL.lerp(Palette.GRAY, n * 0.4)
			if (x + y) % 8 == 0:
				c = Palette.ORANGE_DIM
			return c
		"suit":
			var c := Palette.BONE.lerp(Palette.CONCRETE, n * 0.25)
			if grit > 0.82:
				c = c.darkened(0.12)
			return c
		"prefab":
			var c := Palette.BONE.lerp(Palette.CONCRETE, n * 0.2)
			if grit > 0.8:
				c = Palette.GRAY
			return c
		"hazard":
			return Palette.ORANGE if ((x + y) / 4) % 2 == 0 else Palette.BLACK
		_:
			return Palette.GRAY


static func _noise(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 1274126177) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	return float(n & 0x7fffffff) / 2147483647.0


static func _make_crystal_shard() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 0.58, 0.0)
	var bot := Vector3(0.0, -0.22, 0.0)
	var ring := [
		Vector3(0.16, 0.08, 0.0),
		Vector3(0.0, 0.05, 0.15),
		Vector3(-0.15, 0.07, 0.0),
		Vector3(0.0, 0.04, -0.16),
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
	box.size = Vector3(0.36, 0.22, 0.28)
	var st := SurfaceTool.new()
	st.create_from(box, 0)
	return st.commit()
