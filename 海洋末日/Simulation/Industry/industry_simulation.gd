extends RefCounted

const Catalog = preload("res://Data/Industry/industry_catalog.gd")
const Elements = preload("res://Data/Industry/element_catalog.gd")

const ENERGY_CAPACITY := {"human": 21, "steam": 80, "electric": 90, "heat": 32}
const INVENTORY_CAPACITY := {
	"seawater": 60, "freshwater": 40, "brine": 32, "salt_solution": 20,
	"carbonated_water": 20, "steam": 20, "ice": 24, "carbon_dioxide": 24,
	"service_water": 24, "high_brine": 18, "wash_slurry": 16, "carbonated_process_water": 12,
	"plant_oil": 24, "clarified_plant_oil": 18, "sugar_mash": 16, "lactic_broth": 16, "neutralized_broth": 16,
	"reactor_coolant": 16, "reactor_coolant_return": 8, "ore_tailings": 14,
	"oxygen_reference": 4, "carbon_reference": 4, "tracer_water": 8, "tracer_slurry": 8,
	"tracer_sugar_mash": 8, "tracer_lactic_broth": 8,
	"raw_air": 24, "oxygen_gas": 32, "nitrogen_gas": 48, "inert_air": 16, "argon_gas": 16,
	"return_air": 24, "scrubber_solution": 12, "compressed_oxygen": 16, "compressed_nitrogen": 20,
}
const STEAM_WORKING_LIMIT_BAR := 8.0
const EXTRACTOR_ORDERS := ["extract_nutrients", "concentrate_brine", "recover_high_brine", "recover_salt", "filter_wash_slurry"]
const AUTOMATION_TARGETS := {
	"hand_crank": ["energy", "human"],
	"hand_generator": ["energy", "electric"],
	"reactor": ["energy", "electric"],
	"run_sealed_reactor": ["energy", "electric"],
	"make_reactor_coolant": ["inventory", "reactor_coolant"],
	"cool_reactor_return": ["inventory", "reactor_coolant"],
	"recover_reactor_heat": ["energy", "heat"],
	"certify_spent_modules": ["inventory", "sealed_charge"],
	"sample": ["inventory", "seawater"],
	"desalination": ["inventory", "freshwater"],
	"distillation": ["inventory", "freshwater"],
	"boiler": ["energy", "steam"],
	"heat_boiler": ["energy", "steam"],
	"turbine": ["energy", "electric"],
	"steam_heat_recovery": ["energy", "heat"],
	"heating": ["energy", "heat"],
	"recover_salt": ["inventory", "salt"],
	"concentrate_brine": ["inventory", "service_water"],
	"recover_high_brine": ["inventory", "salt"],
	"polish_service_water": ["inventory", "freshwater"],
	"filter_wash_slurry": ["inventory", "service_water"],
	"collect_nutrient_silt": ["inventory", "nutrient_silt"],
	"extract_nutrients": ["inventory", "mineral_fertilizer"],
	"prepare_topsoil": ["inventory", "topsoil"],
	"blend_fertile_soil": ["inventory", "fertile_soil_mix"],
	"make_glass": ["inventory", "glass"],
	"wash_iron_ore": ["inventory", "ore_concentrate"],
	"smelt_iron_concentrate": ["inventory", "rolled_iron"],
	"reclaim_ore_tailings": ["inventory", "service_water"],
	"collect_process_carbon": ["inventory", "C"],
	"press_plant_oil": ["inventory", "plant_oil"],
	"clarify_plant_oil": ["inventory", "clarified_plant_oil"],
	"blend_fiber_binder": ["inventory", "fiber_binder"],
	"mash_starch": ["inventory", "sugar_mash"],
	"lactic_fermentation": ["inventory", "lactic_broth"],
	"make_starch_polymer": ["inventory", "starch_polymer"],
	"collect_air": ["inventory", "raw_air"],
	"separate_air": ["inventory", "oxygen_gas"],
	"separate_argon": ["inventory", "argon_gas"],
	"release_oxygen": ["inventory", "oxygen_gas"],
	"compress_oxygen": ["inventory", "compressed_oxygen"],
	"scrub_return_air": ["inventory", "nitrogen_gas"],
	"regenerate_scrubber": ["inventory", "service_water"],
}
const DEFAULT_AUTOMATION := {
	"hand_crank": {"low": 5, "high": 14},
	"hand_generator": {"low": 4, "high": 15},
	"sample": {"low": 3, "high": 9},
	"desalination": {"low": 4, "high": 12},
}
const READY_TICK_HAND_CRANK := 9
const AUTO_INTERVAL := 7
const DEFAULT_PRIORITY := 3
const MAX_PRIORITY := 5

