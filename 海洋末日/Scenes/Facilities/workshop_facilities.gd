extends RefCounted

const Geometry = preload("res://Scenes/Platform/platform_visuals.gd")
const ThreeAssets := preload("res://Scenes/Construction/three_equipment_assets.gd")
const StarterMesh := preload("res://Scenes/Construction/three_starter_asset.gd")
const IRON := Color("#39484c")
const STEEL := Color("#637476")
const FRAME := Color("#477778")
const IVORY := Color("#c7beb0")
const AMBER := Color("#c19548")
const COPPER := Color("#9f7b52")
const BLUE := Color("#568a98")
const GREEN := Color("#5c927e")
const RUBBER := Color("#333c3b")
const ANTIFOULING := Color("#773f35")


class Facility extends Node3D:
	const PRESSURE_ORDERS := ["boiler", "heat_boiler", "steam_heat_recovery", "steam_bypass", "turbine", "evaporation", "condensation"]
	const LIQUID_ORDERS := ["chemistry", "desalination", "distillation", "concentrate_brine", "wash_salvage", "filter_wash_slurry", "polish_service_water"]

	var rotor: Node3D
	var needle: Node3D
	var steam_valve: Node3D
	var pump_plunger: Node3D
	var press_ram: Node3D
	var press_start := Vector3.ZERO
	var lid: Node3D
	var drawer: Node3D
	var lamp: StandardMaterial3D
	var active_color := Color("#87d5a3")
	var idle_color := Color("#536b56")
	var lid_angle := PI * 0.53
	var drawer_extension := 0.23
	var _running := false
	var _open := false
	var _phase := 0.0
	var _speed := 0.0
	var _plunger_phase := 0.0
	var _work_time := 0.0
	var _process_kind := "energy"
	var _pressure_bar := 0.0

	func set_active(value: bool) -> void:
		if value and not _running:
			_work_time = 0.0
		_running = value

	func set_process_kind(kind: String, pressure_bar: float = 0.0) -> void:
		if _process_kind != kind:
			_work_time = 0.0
		_process_kind = kind
		_pressure_bar = maxf(pressure_bar, 0.0)

	func set_open(value: bool) -> void:
		_open = value

	func _process(delta: float) -> void:
		var steam_work := _process_kind in PRESSURE_ORDERS or _process_kind == "phase"
		var liquid_work := _process_kind in LIQUID_ORDERS
		if _running:
			_work_time += delta
		_speed = move_toward(_speed, _rotor_target_speed(steam_work, liquid_work), delta * 24.0)
		_phase = fposmod(_phase + _speed * delta, TAU)
		if rotor != null:
			rotor.rotation.z = _phase
		if steam_valve != null:
			var valve_rotation := PI * 0.43 if _running and steam_work else 0.0
			steam_valve.rotation.y = move_toward(steam_valve.rotation.y, valve_rotation, delta * 4.2)
		if pump_plunger != null:
			var pump_primed := _running and liquid_work and _work_time >= 0.22
			if pump_primed:
				_plunger_phase = fposmod(_plunger_phase + delta * 15.0, TAU)
			var stroke := (0.5 - 0.5 * cos(_plunger_phase)) * 0.058 if pump_primed else 0.0
			pump_plunger.position.x = move_toward(pump_plunger.position.x, stroke, delta * 0.32)
		if press_ram != null:
			var stroke := (0.5 - 0.5 * cos(_work_time * 8.0)) * 0.12 if _running else 0.0
			press_ram.position = press_ram.position.move_toward(press_start + Vector3.DOWN * stroke, delta * 0.60)
		if needle != null:
			var reading := -0.7 + minf(_pressure_bar / 8.0, 1.0) * 1.63
			if _running and liquid_work and _work_time >= 0.22:
				reading = maxf(reading, -0.16 + sin(_plunger_phase) * 0.30)
			needle.rotation.z = move_toward(needle.rotation.z, reading, delta * 4.5)
		if lid != null:
			lid.rotation.y = move_toward(lid.rotation.y, lid_angle if _open else 0.0, delta * 3.5)
		if drawer != null:
			drawer.position.z = move_toward(drawer.position.z, drawer_extension if _open else 0.0, delta * 0.8)
		if lamp != null:
			var intensity := 0.17
			if _running:
				intensity = 1.1 + sin(_phase) * 0.26
			elif _open:
				intensity = 0.66
			var cycle_color := Color("#e4b767") if steam_work else (Color("#7dd4c4") if liquid_work else active_color)
			lamp.albedo_color = cycle_color if _running or _open else idle_color
			lamp.emission = lamp.albedo_color
			lamp.emission_energy_multiplier = intensity

	func _rotor_target_speed(steam_work: bool, liquid_work: bool) -> float:
		if not _running or liquid_work:
			return 0.0
		if steam_work:
			return 15.0 if _work_time >= 0.26 and _process_kind == "turbine" else 0.0
		match _process_kind:
			"research":
				return 2.2
			"materials":
				return 6.3
		return 10.0


