class_name GameHUD
extends CanvasLayer

signal box_select_toggled(on: bool)
signal rotate_pressed(direction: int)
signal restart_pressed
signal build_chosen(kind: String)
signal produce_chosen(kind: String)

var _ore_label: Label
var _crystal_label: Label
var _goal_label: Label
var _select_label: Label
var _title: Label
var _toast: Label
var _top: PanelContainer
var _top_flow: HFlowContainer
var _priority_panel: PanelContainer
var _priority_rows: VBoxContainer
var _jobs_btn: Button
var _win_panel: PanelContainer
var _help: Label
var _box_btn: Button
var _light_btn: Button
var _path_btn: Button
var _works_btn: Button
var _miner_btn: Button
var _hauler_btn: Button
var _drone_btn: Button
var _quad_btn: Button
var _hover_btn: Button
var _produce_tools: HFlowContainer
var _works_open: bool = false
var _build_kind: String = ""
var _tools: HBoxContainer
var _build_tools: HBoxContainer
var _toast_left: float = 0.0
var _compact: bool = false
var _jobs_open: bool = true
var _font: Font
var _font_bold: Font
var _hazard_tex: Texture2D


func _ready() -> void:
	layer = 10
	_font = load("res://assets/fonts/JetBrainsMono-Regular.ttf")
	_font_bold = load("res://assets/fonts/JetBrainsMono-Bold.ttf")
	_hazard_tex = RockFactory.hazard_texture()
	_build()
	Game.resources_changed.connect(_refresh)
	Game.priorities_changed.connect(_rebuild_priorities)
	Game.selection_changed.connect(_refresh)
	Game.mission_complete.connect(_on_win)
	Game.toast.connect(_show_toast)
	get_viewport().size_changed.connect(_relayout)
	_refresh()
	_rebuild_priorities()
	_refresh_build_buttons()
	_relayout()


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_top = PanelContainer.new()
	_top.name = "TopBar"
	_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(_top)

	var top_col := VBoxContainer.new()
	top_col.add_theme_constant_override("separation", 0)
	_top.add_child(top_col)
	top_col.add_child(_stripe_bar())

	_top_flow = HFlowContainer.new()
	_top_flow.add_theme_constant_override("h_separation", 14)
	_top_flow.add_theme_constant_override("v_separation", 4)
	top_col.add_child(_top_flow)

	_title = Label.new()
	_title.text = "ROCKS"
	_top_flow.add_child(_title)

	_ore_label = _stat_label()
	_top_flow.add_child(_ore_label)
	_crystal_label = _stat_label()
	_top_flow.add_child(_crystal_label)
	_goal_label = _stat_label()
	_top_flow.add_child(_goal_label)
	_select_label = _stat_label()
	_top_flow.add_child(_select_label)

	_priority_panel = PanelContainer.new()
	_priority_panel.name = "PriorityPanel"
	_priority_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_priority_panel)

	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override("separation", 8)
	_priority_panel.add_child(pcol)
	pcol.add_child(_stripe_bar())

	var ptitle := Label.new()
	ptitle.name = "PriorityTitle"
	ptitle.text = "JOB PRIORITY"
	pcol.add_child(ptitle)

	_priority_rows = VBoxContainer.new()
	_priority_rows.add_theme_constant_override("separation", 8)
	pcol.add_child(_priority_rows)

	_jobs_btn = _big_button("JOBS", _toggle_jobs)
	_jobs_btn.name = "JobsToggle"
	root.add_child(_jobs_btn)

	_tools = HBoxContainer.new()
	_tools.name = "TouchTools"
	_tools.mouse_filter = Control.MOUSE_FILTER_STOP
	_tools.add_theme_constant_override("separation", 10)
	root.add_child(_tools)

	_tools.add_child(_big_button("ROT L", func(): rotate_pressed.emit(-1)))
	_tools.add_child(_big_button("ROT R", func(): rotate_pressed.emit(1)))
	_box_btn = _big_button("BOX", _toggle_box)
	_tools.add_child(_box_btn)

	_build_tools = HBoxContainer.new()
	_build_tools.name = "BuildTools"
	_build_tools.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_tools.add_theme_constant_override("separation", 10)
	root.add_child(_build_tools)
	_light_btn = _big_button("LIGHT", func(): _choose_build("light"))
	_path_btn = _big_button("PATH", func(): _choose_build("path"))
	_works_btn = _big_button("WORKS", func(): _choose_build("works"))
	_build_tools.add_child(_light_btn)
	_build_tools.add_child(_path_btn)
	_build_tools.add_child(_works_btn)

	_produce_tools = HFlowContainer.new()
	_produce_tools.name = "ProduceTools"
	_produce_tools.mouse_filter = Control.MOUSE_FILTER_STOP
	_produce_tools.add_theme_constant_override("h_separation", 10)
	_produce_tools.add_theme_constant_override("v_separation", 8)
	_produce_tools.visible = false
	root.add_child(_produce_tools)
	_miner_btn = _big_button("MINER", func(): produce_chosen.emit("miner"))
	_hauler_btn = _big_button("HAULER", func(): produce_chosen.emit("hauler"))
	_drone_btn = _big_button("DRONE", func(): produce_chosen.emit("drone"))
	_quad_btn = _big_button("QUAD", func(): produce_chosen.emit("quad"))
	_hover_btn = _big_button("HOVER", func(): produce_chosen.emit("hover"))
	_miner_btn.custom_minimum_size = Vector2(108, 56)
	_hauler_btn.custom_minimum_size = Vector2(108, 56)
	_drone_btn.custom_minimum_size = Vector2(108, 56)
	_quad_btn.custom_minimum_size = Vector2(108, 56)
	_hover_btn.custom_minimum_size = Vector2(108, 56)
	_produce_tools.add_child(_miner_btn)
	_produce_tools.add_child(_hauler_btn)
	_produce_tools.add_child(_drone_btn)
	_produce_tools.add_child(_quad_btn)
	_produce_tools.add_child(_hover_btn)

	_help = Label.new()
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_help)

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)

	_win_panel = PanelContainer.new()
	_win_panel.visible = false
	_win_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_win_panel)
	var win_box := VBoxContainer.new()
	win_box.add_theme_constant_override("separation", 12)
	_win_panel.add_child(win_box)
	win_box.add_child(_stripe_bar())
	var win_title := Label.new()
	win_title.text = "MISSION COMPLETE"
	win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_box.add_child(win_title)
	var win_body := Label.new()
	win_body.text = "The crew brought the energy crystals home."
	win_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_box.add_child(win_body)
	var keep_going := _big_button("CONTINUE", _continue_playing)
	win_box.add_child(keep_going)
	var restart := _big_button("PLAY AGAIN", func(): restart_pressed.emit())
	win_box.add_child(restart)

	_style_panel(_top)
	_style_panel(_priority_panel)
	_style_panel(_win_panel)
	_apply_retro_theme(root)


