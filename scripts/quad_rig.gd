class_name QuadRig
extends VehicleRig

## Wedge-nosed cave buggy. Four knobbly tyres sit under cream fenders on orange
## springs. The driver straddles the seat behind a small dash CRT, and a hauler
## bed with a hazard tailgate rides behind the roll bar.

const WHEEL_X := 0.44
const FRONT_Z := -0.47
const REAR_Z := 0.50
const HOOD_LOW := Vector2(-0.74, 0.42)
const HOOD_HIGH := Vector2(-0.34, 0.64)
## Where the driver's hips, boots, and hands go. MinerRig poses against these.
const SEAT := Vector3(0, 0.68, 0.14)
const PEG := Vector3(0.27, 0.36, -0.16)
const GRIP := Vector3(0.25, 0.90, -0.23)


func ride_seat() -> Vector3:
	return SEAT


func ride_peg() -> Vector3:
	return PEG


func ride_grip() -> Vector3:
	return GRIP

var _bob: float = 0.0


func build() -> void:
	_seed = 52
	_lamp_energy = Vector2(1.6, 2.4)
	_body = _pivot("Body", Vector3.ZERO, self)
	_build_frame()
	_build_shell()
	_build_controls()
	_build_bed()
	_build_wheels([
		Vector3(-WHEEL_X, 0.25, FRONT_Z), Vector3(WHEEL_X, 0.25, FRONT_Z),
		Vector3(-WHEEL_X, 0.25, REAR_Z), Vector3(WHEEL_X, 0.25, REAR_Z),
	], 0.25, 0.20, 10)
	_build_carry(Vector3(0, 0.62, 0.66), 0.72, 1.5)
	_build_ring(0.86, 0.96)
	for x in [-0.13, 0.13]:
		_add_lamp(Vector3(x, 0.42, -0.76), -12.0, 7.0, 28.0)


func tick(delta: float, pose: String, speed_scale: float = 1.0) -> void:
	var moving := pose == "walk" or pose == "carry"
	_tick_parts(delta, moving, 5.66 * speed_scale)
	_bob += delta * (12.0 * speed_scale if moving else 1.8)
	_body.position.y = (0.014 if moving else 0.003) * sin(_bob)
	_body.rotation.x = 0.012 * sin(_bob * 0.7) if moving else 0.0


func _build_frame() -> void:
	var mesh := _mesh()
	mesh.case(Vector3(0, 0.31, 0.02), Vector3(0.34, 0.12, 1.24), 0.02, Palette.GUNMETAL, 0.35)
	for z in [FRONT_Z, REAR_Z]:
		mesh.tube([Vector3(-WHEEL_X, 0.25, z), Vector3(WHEEL_X, 0.25, z)], 0.028, Palette.SLATE, 0.3)
		for side in [-1.0, 1.0]:
			_spring(mesh, Vector3(0.31 * side, 0.26, z), Vector3(0.21 * side, 0.52, z))
	# Bull bar and running boards. The boards carry the driver's boots.
	mesh.tube([Vector3(-0.27, 0.26, -0.70), Vector3(-0.23, 0.50, -0.80), Vector3(0.23, 0.50, -0.80), Vector3(0.27, 0.26, -0.70)], 0.020, Palette.GRAY, 0.15)
	mesh.tube([Vector3(-0.26, 0.33, -0.735), Vector3(0.26, 0.33, -0.735)], 0.018, Palette.GRAY, 0.2)
	for side in [-1.0, 1.0]:
		mesh.case(Vector3(PEG.x * side, PEG.y - 0.03, -0.02), Vector3(0.18, 0.035, 0.44), 0.01, Palette.SLATE, 0.25)
		for i in 4:
			mesh.box(Vector3(PEG.x * side, PEG.y - 0.010, -0.17 + float(i) * 0.08), Vector3(0.15, 0.012, 0.02), Palette.GRAY, 0.2)
	_attach(_body, mesh)


