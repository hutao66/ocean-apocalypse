extends Node3D

const Route := preload("res://Scenes/Platform/liquid_route.gd")
const Geometry := preload("res://Scenes/Platform/platform_visuals.gd")
const IndustryData := preload("res://Data/Industry/industry_catalog.gd")
const EquipmentData := preload("res://Data/Construction/equipment_catalog.gd")
const Simulation := preload("res://Simulation/prototype_simulation.gd")
const POWER := "power"
const OXYGEN := "oxygen"
const POWER_COLOR := Color("#d29b50")
const OXYGEN_COLOR := Color("#97bdcf")
const CASE_COLOR := Color("#33474a")
const COLLAR_COLOR := Color("#819393")
const RESHAPE_DISTANCE_SQUARED := 0.000064
const POWER_PRODUCERS := ["eel_tank", "eel_generator"]
const OXYGEN_TAKERS := ["greenhouse", "dive_rig", "fish_pen", "eel_tank", "eel_generator", "shrimp_pen"]
const POWER_SOCKET_NAMES := ["PowerSocket", "PowerOutlet", "PowerInlet", "ElectricTerminal"]
const OXYGEN_SOCKET_NAMES := ["OxygenSocket", "OxygenOutlet", "OxygenInlet", "OxygenManifoldPort"]

var _buses := {}
var _default_bus_positions := {}
var _branches := {}
var _deck_y := 0.0
var _decks: Dictionary
var _deck_cells := 0


func setup(deck_y: float, starter: Node3D, decks: Dictionary) -> void:
	name = "ServiceNetwork"
	_deck_y = deck_y
	_decks = decks
	_deck_cells = decks.size()
	var power_box := Geometry._pivot(self, "BatteryDistribution", Vector3(0.48, deck_y, -1.44))
	Geometry._box(power_box, Vector3(0.32, 0.09, 0.26), Vector3.UP * 0.045, CASE_COLOR)
	Geometry._box(power_box, Vector3(0.26, 0.037, 0.20), Vector3.UP * 0.102, POWER_COLOR.darkened(0.33))
	_buses[POWER] = _fitting(power_box, "DeckPowerJunction", Vector3(0.0, 0.065, 0.13), Vector3.BACK, POWER)
	var gas_box := Geometry._pivot(self, "LowPressureManifold", Vector3(-0.48, deck_y, -1.44))
	Geometry._box(gas_box, Vector3(0.33, 0.07, 0.26), Vector3.UP * 0.036, CASE_COLOR)
	Geometry._pipe(gas_box, Vector3(-0.12, 0.121, 0), Vector3(0.12, 0.121, 0.0), 0.044, OXYGEN_COLOR)
	for x: float in [-0.097, 0.097]:
		Geometry._pipe(gas_box, Vector3(x, 0.044, 0.0), Vector3(x, 0.125, 0.0), 0.023, COLLAR_COLOR)
	_buses[OXYGEN] = _fitting(gas_box, "LowPressureJunction", Vector3(0.0, 0.12, 0.028), Vector3.BACK, OXYGEN)
	var starter_socket := _find_socket(starter, POWER)
	if starter_socket == null:
		var at := Vector3(0.28, 0.34, 0.16)
		if starter.has_node("ThreeModel"):
			at = Vector3(0.35, 0.28, 0.304)
		starter_socket = _fitting(starter, "StarterPowerSocket", at, Vector3.BACK, POWER)
	_connect("starter", POWER, starter_socket, true, true)

	var vent := Geometry._pivot(self, "CabinAirSupply", Vector3(-1.45, deck_y, -0.51))
	Geometry._box(vent, Vector3(0.21, 0.35, 0.18), Vector3.UP * 0.185, CASE_COLOR)
	Geometry._box(vent, Vector3(0.17, 0.11, 0.021), Vector3(0, 0.258, 0.10), COLLAR_COLOR)
	for height: float in [0.228, 0.258, 0.288]:
		Geometry._box(vent, Vector3(0.13, 0.011, 0.009), Vector3(0, height, 0.114), CASE_COLOR)
	var vent_socket := _fitting(vent, "CabinOxygenSocket", Vector3(0.104, 0.083, 0.0), Vector3.RIGHT, OXYGEN)
	_connect("cabin", OXYGEN, vent_socket, false, false)
	_default_bus_positions = {POWER: power_box.position, OXYGEN: gas_box.position, "cabin": vent.position}


