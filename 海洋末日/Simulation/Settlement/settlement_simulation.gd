extends RefCounted

const STOCK := {
	"bandage": 2, "antiseptic": 1, "saline": 2, "splint": 1, "blanket": 1, "cloth": 4,
	"seed_wheat": 3, "seed_potato": 2, "seed_greens": 4, "seed_rice": 2,
	"rice": 0,
	"mushroom_spawn": 0, "mushroom": 0, "tree_seed": 0, "timber": 0,
	"grain": 0, "potato": 0, "greens": 0, "compost": 2, "plant_scraps": 0,
	"worn_splint": 0, "used_blanket": 0,
}
const CROPS := {
	"wheat": {"name": "小麦", "seed": "seed_wheat", "food": "grain", "minimum": 5.0, "optimum": 20.0, "moisture": 42.0, "salt_limit": 48.0, "fertility": 34.0, "hours": 100.0, "yield": 6},
	"potato": {"name": "马铃薯", "seed": "seed_potato", "food": "potato", "minimum": 4.0, "optimum": 17.0, "moisture": 58.0, "salt_limit": 36.0, "fertility": 54.0, "hours": 112.0, "yield": 7},
	"greens": {"name": "叶菜", "seed": "seed_greens", "food": "greens", "minimum": 3.0, "optimum": 16.0, "moisture": 61.0, "salt_limit": 30.0, "fertility": 42.0, "hours": 54.0, "yield": 4},
	"rice": {"name": "水稻", "seed": "seed_rice", "food": "rice", "minimum": 10.0, "optimum": 23.0, "moisture": 82.0, "salt_limit": 24.0, "fertility": 40.0, "hours": 42.0, "yield": 8, "flooded": true},
	"mushroom": {"name": "平菇", "seed": "mushroom_spawn", "food": "mushroom", "minimum": 7.0, "optimum": 17.0, "moisture": 72.0, "salt_limit": 26.0, "fertility": 34.0, "hours": 40.0, "yield": 5, "shade_crop": true, "specialized": true},
	"tree": {"name": "海岸杨", "seed": "tree_seed", "food": "timber", "minimum": 8.0, "optimum": 19.0, "moisture": 62.0, "salt_limit": 62.0, "fertility": 54.0, "hours": 90.0, "yield": 8, "specialized": true},
}
const FOOD := {
	"grain": {"name": "谷物", "nutrition": 29.0, "thirst": 0.0},
	"potato": {"name": "马铃薯", "nutrition": 24.0, "thirst": 8.0},
	"greens": {"name": "叶菜", "nutrition": 17.0, "thirst": 15.0},
	"rice": {"name": "稻米口粮", "nutrition": 27.0, "thirst": 0.0},
}
const TREATMENTS := {
	"bandage": ["wound", 36.0], "antiseptic": ["irritation", 40.0],
	"saline": ["thirst", 34.0], "splint": ["strain", 42.0], "blanket": ["cold", 46.0],
}
const CARE_JOBS := {
	"medical_reclaim_cloth": {"name": "纤维布", "input": {"plant_scraps": 2}, "output": "cloth", "hours": 6},
	"medical_repair_splint": {"name": "翻修夹板", "input": {"worn_splint": 1, "cloth": 1}, "output": "splint", "hours": 2},
	"medical_prepare_wrap": {"name": "整理保温毯", "input": {"used_blanket": 1}, "output": "blanket", "hours": 3},
}
const CONDITIONS := {"wound": 8.0, "strain": 0.0, "cold": 0.0, "thirst": 0.0, "irritation": 0.0}
const TICKS_PER_HOUR := 600
const REST_SHIFT_HOURS := 3
const COMPOST_BATCH_HOURS := 12
const SELECTION_HOURS := 4
const SELECTION_WATER_LITERS := 2
const MAX_SEED_TIER := 3
const SELECTION_MIN_SALTS := 9.0
const SELECTION_SALT_EXPOSURE := 0.22
const SOILS := {
	"normal": {"name": "普通土壤", "material": "topsoil", "nutrients": 51.0, "moisture": 49.0, "drainage": 24.0, "evaporation": 1.0, "uptake": 1.0},
	"fertile": {"name": "肥沃土壤", "material": "fertile_soil_mix", "nutrients": 88.0, "moisture": 58.0, "drainage": 19.0, "evaporation": 0.79, "uptake": 0.72},
}

