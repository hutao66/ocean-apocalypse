extends RefCounted

const EquipmentRig := preload("res://Scenes/Platform/equipment_rig.gd")
const SurfaceShader := preload("res://Scenes/Platform/weathered_surface.gdshader")
const TankFill := preload("res://Scenes/Platform/tank_fill.gd")
const TankTransmission := preload("res://Scenes/Platform/tank_transmission.gdshader")
const StarterMesh := preload("res://Scenes/Construction/three_starter_asset.gd")
const WOOD := Color("#a58c6e")
const WOOD_LIGHT := Color("#b8a383")
const WOOD_DARK := Color("#8d775b")
const STEEL := Color("#647477")
const IRON := Color("#39464a")
const TEAL := Color("#477778")
const MINT := Color("#7ba399")
const IVORY := Color("#c7beb0")
const YELLOW := Color("#c49143")
const ORANGE := Color("#a66042")
const COPPER := Color("#a98964")
const ROPE := Color("#a39575")

static var _materials: Dictionary = {}
static var _boxes: Dictionary = {}
static var _cylinders: Dictionary = {}
static var _glass_material: ShaderMaterial
static var _water_material: ShaderMaterial
static var _brine_material: ShaderMaterial


static func create_deck(cell: Vector2i) -> Node3D:
	var deck := Node3D.new()
	deck.position = Vector3(cell.x, 0.0, cell.y)
	var designs := ["deck_wood_a", "deck_wood_b", "deck_wood_c"]
	var variation := posmod(cell.x + 2 * cell.y, designs.size())
	if StarterMesh.attach(designs[variation], deck):
		var lumber := {"wood": WOOD, "wood_light": WOOD_LIGHT, "wood_dark": WOOD_DARK}
		for part: Node in deck.get_children():
			if not part is MeshInstance3D or not lumber.has(part.name):
				continue
			var color: Color = lumber[part.name]
			if not _materials.has(color):
				var finish := ShaderMaterial.new()
				finish.shader = SurfaceShader
				finish.set_shader_parameter("base_color", color)
				finish.set_shader_parameter("surface_kind", 1)
				_materials[color] = finish
			part.material_override = _materials[color]
		return deck
	_box(deck, Vector3(0.975, 0.13, 0.975), Vector3(0.0, 0.174, 0.0), IRON)
	for side in [-1.0, 1.0]:
		_pipe(deck, Vector3(-0.44, -0.035, side * 0.28), Vector3(0.44, -0.035, side * 0.28), 0.146, TEAL)
		_pipe(deck, Vector3(-0.18, -0.035, side * 0.28), Vector3(-0.13, -0.035, side * 0.28), 0.152, IRON)
		_pipe(deck, Vector3(0.13, -0.035, side * 0.28), Vector3(0.18, -0.035, side * 0.28), 0.152, IRON)
		_box(deck, Vector3(0.98, 0.055, 0.052), Vector3(0.0, 0.176, side * 0.46), STEEL)
	var plank_colors := [WOOD, WOOD_LIGHT, WOOD, WOOD_DARK]
	for plank in range(4):
		var plank_z := float(plank) * 0.244 - 0.366
		var color_index := posmod(plank + cell.x * 2 + cell.y * 3, plank_colors.size())
		var board_color: Color = plank_colors[color_index]
		_box(deck, Vector3(0.977, 0.092, 0.233), Vector3(0.0, 0.274, plank_z), board_color)
		for side in [-1.0, 1.0]:
			_bolt(deck, Vector3(side * 0.415, 0.322, plank_z), 0.015)
	return deck


static func create_grating_deck(cell: Vector2i) -> Node3D:
	var deck := Node3D.new()
	deck.position = Vector3(cell.x, 0.0, cell.y)
	if StarterMesh.attach("deck_grating", deck):
		return deck
	for side in [-1.0, 1.0]:
		_box(deck, Vector3(0.97, 0.14, 0.082), Vector3(0, 0.233, side * 0.438), IRON)
		_box(deck, Vector3(0.082, 0.14, 0.85), Vector3(side * 0.438, 0.233, 0), STEEL)
		_pipe(deck, Vector3(-0.45, -0.02, side * 0.26), Vector3(0.45, -0.02, side * 0.26), 0.145, TEAL)
	for index in range(9):
		_box(deck, Vector3(0.83, 0.048, 0.044), Vector3(0, 0.295, float(index - 4) * 0.09), STEEL)
	for index in range(4):
		_box(deck, Vector3(0.036, 0.043, 0.82), Vector3(float(index - 1.5) * 0.19, 0.292, 0), IRON)
	return deck


