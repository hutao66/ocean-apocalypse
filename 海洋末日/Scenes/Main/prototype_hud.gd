extends CanvasLayer

const Simulation = preload("res://Simulation/prototype_simulation.gd")
const BlueprintPanel = preload("res://Scenes/CreationBench/blueprint_panel.gd")
const ShipUI = preload("res://Scenes/Interface/ship_ui.gd")
const AlmanacDial = preload("res://Scenes/Interface/almanac_dial.gd")
const ChartMenu = preload("res://Scenes/Interface/chart_menu.gd")
const VoyageLog = preload("res://Scenes/Interface/voyage_log.gd")
const BlueprintBook = preload("res://Scenes/Interface/blueprint_book.gd")
const HarbourPanel = preload("res://Scenes/Interface/harbour_panel.gd")
const WarehousePanel = preload("res://Scenes/Storage/warehouse_panel.gd")
const WorkstationHandle = preload("res://Scenes/Interface/workstation_handle.gd")

signal chart_command(command: String)
signal blueprint_selected(id: String, mode: String)
signal detailed_blueprint_requested
signal harbour_action_requested(action: String)
signal pump_toggled
signal filter_toggled
signal station_hose_requested
signal station_service_requested
signal water_draw_requested
signal freshwater_valve_requested
signal sea_intake_requested
signal pump_motor_requested
signal brine_transfer_requested
signal warehouse_action_requested(action_id: String)

const INK := Color("#e7f4ef")
const MINT := Color("#85e7c8")
const GOLD := Color("#ecd095")
const BUILD_TITLES := {"": "查看与打捞", "deck": "木甲板", "steel_deck": "钢格栅甲板", "net": "浮式集捞网", "crane": "甲板打捞吊臂"}

var _interface: Control
var _top: PanelContainer
var _navigation: PanelContainer
var _review_navigation: Button
var _location: Label
var _water_panel: PanelContainer
var _clock: Label
var _population_reading: Label
var _source: Label
var _raw: Label
var _brine: Label
var _water_reading: Label
var _water_progress: ProgressBar
var _status: Label
var _pump_button: Button
var _filter_button: Button
var _hint: Label
var _notification: Label
var _notification_box: PanelContainer
var _notification_timer: Timer
var _world_target := false
var workshop: PanelContainer
var warehouse: PanelContainer
var _inspection := "pump"
var inspection_cell := Vector2i.ZERO
var _inspection_title: Label
var _inspection_route: Label
var _details: VBoxContainer
var _hose: Button
var _service: Button
var _draw_water: Button
var _valve: Button
var _sea_intake_button: Button
var _pump_motor_button: Button
var _brine_transfer_button: Button
var _weather: Label
var _weather_panel: PanelContainer
var _crop_notes: Label
var _dial: Control
var _build_badge: PanelContainer
var _chart: Control
var _voyage_log: VoyageLog
var blueprint_book: PanelContainer
var harbour_panel: PanelContainer
var extra_dialogs: Array[Control] = []


func _ready() -> void:
	_interface = Control.new()
	add_child(_interface)
	_interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interface.theme = ShipUI.main_theme()
	_create_header()
	_create_water_panel()
	_create_notification()
	_create_workshop()
	_create_weather()
	_create_warehouse()
	_create_chart_surfaces()
	get_viewport().size_changed.connect(_fit_header)
	_fit_header.call_deferred()
	_water_panel.hide()


