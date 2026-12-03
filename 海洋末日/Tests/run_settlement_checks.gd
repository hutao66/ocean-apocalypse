extends SceneTree

const Settlement = preload("res://Simulation/Settlement/settlement_simulation.gd")
const Weather = preload("res://Simulation/Weather/weather_simulation.gd")
const Industry = preload("res://Simulation/Industry/industry_simulation.gd")
const Fields = preload("res://Simulation/Settlement/field_collection.gd")
const Equipment = preload("res://Data/Construction/equipment_catalog.gd")
const World = preload("res://Simulation/prototype_simulation.gd")

var _failed := 0


func _initialize() -> void:
	_check_medical_shift()
	_check_medical_resupply()
	_check_the_three_crops()
	_check_compost_and_save()
	_check_soil_and_extraction()
	_check_natural_seed_selection()
	_check_physical_breeding_steps()
	_check_installed_planters()
	_check_rice_irrigation()
	_check_special_cultivation()
	if _failed == 0:
		print("Settlement health, crops, rice irrigation, fungi, timber, compost, soil and seed selection checks passed.")
	quit(_failed)


func _check_rice_irrigation() -> void:
	var world := World.new(true)
	var forecast := Weather.new()
	forecast.temperature_c = 23.0
	forecast.hour = 12
	forecast.condition = "clear"
	var field := Vector2i(3, 0)
	for cell: Vector2i in [field, field + Vector2i.RIGHT, field + Vector2i.DOWN, field + Vector2i.ONE]:
		_check(world.build(cell, "deck"), "Rice plot has a contiguous deck to the ship")
	for _manifest in range(3):
		world.construction.recover_manifest()
	_check(not world.construction.placement_reason(Fields.RICE_PADDY, "floating", Vector2i(3, -2), world.decks).is_empty(), "The paddy blueprint can only be built on deck")
	var fault := world.construction.build(Fields.RICE_PADDY, "deck", field, world.decks, world.buildings, world.steel_decks)
	_check(fault.is_empty(), "Starter supplies and recovered fittings allow the rice blueprint: " + fault)
	if not fault.is_empty():
		return
	var field_id := world.construction.latest_id
	world.fields.sync(world.construction.installations, 0)
	var seeds: int = world.settlement.inventory["seed_rice"]
	_check(not world.settlement.action("farm_rice", forecast), "The starter soil bed rejects flooded crops")
	_check(not world.fields.action(field_id, "farm_rice", world.settlement, forecast), "Rice needs a feeder pipe before seeding")
	var fittings: int = world.construction.materials["coupler"]
	var intake_fittings: int = world.construction.materials["copper_pipe"]
	var disconnected := world.decks.duplicate()
	for z in range(-2, 3):
		world.decks.erase(Vector2i(2, z))
	_check(not world.fields.connect_irrigation(field_id, world) and world.construction.materials["coupler"] == fittings and world.construction.materials["copper_pipe"] == intake_fittings, "A detached deck cannot draw from the freshwater tank")
	world.decks = disconnected
	_check(world.fields.connect_irrigation(field_id, world) and world.construction.materials["coupler"] == fittings - 1, "Connecting a freshwater pipe charges a coupling once")
	var route := world.fields.irrigation_path(field_id)
	_check(route.front() == world.TANK_CELL and route.back() in world.construction.cells_for(Fields.RICE_PADDY, field), "The saved pipe is attached to the actual freshwater tank and works on the paddy footprint")
	_check(not world.fields.connect_irrigation(field_id, world) and world.construction.materials["coupler"] == fittings - 1, "Repeated pipe command leaves stocks unchanged")
	_check(world.fields.action(field_id, "farm_rice", world.settlement, forecast) and world.settlement.inventory["seed_rice"] == seeds - 1, "The paddy consumes a rice seed once")
	_check(world.fields.action(field_id, "farm_water", world.settlement, forecast), "The connected paddy valve opens")
	for _liter in range(22):
		world._step_water()
	world.fields.step(Settlement.TICKS_PER_HOUR, forecast, world.industry, world)
	_check(world.tank_water == 18 and world.fields.plots[field_id]["standing_water"] == 4, "The first hour transfers four real liters from the tank into the field")
	var resuming := World.new()
	_check(resuming.restore(JSON.parse_string(JSON.stringify(world.snapshot()))) and resuming.fields.irrigation_path(field_id) == route, "A planted rice crop, valve and freshwater path survive a world save")
	if not resuming.fields.plots.has(field_id):
		return
	var bad_route: Dictionary = world.snapshot()
	bad_route["fields"][str(field_id)]["irrigation_path"] = [[1, 2], [2, 2], [3, 2], [3, 1]]
	_check(not World.new().restore(bad_route), "An irrigation save with a false water source is rejected")
	var previous_water: int = resuming.tank_water
	resuming.fields.step(2 * Settlement.TICKS_PER_HOUR, forecast, resuming.industry, resuming)
	_check(resuming.tank_water == previous_water - 4 and resuming.fields.plots[field_id]["standing_water"] == 8, "Water continues along the restored path")
	for hour in range(3, 52):
		if resuming.tank_water < 13 and resuming.source_water >= 2:
			resuming._step_water()
		resuming.fields.step(hour * Settlement.TICKS_PER_HOUR, forecast, resuming.industry, resuming)
	_check(resuming.tank_water >= Fields.TANK_RESERVE_LITERS, "Crop demand honors the ship tank's drinking reserve")
	_check(resuming.fields.action(field_id, "farm_harvest", resuming.settlement, forecast) and resuming.settlement.inventory["rice"] > 0, "Irrigated rice matures into a food inventory")
	_check(not resuming.fields.action(field_id, "farm_harvest", resuming.settlement, forecast), "Harvest clears the plot and cannot be duplicated")


