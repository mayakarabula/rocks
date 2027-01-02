class_name InputController
extends Node

var cave: CaveWorld
var camera_rig: CameraRig
var miners: Array[Miner] = []
var board: TaskBoard
var hud: CanvasLayer
var yard: BuildYard
var build_kind: String = ""

var box_select_mode: bool = false
var selected: Array[Miner] = []

var _mouse_down: bool = false
var _mouse_dragged: bool = false
var _mouse_start: Vector2 = Vector2.ZERO
var _select_rect: ColorRect

var _touches: Dictionary = {}
var _touch_start_time: float = 0.0
var _touch_start_pos: Vector2 = Vector2.ZERO
var _one_finger_panning: bool = false
var _long_press_armed: bool = false
var _pinch_last_dist: float = 0.0
var _twist_last_angle: float = 0.0
var _ignore_mouse_until: float = 0.0

const TAP_SLOP := 14.0
const LONG_PRESS_SEC := 0.45


func setup(p_cave: CaveWorld, p_camera: CameraRig, p_miners: Array[Miner], p_board: TaskBoard, p_hud: CanvasLayer, p_yard: BuildYard) -> void:
	cave = p_cave
	camera_rig = p_camera
	miners = p_miners
	board = p_board
	hud = p_hud
	yard = p_yard
	_select_rect = ColorRect.new()
	_select_rect.color = Palette.with_alpha(Palette.ORANGE, 0.22)
	_select_rect.visible = false
	_select_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_select_rect)


func set_box_select_mode(on: bool) -> void:
	box_select_mode = on


func set_build_kind(kind: String) -> void:
	build_kind = kind
	if yard == null:
		return
	if build_kind == "":
		yard.hide_ghost()
	else:
		var cost := yard.cost_of(build_kind)
		if build_kind == "path":
			Game.show_toast("Path costs %d ore. A miner must build it." % cost)
		elif build_kind == "works":
			Game.show_toast("Production bay costs %d ore. A miner must build it." % cost)
		else:
			Game.show_toast("Light pod costs %d ore and must stay near a building." % cost)


