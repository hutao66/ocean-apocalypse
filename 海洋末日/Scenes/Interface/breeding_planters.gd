extends VBoxContainer

signal pot_pressed(index: int)
signal tool_used(index: int, tool: String)

const UI = preload("res://Scenes/Interface/ship_ui.gd")
const POT_COUNT := 2
const PALETTE := "growth"
const RIM := Color("#bd956b")
const SEED_PAPER := Color("#e7d6ae")
const BED := Color("#282c25")
const TOOL_ICONS := {"sample": "inspect", "seed": "seed", "water": "water"}

var _buttons: Array[Button] = []
var _illustrations: Array[Control] = []
var _titles: Array[Label] = []
var _details: Array[Label] = []
var _pot_state: Dictionary = {}
var _active := -1
var _held_tool := ""
var _next_tool := ""
var _tool_buttons := {}
var _next_action: Button
var _stage_note: Label
var _manual_tools: HBoxContainer
var _manual_toggle: Button
const DIRECT_LABELS := {"sample": "放入样品", "seed": "播种试验盆", "water": "浇灌试验盆"}


func _ready() -> void:
	var commands := HBoxContainer.new()
	add_child(commands)
	_next_action = UI.button("", true, true, PALETTE)
	_next_action.custom_minimum_size.y = 44
	_next_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_action.pressed.connect(func(): _use_tool(_next_tool, 1))
	commands.add_child(_next_action)
	_manual_toggle = UI.button("工具", false, false, PALETTE)
	_manual_toggle.custom_minimum_size.y = 44
	_manual_toggle.toggle_mode = true
	_manual_toggle.toggled.connect(func(active: bool):
		_manual_tools.visible = active
		if not active:
			_held_tool = ""
			_refresh_tools()
	)
	commands.add_child(_manual_toggle)
	_stage_note = UI.label("", 14, UI.accent(PALETTE))
	_stage_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_stage_note)
	_manual_tools = HBoxContainer.new()
	_manual_tools.add_theme_constant_override("separation", 5)
	for spec in [["sample", "样品夹"], ["seed", "种子袋"], ["water", "量水杯"]]:
		var ticket := ToolTicket.new()
		ticket.tool = spec[0]
		ticket.station = get_instance_id()
		ticket.tool_name = spec[1]
		ticket.text = ticket.tool_name
		ticket.custom_minimum_size.y = 44
		ticket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ticket.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ticket.tooltip_text = "拖到试验盆，或先拿起工具再点击盆。"
		_skin_tool(ticket, ticket.tool == _next_tool)
		ticket.pressed.connect(_take_tool.bind(ticket.tool))
		_tool_buttons[ticket.tool] = ticket
		_manual_tools.add_child(ticket)
	var bench := PanelContainer.new()
	bench.add_theme_stylebox_override("panel", UI.plate(BED, RIM, 4, 12, 8))
	add_child(bench)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bench.add_child(row)
	for index in range(POT_COUNT):
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(115, 205)
		button.pressed.connect(_on_pot_pressed.bind(index))
		row.add_child(button)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(column)
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.offset_left = 8.0
		column.offset_right = -8.0
		column.offset_top = 5.0
		var figure := PotIllustration.new()
		figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figure.custom_minimum_size.y = 149.0
		column.add_child(figure)
		var title_label := UI.label("", 15, UI.ink(PALETTE), true)
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title_label)
		var detail_label := UI.label("", 13, UI.ink(PALETTE))
		detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(detail_label)
		_buttons.append(button)
		_illustrations.append(figure)
		_titles.append(title_label)
		_details.append(detail_label)
		if index == 1:
			var target := PotDropZone.new()
			target.station = get_instance_id()
			target.mouse_filter = Control.MOUSE_FILTER_PASS
			target.tool_received.connect(_use_tool.bind(index))
			button.add_child(target)
			target.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_refresh(index)
		_skin_pot(index)
	add_child(_manual_tools)
	_manual_tools.visible = not (DisplayServer.is_touchscreen_available() or "--touch-ui" in OS.get_cmdline_user_args())
	_manual_toggle.set_pressed_no_signal(_manual_tools.visible)
	_refresh_tools()


func set_pot(index: int, title: String, detail: String, progress: float = 0.0, growing: bool = false) -> void:
	if index < 0 or index >= POT_COUNT:
		return
	var state := {"title": title, "detail": detail, "progress": clampf(progress, 0.0, 1.0), "growing": growing}
	if _pot_state.get(index, {}) == state:
		return
	_pot_state[index] = state
	if index < _buttons.size():
		_refresh(index)


