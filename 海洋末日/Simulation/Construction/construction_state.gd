extends RefCounted

const Catalog = preload("res://Data/Construction/equipment_catalog.gd")
const MaterialCatalog = preload("res://Data/Construction/material_catalog.gd")
const MODES := ["deck", "floating"]
const CARDINAL: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const WOOD_LOAD := 95
const STEEL_LOAD := 180
const MAX_GRID := 30
const MAX_STOCK := 100_000

var installations: Dictionary = {}
var materials: Dictionary = MaterialCatalog.STARTING.duplicate()
var latest_id := 0
var _last_tick := 0
var _recovered_crates := 0


func import_material(material_id: String, amount: int) -> bool:
	if not Catalog.materials().has(material_id) or amount <= 0:
		return false
	if int(materials.get(material_id, 0)) + amount > MAX_STOCK:
		return false
	materials[material_id] = int(materials.get(material_id, 0)) + amount
	return true


func receive_industrial_product(industry, industrial_id: String) -> bool:
	var consignment: Dictionary = Catalog.INDUSTRIAL_CONSIGNMENTS.get(industrial_id, {})
	if consignment.is_empty():
		return false
	var stock_id: String = consignment["id"]
	var amount: int = consignment["amount"]
	if int(materials.get(stock_id, 0)) + amount > MAX_STOCK or not industry.withdraw(industrial_id, 1):
		return false
	return import_material(stock_id, amount)


func supply_sealed_core(industry) -> bool:
	if int(materials.get("sealed_core", 0)) == 0 or not industry.deposit("sealed_core", 1):
		return false
	materials["sealed_core"] -= 1
	return true


func recover_manifest() -> Dictionary:
	var package: Dictionary = MaterialCatalog.SALVAGE_MANIFESTS[_recovered_crates % MaterialCatalog.SALVAGE_MANIFESTS.size()]
	_recovered_crates += 1
	var admitted := {}
	for material_id: String in package:
		var received := mini(int(package[material_id]), MAX_STOCK - int(materials.get(material_id, 0)))
		if received > 0 and import_material(material_id, received):
			admitted[material_id] = received
	return admitted


