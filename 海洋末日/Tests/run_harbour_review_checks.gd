extends SceneTree

const GAME := preload("res://Scenes/Main/main.tscn")
const REVIVAL := preload("res://Simulation/Companions/revival_locker.gd")
const Catalog := preload("res://Data/Construction/equipment_catalog.gd")
const OUTPUT := "../审核渲染/入港与远征/"
var failures := 0
var graphical := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	graphical = DisplayServer.get_name() != "headless"
	root.size = Vector2i(840, 500) if "--touch-ui" in OS.get_cmdline_user_args() else Vector2i(1280, 800)
	var game = GAME.instantiate()
	game.simulation = game.Simulation.new(true)
	root.add_child(game)
	game._set_speed(0)
	await process_frame
	var hud = game._hud
	var harbour = game._harbour
	await _capture("60-bridge-navigation")
	var initial := Array()
	for child in hud._navigation.find_children("*", "Button", true, false):
		initial.append(child)
	initial = initial.filter(func(button: Button): return button.visible)
	_expect(initial.size() == 7, "The left navigation offers six controls and a single radio entry.")
	if initial.size() >= 7:
		_expect(initial[6].text == "船上电台", "The radio is labelled in the left navigation.")
		_tap(initial[6])
	_expect(harbour._radio.visible and harbour._radio._selector.item_count == 6, "The radio entry opens the panel with all six contacts.")
	harbour._radio._selector.select(5)
	harbour._radio._selector.item_selected.emit(5)
	_expect(harbour._radio._portrait.selected_id == "lin_che", "Selecting a station displays its contact.")
	await _capture("61-bridge-contact")
	harbour._radio.hide()
	_tap(initial[3])
	_expect(harbour._handbook.visible, "Task handbook is on the left.")
	harbour._handbook._select_quest("archives")
	_expect(harbour._handbook._selected == "archives", "The archive expedition task is present in the atlas.")
	harbour._handbook._select_quest("salvage")
	_expect(harbour._handbook._selected == "salvage", "The opening salvage task is reachable from another chapter.")
	await _capture("62-survival-handbook")
	hud.hide_dialogs()
	var origin := Vector2(499, 316) if "--touch-ui" in OS.get_cmdline_user_args() else Vector2(615, 512)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = origin
	root.push_input(press, true)
	var motion := InputEventMouseMotion.new()
	motion.position = origin + Vector2(9, 5)
	motion.relative = Vector2(9, 5)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	var last_drag_tick := Time.get_ticks_msec()
	press.position = motion.position
	press.pressed = false
	root.push_input(press, true)
	game._update_equipment_names()
	_expect(_has_tag(game, "仓储架"), "Actual drag shows the storage rack name.")
	_expect(game._names_until <= last_drag_tick + 300, "The real-time label deadline is within 300 ms of the drag.")
	while Time.get_ticks_msec() < last_drag_tick + 300:
		await process_frame
	game._update_equipment_names()
	_expect(not _has_tag(game, "仓储架") and game._name_tags.values().all(func(label: Label): return not label.visible), "All device names disappear within 300 ms.")
	_tap(initial[1])
	_expect(hud._voyage_log.visible and not hud._chart.visible, "Voyage log is a separate page.")
	await _capture("63-voyage-log")
	harbour.command("load_review")
	game._set_speed(0)
	await process_frame
	_expect(game._active_save_path == game.REVIEW_SAVE_PATH, "Review loads into its own save slot.")
	var world = game.simulation
	var readiness: Dictionary = game._harbour.expedition_readiness()
	_expect(world.construction.installations.size() == Catalog.equipment().size() and readiness["dock"] and readiness["upgraded_submarine"] and readiness["boat_quality"] == 2 and readiness["underwater_rig"], "The checkpoint contains every blueprint, including complete travel gear.")
	_expect(world.station.built and world.station.connected and world.construction.has_equipment("trade_port"), "Water and trade systems are immediately present.")
	await _check_equipment_review(game)
	var archives := {}
	for id: String in REVIVAL.SPECIES_ARCHIVES:
		archives[REVIVAL.archive_for(id)] = true
	_expect(archives.size() >= 6, "Review covers the six distributed specimen archives.")
	var site = world.expedition
	site.dispatch_travel_factor = 1.12
	_expect(site.launch("wreck", "sheltered", "salvage") and site.duration > 420, "Current modifies real travel duration.")
	var reloaded = site.get_script().new()
	_expect(reloaded.restore(JSON.parse_string(JSON.stringify(site.snapshot()))) and reloaded.duration == site.duration, "Adjusted ETA persists in a voyage in progress.")
	if "--live-model" in OS.get_cmdline_user_args():
		await _verify_model(game)
	game._load_review_game()
	game._set_speed(0)
	await _capture("64-review-platform")
	world = game.simulation
	harbour = game._harbour
	var device := 0
	for id: int in world.construction.installations:
		if world.construction.installations[id]["equipment"] == "crop_breeding_station":
			device = id
			break
	var old_cell: Vector2i = world.construction.installations[device]["cell"]
	var pointer: Vector2 = game._camera.unproject_position(harbour.models[device].global_position + Vector3.UP * 0.55)
	_expect(harbour.begin_move(pointer) and harbour.moving_installation == device, "A visible worktop can be picked up for relocation.")
	var remaining: Dictionary = world.construction.materials.duplicate()
	var destination := old_cell
	for cell: Vector2i in world.decks:
		if cell != old_cell and harbour.placement_fault(cell).is_empty():
			destination = cell
			break
	harbour.place(destination)
	_expect(destination != old_cell and world.construction.installations[device]["cell"] == destination and world.construction.materials == remaining, "Moving keeps the same ID and material stock.")
	var original_storage: Vector2i = world.starter_positions["storage"]
	var shelf: Node3D = game._facilities["storage"]
	_expect(game._begin_water_move(game._camera.unproject_position(shelf.global_position + Vector3.UP * 0.43)), "The starter storage fixture can be relocated.")
	for cell: Vector2i in world.decks:
		if cell != original_storage and world.starter_move_fault("storage", cell, harbour.deck_reservations()).is_empty():
			game._click_world(game._camera.unproject_position(Vector3(cell.x, game.DECK_Y, cell.y)))
			break
	_expect(world.starter_positions["storage"] != original_storage, "Relocation updates the starter equipment tile.")
	var restored_world = world.get_script().new()
	_expect(restored_world.restore(JSON.parse_string(JSON.stringify(world.snapshot()))) and restored_world.starter_positions["storage"] == world.starter_positions["storage"], "Starter equipment whereabouts survive save and load.")
	_check_perimeter(game)
	_check_floating_relocation(game)
	harbour.command("expedition")
	harbour.expedition_panel._chart.show_world()
	await _capture("68-renamed-world-chart")
	harbour.expedition_panel.trade_requested.emit("grit")
	_expect(harbour._trade_panel.visible and harbour._trade_panel._market == "grit", "Map trade opens the selected market.")
	await _capture("65-map-trade")
	harbour.command("canteen")
	await _capture("69-canteen-hot-counter")
	var stock: int = game.simulation.aquaculture.inventory["fish_soup"]
	_tap(harbour._canteen._meals["fish_soup"]["serve"])
	_expect(game.simulation.aquaculture.inventory["fish_soup"] == stock, "Examining a dish does not use a serving.")
	_tap(harbour._canteen._take)
	_expect(game.simulation.aquaculture.inventory["fish_soup"] == stock - 1, "Serving a meal withdraws one actual portion.")
	if failures == 0:
		print("Harbour review checks passed for interactions, label timeout, checkpoint, worktop movement and map links.")
	quit(failures)


