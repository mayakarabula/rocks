class_name ToolStore
extends Node3D

## Worn concrete-and-gunmetal shelter. Same grit as the cave clutter, so the
## base sits in the rock instead of reading as a clean prefab box.

## Half size of the shelter pad, side locker, drum, and door step, for keeping robots clear.
const FOOTPRINT := Vector2(2.05, 1.92)
## Extra gap so a body stops short of the walls instead of brushing them.
const CLEARANCE := 0.2

## Wide enough that a hauler stopped outside the shelter can still unload.
var drop_radius: float = 5.0


func setup(world_pos: Vector3) -> void:
	position = world_pos
	_build_visual()
	_add_light()


func _build_visual() -> void:
	var body := BodyMesh.new(41)
	body.grime = 1.25
	var glow := BodyMesh.new()
	glow.grime = 0.0

	var concrete := Palette.CONCRETE.lerp(Palette.GRAY, 0.35)
	var hull := Palette.BONE.lerp(Palette.CONCRETE, 0.42)
	var steel := Palette.GUNMETAL.lerp(Palette.GRAY, 0.25)
	var worn := Palette.ORANGE_DIM.lerp(Palette.ORANGE, 0.35)

	# Skids and a sooty pad under the shelter.
	body.box(Vector3(0, 0.05, 0), Vector3(3.15, 0.10, 2.65), Palette.SLATE, 0.55)
	for x in [-1.15, 1.15]:
		body.box(Vector3(x, 0.12, 0), Vector3(0.22, 0.10, 2.45), steel, 0.4)

	# Hull: concrete shell, darker plinth, panel seams.
	body.box(Vector3(0, 0.28, 0), Vector3(2.55, 0.28, 2.05), steel, 0.5)
	body.box(Vector3(0, 0.92, 0), Vector3(2.42, 1.15, 1.92), hull, 0.38)
	for x in [-0.78, 0.0, 0.78]:
		body.box(Vector3(x, 0.92, 0), Vector3(0.06, 1.12, 1.96), steel, 0.25)
	for z in [-0.98, 0.98]:
		body.box(Vector3(0, 0.92, z), Vector3(2.46, 1.12, 0.05), steel, 0.3)

	# Roof lip, slightly proud, with a sootier top.
	body.box(Vector3(0, 1.56, 0), Vector3(2.68, 0.10, 2.18), steel, 0.45)
	body.box(Vector3(0, 1.64, 0), Vector3(2.52, 0.06, 2.02), Palette.SLATE.lerp(Palette.GUNMETAL, 0.4), 0.55)

	# Recessed door and a worn step.
	body.box(Vector3(0, 0.62, 0.98), Vector3(0.78, 0.98, 0.08), Palette.SLATE, 0.35)
	body.box(Vector3(0, 0.64, 1.03), Vector3(0.62, 0.86, 0.04), Palette.BLACK.lerp(Palette.SLATE, 0.4), 0.15)
	body.box(Vector3(0, 0.16, 1.18), Vector3(0.9, 0.08, 0.28), steel, 0.45)
	body.box(Vector3(0.22, 0.68, 1.06), Vector3(0.06, 0.06, 0.04), Palette.CONCRETE, 0.2)

	_hazard_strip(body, Vector3(0, 1.28, 1.02), Vector3(2.2, 0.12, 0.04), worn)
	_hazard_strip(body, Vector3(0, 1.28, -1.02), Vector3(2.2, 0.12, 0.04), worn)
	_hazard_strip(body, Vector3(1.24, 1.28, 0), Vector3(0.04, 0.12, 1.7), worn)
	_hazard_strip(body, Vector3(-1.24, 1.28, 0), Vector3(0.04, 0.12, 1.7), worn)

	# Vent, stencil plate, and a side locker.
	body.box(Vector3(0.72, 1.12, 1.02), Vector3(0.48, 0.22, 0.05), steel, 0.3)
	for i in 3:
		body.box(Vector3(0.72, 1.06 + i * 0.05, 1.05), Vector3(0.40, 0.015, 0.02), Palette.BLACK, 0.1)
	body.box(Vector3(-0.55, 1.00, 1.02), Vector3(0.72, 0.22, 0.04), worn, 0.35)
	body.box(Vector3(1.42, 0.38, 0.55), Vector3(0.48, 0.42, 0.40), Palette.ORANGE_DIM.lerp(Palette.GUNMETAL, 0.35), 0.4)
	body.box(Vector3(1.42, 0.52, 0.55), Vector3(0.50, 0.05, 0.42), steel, 0.3)

	# Drum and a cable run off the back corner.
	body.loft([[0.52, 0.16, 0.16, -1.42, 0.72], [0.0, 0.17, 0.17, -1.42, 0.72]], Palette.GUNMETAL.lerp(Palette.ORANGE_DIM, 0.2), 0.15, 0.55, 8, 0.0, Transform3D.IDENTITY, BodyMesh.BOTH)
	body.tube([Vector3(-1.1, 0.2, -0.9), Vector3(-1.35, 0.04, -1.15), Vector3(-1.55, 0.03, -0.7)], 0.02, Palette.BLACK, 0.2)

	# Mast and a small dish, same worn steel as the roof.
	body.tube([Vector3(-0.85, 1.66, -0.55), Vector3(-0.85, 2.28, -0.55)], 0.025, Palette.CONCRETE, 0.25)
	body.box(Vector3(-0.85, 2.34, -0.55), Vector3(0.16, 0.08, 0.16), worn, 0.3)

	# Work lamp over the door, matching the cave tripod lights.
	body.box(Vector3(0, 1.42, 1.08), Vector3(0.28, 0.10, 0.08), Palette.ORANGE_DIM, 0.25)
	glow.box(Vector3(0, 1.42, 1.13), Vector3(0.20, 0.06, 0.02), Palette.AMBER.lerp(Palette.WHITE, 0.55), 0.0)

	var body_mi := MeshInstance3D.new()
	body_mi.mesh = body.commit()
	body_mi.material_override = MinerRig.worn_material()
	add_child(body_mi)
	var glow_mi := MeshInstance3D.new()
	glow_mi.mesh = glow.commit()
	glow_mi.material_override = RockFactory.material_for("glow")
	add_child(glow_mi)


