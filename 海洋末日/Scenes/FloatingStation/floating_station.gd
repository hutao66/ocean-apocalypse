extends Node3D
## A self-contained floating machine skid. Gameplay owns installation and operation.

const Geometry := preload("res://Scenes/Platform/platform_visuals.gd")
const Catalog := preload("res://Data/CreationBench/station_parts.gd")
const MODEL_PATH := "res://Assets/Equipment/Three/desalination/"

const HULL := Color("#416564")
const ANTIFOULING := Color("#773f35")
const PLATE := Color("#8b9994")
const IVORY := Color("#c4c3ae")
const STEEL := Color("#637476")
const IRON := Color("#39484c")
const AMBER := Color("#c19548")
const COPPER := Color("#9f7b52")
const MEMBRANE := Color("#528783")
const BLUE := Color("#568a98")
const CRANK_CENTER := Vector3(0.005, 0.693, 0.419)
const CONNECTING_ROD_LENGTH := 0.208
const CRANK_THROW := 0.075
const INPUT_GEAR_TEETH := 10
const OUTPUT_GEAR_TEETH := 16
const REDUCTION_RATIO := float(OUTPUT_GEAR_TEETH) / INPUT_GEAR_TEETH
const DEFAULT_COMPONENTS := ["intake", "pump", "filter", "outlet", "connection_set", "drive"]

var _running := false
var _installed := false
var _part_ids: Array = DEFAULT_COMPONENTS.duplicate()
var _mount_mode := "floating"
var _variant_nodes: Dictionary = {}
var _working_rotors: Dictionary = {}
var _working_pistons: Dictionary = {}
var _pressure_needle: Node3D
var _outlet_valve: Node3D
var _fill_ratio := 0.0
var _drive_angle := 0.0
var _drive_speed := 0.0
var _motor_fan: Node3D
var _crank: Node3D
var _piston: Node3D
var _rod: Node3D
var _default_intake_tip: Node3D
var _default_membrane: Node3D
var _default_piston_case: Node3D
var _coupling: Node3D
var _clamp_port: Node3D
var _clamp_starboard: Node3D
var _lamp_material: StandardMaterial3D
var _product_tank: Node3D
var _direct_drive: Node3D
var _reduction_drive: Node3D
var _drive_input_gear: Node3D
var _drive_output_gear: Node3D


func _ready() -> void:
	_build_hull()
	_build_membranes()
	_build_inlet()
	_build_drive()
	_build_product_tank()
	_build_docking_fitting()
	_update_components()
	_update_mount()
	_update_installation_pose()
	_update_drive_pose()


func set_components(part_ids: Array) -> void:
	if _part_ids == part_ids:
		return
	_part_ids = part_ids.duplicate()
	if is_node_ready():
		_update_components()


func set_mount_mode(mode: String) -> void:
	if _mount_mode == mode:
		return
	_mount_mode = mode
	if is_node_ready():
		_update_mount()


func set_running(running: bool) -> void:
	_running = running
	if is_node_ready():
		_update_lamp()


func set_installed(installed: bool) -> void:
	_installed = installed
	if is_node_ready():
		_update_installation_pose()


func set_fill_ratio(ratio: float) -> void:
	_fill_ratio = clampf(ratio, 0.0, 1.0)
	if is_instance_valid(_product_tank):
		_product_tank.set_fill_ratio(_fill_ratio)


func _process(delta: float) -> void:
	var has_drive := _direct_drive.visible or _reduction_drive.visible
	var nominal_speed := 9.0 if _installed and _running and has_drive and $PumpSkid.visible else 0.0
	if nominal_speed > 0.0 and (_part_ids.has("drive_reduction") or _part_ids.has("drive_belt")):
		nominal_speed = 12.0
	_drive_speed = move_toward(_drive_speed, nominal_speed, delta * 19.0)
	_pressure_needle.rotation.z = move_toward(_pressure_needle.rotation.z, -0.7 if nominal_speed == 0.0 else 0.48 + 0.05 * sin(_drive_angle), delta * 5.0)
	_outlet_valve.rotation.y = move_toward(_outlet_valve.rotation.y, PI / 2.0 if _installed else 0.0, delta * 4.0)
	if _drive_speed > 0.0:
		_drive_angle = fposmod(_drive_angle + _drive_speed * delta, TAU * INPUT_GEAR_TEETH)
		_update_drive_pose()