func _create_header() -> void:
	_top = PanelContainer.new()
	_interface.add_child(_top)
	_place(_top, 0.5, 0, 0.5, 0, -242, 18, 242, 94)
	_top.add_theme_stylebox_override("panel", ShipUI.plaque("bridge", 16, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_top.add_child(row)
	var copy := VBoxContainer.new()
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	_location = ShipUI.label("盐埠 · 深海锚地", 22, ShipUI.IVORY, true)
	_location.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	copy.add_child(_location)
	_clock = ShipUI.label("", 13, ShipUI.COPPER)
	copy.add_child(_clock)
	_population_reading = _header_reading(row, "人口", ShipUI.SIGNAL_ORANGE)
	_create_navigation()


func _fit_header() -> void:
	var width := _interface.size.x
	if width < 1040:
		_place(_top, 0, 0, 0, 0, 10, 11, maxf(288, width - 254), 86)
		_place(_weather_panel, 1, 0, 1, 0, -234, 10, -10, 87)
	else:
		_place(_top, 0.5, 0, 0.5, 0, -242, 18, 242, 94)
		_place(_weather_panel, 1, 0, 1, 0, -274, 17, -24, 110)


func _header_reading(parent: HBoxContainer, caption: String, tint: Color) -> Label:
	var plate := VBoxContainer.new()
	plate.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_theme_constant_override("separation", 1)
	parent.add_child(plate)
	plate.add_child(ShipUI.label(caption, 12, ShipUI.IVORY))
	var value := ShipUI.label("", 22, tint, true)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(value)
	return value


func _create_navigation() -> void:
	_navigation = PanelContainer.new()
	_interface.add_child(_navigation)
	_place(_navigation, 0, 0.5, 0, 0.5, 10, -106, 210, 106)
	_navigation.add_theme_stylebox_override("panel", ShipUI.plaque("bridge", 8, 9))
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 8)
	_navigation.add_child(rail)
	var destinations := GridContainer.new()
	destinations.columns = 2
	destinations.add_theme_constant_override("h_separation", 5)
	destinations.add_theme_constant_override("v_separation", 5)
	rail.add_child(destinations)
	for item in [
		["海图", "expedition", "chart", "chart"], ["航簿", "log", "water", "time"],
		["造船册", "blueprints", "bridge", "build"], ["任务手册", "routes", "chart", "repair"],
		["仓储", "warehouse", "stores", "storage"], ["伙伴", "companions", "companions", "partner"],
	]:
		_navigation_entry(destinations, item[0], item[1], item[2], item[3])
	_navigation_entry(rail, "船上电台", "residents", "chart", "radio")
	_review_navigation = _navigation_entry(rail, "设备验收册", "equipment_review", "water", "inspect")
	_review_navigation.hide()


func _navigation_entry(parent: Container, text: String, command: String, family: String, icon: String) -> Button:
	var action := ShipUI.button(text, false, false, family)
	ShipUI.label_button(action, icon)
	action.add_theme_font_size_override("font_size", 14)
	action.add_theme_stylebox_override("normal", ShipUI.plaque(family, 7, 5))
	action.custom_minimum_size.y = 44
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action.pressed.connect(chart_command.emit.bind(command))
	parent.add_child(action)
	return action


func set_review_navigation(available: bool) -> void:
	_review_navigation.visible = available
	_navigation.reset_size()


func show_voyage_log(speed: int, reviewing: bool, adjust_speed := false) -> void:
	hide_dialogs()
	_voyage_log.open(speed, reviewing, _location.text, adjust_speed)


func set_location(caption: String) -> void:
	_location.text = caption


func _create_chart_surfaces() -> void:
	blueprint_book = BlueprintBook.new()
	_interface.add_child(blueprint_book)
	_place(blueprint_book, 0.5, 0.5, 0.5, 0.5, -359, -263, 359, 357)
	blueprint_book.choose.connect(blueprint_selected.emit)
	blueprint_book.custom_desalination.connect(detailed_blueprint_requested.emit)
	harbour_panel = HarbourPanel.new()
	_interface.add_child(harbour_panel)
	_place(harbour_panel, 0.5, 0.5, 0.5, 0.5, -416, -251, 416, 299)
	harbour_panel.action_requested.connect(harbour_action_requested.emit)
	_chart = ChartMenu.new()
	_interface.add_child(_chart)
	_chart.chosen.connect(chart_command.emit)
	_voyage_log = VoyageLog.new()
	_interface.add_child(_voyage_log)
	_voyage_log.chosen.connect(chart_command.emit)
	_build_badge = PanelContainer.new()
	_build_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_badge.add_theme_stylebox_override("panel", ShipUI.plate_for("stores", 24))
	_interface.add_child(_build_badge)
	_place(_build_badge, 0, 1, 0, 1, 24, -72, 430, -24)
	_hint = ShipUI.label("", 14, ShipUI.CREAM)
	_build_badge.add_child(_hint)
	_build_badge.hide()


func close_chart() -> bool:
	if _voyage_log.visible:
		_voyage_log.hide()
		return true
	if not _chart.visible:
		return false
	_chart.hide()
	return true


func open_context(point: Vector2, caption: String, options: Array) -> void:
	_chart.open_at(point, caption, options)


func hide_dialogs() -> void:
	for panel in [workshop, warehouse, blueprint_book, harbour_panel, _water_panel, _chart, _voyage_log]:
		panel.hide()
	for panel in extra_dialogs:
		if panel.visible and panel.has_method("close_fishing"):
			panel.close_fishing(false)
		else:
			panel.hide()


func _create_water_panel() -> void:
	_water_panel = PanelContainer.new()
	_interface.add_child(_water_panel)
	_place(_water_panel, 0.5, 0.5, 0.5, 0.5, -325, -190, 325, -190)
	_water_panel.add_theme_stylebox_override("panel", ShipUI.plaque("water", 18, 15))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	_water_panel.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	_inspection_title = ShipUI.label("供水工位", 26, ShipUI.ink("water"), true)
	_inspection_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_inspection_title)
	var close := _button("收起")
	close.pressed.connect(_water_panel.hide)
	heading.add_child(close)
	_inspection_route = _label("人力泵送  →  膜淡化  →  储水", 14, ShipUI.SIGNAL_BLUE)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	column.add_child(body)
	var reading := PanelContainer.new()
	reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reading.add_theme_stylebox_override("panel", ShipUI.plate_for("water", 15, 12, 11, 2))
	body.add_child(reading)
	var readouts := VBoxContainer.new()
	readouts.add_theme_constant_override("separation", 10)
	reading.add_child(readouts)
	readouts.add_child(_inspection_route)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 7)
	readouts.add_child(_details)
	_water_reading = _label("", 24, ShipUI.accent("water"))
	_details.add_child(_water_reading)
	_water_progress = ProgressBar.new()
	_water_progress.show_percentage = false
	_water_progress.custom_minimum_size.y = 6
	_water_progress.add_theme_stylebox_override("background", _style(ShipUI.surface("water", 2), Color.TRANSPARENT, 4))
	_water_progress.add_theme_stylebox_override("fill", _style(ShipUI.accent("water"), Color.TRANSPARENT, 4))
	_details.add_child(_water_progress)
	var meter_row := HBoxContainer.new()
	meter_row.add_theme_constant_override("separation", 7)
	_details.add_child(meter_row)
	_source = _meter(meter_row, "海水", ShipUI.SIGNAL_BLUE)
	_raw = _meter(meter_row, "原水缓冲", ShipUI.IVORY)
	_brine = _meter(meter_row, "浓盐水", ShipUI.SIGNAL_ORANGE)
	_status = _label("", 13, GOLD)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 39
	readouts.add_child(_status)
	var controls := VBoxContainer.new()
	controls.custom_minimum_size.x = 215
	controls.add_theme_constant_override("separation", 6)
	body.add_child(controls)
	_pump_button = _lever("分派工人摇泵", "water")
	_pump_button.pressed.connect(func(): pump_toggled.emit())
	controls.add_child(_pump_button)
	_filter_button = _lever("停止淡化器", "water")
	_filter_button.pressed.connect(func(): filter_toggled.emit())
	controls.add_child(_filter_button)
	_hose = _lever("连接淡水软管", "water")
	_hose.pressed.connect(func(): station_hose_requested.emit())
	controls.add_child(_hose)
	_service = _button("检修  ·  1 金属")
	_service.pressed.connect(func(): station_service_requested.emit())
	controls.add_child(_service)
	_draw_water = _button("取用 10 L 淡水")
	_draw_water.pressed.connect(func(): water_draw_requested.emit())
	controls.add_child(_draw_water)
	_valve = _lever("关闭淡水出水阀", "water")
	_valve.pressed.connect(func(): freshwater_valve_requested.emit())
	controls.add_child(_valve)
	_sea_intake_button = _button("安装船底取水口")
	_sea_intake_button.pressed.connect(func(): sea_intake_requested.emit())
	controls.add_child(_sea_intake_button)
	_pump_motor_button = _button("加装配电电机")
	_pump_motor_button.pressed.connect(func(): pump_motor_requested.emit())
	controls.add_child(_pump_motor_button)
	_brine_transfer_button = _button("送浓盐水至工艺台")
	_brine_transfer_button.pressed.connect(func(): brine_transfer_requested.emit())
	controls.add_child(_brine_transfer_button)
	for control: Button in [close, _pump_button, _filter_button, _hose, _service, _draw_water, _valve, _sea_intake_button, _pump_motor_button, _brine_transfer_button]:
		var family := "chart" if control == _service or control == _brine_transfer_button else "water"
		ShipUI.skin_button(control, false, control == _pump_button, family)


