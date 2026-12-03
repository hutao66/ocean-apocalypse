extends Control

signal closed

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Expedition := preload("res://Simulation/Exploration/expedition_simulation.gd")
const Layout := preload("res://Scenes/Exploration/Local/field_layout.gd")
const Stage := preload("res://Scenes/Exploration/Local/field_stage.gd")

var _expedition: Expedition
var _oxygen: Callable
var _pane: SubViewportContainer
var _viewport: SubViewport
var _overlay: Control
var _stage: Stage
var _labels: Dictionary = {}
var _title: Label
var _header: Label
var _prompt: Label
var _notice: Label
var _action: Button
var _return: Button
var _touch_controls: HBoxContainer
var _depth_controls: HBoxContainer
var _stick: DirectionPad
var _dive_up: DepthButton
var _dive_down: DepthButton
var _keys: Dictionary = {}
var _target := Vector3.INF
var _site := ""
var _dive := false
var _land := false
var _message := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.main_theme()
	var backdrop := ColorRect.new()
	backdrop.color = Color("#0d1c20")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 24)
	outer.add_theme_constant_override("margin_right", 24)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_bottom", 14)
	add_child(outer)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	outer.add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	_title = UI.label("", 25, UI.ink("chart"), true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(_title)
	var close := UI.button("回海图", false, false, "chart")
	close.pressed.connect(close_site)
	heading.add_child(close)
	_header = UI.label("", 14, UI.accent("chart"))
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_header)
	_pane = SubViewportContainer.new()
	_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pane.mouse_filter = Control.MOUSE_FILTER_STOP
	_pane.stretch = true
	_pane.gui_input.connect(_world_input)
	column.add_child(_pane)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_pane.add_child(_viewport)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.add_child(_overlay)
	_touch_controls = HBoxContainer.new()
	_touch_controls.add_theme_constant_override("separation", 10)
	_touch_controls.hide()
	column.add_child(_touch_controls)
	_stick = DirectionPad.new()
	_touch_controls.add_child(_stick)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_touch_controls.add_child(spacer)
	_depth_controls = HBoxContainer.new()
	_depth_controls.add_theme_constant_override("separation", 8)
	_touch_controls.add_child(_depth_controls)
	_dive_down = _add_depth_button("下潜")
	_dive_up = _add_depth_button("上浮")
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	column.add_child(footer)
	_prompt = UI.label("", 15, UI.ink("chart"))
	_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_prompt)
	_action = UI.button("", false, true, "chart")
	_action.pressed.connect(interact)
	footer.add_child(_action)
	_return = UI.button("返回浮台", false, false, "chart")
	_return.pressed.connect(_start_return)
	footer.add_child(_return)
	_notice = UI.label("", 13, UI.PAPER)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_notice)
	visibility_changed.connect(_visibility_changed)
	hide()

func _add_depth_button(caption: String) -> DepthButton:
	var button := DepthButton.new()
	button.text = caption
	button.custom_minimum_size = Vector2(64, 50)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	UI.skin_button(button, false, false, "chart")
	_depth_controls.add_child(button)
	return button


func bind(expedition: Expedition, oxygen: Callable = Callable()) -> void:
	if _expedition != null and _expedition.changed.is_connected(_refresh):
		_expedition.changed.disconnect(_refresh)
	_expedition = expedition
	_oxygen = oxygen
	if _expedition != null:
		_expedition.changed.connect(_refresh)
	if visible:
		if _expedition != null and _expedition.phase in ["arrived", "ready", "extracting"]:
			open_site()
		else:
			hide()


func open_site() -> void:
	if _expedition == null or _expedition.phase not in ["arrived", "ready", "extracting"]:
		return
	_site = _expedition.site_id
	if Layout.targets(_site).is_empty():
		return
	_land = _site in Layout.LAND_SITES
	_dive = _site in Layout.DIVE_SITES
	if is_instance_valid(_stage):
		_viewport.remove_child(_stage)
		_stage.queue_free()
	_stage = Stage.new()
	_viewport.add_child(_stage)
	_stage.assemble(_site)
	_build_labels()
	_target = Vector3.INF
	_message = ""
	_touch_controls.visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or "--touch-ui" in OS.get_cmdline_user_args()
	_depth_controls.visible = _dive
	show()
	_refresh()


