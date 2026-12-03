extends RefCounted

const G := preload("res://Scenes/Platform/platform_visuals.gd")
const IRON := Color("#39464a")
const FRAME := Color("#477778")
const STEEL := Color("#838e90")
const IVORY := Color("#c7beb0")
const COPPER := Color("#a98964")
const AMBER := Color("#c49143")
const BLUE := Color("#527f91")
const GLASS := Color("#294955")
const WOOD := Color("#a58c6e")
const RUBBER := Color("#343d3c")


static func populate(model: Node3D, mount: Node3D, size: Vector2, id: String) -> void:
	match id:
		"expedition_dock":
			_dock(mount, size)
		"trade_port":
			_trade_port(mount, size)
		"survey_boat", "survey_cutter":
			_boat(mount, size, id == "survey_cutter")
		"dive_rig":
			_dive_rig(mount)
		"survey_submarine":
			_submarine(mount)
		"polymer_recovery_bench":
			_seal_press(model, mount)


static func _dock(root: Node3D, size: Vector2) -> void:
	var edge := size.y * 0.40
	G._box(root, Vector3(size.x * 0.91, 0.13, size.y * 0.82), Vector3(0, 0.075, 0), IRON)
	for plank in range(12):
		var z := lerpf(-edge, edge, float(plank) / 11.0)
		G._box(root, Vector3(1.64, 0.034, 0.118), Vector3(0, 0.154, z), WOOD.lightened(0.035 * (plank % 3)))
	for x: float in [-0.82, 0.82]:
		G._pipe(root, Vector3(x, 0.09, -edge), Vector3(x, 0.09, edge), 0.055, RUBBER)
		for z: float in [-0.71, -0.02, 0.72]:
			G._cylinder(root, 0.037, 0.045, 0.34, Vector3(x, 0.32, z), STEEL, 14)
			G._cylinder(root, 0.055, 0.055, 0.026, Vector3(x, 0.50, z), COPPER, 14)
		G._pipe(root, Vector3(x, 0.45, -0.69), Vector3(x, 0.45, -0.02), 0.023, STEEL)
	G._box(root, Vector3(0.59, 0.04, 0.13), Vector3(0, 0.18, 0.76), AMBER)
	for x: float in [-0.45, 0.45]:
		G._box(root, Vector3(0.24, 0.15, 0.14), Vector3(x, 0.237, -0.52), FRAME)
		G._pipe(root, Vector3(x - 0.095, 0.35, -0.52), Vector3(x + 0.095, 0.35, -0.52), 0.02, COPPER)
	G._pipe(root, Vector3(-0.72, 0.16, -0.61), Vector3(-0.72, 1.13, -0.61), 0.028, STEEL)
	G._cylinder(root, 0.056, 0.056, 0.07, Vector3(-0.72, 1.12, -0.61), AMBER, 14)
	var flag := G._box(root, Vector3(0.25, 0.14, 0.011), Vector3(-0.59, 0.94, -0.61), AMBER)
	flag.rotation.z = -0.14


static func _trade_port(root: Node3D, size: Vector2) -> void:
	_dock(root, size)
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.61, 0.12]:
			G._box(root, Vector3(0.06, 0.92, 0.06), Vector3(x, 0.63, z), IRON)
		G._box(root, Vector3(0.11, 0.08, 0.76), Vector3(x, 1.09, -0.25), STEEL)
	for index in range(7):
		var roof_panel := G._box(root, Vector3(0.21, 0.026, 0.88), Vector3(-0.60 + 0.20 * index, 1.15, -0.26), BLUE)
		roof_panel.rotation.x = 0.11
	for origin: Vector3 in [Vector3(-0.39, 0.27, -0.4), Vector3(0.42, 0.27, -0.4), Vector3(0.37, 0.27, 0.12)]:
		G._box(root, Vector3(0.33, 0.21, 0.29), origin, WOOD)
		for x: float in [-0.11, 0.11]:
			G._box(root, Vector3(0.038, 0.216, 0.297), origin + Vector3(x, 0, 0), IRON)
		G._box(root, Vector3(0.121, 0.068, 0.012), origin + Vector3(0.02, 0.022, 0.149), IVORY)
	G._box(root, Vector3(0.40, 0.16, 0.28), Vector3(-0.31, 0.25, 0.31), IRON)
	G._box(root, Vector3(0.43, 0.032, 0.31), Vector3(-0.31, 0.347, 0.31), STEEL)


