class_name RockFactory
extends RefCounted

## Procedural materials and detail meshes, all driven by Palette.

const TEXTURE_SIZE := 64
const UNSTABLE_GLOW := 0.35

static var _crystal_mesh: ArrayMesh
static var _ore_mesh: ArrayMesh
static var _materials: Dictionary = {}
static var _textures: Dictionary = {}


static func crystal_mesh() -> ArrayMesh:
	if _crystal_mesh == null:
		_crystal_mesh = _make_crystal_cluster()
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
		"loose", "hard", "solid", "ore", "crystal", "unstable", "rubble":
			mat.albedo_texture = _texture_for(kind)
			mat.uv1_scale = Vector3.ONE * 0.30
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			if kind == "unstable":
				mat.emission_enabled = true
				mat.emission = Palette.ORANGE_DIM
				mat.emission_energy_multiplier = UNSTABLE_GLOW
		"roof", "floor", "base_floor", "water":
			mat.albedo_texture = _texture_for(kind)
			mat.uv1_triplanar = false
			mat.uv1_scale = Vector3.ONE * 0.25
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
		"ore_vein":
			mat.albedo_color = Palette.AMBER
			mat.metallic = 0.55
			mat.roughness = 0.28
			mat.emission_enabled = true
			mat.emission = Palette.ORANGE
			mat.emission_energy_multiplier = 0.95
			mat.uv1_triplanar = false
		"crystal_glow", "glow":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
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
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Palette.ORANGE
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.uv1_triplanar = false
		_:
			mat.albedo_color = Palette.GRAY
			mat.uv1_triplanar = false
	_materials[kind] = mat
	return mat


static func hazard_texture() -> Texture2D:
	return _texture_for("hazard")


## Average colour of a wall kind, for debris and loose stone.
static func tone(kind: String) -> Color:
	match kind:
		"hard":
			return Palette.GRAY
		"solid":
			return Palette.GUNMETAL
		"ore":
			return Palette.GRAY.lerp(Palette.AMBER, 0.35)
		"crystal":
			return Palette.CONCRETE.lerp(Palette.BONE, 0.4)
		"unstable":
			return Palette.ORANGE_DIM.lerp(Palette.GRAY, 0.35)
		_:
			return Palette.GRAY.lerp(Palette.CONCRETE, 0.35)


static func _texture_for(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var size := 32 if kind in ["suit", "prefab", "hazard"] else TEXTURE_SIZE
	var layers := {}
	if size == TEXTURE_SIZE:
		layers = _noise_layers(kind)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, _texel(kind, x, y) if layers.is_empty() else _ground_texel(kind, x, y, layers))
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	return tex


## Tileable noise: broad patches, crack network (low on cell borders), and veins.
static func _noise_layers(kind: String) -> Dictionary:
	var patch := FastNoiseLite.new()
	patch.seed = kind.hash() % 1000
	patch.frequency = 0.035
	var cells := FastNoiseLite.new()
	cells.seed = kind.hash() % 777
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	# Warped, so cracks wander instead of drawing neat paving stones.
	cells.domain_warp_enabled = true
	cells.domain_warp_amplitude = 14.0
	cells.domain_warp_frequency = 0.05
	cells.frequency = 0.055 if kind in ["hard", "solid"] else 0.085
	var vein := FastNoiseLite.new()
	vein.seed = kind.hash() % 555
	vein.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	vein.fractal_octaves = 2
	vein.frequency = 0.022
	return {
		"patch": patch.get_seamless_image(TEXTURE_SIZE, TEXTURE_SIZE),
		"cells": cells.get_seamless_image(TEXTURE_SIZE, TEXTURE_SIZE),
		"vein": vein.get_seamless_image(TEXTURE_SIZE, TEXTURE_SIZE),
	}


