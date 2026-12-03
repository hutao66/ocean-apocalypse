extends PanelContainer
## Warehouse ledger. Tabs read the actual simulation inventory and send work orders.

signal closed
signal action_requested(action_id: String)

const Catalog = preload("res://Data/Industry/element_catalog.gd")
const IndustryCatalog = preload("res://Data/Industry/industry_catalog.gd")
const LiquidGauge = preload("res://Scenes/Storage/liquid_gauge.gd")
const ShelfIcon = preload("res://Scenes/Storage/shelf_icon.gd")
const MaterialLedger = preload("res://Scenes/Storage/material_ledger.gd")
const ShelfSurface = preload("res://Scenes/Storage/shelf_surface.gd")
const UI = preload("res://Scenes/Interface/ship_ui.gd")

const INK := UI.CREAM
const DIM := UI.MINT
const BRASS := UI.BRASS
const TEAL := UI.MINT
const EDGE := Color("#626783")
const CABINET_INK := Color("#181e27")
const COPPER_EDGE := Color("#c79a70")
const TAB_FAMILIES := ["chemistry", "medical", "water", "growth", "stores", "water"]
const TAB_ICONS := ["inspect", "medical", "water", "seed", "crate", "bowl"]
const CELL_EDGE := 46
const SHELF_STOCK := [
	["bandage", "绷带", "包扎与止血", "纱布卷"],
	["antiseptic", "消毒剂", "清理污染伤口", "药液"],
	["saline", "盐水", "补液消耗品", "药液"],
	["splint", "夹板", "固定肢体损伤", "固定件"],
	["blanket", "保温毯", "低温照护用品", "织物"],
]
const CROP_STOCK := [
	["seed_wheat", "小麦种", "耐盐 · 偏干", "种子匣"],
	["seed_potato", "马铃薯种", "需肥 · 产量高", "种子匣"],
	["seed_greens", "绿叶菜种", "生长快 · 需水", "种子匣"],
	["seed_rice", "水稻种", "水田 · 管供淡水", "种子匣"],
	["mushroom_spawn", "平菇菌种", "菌菇棚 · 木屑菌棒", "菌种袋"],
	["tree_seed", "海岸杨幼苗", "育林浮圃 · 木料生产", "苗袋"],
	["compost", "堆肥", "恢复苗床肥力", "木盒"],
	["plant_scraps", "植物残料", "两份可堆肥", "木盒"],
]
const PRODUCE := [
	["grain", "谷物", "可送厨房", "谷粒"],
	["potato", "马铃薯", "块茎", "块茎"],
	["greens", "绿叶菜", "鲜菜", "叶菜"],
	["rice", "稻谷", "水田收成", "稻穗"],
	["mushroom", "平菇", "冷藏 · 可煮平菇海带汤", "平菇"],
]
const TANKS := [
	["ship_water", "船用淡水", "供水总管", Color("#72c1d3")],
	["freshwater", "淡水", "供水管路", Color("#56b8d7")],
	["seawater", "原海水", "进水管路", Color("#438d98")],
	["brine", "浓盐水", "浓缩副产物", Color("#87a9a6")],
	["salt_solution", "盐水溶液", "配料工位", Color("#7bb4ab")],
	["carbonated_water", "含气水", "化验库存", Color("#81bbd7")],
	["steam", "蒸汽", "气相缓冲", Color("#c2bea2")],
	["service_water", "回用水", "工艺与清洗", Color("#789cab")],
	["high_brine", "浓缩盐卤", "结晶与回收", Color("#b7ac7e")],
	["wash_slurry", "洗涤浆", "湿法分离", Color("#8d988b")],
	["ore_tailings", "洗矿尾浆", "洗选与尾矿回收", Color("#ac8773")],
	["reactor_coolant", "循环冷却介质", "机组冷却供给", Color("#6ea8c4")],
	["reactor_coolant_return", "热循环回水", "机组余热回收", Color("#c28f59")],
	["plant_oil", "粗榨植物油", "油脂与护衬", Color("#b29458")],
	["clarified_plant_oil", "澄清工艺油", "造船黏结料", Color("#c3a558")],
	["sugar_mash", "糖化液", "发酵原料", Color("#ad8a66")],
	["lactic_broth", "乳酸发酵液", "有机发酵", Color("#bc8279")],
	["neutralized_broth", "乳酸钙回收液", "发酵液后处理", Color("#ab9c91")],
]

