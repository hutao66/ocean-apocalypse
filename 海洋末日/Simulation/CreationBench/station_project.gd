extends RefCounted

const Catalog = preload("res://Data/CreationBench/station_parts.gd")
const SITE := Vector2i(4, 0)
const SITES := [SITE, Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4)]
const DECK_SITES := [Vector2i(1, -2), Vector2i(1, 1), Vector2i(-2, 1), Vector2i(-2, -2)]
const DECK_OFFSETS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]
const SUPPORT_LIQUID_MASS := 80
const SERVICE_LITRES := 30
const RELOCATION_LIMIT := 12

var parts: Dictionary = {}
var links: Array = []
var station_parts: Dictionary = {}
var station_links: Array = []
var site := SITE
var mount_mode := "floating"
var _validated_support := 0
var built := false
var connected := false
var crew_assigned := false
var freshwater := 0
var delivered_total := 0
var feed_drawn := 0
var brine := 0
var wear := 0


func put_part(part_id: String) -> bool:
	if built or not Catalog.PARTS.has(part_id):
		return false
	var socket: String = Catalog.PARTS[part_id]["socket"]
	parts[socket] = part_id
	links.clear()
	return true


func remove_part(socket: String) -> bool:
	if built or not parts.erase(socket):
		return false
	links.clear()
	return true


func set_mount_mode(mode: String) -> bool:
	if built or mode not in ["floating", "deck"]:
		return false
	if mount_mode != mode:
		mount_mode = mode
		site = SITE if is_floating() else DECK_SITES[0]
		links.clear()
	return true


func is_floating() -> bool:
	return mount_mode == "floating"


func installation_mass() -> int:
	var selection := station_parts if built else parts
	var mass := Catalog.FLOAT_FRAME_MASS if is_floating() else Catalog.DECK_FRAME_MASS
	for part_id in selection.values():
		mass += int(Catalog.PARTS[part_id]["kg"])
	return mass


func operating_mass() -> int:
	return installation_mass() + SUPPORT_LIQUID_MASS


func deck_capacity() -> int:
	return _validated_support if built else Catalog.WOOD_TILE_CAPACITY * DECK_OFFSETS.size()


func preview_deck_capacity(decks: Dictionary, buildings: Dictionary, deck_loads: Dictionary = {}, steel_decks: Dictionary = {}) -> int:
	return int(_find_deck_berth(decks, buildings, deck_loads, steel_decks, false).get("capacity", 0))


func compatibility_reason() -> String:
	return _configuration_reason(parts, mount_mode)


static func _configuration_reason(selection: Dictionary, mode: String) -> String:
	if not _parts_valid(selection, true):
		return "六个必选槽位需要有效部件。"
	var selected_filter: Dictionary = Catalog.PARTS[selection["filter"]]
	var selected_pump: Dictionary = Catalog.PARTS[selection["pump"]]
	var pump_tag: String = selected_filter.get("needs_pump", "")
	if not pump_tag.is_empty() and pump_tag not in selected_pump["tags"]:
		return "高压膜架需要带高压标签的泵组。"
	var selected_coupling: Dictionary = Catalog.PARTS[selection["connection_set"]]
	if mode == "floating" and "rigid" in selected_coupling["tags"]:
		return "浮式装置需要可随水面运动的柔性接驳。"
	return ""


func apply_suggestion(part_ids: Array[String]) -> bool:
	if built:
		return false
	var candidate := validated_suggestion(part_ids, mount_mode)
	if candidate.is_empty():
		return false
	parts = candidate
	links.clear()
	return true


static func validated_suggestion(part_ids: Array[String], mode: String) -> Dictionary:
	if mode not in ["floating", "deck"]:
		return {}
	var candidate := {}
	for part_id in part_ids:
		if not Catalog.PARTS.has(part_id):
			return {}
		var socket: String = Catalog.PARTS[part_id]["socket"]
		if candidate.has(socket):
			return {}
		candidate[socket] = part_id
	return candidate if _configuration_reason(candidate, mode).is_empty() else {}


func test_ports() -> bool:
	if not compatibility_reason().is_empty():
		return false
	links = Catalog.LINKS.duplicate(true)
	return true


func fabrication_cost() -> Vector2i:
	var cost := Vector2i(Catalog.FRAME_WOOD if is_floating() else Catalog.DECK_FRAME_WOOD, 0)
	for id in parts.values():
		var definition: Dictionary = Catalog.PARTS[id]
		cost += Vector2i(definition["wood"], definition["metal"])
	return cost


func site_occupied(cell: Vector2i) -> bool:
	if not is_floating():
		return cell - site in DECK_OFFSETS
	return absi(cell.x - site.x) <= 1 and absi(cell.y - site.y) <= 1


func world_position() -> Vector3:
	return Vector3(site.x, 0.0, site.y) * 0.89 if is_floating() else Vector3(site.x + 0.5, 0.0, site.y + 0.5)


