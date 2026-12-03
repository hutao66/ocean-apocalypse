extends RefCounted

const G = preload("res://Scenes/Platform/platform_visuals.gd")
const FRAME := Color("#536d62")
const RIB := Color("#74877f")
const FLOAT := Color("#476977")
const WALKWAY := Color("#8c7961")
const PIPES := Color("#82aca4")
const EARTH := Color("#624b3c")
const FURROW := Color("#473830")
const GLASS := Color(0.47, 0.73, 0.67, 0.19)


static func build(root: Node3D, equipment_id: String, footprint: Vector2i, mode: String = "deck") -> Node3D:
	var farm := Node3D.new()
	farm.name = "FarmAssembly"
	root.add_child(farm)
	var width := maxf(1.0, float(footprint.x) - 0.15)
	var depth := maxf(1.0, float(footprint.y) - 0.15)
	var span := Vector2(width, depth)
	var greenhouse := equipment_id == "greenhouse"
	var floating_farm := equipment_id == "floating_farm"
	if floating_farm:
		_platform(farm, span, mode == "floating")
	elif greenhouse:
		G._box(farm, Vector3(width, 0.11, depth), Vector3(0.0, 0.065, 0.0), FRAME)
	var rows := Node3D.new()
	rows.name = "CropRows"
	farm.add_child(rows)
	if equipment_id == "rice_paddy":
		_paddy(farm, rows, span)
		return root
	var is_large := greenhouse or floating_farm
	var bed_width := width * (0.35 if is_large else 0.90)
	var bed_length := depth * (0.73 if greenhouse else 0.79)
	var row_positions := [-width * 0.24, width * 0.24] if is_large else [0.0]
	for x: float in row_positions:
		_raised_bed(farm, rows, Vector3(x, 0.12, -0.04), Vector2(bed_width, bed_length))
	if is_large:
		G._box(farm, Vector3(width * 0.11, 0.048, depth * 0.86), Vector3(0.0, 0.15, 0.0), WALKWAY)
		G._pipe(farm, Vector3(width * -0.40, 0.28, -depth * 0.43), Vector3(width * 0.40, 0.28, -depth * 0.43), 0.026, PIPES)
	if greenhouse:
		_greenhouse(farm, span)
	elif floating_farm:
		_guardrails(farm, span)
	return root


static func install_imported_crops(root: Node3D, equipment: String, footprint: Vector2i) -> bool:
	var farm := root.find_child("FarmAssembly", true, false) as Node3D
	if farm == null:
		return false
	var crops := farm.get_node_or_null("CropRows") as Node3D
	if crops == null:
		return false
	if equipment in ["mushroom_cellar", "tree_planter"]:
		crops.hide()
		return true
	var water := farm.get_node_or_null("PaddyWater") as MeshInstance3D
	if water != null:
		water.hide()
		_rice_shoots(crops)
		return true
	var twin := equipment in ["floating_farm", "greenhouse"]
	var centers := [-footprint.x * 0.235, footprint.x * 0.235] if twin else [0.0]
	for center: float in centers:
		for row in range(3):
			for column in range(5):
				var x := center + (row - 1) * float(footprint.x) * (0.09 if twin else 0.21)
				var z := (column - 2) * float(footprint.y) * 0.14
				var shoot := Node3D.new()
				shoot.position = Vector3(x, 0.19, z)
				crops.add_child(shoot)
				for leaf in range(3):
					var blade := G._box(shoot, Vector3(0.026, 0.12, 0.055), Vector3(0, 0.071, 0), RIB)
					blade.rotation = Vector3(0.28, float(leaf) * TAU / 3.0, float(leaf - 1) * 0.31)
	crops.hide()
	return true


