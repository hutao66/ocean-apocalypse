extends SceneTree

const Industry = preload("res://Simulation/Industry/industry_simulation.gd")
const Catalog = preload("res://Data/Industry/industry_catalog.gd")
const Construction = preload("res://Simulation/Construction/construction_state.gd")

var _failures := 0


func _initialize() -> void:
	_check_elements()
	_check_recipes()
	_check_operations()
	_check_automation()
	_check_heat_and_water_reuse()
	_check_dispatch()
	_check_organic_and_isotopes()
	_check_gas_processing()
	_check_construction_supply_chains()
	if _failures == 0:
		print("Industrial checks passed for %d elements and %d processes." % [Industry.element_catalog().size(), Industry.recipe_catalog().size()])
	quit(_failures)


func _check_elements() -> void:
	var symbols := {}
	var numbers := {}
	var positions := {}
	var simulation := Industry.new()
	var catalog := Industry.element_catalog()
	for entry: Dictionary in catalog:
		var symbol: String = entry["symbol"]
		var number: int = entry["number"]
		var location := Vector2i(entry["group"], entry["period"])
		var excluded := (number >= 57 and number <= 71) or (number >= 89 and number <= 103)
		_check(not excluded and not symbols.has(symbol) and not numbers.has(number) and not positions.has(location), "Element numbers, symbols and cells are unique outside the two detached series")
		_check(simulation.inventory.has(symbol) and not Industry.item_tags(symbol).is_empty(), "Every displayed element has an inventory item and tags")
		symbols[symbol] = true
		numbers[number] = true
		positions[location] = true
	_check(catalog.size() == 88 and symbols.has("Og") and symbols.has("H") and symbols.has("Fe"), "The catalog contains all 88 expected elements")
	_check(simulation.archive_element("Og") and not simulation.archive_element("Og"), "Rare sealed reference samples are accessible and archive exactly once")
	_check(not simulation.execute("spectral_sort"), "An uncalibrated spectrum cannot run the sorter")
	for symbol in ["Fe", "Ne", "P"]:
		_check(simulation.archive_element(symbol), "Additional independent element references calibrate the sorter")
	_check(simulation.execute("spectral_sort") and simulation.inventory["Cu"] == 13, "Calibration unlocks material processing and moves actual atoms")
	_check(simulation.mass_balance_closed() and simulation.energy_balance_closed(), "Archiving preserves matter and uses its recorded energy")


func _check_recipes() -> void:
	for id: String in Industry.recipe_catalog():
		var recipe: Dictionary = Industry.recipe_catalog()[id]
		var before := _atoms_for(recipe["input"])
		var after := _atoms_for(recipe["output"])
		if not recipe.get("external", false) and not recipe.get("export", false):
			_check(before == after, "%s preserves its displayed atom counts" % id)
		for channel: String in recipe["energy_in"]:
			_check(Industry.ENERGY_CAPACITY.has(channel), "%s has a known energy input" % id)
		for channel: String in recipe["energy_out"]:
			_check(Industry.ENERGY_CAPACITY.has(channel), "%s has a known energy output" % id)


