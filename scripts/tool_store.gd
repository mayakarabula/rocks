class_name ToolStore
extends Node3D

var drop_radius: float = 2.4


func setup(world_pos: Vector3) -> void:
	position = world_pos
	_build_visual()
	_add_light()


func _build_visual() -> void:
	var hull_mat := RockFactory.material_for("prefab")
	var dark := RockFactory.material_for("prefab_dark")
	var hazard := RockFactory.material_for("hazard")

	var pad := MeshInstance3D.new()
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(3.1, 0.12, 2.6)
	pad.mesh = pad_mesh
	pad.position = Vector3(0, 0.08, 0)
	pad.material_override = dark
	add_child(pad)

	var hull := MeshInstance3D.new()
	var hull_mesh := BoxMesh.new()
	hull_mesh.size = Vector3(2.5, 1.45, 2.0)
	hull.mesh = hull_mesh
	hull.position = Vector3(0, 0.86, 0)
	hull.material_override = hull_mat
	add_child(hull)

	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(2.62, 0.12, 2.12)
	roof.mesh = roof_mesh
	roof.position = Vector3(0, 1.64, 0)
	roof.material_override = dark
	add_child(roof)

	var door := MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(0.7, 1.05, 0.08)
	door.mesh = door_mesh
	door.position = Vector3(0, 0.68, 1.04)
	door.material_override = dark
	add_child(door)

	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(2.52, 0.12, 0.06)
	stripe.mesh = stripe_mesh
	stripe.position = Vector3(0, 1.28, 1.04)
	stripe.material_override = hazard
	add_child(stripe)

	var vent := MeshInstance3D.new()
	var vent_mesh := BoxMesh.new()
	vent_mesh.size = Vector3(0.55, 0.28, 0.08)
	vent.mesh = vent_mesh
	vent.position = Vector3(0.75, 1.15, 1.04)
	vent.material_override = dark
	add_child(vent)

	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.04
	mast_mesh.bottom_radius = 0.05
	mast_mesh.height = 0.7
	mast_mesh.radial_segments = 6
	mast.mesh = mast_mesh
	mast.position = Vector3(-0.9, 2.05, -0.6)
	mast.material_override = hull_mat
	add_child(mast)

	var dish := MeshInstance3D.new()
	var dish_mesh := SphereMesh.new()
	dish_mesh.radius = 0.12
	dish_mesh.height = 0.16
	dish_mesh.radial_segments = 6
	dish_mesh.rings = 3
	dish.mesh = dish_mesh
	dish.position = Vector3(-0.9, 2.42, -0.6)
	dish.material_override = hazard
	add_child(dish)

	var crate := MeshInstance3D.new()
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(0.55, 0.4, 0.45)
	crate.mesh = crate_mesh
	crate.position = Vector3(1.45, 0.32, 0.7)
	crate.material_override = RockFactory.material_for("prefab_dark")
	add_child(crate)

	var stencil := MeshInstance3D.new()
	var stencil_mesh := BoxMesh.new()
	stencil_mesh.size = Vector3(0.9, 0.22, 0.05)
	stencil.mesh = stencil_mesh
	stencil.position = Vector3(-0.55, 1.05, 1.04)
	stencil.material_override = RockFactory.material_for("prefab_dark")
	add_child(stencil)

	for i in 3:
		var rib := MeshInstance3D.new()
		var rib_mesh := BoxMesh.new()
		rib_mesh.size = Vector3(0.08, 1.2, 2.02)
		rib.mesh = rib_mesh
		rib.position = Vector3(-0.8 + float(i) * 0.8, 0.86, 0)
		rib.material_override = RockFactory.material_for("prefab_dark")
		add_child(rib)


func _add_light() -> void:
	var light := OmniLight3D.new()
	light.light_color = Palette.BONE
	light.light_energy = 2.8
	light.omni_range = 15.0
	light.shadow_enabled = false
	light.position = Vector3(0, 2.8, 0)
	add_child(light)


func is_in_drop_range(world_pos: Vector3) -> bool:
	var flat := Vector2(world_pos.x - position.x, world_pos.z - position.z)
	return flat.length() <= drop_radius