func close_site() -> void:
	if visible:
		hide()
		closed.emit()


func _visibility_changed() -> void:
	_keys.clear()
	_target = Vector3.INF
	_stick.clear_touch()
	_dive_up.clear_touch()
	_dive_down.clear_touch()
	if visible:
		_refresh()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_touch_controls.show()
	if not event is InputEventKey:
		return
	var key: int = event.physical_keycode
	if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_Q, KEY_SPACE]:
		_keys[key] = event.pressed
		_target = Vector3.INF
	elif event.pressed and not event.echo:
		match key:
			KEY_E: interact()
			KEY_ESCAPE: close_site()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_stage):
		return
	var point := _expedition.field_position
	var input_direction := Vector2(
		float(_held(KEY_D) or _held(KEY_RIGHT)) - float(_held(KEY_A) or _held(KEY_LEFT)),
		float(_held(KEY_S) or _held(KEY_DOWN)) - float(_held(KEY_W) or _held(KEY_UP))
	)
	var elevation := float(_held(KEY_SPACE)) - float(_held(KEY_Q)) if _dive else 0.0
	if not _stick.direction.is_zero_approx():
		input_direction = _stick.direction
	if _dive:
		elevation = clampf(elevation + float(_dive_up.held) - float(_dive_down.held), -1.0, 1.0)
	if not input_direction.is_zero_approx() or not is_zero_approx(elevation):
		_target = Vector3.INF
		var right := _stage.camera.global_basis.x
		right.y = 0
		var backward := Vector3(-right.z, 0, right.x)
		var motion := right.normalized() * input_direction.x + backward.normalized() * input_direction.y + Vector3.UP * elevation
		_move_to(point + motion.normalized() * delta * _speed())
	elif _target != Vector3.INF:
		var destination := _target
		if not _dive:
			destination.y = point.y
		var next := point.move_toward(destination, _speed() * delta)
		_move_to(next)
		if next.distance_to(destination) < 0.03:
			_target = Vector3.INF
	_refresh()


func _move_to(point: Vector3) -> void:
	if _expedition.field_work or not Layout.point_within_limits(point):
		return
	if _land:
		var on_bank := point.z < 5.0 and absf(point.x) <= Layout.shore_width(point.z)
		var on_pier := point.z >= 3.5 and absf(point.x) <= 2.45
		if not on_bank and not on_pier:
			_target = Vector3.INF
			return
		if _site == "shoal" and not _expedition.shore_access_open() and point.z < _expedition.field_position.z:
			_message = "涨潮封住礁道，等待或返回泊位。"
			_target = Vector3.INF
			return
		point.y = Layout.surface(_site, point) if point.z < 5.3 else 0.0
	if not _land and not _dive and _expedition.sea_condition == "storm":
		_message = "风暴中保持船位。"
		_target = Vector3.INF
		return
	if _dive:
		point.y = clampf(point.y, -8.58, 0.0)
		if Layout.route_obstructed(_site, point):
			_message = "前方有建筑结构，绕开或上浮后再靠近。"
			_target = Vector3.INF
			return
	var movement := point - _expedition.field_position
	if Vector2(movement.x, movement.z).length_squared() > 0.0002:
		_stage.actor.rotation.y = atan2(-movement.x, -movement.z)
	_expedition.field_position = point


func _speed() -> float:
	var speed := 4.2 if not _land else 3.45
	if not _expedition.field_pending.is_empty():
		speed *= 0.76
	if not _land and not _dive and _expedition.sea_condition == "rough":
		speed *= 0.65
	return speed


func _held(key: int) -> bool:
	return _keys.get(key, false)


