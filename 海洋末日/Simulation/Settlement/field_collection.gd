extends RefCounted

const Settlement = preload("res://Simulation/Settlement/settlement_simulation.gd")
const Construction = preload("res://Simulation/Construction/construction_state.gd")
const RICE_PADDY := "rice_paddy"
const MUSHROOM_CELLAR := "mushroom_cellar"
const TREE_PLANTER := "tree_planter"
const FIELD_TYPES := {"topsoil_bed": "normal", "fertile_bed": "fertile", "floating_farm": "normal", "greenhouse": "fertile", RICE_PADDY: "fertile"}
const PLANTER_ACTIONS := {
	"seed_rack_wheat": "farm_wheat",
	"seed_rack_potato": "farm_potato",
	"seed_rack_greens": "farm_greens",
	"wheat_line_sower": "farm_selected_wheat",
	"selected_potato_planter": "farm_selected_potato",
	"selected_greens_planter": "farm_selected_greens",
	RICE_PADDY: "farm_rice",
	MUSHROOM_CELLAR: "farm_mushroom", TREE_PLANTER: "farm_tree",
}
const SELECTED_PREFIX := "farm_selected_"
const PLOT_FIELDS := ["crop", "growth", "moisture", "salts", "nutrients", "soil_kind", "planted_tier", "salt_exposure", "crop_stress"]
const COMMANDS := ["farm_water", "farm_drain", "farm_fertilize", "farm_organic_amendment", "farm_compost", "farm_feed", "farm_harvest"]
const PLOT_PRECISION := 0.00000001
const SOIL_AERATION_THRESHOLD := 83.0
const FLOATING_ROWS := 2
const CLOSED_VENT_GROWTH := 0.32
const PADDY_TARGET_LITERS := 8
const PADDY_FLOW_LITERS := 4
const TANK_RESERVE_LITERS := 8

var plots: Dictionary[int, Dictionary] = {}
# Reuse the starter bed's agronomy without stepping the crew or shared jobs again.
var _field_rules := Settlement.new()
var _last_status := ""


static func seed_action_for(equipment: String) -> String:
	return PLANTER_ACTIONS.get(equipment, "")


func _is_field(equipment: Variant) -> bool:
	return FIELD_TYPES.has(equipment) or PLANTER_ACTIONS.has(equipment)


func sync(installations: Dictionary, tick: int) -> void:
	for instance_id: int in installations:
		var equipment: String = installations[instance_id].get("equipment", "")
		if not _is_field(equipment):
			continue
		if plots.has(instance_id):
			plots[instance_id]["equipment"] = equipment
		else:
			plots[instance_id] = _new_plot(equipment, _hour(tick))
	for instance_id: int in plots.keys():
		if not _is_field(installations.get(instance_id, {}).get("equipment", "")):
			plots.erase(instance_id)


func step(tick: int, weather, industry = null, world = null) -> void:
	if tick % Settlement.TICKS_PER_HOUR != 0:
		return
	var current_hour := _hour(tick)
	for plot: Dictionary in plots.values():
		if current_hour <= int(plot["hour"]):
			continue
		_apply_plot(plot, _field_rules)
		if plot["equipment"] == "greenhouse":
			_step_greenhouse(plot, weather, industry)
		elif plot["equipment"] == RICE_PADDY:
			_step_paddy(plot, current_hour, weather, world)
		else:
			_field_rules._step_plot(_local_weather(plot, weather))
		_copy_plot(_field_rules, plot)
		plot["hour"] = current_hour