static func create_pump() -> Node3D:
	var pump := EquipmentRig.new()
	if StarterMesh.attach("pump", pump):
		pump.set_pump_pose(0.0)
		return pump
	_box(pump, Vector3(0.72, 0.09, 0.60), Vector3(0.0, 0.045, 0.0), IRON)
	_box(pump, Vector3(0.49, 0.07, 0.44), Vector3(0.0, 0.125, 0.0), STEEL)
	_cylinder(pump, 0.18, 0.23, 0.42, Vector3(0.0, 0.386, 0.0), TEAL, 32)
	_cylinder(pump, 0.20, 0.227, 0.085, Vector3(0.0, 0.59, 0.0), MINT, 32)
	_cylinder(pump, 0.128, 0.16, 0.077, Vector3(0.0, 0.654, 0.0), STEEL, 24)
	_cylinder(pump, 0.238, 0.232, 0.037, Vector3(0.0, 0.214, 0.0), IRON, 32)
	for index in range(6):
		var radial := Vector2.from_angle(float(index) * TAU / 6.0) * 0.175
		_bolt(pump, Vector3(radial.x, 0.631, radial.y), 0.018)
	_box(pump, Vector3(0.22, 0.12, 0.038), Vector3(0.0, 0.48, 0.204), IVORY)
	_box(pump, Vector3(0.031, 0.046, 0.006), Vector3(-0.063, 0.48, 0.226), TEAL)
	_box(pump, Vector3(0.080, 0.017, 0.006), Vector3(0.032, 0.49, 0.226), STEEL)
	_pipe(pump, Vector3(0.0, 0.26, 0.18), Vector3(0.0, 0.26, 0.37), 0.061, COPPER)
	_pipe(pump, Vector3(0.0, 0.26, 0.36), Vector3(0.0, 0.10, 0.36), 0.061, COPPER)
	_marker(pump, "PressureOutlet", Vector3(0.0, 0.10, 0.36))
	_pipe(pump, Vector3(-0.16, 0.40, 0.0), Vector3(-0.39, 0.40, 0.0), 0.073, STEEL)
	_pipe(pump, Vector3(-0.39, 0.40, 0.0), Vector3(-0.39, 0.12, 0.0), 0.073, COPPER)
	_marker(pump, "RawInlet", Vector3(-0.39, 0.12, 0.0))
	_pipe(pump, Vector3(0.132, 0.41, 0.0), Vector3(0.29, 0.41, 0.0), 0.082, STEEL)
	_marker(pump, "MotorMount", Vector3(0.43, 0.41, 0.0))
	var crank := Node3D.new()
	crank.name = "Crank"
	crank.position = Vector3(0.26, 0.41, 0.0)
	pump.add_child(crank)
	var flywheel := TorusMesh.new()
	flywheel.inner_radius = 0.19
	flywheel.outer_radius = 0.25
	flywheel.rings = 32
	flywheel.ring_segments = 12
	_mesh(crank, flywheel, Vector3.ZERO, YELLOW).rotation.z = PI * 0.5
	for index in range(6):
		var angle := float(index) * TAU / 6.0
		var tip := Vector3.UP.rotated(Vector3.RIGHT, angle) * 0.21
		_pipe(crank, Vector3.ZERO, tip, 0.021, STEEL)
	_pipe(crank, Vector3(-0.04, 0.0, 0.0), Vector3(0.08, 0.0, 0.0), 0.051, STEEL)
	_pipe(crank, Vector3(0.016, 0.153, 0.0), Vector3(0.15, 0.153, 0.0), 0.030, IRON)
	var pushrod := _cylinder(pump, 0.014, 0.014, 1.0, Vector3.ZERO, STEEL, 12)
	pushrod.name = "Pushrod"
	_pipe(pump, Vector3(0.36, 0.14, 0.012), Vector3(0.36, 0.244, 0.012), 0.032, IRON)
	pump.set_pump_pose(0.0)
	return pump


static func create_pump_motor() -> Node3D:
	var motor := Node3D.new()
	motor.name = "PumpMotor"
	if StarterMesh.attach("motor", motor):
		return motor
	_box(motor, Vector3(0.202, 0.040, 0.227), Vector3(0.057, -0.378, 0.0), IRON)
	for side in [-1.0, 1.0]:
		var foot := Vector3(0.065, -0.344, side * 0.084)
		_box(motor, Vector3(0.135, 0.031, 0.057), foot, STEEL)
		_beam(motor, foot + Vector3.UP * 0.017, Vector3(0.066, -0.066, side * 0.042), 0.027, TEAL)
		_bolt(motor, foot + Vector3(0.046, 0.022, 0.0), 0.012)
	_cylinder(motor, 0.074, 0.074, 0.148, Vector3(0.061, 0.0, 0.0), TEAL, 30).rotation.z = PI * 0.5
	for rib in range(5):
		var rib_x := 0.004 + float(rib) * 0.026
		_cylinder(motor, 0.081, 0.081, 0.011, Vector3(rib_x, 0.0, 0.0), MINT, 30).rotation.z = PI * 0.5
	_cylinder(motor, 0.085, 0.085, 0.025, Vector3(-0.027, 0.0, 0.0), IRON, 26).rotation.z = PI * 0.5
	_cylinder(motor, 0.085, 0.085, 0.022, Vector3(0.143, 0.0, 0.0), STEEL, 26).rotation.z = PI * 0.5
	_box(motor, Vector3(0.084, 0.047, 0.068), Vector3(0.073, 0.087, 0.006), IRON)
	_box(motor, Vector3(0.059, 0.021, 0.045), Vector3(0.076, 0.112, 0.006), IVORY)
	_pipe(motor, Vector3(0.071, 0.094, 0.040), Vector3(0.071, 0.094, 0.105), 0.011, IRON)
	_pipe(motor, Vector3(0.071, 0.094, 0.105), Vector3(0.071, -0.292, 0.105), 0.011, IRON)
	var shaft := _pivot(motor, "Rotor", Vector3.ZERO)
	_pipe(shaft, Vector3(-0.169, 0.0, 0.0), Vector3(0.169, 0.0, 0.0), 0.016, STEEL)
	_cylinder(shaft, 0.039, 0.039, 0.048, Vector3(-0.067, 0.0, 0.0), YELLOW, 24).rotation.z = PI * 0.5
	for arm in range(3):
		var angle := float(arm) * TAU / 3.0
		var radial := Vector3.UP.rotated(Vector3.RIGHT, angle)
		_pipe(shaft, Vector3(-0.070, 0.0, 0.0), Vector3(-0.070, 0.0, 0.0) + radial * 0.041, 0.008, IRON)
		var fan_blade := _box(shaft, Vector3(0.006, 0.048, 0.016), Vector3(0.159, 0.0, 0.0) + radial * 0.025, YELLOW)
		fan_blade.rotation.x = angle + 0.12
	_cylinder(shaft, 0.020, 0.020, 0.012, Vector3(0.167, 0.0, 0.0), IRON, 16).rotation.z = PI * 0.5
	var fan_guard := TorusMesh.new()
	fan_guard.inner_radius = 0.057
	fan_guard.outer_radius = 0.069
	fan_guard.rings = 28
	fan_guard.ring_segments = 8
	_mesh(motor, fan_guard, Vector3(0.174, 0.0, 0.0), IRON).rotation.z = PI * 0.5
	return motor