var inventory: Dictionary = {}
var energy := {"human": 0, "steam": 0, "electric": 23, "heat": 0}
var automatic := false
var automation_rules: Dictionary = DEFAULT_AUTOMATION.duplicate(true)
var automatic_active: Dictionary = {}
var automation_history: Dictionary = {}
var recipe_history: Dictionary = {}
var analyzed_elements: Dictionary = {}
var isotope_assays: Dictionary = {}
var organic_supplies_recovered := false
var analysis_points := 0
var energy_supplied := 23
var energy_lost := 0
var electric_delivered := 0
var batches := 0
var status := "工业工位就绪。可以启动锅炉、膜法淡化或光谱仪。"
var ambient_c := 21.0
var calorimeter_c: float:
	get:
		return ambient_c + float(energy["heat"]) * 4.0

var _last_tick := 0
var installed_automation := {}
var require_installed_automation := false
var _crank_ready_at := 0
var _baseline_atoms: Dictionary = {}
var _external_atoms: Dictionary = {}
var _exported_atoms: Dictionary = {}
var _furnished := true


func _init(furnished := true) -> void:
	_furnished = furnished
	for element: Dictionary in Elements.entries():
		inventory[element["symbol"]] = 1 if furnished else 0
	for key in Catalog.MATERIALS:
		inventory[key] = 0
	if furnished:
		inventory.merge({
			"Fe": 8, "O": 15, "Cu": 10, "Zn": 6, "C": 5,
			"seawater": 16, "freshwater": 6, "salt": 4, "silica": 8,
			"gypsum": 4, "carbon_dioxide": 4, "sealed_charge": 4,
			"shore_grit": 6, "salvage_mix": 6, "chromatic_rubble": 4, "limestone": 4,
		}, true)
	else:
		energy["electric"] = 0
		energy_supplied = 0
	_baseline_atoms = atom_inventory()


static func element_catalog() -> Array[Dictionary]:
	return Elements.entries()


static func recipe_catalog() -> Dictionary:
	return Catalog.RECIPES.duplicate(true)


static func item_name(item_id: String) -> String:
	return Catalog.item_name(item_id)


static func item_tags(item_id: String) -> Array:
	return Catalog.item_tags(item_id)


func inventory_capacity(item_id: String) -> int:
	return INVENTORY_CAPACITY.get(item_id, 100)


func set_ambient_temperature(celsius: float) -> void:
	if is_finite(celsius):
		ambient_c = clampf(celsius, -45.0, 50.0)


func liquid_temperature(item_id: String) -> float:
	if item_id == "steam":
		return maxf(100.0, calorimeter_c)
	if item_id == "ice":
		return minf(0.0, ambient_c)
	if item_id == "reactor_coolant_return":
		return ambient_c + 34.0
	return ambient_c


func liquid_salinity(item_id: String) -> float:
	return Catalog.salinity_ppt(item_id)


func steam_pressure_bar() -> float:
	return _steam_pressure(int(inventory["steam"]))


func material_properties(item_id: String) -> Dictionary:
	if not inventory.has(item_id):
		return {}
	var phase := Catalog.phase(item_id)
	return {
		"phase": phase,
		"amount": int(inventory[item_id]),
		"capacity": inventory_capacity(item_id),
		"temperature_c": liquid_temperature(item_id),
		"salinity_ppt": liquid_salinity(item_id),
		"pressure_bar": gas_pressure_bar(item_id) if phase == "gas" else 1.0,
		"formula": Catalog.formula(item_id).duplicate(),
		"composition_percent": Catalog.gas_composition(item_id),
	}


