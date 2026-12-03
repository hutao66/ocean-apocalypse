extends Control

signal part_pressed(part: String)
signal tool_dropped(part: String, payload: Variant)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const AquaCatalog := preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const PALETTE := "water"
const PART_LABELS := {
	"stock": "投苗入水口",
	"feed": "饲料斗",
	"flush": "换水阀",
	"oxygen": "增氧接头",
	"power": "发电接触器",
	"harvest": "采收篮",
	"intake": "海藻漂流网",
}
const STEEL := Color("#617d82")
const EDGE := Color("#abc1bc")
const DARK := Color("#12262d")
const ACTIVE := Color("#92e0f5")
const BRONZE := Color("#b68e5a")

var accepts: Callable
var _parts: Array[String] = []
var _targets: Dictionary[String, PartTarget] = {}
var _state: Dictionary = {}
var _species := ""
var _target := ""
var _hover := ""
var _focused := ""
var _effect := ""
var _clock := 0.0
var _operation_started := 0.0


func _ready() -> void:
	for part: String in PART_LABELS:
		var button := PartTarget.new()
		button.part = part
		button.accepts = accepts
		button.dropped.connect(tool_dropped.emit)
		button.text = PART_LABELS[part]
		button.tooltip_text = PART_LABELS[part]
		button.flat = true
		button.self_modulate = Color.TRANSPARENT
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(part_pressed.emit.bind(part))
		button.mouse_entered.connect(_hover_part.bind(part))
		button.mouse_exited.connect(_hover_part.bind(""))
		button.focus_entered.connect(_focus_part.bind(part))
		button.focus_exited.connect(_focus_part.bind(""))
		add_child(button)
		button.hide()
		_targets[part] = button
	resized.connect(_layout_parts)
	visibility_changed.connect(_update_processing)
	_update_processing()


func configure(species: String, parts: Array[String]) -> void:
	_species = species
	_parts = parts.duplicate()
	_state = {}
	_effect = ""
	_hover = ""
	_focused = ""
	_target = ""
	_layout_parts()
	queue_redraw()


func read_state(state: Dictionary) -> void:
	_state = state
	queue_redraw()


func highlight(part: String) -> void:
	_target = part
	queue_redraw()


func part_label(part: String) -> String:
	return "海带挂苗绳" if _species == "seaweed" and part == "stock" else PART_LABELS[part]


func show_operation(part: String) -> void:
	_effect = part
	_operation_started = _clock
	queue_redraw()


func _update_processing() -> void:
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_clock += delta
	if _effect != "" and _clock - _operation_started > 1.35:
		_effect = ""
	queue_redraw()


func part_rect(part: String) -> Rect2:
	var panel_x := size.x - 131.0
	var tank_width := panel_x - 40.0
	var tank_height := size.y - 154.0
	match part:
		"stock":
			return Rect2(18, 71, tank_width, tank_height)
		"feed", "intake":
			return Rect2(28, 12, minf(191.0, tank_width - 20.0), 48)
		"flush", "oxygen", "power":
			var index := ["flush", "oxygen", "power"].find(part)
			return Rect2(panel_x, 72 + index * 54, 117, 45)
		"harvest":
			return Rect2(size.x - 206.0, size.y - 66.0, 193, 49)
	return Rect2()


func _layout_parts() -> void:
	for part: String in _targets:
		var button: PartTarget = _targets[part]
		var region := part_rect(part)
		button.text = part_label(part)
		button.tooltip_text = button.text
		button.position = region.position
		button.size = region.size
		button.visible = part in _parts


func _hover_part(part: String) -> void:
	if part != _hover:
		_hover = part
		queue_redraw()


func _focus_part(part: String) -> void:
	_focused = part
	queue_redraw()


