extends SceneTree

const World := preload("res://Simulation/prototype_simulation.gd")

const MAIN := preload("res://Scenes/Main/main.tscn")
const SAVE_PATH := "res://.godot/service_network_check.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1440, 900)
	await _check_new_raft()
	var game = MAIN.instantiate()
	game.simulation = World.new(true)
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var harbour = game._harbour
	var network = harbour.service_network
	_expect(network.get_node("BatteryDistribution").position == Vector3(0.48, game.DECK_Y, -1.44), "The furnished voyage preserves its existing power junction position.")
	_check_branch(network, "starter_power")
	_check_branch(network, "cabin_oxygen")
	var dynamo := _install(game, "hand_dynamo", Vector2i(-2, -2))
	var separator := _install(game, "air_separator", Vector2i(1, -4))
	var compressor := _install(game, "gas_compressor", Vector2i(-2, -4))
	var paddy := _install(game, "rice_paddy", Vector2i(1, 2))
	var greenhouse := _install(game, "greenhouse", Vector2i(-4, 2))
	var eel := _install(game, "eel_generator", Vector2i(3, -1), "floating")
	_check_branch(network, "%d_power" % dynamo)
	_check_branch(network, "%d_power" % separator)
	_check_branch(network, "%d_oxygen" % separator)
	_check_branch(network, "%d_power" % compressor)
	_check_branch(network, "%d_oxygen" % compressor)
	_check_branch(network, "%d_oxygen" % greenhouse)
	_check_branch(network, "%d_power" % eel)
	_check_branch(network, "%d_oxygen" % eel)
	_expect(not network._branches.has("%d_power" % greenhouse), "Root aeration must use an oxygen pipe without a spurious electric connector.")
	_connect_irrigation(game, paddy)
	_check_water_lines(game, paddy)
	_move_tank_and_reconnect(game, paddy)
	_move_brine(game, paddy)
	_expect(not network._branches.has("pump_motor_power"), "A hand pump must have no electrical branch before a motor is installed.")
	game.simulation.wood += 1
	game.simulation.metal += 2
	game._toggle_pump_motor()
	_check_branch(network, "pump_motor_power")
	_move_water_equipment(game, "pump", Vector2i(-1, 0))
	_check_branch(network, "pump_motor_power")
	harbour.update_visuals()
	_check_water_lines(game, paddy)

	if harbour.moorings.has(eel):
		var berth: RigidBody3D = harbour.moorings[eel]
		berth.position += Vector3(0.14, 0.11, -0.11)
		berth.rotate_y(0.17)
	harbour.update_visuals()
	_check_branch(network, "%d_power" % eel)
	_check_branch(network, "%d_oxygen" % eel)
	var old_route: Node3D = network._branches.get("%d_oxygen" % separator, {}).get("route")
	harbour._remove_installation_visual(separator)
	_expect(not network._branches.has("%d_oxygen" % separator) and not network._branches.has("%d_power" % separator),
		"Removing a model must remove both of its service branches.")
	_expect(old_route != null and old_route.get_parent() == null, "Removed service geometry must immediately leave the scene.")
	harbour.refresh_installations()
	_check_branch(network, "%d_power" % separator)
	_check_branch(network, "%d_oxygen" % separator)

	var before: int = network._branches.size()
	var saved: bool = game._save_game(SAVE_PATH)
	_expect(saved and game._load_game(SAVE_PATH), "The service network fixture must save and reload through the real voyage loader.")
	harbour.update_visuals()
	_expect(network._branches.size() == before, "Loading the voyage must restore each service branch exactly once.")
	_check_branch(network, "%d_oxygen" % separator)
	_check_branch(network, "%d_power" % eel)
	_check_branch(network, "pump_motor_power")
	_check_water_lines(game, paddy)

	game.simulation.industry.energy["electric"] = 0
	harbour.update_visuals()
	_expect(not network._branches["starter_power"]["route"].get("_flow").visible, "The power indicator turns off on an empty electric bus.")
	game.simulation.industry.energy["electric"] = 1
	harbour.update_visuals()
	_expect(network._branches["starter_power"]["route"].get("_flow").visible, "The power indicator turns on when electricity is stored.")
	game._toggle_pump_motor()
	harbour.update_visuals()
	_expect(not network._branches["pump_motor_power"]["route"].get("_flow").visible,
		"The pump motor keeps its physical cable with its power switch off.")

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	if _failures == 0:
		print("Service network checks passed.")
	_capture_or_quit(game)


