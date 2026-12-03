extends PanelContainer

signal revival_blueprint_requested
const UI := preload("res://Scenes/Interface/ship_ui.gd")
const MANIFEST := "res://Assets/Companions/manifest.json"
const INSPECTION_FOLDER := "桌面伙伴检视"
const FAMILY := "companions"
const GROUPS := {
	"dinosaur": "恐龙",
	"marine": "现代海兽",
	"marine_reptile": "海生爬行动物",
	"pterosaur": "翼龙",
}

var _species: Array = []
var _visible_species: Array = []
var _group: OptionButton
var _catalog: ItemList
var _preview: SubViewportContainer
var _stage: SubViewport
var _turntable: Node3D
var _camera: Camera3D
var _subject: Node3D
var _title: Label
var _details: Label
var _message: Label
var _harness: CheckButton
var _beacon: CheckButton
var _dragging := false
var _zoom := 2.6
var _inspection_directory := ""
var _inspection_species: Dictionary = {}
var _inspection_cached_id := ""
var _inspection_cached_scene: PackedScene


func _ready() -> void:
	theme = UI.main_theme()
	add_theme_stylebox_override("panel", UI.plaque(FAMILY, 18, 14))
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 11)
	add_child(frame)
	var header := HBoxContainer.new()
	frame.add_child(header)
	var heading := UI.label("伙伴图鉴与装具台", 29, UI.ink(FAMILY), true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var revival := UI.button("复育舱蓝图", false, true, FAMILY)
	UI.label_button(revival, "build")
	revival.pressed.connect(revival_blueprint_requested.emit)
	header.add_child(revival)
	var close := UI.button("返回甲板", false, false, FAMILY)
	close.pressed.connect(hide)
	header.add_child(close)
	visibility_changed.connect(func():
		if not visible:
			_dragging = false
	)

	var bench := HBoxContainer.new()
	bench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bench.add_theme_constant_override("separation", 16)
	frame.add_child(bench)
	var index := VBoxContainer.new()
	index.custom_minimum_size.x = 205
	index.add_theme_constant_override("separation", 8)
	bench.add_child(index)
	_group = OptionButton.new()
	UI.skin_button(_group, true, false, FAMILY)
	_group.add_icon_item(UI.icon("partner"), "所有物种")
	_group.set_item_metadata(0, "")
	for group_id: String in GROUPS:
		_group.add_icon_item(UI.icon("build" if group_id in ["dinosaur", "pterosaur"] else "partner"), GROUPS[group_id])
		_group.set_item_metadata(_group.item_count - 1, group_id)
	_group.item_selected.connect(_filter)
	index.add_child(_group)
	_catalog = ItemList.new()
	_catalog.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalog.add_theme_constant_override("v_separation", 7)
	_catalog.fixed_icon_size = Vector2i(17, 17)
	_catalog.add_theme_stylebox_override("panel", UI.plate_for(FAMILY, 15, 9, 7, 2))
	_catalog.add_theme_stylebox_override("selected", UI.plate_for(FAMILY, 10, 4, 3, 1))
	_catalog.add_theme_stylebox_override("selected_focus", UI.plate_for(FAMILY, 10, 4, 3, 1))
	_catalog.add_theme_color_override("font_color", UI.ink(FAMILY))
	_catalog.item_selected.connect(_select)
	index.add_child(_catalog)

	var display := VBoxContainer.new()
	display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display.add_theme_constant_override("separation", 8)
	bench.add_child(display)
	var placard := HBoxContainer.new()
	display.add_child(placard)
	_title = UI.label("", 22, UI.IVORY, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	placard.add_child(_title)
	_details = UI.label("", 13, UI.accent(FAMILY))
	placard.add_child(_details)
	_create_preview(display)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 14)
	display.add_child(tools)
	_message = UI.label("拖动转台，滚轮缩放", 14, UI.ink(FAMILY))
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(_message)
	_harness = _gear_switch(tools, "试穿背带")
	_beacon = _gear_switch(tools, "试装航标")
	hide()


func _gear_switch(parent: HBoxContainer, caption: String) -> CheckButton:
	var control := CheckButton.new()
	control.text = caption
	UI.label_button(control, "gear")
	control.add_theme_color_override("font_color", UI.ink(FAMILY))
	control.toggled.connect(_set_equipment)
	parent.add_child(control)
	return control


func open() -> void:
	species_entries()
	if _inspection_directory.is_empty():
		_find_inspection_assets()
	show()
	if _subject == null:
		_filter(_group.selected)


func species_entries() -> Array:
	if _species.is_empty() and FileAccess.file_exists(MANIFEST):
		var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if payload is Dictionary and payload.get("species") is Array:
			_species = payload["species"]
	return _species


func _filter(option: int) -> void:
	var selected_group: String = _group.get_item_metadata(option)
	_visible_species.clear()
	_catalog.clear()
	for item: Dictionary in _species:
		if selected_group.is_empty() or item.get("group") == selected_group:
			_visible_species.append(item)
			_catalog.add_item(str(item["name"]), UI.icon("partner" if item["group"] == "marine" else "pin"))
	if _visible_species.is_empty():
		_clear_model()
		_title.text = "当前分类暂无展品"
		_details.text = ""
		return
	_catalog.select(0)
	_select(0)


func _clear_model() -> void:
	if is_instance_valid(_subject):
		_turntable.remove_child(_subject)
		_subject.queue_free()
		_subject = null
	for control in [_harness, _beacon]:
		control.disabled = true
		control.set_pressed_no_signal(false)


func _select(index: int) -> void:
	_clear_model()
	var item: Dictionary = _visible_species[index]
	_title.text = "%s  ·  %s" % [item["name"], item["scientific"]]
	_details.text = "%s · %s m" % [GROUPS.get(item["group"], "伙伴"), item["length_m"]]
	var path: String = item.get("path", "")
	var mesh_scene := _load_inspection_scene(item["id"])
	var inspecting := mesh_scene != null
	if not inspecting and not path.is_empty() and ResourceLoader.exists(path):
		mesh_scene = load(path) as PackedScene
	if mesh_scene == null:
		_message.text = "等待导入具有可核验授权的模型"
		return
	_subject = mesh_scene.instantiate() as Node3D
	_turntable.add_child(_subject)
	var bounds := _bounds(_subject, Transform3D.IDENTITY)
	if bounds.size.length_squared() > 0.001:
		var scale_factor := 2.1 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		_subject.position = -bounds.get_center() * scale_factor
		_subject.scale = Vector3.ONE * scale_factor
	_turntable.rotation.y = -0.42 if item["id"] == "triceratops" else 0.19
	_zoom = 1.85 if item["id"] == "triceratops" else 2.6
	_camera.size = _zoom
	var triangles := int(item["rendered_triangles"])
	if inspecting:
		triangles = int(_inspection_species[item["id"]]["rendered_triangles"])
	var quality := "桌面细节   ·   " if inspecting else ""
	_message.text = "%s%d 三角面   ·   拖动旋转，滚轮缩放" % [quality, triangles]
	_harness.disabled = _subject.find_child("WearableHarness", true, false) == null
	_beacon.disabled = _subject.find_child("WearableBeacon", true, false) == null
	_set_equipment(false)
	var player := _subject.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		var clip := &"Swim" if player.has_animation(&"Swim") else &"Idle"
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip)


