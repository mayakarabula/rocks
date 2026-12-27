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
	if kind == "ore":
		_mesh.mesh = RockFactory.ore_mesh()
		_mesh.material_override = RockFactory.material_for("ore_vein")
		_mesh.scale = Vector3(1.9, 1.9, 1.9)
	else:
		_mesh.mesh = RockFactory.crystal_mesh()
		_mesh.material_override = RockFactory.material_for("crystal_glow")
		_mesh.scale = Vector3(1.85, 2.05, 1.85)
	add_child(_mesh)


func _process(delta: float) -> void:
	if _mesh:
		_mesh.rotate_y(delta * 1.4)
		_mesh.position.y = 0.08 * sin(Time.get_ticks_msec() * 0.006)


func job_kind() -> String:
	return "collect_ore" if kind == "ore" else "collect_crystal"
