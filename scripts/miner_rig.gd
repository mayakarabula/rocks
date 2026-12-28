class_name MinerRig
extends Node3D

## Procedural cassette-futurism miner: bulky coverall, hidden face, high pack,
## drill, and a cheap headlamp. Animation is sampled at a low frame rate.

const ANIM_FPS := 10.0

var suit_color: Color = Palette.BONE
var headlamp: SpotLight3D

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _tool: Node3D
var _carry: MeshInstance3D
var _carry_glow: OmniLight3D
var _beam: MeshInstance3D
var _ring: MeshInstance3D
var _indicator: MeshInstance3D

var _anim_time: float = 0.0
var _anim_frame: int = -1
var _pose: String = "idle"
var _selected: bool = false


func build(p_suit: Color) -> void:
	suit_color = p_suit
	_hips = _pivot("Hips", Vector3(0, 0.46, 0))
	_torso = _pivot("Torso", Vector3(0, 0.10, 0), _hips)
	_head = _pivot("Head", Vector3(0, 0.50, 0), _torso)
	_arm_l = _pivot("ArmL", Vector3(-0.24, 0.40, 0.0), _torso)
	_arm_r = _pivot("ArmR", Vector3(0.24, 0.40, 0.0), _torso)
	_leg_l = _pivot("LegL", Vector3(-0.11, 0.0, 0.0), _hips)
	_leg_r = _pivot("LegR", Vector3(0.11, 0.0, 0.0), _hips)

	var suit := _matte(suit_color)
	var suit_dark := _matte(suit_color.darkened(0.18))
	var pants := _matte(Palette.SLATE)
	var gear := _matte(Palette.GUNMETAL)
	var boot := _matte(Palette.BLACK)
	var helm := _matte(Palette.CONCRETE)
	var visor := _matte(Palette.BLACK)

	# Bottom-heavy coverall: wide hips, rounded chest, no neck.
	_mesh(_hips, _capsule(0.20, 0.28), Vector3(0, 0.02, 0.02), suit_dark, Vector3(1.18, 1.0, 0.95))
	_mesh(_torso, _capsule(0.22, 0.46), Vector3(0, 0.22, 0.0), suit, Vector3(1.22, 1.0, 0.92))
	_mesh(_torso, _sphere(0.20), Vector3(0, 0.40, 0.0), suit, Vector3(1.28, 0.72, 0.95))
	_mesh(_torso, _box(Vector3(0.46, 0.07, 0.34)), Vector3(0, 0.08, 0.0), RockFactory.material_for("hazard"))

	# High boxy pack sitting on the shoulders.
	_mesh(_torso, _box(Vector3(0.34, 0.38, 0.18)), Vector3(0, 0.32, 0.26), gear)
	_mesh(_torso, _box(Vector3(0.36, 0.07, 0.19)), Vector3(0, 0.50, 0.26), RockFactory.material_for("hazard"))
	_mesh(_torso, _box(Vector3(0.06, 0.22, 0.04)), Vector3(-0.12, 0.28, 0.10), gear)
	_mesh(_torso, _box(Vector3(0.06, 0.22, 0.04)), Vector3(0.12, 0.28, 0.10), gear)

	# Full-coverage helmet: dark visor band, painted highlight, chunky lamp, hazard accent.
	_mesh(_head, _sphere(0.178), Vector3(0, 0.04, 0.0), helm, Vector3(1.08, 0.96, 1.12))
	_mesh(_head, _box(Vector3(0.34, 0.045, 0.30)), Vector3(0, 0.16, 0.0), RockFactory.material_for("hazard"))
	_mesh(_head, _box(Vector3(0.30, 0.13, 0.10)), Vector3(0, 0.02, -0.16), visor)
	_mesh(_head, _box(Vector3(0.22, 0.025, 0.03)), Vector3(0, 0.055, -0.205), _matte(Palette.CONCRETE))
	_mesh(_head, _box(Vector3(0.14, 0.10, 0.12)), Vector3(0, 0.13, -0.18), gear)
	_mesh(_head, _box(Vector3(0.09, 0.07, 0.05)), Vector3(0, 0.13, -0.25), _lamp_mat())
	_indicator = _mesh(_head, _box(Vector3(0.055, 0.045, 0.045)), Vector3(0.13, 0.12, -0.12), _indicator_mat())
	_mesh(_head, _box(Vector3(0.08, 0.04, 0.10)), Vector3(-0.12, 0.15, 0.02), _matte(Palette.ORANGE))

	for arm in [_arm_l, _arm_r]:
		_mesh(arm, _capsule(0.075, 0.28), Vector3(0, -0.14, 0), suit, Vector3(1.15, 1.0, 1.15))
		_mesh(arm, _sphere(0.07), Vector3(0, -0.30, -0.02), gear)

	for leg in [_leg_l, _leg_r]:
		_mesh(leg, _cylinder(0.085, 0.34), Vector3(0, -0.18, 0), pants)
		_mesh(leg, _box(Vector3(0.16, 0.12, 0.24)), Vector3(0, -0.38, -0.04), boot)
		_mesh(leg, _box(Vector3(0.17, 0.04, 0.26)), Vector3(0, -0.44, -0.05), gear)

	_tool = _pivot("Tool", Vector3(0.02, -0.30, -0.10), _arm_r)
	_mesh(_tool, _cylinder(0.045, 0.36), Vector3(0, 0, -0.14), gear, Vector3.ONE, Vector3(90, 0, 0))
	_mesh(_tool, _box(Vector3(0.09, 0.09, 0.14)), Vector3(0, 0.0, 0.05), _matte(Palette.SLATE))
	var bit := CylinderMesh.new()
	bit.top_radius = 0.0
	bit.bottom_radius = 0.038
	bit.height = 0.16
	bit.radial_segments = 7
	bit.rings = 1
	_mesh(_tool, bit, Vector3(0, 0, -0.38), _matte(Palette.GRAY), Vector3.ONE, Vector3(90, 0, 0))

	_carry = MeshInstance3D.new()
	_carry.mesh = RockFactory.crystal_mesh()
	_carry.position = Vector3(0.0, 0.20, -0.40)
	_carry.scale = Vector3.ONE * 0.50
	_carry.visible = false
	_torso.add_child(_carry)

	_carry_glow = OmniLight3D.new()
	_carry_glow.light_color = Palette.ORANGE
	_carry_glow.light_energy = 2.4
	_carry_glow.omni_range = 2.8
	_carry_glow.omni_attenuation = 1.1
	_carry_glow.shadow_enabled = false
	_carry_glow.visible = false
	_carry.add_child(_carry_glow)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.48
	torus.rings = 8
	torus.ring_segments = 10
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.05, 0)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)

	headlamp = SpotLight3D.new()
	headlamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.35)
	headlamp.light_energy = 8.4
	headlamp.spot_range = 12.5
	headlamp.spot_angle = 38.0
	headlamp.spot_attenuation = 0.55
	headlamp.shadow_enabled = false
	headlamp.position = Vector3(0, 0.13, -0.24)
	headlamp.rotation_degrees = Vector3(16, 0, 0)
	_head.add_child(headlamp)

	_beam = MeshInstance3D.new()
	_beam.mesh = _beam_mesh()
	_beam.material_override = _beam_material()
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = Vector3(0, 0.13, -0.26)
	_beam.rotation_degrees = Vector3(16, 0, 0)
	_head.add_child(_beam)

	set_pose("idle", 0.0)


