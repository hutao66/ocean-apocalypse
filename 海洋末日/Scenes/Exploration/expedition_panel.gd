extends PanelContainer

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Expedition := preload("res://Simulation/Exploration/expedition_simulation.gd")
const Chart := preload("res://Scenes/Exploration/expedition_chart.gd")
const Geo := preload("res://Simulation/Exploration/world_geography.gd")

signal resources_returned(material: String, quantity: int)
signal closed
signal local_requested
signal trade_requested(market_id: String)

var _expedition: Expedition
var _receive: Callable
var _chart := Chart.new()
var _site_picker: OptionButton
var _place_picker: OptionButton
var _site_name: Label
var _coordinates: Label
var _departure_fault: Label
var _layout: BoxContainer
var _map_pane: VBoxContainer
var _side: ScrollContainer
var _controls: FlowContainer
var _planned_site := "shoal"
var _route: OptionButton
var _kit: OptionButton
var _planning: VBoxContainer
var _status: Label
var _detail: Label
var _notice: Label
var _base_status: Label
var _weather_advisory: Label
var _voyage_advisory: Label
var _records: Label
var _progress: ProgressBar
var _actions: VBoxContainer
var _action_key := ""
var _local_available := false


func _ready() -> void:
	theme = UI.main_theme()
	add_theme_stylebox_override("panel", UI.plate_for("chart", 23, 16, 12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 11)
	add_child(column)

	var heading := HBoxContainer.new()
	column.add_child(heading)
	var title := UI.label("远征海图", 24, UI.ink("chart"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_base_status = UI.label("", 13, UI.MINT)
	_base_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(_base_status)
	var close := UI.button("合上", false, false, "chart")
	close.custom_minimum_size.y = 44.0
	close.pressed.connect(close_chart)
	heading.add_child(close)

	_layout = BoxContainer.new()
	_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_theme_constant_override("separation", 12)
	column.add_child(_layout)
	_map_pane = VBoxContainer.new()
	_map_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_pane.add_theme_constant_override("separation", 7)
	_layout.add_child(_map_pane)
	_controls = FlowContainer.new()
	_controls.add_theme_constant_override("h_separation", 6)
	_controls.add_theme_constant_override("v_separation", 5)
	_map_pane.add_child(_controls)
	_map_button("全球", "chart", _chart.show_world)
	_map_button("本地航区", "pin", _chart.show_region)
	_map_button("放大", "add", _chart.zoom_in)
	_map_button("缩小", "back", _chart.zoom_out)
	var history := UI.button("旧岸线", false, false, "chart")
	UI.label_button(history, "inspect")
	history.toggle_mode = true
	history.button_pressed = true
	history.custom_minimum_size.y = 44
	history.toggled.connect(_chart.set_historical_coast)
	_controls.add_child(history)
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.site_selected.connect(_set_destination)
	_chart.chart_place_selected.connect(_set_place)
	_map_pane.add_child(_chart)
	_side = ScrollContainer.new()
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.follow_focus = true
	_layout.add_child(_side)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	_side.add_child(content)
	_site_name = UI.label("", 22, UI.ink("chart"), true)
	_site_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_site_name)
	_coordinates = UI.label("", 12, UI.MINT)
	_coordinates.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_coordinates)
	_status = UI.label("", 14, UI.ink("chart"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status)
	_departure_fault = UI.label("", 13, UI.WARNING)
	_departure_fault.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_departure_fault)
	_detail = UI.label("", 13, UI.PAPER)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_detail)
	_weather_advisory = UI.label("", 13, UI.accent("chart"))
	_voyage_advisory = UI.label("", 13, UI.MINT)
	for advisory: Label in [_weather_advisory, _voyage_advisory]:
		advisory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(advisory)
		advisory.hide()

	_planning = VBoxContainer.new()
	_planning.add_theme_constant_override("separation", 5)
	content.add_child(_planning)
	_site_picker = _build_selector("航点", Expedition.SITES, "name")
	_route = _build_selector("航线", Expedition.ROUTES)
	_kit = _build_selector("工具", Expedition.KITS)
	var places: Dictionary = {"": "地点名录"}
	for place: String in Geo.HOMES:
		places[place] = Geo.HOMES[place]["name"]
	for place: String in Geo.PLACES:
		places[place] = Geo.PLACES[place]["name"]
	_place_picker = _build_selector("地点", places)
	_place_picker.item_selected.connect(func(index: int):
		var place: String = _place_picker.get_item_metadata(index)
		if not place.is_empty():
			_chart.focus_place(place)
		_set_place(place)
	)
	_site_picker.item_selected.connect(func(index: int):
		var site: String = _site_picker.get_item_metadata(index)
		_chart.focus_site(site)
		_set_destination(site)
	)
	_route.item_selected.connect(_change_plan)
	_kit.item_selected.connect(_change_plan)

	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 12
	_progress.show_percentage = false
	_progress.max_value = 1.0
	_progress.step = 0.0
	_progress.add_theme_stylebox_override("background", UI.plate_for("chart", 6, 0, 0, 2))
	_progress.add_theme_stylebox_override("fill", UI.plate(UI.accent("chart"), Color.TRANSPARENT, 6, 0, 0))
	content.add_child(_progress)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 5)
	content.add_child(_actions)
	_notice = UI.label("", 13, UI.WARNING)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_notice)
	_records = UI.label("", 13, UI.MINT)
	_records.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_records)

	visibility_changed.connect(_refresh)
	get_viewport().size_changed.connect(fit_viewport)
	fit_viewport.call_deferred()
	hide()
	_refresh()


