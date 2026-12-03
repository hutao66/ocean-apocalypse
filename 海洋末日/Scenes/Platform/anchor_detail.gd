extends RefCounted

const Geometry = preload("res://Scenes/Platform/platform_visuals.gd")
const DECK_LEVEL := 0.32
const STEEL := Color("#627378")
const FRAME := Color("#3a5b60")
const CHARCOAL := Color("#303b3e")
const WOOD := Color("#927858")
const DEEP_WOOD := Color("#725e48")
const BRASS := Color("#ad8449")
const ROPE := Color("#ac9a76")
const CANVAS_DARK := Color("#414a3a")
const CANVAS := Color("#809273")
const GREEN := Color("#5f874f")
const YOUNG_GREEN := Color("#819854")
const LEAF_DARK := Color("#3d684a")
const PALE_GRAIN := Color("#bea257")
const LIGHT_GRAIN := Color("#d2bb73")
const PLANT_NAMES := ["wheat", "greens", "potato"]


class CropDisplay extends Node3D:
	var variants: Dictionary = {}
	var _selected := ""
	var _growth := -1.0
	var _has_crop := false
	var _mature := false

	func set_crop(kind: String, growth: float) -> void:
		var fraction := clampf(growth, 0.0, 1.0)
		if kind == _selected and is_equal_approx(fraction, _growth):
			return
		_selected = kind
		_growth = fraction
		_has_crop = variants.has(kind)
		_mature = fraction >= 0.79
		for variety: String in variants:
			var plant: Node3D = variants[variety]
			plant.visible = variety == kind
			if plant.visible:
				plant.scale = Vector3(
					lerpf(0.50, 1.0, fraction),
					lerpf(0.20, 1.0, fraction),
					lerpf(0.50, 1.0, fraction)
				)
				var heads := plant.get_node("MatureTips") as Node3D
				heads.visible = _mature
		set_process(_has_crop)
		if not _has_crop:
			rotation.z = 0.0

	func _ready() -> void:
		set_process(_has_crop)

	func _process(delta: float) -> void:
		var wind := sin(float(Time.get_ticks_msec()) * 0.0017)
		rotation.z = lerpf(rotation.z, wind * 0.035, minf(delta * 4.2, 1.0))


class CanopyPanels extends Node3D:
	var fabric: ShaderMaterial
	var _clock := 0.0

	func _process(delta: float) -> void:
		_clock += delta
		fabric.set_shader_parameter("wind_phase", _clock)


static func create() -> Node3D:
	var root := Node3D.new()
	root.name = "AnchorVillageDetails"
	var deck := Node3D.new()
	deck.name = "DeckDecorations"
	deck.position.y = DECK_LEVEL
	root.add_child(deck)
	for side in [-1.0, 1.0]:
		_bollard(deck, Vector3(side * 2.24, 0.0, 1.82), 0.0)
		_bollard(deck, Vector3(1.59, 0.0, side * 2.33), PI * 0.5)
	_add_canopy(deck, Vector3(2.0, 0.0, -1.94))
	var crate_group := Geometry._pivot(deck, "TarredProvisionCrates", Vector3(2.14, 0, 1.95))
	_crate(crate_group, Vector3.ZERO, Vector3(0.35, 0.22, 0.31))
	_crate(crate_group, Vector3(-0.12, 0, 0.30), Vector3(0.24, 0.17, 0.16))
	return root


static func create_crops() -> Node3D:
	var crops := CropDisplay.new()
	crops.name = "CultivarDisplay"
	for kind: String in PLANT_NAMES:
		var model := create_crop(kind)
		model.visible = false
		crops.add_child(model)
		crops.variants[kind] = model
	return crops


