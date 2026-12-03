extends SceneTree

const Population := preload("res://Simulation/Settlement/population_simulation.gd")
const World := preload("res://Simulation/prototype_simulation.gd")
const Trade := preload("res://Simulation/Trade/trade_simulation.gd")
const Radio := preload("res://Scenes/Residents/radio_contacts.gd")
const Game := preload("res://Scenes/Main/main.tscn")
const OUTPUT := "res://../审核渲染/开局与居民"

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_admission()
	var world := World.new()
	var population := Population.new()
	var trade := Trade.new()
	_check_contacts(world, population, trade)
	await _check_radio(world, population, trade)
	await _check_game_radio()
	print("Population checks finished with %d failures." % _failures)
	quit(_failures)


func _check_admission() -> void:
	var world := World.new()
	var population := Population.new()
	_expect(population.total() == 2 and population.capacity(world.construction) == 2, "Only two people are present at the start.")
	_install(world, 1, "weather_station")
	_expect(population.capacity(world.construction) == 4 and population.beds(world.construction) == 0, "A public facility raises capacity.")
	_expect(population.step(600, world.construction) == 0 and population.step(1200, world.construction) == 0, "A shelter is needed to welcome residents.")
	world.construction.installations.clear()
	_install(world, 2, "shelter_small")
	_expect(population.capacity(world.construction) == 4 and population.beds(world.construction) == 2, "The small shelter supplies two places.")
	_expect(population.step(1201, world.construction) == 0 and population.step(1800, world.construction) == 0, "Applicants arrive after a full hour.")
	var restored := Population.new()
	_expect(restored.restore(JSON.parse_string(JSON.stringify(population.snapshot()))), "An approaching applicant survives a save round-trip.")
	_expect(restored.step(1801, world.construction) == 1 and restored.total() == 3, "The pending applicant can join immediately when the saved wait expires.")
	_expect(restored.step(2401, world.construction) == 0 and restored.total() == 3, "One open place is kept for special contacts.")
	_install(world, 3, "observatory")
	_install(world, 4, "opera_house")
	_install(world, 5, "shelter_medium")
	_install(world, 6, "shelter_large")
	_expect(restored.capacity(world.construction) == 30 and restored.beds(world.construction) == 20, "The capacities of all installed facilities compose.")
	_expect(restored.step(2402, world.construction) == 0 and restored.step(3002, world.construction) == 1, "New facilities reopen admissions toward the raised limit.")
	world.construction.installations.clear()
	_expect(restored.step(3602, world.construction) == 0 and restored.total() == 4, "Losing space stops intake without removing existing residents.")


func _check_contacts(world, population, trade) -> void:
	_install(world, 1, "shelter_large")
	for id: String in Population.CONTACT_IDS:
		_expect(population.contact_status(id, world, trade)["state"] == "locked" and not population.recruit(id, world, trade), "The default radio keeps %s gated." % id)
	_install(world, 2, "trade_port")
	_expect(population.contact_status("xia_he", world, trade)["state"] == "locked", "A port alone does not meet Xia He's delivery requirement.")
	trade.reputation = 1
	world.expedition.survey_log["ridge"] = 1
	_install(world, 3, "hand_dynamo")
	world.industry.energy["electric"] = 0
	_expect(population.contact_status("yan_tao", world, trade)["state"] == "locked", "An untested dynamo leaves Yan Tao locked.")
	world.industry.electric_delivered = 4
	_install(world, 4, "first_aid_post")
	world.freshwater_total = 5
	_install(world, 5, "fish_pen")
	world.aquaculture.set_pen_installations({5: "mackerel"})
	world.aquaculture.pen_state("mackerel", 5)["count"] = 1
	world.expedition.discoveries["city_record"] = 1
	for id: String in Population.CONTACT_IDS:
		_expect(population.contact_status(id, world, trade)["state"] == "ready", "%s becomes available after the gameplay conditions are met." % id)
		if id == "lin_che":
			continue
		_expect(population.recruit(id, world, trade) and not population.recruit(id, world, trade), "An invitation adds %s only once." % id)
	_expect(population.total() == 7 and population.recruited_count() == 5, "Joined contacts count toward total population.")
	var restored := Population.new()
	_expect(restored.restore(JSON.parse_string(JSON.stringify(population.snapshot()))), "The population snapshot restores from JSON.")
	_expect(restored.total() == 7 and restored.contact_status("xia_he", world, trade)["state"] == "joined", "Recruitment persists on reload.")
	_expect(not restored.restore({"recruited": ["xia_he", "xia_he"]}) and restored.total() == 7, "A corrupt save cannot duplicate a contact or mutate the prior data.")
	_expect(Population.new().restore({}), "Old saves may omit population data.")
	world.construction.installations.erase(1)
	_expect(population.contact_status("lin_che", world, trade)["state"] == "locked" and not population.recruit("lin_che", world, trade), "Housing is rechecked when executing the invitation.")
	_install(world, 1, "shelter_large")


