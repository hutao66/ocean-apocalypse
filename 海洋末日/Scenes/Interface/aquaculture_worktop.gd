extends PanelContainer

signal operation_requested(action_id: String)
signal close_requested

const UI = preload("res://Scenes/Interface/ship_ui.gd")
const TankView = preload("res://Scenes/Interface/aquaculture_tank_view.gd")
const PALETTE := "water"
const SPECIES := {"fish_pen": "mackerel", "shrimp_pen": "shrimp", "eel_tank": "eel", "seaweed_rack": "seaweed"}

var _tools: VBoxContainer
var _title: Label
var _caption: Label
var _note: Label
var _instruction: Label
var _tank: TankView
var _buttons: Dictionary = {}
var _actions: Dictionary = {}
var _pen_state: Dictionary = {}
var _held_action := ""
var _revision := 0
var _delegate: OptionButton
var _bench: BoxContainer
var _tool_tray: PanelContainer
var _tool_group: Label
var _primary_action := ""
var _held_toggle: CheckButton
var _close_button: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plaque(PALETTE, 19, 15))
	var page := ScrollContainer.new()
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(page)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	_title = UI.label("养殖操作台", 24, UI.ink(PALETTE), true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_title)
	_close_button = UI.button("收起", false, false, PALETTE)
	_close_button.custom_minimum_size.y = 44
	_close_button.pressed.connect(_close)
	header.add_child(_close_button)
	var status := PanelContainer.new()
	status.add_theme_stylebox_override("panel", UI.plate_for(PALETTE, 8, 10, 8, 2))
	body.add_child(status)
	_caption = UI.label("", 15, UI.ink(PALETTE))
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_child(_caption)
	_note = UI.label("", 14, UI.accent(PALETTE))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_note)
	_bench = BoxContainer.new()
	_bench.add_theme_constant_override("separation", 11)
	_bench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_bench)
	_tool_tray = PanelContainer.new()
	_tool_tray.add_theme_stylebox_override("panel", UI.plate_for(PALETTE, 12, 8, 8, 2))
	_bench.add_child(_tool_tray)
	var operations := VBoxContainer.new()
	operations.add_theme_constant_override("separation", 6)
	_tool_tray.add_child(operations)
	_tools = VBoxContainer.new()
	_tools.add_theme_constant_override("separation", 4)
	operations.add_child(_tools)
	_tool_group = UI.label("饲养与维护", 13, UI.accent(PALETTE), true)
	_tools.add_child(_tool_group)
	_delegate = OptionButton.new()
	_delegate.custom_minimum_size.y = 44
	_delegate.fit_to_longest_item = false
	_delegate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.skin_button(_delegate, false, false, PALETTE)
	operations.add_child(_delegate)
	_held_toggle = CheckButton.new()
	_held_toggle.text = "使用舱体部件"
	_held_toggle.custom_minimum_size.y = 44
	_held_toggle.toggled.connect(func(_enabled: bool): _hold_tool(""))
	operations.add_child(_held_toggle)
	var tank_column := VBoxContainer.new()
	tank_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bench.add_child(tank_column)
	_tank = TankView.new()
	_tank.custom_minimum_size = Vector2(405, 255)
	_tank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tank.accepts = _accepts
	_tank.part_pressed.connect(_zone_pressed)
	_tank.tool_dropped.connect(_drop_tool)
	tank_column.add_child(_tank)
	_instruction = UI.label("", 14, UI.ink(PALETTE))
	_instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tank_column.add_child(_instruction)
	resized.connect(_reflow)
	_reflow()
	visibility_changed.connect(_visibility_changed)
	hide()


func _reflow() -> void:
	var narrow := size.x < 625.0
	_bench.vertical = narrow
	_tool_tray.custom_minimum_size.x = 0.0 if narrow else 218.0
	_tank.custom_minimum_size = Vector2(260, 178) if narrow else Vector2(364, 238)


func configure(area: String, title: String, actions: Array) -> void:
	_revision += 1
	_title.text = title
	_actions.clear()
	_buttons.clear()
	_pen_state = {}
	for child in _tools.get_children():
		if child == _tool_group:
			continue
		_tools.remove_child(child)
		child.queue_free()
	var used_zones: Array[String] = []
	for entry: Array in actions:
		if entry.size() < 2:
			continue
		var action: String = entry[1]
		var appearance := _action_appearance(action)
		var zone: String = appearance[0]
		_actions[action] = {"zone": zone, "label": entry[0], "icon": appearance[1], "hint": str(entry[2]) if entry.size() > 2 else ""}
		if zone not in used_zones:
			used_zones.append(zone)
		var tool := ToolButton.new()
		tool.text = entry[0]
		tool.custom_minimum_size.y = 44
		tool.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tool.add_theme_font_size_override("font_size", 14)
		tool.add_theme_constant_override("icon_max_width", 22)
		tool.add_theme_constant_override("h_separation", 9)
		tool.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tool.tooltip_text = str(entry[2]) if entry.size() > 2 else ""
		tool.action_id = action
		tool.manager = self
		tool.pressed.connect(_choose_tool.bind(action))
		tool.focus_entered.connect(_show_action_hint.bind(action))
		_tools.add_child(tool)
		_buttons[action] = tool
	_tank.configure(SPECIES.get(area, ""), used_zones)
	_held_toggle.set_pressed_no_signal(false)
	update_reading("", "")
	_update_primary()
	show()

