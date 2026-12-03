extends SceneTree

const Aquaculture = preload("res://Simulation/Aquaculture/aquaculture_simulation.gd")
const Catalog = preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const DeviceCatalog = preload("res://Data/Aquaculture/animal_industry_catalog.gd")
const Angling = preload("res://Simulation/Aquaculture/rod_fishing.gd")
const Industry = preload("res://Simulation/Industry/industry_simulation.gd")
const Settlement = preload("res://Simulation/Settlement/settlement_simulation.gd")
const EQUIPMENT := {"fishing": 1, "fish_pen": 1, "shrimp_pen": 1, "seaweed_rack": 1, "eel_tank": 1, "galley": 1}
const TEMPERATURE := 16.0

var _failed := 0
var _freshwater := 0


func _initialize() -> void:
	_check_catch_stock_and_harvest()
	_check_eel_power_and_welfare()
	_check_independent_pens()
	_check_cook_and_eat()
	_check_menu_and_migration()
	_check_fishing_methods()
	_check_rod_controls()
	_check_animal_devices()
	print("Aquaculture checks %s." % ("passed" if _failed == 0 else "failed"))
	quit(_failed)


func _check_catch_stock_and_harvest() -> void:
	var fishery := Aquaculture.new()
	var industry := Industry.new()
	var crew := Settlement.new()
	fishery.set_facilities({"fishing": 0})
	_expect(not fishery.action("catch_mackerel", 0, TEMPERATURE, industry, crew), "Catching requires a built fishing facility when configured")
	fishery.set_facilities(EQUIPMENT)
	_expect(fishery.action("catch_mackerel", 0, TEMPERATURE, industry, crew), "Catch can collect a mackerel juvenile")
	_expect(not fishery.action("catch_mackerel", 0, TEMPERATURE, industry, crew), "Catch cooldown prevents repeated same-species collection")
	_expect(fishery.action("catch_anchovy", 0, TEMPERATURE, industry, crew), "Bait catch uses its own cooldown")
	_expect(fishery.action("stock_mackerel", 0, TEMPERATURE, industry, crew), "Stocking spends an actual mackerel juvenile")
	var cycle := Aquaculture.CYCLE_TICKS
	fishery.step(cycle, TEMPERATURE, false, industry)
	_expect(fishery.pens["mackerel"]["growth"] == 0, "Unfed stock does not grow")
	_expect(fishery.action("feed_fish", cycle, TEMPERATURE, industry, crew), "Feeding spends a portion of anchovy catch")
	fishery.step(2 * cycle, 0.0, false, industry)
	_expect(fishery.pens["mackerel"]["growth"] == 0 and fishery.pens["mackerel"]["rations"] == 3, "Cold pauses the batch without spending its rations")
	fishery.step(3 * cycle, TEMPERATURE, true, industry)
	_expect(fishery.pens["mackerel"]["growth"] == 0, "Rough seas pause exposed pens")
	fishery.step(4 * cycle, TEMPERATURE, false, industry)
	var payload: Variant = JSON.parse_string(JSON.stringify(fishery.snapshot()))
	var reloaded := Aquaculture.new()
	reloaded.set_facilities(EQUIPMENT)
	_expect(reloaded.restore(payload), "JSON roundtrip restores an active pen")
	_expect(reloaded.snapshot() == fishery.snapshot(), "JSON roundtrip preserves integer pen counters and the complete snapshot")
	reloaded.step(4 * cycle, TEMPERATURE, false, industry)
	_expect(reloaded.pens["mackerel"]["growth"] == 1, "Reloading the same tick does not apply growth twice")
	_expect(reloaded.action("feed_fish", 4 * cycle, TEMPERATURE, industry, crew), "A new ration extends the cycle")
	for count in range(5, 9):
		reloaded.step(count * cycle, TEMPERATURE, false, industry)
	_expect(reloaded.action("harvest_mackerel", 8 * cycle, TEMPERATURE, industry, crew), "Mature stock can be harvested")
	_expect(reloaded.inventory["mackerel"] == 2 and reloaded.pens["mackerel"]["count"] == 0, "Harvest moves output to stock and frees space")
	_expect(not reloaded.action("harvest_mackerel", 8 * cycle, TEMPERATURE, industry, crew), "A harvest can only complete once")
	var malformed := reloaded.snapshot()
	malformed["pens"]["mackerel"]["growth"] = 2
	_expect(not reloaded.restore(malformed) and reloaded.inventory["mackerel"] == 2, "An invalid save leaves current stock and pens intact")


