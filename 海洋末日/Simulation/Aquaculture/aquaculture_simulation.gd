extends RefCounted
## Resource use and growth advance on the simulation clock.

const Catalog = preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const AnimalIndustry = preload("res://Simulation/Aquaculture/animal_industry.gd")
const SAVE_VERSION := 5
const CYCLE_TICKS := 60
const TICKS_PER_DAY := 14400
const MAX_STOCK := 60
const MAX_RATIONS_PER_ANIMAL := 6
const MIN_WATER_QUALITY := 45
const GENERATOR_WELLBEING := 65
const EEL_POWER := 4
const EEL_WATER_CHANGE_LITERS := 3
const FACILITY_TYPES := ["fishing", "fish_pen", "eel_tank", "shrimp_pen", "seaweed_rack", "galley"]

var inventory: Dictionary = Catalog.STOCK.duplicate()
var animal_industry := AnimalIndustry.new()
var pens: Dictionary:
	get:
		if not _uses_installations:
			return _legacy_pens
		var first_pens: Dictionary = {}
		for species_id: String in Catalog.PENS:
			first_pens[species_id] = pen_state(species_id)
		return first_pens
var facilities: Dictionary = {}
var catches_ready_at: Dictionary = {}
var unrouted_catch: Dictionary = {}
var fishing_ready_at: Dictionary = {}
var fishing_daily_total: Dictionary = {}
var landed_total := 0
var generator_on: bool:
	get:
		return bool(pen_state("eel").get("generator_on", false))
var electric_generated := 0
var water_temperature_c := 18.0
var rough_seas := false
var status := "先捕捞鱼苗和鳀鱼，再将它们带到已建造的养殖设施。"

var _last_tick := 0
var _requires_fishing_gear := false
var _fishing_day := 0
var _legacy_pens: Dictionary = {}
var _installed_pens: Dictionary = {}
var _uses_installations := false
var _pen_installations: Dictionary = {}


func _init() -> void:
	for dish: String in Catalog.RECIPES:
		inventory[dish] = 0
	for species_id: String in Catalog.PENS:
		_legacy_pens[species_id] = _empty_pen()
	for kind: String in FACILITY_TYPES:
		facilities[kind] = 0


func set_facilities(counts: Dictionary) -> void:
	_requires_fishing_gear = counts.has("fishing")
	for kind: String in FACILITY_TYPES:
		facilities[kind] = clampi(int(counts.get(kind, 0)), 0, MAX_STOCK)


func set_pen_installations(instances: Dictionary) -> void:
	if _uses_installations and instances == _pen_installations:
		return
	_uses_installations = true
	_pen_installations = instances.duplicate()
	for instance_id: int in _ordered_installations():
		var species_id: String = _pen_installations[instance_id]
		if not Catalog.PENS.has(species_id) or instance_id <= 0 or _installed_pens.has(instance_id):
			continue
		_installed_pens[instance_id] = {"species": species_id, "state": _migrate_pen(species_id)}


func pen_state(species_id: String, instance_id: int = 0) -> Dictionary:
	var species := "mackerel" if species_id == "fish" else species_id
	if not _uses_installations:
		return _legacy_pens.get(species, {}) if instance_id == 0 else {}
	if instance_id > 0:
		var record: Dictionary = _installed_pens.get(instance_id, {})
		if _pen_installations.get(instance_id) != species or record.get("species") != species:
			return {}
		return record["state"]
	for id: int in _ordered_installations():
		if _pen_installations[id] == species:
			return pen_state(species, id)
	return {}


func total_stocked(species_id: String) -> int:
	if not _uses_installations:
		return int(pen_state(species_id).get("count", 0))
	var total := 0
	for id: int in _pen_installations:
		total += int(pen_state(species_id, id).get("count", 0))
	return total


func _ordered_installations() -> Array:
	var sorted := _pen_installations.keys()
	sorted.sort()
	return sorted


func _migrate_pen(species_id: String) -> Dictionary:
	var pending: Dictionary = _legacy_pens[species_id]
	var count := int(pending["count"])
	var accepted := mini(count, int(Catalog.PENS[species_id]["capacity"]))
	var placed := pending.duplicate()
	if accepted == count:
		_legacy_pens[species_id] = _empty_pen()
		return placed
	@warning_ignore("integer_division")
	var rations := int(pending["rations"]) * accepted / count
	placed["count"] = accepted
	placed["rations"] = rations
	pending["count"] = count - accepted
	pending["rations"] -= rations
	return placed


