class_name MinerRig
extends Node3D

## Procedural robot miner with human proportions: about six heads tall, worn
## painted plating over a dark frame, exposed joints and pistons, glowing optics,
## and a human crew's gear: hard hat, headlamp, tool belt, harness and tall pack.
## The rig faces -Z. Feet and hands are placed with two-bone IK, so boots stay
## planted and both hands stay on the drill or the carried crystal.
## Animation is sampled at a low frame rate.

const ANIM_FPS := 12.0
## Six frames at 12 fps is a half-second stride. With STRIDE below, the planted
## boot moves back at Miner speed (4.4 u/s) and does not skate.
const CYCLE := 6
const STANCE := 0.334
const STRIDE := 0.327

## Miners stop at the tile centre, so digging steps in until the bit meets rock.
const DIG_STEP := 0.42

const HIP_Y := 0.68
const HIP_X := 0.085
const ANKLE_Y := 0.085
const THIGH := 0.305
const SHIN := 0.300
const SHOULDER := Vector3(0.172, 0.345, 0.0)
const UPPER_ARM := 0.225
const FOREARM := 0.225
## Drill grips, in tool space.
const GRIP_REAR := Vector3(0.0, -0.055, 0.02)
const GRIP_FORE := Vector3(-0.045, -0.02, -0.185)

var suit_color: Color = Palette.BONE
var headlamp: SpotLight3D
var triangle_count: int = 0

var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _tool: Node3D
var _carry: MeshInstance3D
var _carry_glow: OmniLight3D
var _beam: MeshInstance3D
var _ring: MeshInstance3D

var _plate: StandardMaterial3D
var _seed: int = 0
var _anim_time: float = 0.0
var _anim_frame: int = -1
var _pose: String = "idle"

static var _grit_texture: Texture2D


func build(p_suit: Color, seed_value: int = 0) -> void:
	suit_color = p_suit
	_seed = seed_value
	_plate = _plate_material()

	_hips = _pivot("Hips", Vector3(0, HIP_Y, 0))
	_torso = _pivot("Torso", Vector3(0, 0.06, 0), _hips)
	_head = _pivot("Head", Vector3(0, 0.43, -0.012), _torso)
	for side in [-1.0, 1.0]:
		var tag := "L" if side < 0.0 else "R"
		var arm := _pivot("Arm" + tag, Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z), _torso)
		_arms.append(arm)
		_forearms.append(_pivot("Forearm" + tag, Vector3(0, -UPPER_ARM, 0), arm))
		var leg := _pivot("Leg" + tag, Vector3(HIP_X * side, 0, 0), _hips)
		_legs.append(leg)
		var shin := _pivot("Shin" + tag, Vector3(0, -THIGH, 0), leg)
		_shins.append(shin)
		_feet.append(_pivot("Foot" + tag, Vector3(0, -SHIN, 0), shin))
	_tool = _pivot("Tool", Vector3.ZERO, _torso)

	_build_pelvis()
	_build_torso()
	_build_pack()
	_build_head()
	for i in 2:
		_build_arm(i)
		_build_leg(i)
	_build_drill()
	_build_carry()
	_build_ring()
	_build_headlamp()
	set_pose("idle", 0.0)


func set_selected(value: bool) -> void:
	_ring.visible = value
	headlamp.light_energy = 6.4 if value else 5.6


func show_carry(kind: String) -> void:
	_carry.visible = kind != ""
	if kind == "":
		return
	if kind == "ore":
		_carry.mesh = RockFactory.ore_mesh()
		_carry.material_override = RockFactory.material_for("ore_vein")
		_carry.scale = Vector3.ONE * 0.85
		_carry_glow.light_color = Palette.AMBER
		_carry_glow.light_energy = 0.8
	else:
		_carry.mesh = _crystal_cluster()
		_carry.material_override = _crystal_material()
		_carry.scale = Vector3.ONE
		_carry_glow.light_color = Palette.ORANGE
		_carry_glow.light_energy = 0.8


func tick(delta: float, pose: String) -> void:
	_anim_time += delta
	var frame := int(_anim_time * ANIM_FPS)
	if frame == _anim_frame and pose == _pose:
		return
	_anim_frame = frame
	set_pose(pose, float(frame) / ANIM_FPS)