var inventory: Dictionary = STOCK.duplicate()
var health: Dictionary = CONDITIONS.duplicate()
var crop := ""
var growth := 0.0
var moisture := 54.0
var salts := 6.0
var nutrients := 72.0
var soil_kind := "normal"
var seed_candidates := {}
var selected_seeds := {}
var planted_tier := 0
var selection_crop := ""
var selection_tier := 0
var selection_hours := 0
var selection_station_id := 0
var selection_preparations: Dictionary = {}
var salt_exposure := 0.0
var fatigue := 0.0
var nutrition := 86.0
var crop_stress := 0.0
var rest_hours := 0
var compost_hours := 0
var care_job := ""
var care_hours := 0
var last_hour := 0
var status := "苗床等待播种。"


func step(tick: int, weather, has_work: bool) -> void:
	var hour := floori(float(tick) / TICKS_PER_HOUR)
	if hour <= last_hour:
		return
	last_hour = hour
	var cold_air: float = weather.temperature_c
	var windy: float = weather.wind_kmh
	var is_resting := rest_hours > 0
	var working := has_work and not is_resting
	nutrition = maxf(0.0, nutrition - (3.0 if working else 1.4))
	if working:
		fatigue = minf(100.0, fatigue + 7.0 + maxf(0.0, 35.0 - nutrition) * 0.09)
		_raise("thirst", 3.0 + maxf(0.0, (cold_air - 23.0) * 0.35))
		_raise("strain", maxf(0.0, (fatigue - 35.0) * 0.08))
		if cold_air < 4.0:
			_raise("cold", (4.0 - cold_air) * 0.55 + windy * 0.12)
		if fatigue >= 80.0 and (weather.condition == "rain" or windy >= 27.0):
			_raise("wound", 2.5)
	else:
		fatigue = maxf(0.0, fatigue - (17.0 if is_resting else 11.0))
		_raise("cold", -10.0 if is_resting else -7.0)
		_raise("strain", -5.0 if is_resting else -3.0)
		_raise("wound", -1.3 if is_resting and nutrition >= 40.0 else -0.45)
	# Weather humidity is expressed as a percentage.
	_raise("irritation", 1.5 if working and health["wound"] > 32.0 and weather.humidity > 74 else -1.75)
	if rest_hours > 0:
		rest_hours -= 1
	if compost_hours > 0:
		compost_hours -= 1
		if compost_hours == 0:
			inventory["compost"] += 1
	if care_hours > 0:
		care_hours -= 1
		if care_hours == 0:
			inventory[CARE_JOBS[care_job]["output"]] += 1
			status = "医务台完成工单「%s」。" % CARE_JOBS[care_job]["name"]
			care_job = ""
	if selection_hours > 0:
		selection_hours -= 1
		if selection_hours == 0:
			var lot: Array = selected_seeds.get(selection_crop, [])
			lot.append(selection_tier)
			selected_seeds[selection_crop] = lot
			status = "%s第 %d 级种子已完成分选。" % [CROPS[selection_crop]["name"], selection_tier]
			selection_crop = ""
			selection_tier = 0
			selection_station_id = 0
	_step_plot(weather)


func _raise(condition: String, change: float) -> void:
	health[condition] = clampf(float(health[condition]) + change, 0.0, 100.0)


func treat(supply: String) -> bool:
	if not TREATMENTS.has(supply) or int(inventory.get(supply, 0)) <= 0:
		status = "医药架缺少该补给。"
		return false
	var treatment: Array = TREATMENTS[supply]
	if float(health[treatment[0]]) <= 0.0:
		status = "当前没有对应症状。"
		return false
	inventory[supply] -= 1
	match supply:
		"splint": inventory["worn_splint"] += 1
		"blanket": inventory["used_blanket"] += 1
	_raise(treatment[0], -float(treatment[1]))
	status = "已领用并登记处理。"
	return true