func _create_workshop() -> void:
	workshop = BlueprintPanel.new()
	_interface.add_child(workshop)
	_place(workshop, 0.5, 0, 0.5, 0, -275, 120, 275, 120)
	workshop.add_theme_stylebox_override("panel", ShipUI.plate_for("bridge", 27, 20, 14))
	ShipUI.reskin(workshop, "bridge")
	workshop.closed.connect(workshop.hide)
	workshop.hide()


func _create_warehouse() -> void:
	warehouse = WarehousePanel.new()
	_interface.add_child(warehouse)
	_place(warehouse, 0.5, 0.5, 0.5, 0.5, -515, -264, 515, 323)
	fit_worktop(warehouse)
	warehouse.closed.connect(warehouse.hide)
	warehouse.action_requested.connect(func(action_id: String): warehouse_action_requested.emit(action_id))
	warehouse.hide()


func toggle_warehouse() -> void:
	if warehouse.visible:
		warehouse.hide()
		return
	hide_dialogs()
	warehouse.show()


func show_crops(weather, settlement) -> void:
	warehouse.show_crop_status(settlement.crop_status(weather))


func _create_weather() -> void:
	_weather_panel = PanelContainer.new()
	_interface.add_child(_weather_panel)
	_place(_weather_panel, 1, 0, 1, 0, -274, 17, -24, 110)
	_weather_panel.add_theme_stylebox_override("panel", ShipUI.plate_for("chart", 44, 5, 3))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	_weather_panel.add_child(row)
	_dial = AlmanacDial.new()
	row.add_child(_dial)
	var notes := VBoxContainer.new()
	notes.alignment = BoxContainer.ALIGNMENT_CENTER
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(notes)
	_weather = ShipUI.label("", 23, ShipUI.ink("chart"), true)
	notes.add_child(_weather)
	_crop_notes = ShipUI.label("", 12, ShipUI.accent("chart"))
	notes.add_child(_crop_notes)
	var button := Button.new()
	button.flat = true
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.tooltip_text = "查看节气、天气与作业"
	_weather_panel.add_child(button)
	button.pressed.connect(chart_command.emit.bind("almanac"))