func add_installation(id: int, equipment: String, model: Node3D, recipes: Array, floating: bool) -> void:
	var power_source := equipment in POWER_PRODUCERS
	var power_load := equipment == EquipmentData.REVIVAL_CHAMBER
	var gas_source := equipment == "puffer_oxygenator"
	var gas_load := equipment in OXYGEN_TAKERS
	for action: String in recipes:
		var recipe: Dictionary = IndustryData.RECIPES.get(action, {})
		power_source = power_source or recipe.get("energy_out", {}).has("electric")
		power_load = power_load or recipe.get("energy_in", {}).has("electric")
		gas_source = gas_source or recipe.get("output", {}).has("oxygen_gas")
		gas_load = gas_load or recipe.get("input", {}).has("oxygen_gas")
	if power_source or power_load:
		_connect(id, POWER, _equipment_socket(model, equipment, POWER), power_source, floating)
	if gas_source or gas_load:
		_connect(id, OXYGEN, _equipment_socket(model, equipment, OXYGEN), gas_source and not gas_load, floating)


func remove_installation(id: int) -> void:
	for service: String in [POWER, OXYGEN]:
		_remove_branch(_key(id, service))


func sync_pump_motor(motor: Node3D) -> void:
	const KEY := "pump_motor_power"
	if _branches.has(KEY):
		var socket: Node3D = _branches[KEY]["socket"]
		if is_instance_valid(socket) and is_instance_valid(motor) and motor.is_ancestor_of(socket) and not motor.is_queued_for_deletion():
			return
		_remove_branch(KEY)
	if motor == null:
		return
	var socket := _find_socket(motor, POWER)
	if socket == null:
		var at := Vector3(0.073, 0.087, 0.038)
		if motor.has_meta("three_asset"):
			at = Vector3(0.055, 0.147, 0.053)
		socket = _fitting(motor, "MotorPowerSocket", at, Vector3.BACK, POWER)
	_connect("pump_motor", POWER, socket, false, false)


func _remove_branch(key: String) -> void:
	if not _branches.has(key):
		return
	var route: Node3D = _branches[key]["route"]
	remove_child(route)
	route.queue_free()
	_branches.erase(key)


func use_decks(decks: Dictionary) -> void:
	_decks = decks
	_deck_cells = decks.size()
	for branch: Dictionary in _branches.values():
		_route_branch(branch, true)


func update_visuals(world, elapsed: float, watches: Dictionary) -> void:
	if world.decks.size() != _deck_cells:
		use_decks(world.decks)
	_sync_layout(world)
	var power_available: bool = int(world.industry.energy["electric"]) > 0
	var oxygen_available: bool = int(world.industry.inventory.get("oxygen_gas", 0)) > 0
	for branch: Dictionary in _branches.values():
		var socket: Node3D = branch["socket"]
		if not is_instance_valid(socket):
			continue
		if branch["floating"] and socket.global_position.distance_squared_to(branch["last_socket"]) > RESHAPE_DISTANCE_SQUARED:
			_route_branch(branch)
		var active := power_available
		var owner: Variant = branch["owner"]
		if branch["service"] == OXYGEN:
			if owner is String and owner == "cabin":
				active = oxygen_available and world.assisted_ventilation and int(world.industry.inventory.get("nitrogen_gas", 0)) >= 3
			else:
				var plot: Dictionary = world.fields.plots.get(owner, {})
				active = oxygen_available and elapsed < float(watches.get(owner, {}).get("active_until", 0.0))
				if plot.get("equipment") == "greenhouse":
					active = plot.get("oxygen_state") == "flowing"
		elif owner is String and owner == "pump_motor":
			active = power_available and world.electric_pump_on
		branch["route"].animate_flow(elapsed, active)