static func create_crop(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = kind
	var tips := Geometry._pivot(root, "MatureTips", Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 206077
	match kind:
		"wheat":
			_add_wheat(root, tips, rng)
		"potato":
			_add_broadleaf_crops(root, tips, rng, true)
		"greens":
			_add_broadleaf_crops(root, tips, rng, false)
	return root


static func perimeter_section(cell: Vector2i, outward: Vector2i, open_berth: bool) -> Node3D:
	var rail := Node3D.new()
	rail.position = Vector3(cell.x, DECK_LEVEL, cell.y)
	var edge := Vector3(outward.x, 0, outward.y) * 0.45
	var span := Vector3(outward.y, 0, -outward.x) * 0.43
	if open_berth:
		_bollard(rail, edge + span * 0.8, atan2(outward.x, outward.y))
	else:
		_rail(rail, edge - span * 0.78, edge + span * 0.78)
	return rail


static func _rail(parent: Node3D, start: Vector3, finish: Vector3) -> void:
	for anchor in [start, finish]:
		Geometry._box(parent, Vector3(0.106, 0.027, 0.104), anchor + Vector3.UP * 0.022, CHARCOAL)
		Geometry._pipe(parent, anchor + Vector3.UP * 0.043, anchor + Vector3.UP * 0.49, 0.022, FRAME)
		Geometry._cylinder(parent, 0.023, 0.023, 0.049, anchor + Vector3.UP * 0.469, BRASS, 12)
	for height in [0.234, 0.467]:
		var lift := Vector3.UP * float(height)
		Geometry._pipe(parent, start + lift, finish + lift, 0.025 if height > 0.4 else 0.016, STEEL)


static func _bollard(parent: Node3D, at: Vector3, yaw: float) -> void:
	var tie := Geometry._pivot(parent, "MooringBollard", at)
	tie.rotation.y = yaw
	Geometry._box(tie, Vector3(0.20, 0.041, 0.15), Vector3.UP * 0.023, CHARCOAL)
	for end in [-1.0, 1.0]:
		var column := Vector3(end * 0.047, 0.104, 0)
		Geometry._cylinder(tie, 0.032, 0.036, 0.135, column, FRAME, 16)
		Geometry._cylinder(tie, 0.047, 0.043, 0.035, column + Vector3.UP * 0.076, BRASS, 16)
		Geometry._bolt(tie, Vector3(end * 0.077, 0.056, -0.054), 0.012)
	var length := PackedVector3Array()
	for bend in range(27):
		var loop := float(bend) / 26.0
		var angle := loop * TAU * 1.48
		length.append(Vector3(cos(angle) * 0.078, 0.057 + loop * 0.061, sin(angle) * 0.04))
	for point in range(length.size() - 1):
		Geometry._pipe(tie, length[point], length[point + 1], 0.010, ROPE)


static func _add_canopy(parent: Node3D, at: Vector3) -> void:
	var shelter := Geometry._pivot(parent, "CrewAwning", at)
	var low := 1.20
	var high := 1.31
	for x in [-0.36, 0.34]:
		for z in [-0.31, 0.30]:
			var top := Vector3(x, low if z > 0 else high, z)
			Geometry._pipe(shelter, Vector3(x, 0.0, z), top, 0.024, FRAME)
			Geometry._box(shelter, Vector3(0.088, 0.035, 0.085), Vector3(x, 0.04, z), CHARCOAL)
			Geometry._beam(shelter, top + Vector3.DOWN * 0.165, top + Vector3(-signf(x) * 0.123, 0, 0), 0.021, STEEL)
			Geometry._pipe(shelter, top, Vector3(x + signf(x) * 0.034, top.y + 0.007, z), 0.013, BRASS)
	for x in [-0.36, 0.34]:
		Geometry._pipe(shelter, Vector3(x, high, -0.31), Vector3(x, low, 0.30), 0.022, STEEL)
	for z in [-0.31, 0.30]:
		var height := high if z < 0 else low
		Geometry._pipe(shelter, Vector3(-0.36, height, z), Vector3(0.34, height, z), 0.022, STEEL)
	_add_fabric(shelter, low, high)
	var seat := Geometry._pivot(shelter, "CrewBench", Vector3(0.0, 0.0, -0.16))
	for leg in [-0.25, 0.26]:
		Geometry._box(seat, Vector3(0.065, 0.29, 0.064), Vector3(leg, 0.145, 0), FRAME)
		Geometry._box(seat, Vector3(0.055, 0.45, 0.068), Vector3(leg, 0.23, -0.11), FRAME)
	for board in [-0.080, 0.0, 0.08]:
		Geometry._box(seat, Vector3(0.64, 0.035, 0.072), Vector3(0, 0.313, board), WOOD)
	Geometry._box(seat, Vector3(0.64, 0.09, 0.036), Vector3(0, 0.477, -0.11), DEEP_WOOD)
	_crate(shelter, Vector3(0.22, 0, 0.145), Vector3(0.20, 0.14, 0.19))
	var flask := Geometry._cylinder(shelter, 0.026, 0.031, 0.104, Vector3(0.217, 0.215, 0.149), BRASS, 16)
	flask.rotation.z = -0.10


static func _add_fabric(parent: Node3D, low: float, high: float) -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float wind_phase = 0.0;
uniform vec3 canvas_color : source_color;
void vertex() {
	float relaxed = sin(UV.x * 3.141593) * sin(UV.y * 3.141593);
	VERTEX.y += relaxed * (sin(wind_phase * 1.8 + UV.x * 3.0 + UV.y * 1.9) * 0.018);
}
void fragment() {
	float seam = smoothstep(0.012, 0.025, abs(UV.x - 0.50));
	float warp = sin(UV.x * 460.0) * sin(UV.y * 422.0);
	ALBEDO = canvas_color * (0.91 + seam * 0.09 + warp * 0.027);
	ROUGHNESS = 0.93;
}
"""
	var fabric := CanopyPanels.new()
	fabric.name = "CanvasAwning"
	fabric.fabric = ShaderMaterial.new()
	fabric.fabric.shader = shader
	fabric.fabric.set_shader_parameter("canvas_color", CANVAS)
	parent.add_child(fabric)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const DIVISIONS := 12
	for row in range(DIVISIONS):
		for column in range(DIVISIONS):
			var a := Vector2(column, row) / DIVISIONS
			var b := a + Vector2(1, 0) / DIVISIONS
			var c := a + Vector2(1, 1) / DIVISIONS
			var d := a + Vector2(0, 1) / DIVISIONS
			for uv: Vector2 in [a, b, c, a, c, d]:
				var x := lerpf(-0.40, 0.38, uv.x)
				var z := lerpf(-0.34, 0.36, uv.y)
				var height := lerpf(high, low, uv.y) - sin(uv.x * PI) * sin(uv.y * PI) * 0.067
				surface.set_uv(uv)
				surface.add_vertex(Vector3(x, height, z))
	surface.generate_normals()
	var canvas := MeshInstance3D.new()
	canvas.mesh = surface.commit()
	canvas.material_override = fabric.fabric
	fabric.add_child(canvas)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.39
		Geometry._beam(parent, Vector3(x, high, -0.34), Vector3(x, low, 0.35), 0.026, CANVAS_DARK)


static func _crate(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var center := at + Vector3.UP * size.y * 0.50
	Geometry._box(parent, size, center, WOOD)
	for side in [-1.0, 1.0]:
		var support := Vector3(side * size.x * 0.43, 0, 0)
		Geometry._box(parent, Vector3(0.035, size.y + 0.018, size.z + 0.012), center + support, DEEP_WOOD)
		Geometry._bolt(parent, center + support + Vector3.UP * (size.y * 0.53), 0.010)
	for board in [-0.23, 0.23]:
		var from := center + Vector3(-size.x * 0.48, size.y * board, size.z * 0.502)
		Geometry._pipe(parent, from, from + Vector3.RIGHT * size.x * 0.96, 0.005, DEEP_WOOD)


static func _add_wheat(root: Node3D, tips: Node3D, rng: RandomNumberGenerator) -> void:
	for index in range(10):
		var at := Vector3(-0.24 + (index % 5) * 0.12 + rng.randf_range(-0.018, 0.018), 0.0, -0.073 + floorf(index / 5.0) * 0.143)
		var height := rng.randf_range(0.25, 0.37)
		var stem_top := at + Vector3(rng.randf_range(-0.03, 0.03), height, rng.randf_range(-0.018, 0.02))
		Geometry._pipe(root, at, stem_top, 0.005, YOUNG_GREEN)
		var leaf_base := at.lerp(stem_top, 0.47)
		_add_leaf(root, leaf_base, leaf_base + Vector3(-0.048, 0.056, 0.04), 0.012, GREEN)
		for pair in range(3):
			var up := float(pair) * 0.025
			for side in [-1.0, 1.0]:
				var grain_base := stem_top + Vector3(0, up, 0)
				var grain_tip := grain_base + Vector3(side * 0.021, 0.031, 0.006)
				Geometry._pipe(tips, grain_base, grain_tip, 0.008, PALE_GRAIN if pair < 2 else LIGHT_GRAIN)


static func _add_broadleaf_crops(root: Node3D, tips: Node3D, rng: RandomNumberGenerator, tuber: bool) -> void:
	for row in range(2):
		for index in range(4):
			var origin := Vector3(-0.22 + float(index) * 0.145, 0, -0.0675 + row * 0.135)
			var height := rng.randf_range(0.16, 0.24) if tuber else rng.randf_range(0.08, 0.145)
			var stalk := origin + Vector3.UP * height
			Geometry._pipe(root, origin, stalk, 0.007, LEAF_DARK)
			for petal in range(5):
				var angle := float(petal) * TAU / 5.0 + rng.randf_range(0.0, 0.32)
				var reach := rng.randf_range(0.046, 0.093)
				var offset := Vector3(cos(angle) * reach, rng.randf_range(0.032, 0.074), sin(angle) * reach)
				_add_leaf(root, stalk - Vector3.UP * offset.y * 0.65, stalk + offset, 0.021 if tuber else 0.030, GREEN if petal % 2 == 0 else YOUNG_GREEN)
			if tuber:
				Geometry._cylinder(tips, 0.014, 0.022, 0.019, stalk + Vector3.UP * 0.047, Color("#ae91b2"), 6)
			else:
				_add_leaf(tips, stalk, stalk + Vector3(-0.014, 0.061, 0.018), 0.029, LEAF_DARK)


static func _add_leaf(parent: Node3D, start: Vector3, tip: Vector3, width: float, color: Color) -> void:
	var length := tip - start
	var across := length.cross(Vector3.UP).normalized() * width
	var shoulder := start.lerp(tip, 0.44)
	var center := shoulder + Vector3.UP * width * 0.30
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in [
		start, center, shoulder + across,
		shoulder + across, center, tip,
		tip, center, shoulder - across,
		shoulder - across, center, start,
	]:
		surface.add_vertex(point)
	surface.generate_normals()
	var mesh := surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.92
	mesh.surface_set_material(0, material)
	var leaf := MeshInstance3D.new()
	leaf.mesh = mesh
	parent.add_child(leaf)