func show_weather(weather) -> void:
	var day: String = weather.date_label.substr(5, 5).replace("-", "月") + "日"
	_weather.text = weather.solar_term
	_crop_notes.text = "%s  %s  %d°" % [day, weather.weather_label(), roundi(weather.temperature_c)]
	_dial.update_data(weather)


func show_equipment(kind: String, simulation, cell := Vector2i.ZERO) -> void:
	_inspection = kind
	inspection_cell = cell
	harbour_panel.hide()
	_water_panel.move_to_front()
	_water_panel.show()
	refresh(simulation)


func _create_notification() -> void:
	_notification_box = PanelContainer.new()
	_interface.add_child(_notification_box)
	_place(_notification_box, 0.5, 1, 0.5, 1, -274, -64, 274, -22)
	_notification_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notification_box.add_theme_stylebox_override("panel", ShipUI.plate_for("bridge", 17, 12, 5, 2))
	_notification = _label("", 13)
	_notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notification.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notification_box.add_child(_notification)
	_notification_timer = Timer.new()
	_notification_timer.one_shot = true
	_notification_timer.timeout.connect(_notification_box.hide)
	add_child(_notification_timer)
	_notification_box.hide()


func refresh(simulation) -> void:
	_population_reading.text = str(simulation.population.total())
	var world_minutes := int(simulation.tick / 10.0) + 8 * 60
	_clock.text = "第 %d 日    %02d:%02d" % [1 + int(world_minutes / 1440.0), int(world_minutes / 60.0) % 24, world_minutes % 60]
	var offshore := _inspection == "station"
	var mechanical := _inspection == "crane" or _inspection == "net"
	var brine_tank := _inspection == "brine_tank"
	_inspection_title.text = {"pump": "手摇泵", "filter": "膜淡化器", "source": "进水桶", "tank": "淡水储罐", "station": "浮式淡化站", "crane": "甲板吊机", "net": "浮式集捞网"}.get(_inspection, "供水工位")
	if brine_tank:
		_inspection_title.text = "浓盐水回收罐"
	if offshore:
		_inspection_title.text = "浮式淡化站" if simulation.station.is_floating() else "甲板淡化站"
	_inspection_route.text = "海水进管 · 扬水加压 · 膜分流" if offshore else ("打捞任务与设备状态" if mechanical else "人力泵送与淡水库存")
	_details.visible = not mechanical
	_draw_water.visible = offshore or _inspection == "tank"
	_valve.visible = _inspection in ["filter", "tank"]
	_valve.text = "关闭淡水出水阀" if simulation.freshwater_valve_open else "打开淡水出水阀"
	_sea_intake_button.visible = _inspection == "source"
	_sea_intake_button.text = "安装船底取水口 · 2 木 1 金属"
	if simulation.sea_intake_installed:
		_sea_intake_button.text = "关闭船底取水阀" if simulation.sea_intake_open else "打开船底取水阀"
	_pump_motor_button.visible = _inspection == "pump"
	_pump_motor_button.text = "加装配电电机 · 1 木 2 金属"
	if simulation.pump_motor_installed:
		_pump_motor_button.text = "断开电机并恢复手摇" if simulation.electric_pump_on else "接通配电电机"
	_brine_transfer_button.visible = brine_tank
	_brine_transfer_button.text = "送往工艺台 · %d L" % Simulation.BRINE_TRANSFER_LITERS
	_hose.visible = offshore
	_service.visible = offshore
	_pump_button.visible = offshore or (_inspection == "pump" and not simulation.electric_pump_on) or mechanical
	_filter_button.visible = _inspection == "filter" or _inspection == "pump"
	_water_reading.text = "%d / %d L  总管淡水" % [simulation.available_water(), simulation.TANK_CAPACITY]
	_water_progress.max_value = simulation.TANK_CAPACITY
	_water_progress.value = simulation.available_water()
	if brine_tank:
		_water_reading.text = "%d / %d L  浓盐水" % [simulation.brine_water, Simulation.BRINE_CAPACITY]
		_water_progress.max_value = Simulation.BRINE_CAPACITY
		_water_progress.value = simulation.brine_water
	_source.text = "%d L" % (simulation.station.feed_drawn if offshore else simulation.source_water)
	_raw.text = "%d L" % (simulation.station.freshwater if offshore else simulation.raw_water)
	_brine.text = "%d L" % (simulation.station.brine if offshore else simulation.brine_water)
	_source.get_parent().get_child(0).text = "累计进水" if offshore else "海水储备"
	_raw.get_parent().get_child(0).text = "入罐淡水" if offshore else "原水缓冲"
	_brine.get_parent().get_child(0).text = "累计盐水" if offshore else "浓盐水"
	_pump_button.text = ("取消手摇排班" if simulation.worker_assigned else "分派工人摇泵")
	_filter_button.text = "停止淡化器" if simulation.filter_enabled else "开启淡化器"
	var active_jobs: int = simulation.salvage_jobs.size()
	var salvage_state := "打捞作业 %d" % active_jobs if active_jobs > 0 else ("自动打捞开" if simulation.auto_salvage else "自动打捞关")
	_status.text = _describe_water(simulation)
	if _inspection == "pump" and not simulation.worker_assigned and not simulation.electric_pump_on:
		_status.text += "\n按住摇泵手柄向下扳动。"
	if offshore:
		_hose.text = "断开淡水软管" if simulation.station.connected else "连接淡水软管"
		_service.disabled = simulation.station.wear == 0 or simulation.metal < 1
		_pump_button.text = "取消浮站排班" if simulation.station.crew_assigned else "分派工人到浮站"
		_status.text = simulation.station.status(simulation.TANK_CAPACITY - simulation.available_water())
		if simulation.station.crew_assigned and simulation.tick < simulation.station_arrival_tick:
			_status.text = "工人正在前往浮站"
		elif simulation.station.crew_assigned and simulation.settlement.work_efficiency() == 0.0:
			_status.text = "轮班休息，暂停供能"
	elif mechanical:
		var enabled: bool = simulation.net_salvage_enabled(inspection_cell) if _inspection == "net" else simulation.auto_salvage
		_pump_button.text = "暂停自动打捞" if enabled else "启用自动打捞"
		if _inspection == "net":
			_status.text = "正在收网" if simulation.salvage_jobs.has(inspection_cell) else ("网口已展开，等漂流物经过。" if enabled else "打捞网已暂停。")
		else:
			_status.text = salvage_state
	elif simulation.worker_assigned and simulation.tick < simulation.pump_arrival_tick:
		_status.text = "工人正在前往泵位"
	elif simulation.worker_assigned and simulation.settlement.work_efficiency() == 0.0:
		_status.text = "轮班休息，暂停供能"
	if _inspection == "source":
		_inspection_route.text = "启动储备 · 船底进水 · 原水缓冲"
		if simulation.sea_intake_open:
			_status.text = "储备耗尽后从船底取海水。已取 %d L。" % simulation.seawater_drawn
		elif simulation.sea_intake_installed:
			_status.text = "船底阀已关闭，手摇泵使用剩余储备。"
		else:
			_status.text = "储备有限。安装船底取水口后可继续汲取海水。"
	elif brine_tank:
		_inspection_route.text = "膜淡化副产物 · 结晶原料"
		_status.text = "储罐已满，膜组停止生产。" if simulation.brine_water >= Simulation.BRINE_CAPACITY else "每转运 %d L，工艺仓收入 1 份盐卤。" % Simulation.BRINE_TRANSFER_LITERS
	elif _inspection == "pump" and simulation.electric_pump_on:
		_inspection_title.text = "甲板供水泵"
		_inspection_route.text = "配电母线 · 电机 · 膜淡化"
		_status.text = "%s\n配电余量 %d，处理一批用电 1。" % [_status.text, simulation.industry.energy["electric"]]
	workshop.display(simulation)
	if warehouse.visible:
		warehouse.display(simulation)