func _spring(mesh: BodyMesh, low: Vector3, high: Vector3) -> void:
	var along := (high - low).normalized()
	var side := along.cross(Vector3.BACK).normalized()
	var rings := []
	for i in 9:
		var r := 0.040 if i % 2 == 0 else 0.026
		rings.append([(high - low).length() * (1.0 - float(i) / 8.0), r, r, 0, 0])
	mesh.loft(rings, Palette.ORANGE, 0.05, 0.2, 6, 0.0, Transform3D(Basis(side, along, side.cross(along)), low))


func _build_shell() -> void:
	var mesh := _mesh()
	mesh.extrude(PackedVector2Array([
		Vector2(-0.70, 0.32), HOOD_LOW, HOOD_HIGH, Vector2(-0.17, 0.66), Vector2(-0.11, 0.60), Vector2(-0.11, 0.32),
	]), 0.44, 0.03, Palette.BONE, 0.08)
	# Racing stripes and a cooling slot, laid along the hood slope.
	var up := Vector3(0, HOOD_HIGH.y - HOOD_LOW.y, HOOD_HIGH.x - HOOD_LOW.x).normalized()
	var out := Vector3(0, up.z, -up.y)
	var mid := Vector3(0, (HOOD_LOW.y + HOOD_HIGH.y) * 0.5, (HOOD_LOW.x + HOOD_HIGH.x) * 0.5)
	var tilt := _facing(Vector3.ZERO, up, out).basis
	var tones := [Palette.ORANGE, Palette.AMBER, Palette.ORANGE_DIM]
	for i in 3:
		mesh.box(mid + Vector3(-0.145 + float(i) * 0.042, 0, 0) + out * 0.002, Vector3(0.032, 0.42, 0.008), tones[i], 0.06, tilt)
	for i in 4:
		mesh.box(mid + Vector3(0.09, 0, 0) + up * (0.13 - float(i) * 0.035) + out * 0.002, Vector3(0.13, 0.016, 0.008), Palette.SLATE, 0.0, tilt)
	mesh.box(Vector3(0, 0.375, -0.716), Vector3(0.40, 0.085, 0.03), Palette.BLACK, 0.0, Basis(Vector3.RIGHT, 0.35))
	# Fenders: a flat top with a flap raked down at each end.
	for side in [-1.0, 1.0]:
		for z in [FRONT_Z, REAR_Z]:
			var x: float = WHEEL_X * side
			mesh.case(Vector3(x, 0.555, z), Vector3(0.23, 0.035, 0.30), 0.012, Palette.BONE, 0.10)
			for end in [-1.0, 1.0]:
				mesh.case(Vector3(x, 0.508, z + 0.205 * end), Vector3(0.23, 0.032, 0.17), 0.010, Palette.BONE, 0.16, Basis(Vector3.RIGHT, 0.62 * end))
			mesh.box(Vector3(x + 0.108 * side, 0.557, z), Vector3(0.018, 0.045, 0.26), Palette.ORANGE, 0.12)
			mesh.box(Vector3(0.28 * side, 0.52, z), Vector3(0.14, 0.03, 0.10), Palette.GUNMETAL, 0.2)
	# Orange tank between the knees, then a ribbed seat.
	mesh.case(Vector3(0, 0.56, -0.05), Vector3(0.21, 0.19, 0.22), 0.035, Palette.ORANGE, 0.10)
	mesh.box(Vector3(0, 0.66, -0.05), Vector3(0.07, 0.02, 0.07), Palette.SLATE, 0.0)
	mesh.case(Vector3(0, 0.45, 0.18), Vector3(0.28, 0.20, 0.36), 0.02, Palette.CONCRETE, 0.2)
	for i in 4:
		mesh.case(Vector3(0, 0.575, 0.055 + float(i) * 0.082), Vector3(0.27, 0.07, 0.078), 0.015, Palette.SLATE.lerp(Palette.GUNMETAL, 0.3), 0.05)
	_attach(_body, mesh)
	for x in [-0.13, 0.13]:
		_add_light_box(Vector3(x, 0.385, -0.738), Vector3(0.11, 0.055, 0.02), _lamp_color(), 1.3, Basis(Vector3.RIGHT, 0.35))
	for side in [-1.0, 1.0]:
		_add_stencil("Q4", Vector3(0.2205 * side, 0.47, -0.36), 0.15, Vector3.UP, Vector3(side, 0, 0))


