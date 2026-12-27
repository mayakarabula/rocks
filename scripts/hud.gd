class_name GameHUD
extends CanvasLayer

signal box_select_toggled(on: bool)
signal rotate_pressed(direction: int)
signal restart_pressed

var _ore_label: Label
var _crystal_label: Label
var _goal_label: Label
var _select_label: Label
var _toast: Label
var _priority_box: VBoxContainer
var _priority_rows: VBoxContainer
var _win_panel: PanelContainer
var _help: Label
var _box_btn: Button
var _toast_left: float = 0.0
var _compact: bool = false


func _ready() -> void:
	layer = 10
	_build()
	Game.resources_changed.connect(_refresh)
	Game.priorities_changed.connect(_rebuild_priorities)
	Game.selection_changed.connect(_refresh)
	Game.mission_complete.connect(_on_win)
	Game.toast.connect(_show_toast)
	get_viewport().size_changed.connect(_relayout)
	_refresh()
	_rebuild_priorities()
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

	var top := PanelContainer.new()
	top.name = "TopBar"
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 72
	root.add_child(top)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	top.add_child(top_row)

	var title := Label.new()
	title.text = "ROCKS"
	title.add_theme_font_size_override("font_size", 26)
	top_row.add_child(title)

	_ore_label = _stat_label()
	top_row.add_child(_ore_label)
	_crystal_label = _stat_label()
	top_row.add_child(_crystal_label)
	_goal_label = _stat_label()
	top_row.add_child(_goal_label)
	_select_label = _stat_label()
	top_row.add_child(_select_label)

	_priority_box = VBoxContainer.new()
	_priority_box.name = "PriorityPanel"
	_priority_box.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_priority_box)

	var ptitle := Label.new()
	ptitle.text = "Job priority"
	ptitle.add_theme_font_size_override("font_size", 20)
	_priority_box.add_child(ptitle)

	_priority_rows = VBoxContainer.new()
	_priority_rows.add_theme_constant_override("separation", 8)
	_priority_box.add_child(_priority_rows)

	var tools := HBoxContainer.new()
	tools.name = "TouchTools"
	tools.mouse_filter = Control.MOUSE_FILTER_STOP
	tools.add_theme_constant_override("separation", 10)
	root.add_child(tools)

	tools.add_child(_big_button("Rotate L", func(): rotate_pressed.emit(-1)))
	tools.add_child(_big_button("Rotate R", func(): rotate_pressed.emit(1)))
	_box_btn = _big_button("Box select", _toggle_box)
	tools.add_child(_box_btn)

	_help = Label.new()
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.add_theme_font_size_override("font_size", 14)
	_help.add_theme_color_override("font_color", Palette.BONE)
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_help)

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 20)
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
	var win_title := Label.new()
	win_title.text = "Mission complete"
	win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_title.add_theme_font_size_override("font_size", 32)
	win_box.add_child(win_title)
	var win_body := Label.new()
	win_body.text = "The crew brought the energy crystals home."
	win_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_box.add_child(win_body)
	var restart := _big_button("Play again", func(): restart_pressed.emit())
	win_box.add_child(restart)

	_style_panel(top)
	_style_panel(_win_panel)
	_apply_retro_theme(root)
	_style_priority_panel()


func _stat_label() -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 20)
	return l


func _big_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 52)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b


func _style_panel(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", _panel_box(Palette.BLACK, Palette.ORANGE))


func _panel_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.with_alpha(bg, 0.92)
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _apply_retro_theme(root: Control) -> void:
	_tint_tree(root)


func _tint_tree(node: Node) -> void:
	if node is Label:
		var label := node as Label
		label.add_theme_color_override("font_color", Palette.ORANGE)
	elif node is Button:
		var button := node as Button
		button.add_theme_color_override("font_color", Palette.BLACK)
		button.add_theme_color_override("font_hover_color", Palette.BLACK)
		button.add_theme_color_override("font_pressed_color", Palette.BONE)
		button.add_theme_stylebox_override("normal", _panel_box(Palette.ORANGE, Palette.BONE))
		button.add_theme_stylebox_override("hover", _panel_box(Palette.AMBER, Palette.WHITE))
		button.add_theme_stylebox_override("pressed", _panel_box(Palette.ORANGE_DIM, Palette.ORANGE))
	for child in node.get_children():
		_tint_tree(child)


func _style_priority_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "PriorityChrome"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_box(Palette.BLACK, Palette.ORANGE))
	var root: Control = get_child(0)
	root.add_child(panel)
	root.move_child(panel, _priority_box.get_index())



