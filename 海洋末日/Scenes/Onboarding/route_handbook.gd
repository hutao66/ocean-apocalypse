extends PanelContainer

signal blueprint_requested(id: String)
signal action_requested(action: String)

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Catalog := preload("res://Data/Construction/equipment_catalog.gd")
const Routes := preload("res://Data/Onboarding/route_quests.gd")
const Atlas := preload("res://Scenes/Onboarding/route_atlas.gd")
const World := preload("res://Simulation/prototype_simulation.gd")
const STARTER_NAMES := {
	"deck": "木甲板", "net": "浮式集捞网", "source": "原水进水桶",
	"pump": "手摇泵", "filter": "海水膜淡化器", "tank": "淡水储罐",
	"brine_tank": "浓盐水储罐", "bench": "创造台", "crane": "甲板打捞吊臂",
	"steel_deck": "钢格栅", "custom_desalination": "定制膜淡化站",
}
const STATUS_NAMES := ["前置未齐", "可进行", "已完成"]

var _world
var _readiness: Callable
var _milestones: Callable
var _chapter := "raft"
var _page := 0
var _selected := "salvage"
var _states: Dictionary = {}
var _chapter_buttons: Dictionary[String, Button] = {}
var _chapter_progress: Label
var _branch_row: HBoxContainer
var _branch_buttons: Array[Button] = []
var _atlas: Control
var _body: BoxContainer
var _detail_frame: PanelContainer
var _detail_scroll: ScrollContainer
var _detail: VBoxContainer
var _elapsed := 0.0


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plate(Color("#17252c"), Color("#c5a674"), 23, 16, 14))
	var book := VBoxContainer.new()
	book.add_theme_constant_override("separation", 10)
	add_child(book)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	book.add_child(top)
	var title := UI.label("盐埠求生航簿", 29, Color("#ffe1b1"), true)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	_chapter_progress = UI.label("", 14, Color("#d6c2a2"))
	top.add_child(_chapter_progress)
	_button(top, "合上航簿", "close", hide, "stores").custom_minimum_size.x = 120

	var tabs := ScrollContainer.new()
	tabs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tabs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.custom_minimum_size.y = 50
	tabs.draw_focus_border = false
	book.add_child(tabs)
	var chapters := HBoxContainer.new()
	chapters.size_flags_horizontal = SIZE_EXPAND_FILL
	chapters.add_theme_constant_override("separation", 6)
	tabs.add_child(chapters)
	for id: String in Routes.CHAPTERS:
		var entry: Dictionary = Routes.CHAPTERS[id]
		var button := _button(chapters, entry["title"], entry["icon"], _select_chapter.bind(id), entry["family"])
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 16)
		_chapter_buttons[id] = button

	_branch_row = HBoxContainer.new()
	_branch_row.add_theme_constant_override("separation", 6)
	book.add_child(_branch_row)
	_build_branch_tabs()

	_body = BoxContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	book.add_child(_body)
	_atlas = Atlas.new()
	_atlas.size_flags_horizontal = SIZE_EXPAND_FILL
	_atlas.size_flags_vertical = SIZE_EXPAND_FILL
	_atlas.quest_selected.connect(_select_quest)
	_body.add_child(_atlas)
	_detail_frame = PanelContainer.new()
	_detail_frame.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(_detail_frame)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.follow_focus = true
	_detail_frame.add_child(_detail_scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 9)
	_detail_scroll.add_child(_detail)
	resized.connect(_fit_body)
	_fit_body()
	hide()


func open(world, readiness: Callable, milestones := Callable()) -> void:
	_world = world
	_readiness = readiness
	_milestones = milestones
	_refresh_states(true)
	show()


func _process(delta: float) -> void:
	if not visible or _world == null:
		return
	_elapsed += delta
	if _elapsed >= 0.35:
		_elapsed = 0.0
		_refresh_states()


func _fit_body() -> void:
	var narrow := size.x < 700.0
	_body.vertical = narrow
	_atlas.custom_minimum_size = Vector2(292, 185) if narrow else Vector2(365, 240)
	_detail_frame.custom_minimum_size = Vector2(0, 138) if narrow else Vector2(268, 0)


func _select_chapter(chapter: String) -> void:
	if chapter == _chapter:
		return
	_open_page(chapter, 0)


func _open_page(chapter: String, page: int) -> void:
	var ids: Array = Routes.PAGES[chapter][page]["quests"]
	var id: String = ids[0]
	for candidate: String in ids:
		if _states[candidate]["status"] == Routes.Status.AVAILABLE:
			id = candidate
			break
	_select_quest(id)


func _select_quest(id: String) -> void:
	var previous_chapter := _chapter
	_chapter = Routes.chapter_for(id)
	_page = Routes.page_for(id)
	_selected = id
	if _chapter != previous_chapter:
		_build_branch_tabs()
	_refresh_states(true)
	_detail_scroll.set_deferred("scroll_vertical", 0)


