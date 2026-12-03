extends RefCounted

const Catalog = preload("res://Data/Aquaculture/animal_industry_catalog.gd")
const AnimalFood = preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const REST_TICKS := 28
const REST_GAIN := 3
const WORK_THRESHOLD := 62
const MAX_RATIONS := 4
const MAX_SAVED_COUNT := 2147483647

var stations: Dictionary = {}
var status := ""


func action(device_id: String, command: String, tick: int, industry, inventory: Dictionary, instance_id: int) -> bool:
	var device: Dictionary = Catalog.DEVICES.get(device_id, {})
	if device.is_empty() or instance_id < 0 or tick < 0:
		return _blocked("找不到这座生物工位。")
	var key := _key(device_id, instance_id)
	if command == "welcome":
		if stations.has(key):
			return _blocked("已有%s在这里休息。" % device["animal"])
		stations[key] = {"rations": 0, "wellbeing": 90, "rest_since": tick, "ready_at": tick, "cycles": 0}
		status = "%s已来到工位休息。投喂后可开始第一班。" % device["animal"]
		return true
	if not stations.has(key):
		return _blocked("先邀请%s使用这处工位。" % device["animal"])
	var station: Dictionary = stations[key]
	_settle_rest(station, tick)
	match command:
		"release":
			stations.erase(key)
			status = "%s已离开工位。" % device["animal"]
			return true
		"feed":
			return _feed(station, device, inventory)
		"work":
			return _work(station, device, tick, industry)
	return _blocked("找不到这项生物工位操作。")


func station_status(device_id: String, tick: int, instance_id: int) -> String:
	var device: Dictionary = Catalog.DEVICES.get(device_id, {})
	if device.is_empty():
		return ""
	var station: Dictionary = stations.get(_key(device_id, instance_id), {})
	var diet_name: String = AnimalFood.ITEM_NAMES[device["diet"]]
	if station.is_empty():
		return "%s等候%s到访 · 饲料 %s" % [device["name"], device["animal"], diet_name]
	var wellbeing := _rested_wellbeing(station, tick)
	var wait_ticks := maxi(0, int(station["ready_at"]) - tick)
	var ready_text := "待开工"
	if wait_ticks > 0 or wellbeing < WORK_THRESHOLD:
		ready_text = "休养中"
	elif int(station["rations"]) == 0:
		ready_text = "等候投喂"
	return "%s · %s · 体况 %d · 饲料 %s %d/%d · 已完成 %d 批" % [
		device["animal"], ready_text, wellbeing, diet_name, station["rations"], MAX_RATIONS, station["cycles"],
	]


func _feed(station: Dictionary, device: Dictionary, inventory: Dictionary) -> bool:
	var diet: String = device["diet"]
	if int(station["rations"]) > MAX_RATIONS - 2:
		return _blocked("工位饲料已足够，等用掉后再添。")
	if int(inventory.get(diet, 0)) <= 0:
		return _blocked("缺少饲料%s。" % AnimalFood.ITEM_NAMES[diet])
	inventory[diet] -= 1
	station["rations"] += 2
	station["wellbeing"] = mini(100, int(station["wellbeing"]) + 8)
	status = "已投喂 1 份%s。" % AnimalFood.ITEM_NAMES[diet]
	return true


func _work(station: Dictionary, device: Dictionary, tick: int, industry) -> bool:
	if tick < int(station["ready_at"]) or int(station["wellbeing"]) < WORK_THRESHOLD:
		return _blocked("%s正在休养。" % device["animal"])
	if int(station["rations"]) == 0:
		return _blocked("请先投喂%s。" % device["animal"])
	if not industry.execute(device["recipe"]):
		return _blocked(industry.status)
	station["rations"] -= 1
	station["wellbeing"] -= int(device["effort"])
	station["rest_since"] = tick
	station["ready_at"] = tick + int(device["cooldown"])
	station["cycles"] += 1
	status = industry.status
	return true


func _rested_wellbeing(station: Dictionary, tick: int) -> int:
	@warning_ignore("integer_division")
	var rests := maxi(0, tick - int(station["rest_since"])) / REST_TICKS
	return mini(100, int(station["wellbeing"]) + rests * REST_GAIN)


func _settle_rest(station: Dictionary, tick: int) -> void:
	var elapsed := maxi(0, tick - int(station["rest_since"]))
	station["wellbeing"] = _rested_wellbeing(station, tick)
	station["rest_since"] = tick - elapsed % REST_TICKS


func _key(device_id: String, instance_id: int) -> String:
	return "%s:%d" % [device_id, instance_id]


func _blocked(reason: String) -> bool:
	status = reason
	return false


func snapshot() -> Dictionary:
	return stations.duplicate(true)


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var loaded := {}
	for key: Variant in data:
		if not key is String:
			return false
		var parts: PackedStringArray = key.split(":")
		if parts.size() != 2 or not Catalog.DEVICES.has(parts[0]) or not parts[1].is_valid_int() or int(parts[1]) < 0:
			return false
		var station: Variant = data[key]
		if not station is Dictionary or not _count(station.get("rations"), MAX_RATIONS) or not _count(station.get("wellbeing"), 100):
			return false
		if not _count(station.get("rest_since"), MAX_SAVED_COUNT) or not _count(station.get("ready_at"), MAX_SAVED_COUNT) or not _count(station.get("cycles"), MAX_SAVED_COUNT):
			return false
		loaded[key] = {"rations": int(station["rations"]), "wellbeing": int(station["wellbeing"]),
			"rest_since": int(station["rest_since"]), "ready_at": int(station["ready_at"]), "cycles": int(station["cycles"])}
	stations = loaded
	return true


func _count(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floorf(float(value)) and value >= 0 and value <= maximum