func _check_eel_power_and_welfare() -> void:
	var fishery := Aquaculture.new()
	var industry := Industry.new()
	var crew := Settlement.new()
	fishery.set_facilities(EQUIPMENT)
	_expect(fishery.action("catch_eel", 0, TEMPERATURE, industry, crew), "Eel catch only supplies its own juvenile")
	_expect(fishery.action("stock_eel", 0, TEMPERATURE, industry, crew), "Eels have a distinct facility")
	_expect(not fishery.action("toggle_eel_generator", 0, TEMPERATURE, industry, crew), "Juveniles cannot power the generator")
	_expect(fishery.action("catch_anchovy", 0, TEMPERATURE, industry, crew), "Eel chow comes from real inventory")
	for feeding in range(2):
		_expect(fishery.action("feed_eel", feeding, TEMPERATURE, industry, crew), "Feed reserve can hold two portions")
	var cycle := Aquaculture.CYCLE_TICKS
	for count in range(1, 5):
		fishery.step(count * cycle, TEMPERATURE, false, industry)
	_expect(fishery.action("toggle_eel_generator", 4 * cycle, TEMPERATURE, industry, crew), "A mature eel powers the attached generator")
	var initial_power := int(industry.energy["electric"])
	fishery.step(5 * cycle, TEMPERATURE, false, industry)
	_expect(fishery.electric_generated == Aquaculture.EEL_POWER and industry.energy["electric"] == initial_power + Aquaculture.EEL_POWER, "Real electricity enters the grid only when accepted")
	_expect(industry.energy_balance_closed(), "The industrial energy ledger includes generated power")
	var fill_amount := int(Industry.ENERGY_CAPACITY["electric"]) - int(industry.energy["electric"])
	_expect(industry.accept_electric_generation(fill_amount), "The grid can be filled for a back-pressure check")
	var held_feed := int(fishery.pens["eel"]["rations"])
	fishery.step(7 * cycle, TEMPERATURE, false, industry)
	_expect(fishery.electric_generated == Aquaculture.EEL_POWER and fishery.pens["eel"]["rations"] == held_feed, "A full grid leaves non-maintenance rations intact")
	_expect(not fishery.action("refresh_eel_water", 7 * cycle, TEMPERATURE, industry, crew, Callable(), _take_freshwater), "A water change requires actual fresh water")
	_freshwater = 3
	_expect(fishery.action("refresh_eel_water", 7 * cycle, TEMPERATURE, industry, crew, Callable(), _take_freshwater) and _freshwater == 0, "A water change spends registered fresh water and restores quality")
	_expect(fishery.pens["eel"]["quality"] == 100, "Water change updates the tank reading")
	_expect(industry.supply_electric_load(Aquaculture.EEL_POWER), "A load creates room in the grid")
	fishery.step(8 * cycle, 1.0, false, industry)
	_expect(fishery.electric_generated == Aquaculture.EEL_POWER and fishery.pens["eel"]["wellbeing"] < 100, "Unsuitable water conditions prevent output and reduce well-being")