func _check_special_cultivation() -> void:
	var world := World.new()
	var forecast := Weather.new()
	forecast.temperature_c = 15.0
	forecast.hour = 23
	var field := world.fields
	field.sync({1: {"equipment": Fields.MUSHROOM_CELLAR}, 2: {"equipment": Fields.TREE_PLANTER}, 3: {"equipment": "topsoil_bed"}}, 0)
	var stock := world.settlement.inventory
	stock["mushroom_spawn"] = 1
	stock["tree_seed"] = 1
	world.construction.materials["wood_chip"] = 0
	_check(not field.action(3, "farm_mushroom", world.settlement, forecast, 0, null, world), "Standard beds reject fungal spawn.")
	_check(not field.action(1, "farm_mushroom", world.settlement, forecast, 0, null, world) and stock["mushroom_spawn"] == 1, "Failed inoculation preserves the spawn.")
	world.construction.import_material("wood_chip", 1)
	_check(field.action(1, "farm_mushroom", world.settlement, forecast, 0, null, world) and world.construction.materials["wood_chip"] == 0, "Inoculation uses an actual wood-chip substrate.")
	_check(field.action(2, "farm_tree", world.settlement, forecast, 0, null, world), "Tree seedlings are planted at the tree nursery.")
	field.step(Settlement.TICKS_PER_HOUR, forecast)
	_check(field.plots[1]["growth"] > 0.0 and field.plots[2]["growth"] == 0.0, "Dark-grown oyster mushrooms grow at night while trees wait for light.")
	_check(Fields.new().restore(JSON.parse_string(JSON.stringify(field.snapshot()))), "Fungal and nursery plots round-trip through JSON.")
	forecast.hour = 12
	forecast.temperature_c = 19.0
	for hour in range(2, 220):
		for id: int in [1, 2]:
			if float(field.plots[id]["moisture"]) < 61.0:
				field.action(id, "farm_water", world.settlement, forecast, 5, null, world)
		field.step(hour * Settlement.TICKS_PER_HOUR, forecast)
	_check(field.action(1, "farm_harvest", world.settlement, forecast, 0, null, world) and stock["mushroom"] >= 2 and stock["mushroom_spawn"] == 1, "Mature mushrooms reach the refrigerated harvest inventory and recover spawn.")
	var old_planks: int = world.wood
	var old_wood := int(world.construction.materials.get("wood", 0))
	_check(field.action(2, "farm_harvest", world.settlement, forecast, 0, null, world) and world.wood > old_planks and int(world.construction.materials["wood"]) > old_wood and stock["tree_seed"] == 1, "Mature trees produce construction lumber, deck planks and replanting stock.")
	world.aquaculture.set_facilities({"galley": 1})
	world.aquaculture.inventory["seaweed"] = 1
	world.industry.energy["heat"] = 3
	var fungi: int = stock["mushroom"]
	_check(world.aquaculture.action("cook_mushroom_kelp_soup", 0, 18.0, world.industry, world.settlement) and stock["mushroom"] == fungi - 2, "The galley cooks the mushroom harvest with seaweed.")