func set_active(index: int) -> void:
	if index < -1 or index >= POT_COUNT or index == _active:
		return
	_active = index
	for pot_index in range(_buttons.size()):
		_skin_pot(pot_index)
		_refresh(pot_index)

func _skin_pot(index: int) -> void:
	var selected := index == _active
	var button := _buttons[index]
	var well := Color("#4b4d38") if selected else Color("#35392f")
	button.add_theme_stylebox_override("normal", UI.plate(well, RIM if selected else RIM.darkened(0.34), 4, 9, 6))
	button.add_theme_stylebox_override("hover", UI.plate(well.lightened(0.11), RIM, 4, 9, 6))
	button.add_theme_stylebox_override("pressed", UI.plate(well.darkened(0.14), RIM.lightened(0.18), 4, 9, 6))
	var focus := UI.plate(Color.TRANSPARENT, SEED_PAPER, 4)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	var foreground := UI.ink(PALETTE)
	_titles[index].add_theme_color_override("font_color", foreground)
	_details[index].add_theme_color_override("font_color", foreground)

func _on_pot_pressed(index: int) -> void:
	set_active(index)
	pot_pressed.emit(index)
	if not _held_tool.is_empty():
		_use_tool(_held_tool, index)

func _take_tool(tool: String) -> void:
	_held_tool = tool
	_refresh_tools()

func set_next_tool(tool: String) -> void:
	if tool == _next_tool:
		return
	_next_tool = tool
	_refresh_tools()

func _refresh_tools() -> void:
	_next_action.visible = not _next_tool.is_empty()
	if _next_action.visible:
		_next_action.text = DIRECT_LABELS[_next_tool]
		UI.label_button(_next_action, TOOL_ICONS[_next_tool])
	_stage_note.text = "培育进度见试验盆。" if _next_tool.is_empty() else "取样、播种、浇水依次在试验盆进行。"
	for id: String in _tool_buttons:
		var ticket: ToolTicket = _tool_buttons[id]
		var held := id == _held_tool
		ticket.text = ticket.tool_name + " · 已拿起" if held else ticket.tool_name
		_skin_tool(ticket, held or (_held_tool.is_empty() and id == _next_tool))

func _skin_tool(ticket: ToolTicket, active: bool) -> void:
	UI.skin_button(ticket, true, active, PALETTE)
	UI.label_button(ticket, TOOL_ICONS[ticket.tool])
	var fill := SEED_PAPER if active else SEED_PAPER.darkened(0.14)
	ticket.add_theme_stylebox_override("normal", UI.plate(fill, RIM.lightened(0.15) if active else RIM.darkened(0.20), 3, 12, 6))
	ticket.add_theme_stylebox_override("hover", UI.plate(fill.lightened(0.10), RIM, 3, 12, 6))
	ticket.add_theme_stylebox_override("pressed", UI.plate(fill.darkened(0.08), RIM, 3, 12, 6))

func _use_tool(tool: String, index: int) -> void:
	_held_tool = ""
	set_active(index)
	_refresh_tools()
	tool_used.emit(index, tool)


func _refresh(index: int) -> void:
	var state: Dictionary = _pot_state.get(index, {})
	var active := index == _active
	var title: String = state.get("title", "对照盆" if index == 0 else "试验盆")
	var detail: String = state.get("detail", "空盆")
	_titles[index].text = title
	_details[index].text = detail
	_buttons[index].tooltip_text = "%s · %s" % [title, detail]
	var figure := _illustrations[index] as PotIllustration
	figure.is_reference = index == 0
	figure.render(float(state.get("progress", 0.0)), bool(state.get("growing", false)), active)


