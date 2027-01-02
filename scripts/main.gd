extends Node3D

const LEVEL_PATH := "res://levels/cave_01.json"

var cave: CaveWorld
var camera_rig: CameraRig
var store: ToolStore
var board: TaskBoard
var hud: GameHUD
var input_controller: InputController
var landslide: Landslide
var miners: Array[Miner] = []
var pickups_root: Node3D
var _assign_timer: float = 0.0
var _level: LevelData
## Screenshot hooks pose the crew. Play and smoke keep idle robots spaced.
var crew_gathers: bool = true
## Floor tiles that started sealed, so smoke can check a newly opened cave stays bare.
var _smoke_sealed: Array[Vector2i] = []


func _ready() -> void:
	_read_ps2_height_arg()
	_level = _load_level()
	if _level == null:
		push_error("Failed to load level")
		return
	Game.reset_for_level(_level.win_crystals, _level.name)
	_build_environment()
	_apply_ps2_scale()
	_build_world()
	_build_camera()
	_build_hud()
	_build_input()
	hud.box_select_toggled.connect(func(on: bool): input_controller.set_box_select_mode(on))
	hud.build_chosen.connect(func(kind: String): input_controller.set_build_kind(kind))
	hud.produce_chosen.connect(func(kind: String): input_controller.request_produce(kind))
	hud.rotate_pressed.connect(func(dir: int): camera_rig.rotate_step(dir))
	hud.restart_pressed.connect(_restart)
	_add_crt_grade()
	_run_launch_hooks()


const PS2_INTERNAL_HEIGHT := 720.0
var ps2_internal_height := PS2_INTERNAL_HEIGHT

func _apply_ps2_scale() -> void:
	var vp := get_viewport()
	var height := maxf(vp.get_visible_rect().size.y, 1.0)
	# Keep aspect. 720p renders the cave at full height so names stay readable
	# when the window is stretched. HUD stays at full window resolution.
	vp.scaling_3d_scale = clampf(ps2_internal_height / height, 0.35, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	if not vp.size_changed.is_connected(_apply_ps2_scale):
		vp.size_changed.connect(_apply_ps2_scale)
	_sync_grade_pixel_size()


func _add_crt_grade() -> void:
	var layer := CanvasLayer.new()
	# Grade the 3D view only. HUD stays on layer 10 at full resolution.
	layer.layer = 5
	layer.name = "CrtGrade"
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crt_grade.gdshader")
	rect.material = mat
	rect.name = "GradeRect"
	layer.add_child(rect)
	_sync_grade_pixel_size()


func _sync_grade_pixel_size() -> void:
	var layer := get_node_or_null("CrtGrade")
	if layer == null:
		return
	var rect := layer.get_node_or_null("GradeRect") as ColorRect
	if rect == null or rect.material == null:
		return
	var scale := get_viewport().scaling_3d_scale
	var pixel := 1.0 / maxf(scale, 0.001)
	(rect.material as ShaderMaterial).set_shader_parameter("pixel_size", pixel)


func _build_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Palette.VOID
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Palette.CONCRETE
	e.ambient_light_energy = 1.24
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Palette.VOID
	e.fog_light_energy = 1.0
	e.fog_density = 0.0
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 68.0
	e.fog_depth_curve = 1.2
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = false
	e.ssao_enabled = false
	env.environment = e
	add_child(env)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 1.0
	fill.light_color = Palette.BONE
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-52, 38, 0)
	add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.4
	rim.light_color = Palette.CONCRETE
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-28, -142, 0)
	add_child(rim)

	# Lights miners only, so they lift off the rock without brightening the cave.
	var key := DirectionalLight3D.new()
	key.name = "MinerKeyLight"
	key.light_energy = 0.9
	key.light_color = Palette.WHITE
	key.light_cull_mask = MinerRig.KEY_LIGHT_LAYER
	key.shadow_enabled = false
	key.rotation_degrees = Vector3(-50, 45, 0)
	add_child(key)


func _build_world() -> void:
	pickups_root = Node3D.new()
	pickups_root.name = "Pickups"
	add_child(pickups_root)

	cave = CaveWorld.new()
	cave.name = "CaveWorld"
	add_child(cave)
	cave.setup(_level, pickups_root)
	cave.tile_dug.connect(_on_world_changed)
	cave.tile_blocked.connect(_on_world_blocked)
	board = TaskBoard.new()
	board.name = "TaskBoard"
	add_child(board)
	board.setup(cave)
	board.jobs_changed.connect(_refresh_dig_markers)

	store = ToolStore.new()
	store.name = "ToolStore"
	add_child(store)
	store.setup(cave.base_center())

	var yard := BuildYard.new()
	yard.name = "BuildYard"
	add_child(yard)
	yard.setup(cave, _level.base_tiles)
	yard.unit_ready.connect(_on_unit_ready)
	cave.yard = yard
	cave.refresh_walk_blocks()

	var stand := stand_tile()
	for i in _level.miner_count:
		var miner := Miner.new()
		miner.name = "Miner%d" % (i + 1)
		add_child(miner)
		miner.setup(cave, store, board, _stand_spawn(stand, i), i)
		miners.append(miner)

	var hauler := Hauler.new()
	hauler.name = "Hauler"
	add_child(hauler)
	hauler.setup(cave, store, board, _stand_spawn(stand, _level.miner_count))
	miners.append(hauler)

	var drone := Drone.new()
	drone.name = "Drone"
	add_child(drone)
	drone.setup(cave, store, board, _stand_spawn(stand, _level.miner_count + 1))
	miners.append(drone)

	var quad := Quad.new()
	quad.name = "Quad"
	add_child(quad)
	quad.setup(cave, store, board, _stand_spawn(stand, _level.miner_count + 2))
	miners.append(quad)

	var hover := Hover.new()
	hover.name = "Hover"
	add_child(hover)
	hover.setup(cave, store, board, _stand_spawn(stand, _level.miner_count + 3))
	miners.append(hover)
	for unit in miners:
		unit.keep_clear()
	_stack_names()

	landslide = Landslide.new()
	landslide.name = "Landslide"
	add_child(landslide)
	landslide.setup(cave, _level.unstable_tiles, _level.landslide_delay_sec)


func _build_camera() -> void:
	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.setup(float(_level.width) * _level.tile_size)
	camera_rig.position = cave.base_center()


func _build_hud() -> void:
	hud = GameHUD.new()
	hud.name = "HUD"
	add_child(hud)


func _build_input() -> void:
	input_controller = InputController.new()
	input_controller.name = "InputController"
	add_child(input_controller)
	input_controller.setup(cave, camera_rig, miners, board, hud, cave.yard)


func _process(delta: float) -> void:
	if Game.mission_locked():
		return
	_assign_timer -= delta
	if _assign_timer <= 0.0:
		_assign_timer = 0.28
		_assign_idle_miners()
	_gather_idle_robots()
	_flock_robots(delta)
	_stack_names()
	_refresh_dig_markers()


func _assign_idle_miners() -> void:
	for miner in miners:
		if miner.carrying != "":
			continue
		if miner.player_locked:
			continue
		if miner.state != Miner.State.IDLE and not miner.is_gathering():
			continue
		var job := board.claim_best_job(miner)
		if not job.is_empty():
			miner.assign_job(job)


## Open floor just in front of the Tool Store. The starting crew stands nearby and keeps its distance.
func stand_tile() -> Vector2i:
	var start := cave.world_to_tile(cave.base_center())
	for step in range(1, 6):
		var tile := start + Vector2i(0, step)
		if cave.level.in_bounds(tile) and not cave.walk_blocked(tile):
			return tile
	return cave.nearest_walkable(start)


## Spread the starting crew around the stand so they do not begin overlapped.
func _stand_spawn(stand: Vector2i, index: int) -> Vector3:
	var offsets := [
		Vector3(-1.7, 0.0, 0.2),
		Vector3(1.7, 0.0, 0.2),
		Vector3(-0.4, 0.0, 1.8),
		Vector3(2.6, 0.0, -1.3),
		Vector3(-1.8, 0.0, 1.5),
		Vector3(1.8, 0.0, 1.5),
		Vector3(0.2, 0.0, -1.7),
	]
	var origin := cave.tile_to_world(stand)
	var offset: Vector3 = offsets[index % offsets.size()]
	var pos := origin + offset
	if cave.walk_blocked(cave.world_to_tile(pos)):
		return origin
	return pos


func _gather_idle_robots() -> void:
	if not crew_gathers or Game.mission_locked():
		return
	# Only a robot carrying ore or a crystal walks back to the Tool Store.
	for miner in miners:
		if miner.carrying != "" and miner.riding == null and not miner.player_locked:
			if miner.state == Miner.State.IDLE:
				miner._begin_return()


## Keep robots apart, and keep them out of the Tool Store and finished buildings.
func _flock_robots(delta: float) -> void:
	if not crew_gathers or Game.mission_locked() or miners.is_empty():
		return
	const GAP := 1.95
	const PUSH := 3.8
	# Speed follows the size of the push and tiny leftovers are ignored, so
	# opposing pushes balance out and a parked robot stands still.
	const GAIN := 4.0
	const REST := 0.18
	var pushes: Array[Vector3] = []
	pushes.resize(miners.size())
	for i in miners.size():
		pushes[i] = Vector3.ZERO
		var miner := miners[i]
		if miner.riding != null:
			continue
		for j in miners.size():
			if i == j or miners[j].riding != null:
				continue
			var offset := miner.global_position - miners[j].global_position
			offset.y = 0.0
			var dist := offset.length()
			if dist < 0.001:
				var angle := float(i + 1) * 2.2 + float(j) * 0.7
				offset = Vector3(cos(angle), 0.0, sin(angle))
				dist = 0.001
			# Parked quads and hovers stay where they were left, but they still
			# step apart when another body is inside them.
			var parked := miner.state == Miner.State.IDLE and miner.riding == null and miner.has_method("try_mount")
			if dist < GAP and (miner.can_flock() or parked):
				pushes[i] += offset / dist * (GAP - dist)
		# A builder has to stay on the site, even when that site is the Tool Store tile.
		if miner.state != Miner.State.BUILD:
			pushes[i] += cave.building_push(miner.global_position, miner.body_radius(), store) * 3.0
	for i in miners.size():
		var push: Vector3 = pushes[i]
		if push.length() < REST:
			continue
		if miners[i].riding != null:
			continue
		miners[i].nudge_apart((push * GAIN).limit_length(PUSH) * delta)
		miners[i].keep_clear()