func set_selected(value: bool) -> void:
	_selected = value
	_ring.visible = value
	# One cheap cone per miner. Shadows stay off so mobile/web stays light.
	headlamp.shadow_enabled = false
	headlamp.light_energy = 9.6 if value else 8.4


func show_carry(kind: String) -> void:
	_carry.visible = kind != ""
	_carry_glow.visible = kind != ""
	if kind == "":
		return
	if kind == "ore":
		_carry.mesh = RockFactory.ore_mesh()
		_carry.material_override = RockFactory.material_for("ore_vein")
		_carry.scale = Vector3.ONE * 0.85
		_carry_glow.light_color = Palette.AMBER
		_carry_glow.light_energy = 1.6
	else:
		_carry.mesh = RockFactory.crystal_mesh()
		_carry.material_override = _carry_crystal_mat()
		_carry.scale = Vector3.ONE * 0.50
		_carry_glow.light_color = Palette.ORANGE
		_carry_glow.light_energy = 2.4


func tick(delta: float, pose: String) -> void:
	_pose = pose
	_anim_time += delta
	var frame := int(_anim_time * ANIM_FPS)
	if frame == _anim_frame:
		return
	_anim_frame = frame
	set_pose(pose, float(frame) / ANIM_FPS)


func set_pose(pose: String, time: float) -> void:
	_pose = pose
	var step := fmod(time * ANIM_FPS, 8.0)
	var swing := 0.0
	if pose == "walk" or pose == "carry":
		swing = sin(step / 8.0 * TAU)
	_hips.position.y = 0.46
	_hips.rotation = Vector3.ZERO
	_torso.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_arm_l.rotation = Vector3.ZERO
	_arm_r.rotation = Vector3.ZERO
	_leg_l.rotation = Vector3.ZERO
	_leg_r.rotation = Vector3.ZERO
	_tool.rotation = Vector3.ZERO
	_tool.visible = true

	match pose:
		"walk":
			_leg_l.rotation.x = swing * 0.55
			_leg_r.rotation.x = -swing * 0.55
			_arm_l.rotation.x = -swing * 0.40
			_arm_r.rotation.x = -0.35 + swing * 0.18
			_torso.rotation.z = swing * 0.05
			_hips.position.y = 0.46 + (0.025 if int(step) % 2 == 0 else 0.0)
			_head.rotation.x = -0.06
		"carry":
			_leg_l.rotation.x = swing * 0.42
			_leg_r.rotation.x = -swing * 0.42
			_arm_l.rotation.x = -1.05
			_arm_r.rotation.x = -1.05
			_arm_l.rotation.z = 0.18
			_arm_r.rotation.z = -0.18
			_tool.visible = false
			_torso.rotation.x = 0.08
			_hips.position.y = 0.46 + (0.02 if int(step) % 2 == 0 else 0.0)
		"dig":
			var strike := 1.0 if int(step) % 2 == 0 else 0.0
			_torso.rotation.x = 0.34 + strike * 0.12
			_arm_r.rotation.x = -1.35 - strike * 0.40
			_arm_l.rotation.x = -1.05 - strike * 0.18
			_arm_r.rotation.z = -0.18
			_arm_l.rotation.z = 0.16
			_leg_l.rotation.x = 0.22
			_leg_r.rotation.x = -0.12
			_head.rotation.x = 0.16
			_tool.rotation.x = -0.15 - strike * 0.40
		_:
			var breath := 1.0 if int(step) % 4 < 2 else 0.0
			_torso.rotation.x = 0.02 * breath
			_arm_l.rotation.x = 0.10
			_arm_r.rotation.x = -0.55
			_head.rotation.x = -0.04
			_hips.position.y = 0.46 + 0.01 * breath


