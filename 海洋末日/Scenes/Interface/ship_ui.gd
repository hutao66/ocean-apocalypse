extends RefCounted

const Icons = preload("res://Scenes/Interface/ship_icons.gd")
const INK := Color("#223338")
const PAPER := Color("#e9dbba")
const CREAM := Color("#f6e9cb")
const BRASS := Color("#bea16c")
const NAVY := Color("#142f37")
const SEA := Color("#335b59")
const MINT := Color("#a8d5bb")
const WARNING := Color("#f4cd8c")
const FAULT := Color("#ffc0ae")
const SUCCESS := Color("#b8e2ae")
const COPPER := Color("#e4b285")
const SIGNAL_BLUE := Color("#80d9ed")
const SIGNAL_ORANGE := Color("#ffc47e")
const SIGNAL_RED := Color("#ff9d8a")
const IVORY := Color("#f6efdf")

# Each family uses an enclosure, a raised surface, a recess, a trim and a reading ink.
const FAMILIES := {
	"bridge": [Color("#1b242e"), Color("#334551"), Color("#101921"), COPPER, IVORY],
	"chart": [Color("#202b3e"), Color("#343e5c"), Color("#151e30"), Color("#f6c775"), IVORY],
	"stores": [Color("#372c28"), Color("#554139"), Color("#292126"), Color("#ffe0a3"), IVORY],
	"water": [Color("#142f3d"), Color("#275264"), Color("#0e212b"), SIGNAL_BLUE, Color("#eef9f6")],
	"chemistry": [Color("#242736"), Color("#3a4466"), Color("#171c2b"), Color("#bcd5ff"), Color("#eeeffc")],
	"kitchen": [Color("#3f272a"), Color("#593932"), Color("#2b1b20"), Color("#ffbc8c"), IVORY],
	"growth": [Color("#283a2e"), Color("#3c5541"), Color("#18291e"), Color("#d7e599"), Color("#f6f1d7")],
	"medical": [Color("#39293b"), Color("#564052"), Color("#291d2d"), Color("#f5c0d0"), Color("#faf0f3")],
	"companions": [Color("#302d34"), Color("#514545"), Color("#1e202b"), Color("#e4bd8d"), IVORY],
}

static func surface(family: String, layer := 0) -> Color:
	return FAMILIES.get(family, FAMILIES["bridge"])[clampi(layer, 0, 2)]

static func accent(family: String) -> Color:
	return FAMILIES.get(family, FAMILIES["bridge"])[3]

static func ink(family: String) -> Color:
	return FAMILIES.get(family, FAMILIES["bridge"])[4]

static func plate_for(family: String, radius := 20, horizontal := 15, vertical := 8, layer := 0) -> StyleBoxFlat:
	return plate(surface(family, layer), accent(family).darkened(0.18) if layer == 0 else accent(family).darkened(0.36), radius, horizontal, vertical)

static func plaque(family: String, horizontal := 16, vertical := 9) -> StyleBoxFlat:
	var style := plate_for(family, 14, horizontal, vertical)
	style.border_color = accent(family)
	style.border_width_left = 3
	style.corner_radius_top_left = 4
	style.corner_radius_bottom_left = 4
	return style

static func plate(fill: Color, edge: Color, radius := 18, horizontal := 15, vertical := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1 if edge.a > 0.0 else 0)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	style.corner_detail = 12
	if radius >= 23 and fill.a >= 0.8:
		style.shadow_color = Color(0.04, 0.10, 0.11, 0.45)
		style.shadow_size = 9
		style.shadow_offset = Vector2(0, 5)
	return style

static func main_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = 15
	return theme

static func body_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC"])
	return font

static func title_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["SimSun", "Noto Serif CJK SC", "Microsoft YaHei UI"])
	return font

static func label(caption: String, font_size := 15, tint := CREAM, headline := false) -> Label:
	var result := Label.new()
	result.text = caption
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", tint)
	if headline:
		result.add_theme_font_override("font", title_font())
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func button(caption: String, paper := false, featured := false, family := "bridge") -> Button:
	var result := Button.new()
	result.text = caption
	result.custom_minimum_size.y = 34
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skin_button(result, paper, featured, family)
	return result

