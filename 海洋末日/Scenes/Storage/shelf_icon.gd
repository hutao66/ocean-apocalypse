extends Control

var form := ""


func _ready() -> void:
	custom_minimum_size = Vector2(40, 37)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var muted := Color("#6c8278")
	var shade := Color("#243434")
	var ochre := Color("#ceac78")
	var cloth := Color("#c4c6a4")
	draw_line(Vector2(3, 33), Vector2(37, 33), muted, 1, true)
	match form:
		"药液":
			draw_rect(Rect2(13, 11, 13, 20), Color("#709b91"))
			draw_rect(Rect2(16, 7, 7, 5), muted)
			draw_rect(Rect2(15, 5, 9, 4), cloth)
			draw_rect(Rect2(15, 18, 10, 7), cloth)
			draw_line(Vector2(18, 20), Vector2(22, 20), shade, 1)
			draw_line(Vector2(18, 22), Vector2(22, 22), shade, 1)
		"纱布卷":
			draw_style_box(_rounded(cloth, 4), Rect2(9, 14, 23, 15))
			draw_circle(Vector2(29, 21), 7, ochre, true, -1, true)
			draw_circle(Vector2(29, 21), 3, shade, true, -1, true)
		"固定件":
			draw_line(Vector2(13, 27), Vector2(28, 7), ochre, 5, true)
			draw_line(Vector2(19, 29), Vector2(34, 9), cloth, 4, true)
			draw_line(Vector2(16, 18), Vector2(27, 22), muted, 3, true)
		"织物":
			draw_style_box(_rounded(Color("#8e986e"), 5), Rect2(8, 14, 25, 16))
			draw_line(Vector2(13, 19), Vector2(30, 19), cloth, 2, true)
			draw_line(Vector2(13, 24), Vector2(30, 24), ochre, 1, true)
		"种子匣":
			draw_rect(Rect2(9, 12, 23, 17), ochre)
			draw_rect(Rect2(11, 14, 19, 11), Color("#665d3e"))
			for kernel in range(4):
				draw_circle(Vector2(14 + kernel * 4.0, 19 + (kernel % 2) * 2.0), 1.8, cloth, true, -1, true)
		"纸袋":
			draw_colored_polygon(PackedVector2Array([Vector2(16, 8), Vector2(25, 8), Vector2(31, 29), Vector2(10, 29)]), ochre)
			draw_line(Vector2(15, 12), Vector2(26, 12), cloth, 2, true)
			draw_line(Vector2(16, 24), Vector2(27, 24), muted, 1, true)
		"块茎":
			draw_style_box(_rounded(Color("#a98660"), 9), Rect2(7, 15, 26, 16))
			draw_style_box(_rounded(ochre.darkened(0.10), 8), Rect2(16, 9, 18, 15))
			for lens: Vector2 in [Vector2(13, 22), Vector2(21, 25), Vector2(25, 15), Vector2(29, 19)]:
				draw_circle(lens, 1.25, shade, true, -1, true)
		"叶菜":
			for leaf: Vector2 in [Vector2(14, 21), Vector2(21, 15), Vector2(27, 20)]:
				draw_circle(leaf, 9.0, muted.lerp(Color("#8ca372"), (28.0 - leaf.y) / 15.0), true, -1, true)
				draw_line(Vector2(21, 29), leaf, Color("#b3bc81"), 1.7, true)
		"谷粒", "稻穗":
			draw_line(Vector2(13, 28), Vector2(27, 8), ochre, 2.0, true)
			for kernel in range(5):
				var along := Vector2(14 + kernel * 2.7, 25 - kernel * 3.1)
				draw_circle(along + Vector2(-2.0, -2.0), 2.2, cloth, true, -1, true)
				draw_circle(along + Vector2(3.0, 0.0), 2.2, ochre, true, -1, true)
		_:
			draw_rect(Rect2(10, 12, 21, 17), ochre)
			draw_line(Vector2(11, 13), Vector2(29, 25), cloth, 3, true)


func _rounded(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style