func action_hint(id: String) -> String:
	var definition: Dictionary = Catalog.ACTIONS.get(id, {})
	return definition.get("hint", "")


func animal_device_action(device_id: String, command: String, tick: int, industry, _settlement, instance_id: int = 0) -> bool:
	var succeeded := animal_industry.action(device_id, command, tick, industry, inventory, instance_id)
	status = animal_industry.status
	return succeeded


func animal_device_status(device_id: String, tick: int, instance_id: int = 0) -> String:
	return animal_industry.station_status(device_id, tick, instance_id)


func pantry_summary(settlement_stock: Dictionary = {}) -> String:
	var lines := PackedStringArray()
	var catch_lines := PackedStringArray()
	for target: String in Catalog.FISHING_TARGETS:
		if int(unrouted_catch.get(target, 0)) > 0:
			catch_lines.append("%s ×%d" % [Catalog.FISHING_TARGETS[target]["name"], unrouted_catch[target]])
	if not catch_lines.is_empty():
		lines.append("待分配鱼获 · " + "、".join(catch_lines))
	var bait := _stock_summary(["anchovy"], inventory, Catalog.ITEM_NAMES)
	var juveniles := _stock_summary(["mackerel_juvenile", "eel_juvenile", "shrimp_juvenile", "seaweed_seed"], inventory, Catalog.ITEM_NAMES)
	var ingredients := _stock_summary(["mackerel", "shrimp", "seaweed", "greens", "potato", "grain", "mushroom"], settlement_stock.merged(inventory), Catalog.ITEM_NAMES)
	if not bait.is_empty():
		lines.append("捕捞与饲料 · " + bait)
	if not juveniles.is_empty():
		lines.append("苗种 · " + juveniles)
	if not ingredients.is_empty():
		lines.append("鲜货与农产 · " + ingredients)
	return "食材和苗种仓为空。" if lines.is_empty() else "\n".join(lines)


func menu_summary() -> String:
	var dishes := PackedStringArray()
	for dish: String in Catalog.RECIPES:
		var amount := int(inventory[dish])
		if amount > 0:
			dishes.append("%s ×%d" % [Catalog.RECIPES[dish]["name"], amount])
	return "暂无做好的料理。" if dishes.is_empty() else "熟食 · " + "、".join(dishes)


func _stock_summary(items: Array, stock: Dictionary, names: Dictionary) -> String:
	var entries := PackedStringArray()
	for item: String in items:
		var amount := int(stock.get(item, 0))
		if amount > 0:
			entries.append("%s ×%d" % [names[item], amount])
	return "、".join(entries)


func action(
	id: String,
	tick: int,
	new_water_temperature: float,
	industry,
	settlement,
	_spend_materials: Callable = Callable(),
	take_freshwater: Callable = Callable(),
	instance_id: int = 0,
) -> bool:
	var definition: Dictionary = Catalog.ACTIONS.get(id, {})
	if definition.is_empty():
		return _blocked("找不到该养殖操作。")
	water_temperature_c = new_water_temperature
	var area: String = definition["area"]
	if area == "fishing":
		return _catch(id, tick)
	if area == "galley":
		return _galley_action(id, industry, settlement)
	var species_id: String = definition["species"]
	var pen := pen_state(species_id, instance_id)
	var capacity := _capacity(species_id)
	if pen.is_empty() or capacity == 0:
		return _blocked("请先建造对应的养殖设施。")
	if id.begins_with("stock_"):
		return _stock(species_id, pen, capacity)
	if id.begins_with("feed_"):
		return _feed(pen)
	if id.begins_with("refresh_"):
		return _refresh_water(species_id, pen, take_freshwater)
	if id.begins_with("harvest_"):
		return _harvest(species_id, pen)
	return _toggle_generator(pen)


