class_name DroneRig
extends Node3D

## Small quadcopter collector. It faces -Z. A cream body carries an orange charge
## panel, four gunmetal rotors spin above short arms, and a claw under the belly
## holds a collected lump. The selection ring stays on the floor below the hover.

const KEY_LIGHT_LAYER := MinerRig.KEY_LIGHT_LAYER

var triangle_count: int = 0

var _body: Node3D
var _rotors: Array[Node3D] = []
var _carry: MeshInstance3D
var _carry_glow: OmniLight3D
var _ring: MeshInstance3D
var _lamp: SpotLight3D
var _plate: StandardMaterial3D
var _spin: float = 0.0
var _bob: float = 0.0
var _floor_drop: float = 1.18


func build(floor_drop: float = 1.18) -> void:
	_floor_drop = floor_drop
	_plate = MinerRig.worn_material()
	_body = _pivot("Body", Vector3.ZERO)
	_build_body()
	_build_rotors()
	_build_carry()
	_build_ring()
	_build_lamp()


func place_ring(floor_drop: float) -> void:
	_floor_drop = floor_drop
	if _ring:
		_ring.position.y = 0.03 - _floor_drop


func set_selected(value: bool) -> void:
	_ring.visible = value
	if _lamp:
		_lamp.light_energy = 2.2 if value else 1.4


func show_carry(kind: String) -> void:
	_carry.visible = kind != ""
	_carry_glow.visible = kind != ""
	if kind == "":
		return
	if kind == "ore":
		_carry.mesh = RockFactory.ore_mesh()
		_carry.material_override = RockFactory.material_for("ore_vein")
		_carry.scale = Vector3.ONE * 0.48
		_carry_glow.light_color = Palette.AMBER
	else:
		_carry.mesh = RockFactory.crystal_mesh()
		_carry.material_override = RockFactory.material_for("crystal_glow")
		_carry.scale = Vector3.ONE * 0.55
		_carry_glow.light_color = Palette.GREEN
	_carry_glow.light_energy = 0.65


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	_spin += delta * (18.0 if moving else 11.0) * speed_scale
	_bob += delta * (7.5 if moving else 3.4)
	for rotor in _rotors:
		rotor.rotation.y = _spin
	_body.position.y = 0.03 * sin(_bob)
	if _carry.visible:
		_carry.rotate_y(delta * 1.4)


func _build_body() -> void:
	var mesh := _mesh()
	mesh.box(Vector3(0, 0.16, 0), Vector3(0.42, 0.16, 0.50), Palette.BONE, 0.16)
	mesh.box(Vector3(0, 0.08, 0), Vector3(0.44, 0.04, 0.52), Palette.CONCRETE, 0.24)
	mesh.box(Vector3(0, 0.27, 0.02), Vector3(0.34, 0.08, 0.36), Palette.GRAY.lerp(Palette.BONE, 0.22), 0.14)
	mesh.box(Vector3(0.0, 0.32, 0.04), Vector3(0.16, 0.03, 0.14), Palette.SLATE, 0.16)
	mesh.box(Vector3(0.22, 0.18, -0.02), Vector3(0.02, 0.06, 0.18), Palette.ORANGE, 0.05)
	for i in 3:
		mesh.box(Vector3(0.232, 0.18, -0.08 + float(i) * 0.05), Vector3(0.01, 0.03, 0.024), Palette.ORANGE_DIM, 0.04)
	mesh.box(Vector3(0, 0.16, -0.26), Vector3(0.16, 0.08, 0.04), Palette.CONCRETE, 0.14)
	mesh.tube([Vector3(0, 0.08, 0.02), Vector3(0, -0.06, 0.02)], 0.018, Palette.GUNMETAL, 0.18)
	mesh.box(Vector3(-0.05, -0.08, 0.02), Vector3(0.03, 0.08, 0.03), Palette.SLATE, 0.12)
	mesh.box(Vector3(0.05, -0.08, 0.02), Vector3(0.03, 0.08, 0.03), Palette.SLATE, 0.12)
	for x in [-0.28, 0.28]:
		for z in [-0.28, 0.28]:
			mesh.tube([Vector3(signf(x) * 0.12, 0.18, signf(z) * 0.14), Vector3(x, 0.22, z)], 0.018, Palette.GUNMETAL, 0.2)
			mesh.box(Vector3(x, 0.24, z), Vector3(0.08, 0.04, 0.08), Palette.SLATE, 0.14)
	_attach(_body, mesh)

	var lens := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.035
	sphere.height = 0.07
	sphere.radial_segments = 8
	sphere.rings = 4
	lens.mesh = sphere
	lens.position = Vector3(0, 0.16, -0.285)
	lens.material_override = _glow(Palette.WHITE.lerp(Palette.AMBER, 0.3), 1.5)
	lens.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(lens)

	var panel := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.01, 0.04, 0.12)
	panel.mesh = quad
	panel.position = Vector3(0.236, 0.19, -0.03)
	panel.material_override = _glow(Palette.ORANGE, 1.3)
	panel.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(panel)


func _build_rotors() -> void:
	var spots := [
		Vector3(-0.28, 0.28, -0.28),
		Vector3(0.28, 0.28, -0.28),
		Vector3(-0.28, 0.28, 0.28),
		Vector3(0.28, 0.28, 0.28),
	]
	for spot in spots:
		var rotor := _pivot("Rotor", spot)
		_rotors.append(rotor)
		var mesh := _mesh()
		mesh.loft([
			[0.012, 0.16, 0.035, 0, 0],
			[-0.012, 0.16, 0.035, 0, 0],
		], Palette.GUNMETAL, 0.16, 0.22, 8, 0.7, Transform3D.IDENTITY, BodyMesh.BOTH)
		mesh.loft([
			[0.012, 0.035, 0.16, 0, 0],
			[-0.012, 0.035, 0.16, 0, 0],
		], Palette.SLATE, 0.14, 0.2, 8, 0.7, Transform3D.IDENTITY, BodyMesh.BOTH)
		mesh.box(Vector3(0, 0.01, 0), Vector3(0.05, 0.03, 0.05), Palette.BONE, 0.1)
		_attach(rotor, mesh)


func _build_carry() -> void:
	_carry = MeshInstance3D.new()
	_carry.position = Vector3(0, -0.16, 0.02)
	_carry.visible = false
	_carry.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(_carry)
	_carry_glow = OmniLight3D.new()
	_carry_glow.light_energy = 0.0
	_carry_glow.omni_range = 1.3
	_carry_glow.shadow_enabled = false
	_carry_glow.position = Vector3(0, -0.12, 0.02)
	_carry_glow.visible = false
	_body.add_child(_carry_glow)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.44
	torus.rings = 12
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.03 - _floor_drop, 0)
	_ring.scale = Vector3(1, 0.4, 1)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)


func _build_lamp() -> void:
	_lamp = SpotLight3D.new()
	_lamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.35)
	_lamp.light_energy = 1.4
	_lamp.spot_range = 6.5
	_lamp.spot_angle = 32.0
	_lamp.spot_attenuation = 0.65
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(0, 0.12, -0.22)
	_lamp.rotation_degrees = Vector3(-28, 0, 0)
	_body.add_child(_lamp)


func _mesh() -> BodyMesh:
	var body := BodyMesh.new(70)
	body.grime = 0.4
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