static func create_source() -> Node3D:
	var source := Node3D.new()
	if StarterMesh.attach("source", source):
		return source
	_box(source, Vector3(0.76, 0.083, 0.76), Vector3(0.0, 0.042, 0.0), WOOD_DARK)
	_cylinder(source, 0.353, 0.306, 0.413, Vector3(0.0, 0.29, 0.0), Color("#416875"), 36)
	_cylinder(source, 0.36, 0.36, 0.066, Vector3(0.0, 0.465, 0.0), ORANGE, 36)
	_cylinder(source, 0.332, 0.332, 0.043, Vector3(0.0, 0.164, 0.0), IRON, 36)
	_cylinder(source, 0.314, 0.335, 0.023, Vector3(0.0, 0.496, 0.0), STEEL, 36)
	_cylinder(source, 0.098, 0.102, 0.053, Vector3(0.11, 0.522, 0.067), IRON, 24)
	_cylinder(source, 0.033, 0.035, 0.028, Vector3(-0.145, 0.515, -0.166), COPPER, 18)
	_box(source, Vector3(0.225, 0.105, 0.024), Vector3(0.0, 0.333, 0.344), IVORY)
	_box(source, Vector3(0.145, 0.021, 0.011), Vector3(0.0, 0.333, 0.36), ORANGE)
	_pipe(source, Vector3(0.0, 0.215, 0.30), Vector3(0.0, 0.215, 0.422), 0.07, IRON)
	_pipe(source, Vector3(0.0, 0.215, 0.414), Vector3(0.0, 0.132, 0.414), 0.051, COPPER)
	_marker(source, "RawOutlet", Vector3(0.0, 0.132, 0.414))
	_pipe(source, Vector3(-0.28, 0.12, 0.0), Vector3(-0.435, 0.12, 0.0), 0.038, COPPER)
	_marker(source, "SeaFeed", Vector3(-0.435, 0.12, 0.0))
	return source


static func create_sea_intake() -> Node3D:
	var intake := Node3D.new()
	if StarterMesh.attach("sea_intake", intake):
		return intake
	_box(intake, Vector3(0.23, 0.035, 0.23), Vector3(0, 0.018, 0), IRON)
	_cylinder(intake, 0.075, 0.087, 0.12, Vector3(0, 0.088, 0), COPPER, 24)
	_pipe(intake, Vector3(0, 0.12, 0), Vector3(0.16, 0.12, 0), 0.044, IRON)
	_marker(intake, "DeckOutlet", Vector3(0.16, 0.12, 0))
	var stem := _pivot(intake, "ValveWheel", Vector3(0, 0.186, 0))
	_cylinder(stem, 0.02, 0.02, 0.081, Vector3.ZERO, STEEL, 16)
	for angle in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var arm := Vector3(cos(angle), 0.0, sin(angle)) * 0.072
		_pipe(stem, Vector3.UP * 0.044, arm + Vector3.UP * 0.044, 0.014, YELLOW)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.065
	rim.outer_radius = 0.093
	rim.ring_segments = 18
	rim.rings = 12
	_mesh(stem, rim, Vector3.UP * 0.044, YELLOW)
	var strainer := _cylinder(intake, 0.104, 0.087, 0.14, Vector3(0, -0.49, 0), STEEL, 28)
	strainer.name = "SeaStrainer"
	_pipe(intake, Vector3(0, -0.50, 0), Vector3(0, 0.09, 0), 0.047, IRON)
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		_pipe(intake, radial * 0.094 + Vector3.DOWN * 0.53, radial * 0.103 + Vector3.DOWN * 0.45, 0.012, IRON)
	return intake