func medical_status() -> String:
	var shift := "休息剩余 %d 小时" % rest_hours if rest_hours > 0 else "作业效率 %d%%" % roundi(work_efficiency() * 100.0)
	return "创伤 %d · 拉伤 %d · 失温 %d · 缺水 %d · 刺激 %d\n疲劳 %d · 饱食 %d · %s" % [
		roundi(health["wound"]), roundi(health["strain"]), roundi(health["cold"]), roundi(health["thirst"]),
		roundi(health["irritation"]), roundi(fatigue), roundi(nutrition), shift,
	]


func work_efficiency() -> float:
	if rest_hours > 0:
		return 0.0
	var condition := maxf(float(health["wound"]), float(health["strain"]))
	condition = maxf(condition, maxf(float(health["cold"]), float(health["thirst"])))
	condition = maxf(condition, float(health["irritation"]))
	var hunger := maxf(0.0, 72.0 - nutrition)
	return clampf(1.0 - condition * 0.004 - fatigue * 0.0035 - hunger * 0.004, 0.35, 1.0)


func public_inventory() -> Dictionary:
	return inventory.duplicate()


func action(id: String, weather, water: int = 0, industry = null) -> bool:
	if id.begins_with("medical_"):
		if CARE_JOBS.has(id):
			return _start_care_job(id)
		if id == "medical_drink":
			if water < 2 or float(health["thirst"]) < 1.0:
				status = "补饮需要 2 L 淡水，且人员有缺水症状。"
				return false
			_raise("thirst", -25.0)
			status = "已补饮 2 L 淡水。"
			return true
		if id == "medical_rest":
			if rest_hours > 0:
				status = "本班仍在休息。"
				return false
			rest_hours = REST_SHIFT_HOURS
			status = "已安排三小时休息。人力设备暂停供能。"
			return true
		if id == "medical_pack":
			if inventory["cloth"] < 1:
				status = "医药架缺少补给布料。"
				return false
			inventory["cloth"] -= 1
			inventory["bandage"] += 2
			status = "补给布料已加工成两份包扎用品。"
			return true
		return treat(id.trim_prefix("medical_"))
	if id.begins_with("farm_eat_"):
		return _eat(id.trim_prefix("farm_eat_"))
	if id.begins_with("farm_select_"):
		return _start_seed_selection(id.trim_prefix("farm_select_"))
	if id.begins_with("farm_selected_"):
		return _sow(id.trim_prefix("farm_selected_"), weather, true)
	if id.begins_with("farm_soil_"):
		return _replace_soil(id.trim_prefix("farm_soil_"), weather, industry)
	var choice := id.trim_prefix("farm_")
	if CROPS.has(choice):
		if CROPS[choice].get("flooded", false) or CROPS[choice].get("specialized", false):
			status = "这种作物需要专用种植设施。"
			return false
		return _sow(choice, weather)
	match id:
		"farm_water":
			if weather.is_frozen():
				status = "苗床冻结，暂缓浇灌。"
				return false
			if water < 5:
				status = "需要 5 L 淡水。"
				return false
			if moisture >= 94.0:
				status = "土壤已近饱和，可先排水。"
				return false
			moisture = minf(100.0, moisture + 27.0)
			salts = maxf(0.0, salts - 3.5)
			status = "已用淡水浇灌。"
			return true
		"farm_drain":
			if weather.is_frozen() or moisture < 65.0:
				status = "排水需要未冻结且含水达到 65% 的苗床。"
				return false
			moisture -= float(SOILS[soil_kind]["drainage"])
			status = "已从苗床排出积水。"
			return true
		"farm_fertilize":
			return _apply_mineral_fertilizer(weather, industry)
		"farm_organic_amendment":
			if weather.is_frozen() or nutrients > 82.0:
				status = "苗床冻结或养分充足，暂缓添加有机基质。"
				return false
			if industry == null or not industry.exchange_with_settlement({"organic_soil_mix": 1}):
				status = "工业仓需要一份饼粕种植土。"
				return false
			nutrients = minf(100.0, nutrients + 18.0)
			moisture = minf(100.0, moisture + 8.0)
			status = "已补充饼粕基质，增加养分和保水。"
			return true
		"farm_start_compost":
			if compost_hours > 0 or inventory["plant_scraps"] < 2:
				status = "堆肥箱需要空位和两份植物残料。"
				return false
			inventory["plant_scraps"] -= 2
			compost_hours = COMPOST_BATCH_HOURS
			status = "堆肥已入箱，十二小时后可用。"
			return true
		"farm_compost":
			if inventory["compost"] <= 0 or nutrients > 86.0 or weather.is_frozen():
				status = "请检查堆肥库存、土壤肥力和冻结状态。"
				return false
			inventory["compost"] -= 1
			nutrients = minf(100.0, nutrients + 26.0)
			status = "已施入堆肥。"
			return true
		"farm_harvest":
			if crop.is_empty() or growth < 1.0 or weather.is_frozen():
				status = "作物尚未成熟，或苗床冻结。"
				return false
			return _harvest_crop()
	return false