func fit_viewport() -> void:
	var usable := get_viewport_rect().size
	var touch := DisplayServer.is_touchscreen_available() or "--touch-ui" in OS.get_cmdline_user_args()
	var compact := usable.x < 700.0 or (touch and usable.y > usable.x)
	_base_status.visible = not compact
	var roomy := not touch and not compact and usable.y >= 650.0
	var span := minf(usable.x - (110.0 if roomy else 20.0), 1130.0)
	var top := minf(110.0, usable.y * 0.14) if roomy else 10.0
	var height := maxf(300.0, usable.y - top - 14.0)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2((usable.x - span) * 0.5, top)
	_layout.vertical = compact
	_chart.custom_minimum_size.y = clampf(usable.y * 0.31, 158.0, 300.0) if compact else 160.0
	_map_pane.size_flags_vertical = Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
	_side.custom_minimum_size.x = 0.0 if compact else clampf(span * 0.31, 255.0, 345.0)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact else Control.SIZE_FILL
	size = Vector2(span, height)


func _map_button(caption: String, icon: String, command: Callable) -> void:
	var button := UI.button(caption, false, false, "chart")
	UI.label_button(button, icon)
	button.custom_minimum_size.y = 44.0
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		var compact := button.get_theme_stylebox(style).duplicate() as StyleBox
		compact.content_margin_left = 8.0
		compact.content_margin_right = 8.0
		button.add_theme_stylebox_override(style, compact)
	button.pressed.connect(command)
	_controls.add_child(button)


func bind(expedition: Expedition) -> void:
	if _expedition != null:
		_expedition.changed.disconnect(_refresh)
		_expedition.resources_returned.disconnect(resources_returned.emit)
	_expedition = expedition
	_action_key = ""
	_chart.expedition = expedition
	if _expedition != null:
		_expedition.changed.connect(_refresh)
		_expedition.resources_returned.connect(resources_returned.emit)
	_refresh()


func set_cargo_receiver(receive: Callable) -> void:
	_receive = receive
	_action_key = ""
	_refresh()


func set_advisories(weather_advisory: String, voyage_advisory: String) -> void:
	_weather_advisory.text = weather_advisory.strip_edges().left(240)
	_weather_advisory.visible = not _weather_advisory.text.is_empty()
	_voyage_advisory.text = voyage_advisory.strip_edges().left(240)
	_voyage_advisory.visible = not _voyage_advisory.text.is_empty()


func set_local_available(available: bool) -> void:
	_local_available = available
	_action_key = ""
	_refresh()


func close_chart() -> void:
	if visible:
		hide()
		closed.emit()


func _build_selector(caption: String, items: Dictionary, name_key := "") -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	_planning.add_child(row)
	var label := UI.label(caption, 13, UI.PAPER)
	label.custom_minimum_size.x = 33
	row.add_child(label)
	var selector := OptionButton.new()
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.custom_minimum_size.y = 44
	selector.fit_to_longest_item = false
	UI.skin_button(selector, false, false, "chart")
	for id: String in items:
		var text := str(items[id]) if name_key.is_empty() else str(items[id][name_key])
		selector.add_icon_item(UI.icon({"航点": "pin", "航线": "chart", "工具": "tools"}.get(caption, "hand")), text)
		selector.set_item_metadata(selector.item_count - 1, id)
	var popup := selector.get_popup()
	popup.add_theme_color_override("font_color", UI.ink("chart"))
	row.add_child(selector)
	return selector


func _selected(selector: OptionButton) -> String:
	return str(selector.get_selected_metadata())