func inspection_target() -> String:
	return _inspection


func _describe_water(simulation) -> String:
	if not simulation.worker_assigned and not simulation.electric_pump_on:
		return "等待排班。手摇泵需要一名工人。"
	if simulation.electric_pump_on and int(simulation.industry.energy["electric"]) == 0:
		return "电力不足，供水泵待机。"
	if not simulation.filter_enabled:
		return "淡化器已停用。原水无法进淡水罐。"
	if not simulation.freshwater_valve_open:
		return "出水阀关闭。淡化器等待下游通路。"
	if simulation.available_water() >= simulation.TANK_CAPACITY:
		return "淡水罐已满。已暂停入罐。"
	if simulation.brine_water >= Simulation.BRINE_CAPACITY:
		return "浓盐水罐已满。转运后可恢复淡化。"
	if simulation.source_water == 0 and not simulation.sea_intake_open and simulation.raw_water < 2:
		return "海水桶已用完。"
	return "淡化运行中。淡水与浓盐水分别入账。"


func set_build_selection(kind: String) -> void:
	set_placement_caption(BUILD_TITLES.get(kind, kind) if not kind.is_empty() else "")


func set_placement_caption(caption: String) -> void:
	_build_badge.visible = not caption.is_empty()
	_hint.text = caption + "   ·   左键施工 / 右键收回"

