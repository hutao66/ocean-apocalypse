extends CanvasLayer

signal finished

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const DURATION := 7.4

var _camera: Camera3D
var _destination := Transform3D.IDENTITY
var _destination_local := Transform3D.IDENTITY
var _zoom := 0.0
var _target := Vector3.ZERO
var _elapsed := 0.0
var _playing := false
var _veil: ColorRect
var _shade: TextureRect
var _title_card: VBoxContainer
var _skip_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 18
	var frame := Control.new()
	frame.name = "ArrivalFrame"
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.theme = UI.main_theme()

	_shade = TextureRect.new()
	var gradient := Gradient.new()
	var water_dark := UI.surface("water", 2).darkened(0.34)
	gradient.colors = PackedColorArray([Color(water_dark, 0.0), Color(water_dark, 0.23), Color(water_dark, 0.82)])
	gradient.offsets = PackedFloat32Array([0.24, 0.60, 1.0])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2.ZERO
	gradient_texture.fill_to = Vector2.DOWN
	_shade.texture = gradient_texture
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title_area := CenterContainer.new()
	title_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(title_area)
	title_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_area.set_anchor(SIDE_TOP, 0.61, true)
	title_area.set_anchor(SIDE_BOTTOM, 0.88, true)
	_title_card = VBoxContainer.new()
	_title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card.add_theme_constant_override("separation", 10)
	title_area.add_child(_title_card)

	var title := UI.label("海洋末日", 58, UI.ink("water"), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_card.add_child(title)

	var caption := UI.label("海堤失守后的几天里，撤离的人在深海锚地搭起了这座浮台。", 17, UI.ink("water"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.custom_minimum_size.x = 390.0
	_title_card.add_child(caption)

	_veil = ColorRect.new()
	_veil.color = water_dark
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_skip_button = UI.button("跳过开场 · Esc", false, false, "water")
	_skip_button.name = "SkipArrival"
	_skip_button.focus_mode = Control.FOCUS_ALL
	_skip_button.pressed.connect(skip)
	frame.add_child(_skip_button)
	_skip_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_button.offset_left = -158.0
	_skip_button.offset_right = -28.0
	_skip_button.offset_top = -61.0
	_skip_button.offset_bottom = -25.0

	hide()
	set_process(false)
	set_process_input(false)


func play(camera: Camera3D, destination: Transform3D, zoom: float) -> void:
	if _playing:
		return
	_camera = camera
	_destination = destination
	_destination_local = camera.transform if destination == camera.global_transform else _local_destination(camera, destination)
	_zoom = zoom
	var forward := -destination.basis.z
	var water_distance := -destination.origin.y / forward.y if forward.y < -0.001 else 15.0
	_target = destination.origin + forward * water_distance
	_elapsed = 0.0
	_playing = true
	show()
	_update_shot()
	_skip_button.grab_focus()
	set_process(true)
	set_process_input(true)


func skip() -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	set_process_input(false)
	if is_instance_valid(_camera):
		_camera.transform = _destination_local
		_camera.size = _zoom
	_skip_button.release_focus()
	hide()
	finished.emit()

func _local_destination(camera: Camera3D, destination: Transform3D) -> Transform3D:
	var parent := camera.get_parent_node_3d()
	return parent.global_transform.affine_inverse() * destination if parent != null and not camera.top_level else destination


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		skip()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION or not is_instance_valid(_camera):
		skip()
		return
	_update_shot()


func _update_shot() -> void:
	var travel := smoothstep(0.0, DURATION, _elapsed)
	var distance := 1.0 - travel
	var arrival_offset := _destination.origin - _target
	var look_point := _target + (_destination.basis.x * -17.5 + _destination.basis.z * -7.0) * distance * distance
	var eye := look_point + arrival_offset.rotated(Vector3.UP, -0.49 * distance) * (1.0 + distance * 1.08)
	_camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(look_point)
	_camera.size = _zoom * (1.0 + 1.16 * distance)
	_veil.modulate.a = 1.0 - smoothstep(0.0, 1.22, _elapsed)
	var title_fade := smoothstep(1.2, 2.45, _elapsed) * (1.0 - smoothstep(5.3, 6.85, _elapsed))
	_title_card.modulate.a = title_fade
	_shade.modulate.a = smoothstep(0.3, 1.75, _elapsed) * (1.0 - smoothstep(5.65, DURATION, _elapsed))
