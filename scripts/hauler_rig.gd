class_name HaulerRig
extends Node3D

## Boxy wheeled hauler. It faces -Z. The body is two worn cases: a cream lower
## shell with round headlights, and a gray upper shell with an orange charge
## panel and a dark hatch. Four wheels carry it, and a collected lump rides on
## the hatch.

const KEY_LIGHT_LAYER := MinerRig.KEY_LIGHT_LAYER
const WHEEL_RADIUS := 0.175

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
	_body = _pivot("Body", Vector3(0, 0, 0))
	_build_chassis()
	_build_shell()
	_build_wheels()
	_build_carry()
	_build_ring()
	_build_lamps()


func set_selected(value: bool) -> void:
	_ring.visible = value
	for lamp in _lamps:
		lamp.light_energy = 2.6 if value else 1.8


func show_carry(kind: String) -> void:
	_carry.visible = kind != ""
	_carry_glow.visible = kind != ""
	if kind == "":
		return
	if kind == "ore":
		_carry.mesh = RockFactory.ore_mesh()
		_carry.material_override = RockFactory.material_for("ore_vein")
		_carry.scale = Vector3.ONE * 0.72
		_carry_glow.light_color = Palette.AMBER
	else:
		_carry.mesh = RockFactory.crystal_mesh()
		_carry.material_override = RockFactory.material_for("crystal_glow")
		_carry.scale = Vector3.ONE * 0.82
		_carry_glow.light_color = Palette.ORANGE
	_carry_glow.light_energy = 0.7


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	if moving:
		_spin += delta * speed_scale * 9.5
		_bob += delta * speed_scale * 10.0
	else:
		_bob += delta * 2.2
	for wheel in _wheels:
		wheel.rotation.x = _spin
	var lift := (0.012 * sin(_bob)) if moving else (0.004 * sin(_bob))
	_body.position.y = lift
	if _carry.visible:
		_carry.rotate_y(delta * 1.2)


func _build_chassis() -> void:
	var mesh := _mesh()
	mesh.box(Vector3(0, 0.22, 0), Vector3(0.62, 0.06, 0.78), Palette.GUNMETAL, 0.35)
	mesh.box(Vector3(0, 0.26, 0.02), Vector3(0.50, 0.05, 0.62), Palette.SLATE, 0.28)
	for x in [-0.28, 0.28]:
		for z in [-0.28, 0.28]:
			mesh.tube([Vector3(x, 0.20, z), Vector3(x, 0.34, z)], 0.025, Palette.GRAY, 0.22)
	_attach(_body, mesh)


func _build_shell() -> void:
	var mesh := _mesh()
	# Lower cream case, with a darker lip so the two shells read apart.
	mesh.box(Vector3(0, 0.40, 0.0), Vector3(0.70, 0.26, 0.90), Palette.BONE, 0.16)
	mesh.box(Vector3(0, 0.28, 0.0), Vector3(0.72, 0.04, 0.92), Palette.CONCRETE, 0.28)
	# Upper gray case and the dark hatch.
	mesh.box(Vector3(0.0, 0.60, 0.02), Vector3(0.66, 0.18, 0.74), Palette.GRAY.lerp(Palette.BONE, 0.28), 0.14)
	mesh.box(Vector3(-0.08, 0.71, 0.10), Vector3(0.34, 0.05, 0.28), Palette.SLATE, 0.2)
	mesh.box(Vector3(-0.08, 0.74, 0.10), Vector3(0.26, 0.02, 0.20), Palette.GUNMETAL, 0.18)
	# Charge panel on the right flank, and a round port beside it.
	mesh.box(Vector3(0.335, 0.60, -0.04), Vector3(0.02, 0.08, 0.28), Palette.ORANGE, 0.05)
	for i in 4:
		mesh.box(Vector3(0.348, 0.60, -0.12 + float(i) * 0.05), Vector3(0.012, 0.045, 0.028), Palette.ORANGE_DIM, 0.04)
	mesh.box(Vector3(0.335, 0.60, 0.24), Vector3(0.02, 0.07, 0.07), Palette.SLATE, 0.12)
	# Side mark plate and vent slots on the cream shell.
	mesh.box(Vector3(-0.355, 0.40, -0.06), Vector3(0.015, 0.10, 0.22), Palette.BONE.darkened(0.08), 0.12)
	for i in 3:
		mesh.box(Vector3(-0.362, 0.44 - float(i) * 0.035, -0.06), Vector3(0.01, 0.012, 0.14), Palette.SLATE, 0.1)
	for i in 4:
		mesh.box(Vector3(0.0, 0.38, -0.455), Vector3(0.018, 0.08, 0.012), Palette.SLATE, 0.12)
		mesh.box(Vector3(-0.06 + float(i) * 0.04, 0.38, -0.455), Vector3(0.012, 0.07, 0.01), Palette.GUNMETAL, 0.1)
	# Headlight housings.
	for x in [-0.20, 0.20]:
		mesh.box(Vector3(x, 0.40, -0.46), Vector3(0.13, 0.13, 0.04), Palette.CONCRETE, 0.16)
	# Control stick on the front of the upper case.
	mesh.tube([Vector3(-0.22, 0.69, -0.22), Vector3(-0.22, 0.82, -0.22)], 0.018, Palette.GUNMETAL, 0.15)
	mesh.box(Vector3(-0.22, 0.84, -0.22), Vector3(0.05, 0.04, 0.05), Palette.SLATE, 0.12)
	mesh.box(Vector3(-0.20, 0.86, -0.24), Vector3(0.02, 0.02, 0.02), Palette.ORANGE, 0.04)
	_attach(_body, mesh)

	var glow := _glow(Palette.WHITE.lerp(Palette.AMBER, 0.35), 1.6)
	for x in [-0.20, 0.20]:
		var lens := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.045
		sphere.height = 0.09
		sphere.radial_segments = 8
		sphere.rings = 4
		lens.mesh = sphere
		lens.position = Vector3(x, 0.40, -0.485)
		lens.material_override = glow
		lens.layers = 1 | KEY_LIGHT_LAYER
		_body.add_child(lens)

	var panel := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.012, 0.055, 0.16)
	panel.mesh = quad
	panel.position = Vector3(0.352, 0.615, -0.06)
	panel.material_override = _glow(Palette.ORANGE, 1.4)
	panel.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(panel)