static func create_filter() -> Node3D:
	var filter := Node3D.new()
	if StarterMesh.attach("filter", filter):
		return filter
	_box(filter, Vector3(0.88, 0.08, 0.68), Vector3(0.0, 0.044, 0.0), IRON)
	for side in [-1.0, 1.0]:
		_box(filter, Vector3(0.135, 0.55, 0.53), Vector3(side * 0.36, 0.33, 0.0), IVORY)
		_box(filter, Vector3(0.153, 0.07, 0.56), Vector3(side * 0.36, 0.115, 0.0), ORANGE)
		_box(filter, Vector3(0.148, 0.05, 0.55), Vector3(side * 0.36, 0.604, 0.0), MINT)
		_bolt(filter, Vector3(side * 0.367, 0.637, 0.2), 0.018)
		_bolt(filter, Vector3(side * 0.367, 0.637, -0.2), 0.018)
	_box(filter, Vector3(0.69, 0.079, 0.208), Vector3(0.0, 0.57, -0.169), IVORY)
	for column_z in [-0.16, 0.09]:
		for row in range(2):
			var tube_y := 0.235 + float(row) * 0.18
			var tube_color := MINT if row == 0 else Color("#50bfba")
			_pipe(filter, Vector3(-0.304, tube_y, column_z), Vector3(0.304, tube_y, column_z), 0.068, tube_color)
			for collar_x in [-0.25, 0.25]:
				_pipe(filter, Vector3(collar_x - 0.023, tube_y, column_z), Vector3(collar_x + 0.023, tube_y, column_z), 0.08, STEEL)
	_pipe(filter, Vector3(-0.31, 0.19, 0.205), Vector3(0.29, 0.19, 0.205), 0.039, COPPER)
	_pipe(filter, Vector3(0.29, 0.19, 0.205), Vector3(0.29, 0.19, 0.387), 0.039, COPPER)
	_marker(filter, "PressureInlet", Vector3(0.29, 0.19, 0.387))
	_pipe(filter, Vector3(-0.24, 0.42, -0.225), Vector3(-0.24, 0.42, -0.39), 0.051, STEEL)
	_pipe(filter, Vector3(-0.24, 0.42, -0.375), Vector3(-0.24, 0.29, -0.375), 0.041, COPPER)
	_marker(filter, "FreshOutlet", Vector3(-0.24, 0.29, -0.375))
	_pipe(filter, Vector3(0.28, 0.31, -0.11), Vector3(0.48, 0.31, -0.11), 0.034, COPPER)
	_marker(filter, "BrineOutlet", Vector3(0.48, 0.31, -0.11))
	_box(filter, Vector3(0.20, 0.12, 0.026), Vector3(0.0, 0.57, 0.235), IRON)
	_box(filter, Vector3(0.137, 0.064, 0.006), Vector3(0.0, 0.57, 0.25), MINT)
	return filter


static func create_brine_tank() -> Node3D:
	var tank := TankFill.new()
	if StarterMesh.attach("brine_tank", tank):
		_add_transparent_tank(tank, false)
		return tank
	_box(tank, Vector3(0.61, 0.07, 0.63), Vector3(0.0, 0.045, 0.0), IRON)
	var shell := _cylinder(tank, 0.231, 0.231, 0.398, Vector3(0.0, 0.306, 0.0), IVORY, 36)
	shell.material_override = _tank_glass()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for height: float in [0.113, 0.503]:
		_cylinder(tank, 0.256, 0.256, 0.042, Vector3(0.0, height, 0.0), COPPER, 36)
	for index in range(4):
		var angle := TAU * (float(index) + 0.5) / 4.0
		var foot := Vector3(cos(angle), 0.0, sin(angle)) * 0.235
		_pipe(tank, foot + Vector3.UP * 0.115, foot + Vector3.UP * 0.50, 0.018, IRON)
	var gauge := _pivot(tank, "WaterGauge", Vector3.UP * 0.13)
	var liquid := _cylinder(gauge, 0.213, 0.213, 0.343, Vector3.UP * 0.1715, COPPER, 36)
	liquid.material_override = _tank_brine()
	liquid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gauge.hide()
	_cylinder(tank, 0.102, 0.126, 0.045, Vector3(0.0, 0.537, 0.0), ORANGE, 18)
	_pipe(tank, Vector3(-0.20, 0.31, -0.11), Vector3(-0.35, 0.31, -0.11), 0.037, COPPER)
	_marker(tank, "BrineInlet", Vector3(-0.35, 0.31, -0.11))
	return tank


static func _tank_brine() -> ShaderMaterial:
	if _brine_material == null:
		_brine_material = _tank_water().duplicate() as ShaderMaterial
		_brine_material.set_shader_parameter("liquid_low_tint", Vector3(0.31, 0.17, 0.065))
		_brine_material.set_shader_parameter("liquid_rim_tint", Vector3(0.66, 0.41, 0.15))
	return _brine_material