func gas_pressure_bar(item_id: String) -> float:
	if item_id == "steam":
		return steam_pressure_bar()
	if Catalog.phase(item_id) != "gas":
		return 0.0
	var design_pressure := 8.0 if Catalog.item_tags(item_id).has("compressed") else 1.4
	var fill := float(inventory.get(item_id, 0)) / inventory_capacity(item_id)
	return design_pressure * fill * (ambient_c + 273.15) / 293.15


func isotope_summary() -> String:
	var lines := PackedStringArray(["示踪增量（已扣除背景）"])
	for assay: String in Catalog.ISOTOPE_ASSAYS:
		var details: Dictionary = Catalog.ISOTOPE_ASSAYS[assay]
		var value := "未检测"
		if isotope_assays.has(assay):
			value = "%.2f%%" % (Catalog.isotope_fraction(details["item"], details["isotope"]) * 100.0)
		lines.append("%s · %s" % [details["label"], value])
	return "\n".join(lines)


func deposit(item_id: String, amount: int) -> bool:
	if not inventory.has(item_id) or item_id == "steam" or amount <= 0 or int(inventory[item_id]) + amount > inventory_capacity(item_id):
		return false
	inventory[item_id] += amount
	_accumulate_atoms(_external_atoms, {item_id: amount})
	return true


func withdraw(item_id: String, amount: int) -> bool:
	if not inventory.has(item_id) or item_id == "steam" or amount <= 0 or int(inventory[item_id]) < amount:
		return false
	inventory[item_id] -= amount
	_accumulate_atoms(_exported_atoms, {item_id: amount})
	return true


func exchange_with_settlement(inputs: Dictionary, outputs: Dictionary = {}) -> bool:
	for material in inputs:
		if not inventory.has(material) or material == "steam" or not _valid_count(inputs[material]) or int(inputs[material]) <= 0 or int(inventory[material]) < int(inputs[material]):
			return false
	for material in outputs:
		if not inventory.has(material) or material == "steam" or not _valid_count(outputs[material]) or int(outputs[material]) <= 0:
			return false
		if int(inventory[material]) - int(inputs.get(material, 0)) + int(outputs[material]) > inventory_capacity(material):
			return false
	_apply_delta(inventory, inputs, -1)
	_apply_delta(inventory, outputs, 1)
	_accumulate_atoms(_exported_atoms, inputs)
	_accumulate_atoms(_external_atoms, outputs)
	return true


func execute_extractor(action: String) -> bool:
	if action not in EXTRACTOR_ORDERS:
		status = "提取器不支持这项工序。"
		return false
	return execute(action)


func supply_electric_load(amount: int) -> bool:
	if amount <= 0 or int(energy["electric"]) < amount:
		return false
	energy["electric"] -= amount
	electric_delivered += amount
	return true


func accept_electric_generation(amount: int) -> bool:
	if amount <= 0 or int(energy["electric"]) + amount > ENERGY_CAPACITY["electric"]:
		return false
	energy["electric"] += amount
	energy_supplied += amount
	return true


func consume_heat(amount: int) -> bool:
	if amount <= 0 or int(energy["heat"]) < amount:
		return false
	energy["heat"] -= amount
	energy_lost += amount
	return true


var last_recipe_id := ""


func execute(action: String) -> bool:
	if action == "catalog_sample":
		for entry: Dictionary in Elements.entries():
			var symbol: String = entry["symbol"]
			if int(inventory[symbol]) > 0 and not analyzed_elements.has(symbol):
				return archive_element(symbol)
		status = "当前库藏元素已全部归档。"
		return false
	return _execute_recipe(action, true)


func archive_element(symbol: String) -> bool:
	if Elements.by_symbol(symbol).is_empty() or int(inventory.get(symbol, 0)) <= 0:
		status = "仓内没有该元素的样品。"
		return false
	if analyzed_elements.has(symbol):
		status = "%s的光谱已经归档。" % item_name(symbol)
		return false
	if int(energy["electric"]) < 1:
		status = "光谱仪缺少 1 单位电能。"
		return false
	energy["electric"] -= 1
	energy_lost += 1
	analyzed_elements[symbol] = true
	analysis_points += 1
	status = "%s已归档。仪器校准次数 +1。" % item_name(symbol)
	return true