func _hazard_strip(body: BodyMesh, center: Vector3, size: Vector3, worn: Color) -> void:
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var steps := 7
	for i in steps:
		var t := (float(i) + 0.5) / float(steps) - 0.5
		var pos := center
		var piece := size
		if along_x:
			pos.x += t * length
			piece.x = length / float(steps) * 0.92
		else:
			pos.z += t * length
			piece.z = length / float(steps) * 0.92
		var color := worn if i % 2 == 0 else Palette.BLACK.lerp(Palette.SLATE, 0.3)
		body.box(pos, piece, color, 0.28)


func _add_light() -> void:
	var light := OmniLight3D.new()
	light.light_color = Palette.BONE.lerp(Palette.AMBER, 0.25)
	light.light_energy = 2.6
	light.omni_range = 14.0
	light.shadow_enabled = false
	light.position = Vector3(0, 2.6, 0)
	add_child(light)

	var work := OmniLight3D.new()
	work.light_color = Palette.AMBER.lerp(Palette.ORANGE, 0.35)
	work.light_energy = 1.3
	work.omni_range = 7.5
	work.shadow_enabled = false
	work.position = Vector3(0, 1.45, 1.25)
	add_child(work)


## Shortest flat step that takes a robot of this radius clear of the walls.
func push_clear(world_pos: Vector3, radius: float) -> Vector3:
	var x := world_pos.x - position.x
	var z := world_pos.z - position.z
	var over := FOOTPRINT + Vector2.ONE * (radius + CLEARANCE) - Vector2(absf(x), absf(z))
	if over.x <= 0.0 or over.y <= 0.0:
		return Vector3.ZERO
	if over.x < over.y:
		return Vector3(over.x if x >= 0.0 else -over.x, 0, 0)
	return Vector3(0, 0, over.y if z >= 0.0 else -over.y)


func is_in_drop_range(world_pos: Vector3) -> bool:
	var flat := Vector2(world_pos.x - position.x, world_pos.z - position.z)
	return flat.length() <= drop_radius