func action(instance_id: int, command: String, settlement, weather, water: int = 0, industry = null, world = null) -> bool:
	if not plots.has(instance_id):
		_last_status = "苗床尚未建成。"
		return false
	var plot: Dictionary = plots[instance_id]
	if plot["equipment"] == RICE_PADDY:
		match command:
			"farm_water":
				if irrigation_path(instance_id).is_empty():
					return _show_status(plot, "请从淡水箱铺设灌溉管。", false)
				plot["irrigation_open"] = not plot["irrigation_open"]
				plot["irrigation_state"] = "ready" if plot["irrigation_open"] else "closed"
				return _show_status(plot, "已打开进水阀。" if plot["irrigation_open"] else "已关闭进水阀。", true)
			"farm_drain":
				if weather.is_frozen() or int(plot["standing_water"]) == 0:
					return _show_status(plot, "田面冻结或没有可排的积水。", false)
				plot["standing_water"] = 0
				plot["moisture"] = minf(plot["moisture"], 69.0)
				return _show_status(plot, "田面水已排出。", true)
			"farm_rice":
				if irrigation_path(instance_id).is_empty():
					return _show_status(plot, "请先连接淡水箱，再播种水稻。", false)
	if command in ["farm_rice", "farm_selected_rice"] and plot["equipment"] != RICE_PADDY:
		return _show_status(plot, "水稻需要专用甲板稻田。", false)
	if command in ["farm_toggle_vents", "farm_toggle_aeration"]:
		return _greenhouse_control(plot, command)
	var selected := command.begins_with(SELECTED_PREFIX)
	var species := command.trim_prefix(SELECTED_PREFIX) if selected else command.trim_prefix("farm_")
	var soil := command.trim_prefix("farm_soil_")
	var is_planting: bool = command.begins_with("farm_") and Settlement.CROPS.has(species)
	var is_soil_change: bool = command.begins_with("farm_soil_") and Settlement.SOILS.has(soil)
	if not (is_planting or is_soil_change or command in COMMANDS):
		_last_status = "此操作需要相应的专用工位。"
		return false
	var required_seed := seed_action_for(plot["equipment"])
	if is_planting and Settlement.CROPS[species].get("specialized", false) and command != required_seed:
		return _show_status(plot, "菌种和苗木需要专用设施。", false)
	if is_planting and not required_seed.is_empty() and command != required_seed:
		var prefix := SELECTED_PREFIX if required_seed.begins_with(SELECTED_PREFIX) else "farm_"
		var seed_name: String = Settlement.CROPS[required_seed.trim_prefix(prefix)]["name"]
		return _show_status(plot, "这座设备只接受%s%s种子。" % ["选育" if prefix == SELECTED_PREFIX else "普通", seed_name], false)
	var farming_weather = _local_weather(plot, weather)
	var is_mushroom: bool = plot["equipment"] == MUSHROOM_CELLAR
	if is_mushroom and is_soil_change:
		return _show_status(plot, "平菇长在菌棒上。请补充木屑基质。", false)
	if command == "farm_mushroom" and (world == null or int(world.construction.materials.get("wood_chip", 0)) < 1):
		return _show_status(plot, "接种需要 1 份碎木屑。可用回收木料切屑台加工。", false)
	var cut_trees: bool = plot["equipment"] == TREE_PLANTER and command == "farm_harvest"
	if cut_trees and world != null and int(world.construction.materials.get("wood", 0)) > Construction.MAX_STOCK - 6:
		return _show_status(plot, "建材柜的木料仓位不足。", false)
	var timber_before: int = settlement.inventory["timber"]
	var wide_field: bool = plot["equipment"] == "floating_farm"
	var water_needed := water_cost(instance_id)
	if command == "farm_water" and water < water_needed:
		return _show_status(plot, "灌溉需要 %d L 淡水。" % water_needed, false)
	var harvest_crop: String = plot["crop"] if wide_field and command == "farm_harvest" else ""
	var stock_key := ""
	var old_amount := 0
	if wide_field and is_planting and not _can_plant_wide(plot, settlement, species, selected):
		return false
	if not harvest_crop.is_empty():
		stock_key = Settlement.CROPS[harvest_crop]["food"]
		old_amount = int(settlement.inventory[stock_key])
	_apply_plot(plot, _field_rules)
	_field_rules.inventory = settlement.inventory
	_field_rules.seed_candidates = settlement.seed_candidates
	_field_rules.selected_seeds = settlement.selected_seeds
	_field_rules.status = plot["status"]
	var succeeded: bool
	if command in ["farm_rice", "farm_mushroom", "farm_tree"]:
		succeeded = _field_rules._sow(species, farming_weather)
	else:
		succeeded = _field_rules.action("farm_compost" if command == "farm_feed" else command, farming_weather, water, industry)
	if succeeded and command == "farm_mushroom":
		world.construction.materials["wood_chip"] -= 1
		_field_rules.nutrients = maxf(_field_rules.nutrients, 75.0)
		_field_rules.moisture = maxf(_field_rules.moisture, 69.0)
		_field_rules.status = "平菇已接种。菌棒进入保湿养菌阶段。"
	if succeeded and cut_trees and world != null:
		var timber: int = settlement.inventory["timber"] - timber_before
		var planks := maxi(1, timber / 4)
		world.wood += planks
		world.construction.import_material("wood", timber - planks)
		settlement.inventory["timber"] -= timber
		_field_rules.status = "已收材，甲板用浮木 ×%d，建材柜木料 ×%d。" % [planks, timber - planks]
	_copy_plot(_field_rules, plot)
	if succeeded and wide_field:
		if is_planting:
			_charge_second_row(settlement, species, selected, _field_rules.planted_tier)
		elif not stock_key.is_empty():
			var extra := int(settlement.inventory[stock_key]) - old_amount
			var crop_definition: Dictionary = Settlement.CROPS[harvest_crop]
			settlement.inventory[stock_key] += extra
			settlement.inventory[crop_definition["seed"]] += 1
			settlement.inventory["plant_scraps"] += 2
			_field_rules.status = "已从双畦采收 %d 份%s。" % [extra * FLOATING_ROWS, crop_definition["name"]]
	plot["status"] = _field_rules.status
	_last_status = _field_rules.status
	return succeeded


