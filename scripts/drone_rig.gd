class_name DroneRig
extends VehicleRig

## Flying camcorder. A cream tape body with one big lens hangs between four
## ducted fans. Two reels turn behind the tape window, and a three-finger claw
## under the belly holds the lump. The selection ring stays on the floor below.

const FANS := Vector3(0.31, 0.21, 0.29)

var _rotors: Array[Node3D] = []
var _bob: float = 0.0
var _lean: float = 0.0
var _floor_drop: float = 1.18


func build(floor_drop: float = 1.18) -> void:
	_seed = 70
	_floor_drop = floor_drop
	_lamp_energy = Vector2(1.4, 2.2)
	_body = _pivot("Body", Vector3.ZERO, self)
	_build_body()
	_build_fans()
	_build_claw()
	_build_carry(Vector3(0, -0.17, 0.02), 0.55, 1.3)
	_build_ring(0.44, 0.52)
	place_ring(floor_drop)
	_add_lamp(Vector3(0, 0.16, -0.38), -28.0, 6.5, 32.0)


func place_ring(floor_drop: float) -> void:
	_floor_drop = floor_drop
	if _ring:
		_ring.position.y = 0.03 - _floor_drop


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	_tick_parts(delta, moving, speed_scale)
	for i in _rotors.size():
		# Neighbouring fans turn opposite ways, as they would to cancel torque.
		_rotors[i].rotate_y(delta * (26.0 if moving else 17.0) * (1.0 if i == 0 or i == 3 else -1.0))
	_bob += delta * (7.5 if moving else 3.4)
	_body.position.y = 0.03 * sin(_bob)
	_lean = move_toward(_lean, -0.20 if moving else 0.0, delta * 0.9)
	_body.rotation = Vector3(_lean, 0, 0.025 * sin(_bob * 0.6))


func _build_body() -> void:
	var mesh := _mesh()
	mesh.extrude(PackedVector2Array([
		Vector2(-0.29, 0.10), Vector2(-0.32, 0.14), Vector2(-0.30, 0.28), Vector2(-0.24, 0.33),
		Vector2(0.20, 0.33), Vector2(0.36, 0.25), Vector2(0.36, 0.17), Vector2(0.28, 0.10),
	]), 0.28, 0.03, Palette.BONE, 0.10)
	mesh.case(Vector3(0, 0.09, 0.0), Vector3(0.23, 0.06, 0.46), 0.015, Palette.GUNMETAL, 0.25)
	# Tape window on the lid, with an orange cassette label at its edge.
	mesh.case(Vector3(0, 0.335, -0.02), Vector3(0.23, 0.02, 0.31), 0.008, Palette.SLATE, 0.05)
	mesh.box(Vector3(0, 0.342, 0.155), Vector3(0.23, 0.014, 0.035), Palette.ORANGE, 0.1)
	mesh.box(Vector3(0, 0.342, 0.182), Vector3(0.23, 0.014, 0.012), Palette.AMBER, 0.1)
	# Lens barrel, stepped like a zoom.
	var barrel := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.205, -0.30))
	mesh.loft([
		[0.13, 0.112, 0.112, 0, 0], [0.09, 0.118, 0.118, 0, 0], [0.085, 0.098, 0.098, 0, 0], [0.0, 0.098, 0.098, 0, 0],
	], Palette.GUNMETAL, 0.05, 0.1, 12, 0.0, barrel, BodyMesh.TOP)
	mesh.loft([[0.134, 0.088, 0.088, 0, 0], [0.128, 0.088, 0.088, 0, 0]], Palette.BLACK, 0.0, 0.0, 12, 0.0, barrel, BodyMesh.TOP)
	mesh.loft([[0.060, 0.103, 0.103, 0, 0], [0.035, 0.103, 0.103, 0, 0]], Palette.ORANGE, 0.1, 0.1, 12, 0.0, barrel)
	# Viewfinder on the shoulder, and a pair of raked tail fins.
	mesh.case(Vector3(0.10, 0.385, -0.17), Vector3(0.11, 0.09, 0.17), 0.015, Palette.GUNMETAL, 0.1)
	for side in [-1.0, 1.0]:
		var rake := Basis(Vector3.BACK, -0.35 * side)
		mesh.case(Vector3(0.12 * side, 0.36, 0.31), Vector3(0.022, 0.17, 0.12), 0.008, Palette.BONE, 0.12, rake)
		mesh.box(Vector3(0.15 * side, 0.445, 0.31), Vector3(0.028, 0.035, 0.12), Palette.ORANGE, 0.1, rake)
		for i in 3:
			mesh.box(Vector3(0.141 * side, 0.27 - float(i) * 0.022, 0.15), Vector3(0.008, 0.010, 0.12), Palette.SLATE, 0.0)
	mesh.tube([Vector3(-0.09, 0.32, -0.20), Vector3(-0.11, 0.58, -0.14)], 0.006, Palette.CONCRETE, 0.1)
	mesh.box(Vector3(-0.11, 0.59, -0.14), Vector3(0.024, 0.03, 0.024), Palette.ORANGE, 0.0)
	_attach(_body, mesh)

	for z in [-0.085, 0.060]:
		_add_reel(Vector3(0, 0.355, z), 0.066)
	_add_screen("wave", Vector3(0.10, 0.388, -0.0835), Vector2(0.085, 0.065), Vector3.UP, Vector3.BACK)
	_add_stencil("D-2", Vector3(-0.1405, 0.225, -0.10), 0.10, Vector3.UP, Vector3.LEFT)
	_add_stencil("D-2", Vector3(0.1405, 0.225, -0.10), 0.10, Vector3.UP, Vector3.RIGHT)
	# The iris: a lit ring around a small bright pupil.
	var iris := TorusMesh.new()
	iris.inner_radius = 0.050
	iris.outer_radius = 0.066
	iris.rings = 12
	iris.ring_segments = 4
	_add(_body, iris, _glow(Palette.ORANGE, 1.3), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.205, -0.435)))
	_add_light_box(Vector3(0, 0.205, -0.436), Vector3(0.045, 0.045, 0.014), _lamp_color(), 1.5, Basis(Vector3.BACK, PI * 0.25))
	# Record light.
	_add_blinker(Vector3(-0.085, 0.300, -0.318), Vector3(0.03, 0.03, 0.02))


