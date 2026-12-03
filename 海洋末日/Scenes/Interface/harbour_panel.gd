extends PanelContainer

const UI := preload("res://Scenes/Interface/ship_ui.gd")
signal action_requested(action: String)
var _heading: Label
var _caption: Label
var _note: Label
var _tools: VBoxContainer
var _scroll: ScrollContainer
var _feature: VBoxContainer

func add_delegation_menu(entries: Array, delegate_action: Callable) -> void:
	var chooser := OptionButton.new()
	UI.skin_button(chooser, false, false, _family)
	chooser.add_icon_item(UI.icon("partner"), "居民代办")
	for entry: Array in entries:
		if entry.size() >= 2:
			chooser.add_icon_item(UI.icon("gear"), entry[0])
			chooser.set_item_metadata(chooser.item_count - 1, entry[1])
	chooser.item_selected.connect(func(index: int):
		if index > 0:
			delegate_action.call(chooser.get_item_metadata(index))
			chooser.select(0)
	)
	add_feature(chooser)
var _close: Button
var _family := "bridge"
var _sheet: PanelContainer
var _body: HBoxContainer
var _readings: VBoxContainer

func _ready() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	var row := HBoxContainer.new()
	column.add_child(row)
	_heading = UI.label("", 24, UI.ink(_family), true)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_heading)
	_close = UI.button("合上", false, false, _family)
	_close.pressed.connect(hide)
	row.add_child(_close)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 13)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_body)
	_readings = VBoxContainer.new()
	_readings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_readings.add_theme_constant_override("separation", 9)
	_body.add_child(_readings)
	_sheet = PanelContainer.new()
	_readings.add_child(_sheet)
	_caption = UI.label("", 14, UI.ink(_family))
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet.add_child(_caption)
	_feature = VBoxContainer.new()
	_readings.add_child(_feature)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.x = 288
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_scroll)
	_tools = VBoxContainer.new()
	_tools.add_theme_constant_override("separation", 7)
	_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_tools)
	_note = UI.label("", 13, UI.accent(_family))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_readings.add_child(_note)
	_apply_family()
	hide()

func set_family(family: String) -> void:
	if family == _family:
		return
	_family = family
	if is_node_ready():
		_apply_family()

func _apply_family() -> void:
	var foreground := UI.ink(_family)
	var highlight := UI.accent(_family)
	var coat := Color("#152330").lerp(UI.surface(_family), 0.40)
	add_theme_stylebox_override("panel", UI.plate(coat, highlight.darkened(0.28), 8, 17, 13))
	_sheet.add_theme_stylebox_override("panel", UI.plate(coat.darkened(0.16), highlight.darkened(0.52), 4, 13, 11))
	_heading.add_theme_color_override("font_color", foreground)
	_caption.add_theme_color_override("font_color", foreground)
	_note.add_theme_color_override("font_color", highlight)
	UI.skin_button(_close, false, false, _family)
	for control in _tools.get_children():
		if control is Label:
			control.add_theme_color_override("font_color", highlight)
		elif control is Button:
			UI.skin_button(control, false, false, _family)

func display(heading: String, caption: String, actions: Array, note := "") -> void:
	for child in _feature.get_children():
		_feature.remove_child(child)
		child.queue_free()
	_heading.text = heading
	update_reading(caption, note)
	for child in _tools.get_children():
		_tools.remove_child(child)
		child.queue_free()
	for action in actions:
		if action.size() == 1:
			_tools.add_child(UI.label(action[0], 13, UI.accent(_family)))
			continue
		var button := UI.button(action[0], false, false, _family)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if action.size() > 2:
			button.tooltip_text = action[2]
		button.pressed.connect(action_requested.emit.bind(action[1]))
		_tools.add_child(button)
	_scroll.scroll_vertical = 0
	_scroll.visible = not actions.is_empty()
	show()

func add_feature(widget: Control) -> void:
	if widget is BaseButton:
		UI.skin_button(widget, false, false, _family)
	_feature.add_child(widget)

func update_reading(caption: String, note: String) -> void:
	_caption.text = caption
	_sheet.visible = not caption.is_empty()
	_note.text = note
	_note.visible = not note.is_empty()