func soil_label() -> String:
	return SOILS[soil_kind]["name"]


func selected_seed_stock(kind: String) -> int:
	return selected_seeds.get(kind, []).size()


func selection_label(kind: String) -> String:
	if kind == selection_crop:
		return "第 %d 级留种分选 · 剩余 %d 小时" % [selection_tier, selection_hours]
	var candidate: int = seed_candidates.get(kind, 0)
	return "可分选第 %d 级候选种子" % candidate if candidate > 0 else "待收获可留种批次"


func selection_preparation(instance_id: int, kind: String) -> Dictionary:
	var preparation: Dictionary = selection_preparations.get(str(instance_id), {})
	return preparation if preparation.get("crop") == kind else {}


func prepare_seed_selection(instance_id: int, kind: String, tool: String, take_water: Callable = Callable()) -> bool:
	if instance_id <= 0 or not CROPS.has(kind) or tool not in ["sample", "seed", "water"]:
		return _selection_message("找不到这项育苗操作。", false)
	if selection_hours > 0 and selection_station_id == instance_id:
		return _selection_message("本台正在育苗，等待当前批次完成。", false)
	var key := str(instance_id)
	var preparation := selection_preparation(instance_id, kind)
	if selection_preparations.has(key) and preparation.is_empty():
		return _selection_message("此育苗台已登记另一种作物。", false)
	var crop_data: Dictionary = CROPS[kind]
	match tool:
		"sample":
			if not preparation.is_empty():
				return _selection_message("试验盆已有收成样品。", false)
			var tier := int(seed_candidates.get(kind, 0))
			if tier == 0 or int(inventory[crop_data["food"]]) < 1:
				return _selection_message("需先取得可留种的收成和一份%s样品。" % crop_data["name"], false)
			inventory[crop_data["food"]] -= 1
			seed_candidates.erase(kind)
			selection_preparations[key] = {"crop": kind, "tier": tier, "stage": "sample"}
			return _selection_message("样品已放入试验盆，可以放种。", true)
		"seed":
			if preparation.get("stage") != "sample":
				return _selection_message("放种前需备好样品，每盆只放一份种子。", false)
			if int(inventory[crop_data["seed"]]) < 1:
				return _selection_message("仓内缺少%s种子。" % crop_data["name"], false)
			inventory[crop_data["seed"]] -= 1
			preparation["stage"] = "seed"
			return _selection_message("种子已入盆，浇水后开始培育。", true)
		"water":
			if preparation.get("stage") != "seed":
				return _selection_message("请先放入样品和种子。", false)
			if selection_hours > 0:
				return _selection_message("仍有一批种子在培育，待完成后再浇水。", false)
			if not take_water.is_valid() or int(take_water.call(SELECTION_WATER_LITERS)) != SELECTION_WATER_LITERS:
				return _selection_message("育苗需要 %d L 淡水。" % SELECTION_WATER_LITERS, false)
			selection_preparations.erase(key)
			_complete_selection_setup(kind, preparation["tier"], instance_id)
			return true
	return false


func _selection_message(message: String, succeeded: bool) -> bool:
	status = message
	return succeeded


