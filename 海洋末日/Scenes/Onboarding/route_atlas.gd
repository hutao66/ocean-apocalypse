extends Control

signal quest_selected(id: String)

const Routes := preload("res://Data/Onboarding/route_quests.gd")
const UI := preload("res://Scenes/Interface/ship_ui.gd")
const ART_PATH := "res://Assets/Onboarding/RouteCharts/%s.jpg"
const REVIEW_ART_PATH := "res://Assets/Onboarding/RouteCharts/LocalReview/%s.jpg"

var _family := "water"
var _chapter := ""
var _page := -1
var _positions: Dictionary[String, Vector2] = {}
var _progress: Dictionary = {}
var _selected := ""
var _buttons: Dictionary[String, Button] = {}
var _background: TextureRect


func _ready() -> void:
	clip_contents = true
	custom_minimum_size.y = 268
	_background = TextureRect.new()
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.show_behind_parent = true
	_background.modulate = Color(1.0, 0.96, 0.94, 0.89)
	add_child(_background)
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)


func present(chapter: String, page: int, selected: String, progress: Dictionary) -> void:
	_progress = progress
	_selected = selected
	var changed := chapter != _chapter or page != _page
	if chapter != _chapter:
		_chapter = chapter
		_family = Routes.CHAPTERS[chapter]["family"]
		var review_path := REVIEW_ART_PATH % chapter
		var show_review := OS.has_feature("editor") and ResourceLoader.exists(review_path)
		_background.texture = load(review_path if show_review else ART_PATH % chapter)
	if changed:
		_page = page
		for item: Button in _buttons.values():
			remove_child(item)
			item.queue_free()
		_buttons.clear()
		_positions.clear()
		var ids: Array = Routes.PAGES[chapter][page]["quests"]
		var columns := mini(4, ceili(ids.size() / 2.0))
		for index: int in ids.size():
			var id: String = ids[index]
			_positions[id] = Vector2((index % columns + 0.5) / columns, 0.32 if index < columns else 0.71)
			var task: Dictionary = Routes.QUESTS[id]
			var button := UI.button(task["label"], false, false, _family)
			UI.label_button(button, task["icon"])
			button.add_theme_font_size_override("font_size", 14)
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.pressed.connect(func(): quest_selected.emit(id))
			add_child(button)
			_buttons[id] = button
	_layout()
	_apply_states()
	queue_redraw()


func _layout() -> void:
	var width := clampf(size.x * 0.231, 69.0, 140.0)
	for id: String in _buttons:
		var button := _buttons[id]
		button.size = Vector2(width, 47.0)
		button.position = _point(id) - button.size * 0.5
	queue_redraw()


func _point(id: String) -> Vector2:
	return size * _positions[id]


func _apply_states() -> void:
	for id: String in _buttons:
		var button := _buttons[id]
		var state: int = _progress[id]["status"]
		var line := UI.accent(_family)
		var text_color := UI.ink(_family)
		var fill := UI.surface(_family, 2).lightened(0.05)
		match state:
			Routes.Status.LOCKED:
				line = Color("#799ba4")
				text_color = Color("#c3d0cf")
			Routes.Status.AVAILABLE:
				fill = UI.surface(_family, 1)
			Routes.Status.DONE:
				line = UI.SUCCESS
				fill = Color("#203f34")
				text_color = UI.SUCCESS
		if id == _selected:
			line = UI.accent(_family)
			fill = line
			text_color = UI.surface(_family, 2)
		for theme_state: String in ["normal", "hover", "pressed"]:
			var shade := fill if theme_state == "normal" else fill.lightened(0.12)
			var style := UI.plate(shade, line, 22, 8, 5)
			style.set_border_width_all(2 if id == _selected else 1)
			button.add_theme_stylebox_override(theme_state, style)
		for theme_state: String in ["", "hover_", "pressed_", "hover_pressed_", "focus_"]:
			button.add_theme_color_override("font_%scolor" % theme_state, text_color)
			button.add_theme_color_override("icon_%scolor" % ("normal_" if theme_state.is_empty() else theme_state), text_color)
		button.tooltip_text = ["待前置", "可进行", "已完成"][state]


func _draw() -> void:
	if _chapter.is_empty():
		return
	var trim := UI.accent(_family)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.08, 0.12, 0.28))
	for x in range(26, int(size.x), 42):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(trim, 0.08))
	for y in range(22, int(size.y), 42):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(trim, 0.09))
	draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(trim, 0.32), false, 1.0)
	for id: String in _buttons:
		for dependency: String in Routes.QUESTS[id]["needs"]:
			if _buttons.has(dependency):
				_draw_dependency(dependency, id)
		for dependency: String in Routes.QUESTS[id].get("any_needs", []):
			if _buttons.has(dependency):
				_draw_dependency(dependency, id, true)
	for id: String in _buttons:
		var state: int = _progress[id]["status"]
		var ink := [Color("#8eaab6"), trim, UI.SUCCESS][state] as Color
		var point := _point(id) + Vector2(0, 28)
		draw_circle(point, 6, Color("#16232e"))
		match state:
			Routes.Status.DONE:
				draw_polyline(PackedVector2Array([point + Vector2(-3, 0), point + Vector2(-1, 2), point + Vector2(3, -3)]), ink, 1.6, true)
			Routes.Status.AVAILABLE:
				draw_arc(point, 3.3, 0, TAU, 12, ink, 1.5, true)
			Routes.Status.LOCKED:
				draw_circle(point, 2.4, ink)


func _draw_dependency(from: String, to: String, alternative := false) -> void:
	var origin := _point(from)
	var finish := _point(to)
	var delta := finish - origin
	var tangent := Vector2(delta.x * 0.53, 0)
	if absf(delta.x) < 36:
		tangent = Vector2(0, delta.y * 0.5)
	var trace := PackedVector2Array()
	for step in range(25):
		trace.append(origin.bezier_interpolate(origin + tangent, finish - tangent, finish, float(step) / 24.0))
	var is_open: bool = _progress[from]["status"] == Routes.Status.DONE
	var tint := Color("#ffd087") if alternative else (UI.accent(_family) if is_open else Color("#c3d6d2"))
	draw_polyline(trace, Color("#071725"), 5.5, true)
	if is_open:
		draw_polyline(trace, Color(tint, 0.88), 2.4, true)
	else:
		for step in range(0, 23, 3):
			draw_line(trace[step], trace[step + 2], Color(tint, 0.73), 1.8, true)
	var halfway := trace[12]
	var forward := (trace[13] - trace[11]).normalized()
	var normal := forward.orthogonal()
	draw_colored_polygon(PackedVector2Array([
		halfway + forward * 6, halfway - forward * 3 + normal * 4, halfway - forward * 3 - normal * 4,
	]), Color(tint, 0.88))