func _check_operations() -> void:
	var simulation := Industry.new()
	_check(simulation.execute("boiler"), "The starter system can make and store steam")
	_check(simulation.inventory["steam"] == 2 and simulation.energy["steam"] == 8, "Boiler input water is accounted for as steam and 4 units of steam energy per packet")
	_check(simulation.execute("turbine") and simulation.inventory["freshwater"] == 6, "Turbine operation returns condensed water")
	_check(simulation.energy["electric"] == 16 and simulation.energy_lost == 7, "Steam generation and reclamation conserve energy with losses")
	_check(simulation.execute("hand_crank") and not simulation.execute("hand_crank"), "Hand power is limited by crew recovery")
	_check(simulation.execute("hand_generator"), "Mechanical energy can supply the electrical system")
	_check(simulation.execute("reactor") and simulation.inventory["spent_charge"] == 1, "The sealed power module has an accounted consumable and recovery path")
	_check(simulation.execute("heating"), "The industrial heater can charge the heat buffer")
	_check(simulation.calorimeter_c > 30.0 and simulation.execute("distillation"), "A hot process tank supports distillation and registers salt by-product")
	_check(simulation.inventory["seawater"] == 15 and simulation.inventory["brine"] == 1, "Distillation leaves a salt-containing stream to store or reclaim")
	_check(absf(simulation.liquid_salinity("seawater") - 35.0) < 0.3 and simulation.liquid_salinity("brine") > simulation.liquid_salinity("seawater") and simulation.liquid_salinity("freshwater") == 0.0, "Salt concentration is read from composition and increases in the reject stream")
	_check(simulation.execute("iron_oxidation") and simulation.execute("carbonation"), "Material composition and liquid reaction batches are actually executed")
	_check(simulation.execute("freezing") and simulation.inventory["ice"] == 1, "Freshwater changes phase into ice")
	_check(simulation.withdraw("freshwater", 2) and simulation.deposit("seawater", 1), "Inter-module inventory transfers keep an external ledger")
	_check(simulation.mass_balance_closed() and simulation.energy_balance_closed(), "Combined reactions and transfers preserve the round-trip ledgers")


func _check_automation() -> void:
	var simulation := Industry.new()
	_check(not simulation.set_automation_band("desalination", 12, 4), "An invalid hysteresis band is refused")
	_check(simulation.set_automation_band("desalination", 4, 10), "A valid threshold pair can be assigned")
	_check(simulation.withdraw("freshwater", 2), "Lowered storage opens the automated demand")
	simulation.set_automation(true)
	for tick in range(1, 100):
		simulation.step(tick)
	_check(simulation.inventory["freshwater"] == 10, "Automated production stops at the requested high threshold")
	_check(not simulation.automatic_active.has("desalination"), "Automation clears demand after reaching the high band")
	simulation.withdraw("freshwater", 8)
	for tick in range(100, 123):
		simulation.step(tick)
	var serialized: Variant = JSON.parse_string(JSON.stringify(simulation.snapshot()))
	var resumed := Industry.new()
	_check(serialized is Dictionary and resumed.restore(serialized), "The state, including active rules and ledgers, round-trips through JSON")
	for tick in range(123, 310):
		simulation.step(tick)
		resumed.step(tick)
	_check(simulation.snapshot() == resumed.snapshot(), "Fresh and saved automation states converge to the same deterministic ledger")
	_check(resumed.mass_balance_closed() and resumed.energy_balance_closed(), "The active automated processing ledger balances")
	var malformed := resumed.snapshot()
	malformed["inventory"]["Fe"] += 1
	_check(not resumed.restore(malformed), "A modified warehouse payload with unaccounted mass is rejected")
	_check(resumed.mass_balance_closed(), "Rejected loads leave the live state unchanged")