func _replace_soil(kind: String, weather, industry) -> bool:
	if not SOILS.has(kind) or kind == soil_kind:
		status = "苗床已经使用这种土壤。"
		return false
	if not crop.is_empty() or weather.is_frozen():
		status = "换土需要空闲且未冻结的苗床。"
		return false
	var soil: Dictionary = SOILS[kind]
	if industry == null or not industry.exchange_with_settlement({soil["material"]: 1}):
		status = "工业仓需要备好一份%s。" % soil["name"]
		return false
	soil_kind = kind
	nutrients = soil["nutrients"]
	moisture = soil["moisture"]
	salts = 5.0
	status = "已更换为%s。排水与保肥特性已更新。" % soil_label()
	return true


func _apply_mineral_fertilizer(weather, industry) -> bool:
	if weather.is_frozen() or nutrients > 77.0:
		status = "苗床冻土或养分充足，暂缓施肥。"
		return false
	if industry == null or not industry.exchange_with_settlement({"mineral_fertilizer": 1}):
		status = "工业仓需要一份矿物肥料。"
		return false
	nutrients = minf(100.0, nutrients + (31.0 if soil_kind == "fertile" else 24.0))
	salts = minf(100.0, salts + 4.0)
	status = "已施入矿物肥料。增加养分，也提高了苗床盐分。"
	return true


func _start_seed_selection(kind: String) -> bool:
	if not CROPS.has(kind) or selection_hours > 0:
		status = "留种台正在处理批次，或未找到这种作物。"
		return false
	var tier: int = seed_candidates.get(kind, 0)
	var definition: Dictionary = CROPS[kind]
	if tier <= 0 or inventory[definition["seed"]] < 1 or inventory[definition["food"]] < 1:
		status = "分选需要留种候选、一份普通种子和一份收获样品。"
		return false
	inventory[definition["seed"]] -= 1
	inventory[definition["food"]] -= 1
	seed_candidates.erase(kind)
	_complete_selection_setup(kind, tier, 0)
	return true


func _complete_selection_setup(kind: String, tier: int, instance_id: int) -> void:
	selection_crop = kind
	selection_tier = tier
	selection_hours = SELECTION_HOURS
	selection_station_id = instance_id
	status = "%s第 %d 级育苗已开始，预计 %d 游戏小时。" % [CROPS[kind]["name"], tier, SELECTION_HOURS]


func _harvest_crop() -> bool:
	var definition: Dictionary = CROPS[crop]
	var harvested := maxi(1, roundi(float(definition["yield"]) * (1.0 - 0.5 * crop_stress)))
	inventory[definition["food"]] += harvested
	inventory[definition["seed"]] += 1
	inventory["plant_scraps"] += 2
	if crop_stress <= 0.35:
		var tier := planted_tier
		if salt_exposure >= SELECTION_SALT_EXPOSURE:
			tier = mini(MAX_SEED_TIER, tier + 1)
		if tier > int(seed_candidates.get(crop, 0)):
			seed_candidates[crop] = tier
	crop = ""
	growth = 0.0
	crop_stress = 0.0
	planted_tier = 0
	salt_exposure = 0.0
	status = "收获 %d 份%s，种子及植物残料已入仓。" % [harvested, definition["name"]]
	return true


func _start_care_job(id: String) -> bool:
	if not care_job.is_empty():
		status = "医务台还有一份工单在处理。"
		return false
	var job: Dictionary = CARE_JOBS[id]
	for material: String in job["input"]:
		if inventory[material] < job["input"][material]:
			status = "药架的备料不足，不能开始这份工单。"
			return false
	for material: String in job["input"]:
		inventory[material] -= job["input"][material]
	care_job = id
	care_hours = job["hours"]
	status = "已登记工单「%s」，%d 小时后入库。" % [job["name"], care_hours]
	return true


func care_job_status() -> String:
	if care_job.is_empty():
		return "医务台可接下一份工单。"
	return "医务台正在处理「%s」，剩余 %d 小时。" % [CARE_JOBS[care_job]["name"], care_hours]


