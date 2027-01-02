class_name CameraRig
extends Node3D

var camera: Camera3D
var yaw: float = deg_to_rad(45.0)
var pitch: float = deg_to_rad(-52.0)
var distance: float = 18.0
var min_distance: float = 10.0
var max_distance: float = 38.0
var pan_speed: float = 18.0
var edge_margin: float = 18.0
var map_limit: float = 52.0

var _drag_panning: bool = false
var _mouse_moved: bool = false


func setup(map_world_size: float) -> void:
	map_limit = map_world_size * 0.65
	max_distance = maxf(38.0, map_world_size * 0.72)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.near = 0.1
	camera.far = 120.0
	camera.current = true
	add_child(camera)
	position = Vector3(map_world_size * 0.5, 0.0, map_world_size * 0.72)
	_apply_camera()


func _process(delta: float) -> void:
	if Game.mission_locked():
		_apply_camera()
		return
	var pan := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan.x += 1.0
	if Input.is_key_pressed(KEY_Q):
		yaw += delta * 1.4
	if Input.is_key_pressed(KEY_E):
		yaw -= delta * 1.4

	var vp := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	# Ignore edge-scroll until the pointer has actually moved. Browsers and
	# headless sessions often report (0, 0) on boot, which would pan away.
	var mouse_inside := mouse.x >= 0.0 and mouse.y >= 0.0 and mouse.x <= vp.x and mouse.y <= vp.y
	if _mouse_moved and mouse_inside and not _pointer_over_ui():
		if mouse.x <= edge_margin:
			pan.x -= 1.0
		elif mouse.x >= vp.x - edge_margin:
			pan.x += 1.0
		if mouse.y <= edge_margin:
			pan.z -= 1.0
		elif mouse.y >= vp.y - edge_margin:
			pan.z += 1.0

	if pan != Vector3.ZERO:
		pan = pan.normalized()
		var rotated := pan.rotated(Vector3.UP, yaw)
		position += rotated * pan_speed * delta * (distance / 22.0)
		_clamp_position()
	_apply_camera()


func notify_mouse_moved() -> void:
	_mouse_moved = true


func pan_by_screen_delta(delta: Vector2) -> void:
	var scale := distance * 0.0028
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	position -= right * delta.x * scale
	position -= forward * delta.y * scale
	_clamp_position()
	_apply_camera()


func zoom_by(amount: float) -> void:
	distance = clampf(distance + amount, min_distance, max_distance)
	_apply_camera()


func rotate_by(radians: float) -> void:
	yaw += radians
	_apply_camera()


func rotate_step(direction: int) -> void:
	yaw += deg_to_rad(20.0) * float(direction)
	_apply_camera()


func _apply_camera() -> void:
	if camera == null:
		return
	var offset := Vector3(
		sin(yaw) * cos(pitch),
		-sin(pitch),
		cos(yaw) * cos(pitch)
	) * distance
	# pitch is negative, so -sin(pitch) is positive height.
	camera.position = offset
	camera.look_at(global_position + Vector3(0, 0.4, 0), Vector3.UP)


func _clamp_position() -> void:
	position.x = clampf(position.x, -4.0, map_limit * 2.0)
	position.z = clampf(position.z, -4.0, map_limit * 2.0)
	position.y = 0.0


func _pointer_over_ui() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null


func screen_ray(screen_pos: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return {"origin": origin, "dir": dir}


func ground_hit(screen_pos: Vector2) -> Vector3:
	var ray := screen_ray(screen_pos)
	var plane := Plane(Vector3.UP, 0.0)
	var hit: Variant = plane.intersects_ray(ray.origin, ray.dir)
	if hit == null:
		return Vector3.INF
	return hit