func _check_cook_and_eat() -> void:
	var fishery := Aquaculture.new()
	var industry := Industry.new()
	var crew := Settlement.new()
	fishery.set_facilities(EQUIPMENT)
	for id: String in ["catch_shrimp", "catch_anchovy", "gather_seaweed", "stock_shrimp", "stock_seaweed", "feed_shrimp", "feed_shrimp"]:
		_expect(fishery.action(id, 0, TEMPERATURE, industry, crew), "Can prepare shrimp and seaweed: " + id)
	var cycle := Aquaculture.CYCLE_TICKS
	for count in range(1, 5):
		fishery.step(count * cycle, TEMPERATURE, false, industry)
	_expect(fishery.action("harvest_shrimp", 4 * cycle, TEMPERATURE, industry, crew), "Shrimp can be raised and harvested")
	_expect(fishery.action("harvest_seaweed", 4 * cycle, TEMPERATURE, industry, crew), "Seaweed grows without bait and can be harvested")
	_expect(not fishery.action("cook_fish_soup", 4 * cycle, TEMPERATURE, industry, crew), "Cooking requires actual heat")
	_expect(fishery.inventory["shrimp"] == 2 and fishery.inventory["seaweed"] == 2, "Unheated kitchen does not spend ingredients")
	_expect(industry.execute("heating"), "The heating vat supplies galley heat")
	_expect(fishery.action("cook_fish_soup", 4 * cycle, TEMPERATURE, industry, crew), "Shrimp and seaweed can make a complete soup")
	_expect(fishery.inventory["shrimp"] == 1 and fishery.inventory["seaweed"] == 1 and fishery.inventory["fish_soup"] == 1, "The soup consumes one unit of each ingredient")
	_expect(industry.energy["heat"] == 1 and industry.energy_balance_closed(), "Cooking spends heat with a closed energy ledger")
	crew.nutrition = 40.0
	crew.health["thirst"] = 20.0
	_expect(fishery.action("eat_fish_soup", 4 * cycle, TEMPERATURE, industry, crew), "The crew can eat cooked soup")
	_expect(crew.nutrition == 72.0 and crew.health["thirst"] == 8.0 and fishery.inventory["fish_soup"] == 0, "Food improves nutrition and thirst, then leaves inventory")
	crew.inventory["potato"] = 1
	fishery.inventory["mackerel"] = 1
	_expect(industry.execute("heating") and fishery.action("cook_fish_plate", 4 * cycle, TEMPERATURE, industry, crew), "Mackerel combines with actual farm produce")
	_expect(crew.inventory["potato"] == 0 and fishery.inventory["fish_plate"] == 1, "The galley spends settlement inventory for farm produce")


