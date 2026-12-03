extends Control

signal material_dropped(payload: Dictionary)
signal dial_pressed
signal apparatus_pressed
signal lever_pulled

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const BROTH := Color("#ba814b")
const LEAF := Color("#a2b577")
const INK := Color("#111e2b")
const STEEL := Color("#b5b7b0")
const COPPER := Color("#d19d73")
const OXIDE := Color("#678d89")

var _mode := "chemistry"
var _family := "chemistry"
var _outline: Color
var _steel: Color
var _fitting: Color
var _recess: Color
var _highlight: Color
var _device := ""
var _inputs: Array = []
var _loaded: Dictionary = {}
var _setting := 0
var _sealed := false
var _finished := false
var _clock := 0.0
var _pulse := 0.0
var _hover := false
var _charge_target := false
var _has_dial := false
var material_drop_allowed: Callable
var commit_available := false
var _pulling := false
var _pull_position := 0.0
var _pull_start := Vector2.ZERO
var _gesture_start := Vector2.INF
var _gesture_last := Vector2.ZERO
var _gesture_progress := 0.0
var _stir_turn := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(362, 216)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	set_process(false)
	_apply_palette("chemistry")


func update_scene(mode: String, inputs: Array, loaded: Dictionary, setting: int, sealed: bool, finished: bool, charge_target: bool, has_dial: bool, device: String, family: String) -> void:
	_mode = mode
	if family != _family:
		_apply_palette(family)
	_device = device
	_inputs = inputs
	_loaded = loaded.duplicate()
	_setting = setting
	_sealed = sealed
	_finished = finished
	_charge_target = charge_target
	_has_dial = has_dial
	if not commit_available:
		_pulling = false
		_pull_position = 0.0
	if not charge_target:
		_gesture_start = Vector2.INF
		_gesture_progress = 0.0
		_stir_turn = 0.0
	set_process(_setting > 0 or _sealed or _pulse > 0.0)
	queue_redraw()


func _apply_palette(family: String) -> void:
	_family = family
	_highlight = Color("#8acfe1") if family == "chemistry" else Color("#f0b184")
	_recess = INK.lerp(UI.surface(family, 2), 0.32)
	_outline = _recess.darkened(0.38)
	_steel = STEEL.lerp(UI.ink(family), 0.17)
	_fitting = COPPER


func animate_charge() -> void:
	_pulse = 1.0
	set_process(true)
	queue_redraw()


func _set_hover(value: bool) -> void:
	_hover = value
	queue_redraw()


func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, 20.0)
	_pulse = maxf(0.0, _pulse - delta * 1.2)
	if _setting == 0 and not _sealed and _pulse <= 0.0:
		set_process(false)
	queue_redraw()


func _dial_position() -> Vector2:
	return Vector2(size.x - 57.0, size.y * 0.53)


func _lever_position() -> Vector2:
	return _drawing_point(_part_offset(true))


func _prepare_position() -> Vector2:
	return _drawing_point(_part_offset(false))


func _drawing_center() -> Vector2:
	return size * Vector2(0.42, 0.45)


func _drawing_scale() -> float:
	return minf(1.42, minf(size.y / 190.0, size.x / 378.0))


func _drawing_point(offset: Vector2) -> Vector2:
	return _drawing_center() + offset * _drawing_scale()


func _part_offset(commit: bool) -> Vector2:
	if _mode == "medical":
		return Vector2(0, 7) if commit else Vector2(0, -16)
	if _mode == "dining":
		return Vector2(57, 21) if commit else Vector2(-14, 25)
	match _device:
		"pot": return Vector2(118, 7) if commit else Vector2(29, -48)
		"skillet": return Vector2(134, -23)
		"oven": return Vector2(0, -53) if commit else Vector2(0, 42)
		"isotope_analyzer", "analyzer": return Vector2(83, 27) if commit else Vector2(0, 57)
		"organic_mill", "biopolymer_press": return Vector2(83, -24) if commit else Vector2(0, -36)
		"air_separator", "gas_compressor", "scrubber": return Vector2(118, 40) if commit else Vector2(-116, 40)
		"filter": return Vector2(110, 28) if commit else Vector2(-111, 28)
		"screen": return Vector2(119, 2) if commit else Vector2(-19, -36)
		"furnace": return Vector2(79, -13) if commit else Vector2(0, 48)
		"mill", "mold": return Vector2(75, 24) if commit else Vector2(0, -24)
		_: return Vector2(minf(size.x * 0.18, 65.0 if _device == "fermentation_vat" else 79.0) + 28.0, 33.0) if commit else Vector2(0, -56)