func _stripe_bar() -> TextureRect:
	var stripe := TextureRect.new()
	stripe.texture = _hazard_tex
	stripe.custom_minimum_size = Vector2(0, 12)
	stripe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stripe.stretch_mode = TextureRect.STRETCH_TILE
	stripe.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return stripe


func _stat_label() -> Label:
	var l := Label.new()
	return l


func _big_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 56)
	b.pressed.connect(cb)
	return b


func _style_panel(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", _panel_box(Palette.BLACK, Palette.ORANGE))


func _panel_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.with_alpha(bg, 0.94)
	sb.border_color = border
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_right = 5
	sb.border_width_bottom = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.72)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(3, 4)
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	return sb


func _button_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := _panel_box(bg, border)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_size = 3
	return sb


func _apply_retro_theme(root: Control) -> void:
	_tint_tree(root)


func _tint_tree(node: Node) -> void:
	if node is Label:
		var label := node as Label
		label.add_theme_color_override("font_color", Palette.ORANGE)
		label.add_theme_font_override("font", _font_bold if label == _title else _font)
		label.add_theme_font_size_override("font_size", 22 if label == _title else 18)
	elif node is Button:
		var button := node as Button
		button.add_theme_font_override("font", _font_bold)
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_color_override("font_color", Palette.BLACK)
		button.add_theme_color_override("font_hover_color", Palette.BLACK)
		button.add_theme_color_override("font_pressed_color", Palette.BONE)
		button.add_theme_stylebox_override("normal", _button_box(Palette.ORANGE, Palette.BONE))
		button.add_theme_stylebox_override("hover", _button_box(Palette.AMBER, Palette.WHITE))
		button.add_theme_stylebox_override("pressed", _button_box(Palette.ORANGE_DIM, Palette.ORANGE))
	for child in node.get_children():
		_tint_tree(child)
	if _help:
		_help.add_theme_color_override("font_color", Palette.BONE)
		_help.add_theme_font_size_override("font_size", 14)
	if _title:
		_title.add_theme_font_size_override("font_size", 24 if _compact else 26)
		_title.add_theme_font_override("font", _font_bold)