func step(tick: int, new_water_temperature: float, new_rough_seas: bool, industry) -> void:
	water_temperature_c = new_water_temperature
	rough_seas = new_rough_seas
	if tick <= _last_tick:
		return
	_last_tick = tick
	if tick % CYCLE_TICKS != 0:
		return
	if _uses_installations:
		for instance_id: int in _ordered_installations():
			var species_id: String = _pen_installations[instance_id]
			var pen := pen_state(species_id, instance_id)
			if not pen.is_empty():
				_step_pen(species_id, pen, industry)
	else:
		for species_id: String in _legacy_pens:
			_step_pen(species_id, _legacy_pens[species_id], industry)


func pen_status(species_id: String, instance_id: int = 0) -> String:
	var key := "mackerel" if species_id == "fish" else species_id
	if not Catalog.PENS.has(key):
		return ""
	var definition: Dictionary = Catalog.PENS[key]
	var pen := pen_state(key, instance_id)
	if pen.is_empty() or _capacity(key) == 0:
		return "%s养殖设施待建。" % definition["name"]
	if int(pen["count"]) == 0:
		return "%s养殖设施空置，等待投苗。" % definition["name"]
	var mature := _mature(key, pen)
	var is_generating: bool = pen["generator_on"]
	var stage := "成熟" if mature else "生长 %d/%d" % [pen["growth"], definition["growth_cycles"]]
	var fault := _environment_fault(key, pen)
	if fault.is_empty() and key == "eel" and is_generating and mature and int(pen["wellbeing"]) < GENERATOR_WELLBEING:
		fault = "休养中，体况恢复后供电"
	if fault.is_empty() and key == "eel" and is_generating and mature and bool(pen["grid_waiting"]):
		fault = "配电暂无法接收，正在待机"
	if fault.is_empty() and int(definition["feed"]) > 0 and not _has_rations(key, pen):
		fault = "等待投喂"
	if fault.is_empty() and mature:
		fault = ("发电机开启" if is_generating else "发电机关停") if key == "eel" else "可采收"
	return "%s %d/%d · %s · 水温 %.1f °C · 水质 %d · 体况 %d · 饲料 %d%s" % [
		definition["name"], pen["count"], _capacity(key), stage, water_temperature_c,
		pen["quality"], pen["wellbeing"], pen["rations"], " · " + fault if not fault.is_empty() else "",
	]


func _catch(id: String, tick: int) -> bool:
	if _requires_fishing_gear and int(facilities["fishing"]) == 0:
		return _blocked("先在临水处布置捕捞设施。")
	if rough_seas:
		return _blocked("外海风浪过大，等待海况平稳后再作业。")
	if tick < int(catches_ready_at.get(id, 0)):
		return _blocked("该捕捞点正在恢复，再等待 %d 游戏分钟。" % ceili(float(int(catches_ready_at[id]) - tick) / 10.0))
	var definition: Dictionary = Catalog.CATCHES[id]
	var item: String = definition["item"]
	var amount: int = definition["amount"]
	if int(inventory[item]) > MAX_STOCK - amount:
		return _blocked("%s存位不足。" % Catalog.ITEM_NAMES[item])
	inventory[item] += amount
	catches_ready_at[id] = tick + int(definition["delay"])
	status = "取得 %d 份%s，已入库。" % [amount, Catalog.ITEM_NAMES[item]]
	return true


func fishing_fault(method: String, target: String, tick: int, instance_id: int = 0) -> String:
	var definition: Dictionary = Catalog.FISHING_METHODS.get(method, {})
	if definition.is_empty() or not definition["targets"].has(target):
		return "这种渔具无法捕获该鱼种。"
	if rough_seas:
		return "外海风浪过大，等待海况平稳后再作业。"
	if _remaining_quota(method, tick) <= 0:
		return "%s今日已达限额，捕捞点休养至次日。" % definition["name"]
	var cooldown: int = int(fishing_ready_at.get(_fishing_device_key(method, instance_id), 0)) - tick
	if cooldown > 0:
		return "渔具整理中，再等待 %d 游戏分钟。" % ceili(float(cooldown) / 10.0)
	if int(unrouted_catch.get(target, 0)) >= MAX_STOCK:
		return "待分配的鱼获已满，先送去厨房或育苗。"
	return ""


