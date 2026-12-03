extends Control

signal catch_landed(id: String)
signal closed

const Rules = preload("res://Simulation/Aquaculture/rod_fishing.gd")
const Catalog = preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const WaterView = preload("res://Scenes/Fishing/rod_water_view.gd")
const ShipUI = preload("res://Scenes/Interface/ship_ui.gd")
const BLUE := Color(0.28, 0.68, 0.85)
const GREEN := Color(0.35, 0.82, 0.68)
const AMBER := Color(1.0, 0.66, 0.30)
const RUBY := Color(0.99, 0.37, 0.35)

var attempt := Rules.new()
var _title: Label
var _water: Control
var _float_status: Label
var _feedback: Label
var _tension_label: Label
var _tension: ProgressBar
var _progress: ProgressBar
var _bite_countdown: ProgressBar
var _primary: Button
var _reeling: Button
var _holding := false
var _keyboard_held := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.07, 0.09, 0.65)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var surface := PanelContainer.new()
	surface.custom_minimum_size.x = 402.0
	surface.add_theme_stylebox_override("panel", ShipUI.plate_for("water", 26, 5, 5))
	center.add_child(surface)
	var padding := MarginContainer.new()
	for side: String in ["top", "bottom", "left", "right"]:
		padding.add_theme_constant_override("margin_" + side, 17)
	surface.add_child(padding)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	padding.add_child(column)
	_title = _label(column, "竿钓", 22)
	_water = WaterView.new()
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.custom_minimum_size.y = 72.0
	column.add_child(_water)
	_float_status = _label(column, "待抛竿", 17)
	_bite_countdown = _bar(column, AMBER, 11)
	_feedback = _label(column, "", 14)
	_tension_label = _label(column, "鱼线张力", 14)
	_tension = _bar(column, GREEN)
	_label(column, "收线进度", 14)
	_progress = _bar(column, BLUE)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	_primary = _button(buttons, "抛竿")
	_primary.pressed.connect(_use_primary)
	_reeling = _button(buttons, "按住收线")
	_reeling.button_down.connect(func(): _holding = true)
	_reeling.button_up.connect(func(): _holding = false)
	var leave := _button(buttons, "收竿离开")
	leave.pressed.connect(close_fishing)
	_feedback.custom_minimum_size.y = 23.0
	hide()
	set_process(false)
	set_process_input(false)


func open_fishing(target_id: String, attempt_seed: int = 0) -> bool:
	if not attempt.setup(target_id, attempt_seed):
		return false
	if not is_node_ready():
		return false
	_title.text = "竿钓 · " + Catalog.FISHING_TARGETS[target_id]["name"]
	_holding = false
	_keyboard_held = false
	show()
	set_process(true)
	set_process_input(true)
	_water.display(attempt, 0.0)
	_refresh()
	return true


func close_fishing(notify := true) -> void:
	if not visible:
		return
	_holding = false
	_keyboard_held = false
	hide()
	set_process(false)
	set_process_input(false)
	if notify:
		closed.emit()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if event.physical_keycode == KEY_ESCAPE and event.pressed:
		get_viewport().set_input_as_handled()
		close_fishing()
	elif event.physical_keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_keyboard_held = event.pressed
		if event.pressed and not event.echo and attempt.phase != Rules.Phase.FIGHT:
			_use_primary()


func _process(delta: float) -> void:
	if not DisplayServer.window_is_focused():
		_holding = false
		_keyboard_held = false
		return
	var phase_before := attempt.phase
	# Avoid consuming a complete strike window in a single stalled frame.
	var frame_time := minf(delta, 0.1)
	attempt.advance(frame_time, _holding or _keyboard_held)
	_water.display(attempt, frame_time)
	_refresh()
	if phase_before != Rules.Phase.LANDED and attempt.phase == Rules.Phase.LANDED:
		catch_landed.emit(attempt.target)


func _use_primary() -> void:
	attempt.primary()
	_water.display(attempt, 0.0)
	_refresh()


func _refresh() -> void:
	_feedback.text = attempt.feedback
	_bite_countdown.visible = attempt.phase == Rules.Phase.BITE
	_bite_countdown.value = attempt.time_left / Rules.STRIKE_WINDOW if _bite_countdown.visible else 0.0
	_tension.value = attempt.tension
	_progress.value = attempt.progress
	var is_fighting := attempt.phase == Rules.Phase.FIGHT
	_reeling.disabled = not is_fighting
	_primary.disabled = attempt.phase in [Rules.Phase.WAITING, Rules.Phase.FIGHT, Rules.Phase.LANDED]
	var tension_grade := ""
	if is_fighting:
		if attempt.tension > Rules.SAFE_HIGH:
			tension_grade = " · 过高"
		elif attempt.tension < Rules.SAFE_LOW:
			tension_grade = " · 偏松"
		else:
			tension_grade = " · 适中"
	_tension_label.text = "鱼线张力 %d%%" % roundi(100.0 * attempt.tension) + tension_grade
	var fill: StyleBoxFlat = _tension.get_theme_stylebox("fill")
	fill.bg_color = RUBY if attempt.tension > Rules.SAFE_HIGH else (BLUE if attempt.tension < Rules.SAFE_LOW else GREEN)
	match attempt.phase:
		Rules.Phase.READY:
			_float_status.text = "待抛竿"
			_primary.text = "抛竿 · 空格"
		Rules.Phase.WAITING:
			_float_status.text = "浮标浮在水面"
		Rules.Phase.BITE:
			_float_status.text = "浮标下沉！"
			_primary.text = "提竿 · 空格"
		Rules.Phase.FIGHT:
			_float_status.text = "控线 · 还剩 %.1f 秒" % attempt.time_left
		Rules.Phase.LOST:
			_float_status.text = "本次脱钩"
			_primary.text = "再次抛竿 · 空格"
		Rules.Phase.LANDED:
			_float_status.text = "鱼获上船"


func _label(parent: Container, content: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _bar(parent: Container, tint: Color, height: int = 15) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	var fill := StyleBoxFlat.new()
	fill.bg_color = tint
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	var background := StyleBoxFlat.new()
	background.bg_color = ShipUI.surface("water", 2)
	background.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	parent.add_child(bar)
	return bar


func _button(parent: Container, caption: String) -> Button:
	var button := ShipUI.button(caption, false, false, "water")
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button
