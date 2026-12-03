extends SceneTree

const World := preload("res://Simulation/prototype_simulation.gd")

const GAME := preload("res://Scenes/Main/main.tscn")
const EQUIPMENT := preload("res://Data/Construction/equipment_catalog.gd")
const AQUACULTURE := preload("res://Data/Aquaculture/aquaculture_catalog.gd")

var failures := 0
var completed_checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(840, 500)
	root.content_scale_size = root.size
	var game = GAME.instantiate()
	game.simulation = World.new(true)
	root.add_child(game)
	game._set_speed(0)
	game.weather.temperature_c = 18.0
	game.weather.surface_temperature_c = 17.0
	game.weather.condition = "clear"
	game.weather.snow_depth_cm = 0.0
	game.weather.frost_depth_mm = 0.0
	await _check_worktops(game)
	await _check_storage(game)
	await _check_canteen(game)
	_expect(completed_checks == 3, "All worktop, storage and canteen checks reached their final assertion.")
	if failures == 0:
		print("Worktop, medical cabinet, material ledger and canteen checks passed.")
	quit(failures)


func _check_worktops(game) -> void:
	var world = game.simulation
	var harbour = game._harbour
	var farm_seeds: int = world.settlement.inventory["seed_wheat"]
	harbour.command("farm")
	await _settle_layout()
	var bed = harbour._farm_top
	_expect(bed._sow.size.y >= 44, "The planting button has space for a touch target.")
	_tap(bed._sow)
	_expect(world.settlement.crop == "wheat" and world.settlement.inventory["seed_wheat"] == farm_seeds - 1,
		"Planting sowed wheat and consumed one seed.")
	_expect(bed._primary_action == "farm_water", "Planting exposes the irrigation step.")
	game._hud.hide_dialogs()

	var pen_id := _build(game, "fish_pen", Vector2i(-9, -10))
	if pen_id > 0:
		world.aquaculture.inventory["mackerel_juvenile"] = 1
		harbour.open_installation(pen_id)
		await _settle_layout()
		_tap(harbour._aquaculture_top._buttons["stock_mackerel"])
		_expect(world.aquaculture.pen_state("mackerel", pen_id)["count"] == 1
			and world.aquaculture.inventory["mackerel_juvenile"] == 0, "Stocking moves one juvenile to the selected pen.")

	var breeding_id := _build(game, "crop_breeding_station", Vector2i(-12, -10))
	if breeding_id > 0:
		world.settlement.inventory["greens"] = 2
		world.settlement.seed_candidates["greens"] = 1
		harbour.open_installation(breeding_id)
		await _settle_layout()
		var planters = harbour._planters
		_tap(planters._next_action)
		_expect(world.settlement.inventory["greens"] == 1 and planters._next_tool == "seed",
			"Loading the breeding sample consumes one plant and reveals the seeding step.")

	var revival_id := _build(game, "revival_chamber", Vector2i(-15, -10))
	if revival_id > 0:
		harbour.open_installation(revival_id)
		world.expedition.discoveries[harbour.revival.archive_for(harbour.revival.selected)] = 1
		await _settle_layout()
		_tap(harbour._revival_top._direct)
		_expect(harbour.revival.stage == "insulation", "Loading the matching revival archive exposes the insulation step.")
	completed_checks += 1