func _world_input(event: InputEvent) -> void:
	var tap: bool = event is InputEventScreenTouch and event.pressed
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if not (tap or click):
		return
	if not is_instance_valid(_stage) or _pane.size.x <= 0.0 or _pane.size.y <= 0.0:
		return
	_pane.accept_event()
	var camera: Camera3D = _stage.camera
	var uv: Vector2 = event.position * Vector2(_viewport.size) / _pane.size
	var radius := 52.0
	var destination := Vector3.INF
	var choices := [Layout.HOME]
	for record: Dictionary in Layout.targets(_site):
		choices.append(record["pos"])
	for point: Vector3 in choices:
		var center := camera.unproject_position(point + Vector3.UP * 0.35)
		var caption := camera.unproject_position(point + Vector3.UP * 0.84)
		var distance := minf(center.distance_to(uv), caption.distance_to(uv + Vector2(0, 14)))
		if distance < radius:
			radius = distance
			destination = point
	if destination != Vector3.INF:
		_target = destination
		_message = ""
		return
	if _dive:
		return
	var from := camera.project_ray_origin(uv)
	var direction := camera.project_ray_normal(uv)
	var t := (_expedition.field_position.y - from.y) / direction.y
	var ground := from + direction * t
	if Layout.point_within_limits(ground):
		_target = ground
		_message = ""


func interact() -> void:
	if not is_visible_in_tree() or not is_instance_valid(_stage):
		return
	_message = ""
	if _expedition.field_work:
		_message = "作业进行中。请等待这一批结束。"
	elif _at_home():
		if not _expedition.field_pending.is_empty():
			_expedition.load_field_cargo()
		elif _dive:
			_expedition.refill_field_air(_oxygen)
		else:
			_message = "沿标记靠近目标，再选择现场作业。"
	else:
		var record := _near_target()
		if record.is_empty():
			_message = "靠近标记后再现场作业。"
		elif _expedition.phase == "arrived":
			if _dive and record["material"] != "":
				_message = "先去青色回波点测绘路线。"
			else:
				_expedition.field_survey()
		elif record["material"] != "":
			var air_reserve := 8.0 + _expedition.field_position.distance_to(Layout.HOME) * 1.0
			if _dive and _expedition.field_air < air_reserve + 5.0:
				_message = "氧气需留给上浮返航，先回船补给。"
			else:
				_expedition.extract(record["material"], true)
		else:
			_message = "这里的测绘已经记入海图。"
	_refresh()


func _start_return() -> void:
	if _at_home() and _expedition.start_return():
		close_site()


func _at_home() -> bool:
	return Layout.in_range(Layout.HOME, _expedition.field_position)


func _near_target() -> Dictionary:
	var result: Dictionary = {}
	var nearest := 1.45
	for record: Dictionary in Layout.targets(_site):
		var distance: float = _stage.marks[record["id"]].position.distance_to(_expedition.field_position)
		if distance <= nearest:
			result = record
			nearest = distance
	return result


func _refresh() -> void:
	if not is_visible_in_tree() or not is_instance_valid(_stage):
		return
	_stage.actor.position = _expedition.field_position
	if not _land and not _dive:
		_stage.update_water(_expedition.field_position, _expedition.sea_condition)
	_position_labels()
	var record := _near_target()
	var home := _at_home()
	var work := _expedition.field_work
	var caption: String = Expedition.SITES[_site]["name"]
	_title.text = caption
	var controls := "WASD 移动 · Q 下潜 · 空格上浮 · 点击目标可导航" if _dive else "WASD 移动 · 点击地点可导航"
	if _touch_controls.visible:
		controls = "摇杆移动 · 点击标记导航"
	var sea := {"storm":"风暴封航","rough":"风浪"}.get(_expedition.sea_condition, "海况平稳") as String
	_header.text = "%s · %s · 载重 %d/%d kg" % [controls, sea, _expedition.cargo_kg(), Expedition.CARGO_LIMIT_KG]
	if _dive:
		var depth := -_expedition.field_position.y if _expedition.field_position.y < 0.0 else 0.0
		_header.text += " · 水深 %.1f m · 氧气 %d/%d" % [depth, ceilf(_expedition.field_air), Expedition.FIELD_OXYGEN]
	_prompt.text = "靠近一个标记。"
	_action.text = "作业  E"
	_action.disabled = work or (not home and record.is_empty())
	_return.disabled = not home or not _expedition.return_fault().is_empty()
	if work:
		if _expedition.sea_condition == "storm":
			_prompt.text = "风暴期间暂停作业，海况转好后继续。"
		elif not _expedition.shore_access_open():
			_prompt.text = "高潮期间暂停作业，低潮后继续。"
		else:
			_prompt.text = "作业进度 %d%%" % roundi(_expedition.progress() * 100.0)
	elif home:
		_prompt.text = "回收船位" if _dive else "返航泊位"
		if not _expedition.field_pending.is_empty():
			_action.text = "装到船上  E"
		elif _dive:
			_action.text = "补给氧气  E"
		else:
			_action.disabled = true
	elif not record.is_empty():
		_prompt.text = record["name"]
		if _expedition.phase == "arrived":
			_action.text = "现场测绘  E"
		elif record["material"] != "":
			var material: String = record["material"]
			_action.text = "接应乘员  E" if material == "survivor_record" else ("采集  E" if _land else "回收  E")
			_prompt.text += " · 余 %d 份" % _expedition.remaining[_site][material]
			if int(_expedition.remaining[_site][material]) <= 0:
				_action.disabled = true
	if _land and _site == "shoal":
		_prompt.text += " · %s余 %d 分钟" % ["低潮" if _expedition.is_low_tide() else "高潮", _expedition.tide_minutes_remaining()]
	if _touch_controls.visible:
		_action.text = _action.text.trim_suffix("  E")
	_notice.text = _message if not _message.is_empty() else _expedition.notice