func _draw() -> void:
	if size.x < 300.0 or size.y < 230.0:
		return
	var hull := Rect2(Vector2.ZERO, size)
	draw_style_box(UI.plate(DARK, STEEL, 11, 0, 0), hull)
	draw_style_box(UI.plate(Color("#173641"), Color("#213c43"), 9, 0, 0), hull.grow(-6.0))
	for at: Vector2 in [Vector2(10, 10), Vector2(size.x - 10, 10), Vector2(10, size.y - 10), size - Vector2(10, 10)]:
		_bolt(at)
	var water := part_rect("stock")
	_draw_water(water)
	_draw_plumbing(water)
	for part: String in _parts:
		if part != "stock":
			_draw_part(part, part_rect(part))
	_meter_row(Rect2(18, size.y - 65.0, size.x - 233.0, 48))
	if not _focused.is_empty():
		draw_style_box(UI.plate(Color.TRANSPARENT, ACTIVE, 7, 0, 0), part_rect(_focused).grow(4))


func _draw_water(water: Rect2) -> void:
	var quality := clampf(float(_state.get("quality", 100)) / 100.0, 0.0, 1.0)
	var clear := Color("#165567").lerp(Color("#596947"), 1.0 - quality)
	draw_style_box(UI.plate(STEEL, EDGE, 7, 0, 0), water.grow(6))
	draw_rect(water, clear.darkened(0.48))
	for strip in range(9):
		var depth := float(strip) / 9.0
		var band := Rect2(water.position + Vector2(0, water.size.y * depth), Vector2(water.size.x, water.size.y / 9.0 + 0.7))
		draw_rect(band, clear.darkened(depth * 0.66))
	var bottom := water.end.y - 11.0
	var substrate := PackedVector2Array([Vector2(water.position.x, water.end.y), Vector2(water.position.x, bottom)])
	for index in range(1, 14):
		substrate.append(Vector2(water.position.x + water.size.x * index / 14.0, bottom - sin(index * 1.7) * 4.0))
	substrate.append(Vector2(water.end.x, bottom))
	substrate.append(water.end)
	draw_colored_polygon(substrate, Color("#344f4e"))
	_draw_habitat(water)
	for stripe in range(5):
		var wave := PackedVector2Array()
		for segment in range(24):
			var x := float(segment) / 23.0 * (water.size.x - 20.0)
			wave.append(water.position + Vector2(x + 10, 14 + stripe * 10 + sin(x * 0.055 + stripe + _clock * 1.8) * (1.3 + stripe * 0.2)))
		draw_polyline(wave, Color(0.63, 0.92, 0.92, 0.23 - stripe * 0.033), 1.1, true)
	_draw_livestock(water)
	_draw_operation(water)
	draw_line(water.position + Vector2(6, 3), Vector2(water.end.x - 6, water.position.y + 3), Color("#9bd3d4"), 2.0, true)
	if "stock" in _parts:
		var badge := Rect2(water.position + Vector2(9, 9), Vector2(105, 27))
		draw_style_box(UI.plate(DARK, _part_tint("stock"), 5, 0, 0), badge)
		_text(part_label("stock"), badge.position + Vector2(10, 19), 13, UI.IVORY)
	if _target == "stock" or _hover == "stock":
		draw_rect(water.grow(2.0), _part_tint("stock"), 2.0)


func _draw_habitat(water: Rect2) -> void:
	if _species == "seaweed":
		for index in range(1, 7):
			var x := water.position.x + water.size.x * index / 7.0
			draw_line(Vector2(x, water.position.y + 3), Vector2(x, water.end.y - 14), Color("#989b6f"), 1.5, true)
			draw_circle(Vector2(x, water.position.y + 5), 3.6, BRONZE, true, -1.0, true)
	elif _species == "eel":
		var live := bool(_state.get("generator_on", false))
		for offset: float in [14.0, water.size.x - 14.0]:
			var at := water.position + Vector2(offset, 5)
			draw_line(at, Vector2(at.x, water.end.y - 20), BRONZE, 5.0, true)
			draw_line(at, Vector2(at.x, water.end.y - 23), UI.WARNING if live else EDGE, 1.4, true)
			for notch in range(5):
				draw_circle(at + Vector2(0, 14 + notch * 12), 4.2, Color("#a78254"), true, -1.0, true)
	else:
		for mark in range(1, 16):
			var x := water.position.x + water.size.x * mark / 16.0
			draw_line(Vector2(x, water.position.y + 38), Vector2(x, water.end.y - 13), Color(0.59, 0.77, 0.73, 0.14), 1.0, true)
		for mark in range(1, 6):
			var y := water.position.y + water.size.y * mark / 6.0
			draw_line(Vector2(water.position.x, y), Vector2(water.end.x, y), Color(0.59, 0.77, 0.73, 0.12), 1.0, true)


