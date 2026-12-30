class_name HaulerRig
extends VehicleRig

## Six-wheeled tape-deck truck. A raked cab carries two open tape reels on its
## roof and a dark visor with a scanning eye. The open hopper behind it holds the
## collected lump, so the load reads from the gameplay camera.

const VISOR_LOW := Vector2(-0.60, 0.50)
const VISOR_HIGH := Vector2(-0.45, 0.76)

var _scanner: MeshInstance3D
var _scanner_home: Vector3
var _bob: float = 0.0


func build() -> void:
	_seed = 40
	_lamp_energy = Vector2(1.8, 2.6)
	_body = _pivot("Body", Vector3.ZERO, self)
	_build_chassis()
	_build_cab()
	_build_hopper()
	var spots := []
	for z in [-0.43, 0.0, 0.43]:
		spots.append(Vector3(-0.43, 0.18, z))
		spots.append(Vector3(0.43, 0.18, z))
	_build_wheels(spots, 0.18, 0.15, 8)
	_build_carry(Vector3(0, 0.56, 0.30), 1.0, 1.8)
	_build_ring(0.74, 0.84)
	for x in [-0.21, 0.21]:
		_add_lamp(Vector3(x, 0.42, -0.66), -12.0, 7.5, 28.0)


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	_tick_parts(delta, moving, 3.05 * speed_scale)
	_bob += delta * (10.0 * speed_scale if moving else 2.2)
	_body.position.y = (0.012 if moving else 0.004) * sin(_bob)
	_scanner.position = _scanner_home + Vector3(0.17 * sin(_time * (4.2 if moving else 1.6)), 0, 0)


func _build_chassis() -> void:
	var mesh := _mesh()
	mesh.case(Vector3(0, 0.26, 0.0), Vector3(0.68, 0.11, 1.16), 0.02, Palette.GUNMETAL, 0.35)
	for z in [-0.43, 0.0, 0.43]:
		mesh.tube([Vector3(-0.42, 0.18, z), Vector3(0.42, 0.18, z)], 0.03, Palette.SLATE, 0.3)
	# Long mudguards tie the six wheels together and give a flat deck line.
	for side in [-1.0, 1.0]:
		mesh.case(Vector3(0.44 * side, 0.395, 0.0), Vector3(0.18, 0.04, 1.22), 0.012, Palette.CONCRETE, 0.25)
		mesh.box(Vector3(0.44 * side, 0.34, -0.60), Vector3(0.16, 0.10, 0.02), Palette.SLATE, 0.2)
		mesh.box(Vector3(0.44 * side, 0.32, 0.60), Vector3(0.16, 0.13, 0.02), Palette.SLATE, 0.2)
	mesh.case(Vector3(0, 0.25, -0.67), Vector3(0.74, 0.10, 0.07), 0.018, Palette.GUNMETAL, 0.3)
	for x in [-0.24, 0.24]:
		mesh.box(Vector3(x, 0.25, -0.715), Vector3(0.05, 0.05, 0.04), Palette.ORANGE, 0.15)
	_attach(_body, mesh)
	_add_hazard(Vector3(0, 0.25, -0.707), Vector2(0.36, 0.065), Vector3.UP, Vector3.FORWARD)


