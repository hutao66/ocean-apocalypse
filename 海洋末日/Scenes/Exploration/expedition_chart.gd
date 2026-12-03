extends Control

signal site_selected(site: String)
signal chart_place_selected(place: String)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Expedition := preload("res://Simulation/Exploration/expedition_simulation.gd")
const Geo := preload("res://Simulation/Exploration/world_geography.gd")
const EarthData := preload("res://Scenes/Exploration/Local/natural_earth_land.gd")
const SurvivorLand := preload("res://Scenes/Exploration/Local/survivor_land.gd")

const PORT := Vector2(122.54, 29.66)
const REGION_CENTER := Vector2(121.7, 29.74)
const ARCHIVE := Expedition.ANTARCTIC_ARCHIVE
const ADELAIDE := Expedition.ADELAIDE
const SHORT_LABELS := {ARCHIVE: "白昼档案站", ADELAIDE: "裂舷转运残舱"}
const MARKER_COLORS := {"island": Color("#e4c682"), "sea": Color("#96ddd1"), "dive": Color("#a9c9ff")}
const SEA := Color("#132c39")
const COAST := Color("#466871")
const SURVIVING_LAND := Color("#9f9d6a")
const GRID := Color("#28434d")
const WHITE := Color("#ebeee1")
const COURSE := Color("#f3c477")
const CLUSTER_THRESHOLD := 24.0
const MAX_ZOOM := 200.0
const POINT_TAP := 11.0
const LOCKED := Color("#93a3a8")

var selected_site := "shoal"
var selected_route := "direct"
var expedition: Expedition
var can_select := true
var selected_place := ""
var _show_historical_coast := true

var _coastlines: Array[Dictionary] = []
var _zoom := 1.0
var _center := Vector2.ZERO
var _hit_points: Dictionary[String, Vector2] = {}
var _label_bounds: Array[Rect2] = []
var _fingers: Dictionary[int, Vector2] = {}
var _gesture_origin := Vector2.ZERO
var _gesture_moved := false
var _mouse_down := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	for ring: Array in EarthData.RINGS:
		var outline := PackedVector2Array(ring)
		if not Geometry2D.triangulate_polygon(outline).is_empty():
			_coastlines.append({"ring": outline, "bounds": _polygon_bounds(outline)})
	resized.connect(_on_resize)
	visibility_changed.connect(_clear_input)


func show_world() -> void:
	_zoom = 1.0
	_center = Vector2.ZERO
	queue_redraw()


func set_historical_coast(enabled: bool) -> void:
	_show_historical_coast = enabled
	queue_redraw()


func show_region() -> void:
	var point := REGION_CENTER
	if expedition != null and expedition.home_id != Geo.STARTING_HOME:
		point = expedition.home_position()
	_focus_coordinates(point, 6.2)


func focus_place(place: String) -> void:
	var record: Dictionary = Geo.HOMES.get(place, Geo.PLACES.get(place, {}))
	if not record.is_empty():
		_focus_coordinates(record["coord"], 7.2)


func _focus_coordinates(point: Vector2, span: float) -> void:
	_zoom = clampf(size.x / span / _base_scale(), CLUSTER_THRESHOLD, MAX_ZOOM)
	_center = point
	_limit_center()
	queue_redraw()


func focus_site(site: String) -> void:
	if site in [ARCHIVE, ADELAIDE]:
		_zoom = 5.5
		_center = Vector2(-62, -60)
		_limit_center()
		queue_redraw()
	elif Expedition.SITES.get(site, {}).has("home"):
		var region: String = Expedition.SITES[site]["home"]
		_focus_coordinates(Geo.HOMES[region]["coord"], 6.2)
	else:
		show_region()


func zoom_in() -> void:
	_zoom_at(size * 0.5, 1.55)


func zoom_out() -> void:
	_zoom_at(size * 0.5, 1.0 / 1.55)


func geo_label(site: String) -> String:
	return coordinate_label(Expedition.SITES[site]["coord"])


