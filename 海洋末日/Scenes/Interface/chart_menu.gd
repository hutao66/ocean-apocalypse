extends Control

signal chosen(command: String)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const FRAME := Vector2(408, 378)
const CENTER := FRAME * 0.5
const LABEL_RADIUS := Vector2(137, 126)

var _entries: Array = []
var _buttons: Array[Button] = []
var _heading: Label
var _active := -1
var _reveal: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = FRAME
	pivot_offset = CENTER
	_heading = UI.label("", 22, UI.IVORY, true)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_heading)
	_heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func open_at(origin: Vector2, title: String, entries: Array) -> void:
	for old in _buttons:
		remove_child(old)
		old.queue_free()
	_buttons.clear()
	_entries = entries
	_heading.text = title
	_active = -1
	var step := -PI * 0.5 + (PI / float(entries.size()) if entries.size() >= 8 else 0.0)
	for index in range(entries.size()):
		var button := UI.button(entries[index][0], false, false, "chart")
		var tangent := step + TAU * float(index) / float(entries.size())
		button.set_meta("dial_angle", tangent)
		var point := CENTER + Vector2.from_angle(tangent) * LABEL_RADIUS
		var width := maxf(96.0, button.get_combined_minimum_size().x)
		button.position = point - Vector2(width, 37.0) * 0.5
		button.size = Vector2(width, 37.0)
		button.pressed.connect(_select.bind(entries[index][1]))
		button.mouse_entered.connect(_highlight.bind(index))
		button.focus_entered.connect(_highlight.bind(index))
		button.mouse_exited.connect(_leave.bind(index))
		button.focus_neighbor_left = NodePath("../" + "Course%d" % posmod(index - 1, entries.size()))
		button.focus_neighbor_right = NodePath("../" + "Course%d" % ((index + 1) % entries.size()))
		button.name = "Course%d" % index
		add_child(button)
		_buttons.append(button)
	var available := get_viewport_rect().size - FRAME - Vector2(12, 12)
	position = (origin - CENTER).clamp(Vector2(12, 12), available.max(Vector2(12, 12)))
	queue_redraw()
	show()
	if not _buttons.is_empty():
		_buttons[0].grab_focus()
	if _reveal and _reveal.is_running():
		_reveal.kill()
	scale = Vector2.ONE * 0.89
	modulate.a = 0.35
	_reveal = create_tween().set_parallel(true)
	_reveal.tween_property(self, "modulate:a", 1.0, 0.16)
	_reveal.tween_property(self, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _highlight(index: int) -> void:
	_active = index
	queue_redraw()


func _leave(index: int) -> void:
	if _active == index and not _buttons[index].has_focus():
		_highlight(-1)


func _select(command: String) -> void:
	hide()
	chosen.emit(command)


func _draw() -> void:
	var navy := UI.surface("chart", 2)
	var enamel := UI.surface("chart")
	var brass := UI.accent("chart")
	draw_circle(CENTER, 109.0, Color(navy, 0.97), true, -1.0, true)
	draw_circle(CENTER, 76.0, enamel, true, -1.0, true)
	for radius in [74.0, 91.0, 109.0]:
		draw_arc(CENTER, radius, 0.0, TAU, 128, brass.darkened(0.27), 1.2, true)
	for index in range(48):
		var direction := Vector2.from_angle(float(index) * TAU / 48.0)
		var major := index % 4 == 0
		draw_line(CENTER + direction * (99.0 if major else 104.0), CENTER + direction * 108.0, Color(brass, 0.72 if major else 0.43), 1.2, true)
	if _active >= 0:
		var direction: float = _buttons[_active].get_meta("dial_angle")
		var arc := TAU / float(_entries.size()) * 0.32
		draw_arc(CENTER, 109.0, direction - arc, direction + arc, 28, UI.SIGNAL_BLUE, 3.5, true)
		var needle := Vector2.from_angle(direction)
		draw_colored_polygon(PackedVector2Array([CENTER + needle * 102.0, CENTER + needle * 86.0 + needle.orthogonal() * 6.0, CENTER + needle * 86.0 - needle.orthogonal() * 6.0]), UI.SIGNAL_BLUE)
