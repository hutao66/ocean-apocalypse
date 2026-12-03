extends SubViewportContainer

const MODELS := {
	"xia_he": preload("res://Assets/Residents/xia_he.glb"),
	"qin_yan": preload("res://Assets/Residents/qin_yan.glb"),
	"yan_tao": preload("res://Assets/Residents/yan_tao.glb"),
	"zhu_hui": preload("res://Assets/Residents/zhu_hui.glb"),
	"mi_li": preload("res://Assets/Residents/mi_li.glb"),
	"lin_che": preload("res://Assets/Residents/lin_che.glb"),
}

var selected_id := ""

var _viewport: SubViewport
var _pivot: Node3D
var _portrait: Node3D


func _ready() -> void:
	stretch = true
	stretch_shrink = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(175, 171)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(252, 230)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var stage := Node3D.new()
	_viewport.add_child(stage)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#30454a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bad2cd")
	environment.ambient_light_energy = 0.70
	environment_node.environment = environment
	stage.add_child(environment_node)
	_light(stage, Vector3(-29, -41, 0), Color("#fff7ea"), 1.24)
	_light(stage, Vector3(-12, 121, 0), Color("#a0cfdb"), 1.12)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.84
	camera.position = Vector3(0.36, 1.16, 2.4)
	stage.add_child(camera)
	camera.look_at(Vector3(0, 0.925, 0))
	camera.make_current()
	_pivot = Node3D.new()
	stage.add_child(_pivot)
	resized.connect(_redraw)
	visibility_changed.connect(_redraw)


func show_contact(id: String) -> void:
	if selected_id == id:
		_redraw()
		return
	var scene: PackedScene = MODELS.get(id)
	if scene == null:
		return
	if is_instance_valid(_portrait):
		_portrait.free()
	selected_id = id
	_portrait = scene.instantiate() as Node3D
	_pivot.add_child(_portrait)
	_redraw()


func _redraw() -> void:
	if _viewport != null and is_visible_in_tree():
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _light(stage: Node3D, orientation: Vector3, tint: Color, strength: float) -> void:
	var source := DirectionalLight3D.new()
	source.rotation_degrees = orientation
	source.light_color = tint
	source.light_energy = strength
	stage.add_child(source)