func land_fishing_catch(method: String, target: String, tick: int, instance_id: int = 0) -> bool:
	var fault := fishing_fault(method, target, tick, instance_id)
	if not fault.is_empty():
		return _blocked(fault)
	var current_day := _day_index(tick)
	if _fishing_day != current_day:
		_fishing_day = current_day
		fishing_daily_total.clear()
	var definition: Dictionary = Catalog.FISHING_METHODS[method]
	var amount := mini(int(definition["targets"][target]), _remaining_quota(method, tick))
	amount = mini(amount, MAX_STOCK - int(unrouted_catch.get(target, 0)))
	unrouted_catch[target] = int(unrouted_catch.get(target, 0)) + amount
	fishing_daily_total[method] = int(fishing_daily_total.get(method, 0)) + amount
	landed_total = mini(landed_total + amount, 2_000_000_000)
	fishing_ready_at[_fishing_device_key(method, instance_id)] = tick + int(definition["delay"])
	status = "%s取得 %d 份%s，等待分配。" % [definition["name"], amount, Catalog.FISHING_TARGETS[target]["name"]]
	return true


func route_fishing_catch(target: String, route: String) -> bool:
	var definition: Dictionary = Catalog.FISHING_TARGETS.get(target, {})
	if definition.is_empty() or route not in ["food", "stock"]:
		return _blocked("找不到这个鱼获去向。")
	if int(unrouted_catch.get(target, 0)) <= 0:
		return _blocked("没有待分配的%s。" % definition["name"])
	var item: String = definition[route]
	if item.is_empty():
		return _blocked("这种鱼获无法送往此处。")
	if int(inventory[item]) >= MAX_STOCK:
		return _blocked("%s仓位已满。" % Catalog.ITEM_NAMES[item])
	unrouted_catch[target] -= 1
	if int(unrouted_catch[target]) == 0:
		unrouted_catch.erase(target)
	inventory[item] += 1
	status = "已将 1 份%s分配为%s。" % [definition["name"], Catalog.ITEM_NAMES[item]]
	return true


func fishing_summary(tick: int) -> String:
	var lines := PackedStringArray()
	for method: String in Catalog.FISHING_METHODS:
		var definition: Dictionary = Catalog.FISHING_METHODS[method]
		lines.append("%s %d/%d" % [definition["name"], _remaining_quota(method, tick), definition["limit"]])
	return "今日剩余 · " + "  /  ".join(lines)


func _remaining_quota(method: String, tick: int) -> int:
	var total := int(fishing_daily_total.get(method, 0)) if _fishing_day == _day_index(tick) else 0
	return int(Catalog.FISHING_METHODS[method]["limit"]) - total


func _fishing_device_key(method: String, instance_id: int) -> String:
	return "%s:%d" % [method, maxi(0, instance_id)]


func _day_index(tick: int) -> int:
	@warning_ignore("integer_division")
	var day := maxi(0, tick) / TICKS_PER_DAY
	return day


func _stock(species_id: String, pen: Dictionary, capacity: int) -> bool:
	var definition: Dictionary = Catalog.PENS[species_id]
	var juvenile: String = definition["juvenile"]
	if int(inventory[juvenile]) <= 0:
		return _blocked("缺少%s。" % Catalog.ITEM_NAMES[juvenile])
	if int(pen["count"]) >= capacity:
		return _blocked("养殖设施已满。")
	if int(pen["growth"]) > 0:
		return _blocked("当前批次已经生长，采收后可补苗。")
	inventory[juvenile] -= 1
	pen["count"] += 1
	status = "已投放 1 份%s。" % Catalog.ITEM_NAMES[juvenile]
	return true


func _feed(pen: Dictionary) -> bool:
	if int(pen["count"]) == 0:
		return _blocked("当前设施空置。")
	if int(inventory["anchovy"]) <= 0:
		return _blocked("投喂需要鳀鱼。")
	if int(pen["rations"]) > int(pen["count"]) * MAX_RATIONS_PER_ANIMAL - 3:
		return _blocked("饲料已经充足，等消耗后再投喂。")
	inventory["anchovy"] -= 1
	pen["rations"] += 3
	status = "投喂 1 份鳀鱼，储备 3 次饲料。"
	return true