func _execute_recipe(action: String, announce: bool) -> bool:
	if not Catalog.RECIPES.has(action):
		if announce:
			status = "没有该工业工序。"
		return false
	var definition: Dictionary = Catalog.RECIPES[action]
	var reason := _failure_reason(action, definition)
	if not reason.is_empty():
		if announce:
			status = reason
		return false
	_apply_delta(inventory, definition["input"], -1)
	_apply_delta(inventory, definition["output"], 1)
	_apply_delta(energy, definition["energy_in"], -1)
	_apply_delta(energy, definition["energy_out"], 1)
	var input_energy := _sum(definition["energy_in"])
	var output_energy := _sum(definition["energy_out"])
	if definition.get("source", false):
		energy_supplied += output_energy
	else:
		energy_lost += input_energy - output_energy
	if definition.get("external", false):
		_accumulate_atoms(_external_atoms, definition["output"])
	if definition.get("export", false):
		_accumulate_atoms(_exported_atoms, definition["input"])
	if definition.get("once", false):
		organic_supplies_recovered = true
	var assay: String = definition.get("assay", "")
	if not assay.is_empty():
		isotope_assays[assay] = true
	if action == "hand_crank":
		_crank_ready_at = _last_tick + READY_TICK_HAND_CRANK
	last_recipe_id = action
	batches += 1
	recipe_history[action] = int(recipe_history.get(action, 0)) + 1
	var products := PackedStringArray()
	for id: String in definition["output"]:
		products.append("%s +%d" % [item_name(id), definition["output"][id]])
	status = "%s完成。%s" % [definition["name"], "  ".join(products)]
	return true


func failure_reason(action: String) -> String:
	if not Catalog.RECIPES.has(action):
		return "没有该工业工序。"
	return _failure_reason(action, Catalog.RECIPES[action])


func _failure_reason(action: String, definition: Dictionary) -> String:
	if action == "hand_crank" and _last_tick < _crank_ready_at:
		return "轮班尚未恢复。"
	if definition.get("once", false) and organic_supplies_recovered:
		return "回收原料箱已经开封。"
	var calibration_required: int = definition.get("min_analysis", 0)
	if analysis_points < calibration_required:
		return "光谱分拣需要归档 %d 种元素，当前已归档 %d 种。" % [calibration_required, analysis_points]
	if calorimeter_c < definition.get("min_temperature", -45.0):
		return "蓄热槽温度不足。"
	if calorimeter_c > definition.get("max_temperature", INF):
		return "蓄热槽温度超过工序上限。"
	var minimum_pressure: float = definition.get("min_steam_pressure", 0.0)
	if steam_pressure_bar() < minimum_pressure:
		return "蒸汽总管压力不足，需要至少 %.1f bar。" % minimum_pressure
	var steam_after := int(inventory["steam"]) - int(definition["input"].get("steam", 0)) + int(definition["output"].get("steam", 0))
	var heat_after := int(energy["heat"]) - int(definition["energy_in"].get("heat", 0)) + int(definition["energy_out"].get("heat", 0))
	var pressure_after := _steam_pressure(steam_after, heat_after)
	if pressure_after > STEAM_WORKING_LIMIT_BAR + 0.001 and pressure_after > steam_pressure_bar() + 0.001:
		return "蒸汽总管将超过 %.1f bar 的工作压力。" % STEAM_WORKING_LIMIT_BAR
	var missing := _first_missing(inventory, definition["input"])
	if not missing.is_empty():
		return "%s库存不足。" % item_name(missing)
	missing = _first_missing(energy, definition["energy_in"])
	if not missing.is_empty():
		return "%s不足。" % _energy_name(missing)
	for id: String in definition["output"]:
		if int(inventory[id]) - int(definition["input"].get(id, 0)) + int(definition["output"][id]) > inventory_capacity(id):
			return "%s容器已满。" % item_name(id)
	for id: String in definition["energy_out"]:
		if int(energy[id]) - int(definition["energy_in"].get(id, 0)) + int(definition["energy_out"][id]) > int(ENERGY_CAPACITY[id]):
			return "%s储备已满。" % _energy_name(id)
	return ""