func _stack_names() -> void:
	for i in miners.size():
		var lift := 0
		for j in i:
			if _flat_gap(miners[i].global_position, miners[j].global_position) < 0.45:
				lift += 1
		miners[i].set_name_lift(lift)


func _refresh_dig_markers() -> void:
	var tiles: Array[Vector2i] = []
	for job in board.jobs:
		if job["kind"] == "dig" and not tiles.has(job["tile"]):
			tiles.append(job["tile"])
	for miner in miners:
		var tile := miner.dig_target()
		if tile.x >= 0 and not tiles.has(tile):
			tiles.append(tile)
	cave.set_queued_digs(tiles)


func _on_world_changed(_tile: Vector2i, _previous: String) -> void:
	for miner in miners:
		miner.notify_world_changed()
	_refresh_dig_markers()


func _on_world_blocked(_tile: Vector2i) -> void:
	for miner in miners:
		if miner.riding != null:
			continue
		if cave.is_blocked(miner.current_tile()) or (not miner.can_fly() and cave.is_water(miner.current_tile())):
			var safe := cave.nearest_flyable(miner.current_tile()) if miner.can_fly() else cave.nearest_walkable(miner.current_tile())
			if safe.x >= 0:
				var stand := cave.tile_to_world(safe)
				stand.y = miner.global_position.y
				miner.global_position = stand
		miner.notify_world_changed()


func _on_unit_ready(tile: Vector2i, kind: String) -> void:
	var exit := cave.yard.exit_tile(tile)
	var pos := cave.tile_to_world(exit)
	if kind == BuildYard.HAULER:
		_spawn_hauler(pos)
		Game.show_toast("Hauler ready")
	elif kind == BuildYard.DRONE:
		_spawn_drone(pos)
		Game.show_toast("Drone ready")
	elif kind == BuildYard.QUAD:
		_spawn_quad(pos)
		Game.show_toast("Quad ready")
	elif kind == BuildYard.HOVER:
		_spawn_hover(pos)
		Game.show_toast("Hover ready")
	else:
		_spawn_miner(pos)
		Game.show_toast("Miner ready")


func _spawn_miner(world_pos: Vector3) -> Miner:
	var index := 0
	for miner in miners:
		if not (miner is Hauler) and not (miner is Quad) and not (miner is Hover):
			index += 1
	var unit := Miner.new()
	unit.name = "Miner%d" % (index + 1)
	add_child(unit)
	unit.setup(cave, store, board, world_pos, index)
	miners.append(unit)
	input_controller.miners = miners
	return unit


func _spawn_hauler(world_pos: Vector3) -> Hauler:
	var count := 0
	for miner in miners:
		if miner is Hauler and not (miner is Drone):
			count += 1
	var unit := Hauler.new()
	unit.name = "Hauler%d" % (count + 1)
	add_child(unit)
	unit.setup(cave, store, board, world_pos)
	if count > 0:
		unit.unit_name = "Hauler %d" % (count + 1)
		var label := unit.get_node_or_null("Name") as Label3D
		if label:
			label.text = unit.display_name()
	miners.append(unit)
	input_controller.miners = miners
	return unit


func _spawn_drone(world_pos: Vector3) -> Drone:
	var count := 0
	for miner in miners:
		if miner is Drone:
			count += 1
	var unit := Drone.new()
	unit.name = "Drone%d" % (count + 1)
	add_child(unit)
	unit.setup(cave, store, board, world_pos)
	if count > 0:
		unit.unit_name = "Drone %d" % (count + 1)
		var label := unit.get_node_or_null("Name") as Label3D
		if label:
			label.text = unit.display_name()
	miners.append(unit)
	input_controller.miners = miners
	return unit


func _spawn_quad(world_pos: Vector3) -> Quad:
	var count := 0
	for miner in miners:
		if miner is Quad:
			count += 1
	var unit := Quad.new()
	unit.name = "Quad%d" % (count + 1)
	add_child(unit)
	unit.setup(cave, store, board, world_pos)
	if count > 0:
		unit.unit_name = "Quad %d" % (count + 1)
		var label := unit.get_node_or_null("Name") as Label3D
		if label:
			label.text = unit.display_name()
	miners.append(unit)
	input_controller.miners = miners
	return unit


func _spawn_hover(world_pos: Vector3) -> Hover:
	var count := 0
	for miner in miners:
		if miner is Hover:
			count += 1
	var unit := Hover.new()
	unit.name = "Hover%d" % (count + 1)
	add_child(unit)
	unit.setup(cave, store, board, world_pos)
	if count > 0:
		unit.unit_name = "Hover %d" % (count + 1)
		var label := unit.get_node_or_null("Name") as Label3D
		if label:
			label.text = unit.display_name()
	miners.append(unit)
	input_controller.miners = miners
	return unit


func _quad() -> Quad:
	for miner in miners:
		if miner is Quad:
			return miner
	return null


func _load_level() -> LevelData:
	var args := OS.get_cmdline_user_args()
	# Smoke and the hand-built shots keep the authored cave. Play generates one.
	if args.has("--smoke") or args.has("--hand"):
		return LevelData.load_json(LEVEL_PATH)
	var seed := _resolve_seed(args)
	Game.cave_seed = seed
	print("CAVE_SEED ", seed)
	return CaveGenerator.generate(seed)


func _resolve_seed(args: PackedStringArray) -> int:
	var idx := args.find("--seed")
	if idx >= 0 and idx + 1 < args.size() and str(args[idx + 1]).is_valid_int():
		return int(args[idx + 1])
	if Game.cave_seed != 0:
		return Game.cave_seed
	randomize()
	return randi()


func _restart() -> void:
	get_tree().reload_current_scene()


func _run_launch_hooks() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not args.has("--smoke") and not args.has("--standshot") and not args.has("--standdemo") and not args.has("--droneshot") and not args.has("--quadshot") and not args.has("--hovershot") and not args.has("--watershot") and not args.has("--waterdemo") and not args.has("--cluttershot") and not args.has("--genshot") and not args.has("--gendump"):
		crew_gathers = false
	if args.has("--smoke"):
		await _run_smoke()
	elif args.has("--gendump"):
		print(CaveGenerator.dump(_level))
		get_tree().quit()
	elif args.has("--genshot"):
		await _shot_generated(_shot_path(args, "--genshot", "/tmp/rocks_generated"))
	elif args.has("--demo"):
		await _run_demo()
	elif args.has("--vista"):
		camera_rig.distance = 30.0
		camera_rig.pitch = deg_to_rad(-46.0)
		camera_rig.yaw = deg_to_rad(42.0)
		camera_rig.position = cave.tile_to_world(Vector2i(_level.width / 2, _level.height / 2))
		await _capture_screenshot(_shot_path(args, "--vista", "/tmp/rocks_vista.png"))
	elif args.has("--closeup"):
		camera_rig.distance = 11.0
		camera_rig.pitch = deg_to_rad(-34.0)
		camera_rig.yaw = deg_to_rad(22.0)
		camera_rig.position = cave.tile_to_world(Vector2i(4, 3))
		await _capture_screenshot(_shot_path(args, "--closeup", "/tmp/rocks_closeup.png"))
	elif args.has("--base"):
		camera_rig.distance = 10.2
		camera_rig.pitch = deg_to_rad(-42.0)
		camera_rig.yaw = deg_to_rad(48.0)
		camera_rig.position = cave.base_center()
		await _capture_screenshot(_shot_path(args, "--base", "/tmp/rocks_base.png"))
	elif args.has("--tunnel"):
		await _shot_tunnel(_shot_path(args, "--tunnel", "/tmp/rocks_tunnel.png"))
	elif args.has("--digshot"):
		await _shot_dig(_shot_path(args, "--digshot", "/tmp/rocks_dig.png"))
	elif args.has("--buildshot"):
		await _shot_build(_shot_path(args, "--buildshot", "/tmp/rocks_build.png"))
	elif args.has("--markshot"):
		await _shot_mark(_shot_path(args, "--markshot", "/tmp/rocks_mark.png"), false)
	elif args.has("--markfar"):
		await _shot_mark(_shot_path(args, "--markfar", "/tmp/rocks_markfar.png"), true)
	elif args.has("--wearshot"):
		await _shot_wear(_shot_path(args, "--wearshot", "/tmp/rocks_wear.png"), 0.38)
	elif args.has("--wearlate"):
		await _shot_wear(_shot_path(args, "--wearlate", "/tmp/rocks_wearlate.png"), 0.12)
	elif args.has("--carryshot"):
		await _shot_carry(_shot_path(args, "--carryshot", "/tmp/rocks_carry.png"))
	elif args.has("--haulshot"):
		await _shot_haul(_shot_path(args, "--haulshot", "/tmp/rocks_haul.png"))
	elif args.has("--droneshot"):
		await _shot_drone(_shot_path(args, "--droneshot", "/tmp/rocks_drone.png"))
	elif args.has("--quadshot"):
		await _shot_quad(_shot_path(args, "--quadshot", "/tmp/rocks_quad.png"))
	elif args.has("--hovershot"):
		await _shot_hover(_shot_path(args, "--hovershot", "/tmp/rocks_hover.png"))
	elif args.has("--watershot"):
		await _shot_water(_shot_path(args, "--watershot", "/tmp/rocks_water.png"))
	elif args.has("--waterdemo"):
		await _run_water_demo(_shot_path(args, "--waterdemo", "/tmp/rocks_water_demo"))
	elif args.has("--cluttershot"):
		await _shot_clutter(_shot_path(args, "--cluttershot", "/tmp/rocks_clutter"))
	elif args.has("--crystalshot"):
		await _shot_crystal(_shot_path(args, "--crystalshot", "/tmp/rocks_crystal.png"))
	elif args.has("--worksshot"):
		await _shot_works(_shot_path(args, "--worksshot", "/tmp/rocks_works.png"))
	elif args.has("--lookat"):
		# --lookat x,y,distance,pitch,yaw path
		var idx := args.find("--lookat")
		var v := str(args[idx + 1]).split_floats(",")
		camera_rig.position = Vector3(v[0], 0, v[1]) * _level.tile_size
		camera_rig.distance = v[2]
		camera_rig.pitch = deg_to_rad(v[3])
		camera_rig.yaw = deg_to_rad(v[4])
		hud.visible = false
		await get_tree().create_timer(2.0).timeout
		await _capture_screenshot(str(args[idx + 2]))
	elif args.has("--workshot"):
		await _shot_work(_shot_path(args, "--workshot", "/tmp/rocks_work.png"))
	elif args.has("--helmshot"):
		await _shot_helmet(_shot_path(args, "--helmshot", "/tmp/rocks_helmet.png"))
	elif args.has("--standshot"):
		camera_rig.distance = 9.4
		camera_rig.pitch = deg_to_rad(-40.0)
		camera_rig.yaw = deg_to_rad(38.0)
		camera_rig.position = cave.tile_to_world(stand_tile())
		await get_tree().create_timer(2.4).timeout
		await _capture_screenshot(_shot_path(args, "--standshot", "/tmp/rocks_stand.png"), 0.2)
	elif args.has("--standdemo"):
		camera_rig.distance = 9.4
		camera_rig.pitch = deg_to_rad(-40.0)
		camera_rig.yaw = deg_to_rad(38.0)
		camera_rig.position = cave.tile_to_world(stand_tile())
		await get_tree().create_timer(1.2).timeout
		miners[0].global_position = cave.tile_to_world(stand_tile()) + Vector3(4.6, 0.0, 0.4)
		await get_tree().create_timer(5.5).timeout
		get_tree().quit()
	elif args.has("--screenshot"):
		var path := "/tmp/rocks_slice.png"
		var idx := args.find("--screenshot")
		if idx >= 0 and idx + 1 < args.size() and not str(args[idx + 1]).begins_with("--"):
			path = str(args[idx + 1])
		if args.has("--jobs"):
			hud.open_jobs()
		await _capture_screenshot(path)


