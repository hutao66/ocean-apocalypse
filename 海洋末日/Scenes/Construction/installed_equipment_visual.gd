extends RefCounted

const G = preload("res://Scenes/Platform/platform_visuals.gd")
const ExpeditionEquipment := preload("res://Scenes/Construction/expedition_equipment_visual.gd")
const ThreeAssets := preload("res://Scenes/Construction/three_equipment_assets.gd")
const StarterMesh := preload("res://Scenes/Construction/three_starter_asset.gd")
const FRAME := Color("#477778")
const IRON := Color("#39464a")
const STEEL := Color("#647477")
const IVORY := Color("#c7beb0")
const COPPER := Color("#a98964")
const AMBER := Color("#c49143")
const BLUE := Color("#527f91")
const GREEN := Color("#69876b")
const SOIL := Color("#695041")
const WOOD := Color("#a58c6e")
const RUBBER := Color("#343d3c")
const WATER := Color("#3a828d")
const RED := Color("#984b3a")
const REVIVAL_PICK_BOUNDS := AABB(Vector3(-0.70, 0.12, -0.66), Vector3(1.50, 1.09, 1.49))
const EEL_GENERATOR_SCENE := preload("res://Assets/Equipment/eel_generator.glb")
const BlenderModels := {
	"organic_mill": preload("res://Assets/Equipment/organic_mill.glb"),
	"fermentation_vat": preload("res://Assets/Equipment/fermentation_vat.glb"),
	"biopolymer_press": preload("res://Assets/Equipment/biopolymer_press.glb"),
	"isotope_analyzer": preload("res://Assets/Equipment/isotope_analyzer.glb"),
	"air_separator": preload("res://Assets/Equipment/air_separator.glb"),
	"gas_compressor": preload("res://Assets/Equipment/gas_compressor.glb"),
	"scrubber": preload("res://Assets/Equipment/scrubber.glb"),
}
const Drives := {
	"organic_mill": [["DriveRoller", Vector3.RIGHT, 0.62], ["ReturnRoller", Vector3.RIGHT, -0.62]],
	"fermentation_vat": [["Agitator", Vector3.UP, 0.48]],
	"isotope_analyzer": [["SampleCarousel", Vector3.UP, 0.31]],
	"air_separator": [["IntakeFan", Vector3.BACK, 1.0]],
	"gas_compressor": [["CompressorFlywheel", Vector3.BACK, 0.74]],
	"scrubber": [["ScrubberValve", Vector3.UP, 0.34]],
}

static var _eel_mesh: ArrayMesh
static var _eel_shader: Shader
static var _animal_mesh: SphereMesh

class Swimmer extends Node3D:
	var center: Vector3
	var radius: Vector2
	var pace: float
	var phase: float
	var tail: Node3D
	var skin: ShaderMaterial
	var rooted := false
	var _tail_phase := 0.0

	func swim(delta: float) -> void:
		phase = fposmod(phase + delta * pace, TAU)
		_tail_phase = fposmod(_tail_phase + delta * (4.8 if tail else 3.6), TAU)
		if rooted:
			position = center
			rotation.z = 0.11 * sin(phase)
			return
		position = center + Vector3(cos(phase) * radius.x, sin(phase * 2.0) * 0.024, sin(phase) * radius.y)
		rotation.y = atan2(-cos(phase) * radius.y, -sin(phase) * radius.x)
		if tail:
			tail.rotation.y = sin(_tail_phase) * 0.52
		if skin:
			skin.set_shader_parameter("swim_phase", _tail_phase)


class EquipmentVisual extends Node3D:
	var rotating: Array[Node3D] = []
	var rotors_on_x: Array[Node3D] = []
	var pistons: Array[Node3D] = []
	var drives: Array[Dictionary] = []
	var ambient_drives: Array[Dictionary] = []
	var oscillators: Array[Dictionary] = []
	var needles: Array[Node3D] = []
	var indicator: StandardMaterial3D
	var indicator_running := Color("#91d9b3")
	var indicator_idle := Color("#6d7262")
	var _active := false
	var _speed := 0.0
	var _angle := 0.0
	var _drive_angle := 0.0
	var _activity_key := ""
	var live_animals: Array[Swimmer] = []
	var _live_count := 0

	func set_activity(value: bool, activity_key: String = "") -> void:
		if value == _active and activity_key == _activity_key:
			return
		_active = value
		_activity_key = activity_key
		set_process(true)

	func set_live_stock(count: int) -> void:
		var visible_count := clampi(count, 0, live_animals.size())
		if visible_count == _live_count:
			return
		_live_count = visible_count
		for index in range(live_animals.size()):
			live_animals[index].visible = index < _live_count
		set_process(_active or _speed > 0.001 or _live_count > 0)

	func drive(part: Node3D, axis: Vector3, ratio: float) -> void:
		if part != null:
			drives.append({"part": part, "axis": axis, "ratio": ratio})

	func ambient_spin(part: Node3D, axis: Vector3, speed: float) -> void:
		ambient_drives.append({"part": part, "axis": axis, "speed": speed})
		set_process(true)

	func oscillate(part: Node3D, direction: Vector3, travel: float, angular: bool = false) -> void:
		if part != null:
			oscillators.append({"part": part, "direction": direction, "travel": travel, "angular": angular, "origin": part.rotation if angular else part.position})

	func _process(delta: float) -> void:
		var target := 9.0 if _active else 0.0
		if _activity_key.contains("harvest") or _activity_key.contains("sort"):
			target *= 0.55
		_speed = move_toward(_speed, target, delta * 20.0)
		_angle = fposmod(_angle + delta * _speed, TAU)
		_drive_angle += delta * _speed
		for part in rotating:
			part.rotation.y = _angle
		for part in rotors_on_x:
			part.rotation.x = _angle
		for drive_data in drives:
			var part: Node3D = drive_data["part"]
			part.rotation = drive_data["axis"] * fposmod(_drive_angle * float(drive_data["ratio"]), TAU)
		for drive_data in ambient_drives:
			var part: Node3D = drive_data["part"]
			part.rotate_object_local(drive_data["axis"], delta * float(drive_data["speed"]))
		var stroke := 0.5 - 0.5 * cos(_angle)
		var oscillators_still := true
		for motion in oscillators:
			var part: Node3D = motion["part"]
			var origin: Vector3 = motion["origin"]
			var offset: Vector3 = motion["direction"] * float(motion["travel"]) * (stroke if _active else 0.0)
			if motion["angular"]:
				part.rotation = part.rotation.move_toward(origin + offset, delta * 2.0)
				oscillators_still = oscillators_still and part.rotation.distance_squared_to(origin) < 0.00001
			else:
				part.position = part.position.move_toward(origin + offset, delta * 0.62)
				oscillators_still = oscillators_still and part.position.distance_squared_to(origin) < 0.00001
		for part in pistons:
			var travel := (0.5 - 0.5 * cos(_angle + float(part.get_index()) * 0.38)) * 0.065
			part.position.x = move_toward(part.position.x, travel if _active else 0.0, delta * 0.36)
		for needle in needles:
			var reading := 0.43 + sin(_angle * 2.0) * 0.16 if _active else -0.62
			needle.rotation.z = move_toward(needle.rotation.z, reading, delta * 3.0)
		if indicator != null:
			indicator.albedo_color = indicator_running if _active else indicator_idle
			indicator.emission = indicator.albedo_color
			indicator.emission_energy_multiplier = 0.7 + 0.18 * sin(_angle) if _active else 0.12
		for index in range(_live_count):
			live_animals[index].swim(delta)
		if not _active and _speed <= 0.001 and _live_count == 0 and oscillators_still and ambient_drives.is_empty():
			set_process(false)

	func _ready() -> void:
		set_process(_active or _live_count > 0 or not ambient_drives.is_empty())


static func create(equipment_id: String, data: Dictionary, mode: String) -> Node3D:
	var model := EquipmentVisual.new()
	model.name = equipment_id
	var footprint: Vector2i = data.get("footprint", Vector2i.ONE)
	var size := Vector2(maxi(1, footprint.x), maxi(1, footprint.y))
	var mounted := Node3D.new()
	mounted.name = "EquipmentMount"
	model.add_child(mounted)
	var asset_id := equipment_id
	if mode == "floating" and not ThreeAssets.record(equipment_id + "_floating").is_empty():
		asset_id += "_floating"
	if mode == "floating" and not ThreeAssets.record(asset_id).get("integrated_floats", false):
		_float_base(model, size)
		mounted.position.y = 0.30
	var category: String = data.get("category", "logistics")
	if equipment_id not in ["eel_generator", "eel_tank"]:
		var imported := ThreeAssets.install(asset_id, mounted, model)
		if imported != null:
			_add_imported_livestock(model, imported, size, equipment_id)
			return model
	if category == "exploration":
		ExpeditionEquipment.populate(model, mounted, size, equipment_id)
		return model
	if BlenderModels.has(equipment_id):
		_blender_model(model, mounted, size, equipment_id)
		return model
	match equipment_id:
		"chemical_extractor":
			_extractor(model, mounted, size)
		"crop_breeding_station", "wheat_breeding_station", "potato_breeding_station":
			_breeding_table(model, mounted, size, equipment_id)
		"eel_generator", "eel_tank":
			_eel_generator(model, mounted)
		"galley":
			_galley(model, mounted, size)
		"revival_chamber":
			_revival_chamber(model, mounted, size)
		"fish_pen", "shrimp_pen", "seaweed_rack":
			_waterworks(model, mounted, size, equipment_id, mode)
		"electric_boiler", "steam_turbine", "sealed_nuclear", "heat_exchanger", "waste_heat_boiler":
			_powerworks(model, mounted, size, equipment_id)
		"puffer_oxygenator", "shark_mixer", "mantis_hammer", "urchin_brush", "pelican_sorter", "conch_pump":
			_animal_equipment(model, mounted, size, equipment_id)
		"fishing_raft", "shore_cast_net", "shellfish_trap":
			_fishing_gear(model, mounted, size, equipment_id)
		_:
			match category:
				"chemistry": _laboratory(model, mounted, size, equipment_id)
				"energy": _powerworks(model, mounted, size, equipment_id)
				"agriculture": _plant_equipment(model, mounted, size, equipment_id)
				"health": _health_bench(model, mounted, size, equipment_id)
				"aquaculture": _fishing_table(model, mounted, size)
				_: _fabrication_bench(model, mounted, size, equipment_id)
	return model