func _build_fans() -> void:
	var frame := _mesh()
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var end := -1.0 if i < 2 else 1.0
		var hub := Vector3(FANS.x * side, FANS.y, FANS.z * end)
		_duct(frame, hub, 0.150, 0.186, 0.085, Palette.BONE)
		# Motor bridge across the duct, and the boom back to the body.
		frame.box(hub + Vector3(0, -0.03, 0), Vector3(0.31, 0.02, 0.03), Palette.GUNMETAL, 0.1)
		frame.box(hub + Vector3(0, -0.03, 0), Vector3(0.03, 0.02, 0.31), Palette.GUNMETAL, 0.1)
		frame.tube([Vector3(0.10 * side, 0.17, 0.12 * end), Vector3(0.20 * side, 0.18, 0.20 * end)], 0.030, Palette.GUNMETAL, 0.2)
		# Orange bumper on the outer corner of each duct.
		var corner := Basis(Vector3.UP, atan2(side, end))
		frame.box(hub + corner * Vector3(0, 0, 0.186), Vector3(0.15, 0.055, 0.03), Palette.ORANGE if end < 0.0 else Palette.GUNMETAL, 0.12, corner)
		_add_rotor(hub + Vector3(0, 0.012, 0))
	_attach(_body, frame)
	for side in [-1.0, 1.0]:
		_add_blinker(Vector3(0.44 * side, 0.21, 0.42), Vector3(0.03, 0.03, 0.03))


## Hollow fan shroud. The section runs up the inside, over the lip, and down the
## outside, so both walls face outwards.
func _duct(mesh: BodyMesh, hub: Vector3, inner: float, outer: float, height: float, color: Color) -> void:
	var low := -height * 0.5
	var high := height * 0.5
	var xform := Transform3D(Basis.IDENTITY, hub)
	mesh.loft([[low, inner, inner, 0, 0], [high, inner, inner, 0, 0]], Palette.SLATE, 0.0, 0.0, 14, 0.0, xform)
	mesh.loft([[high, inner, inner, 0, 0], [high + 0.008, (inner + outer) * 0.5, (inner + outer) * 0.5, 0, 0]], color, 0.0, 0.0, 14, 0.0, xform)
	mesh.loft([[high + 0.008, (inner + outer) * 0.5, (inner + outer) * 0.5, 0, 0], [high - 0.008, outer, outer, 0, 0]], color, 0.0, 0.1, 14, 0.0, xform)
	mesh.loft([[high - 0.008, outer, outer, 0, 0], [low, outer * 0.94, outer * 0.94, 0, 0]], color, 0.1, 0.25, 14, 0.0, xform)


func _add_rotor(pos: Vector3) -> void:
	var rotor := _pivot("Rotor", pos, _body)
	var mesh := _mesh()
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * float(i) / 3.0)
		mesh.box(turn * Vector3(0, 0, 0.078), Vector3(0.045, 0.008, 0.125), Palette.GRAY, 0.1, turn * Basis(Vector3.BACK, 0.35))
	mesh.loft([[0.028, 0.018, 0.018, 0, 0], [-0.015, 0.032, 0.032, 0, 0]], Palette.ORANGE, 0.0, 0.1, 6, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
	_attach(rotor, mesh)
	_rotors.append(rotor)


func _build_claw() -> void:
	var mesh := _mesh()
	mesh.loft([[0.07, 0.060, 0.060, 0, 0.02], [0.02, 0.070, 0.070, 0, 0.02], [-0.02, 0.045, 0.045, 0, 0.02]], Palette.GRAY, 0.1, 0.3, 8, 0.0, Transform3D.IDENTITY, BodyMesh.BOTH)
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * float(i) / 3.0)
		var root := Vector3(0, 0, 0.02)
		mesh.tube([
			root + turn * Vector3(0, 0.0, 0.05), root + turn * Vector3(0, -0.06, 0.125),
			root + turn * Vector3(0, -0.16, 0.120), root + turn * Vector3(0, -0.22, 0.065),
		], 0.014, Palette.GUNMETAL, 0.15)
		mesh.box(root + turn * Vector3(0, -0.06, 0.125), Vector3(0.04, 0.04, 0.04), Palette.ORANGE, 0.15, turn)
	_attach(_body, mesh)