func _set_destination(site: String) -> void:
	if not _chart.can_select or not Expedition.SITES.has(site):
		return
	_planned_site = site
	_chart.selected_place = ""
	_place_picker.select(0)
	for index in _site_picker.item_count:
		if _site_picker.get_item_metadata(index) == site:
			_site_picker.select(index)
			break
	var deposits: Dictionary = Expedition.SITES[site]["deposits"]
	var recommended: String = deposits.values()[0]["kit"]
	for index in _kit.item_count:
		if _kit.get_item_metadata(index) == recommended:
			_kit.select(index)
			break
	_refresh()


func _change_plan(_index: int) -> void:
	_refresh()


func _set_place(place: String) -> void:
	if _expedition != null and _expedition.phase == "port" and (place.is_empty() or Geo.HOMES.has(place) or Geo.PLACES.has(place)):
		_chart.selected_place = place
		for index in _place_picker.item_count:
			if _place_picker.get_item_metadata(index) == place:
				_place_picker.select(index)
				break
		_refresh()


func _place_actions(place: String) -> Array:
	var place_record: Dictionary = Geo.HOMES.get(place, Geo.PLACES.get(place, {}))
	var coordinates: Vector2 = place_record["coord"]
	_site_name.text = place_record["name"]
	_coordinates.text = _chart.coordinate_label(coordinates)
	var distance := Geo.distance_km(_expedition.home_position(), coordinates)
	if Geo.HOMES.has(place):
		_status.text = "%s · %s · 距浮台 %.0f km" % [place_record["area"], place_record["historical"], distance]
		_detail.text = "当前驻泊地" if _expedition.home_id == place else "迁航预计 %d 游戏分钟，风浪会影响进度。" % ceili(_expedition.relocation_seconds(place) / 60.0)
		var fault := _expedition.relocation_fault(place)
		return [["迁航至此", _expedition.relocate.bind(place), fault, true]] if _expedition.home_id != place else []
	_status.text = "%s · 距浮台 %.0f km" % [place_record["organization"], distance]
	_detail.text = place_record["description"]
	if place_record.has("market"):
		return [["查看港市报价", trade_requested.emit.bind(place_record["market"]), "", true]]
	return []


