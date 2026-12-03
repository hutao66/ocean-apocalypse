extends PanelContainer

const Catalog = preload("res://Data/CreationBench/station_parts.gd")
const StationScene = preload("res://Scenes/FloatingStation/floating_station.tscn")
const UI = preload("res://Scenes/Interface/ship_ui.gd")
const Handle = preload("res://Scenes/Interface/workstation_handle.gd")
signal part_selected(part_id: String)
signal part_removed(socket: String)
signal mount_selected(mode: String)
signal ports_requested
signal fabrication_requested
signal model_requested(prompt: String)
signal closed

var _parts: Dictionary = {}
var _slot_parts: Dictionary = {}
var _mount: OptionButton
var _status: Label
var _cost: Label
var _prompt: LineEdit
var _ports: Button
var _install: Button
var _model: Button
var _report := ""
var _preview_station: Node3D
var _preview_parts: Array = []
var _preview_mount := ""
var _model_busy := false


func _ready() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#102c37")
	paper.border_color = Color("#7a9597")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(6)
	paper.content_margin_left = 19
	paper.content_margin_right = 19
	paper.content_margin_top = 14
	paper.content_margin_bottom = 16
	add_theme_stylebox_override("panel", paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := _label("创造台   /   淡化装配", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := _button("收起")
	header.add_child(close_button)
	close_button.pressed.connect(func(): closed.emit())
	var mounting := HBoxContainer.new()
	mounting.add_child(_label("安装形态", 13))
	_mount = OptionButton.new()
	_mount.add_item("双浮筒 · 舷侧安装")
	_mount.add_item("钢支座 · 甲板安装")
	_mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mount.item_selected.connect(func(index: int): mount_selected.emit("deck" if index == 1 else "floating"))
	mounting.add_child(_mount)
	column.add_child(mounting)
	_add_preview(column)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	column.add_child(grid)
	for socket in Catalog.REQUIRED_SOCKETS + Catalog.OPTIONAL_SOCKETS:
		var optional: bool = socket in Catalog.OPTIONAL_SOCKETS
		grid.add_child(_label(Catalog.SLOT_NAMES[socket], 13))
		var picker := OptionButton.new()
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.custom_minimum_size.y = 25
		picker.add_item("留空" if optional else "选择部件")
		var ids: Array[String] = [""]
		for part_id: String in Catalog.PARTS:
			var part: Dictionary = Catalog.PARTS[part_id]
			if part["socket"] != socket:
				continue
			ids.append(part_id)
			var format := "%s  ·  %d kg"
			picker.add_item(format % [part["name"], part["kg"]])
			picker.set_item_tooltip(ids.size() - 1, _part_tooltip(part))
		picker.item_selected.connect(func(index: int): _select_part(socket, ids[index]))
		grid.add_child(picker)
		_parts[socket] = picker
		_slot_parts[socket] = ids
	_status = _label("", 13)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 39
	column.add_child(_status)
	_cost = _label("", 13)
	column.add_child(_cost)
	var circuit := HBoxContainer.new()
	column.add_child(circuit)
	_ports = _assembly_handle("试接端口", "valve")
	_ports.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ports.pressed.connect(func(): ports_requested.emit())
	circuit.add_child(_ports)
	_install = _assembly_handle("施工并浮系", "build")
	_install.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_install.pressed.connect(func(): fabrication_requested.emit())
	circuit.add_child(_install)
	var prompt_row := HBoxContainer.new()
	column.add_child(prompt_row)
	_prompt = LineEdit.new()
	_prompt.placeholder_text = "让本地模型给个装配建议"
	_prompt.max_length = 150
	_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_row.add_child(_prompt)
	_model = _button("问工坊助手")
	_model.pressed.connect(_send_prompt)
	_prompt.text_submitted.connect(func(_text: String): _send_prompt())
	prompt_row.add_child(_model)


func display(simulation) -> void:
	var project = simulation.station
	var cost: Vector2i = project.fabrication_cost()
	var component_ids: Array = project.parts.values()
	if component_ids != _preview_parts:
		_preview_parts = component_ids.duplicate()
		_preview_station.call("set_components", component_ids)
	if project.mount_mode != _preview_mount:
		_preview_mount = project.mount_mode
		_preview_station.call("set_mount_mode", _preview_mount)
	_mount.select(0 if project.is_floating() else 1)
	_mount.disabled = project.built
	for socket: String in _parts:
		var picker: OptionButton = _parts[socket]
		var ids: Array = _slot_parts[socket]
		var current: String = project.parts.get(socket, "")
		picker.select(maxi(0, ids.find(current)))
		picker.disabled = project.built
		picker.tooltip_text = _part_tooltip(Catalog.PARTS[current]) if Catalog.PARTS.has(current) else ""
	_ports.disabled = project.built or not project.compatibility_reason().is_empty()
	_install.disabled = project.built or project.links.is_empty()
	_install.text = "施工并浮系" if project.is_floating() else "施工并固定底座"
	_model.disabled = _model_busy or project.built
	_cost.text = "造价 %d 木 / %d 金  ·  物料库存 %d 木 / %d 金\n底座与部件 %d kg  ·  检修间隔 %d L" % [cost.x, cost.y, simulation.wood, simulation.metal, project.installation_mass(), project.service_limit()]
	if visible and not project.is_floating():
		var capacity: int = project.deck_capacity() if project.built else project.preview_deck_capacity(simulation.decks, simulation.buildings, {}, simulation.steel_decks)
		_cost.text += "\n满载 %d kg  ·  可用四格承重 %d kg" % [project.operating_mass(), capacity]
	var commissioning: String = project.compatibility_reason()
	if commissioning.is_empty():
		commissioning = "海水 → 加压 → 膜分流 → 供水"
		if not project.is_floating():
			commissioning += "\n四格承重，同一槽位选择会改变重量和检修间隔。"
	_status.text = _report if not _report.is_empty() else commissioning


func _select_part(socket: String, part_id: String) -> void:
	if part_id.is_empty():
		part_removed.emit(socket)
	else:
		part_selected.emit(part_id)


func _part_tooltip(part: Dictionary) -> String:
	var labels := PackedStringArray()
	for tag: String in part["tags"]:
		labels.append(Catalog.TAG_NAMES.get(tag, tag))
	var description := "%s\n%d 木 / %d 金 · %d kg" % [" · ".join(labels), part["wood"], part["metal"], part["kg"]]
	if part.has("flow"):
		description += "\n每批最大通量 %d L" % part["flow"]
	if part.has("cadence"):
		description += "\n每批间隔 %d 步" % part["cadence"]
	if part.has("service"):
		description += "\n检修间隔 %+d L" % part["service"]
	return description


func set_report(message: String) -> void:
	_report = message


func set_model_busy(busy: bool) -> void:
	_model_busy = busy
	_model.disabled = busy
	_model.text = "编写建议…" if busy else "问工坊助手"


func _send_prompt() -> void:
	var query := _prompt.text.strip_edges()
	model_requested.emit("用手摇机构和膜组件设计一台海上淡化设备。" if query.is_empty() else query)


func _add_preview(column: VBoxContainer) -> void:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size.y = 116
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(frame)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(viewport)
	var world := WorldEnvironment.new()
	var lighting := Environment.new()
	lighting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.ambient_light_color = Color("#b9d1d7")
	lighting.ambient_light_energy = 0.72
	world.environment = lighting
	viewport.add_child(world)
	var daylight := DirectionalLight3D.new()
	daylight.rotation_degrees = Vector3(-54, -36, 0)
	daylight.light_color = Color("#ffe1b6")
	daylight.light_energy = 1.25
	viewport.add_child(daylight)
	_preview_station = StationScene.instantiate()
	_preview_station.call("set_components", [])
	viewport.add_child(_preview_station)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(3.0, 2.8, 4.2)
	camera.look_at(Vector3(0.0, 0.43, 0.0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.72
	camera.make_current()


func _label(value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#dbe7db"))
	return label


func _button(value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 34
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


func _assembly_handle(caption: String, symbol: String) -> Button:
	var handle := Handle.new()
	handle.text = caption
	handle.custom_minimum_size.y = 39
	handle.tooltip_text = "按住向下扳动。也可聚焦后按 Enter。"
	UI.label_button(handle, symbol)
	return handle