func _check_independent_pens() -> void:
	var fishery := Aquaculture.new()
	var industry := Industry.new()
	var crew := Settlement.new()
	var installations := {9: "mackerel", 10: "mackerel", 11: "shrimp", 12: "seaweed", 13: "eel", 14: "eel"}
	fishery.set_pen_installations(installations)
	var bait := {"mackerel_juvenile": 2, "eel_juvenile": 2, "shrimp_juvenile": 1, "seaweed_seed": 1, "anchovy": 8}
	for item: String in bait:
		fishery.inventory[item] = bait[item]
	_expect(not _pen_action(fishery, "stock_mackerel", 11, 0, industry, crew), "The wrong pen cannot accept a juvenile")
	for action: Array in [["stock_mackerel", 9], ["stock_mackerel", 10], ["feed_fish", 9], ["stock_shrimp", 11], ["stock_seaweed", 12], ["stock_eel", 13], ["stock_eel", 14]]:
		_expect(_pen_action(fishery, action[0], action[1], 0, industry, crew), "An installed pen accepts its own commands")
	for id in [13, 14]:
		_expect(_pen_action(fishery, "feed_eel", id, 0, industry, crew) and _pen_action(fishery, "feed_eel", id, 0, industry, crew), "Each eel tank draws its own feed from the warehouse")
	var cycle := Aquaculture.CYCLE_TICKS
	for index in range(1, 5):
		fishery.step(index * cycle, TEMPERATURE, false, industry)
	_expect(fishery.pen_state("mackerel", 9)["growth"] > 0 and fishery.pen_state("mackerel", 10)["growth"] == 0, "Feeding only advances the selected pen")
	_expect(fishery.pen_state("mackerel", 9)["quality"] < 100 and fishery.pen_state("mackerel", 10)["quality"] == 100, "Water quality belongs to each pen")
	_expect(fishery.total_stocked("mackerel") == 2, "Fleet totals include both pens")
	_expect(_pen_action(fishery, "toggle_eel_generator", 14, 4 * cycle, industry, crew), "The chosen eel generator can power on")
	fishery.step(5 * cycle, TEMPERATURE, false, industry)
	_expect(fishery.electric_generated == Aquaculture.EEL_POWER and not fishery.pen_state("eel", 13)["generator_on"], "Eel tanks toggle separately and commit power once")
	var snapshot: Variant = JSON.parse_string(JSON.stringify(fishery.snapshot()))
	var restored := Aquaculture.new()
	_expect(restored.restore(snapshot) and restored.snapshot() == fishery.snapshot(), "Independent pen IDs and generator toggles survive JSON")
	_expect(restored.pen_state("eel", 14)["generator_on"] and not restored.pen_state("eel", 13)["generator_on"], "Loaded generator state is tied to its tank")
	var legacy_source := Aquaculture.new()
	legacy_source.set_facilities({"fish_pen": 2})
	legacy_source.pens["mackerel"]["count"] = 5
	legacy_source.pens["mackerel"]["rations"] = 12
	legacy_source.pens["mackerel"]["growth"] = 2
	var legacy := legacy_source.snapshot()
	legacy["version"] = 4
	legacy.erase("installed_pens")
	legacy.erase("active_pen_ids")
	var migrated := Aquaculture.new()
	_expect(migrated.restore(legacy), "A save with aggregated pens can still load")
	migrated.set_pen_installations({9: "mackerel", 10: "mackerel"})
	_expect(migrated.total_stocked("mackerel") == 5 and migrated.pen_state("mackerel", 9)["count"] == 3, "Legacy stock is distributed by installed capacity")
	_expect(migrated.pen_state("mackerel", 10)["count"] == 2 and migrated.pen_state("mackerel", 10)["growth"] == 2, "Migration preserves growth when splitting a larger legacy batch")
	_expect(migrated.pen_state("mackerel", 9)["rations"] + migrated.pen_state("mackerel", 10)["rations"] == 12, "Migration preserves the original ration total")


func _pen_action(fishery, action: String, instance_id: int, tick: int, industry, crew) -> bool:
	return fishery.action(action, tick, TEMPERATURE, industry, crew, Callable(), Callable(), instance_id)


