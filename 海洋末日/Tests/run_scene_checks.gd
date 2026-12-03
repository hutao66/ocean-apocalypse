extends SceneTree

const World := preload("res://Simulation/prototype_simulation.gd")

const MAIN := preload("res://Scenes/Main/main.tscn")
const TEST_SAVE := "res://.godot/scene_check_save.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var game = MAIN.instantiate()
	game.simulation = World.new(true)
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var camera: Camera3D = game.get_node("Camera")
	var hud = game.get_node("HUD")

	hud._filter_button.pressed.emit()
	hud._pump_button.pressed.emit()
	_expect(game.simulation.tick < game.simulation.pump_arrival_tick and game.simulation.raw_water == 0, "Water stays still until the operator arrives.")
	_wait_for_crew(game, game.simulation.pump_arrival_tick)
	for index in range(6):
		game.simulation.step()
	_expect(game.simulation.raw_water > 0 and game.simulation.tank_water == 0, "Stopping the membrane must leave the potable tank empty.")
	hud._filter_button.pressed.emit()
	for step in range(3):
		game.simulation.step()
	_expect(game.simulation.tank_water > 0 and game.simulation.brine_water > 0, "Running the membrane must produce potable water and brine separately.")

	game._update_floating_visuals()
	var wood_before: int = game.simulation.wood
	var first_debris: Node3D = game._debris_nodes[1]
	_click_world(game, camera, first_debris.position + Vector3(0, 0.22, 0))
	_expect(not game.simulation.debris.has(1) and game.simulation.wood > wood_before, "Clicking a visible debris item must collect it exactly once.")

	var sea_menu_point := Vector2(430, 620)
	_mouse_click(game, sea_menu_point, MOUSE_BUTTON_RIGHT)
	_expect(hud._chart.visible, "A secondary click opens the local chart menu.")
	hud._chart.chosen.emit("blueprints")
	await process_frame
	_expect(hud.blueprint_book.visible, "The chart menu opens the blueprint book.")
	hud.blueprint_book._pick("deck")
	hud.blueprint_book._take_blueprint()
	_click_world(game, camera, Vector3(0, 0.32, -3))
	_expect(game.simulation.decks.has(Vector2i(0, -3)), "Clicking an adjacent water cell in deck mode must build it.")
	hud.blueprint_selected.emit("net", "deck")
	_click_world(game, camera, Vector3(0, 0.0, -4))
	_expect(game.simulation.buildings.get(Vector2i(0, -4)) == "net" and not game.simulation.decks.has(Vector2i(0, -4)), "The net must hang in water off the deck.")
	game.simulation._add_debris("wood", Vector2(0.18, -4.23))
	game._refresh_scene()
	game._select_build("")
	var net_cell := Vector2i(0, -4)
	hud.show_equipment("net", game.simulation, net_cell)
	_expect(game.simulation.net_salvage_enabled(net_cell), "Newly installed nets are automatically enabled.")
	hud._pump_button.pressed.emit()
	_expect(not game.simulation.net_salvage_enabled(net_cell), "The automation button can pause the inspected net.")
	hud._pump_button.pressed.emit()
	_expect(game.simulation.net_salvage_enabled(net_cell) and not game.simulation.auto_salvage, "Restarting the inspected net does not enable the crane.")
	game.simulation.step()
	_expect(game.simulation.salvage_jobs.has(Vector2i(0, -4)), "The net must start an observable job before crediting material.")
	for index in range(10):
		game.simulation.step()
	game._update_salvage_motion()
	var net: Node3D = game._equipment_nodes[Vector2i(0, -4)]
	var basket := net.get_node("NetLift") as Node3D
	_expect(basket.position.y > 0.15, "The net basket must lift during a collection job.")

	game.simulation.metal += 3
	game.simulation.set_auto_salvage(true)
	hud.blueprint_selected.emit("crane", "deck")
	_click_world(game, camera, Vector3(2, 0.32, 2))
	var crane_cell := Vector2i(2, 2)
	_expect(game.simulation.buildings.get(crane_cell) == "crane", "The crane must occupy a waterfront deck cell.")
	game.simulation._add_debris("metal", Vector2(5.45, 2.0))
	game._refresh_scene()
	var crane: Node3D = game._equipment_nodes[crane_cell]
	var hook := crane.get_node("BoomYaw/BoomPitch/Hook/GrabPoint") as Node3D
	var hook_at_rest := hook.global_position
	for index in range(8):
		game.simulation.step()
	game._update_salvage_motion()
	_expect(game.simulation.salvage_jobs.has(crane_cell), "The crane must have a timed job before it returns material.")
	_expect(hook.global_position.distance_to(hook_at_rest) > 0.5, "The crane hook must move into position during the job.")

	_expect(game._save_game(TEST_SAVE), "The scene must be able to write save data.")
	var saved_water: int = game.simulation.tank_water
	game.simulation.step()
	_expect(game._load_game(TEST_SAVE), "The scene must be able to restore the saved game.")
	_expect(game.simulation.tank_water == saved_water and game.simulation.auto_salvage, "Loading must restore the tank and automation setting.")
	_wait_for_crew(game, game.simulation.pump_arrival_tick)
	for step in range(3):
		game.simulation.step()
	_expect(game.simulation.tank_water > saved_water, "Water production must continue after load.")

	_check_floating_station(game, camera)
	_check_linked_facilities(game)
	_check_pipe_ports(game)
	_check_harbour(game, camera)
	await _check_breeding_station(game)
	await _check_greenhouse_worktop(game)
	_check_operator_worktops(game)
	await _check_medical_and_material_worktops(game)
	await _check_farm_and_revival(game)
	var before_pause: int = game.simulation.tick
	game._set_speed(0)
	game._process(0.21)
	_expect(game.simulation.tick == before_pause, "Pausing must stop world and industry ticks.")
	game._set_speed(4)
	game._process(0.14)
	_expect(game.simulation.tick == before_pause + 5, "Changing speed must increase fixed-step cadence.")

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(TEST_SAVE)
	if _failures == 0:
		print("Interactive scene checks passed.")
	quit(_failures)