func _steam_pressure(packets: int, heat: int = -1) -> float:
	# Normalize the game's packet size to the fixed-volume header.
	var temperature := liquid_temperature("steam") if heat < 0 else maxf(100.0, ambient_c + float(heat) * 4.0)
	var temperature_factor := (temperature + 273.15) / 373.15
	return float(packets) * 0.62 * temperature_factor


func set_automation(enabled: bool) -> void:
	automatic = enabled
	if not automatic:
		automatic_active.clear()


func set_automation_target(action: String, target: int) -> bool:
	return set_automation_band(action, maxi(0, target - maxi(1, int(target / 3.0))), target)


func set_automation_band(action: String, low: int, high: int) -> bool:
	if not AUTOMATION_TARGETS.has(action):
		return false
	var target: Array = AUTOMATION_TARGETS[action]
	var capacity: int = ENERGY_CAPACITY[target[1]] if target[0] == "energy" else inventory_capacity(target[1])
	if low < 0 or high <= low or high > capacity:
		return false
	var rule: Dictionary = automation_rules.get(action, {})
	rule["low"] = low
	rule["high"] = high
	automation_rules[action] = rule
	automatic_active.erase(action)
	status = "%s的自动投产区间已保存。" % Catalog.RECIPES[action]["name"]
	return true


func set_automation_dispatch(action: String, enabled: bool, priority: int, electric_reserve: int) -> bool:
	if not AUTOMATION_TARGETS.has(action) or priority < 1 or priority > MAX_PRIORITY or electric_reserve < 0 or electric_reserve > ENERGY_CAPACITY["electric"]:
		status = "请选择有效的工序、优先级和电力保留值。"
		return false
	if not automation_rules.has(action) and not set_automation_band(action, 2, mini(_automation_capacity(action), 8)):
		return false
	var rule: Dictionary = automation_rules[action]
	rule["enabled"] = enabled
	rule["priority"] = priority
	rule["electric_reserve"] = electric_reserve
	if not enabled:
		automatic_active.erase(action)
	status = "%s的调度已保存。" % Catalog.RECIPES[action]["name"]
	return true


func clear_automation_rule(action: String) -> bool:
	if not automation_rules.erase(action):
		status = "此工序还没有自动投产规则。"
		return false
	automatic_active.erase(action)
	status = "%s的自动投产规则已撤销。" % Catalog.RECIPES[action]["name"]
	return true


func automation_state(action: String) -> Dictionary:
	var rule: Dictionary = automation_rules.get(action, {})
	var history: Dictionary = automation_history.get(action, {})
	var result := {
		"state": "unconfigured", "reason": "尚未设置自动投产规则。",
		"amount": _automation_amount(action) if AUTOMATION_TARGETS.has(action) else 0,
		"low": rule.get("low", 2), "high": rule.get("high", 8),
		"enabled": rule.get("enabled", true),
		"priority": rule.get("priority", DEFAULT_PRIORITY),
		"electric_reserve": rule.get("electric_reserve", 0),
		"batches": history.get("batches", 0),
	}
	if rule.is_empty():
		return result
	if not automatic or not result["enabled"]:
		result["state"] = "off"
		result["reason"] = "全局自动化已暂停。" if not automatic else "此工序已暂停。"
	elif int(result["amount"]) >= int(result["high"]):
		result["state"] = "waiting"
		result["reason"] = "目标库存已达到上限。"
	elif int(result["amount"]) > int(result["low"]) and not automatic_active.has(action):
		result["state"] = "waiting"
		result["reason"] = "目标库存尚未降到启动线。"
	else:
		var obstacle := _automation_failure(action, rule)
		if not obstacle.is_empty():
			result["state"] = "blocked"
			result["reason"] = obstacle
		elif int(history.get("tick", -AUTO_INTERVAL)) > _last_tick - AUTO_INTERVAL:
			result["state"] = "running"
			result["reason"] = "上一轮已完成一个批次。"
		else:
			result["state"] = "ready"
			result["reason"] = "等待下一轮自动投产。"
	return result


