extends PanelContainer

signal operation_requested(action_id: String)
signal delegation_requested(action_id: String)
signal close_requested

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const FAMILY := "growth"
const GROUP_NAMES := {"water": "灌溉与环境", "soil": "土壤与肥料", "harvest": "采收"}

var _nameplate: Label
var _caption: Label
var _note: Label
var _rack: VBoxContainer
var _tray: PlantingTray
var _tools: Dictionary = {}
var _revision := 0
var _seed_picker: OptionButton
var _seed_row: HBoxContainer
var _delegate: OptionButton
var _bench: BoxContainer
var _tool_drawer: VBoxContainer
var _category: OptionButton
var _grouped_tools: Dictionary = {}
var _primary: Button
var _primary_action := ""
var _sow: Button
var _field_state: Dictionary = {}


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plaque(FAMILY, 18, 14))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	var frame := VBoxContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_constant_override("separation", 8)
	scroll.add_child(frame)
	var top := HBoxContainer.new()
	frame.add_child(top)
	_nameplate = UI.label("", 26, UI.ink(FAMILY), true)
	_nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_nameplate)
	var leave := UI.button("收起", false, false, FAMILY)
	leave.custom_minimum_size.y = 44
	leave.pressed.connect(close_requested.emit)
	top.add_child(leave)
	var status := PanelContainer.new()
	status.add_theme_stylebox_override("panel", UI.plate_for(FAMILY, 8, 10, 7, 2))
	frame.add_child(status)
	_caption = UI.label("", 14, UI.ink(FAMILY))
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_child(_caption)
	_seed_row = HBoxContainer.new()
	_seed_row.add_theme_constant_override("separation", 7)
	frame.add_child(_seed_row)
	_seed_picker = _choice(true)
	_seed_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_row.add_child(_seed_picker)
	_sow = UI.button("播种", true, true, FAMILY)
	_sow.custom_minimum_size.y = 44
	UI.label_button(_sow, "seed")
	_sow.pressed.connect(func(): _use(str(_seed_picker.get_selected_metadata())))
	_seed_row.add_child(_sow)
	_primary = UI.button("", false, true, FAMILY)
	_primary.custom_minimum_size.y = 44
	_primary.pressed.connect(func(): _use(_primary_action))
	_seed_row.add_child(_primary)
	_note = UI.label("", 14, UI.accent(FAMILY))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frame.add_child(_note)
	_bench = BoxContainer.new()
	_bench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bench.add_theme_constant_override("separation", 12)
	frame.add_child(_bench)
	_tray = PlantingTray.new()
	_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray.accept_tool = _accept_tool
	_tray.used.connect(_use)
	_bench.add_child(_tray)
	_tool_drawer = VBoxContainer.new()
	_tool_drawer.add_theme_constant_override("separation", 6)
	_bench.add_child(_tool_drawer)
	_category = _choice()
	_category.item_selected.connect(_show_tool_group)
	_tool_drawer.add_child(_category)
	var drawer := ScrollContainer.new()
	drawer.custom_minimum_size.y = 113
	drawer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	drawer.follow_focus = true
	_tool_drawer.add_child(drawer)
	_rack = VBoxContainer.new()
	_rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer.add_child(_rack)
	_delegate = _choice()
	_delegate.item_selected.connect(func(index: int):
		if index > 0:
			delegation_requested.emit(str(_delegate.get_item_metadata(index)))
			_delegate.select(0)
	)
	_tool_drawer.add_child(_delegate)
	resized.connect(_reflow)
	_reflow()
	hide()


func _choice(paper := false) -> OptionButton:
	var button := OptionButton.new()
	button.custom_minimum_size.y = 44
	button.fit_to_longest_item = false
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.skin_button(button, paper, false, FAMILY)
	return button


func _reflow() -> void:
	var narrow := size.x < 630.0
	_bench.vertical = narrow
	_tool_drawer.custom_minimum_size.x = 0.0 if narrow else 232.0
	_tray.custom_minimum_size = Vector2(235, 177) if narrow else Vector2(365, 240)