static func create_tank() -> Node3D:
	var tank := TankFill.new()
	if StarterMesh.attach("tank", tank):
		_add_transparent_tank(tank, true)
		return tank
	for side in [-1.0, 1.0]:
		_box(tank, Vector3(0.77, 0.10, 0.21), Vector3(0.0, 0.05, side * 0.23), IRON)
		_bolt(tank, Vector3(side * 0.32, 0.113, 0.23), 0.023)
		_bolt(tank, Vector3(side * 0.32, 0.113, -0.23), 0.023)
	_cylinder(tank, 0.371, 0.342, 0.073, Vector3(0.0, 0.134, 0.0), STEEL, 48)
	_cylinder(tank, 0.372, 0.372, 0.035, Vector3(0.0, 0.184, 0.0), TEAL, 48)
	_cylinder(tank, 0.372, 0.372, 0.042, Vector3(0.0, 0.836, 0.0), TEAL, 48)
	_cylinder(tank, 0.294, 0.371, 0.053, Vector3(0.0, 0.878, 0.0), STEEL, 48)
	_cylinder(tank, 0.203, 0.294, 0.036, Vector3(0.0, 0.920, 0.0), MINT, 48)
	_cylinder(tank, 0.117, 0.125, 0.051, Vector3(0.0, 0.956, 0.0), IVORY, 28)
	var shell := _cylinder(tank, 0.354, 0.354, 0.626, Vector3(0.0, 0.507, 0.0), MINT, 48)
	shell.name = "GlassShell"
	shell.material_override = _tank_glass()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for index in range(6):
		var radial := Vector2.from_angle((float(index) + 0.5) * TAU / 6.0) * 0.355
		_pipe(tank, Vector3(radial.x, 0.184, radial.y), Vector3(radial.x, 0.838, radial.y), 0.017, STEEL)
		_bolt(tank, Vector3(radial.x, 0.859, radial.y), 0.015)
	_pipe(tank, Vector3(0.295, 0.22, -0.15), Vector3(0.425, 0.22, -0.15), 0.058, STEEL)
	_pipe(tank, Vector3(0.423, 0.22, -0.15), Vector3(0.423, 0.095, -0.15), 0.042, COPPER)
	_marker(tank, "FreshInlet", Vector3(0.423, 0.095, -0.15))
	_pipe(tank, Vector3(0.283, 0.155, 0.195), Vector3(0.447, 0.155, 0.195), 0.053, STEEL)
	_pipe(tank, Vector3(0.394, 0.155, 0.195), Vector3(0.428, 0.155, 0.195), 0.063, TEAL)
	_pipe(tank, Vector3(0.427, 0.155, 0.195), Vector3(0.468, 0.155, 0.195), 0.045, COPPER)
	_marker(tank, "TransferInlet", Vector3(0.468, 0.155, 0.195))
	_pipe(tank, Vector3(0.15, 0.37, -0.28), Vector3(0.15, 0.37, -0.46), 0.043, TEAL)
	_pipe(tank, Vector3(0.15, 0.37, -0.46), Vector3(0.15, 0.52, -0.46), 0.040, STEEL)
	_marker(tank, "IrrigationOutlet", Vector3(0.15, 0.52, -0.46))
	_box(tank, Vector3(0.039, 0.602, 0.030), Vector3(0.0, 0.509, 0.353), IRON)
	for index in range(6):
		_box(tank, Vector3(0.055, 0.008, 0.006), Vector3(0.015, 0.224 + index * 0.115, 0.372), IVORY)
	var water := _pivot(tank, "WaterGauge", Vector3(0.0, 0.204, 0.0))
	var volume := _cylinder(water, 0.336, 0.336, 0.592, Vector3(0.0, 0.296, 0.0), TEAL, 48)
	volume.name = "Liquid"
	volume.material_override = _tank_water()
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.scale.y = 0.001
	return tank


static func _add_transparent_tank(tank: Node3D, fresh: bool) -> void:
	var shell := _cylinder(tank, 0.354 if fresh else 0.231, 0.354 if fresh else 0.231,
		0.626 if fresh else 0.398, Vector3.UP * (0.507 if fresh else 0.306), MINT, 48)
	shell.name = "GlassShell"
	shell.material_override = _tank_glass()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gauge := _pivot(tank, "WaterGauge", Vector3.UP * (0.204 if fresh else 0.13))
	var radius := 0.336 if fresh else 0.213
	var height := 0.592 if fresh else 0.343
	var liquid := _cylinder(gauge, radius, radius, height, Vector3.UP * (height * 0.5), TEAL, 48)
	liquid.name = "Liquid"
	liquid.material_override = _tank_water() if fresh else _tank_brine()
	liquid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gauge.hide()


static func _tank_glass() -> ShaderMaterial:
	if _glass_material == null:
		_glass_material = ShaderMaterial.new()
		_glass_material.shader = TankTransmission
		_glass_material.set_shader_parameter("is_glass", true)
		_glass_material.render_priority = 2
	return _glass_material


static func _tank_water() -> ShaderMaterial:
	if _water_material == null:
		_water_material = ShaderMaterial.new()
		_water_material.shader = TankTransmission
		_water_material.set_shader_parameter("is_glass", false)
	return _water_material