func _check_installed_planters() -> void:
	var fields := Fields.new()
	var settlement := Settlement.new()
	var forecast := Weather.new()
	forecast.temperature_c = 20.0
	forecast.hour = 12
	forecast.condition = "clear"
	var equipment_ids := [
		"seed_rack_wheat", "seed_rack_potato", "seed_rack_greens",
		"wheat_line_sower", "selected_potato_planter", "selected_greens_planter",
	]
	var installations := {1: {"equipment": "topsoil_bed"}, 2: {"equipment": "crop_breeding_station"}}
	fields.sync(installations, 0)
	var legacy := fields.snapshot()
	legacy["1"].erase("equipment")
	_check(fields.restore(legacy), "Existing beds can load from before equipment was saved")
	for index in range(equipment_ids.size()):
		installations[index + 3] = {"equipment": equipment_ids[index]}
	fields.sync(installations, 0)
	_check(fields.plots.size() == 7 and not fields.plots.has(2), "Six rack fields are installed separately and the breeding bench remains separate")
	settlement.selected_seeds = {"wheat": [1, 2], "potato": [1, 2], "greens": [1, 2]}
	for index in range(equipment_ids.size()):
		var equipment: String = equipment_ids[index]
		var allowed: String = Equipment.get_equipment(equipment)["operation"]["action"]
		var selected := allowed.begins_with("farm_selected_")
		var crop := allowed.trim_prefix("farm_selected_" if selected else "farm_")
		var opposite_grade := ("farm_" if selected else "farm_selected_") + crop
		var field_id := index + 3
		var seed_key: String = Settlement.CROPS[crop]["seed"]
		settlement.inventory[seed_key] = 2
		var ordinary_before: int = settlement.inventory[seed_key]
		var selected_before := settlement.selected_seed_stock(crop)
		_check(Fields.seed_action_for(equipment) == allowed, "Planter restrictions match the construction catalogue")
		_check(not fields.action(field_id, opposite_grade, settlement, forecast), "A dedicated planter rejects the opposite seed grade")
		var wrong_crop := "potato" if crop == "wheat" else "wheat"
		_check(not fields.action(field_id, ("farm_selected_" if selected else "farm_") + wrong_crop, settlement, forecast), "A dedicated planter rejects the wrong crop")
		_check(settlement.inventory[seed_key] == ordinary_before and settlement.selected_seed_stock(crop) == selected_before, "Rejected seed changes neither inventory")
		_check(fields.action(field_id, allowed, settlement, forecast) and fields.plots[field_id]["crop"] == crop, "The designated seed starts a crop in its own rack")
		_check(fields.plots[field_id]["planted_tier"] == (2 if selected else 0), "Selected seed preserves the planted tier")
		_check(settlement.inventory[seed_key] == ordinary_before - (0 if selected else 1) and settlement.selected_seed_stock(crop) == selected_before - (1 if selected else 0), "Successful sowing charges exactly one seed of its own grade")
	_check(fields.plots[1]["crop"].is_empty() and settlement.crop.is_empty(), "Sowing a dedicated rack leaves the open beds and starter plot available")
	fields.step(Settlement.TICKS_PER_HOUR, forecast)
	_check(fields.plots[3]["growth"] > 0.0 and fields.plots[8]["growth"] > 0.0, "Ordinary and selected rack crops grow through the settlement clock")
	var saved: Variant = JSON.parse_string(JSON.stringify(fields.snapshot(), "", false, true))
	var restored := Fields.new()
	_check(restored.restore(saved) and restored.snapshot() == fields.snapshot(), "All dedicated fields and selected seed tiers survive JSON round-trip")
	saved["3"]["equipment"] = "wheat_line_sower"
	_check(not restored.restore(saved), "A restricted planter cannot load a crop with an incompatible seed grade")
	installations.erase(3)
	restored.sync(installations, Settlement.TICKS_PER_HOUR)
	_check(not restored.plots.has(3) and restored.plots[4]["crop"] == "potato", "Removing one rack removes only its own field")