func _build_hull() -> void:
	var hull := Geometry._pivot(self, "FloatingHull", Vector3.ZERO)
	var flotation := Geometry._pivot(hull, "Pontoons", Vector3.ZERO)
	var feet := Geometry._pivot(hull, "DeckFeet", Vector3.ZERO)
	var hull_model := _attach_section("hull", "Hull", hull)
	var float_model := _attach_section("hull", "Pontoons", flotation)
	var feet_model := _attach_section("hull", "DeckFeet", feet)
	if hull_model and float_model and feet_model:
		return
	_discard_section(hull_model)
	_discard_section(float_model)
	_discard_section(feet_model)
	for side in [-1.0, 1.0]:
		var pontoon_z: float = side * 0.565
		_build_pontoon(flotation, pontoon_z)
		for mount_x in [-0.56, 0.56]:
			Geometry._box(flotation, Vector3(0.17, 0.18, 0.31), Vector3(mount_x, 0.165, pontoon_z), IRON)
			Geometry._box(flotation, Vector3(0.21, 0.047, 0.31), Vector3(mount_x, 0.222, pontoon_z), PLATE)
			Geometry._bolt(flotation, Vector3(mount_x, 0.255, pontoon_z), 0.033)
			Geometry._box(feet, Vector3(0.24, 0.042, 0.26), Vector3(mount_x, 0.036, pontoon_z), STEEL)
			Geometry._box(feet, Vector3(0.12, 0.16, 0.15), Vector3(mount_x, 0.131, pontoon_z), IRON)
			Geometry._bolt(feet, Vector3(mount_x - 0.081, 0.066, pontoon_z + 0.076), 0.022)
		var rail_z: float = side * 0.76
		for post_x in [-0.87, -0.32, 0.32, 0.87]:
			Geometry._pipe(hull, Vector3(post_x, 0.26, rail_z), Vector3(post_x, 0.69, rail_z), 0.023, STEEL)
			Geometry._cylinder(hull, 0.030, 0.033, 0.027, Vector3(post_x, 0.294, rail_z), IRON, 14)
		for rail_y in [0.50, 0.69]:
			Geometry._pipe(hull, Vector3(-0.9, rail_y, rail_z), Vector3(0.9, rail_y, rail_z), 0.021, STEEL)
		for fender_x in [-0.64, 0.12, 0.59]:
			Geometry._pipe(flotation, Vector3(fender_x, -0.04, rail_z + side * 0.043), Vector3(fender_x, 0.22, rail_z + side * 0.043), 0.055, IRON)
	Geometry._box(hull, Vector3(1.99, 0.099, 1.47), Vector3(0.0, 0.247, 0.0), IRON)
	Geometry._box(hull, Vector3(1.95, 0.035, 1.43), Vector3(0.0, 0.306, 0.0), PLATE)
	_build_walkway(hull)


func _build_pontoon(hull: Node3D, pontoon_z: float) -> void:
	_axial_cylinder(hull, -0.77, 0.77, 0.213, 0.213, 0.006, pontoon_z, HULL)
	_axial_cylinder(hull, -1.02, -0.765, 0.213, 0.085, 0.006, pontoon_z, HULL)
	_axial_cylinder(hull, 0.765, 1.02, 0.085, 0.213, 0.006, pontoon_z, HULL)
	for seam_x in [-0.52, 0.52]:
		_axial_cylinder(hull, seam_x - 0.024, seam_x + 0.024, 0.218, 0.218, 0.006, pontoon_z, IRON)
	Geometry._box(hull, Vector3(1.52, 0.038, 0.318), Vector3(0.0, -0.139, pontoon_z), ANTIFOULING)
	Geometry._box(hull, Vector3(0.55, 0.029, 0.044), Vector3(-0.38, 0.113, pontoon_z + signf(pontoon_z) * 0.182), IVORY)
	Geometry._box(hull, Vector3(0.16, 0.029, 0.044), Vector3(0.44, 0.113, pontoon_z + signf(pontoon_z) * 0.182), AMBER)


func _build_walkway(hull: Node3D) -> void:
	Geometry._box(hull, Vector3(1.78, 0.024, 0.265), Vector3(0.0, 0.328, 0.045), IRON)
	for tread in range(17):
		var tread_x := float(tread - 8) * 0.103
		Geometry._box(hull, Vector3(0.076, 0.018, 0.232), Vector3(tread_x, 0.348, 0.045), PLATE)
	Geometry._box(hull, Vector3(0.23, 0.042, 0.39), Vector3(0.875, 0.341, -0.008), AMBER)


func _build_membranes() -> void:
	var rack := Geometry._pivot(self, "MembraneRack", Vector3.ZERO)
	_default_membrane = _attach_section("filter", "Body", rack)
	if _default_membrane != null:
		return
	for upright_x in [-0.52, 0.51]:
		for upright_z in [-0.64, -0.21]:
			Geometry._box(rack, Vector3(0.069, 0.62, 0.072), Vector3(upright_x, 0.646, upright_z), IVORY)
			Geometry._box(rack, Vector3(0.12, 0.041, 0.12), Vector3(upright_x, 0.354, upright_z), STEEL)
			Geometry._bolt(rack, Vector3(upright_x, 0.382, upright_z), 0.023)
		Geometry._pipe(rack, Vector3(upright_x, 0.414, -0.65), Vector3(upright_x, 0.414, -0.21), 0.03, STEEL)
		Geometry._pipe(rack, Vector3(upright_x, 0.91, -0.65), Vector3(upright_x, 0.91, -0.21), 0.03, STEEL)
	for tube_y in [0.505, 0.734]:
		for tube_z in [-0.525, -0.307]:
			_axial_cylinder(rack, -0.50, 0.51, 0.088, 0.088, tube_y, tube_z, MEMBRANE)
			for collar_x in [-0.505, 0.485]:
				_axial_cylinder(rack, collar_x - 0.03, collar_x + 0.04, 0.095, 0.095, tube_y, tube_z, IVORY)
				_axial_cylinder(rack, collar_x - 0.049, collar_x + 0.05, 0.035, 0.035, tube_y, tube_z, COPPER)
			Geometry._pipe(rack, Vector3(0.535, tube_y, tube_z), Vector3(0.659, tube_y, tube_z), 0.029, COPPER)
		Geometry._pipe(rack, Vector3(0.659, tube_y, -0.57), Vector3(0.659, tube_y, -0.304), 0.039, BLUE)
	Geometry._pipe(rack, Vector3(0.659, 0.737, -0.304), Vector3(0.659, 0.382, -0.304), 0.040, BLUE)
	Geometry._pipe(rack, Vector3(0.659, 0.382, -0.304), Vector3(0.659, 0.382, 0.0), 0.040, BLUE)
	Geometry._pipe(rack, Vector3(0.659, 0.382, 0.0), Vector3(0.865, 0.382, 0.0), 0.040, BLUE)
	Geometry._box(rack, Vector3(0.78, 0.036, 0.096), Vector3(0.0, 0.931, -0.62), IVORY)
	Geometry._box(rack, Vector3(0.11, 0.022, 0.095), Vector3(-0.273, 0.953, -0.62), AMBER)


