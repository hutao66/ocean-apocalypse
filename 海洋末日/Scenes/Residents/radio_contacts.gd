extends PanelContainer

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Portrait := preload("res://Scenes/Residents/contact_portrait.gd")
const LocalAI := preload("res://Scenes/CreationBench/local_ai_connection.gd")
const MAX_TRANSCRIPT_TURNS := 30
const CONTACTS := [
	["夏荷", "港务联络网", "货单要折成船头。说话先问卸货地点，再问数量。", "同向货物放在一趟，卸得最早的那箱靠外。别给药箱压上矿袋。", "分舱调度"],
	["秦雁", "岛工合作社", "判断样材时敲三下玻璃，翻过来找裂纹。", "赤脊岛的料袋回来先过洗选。别让海盐跟着铁料进炉。", "矿样验收"],
	["严滔", "港务联络网", "穿旧橙绝缘外套。停电先问冷柜还能撑多久。", "电足时补冷却库存，电紧就先把冷舱和水泵留在线。", "错峰供电"],
	["朱蕙", "海上急救联队", "先清点人，才清点货。", "救援艇靠上来前，腾出一张干铺位，备好绷带和淡水。", "转运照护"],
	["米荔", "沿岸养殖合作会", "用围兜里的纸本记饲料余数。", "成鱼能卖，也能留在网箱等下次补给。先看水质和氧气。", "网箱备料"],
	["林澈", "独立测绘员", "总在纸上划箭头。只说自己看过的地点。", "老海图只告诉你街道原来在哪。下潜前看今天的流向和返程氧气。", "沉城定位"],
]
const CONTACT_APPEARANCE := [
	["xia_he", "折成纸船的运单 · 船用电台"],
	["qin_yan", "矿样瓶 · 耐盐帆布帽"],
	["yan_tao", "绝缘外套 · 检修表 · 旧银耳钉"],
	["zhu_hui", "听诊器 · 急救用品"],
	["mi_li", "防水围兜 · 饲料记录本"],
	["lin_che", "测绘眼镜 · 航迹草图"],
]

var _selector: OptionButton
var _identity: Label
var _portrait: Portrait
var _trait: Label
var _history: RichTextLabel
var _message: LineEdit
var _send: Button
var _request: HTTPRequest
var _facts: Callable
var _recruitment_status: Callable
var _recruit: Callable
var _recruit_card: PanelContainer
var _recruit_title: Label
var _recruit_requirements: VBoxContainer
var _recruit_button: Button
var _last_recruitment: Dictionary = {}
var _refresh_in := 0.0
var _transcripts: Dictionary[int, Array] = {}
var _pending_contact := -1

func _ready() -> void:
	add_theme_stylebox_override("panel", UI.plaque("chart", 22, 14))
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 10)
	add_child(panel)
	var header := HBoxContainer.new()
	panel.add_child(header)
	var title := UI.label("盐埠电台", 25, UI.ink("chart"), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var leave := UI.button("收起", false, false, "chart")
	leave.pressed.connect(hide)
	header.add_child(leave)
	_selector = OptionButton.new()
	UI.skin_button(_selector, true, false, "chart")
	_selector.custom_minimum_size.y = 44
	var contacts_menu := _selector.get_popup()
	contacts_menu.add_theme_constant_override("v_separation", 24)
	for contact: Array in CONTACTS:
		_selector.add_icon_item(UI.icon("person"), contact[0] + " · " + contact[1])
		contacts_menu.set_item_icon_max_width(_selector.item_count - 1, 20)
	_selector.item_selected.connect(_pick)
	panel.add_child(_selector)
	var details := HBoxContainer.new()
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 12)
	panel.add_child(details)
	var figure := VBoxContainer.new()
	figure.custom_minimum_size.x = 198.0
	details.add_child(figure)
	_portrait = Portrait.new()
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figure.add_child(_portrait)
	_trait = UI.label("", 12, UI.MINT)
	_trait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	figure.add_child(_trait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(column)
	_identity = UI.label("", 15, UI.accent("chart"))
	_identity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_identity)
	_setup_recruitment(column)
	_history = RichTextLabel.new()
	_history.custom_minimum_size.y = 68
	_history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_history.add_theme_color_override("default_color", UI.ink("chart"))
	column.add_child(_history)
	var send_row := HBoxContainer.new()
	panel.add_child(send_row)
	_message = LineEdit.new()
	_message.placeholder_text = "询问工序、补给或碰见的人"
	_message.max_length = 220
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.text_submitted.connect(func(_entry: String): _transmit())
	send_row.add_child(_message)
	_send = UI.button("发报", true, true, "chart")
	_send.custom_minimum_size.y = 44
	_send.pressed.connect(_transmit)
	send_row.add_child(_send)
	_request = HTTPRequest.new()
	_request.max_redirects = 0
	_request.timeout = 18.0
	_request.body_size_limit = 32_768
	_request.request_completed.connect(_receive)
	add_child(_request)
	visibility_changed.connect(_visibility_changed)
	hide()

func open(facts: Callable, id := "", recruitment_status := Callable(), recruit := Callable()) -> void:
	_facts = facts
	_recruitment_status = recruitment_status
	_recruit = recruit
	var selected := maxi(0, _selector.selected)
	for index in CONTACT_APPEARANCE.size():
		if CONTACT_APPEARANCE[index][0] == id:
			selected = index
			break
	_selector.select(selected)
	_pick(selected)
	show()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _recruitment_status.is_valid():
		return
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		refresh_recruitment()
		_refresh_in = 0.5


