extends Control

const UI := preload("res://Scenes/Interface/ship_ui.gd")
var family := "stores"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var frame := Rect2(Vector2(1, 1), size - Vector2(2, 2))
	draw_style_box(UI.plate_for(family, 13, 0, 0), frame)
	for side in [3.0, size.x - 3.0]:
		draw_line(Vector2(side, 6), Vector2(side, size.y - 1), UI.surface(family, 1), 6, true)
	for plank in range(2):
		var height := (float(plank) + 1.0) * size.y * 0.5
		draw_rect(Rect2(6, height - 7, size.x - 12, 6), UI.accent(family).darkened(0.53))
		draw_line(Vector2(7, height - 7), Vector2(size.x - 7, height - 7), UI.accent(family).darkened(0.27), 1)
	for seam in range(1, 8):
		var seam_x := float(seam) * size.x / 8.0
		draw_line(Vector2(seam_x, 5), Vector2(seam_x, size.y - 6), Color(UI.accent(family), 0.12), 1)