func _click_world(game, camera: Camera3D, world_point: Vector3) -> void:
	_mouse_click(game, camera.unproject_position(world_point), MOUSE_BUTTON_LEFT)


func _mouse_click(game, at: Vector2, mouse_button: MouseButton) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = mouse_button
	click.position = at
	click.pressed = true
	game.get_viewport().push_input(click, true)
	var released := click.duplicate() as InputEventMouseButton
	released.pressed = false
	game.get_viewport().push_input(released, true)


func _check_harbour(game, camera: Camera3D) -> void:
	game._hud.hide_dialogs()
	camera.size = 12.9
	camera.position = Vector3(10, 13.6, 15.5)
	camera.look_at(Vector3.ZERO)
	var before: int = game.simulation.aquaculture.inventory["eel_juvenile"]
	var harbour = game._harbour
	game._hud.blueprint_selected.emit("fishing_raft", "floating")
	_click_world(game, camera, Vector3(-2, 0.0, 3))
	var rod_id: int = game.simulation.construction.latest_id
	_expect(rod_id > 0 and game.simulation.construction.installations[rod_id]["equipment"] == "fishing_raft", "The rod platform builds at the clicked berth.")
	game._hud.harbour_panel.action_requested.emit("gear:rod:eel")
	_expect(harbour.rod_panel.visible, "The installed rod opens the timing and tension minigame.")
	harbour.rod_panel.catch_landed.emit("eel")
	harbour.rod_panel.close_fishing()
	game._hud.harbour_panel.action_requested.emit("route:eel:stock")
	_expect(game.simulation.aquaculture.inventory["eel_juvenile"] > before, "A landed eel can be routed from the holding bucket to the stock nursery.")
	game._harbour.command("expedition")
	_expect(harbour.expedition_panel.visible and harbour.expedition_panel.is_inside_tree(), "The chart opens through the main gameplay command.")
	harbour.expedition_panel.close_chart()
	game._hud.hide_dialogs()
	game._hud.blueprint_selected.emit("eel_generator", "floating")
	_click_world(game, camera, Vector3(1, 0.0, 3))
	var id: int = game.simulation.construction.latest_id
	_expect(id > 0 and game._harbour.moorings.has(id) and game._harbour._aquaculture_top.visible, "A floating eel blueprint builds from the world click and opens its pen worktop.")
	if id <= 0:
		return
	game._harbour._aquaculture_top.operation_requested.emit("stock_eel")
	_expect(game._harbour._aquaculture_top._title.text == "电鳗发动机", "The equipment panel retains the user's proper name.")
	_expect(game.simulation.aquaculture.pen_state("eel", id)["count"] == 1, "The built eel generator accepts caught eels.")
	_expect(game._save_game(TEST_SAVE) and game._load_game(TEST_SAVE), "New systems can save and load from the scene.")
	_expect(game._harbour.models.has(id) and game.simulation.aquaculture.pen_state("eel", id)["count"] == 1, "Loading reconstructs the floating install and its stock.")