func _eat(food_id: String) -> bool:
	if not FOOD.has(food_id) or int(inventory.get(food_id, 0)) <= 0:
		status = "仓内没有这份口粮。"
		return false
	if nutrition >= 96.0 and float(health["thirst"]) <= 0.0:
		status = "人员已吃饱，口粮留在仓内。"
		return false
	var ration: Dictionary = FOOD[food_id]
	inventory[food_id] -= 1
	inventory["plant_scraps"] += 1
	nutrition = minf(100.0, nutrition + float(ration["nutrition"]))
	_raise("thirst", -float(ration["thirst"]))
	status = "%s已食用。饱食 %d，作业效率 %d%%。" % [
		ration["name"], roundi(nutrition), roundi(work_efficiency() * 100.0),
	]
	return true


func _sow(kind: String, weather, selected: bool = false) -> bool:
	if not CROPS.has(kind):
		return false
	var definition: Dictionary = CROPS[kind]
	var seed_count: int = selected_seed_stock(kind) if selected else inventory[definition["seed"]]
	if not crop.is_empty() or seed_count <= 0 or weather.is_frozen() or weather.temperature_c < definition["minimum"]:
		status = "播种未完成。请检查苗床、种子和气温。"
		return false
	planted_tier = 0
	if selected:
		var lot: Array = selected_seeds[kind]
		var position := lot.find(lot.max())
		planted_tier = lot.pop_at(position)
		if lot.is_empty():
			selected_seeds.erase(kind)
	else:
		inventory[definition["seed"]] -= 1
	crop = kind
	growth = 0.0
	crop_stress = 0.0
	salt_exposure = 0.0
	status = "已播种 %s。" % definition["name"] if not selected else "已播种第 %d 级耐盐%s。" % [planted_tier, definition["name"]]
	return true


func _step_plot(weather) -> void:
	if weather.condition == "rain":
		moisture = minf(100.0, moisture + weather.precipitation_mm_per_hour * 3.1)
		salts = maxf(0.0, salts - 0.17)
	var evaporation: float = (0.35 + maxf(0.0, weather.temperature_c) * 0.045 + weather.wind_kmh * 0.018) * float(SOILS[soil_kind]["evaporation"])
	moisture = maxf(0.0, moisture - evaporation)
	if weather.wind_kmh > 23.0 and weather.condition != "rain":
		salts = minf(100.0, salts + 0.38)
	if crop.is_empty() or growth >= 1.0 or weather.is_frozen():
		return
	var definition: Dictionary = CROPS[crop]
	var conditions := _crop_factors(definition, weather)
	var limiting: float = minf(minf(conditions[0], conditions[1]), minf(conditions[2], conditions[3]))
	crop_stress = clampf(crop_stress + (0.012 if limiting < 0.28 else -0.003), 0.0, 1.0)
	if not definition.get("shade_crop", false) and (weather.hour < 6 or weather.hour > 18):
		return
	var increment: float = conditions[0] * conditions[1] * conditions[2] * conditions[3] / float(definition["hours"])
	var actual_growth := minf(1.0 - growth, increment)
	growth += actual_growth
	if salts >= SELECTION_MIN_SALTS:
		salt_exposure = minf(growth, salt_exposure + actual_growth)
	nutrients = maxf(0.0, nutrients - actual_growth * (26.0 + _selected_seed_uptake()) * float(SOILS[soil_kind]["uptake"]))


func _selected_seed_uptake() -> float:
	return float(planted_tier) * 5.0


func _crop_factors(definition: Dictionary, weather) -> Array[float]:
	var heat := clampf(1.0 - absf(weather.temperature_c - float(definition["optimum"])) / 22.0, 0.0, 1.0)
	var root_air := clampf(minf(moisture / float(definition["moisture"]), (104.0 - moisture) / 27.0), 0.0, 1.0)
	if definition.get("flooded", false):
		root_air = clampf((moisture - 68.0) / 24.0, 0.0, 1.0)
		if weather.temperature_c < float(definition["minimum"]):
			heat = 0.0
	var fertility := clampf(nutrients / (float(definition["fertility"]) + _selected_seed_uptake()), 0.0, 1.0)
	var salinity := clampf(1.0 - salts / (float(definition["salt_limit"]) + float(planted_tier) * 8.0), 0.0, 1.0)
	return [heat, root_air, fertility, salinity]