func _pivot(node_name: String, pos: Vector3, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	(parent if parent else self).add_child(node)
	return node


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, scale := Vector3.ONE, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _matte(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


func _lamp_mat() -> StandardMaterial3D:
	var mat := _matte(Palette.WHITE)
	mat.emission_enabled = true
	mat.emission = Palette.AMBER.lerp(Palette.WHITE, 0.45)
	mat.emission_energy_multiplier = 3.4
	return mat


func _indicator_mat() -> StandardMaterial3D:
	var mat := _matte(Palette.ORANGE)
	mat.emission_enabled = true
	mat.emission = Palette.ORANGE
	mat.emission_energy_multiplier = 2.8
	return mat


func _carry_crystal_mat() -> StandardMaterial3D:
	var mat := _matte(Palette.WHITE)
	mat.emission_enabled = true
	mat.emission = Palette.ORANGE.lerp(Palette.WHITE, 0.35)
	mat.emission_energy_multiplier = 4.6
	return mat


func _beam_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/headlamp_beam.gdshader")
	mat.set_shader_parameter("beam_color", Palette.AMBER.lerp(Palette.WHITE, 0.28))
	mat.set_shader_parameter("beam_strength", 0.44)
	return mat


func _beam_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 3.6
	var radius := 1.20
	var segs := 8
	var tip := Vector3(0.0, 0.0, -0.04)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * radius, sin(a0) * radius * 0.72, -length)
		var p1 := Vector3(cos(a1) * radius, sin(a1) * radius * 0.72, -length)
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(tip)
		st.set_uv(Vector2(float(i) / float(segs), 1.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(float(i + 1) / float(segs), 1.0))
		st.add_vertex(p1)
	st.generate_normals()
	return st.commit()


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 4
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 7
	return mesh


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