func _check_heat_and_water_reuse() -> void:
	var steam := Industry.new()
	_check(steam.execute("reactor"), "Sealed supply allows a steam pressure test")
	_check(steam.execute("boiler") and steam.steam_pressure_bar() > 1.0, "Steam raises pressure in the fixed-volume header")
	_check(not steam.execute("steam_heat_recovery") and steam.failure_reason("steam_heat_recovery").contains("压力"), "Heat recovery requires its rated inlet pressure")
	_check(steam.execute("boiler") and steam.execute("steam_heat_recovery"), "A higher inventory opens the heat-recovery route")
	_check(steam.energy["heat"] == 6 and steam.inventory["freshwater"] == 4, "Heat recovery returns condensate and usable heat")
	var steam_room := Industry.new()
	for index in range(3):
		steam_room.execute("reactor")
	steam_room.deposit("freshwater", 14)
	for index in range(6):
		_check(steam_room.execute("boiler"), "Steam can accumulate below the rated pressure")
	var stock_before := steam_room.snapshot()
	_check(not steam_room.execute("boiler") and steam_room.failure_reason("boiler").contains("超过"), "Boiler interlock stops production at the pressure limit")
	_check(steam_room.snapshot() == stock_before and steam_room.execute("steam_bypass"), "Pressure interlock is atomic, and bypass can clear it")
	_check(steam_room.execute("reactor") and steam_room.execute("boiler") and steam_room.energy_balance_closed(), "Boiler work resumes when pressure and available power permit it")

	var water := Industry.new()
	water.execute("reactor")
	water.deposit("brine", 3)
	for index in range(3):
		water.execute("heating")
		_check(water.execute("concentrate_brine"), "Brine generates higher-salinity waste and reusable water")
	_check(water.inventory["high_brine"] == 3 and water.liquid_salinity("high_brine") > water.liquid_salinity("brine"), "More concentrated salt is recorded in its own tank")
	_check(water.execute("hand_crank") and water.execute("wash_salvage"), "Industrial water is a playable substitute for potable reserves")
	_check(water.inventory["service_water"] == 2 and water.inventory["wash_slurry"] == 1, "Washing tracks water and displaced solids in the slurry")
	_check(water.execute("filter_wash_slurry") and water.inventory["service_water"] == 3, "Slurry screening recirculates the same process water")
	_check(water.execute("sort_washed_metals") and water.inventory["Cu"] == 13, "The wet processing route retrieves recyclable metal")
	_check(water.execute("recover_high_brine") and water.execute("polish_service_water") and water.inventory["freshwater"] == 9, "Available heat and electricity recover salt and water in separate downstream routes")
	var measured := water.material_properties("freshwater")
	_check(measured["phase"] == "liquid" and measured["salinity_ppt"] == 0.0 and measured["capacity"] == 40, "Tank readout can inspect its own material properties")
	_check(water.mass_balance_closed() and water.energy_balance_closed(), "The complete water reuse loop conserves matter and tracks energy")

	var previous := Industry.new()
	var legacy_save := previous.snapshot()
	for new_item: String in ["service_water", "high_brine", "wash_slurry", "washed_metals"]:
		legacy_save["inventory"].erase(new_item)
	_check(previous.restore(legacy_save), "Existing storage payloads receive zero holdings for newly introduced fluids")


func _check_dispatch() -> void:
	var simulation := Industry.new()
	for action: String in ["hand_crank", "hand_generator", "sample"]:
		_check(simulation.clear_automation_rule(action), "Default rules can be removed individually")
	_check(simulation.withdraw("freshwater", 4), "A smaller freshwater stock makes both work orders request resources")
	_check(simulation.execute("boiler"), "The existing boiler can reduce available electricity before dispatch")
	_check(simulation.execute("make_glass"), "Only five electrical units remain for competing jobs")
	_check(simulation.withdraw("glass", 2), "Clearing the glass bin creates a competing order")
	_check(simulation.set_automation_band("desalination", 4, 8), "Desalination demand is active")
	_check(simulation.set_automation_band("make_glass", 1, 4), "Glass demand is active")
	_check(simulation.set_automation_dispatch("desalination", true, 5, 4), "The essential water task can request priority and an electrician's reserve")
	_check(simulation.set_automation_dispatch("make_glass", true, 1, 0), "The glass task can be separately configured")
	simulation.set_automation(true)
	simulation.step(7)
	_check(simulation.automation_state("desalination")["state"] == "blocked" and simulation.automation_state("desalination")["reason"].contains("保留线"), "Automation exposes the power reservation as its concrete blocker")
	_check(simulation.set_automation_dispatch("desalination", true, 5, 0), "A player can lower the electrical reserve after inspection")
	simulation.step(14)
	_check(simulation.automation_state("desalination")["batches"] == 1, "The highest-priority water order completes first")
	_check(simulation.automation_state("make_glass")["state"] == "blocked" and simulation.inventory["glass"] == 0, "Lower-priority work waits when insufficient resource remains")
	_check(simulation.set_automation_dispatch("desalination", false, 5, 0), "A single work order can pause")
	var paused := simulation.automation_state("desalination")
	_check(paused["state"] == "off" and paused["priority"] == 5 and paused["batches"] == 1, "Pausing keeps priority, thresholds and history")
	simulation.execute("reactor")
	simulation.step(21)
	_check(simulation.automation_state("make_glass")["batches"] == 1 and simulation.inventory["glass"] == 2, "Other rules continue while one remains paused")
	var clone := Industry.new()
	_check(clone.restore(JSON.parse_string(JSON.stringify(simulation.snapshot()))) and clone.snapshot() == simulation.snapshot(), "Priority, reserve and dispatch history survive JSON")
	_check(clone.clear_automation_rule("make_glass") and clone.automation_state("make_glass")["state"] == "unconfigured", "Deleting a rule returns it to an unconfigured state")
	_check(clone.mass_balance_closed() and clone.energy_balance_closed(), "The dispatch path uses the same material and energy ledgers")


