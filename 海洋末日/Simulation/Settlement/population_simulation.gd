extends RefCounted

const Equipment := preload("res://Data/Construction/equipment_catalog.gd")
const STARTING_POPULATION := 2
const INTAKE_INTERVAL := 600
const MAX_SAVED_POPULATION := 100_000
const CONTACT_IDS := ["xia_he", "qin_yan", "yan_tao", "zhu_hui", "mi_li", "lin_che"]

var ordinary := STARTING_POPULATION
var _recruited: Array[String] = []
var _next_admission_tick := 0


func total() -> int:
	return ordinary + recruited_count()


func recruited_count() -> int:
	return _recruited.size()


func capacity(construction) -> int:
	return _space(construction).x


func beds(construction) -> int:
	return _space(construction).y


func step(tick: int, construction) -> int:
	if _next_admission_tick > tick:
		return 0
	var space := _space(construction)
	if space.y == 0 or total() >= space.x - _reserved_berths():
		_next_admission_tick = 0
		return 0
	if _next_admission_tick == 0:
		_next_admission_tick = tick + INTAKE_INTERVAL
		return 0
	ordinary += 1
	_next_admission_tick = tick + INTAKE_INTERVAL
	return 1


func intake_status(tick: int, construction) -> String:
	var space := _space(construction)
	if space.y == 0:
		return "先锚泊一座浮式避难所，才能接纳来投靠的居民。"
	if total() >= space.x:
		return "现有住处已经住满，扩建后可继续接纳居民。"
	if total() >= space.x - _reserved_berths():
		return "最后一个住处留给电台邀约的专员。"
	var remaining := clampi(_next_admission_tick - tick, 1, INTAKE_INTERVAL) if _next_admission_tick > 0 else INTAKE_INTERVAL
	return "下一名候船居民预计在 %d 游戏分钟后靠泊。" % ceili(remaining * 60.0 / INTAKE_INTERVAL)


func contact_status(id: String, world, trade) -> Dictionary:
	if id in _recruited:
		return {"state": "joined", "requirements": []}
	if id not in CONTACT_IDS:
		return {"state": "locked", "requirements": []}
	var requirements := _contact_requirements(id, world, trade)
	var space := _space(world.construction)
	var free := maxi(0, space.x - total()) if space.y > 0 else 0
	requirements.append(_requirement("浮式避难所可安排住处（%d 个空位）" % free, free > 0))
	var state := "ready"
	for requirement: Dictionary in requirements:
		if not requirement["met"]:
			state = "locked"
			break
	return {"state": state, "requirements": requirements}


func recruit(id: String, world, trade) -> bool:
	if contact_status(id, world, trade)["state"] != "ready":
		return false
	_recruited.append(id)
	return true


func snapshot() -> Dictionary:
	return {"ordinary": ordinary, "recruited": _recruited.duplicate(), "next_admission_tick": _next_admission_tick}


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var count: Variant = data.get("ordinary", STARTING_POPULATION)
	var admission: Variant = data.get("next_admission_tick", 0)
	var members: Variant = data.get("recruited", [])
	if not _saved_integer(count, STARTING_POPULATION, MAX_SAVED_POPULATION) or not _saved_integer(admission, 0, 2_147_483_647) or not members is Array:
		return false
	var normalized: Array[String] = []
	for id: Variant in members:
		if not id is String or id not in CONTACT_IDS or id in normalized:
			return false
		normalized.append(id)
	ordinary = int(count)
	_recruited = normalized
	_next_admission_tick = int(admission)
	return true


func _space(construction) -> Vector2i:
	var space := Vector2i(STARTING_POPULATION, 0)
	for installation: Dictionary in construction.installations.values():
		var definition := Equipment.get_equipment(installation["equipment"])
		var added := int(definition.get("population_capacity", 0))
		space.x += added
		if definition.get("population_housing", false):
			space.y += added
	return space


func _reserved_berths() -> int:
	return 1 if recruited_count() < CONTACT_IDS.size() else 0


func _contact_requirements(id: String, world, trade) -> Array[Dictionary]:
	match id:
		"xia_he":
			var reputation := int(trade.reputation) if trade != null else 0
			return [
				_requirement("建成贸易转运栈桥", world.construction.has_equipment("trade_port")),
				_requirement("交付订单，港口声誉达到 1（当前 %d）" % reputation, reputation >= 1),
			]
		"qin_yan":
			return [_requirement("完成赤脊岛的实地勘察", world.expedition.survey_log.has("ridge"))]
		"yan_tao":
			var power := maxi(int(world.industry.energy["electric"]), int(world.industry.electric_delivered))
			return [
				_requirement("装好轴功发电机", world.construction.has_equipment("hand_dynamo")),
				_requirement("船电入库或累计供电至少 4 单位（当前 %d）" % power, power >= 4),
			]
		"zhu_hui":
			var liters := int(world.freshwater_total) + int(world.station.freshwater) + int(world.station.delivered_total)
			return [
				_requirement("建成包扎护理台", world.construction.has_equipment("first_aid_post")),
				_requirement("累计制得至少 5 L 淡水（当前 %d L）" % liters, liters >= 5),
			]
		"mi_li":
			var stocked := int(world.aquaculture.total_stocked("mackerel"))
			return [_requirement("在半开放养鱼围栏放养至少一尾鱼（当前 %d）" % stocked, stocked > 0 and world.construction.has_equipment("fish_pen"))]
		"lin_che":
			return [_requirement("把石灯沉城的舟山泵站记录卸货登记", world.expedition.discoveries.has("city_record"))]
	return []


func _requirement(caption: String, met: bool) -> Dictionary:
	return {"caption": caption, "met": met}


func _saved_integer(value: Variant, minimum: int, maximum: int) -> bool:
	if not (value is int or value is float) or not is_finite(float(value)):
		return false
	return value >= minimum and value <= maximum and value == floorf(float(value))