static func create_net() -> Node3D:
	var net := EquipmentRig.new()
	if StarterMesh.attach("net", net):
		net.set_net_pose(0.0, 0.0)
		return net
	var frame := Node3D.new()
	frame.name = "NetLift"
	net.add_child(frame)
	for side in [-1.0, 1.0]:
		var rim_x: float = side * 0.45
		var axle_x: float = side * 0.36
		_pipe(net, Vector3(rim_x, -0.024, -0.41), Vector3(rim_x, -0.024, 0.42), 0.097, TEAL)
		for strap in [-0.26, 0.22]:
			_pipe(net, Vector3(rim_x, -0.024, strap - 0.035), Vector3(rim_x, -0.024, strap + 0.035), 0.101, IRON)
		_box(net, Vector3(0.132, 0.13, 0.14), Vector3(axle_x, 0.042, -0.32), STEEL)
		_pipe(net, Vector3(axle_x - 0.077, 0.062, -0.32), Vector3(axle_x + 0.077, 0.062, -0.32), 0.052, YELLOW)
		_pipe(frame, Vector3(axle_x, 0.0, 0.0), Vector3(axle_x, 0.0, 0.70), 0.029, STEEL)
		_pipe(frame, Vector3(axle_x, 0.0, 0.0), Vector3(axle_x, -0.19, 0.33), 0.012, ROPE)
		_pipe(frame, Vector3(axle_x, -0.19, 0.33), Vector3(axle_x, 0.0, 0.70), 0.012, ROPE)
		_pipe(frame, Vector3(axle_x - 0.06, 0.0, 0.62), Vector3(axle_x + 0.06, 0.0, 0.62), 0.046, ORANGE)
	_pipe(net, Vector3(-0.46, 0.043, -0.32), Vector3(0.46, 0.043, -0.32), 0.036, IRON)
	for rail_z in [0.012, 0.70]:
		_pipe(frame, Vector3(-0.36, 0.0, rail_z), Vector3(0.36, 0.0, rail_z), 0.028, STEEL)
	_add_net_cords(frame)
	_marker(frame, "GrabPoint", Vector3(0.0, -0.16, 0.36))
	net.set_net_pose(0.0, 0.0)
	return net


static func create_crane() -> Node3D:
	var crane := EquipmentRig.new()
	if StarterMesh.attach("crane", crane):
		crane.set_crane_pose(0.0, -0.12, 0.29)
		return crane
	_box(crane, Vector3(0.76, 0.15, 0.77), Vector3(0.0, 0.075, 0.0), IRON)
	for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		_bolt(crane, Vector3(corner.x * 0.30, 0.152, corner.y * 0.30), 0.038)
	_cylinder(crane, 0.275, 0.292, 0.113, Vector3(0.0, 0.205, 0.0), STEEL, 36)
	_cylinder(crane, 0.25, 0.25, 0.037, Vector3(0.0, 0.271, 0.0), IRON, 36)
	var yaw := _pivot(crane, "BoomYaw", Vector3(0.0, 0.26, 0.0))
	_cylinder(yaw, 0.145, 0.206, 0.23, Vector3(0.0, 0.139, 0.0), YELLOW, 28)
	_cylinder(yaw, 0.115, 0.148, 0.48, Vector3(0.0, 0.48, 0.0), YELLOW, 28)
	_box(yaw, Vector3(0.29, 0.24, 0.33), Vector3(0.0, 0.24, -0.208), ORANGE)
	_box(yaw, Vector3(0.203, 0.10, 0.021), Vector3(0.0, 0.267, -0.38), IVORY)
	_pipe(yaw, Vector3(-0.147, 0.51, -0.119), Vector3(0.147, 0.51, -0.119), 0.081, IRON)
	for side in [-1.0, 1.0]:
		var axle_x: float = side * 0.13
		_box(yaw, Vector3(0.061, 0.23, 0.21), Vector3(axle_x, 0.75, 0.0), YELLOW)
		_pipe(yaw, Vector3(axle_x - 0.027, 0.82, 0.0), Vector3(axle_x + 0.027, 0.82, 0.0), 0.063, STEEL)
	var pitch := _pivot(yaw, "BoomPitch", Vector3(0.0, 0.82, 0.0))
	_box(pitch, Vector3(0.229, 0.185, 0.88), Vector3(0.0, 0.08, 0.30), YELLOW)
	_box(pitch, Vector3(0.235, 0.190, 0.095), Vector3(0.0, 0.08, 0.69), STEEL)
	for index in range(3):
		_box(pitch, Vector3(0.028, 0.118, 0.037), Vector3(0.116, 0.08, 0.54 + index * 0.052), IRON)
	var extensions := _pivot(pitch, "Extensions", Vector3.ZERO)
	for index in range(4):
		var diameter := 0.147 - index * 0.022
		var color := YELLOW if index % 2 == 0 else STEEL
		_box(extensions, Vector3(diameter, diameter, 1.0), Vector3(0, 0.08, 0), color)
	var head := _pivot(pitch, "Head", Vector3.ZERO)
	_box(head, Vector3(0.075, 0.105, 0.103), Vector3.ZERO, STEEL)
	_pipe(head, Vector3(-0.04, 0.0, 0), Vector3(0.04, 0.0, 0), 0.05, YELLOW)
	var hook := _pivot(pitch, "Hook", Vector3.ZERO)
	var wire := _cylinder(hook, 0.007, 0.007, 1.0, Vector3.ZERO, IRON, 10)
	wire.name = "Wire"
	_cylinder(hook, 0.040, 0.039, 0.066, Vector3(0.0, -0.018, 0.0), STEEL, 18)
	_add_crane_hook(hook)
	_marker(hook, "GrabPoint", Vector3(0.0, -0.10, 0.0))
	crane.set_crane_pose(0.0, -0.12, 0.29)
	return crane


