class_name QuadRig
extends Node3D

## Four-wheel cave car. It faces -Z. A cream body sits over a gunmetal chassis,
## with a seat for the driver and a small hauler bed at the back. Four wheels
## carry it, and a collected lump rides in the bed.

const KEY_LIGHT_LAYER := MinerRig.KEY_LIGHT_LAYER
const WHEEL_RADIUS := 0.20

var triangle_count: int = 0

var _body: Node3D
var _wheels: Array[Node3D] = []
var _carry: MeshInstance3D
var _carry_glow: OmniLight3D
var _ring: MeshInstance3D
var _lamps: Array[SpotLight3D] = []
var _plate: StandardMaterial3D
var _spin: float = 0.0
var _bob: float = 0.0


func build() -> void:
	_plate = MinerRig.worn_material()
	_body = _pivot("Body", Vector3.ZERO)
	_build_chassis()
	_build_body()
	_build_wheels()
	_build_carry()
	_build_ring()
	_build_lamps()


func set_selected(value: bool) -> void:
	_ring.visible = value
	for lamp in _lamps:
		lamp.light_energy = 2.4 if value else 1.6


func show_carry(kind: String) -> void:
	_carry.visible = kind != ""
	_carry_glow.visible = kind != ""
	if kind == "":
		return
	if kind == "ore":
		_carry.mesh = RockFactory.ore_mesh()
		_carry.material_override = RockFactory.material_for("ore_vein")
		_carry.scale = Vector3.ONE * 0.62
		_carry_glow.light_color = Palette.AMBER
	else:
		_carry.mesh = RockFactory.crystal_mesh()
		_carry.material_override = RockFactory.material_for("crystal_glow")
		_carry.scale = Vector3.ONE * 0.70
		_carry_glow.light_color = Palette.GREEN
	_carry_glow.light_energy = 0.65


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	if moving:
		_spin += delta * speed_scale * 11.0
		_bob += delta * speed_scale * 9.0
	else:
		_bob += delta * 1.8
	for wheel in _wheels:
		wheel.rotation.x = _spin
	_body.position.y = (0.014 * sin(_bob)) if moving else (0.004 * sin(_bob))
	if _carry.visible:
		_carry.rotate_y(delta * 1.1)


func _build_chassis() -> void:
	var mesh := _mesh()
	mesh.box(Vector3(0, 0.24, 0.02), Vector3(0.70, 0.07, 1.05), Palette.GUNMETAL, 0.32)
	mesh.box(Vector3(0, 0.28, 0.02), Vector3(0.56, 0.05, 0.88), Palette.SLATE, 0.26)
	_attach(_body, mesh)


func _build_body() -> void:
	var mesh := _mesh()
	# Cream shell, open enough for the seat and the rear bed.
	mesh.box(Vector3(0, 0.40, -0.08), Vector3(0.62, 0.16, 0.62), Palette.BONE, 0.16)
	mesh.box(Vector3(0, 0.50, -0.28), Vector3(0.50, 0.08, 0.22), Palette.BONE.darkened(0.06), 0.14)
	# Seat and a short back rest.
	mesh.box(Vector3(0, 0.50, 0.02), Vector3(0.34, 0.06, 0.28), Palette.SLATE, 0.18)
	mesh.box(Vector3(0, 0.64, 0.16), Vector3(0.32, 0.22, 0.06), Palette.GUNMETAL, 0.16)
	# Handlebar.
	mesh.tube([Vector3(-0.22, 0.62, -0.22), Vector3(0.22, 0.62, -0.22)], 0.018, Palette.GUNMETAL, 0.14)
	mesh.tube([Vector3(0, 0.50, -0.18), Vector3(0, 0.62, -0.22)], 0.016, Palette.GRAY, 0.14)
	# Small hauler bed.
	mesh.box(Vector3(0, 0.38, 0.42), Vector3(0.52, 0.05, 0.36), Palette.GRAY, 0.2)
	mesh.box(Vector3(-0.26, 0.48, 0.42), Vector3(0.04, 0.16, 0.36), Palette.CONCRETE, 0.18)
	mesh.box(Vector3(0.26, 0.48, 0.42), Vector3(0.04, 0.16, 0.36), Palette.CONCRETE, 0.18)
	mesh.box(Vector3(0, 0.48, 0.58), Vector3(0.52, 0.16, 0.04), Palette.CONCRETE, 0.18)
	# Orange charge panel and headlights.
	mesh.box(Vector3(0.32, 0.42, -0.06), Vector3(0.02, 0.08, 0.22), Palette.ORANGE, 0.05)
	for x in [-0.18, 0.18]:
		mesh.box(Vector3(x, 0.40, -0.40), Vector3(0.12, 0.10, 0.04), Palette.CONCRETE, 0.14)
	_attach(_body, mesh)

	var glow := _glow(Palette.WHITE.lerp(Palette.AMBER, 0.35), 1.5)
	for x in [-0.18, 0.18]:
		var lens := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.04
		sphere.height = 0.08
		sphere.radial_segments = 8
		sphere.rings = 4
		lens.mesh = sphere
		lens.position = Vector3(x, 0.40, -0.43)
		lens.material_override = glow
		lens.layers = 1 | KEY_LIGHT_LAYER
		_body.add_child(lens)


