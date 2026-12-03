extends PanelContainer

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Industry := preload("res://Data/Industry/industry_catalog.gd")
const World := preload("res://Simulation/prototype_simulation.gd")
const BLUEPRINT_INK := Color("#162537")
const GRID_BLUE := Color("#526e85")
const BRASS := Color("#cfa576")
const CATEGORY_ICONS := {
	"甲板": "build", "structure": "build", "construction": "build",
	"industry": "tools", "chemistry": "tools", "organic": "seed", "isotope": "inspect", "gas": "air",
	"energy": "power", "agriculture": "seed", "aquaculture": "fish", "fishing": "fish", "animal": "partner",
	"food": "bowl", "cooking": "fire", "medical": "medical", "health": "medical",
	"storage": "storage", "logistics": "crate", "automation": "settings", "physics": "gear",
	"companions": "partner", "exploration": "chart", "decor": "pin",
	"residents": "person",
}
signal choose(id: String, mode: String)
signal custom_desalination

const CATEGORY_NAMES := {
	"structure": "甲板与打捞", "industry": "化学与加工", "energy": "能源",
	"agriculture": "农业", "aquaculture": "水产", "food": "厨房", "medical": "医疗",
	"storage": "仓储", "automation": "自动化", "physics": "物理",
	"chemistry": "化学与提取", "construction": "建筑与甲板", "cooking": "厨房",
	"organic": "有机化工", "isotope": "同位素", "gas": "气体与供氧",
	"fishing": "钓捕设备", "animal": "生物工位", "health": "医疗与生活", "logistics": "建材与仓储",
	"companions": "动物伙伴", "exploration": "远征装备", "decor": "甲板装饰",
	"residents": "住居与公共设施",
}
const STARTERS := {
	"deck": {"name":"木甲板", "category":"甲板", "cost":{"wood":2}, "visual":"deck"},
	"steel_deck": {"name":"钢格栅", "category":"甲板", "cost":{"wood":1,"metal":1}, "visual":"deck"},
	"net": {"name":"舷侧集捞网", "category":"甲板", "cost":{"wood":4,"metal":1}, "visual":"net"},
	"crane": {"name":"甲板打捞吊臂", "category":"甲板", "cost":{"wood":5,"metal":4}, "visual":"crane"},
	"custom_desalination": {"name":"定制膜淡化站", "category":"甲板", "visual":"desalination"},
}

var _catalog := {}
var _materials := {}
var _stock := {}
var _deck_supplies := {}
var _built_starters: Array = []
var _focus_id := ""
var _ids: Array[String] = []
var _catalogue: ItemList
var _search: LineEdit
var _classes: OptionButton
var _title: Label
var _details: Label
var _cost: Label
var _mode: OptionButton
var _take: Button
var _selected := ""
var _viewport: SubViewport
var _model: Node3D
var _preview_factory: Callable
var _seen_mode := ""
var _seen_id := ""
var _preview_camera: Camera3D