class PotIllustration extends Control:
	var is_reference := false
	var _growth := 0.0
	var _has_seed := false
	var _active := false

	func render(growth: float, has_seed: bool, active: bool) -> void:
		_growth = growth
		_has_seed = has_seed
		_active = active
		queue_redraw()

	func _draw() -> void:
		var lip := size.y - 15.0
		for board in range(5):
			var edge := Vector2(10 + (4 - board) * 7.0, lip + 8 - board * 7.0)
			draw_line(edge, Vector2(size.x - edge.x, edge.y), RIM.darkened(0.53 + (board % 2) * 0.08), 7.0, true)
			draw_line(edge - Vector2(0, 3), Vector2(size.x - edge.x, edge.y - 3), RIM.darkened(0.4), 1.0, true)
		draw_set_transform(Vector2(size.x * 0.5, 96.0), 0.0, Vector2.ONE * 2.48)
		var origin := Vector2.ZERO
		var seed_paper := UI.accent(PALETTE)
		var soil := UI.surface(PALETTE, 2)
		var clay := Color("#79998d") if is_reference else Color("#b28e65")
		if _active:
			clay = clay.lightened(0.12)
		_pot_ellipse(origin + Vector2(2, 21), Vector2(28, 6), Color(soil, 0.75))
		var pot := PackedVector2Array([Vector2(-21, 1), Vector2(21, 1), Vector2(17, 15), Vector2(14, 20),
			Vector2(0, 22), Vector2(-14, 20), Vector2(-17, 15), Vector2(-21, 1)])
		draw_colored_polygon(pot, clay)
		draw_colored_polygon(PackedVector2Array([Vector2(7, 3), pot[1], pot[2], pot[3], pot[4], Vector2(7, 18)]), clay.darkened(0.23))
		draw_polyline(pot, clay.darkened(0.43), 1.2, true)
		for rib in range(-3, 4):
			var offset := float(rib)
			draw_line(Vector2(offset * 4.5, 6.0), Vector2(offset * 3.7, 17.0), clay.darkened(0.14), 0.85, true)
		_pot_ellipse(origin, Vector2(22, 5), clay.lightened(0.23))
		_pot_ellipse(origin, Vector2(18.5, 3.7), Color("#49392d"))
		for grit in range(34):
			var x := fposmod(grit * 0.617, 1.0) * 34.0 - 17.0
			var y := (fposmod(grit * 0.721, 1.0) * 5.0 - 2.5) * sqrt(1.0 - x * x / 324.0)
			draw_circle(Vector2(x, y), 0.32, Color("#8c7355"), true, -1.0, true)
		draw_style_box(UI.plate(seed_paper.darkened(0.11), clay.darkened(0.35), 2), Rect2(Vector2(-5, 9), Vector2(10, 7)))
		draw_line(Vector2(-2, 12), Vector2(2, 12), clay.darkened(0.40), 0.8, true)
		if _has_seed:
			var sprout_tip := origin + Vector2(0, -7.0 - _growth * 17.0)
			var stalk := Color("#add48b") if _active else UI.SUCCESS
			draw_line(origin + Vector2(0, 1), sprout_tip, stalk, 1.7, true)
			var plant_tint := Color("#c1d5a1") if _active else UI.SUCCESS
			if _growth >= 1.0:
				plant_tint = UI.WARNING
			for direction: float in [-1.0, 1.0]:
				var leaf := PackedVector2Array([sprout_tip, sprout_tip + Vector2(5.0 * direction, -5.0), sprout_tip + Vector2(14.5 * direction, -5.4), sprout_tip + Vector2(11.5 * direction, 1.3), sprout_tip + Vector2(5.5 * direction, 3.8)])
				draw_colored_polygon(leaf, plant_tint)
				draw_line(sprout_tip, sprout_tip + Vector2(10.0 * direction, -2.8), plant_tint.darkened(0.27), 0.7, true)
			draw_line(origin + Vector2(-19, 25), origin + Vector2(19, 25), soil, 2.0, true)
			if _growth > 0.0:
				draw_line(origin + Vector2(-19, 25), origin + Vector2(-19.0 + 38.0 * _growth, 25), plant_tint, 2.0, true)

	func _pot_ellipse(center: Vector2, radius: Vector2, tint: Color) -> void:
		var outline := PackedVector2Array()
		for index in range(32):
			var angle := float(index) * TAU / 32.0
			outline.append(center + Vector2.from_angle(angle) * radius)
		draw_colored_polygon(outline, tint)


class ToolTicket extends Button:
	var station := 0
	var tool := ""
	var tool_name := ""

	func _get_drag_data(_position: Vector2) -> Variant:
		var label := UI.label(tool_name, 16, UI.surface(PALETTE, 2))
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", UI.plate(UI.PAPER.lerp(UI.accent(PALETTE), 0.25), UI.accent(PALETTE), 12))
		var contents := HBoxContainer.new()
		var emblem := TextureRect.new()
		emblem.texture = UI.icon(TOOL_ICONS[tool])
		emblem.modulate = UI.surface(PALETTE, 2)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contents.add_child(emblem)
		contents.add_child(label)
		tag.add_child(contents)
		set_drag_preview(tag)
		return {"station":station, "tool":tool}


class PotDropZone extends Control:
	signal tool_received(tool: String)
	var station := 0

	func _has_point(point: Vector2) -> bool:
		var relative := (point - Vector2(size.x * 0.5, 101.0)) / Vector2(67.0, 51.0)
		return relative.length_squared() < 1.0

	func _can_drop_data(_point: Vector2, payload: Variant) -> bool:
		return payload is Dictionary and payload.get("station", 0) == station and TOOL_ICONS.has(payload.get("tool", ""))

	func _drop_data(_point: Vector2, payload: Variant) -> void:
		if _can_drop_data(_point, payload):
			tool_received.emit(payload["tool"])