func _sync_layout(world) -> void:
	var power_box := $BatteryDistribution as Node3D
	var gas_box := $LowPressureManifold as Node3D
	var vent := $CabinAirSupply as Node3D
	var has_starter_power: bool = world.has_starter("industry")
	var power_visible := has_starter_power
	var gas_visible: bool = world.assisted_ventilation
	for branch: Dictionary in _branches.values():
		var owner: Variant = branch["owner"]
		if owner is String and owner in ["starter", "cabin"]:
			continue
		power_visible = power_visible or branch["service"] == POWER
		gas_visible = gas_visible or branch["service"] == OXYGEN
	power_box.visible = world.legacy_layout or power_visible
	gas_box.visible = world.legacy_layout or gas_visible
	vent.visible = world.legacy_layout or world.assisted_ventilation
	var reference := Vector3(0, _deck_y, 0)
	var anchors := {
		POWER: _default_bus_positions[POWER] if world.legacy_layout else reference + Vector3(0.42, 0, -0.39),
		OXYGEN: _default_bus_positions[OXYGEN] if world.legacy_layout else reference + Vector3(-0.42, 0, -0.38),
		"cabin": _default_bus_positions["cabin"] if world.legacy_layout else reference + Vector3(-0.38, 0, 0.39),
	}
	var moved: bool = power_box.position != anchors[POWER] or gas_box.position != anchors[OXYGEN] or vent.position != anchors["cabin"]
	power_box.position = anchors[POWER]
	gas_box.position = anchors[OXYGEN]
	vent.position = anchors["cabin"]
	for branch: Dictionary in _branches.values():
		var owner: Variant = branch["owner"]
		if owner is String:
			match owner:
				"starter": branch["route"].visible = has_starter_power
				"cabin": branch["route"].visible = vent.visible
		if moved:
			_route_branch(branch, true)


func _connect(owner: Variant, service: String, socket: Node3D, outgoing: bool, floating: bool) -> void:
	var route := Route.new()
	var key := _key(owner, service)
	route.name = "Service_" + key
	add_child(route)
	route.configure(POWER_COLOR if service == POWER else OXYGEN_COLOR, 0.023 if service == POWER else 0.032)
	var branch := {"route": route, "owner": owner, "service": service, "socket": socket, "outgoing": outgoing, "floating": floating}
	_branches[key] = branch
	_route_branch(branch, true)


func _route_branch(branch: Dictionary, update_deck_path := false) -> void:
	var socket: Node3D = branch["socket"]
	var bus: Node3D = _buses[branch["service"]]
	branch["last_socket"] = socket.global_position
	var start := to_local(socket.global_position)
	var end := to_local(bus.global_position)
	var direction := global_transform.basis.inverse() * socket.global_basis.z.normalized()
	var lead := start + direction * (0.20 if branch["floating"] else 0.12)
	var is_power: bool = branch["service"] == POWER
	var lane_y := _deck_y + (0.024 if is_power else 0.046)
	var offset := 0.32 if is_power else -0.32
	var bus_lead := end + Vector3.BACK * 0.12
	if update_deck_path:
		var from := _nearest_deck_cell(lead)
		branch["deck_path"] = _deck_path(from, _nearest_deck_cell(bus_lead))
	var deck_path: Array[Vector2i] = branch["deck_path"]
	var points := PackedVector3Array([start, lead, Vector3(lead.x, lane_y, lead.z)])
	for cell: Vector2i in deck_path:
		points.append(Vector3(cell.x + offset, lane_y, cell.y + 0.33))
	points.append(Vector3(bus_lead.x, lane_y, bus_lead.z))
	points.append(bus_lead)
	points.append(end)
	var route_points := PackedVector3Array()
	for point: Vector3 in points:
		if route_points.is_empty() or point.distance_squared_to(route_points[-1]) > 0.000001:
			route_points.append(point)
	if not branch["outgoing"]:
		route_points.reverse()
	branch["route"].set_route(route_points)


func _nearest_deck_cell(point: Vector3) -> Vector2i:
	var rounded := Vector2i(roundi(point.x), roundi(point.z))
	if _decks.has(rounded):
		return rounded
	var closest := Vector2i.ZERO
	var best := INF
	for cell: Vector2i in _decks:
		var distance := Vector2(point.x, point.z).distance_squared_to(Vector2(cell))
		if distance < best:
			best = distance
			closest = cell
	return closest


func _deck_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var queue: Array[Vector2i] = [from]
	var previous := {from: from}
	var index := 0
	while index < queue.size() and not previous.has(to):
		var here := queue[index]
		index += 1
		for direction: Vector2i in Simulation.CARDINAL_DIRECTIONS:
			var adjacent := here + direction
			if _decks.has(adjacent) and not previous.has(adjacent):
				previous[adjacent] = here
				queue.append(adjacent)
	var path: Array[Vector2i] = []
	if previous.has(to):
		var cursor := to
		while cursor != from:
			path.push_front(cursor)
			cursor = previous[cursor]
		path.push_front(from)
	return path