func _draw_livestock(water: Rect2) -> void:
	var count := mini(12, int(_state.get("count", 0)))
	var growth := float(_state.get("growth", 0))
	var cycle := maxf(1.0, float(AquaCatalog.PENS.get(_species, {}).get("growth_cycles", 4)))
	var factor := lerpf(0.62, 1.2, clampf(growth / cycle, 0.0, 1.0))
	var healthy := clampf(float(_state.get("wellbeing", 100)) / 100.0, 0.0, 1.0)
	var room := water.grow(-20)
	for index in range(count):
		var phase := _clock * (0.57 + 0.14 * healthy) * (1.0 + index % 2 * 0.09) + index * 2.29
		var middle := (float(index) + 1.0) / (count + 1.0)
		var position := room.position + room.size * Vector2(clampf(middle + 0.11 * sin(phase), 0.03, 0.97), 0.47 + 0.18 * (index % 3) + sin(phase * 1.7) * 0.042)
		var facing := 1.0 if cos(phase) > 0.0 else -1.0
		if _species == "seaweed":
			position = room.position + room.size * Vector2(middle, 0.91)
		_draw_animal(position, factor, phase, facing)


func _draw_animal(at: Vector2, factor: float, phase: float, facing: float) -> void:
	var aspect := Vector2(factor * facing, factor)
	match _species:
		"eel":
			var eel := PackedVector2Array()
			for joint in range(18):
				eel.append(at + Vector2((joint - 9) * 3.6, sin(joint * 0.47 - phase * 2.4) * (3.0 + joint * 0.25)) * aspect)
			draw_polyline(eel, Color("#182a2b"), 7.5 * factor, true)
			draw_polyline(eel, Color("#b5a174"), 5.2 * factor, true)
			draw_circle(eel[-1], 3.6 * factor, Color("#d5c189"), true, -1.0, true)
			draw_circle(eel[-1] + Vector2(1.2 * facing, -1.6), 1.1, DARK, true, -1.0, true)
		"seaweed":
			for frond in range(4):
				var leaf := PackedVector2Array()
				for joint in range(9):
					var height := float(joint) / 8.0
					leaf.append(at + Vector2((frond - 1.5) * 14.0 * height + sin(height * 5.0 - phase) * 7.0 * height, -height * (37.0 - 4.0 * frond)) * factor)
				draw_polyline(leaf, Color("#86a858").lightened(float(frond) * 0.055), (4.7 - 0.45 * frond) * factor, true)
		"shrimp":
			var spine := PackedVector2Array([at + Vector2(-12, 6) * aspect, at + Vector2(-9, 0) * aspect, at + Vector2(-2, -5) * aspect, at + Vector2(7, -4) * aspect, at + Vector2(12, 0) * aspect])
			draw_polyline(spine, Color("#ce9d83"), 6.8 * factor, true)
			for index in range(4):
				var leg := at + Vector2(-6.0 + 4.0 * index, 0) * aspect
				draw_line(leg, leg + Vector2(-4.0, 5.0 + sin(phase * 4.0 + index) * 2.0) * aspect, Color("#e8b897"), 1.2 * factor, true)
			for offset: float in [-7.0, -2.0]:
				draw_arc(at + Vector2(10, 0) * aspect, 8.0 * factor, offset * 0.1 - PI * (1.0 - facing) / 2.0, 0.11 - PI * (1.0 - facing) / 2.0, 8, Color("#eab896"), 1.1, true)
		_:
			var shape := PackedVector2Array()
			for point: Vector2 in [Vector2(-16, 0), Vector2(-8, -6), Vector2(5, -6), Vector2(16, 0), Vector2(5, 5), Vector2(-8, 4)]:
				shape.append(at + point * aspect)
			draw_colored_polygon(shape, Color("#b2d3d5"))
			var tail := sin(phase * 6.0) * 3.5
			draw_colored_polygon(PackedVector2Array([at + Vector2(-15, 0) * aspect, at + Vector2(-26, -6 + tail) * aspect, at + Vector2(-24, 6 + tail) * aspect]), Color("#7ca7af"))
			draw_line(at + Vector2(-8, -3) * aspect, at + Vector2(7, -3) * aspect, Color("#6c929b"), 1.6, true)
			draw_circle(at + Vector2(9, -1) * aspect, 1.5 * factor, DARK, true, -1.0, true)