var _summary: Label
var _element_count: Label
var _selected_info: Label
var _sample_button: Button
var _medical_state: Label
var _care_state: Label
var _care_supplies: Label
var _crop_state: Label
var _elements: Dictionary = {}
var _stock_labels: Dictionary = {}
var _stock_buttons: Dictionary = {}
var _work_rest: Button
var _material_ledger: VBoxContainer
var _tank_widgets: Dictionary = {}
var _stock := {}
var _registered_elements := {}
var _selected := ""
var _tabs: TabContainer
var _mount_choices: Dictionary = {}
var _latest_simulation
var _glass_door: PharmacyDoor
var _glass_latch: Button
var _pharmacy_open := false
var _shelf_racks: Dictionary = {}
var _tab_pick: OptionButton


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, 0)
	add_theme_stylebox_override("panel", UI.plate(CABINET_INK, COPPER_EDGE.darkened(0.22), 8, 17, 13))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := UI.label("船务仓储", 28, UI.CREAM, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_summary = _label("", 14, UI.accent("stores"))
	header.add_child(_summary)
	var exit := _button("收起")
	exit.custom_minimum_size.y = 44
	exit.pressed.connect(func(): closed.emit())
	header.add_child(exit)
	_tab_pick = OptionButton.new()
	_tab_pick.custom_minimum_size.y = 44
	UI.skin_button(_tab_pick, false, false, "stores")
	_tab_pick.item_selected.connect(func(index: int): _tabs.current_tab = index)
	column.add_child(_tab_pick)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override("font_size", 16)
	_tabs.tab_changed.connect(_style_tab)
	column.add_child(_tabs)
	_add_elements()
	_add_shelved_goods("医药柜", SHELF_STOCK, "medical")
	_add_liquids()
	_add_shelved_goods("种子柜", CROP_STOCK, "growth")
	_add_materials()
	_add_shelved_goods("食材冷藏", PRODUCE, "water")
	for index in range(TAB_ICONS.size()):
		var crest := UI.icon(TAB_ICONS[index])
		_tabs.set_tab_icon(index, crest)
		_tabs.set_tab_icon_max_width(index, 20)
		_tab_pick.add_icon_item(crest, _tabs.get_tab_title(index))
	_style_tab(_tabs.current_tab)
	_skin_periodic_table.call_deferred()
	resized.connect(_resize_warehouse)
	_resize_warehouse()


func _style_tab(index: int) -> void:
	if index >= 0 and index < TAB_FAMILIES.size():
		var family: String = TAB_FAMILIES[index]
		UI.skin_tabs(_tabs, family)
		var edge := UI.accent(family)
		_tabs.add_theme_stylebox_override("panel", UI.plate(UI.surface(family, 2), edge.darkened(0.44), 3, 12, 9))
		_tabs.add_theme_stylebox_override("tab_selected", UI.plate(UI.surface(family, 1), edge, 4, 15, 6))
		_tabs.add_theme_stylebox_override("tab_hovered", UI.plate(CABINET_INK.lightened(0.16), edge.darkened(0.35), 4, 15, 6))
		if _tab_pick.item_count > index:
			_tab_pick.select(index)
	if _latest_simulation != null:
		display(_latest_simulation)


func _resize_warehouse() -> void:
	var narrow := size.x < 760.0
	_tabs.tabs_visible = not narrow
	_tab_pick.visible = narrow
	_summary.visible = size.x >= 540.0
	for family: String in _shelf_racks:
		_shelf_racks[family].columns = 1 if size.x < 450.0 else (2 if narrow else (3 if family == "medical" else 4))


func display(simulation) -> void:
	_latest_simulation = simulation
	var industry = simulation.industry
	var settlement = simulation.settlement
	_stock = industry.inventory.duplicate()
	_registered_elements = industry.analyzed_elements.duplicate()
	var resources: Dictionary = settlement.public_inventory()
	_summary.text = "木料 %d    金属 %d" % [simulation.wood, simulation.metal]
	for key in _mount_choices:
		var choice: Button = _mount_choices[key]
		var mount_info: Dictionary = simulation.FACILITIES[key]
		choice.text = "移回甲板  ·  %d kg" % mount_info["mass"] if simulation.floating_facilities.has(key) else "改为浮式  ·  %d kg  ·  2 木 / 1 金" % mount_info["mass"]
		choice.tooltip_text = simulation.facility_mount_fault(key)
	if visible and _tabs.current_tab == 0:
		var represented := 0
		for symbol: String in _elements:
			var entry: Dictionary = _elements[symbol]
			var quantity: float = float(_stock.get(symbol, 0))
			if quantity > 0:
				represented += 1
			entry["quantity"].text = _quantity(quantity)
			entry["quantity"].add_theme_color_override("font_color", UI.ink("chemistry") if quantity > 0 else UI.accent("chemistry"))
		_element_count.text = "已储存 %d / %d 种    已归档 %d" % [represented, _elements.size(), _registered_elements.size()]
		_refresh_selected()
	for stock_id: String in _stock_labels:
		var stored: int = int(resources.get(stock_id, 0))
		var label: Label = _stock_labels[stock_id]
		var family: String = label.get_meta("stock_family")
		label.text = "%d 件" % stored
		label.add_theme_color_override("font_color", UI.ink(family) if stored > 0 else UI.accent(family))
		if _stock_buttons.has(stock_id):
			_stock_buttons[stock_id].disabled = stored == 0 or not _pharmacy_open
	_medical_state.text = settlement.medical_status()
	_work_rest.disabled = settlement.rest_hours > 0
	_care_state.text = settlement.care_job_status()
	_care_supplies.text = "植物残料 %d · 布料 %d · 待翻修夹板 %d · 待整理保温毯 %d" % [
		resources["plant_scraps"], resources["cloth"], resources["worn_splint"], resources["used_blanket"],
	]
	for tank_id: String in _tank_widgets:
		if tank_id == "ship_water":
			_tank_widgets[tank_id].set_ledger(simulation.available_water(), simulation.TANK_CAPACITY, "L")
		else:
			var quantity := float(_stock.get(tank_id, 0))
			_tank_widgets[tank_id].set_ledger(quantity, industry.inventory_capacity(tank_id), "份")
			var gauge_hint := "%.1f °C" % industry.liquid_temperature(tank_id)
			if tank_id == "steam":
				gauge_hint += "    %.1f bar" % industry.steam_pressure_bar()
			elif IndustryCatalog.item_tags(tank_id).has("saline"):
				gauge_hint += "    %.1f ‰" % industry.liquid_salinity(tank_id)
			_tank_widgets[tank_id].set_condition(gauge_hint)
	if _tabs.current_tab == 4:
		_material_ledger.display(simulation)


func show_crop_status(text: String) -> void:
	_crop_state.text = text


func open_tab(index: int) -> void:
	_tabs.current_tab = clampi(index, 0, _tabs.get_tab_count() - 1)
	show()


func active_tab() -> int:
	return _tabs.current_tab


func _add_elements() -> void:
	var page := _page("元素周期表")
	var guide := HBoxContainer.new()
	page.add_child(guide)
	var instruction := _label("选择元素查看库存、工艺标签和用途", 13, DIM)
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide.add_child(instruction)
	_element_count = _label("", 13, TEAL)
	guide.add_child(_element_count)
	var centered := CenterContainer.new()
	centered.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(centered)
	var grid := GridContainer.new()
	grid.columns = 18
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	centered.add_child(grid)
	var positions: Dictionary = {}
	for element: Dictionary in Catalog.entries():
		positions[Vector2i(element["group"], element["period"])] = element
	for group in range(1, 19):
		var heading := _label(str(group), 10, DIM)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(heading)
	for period in range(1, 8):
		for group in range(1, 19):
			var grid_cell := Vector2i(group, period)
			if positions.has(grid_cell):
				grid.add_child(_element_cell(positions[grid_cell]))
			else:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(CELL_EDGE, 44)
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				grid.add_child(gap)
	var bottom := PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", UI.plate(UI.PAPER, BRASS, 13, 13, 8))
	page.add_child(bottom)
	var detail_row := HBoxContainer.new()
	bottom.add_child(detail_row)
	_selected_info = UI.label("选择元素", 14, UI.INK)
	_selected_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_selected_info.custom_minimum_size.y = 36
	_selected_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_row.add_child(_selected_info)
	_sample_button = UI.button("登记样品", true, true, "chemistry")
	_sample_button.pressed.connect(func(): action_requested.emit("catalog_sample:" + _selected))
	detail_row.add_child(_sample_button)
	if _elements.has("Fe"):
		_select_element("Fe")


func _element_cell(element: Dictionary) -> Button:
	var symbol: String = element["symbol"]
	var button := Button.new()
	button.custom_minimum_size = Vector2(CELL_EDGE, 44)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "%s  %s" % [element["number"], element["name"]]
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE)
	stack.offset_left = 3
	stack.offset_top = 1
	stack.offset_right = -3
	stack.offset_bottom = -1
	stack.add_theme_constant_override("separation", -3)
	button.add_child(stack)
	stack.add_child(_label(str(element["number"]), 9, DIM))
	var code := _label(symbol, 17, INK)
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(code)
	var quantity := _label("0", 9, BRASS)
	quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stack.add_child(quantity)
	_elements[symbol] = {"definition": element, "button": button, "quantity": quantity}
	button.toggle_mode = true
	button.pressed.connect(func(): _select_element(symbol))
	return button