func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plate(Color("#141e2a"), BRASS.darkened(0.26), 9, 17, 15))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	add_child(layout)
	var top := HBoxContainer.new()
	layout.add_child(top)
	var heading := UI.label("造船册", 31, UI.PAPER, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var close := UI.button("合上", true, false, "stores")
	close.pressed.connect(hide)
	top.add_child(close)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 13)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)
	var index_drawer := PanelContainer.new()
	index_drawer.custom_minimum_size.x = 245
	index_drawer.add_theme_stylebox_override("panel", UI.plate(Color("#ddd0b5"), BRASS, 4, 10, 9))
	columns.add_child(index_drawer)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	index_drawer.add_child(left)
	_classes = OptionButton.new()
	UI.skin_button(_classes, true, false, "stores")
	_classes.item_selected.connect(func(_index: int): _list())
	left.add_child(_classes)
	_search = LineEdit.new()
	_search.placeholder_text = "查找设备、材料或用途"
	_search.add_theme_color_override("font_color", UI.INK)
	_search.add_theme_color_override("font_placeholder_color", UI.INK.lightened(0.3))
	_search.add_theme_stylebox_override("normal", UI.plate(UI.CREAM, BRASS, 3, 9, 7))
	_search.text_changed.connect(func(_query: String): _list())
	left.add_child(_search)
	_catalogue = ItemList.new()
	_catalogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalogue.add_theme_stylebox_override("panel", UI.plate(Color("#ccc0a6"), Color.TRANSPARENT, 2, 6, 6))
	_catalogue.add_theme_stylebox_override("selected", UI.plate(Color("#a3b7be"), Color("#6b8992"), 3, 5, 4))
	_catalogue.add_theme_stylebox_override("selected_focus", UI.plate(Color("#a3b7be"), Color("#6b8992"), 3, 5, 4))
	_catalogue.add_theme_color_override("font_color", UI.INK)
	_catalogue.add_theme_color_override("font_selected_color", UI.INK)
	_catalogue.add_theme_constant_override("v_separation", 8)
	_catalogue.item_selected.connect(func(index: int): _pick(_ids[index]))
	left.add_child(_catalogue)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 7)
	columns.add_child(right)
	_title = UI.label("", 26, UI.PAPER, true)
	right.add_child(_title)
	_create_preview(right)
	_details = UI.label("", 14, UI.ink("chart"))
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.custom_minimum_size.y = 42
	right.add_child(_details)
	var instructions := HBoxContainer.new()
	instructions.add_theme_constant_override("separation", 8)
	right.add_child(instructions)
	_mode = OptionButton.new()
	UI.skin_button(_mode, true, false, "stores")
	_mode.add_icon_item(UI.icon("build"), "甲板支座")
	_mode.add_icon_item(UI.icon("water"), "舷侧浮筒")
	_mode.item_selected.connect(func(_index: int): _describe())
	instructions.add_child(_mode)
	_cost = UI.label("", 13, UI.accent("chart"))
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cost.custom_minimum_size.y = 40
	instructions.add_child(_cost)
	_take = UI.button("携带蓝图到甲板", false, true, "chart")
	_take.pressed.connect(_take_blueprint)
	right.add_child(_take)
	hide()

func open_catalogue(entries: Dictionary, materials: Dictionary, stock: Dictionary, preview_factory: Callable, deck_supplies: Dictionary, focus_id := "", built_starters: Array = []) -> void:
	_catalog = STARTERS.duplicate(true)
	_catalog.merge(entries)
	for id: String in World.STARTER_PLANS:
		var plan: Dictionary = World.STARTER_PLANS[id].duplicate()
		plan["category"] = "甲板"
		_catalog[id] = plan
	_materials = materials
	_stock = stock
	_deck_supplies = deck_supplies
	_preview_factory = preview_factory
	_built_starters = built_starters
	_focus_id = focus_id
	_classes.clear()
	_classes.add_icon_item(UI.icon("build"), "所有蓝图")
	_classes.set_item_metadata(0, "")
	var groups := {}
	var focus_group := _group_for(_catalog[focus_id]) if _catalog.has(focus_id) else ""
	var class_index := 0
	var visible_count := 0
	for id: String in _catalog:
		if _already_installed(id) and id != _focus_id:
			continue
		var group := _group_for(_catalog[id])
		groups[group] = int(groups.get(group, 0)) + 1
		visible_count += 1
	_classes.set_item_text(0, "所有蓝图  ·  %d" % visible_count)
	for group: String in groups:
		_classes.add_icon_item(UI.icon(CATEGORY_ICONS.get(group, "tools")), "%s  ·  %d" % [CATEGORY_NAMES.get(group, group), groups[group]])
		var index := _classes.item_count - 1
		_classes.set_item_metadata(index, group)
		if group == focus_group:
			class_index = index
	_classes.select(class_index)
	if not focus_group.is_empty():
		_selected = focus_id
	_search.clear()
	_list()
	show()