func _has_tag(game, caption: String) -> bool:
	return game._name_tags.values().any(func(label: Label): return label.visible and label.text == caption)


func _check_equipment_review(game) -> void:
	var world = game.simulation
	var harbour = game._harbour
	var unique := {}
	for record: Dictionary in world.construction.installations.values():
		unique[record["equipment"]] = true
	_expect(unique.size() == Catalog.equipment().size() and harbour.models.size() == unique.size(), "Every catalogue ID is installed once and has its scene model.")
	_expect(game._hud._review_navigation.visible, "The loaded audit save adds a direct left-side equipment index.")
	_tap(game._hud._review_navigation)
	var review = harbour._review_equipment
	_expect(review.visible and review._zones.item_count == Catalog.GROUPS.size() + 1, "The equipment audit opens all nine district filters.")
	await _capture("71-equipment-review-index")
	review._zones.select(0)
	review._zones.item_selected.emit(0)
	review._search.text = "空气分离塔"
	review._search.text_changed.emit(review._search.text)
	_expect(review._list.item_count == 1, "Chinese search narrows down to the installed air separator.")
	var separator: int = review._selected()
	if separator > 0:
		review._locate.pressed.emit()
		_expect(game._camera_target.is_equal_approx(world.construction.world_position(separator)), "Locate moves the camera to the actual installation.")
		harbour.command("equipment_review")
		review._inspect.pressed.emit()
		_expect(harbour._operator.visible, "Opening the entry shows the actual chemical worktop.")
	review._search.clear()
	harbour.command("equipment_review")
	review._zones.select(0)
	review._zones.item_selected.emit(0)
	review._zone_focus.pressed.emit()
	await _capture("70-full-equipment-platform")
	for id: int in world.construction.installations:
		game._hud.hide_dialogs()
		harbour.open_installation(id)
		_expect(game._hud.harbour_panel.visible or game._hud.extra_dialogs.any(func(panel: Control): return panel.visible),
			"Installed equipment %s opens a worktop or inspection panel." % world.construction.installations[id]["equipment"])
	game._hud.hide_dialogs()