func _skin_periodic_table() -> void:
	for symbol: String in _elements:
		var element: Dictionary = _elements[symbol]
		var button: Button = element["button"]
		var fills := _element_color(element["definition"]["group"], symbol)
		button.add_theme_stylebox_override("normal", UI.plate(fills, EDGE, 7, 0, 0))
		button.add_theme_stylebox_override("hover", UI.plate(fills.lightened(0.14), TEAL, 7, 0, 0))
		button.add_theme_stylebox_override("pressed", UI.plate(fills, BRASS, 7, 0, 0))
		button.add_theme_stylebox_override("focus", _surface(Color.TRANSPARENT, BRASS, 7, 0, 0, 2))


func _select_element(symbol: String) -> void:
	if _elements.has(_selected):
		_elements[_selected]["button"].set_pressed_no_signal(false)
	_selected = symbol
	_elements[_selected]["button"].set_pressed_no_signal(true)
	_refresh_selected()


func _refresh_selected() -> void:
	if _selected.is_empty():
		return
	var item: Dictionary = _elements[_selected]["definition"]
	var quantity := float(_stock.get(_selected, 0))
	var registered := _registered_elements.has(_selected)
	_sample_button.disabled = quantity <= 0 or registered
	_sample_button.text = "已归档" if registered else "登记样品"
	_selected_info.text = "%s  %s   •   原子序数 %s   •   库存 %s 份\n%s   %s" % [
		item["symbol"], item["name"], item["number"], _quantity(quantity),
		item.get("category", ""), item.get("use", ""),
	]