func _list() -> void:
	if _catalogue == null:
		return
	_catalogue.clear()
	_ids.clear()
	var group: String = _classes.get_selected_metadata() if _classes.item_count > 0 else ""
	var query := _search.text.strip_edges().to_lower()
	for id: String in _catalog:
		if _already_installed(id) and id != _focus_id:
			continue
		var item: Dictionary = _catalog[id]
		if not group.is_empty() and group != _group_for(item):
			continue
		var searchable := "%s %s %s %s" % [id, item["name"], str(item.get("tags", [])), _material_list(item.get("cost", {}), false)]
		if not query.is_empty() and searchable.to_lower().find(query) < 0:
			continue
		var name_text: String = item["name"]
		if _already_installed(id):
			name_text += " · 已安装"
		_catalogue.add_item(name_text, UI.icon(CATEGORY_ICONS.get(_group_for(item), "tools")))
		_ids.append(id)
	if _ids.is_empty():
		_pick("")
		return
	var index := maxi(_ids.find(_selected), 0)
	_catalogue.select(index)
	_pick(_ids[index])

func _group_for(item: Dictionary) -> String:
	var tags: Array = item.get("tags", [])
	for spec in [["生物设备", "animal"], ["捕捞", "fishing"], ["有机化学", "organic"],
		["同位素", "isotope"], ["气体", "gas"], ["配餐", "cooking"]]:
		if spec[0] in tags:
			return spec[1]
	if item.get("id", "") == "eel_generator":
		return "animal"
	return item["category"]

func _pick(id: String) -> void:
	_selected = id
	var index := _ids.find(id)
	if index >= 0 and not _catalogue.is_selected(index):
		_catalogue.select(index)
		_catalogue.ensure_current_is_visible.call_deferred()
	_describe()

func _describe() -> void:
	var item: Dictionary = _catalog.get(_selected, {})
	var installed := _already_installed(_selected)
	_take.disabled = item.is_empty() or installed
	_title.text = item.get("name", "没有找到蓝图")
	_mode.visible = item.get("mounts", []).size() > 1
	_take.text = "打开零件装配台" if _selected == "custom_desalination" else "携带蓝图"
	if installed:
		_take.text = "已安装"
	var operation: Dictionary = item.get("operation", {})
	var dimensions: Vector2i = item.get("footprint", Vector2i.ONE)
	var weight := int(item.get("mass_kg", 0))
	var caption := "%d × %d 格  ·  %d kg  ·  每格 %d kg" % [dimensions.x, dimensions.y, weight, ceili(float(weight) / (dimensions.x * dimensions.y))]
	var input: String = _material_list(operation.get("input", {}), false)
	var output: String = _material_list(operation.get("output", {}), false)
	if not input.is_empty() or not output.is_empty():
		caption += "\n%s  →  %s" % [input if not input.is_empty() else "设备", output if not output.is_empty() else "工序"]
	elif not operation.is_empty():
		caption += "\n" + " · ".join(item.get("tags", []).slice(1))
	_details.text = item.get("description", caption) if not STARTERS.has(_selected) else "基础船体施工" if _selected != "custom_desalination" else "按槽位搭配泵、膜、传动和接驳组件。"
	if item.has("population_capacity"):
		var mounting := "独立浮台 · " if item.get("floating_only", false) else ""
		var capacity := "床位" if item.get("population_housing", false) else "人口容量"
		_details.text += "\n%s%d × %d 格  ·  %s +%d" % [mounting, dimensions.x, dimensions.y, capacity, item["population_capacity"]]
	elif item.get("floating_only", false):
		_details.text += "\n独立浮台 · %d × %d 格" % [dimensions.x, dimensions.y]
	var cost: Dictionary = item.get("cost", {}).duplicate()
	var mode := _selected_mount(item)
	if mode == "floating":
		for material_id: String in item.get("float_cost", {}):
			cost[material_id] = int(cost.get(material_id, 0)) + int(item["float_cost"][material_id])
	_cost.text = "备料  " + _material_list(cost, true) if not cost.is_empty() else ""
	var stock := _deck_supplies if _uses_deck_supplies(_selected) else _stock
	for id: String in cost:
		if int(stock.get(id, 0)) < int(cost[id]):
			_cost.text += "\n部分备料不足，施工前可先回收或加工。"
			break
	if _preview_factory.is_valid() and (_selected != _seen_id or mode != _seen_mode):
		_seen_id = _selected
		_seen_mode = mode
		if _model != null:
			_viewport.remove_child(_model)
			_model.queue_free()
			_model = null
		if not item.is_empty():
			_model = _preview_factory.call(_selected, item, mode)
			if _model != null:
				_preview_camera.size = maxf(1.9, Vector2(dimensions).length() * 0.95)
				_viewport.add_child(_model)
				_model.rotation.y = -0.28