func _refresh() -> void:
	_ore_label.text = "Ore  %d" % Game.ore
	_crystal_label.text = "Crystals  %d" % Game.crystals
	_goal_label.text = "Goal  %d" % Game.win_crystals
	_select_label.text = "Selected  %d" % Game.selected_count


func _rebuild_priorities() -> void:
	for child in _priority_rows.get_children():
		child.queue_free()
	for i in Game.priorities.size():
		var kind: String = Game.priorities[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var label := Label.new()
		label.text = "%d. %s" % [i + 1, Game.PRIORITY_LABELS.get(kind, kind)]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 18)
		row.add_child(label)
		var up := _big_button("Up", _move_priority.bind(i, -1))
		up.custom_minimum_size = Vector2(64, 48)
		var down := _big_button("Dn", _move_priority.bind(i, 1))
		down.custom_minimum_size = Vector2(64, 48)
		row.add_child(up)
		row.add_child(down)
		_priority_rows.add_child(row)
	_apply_retro_theme(get_child(0))


func _move_priority(index: int, direction: int) -> void:
	Game.move_priority(index, direction)


func _toggle_box() -> void:
	var on := _box_btn.button_pressed if _box_btn.toggle_mode else false
	# Manual toggle
	var now_on := _box_btn.text == "Box select"
	if now_on:
		_box_btn.text = "Boxing…"
		box_select_toggled.emit(true)
		Game.show_toast("Drag a box around miners")
	else:
		_box_btn.text = "Box select"
		box_select_toggled.emit(false)


func _relayout() -> void:
	var size := get_viewport().get_visible_rect().size
	_compact = size.x < 800.0 or size.y > size.x
	var root: Control = get_child(0)
	var top: Control = root.get_node("TopBar")
	top.offset_bottom = 88 if _compact else 72

	var chrome: Control = root.get_node_or_null("PriorityChrome")
	if _compact:
		_priority_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_priority_box.offset_left = 16
		_priority_box.offset_right = -16
		_priority_box.offset_top = -364
		_priority_box.offset_bottom = -108
		if chrome:
			chrome.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			chrome.offset_left = 8
			chrome.offset_right = -8
			chrome.offset_top = -372
			chrome.offset_bottom = -100
		_help.visible = false
	else:
		_priority_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_priority_box.offset_left = -272
		_priority_box.offset_right = -20
		_priority_box.offset_top = 92
		_priority_box.offset_bottom = 312
		if chrome:
			chrome.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			chrome.offset_left = -280
			chrome.offset_right = -12
			chrome.offset_top = 84
			chrome.offset_bottom = 320
		_help.visible = true
		_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_help.offset_left = 12
		_help.offset_top = -148
		_help.offset_right = 620
		_help.offset_bottom = -82
		_help.text = "WASD pan · Q/E rotate · wheel zoom · drag select · right-click dig/move\nRight-click a wall with nobody selected to queue a dig. Direct orders override automation."

	var tools: Control = root.get_node("TouchTools")
	tools.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tools.offset_left = 8
	tools.offset_right = -8
	tools.offset_top = -80
	tools.offset_bottom = -12

	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 96
	_toast.offset_left = -240
	_toast.offset_right = 240
	_toast.offset_bottom = 140

	_win_panel.set_anchors_preset(Control.PRESET_CENTER)
	_win_panel.offset_left = -220
	_win_panel.offset_right = 220
	_win_panel.offset_top = -110
	_win_panel.offset_bottom = 110


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_left = 2.4


func _on_win() -> void:
	_win_panel.visible = true
	Game.show_toast("Mission complete")