func set_delegation(callback: Callable) -> void:
	_delegate.clear()
	_delegate.add_icon_item(UI.icon("partner"), "居民代办")
	for action: String in _actions:
		_delegate.add_icon_item(UI.icon("gear"), _actions[action]["label"])
		_delegate.set_item_metadata(_delegate.item_count - 1, action)
	if not _delegate.has_meta("delegate_bound"):
		_delegate.set_meta("delegate_bound", true)
		_delegate.item_selected.connect(func(index: int):
			if index > 0:
				var assign: Callable = _delegate.get_meta("assign")
				assign.call(_delegate.get_item_metadata(index))
				_delegate.select(0)
		)
	_delegate.set_meta("assign", callback)

func update_reading(caption: String, note: String) -> void:
	_caption.text = caption
	_caption.visible = not caption.is_empty()
	_note.text = note
	_note.visible = not note.is_empty()


func set_pen_state(state: Dictionary) -> void:
	if state != _pen_state:
		_pen_state = state.duplicate()
		_tank.read_state(_pen_state)
		_update_primary()


func _update_primary() -> void:
	var zone := "stock" if int(_pen_state.get("count", 0)) == 0 else "feed"
	if zone == "feed" and int(_pen_state.get("rations", 0)) > 0:
		zone = "flush" if int(_pen_state.get("quality", 100)) < 70 else "harvest"
	_primary_action = ""
	for action: String in _actions:
		if _actions[action]["zone"] == zone:
			_primary_action = action
			break
	if _primary_action.is_empty() and zone == "harvest":
		for action: String in _actions:
			if _actions[action]["zone"] == "power":
				_primary_action = action
				break
	if not _primary_action.is_empty():
		_tools.move_child(_buttons[_primary_action], 1)
	_hold_tool("")


func _action_appearance(action: String) -> Array:
	if action.begins_with("stock_"):
		return ["stock", "fish"]
	if action.begins_with("feed_"):
		return ["feed", "bowl"]
	if action.begins_with("refresh_"):
		return ["flush", "water"]
	if action.begins_with("oxygen:"):
		return ["oxygen", "air"]
	if action.begins_with("toggle_"):
		return ["power", "power"]
	if action.begins_with("gather_"):
		return ["intake", "seed"]
	return ["harvest", "crate"] if action.begins_with("harvest_") else ["stock", "fish"]


func _hold_tool(action: String) -> void:
	_held_action = action
	var assigned: bool = _actions.has(action)
	var target: String = _actions[action]["zone"] if assigned else ""
	for id: String in _buttons:
		var button: ToolButton = _buttons[id]
		UI.skin_button(button, false, id == (action if assigned else _primary_action), PALETTE)
		UI.label_button(button, _actions[id]["icon"])
	_tank.highlight(target)
	if assigned:
		_instruction.text = "已拿起%s，放到%s。" % [_actions[action]["label"], _tank.part_label(target)]
	else:
		_instruction.text = str(_actions.get(_primary_action, {}).get("hint", ""))


func _choose_tool(action: String) -> void:
	if _held_toggle.button_pressed:
		_hold_tool(action)
		return
	_apply_tool(action)


func _show_action_hint(action: String) -> void:
	if _held_action.is_empty():
		_instruction.text = _actions[action]["hint"]


func _ticket(action: String) -> Dictionary:
	return {"worktop": get_instance_id(), "revision": _revision, "action": action}


func _accepts(zone: String, payload: Variant) -> bool:
	return visible and payload is Dictionary and payload.get("worktop") == get_instance_id() and payload.get("revision") == _revision and _actions.get(payload.get("action"), {}).get("zone") == zone


func _drop_tool(zone: String, payload: Variant) -> void:
	if _accepts(zone, payload):
		_apply_tool(payload["action"])


func _apply_tool(action: String) -> void:
	var before := _pen_state
	_hold_tool("")
	operation_requested.emit(action)
	if _pen_state != before:
		_tank.show_operation(_actions[action]["zone"])


func _zone_pressed(zone: String) -> void:
	if _held_action.is_empty():
		return
	if not _accepts(zone, _ticket(_held_action)):
		_instruction.text = "请把工具放到%s。" % _tank.part_label(_actions[_held_action]["zone"])
		return
	_drop_tool(zone, _ticket(_held_action))


func _visibility_changed() -> void:
	if not visible:
		_revision += 1
		_hold_tool("")


func _close() -> void:
	hide()
	close_requested.emit()


class ToolButton extends Button:
	var manager: PanelContainer
	var action_id: String

	func _get_drag_data(_position: Vector2) -> Variant:
		var preview := UI.button(text, false, false, PALETTE)
		preview.icon = icon
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.theme = theme
		set_drag_preview(preview)
		manager._hold_tool(action_id)
		return manager._ticket(action_id)
