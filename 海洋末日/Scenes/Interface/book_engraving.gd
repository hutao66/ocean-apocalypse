extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x < 350.0 or size.y < 150.0:
		return
	var line := Color(0.40, 0.30, 0.16, 0.34)
	var start := Vector2(276, 68)
	draw_line(start, Vector2(start.x, size.y - 29), line, 1.0, true)
	for y in range(90, int(size.y - 28), 9):
		draw_line(Vector2(start.x - 1, y), Vector2(start.x + 3, y + 2), line, 1.0, true)