func _check_breeding_station(game) -> void:
	var data = game.simulation
	var harbour = game._harbour
	for cell: Vector2i in [Vector2i(-8, -8), Vector2i(-7, -8)]:
		data.decks[cell] = true
		data.steel_decks[cell] = true
	var equipment := "crop_breeding_station"
	var total_cost: Dictionary = data.construction.total_cost(equipment, "deck")
	for item: String in total_cost:
		data.construction.import_material(item, int(total_cost[item]))
	var fault: String = data.construction.build(equipment, "deck", Vector2i(-8, -8), data.decks, {}, data.steel_decks)
	_expect(fault.is_empty(), "The breeding fixture uses a built station.")
	if not fault.is_empty():
		return
	var site: int = data.construction.latest_id
	harbour.open_installation(site)
	var planters = harbour._planters
	await process_frame
	data.settlement.inventory["greens"] = 2
	data.settlement.seed_candidates["greens"] = 1
	var seeds: int = data.settlement.inventory["seed_greens"]
	var water: int = data.available_water()
	planters._tool_buttons["sample"].pressed.emit()
	planters._buttons[0].pressed.emit()
	_expect(data.settlement.inventory["greens"] == 2, "The control pot accepts inspection and leaves inventory unchanged.")
	planters._tool_buttons["seed"].pressed.emit()
	planters._buttons[1].pressed.emit()
	_expect(data.settlement.inventory["seed_greens"] == seeds, "Placing the seed before the sample has no effect.")
	var sample: Button = planters._tool_buttons["sample"]
	var reference: Button = planters._buttons[0]
	var trial: Button = planters._buttons[1]
	var sample_center := sample.get_global_rect().get_center()
	var cup_offset := Vector2(trial.size.x * 0.5, 98.0)
	_drag_on_worktop(sample_center, reference.get_global_rect().position + cup_offset)
	_expect(data.settlement.inventory["greens"] == 2, "Physically dragging a sample over the reference pot keeps it intact.")
	_drag_on_worktop(sample_center, trial.get_global_rect().position + Vector2(18.0, cup_offset.y))
	_expect(data.settlement.inventory["greens"] == 2, "Dropping on the trial card outside the drawn pot leaves the sample untouched.")
	_drag_on_worktop(sample_center, trial.get_global_rect().position + cup_offset)
	_expect(data.settlement.inventory["greens"] == 1, "Dragging the sample into the trial pot consumes one sample.")
	var seed_tool: Button = planters._tool_buttons["seed"]
	_mouse_click(game, seed_tool.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_mouse_click(game, trial.get_global_rect().position + cup_offset, MOUSE_BUTTON_LEFT)
	_expect(data.settlement.inventory["seed_greens"] == seeds - 1, "Clicking a tool and the trial pot sows one seed.")
	_expect(game._save_game(TEST_SAVE) and game._load_game(TEST_SAVE), "The paid, unwatered trial can be saved and reloaded through the scene.")
	data = game.simulation
	harbour.open_installation(site)
	planters = harbour._planters
	_expect(planters._pot_state[1]["detail"].contains("待浇水"), "Reloading reopens the trial on the next real tool operation.")
	planters._tool_buttons["water"].pressed.emit()
	planters._buttons[1].pressed.emit()
	_expect(water >= 2 and data.available_water() == water - 2 and data.settlement.selection_station_id == site, "Irrigating uses actual onboard water and starts the installed station.")


func _check_greenhouse_worktop(game) -> void:
	var data = game.simulation
	var harbour = game._harbour
	var slot := Vector2i(-12, -11)
	for x in range(4):
		for y in range(4):
			var cell := slot + Vector2i(x, y)
			data.decks[cell] = true
			data.steel_decks[cell] = true
	for material: String in data.construction.total_cost("greenhouse", "deck"):
		data.construction.import_material(material, int(data.construction.total_cost("greenhouse", "deck")[material]))
	var fault: String = data.construction.build("greenhouse", "deck", slot, data.decks, {}, data.steel_decks)
	_expect(fault.is_empty(), "The farm fixture uses an installed greenhouse.")
	if not fault.is_empty():
		return
	var site: int = data.construction.latest_id
	data.fields.sync(data.construction.installations, data.tick)
	harbour.open_installation(site)
	await process_frame
	var farm = harbour._farm_top
	var tray: Control = farm._tray
	var origin := tray.get_global_rect().position
	var vent := origin + tray.size * Vector2(0.71, 0.22)
	var oxygen := origin + tray.size * Vector2(0.91, 0.57)
	var plot: Dictionary = data.fields.plots[site]
	var vents_before: bool = plot["vents_open"]
	var oxygen_before: bool = plot["aeration_on"]
	_drag_on_worktop(vent, vent + Vector2(6, 0))
	_expect(plot["vents_open"] == vents_before, "A partial vent stroke leaves the louver in its previous position.")
	_drag_on_worktop(vent, vent + Vector2(24, 0))
	_expect(plot["vents_open"] != vents_before, "Turning the drawn handwheel changes this greenhouse vent state.")
	_drag_on_worktop(oxygen, oxygen + Vector2(0, 24))
	_expect(plot["aeration_on"] != oxygen_before, "The oxygen wheel changes the root supply on the same site.")


func _drag_on_worktop(origin: Vector2, destination: Vector2) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = origin
	button.global_position = origin
	button.pressed = true
	root.push_input(button, true)
	var position := origin
	for fraction: float in [0.22, 0.5, 1.0]:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = origin.lerp(destination, fraction)
		motion.global_position = motion.position
		motion.relative = motion.position - position
		root.push_input(motion, true)
		position = motion.position
	button.pressed = false
	button.position = destination
	button.global_position = destination
	root.push_input(button, true)


func _check_operator_worktops(game) -> void:
	var data = game.simulation
	var harbour = game._harbour
	data.decks[Vector2i(-8, -7)] = true
	for entry in [["air_separator", Vector2i(-4, 1)], ["galley", Vector2i(-8, -6)]]:
		var cost: Dictionary = data.construction.total_cost(entry[0], "floating")
		for item: String in cost:
			data.construction.import_material(item, int(cost[item]))
		var fault: String = data.construction.build(entry[0], "floating", entry[1], data.decks, harbour.deck_reservations(), data.steel_decks)
		_expect(fault.is_empty(), "The worktop test installs %s through construction: %s" % [entry[0], fault])
		if not fault.is_empty():
			return
		harbour.refresh_installations()
		harbour.open_installation(data.construction.latest_id)
		var worktop = harbour._operator
		_expect(worktop.visible, "A click on the installed facility opens its worktop.")
		if entry[0] == "air_separator":
			worktop._footer_actions.get_child(0).pressed.emit()
			game._hud.harbour_panel.action_requested.emit("dispatch:separate_air")
			var settings: HBoxContainer = harbour._dispatch_controls.get_child(1)
			var target: SpinBox = settings.get_child(1)
			var automatic: CheckButton = settings.get_child(2)
			_expect(not automatic.button_pressed, "A new work order does not display as already enabled.")
			target.value = 5
			automatic.button_pressed = true
			settings.get_child(3).pressed.emit()
			var rule: Dictionary = data.industry.automation_state("separate_air")
			_expect(rule["high"] == 5 and rule["enabled"], "The device control saves one stock target and the enabled state.")
			continue
		data.aquaculture.inventory["anchovy"] = 1
		data.settlement.inventory["grain"] = 1
		data.industry.execute("heating")
		harbour._refresh_operator()
		var recipe: int = worktop._order_ids(worktop._orders).find("cook_anchovy_toast")
		_expect(recipe >= 0, "The galley offers baked flatbread.")
		if recipe < 0:
			return
		worktop._pick(recipe)
		_expect(worktop._menu.selected == recipe and worktop._prepare.text == "推入烤盘", "The selected recipe updates both the book and its cookware.")
		worktop._load_material("anchovy")
		worktop._load_material("grain")
		worktop._turn_dial()
		worktop._prepare_batch()
		worktop._commit_batch()
		_expect(data.aquaculture.inventory["anchovy_toast"] == 1 and data.aquaculture.inventory["anchovy"] == 0, "The oven posts cooked food and spends the staged catch.")


func _check_medical_and_material_worktops(game) -> void:
	var data = game.simulation
	var harbour = game._harbour
	var camera: Camera3D = game._camera
	var cabinet: Node3D = game._facilities["medical"]
	game._hud.hide_dialogs()
	_click_world(game, camera, cabinet.global_position + Vector3.UP * 0.48)
	await process_frame
	var worktop = harbour._operator
	_expect(worktop.visible and harbour._operator_mode == "medical", "The physical medical table directly opens its fabrication worktop.")
	if not worktop.visible or harbour._operator_mode != "medical":
		return
	data.settlement.inventory["cloth"] = 2
	var bandages: int = data.settlement.inventory["bandage"]
	harbour._refresh_operator()
	worktop.select_order("medical_pack")
	worktop._load_material("cloth")
	worktop._prepare_batch()
	worktop._commit_batch()
	_expect(data.settlement.inventory["bandage"] == bandages + 2, "The physical medical worktop makes two bandages from one unit of cloth.")
	game._hud.hide_dialogs()

	var slot := Vector2i(-8, -11)
	for x in range(2):
		for y in range(2):
			data.decks[slot + Vector2i(x, y)] = true
			data.steel_decks[slot + Vector2i(x, y)] = true
	var id := "clean_wrap_press"
	var cost: Dictionary = data.construction.total_cost(id, "deck")
	for material: String in cost:
		data.construction.import_material(material, cost[material])
	var fault: String = data.construction.build(id, "deck", slot, data.decks, {}, data.steel_decks)
	_expect(fault.is_empty(), "The medical materials fixture uses an installed wrapping press.")
	if not fault.is_empty():
		return
	var station: int = data.construction.latest_id
	data.construction.import_material("cloth", 2)
	data.construction.import_material("absorbent", 1)
	var wrapping: int = data.construction.materials.get("clean_wrap", 0)
	harbour.open_installation(station)
	_expect(worktop.visible and harbour._operator_site == station and harbour._operator_mode == "batch", "The installed material press opens its own operation and warehouse tickets.")
	worktop._load_material("cloth")
	worktop._load_material("cloth")
	worktop._load_material("absorbent")
	worktop._prepare_batch()
	worktop._commit_batch()
	_expect(data.construction.materials.get("clean_wrap", 0) == wrapping + 2 and data.construction.installations[station]["cycles"] == 1, "The wrapping press yields its output and records the batch on this machine.")


func _check_farm_and_revival(game) -> void:
	var data = game.simulation
	var harbour = game._harbour
	harbour.command("farm")
	await process_frame
	var farm = harbour._farm_top
	var tray = farm._tray
	var seed_before: int = data.settlement.inventory["seed_greens"]
	var ticket := {"owner": farm.get_instance_id(), "revision": farm._revision, "action": "farm_greens"}
	var soil: Vector2 = tray.size * Vector2(0.5, 0.64)
	_expect(not tray._can_drop_data(tray.size * Vector2(0.5, 0.1), ticket), "A seed cannot be dropped on the greenhouse roof region.")
	_expect(tray._can_drop_data(soil, ticket), "The soil accepts a seed packet.")
	tray._drop_data(soil, ticket)
	_expect(data.settlement.crop == "greens" and data.settlement.inventory["seed_greens"] == seed_before - 1, "Seeding the physical tray spends one seed.")

	harbour.command("companions")
	harbour.companion_gallery.revival_blueprint_requested.emit()
	var station = harbour._revival_top
	var locker = harbour.revival
	var book = game._hud.blueprint_book
	var chamber_id: String = harbour.Catalog.REVIVAL_CHAMBER
	await process_frame
	_expect(book.visible and book._selected == chamber_id and not station.visible, "The partner catalogue opens the deck chamber blueprint.")
	_expect(not book._mode.visible and not locker.operate("archive", data), "The revival chamber requires deck construction before operation.")
	var origin := Vector2i(-3, -3)
	data.wood += 6
	for cell: Vector2i in [Vector2i(-3, -2), Vector2i(-2, -3), origin]:
		for debris_id: int in data.debris.keys():
			if data._distance_to_deck_cell(data.debris[debris_id]["position"], cell) < data.DEBRIS_SHORE_MARGIN:
				data.salvage(debris_id)
		var placement_fault: String = data.build_failure_reason(cell, "deck")
		_expect(data.build(cell, "deck"), "Expand the platform for the two-by-two revival chamber: %s" % placement_fault)
	game._refresh_scene()
	var chamber_cost: Dictionary = data.construction.total_cost(chamber_id, "deck")
	var steel_before: int = data.construction.materials.get("steel_plate", 0)
	book._take_blueprint()
	var camera: Camera3D = game.get_node("Camera")
	_click_world(game, camera, Vector3(origin.x, game.DECK_Y, origin.y))
	var installation_id: int = data.construction.installation_at(origin)
	_expect(installation_id > 0 and harbour.models.has(installation_id) and data.construction.materials["steel_plate"] == steel_before - chamber_cost["steel_plate"], "Placing the blueprint creates a paid, visible deck device.")
	if not harbour.models.has(installation_id):
		return
	station.hide()
	var model: Node3D = harbour.models[installation_id]
	var hatch := model.find_child("Hatch", true, false) as Node3D
	_expect(hatch != null, "The installed chamber exposes its own hatch in 3D.")
	if hatch == null:
		return
	_click_world(game, camera, hatch.global_position + Vector3.UP * 0.32)
	_expect(station.visible and locker.stage == "archive", "Clicking the 3D chamber opens its local worktop.")
	_expect(locker.set_species("triceratops"), "The chamber accepts the surveyed Triceratops record.")
	station._operate("archive")
	_expect(locker.stage == "archive", "No revival starts until the expedition archive is delivered.")
	data.expedition.discoveries["antarctic_archive"] = 1
	station._operate("archive")
	data.construction.import_material("cold_liner", 1)
	var liners_before: int = data.construction.materials.get("cold_liner", 0)
	station._operate("insulation")
	_expect(locker.stage == "provisions" and int(data.construction.materials["cold_liner"]) == liners_before - 1, "Fitting the liner consumes the existing construction stock.")
	data.settlement.inventory["grain"] = 2
	if data.available_water() < 2:
		data.industry.deposit("freshwater", 1)
		data.receive_workshop_water()
	var water: int = data.available_water()
	station._operate("provisions")
	_expect(data.available_water() == water - 2 and data.settlement.inventory["grain"] == 1, "The chamber draws real water and rations.")
	await process_frame
	var grip: Vector2 = station._chamber.get_global_rect().position + station._chamber.size * Vector2(0.55, 0.51)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = grip
	press.pressed = true
	game.get_viewport().push_input(press, true)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(0, 38)
	drag.position = grip + drag.relative
	game.get_viewport().push_input(drag, true)
	await process_frame
	var release := press.duplicate() as InputEventMouseButton
	release.position = drag.position
	release.pressed = false
	game.get_viewport().push_input(release, true)
	_expect(locker.stage == "running", "Pulling the on-chamber latch starts the fictional chamber.")
	_expect(game._save_game(TEST_SAVE) and game._load_game(TEST_SAVE) and locker.stage == "running", "The active chamber survives a project save round trip.")
	_expect(game.simulation.construction.installation_at(origin) == installation_id and harbour.models.has(installation_id), "The deck address and rebuilt visual survive the same save round trip.")


func _check_floating_station(game, camera: Camera3D) -> void:
	var hud = game.get_node("HUD")
	game.simulation.wood = 20
	game.simulation.metal = 20
	for part_id in ["intake", "filter", "pump", "outlet", "connection_set", "drive_reduction"]:
		hud.workshop.part_selected.emit(part_id)
	hud.workshop.ports_requested.emit()
	hud.workshop.fabrication_requested.emit()
	var simulation = game.simulation
	_expect(simulation.station.built and game._station != null, "Six verified components should produce a separate floating station.")
	_expect(simulation.station.station_parts.get("drive") == "drive_reduction", "The built machine must preserve its selected mechanism.")
	hud._pump_button.pressed.emit()
	_expect(game._station_mooring != null, "The afloat rig must be connected to an invisible physics constraint.")
	_expect(game.simulation.station_arrival_tick > game.simulation.tick, "Assignment to an offshore station must schedule a walk and crossing.")
	_wait_for_crew(game, game.simulation.station_arrival_tick)
	var initially: int = simulation.station.freshwater
	for index in range(6):
		simulation.step()
	_expect(simulation.station.freshwater == initially, "The offshore station must produce nothing while disconnected.")
	hud.station_hose_requested.emit()
	for index in range(5):
		simulation.step()
	_expect(simulation.station.freshwater > initially and simulation.station.feed_drawn == simulation.station.freshwater + simulation.station.brine, "Connected offshore stations must deliver processed water and conserve input mass.")
	hud.station_service_requested.emit()
	_expect(simulation.station.wear == 0, "Servicing must reset membrane wear.")
	_expect(game._save_game(TEST_SAVE) and game._load_game(TEST_SAVE) and game.simulation.station.connected, "The floating station and its connection must survive a save.")
	var beginning := camera.position
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = Vector2(650, 480)
	click.pressed = true
	game.get_viewport().push_input(click, true)
	var movement := InputEventMouseMotion.new()
	movement.relative = Vector2(95, 20)
	movement.position = click.position + movement.relative
	movement.button_mask = MOUSE_BUTTON_MASK_RIGHT
	game.get_viewport().push_input(movement, true)
	var released := click.duplicate() as InputEventMouseButton
	released.position = movement.position
	released.pressed = false
	game.get_viewport().push_input(released, true)
	_expect(camera.position.distance_to(beginning) > 0.1, "Dragging through the normal input handler must pan the camera.")
	var left_start := camera.position
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(500, 560)
	click.pressed = true
	game.get_viewport().push_input(click, true)
	movement = InputEventMouseMotion.new()
	movement.position = Vector2(580, 581)
	movement.relative = movement.position - click.position
	movement.button_mask = MOUSE_BUTTON_MASK_LEFT
	game.get_viewport().push_input(movement, true)
	released = click.duplicate() as InputEventMouseButton
	released.position = movement.position
	released.pressed = false
	game.get_viewport().push_input(released, true)
	_expect(camera.position.distance_to(left_start) > 0.1, "Dragging with the left button in the world must pan rather than click.")
	var size_before := camera.size
	game._zoom(Vector2(680, 410), 0.30)
	_expect(camera.size < size_before and camera.size < 8.5, "Zoom must permit an inspection closer than the former minimum.")
	game._hud.toggle_warehouse()
	game._hud.refresh(game.simulation)
	_expect(game._hud.warehouse.visible, "The warehouse must open through the HUD.")
	var bandages_before: int = game.simulation.settlement.inventory["bandage"]
	game._hud.warehouse.action_requested.emit("medical_bandage")
	_expect(game.simulation.settlement.inventory["bandage"] == bandages_before - 1, "A shelf treatment must consume stock.")


func _check_linked_facilities(game) -> void:
	var hud = game.get_node("HUD")
	var initial_water: int = game.simulation.available_water()
	var process_water: int = game.simulation.industry.inventory["freshwater"]
	hud.warehouse.action_requested.emit("share_industrial_water")
	_expect(game.simulation.available_water() == initial_water + 5 and game.simulation.industry.inventory["freshwater"] == process_water - 1, "A workshop water transfer must debit processed water and credit the potable tank.")
	hud.warehouse.action_requested.emit("mount_facility:medical")
	_expect(game.simulation.floating_facilities.has("medical") and game._facility_moorings.has("medical"), "The medicine cabinet must mount to a constrained floating support.")
	_expect(game._save_game(TEST_SAVE) and game._load_game(TEST_SAVE) and game._facility_moorings.has("medical"), "Floating workstations must survive save and reload.")
	hud.warehouse.action_requested.emit("mount_facility:medical")
	_expect(not game.simulation.floating_facilities.has("medical") and not game._facility_moorings.has("medical"), "Returning the cabinet to the deck must release the floating berth.")
	var planks: int = game.simulation.wood
	var upgrade := Vector2i(2, -2)
	_expect(game.simulation.build(upgrade, "steel_deck"), "A wooden deck should accept reinforcement in place.")
	_expect(game.simulation.steel_decks.has(upgrade) and game.simulation.wood == planks - 1, "Reinforcement must reserve materials and increase deck capacity.")


func _check_pipe_ports(game) -> void:
	var ports := [
		[Vector2i(-1, 1), "RawOutlet", Vector2i(0, 1), "RawInlet"],
		[Vector2i(0, 1), "PressureOutlet", Vector2i(0, 0), "PressureInlet"],
		[Vector2i(0, 0), "FreshOutlet", Vector2i(1, 1), "FreshInlet"],
		[Vector2i(0, 0), "BrineOutlet", Vector2i(1, 0), "BrineInlet"],
	]
	for index in range(ports.size()):
		var pair: Array = ports[index]
		_check_route_ends(game._ship_lines[index], game._port(pair[0], pair[1]), game._port(pair[2], pair[3]))
	game._update_station()
	_check_route_ends(game._hose, game._transfer_port_point(), game._station.get_node("DeckConnection").global_position)
	_check_route_ends(game._transfer_main, game._transfer_port_point(), game._port(Vector2i(1, 1), "TransferInlet"))
	var hud = game.get_node("HUD")
	hud.show_equipment("source", game.simulation)
	hud._sea_intake_button.pressed.emit()
	_expect(game.simulation.sea_intake_installed and game._sea_intake != null, "Installing from the source inspection must create a physical sea intake.")
	_check_route_ends(game._sea_feed_line, game._sea_intake.get_node("DeckOutlet").global_position, game._port(Vector2i(-1, 1), "SeaFeed"))


func _check_route_ends(route: Node3D, from: Vector3, to: Vector3) -> void:
	var points: PackedVector3Array = route.get("_path")
	_expect(points.size() >= 2 and points[0].is_equal_approx(from) and points[-1].is_equal_approx(to), "Liquid routes must contact both machine sockets.")


func _wait_for_crew(game, arrival: int) -> void:
	for step in range(maxi(0, arrival - game.simulation.tick)):
		game._update_worker(0.1)
		game.simulation.step()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