static func update(root: Node3D, plot: Dictionary) -> void:
	var farm := root.find_child("FarmAssembly", true, false) as Node3D
	if farm == null or plot.is_empty():
		return
	var crop: String = plot.get("crop", "")
	var growth: float = plot.get("growth", 0.0)
	var standing: int = plot.get("standing_water", 0)
	var signature := [crop, roundi(growth * 40.0), plot.get("vents_open", false), plot.get("oxygen_state", "off"), standing]
	if farm.get_meta("reading", []) == signature:
		return
	farm.set_meta("reading", signature)
	var shoots := farm.get_node("CropRows") as Node3D
	shoots.visible = not crop.is_empty()
	if plot.get("equipment") in ["mushroom_cellar", "tree_planter"]:
		for shoot: Node3D in shoots.get_children():
			shoot.scale = Vector3.ONE * lerpf(0.15, 1.0, growth)
		return
	var color := Color("#83a354")
	match crop:
		"wheat": color = Color("#93a969").lerp(Color("#d7b875"), pow(growth, 2.0))
		"potato": color = Color("#677f41")
		"greens": color = Color("#7ba958")
		"rice": color = Color("#6ec55e").lerp(Color("#e5c778"), pow(growth, 3.0))
	var foliage := StandardMaterial3D.new()
	foliage.albedo_color = color
	foliage.roughness = 0.88
	for sprout: Node3D in shoots.get_children():
		sprout.scale.y = lerpf(0.20, 1.0, growth)
		for leaf: MeshInstance3D in sprout.get_children():
			leaf.material_override = foliage
	var surface := farm.get_node_or_null("PaddyWater") as MeshInstance3D
	if surface != null:
		surface.visible = standing > 0
		surface.position.y = 0.145 + float(standing) * 0.012
	var vent := farm.get_node_or_null("RoofVent") as Node3D
	if vent != null:
		vent.rotation.z = 0.76 if plot.get("vents_open", false) else 0.0
	var lamp := farm.get_node_or_null("AerationLamp") as MeshInstance3D
	if lamp == null and farm.has_node("AerationLamp"):
		var parts := farm.get_node("AerationLamp").find_children("*", "MeshInstance3D", true, false)
		if not parts.is_empty():
			lamp = parts[0]
	if lamp != null:
		var state: String = plot.get("oxygen_state", "off")
		var light_color: Color = {"flowing": Color("#8eddbc"), "empty": Color("#e5a96e"), "standby": Color("#668989")}.get(state, Color("#3c5250"))
		var lamp_material := StandardMaterial3D.new()
		lamp_material.albedo_color = light_color
		lamp_material.emission_enabled = state in ["flowing", "empty"]
		lamp_material.emission = light_color
		lamp.material_override = lamp_material


static func _paddy(farm: Node3D, plants: Node3D, span: Vector2) -> void:
	G._box(farm, Vector3(span.x, 0.13, span.y), Vector3.UP * 0.065, FRAME)
	G._box(farm, Vector3(span.x * 0.90, 0.032, span.y * 0.89), Vector3.UP * 0.131, EARTH)
	for side: float in [-1.0, 1.0]:
		G._box(farm, Vector3(0.10, 0.23, span.y), Vector3(side * span.x * 0.47, 0.17, 0), RIB)
		G._box(farm, Vector3(span.x, 0.23, 0.10), Vector3(0, 0.17, side * span.y * 0.47), WALKWAY)
	var water := G._box(farm, Vector3(span.x * 0.91, 0.018, span.y * 0.91), Vector3.UP * 0.20, PIPES)
	water.name = "PaddyWater"
	water.visible = false
	var ripple := StandardMaterial3D.new()
	ripple.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ripple.albedo_color = Color(0.14, 0.34, 0.31, 0.76)
	ripple.metallic_specular = 0.18
	ripple.roughness = 0.56
	water.material_override = ripple
	_rice_shoots(plants)
	for side: float in [-1.0, 1.0]:
		var fitting := Vector3(side * span.x * 0.24, 0.34, side * span.y * 0.43)
		G._pipe(farm, fitting, fitting + Vector3.UP * 0.17, 0.042, PIPES)
		var nozzle := fitting + Vector3(0, 0.17, side * 0.16)
		G._pipe(farm, fitting + Vector3.UP * 0.17, nozzle, 0.042, PIPES)
		G._cylinder(farm, 0.074, 0.071, 0.049, fitting + Vector3.UP * 0.22, Color("#c88b54"), 16)
		if side < 0.0:
			G._marker(farm, "PaddyInlet", nozzle)