func _check_menu_and_migration() -> void:
	var fishery := Aquaculture.new()
	fishery.set_facilities(EQUIPMENT)
	var crew := Settlement.new()
	var industry := Industry.new()
	_expect(fishery.pantry_summary() == "食材和苗种仓为空。" and fishery.menu_summary() == "暂无做好的料理。", "An empty pantry and menu have concise captions")
	_expect(Catalog.RECIPES.size() >= 10, "The galley offers a varied menu")
	for dish: String in Catalog.RECIPES:
		var recipe: Dictionary = Catalog.RECIPES[dish]
		var kitchen := Aquaculture.new()
		kitchen.set_facilities(EQUIPMENT)
		crew = Settlement.new()
		industry = Industry.new()
		var expected_inputs: Dictionary = {}
		for alternatives: Dictionary in recipe["ingredients"]:
			var item: String = alternatives.keys()[0]
			var amount: int = alternatives[item]
			var stock: Dictionary = kitchen.inventory if kitchen.inventory.has(item) else crew.inventory
			stock[item] = amount + 1
			expected_inputs[item] = 1
		while industry.energy["heat"] < int(recipe["heat"]):
			if not industry.execute("heating"):
				_expect(false, "Fixtures can supply heat to " + dish)
				break
		var available_heat := int(industry.energy["heat"])
		var cook_action := "cook_" + dish
		var eat_action := "eat_" + dish
		_expect(not kitchen.action_hint(cook_action).is_empty() and not kitchen.action_hint(eat_action).is_empty(), "The catalog exposes both actions for " + dish)
		_expect(kitchen.action(cook_action, 0, TEMPERATURE, industry, crew), "Can prepare " + dish)
		for item: String in expected_inputs:
			var stock: Dictionary = kitchen.inventory if kitchen.inventory.has(item) else crew.inventory
			_expect(stock[item] == expected_inputs[item], "Exact ingredient quantity for %s in %s" % [item, dish])
		_expect(industry.energy["heat"] == available_heat - int(recipe["heat"]) and industry.energy_balance_closed(), "Each dish accounts for its exact heat")
		_expect(kitchen.menu_summary().contains(recipe["name"]), "Prepared dishes appear in the menu summary")
		crew.nutrition = 30.0
		crew.health["thirst"] = 31.0
		crew.health["cold"] = 23.0
		crew.fatigue = 21.0
		_expect(kitchen.action(eat_action, 0, TEMPERATURE, industry, crew), "Can eat " + dish)
		_expect(crew.nutrition == 30.0 + float(recipe["nutrition"]), "The crew receives the listed nutrition")
		_expect(crew.health["thirst"] == 31.0 - float(recipe.get("thirst", 0)), "The dish applies only its listed thirst relief")
		_expect(crew.health["cold"] == 23.0 - float(recipe.get("cold", 0)), "The dish applies only its listed cold relief")
		_expect(crew.fatigue == 21.0 - float(recipe.get("fatigue", 0)), "The dish applies only its listed fatigue relief")
		_expect(kitchen.menu_summary() == "暂无做好的料理。", "Eating removes the last dish from the menu")
	var legacy := fishery.snapshot()
	legacy["version"] = 1
	for dish: String in Catalog.RECIPES:
		if dish not in ["fish_soup", "fish_plate"]:
			legacy["inventory"].erase(dish)
	legacy["inventory"]["fish_plate"] = 2
	legacy["inventory"]["seaweed_seed"] = 1
	legacy["inventory"]["shrimp"] = 2
	crew.inventory["grain"] = 3
	_expect(fishery.restore(legacy) and fishery.inventory["kelp_broth"] == 0, "Version one saves add new dishes as empty stock")
	_expect(fishery.menu_summary() == "熟食 · 鱼薯拼盘 ×2", "An imported meal retains its exact count")
	var overview := fishery.pantry_summary(crew.inventory)
	_expect(overview.contains("苗种 · 海带苗 ×1") and overview.contains("鲜货与农产 · 海虾 ×2"), "Pantry groups distinguish live stock and ingredients")
	_expect(overview.contains("谷物 ×3") and not overview.contains("电鳗幼体"), "Pantry includes only stocked seafood and cultivated crops")
	var updated: Variant = JSON.parse_string(JSON.stringify(fishery.snapshot()))
	_expect(Aquaculture.new().restore(updated), "Current saves roundtrip the expanded inventory")
	updated["inventory"].erase("kelp_broth")
	_expect(not fishery.restore(updated) and fishery.inventory["fish_plate"] == 2, "A malformed current save does not partially replace stock")