func _check_new_raft() -> void:
	var game = MAIN.instantiate()
	game.arrival_enabled = false
	root.add_child(game)
	game.set_process(false)
	await process_frame
	var harbour = game._harbour
	var network = harbour.service_network
	var power: Node3D = network.get_node("BatteryDistribution")
	var oxygen: Node3D = network.get_node("LowPressureManifold")
	var cabin: Node3D = network.get_node("CabinAirSupply")
	_expect(not power.visible and not oxygen.visible and not cabin.visible, "The new raft has no installed utility fixtures.")
	_expect(not network._branches["starter_power"]["route"].visible and not network._branches["cabin_oxygen"]["route"].visible, "The empty raft hides both legacy utility routes.")
	var dynamo := _install(game, "hand_dynamo", Vector2i(0, -1))
	harbour.update_visuals()
	_expect(power.visible and not oxygen.visible and not cabin.visible, "A new dynamo brings power distribution only.")
	var separator := _install(game, "air_separator", Vector2i(-1, 0))
	harbour.update_visuals()
	_expect(power.visible and oxygen.visible and not cabin.visible, "The separator opens the oxygen manifold. Cabin equipment is still hidden.")
	_check_branch(network, "%d_power" % dynamo)
	_check_branch(network, "%d_oxygen" % separator)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game._game_snapshot()))
	_expect(game._restore_game(saved), "The new utility layout survives the normal voyage loader.")
	harbour.update_visuals()
	_expect(power.visible and oxygen.visible and not cabin.visible, "Reloading the new voyage restores the installed utilities only.")
	_expect(power.position.is_equal_approx(Vector3(0.42, game.DECK_Y, -0.39)), "The new utility junction fits inside its opening raft.")
	_check_branch(network, "%d_power" % dynamo)
	_check_branch(network, "%d_oxygen" % separator)
	game.queue_free()
	await process_frame


func _capture_or_quit(game) -> void:
	var shot := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			shot = argument.trim_prefix("--capture=")
	if not shot.is_empty():
		game._hud.hide_dialogs()
		game._hud._notification_box.hide()
		var camera: Camera3D = game.get_node("Camera")
		camera.position = Vector3(7.8, 11.2, 10.9)
		camera.look_at(Vector3(0, 0, -0.5), Vector3.UP)
		camera.size = 12.0
		for frame in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_expect(image.save_png(shot) == OK, "The service network render must save as a PNG.")
	quit(_failures)


func _install(game, equipment: String, origin: Vector2i, mode := "deck") -> int:
	var world = game.simulation
	if mode == "deck":
		for cell: Vector2i in world.construction.cells_for(equipment, origin):
			for debris_id: int in world.debris.keys():
				if world._debris_cell(world.debris[debris_id]["position"]) == cell:
					world.salvage(debris_id)
			world.decks[cell] = true
			world.steel_decks[cell] = true
	var cost: Dictionary = world.construction.total_cost(equipment, mode)
	for material: String in cost:
		world.construction.import_material(material, cost[material])
	var reason: String = world.construction.build(equipment, mode, origin, world.decks, game._harbour.deck_reservations(), world.steel_decks)
	_expect(reason.is_empty(), "Could not install %s. %s" % [equipment, reason])
	game._refresh_scene()
	game._harbour.refresh_installations()
	return world.construction.latest_id if reason.is_empty() else -1


func _connect_irrigation(game, paddy: int) -> void:
	game.simulation.construction.import_material("copper_pipe", 3)
	game.simulation.construction.import_material("coupler", 1)
	_expect(game.simulation.fields.connect_irrigation(paddy, game.simulation), "The paddy must connect to the starter freshwater tank.")
	game._harbour.update_visuals()