static func _rice_shoots(plants: Node3D) -> void:
	for lane in range(4):
		for row in range(4):
			var shoot := Node3D.new()
			shoot.position = Vector3((float(lane) - 1.5) * 0.37, 0.19, (float(row) - 1.5) * 0.37)
			plants.add_child(shoot)
			for index in range(5):
				var angle := TAU * float(index) / 5.0 + float(lane * 4 + row) * 0.47
				var offset := Vector3(sin(angle) * 0.085, 0.24 + float(index % 3) * 0.055, cos(angle) * 0.085)
				var blade := G._cylinder(shoot, 0.004, 0.023, offset.length(), offset * 0.5, FRAME, 6)
				blade.quaternion = Quaternion(Vector3.UP, offset.normalized())
	plants.visible = false


static func irrigation_line(path: Array[Vector2i], deck_y: float, tank_port := Vector3.INF, paddy_port := Vector3.INF) -> Node3D:
	var line := Node3D.new()
	line.name = "PotableIrrigationLine"
	if path.size() < 2:
		return line
	var floor_height := deck_y + 0.09
	var first := Vector3(path[0].x, floor_height, path[0].y)
	var last := Vector3(path[-1].x, floor_height, path[-1].y)
	var from := tank_port if tank_port != Vector3.INF else first + Vector3.UP * 0.35
	var to := paddy_port if paddy_port != Vector3.INF else last + Vector3.UP * 0.25
	var points: Array[Vector3] = [from, Vector3(from.x, floor_height, from.z)]
	for index in range(path.size() - 1):
		var bend := (Vector2(path[index]) + Vector2(path[index + 1])) * 0.5
		points.append(Vector3(bend.x, floor_height, bend.y))
	points.append(Vector3(to.x, floor_height, to.z))
	points.append(to)
	for index in range(points.size() - 1):
		if points[index].distance_squared_to(points[index + 1]) > 0.00001:
			G._pipe(line, points[index], points[index + 1], 0.036, PIPES)
		if index > 0:
			G._cylinder(line, 0.047, 0.047, 0.082, points[index], FRAME, 12)
	return line


static func _platform(root: Node3D, span: Vector2, floating: bool) -> void:
	G._box(root, Vector3(span.x, 0.13, span.y), Vector3(0.0, 0.075, 0.0), FRAME)
	if not floating:
		return
	for side: float in [-1.0, 1.0]:
		var hull := G._cylinder(root, 0.21, 0.21, span.x * 0.94, Vector3(0.0, -0.14, side * span.y * 0.42), FLOAT, 18)
		hull.rotation.z = PI * 0.5
		for end: float in [-1.0, 1.0]:
			G._box(root, Vector3(0.13, 0.32, 0.36), Vector3(end * span.x * 0.31, -0.06, side * span.y * 0.42), RIB)


static func _raised_bed(root: Node3D, plants: Node3D, position: Vector3, span: Vector2) -> void:
	G._box(root, Vector3(span.x, 0.19, span.y), position + Vector3.UP * 0.105, WALKWAY)
	G._box(root, Vector3(span.x - 0.12, 0.032, span.y - 0.12), position + Vector3.UP * 0.208, EARTH)
	var plant_nodes: int = maxi(3, floori(span.y / 0.32))
	for lane: float in [-0.20, 0.20]:
		var x := lane * span.x
		G._box(root, Vector3(0.063, 0.018, span.y * 0.87), position + Vector3(x, 0.232, 0.0), FURROW)
		for index in range(plant_nodes):
			var crop_holder := Node3D.new()
			crop_holder.position = position + Vector3(x, 0.24, lerpf(-span.y * 0.36, span.y * 0.36, float(index) / float(plant_nodes - 1)))
			plants.add_child(crop_holder)
			G._cylinder(crop_holder, 0.012, 0.019, 0.21, Vector3(0, 0.105, 0), FRAME, 6)
			for side: float in [-1.0, 1.0]:
				var leaf := G._box(crop_holder, Vector3(0.086, 0.027, 0.061), Vector3(side * 0.034, 0.16 + side * 0.016, 0), FRAME)
				leaf.rotation.z = side * 0.48
	plants.visible = false


static func _guardrails(root: Node3D, span: Vector2) -> void:
	var side_distance := span.y * 0.47
	for side: float in [-1.0, 1.0]:
		var z := side * side_distance
		for fraction: float in [-0.45, -0.15, 0.15, 0.45]:
			G._beam(root, Vector3(span.x * fraction, 0.12, z), Vector3(span.x * fraction, 0.63, z), 0.065, FRAME)
		for y in [0.43, 0.61]:
			G._pipe(root, Vector3(-span.x * 0.45, y, z), Vector3(span.x * 0.45, y, z), 0.018, RIB)