func _refresh_water(species_id: String, pen: Dictionary, take_freshwater: Callable) -> bool:
	if int(pen["quality"]) >= 90:
		return _blocked("当前水质良好。")
	if species_id == "eel":
		if not take_freshwater.is_valid() or int(take_freshwater.call(EEL_WATER_CHANGE_LITERS)) != EEL_WATER_CHANGE_LITERS:
			return _blocked("更换电鳗槽用水需要 %d L 槽外淡水。" % EEL_WATER_CHANGE_LITERS)
	elif rough_seas:
		return _blocked("外海风浪过大，暂时无法冲洗网箱。")
	pen["quality"] = 100
	status = "已换水，水质恢复至 100。"
	return true


func _harvest(species_id: String, pen: Dictionary) -> bool:
	if not _mature(species_id, pen):
		return _blocked("这一批尚未成熟。")
	if rough_seas:
		return _blocked("外海风浪过大，暂缓采收。")
	var amount := int(pen["count"]) * int(Catalog.PENS[species_id]["yield"])
	if int(inventory[species_id]) > MAX_STOCK - amount:
		return _blocked("采收前需要腾出仓位。")
	inventory[species_id] += amount
	pen["count"] = 0
	pen["growth"] = 0
	pen["rations"] = 0
	pen["wellbeing"] = 100
	status = "已采收 %d 份%s。" % [amount, Catalog.ITEM_NAMES[species_id]]
	return true


func _toggle_generator(pen: Dictionary) -> bool:
	if not bool(pen["generator_on"]) and not _mature("eel", pen):
		return _blocked("电鳗长成后才能开启发电机。")
	pen["generator_on"] = not bool(pen["generator_on"])
	pen["grid_waiting"] = false
	status = "电鳗发电机已开启。健康成鳗将按照储电余量出力。" if pen["generator_on"] else "电鳗发电机已关闭。"
	return true


func _step_pen(species_id: String, pen: Dictionary, industry) -> void:
	if _capacity(species_id) == 0:
		return
	if int(pen["count"]) == 0:
		pen["quality"] = mini(100, int(pen["quality"]) + 4)
		return
	pen["grid_waiting"] = false
	if not _environment_fault(species_id, pen).is_empty():
		pen["wellbeing"] = maxi(0, int(pen["wellbeing"]) - 11)
		return
	if not _has_rations(species_id, pen):
		pen["wellbeing"] = maxi(0, int(pen["wellbeing"]) - 7)
		return
	pen["wellbeing"] = mini(100, int(pen["wellbeing"]) + 10)
	if not _mature(species_id, pen):
		pen["growth"] += 1
		_spend_rations(species_id, pen, 5)
		return
	if species_id == "eel" and pen["generator_on"] and int(pen["wellbeing"]) >= GENERATOR_WELLBEING:
		var output := EEL_POWER * int(pen["count"])
		if not industry.accept_electric_generation(output):
			pen["grid_waiting"] = true
		else:
			electric_generated += output
			_spend_rations(species_id, pen, 9)
			pen["wellbeing"] -= 7
			return
	# Mature stock at rest still eats, on a slower cadence than growth or generation.
	if _last_tick % (3 * CYCLE_TICKS) == 0:
		_spend_rations(species_id, pen, 3)


func _environment_fault(species_id: String, pen: Dictionary) -> String:
	var definition: Dictionary = Catalog.PENS[species_id]
	if int(pen["count"]) > _capacity(species_id):
		return "容量不足，需恢复设施"
	if rough_seas and species_id != "eel":
		return "外海风浪过大"
	if water_temperature_c < float(definition["minimum"]):
		return "水温低于 %.0f °C，等待回温" % definition["minimum"]
	if water_temperature_c > float(definition["maximum"]):
		return "水温高于 %.0f °C，等待降温" % definition["maximum"]
	if int(pen["quality"]) < MIN_WATER_QUALITY:
		return "水质不足，等待换水"
	return ""


func _capacity(species_id: String) -> int:
	var definition: Dictionary = Catalog.PENS[species_id]
	if _uses_installations:
		return int(definition["capacity"])
	@warning_ignore("integer_division")
	var max_batch: int = MAX_STOCK / maxi(1, int(definition["yield"]))
	return mini(max_batch, int(definition["capacity"]) * int(facilities[definition["facility"]]))