func coordinate_label(coordinates: Vector2) -> String:
	return "%s%.2f°  %s%.2f°" % [
		"北纬" if coordinates.y >= 0.0 else "南纬", absf(coordinates.y),
		"东经" if coordinates.x >= 0.0 else "西经", absf(coordinates.x),
	]


func _on_resize() -> void:
	_limit_center()
	queue_redraw()


func _clear_input() -> void:
	if not is_visible_in_tree():
		_fingers.clear()
		_mouse_down = false


func _base_scale() -> float:
	return maxf(0.1, minf((size.x - 14.0) / 360.0, (size.y - 14.0) / 180.0))


func _scale() -> float:
	return _base_scale() * _zoom


func _screen(geo: Vector2) -> Vector2:
	return size * 0.5 + (geo - _center) * Vector2(1.0, -1.0) * _scale()


func _map_position(screen: Vector2) -> Vector2:
	return _center + (screen - size * 0.5) * Vector2(1.0, -1.0) / _scale()


func _limit_center() -> void:
	var visible_half := size / (2.0 * _scale())
	var bound := (Vector2(180, 90) - visible_half).max(Vector2.ZERO)
	_center = _center.clamp(-bound, bound)


func _pan(delta: Vector2) -> void:
	_center -= delta * Vector2(1.0, -1.0) / _scale()
	_limit_center()
	queue_redraw()


func _zoom_at(position: Vector2, ratio: float) -> void:
	var anchor := _map_position(position)
	_zoom = clampf(_zoom * ratio, 1.0, MAX_ZOOM)
	_center += anchor - _map_position(position)
	_limit_center()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch(event)
	elif event is InputEventScreenDrag:
		_drag_finger(event)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton:
			_mouse_button(event)
		elif event is InputEventMouseMotion and _mouse_down:
			if _gesture_moved or event.position.distance_to(_gesture_origin) > POINT_TAP:
				var delta: Vector2 = event.relative if _gesture_moved else event.position - _gesture_origin
				_pan(delta)
				_gesture_moved = true
		elif event is InputEventMagnifyGesture:
			_zoom_at(event.position, event.factor)
		elif event is InputEventPanGesture:
			_pan(-event.delta * 18.0)
	accept_event()


func _mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		_zoom_at(event.position, 1.32 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.32)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_mouse_down = true
			_gesture_moved = false
			_gesture_origin = event.position
		elif _mouse_down:
			_mouse_down = false
			if not _gesture_moved and event.position.distance_to(_gesture_origin) < POINT_TAP:
				_pick(event.position)


func _touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _fingers.is_empty():
			_gesture_origin = event.position
			_gesture_moved = false
		else:
			_gesture_moved = true
		_fingers[event.index] = event.position
	elif _fingers.has(event.index):
		_fingers.erase(event.index)
		if _fingers.is_empty() and not _gesture_moved and not event.canceled and event.position.distance_to(_gesture_origin) < POINT_TAP:
			_pick(event.position)


func _drag_finger(event: InputEventScreenDrag) -> void:
	if not _fingers.has(event.index):
		return
	var last: Vector2 = _fingers[event.index]
	_fingers[event.index] = event.position
	if _fingers.size() >= 2:
		var fingers := _fingers.keys()
		if event.index not in [fingers[0], fingers[1]]:
			return
		var other: Vector2 = _fingers[fingers[1] if event.index == fingers[0] else fingers[0]]
		var old_gap := last.distance_to(other)
		if old_gap > 3.0:
			var previous_middle := (last + other) * 0.5
			_zoom_at(previous_middle, event.position.distance_to(other) / old_gap)
			_pan((event.position + other) * 0.5 - previous_middle)
	elif _gesture_moved or event.position.distance_to(_gesture_origin) > POINT_TAP:
		_pan(event.position - (last if _gesture_moved else _gesture_origin))
		_gesture_moved = true


func _pick(position: Vector2) -> void:
	var nearest := ""
	var distance := 25.0
	for marker: String in _hit_points:
		var candidate := position.distance_to(_hit_points[marker])
		if candidate < distance:
			distance = candidate
			nearest = marker
	if nearest == "region":
		_focus_coordinates(REGION_CENTER, 5.1)
	elif nearest.begins_with("place:"):
		chart_place_selected.emit(nearest.trim_prefix("place:"))
	elif can_select and Expedition.SITES.has(nearest):
		site_selected.emit(nearest)