func set_pose(pose: String, time: float) -> void:
	_pose = pose
	var frame := int(round(time * ANIM_FPS))
	_ring.position.z = -DIG_STEP if pose == "dig" else 0.0
	match pose:
		"walk":
			_pose_stride(frame, false)
		"carry":
			_pose_stride(frame, true)
		"dig":
			_pose_dig(frame)
		_:
			_pose_idle(frame)


func _pose_stride(frame: int, loaded: bool) -> void:
	var phase := float(posmod(frame, CYCLE)) / float(CYCLE)
	var swing := cos(phase * TAU)
	# Lowest just after each footfall, highest at push-off.
	var bob := -0.012 * cos(phase * TAU * 2.0 - 0.9)
	_hips.position = Vector3(0, HIP_Y - 0.085 + bob, 0)
	_hips.rotation = Vector3(0, swing * 0.16, 0)
	# Loaded miners lean back against the weight, empty ones lean into the pack.
	_torso.rotation = Vector3(-0.10 if loaded else -0.24, -swing * (0.18 if loaded else 0.34), swing * 0.03)
	_head.rotation = Vector3(0.04 if loaded else 0.14, swing * 0.12, 0)
	for i in 2:
		_stride_leg(i, fposmod(phase + (0.5 if i == 1 else 0.0), 1.0))

	if loaded:
		_carry.position = Vector3(0, 0.12, -0.285)
		_grip_carry()
		_stow_tool()
		return
	# Left arm swings free, right arm carries the drill low at the side.
	_reach_arm(0, Vector3(-0.235, 0.0 + absf(swing) * 0.05, -0.04 + swing * 0.21))
	_tool.transform = Transform3D(Basis.from_euler(Vector3(-0.10 + swing * 0.10, 0.04, 0)), Vector3(0.245, 0.0, 0.06 - swing * 0.09))
	_reach_arm(1, _tool.transform * GRIP_REAR)


func _stride_leg(i: int, phase: float) -> void:
	var z: float
	var lift := 0.0
	var pitch := 0.0
	if phase < STANCE:
		var t := phase / STANCE
		z = lerpf(-STRIDE, STRIDE, t)
		pitch = lerpf(0.22, -0.55, t)
		# The heel peels up over the last half of the stance.
		lift = maxf(0.0, t - 0.45) * 0.14
	else:
		var t := (phase - STANCE) / (1.0 - STANCE)
		z = lerpf(STRIDE, -STRIDE, smoothstep(0.0, 1.0, t))
		lift = 0.08 + sin(t * PI) * 0.15 - t * 0.08
		pitch = lerpf(-1.0, 0.22, t)
	_place_foot(i, Vector3(0.0, ANKLE_Y + lift, z), pitch)


func _pose_dig(frame: int) -> void:
	# Two frames of shove, two of recoil, with a chatter on alternate frames.
	var step := posmod(frame, 4)
	var shove := 1.0 if step < 2 else 0.0
	var chatter := 0.008 if step % 2 == 0 else -0.008
	_hips.position = Vector3(0, HIP_Y - 0.115, -DIG_STEP - 0.03 - shove * 0.035)
	_hips.rotation = Vector3(0, 0.30, 0)
	_torso.rotation = Vector3(-0.36 - shove * 0.07, -0.10, 0)
	_head.rotation = Vector3(0.20, -0.18, 0)
	_place_foot(0, Vector3(-0.05, ANKLE_Y, -DIG_STEP - 0.27), 0.0)
	_place_foot(1, Vector3(0.06, ANKLE_Y + 0.03, -DIG_STEP + 0.30), -0.38)
	_tool.transform = Transform3D(
		Basis.from_euler(Vector3(0.40, -0.12, 0)),
		Vector3(0.12, 0.13 + chatter, -0.10 - shove * 0.06))
	_reach_arm(1, _tool.transform * GRIP_REAR)
	_reach_arm(0, _tool.transform * GRIP_FORE)