func _has_rations(species_id: String, pen: Dictionary) -> bool:
	return int(pen["rations"]) >= int(pen["count"]) * int(Catalog.PENS[species_id]["feed"])


func _spend_rations(species_id: String, pen: Dictionary, water_use: int) -> void:
	var feed_per_animal: int = Catalog.PENS[species_id]["feed"]
	if feed_per_animal == 0:
		return
	pen["rations"] -= int(pen["count"]) * feed_per_animal
	pen["quality"] = maxi(0, int(pen["quality"]) - water_use)


func _mature(species_id: String, pen: Dictionary) -> bool:
	return int(pen["count"]) > 0 and int(pen["growth"]) >= int(Catalog.PENS[species_id]["growth_cycles"])


func _galley_action(id: String, industry, settlement) -> bool:
	if id.begins_with("eat_"):
		return _eat(id.trim_prefix("eat_"), settlement)
	if int(facilities["galley"]) == 0:
		return _blocked("请先建造厨房。")
	var meal := id.trim_prefix("cook_")
	var recipe: Dictionary = Catalog.RECIPES[meal]
	var picked := _pick_ingredients(recipe["ingredients"], settlement.inventory)
	if picked.is_empty():
		return _blocked(action_hint(id))
	if int(inventory[meal]) >= MAX_STOCK:
		return _blocked("成品口粮仓位已满。")
	if not industry.consume_heat(int(recipe["heat"])):
		return _blocked("厨房缺少热量，可通过加热槽或蒸汽换热补充。")
	for item: String in picked:
		if inventory.has(item):
			inventory[item] -= picked[item]
		else:
			settlement.inventory[item] -= picked[item]
	inventory[meal] += 1
	status = "已用%s烹制%s。" % [_stock_summary(picked.keys(), picked, Catalog.ITEM_NAMES), recipe["name"]]
	return true


func _eat(meal: String, settlement) -> bool:
	if int(inventory[meal]) == 0:
		return _blocked("仓内没有这份料理。")
	var recipe: Dictionary = Catalog.RECIPES[meal]
	var remaining_thirst := maxf(0.0, float(settlement.health["thirst"]) - float(recipe.get("thirst", 0)))
	var remaining_cold := maxf(0.0, float(settlement.health["cold"]) - float(recipe.get("cold", 0)))
	var remaining_fatigue := maxf(0.0, float(settlement.fatigue) - float(recipe.get("fatigue", 0)))
	var relief_needed: bool = (
		remaining_thirst < settlement.health["thirst"]
		or remaining_cold < settlement.health["cold"]
		or remaining_fatigue < settlement.fatigue
	)
	if float(settlement.nutrition) >= 96.0 and not relief_needed:
		return _blocked("船员已吃饱，料理留在仓内。")
	inventory[meal] -= 1
	settlement.nutrition = minf(100.0, float(settlement.nutrition) + float(recipe["nutrition"]))
	settlement.health["thirst"] = remaining_thirst
	settlement.health["cold"] = remaining_cold
	settlement.fatigue = remaining_fatigue
	status = "已食用%s。饱食 %d · 缺水 %d · 寒冷 %d · 疲劳 %d。" % [
		recipe["name"], roundi(float(settlement.nutrition)), roundi(remaining_thirst), roundi(remaining_cold), roundi(remaining_fatigue),
	]
	return true


func _pick_ingredients(groups: Array, settlement_stock: Dictionary) -> Dictionary:
	var stock := settlement_stock.merged(inventory, true)
	var picked: Dictionary = {}
	for alternatives: Dictionary in groups:
		var available := false
		for item: String in alternatives:
			var amount: int = alternatives[item]
			if int(stock.get(item, 0)) - int(picked.get(item, 0)) >= amount:
				picked[item] = int(picked.get(item, 0)) + amount
				available = true
				break
		if not available:
			return {}
	return picked


func _blocked(message: String) -> bool:
	status = message
	return false


func _empty_pen() -> Dictionary:
	return {"count": 0, "growth": 0, "rations": 0, "quality": 100, "wellbeing": 100, "grid_waiting": false, "generator_on": false}


