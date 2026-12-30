class_name VehicleRig
extends Node3D

## Shared kit for the crew's machines. They face -Z and read as one product line:
## chamfered cream cases over a gunmetal frame, tape reels, amber CRTs, stencils,
## hazard plates, and blinkers. Subclasses assemble the parts and set the sizes.

const KEY_LIGHT_LAYER := MinerRig.KEY_LIGHT_LAYER
const ALONG_X := Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3.ZERO)
const SCREEN_SIZE := Vector2i(48, 32)

var triangle_count: int = 0

var _body: Node3D
var _ring: MeshInstance3D
var _carry: MeshInstance3D
var _carry_glow: OmniLight3D
var _carry_scale: float = 0.8
var _lamps: Array[SpotLight3D] = []
var _lamp_energy := Vector2(1.8, 2.6)
var _wheels: Array[Node3D] = []
var _wheel_radius: float = 0.2
var _reels: Array[Node3D] = []
var _blinkers: Array[MeshInstance3D] = []
var _screens: Array[StandardMaterial3D] = []
var _time: float = 0.0
var _seed: int = 40

static var _paint: StandardMaterial3D
static var _screen_textures: Dictionary = {}


func set_selected(value: bool) -> void:
	_ring.visible = value
	for lamp in _lamps:
		lamp.light_energy = _lamp_energy.y if value else _lamp_energy.x


func show_carry(kind: String) -> void:
	_carry.visible = kind != ""
	_carry_glow.visible = kind != ""
	if kind == "":
		return
	if kind == "ore":
		_carry.mesh = RockFactory.ore_mesh()
		_carry.material_override = RockFactory.material_for("ore_vein")
		_carry.scale = Vector3.ONE * _carry_scale * 0.88
		_carry_glow.light_color = Palette.AMBER
	else:
		_carry.mesh = RockFactory.crystal_mesh()
		_carry.material_override = RockFactory.material_for("crystal_glow")
		_carry.scale = Vector3.ONE * _carry_scale
		_carry_glow.light_color = Palette.GREEN


## Moves the parts every machine shares. speed is in local units per second.
func _tick_parts(delta: float, moving: bool, speed: float) -> void:
	_time += delta
	if moving:
		for wheel in _wheels:
			wheel.rotate_x(-delta * speed / _wheel_radius)
	for reel in _reels:
		reel.rotate_y(-delta * (5.0 if moving else 1.1))
	for i in _blinkers.size():
		_blinkers[i].visible = fposmod(_time * 1.1 + float(i) * 0.5, 1.0) < 0.55
	# The trace steps sideways a pixel at a time, like a slow phosphor sweep.
	var step := floorf(_time * (14.0 if moving else 5.0)) / float(SCREEN_SIZE.x)
	for screen in _screens:
		screen.uv1_offset.x = fposmod(step, 1.0)
	if _carry.visible:
		_carry.rotate_y(delta * 1.2)


## One treaded wheel mesh, shared by every wheel on the machine.
func _build_wheels(spots: Array, radius: float, width: float, lugs: int) -> void:
	_wheel_radius = radius
	var mesh := _mesh()
	var w := width * 0.5
	var tread := radius * 0.93
	mesh.loft([
		[w, radius * 0.74, radius * 0.74, 0, 0],
		[w * 0.72, tread, tread, 0, 0],
		[-w * 0.72, tread, tread, 0, 0],
		[-w, radius * 0.74, radius * 0.74, 0, 0],
	], Palette.SLATE.lerp(Palette.GUNMETAL, 0.45), 0.25, 0.25, 12, 0.0, ALONG_X, BodyMesh.BOTH)
	for i in lugs:
		var turn := Basis(Vector3.RIGHT, TAU * float(i) / float(lugs))
		mesh.box(turn * Vector3(0, tread, 0), Vector3(width * 0.84, radius * 0.15, radius * 0.26), Palette.GUNMETAL, 0.3, turn)
	for side in [-1.0, 1.0]:
		mesh.loft([
			[w + 0.012, radius * 0.36, radius * 0.36, 0, 0],
			[w - 0.01, radius * 0.56, radius * 0.56, 0, 0],
		] if side > 0.0 else [
			[-w + 0.01, radius * 0.56, radius * 0.56, 0, 0],
			[-w - 0.012, radius * 0.36, radius * 0.36, 0, 0],
		], Palette.BONE, 0.15, 0.25, 8, 0.0, ALONG_X, BodyMesh.BOTH)
		mesh.box(Vector3(side * (w + 0.014), 0, 0), Vector3(0.02, radius * 0.24, radius * 0.24), Palette.ORANGE, 0.1)
		for i in 4:
			var spoke := Basis(Vector3.RIGHT, TAU * (float(i) + 0.5) / 4.0)
			mesh.box(Vector3(side * (w + 0.004), 0, 0) + spoke * Vector3(0, radius * 0.38, 0), Vector3(0.016, radius * 0.16, radius * 0.12), Palette.SLATE, 0.1, spoke)
	var shared := mesh.commit()
	for spot in spots:
		var wheel := _pivot("Wheel", spot, self)
		_wheels.append(wheel)
		triangle_count += mesh.triangle_count()
		_add(wheel, shared, _paint_material(), Transform3D.IDENTITY)


