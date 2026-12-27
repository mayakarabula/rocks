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


func _ready() -> void:
	_level = LevelData.load_json(LEVEL_PATH)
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
	hud.rotate_pressed.connect(func(dir: int): camera_rig.rotate_step(dir))
	hud.restart_pressed.connect(_restart)
	_add_crt_grade()
	_run_launch_hooks()


func _apply_ps2_scale() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = 0.7
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


func _add_crt_grade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.name = "CrtGrade"
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crt_grade.gdshader")
	rect.material = mat
	layer.add_child(rect)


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

	var spawn_offsets := [Vector3(-1.4, 0, 1.6), Vector3(1.4, 0, 1.6), Vector3(0, 0, 2.6)]
	for i in _level.miner_count:
		var miner := Miner.new()
		miner.name = "Miner%d" % (i + 1)
		add_child(miner)
		var offset: Vector3 = spawn_offsets[i % spawn_offsets.size()]
		miner.setup(cave, store, board, cave.base_center() + offset)
		miners.append(miner)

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
	input_controller.setup(cave, camera_rig, miners, board, hud)


func _process(delta: float) -> void:
	if Game.mission_won:
		return
	_assign_timer -= delta
	if _assign_timer <= 0.0:
		_assign_timer = 0.28
		_assign_idle_miners()


func _assign_idle_miners() -> void:
	for miner in miners:
		if miner.carrying != "":
			continue
		if miner.player_locked:
			continue
		if miner.state != Miner.State.IDLE:
			continue
		var job := board.claim_best_job(miner)
		if not job.is_empty():
			miner.assign_job(job)


func _refresh_dig_markers() -> void:
	var tiles: Array[Vector2i] = []
	for job in board.jobs:
		if job["kind"] == "dig":
			tiles.append(job["tile"])
	cave.set_queued_digs(tiles)


func _on_world_changed(_tile: Vector2i, _previous: String) -> void:
	for miner in miners:
		miner.notify_world_changed()
	_refresh_dig_markers()


func _on_world_blocked(_tile: Vector2i) -> void:
	for miner in miners:
		if cave.is_blocked(miner.current_tile()):
			var safe := cave.nearest_open(miner.current_tile())
			if safe.x >= 0:
				miner.global_position = cave.tile_to_world(safe)
		miner.notify_world_changed()


func _restart() -> void:
	get_tree().reload_current_scene()


func _run_launch_hooks() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--smoke"):
		await _run_smoke()
	elif args.has("--demo"):
		await _run_demo()
	elif args.has("--vista"):
		camera_rig.distance = 30.0
		camera_rig.pitch = deg_to_rad(-46.0)
		camera_rig.yaw = deg_to_rad(42.0)
		camera_rig.position = cave.tile_to_world(Vector2i(11, 11))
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


func _capture_screenshot(path: String) -> void:
	await get_tree().create_timer(1.2).timeout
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


func _run_smoke() -> void:
	print("SMOKE_START")
	await get_tree().process_frame
	await get_tree().process_frame
	if miners.size() < 2:
		_smoke_fail("expected miners")
		return
	if cave.level.width != 24 or cave.level.height != 24:
		_smoke_fail("expected 24x24 cave")
		return
	# Find a loose wall next to the start chamber and dig it.
	var start := cave.world_to_tile(cave.base_center())
	var wall := _find_nearby_diggable(start)
	if wall.x < 0:
		_smoke_fail("no diggable wall near base")
		return
	miners[0].order_dig(wall)
	var dug := false
	for i in 600:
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
	print("SMOKE_OK dug=", wall, " crystals=", Game.crystals, " ore=", Game.ore)
	get_tree().quit(0)


func _find_nearby_diggable(origin: Vector2i) -> Vector2i:
	for radius in range(1, 10):
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var t := Vector2i(x, y)
				if cave.is_diggable(t) and cave.is_reachable_stand(origin, t):
					return t
	return Vector2i(-1, -1)


func _smoke_fail(reason: String) -> void:
	push_error("SMOKE_FAIL " + reason)
	print("SMOKE_FAIL ", reason)
	get_tree().quit(1)