func _check_medical_shift() -> void:
	var state := Settlement.new()
	var forecast := Weather.new()
	forecast.temperature_c = 22.0
	var initial_efficiency := state.work_efficiency()
	for hour in range(1, 9):
		state.step(hour * Settlement.TICKS_PER_HOUR, forecast, true)
	_check(state.work_efficiency() < initial_efficiency and state.health["thirst"] > 0, "Work and dehydration lower available capacity")
	var worked_fatigue := state.fatigue
	var thirst := float(state.health["thirst"])
	_check(not state.action("medical_drink", forecast, 1), "Insufficient clean water cannot trigger treatment")
	_check(state.action("medical_drink", forecast, 2) and state.health["thirst"] < thirst, "Clean water improves hydration")
	_check(state.action("medical_rest", forecast) and state.work_efficiency() == 0.0, "A rest shift removes human-powered output")
	for hour in range(9, 12):
		state.step(hour * Settlement.TICKS_PER_HOUR, forecast, true)
	_check(state.rest_hours == 0 and state.fatigue < worked_fatigue, "Rest elapsed for three hours even while a machine remained assigned")
	state.inventory["potato"] = 1
	state.health["thirst"] = 32.0
	var sore_capacity := state.work_efficiency()
	_check(state.action("farm_eat_potato", forecast) and state.inventory["potato"] == 0, "One meal consumes its actual crop")
	_check(state.work_efficiency() > sore_capacity and state.inventory["plant_scraps"] == 1, "Nutrition improves work and generates a compostable leftover")
	forecast.condition = "rain"
	state.fatigue = 86.0
	var wound := float(state.health["wound"])
	state.step(12 * Settlement.TICKS_PER_HOUR, forecast, true)
	_check(state.health["wound"] > wound, "Exhausted workers exposed to heavy weather accumulate injury")


func _check_the_three_crops() -> void:
	var forecaster := Weather.new()
	forecaster.temperature_c = 19.0
	forecaster.condition = "clear"
	forecaster.hour = 12
	var wheat := Settlement.new()
	var greens := Settlement.new()
	var potato := Settlement.new()
	for state in [wheat, greens, potato]:
		state.salts = 34.0
	_check(wheat.action("farm_wheat", forecaster) and greens.action("farm_greens", forecaster) and potato.action("farm_potato", forecaster), "All three crops germinate in suitable weather")
	for state in [wheat, greens, potato]:
		state.step(Settlement.TICKS_PER_HOUR, forecaster, false)
	_check(wheat.growth > potato.growth and potato.growth > greens.growth, "Crops retain distinct tolerance to the same salty soil")
	_check(greens.crop_status(forecaster).contains("盐分"), "The growth panel identifies salinity as the limitation")
	greens.moisture = 96.0
	_check(greens.action("farm_drain", forecaster) and greens.moisture < 80.0, "Waterlogged soil can be drained")
	forecaster.condition = "snow"
	var grown := wheat.growth
	wheat.step(Settlement.TICKS_PER_HOUR * 2, forecaster, false)
	_check(wheat.growth == grown and not wheat.action("farm_drain", forecaster), "Frozen plots pause growing and working")