func _check_radio(world, population, trade) -> void:
	var radio := Radio.new()
	root.add_child(radio)
	await process_frame
	world.expedition.discoveries.erase("city_record")
	radio.open(func(): return "盐埠浮台。", "lin_che", population.contact_status.bind(world, trade), population.recruit.bind(world, trade))
	_expect(radio._recruit_title.text == "入伙条件" and not radio._recruit_button.visible and radio._recruit_requirements.get_child_count() == 2, "The radio shows the locked state and both conditions.")
	world.expedition.discoveries["city_record"] = 1
	radio.refresh_recruitment()
	_expect(radio._recruit_button.visible and radio._recruit_button.icon != null, "The radio offers an icon-labelled invitation once the conditions are met.")
	radio._recruit_button.pressed.emit()
	_expect(radio._recruit_title.text == "已加入居民名册" and not radio._recruit_button.visible and population.total() == 8, "The radio records the successful invitation and removes the repeat action.")
	radio.queue_free()


func _check_game_radio() -> void:
	var touch := "--touch-ui" in OS.get_cmdline_user_args()
	var render := DisplayServer.get_name() != "headless" and "--render" in OS.get_cmdline_user_args()
	if render:
		root.size = Vector2i(840, 500) if touch else Vector2i(1280, 800)
	var game = Game.instantiate()
	game.arrival_enabled = false
	root.add_child(game)
	game._set_speed(0)
	await process_frame
	game._harbour.command("residents:qin_yan")
	var radio: Control = game._harbour._radio
	_expect(radio.visible and radio._recruit_title.text == "入伙条件", "Opening the game radio connects the locked recruitment state.")
	if render:
		await _capture("电台-秦雁-待解锁", touch)
	game._load_review_game()
	_expect(game._active_save_path == game.REVIEW_SAVE_PATH, "Review archive loads from the ordinary game.")
	game._harbour.command("residents:lin_che")
	_expect(radio._recruit_button.visible, "Review offers an available contact through the game radio.")
	if render:
		await _capture("电台-林澈-待招募", touch)
	await process_frame
	var position: Vector2 = radio._recruit_button.get_global_rect().get_center()
	if touch:
		var press := InputEventScreenTouch.new()
		press.position = position
		press.pressed = true
		root.push_input(press, true)
		press.pressed = false
		root.push_input(press, true)
	else:
		var press := InputEventMouseButton.new()
		press.position = position
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		root.push_input(press, true)
		press.pressed = false
		root.push_input(press, true)
	await process_frame
	_expect(game.simulation.population.total() == 9 and radio._recruit_title.text == "已加入居民名册", "Inviting the available contact updates the game population.")
	_expect(game._hud._population_reading.text == "9", "The HUD shows the new population while the voyage clock is paused.")
	if render:
		await _capture("电台-林澈-已登船", touch)
	var residence_ids := []
	for instance_id: int in game.simulation.construction.installations:
		var installation: Dictionary = game.simulation.construction.installations[instance_id]
		var blueprint := Population.Equipment.get_equipment(installation["equipment"])
		if blueprint.has("population_capacity"):
			residence_ids.append(instance_id)
			if blueprint.get("population_housing", false):
				_expect(installation["mode"] == "floating", "Review housing uses the floating installation.")
	_expect(residence_ids.size() == 6, "The review archive contains the full resident district.")
	if render and not touch:
		game._focus_review_equipment(residence_ids)
		game._hud._notification_box.hide()
		await _capture("验收档-居民码头", touch)
	game.queue_free()


func _capture(name: String, touch: bool) -> void:
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	for frame in 3:
		await RenderingServer.frame_post_draw
	var path := output.path_join(name + ("-触屏" if touch else "-桌面") + ".png")
	_expect(root.get_texture().get_image().save_png(path) == OK, "Rendered " + path)


func _install(world, id: int, equipment: String) -> void:
	world.construction.installations[id] = {"equipment": equipment, "mode": "floating"}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