func step(tick: int) -> void:
	if tick <= _last_tick:
		return
	_last_tick = tick
	if not automatic or tick % AUTO_INTERVAL != 0:
		return
	var waiting: Array[String] = []
	for action: String in AUTOMATION_TARGETS:
		if require_installed_automation and not installed_automation.has(action):
			continue
		if automation_rules.has(action) and automation_rules[action].get("enabled", true):
			waiting.append(action)
	waiting.sort_custom(_has_dispatch_priority)
	for action: String in waiting:
		var rule: Dictionary = automation_rules[action]
		var amount := _automation_amount(action)
		if amount <= int(rule["low"]):
			automatic_active[action] = true
		if amount >= int(rule["high"]):
			automatic_active.erase(action)
		if not automatic_active.has(action) or not _automation_failure(action, rule).is_empty():
			continue
		if _execute_recipe(action, false):
			var completed := int(automation_history.get(action, {}).get("batches", 0)) + 1
			automation_history[action] = {"batches": completed, "tick": tick}
			if _automation_amount(action) >= int(rule["high"]):
				automatic_active.erase(action)


func _has_dispatch_priority(first: String, second: String) -> bool:
	var first_priority: int = automation_rules[first].get("priority", DEFAULT_PRIORITY)
	var second_priority: int = automation_rules[second].get("priority", DEFAULT_PRIORITY)
	if first_priority != second_priority:
		return first_priority > second_priority
	return AUTOMATION_TARGETS.keys().find(first) < AUTOMATION_TARGETS.keys().find(second)


func _automation_failure(action: String, rule: Dictionary) -> String:
	var restriction := failure_reason(action)
	if not restriction.is_empty():
		return restriction
	var recipe: Dictionary = Catalog.RECIPES[action]
	var required_electricity := int(recipe["energy_in"].get("electric", 0))
	var remaining_electricity := int(energy["electric"]) - required_electricity + int(recipe["energy_out"].get("electric", 0))
	var reserve: int = rule.get("electric_reserve", 0)
	if required_electricity > 0 and remaining_electricity < reserve:
		return "投产会使电力低于保留线 %d。" % reserve
	return ""


func _automation_amount(action: String) -> int:
	var target: Array = AUTOMATION_TARGETS[action]
	var stock: Dictionary = energy if target[0] == "energy" else inventory
	return stock[target[1]]


func _automation_capacity(action: String) -> int:
	var target: Array = AUTOMATION_TARGETS[action]
	return ENERGY_CAPACITY[target[1]] if target[0] == "energy" else inventory_capacity(target[1])


func atom_inventory() -> Dictionary:
	var atoms := {}
	_accumulate_atoms(atoms, inventory)
	return atoms


func mass_balance_closed() -> bool:
	var initial := _baseline_atoms.duplicate()
	_apply_delta(initial, _external_atoms, 1)
	var actual := atom_inventory()
	_apply_delta(actual, _exported_atoms, 1)
	return _same_amounts(initial, actual)


func energy_balance_closed() -> bool:
	return _sum(energy) + energy_lost + electric_delivered == energy_supplied and int(energy["steam"]) == int(inventory["steam"]) * 4


func snapshot() -> Dictionary:
	return {
		"inventory": inventory.duplicate(), "energy": energy.duplicate(),
		"automatic": automatic, "automation_rules": automation_rules.duplicate(true),
		"automatic_active": automatic_active.keys(),
		"automation_history": automation_history.duplicate(true),
		"recipe_history": recipe_history.duplicate(),
		"analyzed_elements": analyzed_elements.keys(), "analysis_points": analysis_points,
		"isotope_assays": isotope_assays.keys(), "organic_supplies_recovered": organic_supplies_recovered,
		"energy_supplied": energy_supplied, "energy_lost": energy_lost, "batches": batches,
		"electric_delivered": electric_delivered,
		"ambient_c": ambient_c, "tick": _last_tick, "crank_ready": _crank_ready_at,
		"external_atoms": _external_atoms.duplicate(), "exported_atoms": _exported_atoms.duplicate(),
	}