func _refresh_states(force := false) -> void:
	var saved: Dictionary = _milestones.call() if _milestones.is_valid() else {}
	var evaluated := Routes.evaluate(_world, _readiness, saved.get("progress", saved))
	if not force and evaluated == _states:
		return
	var detail_changed: bool = force or evaluated[_selected] != _states.get(_selected, {})
	var quest: Dictionary = Routes.QUESTS[_selected]
	var dependencies: Array = quest["needs"] + quest.get("any_needs", [])
	for dependency: String in dependencies:
		detail_changed = detail_changed or evaluated[dependency]["status"] != _states.get(dependency, {}).get("status", -1)
	_states = evaluated
	_atlas.present(_chapter, _page, _selected, _states)
	var chapter: Dictionary = Routes.CHAPTERS[_chapter]
	_chapter_progress.text = "%s %d/%d" % [chapter["title"], _completed(chapter["quests"]), chapter["quests"].size()]
	for id: String in _chapter_buttons:
		UI.skin_button(_chapter_buttons[id], false, id == _chapter, Routes.CHAPTERS[id]["family"])
	for index: int in _branch_buttons.size():
		var page: Dictionary = Routes.PAGES[_chapter][index]
		_branch_buttons[index].text = "%s  %d/%d" % [page["title"], _completed(page["quests"]), page["quests"].size()]
		UI.skin_button(_branch_buttons[index], false, index == _page, chapter["family"])
	if detail_changed:
		_draw_detail()


func _completed(ids: Array) -> int:
	var total := 0
	for id: String in ids:
		total += int(_states[id]["status"] == Routes.Status.DONE)
	return total


func _build_branch_tabs() -> void:
	for button: Button in _branch_buttons:
		_branch_row.remove_child(button)
		button.queue_free()
	_branch_buttons.clear()
	var family: String = Routes.CHAPTERS[_chapter]["family"]
	for index: int in Routes.PAGES[_chapter].size():
		var page: Dictionary = Routes.PAGES[_chapter][index]
		var button := _button(_branch_row, page["title"], "chart", _open_page.bind(_chapter, index), family)
		button.custom_minimum_size.y = 36
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		_branch_buttons.append(button)


func _draw_detail() -> void:
	for child: Node in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var family: String = Routes.CHAPTERS[_chapter]["family"]
	_detail_frame.add_theme_stylebox_override("panel", UI.plate_for(family, 16, 13, 11, 2))
	var quest: Dictionary = Routes.QUESTS[_selected]
	var evaluation: Dictionary = _states[_selected]
	_detail.add_child(_paragraph(STATUS_NAMES[evaluation["status"]], 14, UI.accent(family)))
	_detail.add_child(_paragraph(quest["title"], 22, UI.ink(family), true))
	_detail.add_child(_paragraph(quest["note"], 15, UI.ink(family)))
	var goals := VBoxContainer.new()
	goals.add_theme_constant_override("separation", 5)
	_detail.add_child(goals)
	for index in range(quest["goals"].size()):
		var goal: Array = quest["goals"][index]
		var count: int = evaluation["counts"][index]
		var target: int = goal[2]
		var reached := count >= target
		var goal_line := HBoxContainer.new()
		var label := _paragraph(goal[3], 14, UI.ink(family))
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		goal_line.add_child(label)
		goal_line.add_child(UI.label("%d / %d" % [mini(count, target), target], 14, UI.SUCCESS if reached else UI.accent(family)))
		goals.add_child(goal_line)
	for dependency: String in quest["needs"]:
		if _states[dependency]["status"] != Routes.Status.DONE:
			var caption: String = "先完成 · " + Routes.QUESTS[dependency]["label"]
			_button(_detail, caption, "back", _select_quest.bind(dependency), family)
	var alternatives: Array = quest.get("any_needs", [])
	if not alternatives.is_empty():
		_detail.add_child(_paragraph("前置路线任选其一", 14, UI.accent(family), true))
		for dependency: String in alternatives:
			_quest_link(dependency, family)
	for id: String in quest.get("blueprints", []):
		var blueprint: Dictionary = Catalog.get_equipment(id)
		var starter: Dictionary = World.STARTER_PLANS.get(id, {})
		var name: String = STARTER_NAMES.get(id, starter.get("name", blueprint.get("name", id)))
		_button(_detail, name + "蓝图", "build", func(): blueprint_requested.emit(id), family)
	if quest.has("action"):
		var action: Array = quest["action"]
		_button(_detail, action[1], action[2], func(): action_requested.emit(action[0]), family)
	for link: String in quest.get("links", []):
		_quest_link(link, family)


func _quest_link(id: String, family: String) -> void:
	var caption := "%s · %s" % [Routes.CHAPTERS[Routes.chapter_for(id)]["title"], Routes.QUESTS[id]["label"]]
	var done: bool = _states[id]["status"] == Routes.Status.DONE
	_button(_detail, caption, "check" if done else "chart", _select_quest.bind(id), family)


func _paragraph(copy: String, px: int, ink: Color, heading := false) -> Label:
	var line := UI.label(copy, px, ink, heading)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line


func _button(parent: Control, caption: String, icon: String, action: Callable, family: String) -> Button:
	var button := UI.button(caption, false, false, family)
	UI.label_button(button, icon)
	button.custom_minimum_size.y = 44
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.pressed.connect(action)
	parent.add_child(button)
	return button