func _build_inlet() -> void:
	var intake := Geometry._pivot(self, "SeawaterIntake", Vector3(-0.753, 0.0, -0.142))
	var body := _attach_section("intake_body", "Body", intake)
	_default_intake_tip = _attach_section("intake", "Body", intake)
	if body and _default_intake_tip:
		return
	_discard_section(body)
	_discard_section(_default_intake_tip)
	_default_intake_tip = null
	Geometry._cylinder(intake, 0.119, 0.136, 0.409, Vector3(0.0, 0.522, 0.0), BLUE, 30)
	Geometry._cylinder(intake, 0.102, 0.126, 0.058, Vector3(0.0, 0.742, 0.0), IVORY, 30)
	Geometry._cylinder(intake, 0.140, 0.140, 0.038, Vector3(0.0, 0.361, 0.0), STEEL, 30)
	for bolt_index in range(6):
		var rim := Vector2.from_angle(float(bolt_index) * TAU / 6.0) * 0.083
		Geometry._bolt(intake, Vector3(rim.x, 0.774, rim.y), 0.018)
	Geometry._pipe(intake, Vector3(0.0, 0.245, 0.0), Vector3(0.0, -0.195, 0.0), 0.056, IRON)
	Geometry._cylinder(intake, 0.082, 0.087, 0.16, Vector3(0.0, -0.235, 0.0), STEEL, 22)
	for ring_y in [-0.29, -0.25, -0.21]:
		Geometry._cylinder(intake, 0.084, 0.085, 0.014, Vector3(0.0, ring_y, 0.0), IRON, 22)
	Geometry._pipe(intake, Vector3(0.0, 0.561, -0.102), Vector3(0.0, 0.561, -0.161), 0.035, COPPER)
	Geometry._pipe(intake, Vector3(0.0, 0.561, -0.161), Vector3(0.20, 0.561, -0.161), 0.032, COPPER)


func _build_drive() -> void:
	var skid := Geometry._pivot(self, "PumpSkid", Vector3.ZERO)
	if _attach_section("pump", "Skid", skid) == null:
		Geometry._box(skid, Vector3(0.87, 0.067, 0.47), Vector3(0.31, 0.359, 0.426), IRON)
		Geometry._pipe(skid, Vector3(0.074, 0.468, 0.49), Vector3(0.074, 0.468, 0.617), 0.042, COPPER)
		Geometry._pipe(skid, Vector3(0.074, 0.468, 0.613), Vector3(-0.63, 0.468, 0.613), 0.035, COPPER)
		Geometry._pipe(skid, Vector3(-0.631, 0.468, 0.613), Vector3(-0.631, 0.468, -0.142), 0.034, COPPER)
	_build_crank(skid)
	_build_control_box(skid)
	_build_direct_drive()
	_build_reduction_drive()