func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return true
	var candidate := get_script().new(_furnished) as RefCounted
	if not candidate._load_snapshot(data) or not candidate.mass_balance_closed() or not candidate.energy_balance_closed():
		return false
	_copy_valid_snapshot(candidate)
	return true


func _load_snapshot(data: Dictionary) -> bool:
	for counter: String in ["analysis_points", "energy_supplied", "energy_lost", "batches", "tick", "crank_ready"]:
		if not _valid_count(data.get(counter)):
			return false
	if not _valid_count(data.get("electric_delivered", 0)):
		return false
	var saved_ambient: Variant = data.get("ambient_c")
	if not (saved_ambient is int or saved_ambient is float) or not is_finite(saved_ambient) or saved_ambient < -45.0 or saved_ambient > 50.0:
		return false
	if not data.get("automatic") is bool:
		return false
	if not _read_stock(data.get("inventory"), inventory, INVENTORY_CAPACITY, 100):
		return false
	if not _read_stock(data.get("energy"), energy, ENERGY_CAPACITY, 0):
		return false
	var atom_template := {}
	for element: Dictionary in Elements.entries():
		atom_template[element["symbol"]] = 0
	for isotope: String in Catalog.ISOTOPE_ELEMENTS:
		atom_template[isotope] = 0
	if not _read_atom_movements(data.get("external_atoms"), _external_atoms, atom_template):
		return false
	if not _read_atom_movements(data.get("exported_atoms"), _exported_atoms, atom_template):
		return false
	if not _read_automation(data.get("automation_rules"), data.get("automatic_active")):
		return false
	if not _read_dispatch_history(data.get("automation_history", {}), int(data["tick"]), int(data["batches"])):
		return false
	var history: Variant = data.get("recipe_history", {})
	if not history is Dictionary:
		return false
	var known_batches := 0
	for action: Variant in history:
		var count: Variant = history[action]
		if not Catalog.RECIPES.has(action) or not _valid_count(count) or int(count) < 1:
			return false
		known_batches += int(count)
		recipe_history[action] = int(count)
	if known_batches > int(data["batches"]):
		return false
	for action: String in automation_history:
		recipe_history[action] = maxi(int(recipe_history.get(action, 0)), int(automation_history[action]["batches"]))
	if not data.get("analyzed_elements") is Array:
		return false
	for symbol: Variant in data["analyzed_elements"]:
		if not symbol is String or Elements.by_symbol(symbol).is_empty() or analyzed_elements.has(symbol):
			return false
		analyzed_elements[symbol] = true
	if int(data["analysis_points"]) != analyzed_elements.size():
		return false
	var saved_assays: Variant = data.get("isotope_assays", [])
	var saved_crate: Variant = data.get("organic_supplies_recovered", false)
	if not saved_assays is Array or not saved_crate is bool:
		return false
	for assay: Variant in saved_assays:
		if not assay is String or not Catalog.ISOTOPE_ASSAYS.has(assay) or isotope_assays.has(assay):
			return false
		isotope_assays[assay] = true
	organic_supplies_recovered = saved_crate
	analysis_points = int(data["analysis_points"])
	energy_supplied = int(data["energy_supplied"])
	energy_lost = int(data["energy_lost"])
	electric_delivered = int(data.get("electric_delivered", 0))
	batches = int(data["batches"])
	_last_tick = int(data["tick"])
	_crank_ready_at = int(data["crank_ready"])
	ambient_c = float(saved_ambient)
	automatic = data["automatic"]
	return true


func _copy_valid_snapshot(candidate: RefCounted) -> void:
	inventory = candidate.inventory
	energy = candidate.energy
	automatic = candidate.automatic
	automation_rules = candidate.automation_rules
	automatic_active = candidate.automatic_active
	automation_history = candidate.automation_history
	recipe_history = candidate.recipe_history
	analyzed_elements = candidate.analyzed_elements
	isotope_assays = candidate.isotope_assays
	organic_supplies_recovered = candidate.organic_supplies_recovered
	analysis_points = candidate.analysis_points
	energy_supplied = candidate.energy_supplied
	energy_lost = candidate.energy_lost
	electric_delivered = candidate.electric_delivered
	batches = candidate.batches
	ambient_c = candidate.ambient_c
	_last_tick = candidate._last_tick
	_crank_ready_at = candidate._crank_ready_at
	_external_atoms = candidate._external_atoms
	_exported_atoms = candidate._exported_atoms
	status = "已恢复工业工位和仓库账本。"