func _element_color(group: int, symbol: String) -> Color:
	if symbol == "H":
		return Color("#2e4647")
	if group == 18:
		return Color("#3b3c58")
	if group >= 13:
		return Color("#335353") if group < 17 else Color("#3d4d5f")
	if group <= 2:
		return Color("#54483a")
	return Color("#2a434d")


func _add_shelved_goods(title: String, stock: Array, family: String) -> void:
	var page := _page(title)
	var is_medical := family == "medical"
	var status := _label("", 14, UI.accent(family))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var manifest := PanelContainer.new()
	manifest.add_theme_stylebox_override("panel", UI.plate(UI.surface(family, 1), UI.accent(family).darkened(0.38), 4, 12, 8))
	manifest.add_child(status)
	if is_medical:
		_medical_state = status
		page.add_child(manifest)
	elif family == "growth":
		_crop_state = status
		page.add_child(manifest)
	else:
		manifest.free()
	var counter := VBoxContainer.new()
	counter.add_theme_constant_override("separation", 8)
	page.add_child(counter)
	if is_medical:
		_glass_latch = _button("拉开玻璃门", family)
		_glass_latch.custom_minimum_size.y = 44
		_glass_latch.pressed.connect(_set_pharmacy_open)
		counter.add_child(_glass_latch)
	elif family == "water":
		var trim := PanelContainer.new()
		trim.add_theme_stylebox_override("panel", UI.plate(Color("#26343a"), Color("#59686a"), 5, 9, 7))
		trim.add_child(_label("冷藏格 · 当季食材", 13, Color("#a9b7b7")))
		counter.add_child(trim)
	var open_shelf := MarginContainer.new()
	open_shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counter.add_child(open_shelf)
	var surface := ShelfSurface.new()
	surface.family = family
	open_shelf.add_child(surface)
	var rack := GridContainer.new()
	rack.columns = 3 if is_medical else 4
	_shelf_racks[family] = rack
	rack.add_theme_constant_override("h_separation", 2)
	rack.add_theme_constant_override("v_separation", 7)
	open_shelf.add_child(rack)
	for item: Array in stock:
		var stock_id: String = item[0]
		var bay := MarginContainer.new()
		bay.add_theme_constant_override("margin_left", 13)
		bay.add_theme_constant_override("margin_right", 11)
		bay.add_theme_constant_override("margin_top", 7)
		bay.add_theme_constant_override("margin_bottom", 11)
		bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rack.add_child(bay)
		var shelf := VBoxContainer.new()
		shelf.add_theme_constant_override("separation", 3)
		bay.add_child(shelf)
		var plate := HBoxContainer.new()
		plate.add_theme_constant_override("separation", 10)
		shelf.add_child(plate)
		var icon := ShelfIcon.new()
		icon.form = item[3]
		plate.add_child(icon)
		var nameplate := VBoxContainer.new()
		nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plate.add_child(nameplate)
		var name := _label(item[1], 16, UI.ink(family))
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nameplate.add_child(name)
		var usage := _label(item[2], 12, UI.accent(family))
		usage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nameplate.add_child(usage)
		var count := _label("", 14, TEAL)
		count.set_meta("stock_family", family)
		var ticket := HBoxContainer.new()
		ticket.add_theme_constant_override("separation", 7)
		shelf.add_child(ticket)
		count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ticket.add_child(count)
		_stock_labels[stock_id] = count
		if is_medical:
			var choose := _button("使用", family)
			choose.custom_minimum_size.y = 44
			choose.disabled = true
			choose.pressed.connect(func(): action_requested.emit("medical_" + stock_id))
			ticket.add_child(choose)
			_stock_buttons[stock_id] = choose
	if is_medical:
		_glass_door = PharmacyDoor.new()
		_glass_door.pressed.connect(_set_pharmacy_open)
		open_shelf.add_child(_glass_door)
		_add_medical_actions(counter)
		_add_care_bench(page)
		_add_mount_choice(page, "medical", "医药柜")
	elif family == "growth":
		page.add_child(UI.label("播种、浇灌和收成留种在各自的苗床进行。", 13, UI.ink("growth")))
	else:
		var meals := OptionButton.new()
		UI.skin_button(meals, false, false, "water")
		meals.custom_minimum_size.y = 44
		meals.add_icon_item(UI.icon("bowl"), "取用基础口粮")
		for entry in [["谷物", "grain"], ["马铃薯", "potato"], ["叶菜", "greens"], ["稻谷", "rice"]]:
			meals.add_icon_item(UI.icon("bowl"), entry[0])
			meals.set_item_metadata(meals.item_count - 1, entry[1])
		meals.item_selected.connect(func(index: int):
			if index > 0:
				action_requested.emit("farm_eat_" + str(meals.get_item_metadata(index)))
				meals.select(0)
		)
		page.add_child(meals)


