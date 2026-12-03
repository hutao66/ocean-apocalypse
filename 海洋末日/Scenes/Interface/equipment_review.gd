extends PanelContainer

signal focus_requested(ids: Array)
signal inspect_requested(id: int)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Catalog := preload("res://Data/Construction/equipment_catalog.gd")

var _records: Dictionary
var _zones: OptionButton
var _search: LineEdit
var _list: ItemList
var _reading: Label
var _locate: Button
var _inspect: Button
var _zone_focus: Button
var _last_zone := "exploration"


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plaque("chart", 16, 11))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UI.label("设备验收册", 25, UI.IVORY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UI.button("合上", false, false, "chart")
	close.custom_minimum_size.y = 44
	close.pressed.connect(hide)
	header.add_child(close)
	_zones = OptionButton.new()
	UI.skin_button(_zones, false, false, "chart")
	_zones.custom_minimum_size.y = 44
	_zones.item_selected.connect(func(_index: int):
		_last_zone = str(_zones.get_selected_metadata())
		_filter()
	)
	column.add_child(_zones)
	_search = LineEdit.new()
	_search.placeholder_text = "搜索设备名称或编号"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 44
	_search.text_changed.connect(func(_query: String): _filter())
	column.add_child(_search)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.fixed_icon_size = Vector2i(23, 23)
	_list.add_theme_constant_override("v_separation", 20)
	_list.add_theme_color_override("font_color", UI.IVORY)
	_list.add_theme_stylebox_override("panel", UI.plate_for("chart", 12, 9, 5, 2))
	_list.add_theme_stylebox_override("selected", UI.plate_for("water", 10, 9, 3, 1))
	_list.add_theme_stylebox_override("selected_focus", UI.plate_for("water", 10, 9, 3, 1))
	_list.item_selected.connect(func(_index: int): _refresh_selection())
	_list.item_activated.connect(func(_index: int): inspect_requested.emit(_selected()))
	column.add_child(_list)
	_reading = UI.label("", 14, UI.accent("chart"))
	column.add_child(_reading)
	var actions := HFlowContainer.new()
	column.add_child(actions)
	_zone_focus = _button(actions, "前往此区", "chart", _focus_zone)
	_locate = _button(actions, "定位设备", "pin", func(): focus_requested.emit([_selected()]))
	_inspect = _button(actions, "打开工位", "inspect", func(): inspect_requested.emit(_selected()))
	get_viewport().size_changed.connect(_fit)
	_fit()
	hide()


func open(records: Dictionary) -> void:
	_records = records
	_zones.clear()
	_zones.add_icon_item(UI.icon("chart"), "全部设备")
	_zones.set_item_metadata(0, "")
	for group: String in Catalog.GROUPS:
		_zones.add_icon_item(UI.icon("pin"), Catalog.GROUPS[group])
		var index := _zones.item_count - 1
		_zones.set_item_metadata(index, group)
		if group == _last_zone:
			_zones.select(index)
	_filter()
	show()


func _filter() -> void:
	_list.clear()
	var group: String = _zones.get_selected_metadata()
	var query := _search.text.strip_edges().to_lower()
	var entries := _ids_for(group)
	for id: int in entries:
		var record: Dictionary = _records[id]
		var equipment: String = record["equipment"]
		var model := Catalog.get_equipment(equipment)
		if not query.is_empty() and query not in equipment and query not in model["name"]:
			continue
		var mount := "浮式" if record["mode"] == "floating" else "甲板"
		_list.add_item("%s  ·  %s" % [model["name"], mount], UI.icon("inspect"))
		_list.set_item_metadata(_list.item_count - 1, id)
	if _list.item_count > 0:
		_list.select(0)
	_zone_focus.disabled = entries.is_empty()
	_reading.text = "当前显示 %d 台，区域内共 %d 台" % [_list.item_count, entries.size()]
	_refresh_selection()


func _ids_for(group: String) -> Array[int]:
	var ids: Array[int] = []
	for id: int in _records:
		var equipment: String = _records[id]["equipment"]
		if group.is_empty() or Catalog.get_equipment(equipment)["category"] == group:
			ids.append(id)
	return ids


func _selected() -> int:
	var selected := _list.get_selected_items()
	return 0 if selected.is_empty() else int(_list.get_item_metadata(selected[0]))


func _refresh_selection() -> void:
	_locate.disabled = _selected() == 0
	_inspect.disabled = _locate.disabled


func _focus_zone() -> void:
	focus_requested.emit(_ids_for(_zones.get_selected_metadata()))


func _button(parent: Container, caption: String, icon: String, action: Callable) -> Button:
	var button := UI.button(caption, false, false, "chart")
	UI.label_button(button, icon)
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _fit() -> void:
	var area := get_viewport_rect().size
	size = Vector2(minf(570, area.x - 24), minf(606, area.y - 24))
	position = ((area - size) * 0.5).floor()