func _pose_idle(frame: int) -> void:
	var breath := 1.0 if posmod(frame, 24) < 12 else 0.0
	# Weight on the right leg, drill resting across the thighs, slow look around.
	_hips.position = Vector3(0.018, HIP_Y - 0.022, 0)
	_hips.rotation = Vector3(0, -0.10, 0.035)
	_torso.rotation = Vector3(-0.10 - breath * 0.018, 0.08, -0.03)
	var look: float = [0.0, 0.0, 0.32, 0.32, 0.0, -0.26][posmod(frame / 16, 6)]
	_head.rotation = Vector3(0.02, look, 0)
	_place_foot(0, Vector3(-0.045, ANKLE_Y, -0.09), 0.0)
	_place_foot(1, Vector3(0.0, ANKLE_Y, 0.05), 0.0)
	if _carry.visible:
		_carry.position = Vector3(0, 0.12, -0.285)
		_grip_carry()
		_stow_tool()
		return
	_tool.transform = Transform3D(
		Basis.from_euler(Vector3(-0.42, 0.62, 0)),
		Vector3(0.15, 0.035 + breath * 0.006, -0.13))
	_reach_arm(1, _tool.transform * GRIP_REAR)
	_reach_arm(0, _tool.transform * GRIP_FORE)


func _grip_carry() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_reach_arm(i, _carry.position + Vector3(0.115 * side, -0.06, 0.02))


func _stow_tool() -> void:
	_tool.transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, -0.10)), Vector3(0.20, 0.06, 0.20))