func _draw() -> void:
	_hit_points.clear()
	_label_bounds.clear()
	if size.x < 60.0 or size.y < 60.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	_draw_graticule()
	if _show_historical_coast:
		_draw_coastlines()
	_draw_surviving_land()
	if _zoom < 2.6:
		_draw_ocean_names()
	if expedition != null and not expedition.relocation_target.is_empty():
		_draw_relocation()
	elif selected_place.is_empty() and Expedition.SITES.has(selected_site):
		_draw_route(selected_site, selected_route)
	_draw_markers()
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("#436371"), false, 1.0)
	_draw_key()


func _draw_graticule() -> void:
	var spacing := (60.0 if size.x < 430.0 else 30.0) if _zoom < 4.0 else (5.0 if _zoom < 18.0 else 1.0)
	var start := _map_position(Vector2.ZERO)
	var end := _map_position(size)
	for longitude in range(ceili(maxf(-180, start.x) / spacing), floori(minf(180, end.x) / spacing) + 1):
		var x := _screen(Vector2(longitude * spacing, 0)).x
		draw_line(Vector2(x, 0), Vector2(x, size.y), GRID)
		var suffix := "" if longitude == 0 else ("E" if longitude > 0 else "W")
		_text("%d°%s" % [absf(longitude * spacing), suffix], Vector2(x + 3.0, 15), 11, Color("#8aa7ae"))
	for latitude in range(ceili(maxf(-90, end.y) / spacing), floori(minf(90, start.y) / spacing) + 1):
		var y := _screen(Vector2(0, latitude * spacing)).y
		draw_line(Vector2(0, y), Vector2(size.x, y), GRID)
		if y > 32.0 and y < size.y - 37.0:
			var suffix := "" if latitude == 0 else ("N" if latitude > 0 else "S")
			_text("%d°%s" % [absf(latitude * spacing), suffix], Vector2(4, y - 3.0), 11, Color("#8aa7ae"))


func _draw_ocean_names() -> void:
	for name_text: String in Geo.OCEAN_LABELS:
		var at := _screen(Geo.OCEAN_LABELS[name_text])
		if Rect2(Vector2(14, 24), size - Vector2(28, 48)).has_point(at):
			var points := 10 if size.x < 550.0 else 12
			var width := get_theme_default_font().get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			_text(name_text, at - Vector2(width * 0.5, 0), points, Color("#8cb4b8"))


func _draw_coastlines() -> void:
	var top_left := _map_position(Vector2.ZERO)
	var bottom_right := _map_position(size)
	var visible := Rect2(Vector2(top_left.x, bottom_right.y), Vector2(bottom_right.x - top_left.x, top_left.y - bottom_right.y))
	for coast: Dictionary in _coastlines:
		if not visible.intersects(coast["bounds"]):
			continue
		var ring: PackedVector2Array = coast["ring"]
		var pixels := PackedVector2Array()
		for geo: Vector2 in ring:
			pixels.append(_screen(geo))
		pixels.append(pixels[0])
		draw_polyline(pixels, COAST, 0.85, true)


func _draw_surviving_land() -> void:
	var visible := Rect2(Vector2.ZERO, size)
	var pixel := _scale()
	for band: Vector3i in SurvivorLand.SPANS:
		var origin := _screen(Vector2(band.y - 0.5, band.x + 0.5))
		var span := Rect2(origin, Vector2((band.z - band.y + 1) * pixel, pixel))
		if visible.intersects(span):
			draw_rect(span, SURVIVING_LAND)


func _polygon_bounds(points: PackedVector2Array) -> Rect2:
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		bounds = bounds.expand(point)
	return bounds