static func _boat(root: Node3D, size: Vector2, cutter: bool) -> void:
	var half_width := size.x * 0.40
	var half_length := size.y * 0.45
	var rail_y := 0.47 if cutter else 0.35
	var lower_y := 0.14
	var stations: Array[Vector2] = [
		Vector2(0.018, -1.00), Vector2(0.52, -0.78), Vector2(0.91, -0.42), Vector2(1.0, 0.02),
		Vector2(0.93, 0.58), Vector2(0.80, 0.91),
	]
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull_material := StandardMaterial3D.new()
	hull_material.vertex_color_use_as_albedo = true
	hull_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	hull_material.roughness = 0.65
	hull.set_material(hull_material)
	var inner_height := lower_y + 0.047
	for index in range(stations.size() - 1):
		var start := stations[index]
		var end := stations[index + 1]
		for side: float in [-1.0, 1.0]:
			var upper_a := _hull_point(start, half_width, half_length, rail_y, side)
			var upper_b := _hull_point(end, half_width, half_length, rail_y, side)
			var boot_a := _hull_point(start, half_width * 0.91, half_length, rail_y - 0.085, side)
			var boot_b := _hull_point(end, half_width * 0.91, half_length, rail_y - 0.085, side)
			var keel_a := _hull_point(start, half_width * 0.62, half_length * 0.94, lower_y, side)
			var keel_b := _hull_point(end, half_width * 0.62, half_length * 0.94, lower_y, side)
			var inside_a := Vector3(keel_a.x, inner_height, keel_a.z)
			var inside_b := Vector3(keel_b.x, inner_height, keel_b.z)
			_quad(hull, upper_a, upper_b, boot_b, boot_a, IVORY)
			_quad(hull, boot_a, boot_b, keel_b, keel_a, BLUE if cutter else FRAME)
			_quad(hull, inside_a, inside_b, upper_b, upper_a, IRON)
			G._pipe(root, upper_a, upper_b, 0.022, RUBBER)
		var floor_a := _hull_point(start, half_width * 0.62, half_length * 0.94, inner_height, 1.0)
		var floor_b := _hull_point(end, half_width * 0.62, half_length * 0.94, inner_height, 1.0)
		_quad(hull, floor_a, floor_b, Vector3(-floor_b.x, floor_b.y, floor_b.z), Vector3(-floor_a.x, floor_a.y, floor_a.z), WOOD)
	for station: Vector2 in [stations.front(), stations.back()]:
		var upper := _hull_point(station, half_width, half_length, rail_y, 1.0)
		var keel := _hull_point(station, half_width * 0.62, half_length * 0.94, lower_y, 1.0)
		_quad(hull, upper, Vector3(-upper.x, upper.y, upper.z), Vector3(-keel.x, keel.y, keel.z), keel, BLUE if cutter else FRAME)
		G._pipe(root, upper, Vector3(-upper.x, upper.y, upper.z), 0.021, RUBBER)
	hull.generate_normals()
	var skin := MeshInstance3D.new()
	skin.mesh = hull.commit()
	root.add_child(skin)
	for side: float in [-1.0, 1.0]:
		G._box(root, Vector3(half_width * 0.40, 0.065, half_length * 1.35), Vector3(side * half_width * 0.57, 0.106, 0.041), RUBBER)
	if cutter:
		_cutter_cabin(root, half_width)
	else:
		for z: float in [-0.26, 0.18, 0.49]:
			G._box(root, Vector3(half_width * 1.45, 0.047, 0.14), Vector3(0, 0.30, z), WOOD.lightened(0.12))
		G._pipe(root, Vector3(-0.28, 0.37, -0.45), Vector3(0.23, 0.38, 0.52), 0.015, WOOD)
		G._box(root, Vector3(0.17, 0.057, 0.33), Vector3(0.18, 0.38, 0.44), WOOD)
	G._box(root, Vector3(0.19, 0.21, 0.19), Vector3(0, rail_y + 0.015, half_length * 0.88), IRON)
	G._box(root, Vector3(0.18, 0.04, 0.14), Vector3(0, rail_y + 0.12, half_length * 0.88), AMBER)


static func _hull_point(station: Vector2, half_width: float, half_length: float, y: float, side: float) -> Vector3:
	return Vector3(side * station.x * half_width, y, station.y * half_length)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	for vertex: Vector3 in [a, b, c, a, c, d]:
		surface.set_color(tint)
		surface.add_vertex(vertex)