func crop_status(weather) -> String:
	var name_text: String = CROPS[crop]["name"] if CROPS.has(crop) else "空苗床"
	var phase := "冻结或降雪" if weather.is_frozen() else ("可收获" if growth >= 1.0 else "%d%%" % roundi(growth * 100.0))
	var hint := ""
	if not crop.is_empty() and growth < 1.0 and not weather.is_frozen():
		var factors := _crop_factors(CROPS[crop], weather)
		var limiting := factors.find(factors.min())
		if factors[limiting] < 0.60:
			hint = ["气温偏离适温", "土壤过干或过湿", "肥力不足", "盐分抑制根系"][limiting]
	var compost := "堆肥剩余 %d 小时" % compost_hours if compost_hours > 0 else "堆肥箱空闲"
	return "%s · %s%s\n%s · 含水 %d%% · 盐分 %d · 肥力 %d · 受胁 %d%%\n%s" % [
		name_text, phase, (" · " + hint) if not hint.is_empty() else "",
		soil_label(), roundi(moisture), roundi(salts), roundi(nutrients), roundi(crop_stress * 100.0), compost,
	]


func snapshot() -> Dictionary:
	return {
		"inventory": inventory.duplicate(), "health": health.duplicate(), "crop": crop, "growth": growth,
		"moisture": moisture, "salts": salts, "nutrients": nutrients, "fatigue": fatigue, "hour": last_hour,
		"nutrition": nutrition, "crop_stress": crop_stress, "rest_hours": rest_hours, "compost_hours": compost_hours,
		"care_job": care_job, "care_hours": care_hours,
		"soil_kind": soil_kind, "seed_candidates": seed_candidates.duplicate(), "selected_seeds": selected_seeds.duplicate(true),
		"planted_tier": planted_tier, "salt_exposure": salt_exposure, "selection_crop": selection_crop,
		"selection_tier": selection_tier, "selection_hours": selection_hours,
		"selection_station_id": selection_station_id, "selection_preparations": selection_preparations.duplicate(true),
	}