func _build_labels() -> void:
	for item: Control in _labels.values():
		_overlay.remove_child(item)
		item.queue_free()
	_labels.clear()
	var home_name := "回收船位" if _dive else ("登岸泊位" if _land else "返航集合点")
	_add_world_label("home", home_name, UI.MINT)
	for record: Dictionary in Layout.targets(_site):
		var tint := UI.MINT if record["material"] == "" else UI.ink("chart")
		_add_world_label(record["id"], record["name"], tint)


func _add_world_label(id: String, caption: String, tint: Color) -> void:
	var background := PanelContainer.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", UI.plate(Color(0.07, 0.14, 0.17, 0.93), tint.darkened(0.37), 7, 8, 4))
	var title := UI.label(caption, 13, tint)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(title)
	_overlay.add_child(background)
	_labels[id] = background


func _position_labels() -> void:
	if _viewport.size.x <= 0 or _viewport.size.y <= 0:
		return
	var scale_to_pane := _pane.size / Vector2(_viewport.size)
	for id: String in _labels:
		var point := Layout.HOME
		if id != "home":
			point = _stage.marks[id].position
		var screen := _stage.camera.unproject_position(point + Vector3.UP * 0.84) * scale_to_pane
		var label: Control = _labels[id]
		label.position = screen - Vector2(label.size.x * 0.5, label.size.y + 3)


class DirectionPad extends Control:
	var direction := Vector2.ZERO
	var _finger := -1
	var _mouse_held := false

	func _ready() -> void:
		custom_minimum_size = Vector2(102, 82)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "按住拖动，控制平面移动"

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _finger < 0:
				_finger = event.index
				_aim(event.position)
			elif not event.pressed and event.index == _finger:
				clear_touch()
		elif event is InputEventScreenDrag and event.index == _finger:
			_aim(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _finger < 0:
			_mouse_held = event.pressed
			if _mouse_held:
				_aim(event.position)
			else:
				clear_touch()
		elif event is InputEventMouseMotion and _mouse_held:
			_aim(event.position)
		else:
			return
		accept_event()

	func _aim(point: Vector2) -> void:
		direction = ((point - size * 0.5) / 30.0).limit_length(1.0)
		if direction.length_squared() < 0.025:
			direction = Vector2.ZERO
		queue_redraw()

	func clear_touch() -> void:
		_finger = -1
		_mouse_held = false
		direction = Vector2.ZERO
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, 39.0, Color("#152e38"), true, -1.0, true)
		draw_arc(center, 36.0, 0, TAU, 44, Color("#487883"), 2.0, true)
		for axis in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(center + axis * 29.0, center + axis * 33.0, Color("#a8c7b6"), 2.0, true)
		draw_circle(center + direction * 23.0, 12.0, Color("#9dc7ad"), true, -1.0, true)


class DepthButton extends Button:
	var held := false
	var _finger := -1

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _finger < 0:
				_finger = event.index
				held = true
			elif not event.pressed and event.index == _finger:
				clear_touch()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _finger < 0:
			held = event.pressed

	func clear_touch() -> void:
		_finger = -1
		held = false


