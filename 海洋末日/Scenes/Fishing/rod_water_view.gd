extends Control

const Rules = preload("res://Simulation/Aquaculture/rod_fishing.gd")
const DEEP := Color("14333e")
const SHALLOW := Color("204b58")
const RIPPLE := Color("4e8090")

var phase: int = Rules.Phase.READY
var progress := 0.0
var elapsed := 0.0


func display(attempt, delta: float) -> void:
	phase = attempt.phase
	progress = attempt.progress
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), DEEP)
	var waterline := size.y * 0.43
	draw_rect(Rect2(0.0, 0.0, size.x, waterline), SHALLOW)
	for row in range(3):
		var points := PackedVector2Array()
		for column in range(25):
			var x := size.x * float(column) / 24.0
			var y := waterline + float(row) * 10.0 + sin(x * 0.059 + elapsed * 3.4 + float(row)) * 1.7
			points.append(Vector2(x, y))
		draw_polyline(points, RIPPLE.darkened(0.07 * row), 1.0, true)
	if phase in [Rules.Phase.READY, Rules.Phase.LOST]:
		return
	var float_position := Vector2(size.x * (0.67 - 0.43 * progress), waterline - 5.0 + sin(elapsed * 6.6) * 2.2)
	if phase == Rules.Phase.BITE:
		float_position.y += 11.0
	elif phase == Rules.Phase.FIGHT:
		float_position.y += 4.0 + sin(elapsed * 11.0) * 2.0
	elif phase == Rules.Phase.LANDED:
		float_position.y -= 10.0
	var line_start := Vector2(18.0, 12.0)
	draw_line(line_start, float_position, Color("a4c3c5"), 1.0, true)
	if phase == Rules.Phase.BITE:
		var radius := 11.0 + fmod(elapsed * 26.0, 11.0)
		draw_arc(Vector2(float_position.x, waterline), radius, 0.0, TAU, 24, Color("81c5cd"), 1.15, true)
	draw_circle(float_position, 4.7, Color("f0e4bc"), true, -1.0, true)
	draw_circle(float_position + Vector2.UP * 2.8, 4.3, Color("ef966b"), true, -1.0, true)