static func create_worker() -> Node3D:
	var worker := Node3D.new()
	if StarterMesh.attach("deck_worker", worker):
		return worker
	for side: int in [-1, 1]:
		var leg := _pivot(worker, "Leg%d" % side, Vector3(side * 0.078, 0.275, 0.0))
		_box(leg, Vector3(0.11, 0.08, 0.19), Vector3(0.0, -0.23, 0.04), IRON)
		_box(leg, Vector3(0.105, 0.22, 0.102), Vector3(0.0, -0.101, 0.0), STEEL)
		var arm := _pivot(worker, "Arm%d" % side, Vector3(side * 0.13, 0.46, 0.0))
		_beam(arm, Vector3.ZERO, Vector3(side * 0.06, -0.16, 0.03), 0.077, ORANGE)
	_box(worker, Vector3(0.262, 0.25, 0.18), Vector3(0.0, 0.39, 0.0), ORANGE)
	_box(worker, Vector3(0.229, 0.036, 0.016), Vector3(0.0, 0.36, 0.1), IVORY)
	_cylinder(worker, 0.090, 0.091, 0.12, Vector3(0.0, 0.555, 0.0), Color("#bb805e"), 10)
	_cylinder(worker, 0.105, 0.134, 0.045, Vector3(0.0, 0.614, 0.0), YELLOW, 12)
	_box(worker, Vector3(0.17, 0.03, 0.072), Vector3(0.0, 0.614, 0.112), YELLOW)
	return worker


static func create_debris(kind: String) -> Node3D:
	var debris := Node3D.new()
	match kind:
		"wood", "driftwood":
			_box(debris, Vector3(0.66, 0.17, 0.2), Vector3(0.0, 0.026, 0.0), WOOD_LIGHT).rotation.y = 0.22
			_box(debris, Vector3(0.52, 0.14, 0.16), Vector3(-0.09, 0.09, 0.10), WOOD_DARK).rotation.y = -0.26
			_box(debris, Vector3(0.37, 0.014, 0.018), Vector3(0.02, 0.168, 0.11), IVORY).rotation.y = -0.26
			_box(debris, Vector3(0.08, 0.059, 0.34), Vector3(0.033, 0.14, 0.021), ROPE)
		"barrel", "metal", "scrap":
			var barrel := Node3D.new()
			debris.add_child(barrel)
			barrel.position.y = 0.137
			barrel.rotation.z = 1.27
			_cylinder(barrel, 0.205, 0.205, 0.58, Vector3.ZERO, ORANGE, 12)
			for ring_y in [-0.221, 0.0, 0.221]:
				_cylinder(barrel, 0.221, 0.221, 0.033, Vector3(0.0, ring_y, 0.0), IRON, 12)
			_cylinder(barrel, 0.189, 0.189, 0.023, Vector3(0.0, 0.293, 0.0), IVORY, 12)
		"plastic", "bottle":
			_box(debris, Vector3(0.22, 0.22, 0.43), Vector3(0.0, 0.079, 0.0), Color("#e3dfb4"))
			_box(debris, Vector3(0.075, 0.12, 0.072), Vector3(0.0, 0.13, 0.24), TEAL)
			_box(debris, Vector3(0.12, 0.02, 0.36), Vector3(0.0, 0.194, 0.0), ORANGE)
		_:
			_box(debris, Vector3(0.52, 0.30, 0.47), Vector3(0.0, 0.114, 0.0), WOOD)
			for slat_x in [-0.202, 0.202]:
				_box(debris, Vector3(0.067, 0.045, 0.49), Vector3(slat_x, 0.287, 0.0), WOOD_LIGHT)
			for belt_z in [-0.16, 0.16]:
				_box(debris, Vector3(0.542, 0.035, 0.052), Vector3(0.0, 0.302, belt_z), IRON)
			_box(debris, Vector3(0.12, 0.019, 0.1), Vector3(0.032, 0.276, 0.023), IVORY)
	return debris