func _pick(index: int) -> void:
	var profile: Array = CONTACTS[index]
	_portrait.show_contact(CONTACT_APPEARANCE[index][0])
	_trait.text = CONTACT_APPEARANCE[index][1]
	_identity.text = "%s · 专长 %s" % [profile[1], profile[4]]
	_last_recruitment = {}
	refresh_recruitment()
	_render_transcript()


func _setup_recruitment(column: VBoxContainer) -> void:
	_recruit_card = PanelContainer.new()
	_recruit_card.add_theme_stylebox_override("panel", UI.plate_for("chart", 12, 10, 5, 2))
	column.add_child(_recruit_card)
	var interior := VBoxContainer.new()
	interior.add_theme_constant_override("separation", 3)
	_recruit_card.add_child(interior)
	var heading := HBoxContainer.new()
	interior.add_child(heading)
	_recruit_title = UI.label("", 15, UI.accent("chart"), true)
	_recruit_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_recruit_title)
	_recruit_button = UI.button("邀请登船", false, true, "chart")
	UI.label_button(_recruit_button, "person")
	_recruit_button.custom_minimum_size.y = 44
	_recruit_button.pressed.connect(_recruit_selected)
	heading.add_child(_recruit_button)
	_recruit_requirements = VBoxContainer.new()
	_recruit_requirements.add_theme_constant_override("separation", 2)
	interior.add_child(_recruit_requirements)
	_recruit_card.hide()


func refresh_recruitment() -> void:
	var index := _selector.selected
	_recruit_card.visible = _recruitment_status.is_valid() and index >= 0
	if not _recruit_card.visible:
		return
	var status: Dictionary = _recruitment_status.call(CONTACT_APPEARANCE[index][0])
	if status == _last_recruitment:
		return
	_last_recruitment = status
	var state: String = status.get("state", "locked")
	_recruit_title.text = {"locked": "入伙条件", "ready": "等你回信", "joined": "已加入居民名册"}[state]
	_recruit_title.add_theme_color_override("font_color", UI.SUCCESS if state == "joined" else UI.accent("chart"))
	_recruit_button.visible = state == "ready" and _recruit.is_valid()
	for row in _recruit_requirements.get_children():
		row.free()
	for requirement: Dictionary in status.get("requirements", []):
		var met: bool = requirement["met"]
		var row := UI.label(("✓  " if met else "○  ") + requirement["caption"], 13, UI.SUCCESS if met else UI.ink("chart"))
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_recruit_requirements.add_child(row)


func _recruit_selected() -> void:
	var index := _selector.selected
	if index < 0 or not _recruit.is_valid():
		return
	if _recruit.call(CONTACT_APPEARANCE[index][0]) == true:
		_add_turn(index, "%s已登船，居民名册已更新。" % CONTACTS[index][0])
	refresh_recruitment()


func _transmit() -> void:
	var words := _message.text.strip_edges()
	if words.is_empty() or _send.disabled or not _facts.is_valid():
		return
	var index := _selector.selected
	if index < 0:
		return
	var profile: Array = CONTACTS[index]
	var known: String = _facts.call()
	var directive := "你是虚构海洋末日第一代幸存者%s，属于%s。%s 擅长%s。只用简短中文口语回答，只承认这些船况：%s。缺事实就说不知道。只有建议，没有运算或操作权限。" % [profile[0], profile[1], profile[2], profile[4], known]
	_add_turn(index, "你：" + words)
	_message.clear()
	_pending_contact = index
	_send.disabled = true
	if LocalAI.disabled():
		_fallback()
		return
	var body := JSON.stringify({"model": "bench-local", "messages": [{"role": "system", "content": directive},
		{"role": "user", "content": words}], "temperature": 0.55, "max_tokens": 112, "stream": false})
	if _request.request(LocalAI.endpoint(), LocalAI.headers(), HTTPClient.METHOD_POST, body) != OK:
		_fallback()

func _receive(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray) -> void:
	if _pending_contact < 0:
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fallback()
		return
	var payload: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not payload is Dictionary or not payload.get("choices") is Array or payload["choices"].is_empty():
		_fallback()
		return
	var choice: Variant = payload["choices"][0]
	var entry: Variant = choice.get("message") if choice is Dictionary else null
	var reply: Variant = entry.get("content") if entry is Dictionary else null
	if not reply is String or reply.strip_edges().is_empty():
		_fallback()
		return
	_finish(reply.strip_edges().left(380))

func _fallback() -> void:
	_finish(CONTACTS[_pending_contact][3] + "\n（本地模型未回报，已读出值班记录。）")


func _finish(reply: String) -> void:
	var index := _pending_contact
	_pending_contact = -1
	_send.disabled = false
	_add_turn(index, "%s：%s" % [CONTACTS[index][0], reply])


func _visibility_changed() -> void:
	if is_visible_in_tree() or _pending_contact < 0:
		return
	_request.cancel_request()
	_finish("通话已收线，可重新发报。")


func _add_turn(index: int, line: String) -> void:
	var transcript: Array = _transcripts.get(index, [])
	transcript.append(line)
	if transcript.size() > MAX_TRANSCRIPT_TURNS:
		transcript.pop_front()
	_transcripts[index] = transcript
	if index == _selector.selected:
		_render_transcript()


func _render_transcript() -> void:
	var index := _selector.selected
	var profile: Array = CONTACTS[index]
	_history.clear()
	_history.add_text("%s：%s" % [profile[0], profile[3]])
	for line: String in _transcripts.get(index, []):
		_history.add_text("\n\n" + line)
	_history.scroll_to_line(maxi(0, _history.get_line_count() - 1))