func _route_points(site: String, route: String) -> PackedVector2Array:
	var finish: Vector2 = Expedition.SITES[site]["coord"]
	var origin := PORT if expedition == null else expedition.home_position()
	if origin.distance_to(PORT) > 0.1 or Expedition.SITES[site].has("home"):
		return PackedVector2Array([origin, origin.lerp(finish, 0.5) + Vector2(0.0, -0.18), finish]) if route == "sheltered" else PackedVector2Array([origin, finish])
	if site in [ARCHIVE, ADELAIDE]:
		var points := PackedVector2Array([PORT, Vector2(123, 13), Vector2(110, -13), Vector2(86, -33), Vector2(28, -49), Vector2(-35, -54), Vector2(-63, -57), finish])
		if site == ADELAIDE:
			points.insert(points.size() - 1, Vector2(-73, -63.5))
		if route == "sheltered":
			points.insert(points.size() - 1, Vector2(-66, -60))
		return points
	if route == "sheltered":
		return PackedVector2Array([PORT, Vector2(122.32, 29.44), Vector2(finish.x + 0.13, finish.y - 0.14), finish])
	return PackedVector2Array([PORT, finish])


func _draw_route(site: String, route: String) -> void:
	var points := _route_points(site, route)
	var pixels := PackedVector2Array()
	for point: Vector2 in points:
		pixels.append(_screen(point))
	draw_polyline(pixels, Color("#503f36"), 5.0, true)
	var blocked := _locked(site)
	draw_polyline(pixels, LOCKED if blocked else COURSE, 2.0, true)
	if expedition == null or expedition.phase == "port":
		return
	var travelled := 1.0
	if expedition.phase == "outbound":
		travelled = expedition.progress()
	elif expedition.phase == "returning":
		travelled = 1.0 - expedition.progress()
	var ship := _on_path(pixels, travelled)
	draw_circle(ship, 10, SEA, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([ship + Vector2(7, 0), ship + Vector2(-4, -4), ship + Vector2(-4, 4)]), UI.MINT)


func _draw_markers() -> void:
	if expedition != null:
		_marker("", expedition.home_position(), "浮台" if expedition.relocation_target.is_empty() else "迁航中", UI.MINT, false)
	for home: String in Geo.HOMES:
		if _zoom < 3.0 and home in ["yanbu", "kuroshio"]:
			continue
		var record: Dictionary = Geo.HOMES[home]
		_marker("place:" + home, record["coord"], record["name"], Color("#c2d499"), selected_place == home)
	if _zoom < CLUSTER_THRESHOLD:
		_marker("region", REGION_CENTER, "东潮诸埠", WHITE, selected_place.is_empty() and selected_site not in [ARCHIVE, ADELAIDE])
		if _zoom < 3.0:
			var polar := ADELAIDE if selected_site == ADELAIDE else ARCHIVE
			_marker(polar, Expedition.SITES[polar]["coord"], SHORT_LABELS[polar], MARKER_COLORS["dive"], selected_site == polar, _locked(polar))
		else:
			for polar in [ARCHIVE, ADELAIDE]:
				_marker(polar, Expedition.SITES[polar]["coord"], SHORT_LABELS[polar], MARKER_COLORS["dive"], selected_site == polar, _locked(polar))
	for site: String in Expedition.SITES:
		if _zoom < CLUSTER_THRESHOLD and (not Expedition.SITES[site].has("home") or _zoom < 3.0):
			continue
		var record: Dictionary = Expedition.SITES[site]
		var first_deposit: Dictionary = record["deposits"].values()[0]
		var kind := "island" if record["land"] else ("dive" if first_deposit["kit"] == "dive" else "sea")
		_marker(site, record["coord"], SHORT_LABELS.get(site, record["name"]), MARKER_COLORS[kind], selected_place.is_empty() and selected_site == site, _locked(site))
	if _zoom >= CLUSTER_THRESHOLD:
		for place: String in Geo.PLACES:
			var record: Dictionary = Geo.PLACES[place]
			_marker("place:" + place, record["coord"], record["name"], Color("#e1a6cb") if record.has("market") else Color("#a7c6ce"), selected_place == place)
	elif _zoom >= 2.6:
		for place: String in Geo.PLACES:
			var record: Dictionary = Geo.PLACES[place]
			if not record.has("market"):
				_marker("place:" + place, record["coord"], record["name"], Color("#a7c6ce"), selected_place == place)