func crop_status(instance_id: int, weather) -> String:
	if not plots.has(instance_id):
		return "苗床尚未建成。"
	var plot: Dictionary = plots[instance_id]
	_apply_plot(plot, _field_rules)
	var farming_weather = _local_weather(plot, weather)
	var reading := _field_rules.crop_status(farming_weather).rsplit("\n", true, 1)[0]
	if plot["equipment"] == "greenhouse":
		reading += "\n室温 %.1f°C · 天窗%s\n根区供氧%s · %s" % [
			farming_weather.temperature_c, "开启" if plot["vents_open"] else "关闭",
			"开启" if plot["aeration_on"] else "关闭", _oxygen_reading(plot),
		]
	elif plot["equipment"] == "floating_farm":
		reading += "\n双畦同播 · 种子 ×2 · 灌溉 10 L · 双份采收"
	elif plot["equipment"] == MUSHROOM_CELLAR:
		reading += "\n遮光棚内昼夜生长 · 接种需平菇菌种和碎木屑 · 菌菇送冷藏柜"
	elif plot["equipment"] == TREE_PLANTER:
		reading += "\n成材后收木料和新苗 · 优先维持淡水和土壤肥力"
	elif plot["equipment"] == RICE_PADDY:
		const MESSAGES := {"unlinked": "等待管道", "closed": "进水阀关闭", "ready": "等待补水", "flowing": "淡水正在补给", "reserve": "保护淡水箱余量", "frozen": "冻结停水"}
		reading += "\n田面水 %d / %d L · 累计用水 %d L\n%s · 淡水箱保留 %d L" % [
			plot["standing_water"], PADDY_TARGET_LITERS, plot["irrigation_used"], MESSAGES[plot["irrigation_state"]], TANK_RESERVE_LITERS,
		]
	return reading


func water_cost(instance_id: int) -> int:
	match plots.get(instance_id, {}).get("equipment"):
		RICE_PADDY: return 0
		"floating_farm": return 5 * FLOATING_ROWS
		_: return 5