static func create_industry() -> Node3D:
	var model := Facility.new()
	model.name = "IndustrialBench"
	var imported := ThreeAssets.install("starter_industry", model)
	if imported != null:
		model.press_ram = imported.find_child("PressRam", true, false) as Node3D
		if model.press_ram != null:
			model.press_start = model.press_ram.position
		_lamp(model, Vector3(0.36, 0.72, 0.14), Color("#e4b767"), Color("#977248"))
		return model
	_base(model, Vector3(0.96, 0.10, 0.83))
	for side in [-1.0, 1.0]:
		Geometry._box(model, Vector3(0.12, 0.20, 0.67), Vector3(side * 0.36, 0.18, 0.0), IRON)
	Geometry._box(model, Vector3(0.91, 0.10, 0.73), Vector3(0, 0.264, 0), STEEL)
	Geometry._box(model, Vector3(0.29, 0.43, 0.51), Vector3(0.281, 0.438, -0.094), FRAME)
	Geometry._box(model, Vector3(0.25, 0.30, 0.03), Vector3(0.281, 0.471, 0.167), IVORY)
	Geometry._box(model, Vector3(0.189, 0.10, 0.013), Vector3(0.281, 0.498, 0.187), IRON)
	Geometry._box(model, Vector3(0.115, 0.043, 0.016), Vector3(0.277, 0.498, 0.195), BLUE)
	for index in range(3):
		Geometry._box(model, Vector3(0.027, 0.023, 0.014), Vector3(0.217 + index * 0.058, 0.410, 0.197), AMBER if index == 0 else FRAME)
	_cabinet_vents(model, Vector3(0.304, 0.354, 0.174), 3)
	_lamp(model, Vector3(0.390, 0.663, 0.017), Color("#e4b767"), Color("#977248"))
	_build_industrial_vessel(model)
	_build_industrial_drive(model)
	_build_industrial_pump(model)
	return model


static func _build_industrial_vessel(model: Facility) -> void:
	var vessel := Geometry._pivot(model, "CeramicVessel", Vector3(-0.208, 0.0, -0.081))
	Geometry._cylinder(vessel, 0.174, 0.179, 0.259, Vector3(0, 0.435, 0), IVORY, 32)
	Geometry._cylinder(vessel, 0.186, 0.19, 0.055, Vector3(0, 0.309, 0), IRON, 30)
	Geometry._cylinder(vessel, 0.187, 0.180, 0.037, Vector3(0, 0.569, 0), STEEL, 32)
	Geometry._cylinder(vessel, 0.131, 0.166, 0.093, Vector3(0, 0.63, 0), FRAME, 30)
	Geometry._cylinder(vessel, 0.041, 0.057, 0.101, Vector3(0, 0.715, 0), COPPER, 20)
	for bolt in range(6):
		var ring := Vector2.from_angle(float(bolt) * TAU / 6.0) * 0.166
		Geometry._bolt(vessel, Vector3(ring.x, 0.592, ring.y), 0.014)
	Geometry._pipe(vessel, Vector3(-0.098, 0.61, 0.02), Vector3(-0.098, 0.61, 0.154), 0.016, COPPER)
	var gauge := Geometry._pivot(vessel, "PressureScale", Vector3(-0.098, 0.617, 0.169))
	var backing := Geometry._cylinder(gauge, 0.049, 0.049, 0.023, Vector3.ZERO, IRON, 22)
	backing.rotation.x = PI * 0.5
	var face := Geometry._cylinder(gauge, 0.041, 0.041, 0.007, Vector3(0, 0, 0.013), IVORY, 22)
	face.rotation.x = PI * 0.5
	model.needle = Geometry._pivot(gauge, "Needle", Vector3(0, 0, 0.020))
	Geometry._box(model.needle, Vector3(0.005, 0.038, 0.005), Vector3(0, 0.012, 0), COPPER)
	for index in range(5):
		var angle := -PI * 0.70 + index * PI * 0.35
		var mark := Vector3(-sin(angle), cos(angle), 0.0)
		var tick := Geometry._box(gauge, Vector3(0.003, 0.007, 0.004), mark * 0.032 + Vector3(0, 0, 0.020), IRON)
		tick.rotation.z = angle
	Geometry._pipe(model, Vector3(-0.208, 0.775, -0.081), Vector3(0.127, 0.775, -0.081), 0.020, COPPER)
	Geometry._pipe(model, Vector3(0.127, 0.775, -0.081), Vector3(0.127, 0.570, -0.081), 0.020, COPPER)
	Geometry._pipe(model, Vector3(-0.107, 0.349, 0.038), Vector3(0.152, 0.349, 0.038), 0.024, BLUE)
	Geometry._cylinder(model, 0.034, 0.042, 0.034, Vector3(0.027, 0.775, -0.081), IRON, 18)
	Geometry._cylinder(model, 0.018, 0.018, 0.050, Vector3(0.027, 0.802, -0.081), COPPER, 16)
	model.steam_valve = Geometry._pivot(model, "SteamValve", Vector3(0.027, 0.831, -0.081))
	Geometry._beam(model.steam_valve, Vector3(-0.068, 0.0, 0.0), Vector3(0.064, 0.0, 0.0), 0.022, AMBER)
	Geometry._box(model.steam_valve, Vector3(0.040, 0.022, 0.034), Vector3(0.048, 0.0, 0.0), IRON)


