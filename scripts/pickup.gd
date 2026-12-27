class_name Pickup
extends Node3D

var kind: String = "ore"
var tile: Vector2i = Vector2i.ZERO
var claimed_by: Node = null
var collected: bool = false

var _mesh: MeshInstance3D


func setup(p_kind: String, p_tile: Vector2i, world_pos: Vector3) -> void:
	kind = p_kind
	tile = p_tile
	position = world_pos
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.45, 0.45) if kind == "ore" else Vector3(0.38, 0.62, 0.38)
	_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	if kind == "ore":
		mat.albedo_color = Color(0.95, 0.62, 0.12)
		mat.metallic = 0.35
		mat.roughness = 0.4
	else:
		mat.albedo_color = Color(0.35, 0.9, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.7, 0.95)
		mat.emission_energy_multiplier = 0.8
		mat.roughness = 0.2
	_mesh.material_override = mat
	add_child(_mesh)


func _process(delta: float) -> void:
	if _mesh:
		_mesh.rotate_y(delta * 1.6)
		_mesh.position.y = 0.08 * sin(Time.get_ticks_msec() * 0.006)


func job_kind() -> String:
	return "collect_ore" if kind == "ore" else "collect_crystal"