func set_world_target(active: bool) -> void:
	if _world_target != active:
		_world_target = active
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if active else Input.CURSOR_ARROW)


func build_title(kind: String) -> String:
	return BUILD_TITLES.get(kind, "")


func blocks_world(point: Vector2) -> bool:
	for panel in [_top, _navigation, _water_panel, workshop, _weather_panel, warehouse, blueprint_book, harbour_panel, _chart, _voyage_log]:
		if panel.visible and panel.get_global_rect().has_point(point):
			return true
	for panel in extra_dialogs:
		if panel.visible and panel.get_global_rect().has_point(point):
			return true
	return false


func notify(message: String) -> void:
	_notification.text = message
	_notification_box.show()
	_notification_timer.start(3.4)


func _label(text: String, size: int, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func _meter(row: HBoxContainer, title: String, tint: Color) -> Label:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var glass := _style(ShipUI.surface("water", 1), tint.darkened(0.36), 6, 5, 6)
	glass.border_width_top = 3
	card.add_theme_stylebox_override("panel", glass)
	row.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	var caption := _label(title, 12, ShipUI.ink("water"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption)
	var value := _label("", 17, tint)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(value)
	return value


func _button(title: String, minimum_width: float = 0.0, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(minimum_width, 38)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_skin_button(button, primary)
	return button


func _lever(title: String, family: String) -> Button:
	var handle := WorkstationHandle.new()
	handle.text = title
	handle.custom_minimum_size.y = 42
	handle.tooltip_text = "按住向下扳动。也可聚焦后按 Enter。"
	ShipUI.skin_button(handle, false, false, family)
	return handle


func _skin_button(button: Button, primary: bool) -> void:
	ShipUI.skin_button(button, false, primary)


func _style(fill: Color, border: Color, corner: int, padding_x: int = 0, padding_y: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_corner_radius_all(corner)
	style.set_border_width_all(0 if border.a <= 0.0 else 1)
	style.content_margin_left = padding_x
	style.content_margin_right = padding_x
	style.content_margin_top = padding_y
	style.content_margin_bottom = padding_y
	return style


func _place(control: Control, left: float, top: float, right: float, bottom: float, inset_left: float, inset_top: float, inset_right: float, inset_bottom: float) -> void:
	if DisplayServer.is_touchscreen_available() or "--touch-ui" in OS.get_cmdline_user_args():
		if left == 0.5 and right == 0.5 and control in [warehouse, blueprint_book, harbour_panel, workshop, _water_panel]:
			left = 0.0
			right = 1.0
			top = 0.0
			bottom = 1.0
			inset_left = 12.0
			inset_top = 12.0
			inset_right = -12.0
			inset_bottom = -12.0
	control.anchor_left = left
	control.anchor_top = top
	control.anchor_right = right
	control.anchor_bottom = bottom
	control.offset_left = inset_left
	control.offset_top = inset_top
	control.offset_right = inset_right
	control.offset_bottom = inset_bottom

func fit_worktop(control: Control) -> void:
	if DisplayServer.is_touchscreen_available() or "--touch-ui" in OS.get_cmdline_user_args():
		_place(control, 0, 0, 1, 1, 12, 12, -12, -12)