func _set_pharmacy_open() -> void:
	_pharmacy_open = not _pharmacy_open
	_glass_door.set_open(_pharmacy_open)
	_glass_latch.text = "合上玻璃门" if _pharmacy_open else "拉开玻璃门"
	if _latest_simulation != null:
		display(_latest_simulation)


func _add_medical_actions(counter: Container) -> void:
	var family := "medical"
	var tray := PanelContainer.new()
	tray.custom_minimum_size.x = 172
	tray.add_theme_stylebox_override("panel", UI.plate(CABINET_INK, UI.accent(family).darkened(0.45), 4, 8, 8))
	counter.add_child(tray)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("separation", 8)
	tray.add_child(row)
	var actions := [["medical_drink", "补饮 2 L 淡水"], ["medical_rest", "安排三小时休息"]]
	for entry: Array in actions:
		var action_id: String = entry[0]
		var item := _button(entry[1], family)
		item.custom_minimum_size.y = 44
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.pressed.connect(func(): action_requested.emit(action_id))
		row.add_child(item)
		if action_id == "medical_rest":
			_work_rest = item


func _add_care_bench(page: VBoxContainer) -> void:
	var bench := PanelContainer.new()
	bench.add_theme_stylebox_override("panel", UI.plate_for("medical", 13, 12, 8, 1))
	page.add_child(bench)
	var ledger := VBoxContainer.new()
	ledger.add_theme_constant_override("separation", 6)
	bench.add_child(ledger)
	_care_state = UI.label("", 14, UI.ink("medical"), true)
	ledger.add_child(_care_state)
	_care_supplies = UI.label("", 13, UI.accent("medical"))
	ledger.add_child(_care_supplies)
	ledger.add_child(UI.label("绷带制作与器材翻修在甲板医务台进行。", 13, UI.ink("medical")))