## target is in rig space, relative to the hip's own x offset.
func _place_foot(i: int, target: Vector3, pitch: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var world := Vector3(HIP_X * side + target.x, target.y, target.z)
	var local := _hips.transform.affine_inverse() * world
	_solve(_legs[i], _shins[i], local, THIGH, SHIN, Vector3(0.06 * side, 0, -1), 1.0)
	var shin_basis := _hips.basis * _legs[i].basis * _shins[i].basis
	_feet[i].basis = shin_basis.inverse() * Basis.from_euler(Vector3(pitch, -0.10 * side, 0))


## target is the palm position in torso space.
func _reach_arm(i: int, target: Vector3) -> void:
	var side := -1.0 if i == 0 else 1.0
	_solve(_arms[i], _forearms[i], target, UPPER_ARM, FOREARM, Vector3(0.55 * side, -0.35, 1.0), -1.0)


## Two-bone IK. Bones hang along -Y; pole is the side the joint bends towards.
func _solve(upper: Node3D, lower: Node3D, target: Vector3, len_a: float, len_b: float, pole: Vector3, hinge_sign: float) -> void:
	var to_target := target - upper.position
	var dist := clampf(to_target.length(), absf(len_a - len_b) + 0.02, (len_a + len_b) * 0.998)
	var dir := to_target.normalized()
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var cos_a := (len_a * len_a + dist * dist - len_b * len_b) / (2.0 * len_a * dist)
	var joint := dir * (cos_a * len_a) + bend * (sqrt(maxf(0.0, 1.0 - cos_a * cos_a)) * len_a)
	var hinge := dir.cross(bend).normalized() * hinge_sign
	var upper_basis := _bone_basis(joint, hinge)
	upper.basis = upper_basis
	lower.basis = upper_basis.inverse() * _bone_basis(dir * dist - joint, hinge)


func _bone_basis(along: Vector3, hinge: Vector3) -> Basis:
	var y := -along.normalized()
	return Basis(hinge, y, hinge.cross(y).normalized())


func _build_pelvis() -> void:
	var m := BodyMesh.new(_seed + 1)
	m.loft([
		[0.050, 0.120, 0.090, 0, 0],
		[-0.030, 0.138, 0.104, 0, 0.004],
		[-0.090, 0.070, 0.070, 0, 0.004],
	], _frame_color(), 0.1, 0.3, 8, 0.4, Transform3D.IDENTITY, BodyMesh.BOTH)
	# Hip actuators, and a plate over the front of the pelvis.
	m.loft([[0.150, 0.050, 0.050, 0, 0], [-0.150, 0.050, 0.050, 0, 0]], Palette.GRAY, 0.2, 0.2, 7, 0.0, _along_x(), BodyMesh.BOTH)
	m.box(Vector3(0, -0.035, -0.100), Vector3(0.095, 0.110, 0.030), suit_color, 0.35, Basis.from_euler(Vector3(-0.15, 0, 0)))
	_attach(_hips, m)


func _build_torso() -> void:
	var m := BodyMesh.new(_seed + 2)
	# Ribbed waist: dark bellows that leave a clear gap between chest and hips.
	m.loft([
		[0.190, 0.098, 0.078, 0, 0],
		[0.150, 0.116, 0.092, 0, 0],
		[0.115, 0.094, 0.074, 0, 0],
		[0.080, 0.114, 0.090, 0, 0],
		[0.040, 0.096, 0.076, 0, 0],
	], Palette.SLATE, 0.05, 0.25, 8)
	# Barrel chest in painted plate, squared off like a machine housing.
	m.loft([
		[0.418, 0.082, 0.066, 0, 0.002],
		[0.385, 0.142, 0.094, 0, 0.002],
		[0.300, 0.158, 0.116, 0, -0.006],
		[0.210, 0.138, 0.106, 0, -0.006],
		[0.165, 0.104, 0.084, 0, -0.002],
	], suit_color, 0.05, 0.50, 8, 0.45, Transform3D.IDENTITY, BodyMesh.TOP)
	# Louvred vent and gauge on the chest.
	m.box(Vector3(0.034, 0.262, -0.124), Vector3(0.105, 0.080, 0.016), Palette.BLACK, 0.0)
	for y in [0.284, 0.262, 0.240]:
		m.strap([Vector3(0.034, y + 0.006, -0.133), Vector3(0.034, y - 0.006, -0.133)], 0.092, Palette.CONCRETE, 0.2)
	# Belt with pouches: borrowed human kit.
	m.loft([[0.052, 0.144, 0.112, 0, 0], [0.004, 0.150, 0.118, 0, 0]], _leather_color(), 0.1, 0.3, 8, 0.3)
	m.box(Vector3(-0.112, -0.020, -0.108), Vector3(0.075, 0.085, 0.045), _leather_color(), 0.25, Basis.from_euler(Vector3(0, 0.45, 0)))
	m.box(Vector3(0.158, -0.020, -0.020), Vector3(0.045, 0.095, 0.080), _leather_color(), 0.3)
	for side in [-1.0, 1.0]:
		m.strap([
			Vector3(0.108 * side, 0.400, 0.085),
			Vector3(0.112 * side, 0.424, 0.0),
			Vector3(0.112 * side, 0.375, -0.108),
			Vector3(0.108 * side, 0.290, -0.134),
			Vector3(0.112 * side, 0.170, -0.112),
		], 0.034, Palette.SLATE)
	# Neck column and two feed cables.
	m.loft([[0.470, 0.042, 0.044, 0, -0.008], [0.440, 0.054, 0.056, 0, -0.006], [0.405, 0.060, 0.060, 0, 0]], Palette.SLATE, 0.0, 0.2, 7)
	_attach(_torso, m)

	var gauge := BoxMesh.new()
	gauge.size = Vector3(0.030, 0.030, 0.012)
	_add_mesh(_torso, gauge, Vector3(-0.060, 0.268, -0.130), _glow_material(Palette.AMBER, 1.0))


func _build_pack() -> void:
	var m := BodyMesh.new(_seed + 3)
	var canvas := Palette.GUNMETAL.lerp(Palette.CONCRETE, 0.18)
	m.loft([
		[0.440, 0.124, 0.080, 0, 0.190],
		[0.280, 0.138, 0.094, 0, 0.202],
		[0.080, 0.146, 0.100, 0, 0.208],
		[-0.020, 0.105, 0.068, 0, 0.190],
	], canvas, 0.05, 0.45, 8, 0.45)
	m.loft([[0.510, 0.098, 0.064, 0, 0.186], [0.480, 0.142, 0.096, 0, 0.192], [0.420, 0.146, 0.102, 0, 0.198]], Palette.SLATE, 0.1, 0.3, 8, 0.45, Transform3D.IDENTITY, BodyMesh.TOP)
	m.box(Vector3(0, 0.150, 0.314), Vector3(0.165, 0.150, 0.040), canvas.darkened(0.2), 0.3)
	# Power cell slung underneath, coolant bottle on the left flank.
	var across := Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3(0, -0.062, 0.195))
	m.loft([[0.180, 0.054, 0.054, 0, 0], [-0.180, 0.054, 0.054, 0, 0]], Palette.GRAY, 0.2, 0.4, 7, 0.0, across, BodyMesh.BOTH)
	for x in [-0.110, 0.110]:
		m.loft([[0.022 + x, 0.060, 0.060, 0, 0], [-0.022 + x, 0.060, 0.060, 0, 0]], Palette.ORANGE_DIM, 0.1, 0.2, 7, 0.0, across)
	m.loft([[0.415, 0.016, 0.016, -0.172, 0.200], [0.385, 0.038, 0.038, -0.172, 0.200], [0.100, 0.036, 0.036, -0.172, 0.200]], Palette.CONCRETE, 0.15, 0.4, 6, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
	for x in [-0.080, 0.080]:
		m.strap([Vector3(x, 0.040, 0.314), Vector3(x, 0.400, 0.304), Vector3(x, 0.490, 0.292)], 0.024, Palette.BLACK)
	_attach(_torso, m)
	var patch := BoxMesh.new()
	patch.size = Vector3(0.120, 0.045, 0.012)
	_add_mesh(_torso, patch, Vector3(0, 0.330, 0.300), _hazard_patch())


func _build_head() -> void:
	var m := BodyMesh.new(_seed + 4)
	var shell := Palette.CONCRETE.lerp(suit_color, 0.30)
	var skull := Palette.CONCRETE.lerp(Palette.GRAY, 0.35)
	# Cast head with a narrower jaw block.
	m.loft([
		[0.170, 0.082, 0.098, 0, 0.002],
		[0.075, 0.084, 0.100, 0, 0.0],
		[0.040, 0.066, 0.084, 0, -0.006],
		[0.000, 0.056, 0.072, 0, -0.008],
	], skull, 0.05, 0.40, 8, 0.45, Transform3D.IDENTITY, BodyMesh.BOTTOM)
	# Recessed optics bay and jaw grille.
	m.box(Vector3(0, 0.116, -0.100), Vector3(0.148, 0.058, 0.026), Palette.BLACK, 0.0)
	m.box(Vector3(0, 0.040, -0.090), Vector3(0.078, 0.050, 0.030), Palette.SLATE, 0.0)
	for x in [-0.024, 0.0, 0.024]:
		m.strap([Vector3(x, 0.060, -0.107), Vector3(x, 0.020, -0.107)], 0.010, Palette.CONCRETE, 0.2)
	# Ear housings and a stub aerial.
	m.loft([[0.104, 0.034, 0.034, 0, 0], [-0.104, 0.034, 0.034, 0, 0]], Palette.GUNMETAL, 0.1, 0.1, 7, 0.0, Transform3D(_along_x().basis, Vector3(0, 0.090, 0.012)), BodyMesh.BOTH)
	m.box(Vector3(0.108, 0.200, 0.030), Vector3(0.012, 0.190, 0.012), Palette.BLACK, 0.0)
	# Hard-shell helmet: dome, short brim, painted ridge.
	m.loft([
		[0.256, 0.040, 0.050, 0, 0.004],
		[0.222, 0.092, 0.110, 0, 0.002],
		[0.154, 0.112, 0.132, 0, 0.0],
	], shell, 0.0, 0.40, 10, 0.0, Transform3D.IDENTITY, BodyMesh.TOP)
	m.loft([[0.164, 0.110, 0.132, 0, -0.006], [0.144, 0.126, 0.160, 0, -0.014]], shell.darkened(0.25), 0.1, 0.4, 10)
	m.strap([Vector3(0, 0.170, 0.136), Vector3(0, 0.228, 0.108), Vector3(0, 0.262, 0.045), Vector3(0, 0.262, -0.040), Vector3(0, 0.222, -0.112)], 0.034, Palette.ORANGE, 0.35)
	m.box(Vector3(0, 0.196, -0.128), Vector3(0.064, 0.054, 0.044), Palette.SLATE, 0.0)
	m.box(Vector3(0, 0.184, 0.132), Vector3(0.066, 0.048, 0.036), Palette.SLATE, 0.0)
	_attach(_head, m)

	_add_mesh(_head, _lens(0.026), Vector3(0, 0.198, -0.156), _glow_material(Palette.AMBER.lerp(Palette.WHITE, 0.6), 1.6), Vector3(90, 0, 0))
	# Mismatched optics, as if one had been replaced in the field.
	var optic := _glow_material(Palette.ORANGE.lerp(Palette.AMBER, 0.35), 1.15)
	_add_mesh(_head, _lens(0.023), Vector3(-0.036, 0.116, -0.118), optic, Vector3(90, 0, 0))
	_add_mesh(_head, _lens(0.016), Vector3(0.036, 0.116, -0.118), optic, Vector3(90, 0, 0))
	var blinker := BoxMesh.new()
	blinker.size = Vector3(0.030, 0.026, 0.016)
	_add_mesh(_head, blinker, Vector3(0.0, 0.190, 0.154), _glow_material(Palette.ORANGE, 1.6))


func _build_arm(i: int) -> void:
	var side := -1.0 if i == 0 else 1.0
	var upper := BodyMesh.new(_seed + 10 + i)
	# Shoulder cap over a thin actuator, so the frame shows above the elbow.
	upper.loft([
		[0.062, 0.034, 0.040, -0.004 * side, 0],
		[0.030, 0.070, 0.074, 0.002 * side, 0],
		[-0.045, 0.070, 0.074, 0.006 * side, 0],
		[-0.085, 0.052, 0.056, 0.004 * side, 0],
	], suit_color, 0.0, 0.40, 7, 0.25, Transform3D.IDENTITY, BodyMesh.BOTH)
	upper.loft([[-0.060, 0.036, 0.036, 0, 0], [-0.225, 0.034, 0.034, 0, 0]], _frame_color(), 0.1, 0.3, 5)
	upper.loft([[0.054, 0.046, 0.046, 0, 0], [-0.054, 0.046, 0.046, 0, 0]], Palette.GRAY, 0.1, 0.1, 7, 0.0, Transform3D(_along_x().basis, Vector3(0, -UPPER_ARM, 0)), BodyMesh.BOTH)
	_attach(_arms[i], upper)

	var lower := BodyMesh.new(_seed + 14 + i)
	lower.loft([
		[-0.030, 0.042, 0.044, 0, 0],
		[-0.060, 0.056, 0.060, 0, 0],
		[-0.150, 0.046, 0.050, 0, 0],
	], suit_color, 0.10, 0.55, 7, 0.35, Transform3D.IDENTITY, BodyMesh.BOTH)
	# Piston on the back of the forearm.
	lower.box(Vector3(0, -0.080, 0.062), Vector3(0.020, 0.140, 0.020), Palette.CONCRETE, 0.1)
	# Steel hand closed around a grip.
	lower.box(Vector3(0, -0.190, 0), Vector3(0.056, 0.080, 0.070), _frame_color(), 0.1)
	lower.box(Vector3(0.006 * side, -0.242, 0), Vector3(0.040, 0.046, 0.070), Palette.GRAY, 0.15)
	lower.box(Vector3(-0.026 * side, -0.214, -0.046), Vector3(0.024, 0.050, 0.022), Palette.GRAY, 0.15, Basis.from_euler(Vector3(0.5, 0, 0)))
	_attach(_forearms[i], lower)


func _build_leg(i: int) -> void:
	var side := -1.0 if i == 0 else 1.0
	var thigh := BodyMesh.new(_seed + 20 + i)
	thigh.loft([[0.020, 0.050, 0.054, 0, 0], [-0.300, 0.040, 0.042, 0, 0]], _frame_color(), 0.1, 0.35, 6)
	# Outer thigh plate, leaving the frame exposed above the knee.
	thigh.loft([
		[0.000, 0.052, 0.064, 0.014 * side, 0],
		[-0.050, 0.068, 0.084, 0.014 * side, -0.002],
		[-0.190, 0.054, 0.066, 0.010 * side, -0.002],
	], suit_color, 0.05, 0.45, 7, 0.35, Transform3D.IDENTITY, BodyMesh.BOTH)
	thigh.box(Vector3(0, -0.225, 0.048), Vector3(0.024, 0.130, 0.024), Palette.CONCRETE, 0.1)
	thigh.loft([[0.060, 0.056, 0.056, 0, 0], [-0.060, 0.056, 0.056, 0, 0]], Palette.GRAY, 0.15, 0.15, 8, 0.0, Transform3D(_along_x().basis, Vector3(0, -THIGH, 0)), BodyMesh.BOTH)
	_attach(_legs[i], thigh)

	var shin := BodyMesh.new(_seed + 24 + i)
	shin.loft([[-0.020, 0.036, 0.038, 0, 0], [-0.300, 0.032, 0.034, 0, 0]], _frame_color(), 0.2, 0.4, 6)
	# Shin guard flares over the ankle; dirtiest part of the machine.
	shin.loft([
		[-0.045, 0.050, 0.056, 0, -0.004],
		[-0.090, 0.064, 0.074, 0, 0.002],
		[-0.215, 0.060, 0.070, 0, 0.002],
		[-0.250, 0.050, 0.058, 0, 0],
	], suit_color, 0.25, 0.80, 7, 0.35, Transform3D.IDENTITY, BodyMesh.BOTH)
	shin.box(Vector3(0, 0.004, -0.060), Vector3(0.070, 0.078, 0.022), Palette.GRAY, 0.3)
	_attach(_shins[i], shin)

	var boot := BodyMesh.new(_seed + 28 + i)
	# Lofted heel to toe along Z: a cast foot with a separate toe cap.
	boot.loft([
		[0.074, 0.040, 0.036, 0, 0.026],
		[0.040, 0.052, 0.058, 0, 0.012],
		[-0.040, 0.052, 0.052, 0, 0.014],
		[-0.090, 0.050, 0.036, 0, 0.030],
	], _boot_color(), 0.15, 0.35, 7, 0.4, _along_z(), BodyMesh.BOTH)
	boot.loft([
		[-0.082, 0.057, 0.040, 0, 0.026],
		[-0.130, 0.056, 0.034, 0, 0.032],
		[-0.165, 0.040, 0.022, 0, 0.044],
	], Palette.GRAY, 0.2, 0.5, 7, 0.4, _along_z(), BodyMesh.BOTH)
	boot.box(Vector3(0, -0.071, -0.046), Vector3(0.110, 0.028, 0.232), Palette.BLACK, 0.3)
	_attach(_feet[i], boot)


func _build_drill() -> void:
	var m := BodyMesh.new(_seed + 40)
	m.loft([
		[0.050, 0.036, 0.040, 0, 0],
		[-0.150, 0.048, 0.054, 0, 0],
		[-0.180, 0.034, 0.036, 0, 0],
		[-0.320, 0.026, 0.026, 0, 0],
	], Palette.GRAY, 0.10, 0.4, 6, 0.2, _along_z(), BodyMesh.BOTH)
	m.box(Vector3(0, 0.032, -0.060), Vector3(0.066, 0.050, 0.120), Palette.ORANGE, 0.35)
	m.box(GRIP_REAR + Vector3(0, -0.020, 0), Vector3(0.028, 0.090, 0.036), Palette.BLACK, 0.1, Basis.from_euler(Vector3(-0.2, 0, 0)))
	m.box(GRIP_FORE + Vector3(0.010, 0, 0), Vector3(0.090, 0.026, 0.028), Palette.BLACK, 0.1)
	# Fluted bit.
	m.loft([[-0.310, 0.014, 0.014, 0, 0], [-0.355, 0.029, 0.029, 0, 0], [-0.385, 0.016, 0.016, 0, 0], [-0.425, 0.025, 0.025, 0, 0], [-0.530, 0.003, 0.003, 0, 0]], Palette.CONCRETE, 0.0, 0.2, 5, 0.0, _along_z())
	_attach(_tool, m)


## Turns the loft axis (+Y) to point right (+X), for hinge pins.
func _along_x() -> Transform3D:
	return Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3.ZERO)