func _build_direct_drive() -> void:
	_direct_drive = Geometry._pivot(self, "DirectDrive", Vector3.ZERO)
	_motor_fan = Geometry._pivot(_direct_drive, "ManualHandwheel", Vector3(-0.679, CRANK_CENTER.y, CRANK_CENTER.z))
	var housing := _attach_section("drive", "Housing", _direct_drive)
	var wheel := _attach_section("drive", "Handwheel", _motor_fan)
	if housing and wheel:
		return
	_discard_section(housing)
	_discard_section(wheel)
	Geometry._box(_direct_drive, Vector3(0.68, 0.067, 0.40), Vector3(-0.45, 0.359, 0.426), IRON)
	Geometry._box(_direct_drive, Vector3(0.41, 0.109, 0.28), Vector3(-0.401, 0.43, 0.419), PLATE)
	_axial_cylinder(_direct_drive, -0.618, -0.162, 0.111, 0.128, CRANK_CENTER.y, CRANK_CENTER.z, BLUE)
	for fin_index in range(7):
		var fin_x := -0.58 + float(fin_index) * 0.053
		_axial_cylinder(_direct_drive, fin_x - 0.010, fin_x + 0.010, 0.137, 0.137, CRANK_CENTER.y, CRANK_CENTER.z, BLUE)
	_axial_cylinder(_direct_drive, -0.163, -0.043, 0.046, 0.046, CRANK_CENTER.y, CRANK_CENTER.z, STEEL)
	var handwheel := TorusMesh.new()
	handwheel.inner_radius = 0.120
	handwheel.outer_radius = 0.150
	handwheel.rings = 24
	handwheel.ring_segments = 10
	Geometry._mesh(_motor_fan, handwheel, Vector3.ZERO, AMBER).rotation.z = PI * 0.5
	for spoke_index in range(5):
		var spoke_angle := float(spoke_index) * TAU / 5.0
		Geometry._pipe(_motor_fan, Vector3.ZERO, Vector3.UP.rotated(Vector3.RIGHT, spoke_angle) * 0.134, 0.014, STEEL)
	Geometry._pipe(_motor_fan, Vector3(0.02, 0.123, 0.0), Vector3(-0.135, 0.123, 0.0), 0.022, IRON)


func _build_reduction_drive() -> void:
	_reduction_drive = Geometry._pivot(self, "ReductionDrive", Vector3.ZERO)
	_drive_output_gear = _build_gear("OutputGear", Vector3(-0.348, CRANK_CENTER.y, CRANK_CENTER.z), 0.122, OUTPUT_GEAR_TEETH, AMBER)
	_drive_input_gear = _build_gear("InputGear", Vector3(-0.347, 0.710, 0.615), 0.074, INPUT_GEAR_TEETH, STEEL)
	if _attach_section("drive_reduction", "Housing", _reduction_drive) != null:
		return
	Geometry._box(_reduction_drive, Vector3(0.64, 0.067, 0.41), Vector3(-0.438, 0.36, 0.516), IRON)
	Geometry._box(_reduction_drive, Vector3(0.083, 0.424, 0.44), Vector3(-0.423, 0.615, 0.516), BLUE)
	for guard_z in [0.329, 0.702]:
		Geometry._pipe(_reduction_drive, Vector3(-0.40, 0.40, guard_z), Vector3(-0.40, 0.807, guard_z), 0.019, STEEL)
		Geometry._pipe(_reduction_drive, Vector3(-0.40, 0.80, guard_z), Vector3(-0.264, 0.80, guard_z), 0.018, STEEL)
		Geometry._bolt(_reduction_drive, Vector3(-0.40, 0.826, guard_z), 0.017)
	_axial_cylinder(_reduction_drive, -0.353, -0.041, 0.035, 0.035, CRANK_CENTER.y, CRANK_CENTER.z, STEEL)


func _build_gear(node_name: String, center: Vector3, radius: float, tooth_count: int, color: Color) -> Node3D:
	var gear := Geometry._pivot(_reduction_drive, node_name, center)
	if _attach_section("drive_reduction", node_name, gear) != null:
		return gear
	_axial_cylinder(gear, -0.025, 0.025, radius * 0.87, radius * 0.87, 0.0, 0.0, color)
	_axial_cylinder(gear, -0.032, 0.032, radius * 0.36, radius * 0.36, 0.0, 0.0, IRON)
	for tooth in range(tooth_count):
		var angle := float(tooth) * TAU / tooth_count
		var radial := Vector3.UP.rotated(Vector3.RIGHT, angle)
		var mesh := Geometry._box(gear, Vector3(0.05, 0.021, 0.020), radial * (radius - 0.006), color)
		mesh.rotation.x = angle
	if node_name == "InputGear":
		Geometry._beam(gear, Vector3(0.033, 0.0, 0.0), Vector3(0.061, 0.0, 0.083), 0.022, STEEL)
		Geometry._pipe(gear, Vector3(0.061, 0.0, 0.083), Vector3(0.113, 0.0, 0.083), 0.014, IRON)
	return gear