## Tape reel lying flat: a cream flange with three windows onto the dark tape.
func _add_reel(pos: Vector3, radius: float) -> void:
	var reel := _pivot("Reel", pos, _body)
	var mesh := _mesh()
	mesh.loft([[0.012, radius, radius, 0, 0], [-0.012, radius, radius, 0, 0]], Palette.BONE, 0.05, 0.1, 14, 0.0, Transform3D.IDENTITY, BodyMesh.BOTH)
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * float(i) / 3.0)
		mesh.box(turn * Vector3(0, 0.012, radius * 0.60), Vector3(radius * 0.72, 0.008, radius * 0.42), Palette.SLATE, 0.0, turn)
	mesh.loft([[0.034, radius * 0.18, radius * 0.18, 0, 0], [0.010, radius * 0.24, radius * 0.24, 0, 0]], Palette.ORANGE, 0.0, 0.1, 6, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
	_attach(reel, mesh)
	_reels.append(reel)


## Amber CRT facing along normal, with up pointing to the top of the picture.
func _add_screen(kind: String, pos: Vector3, size: Vector2, up: Vector3, normal: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _screen_texture(kind)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_screens.append(mat)
	_add(_body, _quad(size), mat, _facing(pos, up, normal))


func _add_hazard(pos: Vector3, size: Vector2, up: Vector3, normal: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.88, 0.84)
	mat.albedo_texture = RockFactory.hazard_texture()
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Keep the stripes square and about the same width on every plate.
	mat.uv1_scale = Vector3(size.x, size.y, 1.0) / 0.26
	_add(_body, _quad(size), mat, _facing(pos, up, normal))


func _add_stencil(text: String, pos: Vector3, height: float, up: Vector3, normal: Vector3, color: Color = Palette.SLATE) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = load("res://assets/fonts/JetBrainsMono-Bold.ttf")
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = height / 48.0
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.layers = 1 | KEY_LIGHT_LAYER
	label.transform = _facing(pos, up, normal)
	_body.add_child(label)


func _add_light_box(pos: Vector3, size: Vector3, color: Color, energy: float, basis := Basis.IDENTITY) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _add(_body, shape, _glow(color, energy), Transform3D(basis, pos))


func _add_blinker(pos: Vector3, size: Vector3, color: Color = Palette.ORANGE) -> void:
	_blinkers.append(_add_light_box(pos, size, color, 1.8))


func _lamp_color() -> Color:
	return Palette.WHITE.lerp(Palette.AMBER, 0.32)


func _add_lamp(pos: Vector3, pitch_degrees: float, reach: float, angle: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.4)
	lamp.light_energy = _lamp_energy.x
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_attenuation = 0.6
	lamp.shadow_enabled = false
	lamp.position = pos
	lamp.rotation_degrees = Vector3(pitch_degrees, 0, 0)
	_body.add_child(lamp)
	_lamps.append(lamp)


func _build_carry(pos: Vector3, lump_scale: float, reach: float) -> void:
	_carry_scale = lump_scale
	_carry = MeshInstance3D.new()
	_carry.position = pos
	_carry.visible = false
	_carry.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(_carry)
	_carry_glow = OmniLight3D.new()
	_carry_glow.light_energy = 0.7
	_carry_glow.omni_range = reach
	_carry_glow.shadow_enabled = false
	_carry_glow.position = pos + Vector3(0, 0.08, 0)
	_carry_glow.visible = false
	_body.add_child(_carry_glow)


func _build_ring(inner: float, outer: float) -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 16
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.03, 0)
	_ring.scale = Vector3(1, 0.4, 1)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)