func _check_organic_and_isotopes() -> void:
	var lab := Industry.new()
	var legacy := lab.snapshot()
	legacy.erase("isotope_assays")
	legacy.erase("organic_supplies_recovered")
	for id: String in ["starch_feedstock", "plant_oil", "oxygen_reference", "carbon_reference", "raw_air", "compressed_oxygen"]:
		legacy["inventory"].erase(id)
	_check(lab.restore(legacy), "Legacy saves can omit new industry stock and research flags")
	_check(lab.execute("hand_crank") and lab.execute("recover_organic_supplies"), "Mill opener claims a batch of crop feedstocks and a worn component")
	_check(not lab.execute("recover_organic_supplies"), "The salvage crate can only be claimed once")
	_check(lab.execute("press_plant_oil") and lab.inventory["press_cake"] == 1, "Pressing retains the oil and the cake")
	_check(lab.execute("heating") and lab.execute("make_starch_polymer"), "A plant oil and starch batch can be molded into a construction material")
	_check(lab.execute("recover_starch_polymer") and lab.inventory["plant_oil"] == 1, "A worn batch can be recovered to its feedstocks")
	_check(lab.execute("reactor") and lab.execute("heating") and lab.execute("mash_starch"), "The alternate route spends starch and water to make mash")
	var rejected := lab.snapshot()
	lab.set_ambient_temperature(46.0)
	_check(not lab.execute("lactic_fermentation") and lab.failure_reason("lactic_fermentation").contains("上限") and lab.inventory == rejected["inventory"], "A hot process tank blocks fermentation without spending stock")
	lab.set_ambient_temperature(21.0)
	_check(lab.execute("lactic_fermentation") and lab.execute("read_carbon_blank"), "An ordinary fermentation gives an isotope control")
	_check(lab.exchange_with_settlement({}, {"starch_feedstock": 2, "topsoil": 1}), "Farm delivery enters the external atom ledger")
	_check(lab.execute("electrical_motor"), "Motor drive replenishes the shared shaft before organic processing")
	_check(lab.execute("limestone_milling") and lab.execute("neutralize_lactic"), "Neutralizing fermentation product retains calcium in the liquid and carbon in the gas stock")
	_check(lab.execute("blend_organic_soil"), "Cake and ordinary soil form a reusable substrate")
	_check(lab.execute("sample_isotope_reference") and lab.deposit("service_water", 2), "Standard samples and process water seed the tracer loops")
	_check(not lab.execute("hand_crank"), "A second crank is blocked by crew recovery")
	lab.step(Industry.READY_TICK_HAND_CRANK)
	_check(lab.execute("hand_crank") and lab.execute("read_water_blank") and lab.execute("label_process_water") and lab.execute("wash_with_tracer"), "Stable oxygen tracer follows the wash water into slurry")
	_check(lab.inventory["tracer_water"] == 0 and not lab.execute("audit_isotope_water"), "An assay cannot read the reference if it is still in the waste slurry")
	_check(lab.execute("recover_tracer_slurry") and lab.execute("audit_isotope_water"), "Recovering and measuring the water restores the O-18 tracer")
	_check(lab.execute("reactor") and lab.execute("heating") and lab.execute("mash_starch") and lab.execute("label_organic_batch"), "A prepared batch gets a separate C-13 material record")
	var midpoint := Industry.new()
	_check(midpoint.restore(JSON.parse_string(JSON.stringify(lab.snapshot()))), "A save made mid-trace preserves isotope mass and earlier readings")
	_check(midpoint.execute("ferment_carbon_trace") and midpoint.execute("audit_isotope_carbon"), "The reloaded labeled carbon passes through fermentation and analysis")
	_check(midpoint.isotope_summary().contains("3.23%") and midpoint.isotope_summary().contains("0.36%") and midpoint.isotope_assays.size() == 4, "The panel can compare both tracers against both controls")
	_check(midpoint.mass_balance_closed() and midpoint.energy_balance_closed(), "Both isotope tracers and ordinary organic batches conserve their accounting units")
	var malformed := midpoint.snapshot()
	malformed["external_atoms"]["13C"] += 1
	_check(not midpoint.restore(malformed), "An added unaccounted isotope atom is rejected")