static func _cutter_cabin(root: Node3D, beam: float) -> void:
	G._box(root, Vector3(beam * 1.27, 0.27, 0.55), Vector3(0, 0.49, -0.21), IVORY)
	G._box(root, Vector3(beam * 1.07, 0.177, 0.49), Vector3(0, 0.712, -0.25), GLASS)
	for x: float in [-0.31, 0.0, 0.31]:
		G._box(root, Vector3(0.037, 0.19, 0.51), Vector3(x, 0.713, -0.25), IVORY)
	G._box(root, Vector3(beam * 1.37, 0.052, 0.60), Vector3(0, 0.823, -0.25), BLUE)
	G._pipe(root, Vector3(0, 0.85, -0.20), Vector3(0, 1.23, -0.20), 0.023, STEEL)
	G._pipe(root, Vector3(-0.23, 1.13, -0.20), Vector3(0.23, 1.13, -0.20), 0.018, STEEL)
	G._cylinder(root, 0.055, 0.055, 0.051, Vector3(0, 1.24, -0.20), AMBER, 14)
	for side: float in [-1.0, 1.0]:
		G._pipe(root, Vector3(side * 0.56, 0.66, 0.14), Vector3(side * 0.50, 0.66, 0.96), 0.017, STEEL)
		for z: float in [0.14, 0.55, 0.96]:
			G._pipe(root, Vector3(side * 0.53, 0.46, z), Vector3(side * 0.53, 0.66, z), 0.017, STEEL)


static func _dive_rig(root: Node3D) -> void:
	G._box(root, Vector3(0.86, 0.09, 1.68), Vector3(0, 0.056, 0), IRON)
	G._box(root, Vector3(0.52, 0.30, 0.54), Vector3(0.0, 0.24, 0.40), FRAME)
	for x: float in [-0.21, 0.21]:
		G._cylinder(root, 0.105, 0.11, 0.63, Vector3(x, 0.42, -0.42), AMBER, 24)
		G._cylinder(root, 0.053, 0.075, 0.095, Vector3(x, 0.77, -0.42), STEEL, 16)
		for y: float in [0.23, 0.60]:
			G._cylinder(root, 0.116, 0.116, 0.036, Vector3(x, y, -0.42), IRON, 24)
		G._pipe(root, Vector3(x, 0.81, -0.42), Vector3(x, 0.79, 0.11), 0.019, COPPER)
	G._pipe(root, Vector3(-0.24, 0.79, 0.11), Vector3(0.24, 0.79, 0.11), 0.034, COPPER)
	for x: float in [-0.16, 0.16]:
		var gauge := G._cylinder(root, 0.081, 0.081, 0.056, Vector3(x, 0.76, 0.15), STEEL, 20)
		gauge.rotation.x = PI * 0.5
		var face := G._cylinder(root, 0.066, 0.066, 0.009, Vector3(x, 0.76, 0.182), IVORY, 20)
		face.rotation.x = PI * 0.5
		G._pipe(root, Vector3(x, 0.76, 0.189), Vector3(x + 0.027, 0.79, 0.189), 0.008, IRON)
	for wrap in range(4):
		var coil := TorusMesh.new()
		coil.inner_radius = 0.142
		coil.outer_radius = 0.177
		coil.rings = 20
		coil.ring_segments = 8
		var loop := G._mesh(root, coil, Vector3(0, 0.44 + wrap * 0.04, 0.47), RUBBER)
		loop.rotation.x = 0.11 * (wrap % 2)