func _gesture_direction(commit: bool) -> Vector2:
	if _mode == "dining":
		return Vector2.RIGHT
	match _device:
		"pot", "skillet": return Vector2.UP
		"oven": return Vector2.DOWN if commit else Vector2.UP
		"isotope_analyzer", "analyzer": return Vector2.RIGHT if commit else Vector2.UP
		"air_separator", "gas_compressor", "scrubber", "filter", "screen": return Vector2.RIGHT
		"furnace": return Vector2.RIGHT if commit else Vector2.UP
		_: return Vector2.DOWN


func gesture_hint(commit: bool) -> String:
	if _mode == "medical":
		return "向下压住台面上的压杆" if commit else "把夹杆向下合拢"
	if _mode == "dining":
		return "把餐盘向右送出" if commit else "把餐盘向右推到台面中央"
	match _device:
		"pot": return "向上提起右侧锅耳" if commit else "按住锅勺，在锅里绕圈"
		"skillet": return "向上抬锅柄，将锅离火" if commit else "按住炒锅柄向上翻动食材"
		"oven": return "向下拉开炉门" if commit else "把烤盘向上推入烤箱"
		"isotope_analyzer", "analyzer": return "向右推读数开关" if commit else "向上推进样品架"
		"organic_mill": return "向下压开传动手柄" if commit else "把进料罩向下合拢"
		"biopolymer_press": return "向下压住冲压手柄" if commit else "向下扣紧模框"
		"air_separator", "gas_compressor", "scrubber": return "向右推开出口阀" if commit else "向右推开进气阀"
		"filter": return "向右推开滤液出口阀" if commit else "向右推开进液阀"
		"screen": return "向右拨开出料挡板" if commit else "把筛盘向右推进导轨"
		"furnace": return "向右推开炉口锁扣" if commit else "把托盘向上送入炉膛"
		"mill": return "向下压开传动手柄" if commit else "把加料罩向下压紧"
		"mold": return "向下压住成形压杆" if commit else "把上模向下扣合"
		_: return "向下拉动右侧出料阀" if commit else "把槽盖向下压紧"


func _uses_stirring() -> bool:
	return _mode == "kitchen" and _device == "pot"


func _apparatus_bounds() -> Rect2:
	return Rect2(size.x * 0.10, size.y * 0.10, size.x * 0.67, size.y * 0.71)