func _mesh() -> BodyMesh:
	_seed += 1
	var body := BodyMesh.new(_seed)
	body.grime = 0.4
	return body


func _pivot(node_name: String, pos: Vector3, parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	parent.add_child(node)
	return node


func _attach(parent: Node3D, body: BodyMesh) -> void:
	triangle_count += body.triangle_count()
	_add(parent, body.commit(), _paint_material(), Transform3D.IDENTITY)


func _add(parent: Node3D, mesh: Mesh, mat: Material, xform: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xform
	mi.layers = 1 | KEY_LIGHT_LAYER
	parent.add_child(mi)
	return mi


static func _facing(pos: Vector3, up: Vector3, normal: Vector3) -> Transform3D:
	var y := up.normalized()
	var z := normal.normalized()
	return Transform3D(Basis(y.cross(z), y, z), pos)


static func _quad(size: Vector2) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	return quad


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


## Cleaner than the crew's plating, so pale panels read as painted cases. Broad
## smudges and a few scratches, without the rust blooms.
static func _paint_material() -> StandardMaterial3D:
	if _paint:
		return _paint
	var smudge := FastNoiseLite.new()
	smudge.seed = 5
	smudge.frequency = 0.045
	var fine := FastNoiseLite.new()
	fine.seed = 12
	fine.frequency = 0.3
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := 0.82 + fine.get_noise_2d(x, y) * 0.07 - maxf(0.0, smudge.get_noise_2d(x, y)) * 0.34
			var c := Color(v, v * 0.985, v * 0.95)
			if fine.get_noise_2d(x * 0.22, y * 4.0) > 0.50:
				c = c.darkened(0.28)
			img.set_pixel(x, y, c)
	_paint = StandardMaterial3D.new()
	_paint.roughness = 1.0
	_paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.albedo_texture = ImageTexture.create_from_image(img)
	_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_paint.uv1_triplanar = true
	_paint.uv1_scale = Vector3.ONE * 1.4
	return _paint


## "wave" is an oscilloscope trace, "text" is rows of readout. Both tile sideways.
static func _screen_texture(kind: String) -> Texture2D:
	if _screen_textures.has(kind):
		return _screen_textures[kind]
	var w := SCREEN_SIZE.x
	var h := SCREEN_SIZE.y
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var c := Palette.ORANGE_DIM.darkened(0.72 if y % 2 == 0 else 0.84)
			if kind == "wave" and (x % 12 == 0 or y == h / 2):
				c = Palette.ORANGE_DIM.darkened(0.45)
			img.set_pixel(x, y, c)
	var bright := Palette.AMBER.lerp(Palette.WHITE, 0.25)
	if kind == "wave":
		var last := h / 2
		for x in w + 1:
			var t := TAU * float(x) / float(w)
			var level := int(round(h * 0.5 + h * 0.26 * sin(t * 2.0) + h * 0.12 * sin(t * 5.0)))
			for y in range(mini(last, level), maxi(last, level) + 2):
				img.set_pixel(x % w, clampi(y, 0, h - 1), bright)
			last = level
	else:
		for row in 6:
			var x := 2
			while x < w - 4:
				var run := 2 + absi(hash(Vector2i(row, x))) % 6
				if x + run >= w:
					break
				for i in run:
					for y in 2:
						img.set_pixel(x + i, 3 + row * 5 + y, bright if row != 2 else Palette.ORANGE)
				x += run + 2
	var tex := ImageTexture.create_from_image(img)
	_screen_textures[kind] = tex
	return tex