func _check_branch(network, key: String) -> void:
	var branch: Dictionary = network._branches.get(key, {})
	_expect(not branch.is_empty(), "Missing visible branch %s." % key)
	if branch.is_empty():
		return
	var socket: Node3D = branch["socket"]
	var bus: Node3D = network._buses[branch["service"]]
	var from := socket.global_position if branch["outgoing"] else bus.global_position
	var to := bus.global_position if branch["outgoing"] else socket.global_position
	_check_ends(branch["route"], from, to, key)
	_expect(not socket.get_parent().find_children("*", "MeshInstance3D", true, false).is_empty(),
		"Each fallback socket must be mounted on a visible fitting.")


func _check_water_lines(game, paddy: int) -> void:
	var world = game.simulation
	var source: Vector2i = world.water_equipment_cell("source")
	var pump: Vector2i = world.water_equipment_cell("pump")
	var filter: Vector2i = world.water_equipment_cell("filter")
	var tank: Vector2i = world.water_equipment_cell("tank")
	var brine: Vector2i = world.water_equipment_cell("brine_tank")
	_check_ends(game._ship_lines[0], game._port(source, "RawOutlet"), game._port(pump, "RawInlet"), "raw water")
	_check_ends(game._ship_lines[1], game._port(pump, "PressureOutlet"), game._port(filter, "PressureInlet"), "pump discharge")
	_check_ends(game._ship_lines[2], game._port(filter, "FreshOutlet"), game._port(tank, "FreshInlet"), "freshwater")
	_check_ends(game._ship_lines[3], game._port(filter, "BrineOutlet"), game._port(brine, "BrineInlet"), "brine")
	_expect(game._harbour.irrigation_lines.has(paddy), "Connected irrigation must have visible geometry.")
	if not game._harbour.irrigation_lines.has(paddy):
		return
	var model: Node3D = game._harbour.models[paddy]
	var inlet := model.find_child("PaddyInlet", true, false) as Node3D
	_expect(inlet != null, "The installed rice paddy must have its own inlet.")
	if inlet != null:
		var line: Node3D = game._harbour.irrigation_lines[paddy]
		var from: Vector3 = game._port(tank, "IrrigationOutlet")
		_expect(_shares_pipe_end(line, from) and _shares_pipe_end(line, inlet.global_position),
			"Irrigation cylinders must reach both real sockets.")


func _move_tank_and_reconnect(game, paddy: int) -> void:
	var slot := Vector2i(1, -1)
	_move_water_equipment(game, "tank", slot)
	_expect(not game._harbour.irrigation_lines.has(paddy), "Moving the freshwater tank must clear the prior irrigation geometry.")
	_connect_irrigation(game, paddy)
	_check_water_lines(game, paddy)


func _move_brine(game, paddy: int) -> void:
	_move_water_equipment(game, "brine_tank", Vector2i(0, -1))
	game._harbour.update_visuals()
	_check_water_lines(game, paddy)


func _move_water_equipment(game, kind: String, slot: Vector2i) -> void:
	var current: Vector2i = game.simulation.water_equipment_cell(kind)
	var camera: Camera3D = game.get_node("Camera")
	var target := Vector3(slot.x, game.DECK_Y, slot.y)
	var model: Node3D = game._equipment_nodes[current]
	_expect(game._begin_water_move(camera.unproject_position(model.global_position + Vector3.UP * 0.43)),
		"Selecting %s should enable movement." % kind)
	game._click_world(camera.unproject_position(target))
	_expect(game.simulation.water_equipment_cell(kind) == slot, "The clicked deck position must receive %s." % kind)


func _shares_pipe_end(line: Node3D, socket: Vector3) -> bool:
	for piece: Node3D in line.get_children():
		var cylinder := piece.get("mesh") as CylinderMesh
		if cylinder == null or not is_equal_approx(cylinder.top_radius, 0.036):
			continue
		var above := Vector3.UP * cylinder.height * 0.5
		if piece.to_global(above).is_equal_approx(socket) or piece.to_global(-above).is_equal_approx(socket):
			return true
	return false


func _check_ends(route: Node3D, from: Vector3, to: Vector3, label: String) -> void:
	var path: PackedVector3Array = route.get("_path")
	_expect(path.size() >= 2 and route.to_global(path[0]).is_equal_approx(from) and route.to_global(path[-1]).is_equal_approx(to),
		"%s geometry must reach both real sockets." % label)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