func _unhandled_input(event: InputEvent) -> void:
	if Game.mission_locked():
		return
	if event is InputEventScreenTouch:
		_on_screen_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_screen_drag(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if Time.get_ticks_msec() / 1000.0 < _ignore_mouse_until:
			return
		_on_mouse_button(event)
	elif event is InputEventMouseMotion:
		if Time.get_ticks_msec() / 1000.0 < _ignore_mouse_until:
			return
		camera_rig.notify_mouse_moved()
		_on_mouse_motion(event)
		_update_build_ghost(event.position)


func _process(_delta: float) -> void:
	if _touches.size() == 1 and not _one_finger_panning and not box_select_mode:
		var elapsed := Time.get_ticks_msec() / 1000.0 - _touch_start_time
		if elapsed >= LONG_PRESS_SEC:
			_long_press_armed = true
			box_select_mode = true
			Game.show_toast("Drag to box-select miners")
	for miner in selected:
		if miner.riding != null:
			_select_only([miner.riding])
			Game.show_toast("%s ready to drive" % miner.riding.display_name())
			break


func _on_mouse_button(event: InputEventMouseButton) -> void:
	if _over_ui():
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		camera_rig.zoom_by(-1.6)
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		camera_rig.zoom_by(1.6)
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_mouse_down = true
			_mouse_dragged = false
			_mouse_start = event.position
		else:
			if _mouse_down:
				if build_kind != "" and not _mouse_dragged:
					_try_build(event.position)
				elif _mouse_dragged or box_select_mode:
					_finish_box_select(event.position)
				else:
					_handle_tap(event.position, false)
			_mouse_down = false
			_select_rect.visible = false
			if box_select_mode and not _long_press_armed:
				pass
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if build_kind != "":
			_cancel_build()
		else:
			_handle_command(event.position)
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_MIDDLE:
		_mouse_down = event.pressed
		_mouse_start = event.position


func _on_mouse_motion(event: InputEventMouseMotion) -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		camera_rig.pan_by_screen_delta(event.relative)
		return
	if not _mouse_down:
		return
	if event.position.distance_to(_mouse_start) > 8.0:
		_mouse_dragged = true
	if _mouse_dragged or box_select_mode:
		_update_select_rect(_mouse_start, event.position)


func _on_screen_touch(event: InputEventScreenTouch) -> void:
	_ignore_mouse_until = Time.get_ticks_msec() / 1000.0 + 0.35
	if event.pressed:
		if _over_ui_at(event.position):
			return
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_touch_start_time = Time.get_ticks_msec() / 1000.0
			_touch_start_pos = event.position
			_one_finger_panning = false
			_long_press_armed = false
		elif _touches.size() == 2:
			_one_finger_panning = false
			_pinch_last_dist = _touch_distance()
			_twist_last_angle = _touch_angle()
	else:
		var was_one := _touches.size() == 1
		var start_pos := _touch_start_pos
		_touches.erase(event.index)
		if was_one and _touches.is_empty():
			var elapsed := Time.get_ticks_msec() / 1000.0 - _touch_start_time
			var moved := event.position.distance_to(start_pos)
			if _long_press_armed or box_select_mode:
				_finish_box_select(event.position)
				box_select_mode = false
				_long_press_armed = false
				_select_rect.visible = false
			elif not _one_finger_panning and moved <= TAP_SLOP and elapsed < 0.4:
				if build_kind != "":
					_try_build(event.position)
				else:
					_handle_tap(event.position, true)
		_one_finger_panning = false


func _on_screen_drag(event: InputEventScreenDrag) -> void:
	_ignore_mouse_until = Time.get_ticks_msec() / 1000.0 + 0.35
	if not _touches.has(event.index):
		return
	_touches[event.index] = event.position
	if _touches.size() >= 2:
		var dist := _touch_distance()
		if _pinch_last_dist > 1.0:
			camera_rig.zoom_by((_pinch_last_dist - dist) * 0.04)
		_pinch_last_dist = dist
		var ang := _touch_angle()
		camera_rig.rotate_by(ang - _twist_last_angle)
		_twist_last_angle = ang
		return
	if box_select_mode or _long_press_armed:
		_update_select_rect(_touch_start_pos, event.position)
		return
	if event.position.distance_to(_touch_start_pos) > TAP_SLOP:
		_one_finger_panning = true
		camera_rig.pan_by_screen_delta(event.relative)


func _touch_points() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for k in _touches.keys():
		pts.append(_touches[k])
	return pts


func _touch_distance() -> float:
	var pts := _touch_points()
	if pts.size() < 2:
		return 0.0
	return pts[0].distance_to(pts[1])


func _touch_angle() -> float:
	var pts := _touch_points()
	if pts.size() < 2:
		return 0.0
	return (pts[1] - pts[0]).angle()


func _close_works() -> void:
	if yard:
		yard.set_selected_works(Vector2i(-1, -1))
	if hud and hud.has_method("set_works_open"):
		hud.set_works_open(false)


func request_produce(kind: String) -> void:
	if yard == null or yard.selected_works.x < 0:
		Game.show_toast("Click a finished production bay")
		return
	var reason := yard.start_job(yard.selected_works, kind)
	if reason != "":
		Game.show_toast(reason)
		return
	if kind == "hauler":
		Game.show_toast("Bay is building a hauler")
	elif kind == "drone":
		Game.show_toast("Bay is building a drone")
	elif kind == "quad":
		Game.show_toast("Bay is building a quad")
	elif kind == "hover":
		Game.show_toast("Bay is building a hover")
	else:
		Game.show_toast("Bay is building a miner")


func _cancel_build() -> void:
	build_kind = ""
	if yard:
		yard.hide_ghost()
	if hud and hud.has_method("set_build_kind"):
		hud.set_build_kind("")
	Game.show_toast("Build cancelled")


func _try_build(screen_pos: Vector2) -> void:
	if yard == null or build_kind == "":
		return
	var tile := _tile_at(screen_pos)
	var reason := yard.commit_reason(build_kind, tile)
	if reason != "":
		Game.show_toast(reason)
		return
	if not yard.queue_site(build_kind, tile):
		Game.show_toast(yard.commit_reason(build_kind, tile))
		return
	board.enqueue_build(tile)
	if not selected.is_empty():
		var builders := 0
		for miner in selected:
			if miner.can_build():
				miner.order_build(tile)
				builders += 1
		if builders == 0:
			Game.show_toast("That unit only collects ore and crystals")
	if build_kind == "light":
		Game.show_toast("Light pod site marked")
	elif build_kind == "works":
		Game.show_toast("Production bay site marked")
	else:
		Game.show_toast("Path site marked")
	_update_build_ghost(screen_pos)


func _update_build_ghost(screen_pos: Vector2) -> void:
	if yard == null or build_kind == "":
		return
	yard.show_ghost(build_kind, _tile_at(screen_pos))


func _handle_tap(screen_pos: Vector2, from_touch: bool) -> void:
	var miner := _miner_at(screen_pos)
	if miner:
		_close_works()
		if Input.is_key_pressed(KEY_SHIFT):
			_toggle_select(miner)
		else:
			_select_only([miner])
		return
	var tile := _tile_at(screen_pos)
	if yard != null and yard.has_works(tile):
		_select_only([])
		yard.set_selected_works(tile)
		if hud and hud.has_method("set_works_open"):
			hud.set_works_open(true)
		Game.show_toast("Production bay ready")
		return
	_close_works()
	if from_touch and not selected.is_empty():
		_handle_command(screen_pos)
		return
	if not from_touch:
		_select_only([])
	elif selected.is_empty():
		_select_only([])


func _handle_command(screen_pos: Vector2) -> void:
	var unit := _miner_at(screen_pos)
	if _is_mount(unit):
		_command_mount(unit)
		return
	var tile := _tile_at(screen_pos)
	if tile.x < 0:
		return
	if cave.is_diggable(tile):
		if not cave.is_mineable_now(tile):
			Game.show_toast("That wall cannot be mined yet")
			return
		if selected.is_empty():
			board.enqueue_dig(tile)
			Game.show_toast("Dig queued")
		else:
			var diggers := 0
			for miner in selected:
				if miner.can_dig():
					miner.order_dig(tile)
					diggers += 1
			if diggers == 0:
				Game.show_toast("That unit cannot dig")
			else:
				Game.show_toast("Dig order")
		return
	if cave.is_blocked(tile):
		Game.show_toast("That rock cannot be dug")
		return
	if selected.is_empty():
		return
	var pickup := cave.pickup_at(tile)
	if pickup != null:
		var collectors := 0
		for miner in selected:
			if _parked_mount(miner):
				continue
			miner.order_collect(pickup)
			collectors += 1
		if collectors == 0:
			Game.show_toast("A robot must mount the vehicle first")
		else:
			Game.show_toast("Collect order")
		return
	var movers := 0
	var blocked_water := cave.is_water(tile)
	for miner in selected:
		if _parked_mount(miner):
			continue
		if blocked_water and not miner.can_fly():
			continue
		miner.order_move(tile)
		movers += 1
	if movers == 0:
		if blocked_water:
			Game.show_toast("Only flying units can cross water")
		else:
			Game.show_toast("A robot must mount the vehicle first")


func _is_mount(unit: Miner) -> bool:
	return unit != null and unit.has_method("try_mount")


func _parked_mount(unit: Miner) -> bool:
	return _is_mount(unit) and unit.get("driver") == null


func _command_mount(vehicle: Miner) -> void:
	var label := vehicle.display_name().to_lower()
	if selected.size() == 1 and selected[0] == vehicle:
		if vehicle.get("driver") != null:
			vehicle.dismount()
			_select_only([vehicle])
			Game.show_toast("Driver dismounted")
		else:
			Game.show_toast("Select a miner, then right-click the %s to mount" % label)
		return
	var rider: Miner = null
	for miner in selected:
		if miner is Hauler or _is_mount(miner) or miner.riding != null:
			continue
		rider = miner
		break
	if rider == null:
		Game.show_toast("Only a miner can drive the %s" % label)
		return
	if vehicle.get("driver") != null:
		Game.show_toast("That %s already has a driver" % label)
		return
	rider.order_mount(vehicle)
	Game.show_toast("Mounting the %s" % label)


func _finish_box_select(end_pos: Vector2) -> void:
	var rect := Rect2(_mouse_start if _touches.is_empty() else _touch_start_pos, Vector2.ZERO)
	rect = rect.expand(end_pos).abs()
	if _mouse_dragged:
		rect = Rect2(_mouse_start, Vector2.ZERO).expand(end_pos).abs()
	var hits: Array[Miner] = []
	for miner in miners:
		var sp := camera_rig.camera.unproject_position(miner.global_position + Vector3(0, 0.8, 0))
		if rect.has_point(sp):
			hits.append(miner)
	if hits.is_empty() and rect.size.length() < 12.0:
		_handle_tap(end_pos, not _touches.is_empty())
	else:
		_select_only(hits)
	box_select_mode = false
	_select_rect.visible = false


func _update_select_rect(a: Vector2, b: Vector2) -> void:
	var rect := Rect2(a, Vector2.ZERO).expand(b).abs()
	_select_rect.visible = true
	_select_rect.position = rect.position
	_select_rect.size = rect.size


func _miner_at(screen_pos: Vector2) -> Miner:
	var best: Miner = null
	var best_d := 36.0
	for miner in miners:
		if miner.riding != null:
			continue
		var lift := 0.7 if miner is Hover else (0.55 if miner is Quad else 0.8)
		var sp := camera_rig.camera.unproject_position(miner.global_position + Vector3(0, lift, 0))
		var d := sp.distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best = miner
	return best


func _tile_at(screen_pos: Vector2) -> Vector2i:
	var hit := camera_rig.ground_hit(screen_pos)
	if hit == Vector3.INF:
		return Vector2i(-1, -1)
	var tile := cave.world_to_tile(hit)
	if not cave.level.in_bounds(tile):
		return Vector2i(-1, -1)
	return tile


func _select_only(list: Array) -> void:
	selected.clear()
	for miner in miners:
		var on := miner in list
		miner.set_selected(on)
		if on:
			selected.append(miner)
	Game.set_selected_count(selected.size())


func _toggle_select(miner: Miner) -> void:
	if miner in selected:
		selected.erase(miner)
		miner.set_selected(false)
	else:
		selected.append(miner)
		miner.set_selected(true)
	Game.set_selected_count(selected.size())


func _over_ui() -> bool:
	return get_viewport().gui_get_hovered_control() != null


func _over_ui_at(_pos: Vector2) -> bool:
	return get_viewport().gui_get_hovered_control() != null
