class_name HoverRig
extends VehicleRig

## Flying sled, stencilled HV-1. Four ducted fans hold a cream hull above the
## floor. The driver sits astride a ribbed seat, and a small rear bed holds one
## collected lump. The selection ring stays on the floor below.

const FANS := Vector3(0.46, 0.18, 0.42)
const SEAT := Vector3(0, 0.62, 0.10)
const PEG := Vector3(0.24, 0.34, -0.14)
const GRIP := Vector3(0.22, 0.84, -0.26)

var _rotors: Array[Node3D] = []
var _bob: float = 0.0
var _lean: float = 0.0
var _floor_drop: float = 0.96


func ride_seat() -> Vector3:
	return SEAT


func ride_peg() -> Vector3:
	return PEG


func ride_grip() -> Vector3:
	return GRIP


func build(floor_drop: float = 0.96) -> void:
	_seed = 84
	_floor_drop = floor_drop
	_lamp_energy = Vector2(1.5, 2.3)
	_body = _pivot("Body", Vector3.ZERO, self)
	_build_hull()
	_build_fans()
	_build_controls()
	_build_bed()
	_build_carry(Vector3(0, 0.50, 0.58), 0.68, 1.4)
	_build_ring(0.78, 0.88)
	place_ring(floor_drop)
	for x in [-0.12, 0.12]:
		_add_lamp(Vector3(x, 0.28, -0.62), -16.0, 7.0, 28.0)


func place_ring(floor_drop: float) -> void:
	_floor_drop = floor_drop
	if _ring:
		_ring.position.y = 0.03 - _floor_drop


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	_tick_parts(delta, moving, speed_scale)
	for i in _rotors.size():
		_rotors[i].rotate_y(delta * (24.0 if moving else 16.0) * (1.0 if i == 0 or i == 3 else -1.0))
	_bob += delta * (8.0 if moving else 3.2)
	_body.position.y = 0.028 * sin(_bob)
	_lean = move_toward(_lean, -0.12 if moving else 0.0, delta * 0.8)
	_body.rotation = Vector3(_lean, 0, 0.02 * sin(_bob * 0.55))


func _build_hull() -> void:
	var mesh := _mesh()
	mesh.case(Vector3(0, 0.28, 0.02), Vector3(0.42, 0.14, 1.18), 0.03, Palette.GUNMETAL, 0.28)
	mesh.case(Vector3(0, 0.40, -0.08), Vector3(0.50, 0.12, 0.86), 0.025, Palette.BONE, 0.14)
	mesh.case(Vector3(0, 0.48, -0.42), Vector3(0.34, 0.08, 0.28), 0.02, Palette.BONE, 0.12)
	mesh.box(Vector3(0, 0.47, -0.18), Vector3(0.36, 0.03, 0.08), Palette.ORANGE, 0.1)
	mesh.box(Vector3(0, 0.47, -0.08), Vector3(0.36, 0.03, 0.03), Palette.AMBER, 0.1)
	for side in [-1.0, 1.0]:
		mesh.case(Vector3(0.28 * side, 0.36, 0.08), Vector3(0.08, 0.10, 0.72), 0.015, Palette.BONE, 0.16)
		mesh.box(Vector3(0.30 * side, 0.42, -0.46), Vector3(0.10, 0.04, 0.16), Palette.ORANGE, 0.1)
	_attach(_body, mesh)
	_add_stencil("HV-1", Vector3(-0.252, 0.42, -0.06), 0.10, Vector3.UP, Vector3.LEFT)
	_add_stencil("HV-1", Vector3(0.252, 0.42, -0.06), 0.10, Vector3.UP, Vector3.RIGHT)
	_add_blinker(Vector3(0, 0.54, -0.52), Vector3(0.04, 0.04, 0.03))