func restore(saved: Dictionary) -> bool:
	if saved.is_empty():
		return true
	if not saved.get("inventory") is Dictionary or not saved.get("health") is Dictionary:
		return false
	for key in STOCK:
		if key in ["plant_scraps", "worn_splint", "used_blanket", "seed_rice", "rice", "mushroom_spawn", "mushroom", "tree_seed", "timber"] and not saved["inventory"].has(key):
			continue
		if not _valid_count(saved["inventory"].get(key)):
			return false
	for key in CONDITIONS:
		if not _valid_level(saved["health"].get(key), 100.0):
			return false
	for key in ["moisture", "salts", "nutrients", "fatigue"]:
		if not _valid_level(saved.get(key), 100.0):
			return false
	if not _valid_level(saved.get("growth"), 1.0) or not _valid_count(saved.get("hour")):
		return false
	if not _valid_level(saved.get("nutrition", 86.0), 100.0) or not _valid_level(saved.get("crop_stress", 0.0), 1.0):
		return false
	if not _valid_count(saved.get("rest_hours", 0)) or int(saved.get("rest_hours", 0)) > REST_SHIFT_HOURS:
		return false
	if not _valid_count(saved.get("compost_hours", 0)) or int(saved.get("compost_hours", 0)) > COMPOST_BATCH_HOURS:
		return false
	var saved_job: Variant = saved.get("care_job", "")
	var saved_care_hours: Variant = saved.get("care_hours", 0)
	if not saved_job is String or not _valid_count(saved_care_hours):
		return false
	var expected_hours: int = 0 if saved_job.is_empty() else int(CARE_JOBS.get(saved_job, {}).get("hours", -1))
	if (saved_job.is_empty() and saved_care_hours != 0) or (not saved_job.is_empty() and (saved_care_hours < 1 or saved_care_hours > expected_hours)):
		return false
	var species: Variant = saved.get("crop")
	if not species is String or (not species.is_empty() and not CROPS.has(species)):
		return false
	if not _valid_growing_state(saved, species):
		return false
	var preparations: Variant = saved.get("selection_preparations", {})
	var station_id: Variant = saved.get("selection_station_id", 0)
	if not preparations is Dictionary or not _valid_count(station_id):
		return false
	if int(station_id) > 0 and (int(saved.get("selection_hours", 0)) == 0 or preparations.has(str(int(station_id)))):
		return false
	var restored_preparations: Dictionary = {}
	for key: Variant in preparations:
		if not key is String or not key.is_valid_int() or int(key) <= 0 or str(int(key)) != key:
			return false
		var preparation: Variant = preparations[key]
		if not preparation is Dictionary or not CROPS.has(preparation.get("crop")) or not _is_seed_tier(preparation.get("tier")) or preparation.get("stage") not in ["sample", "seed"]:
			return false
		restored_preparations[key] = {"crop": preparation["crop"], "tier": int(preparation["tier"]), "stage": preparation["stage"]}
	for key in STOCK:
		inventory[key] = int(saved["inventory"].get(key, STOCK[key]))
	for key in CONDITIONS:
		health[key] = float(saved["health"][key])
	crop = species
	growth = float(saved["growth"])
	moisture = float(saved["moisture"])
	salts = float(saved["salts"])
	nutrients = float(saved["nutrients"])
	fatigue = float(saved["fatigue"])
	nutrition = float(saved.get("nutrition", 86.0))
	crop_stress = float(saved.get("crop_stress", 0.0))
	rest_hours = int(saved.get("rest_hours", 0))
	compost_hours = int(saved.get("compost_hours", 0))
	care_job = saved_job
	care_hours = int(saved_care_hours)
	soil_kind = saved.get("soil_kind", "normal")
	seed_candidates = saved.get("seed_candidates", {}).duplicate()
	selected_seeds = saved.get("selected_seeds", {}).duplicate(true)
	planted_tier = int(saved.get("planted_tier", 0))
	salt_exposure = float(saved.get("salt_exposure", 0.0))
	selection_crop = saved.get("selection_crop", "")
	selection_tier = int(saved.get("selection_tier", 0))
	selection_hours = int(saved.get("selection_hours", 0))
	selection_station_id = int(station_id)
	selection_preparations = restored_preparations
	last_hour = int(saved["hour"])
	return true


func _valid_growing_state(saved: Dictionary, species: String) -> bool:
	if not SOILS.has(saved.get("soil_kind", "normal")):
		return false
	var assigned: Variant = saved.get("planted_tier", 0)
	var exposure: Variant = saved.get("salt_exposure", 0.0)
	if not _valid_count(assigned) or assigned > MAX_SEED_TIER or not _valid_level(exposure, saved["growth"]) or (species.is_empty() and (assigned != 0 or exposure != 0.0)):
		return false
	var candidates: Variant = saved.get("seed_candidates", {})
	var graded: Variant = saved.get("selected_seeds", {})
	if not candidates is Dictionary or not graded is Dictionary:
		return false
	for kind: Variant in candidates:
		if not CROPS.has(kind) or not _is_seed_tier(candidates[kind]):
			return false
	for kind: Variant in graded:
		var lot: Variant = graded[kind]
		if not CROPS.has(kind) or not lot is Array or lot.is_empty():
			return false
		for tier: Variant in lot:
			if not _is_seed_tier(tier):
				return false
	var job: Variant = saved.get("selection_crop", "")
	var tier: Variant = saved.get("selection_tier", 0)
	var hours: Variant = saved.get("selection_hours", 0)
	if not job is String or not _valid_count(hours) or hours > SELECTION_HOURS:
		return false
	if hours == 0:
		return job.is_empty() and _valid_count(tier) and tier == 0
	return CROPS.has(job) and _is_seed_tier(tier)


func _is_seed_tier(value: Variant) -> bool:
	return _valid_count(value) and value >= 1 and value <= MAX_SEED_TIER


func _valid_level(value: Variant, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 0 and value <= maximum


func _valid_count(value: Variant) -> bool:
	return _valid_level(value, 2147483647.0) and value == floor(value)
