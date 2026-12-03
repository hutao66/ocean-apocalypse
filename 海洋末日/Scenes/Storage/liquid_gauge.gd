extends VBoxContainer

const Casing = preload("res://Scenes/Storage/tank_sight_glass.gd")
const UI = preload("res://Scenes/Interface/ship_ui.gd")

var _heading := ""
var _description := ""
var _color := Color.WHITE
var _reading: Label
var _sight_glass: Control
var _scale: Label
var _condition: Label
var _last_value := -1.0
var _last_capacity := -1.0
var _last_unit := ""


func configure(heading: String, description: String, color: Color) -> void:
	_heading = heading
	_description = description
	_color = color


func _ready() -> void:
	add_theme_constant_override("separation", 3)
	var title := _label(_heading, 17, UI.ink("water"))
	add_child(title)
	add_child(_label(_description, 11, UI.accent("water")))
	_sight_glass = Casing.new()
	_sight_glass.tint = _color
	_sight_glass.custom_minimum_size = Vector2(114, 205)
	_sight_glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sight_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sight_glass)
	_reading = _label("", 19, UI.ink("water"))
	add_child(_reading)
	_scale = _label("", 11, UI.accent("water"))
	add_child(_scale)
	_condition = _label("", 11, UI.accent("water"))
	add_child(_condition)
	set_ledger(0.0)


func set_ledger(value: float, capacity := 0.0, unit := "份") -> void:
	if is_equal_approx(value, _last_value) and is_equal_approx(capacity, _last_capacity) and unit == _last_unit:
		return
	_last_value = value
	_last_capacity = capacity
	_last_unit = unit
	var scale_top := capacity if capacity > 0 else maxf(100.0, ceilf(value / 50.0) * 50.0)
	var formatted_value := str(roundi(value)) if is_equal_approx(value, roundi(value)) else "%.2f" % value
	_reading.text = "%s %s" % [formatted_value, unit]
	_scale.text = ("罐容 %d %s" if capacity > 0 else "标尺 %d %s") % [roundi(scale_top), unit]
	_sight_glass.level = clampf(value / scale_top, 0.0, 1.0)
	_sight_glass.queue_redraw()


func set_condition(description: String) -> void:
	_condition.text = description


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