static func _add_imported_livestock(model: EquipmentVisual, imported: Node3D, size: Vector2, id: String) -> void:
	var marker := imported.find_child("LiveStockCenter", true, false) as Node3D
	if marker == null:
		return
	if id == "fish_pen":
		for index in range(3):
			var center := Vector3.UP * (float(index) * 0.014)
			var orbit := size * (0.21 - float(index) * 0.025)
			_mackerel(model, marker, center, orbit, index)
		return
	if id == "shrimp_pen":
		for index in range(4):
			var row := floorf(float(index) / 2.0)
			var corner := Vector3((float(index % 2) - 0.5) * 0.54, 0, (row - 0.5) * 0.61)
			var shrimp := _swimmer(model, marker, "Shrimp%d" % index, corner, Vector2(0.14, 0.17), 0.43, float(index) * 1.51)
			_shrimp_shape(shrimp, 0.80)
		return
	if id == "seaweed_rack":
		for index in range(4):
			var crew := _swimmer(model, marker, "Kelp%d" % index, Vector3((float(index) - 1.5) * size.x * 0.16, 0, 0), Vector2.ZERO, 1.05, float(index) * 1.75)
			crew.rooted = true
			crew.swim(0.0)
			for strand in range(4):
				var offset := (float(strand) - 1.5) * 0.041
				var anchor := Vector3(offset, 0.30, 0.026 * float(strand % 2))
				var base := Vector3(offset - 0.03, 0.02, anchor.z + 0.03)
				G._pipe(crew, anchor, base, 0.008, FRAME)
				var leaf := _ellipsoid(crew, Vector3(0.067, 0.19 + float(strand % 2) * 0.05, 0.029), anchor.lerp(base, 0.57), Color("#879052") if strand % 2 == 0 else GREEN)
				leaf.rotation.z = float(strand - 1) * 0.15
		return
	if id not in ["puffer_oxygenator", "shark_mixer", "mantis_hammer", "urchin_brush", "pelican_sorter", "conch_pump"]:
		return
	var animal := _swimmer(model, marker, "AnimalAtWork", Vector3.ZERO, Vector2(0.15, 0.20), 0.64, 0.0)
	match id:
		"puffer_oxygenator":
			_ellipsoid(animal, Vector3(0.25, 0.17, 0.16), Vector3.ZERO, Color("#a49b65"))
			for side in [-1.0, 1.0]:
				_ellipsoid(animal, Vector3(0.035, 0.033, 0.019), Vector3(0.08, 0.045, side * 0.071), IRON)
				_ellipsoid(animal, Vector3(0.084, 0.038, 0.027), Vector3(0.012, -0.017, side * 0.086), AMBER).rotation.x = side * 0.38
			_ellipsoid(animal, Vector3(0.070, 0.088, 0.029), Vector3(-0.127, 0.018, 0), AMBER)
		"shark_mixer":
			var grey := Color("#627a87")
			_ellipsoid(animal, Vector3(0.44, 0.11, 0.125), Vector3.ZERO, grey)
			_ellipsoid(animal, Vector3(0.32, 0.034, 0.088), Vector3(0.035, -0.044, 0), IVORY)
			_ellipsoid(animal, Vector3(0.17, 0.059, 0.084), Vector3(0.171, -0.006, 0), grey)
			var dorsal := _ellipsoid(animal, Vector3(0.075, 0.148, 0.020), Vector3(-0.042, 0.062, 0), grey)
			dorsal.rotation.z = 0.26
			for side in [-1.0, 1.0]:
				_ellipsoid(animal, Vector3(0.135, 0.022, 0.105), Vector3(0.01, -0.015, side * 0.079), grey).rotation.y = side * -0.33
				_ellipsoid(animal, Vector3(0.020, 0.018, 0.012), Vector3(0.173, 0.018, side * 0.045), IRON)
			animal.tail = G._pivot(animal, "SharkTail", Vector3(-0.192, 0.0, 0.0))
			_ellipsoid(animal.tail, Vector3(0.089, 0.16, 0.025), Vector3(-0.021, 0.029, 0), grey)
		"mantis_hammer":
			_shrimp_shape(animal, 1.15)
		"urchin_brush":
			_ellipsoid(animal, Vector3(0.17, 0.105, 0.17), Vector3.ZERO, Color("#745772"))
			for index in range(12):
				var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(index) / 12.0)
				G._pipe(animal, ray * 0.055, ray * 0.13 + Vector3.UP * 0.028, 0.008, IRON)
		"pelican_sorter":
			animal.pace = 0.42
			animal.radius = Vector2(0.026, 0.016)
			_ellipsoid(animal, Vector3(0.25, 0.12, 0.12), Vector3.ZERO, IVORY)
			_ellipsoid(animal, Vector3(0.09, 0.15, 0.08), Vector3(0.09, 0.085, 0.0), IVORY)
			_ellipsoid(animal, Vector3(0.18, 0.053, 0.056), Vector3(0.16, 0.117, 0.0), AMBER)
			for side in [-1.0, 1.0]:
				_ellipsoid(animal, Vector3(0.19, 0.075, 0.054), Vector3(-0.034, 0.019, side * 0.050), STEEL)
				G._pipe(animal, Vector3(0.032, -0.034, side * 0.035), Vector3(0.028, -0.103, side * 0.031), 0.014, AMBER)
		"conch_pump":
			_ellipsoid(animal, Vector3(0.25, 0.045, 0.13), Vector3(0.035, -0.024, 0), WOOD)
			for ridge in range(6):
				var width := 0.16 - float(ridge) * 0.018
				_ellipsoid(animal, Vector3(width, width * 0.92, width * 0.85), Vector3(-float(ridge) * 0.016, 0.028 + float(ridge) * 0.009, 0), COPPER.lerp(IVORY, float(ridge) * 0.13))


static func _shrimp_shape(animal: Swimmer, magnitude: float) -> void:
	var orange := Color("#ce8560")
	var red := Color("#a35948")
	for section in range(4):
		var width := (0.104 - float(section) * 0.019) * magnitude
		var center := Vector3(0.061 - section * 0.055, 0.025 - section * 0.012, 0) * magnitude
		_ellipsoid(animal, Vector3(width, width * 0.62, width * 0.72), center, orange.lerp(red, float(section) * 0.18))
	animal.tail = G._pivot(animal, "ShrimpTail", Vector3(-0.132, -0.010, 0) * magnitude)
	_ellipsoid(animal.tail, Vector3(0.058, 0.018, 0.064) * magnitude, Vector3(-0.019, 0, 0) * magnitude, red)
	for side in [-1.0, 1.0]:
		var head := Vector3(0.109, 0.031, side * 0.030) * magnitude
		_ellipsoid(animal, Vector3(0.025, 0.020, 0.020) * magnitude, head, IRON)
		G._pipe(animal, head, Vector3(0.163, 0.054, side * 0.082) * magnitude, 0.006, AMBER)
		G._pipe(animal, head, Vector3(0.189, 0.062, side * 0.058) * magnitude, 0.005, orange)
		for leg in range(3):
			var x := (0.066 - float(leg) * 0.031) * magnitude
			G._pipe(animal, Vector3(x, 0, side * 0.022), Vector3(x - 0.022, -0.037, side * 0.048), 0.005, AMBER)


static func _blender_model(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var asset: PackedScene = BlenderModels[id]
	var scene := asset.instantiate() as Node3D
	scene.name = "BlenderModel"
	root.add_child(scene)
	if id == "biopolymer_press" or id == "gas_compressor":
		scene.scale.z = minf(1.0, size.y * (0.92 / 1.43))
	for drive in Drives.get(id, []):
		model.drive(scene.find_child(drive[0], true, false) as Node3D, drive[1], drive[2])
	if id == "biopolymer_press":
		model.oscillate(scene.find_child("PressRam", true, false) as Node3D, Vector3.DOWN, 0.187)
	_indicator(model, root, Vector3(-0.66, 0.23, size.y * 0.32))


static func _float_base(root: Node3D, bounds: Vector2) -> void:
	var imported := Node3D.new()
	if StarterMesh.attach("floats", imported):
		root.add_child(imported)
		imported.scale = Vector3(bounds.x, 1.0, bounds.y)
		G._marker(root, "FloatingTie", Vector3(0, 0.24, bounds.y * 0.47))
		return
	imported.free()
	var length := bounds.x * 0.84
	var rail_z := (bounds.y - 0.32) * 0.5
	for direction in [-1.0, 1.0]:
		var z: float = direction * rail_z
		var cylinder := G._cylinder(root, 0.14, 0.14, length, Vector3(0, -0.015, z), FRAME, 22)
		cylinder.rotation.z = PI * 0.5
		for sign_x in [-1.0, 1.0]:
			var end: float = sign_x * length * 0.5
			var bow := G._cylinder(root, 0.062, 0.138, 0.13, Vector3(end, -0.015, z), FRAME, 20)
			bow.rotation.z = -sign_x * PI * 0.5
			G._box(root, Vector3(0.13, 0.23, 0.16), Vector3(end * 0.68, 0.11, z), IRON)
		G._pipe(root, Vector3(-length * 0.46, 0.075, z + direction * 0.106), Vector3(length * 0.46, 0.075, z + direction * 0.106), 0.022, RUBBER)
	G._box(root, Vector3(bounds.x * 0.91, 0.066, bounds.y * 0.88), Vector3(0, 0.265, 0), FRAME)
	for direction in [-1.0, 1.0]:
		G._box(root, Vector3(bounds.x * 0.87, 0.018, 0.078), Vector3(0.0, 0.302, direction * rail_z), STEEL)
	G._marker(root, "FloatingTie", Vector3(0, 0.24, bounds.y * 0.47))


static func _steel_skid(root: Node3D, size: Vector2) -> void:
	var frame_size := Vector3(size.x * 0.91, 0.09, size.y * 0.86)
	G._box(root, frame_size, Vector3(0, 0.07, 0), IRON)
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var leg := Vector3(side * size.x * 0.39, 0.031, end * size.y * 0.35)
			G._box(root, Vector3(0.12, 0.064, 0.13), leg, STEEL)
			G._bolt(root, leg + Vector3.UP * 0.092, 0.021)


static func _indicator(model: EquipmentVisual, root: Node3D, offset: Vector3, color: Color = Color("#91d9b3")) -> void:
	G._cylinder(root, 0.041, 0.044, 0.037, offset, IRON, 18)
	var light := G._cylinder(root, 0.027, 0.032, 0.038, offset + Vector3.UP * 0.034, color, 18)
	model.indicator = StandardMaterial3D.new()
	model.indicator.albedo_color = model.indicator_idle
	model.indicator.emission_enabled = true
	model.indicator.emission = model.indicator_idle
	model.indicator.emission_energy_multiplier = 0.12
	model.indicator_running = color
	light.material_override = model.indicator


static func _revival_chamber(model: EquipmentVisual, root: Node3D, size: Vector2) -> void:
	_steel_skid(root, size)
	var chamber := G._pivot(root, "InsulatedChamber", Vector3(-0.20, 0.72, -0.04))
	G._cylinder(chamber, 0.47, 0.47, 1.18, Vector3.ZERO, FRAME, 44).rotation.x = PI * 0.5
	for depth in [-0.51, -0.23, 0.20, 0.56]:
		G._cylinder(chamber, 0.488, 0.488, 0.077, Vector3(0, 0, depth), STEEL, 40).rotation.x = PI * 0.5
	for side in [-1.0, 1.0]:
		G._beam(chamber, Vector3(side * 0.32, -0.57, -0.42), Vector3(side * 0.32, -0.30, -0.42), 0.12, IRON)
		G._beam(chamber, Vector3(side * 0.32, -0.57, 0.41), Vector3(side * 0.32, -0.30, 0.41), 0.12, IRON)
	var hatch := G._pivot(chamber, "Hatch", Vector3(0, 0, 0.63))
	G._cylinder(hatch, 0.42, 0.42, 0.097, Vector3.ZERO, COPPER, 44).rotation.x = PI * 0.5
	G._cylinder(hatch, 0.339, 0.339, 0.055, Vector3(0, 0, 0.057), IRON, 40).rotation.x = PI * 0.5
	G._cylinder(hatch, 0.261, 0.261, 0.036, Vector3(0, 0, 0.090), BLUE, 40).rotation.x = PI * 0.5
	for index in range(8):
		var bolt := Vector2.from_angle(TAU * float(index) / 8.0) * 0.38
		G._cylinder(hatch, 0.021, 0.021, 0.014, Vector3(bolt.x, bolt.y, 0.058), IVORY, 6).rotation.x = PI * 0.5
	G._box(hatch, Vector3(0.19, 0.075, 0.055), Vector3(-0.25, -0.13, 0.137), AMBER)
	G._box(hatch, Vector3(0.048, 0.193, 0.067), Vector3(-0.16, -0.21, 0.149), COPPER)
	var console := G._pivot(root, "WeatherproofControls", Vector3(0.54, 0.45, 0.16))
	G._box(console, Vector3(0.37, 0.64, 0.55), Vector3.ZERO, IRON)
	G._box(console, Vector3(0.43, 0.095, 0.58), Vector3(0, 0.29, 0.015), AMBER)
	_gauge(model, console, Vector3(0.005, 0.13, 0.279))
	_indicator(model, console, Vector3(0.08, 0.35, 0.14), Color("#6be0d6"))
	G._pipe(root, Vector3(0.55, 0.50, -0.12), Vector3(0.55, 0.58, -0.47), 0.048, COPPER)
	G._pipe(root, Vector3(0.55, 0.58, -0.47), Vector3(0.12, 0.58, -0.47), 0.048, COPPER)
	var tray := G._pivot(root, "CareTray", Vector3(0.56, 0.18, 0.64))
	G._box(tray, Vector3(0.44, 0.11, 0.33), Vector3.ZERO, WOOD)
	for side in [-1.0, 1.0]:
		G._box(tray, Vector3(0.055, 0.083, 0.33), Vector3(side * 0.194, 0.084, 0), AMBER)


static func _gauge(model: EquipmentVisual, root: Node3D, offset: Vector3) -> void:
	var dial_holder := G._pivot(root, "Gauge", offset)
	G._cylinder(dial_holder, 0.065, 0.065, 0.034, Vector3.ZERO, IRON, 22).rotation.x = PI * 0.5
	G._cylinder(dial_holder, 0.055, 0.055, 0.009, Vector3(0, 0, 0.020), IVORY, 22).rotation.x = PI * 0.5
	for mark in range(7):
		var angle := -PI * 0.72 + float(mark) * PI * 0.24
		var point := Vector3(-sin(angle), cos(angle), 0)
		G._box(dial_holder, Vector3(0.004, 0.009, 0.004), point * 0.044 + Vector3(0, 0, 0.029), IRON).rotation.z = angle
	var pointer := G._pivot(dial_holder, "Needle", Vector3(0.0, 0.0, 0.031))
	pointer.rotation.z = -0.62
	G._box(pointer, Vector3(0.006, 0.049, 0.004), Vector3(0, 0.014, 0), RED)
	model.needles.append(pointer)


static func _mesh_glass(root: Node3D, size: Vector3, offset: Vector3) -> void:
	var vessel := G._box(root, size, offset, BLUE)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.38, 0.69, 0.74, 0.19)
	glass.metallic = 0.23
	glass.roughness = 0.16
	vessel.material_override = glass