func _refresh() -> void:
	if _compact:
		_ore_label.text = "ORE %d" % Game.ore
		_crystal_label.text = "CRY %d" % Game.crystals
		_goal_label.text = "GOAL %d" % Game.win_crystals
		_select_label.text = "SEL %d" % Game.selected_count
	else:
		_ore_label.text = "ORE  %d" % Game.ore
		_crystal_label.text = "CRYSTALS  %d" % Game.crystals
		_goal_label.text = "GOAL  %d" % Game.win_crystals
		_select_label.text = "SELECTED  %d" % Game.selected_count


func _rebuild_priorities() -> void:
	for child in _priority_rows.get_children():
		child.queue_free()
	for i in Game.priorities.size():
		var kind: String = Game.priorities[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = "%d  %s" % [i + 1, str(Game.PRIORITY_LABELS.get(kind, kind)).to_upper()]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		row.add_child(label)
		var up := _big_button("UP", _move_priority.bind(i, -1))
		up.custom_minimum_size = Vector2(58, 48)
		var down := _big_button("DN", _move_priority.bind(i, 1))
		down.custom_minimum_size = Vector2(58, 48)
		row.add_child(up)
		row.add_child(down)
		_priority_rows.add_child(row)
	_apply_retro_theme(get_child(0))
	_relayout()


func _move_priority(index: int, direction: int) -> void:
	Game.move_priority(index, direction)


func _toggle_box() -> void:
	var now_on := _box_btn.text == "BOX" or _box_btn.text == "Box select"
	if now_on:
		_box_btn.text = "BOXING"
		box_select_toggled.emit(true)
		Game.show_toast("Drag a box around miners")
	else:
		_box_btn.text = "BOX"
		box_select_toggled.emit(false)


func _choose_build(kind: String) -> void:
	_build_kind = "" if _build_kind == kind else kind
	_refresh_build_buttons()
	build_chosen.emit(_build_kind)


func set_build_kind(kind: String) -> void:
	_build_kind = kind
	_refresh_build_buttons()


func _refresh_build_buttons() -> void:
	if _light_btn:
		_light_btn.text = "LIGHT ON" if _build_kind == "light" else "LIGHT %d" % BuildYard.LIGHT_COST
	if _path_btn:
		_path_btn.text = "PATH ON" if _build_kind == "path" else "PATH %d" % BuildYard.PATH_COST
	if _works_btn:
		_works_btn.text = "WORKS ON" if _build_kind == "works" else "WORKS %d" % BuildYard.WORKS_COST
	if _miner_btn:
		_miner_btn.text = "MINER %d" % BuildYard.MINER_COST
	if _hauler_btn:
		_hauler_btn.text = "HAULER %d" % BuildYard.HAULER_COST
	if _drone_btn:
		_drone_btn.text = "DRONE %d" % BuildYard.DRONE_COST
	if _quad_btn:
		_quad_btn.text = "QUAD %d" % BuildYard.QUAD_COST
	if _hover_btn:
		_hover_btn.text = "HOVER %d" % BuildYard.HOVER_COST


func set_works_open(on: bool) -> void:
	_works_open = on
	if _produce_tools:
		_produce_tools.visible = on
	_relayout()


func _toggle_jobs() -> void:
	_jobs_open = not _jobs_open
	_relayout()


func open_jobs() -> void:
	_jobs_open = true
	_relayout()


func _relayout() -> void:
	var size := get_viewport().get_visible_rect().size
	var was_compact := _compact
	_compact = size.x < 800.0 or size.y > size.x
	if _compact and not was_compact:
		_jobs_open = false
	elif not _compact:
		_jobs_open = true

	_refresh()
	_top.offset_left = 0
	_top.offset_right = 0
	_top.offset_top = 0
	_top.offset_bottom = 74 if _compact else 78

	_jobs_btn.visible = _compact
	_jobs_btn.text = "CLOSE" if _jobs_open else "JOBS"
	_priority_panel.visible = _jobs_open

	if _compact:
		_jobs_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_jobs_btn.offset_left = 10
		_jobs_btn.offset_right = 132
		_jobs_btn.offset_top = -216
		_jobs_btn.offset_bottom = -156
		_jobs_btn.custom_minimum_size = Vector2(118, 56)

		_priority_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_priority_panel.offset_left = 8
		_priority_panel.offset_right = -8
		_priority_panel.offset_top = -520
		_priority_panel.offset_bottom = -224
		_help.visible = false
	else:
		_priority_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_priority_panel.offset_left = -392
		_priority_panel.offset_right = -16
		_priority_panel.offset_top = 92
		_priority_panel.offset_bottom = 500
		_help.visible = true
		_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_help.offset_left = 14
		_help.offset_top = -336 if _works_open else -272
		_help.offset_right = 700
		_help.offset_bottom = -220 if _works_open else -156
		_help.text = "WASD pan · Q/E rotate · wheel zoom · drag select · right-click dig/move\nLIGHT, PATH, and WORKS spend ore. A miner builds the site. Click a finished bay to make robots.\nSelect a miner, then right-click a quad or hover to mount. Only flying units can cross water."

	_tools.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_tools.offset_left = 8
	_tools.offset_right = -8
	_tools.offset_top = -80
	_tools.offset_bottom = -12
	_build_tools.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_tools.offset_left = 8
	_build_tools.offset_right = -8
	_build_tools.offset_top = -148
	_build_tools.offset_bottom = -84
	_produce_tools.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_produce_tools.offset_left = 8
	_produce_tools.offset_right = -8
	_produce_tools.offset_top = -284 if _compact else -216
	_produce_tools.offset_bottom = -220 if _compact else -152
	_produce_tools.visible = _works_open
	for child in _tools.get_children() + _build_tools.get_children() + _produce_tools.get_children():
		if child is Button:
			(child as Button).custom_minimum_size = Vector2(108 if _compact else 120, 56)

	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 118 if _compact else 92
	_toast.offset_left = -200
	_toast.offset_right = 200
	_toast.offset_bottom = 162 if _compact else 136
	_toast.add_theme_font_size_override("font_size", 18)

	_win_panel.set_anchors_preset(Control.PRESET_CENTER)
	_win_panel.offset_left = -230
	_win_panel.offset_right = 230
	_win_panel.offset_top = -160
	_win_panel.offset_bottom = 160

	if _title:
		_title.add_theme_font_size_override("font_size", 22 if _compact else 26)
	for label in [_ore_label, _crystal_label, _goal_label, _select_label]:
		if label:
			label.add_theme_font_size_override("font_size", 16 if _compact else 18)


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_left = 2.4


func _continue_playing() -> void:
	Game.continue_playing()
	_win_panel.visible = false
	Game.show_toast("Keep exploring the cave")


func _on_win() -> void:
	_win_panel.visible = true
	Game.show_toast("Mission complete")