func _shot_path(args: PackedStringArray, flag: String, fallback: String) -> String:
	var idx := args.find(flag)
	if idx >= 0 and idx + 1 < args.size() and not str(args[idx + 1]).begins_with("--"):
		return str(args[idx + 1])
	return fallback


func _read_ps2_height_arg() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--ps2-height")
	if idx >= 0 and idx + 1 < args.size():
		ps2_internal_height = clampf(float(args[idx + 1]), 120.0, 1080.0)


func _shot_tunnel(path: String) -> void:
	_dim_for_tunnel_shot()
	var corridor := Vector2i(11, 11)
	camera_rig.position = cave.tile_to_world(corridor) + Vector3(-1.6, 0, 0.2)
	camera_rig.distance = 6.6
	camera_rig.pitch = deg_to_rad(-32.0)
	camera_rig.yaw = deg_to_rad(38.0)
	var spots := [Vector2i(11, 12), Vector2i(12, 11), Vector2i(10, 11)]
	for i in miners.size():
		miners[i].global_position = cave.tile_to_world(spots[i % spots.size()])
		miners[i].player_locked = true
		miners[i].order_move(Vector2i(11, 8) if i != 2 else Vector2i(12, 13))
	await get_tree().create_timer(0.55).timeout
	await _capture_screenshot(path, 0.2)


func _dim_for_tunnel_shot() -> void:
	for child in get_children():
		if child is WorldEnvironment:
			var env: Environment = (child as WorldEnvironment).environment
			env.ambient_light_energy = 0.40
			env.background_color = Palette.VOID
		elif child is DirectionalLight3D:
			(child as DirectionalLight3D).light_energy *= 0.34
	if store:
		for child in store.get_children():
			if child is OmniLight3D:
				(child as OmniLight3D).light_energy *= 0.15


func _shot_build(path: String) -> void:
	var start := cave.world_to_tile(cave.base_center())
	var path_tiles: Array[Vector2i] = []
	for step in range(1, 5):
		var tile := start + Vector2i(0, -step)
		if cave.yard.place(BuildYard.PATH, tile):
			path_tiles.append(tile)
	var lamp := start + Vector2i(2, -2)
	if not cave.yard.place(BuildYard.LIGHT, lamp):
		lamp = start + Vector2i(-2, -1)
		cave.yard.place(BuildYard.LIGHT, lamp)
	# One unfinished site, so the shot shows construction as well as finished work.
	Game.add_ore(BuildYard.LIGHT_COST)
	var site := Vector2i(-1, -1)
	for radius in range(1, 5):
		for y in range(start.y - radius, start.y + radius + 1):
			for x in range(start.x - radius, start.x + radius + 1):
				var tile := Vector2i(x, y)
				if cave.yard.commit_reason(BuildYard.LIGHT, tile) == "":
					site = tile
					break
			if site.x >= 0:
				break
		if site.x >= 0:
			break
	if site.x >= 0 and cave.yard.queue_site(BuildYard.LIGHT, site):
		cave.yard.add_progress(site, BuildYard.LIGHT_TIME * 0.4)
		miners[1].global_position = cave.tile_to_world(site) + Vector3(0.85, 0, 0.35)
		miners[1].order_build(site)
	if not path_tiles.is_empty():
		miners[0].global_position = cave.tile_to_world(path_tiles[0])
		miners[0].order_move(path_tiles[path_tiles.size() - 1])
	var focus := path_tiles[path_tiles.size() - 1] if not path_tiles.is_empty() else start
	camera_rig.position = cave.tile_to_world(focus)
	camera_rig.distance = 6.8
	camera_rig.pitch = deg_to_rad(-52.0)
	camera_rig.yaw = deg_to_rad(40.0)
	await get_tree().create_timer(0.45).timeout
	await _capture_screenshot(path, 0.05)


func _shot_mark(path: String, far: bool) -> void:
	var start := cave.world_to_tile(cave.base_center())
	var marked := 0
	for radius in range(1, 8):
		for y in range(start.y - radius, start.y + radius + 1):
			for x in range(start.x - radius, start.x + radius + 1):
				var tile := Vector2i(x, y)
				if cave.is_diggable(tile) and cave.is_reachable_stand(start, tile):
					board.enqueue_dig(tile)
					marked += 1
					if marked >= 4:
						break
			if marked >= 4:
				break
		if marked >= 4:
			break
	if far:
		camera_rig.position = cave.base_center()
		camera_rig.distance = 16.0
		camera_rig.pitch = deg_to_rad(-48.0)
		camera_rig.yaw = deg_to_rad(42.0)
	else:
		camera_rig.position = cave.tile_to_world(Vector2i(11, 18))
		camera_rig.distance = 8.4
		camera_rig.pitch = deg_to_rad(-32.0)
		camera_rig.yaw = deg_to_rad(18.0)
	hud.visible = false
	await _capture_screenshot(path, 0.35)


func _shot_wear(path: String, remain: float) -> void:
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x >= 0:
		var stand := cave.adjacent_open(wall, start)
		if stand.x >= 0:
			miners[0].global_position = cave.tile_to_world(stand)
		miners[0].order_dig(wall)
		miners[0].set_selected(true)
		camera_rig.position = cave.tile_to_world(wall) + Vector3(-1.4, 0, 1.2)
		camera_rig.yaw = deg_to_rad(40.0)
	camera_rig.distance = 6.4
	camera_rig.pitch = deg_to_rad(-28.0)
	for i in miners.size():
		if i > 0:
			miners[i].player_locked = true
			miners[i].global_position = cave.base_center() + Vector3(3.5, 0, 3.5)
	var total := cave.dig_time(wall) if wall.x >= 0 else 1.0
	for i in 360:
		await get_tree().process_frame
		if miners[0].state == Miner.State.DIG and miners[0]._dig_left > 0.0 and miners[0]._dig_left < total * remain:
			break
	# Step the miner aside so the darkened face is visible.
	miners[0].global_position += Vector3(1.6, 0, 1.1)
	hud.visible = false
	await _capture_screenshot(path, 0.05)


func _shot_dig(path: String) -> void:
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x >= 0:
		var stand := cave.adjacent_open(wall, start)
		if stand.x >= 0:
			miners[0].global_position = cave.tile_to_world(stand)
		miners[0].order_dig(wall)
		miners[0].set_selected(true)
		camera_rig.position = miners[0].global_position + Vector3(-0.8, 0, 0.4)
		var face := cave.tile_to_world(wall) - miners[0].global_position
		camera_rig.yaw = atan2(face.x, face.z) + deg_to_rad(95.0)
	camera_rig.distance = 4.8
	camera_rig.pitch = deg_to_rad(-22.0)
	for i in miners.size():
		if i > 0:
			miners[i].player_locked = true
			miners[i].global_position = cave.base_center() + Vector3(3.5, 0, 3.5)
	for i in 240:
		await get_tree().process_frame
		if miners[0].state == Miner.State.DIG and miners[0]._dig_left > 0.45:
			break
	await _capture_screenshot(path, 0.15)


func _hauler() -> Hauler:
	for miner in miners:
		if miner is Hauler and not (miner is Drone):
			return miner
	return null


func _drone() -> Drone:
	for miner in miners:
		if miner is Drone:
			return miner
	return null


func _hover() -> Hover:
	for miner in miners:
		if miner is Hover:
			return miner
	return null


func _shot_drone(path: String) -> void:
	var drone := _drone()
	var hold := cave.world_to_tile(cave.base_center() + Vector3(2.2, 0, -1.4))
	if cave.is_blocked(hold):
		hold = cave.nearest_open(hold)
	for miner in miners:
		miner.player_locked = true
		if miner != drone:
			miner.visible = false
			miner.global_position = cave.base_center() + Vector3(-4.2, 0, 4.4)
	if drone:
		drone.global_position = cave.tile_to_world(hold)
		drone.carrying = "crystal"
		drone._show_carry()
		drone.state = Miner.State.MOVE
		drone.set_selected(true)
		drone.look_at(drone.global_position + Vector3(0.2, 0, -1), Vector3.UP)
		camera_rig.position = Vector3(drone.global_position.x, 0.7, drone.global_position.z)
	camera_rig.distance = 3.4
	camera_rig.pitch = deg_to_rad(-26.0)
	camera_rig.yaw = deg_to_rad(148.0)
	hud.visible = false
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


func _shot_quad(path: String) -> void:
	var quad := _quad()
	var hold := cave.world_to_tile(cave.base_center() + Vector3(2.2, 0, -1.4))
	if cave.is_blocked(hold):
		hold = cave.nearest_open(hold)
	for miner in miners:
		miner.player_locked = true
		if miner != quad and miner != miners[0]:
			miner.visible = false
			miner.global_position = cave.base_center() + Vector3(-4.2, 0, 4.4)
	if quad:
		quad.global_position = cave.tile_to_world(hold)
		quad.carrying = "crystal"
		quad._show_carry()
		quad.set_selected(true)
		quad.look_at(quad.global_position + Vector3(0.2, 0, -1), Vector3.UP)
		if miners[0] is Hauler:
			pass
		else:
			quad.try_mount(miners[0])
			quad.seat_driver()
		camera_rig.position = Vector3(quad.global_position.x, 0.45, quad.global_position.z)
	camera_rig.distance = 3.9
	camera_rig.pitch = deg_to_rad(-22.0)
	camera_rig.yaw = deg_to_rad(148.0)
	hud.visible = false
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