static func _submarine(root: Node3D) -> void:
	const CENTER_Y := 0.46
	for x: float in [-0.51, 0.51]:
		G._box(root, Vector3(0.13, 0.076, 2.32), Vector3(x, 0.07, 0), IRON)
		for z: float in [-0.64, 0.64]:
			G._pipe(root, Vector3(x, 0.08, z), Vector3(x * 0.58, 0.27, z), 0.055, STEEL)
	var main := G._cylinder(root, 0.43, 0.43, 1.48, Vector3(0, CENTER_Y, 0.05), AMBER, 36)
	main.rotation.x = PI * 0.5
	_ellipsoid(root, Vector3(0.86, 0.86, 0.84), Vector3(0, CENTER_Y, -0.68), AMBER)
	_ellipsoid(root, Vector3(0.86, 0.86, 0.74), Vector3(0, CENTER_Y, 0.78), AMBER)
	_ellipsoid(root, Vector3(0.43, 0.43, 0.26), Vector3(0, CENTER_Y, -1.04), STEEL)
	_ellipsoid(root, Vector3(0.35, 0.35, 0.22), Vector3(0, CENTER_Y, -1.10), GLASS)
	for z: float in [-0.57, 0.64]:
		var band := G._cylinder(root, 0.435, 0.435, 0.06, Vector3(0, CENTER_Y, z), STEEL, 32)
		band.rotation.x = PI * 0.5
		for stud in range(10):
			var angle := TAU * float(stud) / 10.0
			_ellipsoid(root, Vector3.ONE * 0.038, Vector3(cos(angle) * 0.438, CENTER_Y + sin(angle) * 0.438, z), IVORY)
	G._cylinder(root, 0.142, 0.188, 0.09, Vector3(0, 0.90, -0.07), IRON, 22)
	G._cylinder(root, 0.144, 0.144, 0.035, Vector3(0, 0.963, -0.07), STEEL, 22)
	G._pipe(root, Vector3(0.11, 0.89, 0.44), Vector3(0.11, 1.21, 0.44), 0.022, STEEL)
	G._pipe(root, Vector3(0.11, 1.21, 0.44), Vector3(0.11, 1.21, 0.27), 0.022, STEEL)
	for x: float in [-0.57, 0.57]:
		var thruster := G._cylinder(root, 0.137, 0.135, 0.39, Vector3(x, CENTER_Y, 0.34), FRAME, 26)
		thruster.rotation.x = PI * 0.5
		var grill := G._cylinder(root, 0.103, 0.103, 0.018, Vector3(x, CENTER_Y, 0.545), IRON, 24)
		grill.rotation.x = PI * 0.5
		for at: float in [-0.052, 0.0, 0.052]:
			G._pipe(root, Vector3(x - 0.083, CENTER_Y + at, 0.56), Vector3(x + 0.083, CENTER_Y + at, 0.56), 0.009, STEEL)
		G._box(root, Vector3(0.22, 0.06, 0.32), Vector3(x * 0.72, CENTER_Y, 0.30), IRON)
		_ellipsoid(root, Vector3(0.105, 0.105, 0.09), Vector3(x * 0.63, CENTER_Y + 0.15, -0.85), IVORY)


static func _ellipsoid(root: Node3D, span: Vector3, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 28
	mesh.rings = 14
	var instance := G._mesh(root, mesh, at, color)
	instance.scale = span


static func _seal_press(model: Node3D, root: Node3D) -> void:
	G._box(root, Vector3(1.76, 0.09, 0.82), Vector3(0, 0.072, 0), IRON)
	G._box(root, Vector3(1.54, 0.105, 0.66), Vector3(0, 0.31, 0), FRAME)
	G._box(root, Vector3(1.54, 0.047, 0.65), Vector3(0, 0.38, 0), STEEL)
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.25, 0.25]:
			G._box(root, Vector3(0.08, 0.31, 0.08), Vector3(x, 0.26, z), IRON)
			G._bolt(root, Vector3(x, 0.421, z), 0.019)
	for x: float in [-0.42, 0.05]:
		G._box(root, Vector3(0.088, 0.50, 0.18), Vector3(x, 0.61, -0.20), FRAME)
	G._box(root, Vector3(0.58, 0.13, 0.47), Vector3(-0.19, 0.87, -0.015), AMBER)
	var ram := G._cylinder(root, 0.058, 0.058, 0.33, Vector3(-0.19, 0.65, 0.02), STEEL, 20)
	G._cylinder(ram, 0.142, 0.142, 0.072, Vector3(0, -0.16, 0), IRON, 24)
	model.oscillate(ram, Vector3.DOWN, 0.12)
	G._cylinder(root, 0.148, 0.148, 0.056, Vector3(-0.19, 0.43, 0.02), RUBBER, 24)
	G._box(root, Vector3(0.38, 0.052, 0.33), Vector3(0.47, 0.435, 0.045), IRON)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.081
	ring.outer_radius = 0.132
	ring.rings = 24
	ring.ring_segments = 10
	G._mesh(root, ring, Vector3(0.47, 0.491, 0.045), AMBER)
	_ellipsoid(root, Vector3.ONE * 0.054, Vector3(0.164, 0.43, 0.25), FRAME)