static func _motor(model: EquipmentVisual, root: Node3D, at: Vector3, width: float) -> void:
	var drive := G._pivot(root, "GearDrive", at)
	G._box(drive, Vector3(width * 1.02, 0.077, 0.22), Vector3(0, -0.11, 0), IRON)
	var motor := G._cylinder(drive, 0.10, 0.10, width, Vector3.ZERO, FRAME, 22)
	motor.rotation.z = PI * 0.5
	for strip in range(4):
		var x := (float(strip) / 4.0 - 0.38) * width
		G._cylinder(drive, 0.108, 0.108, 0.013, Vector3(x, 0, 0), STEEL, 22).rotation.z = PI * 0.5
	var paddle := G._pivot(drive, "CoolingFan", Vector3(width * 0.52, 0, 0))
	for blade in range(5):
		var angle := float(blade) * TAU / 5.0
		var offset := Vector3.UP.rotated(Vector3.RIGHT, angle) * 0.043
		G._box(paddle, Vector3(0.010, 0.055, 0.019), offset, AMBER).rotation.x = angle
	model.rotors_on_x.append(paddle)


static func _extractor(model: EquipmentVisual, root: Node3D, size: Vector2) -> void:
	_steel_skid(root, size)
	var x := size.x * 0.24
	var z := size.y * 0.18
	G._box(root, Vector3(size.x * 0.69, 0.083, size.y * 0.61), Vector3(0, 0.35, 0), STEEL)
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var stand := Vector3(side * x, 0.227, end * z)
			G._box(root, Vector3(0.082, 0.26, 0.081), stand, FRAME)
	var chamber := G._pivot(root, "ExtractionChamber", Vector3(-x, 0.0, -z * 0.2))
	G._cylinder(chamber, 0.196, 0.225, 0.54, Vector3(0, 0.66, 0), IVORY, 30)
	for y in [0.43, 0.85]:
		G._cylinder(chamber, 0.232, 0.232, 0.063, Vector3(0, y, 0), IRON, 30)
	for index in range(6):
		var around := Vector2.from_angle(float(index) * TAU / 6.0) * 0.190
		G._bolt(chamber, Vector3(around.x, 0.890, around.y), 0.019)
	G._cylinder(chamber, 0.058, 0.077, 0.26, Vector3(0, 1.02, 0), COPPER, 20)
	G._pipe(root, Vector3(-x, 1.142, -z * 0.2), Vector3(x, 1.142, -z * 0.2), 0.027, COPPER)
	G._pipe(root, Vector3(x, 1.142, -z * 0.2), Vector3(x, 0.94, -z * 0.2), 0.027, COPPER)
	for side in [-1.0, 1.0]:
		var socket := Vector3(x + side * 0.105, 0.68, -z * 0.2)
		G._cylinder(root, 0.084, 0.084, 0.47, socket, FRAME, 22)
		G._cylinder(root, 0.091, 0.091, 0.039, socket + Vector3.UP * 0.226, STEEL, 22)
	_mesh_glass(root, Vector3(0.27, 0.40, 0.097), Vector3(x, 0.65, z * 0.62))
	G._box(root, Vector3(0.19, 0.14, 0.052), Vector3(x, 0.54, z * 0.62), WATER)
	_gauge(model, root, Vector3(-x, 0.79, z))
	_motor(model, root, Vector3(0.03, 0.48, z * 1.19), 0.25)
	_indicator(model, root, Vector3(x + 0.15, 0.95, z * 0.60))