func _draw_plumbing(water: Rect2) -> void:
	for part: String in ["flush", "oxygen", "power"]:
		if part not in _parts:
			continue
		var at := part_rect(part).get_center()
		var pipe := PackedVector2Array([Vector2(water.end.x - 3, at.y + 7), Vector2(water.end.x + 11, at.y + 7), Vector2(water.end.x + 11, at.y), Vector2(part_rect(part).position.x + 5, at.y)])
		draw_polyline(pipe, DARK, 11.0, true)
		draw_polyline(pipe, BRONZE if part == "power" else STEEL, 6.0, true)
		draw_polyline(pipe, EDGE if part != "power" else UI.WARNING.darkened(0.32), 1.7, true)


func _draw_part(part: String, box: Rect2) -> void:
	draw_style_box(UI.plate(Color("#1d404c"), _part_tint(part), 6, 0, 0), box)
	var at := box.position + Vector2(20, box.size.y * 0.5)
	var color := _part_tint(part)
	match part:
		"feed":
			draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -10), at + Vector2(10, -10), at + Vector2(3, 1), at + Vector2(3, 10), at + Vector2(-3, 10), at + Vector2(-3, 1)]), BRONZE)
			draw_line(at + Vector2(-12, -11), at + Vector2(12, -11), EDGE, 2.0, true)
			for offset in range(3):
				draw_circle(at + Vector2(offset * 4 - 4, 14), 1.4, UI.WARNING, true, -1.0, true)
		"oxygen":
			draw_circle(at, 9.0, STEEL, true, -1.0, true)
			draw_circle(at, 6.0, DARK, true, -1.0, true)
			draw_circle(at + Vector2(4, -7), 4.7, color, false, 1.3, true)
		"flush":
			draw_circle(at, 9.5, BRONZE, false, 2.2, true)
			draw_line(at + Vector2(-7, -6), at + Vector2(7, 6), BRONZE, 2.0, true)
			draw_line(at + Vector2(7, -6), at + Vector2(-7, 6), BRONZE, 2.0, true)
			draw_circle(at, 3.0, EDGE, true, -1.0, true)
		"power":
			draw_rect(Rect2(at - Vector2(9, 11), Vector2(18, 22)), DARK)
			var live := bool(_state.get("generator_on", false))
			draw_line(at + Vector2(-5, 7), at + Vector2(5, -7 if live else 2), BRONZE, 3.5, true)
			draw_circle(at + Vector2(6, -8), 2.8, UI.MINT if live else STEEL, true, -1.0, true)
		"harvest", "intake":
			draw_arc(at, 10, 0.16, PI - 0.16, 10, color, 2.1, true)
			draw_line(at + Vector2(-11, 0), at + Vector2(11, 0), BRONZE, 2.4, true)
			for offset in range(-1, 2):
				draw_line(at + Vector2(5 * offset, 1), at + Vector2(3 * offset, 8), color, 0.9, true)
	_text(PART_LABELS[part], box.position + Vector2(37, box.size.y / 2.0 + 5.0), 13, UI.IVORY)