static func _greenhouse(root: Node3D, span: Vector2) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = GLASS
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.24
	var half_width := span.x * 0.47
	var half_depth := span.y * 0.47
	var eaves := 1.18
	var peak := eaves + minf(0.63, half_width * 0.46)
	var frames := [-half_depth, 0.0, half_depth]
	for z: float in frames:
		for side: float in [-1.0, 1.0]:
			var x := half_width * side
			G._beam(root, Vector3(x, 0.15, z), Vector3(x, eaves, z), 0.065, FRAME)
			G._beam(root, Vector3(x, eaves, z), Vector3(0.0, peak, z), 0.069, RIB)
	for side: float in [-1.0, 1.0]:
		var x := half_width * side
		_wall(root, "SidePane", [Vector3(x, 0.22, -half_depth), Vector3(x, eaves, -half_depth), Vector3(x, eaves, half_depth), Vector3(x, 0.22, half_depth)], glass)
		G._beam(root, Vector3(x, eaves, -half_depth), Vector3(x, eaves, half_depth), 0.064, FRAME)
		G._beam(root, Vector3(x, 0.22, -half_depth), Vector3(x, 0.22, half_depth), 0.061, FRAME)
		_roof_plane(root, x, eaves, peak, -half_depth, 0.0, glass)
		if side < 0.0:
			_roof_plane(root, x, eaves, peak, 0.0, half_depth, glass)
	G._beam(root, Vector3(0.0, peak, -half_depth), Vector3(0.0, peak, half_depth), 0.066, RIB)
	var door := span.x * 0.14
	for z: float in [-half_depth, half_depth]:
		for side: float in [-1.0, 1.0]:
			var x := side * half_width
			_wall(root, "EndPane", [Vector3(x, 0.22, z), Vector3(x, eaves, z), Vector3(side * door, eaves, z), Vector3(side * door, 0.22, z)], glass)
			G._beam(root, Vector3(side * door, 0.22, z), Vector3(side * door, eaves, z), 0.048, FRAME)
		_wall(root, "AccessPane", [Vector3(-door, 0.22, z), Vector3(-door, eaves, z), Vector3(door, eaves, z), Vector3(door, 0.22, z)], glass)
		G._beam(root, Vector3(0.0, 0.22, z), Vector3(0.0, eaves, z), 0.033, RIB)
		G._beam(root, Vector3(-half_width, eaves, z), Vector3(half_width, eaves, z), 0.062, RIB)
		_wall(root, "GablePane", [Vector3(-half_width, eaves, z), Vector3(0, peak, z), Vector3(half_width, eaves, z)], glass)
	var vent := Node3D.new()
	vent.name = "RoofVent"
	vent.position = Vector3(0.0, peak, 0.0)
	root.add_child(vent)
	_roof_plane(vent, half_width, eaves - peak, 0.0, 0.0, half_depth, glass)
	G._beam(vent, Vector3(half_width, eaves - peak, 0.0), Vector3(half_width, eaves - peak, half_depth), 0.046, RIB)
	var manifold := Vector3(-span.x * 0.35, 0.38, span.y * 0.38)
	G._box(root, Vector3(0.26, 0.29, 0.20), manifold, FRAME)
	G._pipe(root, manifold + Vector3.LEFT * 0.13, manifold + Vector3.LEFT * 0.31, 0.025, PIPES)
	var lamp := G._cylinder(root, 0.049, 0.048, 0.035, manifold + Vector3.UP * 0.16, FRAME, 14)
	lamp.name = "AerationLamp"


static func _roof_plane(root: Node3D, x: float, eaves: float, peak: float, z0: float, z1: float, glass: Material) -> void:
	_wall(root, "RoofPane", [Vector3(0.0, peak, z0), Vector3(x, eaves, z0), Vector3(x, eaves, z1), Vector3(0.0, peak, z1)], glass)


static func _wall(root: Node3D, title: String, corners: Array, material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := [0, 1, 2, 0, 2, 3] if corners.size() == 4 else [0, 1, 2]
	for index: int in indices:
		surface.add_vertex(corners[index])
	surface.generate_normals()
	var pane := MeshInstance3D.new()
	pane.name = title
	pane.mesh = surface.commit()
	pane.material_override = material
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)
