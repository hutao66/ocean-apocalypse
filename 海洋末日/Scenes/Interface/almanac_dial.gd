extends Control

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Brass := Color("#b69a69")
const Cream := Color("#f1ddb0")
var condition := "clear"
var period := 23
var hour := 8.0
var wind := 0.0
var bearing := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(84, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_data(climate) -> void:
	var next_period: int = climate.SOLAR_TERMS.find(climate.solar_term)
	var next_hour: float = climate.hour + climate.minute / 60.0
	if condition == climate.condition and next_period == period and hour == next_hour and wind == climate.wind_kmh and bearing == climate.wind_degrees:
		return
	condition = climate.condition
	period = next_period
	hour = next_hour
	wind = climate.wind_kmh
	bearing = climate.wind_degrees
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 40, Color("#80634c"), true, -1.0, true)
	var face := UI.surface("chart", 2)
	draw_circle(center, 38, face, true, -1.0, true)
	draw_arc(center, 34, 0, TAU, 80, Brass, 1, true)
	for index in range(24):
		var direction := Vector2.from_angle(float(index) * TAU / 24.0 - PI * 0.5)
		var tint: Color = [Color("#9fb599"), Color("#e1bf81"), Color("#bd8462"), Color("#9bb2c9")][floori(index / 6.0)]
		draw_line(center + direction * 27, center + direction * 33, tint, 1.2, true)
	var marker := Vector2.from_angle(float(period) * TAU / 24.0 - PI * 0.5)
	draw_circle(center + marker * 33, 3.1, Cream, true, -1.0, true)
	var air := Vector2.from_angle(deg_to_rad(bearing - 90.0))
	var front := center + air * 26.0
	var back := center + air * 20.0
	draw_colored_polygon(PackedVector2Array([front, back + air.orthogonal() * 2.8, back - air.orthogonal() * 2.8]), Color("#8dcaba"))
	var sun_arc := clampf((hour - 5) / 16.0, 0.0, 1.0)
	draw_arc(center, 24, PI, PI + maxf(0.015, PI * sun_arc), 42, Cream, 1.5, true)
	match condition:
		"snow", "frost":
			for index in range(6):
				var tip := Vector2.from_angle(index * TAU / 6) * 13.0
				draw_line(center, center + tip, Color("#c1edf1"), 2, true)
				for sign_value in [-1, 1]:
					draw_line(center + tip, center + tip * 0.61 + tip.orthogonal() * sign_value * 0.24, Color("#c1edf1"), 1, true)
		"fog", "haze":
			for y in [-6, 0, 6]:
				var haze_color := Color("#dfc69a") if condition == "haze" else Color("#c1edf1")
				draw_line(center + Vector2(-13, y), center + Vector2(13 - y * 0.3, y), haze_color, 2, true)
		"typhoon":
			for side in [0.0, PI]:
				var spiral := PackedVector2Array()
				for segment in range(18):
					var progress := float(segment) / 17.0
					var direction := Vector2.from_angle(side + progress * PI * 1.25)
					spiral.append(center + direction * lerpf(3.0, 16.0, progress))
				draw_polyline(spiral, Color("#bce1e4"), 2.2, true)
		"rain", "cloudy":
			for offset in [Vector2(-8, 1), Vector2(0, -4), Vector2(9, 0)]:
				draw_circle(center + offset, 7, Color("#b4c8c6"), true, -1.0, true)
			if condition == "rain":
				for x in [-8, 1, 9]:
					draw_line(center + Vector2(x, 9), center + Vector2(x - 2, 14), Color("#85bfca"), 2, true)
		_:
			if hour < 6 or hour > 19:
				draw_circle(center, 10, Cream, true, -1.0, true)
				draw_circle(center + Vector2(4, -4), 9, face, true, -1.0, true)
			else:
				draw_circle(center, 8, Cream, true, -1.0, true)
				for index in range(8):
					var ray := Vector2.from_angle(index * TAU / 8)
					draw_line(center + ray * 11, center + ray * 15, Cream, 1.6, true)