func _smoke_quad() -> bool:
	var quad := _quad()
	if quad == null:
		_smoke_fail("quad missing")
		return false
	var driver: Miner = null
	for miner in miners:
		if not (miner is Hauler) and not (miner is Quad) and not (miner is Hover):
			driver = miner
			break
	if driver == null:
		_smoke_fail("no miner can drive the quad")
		return false
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	quad.order_dig(wall)
	if quad.state == Miner.State.DIG or quad.dig_target().x >= 0:
		_smoke_fail("quad accepted a dig order")
		return false
	var park := quad.global_position
	quad.order_move(cave.nearest_open(start + Vector2i(2, 0)))
	if quad.global_position.distance_to(park) > 0.05 or not quad._path.is_empty():
		_smoke_fail("an empty quad drove without a miner")
		return false
	quad.order_gather(cave.nearest_open(start + Vector2i(-2, 0)))
	if quad.global_position.distance_to(park) > 0.05 or not quad._path.is_empty():
		_smoke_fail("an empty quad gathered without a miner")
		return false
	if quad.can_flock():
		_smoke_fail("an empty quad drifted with the idle flock")
		return false
	for miner in miners:
		miner.player_locked = true
	driver.player_locked = false
	quad.player_locked = true
	# Stand at the idle spacing. The miner still has to be able to climb on.
	driver.global_position = quad.global_position + Vector3(1.9, 0, 0.2)
	driver.order_mount(quad)
	var mounted := false
	for i in 480:
		await get_tree().process_frame
		if quad.driver == driver and driver.riding == quad:
			mounted = true
			break
	if not mounted:
		_smoke_fail("miner did not mount the quad")
		return false
	quad.player_locked = false
	var goal := cave.nearest_walkable(start + Vector2i(-2, -1))
	if goal.x < 0:
		_smoke_fail("no floor for the quad drive check")
		return false
	var before := quad.global_position
	quad.order_move(goal)
	var drove := false
	for i in 600:
		await get_tree().process_frame
		quad.seat_driver()
		var goal_pos := cave.tile_to_world(goal)
		var clear := cave.building_push(quad.global_position, quad.body_radius(), store).length() <= 0.15
		if clear and quad.global_position.distance_to(before) > 0.8 and _flat_gap(quad.global_position, goal_pos) < 4.0:
			drove = true
			break
	if not drove:
		_smoke_fail("mounted quad did not drive to the ordered tile")
		return false
	var drop := cave.nearest_walkable(goal + Vector2i(1, 0))
	if drop.x < 0:
		drop = goal
	if cave.holds_building(drop):
		drop = cave.nearest_walkable(drop + Vector2i(1, 0))
	cave._spawn_pickup(drop, "crystal")
	var pickup := cave.pickup_at(drop)
	if pickup == null:
		_smoke_fail("quad pickup did not spawn")
		return false
	var crystals_before := Game.crystals
	# A mounted quad should collect without a direct order.
	var hauled := false
	for i in 700:
		await get_tree().process_frame
		if Game.crystals > crystals_before:
			hauled = true
			break
	if not hauled:
		_smoke_fail("mounted quad did not collect and deliver a crystal on its own")
		return false
	var rider := quad.dismount()
	if rider != driver or quad.driver != null or driver.riding != null:
		_smoke_fail("miner did not dismount the quad")
		return false
	for miner in miners:
		miner.player_locked = false
	print("SMOKE_QUAD crystals=", Game.crystals)
	return true


func _smoke_hover() -> bool:
	var hover := _hover()
	if hover == null:
		_smoke_fail("hover missing")
		return false
	if hover.global_position.y < 0.7:
		_smoke_fail("the hover is not flying")
		return false
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	hover.order_dig(wall)
	if hover.state == Miner.State.DIG or hover.dig_target().x >= 0:
		_smoke_fail("hover accepted a dig order")
		return false
	var park := hover.global_position
	hover.order_move(cave.nearest_flyable(start + Vector2i(2, 0)))
	if hover.global_position.distance_to(park) > 0.05 or not hover._path.is_empty():
		_smoke_fail("an empty hover flew without a miner")
		return false
	if hover.can_flock():
		_smoke_fail("an empty hover drifted with the idle flock")
		return false
	var driver: Miner = null
	for miner in miners:
		if not (miner is Hauler) and not (miner is Quad) and not (miner is Hover) and miner.riding == null:
			driver = miner
			break
	if driver == null:
		_smoke_fail("no miner can drive the hover")
		return false
	for miner in miners:
		miner.player_locked = true
	driver.player_locked = false
	hover.player_locked = true
	driver.global_position = Vector3(hover.global_position.x + 1.9, 0.0, hover.global_position.z + 0.2)
	driver.order_mount(hover)
	var mounted := false
	for i in 480:
		await get_tree().process_frame
		if hover.driver == driver and driver.riding == hover:
			mounted = true
			break
	if not mounted:
		_smoke_fail("miner did not mount the hover")
		return false
	var water := _first_water()
	if water.x < 0:
		_smoke_fail("no water for the hover crossing")
		return false
	hover.player_locked = false
	hover.order_move(water)
	var crossed := false
	for i in 700:
		await get_tree().process_frame
		hover.seat_driver()
		if cave.is_water(hover.current_tile()) and hover.global_position.y > 0.7:
			crossed = true
			break
	if not crossed:
		_smoke_fail("mounted hover did not cross water")
		return false
	var rider := hover.dismount()
	if rider != driver or hover.driver != null or driver.riding != null:
		_smoke_fail("miner did not dismount the hover")
		return false
	if cave.is_water(driver.current_tile()) or cave.is_blocked(driver.current_tile()):
		_smoke_fail("the hover dropped its miner onto water")
		return false
	for miner in miners:
		miner.player_locked = false
	print("SMOKE_HOVER water=", water)
	return true


func _smoke_clutter() -> bool:
	if cave.clutter.has_kind("terminal") or cave.clutter.has_kind("pickaxe") or cave.clutter.has_kind("shovel"):
		_smoke_fail("cave floor still has a computer or an old hand tool")
		return false
	if cave.clutter.has_kind("rails") or cave.clutter.has_kind("cart"):
		_smoke_fail("cave floor still has rails or an ore cart")
		return false
	if cave.clutter.has_leftovers_in_unexplored():
		_smoke_fail("an unexplored cave still has leftover props")
		return false
	if cave.clutter.has_work_light_in_unexplored():
		_smoke_fail("an unexplored cave still has a work light")
		return false
	_smoke_sealed.clear()
	for y in cave.level.height:
		for x in cave.level.width:
			var tile := Vector2i(x, y)
			if not cave.is_blocked(tile) and not cave.is_explored(tile):
				_smoke_sealed.append(tile)
	if _smoke_sealed.is_empty():
		_smoke_fail("the cave has no sealed floor to check")
		return false
	print("SMOKE_CLUTTER items=", cave.clutter.item_count(), " sealed=", _smoke_sealed.size())
	return true


func _smoke_water() -> bool:
	var water := _first_water()
	if water.x < 0:
		_smoke_fail("the cave has no water")
		return false
	if cave.is_blocked(water):
		_smoke_fail("water was treated as a wall")
		return false
	if not cave.walk_blocked(water) or cave.fly_blocked(water):
		_smoke_fail("water must block walkers and stay open to flyers")
		return false
	var start := cave.world_to_tile(cave.base_center())
	var ground_path := cave.find_path(start, water)
	if not ground_path.is_empty():
		_smoke_fail("a ground path crossed water")
		return false
	var air_path := cave.find_path(start, water, false, true)
	if air_path.is_empty():
		_smoke_fail("a flying path could not cross water")
		return false
	var left := cave.nearest_walkable(water + Vector2i(-3, 0))
	var right := cave.nearest_walkable(water + Vector2i(3, 0))
	var dry := cave.find_path(left, right)
	if dry.is_empty():
		_smoke_fail("water cut the dry route miners need")
		return false
	for tile in dry:
		if cave.is_water(tile):
			_smoke_fail("a dry route walked through water")
			return false
	var miner := miners[0]
	var hauler := _hauler()
	var drone := _drone()
	for unit in miners:
		unit.player_locked = true
	miner.player_locked = false
	miner.order_move(water)
	if not await _smoke_until(func(): return miner.state == Miner.State.IDLE, 5.0):
		_smoke_fail("a miner ordered onto water never stopped")
		return false
	if cave.is_water(miner.current_tile()):
		_smoke_fail("a miner crossed water")
		return false
	if hauler:
		hauler.player_locked = false
		hauler.order_move(water)
		if not await _smoke_until(func(): return hauler.state == Miner.State.IDLE, 5.0):
			_smoke_fail("a hauler ordered onto water never stopped")
			return false
		if cave.is_water(hauler.current_tile()):
			_smoke_fail("a hauler crossed water")
			return false
	var quad := _quad()
	if quad == null:
		_smoke_fail("quad missing for the water check")
		return false
	var rider: Miner = null
	for unit in miners:
		if not (unit is Hauler) and not (unit is Quad) and not (unit is Hover) and unit.riding == null:
			rider = unit
			break
	if rider == null:
		_smoke_fail("no miner can drive the quad for the water check")
		return false
	for unit in miners:
		unit.player_locked = true
	rider.player_locked = false
	quad.player_locked = true
	rider.global_position = quad.global_position + Vector3(1.9, 0.0, 0.2)
	rider.order_mount(quad)
	var mounted := false
	for i in 480:
		await get_tree().process_frame
		if quad.driver == rider and rider.riding == quad:
			mounted = true
			break
	if not mounted:
		_smoke_fail("miner did not mount the quad for the water check")
		return false
	quad.player_locked = false
	quad.order_move(water)
	if not await _smoke_until(func(): return quad.state == Miner.State.IDLE, 12.0):
		_smoke_fail("a mounted quad ordered onto water never stopped")
		return false
	if cave.is_water(quad.current_tile()):
		_smoke_fail("a mounted quad crossed water")
		return false
	quad.dismount()
	if drone == null:
		_smoke_fail("drone missing for the water check")
		return false
	drone.player_locked = false
	drone.order_move(water)
	var flew := false
	for i in 700:
		await get_tree().process_frame
		if cave.is_water(drone.current_tile()) and drone.global_position.y > 0.9:
			flew = true
			break
	if not flew:
		_smoke_fail("the drone did not cross water")
		return false
	for unit in miners:
		unit.player_locked = false
	print("SMOKE_WATER tile=", water)
	return true