func _check_gas_processing() -> void:
	var gases := Industry.new()
	_check(gases.execute("collect_air") and gases.execute("separate_air"), "An atmospheric batch splits into three stored gas streams")
	_check(gases.material_properties("raw_air")["composition_percent"] == {"N₂": 78.0, "O₂": 21.0, "Ar": 1.0}, "The tank displays approximate dry air composition by molecular count")
	_check(gases.execute("separate_argon") and gases.inventory["argon_gas"] == 1 and gases.inventory["nitrogen_gas"] == 6, "The second separation recovers both products")
	_check(gases.execute("compress_oxygen") and gases.inventory["oxygen_gas"] == 1, "Compression transfers existing gas into high pressure stock")
	_check(gases.gas_pressure_bar("compressed_oxygen") > gases.gas_pressure_bar("oxygen_gas") and gases.execute("release_oxygen"), "Pressure and stored amounts track transfer through the regulator")
	_check(gases.exchange_with_settlement({"oxygen_gas": 1, "nitrogen_gas": 3}, {"return_air": 1}), "The life support loop can write oxygen consumption and return air to the ledgers")
	_check(gases.deposit("service_water", 1) and gases.execute("scrub_return_air") and gases.execute("heating") and gases.execute("regenerate_scrubber"), "Carbon capture reclaims nitrogen and process water while moving carbon dioxide into the gas tank")
	_check(gases.execute("carbonate_process_water") and gases.inventory["carbonated_process_water"] == 1, "Recovered gas can be stored in a separate dissolved stream")
	_check(gases.execute("reactor") and gases.execute("heating") and gases.execute("strip_process_water"), "The dissolved stream gives back its gas and water")
	_check(gases.execute("hand_crank") and gases.execute("aerate_with_puffer"), "Animal-assisted oxygen still comes from atmospheric feed and accounts for coproducts")
	_check(gases.deposit("inert_air", gases.inventory_capacity("inert_air") - gases.inventory["inert_air"]), "A player can saturate the byproduct vessel")
	_check(gases.execute("collect_air"), "The source stream can still be collected before processing")
	var blocked := gases.snapshot()
	_check(not gases.execute("separate_air") and gases.snapshot() == blocked, "The full coproduct vessel blocks separation atomically")
	_check(gases.execute("vent_inert_air") and gases.execute("separate_air"), "Vent disposal posts to the export ledger and clears the interlock")
	_check(gases.mass_balance_closed() and gases.energy_balance_closed(), "The gas loop closes both ledgers")
	var restored := Industry.new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(gases.snapshot()))) and restored.snapshot() == gases.snapshot(), "Compressed gas, tanks and exported gas survive a save round trip")