func _build_crank(skid: Node3D) -> void:
	_crank = Geometry._pivot(skid, "Crank", CRANK_CENTER)
	var wheel := _attach_section("pump", "Crank", _crank)
	_default_piston_case = _attach_section("pump", "PistonCase", skid)
	_piston = _attach_section("pump", "Piston", skid)
	_rod = _attach_section("pump", "ConnectingRod", skid)
	_pressure_needle = _build_pressure_gauge(skid, Vector3(0.23, 0.59, 0.568), 0.041, true)
	if wheel and _default_piston_case and _piston and _rod:
		_piston.name = "PumpPiston"
		_piston.position = Vector3(0.076, 0.49, CRANK_CENTER.z)
		return
	_discard_section(wheel)
	_discard_section(_default_piston_case)
	_discard_section(_piston)
	_discard_section(_rod)
	_default_piston_case = null
	var flywheel := TorusMesh.new()
	flywheel.inner_radius = 0.108
	flywheel.outer_radius = 0.151
	flywheel.rings = 28
	flywheel.ring_segments = 10
	Geometry._mesh(_crank, flywheel, Vector3.ZERO, AMBER).rotation.z = PI * 0.5
	for spoke_index in range(5):
		var spoke_angle := float(spoke_index) * TAU / 5.0
		var spoke_axis := Vector3.UP.rotated(Vector3.RIGHT, spoke_angle)
		Geometry._pipe(_crank, Vector3.ZERO, spoke_axis * 0.12, 0.014, STEEL)
	Geometry._pipe(_crank, Vector3(0.006, CRANK_THROW, 0.0), Vector3(0.084, CRANK_THROW, 0.0), 0.022, STEEL)
	Geometry._cylinder(skid, 0.073, 0.079, 0.16, Vector3(0.076, 0.437, CRANK_CENTER.z), MEMBRANE, 22)
	Geometry._cylinder(skid, 0.082, 0.082, 0.03, Vector3(0.076, 0.488, CRANK_CENTER.z), IRON, 24)
	_piston = Geometry._cylinder(skid, 0.028, 0.030, 0.11, Vector3(0.076, 0.49, CRANK_CENTER.z), STEEL, 20)
	_piston.name = "PumpPiston"
	_rod = Geometry._cylinder(skid, 0.011, 0.011, 1.0, Vector3.ZERO, STEEL, 12)
	_rod.name = "ConnectingRod"


func _build_control_box(skid: Node3D) -> void:
	var controls := Geometry._pivot(skid, "ControlCabinet", Vector3(0.566, 0.0, 0.395))
	if _attach_section("pump", "Controls", controls) == null:
		Geometry._box(controls, Vector3(0.338, 0.456, 0.346), Vector3(0.0, 0.593, 0.0), IVORY)
		Geometry._box(controls, Vector3(0.311, 0.405, 0.044), Vector3(0.0, 0.601, 0.181), STEEL)
		Geometry._box(controls, Vector3(0.146, 0.104, 0.021), Vector3(0.01, 0.666, 0.211), IRON)
		Geometry._box(controls, Vector3(0.114, 0.065, 0.019), Vector3(0.01, 0.668, 0.225), BLUE)
		Geometry._box(controls, Vector3(0.023, 0.107, 0.041), Vector3(0.10, 0.565, 0.21), IRON)
		for vent_index in range(3):
			Geometry._box(controls, Vector3(0.145, 0.012, 0.019), Vector3(-0.015, 0.512 + 0.028 * vent_index, 0.207), IRON)
	var lens := _attach_section("pump", "StatusLamp", controls)
	var lamp: MeshInstance3D
	if lens != null and lens.get_child_count() > 0:
		lamp = lens.get_child(0) as MeshInstance3D
	if lamp == null:
		lamp = Geometry._cylinder(controls, 0.036, 0.040, 0.016, Vector3(-0.094, 0.831, -0.07), AMBER, 18)
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.emission_enabled = true
	lamp.material_override = _lamp_material


func _build_product_tank() -> void:
	_product_tank = Geometry.create_tank()
	_product_tank.name = "ProductTank"
	_product_tank.position = Vector3(0.735, 0.325, -0.52)
	_product_tank.scale = Vector3.ONE * 0.56
	add_child(_product_tank)
	_product_tank.set_fill_ratio(_fill_ratio)
	var outlet := Geometry._pivot(self, "OutletAssembly", Vector3.ZERO)
	_outlet_valve = Geometry._pivot(outlet, "OutletValve", Vector3(0.735, 0.516, -0.31))
	if _attach_section("outlet", "Valve", _outlet_valve) == null:
		Geometry._pipe(_outlet_valve, Vector3(-0.059, 0, 0), Vector3(0.059, 0, 0), 0.014, AMBER)
	if _attach_section("outlet", "Body", outlet) == null:
		Geometry._pipe(outlet, Vector3(0.663, 0.445, -0.31), Vector3(0.735, 0.445, -0.31), 0.024, BLUE)
		Geometry._pipe(outlet, Vector3(0.735, 0.445, -0.31), Vector3(0.735, 0.445, -0.42), 0.024, BLUE)
		Geometry._cylinder(outlet, 0.039, 0.046, 0.084, Vector3(0.735, 0.47, -0.31), COPPER, 16)
		var outlet_elbow := Vector3(-0.81, 0.443, -0.71)
		Geometry._pipe(outlet, Vector3(-0.81, 0.443, -0.50), outlet_elbow, 0.035, COPPER)
		Geometry._pipe(outlet, outlet_elbow, Vector3(-0.81, -0.045, -0.71), 0.035, COPPER)


func _build_docking_fitting() -> void:
	var docking := Geometry._pivot(self, "DockingFitting", Vector3(0.79, 0.38, 0.0))
	if _attach_section("connection_set", "Body", docking) == null:
		Geometry._box(docking, Vector3(0.22, 0.14, 0.37), Vector3(0.027, 0.0, 0.0), IRON)
		Geometry._pipe(docking, Vector3(-0.036, 0, 0), Vector3(0.164, 0, 0), 0.058, BLUE)
	_coupling = Geometry._pivot(docking, "WaterCoupling", Vector3(0.083, 0.0, 0.0))
	if _attach_section("connection_set", "Coupling", _coupling) == null:
		Geometry._pipe(_coupling, Vector3(-0.028, 0, 0), Vector3(0.122, 0, 0), 0.044, STEEL)
		Geometry._pipe(_coupling, Vector3(0.076, 0, 0), Vector3(0.123, 0, 0), 0.070, AMBER)
	_clamp_port = _build_clamp(docking, -1.0, "PortClamp")
	_clamp_starboard = _build_clamp(docking, 1.0, "StarboardClamp")