func cells_for(equipment_id: String, origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var definition := Catalog.get_equipment(equipment_id)
	if definition.is_empty():
		return cells
	var span: Vector2i = definition["footprint"]
	for x in range(span.x):
		for z in range(span.y):
			cells.append(origin + Vector2i(x, z))
	return cells


func world_position(instance_id: int) -> Vector3:
	var installation: Dictionary = installations.get(instance_id, {})
	if installation.is_empty():
		return Vector3.ZERO
	var definition := Catalog.get_equipment(installation["equipment"])
	var footprint: Vector2i = definition["footprint"]
	var origin: Vector2i = installation["cell"]
	return Vector3(origin.x + (footprint.x - 1) * 0.5, 0.0, origin.y + (footprint.y - 1) * 0.5)


func installation_at(cell: Vector2i, ignore_id := 0) -> int:
	for instance_id: int in installations:
		if instance_id == ignore_id:
			continue
		var installation: Dictionary = installations[instance_id]
		if cell in cells_for(installation["equipment"], installation["cell"]):
			return instance_id
	return 0


func has_equipment(equipment_id: String) -> bool:
	for installation: Dictionary in installations.values():
		if installation["equipment"] == equipment_id:
			return true
	return false


func total_cost(equipment_id: String, mode: String) -> Dictionary:
	var definition := Catalog.get_equipment(equipment_id)
	if mode not in definition.get("mounts", []):
		return {}
	var cost: Dictionary = definition["cost"].duplicate()
	if mode == "floating":
		for material_id: String in definition["float_cost"]:
			cost[material_id] = int(cost.get(material_id, 0)) + int(definition["float_cost"][material_id])
	return cost


func placement_reason(equipment_id: String, mode: String, cell: Vector2i, decks: Dictionary, buildings: Dictionary = {}, steel_decks: Dictionary = {}, moving_id := 0) -> String:
	var definition := Catalog.get_equipment(equipment_id)
	if definition.is_empty() or mode not in MODES:
		return "请选择设备和安装形式。"
	if mode not in definition["mounts"]:
		return "此蓝图使用独立浮台，请移到相邻水面。" if definition.get("floating_only", false) else "这台设备需要固定在甲板支座上。"
	if moving_id == 0 and definition.get("single_instance", false) and has_equipment(equipment_id):
		return "船上已安装%s。" % definition["name"]
	var cells := cells_for(equipment_id, cell)
	var tile_mass := ceili(float(definition["mass_kg"]) / cells.size())
	var reaches_deck := false
	for slot: Vector2i in cells:
		if absi(slot.x) > MAX_GRID or absi(slot.y) > MAX_GRID:
			return "设备占地超出可施工水域。"
		if buildings.has(slot) or installation_at(slot, moving_id) > 0:
			return "设备占地与现有设备重叠。"
		if mode == "deck":
			if not decks.has(slot):
				return "甲板设备需要完整的承重面。"
			var capacity := STEEL_LOAD if steel_decks.has(slot) else WOOD_LOAD
			if tile_mass > capacity:
				return "每格承重需要 %d kg，当前支撑不足。请铺设钢格栅或改用浮式底座。" % tile_mass
		else:
			if decks.has(slot):
				return "浮式设备占地必须在水面。"
			for direction: Vector2i in CARDINAL:
				if decks.has(slot + direction):
					reaches_deck = true
	if mode == "floating" and not reaches_deck:
		return "浮式设备至少有一格须与甲板相邻，才能接驳。"
	return "" if moving_id > 0 else _missing_stock(total_cost(equipment_id, mode))


func build(equipment_id: String, mode: String, cell: Vector2i, decks: Dictionary, buildings: Dictionary = {}, steel_decks: Dictionary = {}) -> String:
	var reason := placement_reason(equipment_id, mode, cell, decks, buildings, steel_decks)
	if not reason.is_empty():
		return reason
	var billed := total_cost(equipment_id, mode)
	for material_id: String in billed:
		materials[material_id] -= billed[material_id]
	latest_id += 1
	var is_population_site: bool = Catalog.get_equipment(equipment_id)["operation"]["kind"] == "population"
	installations[latest_id] = {
		"id": latest_id, "equipment": equipment_id, "mode": mode, "cell": cell,
		"active": false, "next_tick": _last_tick, "cycles": 0, "status": "设施已开放。" if is_population_site else "已安装，等待派工。",
	}
	return ""


func set_enabled(instance_id: int, value: bool) -> bool:
	if not installations.has(instance_id):
		return false
	var installation: Dictionary = installations[instance_id]
	var definition := Catalog.get_equipment(installation["equipment"])
	if definition["operation"]["kind"] != "batch":
		return false
	if installation["active"] == value:
		return true
	installation["active"] = value
	if value:
		installation["next_tick"] = maxi(_last_tick + 1, installation["next_tick"])
	installation["status"] = "等待班次。" if value else "调度已停用。"
	return true


func action(instance_id: int, industry = null, settlement = null, weather = null, potable_liters: int = 0) -> String:
	if not installations.has(instance_id):
		return "设备尚未安装。"
	var installation: Dictionary = installations[instance_id]
	var operation: Dictionary = Catalog.get_equipment(installation["equipment"])["operation"]
	if _last_tick < int(installation["next_tick"]):
		return "设备仍在工序间歇。"
	var status := _perform(operation, industry, settlement, weather, potable_liters)
	installation["next_tick"] = _last_tick + int(operation["interval_ticks"])
	if status.is_empty():
		installation["cycles"] += 1
		var products: PackedStringArray = PackedStringArray()
		for material_id: String in operation["output"]:
			products.append("%s × %d" % [MaterialCatalog.name_for(material_id), operation["output"][material_id]])
		installation["status"] = "完成一批，产出 " + "、".join(products) if not products.is_empty() else "完成一批。"
	else:
		installation["status"] = status
	return status


func step(tick: int, industry = null, settlement = null, weather = null) -> void:
	if tick <= _last_tick:
		return
	_last_tick = tick
	for instance_id: int in installations:
		var data: Dictionary = installations[instance_id]
		if data["active"] and tick >= int(data["next_tick"]):
			action(instance_id, industry, settlement, weather)


func _perform(operation: Dictionary, industry, settlement, weather, potable_liters: int) -> String:
	var process: String = operation["action"]
	match operation["kind"]:
		"industry":
			if industry == null:
				return "工业总线未接入。"
			return "" if industry.execute(process) else industry.status
		"settlement":
			if settlement == null or weather == null:
				return "人员与气象数据未接入。"
			return "" if settlement.action(process, weather, potable_liters, industry) else settlement.status
		"aquaculture":
			return "请在物种或厨房工单上选择作业。"
		"revival":
			return "请在复育舱的现场工位操作。"
		"expedition":
			return "请在远征海图上安排出航。"
		"trade":
			return "请在贸易栈桥上交割货物。"
		"decor":
			return "甲板装饰已就位。"
		"batch":
			return _process_batch(operation, industry)
	return "设备未绑定工序。"


func _process_batch(operation: Dictionary, industry) -> String:
	var fault := _missing_stock(operation["input"])
	if not fault.is_empty():
		return fault
	for material_id: String in operation["output"]:
		if int(materials.get(material_id, 0)) + int(operation["output"][material_id]) > MAX_STOCK:
			return "%s货位已满。" % MaterialCatalog.name_for(material_id)
	var power: int = operation.get("power", 0)
	if power > 0 and (industry == null or not industry.supply_electric_load(power)):
		return "缺少 %d 单位电能。" % power
	for material_id: String in operation["input"]:
		materials[material_id] -= operation["input"][material_id]
	for material_id: String in operation["output"]:
		import_material(material_id, operation["output"][material_id])
	return ""


func _missing_stock(cost: Dictionary) -> String:
	var shortage := PackedStringArray()
	for material_id: String in cost:
		var missing := int(cost[material_id]) - int(materials.get(material_id, 0))
		if missing > 0:
			shortage.append("%s × %d" % [MaterialCatalog.name_for(material_id), missing])
	return "" if shortage.is_empty() else "缺少：" + "、".join(shortage) + "。"


func snapshot() -> Dictionary:
	var records: Array[Dictionary] = []
	for instance_id: int in installations:
		var data: Dictionary = installations[instance_id].duplicate()
		var address: Vector2i = data["cell"]
		data["cell"] = [address.x, address.y]
		records.append(data)
	return {"materials": materials.duplicate(), "installations": records, "last_tick": _last_tick, "latest_id": latest_id, "recovered_crates": _recovered_crates}


func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return true
	var stock: Variant = data.get("materials")
	var records: Variant = data.get("installations")
	if not stock is Dictionary or not records is Array or not _integer(data.get("last_tick"), 0, 2147483647) or not _integer(data.get("latest_id"), 0, 2147483647):
		return false
	if not _integer(data.get("recovered_crates", 0), 0, 2147483647):
		return false
	var loaded_stock := {}
	for key in stock:
		if not Catalog.materials().has(key) or not _integer(stock[key], 0, MAX_STOCK):
			return false
		loaded_stock[key] = int(stock[key])
	var loaded_installs := {}
	var occupied := {}
	var unique_equipment := {}
	for record: Variant in records:
		if not record is Dictionary:
			return false
		var equipment: Variant = record.get("equipment")
		var mode: Variant = record.get("mode")
		var address: Variant = record.get("cell")
		if not equipment is String:
			return false
		var definition := Catalog.get_equipment(equipment)
		if mode not in definition.get("mounts", []):
			return false
		if definition.get("single_instance", false):
			if unique_equipment.has(equipment):
				return false
			unique_equipment[equipment] = true
		var operation: Dictionary = definition["operation"]
		if not record.get("active") is bool or (record["active"] and operation["kind"] != "batch") or not record.get("status") is String:
			return false
		if not _integer(record.get("id"), 1, int(data["latest_id"])) or not _integer(record.get("next_tick"), 0, 2147483647) or not _integer(record.get("cycles"), 0, 2147483647):
			return false
		if not address is Array or address.size() != 2 or not _integer(address[0], -MAX_GRID, MAX_GRID) or not _integer(address[1], -MAX_GRID, MAX_GRID):
			return false
		var instance_id := int(record["id"])
		if loaded_installs.has(instance_id):
			return false
		var cell := Vector2i(int(address[0]), int(address[1]))
		for covered in cells_for(equipment, cell):
			if occupied.has(covered) or absi(covered.x) > MAX_GRID or absi(covered.y) > MAX_GRID:
				return false
			occupied[covered] = true
		loaded_installs[instance_id] = {
			"id": instance_id, "equipment": equipment, "mode": mode, "cell": cell,
			"active": record["active"], "next_tick": int(record["next_tick"]),
			"status": record["status"], "cycles": int(record["cycles"]),
		}
	materials = loaded_stock
	installations = loaded_installs
	_last_tick = int(data["last_tick"])
	latest_id = int(data["latest_id"])
	_recovered_crates = int(data.get("recovered_crates", 0))
	return true


func _integer(value: Variant, min_value: int, max_value: int) -> bool:
	if not value is int and not value is float:
		return false
	var number := float(value)
	return is_finite(number) and number == floor(number) and number >= min_value and number <= max_value