func berth_fault(destination: Vector2i, decks: Dictionary, occupied: Dictionary, steel: Dictionary) -> String:
	if crew_assigned:
		return "请先撤回淡化站值班员。"
	if destination == site:
		return ""
	if absi(destination.x) >= RELOCATION_LIMIT or absi(destination.y) >= RELOCATION_LIMIT:
		return "超出船体施工区。"
	if is_floating():
		for x in range(-1, 2):
			for y in range(-1, 2):
				var cell := destination + Vector2i(x, y)
				if decks.has(cell) or occupied.has(cell):
					return "浮式淡化站需要三格见方的空水面。"
		if berth_deck(destination, decks) == Vector2i(100, 100):
			return "淡化站需要紧邻甲板的系泊面。"
	else:
		for offset: Vector2i in DECK_OFFSETS:
			var cell := destination + offset
			if not decks.has(cell) or occupied.has(cell):
				return "淡化站需要四格空置甲板。"
		if _support_at(destination, steel) < operating_mass():
			return "支撑不足。请铺设钢格栅。"
	return ""


func move_berth(destination: Vector2i, decks: Dictionary, occupied: Dictionary, steel: Dictionary) -> bool:
	if not built or not berth_fault(destination, decks, occupied, steel).is_empty():
		return false
	site = destination
	if not is_floating():
		_validated_support = _support_at(destination, steel)
	return true


func berth_deck(destination: Vector2i, decks: Dictionary) -> Vector2i:
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for lane: int in [0, -1, 1]:
			var neighbor := destination + direction * 2 + Vector2i(-direction.y, direction.x) * lane
			if decks.has(neighbor):
				return neighbor
	return Vector2i(100, 100)


func _support_at(destination: Vector2i, steel: Dictionary) -> int:
	for offset: Vector2i in DECK_OFFSETS:
		if not steel.has(destination + offset):
			return Catalog.WOOD_TILE_CAPACITY * DECK_OFFSETS.size()
	return Catalog.STEEL_TILE_CAPACITY * DECK_OFFSETS.size()


func fabricate(wood: int, metal: int, decks: Dictionary, buildings: Dictionary, deck_loads: Dictionary = {}, steel_decks: Dictionary = {}) -> String:
	if built:
		return "淡化站已安装在系泊位。"
	var fault := compatibility_reason()
	if not fault.is_empty():
		return fault
	if links != Catalog.LINKS:
		return "完成端口试接后再施工。"
	var cost := fabrication_cost()
	if wood < cost.x or metal < cost.y:
		return "材料不足。沿海流打捞废木和金属桶。"
	var berth := _find_floating_berth(decks, buildings) if is_floating() else _find_deck_berth(decks, buildings, deck_loads, steel_decks)
	if berth.is_empty():
		return "没有空置的四格甲板或剩余承重不足，试用钢格栅或浮式安装。" if not is_floating() else "四侧系泊水面均已被占用。"
	site = berth["site"]
	_validated_support = int(berth.get("capacity", 0))
	station_parts = parts.duplicate()
	station_links = links.duplicate(true)
	built = true
	return ""


func _find_floating_berth(decks: Dictionary, buildings: Dictionary) -> Dictionary:
	for possible: Vector2i in SITES:
		var clear := true
		for column in range(possible.x - 1, possible.x + 2):
			for row in range(possible.y - 1, possible.y + 2):
				var point := Vector2i(column, row)
				if decks.has(point) or buildings.has(point):
					clear = false
		if clear:
			return {"site": possible}
	return {}


func _find_deck_berth(decks: Dictionary, buildings: Dictionary, deck_loads: Dictionary, steel_decks: Dictionary, require_fit := true) -> Dictionary:
	var loaded_mass := operating_mass()
	var candidates: Array = DECK_SITES.duplicate()
	for cell in decks:
		if cell not in candidates:
			candidates.append(cell)
	var best := {}
	for possible: Vector2i in candidates:
		var available_per_support := Catalog.STEEL_TILE_CAPACITY
		var clear := true
		for offset in DECK_OFFSETS:
			var cell := possible + offset
			if not decks.has(cell) or buildings.has(cell):
				clear = false
				break
			var limit := Catalog.STEEL_TILE_CAPACITY if steel_decks.has(cell) else Catalog.WOOD_TILE_CAPACITY
			available_per_support = mini(available_per_support, limit - maxi(0, int(deck_loads.get(cell, 0))))
		var capacity := available_per_support * DECK_OFFSETS.size()
		if clear and (not require_fit or capacity >= loaded_mass) and capacity > int(best.get("capacity", 0)):
			best = {"site": possible, "capacity": capacity}
	return best


func service_limit() -> int:
	var selection := station_parts if built else parts
	return _service_limit_for(selection)


func _service_limit_for(selection: Dictionary) -> int:
	var value := SERVICE_LITRES
	for part_id in selection.values():
		value += int(Catalog.PARTS[part_id].get("service", 0))
	return maxi(10, value)


func status(free_capacity: int) -> String:
	if not built:
		return "系泊位待用"
	if not connected:
		return "淡水软管未接"
	if wear >= service_limit():
		return "膜组件待检修"
	if not crew_assigned:
		return "等待手摇排班"
	if free_capacity <= 0:
		return "淡水储罐已满"
	return "淡化运行中"