func configure(title: String, greenhouse: bool, actions: Array) -> void:
	_revision += 1
	_nameplate.text = title
	_tray.greenhouse = greenhouse
	_field_state.clear()
	_tools.clear()
	_grouped_tools.clear()
	_seed_picker.clear()
	_category.clear()
	_delegate.clear()
	_delegate.add_icon_item(UI.icon("partner"), "居民代办")
	for child in _rack.get_children():
		_rack.remove_child(child)
		child.queue_free()
	for action: Array in actions:
		var id: String = action[1]
		_tools[id] = str(action[0])
		_delegate.add_icon_item(UI.icon(_tool_icon(id)), action[0])
		_delegate.set_item_metadata(_delegate.item_count - 1, id)
		if str(action[0]).begins_with("播"):
			_seed_picker.add_icon_item(UI.icon("seed"), str(action[0]).trim_prefix("播种").trim_prefix("播"))
			_seed_picker.set_item_metadata(_seed_picker.item_count - 1, id)
			continue
		var group := _tool_group(id)
		if not _grouped_tools.has(group):
			_grouped_tools[group] = []
		var tool := Tool.new()
		tool.text = action[0]
		tool.custom_minimum_size.y = 44
		tool.ticket = {"owner": get_instance_id(), "revision": _revision, "action": id}
		tool.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tool.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.skin_button(tool, false, false, FAMILY)
		UI.label_button(tool, _tool_icon(id))
		tool.pressed.connect(_use.bind(id))
		_rack.add_child(tool)
		_grouped_tools[group].append(tool)
	for group: String in GROUP_NAMES:
		if _grouped_tools.has(group):
			_category.add_item(GROUP_NAMES[group])
			_category.set_item_metadata(_category.item_count - 1, group)
	_tool_drawer.visible = not _grouped_tools.is_empty()
	_category.select(0)
	_show_tool_group(0)
	_tray.held = ""
	if _seed_picker.item_count > 0:
		_seed_picker.select(0)
	_tray.reset_gesture()
	_refresh_actions()


func _show_tool_group(index: int) -> void:
	if index >= _category.item_count:
		return
	var group: String = _category.get_item_metadata(index)
	for id: String in _grouped_tools:
		for tool: Button in _grouped_tools[id]:
			tool.visible = group == id


func _tool_group(id: String) -> String:
	if id == "farm_harvest":
		return "harvest"
	if id in ["farm_connect_pipe", "farm_water", "farm_drain", "farm_toggle_vents", "farm_toggle_aeration"]:
		return "water"
	return "soil"


func update_reading(caption: String, note: String, state: Dictionary) -> void:
	_caption.text = caption
	_note.text = note
	_note.visible = not note.is_empty()
	if _field_state != state:
		_field_state = state.duplicate()
		_tray.set_plot(state)
		_refresh_actions()


func _refresh_actions() -> void:
	var planted := not str(_field_state.get("crop", "")).is_empty()
	var ripe := planted and float(_field_state.get("growth", 0.0)) >= 1.0
	var water_paddy: bool = _field_state.get("equipment", "") == "rice_paddy"
	var needs_pipe: bool = water_paddy and _field_state.get("irrigation_path", []).is_empty()
	_seed_picker.visible = _seed_picker.item_count > 0 and not planted
	_sow.visible = _seed_picker.visible
	_sow.text = "接种菌棒" if _field_state.get("equipment") == "mushroom_cellar" else "播种"
	_primary_action = ""
	if ripe:
		_primary_action = "farm_harvest"
	elif needs_pipe:
		_primary_action = "farm_connect_pipe"
	elif planted:
		_primary_action = "farm_water"
	_primary.visible = _tools.has(_primary_action)
	if _primary.visible:
		_primary.text = _tools[_primary_action]
		UI.label_button(_primary, _tool_icon(_primary_action))


func _tool_icon(id: String) -> String:
	match id:
		"farm_water": return "water"
		"farm_connect_pipe", "farm_drain", "farm_toggle_aeration", "farm_toggle_vents": return "valve"
		"farm_harvest": return "seed"
		_:
			return "load" if _tool_group(id) == "soil" else "seed"


func _accept_tool(payload: Dictionary) -> bool:
	return payload.get("owner") == get_instance_id() and payload.get("revision") == _revision and _tools.has(payload.get("action"))


func _use(id: String) -> void:
	if visible and _tools.has(id):
		_tray.held = ""
		_tray.queue_redraw()
		operation_requested.emit(id)



class Tool extends Button:
	var ticket: Dictionary

	func _get_drag_data(_point: Vector2) -> Variant:
		var grip := UI.button(text, true, false, "growth")
		grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_drag_preview(grip)
		return ticket