func _find_inspection_assets() -> void:
	if not OS.has_feature("windows") or "--touch-ui" in OS.get_cmdline_user_args():
		return
	if RenderingServer.get_current_rendering_method() == "mobile":
		return
	var project_directory := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var bases := [project_directory.get_base_dir(), OS.get_executable_path().get_base_dir()]
	for base: String in bases:
		var candidate := base.path_join(INSPECTION_FOLDER)
		var manifest_path := candidate.path_join("manifest.json")
		if not FileAccess.file_exists(manifest_path):
			continue
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
		if not (manifest is Dictionary and manifest.get("schema") == 1 and manifest.get("species") is Array):
			continue
		for entry: Variant in manifest["species"]:
			if entry is Dictionary and entry.get("id") is String and int(entry.get("anatomy_triangles", 0)) >= 100000:
				_inspection_species[entry["id"]] = entry
		if not _inspection_species.is_empty():
			_inspection_directory = candidate
			return


func _load_inspection_scene(id: String) -> PackedScene:
	if not _inspection_species.has(id):
		return null
	if id == _inspection_cached_id:
		return _inspection_cached_scene
	_inspection_cached_id = ""
	_inspection_cached_scene = null
	var path := _inspection_directory.path_join(id + ".glb")
	if not FileAccess.file_exists(path):
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	var model := document.generate_scene(state, 30.0, false, false)
	if model == null:
		return null
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in range(instance.mesh.get_surface_count()):
			var material := instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if material != null and (instance.mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0:
				material.vertex_color_use_as_albedo = true
	var scene := PackedScene.new()
	var packed := scene.pack(model)
	model.free()
	if packed != OK:
		return null
	_inspection_cached_id = id
	_inspection_cached_scene = scene
	return scene


func _set_equipment(_enabled: bool) -> void:
	if not is_instance_valid(_subject):
		return
	for entry in [
		["WearableHarness", _harness.button_pressed],
		["WearableHousing", _harness.button_pressed],
		["WearableBuckles", _harness.button_pressed],
		["WearableBeacon", _beacon.button_pressed],
	]:
		var gear := _subject.find_child(entry[0], true, false) as Node3D
		if gear != null:
			gear.visible = entry[1]


func _bounds(node: Node3D, parent: Transform3D) -> AABB:
	var bounds := AABB()
	var transform := parent * node.transform
	if node is MeshInstance3D:
		bounds = transform * node.get_aabb()
	for child: Node in node.get_children():
		if child is Node3D and not child.name.begins_with("Wearable"):
			var size_box := _bounds(child, transform)
			if size_box.size.length_squared() > 0.0:
				bounds = size_box if bounds.size.length_squared() == 0.0 else bounds.merge(size_box)
	return bounds


func _create_preview(parent: Control) -> void:
	_preview = SubViewportContainer.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.stretch = true
	_preview.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview.gui_input.connect(_preview_input)
	parent.add_child(_preview)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_preview.add_child(_stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#222e3b")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#a9bfd8")
	world.environment.ambient_light_energy = 0.30
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_stage.add_child(world)
	_turntable = Node3D.new()
	_stage.add_child(_turntable)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = _zoom
	_camera.position = Vector3(1.2, 1.30, 4.8)
	_stage.add_child(_camera)
	_camera.look_at(Vector3.ZERO)
	_camera.make_current()
	for spec in [[Vector3(3, 5, 2), Color("#ffe1bd"), 0.83], [Vector3(-2, 3, -4), Color("#9bcfee"), 0.55]]:
		var lamp := DirectionalLight3D.new()
		lamp.light_color = spec[1]
		lamp.light_energy = spec[2]
		lamp.position = spec[0]
		_stage.add_child(lamp)
		lamp.look_at(Vector3.ZERO)


func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_zoom = clampf(_zoom * (0.89 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.12), 1.2, 6.0)
					_camera.size = _zoom
	elif event is InputEventMouseMotion and _dragging:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_dragging = false
			return
		_turntable.rotate_y(event.relative.x * 0.013)
