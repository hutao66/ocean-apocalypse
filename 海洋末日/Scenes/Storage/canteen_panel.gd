extends PanelContainer

signal meal_requested(action_id: String)
signal closed

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Aqua := preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const FAMILY := "kitchen"
const STEEL := Color("#8e9891")
const WARM_LIGHT := Color("#e8bb7f")

var _world
var _readings: Label
var _note: Label
var _counter: BoxContainer
var _menu: VBoxContainer
var _trays: GridContainer
var _empty: Label
var _meal_name: Label
var _meal_details: Label
var _plate: MealPlate
var _take: Button
var _meals := {}
var _selected := ""


func _ready() -> void:
	theme = UI.main_theme()
	add_theme_stylebox_override("panel", UI.plaque(FAMILY, 17, 12))
	var room := VBoxContainer.new()
	room.add_theme_constant_override("separation", 9)
	add_child(room)
	var header := HBoxContainer.new()
	room.add_child(header)
	var title := UI.label("船员食堂", 25, UI.ink(FAMILY), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UI.button("收起", false, false, FAMILY)
	close.custom_minimum_size.y = 44
	close.pressed.connect(func():
		hide()
		closed.emit()
	)
	header.add_child(close)
	_readings = UI.label("", 14, UI.accent(FAMILY))
	_readings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room.add_child(_readings)
	var shelf := ScrollContainer.new()
	shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	room.add_child(shelf)
	_counter = BoxContainer.new()
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter.add_theme_constant_override("separation", 10)
	shelf.add_child(_counter)
	_make_hot_counter()
	_make_serving_tray()
	_note = UI.label("", 14, UI.ink(FAMILY))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.hide()
	room.add_child(_note)
	resized.connect(_reflow)
	_reflow()
	hide()


func _make_hot_counter() -> void:
	var glass := PanelContainer.new()
	glass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glass.add_theme_stylebox_override("panel", UI.plate(Color("#263235"), Color("#65827b"), 18, 12, 11))
	_counter.add_child(glass)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 9)
	glass.add_child(_menu)
	_menu.add_child(UI.label("热餐窗口", 18, Color("#d7dfcf"), true))
	_trays = GridContainer.new()
	_trays.columns = 2
	_trays.add_theme_constant_override("h_separation", 9)
	_trays.add_theme_constant_override("v_separation", 9)
	_menu.add_child(_trays)
	_empty = UI.label("保温槽空了。厨房出锅后送餐。", 14, UI.ink(FAMILY))
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu.add_child(_empty)
	for id: String in Aqua.RECIPES:
		var pan := UI.button(Aqua.RECIPES[id]["name"], false, false, FAMILY)
		UI.label_button(pan, "bowl")
		pan.custom_minimum_size.y = 50
		pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pan.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pan.pressed.connect(_select.bind(id))
		_trays.add_child(pan)
		_meals[id] = {"serve": pan}


func _make_serving_tray() -> void:
	var tray := PanelContainer.new()
	tray.custom_minimum_size.x = 240
	tray.add_theme_stylebox_override("panel", UI.plate(Color("#3f4644"), STEEL.darkened(0.4), 18, 14, 10))
	_counter.add_child(tray)
	var pickup := VBoxContainer.new()
	pickup.add_theme_constant_override("separation", 5)
	tray.add_child(pickup)
	_meal_name = UI.label("", 20, WARM_LIGHT, true)
	pickup.add_child(_meal_name)
	_plate = MealPlate.new()
	_plate.custom_minimum_size.y = 107
	pickup.add_child(_plate)
	_meal_details = UI.label("", 15, UI.IVORY)
	_meal_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pickup.add_child(_meal_details)
	_take = UI.button("端走一份", false, true, FAMILY)
	UI.label_button(_take, "bowl")
	_take.custom_minimum_size.y = 48
	_take.pressed.connect(func():
		if not _selected.is_empty():
			meal_requested.emit("eat_" + _selected)
	)
	pickup.add_child(_take)