static func _add_net_cords(frame: Node3D) -> void:
	var braided_cord := SurfaceTool.new()
	braided_cord.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ACROSS := 8
	const ALONG := 8
	for row in range(ALONG):
		for column in range(ACROSS):
			var x_low := float(column) / ACROSS
			var x_high := float(column + 1) / ACROSS
			var z_low := float(row) / ALONG
			var z_high := float(row + 1) / ALONG
			var from := _net_cord_point(x_low, z_low) if (row + column) % 2 == 0 else _net_cord_point(x_low, z_high)
			var to := _net_cord_point(x_high, z_high) if (row + column) % 2 == 0 else _net_cord_point(x_high, z_low)
			var axis := to - from
			var segment := _cached_cylinder(0.009, 0.009, 1.0, 6)
			var orientation := Basis(Quaternion(Vector3.UP, axis.normalized()))
			orientation = orientation.scaled_local(Vector3(1.0, axis.length(), 1.0))
			braided_cord.append_from(segment, 0, Transform3D(orientation, (from + to) * 0.5))
	_mesh(frame, braided_cord.commit(), Vector3.ZERO, ROPE)


static func _net_cord_point(across: float, along: float) -> Vector3:
	var sag := sin(across * PI) * sin(along * PI) * 0.188
	return Vector3(lerpf(-0.36, 0.36, across), -sag, along * 0.70)


static func _add_crane_hook(hook: Node3D) -> void:
	var loop := TorusMesh.new()
	loop.inner_radius = 0.032
	loop.outer_radius = 0.049
	loop.rings = 18
	loop.ring_segments = 10
	_mesh(hook, loop, Vector3(0.0, -0.073, 0.0), STEEL).rotation.x = PI * 0.5
	_pipe(hook, Vector3(0.0, -0.063, 0.0), Vector3(0.0, -0.104, 0.0), 0.014, ORANGE)


static func _pivot(parent: Node3D, node_name: String, position: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = position
	parent.add_child(node)
	return node


static func _marker(parent: Node3D, node_name: String, position: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = node_name
	marker.position = position
	parent.add_child(marker)


static func _bolt(parent: Node3D, position: Vector3, radius: float) -> void:
	_cylinder(parent, radius, radius, radius * 0.42, position, STEEL, 6)


static func _box(parent: Node3D, size: Vector3, position: Vector3, color: Color) -> MeshInstance3D:
	if not _boxes.has(size):
		_boxes[size] = _beveled_box(size)
	return _mesh(parent, _boxes[size], position, color)


static func _beveled_box(size: Vector3) -> ArrayMesh:
	var half_size := size * 0.5
	var bevel := minf(0.031, minf(half_size.x, minf(half_size.y, half_size.z)) * 0.34)
	var inner := half_size - Vector3.ONE * bevel
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var faces := [
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
	]
	for face in faces:
		var direction: Vector3 = face[0]
		var u_axis: Vector3 = face[1]
		var v_axis: Vector3 = face[2]
		var face_offset := direction * direction.abs().dot(half_size)
		var u_half := u_axis.abs().dot(half_size)
		var v_half := v_axis.abs().dot(half_size)
		var u_steps := _bevel_steps(u_half, bevel)
		var v_steps := _bevel_steps(v_half, bevel)
		var start := vertices.size()
		for v in v_steps:
			for u in u_steps:
				var corner := face_offset + u_axis * u + v_axis * v
				var center := corner.clamp(-inner, inner)
				var normal := (corner - center).normalized()
				vertices.append(center + normal * bevel)
				normals.append(normal)
		for row in range(v_steps.size() - 1):
			for column in range(u_steps.size() - 1):
				var vertex := start + row * u_steps.size() + column
				var next_row := vertex + u_steps.size()
				indices.append_array(PackedInt32Array([vertex, next_row, next_row + 1, vertex, next_row + 1, vertex + 1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


static func _bevel_steps(half_size: float, bevel: float) -> PackedFloat32Array:
	return PackedFloat32Array([
		-half_size, -half_size + bevel * 0.42, -half_size + bevel,
		half_size - bevel, half_size - bevel * 0.42, half_size,
	])


static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, position: Vector3, color: Color, segments: int) -> MeshInstance3D:
	return _mesh(parent, _cached_cylinder(top, bottom, height, segments), position, color)


static func _cached_cylinder(top: float, bottom: float, height: float, segments: int) -> CylinderMesh:
	var key := Vector4(top, bottom, height, segments)
	if _cylinders.has(key):
		return _cylinders[key]
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 0
	_cylinders[key] = mesh
	return mesh


static func _beam(parent: Node3D, from: Vector3, to: Vector3, width: float, color: Color) -> void:
	var axis := to - from
	var beam := _box(parent, Vector3(width, axis.length(), width), (from + to) * 0.5, color)
	beam.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))


static func _pipe(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var axis := to - from
	var pipe := _cylinder(parent, radius, radius, axis.length(), (from + to) * 0.5, color, 18 if radius > 0.06 else 12)
	pipe.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))


static func _mesh(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var material := ShaderMaterial.new()
		material.shader = SurfaceShader
		material.set_shader_parameter("base_color", color)
		if color in [WOOD, WOOD_LIGHT, WOOD_DARK]:
			material.set_shader_parameter("surface_kind", 1)
		var metalness := 0.52 if color in [STEEL, COPPER] else 0.13
		material.set_shader_parameter("metalness", metalness)
		_materials[color] = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _materials[color]
	parent.add_child(instance)
	return instance