func _build_fans() -> void:
	var frame := _mesh()
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var end := -1.0 if i < 2 else 1.0
		var hub := Vector3(FANS.x * side, FANS.y, FANS.z * end)
		_duct(frame, hub, 0.13, 0.17, 0.08, Palette.BONE)
		frame.box(hub + Vector3(0, -0.02, 0), Vector3(0.28, 0.02, 0.028), Palette.GUNMETAL, 0.1)
		frame.tube([Vector3(0.16 * side, 0.22, 0.16 * end), Vector3(0.34 * side, 0.18, 0.30 * end)], 0.026, Palette.GUNMETAL, 0.2)
		_add_rotor(hub + Vector3(0, 0.01, 0))
	_attach(_body, frame)


func _duct(mesh: BodyMesh, hub: Vector3, inner: float, outer: float, height: float, color: Color) -> void:
	var low := -height * 0.5
	var high := height * 0.5
	var xform := Transform3D(Basis.IDENTITY, hub)
	mesh.loft([[low, inner, inner, 0, 0], [high, inner, inner, 0, 0]], Palette.SLATE, 0.0, 0.0, 12, 0.0, xform)
	mesh.loft([[high, inner, inner, 0, 0], [high + 0.008, (inner + outer) * 0.5, (inner + outer) * 0.5, 0, 0]], color, 0.0, 0.0, 12, 0.0, xform)
	mesh.loft([[high + 0.008, (inner + outer) * 0.5, (inner + outer) * 0.5, 0, 0], [high - 0.008, outer, outer, 0, 0]], color, 0.0, 0.1, 12, 0.0, xform)
	mesh.loft([[high - 0.008, outer, outer, 0, 0], [low, outer * 0.94, outer * 0.94, 0, 0]], color, 0.1, 0.25, 12, 0.0, xform)


func _add_rotor(pos: Vector3) -> void:
	var rotor := _pivot("Rotor", pos, _body)
	var mesh := _mesh()
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * float(i) / 3.0)
		mesh.box(turn * Vector3(0, 0, 0.07), Vector3(0.04, 0.008, 0.11), Palette.GRAY, 0.1, turn * Basis(Vector3.BACK, 0.35))
	mesh.loft([[0.024, 0.016, 0.016, 0, 0], [-0.012, 0.028, 0.028, 0, 0]], Palette.ORANGE, 0.0, 0.1, 6, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
	_attach(rotor, mesh)
	_rotors.append(rotor)


func _build_controls() -> void:
	var mesh := _mesh()
	mesh.case(Vector3(0, 0.56, 0.10), Vector3(0.22, 0.08, 0.28), 0.02, Palette.SLATE, 0.08)
	mesh.tube([Vector3(-0.18, 0.62, -0.22), Vector3(0.18, 0.62, -0.22)], 0.016, Palette.GRAY, 0.12)
	mesh.tube([Vector3(-0.18, 0.62, -0.22), Vector3(-0.20, 0.78, -0.28)], 0.014, Palette.GRAY, 0.12)
	mesh.tube([Vector3(0.18, 0.62, -0.22), Vector3(0.20, 0.78, -0.28)], 0.014, Palette.GRAY, 0.12)
	mesh.box(Vector3(-0.20, 0.80, -0.28), Vector3(0.05, 0.04, 0.05), Palette.ORANGE, 0.1)
	mesh.box(Vector3(0.20, 0.80, -0.28), Vector3(0.05, 0.04, 0.05), Palette.ORANGE, 0.1)
	_attach(_body, mesh)
	_add_screen("wave", Vector3(0, 0.58, -0.30), Vector2(0.12, 0.08), Vector3.UP, Vector3.BACK)
	_add_reel(Vector3(-0.12, 0.50, 0.22), 0.055)
	_add_reel(Vector3(0.12, 0.50, 0.22), 0.055)


func _build_bed() -> void:
	var mesh := _mesh()
	mesh.case(Vector3(0, 0.40, 0.58), Vector3(0.40, 0.10, 0.32), 0.02, Palette.GUNMETAL, 0.22)
	mesh.case(Vector3(0, 0.48, 0.74), Vector3(0.40, 0.10, 0.04), 0.01, Palette.BONE, 0.12)
	_attach(_body, mesh)
	_add_hazard(Vector3(0, 0.48, 0.762), Vector2(0.28, 0.10), Vector3.UP, Vector3.BACK)