func _check_fishing_methods() -> void:
	var fishery := Aquaculture.new()
	_expect(not fishery.land_fishing_catch("trap", "mackerel", 0), "Traps cannot target every species")
	_expect(fishery.land_fishing_catch("rod", "mackerel", 0, 5), "A landed rod catch enters pending storage")
	_expect(not fishery.land_fishing_catch("rod", "mackerel", 0, 5), "One rod cannot credit the same landing twice")
	_expect(fishery.land_fishing_catch("net", "mackerel", 0, 6), "A net lands a larger catch on its own cooldown")
	_expect(fishery.land_fishing_catch("trap", "eel", 0, 7), "A trap can collect an eel for the tank")
	_expect(fishery.unrouted_catch["mackerel"] == 3 and fishery.inventory["mackerel"] == 0, "A catch waits for the player's routing choice")
	_expect(not fishery.route_fishing_catch("eel", "food"), "Eels are reserved for live stocking in this build")
	_expect(fishery.route_fishing_catch("eel", "stock") and fishery.inventory["eel_juvenile"] == 1, "A live catch enters the fish nursery inventory")
	_expect(fishery.route_fishing_catch("mackerel", "food") and fishery.route_fishing_catch("mackerel", "stock"), "The same catch can be divided between the galley and farm")
	_expect(fishery.inventory["mackerel"] == 1 and fishery.inventory["mackerel_juvenile"] == 1 and fishery.unrouted_catch["mackerel"] == 1, "Routing spends exactly one conserved portion per choice")
	var restored := Aquaculture.new()
	var saved: Variant = JSON.parse_string(JSON.stringify(fishery.snapshot()))
	_expect(restored.restore(saved) and restored.snapshot() == fishery.snapshot(), "Pending catch, limits and cooldowns survive save and reload")
	for device_id in range(20, 25):
		if device_id < 24:
			_expect(restored.land_fishing_catch("net", "anchovy", 120, device_id), "The shared net quota can be spread across several installations")
		else:
			_expect(not restored.land_fishing_catch("net", "anchovy", 120, device_id), "Another net cannot bypass the daily method quota")
	_expect(restored.unrouted_catch["anchovy"] == 10, "Crossing the quota reduces the final haul to the remaining allowance")
	_expect(restored.land_fishing_catch("net", "anchovy", Aquaculture.TICKS_PER_DAY, 24), "The quota refreshes on the next game day")
	_expect(restored.fishing_summary(Aquaculture.TICKS_PER_DAY).contains("围网 9/12"), "The quota summary reflects the actual daily usage")
	var legacy := fishery.snapshot()
	legacy["version"] = 2
	legacy.erase("fishing")
	_expect(restored.restore(legacy) and restored.unrouted_catch.is_empty(), "Existing saves start with a clean fishing ledger")


func _check_rod_controls() -> void:
	var attempt := Angling.new()
	_expect(not attempt.setup("unknown", 1), "Invalid species cannot start a rod fishing session")
	_expect(attempt.setup("eel", 1), "Rod fishing starts with a deterministic target")
	attempt.primary()
	attempt.primary()
	_expect(attempt.phase == Angling.Phase.WAITING, "Early input does not hook or disrupt a fish before biting")
	attempt.advance(4.0, false)
	_expect(attempt.phase == Angling.Phase.BITE and attempt.time_left == Angling.STRIKE_WINDOW, "A delayed frame leaves a full bite reaction window")
	attempt.advance(2.0, false)
	_expect(attempt.phase == Angling.Phase.LOST, "Missing a bite allows a clean retry")
	for target: String in Catalog.FISHING_TARGETS:
		for seed_value in range(12):
			_expect(attempt.setup(target, seed_value), "Can cast at " + target)
			attempt.primary()
			attempt.advance(4.0, false)
			attempt.primary()
			var reeling := true
			for frame in range(400):
				if attempt.phase != Angling.Phase.FIGHT:
					break
				if attempt.tension > 0.69:
					reeling = false
				if attempt.tension < 0.38:
					reeling = true
				attempt.advance(0.05, reeling)
			_expect(attempt.phase == Angling.Phase.LANDED, "Reading the tension cues can land %s with seed %d" % [target, seed_value])
	attempt.setup("eel", 7)
	attempt.primary()
	attempt.advance(4.0, false)
	attempt.primary()
	for frame in range(80):
		attempt.advance(0.05, true)
	_expect(attempt.phase == Angling.Phase.LOST and attempt.feedback.contains("绷断"), "Holding reel through high tension can break the line")