static func _ground_texel(kind: String, x: int, y: int, layers: Dictionary) -> Color:
	var patch: float = (layers["patch"] as Image).get_pixel(x, y).r
	var cell: float = (layers["cells"] as Image).get_pixel(x, y).r
	var vein: float = (layers["vein"] as Image).get_pixel(x, y).r
	var grit := _noise(x, y, kind.hash() % 4096)
	var crack := 1.0 - smoothstep(0.03, 0.13, cell)
	var c: Color
	match kind:
		"loose":
			c = Palette.GRAY.lerp(Palette.CONCRETE, 0.10 + patch * 0.50)
			c = c.darkened(crack * 0.46)
		"hard":
			c = Palette.GUNMETAL.lerp(Palette.GRAY, 0.55 + patch * 0.45).darkened(crack * 0.48)
			if cell > 0.62:
				c = c.lightened(0.07)
		"solid":
			c = Palette.SLATE.lerp(Palette.GUNMETAL, patch).darkened(crack * 0.55)
		"ore":
			c = Palette.GRAY.lerp(Palette.CONCRETE, patch * 0.6).darkened(crack * 0.35)
			if vein > 0.80:
				c = Palette.ORANGE_DIM.lerp(Palette.AMBER, grit)
		"crystal":
			c = Palette.CONCRETE.lerp(Palette.BONE, patch * 0.7)
			if crack > 0.5:
				c = Palette.GREEN.lerp(Palette.WHITE, 0.18 + grit * 0.28)
		"unstable":
			c = Palette.ORANGE_DIM.lerp(Palette.CONCRETE, 0.15 + patch * 0.5).darkened(crack * 0.85)
		"rubble":
			c = Palette.GUNMETAL.lerp(Palette.CONCRETE, 0.3 + cell * 0.7).darkened(crack * 0.6)
		"roof":
			return Palette.BLACK.lerp(Palette.SLATE, patch * 0.55 + grit * 0.10).darkened(crack * 0.3)
		"base_floor":
			return _deck_texel(x, y, patch, grit)
		"water":
			c = Palette.WATER_DEEP.lerp(Palette.WATER, 0.48 + patch * 0.40)
			if grit > 0.78:
				c = c.lerp(Palette.WATER_LIGHT, 0.42)
			elif grit < 0.14:
				c = c.darkened(0.08)
			return c
		_:
			# Packed dust and gravel, kept quiet so miners stand out against it.
			c = Palette.SLATE.lerp(Palette.GRAY, 0.30 + patch * 0.34).darkened(crack * 0.16)
			if grit > 0.90:
				c = c.lerp(Palette.CONCRETE, 0.30)
			elif grit < 0.08:
				c = c.darkened(0.30)
	return c.darkened(grit * 0.14)


## Steel deck: two-unit plates with seams, corner bolts and tread bars.
static func _deck_texel(x: int, y: int, patch: float, grit: float) -> Color:
	var u := x % 32
	var v := y % 32
	var c := Palette.SLATE.lerp(Palette.GUNMETAL, 0.45 + patch * 0.35)
	if u == 0 or v == 0:
		return Palette.BLACK
	if u == 1 or v == 1:
		return c.lightened(0.10)
	if (u in [4, 28]) and (v in [4, 28]):
		return Palette.CONCRETE
	if u > 6 and u < 26 and v > 6 and v < 26 and (u + (v if (u / 4 + v / 4) % 2 == 0 else -v)) % 8 == 0:
		c = c.lightened(0.12)
	if patch > 0.72:
		c = c.lerp(Palette.ORANGE_DIM, 0.10)
	return c.darkened(grit * 0.12)


static func _texel(kind: String, x: int, y: int) -> Color:
	var n := _noise(x, y, kind.hash())
	var grit := _noise(x * 3, y * 3, kind.hash() + 9)
	match kind:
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


## Helmet-sized cluster. Facets carry their own green-to-white tones, so it
## glows without clipping to a flat white blob.
static func _make_crystal_cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones := [
		Palette.GREEN,
		Palette.GREEN.lerp(Palette.WHITE, 0.62),
		Palette.GREEN.lerp(Palette.GREEN_DIM, 0.35),
		Palette.GREEN.lerp(Palette.WHITE, 0.32),
		Palette.GREEN_DIM.lerp(Palette.GREEN, 0.45),
	]
	var shards := [
		[Vector3(0, -0.02, 0), Vector3(0, 0, 0.10), 0.095, 0.27],
		[Vector3(-0.06, -0.03, -0.01), Vector3(0.1, 0, 0.62), 0.062, 0.19],
		[Vector3(0.06, -0.03, -0.02), Vector3(-0.2, 0, -0.55), 0.068, 0.20],
	]
	for shard in shards:
		var xform := Transform3D(Basis.from_euler(shard[1]), shard[0])
		var radius: float = shard[2]
		var height: float = shard[3]
		for i in 5:
			var a := Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0)) * radius
			var b := Vector3(cos(TAU * (i + 1) / 5.0), 0, sin(TAU * (i + 1) / 5.0)) * radius
			var shoulder := Vector3(0, height * 0.55, 0)
			var tip := Vector3(0, height, 0)
			var root := Vector3(0, -radius * 0.9, 0)
			st.set_color(tones[i])
			for v in [a, b + shoulder, b, a, a + shoulder, b + shoulder, root, a, b]:
				st.add_vertex(xform * v)
			st.set_color((tones[(i + 1) % 5] as Color).lerp(Palette.WHITE, 0.25))
			for v in [a + shoulder, tip, b + shoulder]:
				st.add_vertex(xform * v)
	st.generate_normals()
	return st.commit()


static func _make_ore_nugget() -> ArrayMesh:
	var body := BodyMesh.new(5)
	body.loft([
		[0.12, 0.07, 0.06, 0.02, 0.0],
		[0.05, 0.17, 0.13, 0.0, 0.01],
		[-0.05, 0.19, 0.15, -0.01, 0.0],
		[-0.12, 0.10, 0.09, 0.0, -0.01],
	], Palette.WHITE, 0.0, 0.1, 6, 0.3, Transform3D(Basis.from_euler(Vector3(0.3, 0.2, 0.25)), Vector3.ZERO), BodyMesh.BOTH)
	return body.commit()