func _draw_relocation() -> void:
	var start: Vector2 = Geo.HOMES[expedition.home_id]["coord"]
	var finish: Vector2 = Geo.HOMES[expedition.relocation_target]["coord"]
	var longitude_delta := wrapf(finish.x - start.x, -180.0, 180.0)
	var unwrapped := Vector2(start.x + longitude_delta, finish.y)
	var progress := expedition.relocation_elapsed / expedition.relocation_duration
	var reached := start.lerp(unwrapped, progress)
	for offset: float in [-360.0, 0.0, 360.0]:
		var shift := Vector2(offset, 0)
		draw_dashed_line(_screen(start + shift), _screen(unwrapped + shift), UI.MINT, 2.0, 9.0)
		draw_line(_screen(start + shift), _screen(reached + shift), UI.MINT, 3.0, true)


func _locked(site: String) -> bool:
	return expedition != null and can_select and not expedition.progression_fault(site).is_empty()


func _marker(id: String, geo: Vector2, caption: String, tint: Color, selected: bool, locked := false) -> void:
	var point := _screen(geo)
	if not Rect2(Vector2(4, 24), size - Vector2(8, 44)).has_point(point):
		return
	if not id.is_empty():
		_hit_points[id] = point
	draw_circle(point, 14.0 if selected else 10.0, SEA, true, -1.0, true)
	draw_circle(point, 11.5 if selected else 7.5, tint, false, 1.8, true)
	if locked:
		draw_arc(point - Vector2(0, 1), 3.0, PI, TAU, 8, WHITE, 1.2, true)
		draw_rect(Rect2(point - Vector2(4, 1), Vector2(8, 6)), WHITE, false, 1.2)
	else:
		draw_circle(point, 4, tint, true, -1.0, true)
	var margin := 17.0
	var text_width := get_theme_default_font().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var x := clampf(point.x - text_width * 0.5, 7.0, size.x - text_width - 7.0)
	var y := point.y - margin if point.y > 50 else point.y + 28.0
	if id == "":
		y = point.y + 27.0
	var label_at := Rect2(x - 4, y - 13, text_width + 8, 18)
	for shift: Vector2 in [Vector2.ZERO, Vector2(0, 42), Vector2(17, -19), Vector2(-17, 19)]:
		var bounds := Rect2(label_at.position + shift, label_at.size)
		if not Rect2(4, 21, size.x - 8, size.y - 43).encloses(bounds):
			continue
		if _label_bounds.any(func(other: Rect2): return other.grow(2).intersects(bounds)):
			continue
		_label_bounds.append(bounds)
		draw_style_box(UI.plate(SEA, Color.TRANSPARENT, 4, 0, 0), bounds)
		_text(caption, bounds.position + Vector2(4, 13), 13, tint if selected else WHITE)
		break


func _draw_key() -> void:
	var text := "残陆约 3%  ·  NOAA ETOPO1  ·  旧岸 Natural Earth" if _show_historical_coast else "残陆约 3%  ·  NOAA ETOPO1"
	var width := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var edge := Vector2(8, size.y - 7.0)
	draw_style_box(UI.plate(SEA, Color.TRANSPARENT, 4, 0, 0), Rect2(edge - Vector2(3, 13), Vector2(width + 8, 17)))
	_text(text, edge, 11, Color("#a5c0c1"))


func _text(caption: String, position: Vector2, font_size: int, tint: Color) -> void:
	draw_string(get_theme_default_font(), position, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func _on_path(points: PackedVector2Array, fraction: float) -> Vector2:
	var length := 0.0
	for index in range(1, points.size()):
		length += points[index - 1].distance_to(points[index])
	var offset := fraction * length
	for index in range(1, points.size()):
		var segment := points[index - 1].distance_to(points[index])
		if offset <= segment and segment > 0.0:
			return points[index - 1].lerp(points[index], offset / segment)
		offset -= segment
	return points[points.size() - 1]