func snapshot() -> Dictionary:
	var installed: Dictionary = {}
	for instance_id: int in _installed_pens:
		installed[str(instance_id)] = _installed_pens[instance_id].duplicate(true)
	return {
		"version": SAVE_VERSION, "tick": _last_tick, "inventory": inventory.duplicate(),
		"pens": _legacy_pens.duplicate(true), "installed_pens": installed, "catches_ready_at": catches_ready_at.duplicate(),
		"active_pen_ids": _ordered_installations(),
		"generator_on": _legacy_pens["eel"]["generator_on"], "electric_generated": electric_generated,
		"water_temperature_c": water_temperature_c, "rough_seas": rough_seas,
		"fishing": {"day": _fishing_day, "pending": unrouted_catch.duplicate(), "landed_total": landed_total,
			"ready_at": fishing_ready_at.duplicate(), "daily_total": fishing_daily_total.duplicate()},
		"animal_industry": animal_industry.snapshot(),
	}


func restore(saved: Dictionary) -> bool:
	if saved.is_empty():
		return true
	var version_value: Variant = saved.get("version")
	if not _is_count(version_value, SAVE_VERSION) or int(version_value) == 0 or not _is_count(saved.get("tick"), 2147483647):
		return false
	var saved_version := int(version_value)
	if not saved.get("generator_on") is bool or not _is_count(saved.get("electric_generated"), 2147483647):
		return false
	var saved_temperature: Variant = saved.get("water_temperature_c", 18.0)
	var saved_roughness: Variant = saved.get("rough_seas", false)
	if not (saved_temperature is int or saved_temperature is float) or not is_finite(float(saved_temperature)) or not saved_roughness is bool:
		return false
	var saved_stock: Variant = saved.get("inventory")
	var saved_pens: Variant = saved.get("pens")
	var saved_catches: Variant = saved.get("catches_ready_at")
	if not saved_stock is Dictionary or not saved_pens is Dictionary or not saved_catches is Dictionary:
		return false
	var new_inventory := Catalog.STOCK.duplicate()
	for key: String in new_inventory:
		if not _is_count(saved_stock.get(key), MAX_STOCK):
			return false
		new_inventory[key] = int(saved_stock[key])
	for dish: String in Catalog.RECIPES:
		var amount: Variant = saved_stock.get(dish, 0) if saved_version == 1 or dish == "mushroom_kelp_soup" else saved_stock.get(dish)
		if not _is_count(amount, MAX_STOCK):
			return false
		new_inventory[dish] = int(amount)
	var new_pens: Dictionary = {}
	for species_id: String in Catalog.PENS:
		var pen: Variant = saved_pens.get(species_id)
		if not _valid_pen(species_id, pen):
			return false
		new_pens[species_id] = _normalized_pen(pen)
	new_pens["eel"]["generator_on"] = saved["generator_on"]
	var raw_installed: Variant = saved.get("installed_pens") if saved_version >= 5 else {}
	if not raw_installed is Dictionary:
		return false
	var new_installed: Dictionary = {}
	for id: Variant in raw_installed:
		if not id is String or not id.is_valid_int() or int(id) <= 0 or str(int(id)) != id:
			return false
		var record: Variant = raw_installed[id]
		if not record is Dictionary or not Catalog.PENS.has(record.get("species")):
			return false
		var species_id: String = record["species"]
		var pen: Variant = record.get("state")
		if not _valid_pen(species_id, pen) or not pen.has("generator_on"):
			return false
		if int(pen["count"]) > int(Catalog.PENS[species_id]["capacity"]):
			return false
		new_installed[int(id)] = {"species": species_id, "state": _normalized_pen(pen)}
	var active_ids: Variant = saved.get("active_pen_ids") if saved_version >= 5 else []
	if not active_ids is Array:
		return false
	var saved_installations: Dictionary = {}
	for id: Variant in active_ids:
		if not _is_count(id, 2147483647) or not new_installed.has(int(id)) or saved_installations.has(int(id)):
			return false
		saved_installations[int(id)] = new_installed[int(id)]["species"]
	var new_catches: Dictionary = {}
	for key: Variant in saved_catches:
		if not Catalog.CATCHES.has(key) or not _is_count(saved_catches[key], 2147483647):
			return false
		new_catches[key] = int(saved_catches[key])
	if bool(saved["generator_on"]) and int(new_pens["eel"]["growth"]) != int(Catalog.PENS["eel"]["growth_cycles"]):
		return false
	var fishing: Variant = saved.get("fishing") if saved_version >= 3 else {"day": 0, "pending": {}, "ready_at": {}, "daily_total": {}}
	var normalized_fishing := _read_fishing_state(fishing)
	if normalized_fishing.is_empty():
		return false
	var recorded_landings: Variant = fishing.get("landed_total", 0)
	if not _is_count(recorded_landings, 2_000_000_000):
		return false
	var loaded_animal_industry := AnimalIndustry.new()
	var saved_devices: Variant = saved.get("animal_industry") if saved_version >= 4 else {}
	if not loaded_animal_industry.restore(saved_devices):
		return false
	inventory = new_inventory
	_legacy_pens = new_pens
	_installed_pens = new_installed
	var live_installations := _pen_installations if _uses_installations else saved_installations
	var has_installations := _uses_installations or not _installed_pens.is_empty()
	_uses_installations = false
	if has_installations:
		set_pen_installations(live_installations)
	catches_ready_at = new_catches
	electric_generated = int(saved["electric_generated"])
	water_temperature_c = float(saved_temperature)
	rough_seas = saved_roughness
	_last_tick = int(saved["tick"])
	_fishing_day = normalized_fishing["day"]
	unrouted_catch = normalized_fishing["pending"]
	fishing_ready_at = normalized_fishing["ready_at"]
	fishing_daily_total = normalized_fishing["daily_total"]
	landed_total = int(recorded_landings)
	for amount: int in fishing_daily_total.values():
		landed_total = maxi(landed_total, amount)
	animal_industry = loaded_animal_industry
	return true