func _check_storage(game) -> void:
	game._hud.hide_dialogs()
	var world = game.simulation
	var warehouse = game._hud.warehouse
	world.settlement.inventory["bandage"] = 3
	warehouse.open_tab(1)
	warehouse.display(world)
	await _settle_layout()
	_expect(warehouse._stock_labels["bandage"].is_visible_in_tree() and warehouse._stock_buttons["bandage"].disabled,
		"The closed glass cabinet shows bandages and prevents taking them.")
	_tap(warehouse._glass_latch)
	_expect(warehouse._pharmacy_open and not warehouse._stock_buttons["bandage"].disabled,
		"Opening the glass cabinet makes stocked bandages available.")
	_tap(warehouse._glass_latch)
	_expect(not warehouse._pharmacy_open and warehouse._stock_buttons["bandage"].disabled,
		"Closing the glass cabinet prevents taking bandages again.")

	warehouse.open_tab(3)
	_expect(warehouse._stock_labels["seed_greens"].is_visible_in_tree()
		and not warehouse._stock_labels["greens"].is_visible_in_tree(), "The seed cupboard shows seed stock.")
	warehouse.open_tab(5)
	_expect(warehouse._stock_labels["greens"].is_visible_in_tree()
		and not warehouse._stock_labels["seed_greens"].is_visible_in_tree(), "The produce fridge shows food stock.")

	warehouse.open_tab(4)
	warehouse.display(world)
	await _settle_layout()
	var ledger = warehouse._material_ledger
	_expect(ledger._scroll.size.y > 90.0 and ledger._scroll.get_v_scroll_bar().visible,
		"The material ledger has a usable scroll area at the compact review resolution.")
	ledger._search.text = "船用钢板"
	ledger._search.text_changed.emit(ledger._search.text)
	_expect(ledger._rows["structure:steel_plate"]["node"].is_visible_in_tree()
		and not ledger._rows["structure:wood"]["node"].is_visible_in_tree(),
		"A Chinese name search shows steel plate and hides unrelated material rows.")
	completed_checks += 1


func _check_canteen(game) -> void:
	game._hud.hide_dialogs()
	var canteen_id := _build(game, "crew_canteen", Vector2i(-8, -7))
	if canteen_id <= 0:
		return
	var harbour = game._harbour
	var model: Node3D = harbour.models.get(canteen_id)
	_expect(model != null and model.find_child("ThreeModel", true, false) != null,
		"The constructed canteen displays its equipment mesh.")
	var world = game.simulation
	world.aquaculture.inventory["fish_soup"] = 1
	world.aquaculture.inventory["fish_plate"] = 1
	world.settlement.nutrition = 31.0
	harbour.open_installation(canteen_id)
	await _settle_layout()
	var canteen = harbour._canteen
	_tap(canteen._meals["fish_plate"]["serve"])
	_expect(canteen._selected == "fish_plate", "Selecting a stocked dish moves it to the serving tray.")
	_tap(canteen._meals["fish_soup"]["serve"])
	_expect(canteen._selected == "fish_soup" and world.aquaculture.inventory["fish_soup"] == 1
		and world.settlement.nutrition == 31.0, "Selecting soup leaves the portion and crew nutrition unchanged.")
	_tap(canteen._take)
	_expect(world.aquaculture.inventory["fish_soup"] == 0 and world.aquaculture.inventory["fish_plate"] == 1
		and world.settlement.nutrition == 31.0 + AQUACULTURE.RECIPES["fish_soup"]["nutrition"],
		"Taking the soup uses one correct portion and applies its nutrition.")
	_expect(not canteen._meals["fish_soup"]["serve"].visible and canteen._note.visible,
		"The food counter removes the sold-out dish and shows the meal receipt.")
	completed_checks += 1


func _build(game, id: String, cell: Vector2i) -> int:
	var world = game.simulation
	var footprint: Vector2i = EQUIPMENT.get_equipment(id)["footprint"]
	for x in range(footprint.x):
		for z in range(footprint.y):
			world.decks[cell + Vector2i(x, z)] = true
			world.steel_decks[cell + Vector2i(x, z)] = true
	for material: String in world.construction.total_cost(id, "deck"):
		world.construction.import_material(material, 20)
	var issue: String = world.construction.build(id, "deck", cell, world.decks, {}, world.steel_decks)
	if not issue.is_empty():
		_expect(false, "Construction failed for %s (%s)" % [id, issue])
		return 0
	game._refresh_scene()
	game._harbour.refresh_installations()
	return world.construction.latest_id


func _settle_layout() -> void:
	for frame in range(4):
		await process_frame


func _tap(button: Button) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = button.get_global_rect().get_center()
	_expect(button.is_visible_in_tree() and root.get_visible_rect().has_point(mouse.position),
		"The control for %s is available inside the review viewport." % button.text)
	mouse.pressed = true
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)


func _expect(condition: bool, reason: String) -> void:
	if not condition:
		failures += 1
		push_error(reason)