## Turns the loft axis (+Y) to point backwards (+Z), for boots and the drill.
func _along_z() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3.ZERO)


func _build_carry() -> void:
	_carry = MeshInstance3D.new()
	_carry.visible = false
	_torso.add_child(_carry)
	_carry_glow = OmniLight3D.new()
	_carry_glow.omni_range = 2.4
	_carry_glow.omni_attenuation = 1.3
	_carry_glow.shadow_enabled = false
	_carry_glow.position = Vector3(0, 0.05, -0.16)
	_carry.add_child(_carry_glow)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.46
	torus.rings = 12
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.03, 0)
	_ring.scale = Vector3(1, 0.4, 1)
	_ring.material_override = RockFactory.material_for("hazard")
	_ring.visible = false
	add_child(_ring)


func _build_headlamp() -> void:
	# Negative x aims below the horizon, so the pool lands on the floor ahead.
	var aim := Vector3(-15, 0, 0)
	headlamp = SpotLight3D.new()
	headlamp.light_color = Palette.AMBER.lerp(Palette.WHITE, 0.35)
	headlamp.light_energy = 5.6
	headlamp.spot_range = 12.5
	headlamp.spot_angle = 34.0
	headlamp.spot_attenuation = 0.55
	headlamp.shadow_enabled = false
	headlamp.position = Vector3(0, 0.198, -0.17)
	headlamp.rotation_degrees = aim
	_head.add_child(headlamp)

	_beam = MeshInstance3D.new()
	_beam.mesh = _beam_mesh()
	_beam.material_override = _beam_material()
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = Vector3(0, 0.198, -0.17)
	_beam.rotation_degrees = aim
	_head.add_child(_beam)


