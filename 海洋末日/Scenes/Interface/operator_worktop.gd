extends PanelContainer

signal operation_requested(action_id: String)
signal delegation_requested(action_id: String)
signal close_requested

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Illustration := preload("res://Scenes/Interface/worktop_illustration.gd")
const Construction := preload("res://Data/Construction/equipment_catalog.gd")
const CONSTRUCTION_PALETTES := {
	"health": "medical", "agriculture": "growth", "aquaculture": "water",
	"chemistry": "chemistry", "logistics": "stores",
}
const SETTINGS := {"none": 0, "low": 1, "medium": 2, "high": 3}
const KITCHEN_DIAL := ["关火", "小火", "中火", "大火"]
const CHEMISTRY_DIAL := ["关闭", "低档", "中档", "高档"]
const ENCLOSURE := Color("#111d28")
const RECESS := Color("#182432")
const COPPER := Color("#ce9970")
const LINEN := Color("#eadbc2")
const SIGNAL_RED := Color("#dc7c60")
const SIGNAL_BLUE := Color("#82cadf")
const MATERIAL_ICONS := {"liquid": "water", "gas": "air", "food": "bowl", "solid": "crate"}
const COOKWARE := {
	"cook_anchovy_toast": "oven",
	"cook_mackerel_greens": "skillet",
	"cook_deckhand_hash": "skillet",
	"cook_fish_plate": "skillet",
}
const COOKING_ACTIONS := {
	"oven": ["推入烤盘", "出炉装盘"],
	"skillet": ["翻动食材", "离火装盘"],
	"pot": ["搅拌备锅", "起锅装盘"],
}
const APPARATUS_ACTIONS := {
	"chemical_extractor": ["锁紧提取槽", "开始提取"],
	"organic_mill": ["合上进料罩", "开动压榨机"],
	"fermentation_vat": ["合盖并接回流管", "开始处理"],
	"biopolymer_press": ["扣紧模框", "降下压头"],
	"isotope_analyzer": ["推入样品架", "启动读数"],
	"air_separator": ["打开进气阀", "送入分离柱"],
	"gas_compressor": ["扣合总管快接", "执行气路工单"],
	"scrubber": ["打开循环阀", "启动回风工艺"],
	"medical_workbench": ["压住布料", "开始加工"],
	"filter": ["接好进液管", "打开出液阀"],
	"screen": ["送入筛盘", "打开出料挡板"],
	"furnace": ["送入炉膛托盘", "开始热处理"],
	"mill": ["合上加料罩", "开动粉磨"],
	"mold": ["扣合上模", "压制成形"],
	"analyzer": ["推入样品架", "启动光谱读数"],
}
const CHEMISTRY_FAMILIES := {
	"membrane_lab": "filter", "cascade_separator": "filter", "potable_polisher": "filter",
	"sample_pump": "filter", "shell_filtration_pack": "filter", "wash_cartridge_refill": "filter",
	"wash_reclaimer": "screen", "sorting_drum": "screen", "salvage_wash": "screen",
	"manual_sorter": "screen", "ore_assay_cradle": "screen",
	"glass_kiln": "furnace", "alloy_bench": "furnace", "gypsum_dryer": "furnace",
	"glass_crusher": "mill", "rock_mill": "mill", "obsidian_cutter": "mill", "ceramic_granulator": "mill",
	"gypsum_casting_table": "mold", "sealed_lab_glass": "mold", "sample_vial_mold": "mold",
	"fertilizer_crate_bench": "mold", "abrasive_media_press": "mold",
	"spectrum_sorter": "analyzer", "spectrum_assay": "analyzer", "element_reader": "analyzer",
	"optics_polisher": "analyzer", "oxidation_cell": "analyzer",
	"ore_washing_pit": "screen", "mill_tailings": "filter", "carbon_recovery_cells": "filter",
	"oil_clarifier": "filter", "fiber_binder_kettle": "fermentation_vat", "iron_reduction_furnace": "furnace",
	"sealed_nuclear": "gas_compressor", "reactor_coolant_loop": "filter", "reactor_heat_takeoff": "filter",
	"sealed_module_rack": "mold",
}