func _build_cab() -> void:
	var mesh := _mesh()
	mesh.extrude(PackedVector2Array([
		Vector2(-0.60, 0.30), Vector2(-0.64, 0.36), VISOR_LOW, VISOR_HIGH,
		Vector2(-0.11, 0.78), Vector2(-0.07, 0.73), Vector2(-0.07, 0.30),
	]), 0.68, 0.035, Palette.BONE, 0.10)
	# Rubber skirt line and the recessed front grille.
	mesh.box(Vector3(0, 0.325, -0.34), Vector3(0.695, 0.03, 0.52), Palette.SLATE, 0.15)
	mesh.box(Vector3(0, 0.425, -0.622), Vector3(0.22, 0.10, 0.03), Palette.BLACK, 0.0)
	for i in 4:
		mesh.box(Vector3(0, 0.39 + float(i) * 0.024, -0.638), Vector3(0.20, 0.009, 0.02), Palette.CONCRETE, 0.1)
	for x in [-0.22, 0.22]:
		mesh.case(Vector3(x, 0.425, -0.625), Vector3(0.17, 0.125, 0.05), 0.014, Palette.GUNMETAL, 0.1)
	# Roof tape deck: a dark well, a head block between the reels, and key caps.
	mesh.case(Vector3(0, 0.785, -0.28), Vector3(0.62, 0.035, 0.31), 0.012, Palette.SLATE, 0.1)
	mesh.box(Vector3(0, 0.81, -0.375), Vector3(0.07, 0.03, 0.09), Palette.GRAY, 0.1)
	for i in 4:
		mesh.box(Vector3(-0.045 + float(i) * 0.03, 0.81, -0.165), Vector3(0.022, 0.022, 0.035), Palette.ORANGE if i == 0 else Palette.BONE, 0.05)
	# Three-tone stripe along each cab side, and framed side screens.
	for side in [-1.0, 1.0]:
		var tones := [Palette.ORANGE, Palette.AMBER, Palette.ORANGE_DIM]
		for i in 3:
			mesh.box(Vector3(0.341 * side, 0.475 - float(i) * 0.030, -0.33), Vector3(0.008, 0.022, 0.46), tones[i], 0.08)
		mesh.case(Vector3(0.338 * side, 0.62, -0.26), Vector3(0.03, 0.18, 0.27), 0.012, Palette.GUNMETAL, 0.1)
	# Twin stacks behind the cab, a whip aerial, and the beacon base.
	for x in [-0.27, 0.27]:
		mesh.loft([[1.0, 0.038, 0.038, x, -0.02], [0.96, 0.046, 0.046, x, -0.02], [0.72, 0.040, 0.040, x, -0.02], [0.40, 0.040, 0.040, x, -0.02]], Palette.GRAY, 0.5, 0.2, 7, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
		mesh.box(Vector3(x, 0.84, -0.02), Vector3(0.10, 0.03, 0.10), Palette.ORANGE, 0.15)
	mesh.tube([Vector3(-0.30, 0.76, -0.12), Vector3(-0.31, 1.18, -0.08)], 0.007, Palette.CONCRETE, 0.1)
	mesh.box(Vector3(-0.31, 1.19, -0.08), Vector3(0.03, 0.04, 0.03), Palette.ORANGE, 0.0)
	mesh.box(Vector3(0.27, 0.80, -0.115), Vector3(0.08, 0.03, 0.07), Palette.GUNMETAL, 0.1)
	_attach(_body, mesh)

	for x in [-0.165, 0.165]:
		_add_reel(Vector3(x, 0.818, -0.295), 0.128)
	_add_blinker(Vector3(0.27, 0.84, -0.115), Vector3(0.055, 0.055, 0.05))
	for x in [-0.22, 0.22]:
		_add_light_box(Vector3(x, 0.425, -0.652), Vector3(0.13, 0.08, 0.02), _lamp_color(), 1.3)

	var up := Vector3(0, VISOR_HIGH.y - VISOR_LOW.y, VISOR_HIGH.x - VISOR_LOW.x).normalized()
	var out := Vector3(0, -up.z, up.y) * -1.0
	var mid := Vector3(0, (VISOR_LOW.y + VISOR_HIGH.y) * 0.5, (VISOR_LOW.x + VISOR_HIGH.x) * 0.5)
	var tilt := _facing(Vector3.ZERO, up, out).basis
	var visor := _mesh()
	visor.case(mid, Vector3(0.60, 0.215, 0.03), 0.012, Palette.BLACK, 0.0, tilt)
	_attach(_body, visor)
	_add_light_box(mid + out * 0.012, Vector3(0.50, 0.022, 0.014), Palette.ORANGE_DIM.darkened(0.55), 0.4, tilt)
	_scanner_home = mid + out * 0.017
	_scanner = _add_light_box(_scanner_home, Vector3(0.12, 0.036, 0.016), Palette.ORANGE, 1.9, tilt)
	for side in [-1.0, 1.0]:
		_add_screen("wave" if side > 0.0 else "text", Vector3(0.3545 * side, 0.62, -0.26), Vector2(0.23, 0.14), Vector3.UP, Vector3(side, 0, 0))


func _build_hopper() -> void:
	var mesh := _mesh()
	mesh.box(Vector3(0, 0.36, 0.31), Vector3(0.64, 0.05, 0.60), Palette.SLATE, 0.3)
	for i in 4:
		mesh.box(Vector3(0, 0.39, 0.10 + float(i) * 0.14), Vector3(0.60, 0.02, 0.03), Palette.GUNMETAL, 0.3)
	for side in [-1.0, 1.0]:
		# Hopper walls flare outwards, with pressed ribs and a padded rim.
		var flare := Basis(Vector3.BACK, -0.20 * side)
		mesh.case(Vector3(0.355 * side, 0.51, 0.31), Vector3(0.045, 0.28, 0.66), 0.012, Palette.BONE, 0.14, flare)
		for i in 4:
			mesh.box(Vector3(0.383 * side, 0.50, 0.07 + float(i) * 0.16), Vector3(0.035, 0.24, 0.045), Palette.CONCRETE, 0.25, flare)
		mesh.case(Vector3(0.383 * side, 0.655, 0.31), Vector3(0.075, 0.04, 0.68), 0.012, Palette.GUNMETAL, 0.15)
		for z in [0.0, 0.62]:
			mesh.case(Vector3(0.383 * side, 0.66, z), Vector3(0.09, 0.055, 0.08), 0.012, Palette.ORANGE, 0.15)
	mesh.case(Vector3(0, 0.51, 0.635), Vector3(0.74, 0.28, 0.045), 0.012, Palette.BONE, 0.14)
	mesh.box(Vector3(0, 0.51, -0.015), Vector3(0.68, 0.24, 0.03), Palette.GUNMETAL, 0.3)
	# Tail light housings.
	for x in [-0.28, 0.28]:
		mesh.box(Vector3(x, 0.44, 0.662), Vector3(0.12, 0.07, 0.02), Palette.SLATE, 0.1)
	_attach(_body, mesh)
	_add_hazard(Vector3(0, 0.575, 0.660), Vector2(0.66, 0.085), Vector3.UP, Vector3.BACK)
	_add_stencil("HL-6", Vector3(0, 0.45, 0.662), 0.12, Vector3.UP, Vector3.BACK)
	for x in [-0.28, 0.28]:
		_add_light_box(Vector3(x, 0.44, 0.672), Vector3(0.09, 0.04, 0.012), Palette.ORANGE, 1.1)