func _build_wheels() -> void:
	var spots := [
		Vector3(-0.42, WHEEL_RADIUS, -0.32),
		Vector3(0.42, WHEEL_RADIUS, -0.32),
		Vector3(-0.42, WHEEL_RADIUS, 0.32),
		Vector3(0.42, WHEEL_RADIUS, 0.32),
	]
	for spot in spots:
		var wheel := _pivot("Wheel", spot)
		_wheels.append(wheel)
		var mesh := _mesh()
		mesh.loft([
			[0.055, WHEEL_RADIUS, WHEEL_RADIUS, 0, 0],
			[-0.055, WHEEL_RADIUS, WHEEL_RADIUS, 0, 0],
		], Palette.GUNMETAL, 0.2, 0.35, 10, 0.15, Transform3D.IDENTITY, BodyMesh.BOTH)
		mesh.loft([
			[0.068, 0.085, 0.085, 0, 0],
			[-0.068, 0.085, 0.085, 0, 0],
		], Palette.BONE, 0.12, 0.22, 8, 0.2, Transform3D.IDENTITY, BodyMesh.BOTH)
		mesh.box(Vector3(0, 0, 0), Vector3(0.13, 0.03, 0.03), Palette.SLATE, 0.15)
		var mi := _attach(wheel, mesh)
		mi.rotation_degrees = Vector3(0, 0, 90)


func _build_carry() -> void:
	_carry = MeshInstance3D.new()
	_carry.position = Vector3(0.06, 0.82, 0.08)
	_carry.visible = false
	_carry.layers = 1 | KEY_LIGHT_LAYER
	_body.add_child(_carry)
	_carry_glow = OmniLight3D.new()
	_carry_glow.light_energy = 0.0
	_carry_glow.omni_range = 1.6
	_carry_glow.shadow_enabled = false
	_carry_glow.position = Vector3(0.06, 0.90, 0.08)
	_carry_glow.visible = false
	_body.add_child(_carry_glow)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.62
	torus.rings = 12
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.03, 0)
	_ring.scale = Vector3(1, 0.4, 1)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)


func _build_lamps() -> void:
	for x in [-0.20, 0.20]:
		var lamp := SpotLight3D.new()
		lamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.4)
		lamp.light_energy = 1.8
		lamp.spot_range = 7.5
		lamp.spot_angle = 28.0
		lamp.spot_attenuation = 0.6
		lamp.shadow_enabled = false
		lamp.position = Vector3(x, 0.40, -0.48)
		lamp.rotation_degrees = Vector3(-12, 0, 0)
		_body.add_child(lamp)
		_lamps.append(lamp)


func _mesh() -> BodyMesh:
	var body := BodyMesh.new(40)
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