static func _breeding_table(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	var x := size.x * 0.36
	var z := size.y * 0.25
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var corner := Vector3(side * x, 0.41, end * z)
			G._box(root, Vector3(0.069, 0.73, 0.065), corner, IRON)
	G._box(root, Vector3(size.x * 0.82, 0.077, size.y * 0.66), Vector3(0, 0.79, 0), WOOD)
	for tray in range(3):
		var tray_x := -size.x * 0.27 + float(tray) * size.x * 0.27
		G._box(root, Vector3(size.x * 0.23, 0.063, size.y * 0.45), Vector3(tray_x, 0.855, 0), FRAME)
		G._box(root, Vector3(size.x * 0.20, 0.015, size.y * 0.39), Vector3(tray_x, 0.894, 0), SOIL)
		for row in range(3):
			for sign_z in [-1.0, 1.0]:
				var tip := Vector3(tray_x + float(row - 1) * 0.07, 0.936, sign_z * size.y * 0.075)
				var color := AMBER if id.contains("wheat") else (Color("#876047") if id.contains("potato") else GREEN)
				G._cylinder(root, 0.018, 0.027, 0.076, tip, color, 9)
	var mount := G._pivot(root, "GradingShuttle", Vector3(-size.x * 0.26, 1.037, size.y * 0.21))
	var slide := G._pivot(mount, "ShuttleTravel", Vector3.ZERO)
	G._box(slide, Vector3(0.18, 0.067, 0.11), Vector3.ZERO, IVORY)
	model.pistons.append(slide)
	G._pipe(root, Vector3(-x, 1.04, size.y * 0.21), Vector3(x, 1.04, size.y * 0.21), 0.017, STEEL)
	for side in [-1.0, 1.0]:
		G._pipe(root, Vector3(side * x, 0.86, -z), Vector3(side * x, 1.35, -z), 0.028, FRAME)
	G._box(root, Vector3(size.x * 0.82, 0.036, size.y * 0.33), Vector3(0, 1.31, -z), GREEN)
	_indicator(model, root, Vector3(size.x * 0.31, 0.84, -z))


static func _eel_generator(model: EquipmentVisual, root: Node3D) -> void:
	var scene := EEL_GENERATOR_SCENE.instantiate() as Node3D
	scene.name = "ThreeGenerator"
	root.add_child(scene)
	var housing := scene.find_child("GeneratorHousing", true, false) as Node3D
	var center := (housing.get_node("TankGlassCenter") as Node3D).position
	var glass_extents := ((housing.get_node("TankGlassCorner") as Node3D).position - center).abs()
	var water_center := (housing.get_node("WaterSurfaceCenter") as Node3D).position
	var glass := _clear_material(Color(0.24, 0.49, 0.50, 0.13))
	var water := _clear_material(Color(0.15, 0.43, 0.48, 0.24))
	var size := glass_extents * 2.0
	_panel(housing, "WaterSurface", Vector2(size.x - 0.048, size.z - 0.048), water_center, Vector3.ZERO, water)
	for side: float in [-1.0, 1.0]:
		_panel(housing, "GlassSide", Vector2(size.x, size.y), center + Vector3.BACK * glass_extents.z * side, Vector3(PI * 0.5, 0, 0), glass)
		_panel(housing, "GlassEnd", Vector2(size.y, size.z), center + Vector3.RIGHT * glass_extents.x * side, Vector3(0, 0, PI * 0.5), glass)
	var voltmeter := housing.get_node("VoltmeterPivot") as Node3D
	G._box(voltmeter, Vector3(0.009, 0.054, 0.008), Vector3(0, 0.021, 0), COPPER)
	voltmeter.rotation.z = -0.62
	model.needles.append(voltmeter)
	model.drive(housing.get_node("GeneratorRotor") as Node3D, Vector3.BACK, 0.8)
	var lamp := housing.get_node("StatusLamp") as Node3D
	_indicator(model, lamp, Vector3.ZERO, Color("#e5bc7c"))
	var swimmer := housing.get_node("EelSwimCenter") as Node3D
	_eel(model, swimmer, Vector3.ZERO, Vector2(size.x * 0.20, size.z * 0.20))


static func _clear_material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.albedo_color = tint
	material.roughness = 0.64
	return material


static func _panel(root: Node3D, panel_name: String, size: Vector2, at: Vector3, tilt: Vector3, material: Material) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var pane := MeshInstance3D.new()
	pane.name = panel_name
	pane.mesh = mesh
	pane.material_override = material
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.position = at
	pane.rotation = tilt
	root.add_child(pane)


static func _swimmer(model: EquipmentVisual, root: Node3D, animal_name: String, center: Vector3, radius: Vector2, pace: float, phase: float) -> Swimmer:
	var animal := Swimmer.new()
	animal.name = animal_name
	animal.center = center
	animal.radius = radius
	animal.pace = pace
	animal.phase = phase
	animal.visible = false
	animal.swim(0.0)
	root.add_child(animal)
	model.live_animals.append(animal)
	return animal


const EEL_SKIN := """
shader_type spatial;
render_mode specular_disabled;
uniform float swim_phase = 0.0;
void vertex() {
	float distance_from_head = max(0.0, 0.18 - VERTEX.x);
	float bend = smoothstep(0.03, 0.55, distance_from_head);
	VERTEX.z += sin(distance_from_head * 15.0 - swim_phase) * 0.10 * bend;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.66;
}
"""


static func _eel(model: EquipmentVisual, root: Node3D, center: Vector3, radius: Vector2) -> void:
	var animal := _swimmer(model, root, "ElectricEel", center, radius, 0.74, 1.1)
	animal.scale = Vector3.ONE * minf(1.0, minf(radius.x / 0.24, radius.y / 0.228))
	if _eel_mesh == null:
		_eel_mesh = _create_eel_mesh()
		_eel_shader = Shader.new()
		_eel_shader.code = EEL_SKIN
	var body := MeshInstance3D.new()
	body.name = "EelBody"
	body.mesh = _eel_mesh
	body.custom_aabb = _eel_mesh.get_aabb().grow(0.10)
	animal.skin = ShaderMaterial.new()
	animal.skin.shader = _eel_shader
	body.material_override = animal.skin
	animal.add_child(body)
	for side in [-1.0, 1.0]:
		_ellipsoid(animal, Vector3(0.014, 0.014, 0.010), Vector3(0.198, 0.022, side * 0.036), RUBBER)


static func _create_eel_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var profile := [0.0, 0.017, 0.028, 0.039, 0.051, 0.060, 0.066, 0.071, 0.073, 0.073, 0.068, 0.053, 0.0]
	var dorsum := Color("#243229")
	var belly := Color("#776b51")
	const SIDES := 12
	for ring in range(profile.size()):
		var x := lerpf(-0.46, 0.27, float(ring) / (profile.size() - 1))
		var thickness: float = profile[ring]
		for side in range(SIDES):
			var angle := side * TAU / SIDES
			var normal := Vector3(0, cos(angle), sin(angle))
			vertices.append(Vector3(x, thickness * normal.y, thickness * 0.67 * normal.z))
			normals.append(normal)
			colors.append(dorsum.lerp(belly, (1.0 - normal.y) * 0.5))
			if ring == profile.size() - 1:
				continue
			var current := ring * SIDES + side
			var next := ring * SIDES + (side + 1) % SIDES
			indices.append_array(PackedInt32Array([current, current + SIDES, next, next, current + SIDES, next + SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _ellipsoid(root: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	if _animal_mesh == null:
		_animal_mesh = SphereMesh.new()
		_animal_mesh.radial_segments = 12
		_animal_mesh.rings = 7
	var part := G._mesh(root, _animal_mesh, at, color)
	part.scale = size
	return part


static func _mackerel(model: EquipmentVisual, root: Node3D, center: Vector3, radius: Vector2, index: int) -> void:
	var fish := _swimmer(model, root, "Mackerel%d" % (index + 1), center, radius, 0.90 + index * 0.12, index * TAU / 3.0)
	var body_color := Color("#9eafb0")
	var fin_color := Color("#385a65")
	_ellipsoid(fish, Vector3(0.31, 0.114, 0.083), Vector3.ZERO, body_color)
	_ellipsoid(fish, Vector3(0.257, 0.069, 0.082), Vector3(-0.008, 0.025, 0), fin_color)
	var fin := PrismMesh.new()
	fin.size = Vector3(0.081, 0.048, 0.014)
	fin.left_to_right = 0.26
	G._mesh(fish, fin, Vector3(-0.019, 0.060, 0), fin_color)
	for side in [-1.0, 1.0]:
		_ellipsoid(fish, Vector3(0.018, 0.018, 0.010), Vector3(0.105, 0.013, side * 0.026), RUBBER)
		_ellipsoid(fish, Vector3(0.080, 0.012, 0.018), Vector3(0.015, -0.012, side * 0.039), fin_color).rotation.y = side * 0.45
	fish.tail = G._pivot(fish, "Tail", Vector3(-0.12, 0, 0))
	_ellipsoid(fish.tail, Vector3(0.123, 0.045, 0.033), Vector3(-0.033, 0, 0), body_color)
	for side in [-1.0, 1.0]:
		_ellipsoid(fish.tail, Vector3(0.091, 0.035, 0.019), Vector3(-0.086, side * 0.025, 0), fin_color).rotation.z = -side * 0.52


static func _galley(model: EquipmentVisual, root: Node3D, size: Vector2) -> void:
	_steel_skid(root, size)
	G._box(root, Vector3(size.x * 0.71, 0.66, size.y * 0.61), Vector3(0, 0.42, 0), FRAME)
	G._box(root, Vector3(size.x * 0.82, 0.075, size.y * 0.76), Vector3(0, 0.775, 0), STEEL)
	var front := size.y * 0.33
	for side in [-1.0, 1.0]:
		var x: float = side * size.x * 0.20
		G._box(root, Vector3(size.x * 0.30, 0.35, 0.041), Vector3(x, 0.40, front), IVORY)
		G._pipe(root, Vector3(x - 0.062, 0.48, front + 0.038), Vector3(x + 0.063, 0.48, front + 0.038), 0.013, IRON)
		G._cylinder(root, 0.16, 0.17, 0.033, Vector3(x, 0.831, 0), IRON, 24)
	G._cylinder(root, 0.20, 0.16, 0.27, Vector3(-size.x * 0.20, 0.99, 0), STEEL, 24)
	for side in [-1.0, 1.0]:
		var handle_x: float = -size.x * 0.20 + side * 0.207
		G._pipe(root, Vector3(handle_x, 1.038, -0.068), Vector3(handle_x, 1.038, 0.068), 0.027, IRON)
	var stirring := G._pivot(root, "CookPotMixer", Vector3(-size.x * 0.20, 1.137, 0))
	G._cylinder(stirring, 0.022, 0.022, 0.12, Vector3.ZERO, COPPER, 12)
	G._pipe(stirring, Vector3.ZERO, Vector3(0.145, 0.024, 0.0), 0.016, AMBER)
	model.rotating.append(stirring)
	G._box(root, Vector3(0.43, 0.062, 0.37), Vector3(size.x * 0.20, 0.85, 0.03), WOOD)
	_indicator(model, root, Vector3(size.x * 0.32, 0.82, front * 0.77), Color("#e5bc7c"))


static func _waterworks(model: EquipmentVisual, root: Node3D, size: Vector2, id: String, mode: String) -> void:
	var x := size.x * 0.375
	var z := size.y * 0.32
	if mode == "deck":
		_steel_skid(root, size)
	var tank_height := 0.30 if id != "seaweed_rack" else 0.13
	var tank_center := Vector3(0, tank_height * 0.5 + 0.08, 0)
	G._box(root, Vector3(x * 2.0, 0.074, z * 2.0), Vector3(0, 0.11, 0), IRON)
	if id == "fish_pen":
		G._box(root, Vector3(x * 1.89, 0.016, z * 1.89), Vector3(0, 0.152, 0), Color("#53716c"))
		_panel(root, "WaterSurface", Vector2(x * 1.95, z * 1.95), Vector3(0, tank_height + 0.069, 0), Vector3.ZERO, _clear_material(Color(0.11, 0.41, 0.47, 0.30)))
	else:
		G._box(root, Vector3(x * 1.88, 0.036, z * 1.89), Vector3(0, tank_height + 0.083, 0), WATER)
	for side in [-1.0, 1.0]:
		G._box(root, Vector3(x * 2.0, tank_height, 0.037), Vector3(0, tank_center.y, side * z), FRAME)
		G._box(root, Vector3(0.05, tank_height, z * 1.97), Vector3(side * x, tank_center.y, 0), FRAME)
		G._pipe(root, Vector3(-x, tank_height + 0.14, side * z), Vector3(x, tank_height + 0.14, side * z), 0.032, STEEL)
	if id == "fish_pen":
		for rail_x in [-1.0, 1.0]:
			for rail_z in [-1.0, 1.0]:
				var p := Vector3(rail_x * x, tank_height + 0.20, rail_z * z)
				G._pipe(root, p + Vector3.DOWN * 0.08, p + Vector3.UP * 0.12, 0.026, STEEL)
		for row in range(8):
			var lx := lerpf(-x, x, float(row) / 7.0)
			G._pipe(root, Vector3(lx, 0.58, -z), Vector3(lx, 0.58, z), 0.004, RUBBER)
		for row in range(6):
			var lz := lerpf(-z, z, float(row) / 5.0)
			G._pipe(root, Vector3(-x, 0.584, lz), Vector3(x, 0.584, lz), 0.004, RUBBER)
		for index in range(3):
			var radius := Vector2(x * 0.56, z * 0.55) * (1.0 - index * 0.12)
			_mackerel(model, root, Vector3(0, 0.242 + index * 0.010, 0), radius, index)
	elif id == "shrimp_pen":
		for step in range(4):
			var cx := lerpf(-x * 0.76, x * 0.76, float(step) / 3.0)
			G._box(root, Vector3(0.060, 0.121, z * 1.77), Vector3(cx, 0.47, 0), IVORY)
			G._pipe(root, Vector3(cx, 0.552, -z * 0.75), Vector3(cx, 0.552, z * 0.75), 0.016, COPPER)
	else:
		for row in range(5):
			var lx := lerpf(-x * 0.84, x * 0.84, float(row) / 4.0)
			G._pipe(root, Vector3(lx, 0.42, -z), Vector3(lx, 0.42, z), 0.014, COPPER)
			for sprig in range(4):
				var lz := lerpf(-z * 0.70, z * 0.70, float(sprig) / 3.0)
				G._box(root, Vector3(0.049, 0.21, 0.078), Vector3(lx, 0.37, lz), GREEN).rotation.z = sin(float(row + sprig)) * 0.48
	var feed := G._pivot(root, "WaterImpeller", Vector3(x * 0.83, tank_height + 0.17, z * 0.78))
	G._cylinder(feed, 0.032, 0.034, 0.19, Vector3.ZERO, STEEL, 16)
	G._pipe(feed, Vector3(-0.086, 0.042, 0), Vector3(0.086, 0.042, 0), 0.023, AMBER)
	model.rotating.append(feed)
	_indicator(model, root, Vector3(-x * 0.86, tank_height + 0.14, z * 0.84))


static func _powerworks(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	var x := size.x * 0.22
	if id == "steam_turbine" or id.contains("motor") or id.contains("dynamo"):
		var body := G._cylinder(root, 0.25, 0.22, x * 2.3, Vector3(0, 0.47, -0.1), FRAME, 30)
		body.rotation.z = PI * 0.5
		_motor(model, root, Vector3(x * 1.39, 0.44, 0.0), x)
		_gauge(model, root, Vector3(-x, 0.71, 0.20))
	elif id in ["reactor_coolant_loop", "reactor_heat_takeoff"]:
		for z: float in [-0.31, -0.07, 0.17, 0.35]:
			G._box(root, Vector3(x * 1.25, 0.54, 0.038), Vector3(-x, 0.41, z), STEEL)
		for y: float in [0.23, 0.64]:
			G._pipe(root, Vector3(-x, y, -0.35), Vector3(-x, y, 0.38), 0.052, COPPER)
		_motor(model, root, Vector3(x, 0.34, 0.11), x)
		_gauge(model, root, Vector3(x * 0.75, 0.58, 0.26))
	elif id == "sealed_module_rack":
		for side: float in [-1.0, 1.0]:
			G._box(root, Vector3(0.08, 0.80, 0.74), Vector3(x * 1.55 * side, 0.48, 0), FRAME)
		for y: float in [0.19, 0.57, 0.87]:
			G._box(root, Vector3(x * 3.2, 0.065, 0.72), Vector3(0.0, y, 0), STEEL)
		for pos: Vector3 in [Vector3(-0.37, 0.35, 0.05), Vector3(0.37, 0.35, 0.05), Vector3(0.12, 0.72, 0.05)]:
			G._box(root, Vector3(0.47, 0.21, 0.47), pos, IRON)
			G._box(root, Vector3(0.37, 0.04, 0.03), pos + Vector3(0.0, -0.013, 0.24), AMBER)
	else:
		var tall := 0.89 if id == "sealed_nuclear" else 0.58
		G._cylinder(root, 0.225, 0.25, tall, Vector3(-x, 0.31 + tall * 0.33, 0), FRAME, 30)
		for rim in [0.24, 0.68]:
			G._cylinder(root, 0.26, 0.26, 0.069, Vector3(-x, rim, 0.0), STEEL, 28)
		G._box(root, Vector3(x * 1.45, 0.32, size.y * 0.39), Vector3(x, 0.31, 0), IRON)
		for pipe in range(4):
			var pipe_x := x * 0.42 + float(pipe) * x * 0.41
			G._pipe(root, Vector3(pipe_x, 0.38, -size.y * 0.21), Vector3(pipe_x, 0.38, size.y * 0.22), 0.024, COPPER)
		_gauge(model, root, Vector3(-x, 0.62, 0.245))
		_motor(model, root, Vector3(x, 0.59, size.y * 0.12), x)
	_indicator(model, root, Vector3(x, 0.74, -0.08), Color("#e5bc7c"))


static func _laboratory(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	match id:
		"membrane_lab", "potable_polisher", "cascade_separator", "shell_filtration_pack", "wash_cartridge_refill", "mill_tailings", "carbon_recovery_cells":
			_filtration_station(model, root, size, id)
		"salvage_wash", "wash_reclaimer", "solution_mixer", "oxidation_cell", "sample_pump", "ore_washing_pit":
			_wet_station(model, root, size, id)
		"vacuum_distiller", "brine_evaporator", "salt_crystallizer", "solution_crystallizer", "gas_reclaimer", "carbonation_head", "oil_clarifier", "fiber_binder_kettle":
			_vessel_station(model, root, size, id)
		"glass_kiln", "alloy_bench", "gypsum_dryer", "iron_reduction_furnace":
			_oven_station(model, root, size, id)
		"sorting_drum", "rock_mill", "glass_crusher", "obsidian_cutter", "ceramic_granulator":
			_mill_station(model, root, size, id)
		"spectrum_sorter", "spectrum_assay", "element_reader", "optics_polisher", "manual_sorter", "ore_assay_cradle":
			_instrument_station(model, root, size, id)
		_:
			_casting_station(model, root, size, id)
	_indicator(model, root, Vector3(size.x * 0.39, 0.20, size.y * 0.33))


static func _station_pump(model: EquipmentVisual, root: Node3D, at: Vector3) -> void:
	G._box(root, Vector3(0.23, 0.09, 0.22), at + Vector3.DOWN * 0.12, IRON)
	G._cylinder(root, 0.12, 0.12, 0.14, at, FRAME, 26).rotation.x = PI * 0.5
	var fan := G._pivot(root, "PumpImpeller", at + Vector3.BACK * 0.08)
	G._cylinder(fan, 0.038, 0.038, 0.047, Vector3.ZERO, STEEL, 14).rotation.x = PI * 0.5
	for blade in range(4):
		var angle := blade * TAU / 4.0
		G._box(fan, Vector3(0.086, 0.022, 0.014), Vector3(cos(angle), sin(angle), 0) * 0.056, AMBER).rotation.z = angle + 0.28
	model.drive(fan, Vector3.BACK, 0.72)


static func _filtration_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var width := size.x * 0.78
	var depth := size.y * 0.59
	if id in ["shell_filtration_pack", "wash_cartridge_refill"]:
		G._box(root, Vector3(width, 0.076, depth), Vector3(0, 0.47, 0), FRAME)
		var tray := G._pivot(root, "CartridgeLoadingTray", Vector3(0, 0.53, -depth * 0.13))
		G._box(tray, Vector3(width * 0.83, 0.06, depth * 0.56), Vector3.ZERO, IRON)
		for column in range(3):
			var x := width * 0.23 * (column - 1)
			G._cylinder(tray, 0.066, 0.074, 0.15 if id == "wash_cartridge_refill" else 0.074, Vector3(x, 0.082, 0.026), IVORY, 17)
		model.oscillate(tray, Vector3.BACK, depth * 0.24)
		G._beam(root, Vector3(0, 0.11, -depth * 0.28), Vector3(0, 0.50, -depth * 0.28), 0.12, STEEL)
		return
	if id == "membrane_lab":
		for side in [-1.0, 1.0]:
			var x: float = side * width * 0.44
			G._box(root, Vector3(0.092, 0.61, depth), Vector3(x, 0.418, 0), FRAME)
		for row in range(2):
			var y := 0.42 + row * 0.25
			G._cylinder(root, 0.110, 0.110, width * 0.89, Vector3(0, y, -0.03), IVORY, 30).rotation.z = PI * 0.5
			for side in [-1.0, 1.0]:
				G._cylinder(root, 0.132, 0.132, 0.061, Vector3(side * width * 0.42, y, -0.03), STEEL, 26).rotation.z = PI * 0.5
	else:
		G._box(root, Vector3(width, 0.082, depth * 0.64), Vector3(0, 0.81, -depth * 0.092), FRAME)
		var stages := 3 if id == "potable_polisher" else 2
		for index in range(stages):
			var x := (index - (stages - 1) * 0.5) * width * 0.29
			var height := 0.48 + index * 0.09 if id == "cascade_separator" else 0.39
			var radius := 0.19 if id == "cascade_separator" else 0.116
			G._cylinder(root, radius, radius * 0.84, height, Vector3(x, 0.77 - height * 0.5, -depth * 0.10), BLUE if index > 0 else IVORY, 30)
			G._cylinder(root, radius * 1.12, radius * 1.12, 0.072, Vector3(x, 0.765, -depth * 0.10), STEEL, 26)
			G._pipe(root, Vector3(x, 0.78, -depth * 0.10), Vector3(x, 0.78, depth * 0.21), 0.028, COPPER)
	_station_pump(model, root, Vector3(-width * 0.34, 0.28, depth * 0.32))
	_gauge(model, root, Vector3(width * 0.39, 0.60, depth * 0.35))


static func _wet_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var width := size.x * 0.74
	var depth := size.y * 0.66
	var axis := Vector3(width * 0.30, 0.39, depth * 0.28)
	if id == "oxidation_cell":
		_habitat_tank(root, Vector3(0, 0.25, -depth * 0.13), Vector2(width * 0.84, depth * 0.54), 0.57)
		var probe := G._pivot(root, "CorrosionSample", Vector3(0, 0.77, -depth * 0.14))
		G._pipe(probe, Vector3.UP * 0.21, Vector3.DOWN * 0.21, 0.027, COPPER)
		G._box(probe, Vector3(width * 0.43, 0.11, 0.034), Vector3.DOWN * 0.21, RED)
		model.oscillate(probe, Vector3.DOWN, 0.137)
		return
	if id == "sample_pump":
		G._beam(root, Vector3(0, 0.11, -depth * 0.28), Vector3(0, 0.66, -depth * 0.28), 0.11, FRAME)
		_station_pump(model, root, Vector3(0, 0.62, -depth * 0.21))
		G._pipe(root, Vector3(0, 0.59, -depth * 0.29), Vector3(0, 0.59, depth * 0.29), 0.041, COPPER)
		for i in range(3):
			G._cylinder(root, 0.054, 0.059, 0.22, Vector3(0, 0.27, depth * (0.12 + i * 0.13)), BLUE, 22)
		return
	if id == "solution_mixer":
		G._cylinder(root, 0.35, 0.28, 0.54, Vector3(-width * 0.12, 0.40, 0), FRAME, 36)
		G._cylinder(root, 0.32, 0.32, 0.035, Vector3(-width * 0.12, 0.68, 0), WATER, 32)
		var paddles := G._pivot(root, "Stirrer", Vector3(-width * 0.12, 0.75, 0))
		G._pipe(paddles, Vector3.DOWN * 0.12, Vector3.UP * 0.17, 0.031, STEEL)
		G._box(paddles, Vector3(0.48, 0.046, 0.086), Vector3.ZERO, COPPER)
		model.drive(paddles, Vector3.UP, 0.57)
	else:
		G._box(root, Vector3(width, 0.184, depth * 0.76), Vector3(0, 0.26, 0), FRAME)
		for side in [-1.0, 1.0]:
			G._box(root, Vector3(width * 1.06, 0.16, 0.059), Vector3(0, 0.413, side * depth * 0.39), STEEL)
		var trough := G._pivot(root, "WashScreen", Vector3(-width * 0.052, 0.41, 0))
		for index in range(8):
			var x := width * (float(index) / 8.0 - 0.48)
			G._pipe(trough, Vector3(x, 0, -depth * 0.32), Vector3(x, 0, depth * 0.32), 0.014, STEEL if id == "wash_reclaimer" else WOOD)
		model.oscillate(trough, Vector3.RIGHT, width * 0.085)
		if id == "wash_reclaimer":
			G._box(root, Vector3(width * 0.47, 0.23, depth * 0.28), Vector3(width * 0.21, 0.55, -depth * 0.33), IVORY)
		else:
			G._pipe(root, Vector3(-width * 0.43, 0.62, -depth * 0.22), Vector3(width * 0.43, 0.62, -depth * 0.22), 0.034, COPPER)
	_station_pump(model, root, axis)


static func _vessel_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var height: float = {"vacuum_distiller": 1.04, "salt_crystallizer": 0.56, "solution_crystallizer": 0.49, "brine_evaporator": 0.36, "gas_reclaimer": 0.73, "carbonation_head": 0.84}[id]
	var radius := minf(size.x * 0.28, size.y * 0.33)
	var tank := Vector3(-size.x * 0.15, 0.17 + height * 0.5, -size.y * 0.09)
	var head := tank + Vector3.UP * height * 0.5
	var outlet := Vector3(size.x * 0.29, 0.49, size.y * 0.20)
	G._cylinder(root, radius, radius * 0.83, height, tank, BLUE if id.contains("crystallizer") else FRAME, 38)
	G._cylinder(root, radius * 0.71, radius * 1.06, 0.12, head + Vector3.UP * 0.037, STEEL, 34)
	G._cylinder(root, radius * 1.05, radius * 1.05, 0.06, head - Vector3.UP * height * 0.46, IRON, 34)
	var valve := G._pivot(root, "ProcessValve", head + Vector3.UP * 0.19)
	G._cylinder(valve, 0.036, 0.039, 0.13, Vector3.DOWN * 0.053, COPPER, 15)
	G._box(valve, Vector3(0.21, 0.039, 0.044), Vector3.ZERO, RED)
	model.oscillate(valve, Vector3.UP, 0.76, true)
	if id.contains("crystallizer"):
		G._box(root, Vector3(radius * 1.78, 0.052, 0.25), tank + Vector3(0, -height * 0.39, radius + 0.082), IVORY)
		for index in range(5):
			G._box(root, Vector3(0.03, 0.032, 0.14), tank + Vector3((index - 2) * radius * 0.30, -height * 0.37, radius + 0.08), BLUE)
	else:
		var elbow := Vector3(tank.x, head.y + 0.071, outlet.z)
		G._pipe(root, head + Vector3.UP * 0.071, elbow, 0.034, COPPER)
		G._pipe(root, elbow, Vector3(outlet.x, elbow.y, elbow.z), 0.034, COPPER)
		G._pipe(root, outlet, Vector3(outlet.x, elbow.y, elbow.z), 0.035, COPPER)
		for ring in range(4 if id == "vacuum_distiller" else 2):
			G._cylinder(root, 0.093, 0.093, 0.048, outlet + Vector3.UP * ring * 0.082, STEEL, 22)
	_gauge(model, root, Vector3(tank.x, tank.y, tank.z + radius + 0.042))


static func _oven_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var width := size.x * 0.73
	var depth := size.y * 0.61
	if id == "alloy_bench":
		G._cylinder(root, width * 0.43, width * 0.35, 0.38, Vector3(0, 0.34, -depth * 0.12), IRON, 28)
		var cradle := G._pivot(root, "AlloyCrucibleCradle", Vector3(0, 0.63, -depth * 0.12))
		G._cylinder(cradle, width * 0.35, width * 0.23, 0.24, Vector3.ZERO, COPPER, 28)
		G._cylinder(cradle, width * 0.31, width * 0.31, 0.02, Vector3.UP * 0.125, SOIL, 26)
		G._pipe(cradle, Vector3.LEFT * width * 0.48, Vector3.RIGHT * width * 0.48, 0.034, STEEL)
		G._box(root, Vector3(width * 0.9, 0.053, depth * 0.31), Vector3(0, 0.34, depth * 0.33), IVORY)
		model.oscillate(cradle, Vector3.RIGHT, 0.41, true)
		return
	var height := 0.79 if id == "glass_kiln" else 0.58
	G._box(root, Vector3(width, height, depth * 0.79), Vector3(0, 0.17 + height * 0.5, -depth * 0.09), FRAME)
	G._box(root, Vector3(width * 0.89, 0.083, depth * 0.80), Vector3(0, 0.18 + height, -depth * 0.09), STEEL)
	var opening := Vector3(0, 0.22 + height * 0.49, depth * 0.32)
	G._box(root, Vector3(width * 0.65, height * 0.62, 0.040), opening, IRON)
	G._box(root, Vector3(width * 0.54, height * 0.49, 0.049), opening + Vector3.BACK * 0.016, SOIL)
	var shuttle := G._pivot(root, "FurnaceShuttle", opening + Vector3(0, -height * 0.16, 0.07))
	G._box(shuttle, Vector3(width * 0.50, 0.064, depth * 0.31), Vector3.ZERO, STEEL)
	G._box(shuttle, Vector3(width * 0.36, 0.054, depth * 0.23), Vector3.UP * 0.048, BLUE if id == "glass_kiln" else IVORY)
	model.oscillate(shuttle, Vector3.BACK, depth * 0.24)
	if id == "glass_kiln":
		G._cylinder(root, 0.11, 0.12, 0.29, Vector3(-width * 0.29, 0.36 + height, -depth * 0.28), STEEL, 22)
		G._cylinder(root, 0.15, 0.15, 0.048, Vector3(-width * 0.29, 0.51 + height, -depth * 0.28), IRON, 22)
	else:
		for pipe in range(4):
			var x := (pipe - 1.5) * width * 0.12
			G._pipe(root, Vector3(x, 0.23 + height, -depth * 0.41), Vector3(x, 0.23 + height, depth * 0.18), 0.026, COPPER)
	_gauge(model, root, Vector3(width * 0.38, 0.28 + height * 0.47, depth * 0.34))


static func _mill_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var width := size.x * 0.74
	var depth := size.y * 0.64
	if id == "sorting_drum":
		var drum := G._pivot(root, "ScreeningDrum", Vector3(-width * 0.10, 0.58, 0))
		for side in [-1.0, 1.0]:
			G._cylinder(drum, 0.215, 0.215, 0.077, Vector3(side * width * 0.29, 0, 0), STEEL, 24).rotation.z = PI * 0.5
			G._beam(root, Vector3(side * width * 0.34, 0.11, 0), Vector3(side * width * 0.34, 0.58, 0), 0.113, FRAME)
		for slat in range(12):
			var angle := slat * TAU / 12.0
			var radial := Vector3(0, cos(angle), sin(angle)) * 0.199
			G._pipe(drum, Vector3.LEFT * width * 0.29 + radial, Vector3.RIGHT * width * 0.29 + radial, 0.012, COPPER)
		model.drive(drum, Vector3.RIGHT, 0.48)
		G._box(root, Vector3(width * 0.70, 0.054, depth * 0.69), Vector3(0, 0.28, 0.09), IVORY)
		return
	var chute_height := 1.03 if id == "rock_mill" else 0.75
	var throat := Vector3(-width * 0.14, chute_height, 0)
	G._cylinder(root, width * (0.24 if id == "rock_mill" else 0.21), width * 0.13, 0.26, throat + Vector3.UP * 0.044, FRAME, 6 if id == "rock_mill" else 4).rotation.y = PI * 0.25
	G._cylinder(root, width * 0.17, width * 0.17, 0.018, throat + Vector3.UP * 0.177, IRON, 6 if id == "rock_mill" else 4).rotation.y = PI * 0.25
	G._box(root, Vector3(width * 0.77, chute_height - 0.22, depth * 0.71), throat + Vector3.DOWN * ((chute_height - 0.02) * 0.53), IRON)
	var wheel := G._pivot(root, "MillFlywheel", Vector3(width * 0.23, chute_height - 0.34, depth * 0.37))
	G._cylinder(wheel, 0.156, 0.156, 0.027, Vector3.ZERO, STEEL, 24).rotation.x = PI * 0.5
	for index in range(3):
		G._box(wheel, Vector3(0.23, 0.026, 0.021), Vector3.BACK * 0.022, COPPER).rotation.z = index * TAU / 6.0
	model.drive(wheel, Vector3.BACK, 0.92)
	if id in ["glass_crusher", "obsidian_cutter"]:
		var jaw := G._pivot(root, "ReciprocatingJaw", Vector3(-width * 0.19, 0.29, depth * 0.43))
		G._box(jaw, Vector3(width * 0.44, 0.11, depth * 0.19), Vector3.ZERO, STEEL if id == "obsidian_cutter" else BLUE)
		model.oscillate(jaw, Vector3.DOWN, 0.077)
	else:
		G._box(root, Vector3(width * 0.44, 0.071, depth * 0.35), Vector3(-width * 0.17, 0.237, depth * 0.33), IVORY)


static func _instrument_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var width := size.x * 0.76
	var depth := size.y * 0.62
	if id in ["manual_sorter", "ore_assay_cradle"]:
		G._beam(root, Vector3(0, 0.15, -depth * 0.10), Vector3(0, 0.47, -depth * 0.10), 0.095, FRAME)
		var sieve := G._pivot(root, "SortingSieve", Vector3(0, 0.56, 0))
		G._box(sieve, Vector3(width, 0.065, depth), Vector3.ZERO, WOOD if id == "manual_sorter" else STEEL)
		for index in range(5):
			var z := (index - 2) * depth * 0.16
			G._pipe(sieve, Vector3(-width * 0.43, 0.048, z), Vector3(width * 0.43, 0.048, z), 0.012, STEEL)
		model.oscillate(sieve, Vector3.RIGHT, 0.16 if id == "manual_sorter" else 0.22, true)
		return
	if id == "element_reader" or id == "optics_polisher":
		G._box(root, Vector3(width, 0.31, depth * 0.84), Vector3(0, 0.30, 0), FRAME)
		var sample := G._pivot(root, "SampleTurntable", Vector3(0, 0.55, depth * 0.16))
		G._cylinder(sample, width * 0.30, width * 0.30, 0.084, Vector3.ZERO, STEEL, 25)
		G._box(sample, Vector3(width * 0.27, 0.041, 0.066), Vector3(width * 0.13, 0.057, 0), IVORY)
		model.drive(sample, Vector3.UP, 0.42)
		G._box(root, Vector3(width * 0.62, 0.62, 0.185), Vector3(0, 0.69, -depth * 0.32), IRON)
		G._box(root, Vector3(width * 0.47, 0.08, depth * 0.35), Vector3(0, 0.99, -depth * 0.20), BLUE)
		return
	var scanner_count := 3 if id == "spectrum_assay" else 1
	G._box(root, Vector3(width * 0.92, 0.30, depth * 0.64), Vector3(0, 0.28, 0), FRAME)
	G._box(root, Vector3(width, 0.071, depth * 0.59), Vector3(0, 0.46, 0.04), STEEL)
	var scanner := G._pivot(root, "OpticalHead", Vector3(-width * 0.19, 0.76, depth * 0.13))
	for index in range(scanner_count):
		var x := index * 0.13
		G._cylinder(scanner, 0.068, 0.049, 0.14, Vector3(x, 0, 0), IRON, 20)
		G._cylinder(scanner, 0.035, 0.035, 0.024, Vector3(x, -0.082, 0), BLUE, 17)
	model.oscillate(scanner, Vector3.RIGHT, width * 0.32)
	for side in [-1.0, 1.0]:
		G._box(root, Vector3(0.074, 0.47, 0.09), Vector3(side * width * 0.44, 0.69, depth * 0.11), FRAME)
	G._pipe(root, Vector3(-width * 0.45, 0.87, depth * 0.12), Vector3(width * 0.45, 0.87, depth * 0.12), 0.028, STEEL)
	var hood := G._box(root, Vector3(width * 0.79, 0.090, depth * 0.34), Vector3(0, 0.85, -depth * 0.21), IVORY)
	hood.rotation.x = -0.16


static func _casting_station(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	var width := size.x * 0.76
	var depth := size.y * 0.63
	G._box(root, Vector3(width, 0.105, depth), Vector3(0, 0.45, 0), STEEL)
	G._box(root, Vector3(width * 0.78, 0.31, depth * 0.68), Vector3(0, 0.27, 0), FRAME)
	var tooling := G._pivot(root, "MoldCarriage", Vector3(0, 0.54, -depth * 0.18))
	G._box(tooling, Vector3(width * 0.77, 0.051, depth * 0.38), Vector3.ZERO, IRON)
	var cavities := 2 if id in ["gypsum_casting_table", "sample_vial_mold"] else 3
	for index in range(cavities):
		var x := width * 0.22 * (index - (cavities - 1) * 0.5)
		if id in ["sealed_lab_glass", "sample_vial_mold"]:
			G._cylinder(tooling, 0.062, 0.071, 0.12, Vector3(x, 0.075, 0), BLUE, 24)
		else:
			G._box(tooling, Vector3(width * 0.16, 0.078, depth * 0.22), Vector3(x, 0.061, 0), IVORY)
	model.oscillate(tooling, Vector3.BACK, depth * 0.39)
	if id != "gypsum_casting_table":
		G._box(root, Vector3(width * 0.81, 0.27, 0.09), Vector3(0, 0.66, -depth * 0.39), FRAME)
	else:
		for side in [-1.0, 1.0]:
			G._pipe(root, Vector3(side * width * 0.42, 0.54, -depth * 0.40), Vector3(side * width * 0.42, 0.54, depth * 0.44), 0.022, COPPER)


static func _plant_equipment(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	var bed := Vector3(size.x * 0.76, 0.16, size.y * 0.68)
	G._box(root, bed, Vector3(0, 0.28, 0), WOOD if id.contains("topsoil") else FRAME)
	G._box(root, bed * Vector3(0.91, 0.16, 0.91), Vector3(0, 0.371, 0), SOIL)
	for index in range(5):
		var x := lerpf(-bed.x * 0.39, bed.x * 0.39, float(index) / 4.0)
		G._box(root, Vector3(0.025, 0.028, bed.z * 0.84), Vector3(x, 0.402, 0), GREEN if index % 2 == 0 else WOOD)
	if id.contains("compost") or id.contains("fertilizer"):
		_motor(model, root, Vector3(0, 0.56, 0.13), bed.x * 0.45)
	else:
		var sprinkle := G._pivot(root, "Sprinkler", Vector3(0, 0.435, 0))
		G._pipe(sprinkle, Vector3(-0.115, 0, 0), Vector3(0.115, 0, 0), 0.017, COPPER)
		model.rotating.append(sprinkle)
	_indicator(model, root, Vector3(bed.x * 0.43, 0.42, bed.z * 0.48))


static func _health_bench(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	var x := size.x * 0.33
	var z := size.y * 0.29
	var height := 0.39 if id.contains("bunk") or id.contains("blanket") else 0.69
	G._box(root, Vector3(x * 1.95, height * 0.67, z * 1.67), Vector3(0, height * 0.49, 0.0), FRAME)
	G._box(root, Vector3(x * 2.1, 0.078, z * 1.98), Vector3(0, height, 0.0), IVORY)
	for index in range(3):
		var tray_x := lerpf(-x * 0.73, x * 0.61, float(index) / 2.0)
		G._box(root, Vector3(x * 0.49, 0.059, z * 0.79), Vector3(tray_x, height + 0.087, -0.08), GREEN if index == 0 else IVORY)
		if height > 0.5:
			G._cylinder(root, 0.024, 0.031, 0.103, Vector3(tray_x, height + 0.155, -0.08), BLUE, 14)
	var drawer_base := G._pivot(root, "SupplySlide", Vector3(0, height - 0.15, z))
	var drawer := G._pivot(drawer_base, "DrawerTravel", Vector3.ZERO)
	G._box(drawer, Vector3(x * 1.46, 0.090, 0.085), Vector3.ZERO, IVORY)
	G._pipe(drawer, Vector3(-0.055, 0.003, 0.060), Vector3(0.055, 0.003, 0.060), 0.015, IRON)
	model.pistons.append(drawer)
	_indicator(model, root, Vector3(x * 0.93, height + 0.091, z * 0.61))


static func _animal_equipment(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	match id:
		"puffer_oxygenator": _puffer_station(model, root)
		"shark_mixer": _shark_station(model, root)
		"mantis_hammer": _mantis_station(model, root)
		"urchin_brush": _urchin_station(model, root)
		"pelican_sorter": _pelican_station(model, root)
		"conch_pump": _conch_station(model, root)
	_indicator(model, root, Vector3(size.x * 0.34, 0.31, size.y * 0.32), Color("#e5bc7c"))


static func _habitat_tank(root: Node3D, center: Vector3, span: Vector2, height: float) -> void:
	var glass := _clear_material(Color(0.3, 0.59, 0.61, 0.18))
	G._box(root, Vector3(span.x, 0.087, span.y), center + Vector3.UP * 0.045, FRAME)
	G._box(root, Vector3(span.x * 0.95, 0.018, span.y * 0.95), center + Vector3.UP * 0.093, Color("#576d64"))
	_panel(root, "HabitatWater", span * 0.96, center + Vector3.UP * (height * 0.78), Vector3.ZERO, _clear_material(Color(0.17, 0.46, 0.51, 0.25)))
	for side in [-1.0, 1.0]:
		var side_x: float = span.x * 0.5 * side
		var side_z: float = span.y * 0.5 * side
		_panel(root, "HabitatGlass", Vector2(span.x, height - 0.09), center + Vector3(0, (height + 0.09) * 0.5, side_z), Vector3(PI * 0.5, 0, 0), glass)
		_panel(root, "HabitatGlass", Vector2(height - 0.09, span.y), center + Vector3(side_x, (height + 0.09) * 0.5, 0), Vector3(0, 0, PI * 0.5), glass)
		G._box(root, Vector3(span.x + 0.023, 0.041, 0.053), center + Vector3(0, height, side_z), FRAME)
		G._box(root, Vector3(0.042, 0.041, span.y + 0.023), center + Vector3(side_x, height, 0), FRAME)
		for end in [-1.0, 1.0]:
			var leg := center + Vector3(side_x, height * 0.53, end * span.y * 0.5)
			G._box(root, Vector3(0.054, height - 0.037, 0.054), leg, IRON)
			G._bolt(root, leg + Vector3.UP * (height * 0.47 + 0.026), 0.017)


static func _puffer_station(model: EquipmentVisual, root: Node3D) -> void:
	_habitat_tank(root, Vector3(-0.32, 0.12, 0), Vector2(0.98, 1.03), 0.60)
	var fish := _swimmer(model, root, "RiverPuffer", Vector3(-0.32, 0.47, 0), Vector2(0.23, 0.29), 1.04, 0.5)
	_ellipsoid(fish, Vector3(0.31, 0.18, 0.198), Vector3.ZERO, Color("#a49b65"))
	_ellipsoid(fish, Vector3(0.265, 0.105, 0.177), Vector3(0.014, -0.064, 0), IVORY)
	for side in [-1.0, 1.0]:
		_ellipsoid(fish, Vector3(0.041, 0.041, 0.020), Vector3(0.099, 0.036, side * 0.080), RUBBER)
		for spot in range(4):
			_ellipsoid(fish, Vector3(0.026, 0.031, 0.013), Vector3(0.066 - 0.043 * spot, 0.065 - 0.013 * (spot % 2), side * 0.073), Color("#645e40"))
	fish.tail = G._pivot(fish, "PufferTail", Vector3(-0.13, 0.004, 0))
	_ellipsoid(fish.tail, Vector3(0.115, 0.101, 0.026), Vector3(-0.04, 0, 0), AMBER)
	var carriage := G._pivot(root, "FloatCarriage", Vector3(0.08, 0.61, 0.26))
	G._cylinder(carriage, 0.07, 0.069, 0.078, Vector3.ZERO, AMBER, 20)
	G._pipe(carriage, Vector3(0, 0.049, 0), Vector3(0, 0.22, 0), 0.019, COPPER)
	model.oscillate(carriage, Vector3.UP, 0.11)
	for index in range(3):
		var x := 0.33 + index * 0.15
		G._cylinder(root, 0.060, 0.064, 0.47, Vector3(x, 0.42, -0.36), [BLUE, IVORY, FRAME][index], 22)
		G._cylinder(root, 0.039, 0.054, 0.091, Vector3(x, 0.69, -0.36), STEEL, 18)
		G._pipe(root, Vector3(x, 0.71, -0.36), Vector3(x, 0.71, 0.12), 0.014, COPPER)
	G._box(root, Vector3(0.56, 0.28, 0.32), Vector3(0.47, 0.27, 0.20), FRAME)
	_gauge(model, root, Vector3(0.47, 0.38, 0.371))


static func _shark_station(model: EquipmentVisual, root: Node3D) -> void:
	var center := Vector3(-0.33, 0.12, 0)
	G._cylinder(root, 0.76, 0.76, 0.10, center + Vector3.UP * 0.06, FRAME, 48)
	G._cylinder(root, 0.72, 0.72, 0.022, center + Vector3.UP * 0.12, Color("#576d64"), 48)
	var surface := G._cylinder(root, 0.72, 0.72, 0.015, center + Vector3.UP * 0.26, WATER, 48)
	surface.material_override = _clear_material(Color(0.18, 0.47, 0.5, 0.25))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for index in range(16):
		var a := index * TAU / 16.0
		var b := (index + 1) * TAU / 16.0
		var start := center + Vector3(cos(a) * 0.75, 0.35, sin(a) * 0.75)
		var end := center + Vector3(cos(b) * 0.75, 0.35, sin(b) * 0.75)
		G._pipe(root, start, end, 0.024, STEEL)
		G._pipe(root, start - Vector3.UP * 0.23, start, 0.019, FRAME)
	var shark := _swimmer(model, root, "SmallShark", Vector3(-0.33, 0.31, 0), Vector2(0.46, 0.46), 0.64, 0.65)
	_ellipsoid(shark, Vector3(0.59, 0.115, 0.129), Vector3(0.03, 0, 0), BLUE)
	_ellipsoid(shark, Vector3(0.42, 0.064, 0.102), Vector3(0.08, -0.032, 0), IVORY)
	var fin := PrismMesh.new()
	fin.size = Vector3(0.19, 0.12, 0.024)
	fin.left_to_right = 0.32
	G._mesh(shark, fin, Vector3(0, 0.074, 0), STEEL)
	shark.tail = G._pivot(shark, "SharkTail", Vector3(-0.20, 0, 0))
	_ellipsoid(shark.tail, Vector3(0.185, 0.12, 0.029), Vector3(-0.051, 0.047, 0), BLUE).rotation.z = -0.78
	_ellipsoid(shark.tail, Vector3(0.130, 0.070, 0.027), Vector3(-0.038, -0.035, 0), BLUE).rotation.z = 0.69
	var tub := Vector3(0.85, 0.35, 0.03)
	G._cylinder(root, 0.355, 0.30, 0.29, tub, FRAME, 32)
	G._cylinder(root, 0.33, 0.33, 0.032, tub + Vector3.UP * 0.153, SOIL, 32)
	var blades := G._pivot(root, "SoilPaddles", tub + Vector3.UP * 0.24)
	G._pipe(blades, Vector3.DOWN * 0.099, Vector3.UP * 0.12, 0.041, STEEL)
	for axis in [Vector3.RIGHT, Vector3.BACK]:
		G._beam(blades, -axis * 0.26, axis * 0.26, 0.060, COPPER)
	model.drive(blades, Vector3.UP, 0.29)
	G._pipe(root, Vector3(0.25, 0.42, 0.02), Vector3(0.78, 0.42, 0.02), 0.062, STEEL)


static func _mantis_station(model: EquipmentVisual, root: Node3D) -> void:
	_habitat_tank(root, Vector3(-0.40, 0.11, 0), Vector2(0.66, 0.57), 0.39)
	var shrimp := _swimmer(model, root, "MantisShrimp", Vector3(-0.40, 0.32, 0), Vector2(0.12, 0.11), 1.3, 0.0)
	for segment in range(5):
		_ellipsoid(shrimp, Vector3(0.087, 0.062, 0.099 - segment * 0.011), Vector3(0.083 - segment * 0.042, 0, 0), RED.lerp(COPPER, segment * 0.19))
	for side in [-1.0, 1.0]:
		_ellipsoid(shrimp, Vector3(0.077, 0.052, 0.047), Vector3(0.154, -0.014, side * 0.060), RED)
		G._pipe(shrimp, Vector3(0.097, 0.013, side * 0.027), Vector3(0.224, 0.045, side * 0.114), 0.005, COPPER)
	G._box(root, Vector3(0.59, 0.17, 0.50), Vector3(0.47, 0.19, 0), STEEL)
	G._box(root, Vector3(0.48, 0.095, 0.39), Vector3(0.47, 0.31, 0), BLUE)
	for side in [-1.0, 1.0]:
		G._beam(root, Vector3(0.44 + side * 0.25, 0.25, -0.20), Vector3(0.44 + side * 0.25, 0.91, -0.20), 0.072, IRON)
	G._box(root, Vector3(0.62, 0.11, 0.24), Vector3(0.44, 0.91, -0.14), FRAME)
	var hammer := G._pivot(root, "SpringHammer", Vector3(0.44, 0.73, 0))
	G._pipe(hammer, Vector3(0, -0.12, 0), Vector3(0, 0.18, 0), 0.04, STEEL)
	G._box(hammer, Vector3(0.28, 0.11, 0.23), Vector3(0, -0.137, 0), IRON)
	for index in range(4):
		G._cylinder(hammer, 0.058, 0.058, 0.02, Vector3(0, index * 0.035, 0), COPPER, 20)
	model.oscillate(hammer, Vector3.DOWN, 0.19)


static func _urchin_station(model: EquipmentVisual, root: Node3D) -> void:
	_habitat_tank(root, Vector3(-0.42, 0.11, 0.03), Vector2(0.72, 1.06), 0.34)
	var urchin := _swimmer(model, root, "SeaUrchin", Vector3(-0.42, 0.32, 0.03), Vector2(0.11, 0.24), 0.18, 0.24)
	_ellipsoid(urchin, Vector3(0.173, 0.127, 0.173), Vector3.ZERO, Color("#433c48"))
	for row in range(3):
		for index in range(12):
			var angle := TAU * index / 12.0 + row * 0.24
			var axis := Vector3(cos(angle), 0.13 + row * 0.72, sin(angle)).normalized()
			G._pipe(urchin, axis * 0.055, axis * 0.126, 0.007, Color("#593e50"))
	G._box(root, Vector3(0.65, 0.18, 1.14), Vector3(0.47, 0.23, 0), FRAME)
	for row in range(13):
		var z := -0.48 + row * 0.08
		G._pipe(root, Vector3(0.18, 0.36, z), Vector3(0.77, 0.36, z), 0.011, STEEL)
	var roller := G._pivot(root, "ScreenBrush", Vector3(0.47, 0.51, -0.24))
	G._pipe(roller, Vector3.LEFT * 0.33, Vector3.RIGHT * 0.33, 0.053, COPPER)
	for index in range(6):
		var angle := index * TAU / 6.0
		var offset := Vector3(0, 0.077 * cos(angle), 0.077 * sin(angle))
		G._box(roller, Vector3(0.55, 0.033, 0.029), offset, RUBBER).rotation.x = angle
	model.drive(roller, Vector3.RIGHT, 0.53)
	for side in [-1.0, 1.0]:
		G._box(root, Vector3(0.085, 0.31, 0.21), Vector3(0.47 + side * 0.33, 0.39, -0.24), IRON)


static func _pelican_station(model: EquipmentVisual, root: Node3D) -> void:
	var sorting := G._pivot(root, "WeightedSortingTray", Vector3(0.43, 0.56, 0.04))
	G._box(sorting, Vector3(0.58, 0.071, 0.61), Vector3.ZERO, STEEL)
	G._box(sorting, Vector3(0.52, 0.074, 0.083), Vector3(0, 0.038, -0.28), FRAME)
	for side in [-1.0, 1.0]:
		G._box(sorting, Vector3(0.062, 0.10, 0.56), Vector3(side * 0.265, 0.042, 0), FRAME)
		G._box(root, Vector3(0.28, 0.19, 0.28), Vector3(0.44 + side * 0.16, 0.227, 0.16), COPPER if side < 0.0 else IVORY)
	model.oscillate(sorting, Vector3.RIGHT, 0.25, true)
	G._beam(root, Vector3(-0.54, 0.11, 0.0), Vector3(-0.54, 0.88, 0.0), 0.087, FRAME)
	G._pipe(root, Vector3(-0.79, 0.88, 0), Vector3(-0.23, 0.88, 0), 0.029, WOOD)
	G._pipe(root, Vector3(-0.26, 0.83, 0), Vector3(0.22, 0.53, 0), 0.023, STEEL)
	var bird := _swimmer(model, root, "Pelican", Vector3(-0.54, 0.94, 0), Vector2.ZERO, 0.2, 0.0)
	_ellipsoid(bird, Vector3(0.35, 0.205, 0.205), Vector3(-0.045, 0.14, 0), IVORY)
	for side in [-1.0, 1.0]:
		_ellipsoid(bird, Vector3(0.247, 0.106, 0.047), Vector3(-0.076, 0.128, side * 0.086), STEEL)
		G._pipe(bird, Vector3(-0.038, -0.047, side * 0.042), Vector3(-0.045, 0.060, side * 0.042), 0.014, AMBER)
	_ellipsoid(bird, Vector3(0.12, 0.26, 0.104), Vector3(0.059, 0.26, 0), IVORY).rotation.z = -0.35
	_ellipsoid(bird, Vector3(0.14, 0.13, 0.123), Vector3(0.105, 0.356, 0), IVORY)
	_ellipsoid(bird, Vector3(0.22, 0.042, 0.076), Vector3(0.221, 0.329, 0), AMBER)


static func _conch_station(model: EquipmentVisual, root: Node3D) -> void:
	_habitat_tank(root, Vector3(-0.37, 0.11, 0), Vector2(0.78, 0.64), 0.32)
	var snail := _swimmer(model, root, "Conch", Vector3(-0.40, 0.26, 0), Vector2(0.14, 0.083), 0.12, 0.25)
	_ellipsoid(snail, Vector3(0.26, 0.063, 0.109), Vector3(0.043, 0, 0), Color("#725847"))
	for ridge in range(7):
		var fraction := float(ridge) / 7.0
		var size := 0.17 * (1.0 - fraction * 0.88)
		_ellipsoid(snail, Vector3(size, size * 1.06, size), Vector3(-fraction * 0.156, 0.066 + fraction * 0.055, 0), COPPER.lerp(IVORY, fraction))
	G._cylinder(root, 0.17, 0.19, 0.37, Vector3(0.45, 0.35, 0), FRAME, 30)
	var plunger := G._pivot(root, "IntakePlunger", Vector3(0.45, 0.57, 0))
	G._cylinder(plunger, 0.061, 0.061, 0.26, Vector3(0, 0.02, 0), STEEL, 18)
	G._box(plunger, Vector3(0.32, 0.058, 0.105), Vector3(0, 0.16, 0), COPPER)
	model.oscillate(plunger, Vector3.DOWN, 0.14)
	G._pipe(root, Vector3(0.45, 0.29, 0.09), Vector3(0.36, 0.23, 0.37), 0.049, COPPER)
	G._pipe(root, Vector3(0.36, 0.23, 0.37), Vector3(-0.45, 0.21, 0.37), 0.048, STEEL)
	_gauge(model, root, Vector3(0.56, 0.51, 0.12))


static func _fishing_gear(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	if id == "fishing_raft":
		G._box(root, Vector3(0.63, 0.20, 0.49), Vector3(-0.42, 0.22, 0), WOOD)
		var rod := G._pivot(root, "FishingRod", Vector3(0.32, 0.46, 0.1))
		G._pipe(rod, Vector3(-0.29, -0.135, 0), Vector3(0.59, 0.37, 0.18), 0.025, WOOD)
		G._pipe(rod, Vector3(0.59, 0.37, 0.18), Vector3(0.76, 0.49, 0.24), 0.012, STEEL)
		G._pipe(rod, Vector3(0.76, 0.49, 0.24), Vector3(0.76, -0.29, 0.24), 0.005, IVORY)
		model.oscillate(rod, Vector3.FORWARD, 0.16, true)
		G._beam(root, Vector3(0.25, 0.12, 0.15), Vector3(0.25, 0.50, 0.15), 0.073, FRAME)
		return
	var reel := G._pivot(root, "HaulWinch", Vector3(-0.26, 0.48, -0.12))
	G._cylinder(reel, 0.104, 0.104, 0.44, Vector3.ZERO, WOOD, 24).rotation.z = PI * 0.5
	for side in [-1.0, 1.0]:
		G._cylinder(reel, 0.15, 0.15, 0.044, Vector3(side * 0.22, 0, 0), STEEL, 24).rotation.z = PI * 0.5
		G._box(root, Vector3(0.13, 0.42, 0.24), Vector3(-0.26 + side * 0.27, 0.31, -0.12), IRON)
	model.drive(reel, Vector3.RIGHT, 0.36)
	var rig := G._pivot(root, "HoistedGear", Vector3(0.45, 0.71, 0.14))
	G._beam(root, Vector3(0.43, 0.12, -0.25), Vector3(0.43, 0.89, -0.25), 0.083, FRAME)
	G._beam(root, Vector3(0.43, 0.88, -0.25), Vector3(0.45, 0.88, 0.21), 0.073, STEEL)
	G._pipe(rig, Vector3(0, 0.17, 0), Vector3(0, -0.23, 0), 0.009, WOOD)
	if id == "shellfish_trap":
		G._box(rig, Vector3(0.48, 0.05, 0.38), Vector3(0, -0.44, 0), IRON)
		for x in [-0.24, 0.24]:
			for bar in range(7):
				var z := -0.19 + bar * 0.063
				G._pipe(rig, Vector3(x, -0.45, z), Vector3(x, -0.21, z), 0.009, STEEL)
		for index in range(8):
			var x := -0.24 + index * 0.068
			G._pipe(rig, Vector3(x, -0.21, -0.19), Vector3(x, -0.21, 0.19), 0.009, COPPER)
	else:
		for index in range(12):
			var a := TAU * index / 12.0
			var b := TAU * (index + 1) / 12.0
			var start := Vector3(cos(a) * 0.37, -0.43, sin(a) * 0.34)
			var end := Vector3(cos(b) * 0.37, -0.43, sin(b) * 0.34)
			G._pipe(rig, start, end, 0.014, FRAME)
			G._pipe(rig, start, Vector3(0, -0.12, 0), 0.008, WOOD)
	model.oscillate(rig, Vector3.DOWN, 0.19)


static func _fishing_table(model: EquipmentVisual, root: Node3D, size: Vector2) -> void:
	_steel_skid(root, size)
	var x := size.x * 0.30
	G._box(root, Vector3(x * 1.35, 0.24, 0.40), Vector3(-x * 0.67, 0.27, 0.0), WOOD)
	G._beam(root, Vector3(x, 0.11, 0.0), Vector3(x, 0.62, 0.0), 0.08, FRAME)
	G._beam(root, Vector3(x, 0.61, 0.0), Vector3(x * 0.33, 0.94, 0.34), 0.063, STEEL)
	_motor(model, root, Vector3(x, 0.39, 0.15), 0.17)
	_indicator(model, root, Vector3(x, 0.63, -0.04))


static func _fabrication_bench(model: EquipmentVisual, root: Node3D, size: Vector2, id: String) -> void:
	_steel_skid(root, size)
	var x := size.x * 0.33
	var z := size.y * 0.25
	for support in [-1.0, 1.0]:
		G._beam(root, Vector3(support * x, 0.12, 0), Vector3(support * x, 0.58, 0), 0.10, FRAME)
	G._box(root, Vector3(size.x * 0.80, 0.087, size.y * 0.63), Vector3(0, 0.59, 0.0), STEEL)
	if id.contains("rack") or id.contains("assembly"):
		for index in range(4):
			var offset := Vector3(lerpf(-x, x, float(index) / 3.0), 0.731, -z * 0.23)
			G._box(root, Vector3(size.x * 0.16, 0.20, size.y * 0.40), offset, AMBER if index == 1 else FRAME)
	else:
		_motor(model, root, Vector3(-x * 0.64, 0.79, z * 0.12), size.x * 0.27)
		G._box(root, Vector3(0.33, 0.30, 0.36), Vector3(x * 0.63, 0.78, -z * 0.06), FRAME)
	var travel := G._pivot(root, "ToolSlide", Vector3(0.0, 0.70, z * 0.74))
	var tool := G._pivot(travel, "MovingTool", Vector3.ZERO)
	G._box(tool, Vector3(0.148, 0.068, 0.092), Vector3.ZERO, COPPER)
	model.pistons.append(tool)
	_indicator(model, root, Vector3(x * 1.08, 0.71, -z * 0.3))