func _check_animal_devices() -> void:
	var expected_yields := {
		"puffer_oxygenator": ["raw_air", 1, "oxygen_gas", 3],
		"shark_mixer": ["topsoil", 1, "fertile_soil_mix", 1],
		"mantis_hammer": ["glass", 1, "silica", 1],
		"urchin_brush": ["wash_slurry", 1, "service_water", 1],
		"pelican_sorter": ["washed_metals", 1, "Cu", 3],
		"conch_pump": ["", 0, "seawater", 3],
	}
	for id: String in expected_yields:
		var fishery := Aquaculture.new()
		var industry := Industry.new()
		var crew := Settlement.new()
		var yield_definition: Array = expected_yields[id]
		var input_item: String = yield_definition[0]
		if not input_item.is_empty():
			_expect(industry.deposit(input_item, 1), "Register a material input for " + id)
		if id == "shark_mixer":
			_expect(industry.deposit("mineral_fertilizer", 1), "The shark mixer requires its second input")
		_expect(industry.execute("hand_crank"), "Provide reserved hand energy for " + id)
		var initial_input := int(industry.inventory.get(input_item, 0))
		var output_item: String = yield_definition[2]
		var initial_output := int(industry.inventory[output_item])
		_expect(not fishery.animal_device_action(id, "work", 1, industry, crew, 5), "A vacant station cannot produce: " + id)
		_expect(fishery.animal_device_action(id, "welcome", 1, industry, crew, 5), "The correct animal joins " + id)
		_expect(not fishery.animal_device_action(id, "work", 1, industry, crew, 5), "A station without rations cannot produce: " + id)
		var diet: String = DeviceCatalog.DEVICES[id]["diet"]
		fishery.inventory[diet] = 1
		_expect(fishery.animal_device_action(id, "feed", 1, industry, crew, 5) and fishery.inventory[diet] == 0, "Feed consumes the station's actual diet: " + id)
		if id == "puffer_oxygenator":
			var atmosphere := industry.inventory_capacity("oxygen_gas") - initial_output
			_expect(industry.deposit("oxygen_gas", atmosphere), "Prepare the puffer station's full output tank")
			var ready_station := fishery.animal_industry.snapshot()
			_expect(not fishery.animal_device_action(id, "work", 1, industry, crew, 5), "A full oxygen tank stops the puffer's batch")
			_expect(fishery.animal_industry.snapshot() == ready_station and industry.inventory[input_item] == initial_input, "A blocked oxygen batch preserves rations and raw air")
			_expect(industry.withdraw("oxygen_gas", atmosphere), "Free space to resume the puffer batch")
		_expect(fishery.animal_device_action(id, "work", 1, industry, crew, 5), "A stocked station completes the expected recipe: " + id)
		_expect(not fishery.animal_device_action(id, "work", 1, industry, crew, 5), "A repeated action respects the animal's rest interval: " + id)
		_expect(industry.inventory[output_item] == initial_output + int(yield_definition[3]), "The actual industrial product is stored exactly once: " + id)
		_expect(int(industry.inventory.get(input_item, 0)) == initial_input - int(yield_definition[1]), "The actual industrial material is consumed: " + id)
		_expect(industry.mass_balance_closed() and industry.energy_balance_closed(), "The industry ledgers close after animal assistance: " + id)
		var restored := Aquaculture.new()
		var saved: Variant = JSON.parse_string(JSON.stringify(fishery.snapshot()))
		_expect(restored.restore(saved) and restored.snapshot() == fishery.snapshot(), "Animal station state survives JSON roundtrip: " + id)
		_expect(not restored.animal_device_action(id, "work", 2, industry, crew, 5), "Save does not skip the rest interval: " + id)
		_expect(not restored.animal_device_action(id, "work", 99, industry, crew, 6), "Another installation has independent occupancy: " + id)


func _take_freshwater(amount: int) -> int:
	if _freshwater < amount:
		return 0
	_freshwater -= amount
	return amount


func _expect(ok: bool, description: String) -> void:
	if not ok:
		_failed += 1
		push_error(description)