class PlantingTray extends Control:
	signal used(id: String)
	const COPPER := Color("#b78157")
	const PLANK := Color("#957349")
	const STEEL := Color("#8aa8a3")
	const SEED_ZONES := {"farm_toggle_vents": Vector2(0.71, 0.22), "farm_toggle_aeration": Vector2(0.91, 0.57),
		"farm_drain": Vector2(0.93, 0.78), "farm_harvest": Vector2(0.14, 0.80)}
	var greenhouse := false
	var state: Dictionary = {}
	var held := ""
	var accept_tool: Callable
	var _hover := Vector2.INF
	var _turn := ""
	var _turn_start := Vector2.ZERO
	var _turn_distance := 0.0
	var _water_animation := 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(380, 240)
		resized.connect(queue_redraw)
		mouse_exited.connect(_clear_hover)
		set_process(false)

	func reset_gesture() -> void:
		_turn = ""
		_clear_hover()

	func _clear_hover() -> void:
		_hover = Vector2.INF
		queue_redraw()

	func set_plot(plot: Dictionary) -> void:
		if not state.is_empty() and float(plot.get("moisture", 0.0)) > float(state.get("moisture", 0.0)) + 2.0:
			_water_animation = 0.7
			set_process(true)
		state = plot.duplicate()
		queue_redraw()

	func _process(delta: float) -> void:
		_water_animation = maxf(0.0, _water_animation - delta)
		queue_redraw()
		if _water_animation == 0.0:
			set_process(false)

	func _can_drop_data(point: Vector2, data: Variant) -> bool:
		return data is Dictionary and accept_tool.call(data) and _contains_tool_zone(point, data["action"])

	func _drop_data(_point: Vector2, data: Variant) -> void:
		used.emit(data["action"])

	func _contains_tool_zone(point: Vector2, id: String) -> bool:
		if id.begins_with("farm_toggle_"):
			return greenhouse and _at_fitting(point, id)
		if id == "farm_drain":
			return _at_fitting(point, id)
		if id == "farm_harvest" and _at_fitting(point, id):
			return true
		return Geometry2D.is_point_in_polygon(point, _soil_outline())

	func zone_label(id: String) -> String:
		match id:
			"farm_toggle_vents": return "天窗摇柄"
			"farm_toggle_aeration": return "根区供氧阀"
			"farm_drain": return "右下排水口"
			"farm_harvest": return "畦面或采收篮"
		return "畦面"

	func _at_fitting(point: Vector2, id: String) -> bool:
		return point.distance_to(_p(SEED_ZONES[id])) < 30.0

	func _soil_outline() -> PackedVector2Array:
		var outline := PackedVector2Array()
		for p: Vector2 in [Vector2(0.31, 0.33), Vector2(0.69, 0.33), Vector2(0.83, 0.84), Vector2(0.21, 0.84)]:
			outline.append(_p(p))
		return outline

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			_hover = event.position
			if not _turn.is_empty():
				_turn_distance = _hover.distance_to(_turn_start)
			queue_redraw()
			return
		if not held.is_empty() and event.is_action_pressed("ui_accept"):
			used.emit(held)
			accept_event()
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			if not held.is_empty() and _contains_tool_zone(event.position, held):
				used.emit(held)
				accept_event()
				return
			for id: String in ["farm_drain", "farm_toggle_aeration", "farm_toggle_vents"]:
				if _contains_tool_zone(event.position, id):
					_turn = id
					_turn_start = event.position
					_turn_distance = 0.0
					accept_event()
					break
		elif not _turn.is_empty():
			var id := _turn
			_turn = ""
			if _turn_distance >= 18.0:
				used.emit(id)
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var backdrop := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_style_box(UI.plate_for("growth", 21, 0, 0, 2), backdrop)
		_draw_platform()
		if greenhouse:
			_draw_greenhouse()
		_draw_bed()
		_draw_fittings()

	func _p(normalized: Vector2) -> Vector2:
		return normalized * size

	func _draw_platform() -> void:
		for board in range(16):
			var depth := float(board) / 16.0
			var start := _p(Vector2(0.19, 0.28).lerp(Vector2(0.04, 0.92), depth))
			var end := _p(Vector2(0.80, 0.28).lerp(Vector2(0.96, 0.92), depth))
			draw_line(start, end, PLANK.darkened(0.47 + float(board % 3) * 0.04), 12.0, true)
			draw_line(start, end, PLANK.darkened(0.22), 1.0, true)
			draw_circle(start.lerp(end, 0.07), 1.8, STEEL.darkened(0.52))
			draw_circle(start.lerp(end, 0.94), 1.8, STEEL.darkened(0.52))

	func _draw_greenhouse() -> void:
		var open: bool = state.get("vents_open", false)
		var posts := PackedVector2Array([_p(Vector2(0.24, 0.36)), _p(Vector2(0.28, 0.21)), _p(Vector2(0.41, 0.10)),
			_p(Vector2(0.62, 0.10)), _p(Vector2(0.79, 0.22)), _p(Vector2(0.83, 0.47))])
		var glass := posts.duplicate()
		glass.append(_p(Vector2(0.11, 0.64)))
		draw_colored_polygon(glass, Color(0.39, 0.68, 0.62, 0.18))
		draw_polyline(posts, STEEL, 5.0, true)
		draw_line(posts[1], _p(Vector2(0.18, 0.58)), STEEL, 3.0, true)
		draw_line(posts[4], _p(Vector2(0.88, 0.58)), STEEL, 3.0, true)
		draw_line(posts[2], _p(Vector2(0.36, 0.33)), STEEL.darkened(0.20), 3.0, true)
		draw_line(posts[3], _p(Vector2(0.71, 0.34)), STEEL.darkened(0.20), 3.0, true)
		var window := PackedVector2Array([posts[2], posts[3], _p(Vector2(0.71, 0.05 if open else 0.23)), _p(Vector2(0.43, 0.08 if open else 0.23)), posts[2]])
		draw_colored_polygon(window, Color(0.54, 0.87, 0.82, 0.24))
		draw_polyline(window, STEEL.lightened(0.18), 2.0, true)

	func _draw_bed() -> void:
		var soil := _soil_outline()
		var moisture := clampf(float(state.get("moisture", 35.0)) / 100.0, 0.0, 1.0)
		var dirt := Color("#80604b") if state.get("soil_kind") == "fertile" else Color("#a18156")
		dirt = dirt.lerp(Color("#3f3730"), moisture * 0.65)
		var front := PackedVector2Array([soil[3], soil[2], soil[2] + Vector2(0, 19), soil[3] + Vector2(0, 19)])
		draw_colored_polygon(front, PLANK.darkened(0.47))
		draw_line(soil[3] + Vector2(1, 11), soil[2] + Vector2(-1, 11), PLANK.darkened(0.17), 2.0, true)
		draw_colored_polygon(soil, dirt)
		for grain in range(310):
			var shade := fposmod(grain * 0.63811, 1.0)
			var depth := fposmod(grain * 0.38197, 1.0)
			var cross := fposmod(grain * 0.72351, 1.0)
			var speckle := soil[0].lerp(soil[3], depth).lerp(soil[1].lerp(soil[2], depth), cross)
			draw_circle(speckle, 0.62 + shade * 1.2, dirt.lerp(Color("#c9a477") if grain % 3 == 0 else Color("#362d26"), shade * 0.38), true, -1.0, true)
		var growth: float = state.get("growth", 0.0)
		var crop: String = state.get("crop", "")
		for row in range(4):
			var fraction := (row + 1.0) / 5.0
			var first := soil[0].lerp(soil[1], fraction)
			var last := soil[3].lerp(soil[2], fraction)
			draw_line(first, last, dirt.darkened(0.33), 5.0, true)
			draw_line(first + Vector2(3, 0), last + Vector2(6, 0), dirt.lightened(0.22), 1.0, true)
			if not crop.is_empty():
				for spacing in range(5):
					var root := first.lerp(last, (spacing + 0.5) / 5.7)
					_draw_crop(root, crop, growth, spacing)
		var rim := soil.duplicate()
		rim.append(soil[0])
		draw_polyline(rim, PLANK.darkened(0.32), 10.0, true)
		draw_polyline(rim, UI.accent("growth") if _hover.is_finite() and not held.is_empty() and _contains_tool_zone(_hover, held) else PLANK.lightened(0.19), 2.0, true)
		for edge: Vector2 in rim:
			draw_circle(edge, 3.0, STEEL.darkened(0.22), true, -1.0, true)
		if _water_animation > 0.0:
			for drop in range(22):
				var depth := fposmod(drop * 0.337 + _water_animation, 1.0)
				var point := soil[0].lerp(soil[3], depth).lerp(soil[1].lerp(soil[2], depth), fposmod(drop * 0.53, 1.0))
				draw_line(point - Vector2(-3, 14), point, Color(0.61, 0.86, 0.91, _water_animation), 2.0, true)

	func _draw_crop(root: Vector2, crop: String, growth: float, spacing: int) -> void:
		if crop == "mushroom":
			var stem := 4.0 + growth * 12.0
			var cap := root - Vector2(0, stem)
			draw_line(root, cap, Color("#e3c9a6"), 3.4, true)
			draw_set_transform(cap, -0.20, Vector2(1.0, 0.55))
			draw_circle(Vector2.ZERO, 3.0 + growth * 8.0, Color("#bea082"), true, -1.0, true)
			draw_arc(Vector2.ZERO, 2.5 + growth * 7.5, PI, TAU, 19, Color("#f3dac0"), 1.5, true)
			draw_set_transform(Vector2.ZERO)
			return
		if crop == "tree":
			var trunk := 10.0 + growth * 34.0
			draw_line(root, root - Vector2(1, trunk), Color("#b38752"), 2.0 + growth * 2.0, true)
			for branch in range(4):
				var level := float(branch) / 4.0
				var center := root - Vector2(0, trunk * (0.46 + level * 0.5))
				draw_set_transform(center, 0.0, Vector2(0.73, 1.02))
				draw_circle(Vector2.ZERO, (2.0 + 8.0 * growth) * (1.0 - level * 0.43), Color("#80a66c").darkened(level * 0.20), true, -1.0, true)
				draw_set_transform(Vector2.ZERO)
			return
		var height := (5.0 + growth * 23.0) * (0.71 + spacing * 0.10)
		var tip := root - Vector2(2.0, height)
		var leaf := Color("#b6be66") if growth >= 1.0 and crop == "wheat" else Color("#87ad65")
		draw_line(root, tip, leaf.darkened(0.36), 2.5, true)
		for side: float in [-1.0, 1.0]:
			var center := tip + Vector2(side * height * (0.28 if crop == "wheat" else 0.47), -2.0)
			draw_set_transform(center, side * 0.65, Vector2(1.0, 0.52))
			draw_circle(Vector2.ZERO, maxf(1.6, height * 0.20), leaf, true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
			draw_line(tip, center, leaf.lightened(0.22), 1.0, true)
		if crop == "wheat" and growth > 0.5:
			draw_circle(tip - Vector2(0, 3), 3.0, leaf, true, -1.0, true)

	func _draw_fittings() -> void:
		var drain := _p(SEED_ZONES["farm_drain"])
		draw_line(_p(Vector2(0.81, 0.76)), drain, STEEL.darkened(0.38), 11.0, true)
		_wheel("farm_drain", Color("#709f9a"), false)
		var basket := _p(SEED_ZONES["farm_harvest"])
		draw_arc(basket - Vector2(0, 8), 21, PI, TAU, 24, PLANK.lightened(0.33), 4.0, true)
		for stripe in range(7):
			var offset := Vector2(0, float(stripe) * 3.0)
			draw_line(basket + offset + Vector2(-22 + stripe, -4), basket + offset + Vector2(22 - stripe, -4), COPPER.darkened(0.07 + 0.045 * (stripe % 3)), 4.0, true)
		for rib in range(-3, 4):
			draw_line(basket + Vector2(rib * 6, -5), basket + Vector2(rib * 4.5, 15), PLANK.darkened(0.15), 1.5, true)
		if greenhouse:
			var oxygen := _p(SEED_ZONES["farm_toggle_aeration"])
			draw_polyline(PackedVector2Array([oxygen, oxygen - Vector2(0, 38), _p(Vector2(0.75, 0.37))]), STEEL.darkened(0.26), 7.0, true)
			_wheel("farm_toggle_aeration", Color("#80bbb0"), state.get("aeration_on", false))
			_wheel("farm_toggle_vents", COPPER, state.get("vents_open", false))

	func _wheel(id: String, tint: Color, open: bool) -> void:
		var center := _p(SEED_ZONES[id])
		var radius := 14.0
		draw_circle(center, radius + 3, Color("#37362e"), true, -1.0, true)
		draw_arc(center, radius, 0.0, TAU, 32, tint, 3.0, true)
		var turn := _turn_distance * 0.065 if _turn == id else (0.7 if open else 0.0)
		for spoke in range(4):
			var direction := Vector2.from_angle(turn + spoke * TAU / 4.0)
			draw_line(center, center + direction * radius, tint, 2.0, true)
		draw_circle(center, 4, tint.lightened(0.34), true, -1.0, true)
		if _hover.is_finite() and _at_fitting(_hover, id):
			draw_arc(center, radius + 6, 0.0, TAU, 32, UI.accent("growth"), 1.5, true)