func _can_drop_data(local_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and _apparatus_bounds().has_point(local_position) and not _sealed and material_drop_allowed.is_valid() and material_drop_allowed.call(data)


func _drop_data(_position: Vector2, data: Variant) -> void:
	material_dropped.emit(data)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _gesture_start.is_finite():
			if _uses_stirring():
				var bowl := _drawing_point(Vector2(0, -17))
				var next: Vector2 = event.position - bowl
				var last := _gesture_last - bowl
				if next.length() > 10.0 and last.length() > 10.0 and next.length() < 140.0:
					_stir_turn += last.angle_to(next)
				_gesture_progress = clampf(absf(_stir_turn) / 3.5, 0.0, 1.0)
			else:
				_gesture_progress = clampf(_gesture_direction(false).dot(event.position - _gesture_start) / 28.0, 0.0, 1.0)
			_gesture_last = event.position
			queue_redraw()
			accept_event()
		if _pulling:
			_pull_position = clampf(_gesture_direction(true).dot(event.position - _pull_start) / 31.0, 0.0, 1.0)
			queue_redraw()
			accept_event()
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if _gesture_start.is_finite():
			var prepared := _charge_target and _gesture_progress >= 0.88
			_gesture_start = Vector2.INF
			_gesture_progress = 0.0
			_stir_turn = 0.0
			queue_redraw()
			accept_event()
			if prepared:
				apparatus_pressed.emit()
			return
		if _pulling:
			var completed: bool = commit_available and _gesture_direction(true).dot(event.position - _pull_start) >= 25.0
			_pulling = false
			_pull_position = 0.0
			queue_redraw()
			accept_event()
			if completed:
				lever_pulled.emit()
		return
	if commit_available and event.position.distance_to(_lever_position()) < 23.0:
		_pulling = true
		_pull_start = event.position
		accept_event()
	elif _has_dial and event.position.distance_to(_dial_position()) < 29:
		dial_pressed.emit()
		accept_event()
	elif _charge_target and event.position.distance_to(_prepare_position()) < 24.0:
		_gesture_start = event.position
		_gesture_last = event.position
		_gesture_progress = 0.0
		_stir_turn = 0.0
		accept_event()


func _draw() -> void:
	var desk := Rect2(Vector2(1, 1), size - Vector2(2, 2))
	draw_style_box(UI.plate(_recess, COPPER.darkened(0.37), 4, 0, 0), desk)
	_draw_housing(desk)
	var center := _drawing_center()
	var apparatus_scale := _drawing_scale()
	var drawing_origin := center * (1.0 - apparatus_scale)
	draw_set_transform(drawing_origin, 0.0, Vector2.ONE * apparatus_scale)
	if _mode == "kitchen":
		match _device:
			"skillet": _draw_skillet(center)
			"oven": _draw_oven(center)
			_: _draw_kitchen(center)
	elif _mode == "dining":
		_draw_table(center)
	elif _mode == "medical":
		_draw_medical_table(center)
	else:
		match _device:
			"organic_mill", "biopolymer_press": _draw_press(center)
			"isotope_analyzer", "analyzer": _draw_analyzer(center)
			"air_separator", "gas_compressor", "scrubber": _draw_gas_plant(center)
			"filter": _draw_filter(center)
			"screen": _draw_screen(center)
			"furnace": _draw_furnace(center)
			"mill", "mold": _draw_press(center)
			_: _draw_chemistry(center)
	_draw_staged_items(center)
	draw_set_transform(Vector2.ZERO)
	if _has_dial:
		_draw_dial()
	if _charge_target or commit_available:
		_draw_operating_part()
	if _hover and not _sealed and get_viewport().gui_is_dragging():
		draw_style_box(UI.plate(Color.TRANSPARENT, _highlight, 3, 0, 0), _apparatus_bounds())


func _draw_housing(desk: Rect2) -> void:
	var pad := desk.grow(-11)
	draw_rect(pad, _recess.lightened(0.07))
	for index in range(5):
		var y := 14.0 + index * (size.y - 28.0) / 4.0
		draw_line(Vector2(12, y), Vector2(size.x - 12, y), Color(_steel, 0.065), 1.0)
	var work_surface_y := size.y * 0.80
	var surface := PackedVector2Array([Vector2(12, work_surface_y), Vector2(size.x - 13, work_surface_y), Vector2(size.x - 13, size.y - 13), Vector2(13, size.y - 13)])
	draw_colored_polygon(surface, OXIDE.darkened(0.33) if _family == "chemistry" else COPPER.darkened(0.53))
	draw_line(Vector2(13, work_surface_y + 1), Vector2(size.x - 14, work_surface_y + 1), Color(_fitting, 0.69), 1.0, true)
	draw_line(Vector2(13, work_surface_y + 8), Vector2(size.x - 14, work_surface_y + 8), Color(_outline, 0.54), 1.0)
	for x: float in [12.0, size.x - 12.0]:
		for y: float in [12.0, size.y - 12.0]:
			var center := Vector2(x, y)
			draw_circle(center, 4.2, _outline, true, -1.0, true)
			draw_circle(center, 3.1, _steel.darkened(0.36), true, -1.0, true)
			draw_line(center + Vector2(-1.7, 1.1), center + Vector2(1.7, -1.1), _outline, 1.0, true)

	# Riveted edge and ventilation on the narrow control side.
	var edge_x := size.x - 27.0
	for index in range(6):
		var y := 27.0 + index * 7.0
		draw_line(Vector2(edge_x - 12, y), Vector2(edge_x, y), _outline, 3.0, true)
		draw_line(Vector2(edge_x - 12, y + 1), Vector2(edge_x, y + 1), Color(_steel, 0.44), 1.0, true)


func _draw_medical_table(center: Vector2) -> void:
	var plate := Rect2(center + Vector2(-103, -52), Vector2(206, 113))
	draw_style_box(UI.plate(Color("#484151"), _steel, 19, 0, 0), plate)
	draw_style_box(UI.plate(Color("#837587"), _outline, 12, 0, 0), plate.grow(-9))
	for index in range(5):
		var y := plate.position.y + 17.0 + index * 18.0
		draw_line(Vector2(plate.position.x + 15.0, y), Vector2(plate.end.x - 15.0, y), Color(_steel, 0.35), 1.0, true)
	if not _loaded.is_empty() or _finished:
		var material := Color("#b8a284") if _device == "medical_repair_splint" else Color("#e3d1c0")
		var piece := Rect2(center + Vector2(-61, -24), Vector2(121, 54))
		draw_style_box(UI.plate(material, _outline, 4, 0, 0), piece)
		for fold in range(3):
			var x := piece.position.x + 29.0 * (fold + 1)
			draw_line(Vector2(x, piece.position.y + 3.0), Vector2(x, piece.end.y - 3.0), material.darkened(0.32), 1.0, true)
	for side in [-1.0, 1.0]:
		var fastener := center + Vector2(side * 77.0, -35.0)
		draw_circle(fastener, 8.0, _outline, true, -1.0, true)
		draw_circle(fastener, 5.0, _fitting, true, -1.0, true)
	var squeeze := 7.0 + 13.0 * _pull_position if _sealed else lerpf(-16.0, 7.0, _gesture_progress)
	draw_line(center + Vector2(-77, squeeze), center + Vector2(77, squeeze), _outline, 14.0, true)
	draw_line(center + Vector2(-76, squeeze - 1.0), center + Vector2(76, squeeze - 1.0), _steel, 8.0, true)
	draw_circle(center + Vector2(0.0, squeeze - 1.0), 9.0, Color("#b995ad"), true, -1.0, true)


func _draw_kitchen(center: Vector2) -> void:
	var radius := minf(size.x * 0.235, 112.0)
	var counter := center + Vector2(0, 57)
	_ellipse(counter, Vector2(radius + 18, 24), _outline)
	_ellipse(counter, Vector2(radius + 3, 16), _steel.darkened(0.4))
	_draw_flame(center + Vector2(0, 65), radius)
	center.y -= 16.0 * _pull_position
	var pot := Rect2(center.x - radius, center.y - 20, radius * 2.0, 73)
	draw_style_box(UI.plate(_recess.lightened(0.11), _outline, 20, 0, 0), pot)
	_ellipse(center + Vector2(0, -20), Vector2(radius + 1.0, 20), _steel)
	_ellipse(center + Vector2(0, -20), Vector2(radius - 7.0, 14), _outline)
	if not _loaded.is_empty() or _finished:
		_ellipse(center + Vector2(0, -17), Vector2(radius - 9.0, 10.0), BROTH)
	if _sealed:
		var spoon := center + Vector2(sin(_clock * 7.0) * 18.0, -19)
		draw_line(spoon, spoon + Vector2(36, -44), UI.PAPER, 5, true)
		_ellipse(spoon + Vector2(-1, 3), Vector2(12, 6), _fitting)
	if _setting > 0 and (not _loaded.is_empty() or _finished):
		for strand in range(3):
			var steam := PackedVector2Array()
			for step in range(13):
				var height := float(step) * 3.5
				var sway := sin(height * 0.085 - _clock * 3.4 + strand * 2.0) * height * 0.19
				steam.append(center + Vector2((strand - 1) * radius * 0.40 + sway, -27.0 - height))
			draw_polyline(steam, Color(0.84, 0.93, 0.87, 0.45), 2.2, true)
	for side in [-1.0, 1.0]:
		var handle := center + Vector2(side * (radius + 12.0), 7)
		draw_line(handle, handle + Vector2(side * 12.0, -4), _outline, 11.0, true)
		draw_line(handle, handle + Vector2(side * 12.0, -4), _steel, 5.0, true)
	if _finished:
		_draw_serving(center + Vector2(radius + 44.0, 41))


func _draw_skillet(center: Vector2) -> void:
	var burner := center + Vector2(0, 45)
	_ellipse(burner, Vector2(106, 26), _outline)
	_ellipse(burner, Vector2(91, 18), _steel.darkened(0.38))
	_draw_flame(burner + Vector2(0, 8), 95.0)
	var pan := center + Vector2(0, -10 - absf(sin(_clock * 8.0)) * 13.0 * _pulse - 18.0 * maxf(_gesture_progress, _pull_position))
	draw_line(pan + Vector2(63, 8), pan + Vector2(147, -18), _outline, 16.0, true)
	draw_line(pan + Vector2(95, -2), pan + Vector2(139, -16), _fitting, 9.0, true)
	_ellipse(pan + Vector2(0, 8), Vector2(94, 31), _recess)
	_ellipse(pan, Vector2(94, 31), _steel)
	_ellipse(pan, Vector2(86, 26), _recess.lightened(0.08))
	if not _loaded.is_empty() and _setting > 0:
		for index in range(6):
			var phase := fposmod(_clock * 1.3 + index * 0.19, 1.0)
			var spark := pan + Vector2((index - 2.5) * 14.0, 7.0 - phase * 31.0)
			draw_circle(spark, 1.5, Color(0.92, 0.74, 0.46, 1.0 - phase), true, -1.0, true)
	if _finished:
		_draw_serving(center + Vector2(128, 50))


func _draw_oven(center: Vector2) -> void:
	var body := Rect2(center + Vector2(-113, -67), Vector2(226, 126))
	draw_style_box(UI.plate(_steel.darkened(0.24), _outline, 15, 0, 0), body)
	var cavity := Rect2(center + Vector2(-91, -43), Vector2(182, 72))
	var glow := Color("#a8683d").lerp(Color("#e5a35e"), float(_setting) / 3.0)
	draw_style_box(UI.plate(_recess if _setting == 0 else glow.darkened(0.45), _fitting, 9, 0, 0), cavity)
	for index in range(3):
		var y := cavity.position.y + 17 + index * 19
		draw_line(Vector2(cavity.position.x + 10, y), Vector2(cavity.end.x - 10, y), glow if _setting > 0 else _steel.darkened(0.3), 2.0, true)
	var shelf := center + Vector2(0, 10 + 25.0 * _pull_position if _sealed else lerpf(40.0, 10.0, _gesture_progress))
	draw_style_box(UI.plate(_outline, _steel, 7, 0, 0), Rect2(shelf - Vector2(77, 10), Vector2(154, 20)))
	if _sealed:
		draw_style_box(UI.plate(Color(0.74, 0.80, 0.71, 0.13), _steel, 9, 0, 0), cavity)
	draw_line(center + Vector2(-44, -53), center + Vector2(44, -53), _outline, 5.0, true)
	if _finished:
		_draw_serving(center + Vector2(132, 49))


func _draw_serving(center: Vector2) -> void:
	_ellipse(center, Vector2(27, 15), UI.PAPER)
	_ellipse(center, Vector2(19, 9), Color("#af8350"))
	_ellipse(center + Vector2(-3, 0), Vector2(9, 4), LEAF.darkened(0.12))


func _draw_flame(center: Vector2, radius: float) -> void:
	if _setting == 0:
		return
	for i in range(7):
		var tip := 0.5 + 0.5 * sin(_clock * 15.0 + i * 1.6)
		var x := (i - 3) * radius * 0.22
		var weight := 7.0 + _setting * 3.0 + tip * 4.0
		var points := PackedVector2Array([center + Vector2(x - 8, -3), center + Vector2(x + 2, -weight), center + Vector2(x + 8, -3)])
		draw_colored_polygon(points, Color("#f4bd6d") if i % 2 == 0 else Color("#cf733c"))


func _draw_table(center: Vector2) -> void:
	center += Vector2(4, 18)
	_ellipse(center + Vector2(2, 7), Vector2(105, 57), _outline)
	_ellipse(center, Vector2(95, 51), UI.CREAM)
	_ellipse(center, Vector2(78, 39), _fitting.lightened(0.18))
	_ellipse(center, Vector2(73, 36), UI.PAPER)
	if not _loaded.is_empty():
		_ellipse(center, Vector2(48, 19), color_for_food())
		_ellipse(center + Vector2(-11, 0), Vector2(12, 6), LEAF.darkened(0.19))
		_ellipse(center + Vector2(17, 5), Vector2(9, 5), _highlight.darkened(0.39))
	for x in [-116.0, 115.0]:
		draw_line(center + Vector2(x, -26), center + Vector2(x - 1, 25), _steel, 4.0, true)
	_ellipse(center + Vector2(-116, -28), Vector2(7, 11), _steel)
	draw_line(center + Vector2(115, -35), center + Vector2(111, -4), _steel, 7.0, true)


func color_for_food() -> Color:
	return Color("#ac7653") if _sealed else Color("#c19a62")

func _draw_press(center: Vector2) -> void:
	draw_style_box(UI.plate(_outline, _steel, 7, 0, 0), Rect2(center + Vector2(-107, 48), Vector2(211, 21)))
	for x in [-96.0, 93.0]:
		draw_line(center + Vector2(x, -58), center + Vector2(x, 50), _outline, 18.0, true)
		draw_line(center + Vector2(x, -58), center + Vector2(x, 50), _steel, 8.0, true)
	draw_style_box(UI.plate(_steel, _outline, 8, 0, 0), Rect2(center + Vector2(-105, -65), Vector2(208, 20)))
	if _device in ["biopolymer_press", "mold"]:
		var ram := 12.0 + 18.0 * _pull_position if _sealed or _finished else lerpf(-14.0, 12.0, _gesture_progress)
		ram += sin(_clock * 8.0) * _pulse * 4.0
		draw_line(center + Vector2(0, -45), center + Vector2(0, ram), _fitting, 18.0, true)
		draw_style_box(UI.plate(_steel, _outline, 6, 0, 0), Rect2(center + Vector2(-58, ram), Vector2(116, 17)))
		var mold := Rect2(center + Vector2(-64, 30), Vector2(128, 17))
		draw_style_box(UI.plate(_fitting if _finished else _recess, _steel, 6, 0, 0), mold)
	else:
		var hood := -20.0 if _sealed or _finished else lerpf(-40.0, -20.0, _gesture_progress)
		var shield := PackedVector2Array([center + Vector2(-66, hood), center + Vector2(65, hood), center + Vector2(44, hood + 30), center + Vector2(-45, hood + 30)])
		draw_colored_polygon(shield, _fitting)
		for x in [-31.0, 28.0]:
			var wheel := center + Vector2(x, 21)
			draw_circle(wheel, 25, _outline, true, -1.0, true)
			draw_circle(wheel, 21, _steel, true, -1.0, true)
			for spoke in range(7):
				var ray := Vector2.from_angle(spoke * TAU / 7.0 + (_clock * x * 0.08 if _sealed else 0.0))
				draw_line(wheel + ray * 7, wheel + ray * 19, _recess, 3.0, true)
			draw_circle(wheel, 7.0, _fitting, true, -1.0, true)
		if _finished:
			_ellipse(center + Vector2(62, 53), Vector2(16, 5), Color("#d8b66a"))


func _draw_analyzer(center: Vector2) -> void:
	draw_style_box(UI.plate(_steel.darkened(0.25), _outline, 17, 0, 0), Rect2(center + Vector2(-113, -67), Vector2(226, 122)))
	var scope := Rect2(center + Vector2(-92, -49), Vector2(184, 53))
	draw_style_box(UI.plate(_recess, _steel, 8, 0, 0), scope)
	for index in range(1, 6):
		var x := scope.position.x + float(index) * scope.size.x / 6.0
		draw_line(Vector2(x, scope.position.y + 5), Vector2(x, scope.end.y - 5), UI.surface(_family, 1), 1.0, true)
	var trace := PackedVector2Array()
	var amplitude := 1.0 if _finished else (0.55 + sin(_clock * 5.0) * 0.24 if _sealed else 0.07)
	for index in range(41):
		var fraction := float(index) / 40.0
		var peak := exp(-pow((fraction - 0.32) * 26.0, 2.0)) * 29.0 + exp(-pow((fraction - 0.72) * 20.0, 2.0)) * 18.0
		trace.append(Vector2(scope.position.x + 8 + fraction * (scope.size.x - 16), scope.end.y - 9 - peak * amplitude))
	draw_polyline(trace, _highlight, 2.2, true)
	var slide := 24.0 if _sealed or _finished else lerpf(43.0, 24.0, _gesture_progress)
	var tray := Rect2(center + Vector2(-65, slide), Vector2(130, 27))
	draw_style_box(UI.plate(_outline, _fitting, 7, 0, 0), tray)
	for x in [-35.0, 0.0, 35.0]:
		_ellipse(tray.get_center() + Vector2(x, -2), Vector2(10, 5), _steel if _loaded.is_empty() else _highlight)


func _draw_gas_plant(center: Vector2) -> void:
	var columns: Array = {
		"air_separator": [Vector3(-38, 127, 41), Vector3(18, 118, 41), Vector3(71, 108, 38)],
		"gas_compressor": [Vector3(-30, 59, 66), Vector3(48, 96, 60)],
		"scrubber": [Vector3(-25, 134, 53), Vector3(55, 93, 54)],
	}[_device]
	var active := _sealed or _finished
	var inlet := center + Vector2(-116, 40)
	var outlet := center + Vector2(118, 40)
	var route := PackedVector2Array([inlet, center + Vector2(-47, 40), center + Vector2(-47, -52), center + Vector2(70, -52), center + Vector2(70, 40), outlet])
	draw_polyline(route, _outline, 13.0, true)
	draw_polyline(route, _fitting, 7.0, true)
	for stage: Vector3 in columns:
		var column := Rect2(center + Vector2(stage.x - stage.z * 0.5, 65 - stage.y), Vector2(stage.z, stage.y))
		draw_style_box(UI.plate(_steel.darkened(0.14), _outline, 15, 0, 0), column)
		draw_style_box(UI.plate(_recess, _steel.lightened(0.18), 8, 0, 0), column.grow(-7.0))
		for index in range(5):
			var y := column.position.y + 17 + (stage.y - 35) * float(index) / 4.0
			var hatch := _highlight if active and index % 2 == 0 else _steel.darkened(0.24)
			draw_line(Vector2(column.position.x + 10, y), Vector2(column.end.x - 10, y), hatch, 2.0, true)
		if active:
			var flow := fposmod(_clock * 33.0 + absf(stage.x), stage.y - 22.0)
			draw_circle(Vector2(column.get_center().x, column.end.y - 11.0 - flow), 3.0, _highlight, true, -1.0, true)
	var gauge := center + Vector2(-88, -9)
	draw_circle(gauge, 23, _outline, true, -1.0, true)
	draw_circle(gauge, 19, _steel, true, -1.0, true)
	var angle := -2.26 + (0.57 * sin(_clock * 4.0) + 0.9 if active else 0.0)
	draw_line(gauge, gauge + Vector2.from_angle(angle) * 13.0, _fitting.darkened(0.22), 3.0, true)
	for valve in [inlet, outlet]:
		draw_circle(valve, 9.0, _outline, true, -1.0, true)
		draw_line(valve + Vector2(-6, -8 if active else 0), valve + Vector2(6, 8 if active else 0), _fitting, 4.0, true)


func _draw_filter(center: Vector2) -> void:
	var active := _sealed or _finished
	var intake := center + Vector2(-111, 28)
	var outlet := center + Vector2(110, 28)
	var piping := PackedVector2Array([intake, intake + Vector2(27, 0), intake + Vector2(27, -68), outlet + Vector2(-27, -68), outlet + Vector2(-27, 0), outlet])
	draw_polyline(piping, _outline, 15.0, true)
	draw_polyline(piping, _fitting, 8.0, true)
	for index in range(3):
		var x := (index - 1) * 52.0
		var cartridge := Rect2(center + Vector2(x - 17.0, -43), Vector2(34, 96.0 - index * 9.0))
		draw_style_box(UI.plate(_steel, _outline, 12, 0, 0), cartridge)
		draw_rect(Rect2(cartridge.position + Vector2(5, 18), Vector2(24, cartridge.size.y - 33.0)), _recess.lightened(0.12))
		for band in range(3):
			var y := cartridge.position.y + 25.0 + band * 14.0
			draw_line(Vector2(cartridge.position.x + 6.0, y), Vector2(cartridge.end.x - 6.0, y), _highlight if active else OXIDE, 2.0)
	for point in [intake, outlet]:
		draw_circle(point, 12.0, _outline, true, -1.0, true)
		draw_line(point + Vector2(-8, 0), point + Vector2(8, 0), _fitting, 4.0, true)


func _draw_screen(center: Vector2) -> void:
	var frame := Rect2(center + Vector2(-112, -46), Vector2(221, 91))
	draw_style_box(UI.plate(_steel.darkened(0.37), _fitting, 5, 0, 0), frame)
	draw_rect(frame.grow(-12), _outline)
	for index in range(13):
		var x := frame.position.x + 18.0 + index * 15.0
		draw_line(Vector2(x, frame.position.y + 14), Vector2(x, frame.end.y - 14), _steel.darkened(0.32), 1.6, true)
	for index in range(4):
		var y := frame.position.y + 17.0 + index * 17.0
		draw_line(Vector2(frame.position.x + 12, y), Vector2(frame.end.x - 12, y), Color(_steel, 0.42), 1.4, true)
	var feed := center + Vector2(-19 + (22.0 if _sealed else 0.0), -36)
	draw_style_box(UI.plate(_fitting, _outline, 3, 0, 0), Rect2(feed - Vector2(21, 7), Vector2(42, 14)))
	draw_line(center + Vector2(109, -19), center + Vector2(119, 22), _fitting, 6.0, true)


func _draw_furnace(center: Vector2) -> void:
	_draw_oven(center)
	var lock := center + Vector2(79, -13)
	draw_circle(lock, 11.0, _outline, true, -1.0, true)
	draw_line(lock, lock + Vector2(14.0, 0), _fitting, 5.0, true)


func _draw_chemistry(center: Vector2) -> void:
	var fermenter := _device == "fermentation_vat"
	var radius := minf(size.x * 0.18, 65.0 if fermenter else 79.0)
	var top := center + Vector2(0, -47)
	var bottom := center + Vector2(0, 65)
	var inlet := center.x - radius - 72.0
	draw_line(Vector2(inlet, bottom.y), Vector2(size.x * 0.69, bottom.y), _outline, 10.0, true)
	draw_polyline(PackedVector2Array([top + Vector2(0, -12), top + Vector2(0, -23), top + Vector2(radius + 28, -23), top + Vector2(radius + 28, 72)]), _fitting, 7.0, true)
	draw_polyline(PackedVector2Array([Vector2(inlet, bottom.y), Vector2(inlet, center.y - 5), Vector2(center.x - radius, center.y - 5)]), _fitting, 6.0, true)
	draw_style_box(UI.plate(_steel.darkened(0.23), _outline, 13, 0, 0), Rect2(top.x - radius, top.y, radius * 2.0, bottom.y - top.y))
	draw_style_box(UI.plate(_recess.lightened(0.12), _steel, 11, 0, 0), Rect2(top.x - radius + 11, top.y + 11, radius * 2.0 - 22, bottom.y - top.y - 22))
	var material_count := 0
	for quantity: int in _loaded.values():
		material_count += quantity
	var fill := clampf(float(material_count) * 0.16, 0.0, 1.0)
	if fill > 0.0 or _finished:
		var liquid_height := 17.0 + (fill if not _finished else 0.68) * 43.0
		var water := Rect2(top.x - radius + 16, bottom.y - liquid_height - 16, radius * 2.0 - 32, liquid_height)
		draw_style_box(UI.plate(_highlight.darkened(0.34), _highlight.darkened(0.15), 6, 0, 0), water)
		for i in range(6):
			var lift := fposmod(_clock * (13.0 + _setting * 7.0) + 14 * i, liquid_height)
			draw_circle(water.position + Vector2(water.size.x * (i + 1) / 7.0, liquid_height - lift), 2.0 + i % 2, _highlight.lightened(0.15), true, -1.0, true)
	for i in range(5):
		draw_line(top + Vector2(radius - 21, 21 + i * 13), top + Vector2(radius - 10, 21 + i * 13), _highlight.darkened(0.28), 1.2, true)
	var cap := top + Vector2(0, -5.0 if _sealed else lerpf(-14.0, -5.0, _gesture_progress))
	draw_style_box(UI.plate(_steel, _outline, 6, 0, 0), Rect2(cap.x - radius - 6, cap.y, radius * 2 + 12, 12))
	draw_rect(Rect2(cap.x - 15, cap.y - 5, 30, 6), _fitting)
	var sample := top + Vector2(radius + 28, 80)
	draw_style_box(UI.plate(_recess.lightened(0.24), _steel, 5, 0, 0), Rect2(sample.x - 11, sample.y - 13, 22, 34))
	if _sealed or _finished:
		var handle := Vector2.from_angle(_pull_position * 1.2) * 8.0
		draw_line(sample - handle, sample + handle, _fitting, 4.0, true)
	if _finished:
		draw_style_box(UI.plate(_highlight.darkened(0.22), Color.TRANSPARENT, 4, 0, 0), Rect2(sample.x - 7, sample.y + 2, 14, 15))
	if fermenter:
		var start := top + Vector2(-radius + 7, 15)
		var end := bottom + Vector2(-radius + 7, -10)
		var loop := PackedVector2Array([start, start + Vector2(-43, 0), end + Vector2(-43, 0), end])
		draw_polyline(loop, _outline, 11.0, true)
		draw_polyline(loop, _fitting, 6.0, true)
		var pump := (loop[1] + loop[2]) * 0.5
		draw_circle(pump, 15, _outline, true, -1.0, true)
		draw_circle(pump, 11, _steel, true, -1.0, true)
		var rotor := Vector2.from_angle(_clock * 8.0 if _sealed else 0.0) * 8.0
		draw_line(pump - rotor, pump + rotor, _fitting, 3.0, true)


func _draw_dial() -> void:
	var center := _dial_position()
	draw_circle(center, 26.0, _outline, true, -1.0, true)
	draw_circle(center, 23.0, _steel, true, -1.0, true)
	draw_circle(center, 15.7, _recess, true, -1.0, true)
	for step in range(4):
		var mark := Vector2.from_angle(-2.68 + step * 0.73)
		draw_line(center + mark * 18.0, center + mark * 22.0, UI.PAPER if step == _setting else _recess, 2.0, true)
	var hand := Vector2.from_angle(-2.68 + _setting * 0.73)
	draw_line(center, center + hand * 11.0, _fitting, 4.0, true)


func _draw_operating_part() -> void:
	var at := _lever_position() if commit_available else _prepare_position()
	var tint := UI.SIGNAL_ORANGE if commit_available else _highlight
	if _uses_stirring() and not commit_available:
		var bowl := _drawing_point(Vector2(0, -17))
		var spoon := _gesture_last if _gesture_start.is_finite() else at
		var reach := (spoon - bowl).limit_length(58.0)
		draw_line(spoon, bowl + reach * 0.58, _outline, 8.0, true)
		draw_line(spoon, bowl + reach * 0.58, UI.PAPER, 5.0, true)
		_ellipse(bowl + reach * 0.58, Vector2(7.0, 4.0), _fitting)
		draw_arc(bowl, 43.0, -PI * 0.9, -PI * 0.9 + TAU * maxf(_gesture_progress, 0.30), 28, tint, 2.0, true)
		return
	var direction := _gesture_direction(commit_available)
	var movement := _pull_position if commit_available else _gesture_progress
	var travel := 26.0
	var pointer := at + direction * travel * movement
	var side := direction.orthogonal()
	draw_line(at, at + direction * travel, Color(_outline, 0.72), 5.0, true)
	var arrow := at + direction * (travel + 7.0)
	draw_polyline(PackedVector2Array([arrow - direction * 5.0 - side * 4.0, arrow, arrow - direction * 5.0 + side * 4.0]), tint, 2.0, true)
	draw_circle(pointer, 9.5, _outline, true, -1.0, true)
	draw_circle(pointer, 7.5, tint, false, 2.0, true)
	draw_circle(pointer, 2.3, tint, true, -1.0, true)


func _draw_staged_items(center: Vector2) -> void:
	var tokens := PackedColorArray()
	for input: Dictionary in _inputs:
		var quantity := int(_loaded.get(input["id"], 0))
		var tint: Color = {"liquid": Color("#8fd2c1"), "food": Color("#dcb868"), "gas": Color("#dfded0"), "solid": Color("#cf9d72")}.get(str(input.get("kind", "")), _highlight)
		for i in range(mini(quantity, 6 - tokens.size())):
			tokens.append(tint)
	if _finished or tokens.is_empty() or _mode == "dining":
		return
	var height := 35.0
	if _mode == "kitchen":
		height = {"skillet": -8.0, "oven": 10.0 if _sealed else 38.0}.get(_device, -18.0)
	var origin := center + Vector2(-0.5 * (tokens.size() - 1) * 13.0, height)
	for index in range(tokens.size()):
		var sway := sin(index * 2.7 + _clock * 10.0) * 8.0 * _pulse
		_ellipse(origin + Vector2(index * 13.0, -sway), Vector2(4.6, 3.5), tokens[index])


func _ellipse(center: Vector2, radius: Vector2, tint: Color) -> void:
	var shape := PackedVector2Array()
	for index in range(40):
		var angle := index * TAU / 40.0
		shape.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(shape, tint)