func _refresh() -> void:
	if not is_node_ready() or _expedition == null or not is_visible_in_tree():
		return
	var in_port := _expedition.phase == "port"
	var planning := in_port and _expedition.cargo.is_empty()
	_base_status.text = "浮台 · " + _expedition.home_name()
	var site := _planned_site if planning else _expedition.site_id
	var route := _selected(_route) if planning else _expedition.route_id
	var kit := _selected(_kit) if planning else _expedition.kit_id
	var record: Dictionary = Expedition.SITES[site]
	_chart.selected_site = site
	_chart.selected_route = route
	_chart.can_select = planning
	_chart.queue_redraw()
	_site_name.text = record["name"]
	_coordinates.text = _chart.geo_label(site)
	_planning.visible = planning
	_progress.visible = _expedition.duration > 0.0
	_progress.value = _expedition.progress()
	_notice.text = _expedition.notice
	_notice.visible = not _expedition.notice.is_empty()
	_departure_fault.hide()
	var signed := PackedStringArray()
	for record_id: String in _expedition.discoveries:
		signed.append(Expedition.FIELD_RECORDS[record_id])
	_records.text = "已归档  " + " · ".join(signed)
	_records.visible = not signed.is_empty()
	var tide := "%s余 %d 分钟" % ["低潮" if _expedition.is_low_tide() else "高潮", _expedition.tide_minutes_remaining()]
	var weather := "可航"
	if _expedition.sea_condition == "storm":
		weather = "风暴封航"
	elif _expedition.sea_condition == "rough":
		weather = "风浪"
	var actions: Array = []
	if not _expedition.relocation_target.is_empty():
		var destination: String = _expedition.relocation_target
		_site_name.text = "浮台迁航"
		_coordinates.text = _chart.coordinate_label(_expedition.home_position())
		_status.text = "%s → %s" % [_expedition.home_name(), Geo.HOMES[destination]["name"]]
		_detail.text = "风暴期间停止拖航，等待风浪减弱。" if _expedition.sea_condition == "storm" else "预计还需 %d 游戏分钟。" % ceili((_expedition.relocation_duration - _expedition.relocation_elapsed) / 60.0)
		_planning.hide()
		_progress.show()
		_progress.value = _expedition.relocation_elapsed / _expedition.relocation_duration
		_render_actions([], "relocating")
		return
	if planning and not _chart.selected_place.is_empty():
		var place: String = _chart.selected_place
		_render_actions(_place_actions(place), "place/" + place)
		return
	if planning:
		var fault := _expedition.launch_fault(site, route, kit)
		_departure_fault.text = fault
		_departure_fault.visible = not fault.is_empty()
		_notice.visible = _notice.visible and _notice.text != fault
		_status.text = "%s  ·  %s  ·  %s" % [record["place"], tide, weather]
		var kit_mass: int = Expedition.KIT_KG[kit]
		var suitable_tool: String = Expedition.KITS[record["deposits"].values()[0]["kit"]]
		var trip_minutes := roundi(_expedition.travel_seconds(site, route) * 2.0 / 60.0)
		_detail.text = "%s\n往返约 %d 游戏分钟，作业另计。\n可装货 %d kg · 建议带%s。" % [
			record["description"], trip_minutes, Expedition.CARGO_LIMIT_KG - kit_mass, suitable_tool,
		]
		var stock: Dictionary = _expedition.remaining.get(site, {})
		var available := PackedStringArray()
		for material: String in stock:
			if int(stock[material]) > 0:
				available.append("%s ×%d" % [record["deposits"][material]["name"], stock[material]])
		_detail.text += "\n现地余量 " + ("已取完" if available.is_empty() else "、".join(available))
		actions.append(["出航", Callable(_expedition.launch).bind(site, route, kit), fault, true])
	else:
		_status.text = "%s  ·  %d / %d 千克" % [tide, _expedition.cargo_kg(), Expedition.CARGO_LIMIT_KG]
		_detail.text = record["description"]
		match _expedition.phase:
			"outbound", "returning":
				var minutes := _expedition.minutes_remaining()
				_detail.text = "暂停前进，等待风暴减弱。" if minutes < 0 else "%s · 预计剩余 %d 游戏分钟。" % [Expedition.ROUTES[route], minutes]
			"arrived":
				var locked := "潮位过高，待礁道露出。" if not _expedition.shore_access_open() else ""
				var survey := "登岸踏勘" if bool(record["land"]) else "定位漂浮残骸"
				if _local_available:
					actions.append(["进入现场", local_requested.emit, "", true])
				elif not record.get("field_only", false):
					actions.append([survey, _expedition.start_survey, locked, true])
				actions.append(["返航", _expedition.start_return, _expedition.return_fault(), false])
			"survey", "extracting":
				if _expedition.field_work and _local_available:
					actions.append(["返回现场", local_requested.emit, "", true])
				if not _expedition.shore_access_open():
					_detail.text = "高潮期间暂歇，低潮将继续作业。"
				else:
					_detail.text = "作业剩余 %d 游戏分钟。" % _expedition.minutes_remaining()
				actions.append(["收起工具", _expedition.cancel_work, "", false])
			"ready":
				if _local_available:
					actions.append(["进入现场", local_requested.emit, "", true])
				elif not record.get("field_only", false):
					for resource_id: String in record["deposits"]:
						var deposit: Dictionary = record["deposits"][resource_id]
						if deposit.get("field_only", false):
							continue
						var fault := _expedition.extraction_fault(resource_id)
						var stock: int = _expedition.remaining[site][resource_id]
						var capacity := (Expedition.CARGO_LIMIT_KG - _expedition.cargo_kg()) / float(deposit["kg"])
						var load_count := mini(int(deposit["batch"]), mini(stock, floori(capacity)))
						var caption := "%s · 装 %d/%d 份 · %d 分钟" % [deposit["name"], load_count, stock, roundi(float(deposit["seconds"]) / 60.0)]
						actions.append([caption, Callable(_expedition.extract).bind(resource_id), fault, true])
				var return_block := _expedition.return_fault()
				actions.append(["返航", _expedition.start_return, return_block, false])
			"port":
				_detail.text = "船靠浮台。可卸下物料或办理人员、档案交接。"
				for resource_id: String in _expedition.cargo:
					var cargo_label: String = record["deposits"][resource_id]["name"]
					var record_cargo := Expedition.FIELD_RECORDS.has(resource_id)
					var fault := "仓库尚未连接。" if not record_cargo and not _receive.is_valid() else ""
					var caption := "交接%s" % cargo_label if record_cargo else "卸下%s ×%d" % [cargo_label, _expedition.cargo[resource_id]]
					actions.append([caption, Callable(_expedition.unload).bind(resource_id, _receive), fault, true])
	_render_actions(actions, "%s/%s/%s/%s" % [_expedition.phase, site, route, kit])


func _render_actions(actions: Array, phase_key: String) -> void:
	var key := phase_key
	for option: Array in actions:
		key += "|" + str(option[0]) + "|" + str(option[2])
	if key == _action_key:
		return
	_action_key = key
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	for option: Array in actions:
		var button := UI.button(option[0], false, option[3], "chart")
		button.custom_minimum_size.y = 44.0
		button.disabled = not str(option[2]).is_empty()
		button.pressed.connect(option[1])
		_actions.add_child(button)
		if button.disabled and option[0] != "出航":
			var reason := UI.label(option[2], 12, UI.WARNING)
			reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_actions.add_child(reason)