func _first_water() -> Vector2i:
	var start := cave.world_to_tile(cave.base_center())
	var best := Vector2i(-1, -1)
	var best_d := 1_000_000
	for y in cave.level.height:
		for x in cave.level.width:
			var tile := Vector2i(x, y)
			if not cave.is_water(tile):
				continue
			if cave.find_path(start, tile, false, true).is_empty():
				continue
			var d := absi(tile.x - start.x) + absi(tile.y - start.y)
			if d < best_d:
				best_d = d
				best = tile
	return best


func _shot_hover(path: String) -> void:
	var hover := _hover()
	var hold := cave.world_to_tile(cave.base_center() + Vector3(2.2, 0, -1.4))
	if cave.is_blocked(hold) or cave.is_water(hold):
		hold = cave.nearest_walkable(hold)
	for miner in miners:
		miner.player_locked = true
		if miner != hover and miner != miners[0]:
			miner.global_position = cave.base_center() + Vector3(-3.2, 0, 3.4)
	if hover:
		hover.global_position = cave.tile_to_world(hold)
		hover.carrying = "crystal"
		hover._show_carry()
		hover.set_selected(true)
		hover.look_at(hover.global_position + Vector3(0.2, 0, -1), Vector3.UP)
		if miners[0] is Miner and not (miners[0] is Hauler):
			hover.try_mount(miners[0])
			hover.seat_driver()
		camera_rig.position = Vector3(hover.global_position.x, 0.55, hover.global_position.z)
	camera_rig.distance = 4.2
	camera_rig.pitch = deg_to_rad(-22.0)
	camera_rig.yaw = deg_to_rad(148.0)
	hud.visible = false
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