func _selected_mount(item: Dictionary) -> String:
	var mounts: Array = item.get("mounts", ["deck"])
	return mounts[clampi(_mode.selected, 0, mounts.size() - 1)]

func _uses_deck_supplies(id: String) -> bool:
	return STARTERS.has(id) or World.STARTER_PLANS.has(id)

func _already_installed(id: String) -> bool:
	return World.STARTER_PLANS.has(id) and id in _built_starters

func _material_list(cost: Dictionary, show_stock: bool) -> String:
	var parts := PackedStringArray()
	for id: String in cost:
		if int(cost[id]) <= 0:
			continue
		var record: Dictionary = _materials.get(id, {})
		var names := {"wood":"木料", "metal":"金属"}
		var label: String = record.get("name", names.get(id, Industry.item_name(id)))
		var amount := "%s ×%s" % [label, cost[id]]
		if show_stock:
			var stock := _deck_supplies if _uses_deck_supplies(_selected) else _stock
			amount += "（有 %d）" % int(stock.get(id, 0))
		parts.append(amount)
	return "  ·  ".join(parts)

func _take_blueprint() -> void:
	if _take.disabled:
		return
	hide()
	if _selected == "custom_desalination":
		custom_desalination.emit()
	else:
		choose.emit(_selected, _selected_mount(_catalog.get(_selected, {})))

func _create_preview(right: VBoxContainer) -> void:
	var base := PanelContainer.new()
	base.size_flags_vertical = Control.SIZE_EXPAND_FILL
	base.add_theme_stylebox_override("panel", UI.plate(BLUEPRINT_INK, GRID_BLUE, 2, 1, 1))
	right.add_child(base)
	var grid := DrawingGrid.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(grid)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size.y = 225
	base.add_child(frame)
	_viewport = SubViewport.new()
	_viewport.world_3d = World3D.new()
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(_viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.15
	camera.position = Vector3(2.5, 2.25, 3.25)
	_viewport.add_child(camera)
	camera.look_at(Vector3(0, 0.42, 0))
	camera.current = true
	_preview_camera = camera
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-47, -35, 0)
	lamp.light_energy = 1.25
	_viewport.add_child(lamp)
	var ambient := WorldEnvironment.new()
	ambient.environment = Environment.new()
	ambient.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.environment.ambient_light_color = Color("#dce9e4")
	ambient.environment.ambient_light_energy = 0.85
	_viewport.add_child(ambient)


class DrawingGrid extends Control:
	func _draw() -> void:
		var left := 13
		var top := 13
		for x in range(left, int(size.x) - 10, 22):
			draw_line(Vector2(x, top), Vector2(x, size.y - top), Color(GRID_BLUE, 0.36), 1.0)
		for y in range(top, int(size.y) - 10, 22):
			draw_line(Vector2(left, y), Vector2(size.x - left, y), Color(GRID_BLUE, 0.36), 1.0)
		draw_rect(Rect2(7.0, 7.0, size.x - 14.0, size.y - 14.0), Color(GRID_BLUE, 0.82), false, 1.0)

