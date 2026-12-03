extends PanelContainer

signal delegation_requested(action_id: String)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Records := preload("res://Simulation/Exploration/expedition_simulation.gd")
const Handle := preload("res://Scenes/Interface/workstation_handle.gd")
const ACTIONS := {
	"archive": ["谱系档案", "load"], "insulation": ["隔热内衬", "repair"],
	"provisions": ["水和饲粮", "bowl"], "care": ["移动接收箱", "partner"],
}

var _world
var _locker
var _species: OptionButton
var _tool: Ticket
var _handle: Button
var _chamber: Chamber
var _reading: Label
var _shown_stage := ""
var _delegate: Button
var _bench: BoxContainer
var _rack: VBoxContainer
var _direct: Button
var _step: Label
const STEP_LABELS := {
	"archive": "装入档案", "insulation": "安装内衬", "provisions": "交接照料物资",
	"latch": "锁紧舱门", "care": "交接幼体",
}


func _ready() -> void:
	theme = UI.main_theme()
	add_theme_stylebox_override("panel", UI.plaque("companions", 20, 16))
	var page := ScrollContainer.new()
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(page)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 10)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(frame)
	var header := HBoxContainer.new()
	frame.add_child(header)
	var title := UI.label("古生物复育舱", 27, UI.IVORY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UI.button("收起", false, false, "companions")
	close.custom_minimum_size.y = 44
	close.pressed.connect(hide)
	header.add_child(close)
	var status := PanelContainer.new()
	status.add_theme_stylebox_override("panel", UI.plate_for("companions", 8, 10, 8, 2))
	frame.add_child(status)
	var report := VBoxContainer.new()
	status.add_child(report)
	_step = UI.label("", 15, UI.accent("companions"), true)
	_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report.add_child(_step)
	_reading = UI.label("", 14, UI.ink("companions"))
	_reading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report.add_child(_reading)
	_bench = BoxContainer.new()
	_bench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bench.add_theme_constant_override("separation", 13)
	frame.add_child(_bench)
	_chamber = Chamber.new()
	_chamber.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chamber.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chamber.acted.connect(_operate)
	_bench.add_child(_chamber)
	_rack = VBoxContainer.new()
	_rack.add_theme_constant_override("separation", 6)
	_bench.add_child(_rack)
	_species = OptionButton.new()
	_species.custom_minimum_size.y = 44
	_species.fit_to_longest_item = false
	_species.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.skin_button(_species, true, false, "companions")
	_species.item_selected.connect(_select)
	_rack.add_child(_species)
	_direct = UI.button("", false, true, "companions")
	_direct.custom_minimum_size.y = 44
	_direct.pressed.connect(func(): _operate(_shown_stage))
	_rack.add_child(_direct)
	_tool = Ticket.new()
	_tool.owner_id = get_instance_id()
	_tool.custom_minimum_size.y = 44
	UI.skin_button(_tool, false, false, "companions")
	_tool.pressed.connect(_hold)
	_rack.add_child(_tool)
	_handle = Handle.new()
	_handle.text = "下扳锁柄"
	_handle.custom_minimum_size.y = 44
	_handle.tooltip_text = "按住向下扳。键盘可用 Enter。"
	UI.skin_button(_handle, false, false, "companions")
	UI.label_button(_handle, "valve")
	_handle.pressed.connect(_operate.bind("latch"))
	_rack.add_child(_handle)
	_delegate = UI.button("居民代办", false, false, "companions")
	_delegate.custom_minimum_size.y = 44
	UI.label_button(_delegate, "partner")
	_delegate.pressed.connect(func(): delegation_requested.emit(_shown_stage))
	_rack.add_child(_delegate)
	resized.connect(_reflow)
	_reflow()
	hide()


func _reflow() -> void:
	var narrow := size.x < 640.0
	_bench.vertical = narrow
	_bench.move_child(_rack, 0 if narrow else 1)
	_rack.custom_minimum_size.x = 0.0 if narrow else 215.0
	_chamber.custom_minimum_size = Vector2(246, 190) if narrow else Vector2(370, 234)


func open(world, locker, entries: Array) -> void:
	_world = world
	_locker = locker
	_species.clear()
	var keys: Array[String] = []
	for entry: Dictionary in entries:
		var id: String = entry["id"]
		if id in _locker.SPECIES_ARCHIVES:
			keys.append(id)
			var archive: String = _locker.archive_for(id)
			var hint := "已归档" if world.expedition.discoveries.has(archive) else "待回收"
			_species.add_icon_item(UI.icon("partner"), "%s · %s" % [entry["name"], hint])
			_species.set_item_metadata(_species.item_count - 1, id)
	_locker.configure_species(keys)
	var index := keys.find(str(_locker.selected))
	if index >= 0:
		_species.select(index)
	elif not str(_locker.selected).is_empty():
		_species.add_icon_item(UI.icon("partner"), "旧档案 · " + str(_locker.selected))
		_species.set_item_metadata(_species.item_count - 1, _locker.selected)
		_species.select(_species.item_count - 1)
	elif not keys.is_empty():
		_species.select(0)
		_locker.set_species(keys[0])
	_shown_stage = ""
	_chamber.owner_id = get_instance_id()
	_chamber.reset_control()
	show()
	refresh()


func _select(index: int) -> void:
	_locker.set_species(str(_species.get_item_metadata(index)))
	refresh()


func _hold() -> void:
	_chamber.held = _tool.action
	_chamber.queue_redraw()
	_chamber.grab_focus()


func _operate(action: String) -> void:
	if not visible or _locker == null:
		return
	_locker.operate(action, _world)
	_chamber.held = ""
	refresh()


func refresh() -> void:
	if not visible or _locker == null:
		return
	var phase: String = _locker.stage
	var report: PackedStringArray = _locker.report().split("\n", true, 1)
	_step.text = report[0]
	_reading.text = report[1] if report.size() > 1 else ""
	if phase == "archive" and not str(_locker.selected).is_empty():
		var archive_id: String = _locker.archive_for(_locker.selected)
		_reading.text = Records.FIELD_RECORDS[archive_id] + ("在档案柜" if _world.expedition.discoveries.has(archive_id) else "待从海图对应航点带回")
	_chamber.cycles = _locker._cycles
	_chamber.set_process(phase == "running" and not str(_locker.status).begins_with("设备待机"))
	if phase != _shown_stage:
		_shown_stage = phase
		_chamber.phase = phase
		_chamber.held = ""
		_tool.visible = ACTIONS.has(phase)
		_handle.visible = phase == "latch"
		_delegate.visible = phase != "running"
		_direct.visible = STEP_LABELS.has(phase)
		if _direct.visible:
			_direct.text = STEP_LABELS[phase]
			UI.label_button(_direct, "valve" if phase == "latch" else ACTIONS[phase][1])
		_species.disabled = phase != "archive"
		if _tool.visible:
			_tool.text = ACTIONS[phase][0]
			_tool.action = phase
			_tool.tooltip_text = "拖到舱体中亮起的部件。"
			UI.label_button(_tool, ACTIONS[phase][1])
		_chamber.queue_redraw()


class Ticket extends Button:
	var action := ""
	var owner_id := 0

	func _get_drag_data(_point: Vector2) -> Variant:
		var preview := UI.button(text, true, false, "companions")
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return {"owner": owner_id, "action": action}


class Chamber extends Control:
	signal acted(action: String)
	const STEEL := Color("#87a3a5")
	const BRASS := Color("#b59b75")
	const COAT := Color("#28514d")
	const ZONES := {"archive": Vector2(0.75, 0.31), "insulation": Vector2(0.40, 0.46),
		"provisions": Vector2(0.77, 0.59), "latch": Vector2(0.55, 0.51), "care": Vector2(0.78, 0.80)}
	var phase := ""
	var held := ""
	var owner_id := 0
	var cycles := 0
	var _drag_start := Vector2.INF
	var _stroke := 0.0
	var _time := 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(370, 280)
		resized.connect(queue_redraw)
		mouse_exited.connect(reset_control)
		set_process(false)

	func reset_control() -> void:
		_drag_start = Vector2.INF
		_stroke = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_time = fposmod(_time + delta, 100.0)
			queue_redraw()

	func _can_drop_data(point: Vector2, payload: Variant) -> bool:
		return payload is Dictionary and payload.get("owner") == owner_id and payload.get("action") == phase and _active_area(point)

	func _drop_data(_point: Vector2, payload: Variant) -> void:
		acted.emit(payload["action"])

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and _drag_start.is_finite():
			_stroke = clampf((event.position.y - _drag_start.y) / 32.0, 0.0, 1.0)
			queue_redraw()
			accept_event()
			return
		if not held.is_empty() and (event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _active_area(event.position))):
			acted.emit(held)
			accept_event()
			return
		if phase != "latch" or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed and _active_area(event.position):
			_drag_start = event.position
			accept_event()
		elif not event.pressed and _drag_start.is_finite():
			var locked := _stroke >= 1.0
			reset_control()
			if locked:
				acted.emit("latch")
			accept_event()

	func _active_area(point: Vector2) -> bool:
		var center: Vector2 = size * ZONES.get(phase, Vector2.INF)
		if phase == "insulation":
			return point.distance_to(center) < _radius() * 0.82
		return (point - center).abs().x < 42.0 and (point - center).abs().y < 25.0

	func _radius() -> float:
		return minf(size.x * 0.19, size.y * 0.31)

	func _draw() -> void:
		draw_style_box(UI.plate_for("companions", 24, 0, 0, 2), Rect2(Vector2(2, 2), size - Vector2(4, 4)))
		var center: Vector2 = size * ZONES["insulation"]
		var radius := _radius()
		var skid := size * Vector2(0.53, 0.87)
		draw_line(skid - Vector2(size.x * 0.41, 0), skid + Vector2(size.x * 0.36, 0), Color("#342726"), 22.0, true)
		draw_line(skid - Vector2(size.x * 0.39, 8), skid + Vector2(size.x * 0.33, 8), BRASS.darkened(0.4), 3.0, true)
		var cabinet := Rect2(size * Vector2(0.51, 0.18), size * Vector2(0.35, 0.55))
		draw_style_box(UI.plate(COAT.darkened(0.25), STEEL.darkened(0.4), 17), cabinet)
		for slat in range(8):
			var top := cabinet.position + Vector2(10 + slat * 5, 15)
			draw_line(top, top + Vector2(0, cabinet.size.y - 29), COAT.darkened(0.40), 2.0, true)
		_draw_shell(center, radius)
		_draw_panel()
		_draw_tray()
		if ZONES.has(phase):
			var target: Vector2 = size * ZONES[phase]
			var outline := radius * 0.84 if phase == "insulation" else (32.0 if phase != "latch" else 23.0)
			draw_arc(target, outline, -2.4, -1.2, 14, UI.SIGNAL_ORANGE, 2.0, true)
			draw_arc(target, outline, 0.73, 1.91, 14, UI.SIGNAL_ORANGE, 2.0, true)

	func _draw_shell(center: Vector2, radius: float) -> void:
		for index in range(8, -1, -1):
			var step := float(index) / 8.0
			draw_circle(center + Vector2(step * 68, -step * 9), radius * (1.0 - step * 0.11), COAT.lightened(step * 0.42), true, -1.0, true)
		draw_circle(center, radius + 5, COAT.darkened(0.48), true, -1.0, true)
		draw_circle(center, radius, BRASS.darkened(0.28), true, -1.0, true)
		draw_circle(center, radius - 8, Color("#1b2f34"), true, -1.0, true)
		draw_circle(center, radius - 14, STEEL.darkened(0.5), true, -1.0, true)
		draw_arc(center, radius - 15, PI * 1.05, TAU * 0.84, 42, STEEL, 4.0, true)
		for index in range(12):
			var bolt := Vector2.from_angle(TAU * index / 12.0) * (radius - 4)
			draw_circle(center + bolt, 3.1, COAT.darkened(0.60), true, -1.0, true)
			draw_line(center + bolt - Vector2(2, 0), center + bolt + Vector2(2, 0), BRASS, 1.0, true)
		for side: float in [-1.0, 1.0]:
			var arm := center + Vector2(-radius * 0.88, side * radius * 0.42)
			draw_line(arm - Vector2(12, 0), arm + Vector2(7, 0), BRASS.darkened(0.25), 12.0, true)
			draw_circle(arm - Vector2(8, 0), 4.0, STEEL, true, -1.0, true)
		var window := center + Vector2(0, -radius * 0.02)
		draw_set_transform(window, 0, Vector2(1.0, 0.71))
		draw_circle(Vector2.ZERO, radius * 0.58, COAT.darkened(0.73), true, -1.0, true)
		draw_circle(Vector2.ZERO, radius * 0.52, Color("#42665d"), true, -1.0, true)
		draw_arc(Vector2.ZERO, radius * 0.45, PI * 1.04, PI * 1.71, 20, Color("#a2cac0"), 3.0, true)
		if phase in ["running", "care"]:
			var glow := Color("#a7d5b6").lerp(Color("#b7a57e"), (sin(_time * 3.0) + 1.0) * 0.22)
			draw_circle(Vector2(0, 5), radius * 0.29, Color(glow, 0.15), true, -1.0, true)
			draw_circle(Vector2(0, 5), radius * 0.21, Color(glow, 0.47), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		var grip: Vector2 = size * ZONES["latch"]
		var turn := _stroke if phase == "latch" else (1.0 if phase == "running" or phase == "care" else 0.0)
		draw_circle(grip, 12.0, COAT.darkened(0.68), true, -1.0, true)
		var handle := grip + Vector2.from_angle(-0.9 + turn * 2.2) * 32.0
		draw_line(grip, handle, BRASS.darkened(0.28), 8.0, true)
		draw_circle(handle, 9.0, Color("#c17d59"), true, -1.0, true)
		draw_circle(handle - Vector2(1.5, 2), 4.0, Color("#df9c6f"), true, -1.0, true)

	func _draw_panel() -> void:
		var slot: Vector2 = size * ZONES["archive"]
		draw_style_box(UI.plate(Color("#1c272a"), STEEL, 9), Rect2(slot - Vector2(41, 18), Vector2(82, 36)))
		draw_line(slot - Vector2(32, 3), slot + Vector2(32, -3), STEEL.darkened(0.42), 7.0, true)
		draw_line(slot - Vector2(29, 3), slot + Vector2(29, -3), Color("#0c1419"), 4.0, true)
		for light in range(6):
			var lamp := slot + Vector2((light - 2.5) * 11, 10)
			draw_circle(lamp, 2.9, Color("#a7c594") if light < cycles else Color("#475650"), true, -1.0, true)
		var feed: Vector2 = size * ZONES["provisions"]
		draw_style_box(UI.plate(BRASS.darkened(0.55), STEEL.darkened(0.38), 13), Rect2(feed - Vector2(35, 14), Vector2(70, 30)))
		for port in range(2):
			var fitting := feed + Vector2((port - 0.5) * 28.0, 2)
			draw_circle(fitting, 9.0, BRASS, true, -1.0, true)
			draw_circle(fitting, 5.0, COAT.darkened(0.58), true, -1.0, true)

	func _draw_tray() -> void:
		var bin_center: Vector2 = size * ZONES["care"]
		var bin := PackedVector2Array([bin_center + Vector2(-43, -17), bin_center + Vector2(30, -23),
			bin_center + Vector2(53, -1), bin_center + Vector2(39, 26), bin_center + Vector2(-33, 30), bin_center + Vector2(-43, -17)])
		draw_colored_polygon(bin, Color("#806751"))
		draw_line(bin[0], bin[1], BRASS.lightened(0.21), 4.0, true)
		draw_line(bin[0], bin[2], BRASS.darkened(0.09), 3.0, true)
		draw_line(bin[4], bin[3], BRASS.darkened(0.24), 4.0, true)
		for slat in range(6):
			var x := bin_center.x + (slat - 2.5) * 12.0
			draw_line(Vector2(x, bin_center.y + 2), Vector2(x - 3, bin_center.y + 23), Color("#3c3130"), 3.0, true)