static func skin_button(result: BaseButton, paper := false, featured := false, family := "bridge") -> void:
	label_button(result)
	var trim := accent(family)
	var light := paper or featured
	var idle := trim if featured else (PAPER.lerp(trim, 0.25) if paper else surface(family, 1))
	var hover := idle.lightened(0.11)
	var text_color := surface(family, 2) if light else ink(family)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(state, text_color)
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		result.add_theme_color_override(state, text_color)
	var disabled := idle.lerp(surface(family, 2), 0.26)
	result.add_theme_color_override("font_disabled_color", disabled.lerp(text_color, 0.66))
	result.add_theme_color_override("icon_disabled_color", disabled.lerp(text_color, 0.66))
	result.add_theme_stylebox_override("normal", plate(idle, idle.darkened(0.16) if light else Color.TRANSPARENT, 16, 13, 6))
	result.add_theme_stylebox_override("hover", plate(hover, surface(family, 2) if light else trim, 16, 13, 6))
	result.add_theme_stylebox_override("pressed", plate(idle.darkened(0.10), surface(family, 2) if light else trim, 16, 13, 6))
	result.add_theme_stylebox_override("disabled", plate(disabled, Color.TRANSPARENT, 16, 13, 6))
	var focus := plate(Color.TRANSPARENT, surface(family, 2) if light else trim, 16, 13, 6)
	focus.set_border_width_all(2)
	result.add_theme_stylebox_override("focus", focus)
	if result is OptionButton:
		var popup: PopupMenu = result.get_popup()
		popup.add_theme_stylebox_override("panel", plate_for(family, 9, 7, 6, 2))
		popup.add_theme_stylebox_override("hover", plate(surface(family, 1), trim, 5, 4, 2))
		popup.add_theme_color_override("font_color", ink(family))
		popup.add_theme_color_override("font_hover_color", ink(family))

static func icon(kind: String) -> Texture2D:
	return Icons.texture(kind)

static func label_button(control: BaseButton, icon_id := "") -> void:
	if not control is Button:
		return
	if not icon_id.is_empty():
		control.set_meta("ship_icon", icon_id)
	if not control.has_meta("ship_icon_bound"):
		control.set_meta("ship_icon_bound", true)
		control.minimum_size_changed.connect(_refresh_button_icon.bind(control), CONNECT_DEFERRED)
	_refresh_button_icon(control)

static func _refresh_button_icon(control: Button) -> void:
	if not is_instance_valid(control):
		return
	if control is OptionButton:
		control.add_theme_constant_override("icon_max_width", 17)
		for index in control.item_count:
			if control.get_item_icon(index) == null:
				control.set_item_icon(index, icon(str(control.get_meta("ship_icon", Icons.for_caption(control.get_item_text(index))))))
		return
	if control.text.is_empty():
		return
	var previous: Texture2D = control.get_meta("ship_generated_icon", null) if control.has_meta("ship_generated_icon") else null
	if control.icon != null and control.icon != previous and not control.has_meta("ship_icon"):
		return
	var kind: String = control.get_meta("ship_icon", Icons.for_caption(control.text))
	var picture := icon(kind)
	if picture != null and control.icon != picture:
		control.icon = picture
		control.set_meta("ship_generated_icon", picture)
		control.add_theme_constant_override("icon_max_width", 17)
		control.add_theme_constant_override("h_separation", 7)

static func skin_tabs(tabs: TabContainer, family: String) -> void:
	tabs.add_theme_color_override("font_selected_color", accent(family))
	tabs.add_theme_color_override("font_unselected_color", ink(family))
	tabs.add_theme_color_override("font_hovered_color", ink(family))
	tabs.add_theme_stylebox_override("panel", plate_for(family, 20, 13, 11, 2))
	tabs.add_theme_stylebox_override("tab_selected", plate_for(family, 14, 15, 6, 1))
	tabs.add_theme_stylebox_override("tab_unselected", plate(Color.TRANSPARENT, Color.TRANSPARENT, 14, 15, 6))
	tabs.add_theme_stylebox_override("tab_hovered", plate(surface(family, 1).lightened(0.05), Color.TRANSPARENT, 14, 15, 6))

static func reskin(root: Node, family := "bridge") -> void:
	if root is TabContainer:
		skin_tabs(root, family)
	elif root is Button and not root is CheckButton:
		skin_button(root, false, false, family)
	for child in root.get_children():
		reskin(child, family)