func _frame_color() -> Color:
	return Palette.GUNMETAL.lerp(Palette.SLATE, 0.35)


func _boot_color() -> Color:
	return Palette.GUNMETAL


func _leather_color() -> Color:
	return Palette.SLATE.lerp(Palette.AMBER, 0.32)


func _lens(radius: float) -> CylinderMesh:
	var lens := CylinderMesh.new()
	lens.top_radius = radius
	lens.bottom_radius = radius
	lens.height = 0.018
	lens.radial_segments = 8
	lens.rings = 0
	return lens


func _pivot(node_name: String, pos: Vector3, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	(parent if parent else self).add_child(node)
	return node


func _attach(bone: Node3D, body: BodyMesh) -> void:
	triangle_count += body.triangle_count()
	_add_mesh(bone, body.commit(), Vector3.ZERO, _plate)


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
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


func _plate_material() -> StandardMaterial3D:
	var mat := _matte(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = _grit()
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 2.6
	return mat


## Worn paint, multiplied over the vertex colours: soot, rust blooms and scratches.
static func _grit() -> Texture2D:
	if _grit_texture:
		return _grit_texture
	var blotch := FastNoiseLite.new()
	blotch.seed = 7
	blotch.frequency = 0.11
	var rust := FastNoiseLite.new()
	rust.seed = 33
	rust.frequency = 0.09
	var fine := FastNoiseLite.new()
	fine.seed = 21
	fine.frequency = 0.34
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v := 0.88 + fine.get_noise_2d(x, y) * 0.18
			var soot := blotch.get_noise_2d(x, y)
			if soot > 0.05:
				v -= minf((soot - 0.05) * 0.75, 0.26)
			var c := Color(v, v * 0.985, v * 0.96)
			# Scratches run across the grain and show brighter metal.
			if fine.get_noise_2d(x * 0.35, y * 4.0) > 0.42:
				c = Color(1.0, 0.98, 0.95)
			if rust.get_noise_2d(x, y) > 0.30:
				c = c.lerp(Palette.ORANGE_DIM, 0.45)
			img.set_pixel(x, y, c)
	_grit_texture = ImageTexture.create_from_image(img)
	return _grit_texture


func _hazard_patch() -> StandardMaterial3D:
	var mat := _matte(Palette.CONCRETE)
	mat.albedo_texture = RockFactory.hazard_texture()
	mat.uv1_scale = Vector3(1.5, 0.8, 1)
	return mat


func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	# Black albedo: added scene light would clip ambers to flat yellow.
	var mat := _matte(Palette.BLACK)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


func _crystal_material() -> StandardMaterial3D:
	var mat := _matte(Color.WHITE)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat


## Helmet-sized cluster. Facets carry their own orange-to-white tones, so it
## glows without clipping to a flat white blob.
func _crystal_cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tones := [
		Palette.ORANGE,
		Palette.ORANGE.lerp(Palette.WHITE, 0.62),
		Palette.ORANGE.lerp(Palette.AMBER, 0.6),
		Palette.ORANGE.lerp(Palette.WHITE, 0.32),
		Palette.ORANGE_DIM.lerp(Palette.ORANGE, 0.45),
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
