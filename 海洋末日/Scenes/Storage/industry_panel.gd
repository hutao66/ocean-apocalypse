extends VBoxContainer

signal action_requested(action_id: String)

const Industry = preload("res://Simulation/Industry/industry_simulation.gd")
const Catalog = preload("res://Data/Industry/industry_catalog.gd")
const UI = preload("res://Scenes/Interface/ship_ui.gd")
const DIM := UI.MINT
const BRASS := UI.BRASS
const GROUPS := {
	"chemistry": "化学反应", "phase": "物态加工", "materials": "材料工艺",
	"energy": "能源转换", "research": "成分分析",
}
const ENERGY_NAMES := {"human": "轴功", "steam": "蒸汽功", "electric": "电", "heat": "热"}

var _catalog: Dictionary = {}
var _industry
var _group := "chemistry"
var _selected := ""
var _category_buttons: Dictionary = {}
var _orders: VBoxContainer
var _utilities: Label
var _status: Label
var _name: Label
var _description: Label
var _purity: Label
var _materials: Label
var _products: Label
var _power: Label
var _execute_button: Button
var _auto: Button
var _band: HBoxContainer
var _low: SpinBox
var _high: SpinBox
var _dispatch: HBoxContainer
var _enabled: CheckButton
var _priority: SpinBox
var _reserve: SpinBox
var _dispatch_note: Label
var _pause_rule: Button


func _ready() -> void:
	_catalog = Industry.recipe_catalog()
	add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	add_child(header)
	for group: String in GROUPS:
		var button := _button(GROUPS[group])
		_category_buttons[group] = button
		header.add_child(button)
		button.pressed.connect(func(): _select_group(group))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_auto = _button("自动化")
	_auto.pressed.connect(func(): action_requested.emit("toggle_automatic"))
	header.add_child(_auto)
	_utilities = _label("", 13, BRASS)
	add_child(_utilities)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	var book := ScrollContainer.new()
	book.custom_minimum_size = Vector2(263, 285)
	book.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	book.follow_focus = true
	body.add_child(book)
	_orders = VBoxContainer.new()
	_orders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_orders.add_theme_constant_override("separation", 5)
	book.add_child(_orders)
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel", UI.plate(UI.PAPER, BRASS, 15, 15, 10))
	body.add_child(sheet)
	_create_order_sheet(sheet)
	_select_group(_group)


func display(industry) -> void:
	var changed_source: bool = _industry != industry
	_industry = industry
	var energy: Dictionary = industry.energy
	_utilities.text = "轴功 %s    蒸汽功 %s    电 %s    热 %s    工位 %.1f °C" % [
		energy.get("human", 0), energy.get("steam", 0), energy.get("electric", 0), energy.get("heat", 0),
		industry.calorimeter_c,
	]
	_auto.text = "阈值联动开启" if industry.automatic else "阈值联动关闭"
	_status.text = industry.status
	if changed_source:
		_refresh_band()
	_render_order()
	_render_dispatch_status()


func _create_order_sheet(sheet: PanelContainer) -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	sheet.add_child(page)
	_name = UI.label("", 24, UI.INK, true)
	page.add_child(_name)
	_description = UI.label("", 14, UI.INK)
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_description)
	_purity = UI.label("", 13, Color("#435953"))
	page.add_child(_purity)
	var strip := HSeparator.new()
	page.add_child(strip)
	_materials = UI.label("", 14, UI.INK)
	_materials.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_materials)
	_products = UI.label("", 14, UI.INK)
	_products.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_products)
	_power = UI.label("", 14, Color("#5a4a35"))
	_power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_power)
	_add_band_controls(page)
	_add_dispatch_controls(page)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(room)
	_status = UI.label("", 13, Color("#315751"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_status)
	_execute_button = UI.button("执行工单", true, true)
	_execute_button.pressed.connect(func(): action_requested.emit(_selected))
	page.add_child(_execute_button)


func _add_band_controls(page: VBoxContainer) -> void:
	_band = HBoxContainer.new()
	_band.add_theme_constant_override("separation", 8)
	page.add_child(_band)
	_band.add_child(UI.label("降至", 12, UI.INK))
	_low = _limit_control()
	_band.add_child(_low)
	_band.add_child(UI.label("启动，达到", 12, UI.INK))
	_high = _limit_control()
	_band.add_child(_high)
	_band.add_child(UI.label("停止", 12, UI.INK))
	var apply := _button("写入阈值")
	apply.pressed.connect(func():
		action_requested.emit("automation_band:%s:%d:%d" % [_selected, int(_low.value), int(_high.value)])
		_refresh_band()
	)
	_band.add_child(apply)


func _add_dispatch_controls(page: VBoxContainer) -> void:
	_dispatch = HBoxContainer.new()
	_dispatch.add_theme_constant_override("separation", 6)
	page.add_child(_dispatch)
	_enabled = CheckButton.new()
	_enabled.text = "参与调度"
	_enabled.add_theme_color_override("font_color", UI.INK)
	_enabled.add_theme_color_override("font_hover_color", UI.INK)
	_enabled.add_theme_color_override("font_pressed_color", UI.INK)
	_enabled.add_theme_color_override("font_hover_pressed_color", UI.INK)
	_dispatch.add_child(_enabled)
	_dispatch.add_child(UI.label("优先", 12, UI.INK))
	_priority = _limit_control()
	_priority.min_value = 1
	_priority.max_value = 5
	_dispatch.add_child(_priority)
	_dispatch.add_child(UI.label("预留电", 12, UI.INK))
	_reserve = _limit_control()
	_reserve.max_value = Industry.ENERGY_CAPACITY["electric"]
	_dispatch.add_child(_reserve)
	var apply := _button("写入")
	apply.pressed.connect(func():
		var is_enabled := 1 if _enabled.button_pressed else 0
		action_requested.emit("auto_dispatch:%s:%d:%d:%d" % [_selected, is_enabled, int(_priority.value), int(_reserve.value)])
		_refresh_band()
	)
	_dispatch.add_child(apply)
	_pause_rule = _button("清除")
	_pause_rule.pressed.connect(func():
		action_requested.emit("auto_clear:" + _selected)
		_refresh_band()
	)
	_dispatch.add_child(_pause_rule)
	_dispatch_note = UI.label("", 13, Color("#315751"))
	_dispatch_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_dispatch_note)


func _select_group(group: String) -> void:
	_group = group
	for key: String in _category_buttons:
		var button: Button = _category_buttons[key]
		UI.skin_button(button, false, key == group)
	for control in _orders.get_children():
		_orders.remove_child(control)
		control.queue_free()
	_selected = ""
	for id: String in _catalog:
		var order: Dictionary = _catalog[id]
		if order["group"] != group or id == "catalog_sample":
			continue
		var button := _button(order["name"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func(): _select_order(id))
		_orders.add_child(button)
		if _selected.is_empty():
			_selected = id
	_refresh_band()
	_render_order()
	_render_dispatch_status()


func _select_order(order_id: String) -> void:
	_selected = order_id
	_refresh_band()
	_render_order()
	_render_dispatch_status()


func _refresh_band() -> void:
	_band.visible = Industry.AUTOMATION_TARGETS.has(_selected)
	_dispatch.visible = _band.visible
	_dispatch_note.visible = _band.visible
	if not _band.visible or _industry == null:
		return
	var target: Array = Industry.AUTOMATION_TARGETS[_selected]
	var capacity: int = Industry.ENERGY_CAPACITY[target[1]] if target[0] == "energy" else _industry.inventory_capacity(target[1])
	_low.max_value = capacity - 1
	_high.max_value = capacity
	var rule: Dictionary = _industry.automation_state(_selected)
	_low.value = float(rule.get("low", 2))
	_high.value = float(rule.get("high", mini(capacity, 8)))
	_enabled.set_pressed_no_signal(rule.get("enabled", true))
	_priority.value = float(rule.get("priority", 3))
	_reserve.value = float(rule.get("electric_reserve", 0))
	_render_dispatch_status()


func _render_dispatch_status() -> void:
	if _industry == null or not _dispatch_note.visible:
		return
	var details: Dictionary = _industry.automation_state(_selected)
	_pause_rule.disabled = details.get("state", "") == "unconfigured"
	if _pause_rule.disabled:
		_dispatch_note.text = "现有 %s · 尚无自动调度规则。" % details.get("amount", 0)
		return
	var state: String = {
		"off": "已暂停", "waiting": "等待库存下降", "blocked": "工单受阻",
		"running": "补货中", "ready": "等待下一轮",
	}.get(details["state"], "待命")
	var reason: String = details.get("reason", "")
	var value := "现有 %s · 阈值 %d–%d · 完成 %d 批" % [
		details["amount"], details["low"], details["high"], details["batches"],
	]
	_dispatch_note.text = "%s   %s" % [state, value]
	if not reason.is_empty():
		_dispatch_note.text += "\n" + reason


func _limit_control() -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.step = 1
	spin.rounded = true
	spin.custom_minimum_size.x = 66
	return spin


func _render_order() -> void:
	var order: Dictionary = _catalog.get(_selected, {})
	_execute_button.disabled = order.is_empty()
	if order.is_empty():
		_name.text = GROUPS.get(_group, "")
		_description.text = "从元素周期表选择样品后开始分析。"
		_purity.text = ""
		_materials.text = ""
		_products.text = ""
		_power.text = ""
		return
	_name.text = order["name"]
	_description.text = order.get("description", "")
	_purity.text = _constraints(order)
	_materials.text = "投料   " + _format_items(order.get("input", {}), true)
	_products.text = "产出   " + _format_items(order.get("output", {}), false)
	var energy_in: Dictionary = order.get("energy_in", {})
	var energy_out: Dictionary = order.get("energy_out", {})
	_power.text = "能量   %s → %s" % [_format_energy(energy_in), _format_energy(energy_out)]


func _constraints(order: Dictionary) -> String:
	var aspects := PackedStringArray()
	if order.has("min_temperature"):
		aspects.append("工位温度 ≥ %s °C" % order["min_temperature"])
	if order.has("min_analysis"):
		aspects.append("需要 %s 条光谱档案" % order["min_analysis"])
	var atoms := {}
	if not order.get("external", false):
		for id: String in order.get("input", {}):
			var formula := Catalog.formula(id)
			for atom: String in formula:
				atoms[atom] = int(atoms.get(atom, 0)) + int(formula[atom]) * int(order["input"][id])
	var symbols := PackedStringArray()
	for atom: String in atoms:
		symbols.append("%s %d" % [atom, atoms[atom]])
	if not symbols.is_empty():
		aspects.append("成分账 " + " · ".join(symbols))
	return "   /   ".join(aspects)


func _format_items(items: Dictionary, show_stock: bool) -> String:
	var values := PackedStringArray()
	for id: String in items:
		var item_name := Industry.item_name(id)
		var line := "%s ×%s" % [item_name, items[id]]
		if show_stock and _industry != null:
			line += "（存 %s）" % _industry.inventory.get(id, 0)
		values.append(line)
	return "  /  ".join(values) if not values.is_empty() else "—"


func _format_energy(items: Dictionary) -> String:
	var values := PackedStringArray()
	for id: String in items:
		values.append("%s %s" % [ENERGY_NAMES.get(id, id), items[id]])
	return "  /  ".join(values) if not values.is_empty() else "—"


func _button(value: String) -> Button:
	return UI.button(value)


func _label(value: String, font_size: int, color: Color) -> Label:
	return UI.label(value, font_size, color)