func _check_perimeter(game) -> void:
	game._load_review_game()
	game._set_speed(0)
	var world = game.simulation
	game._refresh_perimeter(true)
	var exposed_edges := 0
	for cell: Vector2i in world.decks:
		for side: Vector2i in world.CARDINAL_DIRECTIONS:
			exposed_edges += int(not world.decks.has(cell + side))
	var closed_sections: int = game._rail_nodes.values().filter(func(rail: Node3D): return not rail.get_meta("open")).size()
	var bollards: int = game._rail_nodes.size() - closed_sections
	_expect(closed_sections > 0 and closed_sections * 2 < exposed_edges and game._rail_nodes.size() * 4 < exposed_edges * 3,
		"Short guard sections and berth fixtures leave open stretches along the deck.")
	print("Deck perimeter: %d guard sections, %d open berth bollards, %d exposed edges." % [closed_sections, bollards, exposed_edges])
	for floating: Node3D in game._harbour.moorings.values():
		var edge: Vector4i = floating.get_meta("shore_edge")
		var marker: Node3D = game._rail_nodes.get(edge)
		_expect(marker != null and marker.get_meta("open"), "Each floating rig keeps a clear opening and bollard at its real anchor.")
	var station_deck: Vector2i = world.station.berth_deck(world.station.site, world.decks)
	var station_offset: Vector2i = world.station.site - station_deck
	for side: Vector2i in world.CARDINAL_DIRECTIONS:
		if Vector2(station_offset).dot(Vector2(side)) > 0.0 and not world.decks.has(station_deck + side):
			var berth := Vector4i(station_deck.x, station_deck.y, side.x, side.y)
			var mooring: Node3D = game._rail_nodes.get(berth)
			_expect(mooring != null and mooring.get_meta("open"), "The floating station gangway retains its open berth.")
	for edge: Vector4i in game._rail_nodes:
		var outward := Vector2i(edge.x + edge.z, edge.y + edge.w)
		if not world.can_build(outward, "steel_deck"):
			continue
		_expect(world.build(outward, "steel_deck"), "Deck can expand outward at the selected berth.")
		game._refresh_scene()
		var has_outer_section: bool = game._rail_nodes.keys().any(func(next: Vector4i): return Vector2i(next.x, next.y) == outward)
		_expect(not game._rail_nodes.has(edge) and has_outer_section, "Expansion removes the interior section and guards a new outside corner.")
		return
	_expect(false, "No outer edge allowed expansion.")


func _check_floating_relocation(game) -> void:
	var world = game.simulation
	var harbour = game._harbour
	var original_site: Vector2i = world.station.site
	var reservations: Dictionary = game._station_reservations()
	var moved := false
	for x in range(-10, 11):
		for y in range(-10, 11):
			var site := Vector2i(x, y)
			if site == original_site or not world.station.berth_fault(site, world.decks, reservations, world.steel_decks).is_empty():
				continue
			moved = world.station.move_berth(site, world.decks, reservations, world.steel_decks)
			if moved:
				break
		if moved:
			break
	_expect(moved and world.station.connected, "The built floating water station keeps fittings and service after relocation.")
	var prior: Vector2i = world.facility_water_cell("storage")
	var active := false
	for edge: Vector4i in game._rail_nodes:
		var berth := Vector2i(edge.x + edge.z, edge.y + edge.w)
		if berth == prior or not world.can_build(berth, "steel_deck"):
			continue
		world.floating_facilities["storage"] = true
		active = world.move_starter("storage", berth, harbour.deck_reservations())
		if active:
			break
	_expect(active and world.facility_water_cell("storage") != prior, "The floating storage can attach at a different deck edge.")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(game._game_snapshot()))
	_expect(game._restore_game(saved) and game.simulation.station.site == world.station.site and game.simulation.facility_water_cell("storage") == world.facility_water_cell("storage"), "Remoored floating fixtures survive a real save round trip.")


func _verify_model(game) -> void:
	var dispatch = game._harbour.dispatch
	var world = game.simulation
	dispatch.observe(world, game.weather)
	var deadline := Time.get_ticks_msec() + 8000
	while dispatch.last_model_choice.is_empty() and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	_expect(dispatch.WEATHER.has(dispatch.last_model_choice), "Installed local model selected an allowed live weather result.")
	world.expedition.advance_seconds(world.expedition.duration + 1.0, "calm")
	dispatch.last_model_choice = ""
	dispatch.observe(world, game.weather)
	deadline = Time.get_ticks_msec() + 8000
	while dispatch.last_model_choice.is_empty() and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	_expect(dispatch.EVENTS.has(dispatch.last_model_choice) and not dispatch.voyage_notice.is_empty(), "Installed local model produced a valid event at the site.")


func _tap(control: Control) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = control.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)


func _capture(name: String) -> void:
	for index in range(4):
		await process_frame
	if graphical:
		await RenderingServer.frame_post_draw
		var suffix := "-touch" if "--touch-ui" in OS.get_cmdline_user_args() else ""
		_expect(root.get_texture().get_image().save_png(OUTPUT + name + suffix + ".png") == OK, "Rendered " + name)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