class StockTicket extends Button:
	var item_id := ""
	var order_id := ""
	var family := "chemistry"
	var amount := 0
	var seated := 0
	var icon_kind := "crate"

	func _draw() -> void:
		var y := size.y * 0.5
		draw_circle(Vector2(11, y), 2.8, Color("#9b6b51") if seated < amount else Color("#437188"), true, -1.0, true)
		var dot_x := size.x - 11.0
		for i in range(mini(amount, 4)):
			draw_line(Vector2(dot_x - i * 4.0, y - 4), Vector2(dot_x - i * 4.0, y + 4), Color("#8e6a57") if i >= seated else Color("#345d70"), 1.2, true)

	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled:
			return null
		var ticket := UI.label(text, 15, UI.surface(family, 2))
		var backing := PanelContainer.new()
		backing.add_theme_stylebox_override("panel", UI.plate(LINEN, COPPER, 3, 13, 7))
		var row := HBoxContainer.new()
		var emblem := TextureRect.new()
		emblem.texture = UI.icon(icon_kind)
		emblem.modulate = UI.surface(family, 2)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(emblem)
		row.add_child(ticket)
		backing.add_child(row)
		set_drag_preview(backing)
		return {"material": item_id, "order": order_id, "worktop": get_parent().get_instance_id()}


var _mode := "chemistry"
var _device := ""
var _title := ""
var _orders: Array = []
var _selected := 0
var _loaded := {}
var _setting := 0
var _ready_to_run := false
var _running := false
var _feedback := ""
var _success := false
var _manual := false
var _delegation_available := false
var _delegation_reason := ""
var _layout: VBoxContainer
var _header: HBoxContainer
var _bench: BoxContainer
var _clamp: BoxContainer
var _preparation: HBoxContainer
var _menu: OptionButton
var _heading: Label
var _stock: VBoxContainer
var _illustration
var _phase: Label
var _note: Label
var _dial: Button
var _prepare: Button
var _commit: Button
var _run: Button
var _delegate: Button
var _manual_toggle: Button
var _delegate_note: Label
var _unload: Button
var _output: Label
var _footer_actions: HBoxContainer
var _source_panel: PanelContainer
var _source_title: Label
var _close: Button
var _control_panel: PanelContainer
var _phase_plate: PanelContainer
var _control_strip: VBoxContainer