func _build_wheels() -> void:
	var spots := [
		Vector3(-0.46, WHEEL_RADIUS, -0.34),
		Vector3(0.46, WHEEL_RADIUS, -0.34),
		Vector3(-0.46, WHEEL_RADIUS, 0.36),
		Vector3(0.46, WHEEL_RADIUS, 0.36),
	]
	for spot in spots:
		var wheel := _pivot("Wheel", spot)
		_wheels.append(wheel)
		var mesh := _mesh()
		mesh.loft([
			[0.06, WHEEL_RADIUS, WHEEL_RADIUS, 0, 0],
			[-0.06, WHEEL_RADIUS, WHEEL_RADIUS, 0, 0],
		], Palette.GUNMETAL, 0.2, 0.35, 10, 0.15, Transform3D.IDENTITY, BodyMesh.BOTH)
		mesh.loft([
			[0.074, 0.09, 0.09, 0, 0],
			[-0.074, 0.09, 0.09, 0, 0],
		], Palette.BONE, 0.12, 0.22, 8, 0.2, Transform3D.IDENTITY, BodyMesh.BOTH)
		var mi := _attach(wheel, mesh)
		mi.rotation_degrees = Vector3(0, 0, 90)


func _build_carry() -> void:
	_carry = MeshInstance3D.new()
	_carry.position = Vector3(0.0, 0.58, 0.42)
	_carry.visible = false
	_carry.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(_carry)
	_carry_glow = OmniLight3D.new()
	_carry_glow.light_energy = 0.0
	_carry_glow.omni_range = 1.5
	_carry_glow.shadow_enabled = false
	_carry_glow.position = Vector3(0.0, 0.66, 0.42)
	_carry_glow.visible = false
	_body.add_child(_carry_glow)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.74
	torus.rings = 12
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.03, 0)
	_ring.scale = Vector3(1, 0.4, 1)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)


func _build_lamps() -> void:
	for x in [-0.18, 0.18]:
		var lamp := SpotLight3D.new()
		lamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.4)
		lamp.light_energy = 1.6
		lamp.spot_range = 7.0
		lamp.spot_angle = 28.0
		lamp.spot_attenuation = 0.6
		lamp.shadow_enabled = false
		lamp.position = Vector3(x, 0.42, -0.42)
		lamp.rotation_degrees = Vector3(-12, 0, 0)
		_body.add_child(lamp)
		_lamps.append(lamp)


func _mesh() -> BodyMesh:
	var body := BodyMesh.new(52)
	body.grime = 0.45
	return body


func _pivot(node_name: String, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	add_child(node)
	return node


func _attach(parent: Node3D, body: BodyMesh) -> MeshInstance3D:
	triangle_count += body.triangle_count()
	var mi := MeshInstance3D.new()
	mi.mesh = body.commit()
	mi.material_override = _plate
	mi.layers = 1 | KEY_LIGHT_LAYER
	parent.add_child(mi)
	return mi


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat
