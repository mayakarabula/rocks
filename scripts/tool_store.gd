class_name ToolStore
extends Node3D

var drop_radius: float = 2.4


func setup(world_pos: Vector3) -> void:
	position = world_pos
	_build_visual()
	_add_light()


func _build_visual() -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.6, 1.7, 2.6)
	body.mesh = mesh
	body.position = Vector3(0, 0.95, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.48, 0.62)
	mat.roughness = 0.6
	body.material_override = mat
	add_child(body)

	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(2.9, 0.28, 2.9)
	roof.mesh = roof_mesh
	roof.position = Vector3(0, 1.9, 0)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.85, 0.32, 0.18)
	roof.material_override = roof_mat
	add_child(roof)

	for sx in [-0.7, 0.7]:
		for sz in [-0.7, 0.7]:
			var stud := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.16
			cyl.bottom_radius = 0.16
			cyl.height = 0.16
			stud.mesh = cyl
			stud.position = Vector3(sx, 2.12, sz)
			stud.material_override = roof_mat
			add_child(stud)

	var sign := MeshInstance3D.new()
	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(1.4, 0.45, 0.12)
	sign.mesh = sign_mesh
	sign.position = Vector3(0, 1.35, 1.36)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.95, 0.85, 0.35)
	sign.material_override = sign_mat
	add_child(sign)


func _add_light() -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.62)
	light.light_energy = 2.4
	light.omni_range = 14.0
	light.shadow_enabled = false
	light.position = Vector3(0, 3.2, 0)
	add_child(light)


func is_in_drop_range(world_pos: Vector3) -> bool:
	var flat := Vector2(world_pos.x - position.x, world_pos.z - position.z)
	return flat.length() <= drop_radius