static func _build_industrial_drive(model: Facility) -> void:
	var housing := Geometry._pivot(model, "DriveAndGuard", Vector3(-0.16, 0.328, 0.260))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.077
	ring.outer_radius = 0.101
	ring.rings = 26
	ring.ring_segments = 10
	var guard := Geometry._mesh(housing, ring, Vector3.ZERO, IRON)
	guard.rotation.x = PI * 0.5
	Geometry._box(housing, Vector3(0.22, 0.045, 0.16), Vector3(0, -0.085, 0), FRAME)
	model.rotor = Geometry._pivot(housing, "DriveRotor", Vector3(0, 0, 0.021))
	for index in range(6):
		var angle := float(index) * TAU / 6.0
		var radial := Vector3(-sin(angle), cos(angle), 0)
		var spoke := Geometry._box(model.rotor, Vector3(0.028, 0.065, 0.022), radial * 0.036, STEEL)
		spoke.rotation.z = angle
	var cap := Geometry._cylinder(housing, 0.024, 0.024, 0.037, Vector3(0, 0, 0.041), AMBER, 20)
	cap.rotation.x = PI * 0.5


static func _build_industrial_pump(model: Facility) -> void:
	var assembly := Geometry._pivot(model, "LiquidDosingPump", Vector3(0.117, 0.342, 0.321))
	Geometry._box(assembly, Vector3(0.27, 0.044, 0.122), Vector3(0.077, -0.042, 0.0), FRAME)
	for pipe_z in [-0.034, 0.034]:
		Geometry._pipe(assembly, Vector3(-0.055, -0.021, pipe_z), Vector3(0.199, -0.021, pipe_z), 0.009, STEEL)
	Geometry._cylinder(assembly, 0.039, 0.047, 0.092, Vector3(-0.016, 0.0, 0.0), BLUE, 24).rotation.z = PI * 0.5
	Geometry._pipe(assembly, Vector3(-0.064, 0.0, 0.0), Vector3(-0.064, 0.0, -0.092), 0.013, COPPER)
	Geometry._pipe(assembly, Vector3(0.172, 0.0, 0.0), Vector3(0.172, 0.0, -0.091), 0.013, COPPER)
	model.pump_plunger = Geometry._pivot(assembly, "MeteringPlunger", Vector3.ZERO)
	Geometry._pipe(model.pump_plunger, Vector3(-0.009, 0.0, 0.0), Vector3(0.088, 0.0, 0.0), 0.013, STEEL)
	Geometry._cylinder(model.pump_plunger, 0.034, 0.038, 0.031, Vector3(0.078, 0.0, 0.0), AMBER, 20).rotation.z = PI * 0.5


