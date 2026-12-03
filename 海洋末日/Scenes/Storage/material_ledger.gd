extends VBoxContainer
## One searchable register for building supplies and industrial material bins.

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Equipment := preload("res://Data/Construction/equipment_catalog.gd")
const Materials := preload("res://Data/Construction/material_catalog.gd")
const Industry := preload("res://Data/Industry/industry_catalog.gd")
const PALETTE := {
	"wood": Color("#ab8058"), "metal": Color("#727e80"), "fiber": Color("#b9a681"),
	"electric": Color("#b7844b"), "polymer": Color("#6f8b80"), "mineral": Color("#84766c"),
}
const GROUP_ICONS := {"structure": "build", "seal": "valve", "machine": "gear", "supply": "crate"}

var _rows: Dictionary = {}
var _search: LineEdit
var _group: OptionButton
var _in_stock: CheckButton
var _result: Label
var _scroll: ScrollContainer
var _empty: Label
var _groups: Array[String] = ["all"]
var _dirty_filter := false
var _filters: BoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_filters = BoxContainer.new()
	_filters.add_theme_constant_override("separation", 7)
	add_child(_filters)
	_search = LineEdit.new()
	_search.placeholder_text = "按名称、用途或编号查找"
	_search.tooltip_text = "支持中文名称、材料分类和英文物料编号"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 40
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.add_theme_stylebox_override("normal", UI.plate(UI.CREAM, UI.BRASS, 18, 14, 5))
	_search.add_theme_stylebox_override("focus", UI.plate(Color.TRANSPARENT, UI.SEA, 18, 14, 5))
	_search.add_theme_color_override("font_color", UI.INK)
	_search.add_theme_color_override("font_placeholder_color", Color("#526663"))
	_search.add_theme_color_override("caret_color", UI.INK)
	_search.text_changed.connect(func(_value: String): _filter())
	_filters.add_child(_search)
	_group = OptionButton.new()
	UI.skin_button(_group, false, false, "stores")
	_group.custom_minimum_size = Vector2(0, 44)
	_group.fit_to_longest_item = false
	_group.add_icon_item(UI.icon("storage"), "所有物料")
	for group: String in Materials.GROUP_NAMES:
		_groups.append(group)
		_group.add_icon_item(UI.icon(GROUP_ICONS[group]), Materials.GROUP_NAMES[group])
	_groups.append("industry")
	_group.add_icon_item(UI.icon("inspect"), "工艺库存")
	_group.item_selected.connect(func(_index: int): _filter())
	_filters.add_child(_group)
	_in_stock = CheckButton.new()
	_in_stock.text = "仅有库存"
	_in_stock.toggled.connect(func(_pressed: bool): _filter())
	_in_stock.custom_minimum_size.y = 44
	_filters.add_child(_in_stock)
	var ruler := HBoxContainer.new()
	add_child(ruler)
	var title := UI.label("物料架签", 13, UI.ink("stores"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ruler.add_child(title)
	_result = UI.label("", 13, UI.accent("stores"))
	ruler.add_child(_result)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = true
	add_child(_scroll)
	var rail := VBoxContainer.new()
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.add_theme_constant_override("separation", 0)
	_scroll.add_child(rail)
	_list_materials(rail)
	_empty = UI.label("没有匹配的物料。", 17, UI.CREAM)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.custom_minimum_size.y = 95
	rail.add_child(_empty)
	_filter()
	resized.connect(_reflow)
	_reflow()


func _reflow() -> void:
	_filters.vertical = size.x < 490.0
	var detailed := size.x >= 610.0
	for row: Dictionary in _rows.values():
		row["source"].visible = detailed
		row["group_tag"].visible = detailed


func display(simulation) -> void:
	var materials: Dictionary = simulation.construction.materials
	var industrial: Dictionary = simulation.industry.inventory
	for key: String in _rows:
		var row: Dictionary = _rows[key]
		var id: String = row["id"]
		var amount: int = int(industrial.get(id, 0)) if row["group"] == "industry" else int(materials.get(id, 0))
		if row["amount"] == amount:
			continue
		row["amount"] = amount
		row["count"].text = "%d 份" % amount
		row["count"].add_theme_color_override("font_color", UI.INK if amount > 0 else Color("#465452"))
		_dirty_filter = _dirty_filter or _in_stock.button_pressed
	if _dirty_filter:
		_filter(false)


func _list_materials(rail: VBoxContainer) -> void:
	var obtainable: Dictionary = {}
	for manifest: Dictionary in Materials.SALVAGE_MANIFESTS:
		for id: String in manifest:
			obtainable[id] = "漂流物箱"
	var producers: Dictionary = {}
	for equipment: Dictionary in Equipment.equipment().values():
		var operation: Dictionary = equipment["operation"]
		if operation["kind"] == "batch":
			for id: String in operation["output"]:
				if not producers.has(id):
					producers[id] = equipment["name"]
	for item: Dictionary in Equipment.materials().values():
		var id: String = item["id"]
		var group: String = item["group"]
		var source := PackedStringArray()
		if Materials.STARTING.has(id):
			source.append("开局物料")
		if obtainable.has(id):
			source.append(obtainable[id])
		if producers.has(id):
			source.append(producers[id])
		_add_row(rail, id, item["name"], group, " / ".join(source), PALETTE.get(item["tags"][1], UI.BRASS))
	var recipe_sources: Dictionary = {}
	for recipe: Dictionary in Industry.RECIPES.values():
		for id: String in recipe["output"]:
			if not recipe_sources.has(id):
				recipe_sources[id] = recipe["name"]
	for id: String in Industry.MATERIALS:
		if "liquid" in Industry.item_tags(id) or id == "steam":
			continue
		var definition: Dictionary = Industry.MATERIALS[id]
		_add_row(rail, id, definition["name"], "industry", recipe_sources.get(id, "工艺领取"), UI.SEA)


func _add_row(rail: VBoxContainer, id: String, title: String, group: String, source: String, hue: Color) -> void:
	var strip := PanelContainer.new()
	var even := _rows.size() % 2 == 0
	strip.add_theme_stylebox_override("panel", UI.plate(UI.PAPER if even else Color("#d8cbac"), Color.TRANSPARENT, 0, 12, 4))
	rail.add_child(strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	strip.add_child(row)
	var swatch := PanelContainer.new()
	swatch.custom_minimum_size = Vector2(14, 14)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.add_theme_stylebox_override("panel", UI.plate(hue, Color("#9f8c67"), 7, 0, 0))
	row.add_child(swatch)
	var item := UI.label(title, 16, UI.INK)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.tooltip_text = id
	item.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(item)
	var group_name: String = Materials.GROUP_NAMES.get(group, "工艺库存")
	var tag := UI.label(group_name, 13, Color("#435953"))
	tag.custom_minimum_size.x = 105
	row.add_child(tag)
	var origin := UI.label(source if not source.is_empty() else "按配方获取", 13, Color("#435953"))
	origin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	origin.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(origin)
	var count := UI.label("0 份", 15, Color("#465452"))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.custom_minimum_size.x = 66
	row.add_child(count)
	_rows[group + ":" + id] = {
		"id": id, "group": group, "node": strip, "count": count, "amount": 0,
		"source": origin, "group_tag": tag,
		"search": ("%s %s %s %s" % [title, id, group_name, source]).to_lower(),
	}


func _filter(reset_scroll := true) -> void:
	_dirty_filter = false
	var query := _search.text.strip_edges().to_lower()
	var group := _groups[_group.selected]
	var visible_count := 0
	for row: Dictionary in _rows.values():
		var matches: bool = (group == "all" or row["group"] == group) and (query.is_empty() or query in row["search"])
		matches = matches and (not _in_stock.button_pressed or int(row["amount"]) > 0)
		row["node"].visible = matches
		visible_count += int(matches)
	_result.text = "%d 项登记" % visible_count
	_empty.visible = visible_count == 0
	if reset_scroll:
		_scroll.scroll_vertical = 0
