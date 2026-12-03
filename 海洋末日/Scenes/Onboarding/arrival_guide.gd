extends CanvasLayer

signal skipped

const UI = preload("res://Scenes/Interface/ship_ui.gd")
const FOLIO_WIDTH := 330.0
const MARGIN := 24.0

var _step := 0
var _total := 0
var _title := ""
var _instruction := ""
var _finished := false
var _folio: PanelContainer
var _heading: Label
var _reading: Label
var _progress: Label
var _dismiss: Button
var _marker: TargetMarker


func _ready() -> void:
	layer = 4
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.theme = UI.main_theme()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker = TargetMarker.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_marker)
	_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker.hide()

	_folio = PanelContainer.new()
	_folio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_folio.add_theme_stylebox_override("panel", UI.plate_for("bridge", 18, 15, 12))
	overlay.add_child(_folio)
	_folio.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_folio.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_folio.offset_left = MARGIN
	_folio.offset_right = MARGIN + FOLIO_WIDTH
	_folio.offset_top = -MARGIN
	_folio.offset_bottom = -MARGIN

	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 5)
	_folio.add_child(body)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	_progress = UI.label("", 13, UI.accent("bridge"))
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_progress)
	_dismiss = UI.button("跳过引导", false, false, "bridge")
	_dismiss.custom_minimum_size.y = 30
	_dismiss.add_theme_font_size_override("font_size", 13)
	_dismiss.pressed.connect(_dismiss_guide)
	row.add_child(_dismiss)
	_heading = UI.label("", 20, UI.ink("bridge"), true)
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_heading)
	_reading = UI.label("", 14, UI.ink("bridge"))
	_reading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reading.add_theme_constant_override("line_spacing", 3)
	body.add_child(_reading)
	_refresh()
	if _total == 0 and not _finished:
		hide()


# Step numbers are one-based for display.
func present(step: int, total: int, title: String, instruction: String) -> void:
	_step = step
	_total = total
	_title = title
	_instruction = instruction
	_finished = false
	_refresh()
	show()


func show_finished() -> void:
	_finished = true
	_title = "引导完成"
	_instruction = "翻开手册，从第一桶淡水开始。任务会随你实际完成的工作记上一笔。"
	set_target(Vector2.ZERO, false)
	_refresh()
	show()


func set_target(screen_position: Vector2, visible_now: bool) -> void:
	if not is_instance_valid(_marker):
		return
	_marker.position_at(screen_position)
	_marker.visible = visible_now and not _finished


func blocks_world(point: Vector2) -> bool:
	return visible and is_instance_valid(_dismiss) and _dismiss.is_visible_in_tree() and _dismiss.get_global_rect().has_point(point)


func _refresh() -> void:
	if not is_instance_valid(_heading):
		return
	_progress.text = "入港引导" if _finished or _total <= 0 else "入港引导  %d / %d" % [_step, _total]
	_heading.text = _title
	_reading.text = _instruction
	_dismiss.text = "打开任务手册" if _finished else "跳过引导"


func _dismiss_guide() -> void:
	hide()
	skipped.emit()


class TargetMarker extends Control:
	const RADIUS := 20.0
	const LIGHT := Color("#f4cd8c")
	const RIM := Color("#141e2b")
	var _target := Vector2.ZERO
	var _caption: Label
	var _tag: PanelContainer

	func _ready() -> void:
		_tag = PanelContainer.new()
		_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tag.add_theme_stylebox_override("panel", UI.plate(RIM, LIGHT, 10, 8, 4))
		add_child(_tag)
		_caption = UI.label("当前目标", 13, LIGHT)
		_tag.add_child(_caption)
		resized.connect(_place_tag)

	func position_at(next: Vector2) -> void:
		if _target == next:
			return
		_target = next
		_place_tag()

	func _place_tag() -> void:
		var extent := _tag.get_combined_minimum_size()
		var tag_y := _target.y - RADIUS - extent.y - 15.0
		if tag_y < 8.0:
			tag_y = _target.y + RADIUS + 14.0
		var tag_x := clampf(_target.x - extent.x * 0.5, 8.0, maxf(8.0, size.x - extent.x - 8.0))
		_tag.position = Vector2(tag_x, tag_y)
		_tag.reset_size()
		queue_redraw()

	func _draw() -> void:
		var direction := 1.0 if _tag.position.y < _target.y else -1.0
		var arrow_tip := _target - Vector2(0.0, direction * (RADIUS + 3.0))
		var arrow_top := arrow_tip - Vector2(0.0, direction * 9.0)
		draw_arc(_target, RADIUS, 0.0, TAU, 56, RIM, 5.0, true)
		draw_arc(_target, RADIUS, 0.0, TAU, 56, LIGHT, 2.0, true)
		draw_colored_polygon(PackedVector2Array([arrow_tip, arrow_top + Vector2.LEFT * 6.0, arrow_top + Vector2.RIGHT * 6.0]), LIGHT)