func irrigation_path(instance_id: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	for point: Array in plots.get(instance_id, {}).get("irrigation_path", []):
		path.append(Vector2i(int(point[0]), int(point[1])))
	return path


func valid_irrigation_sites(construction, decks: Dictionary, tank: Vector2i) -> bool:
	for instance_id: int in plots:
		var plot: Dictionary = plots[instance_id]
		if plot["equipment"] != RICE_PADDY:
			continue
		var site: Dictionary = construction.installations.get(instance_id, {})
		if site.get("equipment") != RICE_PADDY or site.get("mode") != "deck":
			return false
		var sinks: Array[Vector2i] = construction.cells_for(RICE_PADDY, site["cell"])
		for cell: Vector2i in sinks:
			if not decks.has(cell):
				return false
		var route := irrigation_path(instance_id)
		if route.is_empty():
			if not plot["crop"].is_empty():
				return false
			continue
		if route.front() != tank or route.back() not in sinks:
			return false
		for cell: Vector2i in route:
			if not decks.has(cell):
				return false
	return true


func connect_irrigation(instance_id: int, world) -> bool:
	var plot: Dictionary = plots.get(instance_id, {})
	var installation: Dictionary = world.construction.installations.get(instance_id, {})
	if plot.get("equipment") != RICE_PADDY or installation.get("equipment") != RICE_PADDY or installation.get("mode") != "deck":
		_last_status = "淡水灌溉管需要已建成的甲板水稻田。"
		return false
	if not irrigation_path(instance_id).is_empty():
		return _show_status(plot, "淡水箱已经接通这块稻田。", false)
	var source: Vector2i = world.water_equipment_cell("tank")
	var sinks: Array[Vector2i] = world.construction.cells_for(RICE_PADDY, installation["cell"])
	var path := _deck_path(source, sinks, world.decks)
	if path.size() < 2:
		return _show_status(plot, "请在淡水箱和稻田之间铺设相连的甲板。", false)
	var costs := {"copper_pipe": ceili(float(path.size() - 1) / 4.0), "coupler": 1}
	for material: String in costs:
		if int(world.construction.materials.get(material, 0)) < int(costs[material]):
			return _show_status(plot, "接管需要铜管 ×%d、接头 ×1。" % costs["copper_pipe"], false)
	for material: String in costs:
		world.construction.materials[material] -= costs[material]
	var saved_path: Array = []
	for cell: Vector2i in path:
		saved_path.append([cell.x, cell.y])
	plot["irrigation_path"] = saved_path
	plot["irrigation_state"] = "closed"
	return _show_status(plot, "淡水箱已接到稻田。可打开进水阀。", true)


func disconnect_irrigation(instance_id: int, world) -> void:
	var path := irrigation_path(instance_id)
	if path.is_empty():
		return
	world.construction.import_material("copper_pipe", ceili(float(path.size() - 1) / 4.0))
	world.construction.import_material("coupler", 1)
	var plot: Dictionary = plots[instance_id]
	plot["irrigation_path"] = []
	plot["irrigation_open"] = false
	plot["irrigation_state"] = "unlinked"


func _deck_path(source: Vector2i, sinks: Array[Vector2i], decks: Dictionary) -> Array[Vector2i]:
	if not decks.has(source):
		return []
	var queue: Array[Vector2i] = [source]
	var previous := {source: source}
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		if cell in sinks:
			var path: Array[Vector2i] = [cell]
			while cell != source:
				cell = previous[cell]
				path.append(cell)
			path.reverse()
			return path
		for offset: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var next := cell + offset
			if decks.has(next) and not previous.has(next):
				previous[next] = cell
				queue.append(next)
	return []


func _step_paddy(plot: Dictionary, hour: int, weather, world) -> void:
	if weather.is_frozen():
		plot["irrigation_state"] = "frozen"
		_field_rules._step_plot(weather)
		return
	var standing := int(plot["standing_water"])
	if hour % 4 == 0:
		standing = maxi(0, standing - 1)
	plot["irrigation_state"] = "unlinked" if plot["irrigation_path"].is_empty() else "closed"
	if plot["irrigation_open"]:
		plot["irrigation_state"] = "ready"
		if standing < PADDY_TARGET_LITERS and world != null:
			var intake := mini(PADDY_FLOW_LITERS, PADDY_TARGET_LITERS - standing)
			intake = mini(intake, maxi(0, int(world.tank_water) - TANK_RESERVE_LITERS))
			if intake > 0:
				var delivered: int = world.take_water(intake)
				standing += delivered
				plot["irrigation_used"] += delivered
				_field_rules.salts = maxf(0.0, _field_rules.salts - float(delivered) * 0.48)
				plot["irrigation_state"] = "flowing"
			else:
				plot["irrigation_state"] = "reserve"
	plot["standing_water"] = standing
	_field_rules.moisture = 68.0 + float(standing) * 4.0
	_field_rules._step_plot(weather)


func _can_plant_wide(plot: Dictionary, settlement, species: String, selected: bool) -> bool:
	if selected:
		var lot: Array = settlement.selected_seeds.get(species, [])
		if lot.size() < FLOATING_ROWS or lot.count(lot.max()) < FLOATING_ROWS:
			return _show_status(plot, "双畦需要两份同级的最高等级选育种子。", false)
	elif int(settlement.inventory[Settlement.CROPS[species]["seed"]]) < FLOATING_ROWS:
		return _show_status(plot, "双畦播种需要两份种子。", false)
	return true


func _charge_second_row(settlement, species: String, selected: bool, tier: int) -> void:
	if selected:
		var lot: Array = settlement.selected_seeds[species]
		lot.erase(tier)
		if lot.is_empty():
			settlement.selected_seeds.erase(species)
	else:
		settlement.inventory[Settlement.CROPS[species]["seed"]] -= 1


func _greenhouse_control(plot: Dictionary, command: String) -> bool:
	if plot["equipment"] != "greenhouse":
		return _show_status(plot, "这项控制需要温室。", false)
	if command == "farm_toggle_vents":
		plot["vents_open"] = not bool(plot["vents_open"])
		return _show_status(plot, "天窗已打开。" if plot["vents_open"] else "天窗已关闭。", true)
	plot["aeration_on"] = not bool(plot["aeration_on"])
	plot["oxygen_state"] = "standby" if plot["aeration_on"] else "off"
	return _show_status(plot, "根区供氧已接入。" if plot["aeration_on"] else "根区供氧已关闭。", true)


func _local_weather(plot: Dictionary, weather):
	if plot["equipment"] == MUSHROOM_CELLAR:
		return MushroomWeather.new(weather)
	if plot["equipment"] != "greenhouse":
		return weather
	return GreenhouseWeather.new(weather, bool(plot["vents_open"]))


func _step_greenhouse(plot: Dictionary, weather, industry) -> void:
	var climate = _local_weather(plot, weather)
	var real_moisture := _field_rules.moisture
	var growth_before := _field_rules.growth
	var exposure_before := _field_rules.salt_exposure
	var nutrients_before := _field_rules.nutrients
	var useful: bool = (
		bool(plot["aeration_on"])
		and not _field_rules.crop.is_empty() and _field_rules.growth < 1.0
		and not climate.is_frozen() and climate.ventilated
		and climate.hour >= 6 and climate.hour <= 18
		and climate.temperature_c >= float(Settlement.CROPS.get(_field_rules.crop, {}).get("minimum", INF))
		and real_moisture >= SOIL_AERATION_THRESHOLD
		and _field_rules.nutrients > 0.0
		and _field_rules.salts < float(Settlement.CROPS.get(_field_rules.crop, {}).get("salt_limit", 0)) + _field_rules.planted_tier * 8.0
	)
	plot["oxygen_state"] = "standby" if plot["aeration_on"] else "off"
	if useful:
		if industry != null and industry.withdraw("oxygen_gas", 1):
			plot["oxygen_state"] = "flowing"
			plot["oxygen_used"] += 1
			# Represent extra root airflow through the existing waterlogging factor.
			_field_rules.moisture = maxf(78.0, real_moisture - 12.0)
		else:
			plot["oxygen_state"] = "empty"
	var trial_moisture := _field_rules.moisture
	_field_rules._step_plot(climate)
	_field_rules.moisture = clampf(real_moisture + _field_rules.moisture - trial_moisture, 0.0, 100.0)
	if not climate.ventilated:
		_field_rules.growth = lerpf(growth_before, _field_rules.growth, CLOSED_VENT_GROWTH)
		_field_rules.salt_exposure = lerpf(exposure_before, _field_rules.salt_exposure, CLOSED_VENT_GROWTH)
		_field_rules.nutrients = lerpf(nutrients_before, _field_rules.nutrients, CLOSED_VENT_GROWTH)


func _show_status(plot: Dictionary, message: String, result: bool) -> bool:
	plot["status"] = message
	_last_status = message
	return result


func _oxygen_reading(plot: Dictionary) -> String:
	const READINGS := {"off": "已关阀", "standby": "等待根区需要供氧", "flowing": "本小时已用 1 单位工业氧气", "empty": "供氧仓无可用氧气"}
	return READINGS[plot["oxygen_state"]]


func status(instance_id: int = 0) -> String:
	return str(plots.get(instance_id, {}).get("status", _last_status))


func snapshot() -> Dictionary:
	var saved: Dictionary = {}
	for instance_id: int in plots:
		saved[str(instance_id)] = plots[instance_id].duplicate(true)
	return saved


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var restored: Dictionary[int, Dictionary] = {}
	var validation := Settlement.new()
	for key: Variant in data:
		if not key is String or not key.is_valid_int():
			return false
		var instance_id := int(key)
		var saved: Variant = data[key]
		if instance_id <= 0 or str(instance_id) != key or not saved is Dictionary or not saved.get("status") is String:
			return false
		var payload := validation.snapshot()
		for property: String in PLOT_FIELDS:
			payload[property] = saved.get(property)
		payload["hour"] = saved.get("hour")
		if not validation.restore(payload):
			return false
		if validation.crop.is_empty() and (validation.growth != 0.0 or validation.crop_stress != 0.0):
			return false
		var plot: Dictionary = {"hour": validation.last_hour, "status": saved["status"]}
		var equipment: Variant = saved.get("equipment", "fertile_bed" if validation.soil_kind == "fertile" else "topsoil_bed")
		var vents: Variant = saved.get("vents_open", true)
		var aeration: Variant = saved.get("aeration_on", false)
		var oxygen_state: Variant = saved.get("oxygen_state", "off")
		var oxygen_used: Variant = saved.get("oxygen_used", 0)
		if not equipment is String or not _is_field(equipment) or not vents is bool or not aeration is bool:
			return false
		var required_seed := seed_action_for(equipment)
		if not required_seed.is_empty() and not validation.crop.is_empty():
			var prefix := SELECTED_PREFIX if validation.planted_tier > 0 else "farm_"
			if required_seed != prefix + validation.crop:
				return false
		if oxygen_state not in ["off", "standby", "flowing", "empty"] or not validation._valid_count(oxygen_used):
			return false
		plot.merge({"equipment": equipment, "vents_open": vents, "aeration_on": aeration, "oxygen_state": oxygen_state, "oxygen_used": int(oxygen_used)})
		if equipment == RICE_PADDY and not _restore_irrigation(saved, plot, validation):
			return false
		_copy_plot(validation, plot)
		restored[instance_id] = plot
	plots = restored
	_last_status = ""
	return true


func _restore_irrigation(saved: Dictionary, plot: Dictionary, validation) -> bool:
	var path: Variant = saved.get("irrigation_path", [])
	var open: Variant = saved.get("irrigation_open", false)
	var used: Variant = saved.get("irrigation_used", 0)
	var standing: Variant = saved.get("standing_water", 0)
	var state: Variant = saved.get("irrigation_state", "unlinked")
	if not path is Array or path.size() > 625 or path.size() == 1 or not open is bool:
		return false
	if not validation._valid_count(used) or not validation._valid_count(standing) or standing > PADDY_TARGET_LITERS or standing > used:
		return false
	if state not in ["unlinked", "closed", "ready", "flowing", "reserve", "frozen"]:
		return false
	if path.is_empty() and (open or used != 0 or state not in ["unlinked", "frozen"]):
		return false
	if not path.is_empty() and (state == "unlinked" or (open and state == "closed") or (not open and state in ["ready", "flowing", "reserve"])):
		return false
	var trail: Array = []
	var visited := {}
	var previous := Vector2i.ZERO
	for raw: Variant in path:
		if not raw is Array or raw.size() != 2:
			return false
		if not (raw[0] is int or raw[0] is float) or not (raw[1] is int or raw[1] is float):
			return false
		if not is_finite(float(raw[0])) or not is_finite(float(raw[1])) or absf(float(raw[0])) > Construction.MAX_GRID or absf(float(raw[1])) > Construction.MAX_GRID:
			return false
		var point := Vector2i(int(raw[0]), int(raw[1]))
		if point.x != raw[0] or point.y != raw[1] or visited.has(point):
			return false
		if not trail.is_empty() and absi(point.x - previous.x) + absi(point.y - previous.y) != 1:
			return false
		previous = point
		visited[point] = true
		trail.append([point.x, point.y])
	plot.merge({"irrigation_path": trail, "irrigation_open": open, "irrigation_used": int(used),
		"standing_water": int(standing), "irrigation_state": state})
	return true


func _new_plot(equipment: String, hour: int) -> Dictionary:
	var soil_kind: String = FIELD_TYPES.get(equipment, "normal")
	if equipment in [MUSHROOM_CELLAR, TREE_PLANTER]:
		soil_kind = "fertile"
	var soil: Dictionary = Settlement.SOILS[soil_kind]
	var plot := {
		"crop": "", "growth": 0.0, "moisture": soil["moisture"], "salts": 5.0,
		"nutrients": soil["nutrients"], "soil_kind": soil_kind, "planted_tier": 0,
		"salt_exposure": 0.0, "crop_stress": 0.0, "hour": hour,
		"status": "苗床等待播种。", "equipment": equipment, "vents_open": true,
		"aeration_on": false, "oxygen_state": "off", "oxygen_used": 0,
	}
	if equipment == RICE_PADDY:
		plot.merge({"irrigation_path": [], "irrigation_open": false, "irrigation_used": 0,
			"standing_water": 0, "irrigation_state": "unlinked"})
	return plot


func _apply_plot(plot: Dictionary, rules) -> void:
	for property: String in PLOT_FIELDS:
		rules.set(property, plot[property])


func _copy_plot(rules, plot: Dictionary) -> void:
	for property: String in PLOT_FIELDS:
		var value: Variant = rules.get(property)
		# Keep the same precision before and after JSON parsing for deterministic steps.
		plot[property] = snappedf(value, PLOT_PRECISION) if value is float else value


func _hour(tick: int) -> int:
	@warning_ignore("integer_division")
	var hour := tick / Settlement.TICKS_PER_HOUR
	return hour


class GreenhouseWeather extends RefCounted:
	var condition := "clear"
	var temperature_c: float
	var wind_kmh: float
	var precipitation_mm_per_hour := 0.0
	var hour: int
	var ventilated: bool

	func _init(outside, vents_open: bool) -> void:
		hour = outside.hour
		ventilated = vents_open
		wind_kmh = minf(5.0, outside.wind_kmh * (0.20 if vents_open else 0.05))
		var sunny: bool = outside.condition == "clear"
		var daylight := hour >= 6 and hour <= 18
		var warmth := (3.0 if sunny else 1.0) if vents_open else (9.0 if sunny else 5.0)
		temperature_c = outside.temperature_c + (warmth if daylight else (0.8 if vents_open else 3.0))

	func is_frozen() -> bool:
		return temperature_c <= 0.0


class MushroomWeather extends RefCounted:
	var condition := "overcast"
	var temperature_c: float
	var wind_kmh := 0.0
	var precipitation_mm_per_hour := 0.0
	var hour: int

	func _init(outside) -> void:
		hour = outside.hour
		temperature_c = outside.temperature_c + 2.0

	func is_frozen() -> bool:
		return temperature_c <= 0.0