func _build_clamp(docking: Node3D, side: float, node_name: String) -> Node3D:
	var clamp_pivot := Geometry._pivot(docking, node_name, Vector3(0.022, -0.008, side * 0.143))
	if _attach_section("connection_set", node_name, clamp_pivot) != null:
		return clamp_pivot
	Geometry._cylinder(clamp_pivot, 0.042, 0.047, 0.081, Vector3.ZERO, AMBER, 18)
	Geometry._beam(clamp_pivot, Vector3.ZERO, Vector3(0.242, 0.016, 0.0), 0.057, AMBER)
	Geometry._beam(clamp_pivot, Vector3(0.233, 0.013, 0.0), Vector3(0.252, 0.013, -side * 0.056), 0.052, STEEL)
	var pad := Geometry._box(clamp_pivot, Vector3(0.043, 0.082, 0.083), Vector3(0.24, -0.005, -side * 0.058), IRON)
	pad.rotation.y = side * 0.14
	return clamp_pivot


func _update_installation_pose() -> void:
	var opening := 0.10 if _installed else 0.56
	_clamp_port.rotation.y = opening
	_clamp_starboard.rotation.y = -opening
	_coupling.position.x = 0.141 if _installed else 0.058
	$DeckConnection.position = Vector3(0.79 + _coupling.position.x + 0.123, 0.38, 0.0)
	_update_lamp()


func _update_components() -> void:
	var installed_by_slot := {}
	for part_id in _part_ids:
		if Catalog.PARTS.has(part_id):
			installed_by_slot[Catalog.PARTS[part_id]["socket"]] = part_id
	$SeawaterIntake.visible = installed_by_slot.has("intake")
	$PumpSkid.visible = installed_by_slot.has("pump")
	$MembraneRack.visible = installed_by_slot.has("filter")
	$OutletAssembly.visible = installed_by_slot.has("outlet")
	_product_tank.visible = $OutletAssembly.visible
	$DockingFitting.visible = installed_by_slot.has("connection_set")
	var pump_id: String = installed_by_slot.get("pump", "")
	var drive_id: String = installed_by_slot.get("drive", "")
	_reduction_drive.visible = drive_id in ["drive_reduction", "drive_belt"]
	_direct_drive.visible = drive_id in ["drive", "drive_flywheel"]
	for part_id in _part_ids:
		if Catalog.PARTS.has(part_id) and part_id not in DEFAULT_COMPONENTS and part_id != "drive_reduction" and not _variant_nodes.has(part_id):
			_variant_nodes[part_id] = _build_variant(part_id)
	for part_id in _variant_nodes:
		_variant_nodes[part_id].visible = part_id in _part_ids
	var default_pump_visible := pump_id != "pump_rotary" and not _is_imported_variant(pump_id)
	_crank.visible = pump_id != "pump_rotary"
	_piston.visible = default_pump_visible
	_rod.visible = default_pump_visible
	if _default_piston_case != null:
		_default_piston_case.visible = default_pump_visible
	var intake_id: String = installed_by_slot.get("intake", "")
	if _default_intake_tip != null:
		_default_intake_tip.visible = not _is_imported_variant(intake_id)
	var filter_id: String = installed_by_slot.get("filter", "")
	if _default_membrane != null:
		_default_membrane.visible = not _is_imported_variant(filter_id)


func _update_mount() -> void:
	var floating := _mount_mode == "floating"
	$FloatingHull/Pontoons.visible = floating
	$FloatingHull/DeckFeet.visible = not floating


func _build_pressure_gauge(parent: Node3D, center: Vector3, radius: float, imported := false) -> Node3D:
	var gauge := Geometry._pivot(parent, "PressureGauge", center)
	var pointer := Geometry._pivot(gauge, "Needle", Vector3(0, 0, 0.020))
	if imported:
		var face_model := _attach_section("pump", "Gauge", gauge)
		var needle_model := _attach_section("pump", "Needle", pointer)
		if face_model and needle_model:
			return pointer
		_discard_section(face_model)
		_discard_section(needle_model)
	var body := Geometry._cylinder(gauge, radius, radius, 0.020, Vector3.ZERO, IRON, 22)
	body.rotation.x = PI * 0.5
	var face := Geometry._cylinder(gauge, radius * 0.83, radius * 0.83, 0.007, Vector3(0, 0, 0.013), IVORY, 22)
	face.rotation.x = PI * 0.5
	Geometry._box(pointer, Vector3(0.005, radius * 0.69, 0.005), Vector3(0, radius * 0.3, 0), ANTIFOULING)
	return pointer