func _check_construction_supply_chains() -> void:
	var lab := Industry.new()
	var construction := Construction.new()
	_check(not lab.execute("run_sealed_reactor"), "The installed reactor waits for coolant supply")
	_check(lab.deposit("service_water", 1) and lab.execute("make_reactor_coolant"), "Conditioned process water feeds the reactor")
	_check(lab.execute("run_sealed_reactor") and lab.inventory["reactor_coolant_return"] == 1, "Reactor supplies power and tracks the coolant returned to storage")
	_check(lab.execute("recover_reactor_heat") and lab.inventory["reactor_coolant"] == 1, "Heat exchanger provides process heat and returns coolant")
	_check(lab.execute("run_sealed_reactor") and lab.execute("cool_reactor_return"), "The cooling branch frees up storage without banking excess heat")
	_check(construction.import_material("sealed_core", 1) and construction.supply_sealed_core(lab), "A salvaged sealed energy cartridge leaves construction stock and reaches the inspection rack")
	_check(lab.execute("certify_spent_modules") and lab.inventory["sealed_core"] == 0, "A spare sealed cartridge and a service casing make one installed module")
	_check(lab.set_automation_band("run_sealed_reactor", 65, 88) and lab.set_automation_dispatch("run_sealed_reactor", true, 5, 0), "Power dispatch has a configurable reserve target")
	lab.set_automation(true)
	lab.require_installed_automation = true
	lab.installed_automation["run_sealed_reactor"] = true
	lab.step(7)
	_check(lab.automation_state("run_sealed_reactor")["batches"] == 1, "The installed reactor responds to low grid reserves through the scheduler")

	_check(lab.deposit("iron_oxide", 2) and lab.deposit("service_water", 1), "Expedition ore and process water can be posted to the company ledger")
	var water := int(lab.inventory["service_water"])
	var sand := int(lab.inventory["silica"])
	for batch in range(2):
		_check(lab.execute("wash_iron_ore") and lab.execute("reclaim_ore_tailings"), "The ore wash consumes water and sand temporarily while leaving the concentrate in stock")
	_check(lab.inventory["service_water"] == water and lab.inventory["silica"] == sand, "Ore-wash side stream reclaims the original process water and quartz")
	_check(lab.execute("heating") and lab.execute("smelt_iron_concentrate") and lab.inventory["carbon_dioxide"] == 7, "Smelting consumes carbon and fills the gas buffer along with the finished iron stock")
	_check(lab.execute("collect_process_carbon") and lab.inventory["oxygen_gas"] == 1, "The gas station clears byproduct storage and returns material to the mill")
	var plate := int(construction.materials["steel_plate"])
	construction.materials["steel_plate"] = Construction.MAX_STOCK
	_check(not construction.receive_industrial_product(lab, "rolled_iron") and lab.inventory["rolled_iron"] == 1, "A full building warehouse preserves the finished iron in industrial stock")
	construction.materials["steel_plate"] = plate
	_check(construction.receive_industrial_product(lab, "rolled_iron") and construction.materials["steel_plate"] == plate + 2, "Rolling yields usable steel plates for the construction ledger")

	_check(lab.deposit("oilseed_feedstock", 1) and lab.execute("hand_crank") and lab.execute("press_plant_oil"), "Farm feedstock becomes oil and a useful agricultural residue")
	_check(lab.execute("clarify_plant_oil") and lab.execute("blend_fiber_binder"), "The organic chain separates and blends a usable binder")
	_check(construction.receive_industrial_product(lab, "fiber_binder") and construction.materials["sealant"] == 2 and lab.inventory["press_cake"] == 1, "Organic binder makes ship sealant while keeping the original press cake for the farm")
	var loaded := Industry.new()
	_check(loaded.restore(JSON.parse_string(JSON.stringify(lab.snapshot()))) and loaded.snapshot() == lab.snapshot(),
		"Industrial materials and installed automation survive save and restore")
	_check(lab.mass_balance_closed() and lab.energy_balance_closed(), "All three production paths close the atom and energy ledgers")


func _atoms_for(items: Dictionary) -> Dictionary:
	var total := {}
	for id: String in items:
		var formula := Catalog.formula(id)
		for atom: String in formula:
			total[atom] = int(total.get(atom, 0)) + int(formula[atom]) * int(items[id])
	return total


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