func _reflow() -> void:
	_counter.vertical = size.x < 560
	_trays.columns = 2 if size.x >= 660.0 else 1


func show_stock(world) -> void:
	_world = world
	var crew = _world.settlement
	_readings.text = "饱食 %d · 缺水 %d · 寒冷 %d · 疲劳 %d" % [
		roundi(crew.nutrition), roundi(float(crew.health["thirst"])), roundi(float(crew.health["cold"])), roundi(crew.fatigue),
	]
	var first := ""
	for id: String in _meals:
		var portions := int(_world.aquaculture.inventory.get(id, 0))
		var option: Button = _meals[id]["serve"]
		option.text = "%s  %d 份" % [Aqua.RECIPES[id]["name"], portions]
		option.visible = portions > 0
		if option.visible and first.is_empty():
			first = id
	_empty.visible = first.is_empty()
	_select(first if int(_world.aquaculture.inventory.get(_selected, 0)) == 0 else _selected)
	_note.hide()
	show()


func _select(id: String) -> void:
	_selected = id
	_take.disabled = id.is_empty()
	_plate.meal = id
	_plate.queue_redraw()
	for key: String in _meals:
		UI.skin_button(_meals[key]["serve"], false, key == id, FAMILY)
	if id.is_empty():
		_meal_name.text = "取餐托盘"
		_meal_details.text = "无待取餐食"
		return
	var recipe: Dictionary = Aqua.RECIPES[id]
	_meal_name.text = recipe["name"]
	var effects := PackedStringArray(["饱食 +%d" % recipe["nutrition"]])
	for effect: String in Aqua.MEAL_EFFECT_LABELS:
		if int(recipe.get(effect, 0)) > 0:
			effects.append("%s −%d" % [Aqua.MEAL_EFFECT_LABELS[effect], recipe[effect]])
	_meal_details.text = " · ".join(effects)


func show_receipt(message: String) -> void:
	_note.text = message
	_note.visible = not message.is_empty()


class MealPlate extends Control:
	var meal := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var tray := Rect2(size * Vector2(0.035, 0.09), size * Vector2(0.93, 0.81))
		draw_style_box(UI.plate(Color("#535d59"), Color("#b0b1a0"), 16, 0, 0), tray)
		draw_style_box(UI.plate(Color("#333c39"), Color("#697571"), 13, 0, 0), tray.grow(-8))
		var center := Vector2(size.x * 0.44, size.y * 0.50)
		draw_circle(center, 36, Color("#d0c9ad"), true, -1, true)
		draw_circle(center, 28, Color("#ece2c7"), true, -1, true)
		draw_circle(center, 24, Color("#ded1b3"), true, -1, true)
		for x: float in [0.75, 0.81]:
			var top := Vector2(size.x * x, size.y * 0.30)
			draw_line(top, top + Vector2(0, size.y * 0.39), Color("#c0cacc"), 3, true)
			draw_circle(top, 5, Color("#b2bcbc"), true, -1, true)
		if meal.is_empty():
			return
		var soup := meal.contains("soup") or meal.contains("broth") or meal.contains("gruel") or meal.contains("porridge")
		if soup:
			draw_circle(center, 22, Color("#c69358"), true, -1, true)
			draw_arc(center, 19, 0.2, 1.4, 9, Color("#e5b77f"), 2, true)
		else:
			draw_style_box(UI.plate(Color("#a25437"), Color("#bd7943"), 12, 0, 0), Rect2(center - Vector2(19, 11), Vector2(38, 22)))
			draw_line(center + Vector2(-13, -4), center + Vector2(11, 7), Color("#d58954"), 2, true)
		for offset: Vector2 in [Vector2(-8, -9), Vector2(13, -6), Vector2(-12, 11), Vector2(3, 13)]:
			draw_circle(center + offset, 3.4, Color("#72834f"), true, -1, true)