func _build_variant(part_id: String) -> Node3D:
	var node := Geometry._pivot(self, part_id.to_pascal_case(), Vector3.ZERO)
	var part: Dictionary = Catalog.PARTS[part_id]
	if _build_imported_variant(node, part_id, part["socket"]):
		node.set_meta("three_variant", true)
		return node
	match part["socket"]:
		"intake":
			var radius := 0.11 + float(part["kg"]) * 0.0016
			Geometry._cylinder(node, radius * 0.84, radius, 0.13, Vector3(-0.754, -0.21, -0.14), BLUE if "light" in part["tags"] else STEEL, 26)
			for collar in range(3 if part_id == "intake_screen" else 1):
				Geometry._cylinder(node, radius, radius, 0.020, Vector3(-0.754, -0.145 - collar * 0.046, -0.14), IRON, 24)
		"pump":
			var cylinders := 1 if part_id == "pump_rotary" else (2 if part_id == "pump_twin" else 3)
			var pistons: Array[Node3D] = []
			for index in range(cylinders):
				var shift := float(index) * 0.14
				var module_y := 0.49 if part_id == "pump_rotary" else 0.53
				Geometry._cylinder(node, 0.066, 0.075, 0.19, Vector3(0.23 + shift, module_y, 0.365), BLUE, 22)
				Geometry._pipe(node, Vector3(0.23 + shift, 0.52, 0.30), Vector3(0.23 + shift, 0.52, 0.225), 0.018, COPPER)
				if part_id != "pump_rotary":
					var piston := Geometry._cylinder(node, 0.021, 0.022, 0.16, Vector3(0.23 + shift, 0.677, 0.365), STEEL, 16)
					pistons.append(piston)
			_working_pistons[part_id] = pistons
			if part_id == "pump_rotary":
				var rotor := Geometry._pivot(node, "RotaryPumpShaft", Vector3(0.133, 0.66, 0.366))
				_axial_cylinder(rotor, -0.075, 0.075, 0.029, 0.029, 0.0, 0.0, STEEL)
				for index in range(4):
					var ray := Vector3.UP.rotated(Vector3.RIGHT, float(index) * TAU / 4.0)
					Geometry._box(rotor, Vector3(0.046, 0.027, 0.027), ray * 0.056, AMBER)
				_working_rotors[part_id] = rotor
		"filter":
			var barrels := 1 if part_id == "filter_cartridge" else (2 if part_id == "filter_parallel" else 3)
			for index in range(barrels):
				var cap_z := -0.57 + float(index) * 0.15
				_axial_cylinder(node, -0.43, 0.49, 0.059, 0.061, 0.942, cap_z, MEMBRANE)
				_axial_cylinder(node, 0.453, 0.51, 0.062, 0.063, 0.942, cap_z, IVORY)
		"outlet":
			var width := 0.11 + float(part["kg"]) * 0.0027
			Geometry._pipe(node, Vector3(-0.80, 0.531, -0.41), Vector3(-0.80 + width, 0.531, -0.41), 0.026, COPPER)
			if part_id == "outlet_nonreturn":
				Geometry._box(node, Vector3(0.105, 0.092, 0.079), Vector3(-0.65, 0.531, -0.41), AMBER)
			else:
				for port in range(4 if part_id == "outlet_manifold" else 2):
					var tap := Vector3(-0.77 + float(port) * 0.075, 0.531, -0.41)
					Geometry._pipe(node, tap, tap + Vector3(0.0, 0.0, -0.091), 0.017, STEEL)
		"connection_set":
			var material := STEEL if "rigid" in part["tags"] else BLUE
			Geometry._pipe(node, Vector3(0.754, 0.391, 0), Vector3(0.906, 0.391, 0), 0.074, material)
			if part_id != "connection_rigid":
				for ring in range(4):
					var x_offset := 0.759 + float(ring) * 0.047
					_axial_cylinder(node, x_offset, x_offset + 0.014, 0.079, 0.079, 0.391, 0.0, AMBER)
		"drive":
			if part_id == "drive_belt":
				Geometry._pipe(node, Vector3(-0.389, 0.68, 0.37), Vector3(-0.389, 0.68, 0.69), 0.020, IRON)
				Geometry._pipe(node, Vector3(-0.389, 0.77, 0.37), Vector3(-0.389, 0.77, 0.69), 0.020, IRON)
			else:
				var flywheel := Geometry._pivot(node, "Flywheel", Vector3(-0.19, CRANK_CENTER.y, CRANK_CENTER.z))
				var rim := TorusMesh.new()
				rim.inner_radius = 0.138
				rim.outer_radius = 0.183
				rim.rings = 26
				rim.ring_segments = 10
				Geometry._mesh(flywheel, rim, Vector3.ZERO, AMBER).rotation.z = PI * 0.5
				for spoke in range(5):
					var direction := Vector3.UP.rotated(Vector3.RIGHT, float(spoke) * TAU / 5.0)
					Geometry._pipe(flywheel, Vector3.ZERO, direction * 0.16, 0.017, STEEL)
				_working_rotors[part_id] = flywheel
		"instrument":
			var gauge_count := 1 if part_id == "instrument_gauge" else 2
			Geometry._box(node, Vector3(0.25, 0.15, 0.065), Vector3(0.40, 0.96, -0.22), IRON)
			for index in range(gauge_count):
				_build_pressure_gauge(node, Vector3(0.34 + float(index) * 0.112, 0.964, -0.176), 0.039)
		"brace":
			for side in [-1.0, 1.0]:
				var support_position := Vector3(0.020, 0.337, side * 0.59)
				var support := Geometry._box(node, Vector3(1.38, 0.041, 0.073), support_position, IRON if part_id == "brace_rubber" else AMBER)
				if part_id == "brace_cross":
					support.rotation.y = side * 0.29
	return node