func _add_liquids() -> void:
	var page := _page("储液罐")
	var transfer := _button("工艺淡水转入船用罐  ·  5 L", "water")
	transfer.pressed.connect(func(): action_requested.emit("share_industrial_water"))
	page.add_child(transfer)
	var tray := ScrollContainer.new()
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tray.follow_focus = true
	page.add_child(tray)
	var racks := HBoxContainer.new()
	racks.add_theme_constant_override("separation", 8)
	racks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	racks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.add_child(racks)
	for configuration: Array in TANKS:
		_add_tank(racks, configuration[0], configuration[1], configuration[2], configuration[3])
	for material: String in IndustryCatalog.MATERIALS:
		if not _tank_widgets.has(material) and IndustryCatalog.phase(material) == "liquid":
			_add_tank(racks, material, IndustryCatalog.item_name(material), "化验与工艺", Color("#799fa7"))


func _add_tank(racks: HBoxContainer, material: String, label: String, uses: String, tint: Color) -> void:
	var tank := LiquidGauge.new()
	tank.configure(label, uses, tint)
	tank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	racks.add_child(tank)
	_tank_widgets[material] = tank


func _add_materials() -> void:
	var page := VBoxContainer.new()
	page.name = "材料柜"
	page.add_theme_constant_override("separation", 8)
	_tabs.add_child(page)
	var transfer := _button("两份铁料转为一份建造金属")
	transfer.pressed.connect(func(): action_requested.emit("share_industrial_metal"))
	page.add_child(transfer)
	var docks := HFlowContainer.new()
	page.add_child(docks)
	_add_mount_choice(docks, "storage", "仓储")
	_add_mount_choice(docks, "industry", "工业台")
	_material_ledger = MaterialLedger.new()
	page.add_child(_material_ledger)


func _page(title: String) -> VBoxContainer:
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.follow_focus = true
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.add_child(scroll)
	scroll.add_child(panel)
	return panel


func _add_mount_choice(parent: Container, key: String, caption: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(_label(caption, 13, DIM))
	var choice := _button("改为浮式", "medical" if key == "medical" else "stores")
	row.add_child(choice)
	choice.pressed.connect(func(): action_requested.emit("mount_facility:" + key))
	_mount_choices[key] = choice


func _label(value: String, font_size: int, color: Color) -> Label:
	return UI.label(value, font_size, color)


func _button(value: String, family := "stores") -> Button:
	return UI.button(value, false, false, family)


func _surface(background: Color, border: Color, radius: int, margin_x := 0, margin_y := 0, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style


func _quantity(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, floorf(value)) else "%.2f" % value


class PharmacyDoor extends Button:
	var _open := false
	var _opening := 0.0

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for style: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())
		resized.connect(queue_redraw)
		set_process(false)

	func set_open(value: bool) -> void:
		_open = value
		mouse_filter = Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP
		set_process(true)

	func _process(delta: float) -> void:
		_opening = move_toward(_opening, 1.0 if _open else 0.0, delta * 4.0)
		queue_redraw()
		if _opening == (1.0 if _open else 0.0):
			set_process(false)

	func _draw() -> void:
		var hinge := clampf(_opening, 0.0, 1.0)
		var width := (size.x - 8.0) * cos(hinge * PI * 0.46)
		var frame := Rect2(4.0, 4.0, width, maxf(1.0, size.y - 8.0))
		var glass := UI.plate(Color(0.47, 0.65, 0.72, 0.13 - hinge * 0.07), Color("#a8b4ae"), 3, 0, 0)
		glass.set_border_width_all(2)
		draw_style_box(glass, frame)
		draw_line(frame.position + Vector2(6, 8), frame.position + Vector2(width * 0.37, 8), Color(0.80, 0.94, 0.97, 0.55), 2.0, true)
		var grip := Vector2(frame.end.x - 8.0, frame.get_center().y)
		draw_line(grip + Vector2(0, -15), grip + Vector2(0, 15), Color("#171e23"), 7.0, true)
		draw_line(grip + Vector2(-2, -14), grip + Vector2(-2, 14), Color("#dbc8a8"), 3.0, true)