func _read_fishing_state(saved: Variant) -> Dictionary:
	if not saved is Dictionary or not _is_count(saved.get("day"), 2147483647):
		return {}
	var state := {"day": int(saved["day"]), "pending": {}, "ready_at": {}, "daily_total": {}}
	for field: String in ["pending", "ready_at", "daily_total"]:
		var values: Variant = saved.get(field)
		if not values is Dictionary:
			return {}
		for key: Variant in values:
			if not key is String:
				return {}
			var maximum := MAX_STOCK
			match field:
				"pending":
					if not Catalog.FISHING_TARGETS.has(key):
						return {}
				"daily_total":
					if not Catalog.FISHING_METHODS.has(key):
						return {}
					maximum = Catalog.FISHING_METHODS[key]["limit"]
				"ready_at":
					var parts: PackedStringArray = key.split(":")
					if parts.size() != 2 or not Catalog.FISHING_METHODS.has(parts[0]) or not parts[1].is_valid_int() or int(parts[1]) < 0:
						return {}
					maximum = 2147483647
			if not _is_count(values[key], maximum):
				return {}
			state[field][key] = int(values[key])
	return state


func _valid_pen(species_id: String, pen: Variant) -> bool:
	if not pen is Dictionary or not _is_count(pen.get("count"), MAX_STOCK):
		return false
	var count := int(pen["count"])
	var max_growth := 0 if count == 0 else int(Catalog.PENS[species_id]["growth_cycles"])
	var is_generating: Variant = pen.get("generator_on", false)
	return (
		_is_count(pen.get("growth"), max_growth)
		and _is_count(pen.get("rations"), count * MAX_RATIONS_PER_ANIMAL)
		and _is_count(pen.get("quality"), 100)
		and _is_count(pen.get("wellbeing"), 100)
		and pen.get("grid_waiting") is bool
		and is_generating is bool
		and (not is_generating or (species_id == "eel" and max_growth > 0 and int(pen["growth"]) == max_growth))
	)


func _normalized_pen(pen: Dictionary) -> Dictionary:
	return {
		"count": int(pen["count"]), "growth": int(pen["growth"]),
		"rations": int(pen["rations"]), "quality": int(pen["quality"]),
		"wellbeing": int(pen["wellbeing"]), "grid_waiting": pen["grid_waiting"],
		"generator_on": pen.get("generator_on", false),
	}


func _is_count(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floorf(float(value)) and value >= 0 and value <= maximum