func _check_medical_resupply() -> void:
	var state := Settlement.new()
	var weather := Weather.new()
	state.inventory["plant_scraps"] = 2
	var original_cloth := int(state.inventory["cloth"])
	_check(state.action("medical_reclaim_cloth", weather), "The care bench can reuse plant offcuts")
	_check(state.inventory["plant_scraps"] == 0 and state.inventory["cloth"] == original_cloth, "Starting a job pays its materials and defers output")
	state.health["strain"] = 33.0
	_check(state.action("medical_splint", weather) and state.inventory["worn_splint"] == 1, "Treatment returns a reusable used splint")
	_check(not state.action("medical_repair_splint", weather) and state.inventory["worn_splint"] == 1, "A busy care bench rejects a second job without charge")
	for hour in range(1, 4):
		state.step(hour * Settlement.TICKS_PER_HOUR, weather, false)
	var resumed := Settlement.new()
	_check(resumed.restore(state.snapshot()) and resumed.care_hours == 3, "Save preserves a paid job and its remaining hours")
	for hour in range(4, 7):
		resumed.step(hour * Settlement.TICKS_PER_HOUR, weather, false)
	_check(resumed.inventory["cloth"] == original_cloth + 1, "Processed cloth arrives once when its order completes")
	_check(resumed.action("medical_pack", weather) and resumed.inventory["bandage"] == 4, "Processed cloth feeds the existing bandage loop")
	_check(resumed.action("medical_repair_splint", weather), "Workshop can rebuild a used support")
	for hour in range(7, 9):
		resumed.step(hour * Settlement.TICKS_PER_HOUR, weather, false)
	_check(resumed.inventory["splint"] == 1 and resumed.inventory["worn_splint"] == 0, "Rebuilding a support consumes the used item and returns it to stock")
	resumed.health["cold"] = 39.0
	_check(resumed.action("medical_blanket", weather) and resumed.action("medical_prepare_wrap", weather), "A used blanket can be readied for another shift")
	for hour in range(9, 12):
		resumed.step(hour * Settlement.TICKS_PER_HOUR, weather, false)
	_check(resumed.inventory["blanket"] == 1 and resumed.care_job.is_empty(), "A readied blanket returns at the end of its work order")
	var old_save := resumed.snapshot()
	old_save.erase("care_job")
	old_save.erase("care_hours")
	old_save["inventory"].erase("worn_splint")
	old_save["inventory"].erase("used_blanket")
	_check(Settlement.new().restore(old_save), "Saves from before reusable medical items remain readable")


func _check_compost_and_save() -> void:
	var state := Settlement.new()
	var forecast := Weather.new()
	forecast.temperature_c = 21.0
	forecast.condition = "clear"
	_check(state.action("farm_greens", forecast), "Can sow a clean-weather batch")
	state.growth = 1.0
	state.crop_stress = 1.0
	_check(state.action("farm_harvest", forecast) and state.inventory["greens"] == 2, "Strong nutrient and moisture stress affects final crop yield")
	_check(state.inventory["plant_scraps"] == 2 and state.inventory["seed_greens"] == Settlement.STOCK["seed_greens"], "Harvest salvages seed stock and usable plant matter")
	var original := int(state.inventory["compost"])
	_check(state.action("farm_start_compost", forecast) and state.inventory["plant_scraps"] == 0, "Composting spends leftovers when a batch begins")
	_check(state.action("medical_rest", forecast), "Rest can be saved while in progress")
	var resumed := Settlement.new()
	var payload: Variant = JSON.parse_string(JSON.stringify(state.snapshot(), "", false, true))
	_check(resumed.restore(payload) and resumed.rest_hours == 3 and resumed.compost_hours == 12, "Save restores rest and compost countdowns")
	for hour in range(1, 13):
		resumed.step(hour * Settlement.TICKS_PER_HOUR, forecast, false)
	_check(resumed.inventory["compost"] == original + 1 and resumed.compost_hours == 0, "Completed compost batch produces one bag")
	var old_save := state.snapshot()
	for field_name in ["nutrition", "crop_stress", "rest_hours", "compost_hours"]:
		old_save.erase(field_name)
	old_save["inventory"].erase("plant_scraps")
	var legacy := Settlement.new()
	_check(legacy.restore(old_save) and legacy.inventory["plant_scraps"] == 0 and legacy.work_efficiency() > 0.0, "Existing settlement saves upgrade without new fields")