func _equipment_socket(model: Node3D, equipment: String, service: String) -> Node3D:
	var socket := _find_socket(model, service)
	if socket != null:
		return socket
	var mount := model.get_node("EquipmentMount") as Node3D
	var footprint: Vector2i = EquipmentData.get_equipment(equipment)["footprint"]
	var x := float(footprint.x) * 0.415
	var z := float(footprint.y) * 0.402
	if service == POWER:
		var at := Vector3(x * 0.26, 0.086, z - 0.006)
		if equipment in POWER_PRODUCERS:
			at = Vector3(0.67, 0.272, 0.25)
		elif equipment == EquipmentData.REVIVAL_CHAMBER and mount.has_node("ThreeModel"):
			at = Vector3(float(footprint.x) * 0.965 * 0.29, 0.26, float(footprint.y) * 0.965 * 0.085)
		elif equipment == EquipmentData.REVIVAL_CHAMBER:
			at = Vector3(0.54, 0.37, 0.434)
		elif not mount.has_node("ThreeModel"):
			at.z = float(footprint.y) * 0.429
		return _fitting(mount, "EquipmentPowerSocket", at, Vector3.BACK, POWER)
	match equipment:
		"greenhouse":
			var at := Vector3(-float(footprint.x) * 0.965 * 0.43 - 0.109, 0.415, float(footprint.y) * 0.965 * 0.38)
			if not mount.has_node("ThreeModel"):
				at = Vector3(-(float(footprint.x) - 0.15) * 0.35 - 0.30, 0.38, (float(footprint.y) - 0.15) * 0.38)
			return _fitting(mount, "RootAerationSocket", at, Vector3.LEFT, OXYGEN)
		"dive_rig":
			if mount.has_node("ThreeModel"):
				return _fitting(mount, "DiverSupplySocket", Vector3(0.336, 0.29, 0.56), Vector3.RIGHT, OXYGEN)
			return _fitting(mount, "DiverSupplySocket", Vector3(0.238, 0.79, 0.11), Vector3.RIGHT, OXYGEN)
		"gas_compressor":
			return _fitting(mount, "OxygenReserveSocket", Vector3(x * 0.49, 0.31, z * 0.56 + 0.021), Vector3.BACK, OXYGEN)
		"air_separator", "carbon_recovery_cells":
			return _fitting(mount, "OxygenDischargeSocket", Vector3(x * 0.51, 0.24, -z * 0.60), Vector3.FORWARD, OXYGEN)
		"eel_generator", "eel_tank":
			return _fitting(mount, "TankAerationSocket", Vector3(-0.23, 0.29, 0.617), Vector3.BACK, OXYGEN)
		"puffer_oxygenator":
			var at := Vector3(float(footprint.x) * 0.965 * 0.25, 0.49, 0.174)
			if not mount.has_node("ThreeModel"):
				at = Vector3(0.47, 0.26, 0.349)
			return _fitting(mount, "PufferDischargeSocket", at, Vector3.BACK, OXYGEN)
	return _fitting(mount, "TankAerationSocket", Vector3(-0.10, 0.245, float(footprint.y) * 0.965 * 0.415), Vector3.BACK, OXYGEN)


func _find_socket(model: Node3D, service: String) -> Node3D:
	for socket_name: String in POWER_SOCKET_NAMES if service == POWER else OXYGEN_SOCKET_NAMES:
		var socket := model.find_child(socket_name, true, false) as Node3D
		if socket != null:
			return socket
	return null


func _fitting(parent: Node3D, fitting_name: String, at: Vector3, outward: Vector3, service: String) -> Node3D:
	var fixture := Geometry._pivot(parent, fitting_name + "Mount", at)
	fixture.rotation.y = atan2(outward.x, outward.z)
	var tint := POWER_COLOR if service == POWER else OXYGEN_COLOR
	var radius := 0.037 if service == POWER else 0.047
	Geometry._box(fixture, Vector3(radius * 3.0, radius * 2.45, 0.047), Vector3.ZERO, CASE_COLOR)
	Geometry._pipe(fixture, Vector3.BACK * 0.019, Vector3.BACK * 0.052, radius, COLLAR_COLOR)
	Geometry._pipe(fixture, Vector3.BACK * 0.047, Vector3.BACK * 0.084, radius * 0.80, tint)
	var socket := Marker3D.new()
	socket.name = fitting_name
	socket.position.z = 0.084
	fixture.add_child(socket)
	return socket


func _key(owner: Variant, service: String) -> String:
	return "%s_%s" % [owner, service]