func _build_controls() -> void:
	var mesh := _mesh()
	mesh.tube([Vector3(0, 0.62, -0.32), Vector3(0, 0.88, -0.25)], 0.024, Palette.GUNMETAL, 0.1)
	mesh.tube([Vector3(-GRIP.x, GRIP.y, GRIP.z), Vector3(-0.12, 0.88, -0.27), Vector3(0.12, 0.88, -0.27), Vector3(GRIP.x, GRIP.y, GRIP.z)], 0.016, Palette.GRAY, 0.05)
	for side in [-1.0, 1.0]:
		mesh.box(Vector3(GRIP.x * side, GRIP.y, GRIP.z), Vector3(0.10, 0.040, 0.040), Palette.SLATE, 0.0)
	# Dash monitor, tipped back towards the driver.
	var tip := Basis(Vector3.RIGHT, -0.55)
	mesh.case(Vector3(0, 0.80, -0.35), Vector3(0.24, 0.17, 0.11), 0.022, Palette.BONE, 0.05, tip)
	mesh.case(Vector3(0, 0.80, -0.35) + tip * Vector3(0, 0, 0.052), Vector3(0.21, 0.14, 0.02), 0.006, Palette.SLATE, 0.0, tip)
	_attach(_body, mesh)
	_add_screen("wave", Vector3(0, 0.80, -0.35) + tip * Vector3(0, 0, 0.0635), Vector2(0.175, 0.11), tip * Vector3.UP, tip * Vector3.BACK)


func _build_bed() -> void:
	var mesh := _mesh()
	mesh.box(Vector3(0, 0.44, 0.67), Vector3(0.56, 0.04, 0.44), Palette.SLATE, 0.3)
	for i in 3:
		mesh.box(Vector3(0, 0.465, 0.55 + float(i) * 0.12), Vector3(0.52, 0.015, 0.03), Palette.GUNMETAL, 0.3)
	for side in [-1.0, 1.0]:
		mesh.case(Vector3(0.285 * side, 0.54, 0.67), Vector3(0.04, 0.20, 0.46), 0.010, Palette.BONE, 0.14)
		mesh.case(Vector3(0.285 * side, 0.645, 0.67), Vector3(0.06, 0.03, 0.48), 0.010, Palette.GUNMETAL, 0.15)
	mesh.case(Vector3(0, 0.54, 0.89), Vector3(0.61, 0.20, 0.04), 0.010, Palette.BONE, 0.14)
	mesh.box(Vector3(0, 0.54, 0.455), Vector3(0.56, 0.18, 0.03), Palette.GUNMETAL, 0.25)
	# Roll bar with orange padding, and a whip aerial with a pennant.
	var arch: Array = [Vector3(-0.27, 0.46, 0.46), Vector3(-0.25, 1.02, 0.50), Vector3(-0.17, 1.12, 0.51), Vector3(0.17, 1.12, 0.51), Vector3(0.25, 1.02, 0.50), Vector3(0.27, 0.46, 0.46)]
	mesh.tube(arch, 0.024, Palette.GRAY, 0.12)
	mesh.case(Vector3(0, 1.12, 0.51), Vector3(0.24, 0.065, 0.065), 0.015, Palette.ORANGE, 0.12)
	for side in [-1.0, 1.0]:
		mesh.tube([Vector3(0.25 * side, 0.94, 0.495), Vector3(0.28 * side, 0.65, 0.84)], 0.016, Palette.GRAY, 0.15)
	mesh.tube([Vector3(0.30, 0.64, 0.87), Vector3(0.32, 1.32, 0.92)], 0.007, Palette.CONCRETE, 0.1)
	mesh.box(Vector3(0.32, 1.28, 0.98), Vector3(0.010, 0.075, 0.12), Palette.ORANGE, 0.05)
	_attach(_body, mesh)
	_add_hazard(Vector3(0, 0.54, 0.9115), Vector2(0.40, 0.13), Vector3.UP, Vector3.BACK)
	for side in [-1.0, 1.0]:
		_add_blinker(Vector3(0.255 * side, 0.54, 0.913), Vector3(0.07, 0.07, 0.012))