func _check_soil_and_extraction() -> void:
	var state := Settlement.new()
	var industry := Industry.new()
	var forecast := Weather.new()
	forecast.temperature_c = 18.0
	forecast.condition = "clear"
	forecast.hour = 12
	_check(industry.execute("hand_crank") and industry.execute("collect_nutrient_silt"), "Filter basket collection books a scarce nutrient feed")
	_check(not industry.execute_extractor("hand_generator"), "The chemical extractor exposes only its own processes")
	_check(industry.withdraw("freshwater", 1) and industry.deposit("brine", 1), "A connected tank can supply the extractor process")
	_check(industry.execute("heating") and industry.execute_extractor("concentrate_brine"), "The extraction route can obtain reusable solvent on board")
	_check(industry.execute("heating") and industry.execute_extractor("extract_nutrients"), "The extraction route creates nutrient stock")
	_check(industry.inventory["service_water"] == 1 and industry.inventory["mineral_fertilizer"] == 1 and industry.inventory["spent_mineral"] == 1, "The same solvent returns and both separated outputs enter the warehouse")
	_check(industry.execute("prepare_topsoil") and industry.execute("blend_fertile_soil"), "Residual mineral can be combined with recovered fertilizer to form a distinct soil")
	_check(state.action("farm_soil_fertile", forecast, 0, industry) and state.soil_kind == "fertile" and industry.inventory["fertile_soil_mix"] == 0, "Installing fertile soil transfers one actual input from the industry warehouse")
	var normal := Settlement.new()
	_check(state.nutrients > normal.nutrients and state.moisture > normal.moisture, "The new grade has greater initial moisture and fertilizer capacity")
	state.moisture = 80.0
	normal.moisture = 80.0
	state.action("farm_drain", forecast)
	normal.action("farm_drain", forecast)
	_check(state.moisture > normal.moisture, "Fertile soil retains more water during drainage")
	_check(state.action("farm_greens", forecast) and not state.action("farm_soil_normal", forecast, 0, industry), "An occupied bed rejects a soil change")
	_check(industry.deposit("mineral_fertilizer", 1) and industry.inventory["mineral_fertilizer"] == 1, "The next fertilizer lot is available")
	_check(not state.action("farm_fertilize", forecast, 0, industry) and industry.inventory["mineral_fertilizer"] == 1, "An adequately fed plot refuses fertilizer without charging it")
	state.nutrients = 55.0
	state.salts = 5.0
	_check(state.action("farm_fertilize", forecast, 0, industry) and state.nutrients == 86.0 and state.salts == 9.0 and industry.inventory["mineral_fertilizer"] == 0, "Mineral feeding increases both nutrients and soluble salts")
	_check(industry.mass_balance_closed() and industry.energy_balance_closed(), "Transfers and extraction preserve the industrial ledgers")
	var restored := Settlement.new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(state.snapshot()))) and restored.soil_kind == "fertile" and restored.moisture == state.moisture, "A planted fertile plot and its measured state survive a JSON save")


func _check_natural_seed_selection() -> void:
	var state := Settlement.new()
	var forecast := Weather.new()
	forecast.temperature_c = 19.0
	forecast.hour = 11
	forecast.condition = "clear"
	_check(state.action("farm_greens", forecast) and not state.action("farm_select_greens", forecast), "A grading order needs a viable harvested lot")
	state.salts = 13.0
	for hour in range(1, 210):
		state.moisture = 66.0
		state.step(hour * Settlement.TICKS_PER_HOUR, forecast, false)
		if state.growth >= 1.0:
			break
	_check(state.growth >= 1.0 and state.salt_exposure >= Settlement.SELECTION_SALT_EXPOSURE, "The actual crop simulation accumulates a meaningful salt exposure")
	_check(state.action("farm_harvest", forecast) and state.seed_candidates.get("greens", 0) == 1, "A healthy mature crop produces a first-grade natural breeding candidate")
	var seeds_before := int(state.inventory["seed_greens"])
	var food_before := int(state.inventory["greens"])
	_check(state.action("farm_select_greens", forecast) and state.selection_hours == Settlement.SELECTION_HOURS, "Seed grading schedules a four-hour order")
	_check(state.inventory["seed_greens"] == seeds_before - 1 and state.inventory["greens"] == food_before - 1, "Grading reserves one seed and one harvest sample")
	_check(not state.action("farm_selected_greens", forecast), "Graded seed cannot be sown before the order completes")
	var resumed := Settlement.new()
	_check(resumed.restore(JSON.parse_string(JSON.stringify(state.snapshot()))) and resumed.selection_hours == Settlement.SELECTION_HOURS, "Save preserves the paid selection job")
	for hour in range(resumed.last_hour + 1, resumed.last_hour + 1 + Settlement.SELECTION_HOURS):
		resumed.step(hour * Settlement.TICKS_PER_HOUR, forecast, false)
	_check(resumed.selected_seed_stock("greens") == 1 and resumed.action("farm_selected_greens", forecast) and resumed.planted_tier == 1, "Completed selection yields one plantable seed carrying the naturally selected grade")
	var standard := Settlement.new()
	for plot in [standard, resumed]:
		plot.salts = 18.0
		plot.nutrients = 66.0
		plot.moisture = 65.0
	_check(resumed._crop_factors(Settlement.CROPS["greens"], forecast)[3] > standard._crop_factors(Settlement.CROPS["greens"], forecast)[3], "Selected crops tolerate greater salinity")
	for plot in [standard, resumed]:
		plot.nutrients = 38.0
	_check(resumed._crop_factors(Settlement.CROPS["greens"], forecast)[2] < standard._crop_factors(Settlement.CROPS["greens"], forecast)[2], "Salt tolerance increases nutrient demand")
	var malformed := resumed.snapshot()
	malformed["planted_tier"] = Settlement.MAX_SEED_TIER + 1
	_check(not resumed.restore(malformed) and resumed.planted_tier == 1, "Invalid seed tiers cannot corrupt an active plot")