static func create_medical() -> Node3D:
	var model := Facility.new()
	model.name = "MedicalCabinet"
	if ThreeAssets.install("starter_medical", model) != null:
		_lamp(model, Vector3(-0.31, 0.49, 0.20), Color("#8ed6b1"), Color("#598571"))
		return model
	_base(model, Vector3(0.91, 0.081, 0.73))
	Geometry._box(model, Vector3(0.80, 0.84, 0.40), Vector3(0, 0.479, -0.021), IVORY)
	Geometry._box(model, Vector3(0.73, 0.76, 0.044), Vector3(0, 0.478, 0.188), BLUE)
	Geometry._box(model, Vector3(0.79, 0.060, 0.43), Vector3(0, 0.913, -0.022), FRAME)
	Geometry._box(model, Vector3(0.25, 0.042, 0.305), Vector3(0.24, 0.952, -0.053), IRON)
	Geometry._box(model, Vector3(0.172, 0.12, 0.247), Vector3(0.24, 1.023, -0.053), IVORY)
	Geometry._pipe(model, Vector3(0.178, 1.100, -0.058), Vector3(0.302, 1.100, -0.058), 0.014, IRON)
	for level in [0.41, 0.63, 0.80]:
		Geometry._box(model, Vector3(0.681, 0.023, 0.139), Vector3(0, level, 0.242), STEEL)
		for item in range(4):
			var bottle := Vector3(-0.225 + float(item) * 0.138, float(level) + 0.062, 0.239)
			Geometry._cylinder(model, 0.027, 0.034, 0.09, bottle, GREEN if item == 0 else IVORY, 16)
			Geometry._cylinder(model, 0.019, 0.019, 0.021, bottle + Vector3(0, 0.055, 0), FRAME, 14)
	_add_medical_door(model)
	_build_lower_treatment_drawer(model)
	_lamp(model, Vector3(-0.251, 0.947, 0.119), Color("#8ed6b1"), Color("#598571"))
	return model


static func _add_medical_door(model: Facility) -> void:
	model.lid = Geometry._pivot(model, "MedicineDoor", Vector3(-0.353, 0, 0.352))
	model.lid_angle = -PI * 0.50
	for x in [0.008, 0.649]:
		Geometry._box(model.lid, Vector3(0.037, 0.511, 0.045), Vector3(x, 0.654, 0), FRAME)
	for y in [0.411, 0.878]:
		Geometry._box(model.lid, Vector3(0.683, 0.047, 0.045), Vector3(0.329, y, 0), FRAME)
	_glass(model.lid, Vector3(0.615, 0.431, 0.014), Vector3(0.332, 0.645, 0.0))
	Geometry._box(model.lid, Vector3(0.157, 0.155, 0.022), Vector3(0.330, 0.685, 0.023), GREEN)
	Geometry._box(model.lid, Vector3(0.093, 0.031, 0.01), Vector3(0.330, 0.685, 0.039), IVORY)
	Geometry._box(model.lid, Vector3(0.031, 0.093, 0.01), Vector3(0.330, 0.685, 0.039), IVORY)
	Geometry._pipe(model.lid, Vector3(0.612, 0.560, 0.047), Vector3(0.612, 0.687, 0.047), 0.013, IRON)
	for y in [0.505, 0.807]:
		Geometry._cylinder(model, 0.017, 0.018, 0.048, Vector3(-0.355, y, 0.353), IRON, 14)


static func _build_lower_treatment_drawer(model: Facility) -> void:
	model.drawer = Geometry._pivot(model, "TreatmentDrawer", Vector3.ZERO)
	model.drawer_extension = 0.24
	Geometry._box(model.drawer, Vector3(0.620, 0.128, 0.225), Vector3(0, 0.244, 0.199), BLUE)
	Geometry._box(model.drawer, Vector3(0.679, 0.123, 0.025), Vector3(0, 0.255, 0.318), IVORY)
	Geometry._pipe(model.drawer, Vector3(-0.087, 0.269, 0.350), Vector3(0.087, 0.269, 0.350), 0.015, IRON)
	Geometry._box(model.drawer, Vector3(0.382, 0.044, 0.161), Vector3(0, 0.321, 0.186), RUBBER)
	for index in range(3):
		Geometry._box(model.drawer, Vector3(0.09, 0.030, 0.105), Vector3(-0.118 + index * 0.112, 0.355, 0.186), IVORY)