func _read_stock(payload: Variant, target: Dictionary, caps: Dictionary, default_cap: int) -> bool:
	if not payload is Dictionary:
		return false
	for id: Variant in payload:
		if not target.has(id) or not _valid_count(payload[id]) or float(payload[id]) > int(caps.get(id, default_cap)):
			return false
	for id in target:
		if not payload.has(id):
			if default_cap == 0 or int(target[id]) != 0:
				return false
			continue
		target[id] = int(payload[id])
	return true


func _read_atom_movements(payload: Variant, target: Dictionary, symbols: Dictionary) -> bool:
	if not payload is Dictionary:
		return false
	for symbol: Variant in payload:
		if not symbols.has(symbol) or not _valid_count(payload[symbol]):
			return false
		target[symbol] = int(payload[symbol])
	return true


func _read_automation(saved_rules: Variant, saved_active: Variant) -> bool:
	if not saved_rules is Dictionary or not saved_active is Array:
		return false
	automation_rules.clear()
	for action: Variant in saved_rules:
		var rule: Variant = saved_rules[action]
		if not action is String or not rule is Dictionary or not _valid_count(rule.get("low")) or not _valid_count(rule.get("high")):
			return false
		if not set_automation_band(action, int(rule["low"]), int(rule["high"])):
			return false
		if rule.has("enabled") or rule.has("priority") or rule.has("electric_reserve"):
			if not rule.get("enabled") is bool or not _valid_count(rule.get("priority")) or not _valid_count(rule.get("electric_reserve")):
				return false
			if not set_automation_dispatch(action, rule["enabled"], int(rule["priority"]), int(rule["electric_reserve"])):
				return false
	for action: Variant in saved_active:
		if not automation_rules.has(action) or not automation_rules[action].get("enabled", true):
			return false
		automatic_active[action] = true
	return true


func _read_dispatch_history(payload: Variant, saved_tick: int, total_batches: int) -> bool:
	if not payload is Dictionary:
		return false
	var dispatched := 0
	for action: Variant in payload:
		var item: Variant = payload[action]
		if not AUTOMATION_TARGETS.has(action) or not item is Dictionary or not _valid_count(item.get("batches")) or not _valid_count(item.get("tick")):
			return false
		var tick := int(item["tick"])
		var count := int(item["batches"])
		if tick == 0 or tick > saved_tick or tick % AUTO_INTERVAL != 0 or count == 0:
			return false
		dispatched += count
		automation_history[action] = {"batches": count, "tick": tick}
	return dispatched <= total_batches


static func _valid_count(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and value <= 2147483647 and value == floor(value)


static func _apply_delta(target: Dictionary, delta: Dictionary, signed_amount: int) -> void:
	for id in delta:
		target[id] = int(target.get(id, 0)) + int(delta[id]) * signed_amount


static func _first_missing(bank: Dictionary, required: Dictionary) -> String:
	for id: String in required:
		if int(bank.get(id, 0)) < int(required[id]):
			return id
	return ""


static func _sum(entries: Dictionary) -> int:
	var total := 0
	for count: int in entries.values():
		total += count
	return total


static func _same_amounts(first: Dictionary, second: Dictionary) -> bool:
	for id in first:
		if first[id] != second.get(id, 0):
			return false
	for id in second:
		if second[id] != first.get(id, 0):
			return false
	return true


static func _accumulate_atoms(target: Dictionary, stock: Dictionary) -> void:
	for id: String in stock:
		if int(stock[id]) == 0:
			continue
		var formula := Catalog.formula(id)
		for atom: String in formula:
			target[atom] = int(target.get(atom, 0)) + int(stock[id]) * int(formula[atom])


static func _energy_name(id: String) -> String:
	return {"human": "轴功", "steam": "汽能", "electric": "电能", "heat": "蓄热"}.get(id, id)