func _save_frame(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SCREENSHOT_SAVED ", path)


func _water_demo_frame() -> void:
	var water := _first_water()
	if water.x >= 0:
		camera_rig.position = cave.tile_to_world(water)
	camera_rig.distance = 11.5
	camera_rig.pitch = deg_to_rad(-42.0)
	camera_rig.yaw = deg_to_rad(28.0)


func _lock_crew_except(keep: Array) -> void:
	for unit in miners:
		unit.player_locked = not keep.has(unit)
		unit.holding_position = not keep.has(unit)


func _wait_idle(unit: Miner, seconds: float) -> void:
	var left := seconds
	while left > 0.0 and unit.state != Miner.State.IDLE:
		await get_tree().process_frame
		left -= get_process_delta_time()
	await get_tree().create_timer(0.35).timeout


func _run_water_demo(prefix: String) -> void:
	var water := _first_water()
	if water.x < 0:
		push_error("WATERDEMO no water")
		get_tree().quit(1)
		return
	crew_gathers = false
	_water_demo_frame()
	await get_tree().create_timer(0.4).timeout
	await _save_frame(prefix + "_start.png")

	var miner := miners[0]
	_lock_crew_except([miner])
	miner.set_selected(true)
	miner.order_move(water)
	await _wait_idle(miner, 6.0)
	print("WATERDEMO miner tile=", miner.current_tile(), " water=", cave.is_water(miner.current_tile()))
	_water_demo_frame()
	Game.show_toast("Only flying units can cross water")
	await get_tree().create_timer(0.15).timeout
	await _save_frame(prefix + "_miner_refused.png")
	miner.set_selected(false)
	miner.global_position = cave.base_center() + Vector3(-2.4, 0.0, 2.2)

	var hauler := _hauler()
	if hauler:
		_lock_crew_except([hauler])
		hauler.set_selected(true)
		hauler.order_move(water)
		await _wait_idle(hauler, 6.0)
		print("WATERDEMO hauler tile=", hauler.current_tile(), " water=", cave.is_water(hauler.current_tile()))
		_water_demo_frame()
		Game.show_toast("Only flying units can cross water")
		await get_tree().create_timer(0.15).timeout
		await _save_frame(prefix + "_hauler_refused.png")
		hauler.set_selected(false)
		hauler.global_position = cave.base_center() + Vector3(2.6, 0.0, 2.4)

	var quad := _quad()
	var rider: Miner = null
	for unit in miners:
		if not (unit is Hauler) and not (unit is Quad) and not (unit is Hover) and unit.riding == null and unit != miner:
			rider = unit
			break
	if quad and rider:
		_lock_crew_except([rider, quad])
		rider.global_position = quad.global_position + Vector3(1.6, 0.0, 0.2)
		rider.order_mount(quad)
		var mounted := false
		for i in 360:
			await get_tree().process_frame
			if quad.driver == rider:
				mounted = true
				break
		print("WATERDEMO quad mounted=", mounted)
		quad.set_selected(true)
		quad.order_move(water)
		Game.show_toast("Only flying units can cross water")
		await _wait_idle(quad, 8.0)
		print("WATERDEMO quad tile=", quad.current_tile(), " water=", cave.is_water(quad.current_tile()))
		_water_demo_frame()
		Game.show_toast("Only flying units can cross water")
		await get_tree().create_timer(0.15).timeout
		await _save_frame(prefix + "_quad_refused.png")
		quad.set_selected(false)
		quad.dismount()
		quad.global_position = cave.base_center() + Vector3(3.4, 0.0, -1.8)

	var drone := _drone()
	if drone:
		_lock_crew_except([drone])
		drone.set_selected(true)
		drone.order_move(water)
		var flew := false
		for i in 700:
			await get_tree().process_frame
			if cave.is_water(drone.current_tile()):
				flew = true
				break
		await get_tree().create_timer(0.4).timeout
		print("WATERDEMO drone tile=", drone.current_tile(), " water=", cave.is_water(drone.current_tile()), " flew=", flew)
		_water_demo_frame()
		await _save_frame(prefix + "_drone_over_water.png")
		drone.set_selected(false)

	var hover := _hover()
	var driver: Miner = null
	for unit in miners:
		if not (unit is Hauler) and not (unit is Quad) and not (unit is Hover) and unit.riding == null:
			driver = unit
			break
	if hover and driver:
		_lock_crew_except([driver, hover])
		driver.global_position = hover.global_position + Vector3(1.6, 0.0, 0.2)
		driver.order_mount(hover)
		var hover_mounted := false
		for i in 360:
			await get_tree().process_frame
			if hover.driver == driver:
				hover_mounted = true
				break
		print("WATERDEMO hover mounted=", hover_mounted)
		hover.set_selected(true)
		hover.order_move(water)
		var crossed := false
		for i in 700:
			await get_tree().process_frame
			hover.seat_driver()
			if cave.is_water(hover.current_tile()):
				crossed = true
				break
		await get_tree().create_timer(0.4).timeout
		print("WATERDEMO hover tile=", hover.current_tile(), " water=", cave.is_water(hover.current_tile()), " crossed=", crossed)
		_water_demo_frame()
		await _save_frame(prefix + "_hover_over_water.png")

	var walker: Miner = null
	for unit in miners:
		if unit.riding == null and not (unit is Hauler) and not (unit is Quad) and not (unit is Hover) and not (unit is Drone):
			walker = unit
			break
	if walker == null:
		push_error("WATERDEMO no free miner to walk around")
		get_tree().quit(1)
		return
	if hover:
		hover.set_selected(false)
		if hover.driver:
			hover.dismount()
		hover.global_position = cave.tile_to_world(water) + Vector3(0.0, hover.HOVER_Y, 0.0)
	if drone:
		drone.set_selected(false)
	# The south pool sits against a wall, so the dry route goes around its west and east shores.
	var near := cave.nearest_walkable(water + Vector2i(-2, 1))
	var far := cave.nearest_walkable(water + Vector2i(3, 0))
	walker.global_position = cave.tile_to_world(near)
	await get_tree().process_frame
	_lock_crew_except([walker])
	walker.set_selected(true)
	var crossed_water := false
	walker.order_move(far)
	var left := 12.0
	while left > 0.0 and walker.state != Miner.State.IDLE:
		await get_tree().process_frame
		if cave.is_water(walker.current_tile()):
			crossed_water = true
		left -= get_process_delta_time()
	await get_tree().create_timer(0.35).timeout
	print("WATERDEMO walker tile=", walker.current_tile(), " water=", cave.is_water(walker.current_tile()), " crossed=", crossed_water, " start=", near, " goal=", far)
	camera_rig.position = cave.tile_to_world(water)
	camera_rig.distance = 13.0
	camera_rig.pitch = deg_to_rad(-46.0)
	camera_rig.yaw = deg_to_rad(18.0)
	await _save_frame(prefix + "_miner_around.png")
	get_tree().quit()


func _shot_clutter(prefix: String) -> void:
	camera_rig.position = cave.base_center()
	camera_rig.distance = 12.0
	camera_rig.pitch = deg_to_rad(-42.0)
	camera_rig.yaw = deg_to_rad(38.0)
	await get_tree().create_timer(0.3).timeout
	await _save_frame(prefix + "_start_cave.png")
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x < 0:
		push_error("CLUTTERSHOT no diggable wall")
		get_tree().quit(1)
		return
	miners[0].order_dig(wall)
	var dug := false
	for i in 1800:
		await get_tree().process_frame
		if not cave.is_blocked(wall):
			dug = true
			break
	if not dug:
		push_error("CLUTTERSHOT dig failed")
		get_tree().quit(1)
		return
	await get_tree().create_timer(0.4).timeout
	camera_rig.position = cave.tile_to_world(wall)
	camera_rig.distance = 10.0
	camera_rig.pitch = deg_to_rad(-40.0)
	camera_rig.yaw = deg_to_rad(28.0)
	await get_tree().create_timer(0.25).timeout
	await _save_frame(prefix + "_opened_cave.png")
	hud.visible = false
	camera_rig.distance = 30.0
	camera_rig.pitch = deg_to_rad(-46.0)
	camera_rig.yaw = deg_to_rad(42.0)
	camera_rig.position = cave.tile_to_world(Vector2i(11, 11))
	await get_tree().create_timer(0.25).timeout
	await _save_frame(prefix + "_dark_sealed_caves.png")
	var sealed := Vector2i(-1, -1)
	for y in cave.level.height:
		for x in cave.level.width:
			var tile := Vector2i(x, y)
			if not cave.is_blocked(tile) and not cave.is_explored(tile):
				sealed = tile
				break
		if sealed.x >= 0:
			break
	if sealed.x >= 0:
		camera_rig.position = cave.tile_to_world(sealed)
		camera_rig.distance = 11.0
		camera_rig.pitch = deg_to_rad(-52.0)
		camera_rig.yaw = deg_to_rad(28.0)
		await get_tree().create_timer(0.25).timeout
		await _save_frame(prefix + "_sealed_close.png")
	hud.visible = true
	camera_rig.position = cave.base_center()
	camera_rig.distance = 12.0
	camera_rig.pitch = deg_to_rad(-42.0)
	camera_rig.yaw = deg_to_rad(38.0)
	Game.add_crystal(Game.win_crystals)
	await get_tree().create_timer(0.2).timeout
	await _save_frame(prefix + "_mission_complete.png")
	hud._continue_playing()
	await get_tree().create_timer(0.2).timeout
	await _save_frame(prefix + "_continued.png")
	get_tree().quit()


func _shot_water(path: String) -> void:
	var water := _first_water()
	if water.x >= 0:
		camera_rig.position = cave.tile_to_world(water)
	camera_rig.distance = 9.5
	camera_rig.pitch = deg_to_rad(-38.0)
	camera_rig.yaw = deg_to_rad(28.0)
	hud.visible = false
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


func _shot_works(path: String) -> void:
	var start := cave.world_to_tile(cave.base_center())
	var tile := Vector2i(-1, -1)
	var best := 1_000_000
	for y in cave.level.height:
		for x in cave.level.width:
			var candidate := Vector2i(x, y)
			if cave.yard.reject_reason(BuildYard.WORKS, candidate) != "":
				continue
			var dist := absi(candidate.x - start.x) + absi(candidate.y - start.y)
			# Prefer open floor beside the Tool Store so both buildings read in one frame.
			if dist < 3 or dist > 5:
				continue
			if dist < best:
				best = dist
				tile = candidate
	if tile.x < 0:
		for radius in range(2, 6):
			for y in range(start.y - radius, start.y + radius + 1):
				for x in range(start.x - radius, start.x + radius + 1):
					var candidate := Vector2i(x, y)
					if cave.yard.reject_reason(BuildYard.WORKS, candidate) == "":
						tile = candidate
						break
				if tile.x >= 0:
					break
			if tile.x >= 0:
				break
	if tile.x >= 0:
		cave.yard.place(BuildYard.WORKS, tile)
		cave.yard.set_selected_works(tile)
		camera_rig.position = cave.tile_to_world(tile).lerp(cave.base_center(), 0.35)
		for miner in miners:
			miner.global_position = cave.base_center() + Vector3(-3.4, 0, -2.2)
	camera_rig.distance = 9.0
	camera_rig.pitch = deg_to_rad(-32.0)
	camera_rig.yaw = deg_to_rad(28.0)
	hud.visible = false
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


func _shot_crystal(path: String) -> void:
	var wall := Vector2i(-1, -1)
	for _step in 80:
		wall = _find_open_crystal()
		if wall.x >= 0:
			break
		var start := cave.world_to_tile(cave.base_center())
		var next := _find_nearby_diggable(start)
		if next.x < 0:
			break
		cave.dig_tile(next)
	if wall.x < 0:
		wall = _find_open_crystal()
	var stand := cave.adjacent_open(wall, cave.world_to_tile(cave.base_center())) if wall.x >= 0 else Vector2i(-1, -1)
	if stand.x >= 0:
		camera_rig.position = cave.tile_to_world(stand)
		var face := cave.tile_to_world(wall) - camera_rig.position
		camera_rig.yaw = atan2(face.x, face.z)
	camera_rig.distance = 6.0
	camera_rig.pitch = deg_to_rad(-20.0)
	hud.visible = false
	await get_tree().create_timer(0.3).timeout
	await _capture_screenshot(path, 0.2)


func _find_open_crystal() -> Vector2i:
	for y in cave.level.height:
		for x in cave.level.width:
			var tile := Vector2i(x, y)
			if cave.wall_kind(tile) != "crystal":
				continue
			if cave.adjacent_open(tile, cave.world_to_tile(cave.base_center())).x >= 0:
				return tile
	return Vector2i(-1, -1)


func _shot_haul(path: String) -> void:
	var hauler := _hauler()
	var hold := cave.world_to_tile(cave.base_center() + Vector3(2.2, 0, -1.4))
	if cave.is_blocked(hold):
		hold = cave.nearest_open(hold)
	for miner in miners:
		miner.player_locked = true
		if miner != hauler:
			miner.global_position = cave.base_center() + Vector3(-3.2, 0, 3.4)
	if hauler:
		hauler.global_position = cave.tile_to_world(hold)
		hauler.carrying = "crystal"
		hauler._show_carry()
		hauler.state = Miner.State.MOVE
		hauler.set_selected(true)
		hauler.look_at(hauler.global_position + Vector3(-0.4, 0, -1), Vector3.UP)
		camera_rig.position = hauler.global_position + Vector3(0.15, 0, 0.05)
	camera_rig.distance = 3.6
	camera_rig.pitch = deg_to_rad(-22.0)
	camera_rig.yaw = deg_to_rad(148.0)
	hud.visible = false
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


func _shot_carry(path: String) -> void:
	var hold := cave.world_to_tile(cave.base_center() + Vector3(-2.4, 0, -1.6))
	if cave.is_blocked(hold):
		hold = cave.nearest_open(hold)
	miners[0].global_position = cave.tile_to_world(hold)
	miners[0].carrying = "crystal"
	miners[0]._show_carry()
	miners[0].player_locked = true
	miners[0].state = Miner.State.MOVE
	miners[0].set_selected(true)
	miners[0].look_at(miners[0].global_position + Vector3(0.2, 0, -1), Vector3.UP)
	camera_rig.position = miners[0].global_position + Vector3(-0.2, 0, 0.1)
	camera_rig.distance = 4.4
	camera_rig.pitch = deg_to_rad(-18.0)
	camera_rig.yaw = deg_to_rad(188.0)
	for i in miners.size():
		if i > 0:
			miners[i].player_locked = true
			miners[i].global_position = cave.base_center() + Vector3(3.5, 0, 3.5)
	await get_tree().create_timer(0.25).timeout
	await _capture_screenshot(path, 0.15)


## Default gameplay camera with miners walking and one hauling a crystal.
func _shot_work(path: String) -> void:
	var base := cave.base_center()
	var starts := [Vector3(-3.2, 0, 3.4), Vector3(3.4, 0, 1.2), Vector3(0.6, 0, 4.4)]
	var goals := [Vector3(3.5, 0, 4.4), Vector3(3.4, 0, -4.0), Vector3(-3.5, 0, 4.6)]
	for i in miners.size():
		miners[i].global_position = base + starts[i % starts.size()]
		miners[i].order_move(cave.world_to_tile(base + goals[i % goals.size()]))
	miners[1].carrying = "crystal"
	miners[1]._show_carry()
	miners[0].set_selected(true)
	await get_tree().create_timer(0.3).timeout
	await _capture_screenshot(path, 0.05)


func _shot_helmet(path: String) -> void:
	var tile := cave.world_to_tile(cave.base_center() + Vector3(-4.2, 0, -2.4))
	if cave.is_blocked(tile):
		tile = cave.nearest_open(tile)
	miners[0].global_position = cave.tile_to_world(tile)
	miners[0].player_locked = true
	miners[0].set_selected(true)
	miners[0].look_at(miners[0].global_position + Vector3(0.15, 0, 1.0), Vector3.UP)
	for i in miners.size():
		if i > 0:
			miners[i].player_locked = true
			miners[i].global_position = cave.base_center() + Vector3(4.0, 0, 4.0)
	camera_rig.position = miners[0].global_position + Vector3(0, 0.62, 0)
	camera_rig.distance = 2.5
	camera_rig.pitch = deg_to_rad(-10.0)
	camera_rig.yaw = deg_to_rad(8.0)
	await get_tree().create_timer(0.2).timeout
	await _capture_screenshot(path, 0.15)


func _capture_screenshot(path: String, delay: float = 1.2) -> void:
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SCREENSHOT_SAVED ", path)
	get_tree().quit()


func _run_demo() -> void:
	await get_tree().create_timer(0.4).timeout
	input_controller._select_only(miners)
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x >= 0:
		for miner in miners:
			miner.order_dig(wall)
	await get_tree().create_timer(2.4).timeout
	var path := "/opt/cursor/artifacts/rocks_demo.png"
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--demo")
	if idx >= 0 and idx + 1 < args.size() and not str(args[idx + 1]).begins_with("--"):
		path = str(args[idx + 1])
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("DEMO_SAVED ", path)
	get_tree().quit()


func _shot_generated(prefix: String) -> void:
	print(CaveGenerator.dump(_level))
	camera_rig.position = cave.base_center()
	camera_rig.distance = 14.0
	camera_rig.pitch = deg_to_rad(-46.0)
	camera_rig.yaw = deg_to_rad(38.0)
	await get_tree().create_timer(0.35).timeout
	await _save_frame(prefix + "_start.png")
	# Light the whole cave for this overview only, so rooms, rivers, ore, and crystals can be judged.
	cave.reveal_all()
	await get_tree().create_timer(0.8).timeout
	hud.visible = false
	camera_rig.position = cave.tile_to_world(Vector2i(_level.width / 2, _level.height / 2))
	camera_rig.distance = camera_rig.max_distance
	camera_rig.pitch = deg_to_rad(-52.0)
	camera_rig.yaw = deg_to_rad(42.0)
	await get_tree().create_timer(0.3).timeout
	await _save_frame(prefix + "_map.png")
	get_tree().quit()


func _smoke_generator() -> bool:
	var first := CaveGenerator.generate(17)
	var again := CaveGenerator.generate(17)
	if first == null or again == null:
		_smoke_fail("cave generator returned no level")
		return false
	if CaveGenerator.dump(first) != CaveGenerator.dump(again):
		_smoke_fail("the same seed built two different caves")
		return false
	for seed in [3, 17, 42, 90]:
		var level := CaveGenerator.generate(seed)
		if level == null or level.base_tiles.size() < 2:
			_smoke_fail("generated cave %d has no Tool Store floor" % seed)
			return false
		var crystals := 0
		var ore := 0
		var water := 0
		for y in level.height:
			for x in level.width:
				match level.glyph(Vector2i(x, y)):
					"C":
						crystals += 1
					"O":
						ore += 1
					"~":
						water += 1
		if crystals < level.win_crystals or ore < 6 or water < 10:
			_smoke_fail("generated cave %d is missing crystals, ore, or a river" % seed)
			return false
	print("SMOKE_GENERATOR seeds=4")
	return true


func _run_smoke() -> void:
	print("SMOKE_START")
	if not _smoke_generator():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if miners.size() < 2:
		_smoke_fail("expected miners")
		return
	var pile := cave.tile_to_world(stand_tile())
	for miner in miners:
		miner.global_position = pile
	if not await _smoke_until(func(): return _crew_is_spaced(), 2.5):
		_smoke_fail("idle robots overlapped instead of keeping their distance")
		return
	var stand := cave.tile_to_world(stand_tile())
	if not await _smoke_until(func(): return _crew_clears_store(), 2.5):
		_smoke_fail("an idle robot parked inside the Tool Store")
		return
	await get_tree().create_timer(2.0).timeout
	if await _smoke_most_walked(1.0) > 0.2:
		_smoke_fail("an idle robot keeps shuffling at the stand")
		return
	var away := stand + Vector3(4.4, 0, 0)
	miners[0].global_position = away
	await get_tree().create_timer(2.0).timeout
	if miners[0].carrying == "" and _flat_gap(miners[0].global_position, away) > 0.8:
		_smoke_fail("an empty idle robot walked back to the stand")
		return
	if not await _smoke_until(func(): return _crew_is_spaced(), 2.5):
		_smoke_fail("idle robots did not keep their distance after gathering")
		return
	miners[0].global_position = store.global_position
	await get_tree().create_timer(0.6).timeout
	if not _crew_clears_store():
		_smoke_fail("a robot stayed inside the Tool Store")
		return
	miners[0].order_move(cave.world_to_tile(store.global_position))
	if not await _smoke_until(func(): return miners[0].state == Miner.State.IDLE and _crew_clears_store(), 5.0):
		_smoke_fail("a miner ordered onto the Tool Store walked into the building")
		return
	miners[0].holding_position = false
	miners[0].player_locked = false
	var suit := Color(0, 0, 0, 0)
	for miner in miners:
		var label := miner.get_node_or_null("Name") as Label3D
		if label == null or label.text != miner.display_name():
			_smoke_fail("a robot is missing its name")
			return
		if miner is Hauler:
			continue
		if suit.a == 0.0:
			suit = miner._suit_color()
		elif miner._suit_color() != suit:
			_smoke_fail("humanoid miners do not share one suit colour")
			return
	if cave.level.width != 24 or cave.level.height != 24:
		_smoke_fail("expected 24x24 cave")
		return
	if Game.priorities.is_empty() or Game.priorities[0] != "dig":
		_smoke_fail("digging should start at the top of the job list")
		return
	if not _smoke_clutter():
		return
	if not await _smoke_builds():
		return
	if not await _smoke_hauler():
		return
	if not await _smoke_drone():
		return
	if not await _smoke_quad():
		return
	if not await _smoke_hover():
		return
	if not await _smoke_water():
		return
	if not await _smoke_works():
		return
	# Find a loose wall next to the start chamber and dig it.
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x < 0:
		_smoke_fail("no diggable wall near base")
		return
	miners[0].order_dig(wall)
	var dug := false
	for i in 1800:
		await get_tree().process_frame
		if not cave.is_diggable(wall) and not cave.is_blocked(wall):
			dug = true
			break
	if not dug:
		_smoke_fail("miner did not dig the wall")
		return
	# Pathfinding should open onto the new floor.
	var path := cave.find_path(start, wall)
	if path.is_empty():
		_smoke_fail("pathfinding did not update after dig")
		return
	if cave.clutter.has_leftovers_in_unexplored():
		_smoke_fail("digging left props in a still-sealed cave")
		return
	for tile in _smoke_sealed:
		if cave.is_explored(tile) and cave.clutter.has_leftover_on(tile):
			_smoke_fail("a newly opened cave gained leftover props")
			return
		if cave.is_explored(tile) and cave.clutter.has_kind_on(tile, "work_light"):
			_smoke_fail("a newly opened cave gained a work light")
			return
	if cave.clutter.has_work_light_in_unexplored():
		_smoke_fail("digging left a work light in a still-sealed cave")
		return
	# Play the mission: queue reachable digs and let miners collect crystals.
	Engine.time_scale = 12.0
	var guard := 0
	while not Game.mission_won and guard < 18000:
		guard += 1
		if guard % 20 == 1:
			var origin := cave.world_to_tile(miners[0].global_position)
			for y in cave.level.height:
				for x in cave.level.width:
					var t := Vector2i(x, y)
					if cave.is_diggable(t) and cave.is_reachable_stand(origin, t):
						board.enqueue_dig(t)
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if not Game.mission_won:
		_smoke_fail("automation did not collect enough crystals (got %d)" % Game.crystals)
		return
	if not Game.mission_locked():
		_smoke_fail("the cave should pause when the mission completes")
		return
	Game.continue_playing()
	if Game.mission_locked() or not Game.continued:
		_smoke_fail("continue did not resume the cave")
		return
	print("SMOKE_OK dug=", wall, " crystals=", Game.crystals, " ore=", Game.ore)
	get_tree().quit(0)


func _smoke_works() -> bool:
	var start := cave.world_to_tile(cave.base_center())
	var tile := Vector2i(-1, -1)
	for radius in range(2, 6):
		for y in range(start.y - radius, start.y + radius + 1):
			for x in range(start.x - radius, start.x + radius + 1):
				var candidate := Vector2i(x, y)
				if cave.yard.reject_reason(BuildYard.WORKS, candidate) == "":
					tile = candidate
					break
			if tile.x >= 0:
				break
		if tile.x >= 0:
			break
	if tile.x < 0 or cave.yard.commit_reason(BuildYard.WORKS, tile) != "Need %d ore" % BuildYard.WORKS_COST:
		_smoke_fail("a production bay must cost ore")
		return false
	Game.add_ore(BuildYard.WORKS_COST + BuildYard.MINER_COST + BuildYard.HAULER_COST + BuildYard.DRONE_COST + BuildYard.QUAD_COST + BuildYard.HOVER_COST)
	if not cave.yard.queue_site(BuildYard.WORKS, tile):
		_smoke_fail("could not mark a production bay")
		return false
	var builder: Miner = null
	for miner in miners:
		if miner.can_build():
			builder = miner
			break
	if builder == null:
		_smoke_fail("no miner can build the production bay")
		return false
	builder.global_position = cave.tile_to_world(tile)
	builder.order_build(tile)
	if not await _smoke_until(func(): return cave.yard.has_works(tile), BuildYard.WORKS_TIME + 2.0):
		_smoke_fail("miner did not construct the production bay")
		return false
	var before := miners.size()
	if cave.yard.start_job(tile, BuildYard.MINER) != "":
		_smoke_fail("the bay refused a miner")
		return false
	if not await _smoke_until(func(): return miners.size() > before, BuildYard.MINER_TIME + 2.0):
		_smoke_fail("the bay did not produce a miner")
		return false
	if miners[miners.size() - 1] is Hauler:
		_smoke_fail("the bay did not produce a miner")
		return false
	if cave.yard.start_job(tile, BuildYard.HAULER) != "":
		_smoke_fail("the bay refused a hauler")
		return false
	if not await _smoke_until(func(): return miners.size() > before + 1, BuildYard.HAULER_TIME + 2.0):
		_smoke_fail("the bay did not produce a hauler")
		return false
	if not (miners[miners.size() - 1] is Hauler) or miners[miners.size() - 1] is Drone:
		_smoke_fail("the bay did not produce a hauler")
		return false
	if cave.yard.start_job(tile, BuildYard.DRONE) != "":
		_smoke_fail("the bay refused a drone")
		return false
	if not await _smoke_until(func(): return miners.size() > before + 2, BuildYard.DRONE_TIME + 2.0):
		_smoke_fail("the bay did not produce a drone")
		return false
	if not (miners[miners.size() - 1] is Drone):
		_smoke_fail("the bay did not produce a drone")
		return false
	if cave.yard.start_job(tile, BuildYard.QUAD) != "":
		_smoke_fail("the bay refused a quad")
		return false
	if not await _smoke_until(func(): return miners.size() > before + 3, BuildYard.QUAD_TIME + 2.0):
		_smoke_fail("the bay did not produce a quad")
		return false
	if not (miners[miners.size() - 1] is Quad):
		_smoke_fail("the bay did not produce a quad")
		return false
	if cave.yard.start_job(tile, BuildYard.HOVER) != "":
		_smoke_fail("the bay refused a hover")
		return false
	if not await _smoke_until(func(): return miners.size() > before + 4, BuildYard.HOVER_TIME + 2.0):
		_smoke_fail("the bay did not produce a hover")
		return false
	if not (miners[miners.size() - 1] is Hover):
		_smoke_fail("the bay did not produce a hover")
		return false
	print("SMOKE_WORKS units=", miners.size())
	return true


func _smoke_hauler() -> bool:
	var hauler := _hauler()
	if hauler == null:
		_smoke_fail("hauler missing")
		return false
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x < 0:
		_smoke_fail("no diggable wall for the hauler check")
		return false
	hauler.order_dig(wall)
	if hauler.state == Miner.State.DIG or hauler.dig_target().x >= 0:
		_smoke_fail("hauler accepted a dig order")
		return false
	var path_tile := _smoke_open_tile(start, false)
	Game.add_ore(BuildYard.PATH_COST)
	if path_tile.x < 0 or not cave.yard.queue_site(BuildYard.PATH, path_tile):
		_smoke_fail("could not mark a path for the hauler check")
		return false
	hauler.order_build(path_tile)
	if hauler.state == Miner.State.BUILD:
		_smoke_fail("hauler accepted a build order")
		return false
	cave.collapse_tile(path_tile)
	if cave.yard.is_site(path_tile):
		_smoke_fail("the hauler build check left a path site behind")
		return false
	var drop := cave.nearest_open(start + Vector2i(2, -1))
	if drop.x < 0:
		_smoke_fail("no floor for a hauler pickup")
		return false
	for miner in miners:
		miner.player_locked = true
		if miner != hauler:
			miner.global_position = cave.base_center() + Vector3(-2.4, 0, 2.2)
	cave._spawn_pickup(drop, "ore")
	var pickup := cave.pickup_at(drop)
	if pickup == null:
		_smoke_fail("hauler pickup did not spawn")
		return false
	var ore_before := Game.ore
	hauler.global_position = cave.tile_to_world(drop)
	hauler.order_collect(pickup)
	var hauled := false
	for i in 600:
		await get_tree().process_frame
		if Game.ore > ore_before:
			hauled = true
			break
	if not hauled:
		_smoke_fail("hauler did not collect and deliver ore")
		return false
	for miner in miners:
		miner.player_locked = false
	print("SMOKE_HAULER ore=", Game.ore)
	return true


func _smoke_drone() -> bool:
	var drone := _drone()
	if drone == null:
		_smoke_fail("drone missing")
		return false
	if drone.global_position.y < 0.9:
		_smoke_fail("the drone is not hovering")
		return false
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x < 0:
		_smoke_fail("no diggable wall for the drone check")
		return false
	drone.order_dig(wall)
	if drone.state == Miner.State.DIG or drone.dig_target().x >= 0:
		_smoke_fail("drone accepted a dig order")
		return false
	var path_tile := _smoke_open_tile(start, false)
	Game.add_ore(BuildYard.PATH_COST)
	if path_tile.x < 0 or not cave.yard.queue_site(BuildYard.PATH, path_tile):
		_smoke_fail("could not mark a path for the drone check")
		return false
	drone.order_build(path_tile)
	if drone.state == Miner.State.BUILD:
		_smoke_fail("drone accepted a build order")
		return false
	cave.collapse_tile(path_tile)
	if cave.yard.is_site(path_tile):
		_smoke_fail("the drone build check left a path site behind")
		return false
	var drop := cave.nearest_open(start + Vector2i(-2, -1))
	if drop.x < 0:
		_smoke_fail("no floor for a drone pickup")
		return false
	for miner in miners:
		miner.player_locked = true
		if miner != drone:
			miner.global_position = cave.base_center() + Vector3(2.6, 0, 2.4)
	cave._spawn_pickup(drop, "crystal")
	var pickup := cave.pickup_at(drop)
	if pickup == null:
		_smoke_fail("drone pickup did not spawn")
		return false
	var crystals_before := Game.crystals
	drone.global_position = cave.tile_to_world(drop)
	drone.order_collect(pickup)
	var flown := false
	for i in 600:
		await get_tree().process_frame
		if drone.global_position.y < 0.9:
			_smoke_fail("the drone dropped to the floor while collecting")
			return false
		if Game.crystals > crystals_before:
			flown = true
			break
	if not flown:
		_smoke_fail("drone did not collect and deliver a crystal")
		return false
	for miner in miners:
		miner.player_locked = false
	print("SMOKE_DRONE crystals=", Game.crystals)
	return true


func _smoke_builds() -> bool:
	var yard := cave.yard
	if yard == null:
		_smoke_fail("build yard missing")
		return false
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x < 0 or yard.reject_reason(BuildYard.LIGHT, wall) == "":
		_smoke_fail("light pods must stay on open floor")
		return false
	var sealed := Vector2i(-1, -1)
	for y in cave.level.height:
		for x in cave.level.width:
			var tile := Vector2i(x, y)
			if not cave.is_blocked(tile) and not cave.is_explored(tile):
				sealed = tile
				break
		if sealed.x >= 0:
			break
	if sealed.x < 0 or yard.reject_reason(BuildYard.PATH, sealed) == "":
		_smoke_fail("builds must stay on explored floor")
		return false
	for base in cave.level.base_tiles:
		if yard.reject_reason(BuildYard.LIGHT, base) == "":
			_smoke_fail("light pods must stay off the Tool Store deck")
			return false
	var light_tile := _smoke_open_tile(start, true)
	var path_tile := _smoke_open_tile(start, false)
	if light_tile.x < 0 or yard.commit_reason(BuildYard.LIGHT, light_tile) != "Need %d ore" % BuildYard.LIGHT_COST:
		_smoke_fail("a light pod site must cost ore")
		return false
	Game.add_ore(BuildYard.LIGHT_COST + BuildYard.PATH_COST)
	if not yard.queue_site(BuildYard.LIGHT, light_tile):
		_smoke_fail("could not mark a light pod site near the Tool Store")
		return false
	if Game.ore != BuildYard.PATH_COST or yard.is_site(light_tile) == false or yard.built_count(BuildYard.LIGHT) != 0:
		_smoke_fail("marking a light pod did not spend ore and leave a site")
		return false
	if path_tile.x < 0 or path_tile == light_tile or not yard.queue_site(BuildYard.PATH, path_tile):
		_smoke_fail("could not mark a path site")
		return false
	if yard.reject_reason(BuildYard.PATH, light_tile) == "":
		_smoke_fail("a tile accepted two builds")
		return false
	miners[0].global_position = cave.tile_to_world(path_tile)
	if not is_equal_approx(miners[0]._move_scale(), 1.0):
		_smoke_fail("an unfinished path sped the miner")
		return false
	miners[0].order_build(path_tile)
	var path_done := false
	for i in 600:
		await get_tree().process_frame
		if yard.has_path(path_tile):
			path_done = true
			break
	if not path_done:
		_smoke_fail("miner did not construct the path")
		return false
	miners[0].global_position = cave.tile_to_world(path_tile)
	if not is_equal_approx(miners[0]._move_scale(), BuildYard.PATH_SPEED):
		_smoke_fail("paths did not speed the miner")
		return false
	miners[1].global_position = cave.tile_to_world(light_tile)
	miners[1].order_build(light_tile)
	var light_done := false
	for i in 600:
		await get_tree().process_frame
		if yard.built_count(BuildYard.LIGHT) >= 1 and not yard.is_site(light_tile):
			light_done = true
			break
	if not light_done:
		_smoke_fail("miner did not construct the light pod")
		return false
	miners[0].global_position = cave.base_center()
	miners[1].global_position = cave.base_center() + Vector3(1.2, 0, 0)
	var opened := 0
	var far := _smoke_far_floor()
	while far.x < 0 and opened < 60:
		var next_wall := _find_nearby_diggable(start)
		if next_wall.x < 0:
			break
		cave.dig_tile(next_wall)
		opened += 1
		far = _smoke_far_floor()
	if far.x < 0:
		_smoke_fail("could not open floor beyond the light range")
		return false
	if yard.reject_reason(BuildYard.LIGHT, far) == "":
		_smoke_fail("a light pod was allowed far from every building")
		return false
	if not _smoke_chain_lights(far):
		_smoke_fail("light pods could not chain toward distant floor")
		return false
	if not yard.place(BuildYard.LIGHT, far):
		_smoke_fail("a chained light pod was rejected")
		return false
	var refund_tile := _smoke_open_tile(start, false)
	var ore_before := Game.ore
	Game.add_ore(BuildYard.PATH_COST)
	if refund_tile.x < 0 or not yard.queue_site(BuildYard.PATH, refund_tile):
		_smoke_fail("could not mark a path for the landslide refund")
		return false
	cave.collapse_tile(refund_tile)
	if yard.is_site(refund_tile) or Game.ore != ore_before + BuildYard.PATH_COST:
		_smoke_fail("a landslide did not refund an unfinished path")
		return false
	cave.collapse_tile(path_tile)
	if yard.has_path(path_tile):
		_smoke_fail("a landslide left a path behind")
		return false
	print("SMOKE_BUILDS lights=", yard.built_count(BuildYard.LIGHT), " paths=", yard.built_count(BuildYard.PATH))
	return true


func _smoke_open_tile(origin: Vector2i, for_light: bool) -> Vector2i:
	for radius in range(0, 6):
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var tile := Vector2i(x, y)
				if cave.is_blocked(tile) or not cave.is_explored(tile):
					continue
				if for_light and cave.is_base_deck(tile):
					continue
				if cave.yard.reject_reason(BuildYard.LIGHT if for_light else BuildYard.PATH, tile) == "":
					return tile
	return Vector2i(-1, -1)


func _smoke_far_floor() -> Vector2i:
	for y in cave.level.height:
		for x in cave.level.width:
			var tile := Vector2i(x, y)
			if cave.is_blocked(tile) or not cave.is_explored(tile) or cave.is_base_deck(tile):
				continue
			if cave.yard.reject_reason(BuildYard.LIGHT, tile) == "Light pods must be near a building":
				return tile
	return Vector2i(-1, -1)


func _smoke_chain_lights(goal: Vector2i) -> bool:
	var guard := 0
	while cave.yard.reject_reason(BuildYard.LIGHT, goal) != "" and guard < 12:
		guard += 1
		var best := Vector2i(-1, -1)
		var best_d := 1_000_000
		for y in cave.level.height:
			for x in cave.level.width:
				var tile := Vector2i(x, y)
				if cave.yard.reject_reason(BuildYard.LIGHT, tile) != "":
					continue
				var dist := absi(tile.x - goal.x) + absi(tile.y - goal.y)
				if dist < best_d:
					best_d = dist
					best = tile
		if best.x < 0 or not cave.yard.place(BuildYard.LIGHT, best):
			return false
	return cave.yard.reject_reason(BuildYard.LIGHT, goal) == ""


func _find_nearby_diggable(origin: Vector2i) -> Vector2i:
	for radius in range(1, 10):
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var t := Vector2i(x, y)
				if cave.is_diggable(t) and cave.is_reachable_stand(origin, t):
					return t
	return Vector2i(-1, -1)


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _crew_is_spaced() -> bool:
	for i in miners.size():
		for j in i:
			if _flat_gap(miners[i].global_position, miners[j].global_position) < 1.6:
				return false
	return true


func _crew_clears_store() -> bool:
	for miner in miners:
		if miner.riding != null:
			continue
		if cave.building_push(miner.global_position, miner.body_radius(), store).length() > 0.15:
			return false
	return true


## Furthest any one robot travels in this time, counting every back and forth.
func _smoke_most_walked(seconds: float) -> float:
	var walked: Array[float] = []
	var last: Array[Vector3] = []
	for miner in miners:
		walked.append(0.0)
		last.append(miner.global_position)
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		for i in miners.size():
			walked[i] += _flat_gap(miners[i].global_position, last[i])
			last[i] = miners[i].global_position
	return walked.max()


func _smoke_until(done: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return done.call()


func _smoke_fail(reason: String) -> void:
	push_error("SMOKE_FAIL " + reason)
	print("SMOKE_FAIL ", reason)
	get_tree().quit(1)