static func create_storage() -> Node3D:
	var model := Facility.new()
	model.name = "StoresRack"
	if ThreeAssets.install("starter_storage", model) != null:
		_lamp(model, Vector3(0.28, 0.91, 0.24), Color("#88cecd"), Color("#557777"))
		return model
	_base(model, Vector3(0.96, 0.083, 0.75))
	for x in [-0.428, 0.428]:
		for z in [-0.321, 0.287]:
			Geometry._box(model, Vector3(0.069, 0.91, 0.066), Vector3(x, 0.516, z), IRON)
			Geometry._bolt(model, Vector3(x, 0.981, z), 0.020)
	for level in [0.15, 0.42, 0.68, 0.969]:
		Geometry._box(model, Vector3(0.876, 0.063, 0.646), Vector3(0, level, -0.025), FRAME)
		Geometry._box(model, Vector3(0.874, 0.029, 0.045), Vector3(0, float(level) + 0.040, 0.303), STEEL)
	Geometry._beam(model, Vector3(-0.406, 0.176, -0.325), Vector3(0.4, 0.942, -0.325), 0.031, STEEL)
	Geometry._beam(model, Vector3(0.406, 0.176, -0.349), Vector3(-0.4, 0.942, -0.349), 0.031, STEEL)
	for index in range(3):
		var color: Color = [BLUE, GREEN, IVORY][index]
		_bin(model, Vector3(-0.262 + index * 0.262, 0.724, 0.030), color, Vector3(0.216, 0.152, 0.38))
	_bin(model, Vector3(-0.209, 0.458, 0.018), BLUE, Vector3(0.314, 0.156, 0.435))
	_bin(model, Vector3(0.185, 0.458, -0.022), AMBER, Vector3(0.299, 0.160, 0.349))
	model.drawer = Geometry._pivot(model, "InventoryDrawer", Vector3.ZERO)
	model.drawer_extension = 0.218
	_bin(model.drawer, Vector3(0, 0.194, 0.015), IVORY, Vector3(0.687, 0.151, 0.431))
	Geometry._pipe(model.drawer, Vector3(-0.119, 0.280, 0.249), Vector3(0.119, 0.280, 0.249), 0.016, IRON)
	Geometry._box(model, Vector3(0.255, 0.087, 0.176), Vector3(0.201, 1.029, 0.028), IRON)
	Geometry._box(model, Vector3(0.150, 0.05, 0.018), Vector3(0.184, 1.038, 0.119), BLUE)
	_lamp(model, Vector3(0.297, 1.079, 0.081), Color("#88cecd"), Color("#557777"))
	return model


static func create_floating_platform() -> Node3D:
	var platform := Node3D.new()
	platform.name = "FacilityFloat"
	if StarterMesh.attach("facility_float", platform):
		var mount := platform.get_node_or_null("FacilityMount") as Node3D
		var shore := platform.get_node_or_null("ShoreSide") as Node3D
		var coupler := platform.get_node_or_null("Coupler") as Node3D
		if mount and shore and coupler:
			for attachment: Node3D in [mount, shore, coupler]:
				var attachment_name := String(attachment.name)
				var attachment_position := attachment.position
				attachment.free()
				Geometry._marker(platform, attachment_name, attachment_position)
			return platform
		for imported_child: Node in platform.get_children():
			imported_child.free()
	for side in [-1.0, 1.0]:
		var pontoon_z: float = side * 0.386
		var belly := Geometry._cylinder(platform, 0.147, 0.147, 0.83, Vector3(0, -0.011, pontoon_z), FRAME, 32)
		belly.rotation.z = PI * 0.5
		for end in [-1.0, 1.0]:
			var nose := Geometry._cylinder(platform, 0.065, 0.147, 0.215, Vector3(end * 0.515, -0.011, pontoon_z), FRAME, 28)
			nose.rotation.z = -end * PI * 0.5
			var collar := Geometry._cylinder(platform, 0.151, 0.151, 0.034, Vector3(end * 0.304, -0.011, pontoon_z), STEEL, 28)
			collar.rotation.z = PI * 0.5
			Geometry._box(platform, Vector3(0.17, 0.11, 0.23), Vector3(end * 0.306, 0.131, pontoon_z), IRON)
			Geometry._bolt(platform, Vector3(end * 0.306, 0.226, pontoon_z), 0.025)
		Geometry._box(platform, Vector3(0.86, 0.029, 0.187), Vector3(0, -0.124, pontoon_z), ANTIFOULING)
		Geometry._pipe(platform, Vector3(-0.419, 0.032, pontoon_z + side * 0.134), Vector3(0.423, 0.032, pontoon_z + side * 0.134), 0.026, RUBBER)
	Geometry._box(platform, Vector3(1.08, 0.093, 0.95), Vector3(0, 0.188, 0), IRON)
	Geometry._box(platform, Vector3(1.044, 0.042, 0.921), Vector3(0, 0.251, 0), STEEL)
	for index in range(7):
		var rung_z := (float(index) - 3.0) * 0.091
		Geometry._box(platform, Vector3(0.16, 0.028, 0.056), Vector3(0.547, 0.271, rung_z), STEEL)
	Geometry._box(platform, Vector3(0.062, 0.044, 0.668), Vector3(0.63, 0.267, 0), AMBER)
	for rail_side in [-1.0, 1.0]:
		var rail_z: float = rail_side * 0.465
		Geometry._pipe(platform, Vector3(-0.491, 0.27, rail_z), Vector3(-0.491, 0.49, rail_z), 0.017, STEEL)
		Geometry._pipe(platform, Vector3(-0.09, 0.27, rail_z), Vector3(-0.09, 0.49, rail_z), 0.017, STEEL)
		Geometry._pipe(platform, Vector3(-0.491, 0.49, rail_z), Vector3(-0.09, 0.49, rail_z), 0.017, STEEL)
	Geometry._box(platform, Vector3(0.095, 0.077, 0.17), Vector3(0.56, 0.209, 0.361), IRON)
	Geometry._pipe(platform, Vector3(0.58, 0.209, 0.361), Vector3(0.65, 0.209, 0.361), 0.034, COPPER)
	Geometry._pipe(platform, Vector3(0.617, 0.209, 0.361), Vector3(0.635, 0.209, 0.361), 0.046, AMBER)
	Geometry._marker(platform, "FacilityMount", Vector3(0, 0.272, 0))
	Geometry._marker(platform, "ShoreSide", Vector3(0.66, 0.289, 0))
	Geometry._marker(platform, "Coupler", Vector3(0.65, 0.209, 0.361))
	return platform


