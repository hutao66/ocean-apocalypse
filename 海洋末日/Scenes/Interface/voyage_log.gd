extends PanelContainer

signal chosen(action: String)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const SPEEDS := [0, 1, 2, 4, 8]

var _heading: Label
var _speed_picker: OptionButton
var _save_button: Button
var _load_button: Button
var _regular_button: Button
var _equipment_button: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plaque("chart", 18, 13))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	_heading = UI.label("航簿", 28, UI.IVORY, true)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_heading)
	var close := UI.button("合上", false, false, "chart")
	close.custom_minimum_size.y = 44
	close.pressed.connect(hide)
	header.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	page.add_child(scroll)
	var entries := VBoxContainer.new()
	entries.add_theme_constant_override("separation", 9)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(entries)
	var navigation := _section(entries, "值班记录", "water")
	var time_row := HBoxContainer.new()
	navigation.add_child(time_row)
	var speed_label := UI.label("航时", 15, UI.SIGNAL_BLUE)
	speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_row.add_child(speed_label)
	_speed_picker = OptionButton.new()
	_speed_picker.custom_minimum_size = Vector2(132, 44)
	UI.skin_button(_speed_picker, false, false, "water")
	for speed: int in SPEEDS:
		_speed_picker.add_icon_item(UI.icon("pause" if speed == 0 else "time"), "暂停" if speed == 0 else "%d 倍" % speed, speed)
	_speed_picker.item_selected.connect(func(index: int): chosen.emit("speed:%d" % _speed_picker.get_item_id(index)))
	time_row.add_child(_speed_picker)
	var stations := GridContainer.new()
	stations.columns = 2
	stations.add_theme_constant_override("h_separation", 8)
	stations.add_theme_constant_override("v_separation", 6)
	navigation.add_child(stations)
	_entry(stations, "节气与海况", "almanac", "weather", "water")
	_entry(stations, "生活舱通风", "oxygen", "air", "water")
	_entry(stations, "港市与过船", "trade", "crate", "water")
	_entry(stations, "入港引导", "tutorial", "inspect", "water")
	_entry(stations, "船员食堂", "canteen", "bowl", "kitchen")
	var records := _section(entries, "存档", "stores")
	var saves := HBoxContainer.new()
	records.add_child(saves)
	_save_button = _entry(saves, "保存航次", "save", "save", "stores")
	_load_button = _entry(saves, "载入航次", "load", "load", "stores")
	_entry(records, "载入验收档", "load_review", "load", "stores", true)
	_equipment_button = _entry(records, "设备验收册", "equipment_review", "inspect", "stores")
	_regular_button = _entry(records, "返回原航次存档", "load_regular", "back", "stores")
	var note := UI.label("进入独立测试浮台。请先保存想保留的当前进度。", 14, UI.ink("stores"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	records.add_child(note)
	get_viewport().size_changed.connect(_fit)
	_fit()
	hide()


func open(speed: int, reviewing: bool, location: String, adjust_speed := false) -> void:
	_heading.text = "航簿 · " + location if not location.is_empty() else "航簿"
	_speed_picker.select(maxi(0, SPEEDS.find(speed)))
	_save_button.text = "保存验收进度" if reviewing else "保存航次"
	_load_button.text = "载入验收进度" if reviewing else "载入航次"
	_regular_button.visible = reviewing
	_equipment_button.visible = reviewing
	show()
	if adjust_speed:
		_speed_picker.grab_focus()


func _fit() -> void:
	var area := get_viewport_rect().size
	size = Vector2(minf(548, area.x - 20), minf(524, area.y - 24))
	position = ((area - size) * 0.5).floor()


func _section(parent: Container, caption: String, family: String) -> VBoxContainer:
	var material := PanelContainer.new()
	material.add_theme_stylebox_override("panel", UI.plate_for(family, 16, 13, 9))
	parent.add_child(material)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	material.add_child(column)
	column.add_child(UI.label(caption, 17, UI.accent(family), true))
	return column


func _entry(parent: Container, caption: String, action: String, icon: String, family: String, featured := false) -> Button:
	var button := UI.button(caption, false, featured, family)
	UI.label_button(button, icon)
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func():
		chosen.emit(action)
		if action == "save":
			hide()
	)
	parent.add_child(button)
	return button
