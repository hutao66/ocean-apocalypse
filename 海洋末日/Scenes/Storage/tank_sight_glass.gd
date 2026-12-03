extends Control

var level := 0.0
var tint := Color.WHITE


func _draw() -> void:
	var half_width := minf(36.0, size.x * 0.27)
	var top := minf(49.0, size.y * 0.18)
	var span := maxf(78.0, size.y - top - 40.0)
	var center := Vector2(size.x * 0.5, top)
	var bottom := center + Vector2.DOWN * span
	var radius := Vector2(half_width, 9)
	_oval(bottom + Vector2(3, 14), Vector2(half_width + 12, 9), Color("#152b2e"))
	var rail := Color("#405d58")
	for leg_factor in [-0.7, 0.7]:
		var leg_x: float = bottom.x + half_width * leg_factor
		draw_line(Vector2(leg_x, bottom.y - 1.0), Vector2(leg_x, bottom.y + 17.0), rail, 7, true)
	_oval(bottom, radius, Color("#243c40"))
	draw_rect(Rect2(center - Vector2(half_width, 0), Vector2(half_width * 2.0, span)), Color("#314c51"))
	_oval(center, radius, Color("#556965"))
	if level > 0:
		var surface := bottom - Vector2.DOWN * span * level
		var base := tint.darkened(0.33)
		_oval(bottom, radius * Vector2(0.86, 0.7), base)
		draw_rect(Rect2(surface - Vector2(half_width * 0.86, 0), Vector2(half_width * 1.72, span * level)), base)
		_oval(surface, radius * Vector2(0.86, 0.7), tint.lightened(0.14))
	draw_rect(Rect2(center - Vector2(half_width * 0.90, 0), Vector2(half_width * 0.13, span)), Color(0.81, 0.94, 0.97, 0.20))
	draw_rect(Rect2(center + Vector2(half_width * 0.63, 0), Vector2(half_width * 0.12, span)), Color(0.10, 0.20, 0.20, 0.23))
	var lip := Color("#829986")
	_oval_outline(center, radius, lip)
	_oval_outline(bottom, radius, lip)
	draw_line(center - Vector2(half_width, 0), bottom - Vector2(half_width, 0), lip, 1, true)
	draw_line(center + Vector2(half_width, 0), bottom + Vector2(half_width, 0), lip, 1, true)
	var mark_x := bottom.x + half_width + 5.0
	for mark in range(5):
		var mark_y := bottom.y - span * float(mark) / 4.0
		draw_line(Vector2(mark_x, mark_y), Vector2(mark_x + 5.0, mark_y), Color("#9db2a4"), 1, true)
	var handle := center - Vector2(0, 12)
	draw_line(handle - Vector2(0, 6), center, rail, 6, true)
	draw_line(handle - Vector2(10, 6), handle + Vector2(10, -6), Color("#aa8b60"), 4, true)


func _oval(center: Vector2, radius: Vector2, color: Color) -> void:
	var path := PackedVector2Array()
	for point in range(32):
		var phase := TAU * float(point) / 32.0
		path.append(center + Vector2(cos(phase), sin(phase)) * radius)
	draw_colored_polygon(path, color)


func _oval_outline(center: Vector2, radius: Vector2, color: Color) -> void:
	var path := PackedVector2Array()
	for point in range(33):
		var phase := TAU * float(point) / 32.0
		path.append(center + Vector2(cos(phase), sin(phase)) * radius)
	draw_polyline(path, color, 1.0, true)