func step(tick: int, free_capacity: int) -> bool:
	if not built or not connected or not crew_assigned or wear >= service_limit() or free_capacity <= 0:
		return false
	var cadence: int = Catalog.PARTS[station_parts["drive"]].get("cadence", 2)
	cadence = mini(cadence, int(Catalog.PARTS[station_parts["pump"]].get("cadence", cadence)))
	if tick % cadence != 0:
		return false
	var flow := 8
	for part_id in station_parts.values():
		flow = mini(flow, int(Catalog.PARTS[part_id].get("flow", 8)))
	var liters := mini(mini(flow >> 1, free_capacity), service_limit() - wear)
	feed_drawn += liters * 2
	brine += liters
	freshwater += liters
	delivered_total += liters
	wear += liters
	return true


func repair() -> bool:
	if not built or wear == 0:
		return false
	wear = 0
	return true


func snapshot() -> Dictionary:
	return {
		"parts": parts.duplicate(), "links": links.duplicate(true),
		"site": [site.x, site.y],
		"mount_mode": mount_mode, "support_capacity": _validated_support,
		"station_parts": station_parts.duplicate(), "station_links": station_links.duplicate(true),
		"built": built, "connected": connected, "crew_assigned": crew_assigned,
		"freshwater": freshwater, "delivered": delivered_total, "feed": feed_drawn,
		"brine": brine, "wear": wear,
	}


func restore(data: Dictionary) -> bool:
	if data.is_empty():
		return true
	var saved_site: Variant = data.get("site", [SITE.x, SITE.y])
	if not saved_site is Array or saved_site.size() != 2 or not (saved_site[0] is float or saved_site[0] is int) or not (saved_site[1] is float or saved_site[1] is int):
		return false
	var selected_site := Vector2i(int(saved_site[0]), int(saved_site[1]))
	var saved_mode: Variant = data.get("mount_mode", "floating")
	var saved_support: Variant = data.get("support_capacity", 0)
	if saved_mode not in ["floating", "deck"] or not (saved_support is float or saved_support is int) or saved_support < 0 or saved_support > Catalog.STEEL_TILE_CAPACITY * DECK_OFFSETS.size() or saved_support != floor(saved_support):
		return false
	if saved_site[0] != selected_site.x or saved_site[1] != selected_site.y or absi(selected_site.x) > 30 or absi(selected_site.y) > 30:
		return false
	if saved_mode == "floating" and selected_site not in SITES and (absi(selected_site.x) >= RELOCATION_LIMIT or absi(selected_site.y) >= RELOCATION_LIMIT):
		return false
	for field in ["parts", "station_parts"]:
		if not data.get(field) is Dictionary:
			return false
	for field in ["links", "station_links"]:
		if not data.get(field) is Array:
			return false
	for field in ["built", "connected", "crew_assigned"]:
		if not data.get(field) is bool:
			return false
	for field in ["freshwater", "delivered", "feed", "brine", "wear"]:
		var value: Variant = data.get(field)
		if not (value is int or value is float) or value < 0 or value > 2147483647 or value != floor(value):
			return false
	if not _parts_valid(data["parts"], not data["links"].is_empty()):
		return false
	if not data["links"].is_empty() and (data["links"] != Catalog.LINKS or not _configuration_reason(data["parts"], saved_mode).is_empty()):
		return false
	if data["built"]:
		if not _configuration_reason(data["station_parts"], saved_mode).is_empty() or data["station_links"] != Catalog.LINKS:
			return false
	elif not data["station_parts"].is_empty() or not data["station_links"].is_empty() or data["connected"] or data["crew_assigned"] or data["delivered"] != 0:
		return false
	if data["freshwater"] > data["delivered"] or data["feed"] != data["delivered"] * 2 or data["brine"] != data["delivered"] or data["wear"] > mini(data["delivered"], _service_limit_for(data["station_parts"])):
		return false
	parts = data["parts"].duplicate()
	links = data["links"].duplicate(true)
	station_parts = data["station_parts"].duplicate()
	station_links = data["station_links"].duplicate(true)
	site = selected_site
	mount_mode = saved_mode
	_validated_support = int(saved_support)
	built = data["built"]
	connected = data["connected"]
	crew_assigned = data["crew_assigned"]
	freshwater = int(data["freshwater"])
	delivered_total = int(data["delivered"])
	feed_drawn = int(data["feed"])
	brine = int(data["brine"])
	wear = int(data["wear"])
	return wear <= service_limit() and (not built or is_floating() or _validated_support >= installation_mass() + SUPPORT_LIQUID_MASS)


static func _parts_valid(candidate: Dictionary, complete: bool) -> bool:
	for socket in candidate:
		var id: Variant = candidate[socket]
		if not Catalog.PARTS.has(id) or not Catalog.SLOT_TAGS.has(socket) or Catalog.PARTS[id]["socket"] != socket:
			return false
		for tag in Catalog.SLOT_TAGS[socket]:
			if tag not in Catalog.PARTS[id]["tags"]:
				return false
	if complete:
		for socket in Catalog.REQUIRED_SOCKETS:
			if not candidate.has(socket):
				return false
	return true