func _build_imported_variant(node: Node3D, part_id: String, socket: String) -> bool:
	var body := _attach_section(part_id, "Body", node)
	match socket:
		"intake":
			if body == null:
				return false
			body.position = $SeawaterIntake.position
		"drive":
			if part_id == "drive_flywheel":
				var rotor := _attach_section(part_id, "Rotor", node)
				if rotor == null:
					return false
				rotor.position = Vector3(-0.19, CRANK_CENTER.y, CRANK_CENTER.z)
				_working_rotors[part_id] = rotor
				return true
		"pump":
			if body == null:
				return false
			if part_id == "pump_rotary":
				var rotor := _attach_section(part_id, "Rotor", node)
				if rotor == null:
					_discard_section(body)
					return false
				rotor.name = "RotaryPumpShaft"
				rotor.position = Vector3(0.133, 0.66, 0.366)
				_working_rotors[part_id] = rotor
			else:
				var pistons: Array[Node3D] = []
				for index in range(2 if part_id == "pump_twin" else 3):
					var piston := _attach_section(part_id, "Piston", node)
					if piston == null:
						_discard_section(body)
						for previous in pistons:
							_discard_section(previous)
						return false
					piston.position = Vector3(0.23 + float(index) * 0.14, 0.677, 0.365)
					pistons.append(piston)
				_working_pistons[part_id] = pistons
	return body != null


func _is_imported_variant(part_id: String) -> bool:
	var node: Node3D = _variant_nodes.get(part_id)
	return node != null and node.has_meta("three_variant")


static func _attach_section(asset_id: String, section_name: String, target: Node3D) -> Node3D:
	var path := MODEL_PATH + asset_id + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var asset := ResourceLoader.load(path, "PackedScene") as PackedScene
	if asset == null:
		return null
	var instance := asset.instantiate() as Node3D
	var section := instance.get_node_or_null("Sections/" + section_name) as Node3D
	if section != null:
		_clear_import_owners(section)
		section.get_parent().remove_child(section)
		target.add_child(section, true)
	instance.free()
	return section


static func _clear_import_owners(node: Node) -> void:
	node.owner = null
	for child: Node in node.get_children():
		_clear_import_owners(child)


static func _discard_section(section: Node3D) -> void:
	if section != null:
		section.free()


func _update_lamp() -> void:
	var lamp_color := Color("#d2a359")
	if _installed:
		lamp_color = Color("#83ba94") if _running else Color("#69a2a4")
	_lamp_material.albedo_color = lamp_color
	_lamp_material.emission = lamp_color
	_lamp_material.emission_energy_multiplier = 0.75 if _installed and _running else 0.28


func _update_drive_pose() -> void:
	_motor_fan.rotation.x = _drive_angle
	_drive_output_gear.rotation.x = _drive_angle
	_drive_input_gear.rotation.x = -_drive_angle * REDUCTION_RATIO
	_crank.rotation.x = _drive_angle
	for part_id in _part_ids:
		var rotor: Node3D = _working_rotors.get(part_id)
		if rotor != null:
			rotor.rotation.x = _drive_angle
		var pistons: Array = _working_pistons.get(part_id, [])
		for cylinder in range(pistons.size()):
			pistons[cylinder].position.y = 0.677 + 0.046 * sin(_drive_angle + float(cylinder) * TAU / pistons.size())
	var crank_pin := CRANK_CENTER + Vector3(0.071, CRANK_THROW, 0.0).rotated(Vector3.RIGHT, _drive_angle)
	var sideways := crank_pin.z - CRANK_CENTER.z
	var vertical := sqrt(CONNECTING_ROD_LENGTH * CONNECTING_ROD_LENGTH - sideways * sideways)
	var piston_pin := Vector3(crank_pin.x, crank_pin.y - vertical, CRANK_CENTER.z)
	var rod_axis := crank_pin - piston_pin
	_piston.position.y = piston_pin.y - 0.024
	_rod.position = (crank_pin + piston_pin) * 0.5
	_rod.basis = Basis(Quaternion(Vector3.UP, rod_axis.normalized())).scaled_local(Vector3(1, rod_axis.length(), 1))


static func _axial_cylinder(
	parent: Node3D, from_x: float, to_x: float, front_radius: float, rear_radius: float,
	height: float, depth: float, color: Color
) -> void:
	var cylinder := Geometry._cylinder(
		parent, front_radius, rear_radius, to_x - from_x,
		Vector3((from_x + to_x) * 0.5, height, depth), color, 28
	)
	cylinder.rotation.z = -PI * 0.5