func _check_physical_breeding_steps() -> void:
	var state := Settlement.new()
	var weather := Weather.new()
	var water := {"liters": 1, "attempts": 0}
	var draw_water := func(amount: int) -> int:
		water["attempts"] += 1
		if int(water["liters"]) < amount:
			return 0
		water["liters"] -= amount
		return amount
	state.inventory["greens"] = 2
	state.seed_candidates["greens"] = 1
	var starter_seeds := int(state.inventory["seed_greens"])
	_check(not state.prepare_seed_selection(41, "greens", "seed", draw_water), "Seed placed without a sample is rejected")
	_check(not state.prepare_seed_selection(41, "greens", "water", draw_water) and water["attempts"] == 0, "Water is untouched before the sample and seed are in the pot")
	_check(state.prepare_seed_selection(41, "greens", "sample", draw_water), "One physical sample reserves its natural grade")
	_check(state.inventory["greens"] == 1 and not state.seed_candidates.has("greens"), "Only the actual sample and candidate are booked at this step")
	_check(not state.prepare_seed_selection(41, "greens", "sample", draw_water) and state.inventory["greens"] == 1, "A repeated sample tool cannot double charge")
	_check(not state.prepare_seed_selection(42, "greens", "seed", draw_water), "A second station cannot use the first station's sample")
	_check(state.prepare_seed_selection(41, "greens", "seed", draw_water) and state.inventory["seed_greens"] == starter_seeds - 1, "Planting spends just one normal seed")
	var reloaded := Settlement.new()
	var payload: Variant = JSON.parse_string(JSON.stringify(state.snapshot()))
	_check(reloaded.restore(payload) and reloaded.snapshot() == state.snapshot(), "A planted and unwatered trial roundtrips with its paid ingredients")
	_check(not reloaded.prepare_seed_selection(41, "greens", "water", draw_water) and water["liters"] == 1, "Insufficient clean water leaves the trial and water intact")
	water["liters"] = 3
	_check(reloaded.prepare_seed_selection(41, "greens", "water", draw_water) and water["liters"] == 1, "Successful watering spends exactly two actual liters")
	_check(reloaded.selection_station_id == 41 and reloaded.selection_hours == Settlement.SELECTION_HOURS, "The physical work starts the existing growth timer on its own station")
	_check(not reloaded.prepare_seed_selection(41, "greens", "water", draw_water) and water["liters"] == 1, "Rewatering an active use does not repeat the charge")
	var growing := Settlement.new()
	_check(growing.restore(JSON.parse_string(JSON.stringify(reloaded.snapshot()))), "An active trial and its owning station survive reload")
	for hour in range(1, Settlement.SELECTION_HOURS + 2):
		growing.step(hour * Settlement.TICKS_PER_HOUR, weather, false)
	_check(growing.selected_seed_stock("greens") == 1 and growing.selection_station_id == 0, "The completed trial returns one seed exactly once")


func _check(ok: bool, description: String) -> void:
	if not ok:
		_failed += 1
		push_error(description)