func _ready() -> void:
	theme = UI.main_theme()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pages := ScrollContainer.new()
	pages.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(pages)
	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", 10)
	_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_child(_layout)

	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 12)
	_layout.add_child(_header)
	_heading = UI.label("", 30, LINEN, true)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header.add_child(_heading)
	_menu = OptionButton.new()
	_menu.custom_minimum_size.x = 200
	_menu.custom_minimum_size.y = 40
	_menu.fit_to_longest_item = false
	_menu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_menu.item_selected.connect(_pick)
	_header.add_child(_menu)
	_close = UI.button("离开")
	_close.custom_minimum_size.y = 40
	_close.pressed.connect(close_requested.emit)
	_header.add_child(_close)

	_bench = BoxContainer.new()
	_bench.add_theme_constant_override("separation", 9)
	_bench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(_bench)
	_illustration = Illustration.new()
	_illustration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_illustration.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_illustration.material_dropped.connect(_on_material_dropped)
	_illustration.dial_pressed.connect(_turn_dial)
	_illustration.apparatus_pressed.connect(_prepare_batch)
	_illustration.lever_pulled.connect(_commit_batch)
	_illustration.material_drop_allowed = _accepts_material_payload
	_bench.add_child(_illustration)
	_source_panel = PanelContainer.new()
	_source_panel.custom_minimum_size.x = 218
	_bench.add_child(_source_panel)
	var source_layout := VBoxContainer.new()
	source_layout.add_theme_constant_override("separation", 6)
	_source_panel.add_child(source_layout)
	_source_title = UI.label("备料托盘", 15, UI.accent(_family()), true)
	source_layout.add_child(_source_title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 117
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	source_layout.add_child(scroll)
	_stock = VBoxContainer.new()
	_stock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stock.add_theme_constant_override("separation", 5)
	scroll.add_child(_stock)
	_unload = UI.button("退回托盘")
	_unload.pressed.connect(_unload_all)
	source_layout.add_child(_unload)
	_control_panel = PanelContainer.new()
	_layout.add_child(_control_panel)
	_clamp = BoxContainer.new()
	_clamp.add_theme_constant_override("separation", 10)
	_control_panel.add_child(_clamp)
	var readings := VBoxContainer.new()
	readings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	readings.add_theme_constant_override("separation", 4)
	_clamp.add_child(readings)
	_phase_plate = PanelContainer.new()
	readings.add_child(_phase_plate)
	_phase = UI.label("", 14, UI.MINT)
	_phase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phase_plate.add_child(_phase)
	_note = UI.label("", 13, UI.BRASS)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	readings.add_child(_note)
	_output = UI.label("", 13, UI.CREAM)
	_output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_output.custom_minimum_size.x = 135
	_output.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	readings.add_child(_output)
	_control_strip = VBoxContainer.new()
	_control_strip.add_theme_constant_override("separation", 6)
	_control_strip.custom_minimum_size.x = 218
	_clamp.add_child(_control_strip)
	_run = UI.button("", false, true)
	_run.custom_minimum_size.y = 42
	_run.pressed.connect(_run_order.bind(false))
	_control_strip.add_child(_run)
	_delegate = UI.button("委派船员")
	_delegate.custom_minimum_size.y = 40
	_delegate.pressed.connect(_run_order.bind(true))
	_control_strip.add_child(_delegate)
	_delegate_note = UI.label("", 13, UI.ink(_family()))
	_delegate_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_control_strip.add_child(_delegate_note)
	_manual_toggle = UI.button("手动烹调")
	_manual_toggle.custom_minimum_size.y = 40
	_manual_toggle.pressed.connect(_toggle_manual)
	_control_strip.add_child(_manual_toggle)
	_preparation = HBoxContainer.new()
	_preparation.add_theme_constant_override("separation", 5)
	_control_strip.add_child(_preparation)
	_dial = UI.button("")
	_dial.pressed.connect(_turn_dial)
	_preparation.add_child(_dial)
	_prepare = UI.button("")
	_prepare.pressed.connect(_prepare_batch)
	_prepare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preparation.add_child(_prepare)
	_commit = UI.button("", false, true)
	_commit.pressed.connect(_commit_batch)
	_commit.custom_minimum_size.y = 36
	_control_strip.add_child(_commit)
	_footer_actions = HBoxContainer.new()
	_footer_actions.add_theme_constant_override("separation", 8)
	readings.add_child(_footer_actions)
	_apply_palette()
	_rebuild_menu()
	_redraw()
	resized.connect(_reflow)
	_reflow()


func _reflow() -> void:
	var compact := size.x < 620.0
	_bench.vertical = compact
	_clamp.vertical = compact
	_source_panel.custom_minimum_size.x = 0 if compact else 218
	_illustration.custom_minimum_size = Vector2(256, 174) if compact else Vector2(362, 216)
	_heading.add_theme_font_size_override("font_size", 23 if compact else 30)
	if compact and _menu.get_parent() != _layout:
		_menu.reparent(_layout)
		_layout.move_child(_menu, 1)
		_layout.move_child(_control_panel, 2)
	elif not compact and _menu.get_parent() != _header:
		_menu.reparent(_header)
		_header.move_child(_menu, 1)
		_layout.move_child(_control_panel, 2)


func configure(mode: String, title: String, orders: Array, device := "") -> void:
	_mode = mode
	_device = device
	_title = title
	_orders = orders.duplicate(true)
	_selected = 0
	_running = false
	_delegation_available = false
	_delegation_reason = ""
	_reset_batch()
	if is_node_ready():
		for action in _footer_actions.get_children():
			action.queue_free()
			_footer_actions.remove_child(action)
		_apply_palette()
		_rebuild_menu()
		_redraw()


func set_delegation_available(available: bool, reason := "") -> void:
	if _delegation_available == available and _delegation_reason == reason:
		return
	_delegation_available = available
	_delegation_reason = reason
	if is_node_ready():
		_redraw()


func add_footer_action(action: Control) -> void:
	if action is BaseButton:
		_skin_machine_button(action, ENCLOSURE.lightened(0.11), LINEN)
	_footer_actions.add_child(action)


func _family() -> String:
	if _mode == "batch":
		var category: String = Construction.get_equipment(_device).get("category", "")
		return CONSTRUCTION_PALETTES.get(category, "bridge")
	return _mode


func _apply_palette() -> void:
	var family := _family()
	var foreground := UI.ink(family)
	var paint := ENCLOSURE.lerp(UI.surface(family), 0.27)
	add_theme_stylebox_override("panel", UI.plate(paint, COPPER.darkened(0.32), 9, 15, 13))
	_source_panel.add_theme_stylebox_override("panel", UI.plate(RECESS, COPPER.darkened(0.47), 4, 11, 9))
	_control_panel.add_theme_stylebox_override("panel", UI.plate(paint.lightened(0.06), COPPER.darkened(0.37), 4, 9, 7))
	_phase_plate.add_theme_stylebox_override("panel", UI.plate(ENCLOSURE.darkened(0.16), COPPER.darkened(0.54), 3, 8, 4))
	_heading.add_theme_color_override("font_color", LINEN)
	_source_title.add_theme_color_override("font_color", COPPER)
	_note.add_theme_color_override("font_color", COPPER.lightened(0.14))
	_output.add_theme_color_override("font_color", foreground)
	UI.skin_button(_menu, true, false, family)
	_skin_machine_button(_menu, LINEN, ENCLOSURE)
	for control: Button in [_close, _unload, _dial, _prepare, _delegate, _manual_toggle]:
		_skin_machine_button(control, ENCLOSURE.lightened(0.13), LINEN)
	_skin_machine_button(_commit, SIGNAL_RED if family == "kitchen" else SIGNAL_BLUE, ENCLOSURE)
	_skin_machine_button(_run, SIGNAL_RED if family == "kitchen" else SIGNAL_BLUE, ENCLOSURE)
	UI.label_button(_close, "close")
	UI.label_button(_unload, "back")
	UI.label_button(_delegate, "hand")
	UI.label_button(_manual_toggle, "tools")


func _skin_machine_button(button: BaseButton, fill: Color, ink: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	var disabled := fill.lerp(RECESS, 0.31)
	button.add_theme_color_override("font_disabled_color", disabled.lerp(ink, 0.62))
	button.add_theme_stylebox_override("normal", UI.plate(fill, COPPER.darkened(0.28), 4, 10, 5))
	button.add_theme_stylebox_override("hover", UI.plate(fill.lightened(0.09), LINEN, 4, 10, 5))
	button.add_theme_stylebox_override("pressed", UI.plate(fill.darkened(0.17), COPPER, 4, 10, 5))
	button.add_theme_stylebox_override("disabled", UI.plate(disabled, COPPER.darkened(0.52), 4, 10, 5))
	var outline := UI.plate(Color.TRANSPARENT, SIGNAL_BLUE, 4, 10, 5)
	outline.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", outline)


func refresh_orders(orders: Array) -> void:
	if orders == _orders:
		return
	var old_id: String = _order().get("id", "")
	var choices_changed := _order_ids(orders) != _order_ids(_orders)
	_orders = orders.duplicate(true)
	if choices_changed:
		_selected = maxi(0, _order_ids(_orders).find(old_id))
		if is_node_ready():
			_rebuild_menu()
	if str(_order().get("id", "")) != old_id:
		_running = false
		_reset_batch()
	if _running:
		return
	for input: Dictionary in _inputs():
		var item_id: String = input["id"]
		if _loaded.has(item_id):
			var cap := maxi(0, mini(int(input.get("available", 0)), int(input.get("amount", 0))))
			if cap == 0:
				_loaded.erase(item_id)
			else:
				_loaded[item_id] = mini(int(_loaded[item_id]), cap)
	if not _all_loaded():
		_ready_to_run = false
	if is_node_ready():
		_redraw()


func finish(success: bool, message: String) -> void:
	_running = false
	_success = success
	_feedback = message
	if success:
		_reset_batch()
		_success = true
		_feedback = message
	if is_node_ready():
		_redraw()


func _order_ids(orders: Array) -> Array[String]:
	var ids: Array[String] = []
	for order: Dictionary in orders:
		ids.append(str(order.get("id", "")))
	return ids


func _order() -> Dictionary:
	return _orders[_selected] if _selected < _orders.size() else {}


func _inputs() -> Array:
	return _order().get("input", [])


func _rebuild_menu() -> void:
	_heading.text = _title
	_menu.clear()
	var operation_icon: String = {"kitchen":"bowl", "medical":"medical"}.get(_mode, "tools")
	for order: Dictionary in _orders:
		_menu.add_icon_item(UI.icon(operation_icon), str(order.get("name", "")))
	if not _orders.is_empty():
		_menu.select(_selected)
	_menu.disabled = _orders.is_empty()


func _pick(index: int) -> void:
	if _running or index < 0 or index >= _orders.size():
		return
	_selected = index
	_menu.select(index)
	_reset_batch()
	_redraw()


func select_order(order_id: String) -> void:
	var index := _order_ids(_orders).find(order_id)
	if index >= 0:
		_pick(index)


func _reset_batch() -> void:
	_manual = false
	_loaded.clear()
	_setting = 0
	_ready_to_run = false
	_success = false
	_feedback = ""


func _unload_all() -> void:
	_loaded.clear()
	_ready_to_run = false
	_success = false
	_feedback = ""
	_redraw()


func _on_material_dropped(payload: Dictionary) -> void:
	if _accepts_material_payload(payload):
		_load_material(str(payload.get("material", "")))


func _accepts_material_payload(payload: Dictionary) -> bool:
	if _running or int(payload.get("worktop", 0)) != _stock.get_instance_id() or str(payload.get("order", "")) != str(_order().get("id", "")):
		return false
	var material_id: String = payload.get("material", "")
	for item: Dictionary in _inputs():
		if item["id"] == material_id:
			return int(_loaded.get(material_id, 0)) < mini(int(item.get("available", 0)), int(item.get("amount", 0)))
	return false


func _load_material(item_id: String) -> void:
	if _running:
		return
	for item: Dictionary in _inputs():
		if item["id"] != item_id:
			continue
		var current := int(_loaded.get(item_id, 0))
		if current >= mini(int(item.get("available", 0)), int(item.get("amount", 0))):
			return
		_loaded[item_id] = current + 1
		_ready_to_run = false
		_success = false
		_feedback = ""
		_redraw()
		return


func _required_setting() -> int:
	var default := "medium" if _mode == "kitchen" else "none"
	return int(SETTINGS.get(str(_order().get("heat", default)), SETTINGS[default]))


func _turn_dial() -> void:
	if _running or _orders.is_empty() or _required_setting() == 0:
		return
	_setting = posmod(_setting + 1, 4)
	_ready_to_run = false
	_success = false
	_feedback = ""
	_redraw()


func _all_loaded() -> bool:
	for item: Dictionary in _inputs():
		if int(_loaded.get(item["id"], 0)) < int(item.get("amount", 0)):
			return false
	return true


func _can_prepare() -> bool:
	return not _orders.is_empty() and not _running and _all_loaded() and _setting == _required_setting()


func _prepare_batch() -> void:
	if not _can_prepare():
		return
	_ready_to_run = true
	_success = false
	_feedback = ""
	_illustration.animate_charge()
	_redraw()


func _commit_batch() -> void:
	if not _can_prepare() or not _ready_to_run:
		return
	_run_order(false)


func _direct_blocker() -> String:
	var blocked: String = _order().get("blocked", "")
	if not blocked.is_empty():
		return blocked
	for item: Dictionary in _inputs():
		if int(item.get("available", 0)) < int(item.get("amount", 0)):
			return "%s库存不足。" % item.get("name", item["id"])
	return ""


func _can_run() -> bool:
	return not _running and not _orders.is_empty() and _direct_blocker().is_empty()


func _is_dining() -> bool:
	return _mode == "kitchen" and str(_order().get("id", "")).begins_with("eat_")


func _has_manual_step() -> bool:
	return _mode == "kitchen" and not _is_dining() and COOKWARE.get(_order().get("id", ""), "pot") != "oven"


func _toggle_manual() -> void:
	if _manual:
		_reset_batch()
	elif _has_manual_step() and _can_run():
		_reset_batch()
		_manual = true
		_setting = _required_setting()
		for item: Dictionary in _inputs():
			_loaded[item["id"]] = int(item.get("amount", 0))
	_redraw()


func _run_order(delegated: bool) -> void:
	if not _can_run() or (delegated and (not _delegation_available or _is_dining())):
		return
	var order_id: String = _order().get("id", "")
	_running = true
	_success = false
	_feedback = ""
	_illustration.animate_charge()
	_redraw()
	if delegated:
		delegation_requested.emit(order_id)
	else:
		operation_requested.emit(order_id)


func _redraw() -> void:
	var selected := _order()
	var family := _family()
	var kitchen := _mode == "kitchen"
	var dining := _is_dining()
	var utensil: String = COOKWARE.get(selected.get("id", ""), "pot")
	var requirement := _required_setting()
	var dial_names := KITCHEN_DIAL if kitchen else CHEMISTRY_DIAL
	var artwork: String = CHEMISTRY_FAMILIES.get(_device, _device)
	var apparatus: Array = APPARATUS_ACTIONS.get(artwork, ["锁紧反应槽", "确认运行"])
	if kitchen:
		artwork = utensil
		apparatus = ["摆盘", "开始用餐"] if dining else COOKING_ACTIONS[utensil]
	elif _mode == "medical":
		artwork = str(selected.get("id", ""))
		match artwork:
			"medical_reclaim_cloth": apparatus = ["夹住纤维", "开始纺织"]
			"medical_repair_splint": apparatus = ["合上夹具", "登记翻修"]
			"medical_prepare_wrap": apparatus = ["压平保温毯", "登记整理"]
			_: apparatus = ["压住布料", "分裁绷带"]
	var blocker := _direct_blocker()
	var can_run := not _running and not _orders.is_empty() and blocker.is_empty()
	_menu.disabled = _orders.is_empty() or _running
	_run.text = "用餐" if dining else ("开始烹调" if kitchen else "运行一批")
	_run.visible = not _manual
	_run.disabled = not can_run
	_delegate.visible = not _orders.is_empty() and not dining and not _manual and (_delegation_available or not _delegation_reason.is_empty())
	_delegate.disabled = not _delegation_available or not can_run
	_delegate.tooltip_text = _delegation_reason
	_delegate_note.text = _delegation_reason
	_delegate_note.visible = _delegate.visible and not _delegation_available and not _delegation_reason.is_empty()
	_manual_toggle.visible = not _orders.is_empty() and _has_manual_step()
	_manual_toggle.text = "返回快速烹调" if _manual else "手动烹调"
	_manual_toggle.disabled = _running or (not _manual and not can_run)
	_preparation.visible = _manual
	_dial.visible = requirement > 0
	_dial.text = "炉阀 · %s" % dial_names[_setting] if kitchen else "工位阀 · %s" % dial_names[_setting]
	_dial.disabled = _running
	_prepare.text = apparatus[0]
	_prepare.disabled = not _can_prepare() or _ready_to_run
	_commit.text = apparatus[1]
	UI.label_button(_dial, "fire" if kitchen else "valve")
	UI.label_button(_prepare, "hand")
	UI.label_button(_commit, "bowl" if kitchen else ("medical" if _mode == "medical" else "play"))
	UI.label_button(_run, "bowl" if kitchen else ("medical" if _mode == "medical" else "play"))
	_commit.visible = _manual
	_commit.disabled = not _can_prepare() or not _ready_to_run or not can_run
	_source_title.text = "备料托盘" if _manual else "配方用料"
	_unload.visible = _manual
	_unload.disabled = _loaded.is_empty() or _running
	_output.text = str(selected.get("output", ""))
	_note.text = str(selected.get("note", ""))
	_note.visible = not _note.text.is_empty()
	if _running:
		_phase.text = "正在提交本批工单…"
	elif not _feedback.is_empty():
		_phase.text = _feedback
		if not blocker.is_empty() and blocker != _feedback:
			_phase.text += " " + blocker
	elif _orders.is_empty():
		_phase.text = "当前工位没有可用的工序。"
	elif not blocker.is_empty():
		_phase.text = blocker
	elif not _manual:
		_phase.text = "餐点已备好。" if dining else "可开工。"
	elif not _all_loaded():
		_phase.text = "把托盘上的物料拖到工位，或点击物料逐份放入。"
	elif _setting != requirement:
		_phase.text = "转动炉阀至%s。" % dial_names[requirement] if kitchen else "调节工位阀至%s。" % dial_names[requirement]
	elif not _ready_to_run:
		_phase.text = "准备工序 · %s" % apparatus[0]
	else:
		_phase.text = "可以开始 · %s" % apparatus[1]
	var phase_color := UI.ink(family)
	if not _feedback.is_empty():
		phase_color = UI.SUCCESS if _success else UI.FAULT
	elif not blocker.is_empty():
		phase_color = UI.WARNING
	_phase.add_theme_color_override("font_color", phase_color)
	for child in _stock.get_children():
		_stock.remove_child(child)
		child.queue_free()
	if _inputs().is_empty():
		var empty := UI.label("工序无需投料", 13, UI.ink(family))
		_stock.add_child(empty)
	for item: Dictionary in _inputs():
		var id: String = item["id"]
		var current := int(_loaded.get(id, 0))
		if not _manual:
			var amount := int(item.get("amount", 0))
			var available := int(item.get("available", 0))
			var material := UI.label("%s ×%d · 库存 %d" % [item.get("name", id), amount, available],
				14, LINEN if available >= amount else UI.WARNING)
			material.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_stock.add_child(material)
			continue
		var ticket := StockTicket.new()
		ticket.item_id = id
		ticket.order_id = str(selected.get("id", ""))
		ticket.family = family
		ticket.amount = int(item.get("amount", 0))
		ticket.seated = current
		ticket.icon_kind = "medical" if _mode == "medical" else MATERIAL_ICONS.get(item.get("kind", ""), "crate")
		ticket.text = "%s  %d/%d" % [item.get("name", id), current, item.get("amount", 0)]
		ticket.tooltip_text = "库存 %d，可放入 %d 份" % [item.get("available", 0), maxi(0, mini(int(item.get("available", 0)), int(item.get("amount", 0))) - current)]
		ticket.disabled = _running or current >= mini(int(item.get("available", 0)), int(item.get("amount", 0)))
		ticket.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ticket.mouse_default_cursor_shape = Control.CURSOR_DRAG
		ticket.pressed.connect(_load_material.bind(id))
		_skin_machine_button(ticket, LINEN, ENCLOSURE)
		UI.label_button(ticket, ticket.icon_kind)
		for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style := ticket.get_theme_stylebox(style_name) as StyleBoxFlat
			style.content_margin_left = 19.0
			style.content_margin_right = 24.0
		_stock.add_child(ticket)
	_illustration.commit_available = _manual and not _commit.disabled
	_illustration.update_scene("dining" if dining else _mode, _inputs(), _loaded, _setting, _ready_to_run, _success, _manual and _can_prepare() and not _ready_to_run, _manual and requirement > 0, artwork, family)
	if _manual and _feedback.is_empty() and blocker.is_empty() and not _running:
		if not _prepare.disabled:
			_phase.text = "%s，或选择「%s」。" % [_illustration.gesture_hint(false), apparatus[0]]
		elif not _commit.disabled:
			_phase.text = "%s，或选择「%s」。" % [_illustration.gesture_hint(true), apparatus[1]]