static func _base(model: Node3D, size: Vector3) -> void:
	Geometry._box(model, size, Vector3(0, size.y * 0.5 + 0.007, 0), IRON)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var foot := Vector3(x * (size.x * 0.5 - 0.07), 0.018, z * (size.z * 0.5 - 0.067))
			Geometry._box(model, Vector3(0.106, 0.04, 0.10), foot, STEEL)
			Geometry._bolt(model, Vector3(foot.x, size.y + 0.022, foot.z), 0.024)


static func _bin(parent: Node3D, local_offset: Vector3, color: Color, size: Vector3) -> void:
	var bin := Geometry._pivot(parent, "StockBin", local_offset)
	Geometry._box(bin, size, Vector3(0, size.y * 0.5, 0), color)
	Geometry._box(bin, Vector3(size.x + 0.012, 0.030, size.z + 0.012), Vector3(0, size.y - 0.010, 0), STEEL)
	Geometry._box(bin, Vector3(size.x * 0.45, 0.053, 0.012), Vector3(0, size.y * 0.53, size.z * 0.5 + 0.005), IRON)
	Geometry._box(bin, Vector3(size.x * 0.31, 0.022, 0.009), Vector3(0, size.y * 0.53, size.z * 0.5 + 0.013), IVORY)


static func _cabinet_vents(parent: Node3D, center: Vector3, count: int) -> void:
	for index in range(count):
		Geometry._box(parent, Vector3(0.106, 0.007, 0.012), center + Vector3(0, index * 0.015, 0), IRON)


static func _lamp(model: Facility, local_offset: Vector3, active_color: Color, idle_color: Color) -> void:
	Geometry._cylinder(model, 0.033, 0.038, 0.032, local_offset, IRON, 18)
	var bulb := Geometry._cylinder(model, 0.022, 0.024, 0.027, local_offset + Vector3(0, 0.025, 0), GREEN, 18)
	model.active_color = active_color
	model.idle_color = idle_color
	model.lamp = StandardMaterial3D.new()
	model.lamp.albedo_color = idle_color
	model.lamp.emission_enabled = true
	model.lamp.emission = idle_color
	model.lamp.emission_energy_multiplier = 0.17
	bulb.material_override = model.lamp


static func _glass(parent: Node3D, size: Vector3, local_offset: Vector3) -> void:
	var pane := Geometry._box(parent, size, local_offset, BLUE)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.30, 0.61, 0.62, 0.19)
	material.roughness = 0.19
	pane.material_override = material
