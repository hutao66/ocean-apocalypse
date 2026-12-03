extends Button

const UI := preload("res://Scenes/Interface/ship_ui.gd")

var _start := Vector2.INF
var _stroke := 0.0
var _axis := Vector2.DOWN


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	mouse_exited.connect(_cancel_stroke)


func set_axis(axis: Vector2) -> void:
	_axis = axis.normalized()


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			grab_focus()
			_start = event.position
		else:
			var complete: bool = _stroke >= 1.0
			_cancel_stroke()
			if complete:
				pressed.emit()
		accept_event()
	elif event is InputEventMouseMotion and _start.is_finite():
		_stroke = clampf((event.position - _start).dot(_axis) / 17.0, 0.0, 1.0)
		queue_redraw()
		accept_event()


func _cancel_stroke() -> void:
	_start = Vector2.INF
	_stroke = 0.0
	queue_redraw()


func _draw() -> void:
	if _stroke > 0.0:
		draw_line(Vector2(14, size.y - 5), Vector2(14 + (size.x - 28) * _stroke, size.y - 5), UI.SIGNAL_ORANGE, 2.0, true)