func _meter_row(box: Rect2) -> void:
	var available := maxf(0.0, box.size.x - 16)
	var width := available / 3.0
	var entries := [
		["水质", "%d%%" % int(_state.get("quality", 100)), float(_state.get("quality", 100)) / 100.0],
		["状态", "%d%%" % int(_state.get("wellbeing", 100)), float(_state.get("wellbeing", 100)) / 100.0],
		["存栏", "%d" % int(_state.get("count", 0)), float(_state.get("count", 0)) / maxf(1.0, float(AquaCatalog.PENS.get(_species, {}).get("capacity", 1)))],
	]
	for index in range(entries.size()):
		var at := box.position + Vector2((width + 8.0) * index, 0)
		var frame := Rect2(at, Vector2(width, box.size.y))
		draw_style_box(UI.plate(DARK, Color("#345b59"), 5, 0, 0), frame)
		_text(entries[index][0], at + Vector2(6, 17), 12, EDGE)
		_text(entries[index][1], at + Vector2(6, 33), 13, UI.IVORY)
		var bar := clampf(float(entries[index][2]), 0.0, 1.0)
		draw_rect(Rect2(at + Vector2(6, 38), Vector2((width - 12.0) * bar, 3.0)), ACTIVE if bar >= 0.6 else UI.WARNING)


func _draw_operation(water: Rect2) -> void:
	if _effect.is_empty():
		return
	var time := _clock - _operation_started
	var fade := 1.0 - time / 1.35
	if _effect == "oxygen":
		for index in range(7):
			var shift := fposmod(time * 0.72 + index * 0.112, 1.0)
			var at := water.end - Vector2(46 + sin(time * 8.0 + index) * 9.0 + index * 2.0, 14 + (water.size.y - 26.0) * shift)
			draw_circle(at, 2.5 + index % 3, Color(0.64, 0.91, 0.97, fade * 0.8), false, 1.1, true)
	elif _effect == "flush":
		for index in range(8):
			var shift := fposmod(time * 0.61 + 0.27 * index, 1.0)
			var at := water.position + Vector2(33.0 + (water.size.x - 66.0) * shift, water.size.y * (0.22 + 0.067 * index))
			draw_line(at - Vector2(22, 0), at, Color(0.66, 0.91, 0.96, fade * 0.53), 1.5, true)
	elif _effect == "feed":
		for index in range(8):
			var at := water.position + Vector2(68.0 + 8.0 * index + sin(time * 4.0 + index) * 13.0, 9.0 + minf(1.0, 0.72 * time + index * 0.024) * (water.size.y - 22.0))
			draw_circle(at, 2.3, Color(0.93, 0.76, 0.35, fade), true, -1.0, true)
	elif _effect == "stock":
		var at := water.position + Vector2(water.size.x * 0.35, 37.0)
		for index in range(3):
			var radius := 8.0 + time * 17.0 + index * 4.0
			draw_circle(at, radius, Color(0.66, 0.91, 0.96, fade * 0.55), false, 1.1, true)


func _part_tint(part: String) -> Color:
	if part == _target or part == _effect:
		return ACTIVE
	return EDGE if part == _hover else STEEL


func _bolt(at: Vector2) -> void:
	draw_circle(at, 3.8, STEEL, true, -1.0, true)
	draw_line(at - Vector2(2, 1), at + Vector2(2, 1), DARK, 1.0, true)


func _text(caption: String, at: Vector2, font_size: int, color: Color) -> void:
	draw_string(get_theme_default_font(), at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


class PartTarget extends Button:
	signal dropped(part: String, payload: Variant)
	var accepts: Callable
	var part: String

	func _can_drop_data(_position: Vector2, payload: Variant) -> bool:
		return accepts.call(part, payload)

	func _drop_data(_position: Vector2, payload: Variant) -> void:
		if accepts.call(part, payload):
			dropped.emit(part, payload)
