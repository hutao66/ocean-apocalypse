extends RefCounted
## Fixed-step rules shared by the playable scene and headless tests.

const StationProject = preload("res://Simulation/CreationBench/station_project.gd")
const StationParts = preload("res://Data/CreationBench/station_parts.gd")
const Industry = preload("res://Simulation/Industry/industry_simulation.gd")
const Settlement = preload("res://Simulation/Settlement/settlement_simulation.gd")
const Construction = preload("res://Simulation/Construction/construction_state.gd")
const Aquaculture = preload("res://Simulation/Aquaculture/aquaculture_simulation.gd")
const Expedition = preload("res://Simulation/Exploration/expedition_simulation.gd")
const Fields = preload("res://Simulation/Settlement/field_collection.gd")
const Population = preload("res://Simulation/Settlement/population_simulation.gd")
const SECONDS_PER_STEP := 0.1
const START_SOURCE_WATER := 200
const SEA_INTAKE_COST := Vector2i(2, 1)
const BRINE_TRANSFER_LITERS := 5
const BRINE_CAPACITY := 120
const PUMP_MOTOR_COST := Vector2i(1, 2)
const PUMP_MOTOR_CYCLE := 4
const RAW_CAPACITY := 24
const TANK_CAPACITY := 80
const PUMP_WATER_PER_TICK := 2
const RAW_PER_FILTER_BATCH := 2
const FRESH_PER_FILTER_BATCH := 1
const START_WOOD := 9
const START_METAL := 3
const MAX_BUILD_DISTANCE := 12
const BUILD_COSTS := {
	"deck": {"wood": 2, "metal": 0},
	"steel_deck": {"wood": 1, "metal": 1},
	"net": {"wood": 4, "metal": 1},
	"crane": {"wood": 5, "metal": 4},
}
const STARTER_PLANS := {
	"source": {"name":"原水进水桶", "cost":{"wood":2, "metal":0}, "description":"先装原水桶，再在桶的面板加装并打开船底取水口。进来的海水需要淡化。"},
	"pump": {"name":"手摇泵", "cost":{"wood":2, "metal":2}, "description":"船员抵达泵位后，手摇泵才能将原水送入缓冲。"},
	"filter": {"name":"海水膜淡化器", "cost":{"wood":1, "metal":2}, "description":"把海水分为可用淡水和浓盐水。两侧都要接储罐。"},
	"tank": {"name":"淡水储罐", "cost":{"wood":2, "metal":1}, "description":"淡水经过过滤后入罐，可供船员和稻田使用。"},
	"brine_tank": {"name":"浓盐水储罐", "cost":{"wood":2, "metal":1}, "description":"收集淡化副产的浓盐水，供后续化工使用。"},
	"bench": {"name":"创造台", "cost":{"wood":3, "metal":2}, "description":"配置泵、膜、传动和接驳组件，再试接端口。"},
	"industry": {"name":"回收与动力台", "cost":{"wood":3, "metal":2}, "description":"手摇供能，回收漂流物中的材料。每格需要 136 kg 承重，请先铺钢格栅。"},
	"medical": {"name":"医务台", "cost":{"wood":3, "metal":1}, "description":"制作绷带、护理受伤船员。"},
	"storage": {"name":"仓储架", "cost":{"wood":3, "metal":1}, "description":"用钢格栅支撑分类仓架，收纳船上的补给与工艺产物。"},
	"bed": {"name":"露天苗床", "cost":{"wood":3, "metal":1}, "footprint":Vector2i(1, 2), "description":"连着的两格甲板可安装双畦。种子和堆肥可以在漂流补给箱里找到。"},
}
const FIRST_CRATE_SUPPLIES := [
	{"rope":5, "steel_angle":2, "marine_canvas":3, "fastener":4, "cloth":4, "float_shell":1, "foam":2, "coupler":1},
	{"rope":3, "steel_angle":2, "marine_canvas":3, "fastener":4, "pump_core":1, "float_kit":1, "coupler":2, "mesh":1},
	{"rope":4, "steel_angle":2, "float_kit":2, "coupler":2, "cloth":4, "wood":3, "plastic":5, "soil_bed":2},
]
const SALVAGE_DEVICES := {
	"net": {"duration": 20, "cooldown": 8},
	"crane": {"range": 6.0, "duration": 27, "cooldown": 4},
}
# Plan-view opening from the deployed net rails, relative to the equipment cell.
const NET_OPENING := Rect2(-0.36, -0.308, 0.72, 0.688)
const NET_DEBRIS_RADIUS := {"wood": 0.15, "crate": 0.22, "metal": 0.24}
const SALVAGE_LOOT := {
	"wood": {"wood": 3, "metal": 0, "industrial_item": "", "industrial_amount": 0},
	"crate": {"wood": 2, "metal": 1, "industrial_item": "salvage_mix", "industrial_amount": 1},
	"metal": {"wood": 0, "metal": 3, "industrial_item": "Fe", "industrial_amount": 1},
}
const SOURCE_CELL := Vector2i(-1, 1)
const SEA_INTAKE_CELL := Vector2i(-2, 1)
const PUMP_CELL := Vector2i(0, 1)
const FILTER_CELL := Vector2i(0, 0)
const TANK_CELL := Vector2i(1, 1)
const BRINE_CELL := Vector2i(1, 0)
const STARTER_POSITIONS := {"bench": Vector2i(-1, -1), "bed": Vector2i(2, 0),
	"medical": Vector2i(-2, 0), "industry": Vector2i(0, -2), "storage": Vector2i(1, -2)}
const FACILITIES := {
	"industry": {"deck": Vector2i(0, -2), "water": Vector2i(0, -3), "mass": 136},
	"medical": {"deck": Vector2i(-2, 0), "water": Vector2i(-3, 0), "mass": 83},
	"storage": {"deck": Vector2i(1, -2), "water": Vector2i(1, -3), "mass": 96},
}
const START_BUILDINGS := {
	SOURCE_CELL: "source",
	PUMP_CELL: "pump",
	FILTER_CELL: "filter",
	TANK_CELL: "tank",
	BRINE_CELL: "brine_tank",
}
const CARDINAL_DIRECTIONS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0),
]
const DEBRIS_LIMIT := 9
const DEBRIS_SPAWN_PERIOD := 169
const DEBRIS_SPAWN_TICKS: Array[int] = [26, 78, 143]
const DEBRIS_SPAWN_LANES: Array[float] = [3.8, -3.2, 0.9, 5.3, -1.8, 2.1, -5.4]
const DEBRIS_UPSTREAM_X := -10.6
const DEBRIS_DOWNSTREAM_X := 15.5
const DEBRIS_SHORE_MARGIN := 0.24
const SAVE_VERSION := 11

var station := StationProject.new()
var build_limit := MAX_BUILD_DISTANCE
var industry: Industry
var settlement := Settlement.new()
var construction := Construction.new()
var aquaculture := Aquaculture.new()
var expedition := Expedition.new()
var fields := Fields.new()
var population := Population.new()
var legacy_layout := false
var salvaged_count := 0
var handbook_completed := {}
var cabin_oxygen := 6
var assisted_ventilation := false
var shore_pickups: Dictionary = {}
var pump_arrival_tick := 0
var pump_motor_installed := false
var electric_pump_on := false
var station_arrival_tick := 0
var workshop_water := 0
var floating_facilities: Dictionary = {}
var starter_positions: Dictionary = {}
var floating_berths: Dictionary = {}
var _crew_output_credit := 0.0
var steel_decks: Dictionary[Vector2i, bool] = {}
var decks: Dictionary[Vector2i, bool] = {}
var buildings: Dictionary[Vector2i, String] = {}
var debris: Dictionary[int, Dictionary] = {}
var salvage_jobs: Dictionary[Vector2i, Dictionary] = {}
var wood := 0
var metal := 0
var source_water := 0
var sea_intake_installed := false
var sea_intake_open := false
var seawater_drawn := 0
var raw_water := 0
var tank_water := 0
var brine_water := 0
var brine_transferred := 0
var freshwater_total := 0
var worker_assigned := false
var filter_enabled := true
var freshwater_valve_open := true
var auto_salvage := false
var tick := 0
var pump_active: bool:
	get:
		return not electric_pump_on and worker_assigned and tick >= pump_arrival_tick and _can_fill_buffer()
var deck_feed_tick := -100
var barrel_feed_tick := -100
var ocean_feed_tick := -100
var membrane_flow_tick := -100

var _next_debris_id := 1
var _spawn_index := 0
var _device_ready_ticks: Dictionary[Vector2i, int] = {}
var _net_outwards: Dictionary[Vector2i, Vector2i] = {}
var _net_salvage: Dictionary[Vector2i, bool] = {}


func _init(furnished := false) -> void:
	legacy_layout = furnished
	industry = Industry.new(furnished)
	var radius := 2 if furnished else 1
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			decks[Vector2i(x, z)] = true
	if furnished:
		wood = START_WOOD
		metal = START_METAL
		source_water = START_SOURCE_WATER
		starter_positions = STARTER_POSITIONS.duplicate()
		for key in FACILITIES:
			var facility: Dictionary = FACILITIES[key]
			if int(facility["mass"]) > StationParts.WOOD_TILE_CAPACITY:
				steel_decks[facility["deck"]] = true
		buildings.assign(START_BUILDINGS)
	else:
		construction.materials.clear()
		for item: String in settlement.inventory:
			settlement.inventory[item] = 0
		for item: String in aquaculture.inventory:
			aquaculture.inventory[item] = 0
	_add_debris("wood", Vector2(-4.15, 1.2))
	_add_debris("crate", Vector2(-6.9, -2.7))
	_add_debris("metal", Vector2(-2.3, 3.6))


func set_worker_assigned(enabled: bool) -> void:
	worker_assigned = enabled and has_starter("pump") and not electric_pump_on


func set_filter_enabled(enabled: bool) -> void:
	filter_enabled = enabled


func set_freshwater_valve(open: bool) -> void:
	freshwater_valve_open = open


func toggle_sea_intake() -> String:
	if not has_starter("source"):
		return "先建造原水进水桶。"
	if sea_intake_installed:
		sea_intake_open = not sea_intake_open
		return ""
	if wood < SEA_INTAKE_COST.x or metal < SEA_INTAKE_COST.y:
		return "船底取水口需要 2 木料、1 金属。"
	if not decks.has(SEA_INTAKE_CELL):
		return "先在木筏左前侧铺好取水口甲板。"
	if buildings.has(SEA_INTAKE_CELL) or construction.installation_at(SEA_INTAKE_CELL) > 0 or (station.built and station.site_occupied(SEA_INTAKE_CELL)):
		return "进水桶旁的甲板已被占用。"
	wood -= SEA_INTAKE_COST.x
	metal -= SEA_INTAKE_COST.y
	sea_intake_installed = true
	sea_intake_open = true
	return ""


func send_brine_to_workshop() -> bool:
	if brine_water < BRINE_TRANSFER_LITERS or not industry.deposit("brine", 1):
		return false
	brine_water -= BRINE_TRANSFER_LITERS
	brine_transferred += BRINE_TRANSFER_LITERS
	return true


func toggle_pump_motor() -> String:
	if not has_starter("pump"):
		return "先建造手摇泵。"
	if not pump_motor_installed:
		if wood < PUMP_MOTOR_COST.x or metal < PUMP_MOTOR_COST.y:
			return "电机和底座需要 1 木料、2 金属。"
		wood -= PUMP_MOTOR_COST.x
		metal -= PUMP_MOTOR_COST.y
		pump_motor_installed = true
	electric_pump_on = not electric_pump_on
	if electric_pump_on:
		worker_assigned = false
	return ""


func set_auto_salvage(enabled: bool) -> void:
	auto_salvage = enabled


func net_salvage_enabled(cell: Vector2i) -> bool:
	return _net_salvage.get(cell, false)


func set_net_salvage(cell: Vector2i, enabled: bool) -> bool:
	if not _net_outwards.has(cell):
		return false
	_net_salvage[cell] = enabled
	return true


func step() -> void:
	tick += 1
	population.step(tick, construction)
	var at_pump := worker_assigned and tick >= pump_arrival_tick
	var at_station := station.crew_assigned and tick >= station_arrival_tick
	if at_pump or at_station:
		var efficiency := settlement.work_efficiency()
		if efficiency > 0.0:
			_crew_output_credit += efficiency
			if _crew_output_credit >= 1.0:
				_crew_output_credit -= 1.0
				if at_pump:
					_step_water()
				if at_station:
					station.step(tick, TANK_CAPACITY - available_water())
	if electric_pump_on and tick % PUMP_MOTOR_CYCLE == 0:
		if (_can_fill_buffer() or _can_filter()) and industry.supply_electric_load(1):
			_step_water()
	industry.step(tick)
	var drift_origins := _step_debris_drift()
	_finish_salvage_jobs()
	_step_salvage_devices(drift_origins)
	if debris.size() < DEBRIS_LIMIT and tick % DEBRIS_SPAWN_PERIOD in DEBRIS_SPAWN_TICKS:
		_spawn_debris()


func _step_water() -> void:
	var room := mini(PUMP_WATER_PER_TICK, RAW_CAPACITY - raw_water)
	var pumped := mini(source_water, room)
	source_water -= pumped
	if pumped > 0:
		barrel_feed_tick = tick
	if sea_intake_open and pumped < room:
		seawater_drawn += room - pumped
		pumped = room
		ocean_feed_tick = tick
	raw_water += pumped
	if pumped > 0:
		deck_feed_tick = tick
	if not _can_filter():
		return
	membrane_flow_tick = tick
	raw_water -= RAW_PER_FILTER_BATCH
	tank_water += FRESH_PER_FILTER_BATCH
	freshwater_total += FRESH_PER_FILTER_BATCH
	brine_water += RAW_PER_FILTER_BATCH - FRESH_PER_FILTER_BATCH


func _can_fill_buffer() -> bool:
	return has_starter("source") and has_starter("pump") and raw_water < RAW_CAPACITY and (source_water > 0 or sea_intake_open)


func _can_filter() -> bool:
	return has_starter("filter") and has_starter("tank") and has_starter("brine_tank") and filter_enabled and freshwater_valve_open and raw_water >= RAW_PER_FILTER_BATCH and available_water() < TANK_CAPACITY and brine_water < BRINE_CAPACITY


func water_status() -> String:
	if not legacy_layout and not [ "source", "pump", "filter", "tank", "brine_tank" ].all(has_starter):
		return "供水回路待装配。"
	if not worker_assigned and not electric_pump_on:
		return "等待分派工人"
	if electric_pump_on and int(industry.energy["electric"]) == 0:
		return "配电余量不足，电机待机"
	if not filter_enabled:
		return "淡化膜已关闭 · 海水仅进入原水舱" if _can_fill_buffer() else "淡化膜已关闭 · 供水停止"
	if not freshwater_valve_open:
		return "淡水出口关闭，淡化器停止供水"
	if available_water() >= TANK_CAPACITY:
		return "淡水罐已满"
	if brine_water >= BRINE_CAPACITY:
		return "浓盐水罐已满，请送往工艺台处理"
	if source_water == 0 and not sea_intake_open and raw_water < RAW_PER_FILTER_BATCH:
		return "海水进水桶已空"
	return "电机供能 · 淡化膜正在工作" if electric_pump_on else "手摇供能 · 淡化膜正在工作"


func take_water(amount: int) -> int:
	var delivered := mini(maxi(amount, 0), available_water())
	var from_deck := mini(delivered, tank_water)
	tank_water -= from_deck
	var from_offshore := mini(delivered - from_deck, station.freshwater)
	station.freshwater -= from_offshore
	workshop_water -= delivered - from_deck - from_offshore
	return delivered


func available_water() -> int:
	return tank_water + station.freshwater + workshop_water


func receive_workshop_water() -> bool:
	if available_water() > TANK_CAPACITY - 5 or not industry.withdraw("freshwater", 1):
		return false
	workshop_water += 5
	return true


func receive_workshop_metal() -> bool:
	if not industry.withdraw("Fe", 2):
		return false
	metal += 1
	return true


func facility_mount_fault(key: String) -> String:
	if not FACILITIES.has(key) or not starter_positions.has(key):
		return "尚未安装这处工位。"
	if floating_facilities.has(key):
		var cell: Vector2i = starter_positions[key]
		if FACILITIES[key]["mass"] > deck_cell_capacity(cell):
			return "原甲板承重不足，需先铺钢格栅。"
		if buildings.has(cell) or construction.installation_at(cell) > 0 or (station.built and station.site_occupied(cell)):
			return "原甲板工位被占用。"
		return ""
	var water := facility_water_cell(key)
	if decks.has(water) or buildings.has(water) or construction.installation_at(water) > 0 or (station.built and station.site_occupied(water)):
		return "相邻水面已被占用。"
	if wood < 2 or metal < 1:
		return "浮筒和接驳件需要 2 木、1 金属。"
	return ""


func facility_water_cell(key: String) -> Vector2i:
	return floating_berths.get(key, starter_positions[key] + FACILITIES[key]["water"] - FACILITIES[key]["deck"])


func starter_cells(key: String, origin: Vector2i) -> Array[Vector2i]:
	var occupied: Array[Vector2i] = [origin]
	if key == "bed":
		occupied.append(origin + Vector2i.DOWN)
	return occupied


func has_starter(key: String) -> bool:
	return starter_positions.has(key) or key in buildings.values()


func starter_placement_fault(key: String, origin: Vector2i) -> String:
	if not STARTER_PLANS.has(key) or has_starter(key):
		return "这处基础工位只能安装一台。"
	for cell: Vector2i in starter_cells(key, origin):
		if not decks.has(cell) or buildings.has(cell) or construction.installation_at(cell) > 0:
			return "需要空置的甲板。"
		if sea_intake_installed and cell == SEA_INTAKE_CELL or station.built and station.site_occupied(cell):
			return "该格已接入其他设备。"
		for other: String in starter_positions:
			if not floating_facilities.has(other) and cell in starter_cells(other, starter_positions[other]):
				return "这格甲板已安装工位。"
		if deck_cell_capacity(cell) < int(FACILITIES.get(key, {}).get("mass", 0)):
			return "甲板承重不足，请先铺钢格栅。"
	var cost: Dictionary = STARTER_PLANS[key]["cost"]
	return "建材不足。" if wood < cost["wood"] or metal < cost["metal"] else ""


func build_starter(key: String, origin: Vector2i) -> bool:
	if not starter_placement_fault(key, origin).is_empty():
		return false
	var cost: Dictionary = STARTER_PLANS[key]["cost"]
	wood -= cost["wood"]
	metal -= cost["metal"]
	if key in START_BUILDINGS.values():
		buildings[origin] = key
	else:
		starter_positions[key] = origin
	return true


func starter_move_fault(key: String, destination: Vector2i, occupied: Dictionary) -> String:
	if not starter_positions.has(key):
		return "这处工位不能移动。"
	if floating_facilities.has(key):
		if destination == facility_water_cell(key):
			return ""
		if absi(destination.x) > build_limit or absi(destination.y) > build_limit or decks.has(destination) or occupied.has(destination) or construction.installation_at(destination) > 0:
			return "浮式工位需要空置水面。"
		if water_edge(destination) == Vector2i.ZERO:
			return "浮式工位要紧邻甲板，才能系泊。"
		return ""
	if destination == starter_positions[key]:
		return ""
	var origin: Vector2i = starter_positions[key]
	var original := starter_cells(key, origin)
	for cell: Vector2i in starter_cells(key, destination):
		if not decks.has(cell) or (occupied.has(cell) and cell not in original) or construction.installation_at(cell) > 0:
			return "需要空置的甲板。"
		if deck_cell_capacity(cell) < int(FACILITIES.get(key, {}).get("mass", 0)):
			return "承重不足，请铺钢格栅。"
	return ""


func move_starter(key: String, destination: Vector2i, occupied: Dictionary) -> bool:
	if not starter_move_fault(key, destination, occupied).is_empty():
		return false
	if floating_facilities.has(key):
		floating_berths[key] = destination
	else:
		starter_positions[key] = destination
	return true


func deck_cell_capacity(cell: Vector2i) -> int:
	return StationParts.STEEL_TILE_CAPACITY if steel_decks.has(cell) else StationParts.WOOD_TILE_CAPACITY


func change_facility_mount(key: String) -> String:
	var conflict := facility_mount_fault(key)
	if not conflict.is_empty():
		return conflict
	if floating_facilities.erase(key):
		floating_berths.erase(key)
		return ""
	wood -= 2
	metal -= 1
	floating_facilities[key] = true
	return ""


func build_station() -> String:
	if not has_starter("bench"):
		return "先安装创造台。"
	var reserved := buildings.duplicate()
	if sea_intake_installed:
		reserved[SEA_INTAKE_CELL] = "船底取水口"
	for key: String in starter_positions:
		if floating_facilities.has(key):
			reserved[facility_water_cell(key)] = key
		else:
			for cell: Vector2i in starter_cells(key, starter_positions[key]):
				reserved[cell] = key
	for installation: Dictionary in construction.installations.values():
		for cell in construction.cells_for(installation["equipment"], installation["cell"]):
			reserved[cell] = "设备"
	var fault := station.fabricate(wood, metal, decks, reserved, {}, steel_decks)
	if fault.is_empty():
		var cost := station.fabrication_cost()
		wood -= cost.x
		metal -= cost.y
	return fault


func service_station() -> bool:
	if metal < 1 or not station.repair():
		return false
	metal -= 1
	return true


func water_edge(cell: Vector2i) -> Vector2i:
	if _net_outwards.has(cell):
		return _net_outwards[cell]
	if not decks.has(cell):
		return _find_net_outward(cell, decks)
	for direction: Vector2i in CARDINAL_DIRECTIONS:
		if not decks.has(cell + direction):
			return direction
	return Vector2i.ZERO


func _find_net_outward(cell: Vector2i, platform: Dictionary) -> Vector2i:
	for direction: Vector2i in CARDINAL_DIRECTIONS:
		if platform.has(cell - direction) and _net_reaches_open_water(cell, direction, platform):
			return direction
	return Vector2i.ZERO


func build_failure_reason(cell: Vector2i, kind: String) -> String:
	if not BUILD_COSTS.has(kind):
		return "未知建筑"
	if absi(cell.x) > build_limit or absi(cell.y) > build_limit:
		return "已到原型的建造范围边缘"
	if construction.installation_at(cell) > 0 and not (kind == "steel_deck" and decks.has(cell)):
		return "这里已安装设备。"
	if kind == "steel_deck" and decks.has(cell) and not steel_decks.has(cell):
		return "建材不足" if wood < 1 or metal < 1 else ""
	if sea_intake_installed and cell == SEA_INTAKE_CELL:
		return "此处已安装船底取水口"
	if station.built and station.site_occupied(cell):
		return "这里是浮式淡化站的系泊水域"
	for key in floating_facilities:
		if facility_water_cell(key) == cell:
			return "此处已系泊工位"
	for key: String in starter_positions:
		if not floating_facilities.has(key) and cell in starter_cells(key, starter_positions[key]):
			return "此处保留给工位及登乘"
	if kind == "deck" or kind == "steel_deck":
		if decks.has(cell):
			return "此处已铺设甲板"
		if _net_outwards.has(cell):
			return "此处已布置打捞网"
		for net_cell: Vector2i in _net_outwards:
			if not _net_reaches_open_water(net_cell, _net_outwards[net_cell], decks, cell):
				return "打捞网外侧需要留出开放水面"
		var adjacent := false
		for direction: Vector2i in CARDINAL_DIRECTIONS:
			if decks.has(cell + direction):
				adjacent = true
				break
		if not adjacent:
			return "甲板必须与现有甲板相邻"
		for item: Dictionary in debris.values():
			var point: Vector2 = item["position"]
			if _distance_to_deck_cell(point, cell) < DEBRIS_SHORE_MARGIN:
				return "先打捞此格的漂流物"
	elif kind == "net":
		if decks.has(cell) or water_edge(cell) == Vector2i.ZERO:
			return "打捞网必须放在紧邻甲板的外侧水面"
		if buildings.has(cell):
			return "此处已有设备"
	else:
		if not decks.has(cell) or water_edge(cell) == Vector2i.ZERO:
			return "起重机需要临水甲板"
		if buildings.has(cell):
			return "此处已有设备"
	var cost: Dictionary = BUILD_COSTS[kind]
	if wood < int(cost["wood"]) or metal < int(cost["metal"]):
		return "建材不足"
	return ""


func _net_reaches_open_water(
		net_cell: Vector2i,
		outward: Vector2i,
		platform: Dictionary,
		extra_deck := Vector2i(100, 100),
) -> bool:
	var mouth := net_cell + outward
	if platform.has(mouth) or mouth == extra_deck:
		return false
	var probe := mouth
	while not platform.has(probe) and probe != extra_deck:
		if absi(probe.x) > build_limit or absi(probe.y) > build_limit:
			return true
		probe += outward
	# A bent channel can still connect the mouth to open water.
	var visited: Dictionary[Vector2i, bool] = {net_cell: true, mouth: true}
	var queue: Array[Vector2i] = [mouth]
	var index := 0
	while index < queue.size():
		var cell: Vector2i = queue[index]
		index += 1
		for direction: Vector2i in CARDINAL_DIRECTIONS:
			var neighbor := cell + direction
			if absi(neighbor.x) > build_limit or absi(neighbor.y) > build_limit:
				return true
			if not visited.has(neighbor) and not platform.has(neighbor) and neighbor != extra_deck:
				visited[neighbor] = true
				queue.append(neighbor)
	return false


func can_build(cell: Vector2i, kind: String) -> bool:
	return build_failure_reason(cell, kind).is_empty()


func build(cell: Vector2i, kind: String) -> bool:
	if not can_build(cell, kind):
		return false
	var cost: Dictionary = BUILD_COSTS[kind]
	wood -= int(cost["wood"])
	metal -= int(cost["metal"])
	if kind == "deck" or kind == "steel_deck":
		decks[cell] = true
		if kind == "steel_deck":
			steel_decks[cell] = true
	else:
		buildings[cell] = kind
		_device_ready_ticks[cell] = tick + 1
		if kind == "net":
			_net_outwards[cell] = _find_net_outward(cell, decks)
			_net_salvage[cell] = true
	return true


func salvage_move_fault(from: Vector2i, to: Vector2i, reserved: Dictionary = {}) -> String:
	var kind: String = buildings.get(from, "")
	if not SALVAGE_DEVICES.has(kind) or salvage_jobs.has(from):
		return "等打捞设备结束当班作业后再搬。"
	if from == to:
		return ""
	if absi(to.x) > build_limit or absi(to.y) > build_limit or buildings.has(to) or reserved.has(to) or construction.installation_at(to) > 0:
		return "移到空置的临水位置。"
	if kind == "net" and (decks.has(to) or _find_net_outward(to, decks) == Vector2i.ZERO):
		return "打捞网需要临甲板，且网口外侧要有开放水面。"
	if kind == "crane" and (not decks.has(to) or water_edge(to) == Vector2i.ZERO):
		return "吊臂需要临水甲板。"
	return ""


func move_salvage_device(from: Vector2i, to: Vector2i, reserved: Dictionary = {}) -> bool:
	if not salvage_move_fault(from, to, reserved).is_empty():
		return false
	if from == to:
		return true
	var kind: String = buildings[from]
	buildings[to] = kind
	buildings.erase(from)
	_device_ready_ticks[to] = _device_ready_ticks.get(from, tick + 1)
	_device_ready_ticks.erase(from)
	if kind == "net":
		_net_outwards[to] = _find_net_outward(to, decks)
		_net_outwards.erase(from)
		_net_salvage[to] = _net_salvage.get(from, true)
		_net_salvage.erase(from)
	return true


func water_equipment_cell(kind: String) -> Vector2i:
	for cell: Vector2i in buildings:
		if buildings[cell] == kind:
			return cell
	return Vector2i(100, 100)


func water_move_fault(kind: String, to: Vector2i, reserved: Dictionary) -> String:
	var from := water_equipment_cell(kind)
	if from == to:
		return ""
	if not decks.has(to) or reserved.has(to) or construction.installation_at(to) > 0:
		return "供水设备需要空置的承重甲板。"
	if kind == "pump" and worker_assigned:
		return "先撤回摇泵工人再搬。"
	return ""


func move_water_equipment(kind: String, to: Vector2i, reserved: Dictionary) -> bool:
	if kind not in START_BUILDINGS.values() or not water_move_fault(kind, to, reserved).is_empty():
		return false
	var from := water_equipment_cell(kind)
	if from != to:
		if kind == "tank":
			for id: int in fields.plots:
				fields.disconnect_irrigation(id, self)
		buildings.erase(from)
		buildings[to] = kind
	return true


func salvage(debris_id: int) -> bool:
	return not is_debris_claimed(debris_id) and _collect_debris(debris_id)


func is_debris_claimed(debris_id: int) -> bool:
	for job: Dictionary in salvage_jobs.values():
		if job["target_id"] == debris_id:
			return true
	return false


func _collect_debris(debris_id: int) -> bool:
	if not debris.has(debris_id):
		return false
	var item: Dictionary = debris[debris_id]
	var loot: Dictionary = SALVAGE_LOOT[item["kind"]]
	debris.erase(debris_id)
	salvaged_count += 1
	wood += int(loot["wood"])
	metal += int(loot["metal"])
	if int(loot["industrial_amount"]) > 0:
		industry.deposit(loot["industrial_item"], loot["industrial_amount"])
	match item["kind"]:
		"wood":
			construction.import_material("wood", 2)
			construction.import_material("fiber", 1)
			if not legacy_layout:
				construction.import_material("wood_chip", 1)
		"crate":
			if not legacy_layout:
				var supplies: Dictionary = FIRST_CRATE_SUPPLIES[construction._recovered_crates % FIRST_CRATE_SUPPLIES.size()]
				for supply: String in supplies:
					construction.import_material(supply, supplies[supply])
				for seed: String in ["seed_potato", "seed_wheat", "seed_greens", "seed_rice", "mushroom_spawn", "tree_seed", "compost"]:
					settlement.inventory[seed] = int(settlement.inventory.get(seed, 0)) + 1
			construction.import_material("wood", 1)
			construction.import_material("float_kit", 1)
			construction.import_material("plastic", 2)
			construction.recover_manifest()
		"metal":
			construction.import_material("metal", 3)
			construction.import_material("steel_plate", 2)
			construction.import_material("fastener", 2)
	return true


func _finish_salvage_jobs() -> void:
	for cell: Vector2i in salvage_jobs.keys():
		var job: Dictionary = salvage_jobs[cell]
		if tick >= int(job["end_tick"]):
			_collect_debris(int(job["target_id"]))
			salvage_jobs.erase(cell)


func _step_salvage_devices(drift_origins: Dictionary[int, Vector2]) -> void:
	for cell: Vector2i in _net_outwards:
		if not net_salvage_enabled(cell) or not _salvage_device_ready(cell):
			continue
		var catch_id := _net_catch(cell, drift_origins)
		if catch_id != 0:
			_start_salvage_job(cell, catch_id)
	if not auto_salvage:
		return
	for cell: Vector2i in _device_ready_ticks:
		if buildings[cell] != "crane" or not _salvage_device_ready(cell):
			continue
		var closest_id: int = _nearest_debris(cell, SALVAGE_DEVICES["crane"]["range"])
		if closest_id != 0:
			_start_salvage_job(cell, closest_id)


func _salvage_device_ready(cell: Vector2i) -> bool:
	return not salvage_jobs.has(cell) and tick >= _device_ready_ticks[cell] and water_edge(cell) != Vector2i.ZERO


func _start_salvage_job(cell: Vector2i, debris_id: int) -> void:
	var device: Dictionary = SALVAGE_DEVICES[buildings[cell]]
	var ends_at := tick + int(device["duration"])
	salvage_jobs[cell] = {"target_id": debris_id, "start_tick": tick, "end_tick": ends_at}
	_device_ready_ticks[cell] = ends_at + int(device["cooldown"])


func _net_catch(cell: Vector2i, drift_origins: Dictionary[int, Vector2]) -> int:
	var outward := Vector2(_net_outwards[cell])
	var across := Vector2(outward.y, -outward.x)
	var center := Vector2(cell)
	var catch_id := 0
	var first_entry := INF
	var catch_position := Vector2.ZERO
	for debris_id: int in debris:
		if is_debris_claimed(debris_id):
			continue
		var item: Dictionary = debris[debris_id]
		var finish: Vector2 = item["position"]
		var start: Vector2 = drift_origins.get(debris_id, finish)
		var local_start := Vector2(across.dot(start - center), outward.dot(start - center))
		var local_finish := Vector2(across.dot(finish - center), outward.dot(finish - center))
		var opening := NET_OPENING.grow(NET_DEBRIS_RADIUS[item["kind"]])
		var entry := _swept_opening_entry(local_start, local_finish, opening)
		if entry < first_entry or (entry == first_entry and catch_id > debris_id):
			var position := start.lerp(finish, entry)
			if not decks.has(_debris_cell(position)):
				catch_id = debris_id
				first_entry = entry
				catch_position = position
	if catch_id != 0:
		debris[catch_id]["position"] = catch_position
	return catch_id


func _swept_opening_entry(start: Vector2, finish: Vector2, opening: Rect2) -> float:
	var motion := finish - start
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		var lower := opening.position[axis]
		var upper := opening.end[axis]
		if is_zero_approx(motion[axis]):
			if start[axis] < lower or start[axis] > upper:
				return INF
			continue
		var a := (lower - start[axis]) / motion[axis]
		var b := (upper - start[axis]) / motion[axis]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
		if enter > leave:
			return INF
	return enter


func _nearest_debris(cell: Vector2i, device_range: float) -> int:
	var closest_id := 0
	var closest_distance := device_range * device_range
	for debris_id: int in debris:
		if is_debris_claimed(debris_id):
			continue
		var position: Vector2 = debris[debris_id]["position"]
		var distance := position.distance_squared_to(Vector2(cell))
		if distance < closest_distance or (is_equal_approx(distance, closest_distance) and (closest_id == 0 or debris_id < closest_id)):
			closest_distance = distance
			closest_id = debris_id
	return closest_id


func _add_debris(kind: String, position: Vector2) -> void:
	debris[_next_debris_id] = {"kind": kind, "position": position}
	_next_debris_id += 1


func _step_debris_drift() -> Dictionary[int, Vector2]:
	var origins: Dictionary[int, Vector2] = {}
	for debris_id: int in debris.keys():
		if is_debris_claimed(debris_id):
			continue
		var item: Dictionary = debris[debris_id]
		var position: Vector2 = item["position"]
		var phase := float(tick) * SECONDS_PER_STEP * 0.7 + float(debris_id) * 1.71
		var stream_speed := 0.43 + float(debris_id % 6) * 0.042 + sin(phase) * 0.035
		var cross_stream := 0.052 + sin(phase * 0.69) * 0.085
		position = _drift_around_deck(position, Vector2(stream_speed, cross_stream) * SECONDS_PER_STEP)
		if position.x > DEBRIS_DOWNSTREAM_X:
			debris.erase(debris_id)
		else:
			origins[debris_id] = item["position"]
			item["position"] = position
	return origins


func _drift_around_deck(position: Vector2, drift: Vector2) -> Vector2:
	var direct := position + drift
	if _water_is_clear(direct):
		return direct
	var straight := position + Vector2(drift.x, 0.0)
	if _water_is_clear(straight):
		return straight

	# Existing saves can contain debris closer to the hull edge than current spawns.
	var clearance := _debris_clearance(position)
	var side := _nearest_open_bank(position)
	var turn := Vector2(0.0, side * drift.x * 1.30)
	var along_edge := position + turn
	if _debris_clearance(along_edge) > clearance or _water_is_clear(along_edge):
		return along_edge
	var other_bank := position - turn
	if _debris_clearance(other_bank) > clearance or _water_is_clear(other_bank):
		return other_bank
	var backward := position + Vector2(-drift.x, 0.0)
	return backward if _debris_clearance(backward) > clearance or _water_is_clear(backward) else position


func _nearest_open_bank(position: Vector2) -> float:
	var preferred := 1.0 if position.y >= 0.0 else -1.0
	var next_x := position.x + 0.24
	for distance in range(1, build_limit * 4 + 8):
		var offset := preferred * float(distance) * 0.5
		if _water_is_clear(Vector2(next_x, position.y + offset)):
			return preferred
		if _water_is_clear(Vector2(next_x, position.y - offset)):
			return -preferred
	return preferred


func _spawn_debris() -> void:
	var kinds: Array[String] = ["wood", "crate", "metal"]
	for _attempt in DEBRIS_SPAWN_LANES:
		var index := _spawn_index
		_spawn_index += 1
		var lane := DEBRIS_SPAWN_LANES[index % DEBRIS_SPAWN_LANES.size()]
		var upstream_offset := 0.85 * sin(float(index) * 1.913)
		var lateral_offset := 0.65 * cos(float(index) * 0.761)
		var position := Vector2(DEBRIS_UPSTREAM_X + upstream_offset, lane + lateral_offset)
		while not _water_is_clear(position):
			position.x -= 0.6
		if _debris_position_available(position):
			_add_debris(kinds[index % kinds.size()], position)
			return


func _debris_position_available(position: Vector2) -> bool:
	for item: Dictionary in debris.values():
		var other_position: Vector2 = item["position"]
		if position.distance_squared_to(other_position) < 0.81:
			return false
	return true


func _water_is_clear(position: Vector2) -> bool:
	return _debris_clearance(position) >= DEBRIS_SHORE_MARGIN


func _debris_clearance(position: Vector2) -> float:
	var reach := 0.5 + DEBRIS_SHORE_MARGIN
	var clearance := DEBRIS_SHORE_MARGIN
	for x in range(ceili(position.x - reach), floori(position.x + reach) + 1):
		for z in range(ceili(position.y - reach), floori(position.y + reach) + 1):
			var cell := Vector2i(x, z)
			if decks.has(cell):
				clearance = minf(clearance, _distance_to_deck_cell(position, cell))
	return clearance


func _distance_to_deck_cell(position: Vector2, cell: Vector2i) -> float:
	var edge := (position - Vector2(cell)).abs() - Vector2(0.5, 0.5)
	return edge.max(Vector2.ZERO).length()


func _debris_cell(position: Vector2) -> Vector2i:
	return Vector2i(roundi(position.x), roundi(position.y))


func snapshot() -> Dictionary:
	var saved_decks: Array = []
	for cell: Vector2i in decks:
		saved_decks.append([cell.x, cell.y])
	var saved_buildings: Array = []
	for cell: Vector2i in buildings:
		var outward := CARDINAL_DIRECTIONS.find(_net_outwards.get(cell, Vector2i.ZERO))
		saved_buildings.append([cell.x, cell.y, buildings[cell], _device_ready_ticks.get(cell, 0), outward])
	var saved_debris: Array = []
	for debris_id: int in debris:
		var item: Dictionary = debris[debris_id]
		var position: Vector2 = item["position"]
		saved_debris.append([debris_id, item["kind"], position.x, position.y])
	var saved_jobs: Array = []
	for cell: Vector2i in salvage_jobs:
		var job: Dictionary = salvage_jobs[cell]
		saved_jobs.append([cell.x, cell.y, job["target_id"], job["start_tick"], job["end_tick"]])
	var saved_net_salvage: Array = []
	for cell: Vector2i in _net_salvage:
		saved_net_salvage.append([cell.x, cell.y, _net_salvage[cell]])
	var saved_grating := []
	for cell: Vector2i in steel_decks:
		saved_grating.append([cell.x, cell.y])
	var starter_addresses := {}
	for key: String in starter_positions:
		var cell: Vector2i = starter_positions[key]
		starter_addresses[key] = [cell.x, cell.y]
	var saved_berths := {}
	for key: String in floating_berths:
		var cell: Vector2i = floating_berths[key]
		saved_berths[key] = [cell.x, cell.y]
	return {
		"version": SAVE_VERSION,
		"legacy_layout": legacy_layout, "salvaged_count": salvaged_count,
		"handbook_completed": handbook_completed.keys(),
		"population": population.snapshot(),
		"build_limit": build_limit,
		"decks": saved_decks,
		"buildings": saved_buildings,
		"debris": saved_debris,
		"salvage_jobs": saved_jobs,
		"net_salvage": saved_net_salvage,
		"steel_decks": saved_grating, "station": station.snapshot(),
		"industry": industry.snapshot(), "settlement": settlement.snapshot(),
		"construction": construction.snapshot(), "aquaculture": aquaculture.snapshot(),
		"expedition": expedition.snapshot(), "fields": fields.snapshot(),
		"cabin_oxygen": cabin_oxygen, "assisted_ventilation": assisted_ventilation,
		"shore_pickups": shore_pickups.duplicate(),
		"pump_arrival": pump_arrival_tick, "station_arrival": station_arrival_tick,
		"workshop_water": workshop_water,
		"floating_facilities": floating_facilities.keys(),
		"starter_positions": starter_addresses,
		"floating_berths": saved_berths,
		"crew_output_credit": _crew_output_credit,
		"wood": wood, "metal": metal,
		"source_water": source_water, "raw_water": raw_water,
		"pump_motor_installed": pump_motor_installed, "electric_pump_on": electric_pump_on,
		"tank_water": tank_water, "brine_water": brine_water,
		"sea_intake_installed": sea_intake_installed, "sea_intake_open": sea_intake_open,
		"seawater_drawn": seawater_drawn, "brine_transferred": brine_transferred,
		"freshwater_total": freshwater_total,
		"worker_assigned": worker_assigned, "filter_enabled": filter_enabled,
		"freshwater_valve_open": freshwater_valve_open,
		"auto_salvage": auto_salvage, "tick": tick,
		"next_debris_id": _next_debris_id, "spawn_index": _spawn_index,
	}


func restore(data: Dictionary) -> bool:
	var saved_version: Variant = data.get("version")
	if not _is_integer(saved_version, 1, SAVE_VERSION):
		return false
	var legacy := int(saved_version) == 1
	var furnished: Variant = data.get("legacy_layout", true)
	if not furnished is bool or not _is_integer(data.get("salvaged_count", 0), 0):
		return false
	var completed: Variant = data.get("handbook_completed", [])
	if not completed is Array or completed.size() > 1024:
		return false
	var handbook := {}
	for id: Variant in completed:
		if not id is String or id.is_empty() or id.length() > 64 or handbook.has(id):
			return false
		handbook[id] = true
	var saved_limit: Variant = data.get("build_limit", MAX_BUILD_DISTANCE)
	if not _is_integer(saved_limit, MAX_BUILD_DISTANCE, Construction.MAX_GRID):
		return false
	build_limit = int(saved_limit)
	var movable_water := int(saved_version) >= 10
	var counters: Array[String] = ["wood", "metal", "source_water", "raw_water", "tank_water",
		"brine_water", "freshwater_total", "tick", "next_debris_id", "spawn_index"]
	for key: String in counters:
		if not _is_integer(data.get(key), 0):
			return false
	for key: String in ["worker_assigned", "filter_enabled", "auto_salvage"]:
		if not data.get(key) is bool:
			return false
	if not data.get("freshwater_valve_open", true) is bool:
		return false
	if not _valid_saved_water(data, START_SOURCE_WATER if furnished else 0):
		return false
	var saved_decks: Variant = data.get("decks")
	var saved_buildings: Variant = data.get("buildings")
	var saved_debris: Variant = data.get("debris")
	if not (saved_decks is Array and saved_buildings is Array and saved_debris is Array):
		return false
	var loaded_decks: Dictionary[Vector2i, bool] = {}
	for item: Variant in saved_decks:
		if not _is_saved_cell(item, 2):
			return false
		var cell := Vector2i(int(item[0]), int(item[1]))
		if loaded_decks.has(cell):
			return false
		loaded_decks[cell] = true
	var saved_grating: Variant = data.get("steel_decks", [])
	var saved_station: Variant = data.get("station", {})
	if not saved_grating is Array or not saved_station is Dictionary:
		return false
	var loaded_station := StationProject.new()
	var loaded_facilities := {}
	var saved_facilities: Variant = data.get("floating_facilities", [])
	if not saved_facilities is Array:
		return false
	for facility in saved_facilities:
		if not facility is String or not FACILITIES.has(facility) or loaded_facilities.has(facility):
			return false
		loaded_facilities[facility] = true
	var saved_workshop_water: Variant = data.get("workshop_water", 0)
	var saved_crew_credit: Variant = data.get("crew_output_credit", 0.0)
	var saved_motor_installed: Variant = data.get("pump_motor_installed", false)
	var saved_electric_pump: Variant = data.get("electric_pump_on", false)
	if not (saved_motor_installed is bool and saved_electric_pump is bool):
		return false
	if saved_electric_pump and (not saved_motor_installed or data["worker_assigned"]):
		return false
	if not _is_integer(saved_workshop_water, 0, TANK_CAPACITY):
		return false
	if not _is_number(saved_crew_credit) or saved_crew_credit < 0.0 or saved_crew_credit >= 1.0:
		return false
	if not loaded_station.restore(saved_station) or int(data["tank_water"]) + loaded_station.freshwater + int(saved_workshop_water) > TANK_CAPACITY:
		return false
	var loaded_industry := Industry.new(furnished)
	var industry_data: Variant = data.get("industry", {})
	if not industry_data is Dictionary or (not industry_data.is_empty() and not loaded_industry.restore(industry_data)):
		return false
	var loaded_settlement := Settlement.new()
	var settlement_data: Variant = data.get("settlement", {})
	if not settlement_data is Dictionary or not loaded_settlement.restore(settlement_data):
		return false
	if not _is_integer(data.get("pump_arrival", 0), 0) or not _is_integer(data.get("station_arrival", 0), 0):
		return false
	var loaded_steel: Dictionary[Vector2i, bool] = {}
	var loaded_starter: Dictionary = STARTER_POSITIONS.duplicate() if furnished else {}
	var addresses: Variant = data.get("starter_positions", {})
	if not addresses is Dictionary:
		return false
	var starter_occupied := {}
	for key: Variant in addresses:
		var cell: Variant = addresses[key]
		if not STARTER_POSITIONS.has(key) or not _is_saved_cell(cell, 2):
			return false
		loaded_starter[key] = Vector2i(int(cell[0]), int(cell[1]))
	for key: String in loaded_starter:
		for cell: Vector2i in starter_cells(key, loaded_starter[key]):
			if not loaded_decks.has(cell) or starter_occupied.has(cell):
				return false
			starter_occupied[cell] = key
	for item: Variant in saved_grating:
		if not _is_saved_cell(item, 2):
			return false
		var grating := Vector2i(int(item[0]), int(item[1]))
		if not loaded_decks.has(grating) or loaded_steel.has(grating):
			return false
		loaded_steel[grating] = true
	if int(saved_version) < 5:
		for key in FACILITIES:
			var facility: Dictionary = FACILITIES[key]
			if int(facility["mass"]) > StationParts.WOOD_TILE_CAPACITY:
				loaded_steel[facility["deck"]] = true
	var radius := 2 if furnished else 1
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			if not loaded_decks.has(Vector2i(x, z)):
				return false
	var loaded_buildings: Dictionary[Vector2i, String] = {}
	var loaded_ready_ticks: Dictionary[Vector2i, int] = {}
	var loaded_net_outwards: Dictionary[Vector2i, Vector2i] = {}
	var legacy_nets: Dictionary[Vector2i, int] = {}
	var loaded_water_cells := {}
	for item: Variant in saved_buildings:
		if not _is_saved_cell(item, 4 if legacy else 5) or not item[2] is String or not _is_integer(item[3], 0):
			return false
		var cell := Vector2i(int(item[0]), int(item[1]))
		var kind: String = item[2]
		if loaded_buildings.has(cell) or legacy_nets.has(cell):
			return false
		if kind == "net":
			if legacy:
				if not loaded_decks.has(cell):
					return false
				legacy_nets[cell] = int(item[3])
				continue
			if not _is_integer(item[4], 0, CARDINAL_DIRECTIONS.size() - 1):
				return false
			var outward := CARDINAL_DIRECTIONS[int(item[4])]
			if loaded_decks.has(cell) or not loaded_decks.has(cell - outward) or not _net_reaches_open_water(cell, outward, loaded_decks):
				return false
			loaded_net_outwards[cell] = outward
		elif not loaded_decks.has(cell):
			return false
		if SALVAGE_DEVICES.has(kind):
			loaded_ready_ticks[cell] = int(item[3])
		else:
			if kind not in START_BUILDINGS.values() or loaded_water_cells.has(kind) or (not movable_water and START_BUILDINGS.get(cell, "") != kind):
				return false
			loaded_water_cells[kind] = cell
		loaded_buildings[cell] = kind
	for cell: Vector2i in START_BUILDINGS:
		var kind: String = START_BUILDINGS[cell]
		if cell == BRINE_CELL and not movable_water and not loaded_buildings.has(cell):
			loaded_buildings[cell] = "brine_tank"
			loaded_water_cells[kind] = cell
		if furnished and not loaded_water_cells.has(kind):
			return false
	if (saved_motor_installed or data["worker_assigned"]) and not loaded_water_cells.has("pump"):
		return false
	if data.get("sea_intake_installed", false) and not loaded_water_cells.has("source"):
		return false
	var refunded_nets := 0
	for cell: Vector2i in legacy_nets:
		var dock: Vector2i = _closest_water_net_cell(cell, loaded_decks, loaded_buildings)
		if dock == Vector2i.ZERO:
			refunded_nets += 1
			continue
		loaded_buildings[dock] = "net"
		loaded_net_outwards[dock] = _find_net_outward(dock, loaded_decks)
		loaded_ready_ticks[dock] = legacy_nets[cell]
	var loaded_net_salvage: Dictionary[Vector2i, bool] = {}
	if int(saved_version) < 9:
		for cell: Vector2i in loaded_net_outwards:
			loaded_net_salvage[cell] = data["auto_salvage"]
	else:
		var saved_net_salvage: Variant = data.get("net_salvage")
		if not saved_net_salvage is Array or saved_net_salvage.size() != loaded_net_outwards.size():
			return false
		for item: Variant in saved_net_salvage:
			if not _is_saved_cell(item, 3) or not item[2] is bool:
				return false
			var cell := Vector2i(int(item[0]), int(item[1]))
			if not loaded_net_outwards.has(cell) or loaded_net_salvage.has(cell):
				return false
			loaded_net_salvage[cell] = item[2]
	var next_id: int = int(data["next_debris_id"])
	if next_id < 1 or saved_debris.size() > DEBRIS_LIMIT:
		return false
	var loaded_debris: Dictionary[int, Dictionary] = {}
	for item: Variant in saved_debris:
		if not _is_saved_debris(item, next_id):
			return false
		var debris_id := int(item[0])
		var position := Vector2(float(item[2]), float(item[3]))
		if loaded_debris.has(debris_id) or loaded_decks.has(_debris_cell(position)):
			return false
		loaded_debris[debris_id] = {"kind": item[1], "position": position}
	var loaded_jobs: Dictionary[Vector2i, Dictionary] = {}
	var saved_jobs: Variant = [] if legacy else data.get("salvage_jobs")
	if not saved_jobs is Array:
		return false
	var claimed_ids: Dictionary[int, bool] = {}
	for item: Variant in saved_jobs:
		if not _is_saved_cell(item, 5) or not _is_integer(item[2], 1, next_id - 1):
			return false
		var cell := Vector2i(int(item[0]), int(item[1]))
		var id: int = int(item[2])
		if not loaded_ready_ticks.has(cell) or loaded_jobs.has(cell) or not loaded_debris.has(id) or claimed_ids.has(id):
			return false
		var device: Dictionary = SALVAGE_DEVICES[loaded_buildings[cell]]
		if not _is_integer(item[3], 0, int(data["tick"])) or not _is_integer(item[4], int(data["tick"]) + 1):
			return false
		if int(item[4]) != int(item[3]) + int(device["duration"]):
			return false
		loaded_jobs[cell] = {"target_id": id, "start_tick": int(item[3]), "end_tick": int(item[4])}
		claimed_ids[id] = true
	if loaded_station.built:
		if loaded_station.is_floating():
			for cell: Vector2i in loaded_decks:
				if loaded_station.site_occupied(cell):
					return false
		else:
			for offset: Vector2i in StationProject.DECK_OFFSETS:
				if not loaded_decks.has(loaded_station.site + offset):
					return false
		for cell: Vector2i in loaded_buildings:
			if loaded_station.site_occupied(cell):
				return false
	var loaded_berths := {}
	var berths: Variant = data.get("floating_berths", {})
	if not berths is Dictionary:
		return false
	var used_berths := {}
	for facility: String in loaded_facilities:
		if not loaded_starter.has(facility):
			return false
		var water: Vector2i = loaded_starter[facility] + FACILITIES[facility]["water"] - FACILITIES[facility]["deck"]
		if berths.has(facility):
			if not _is_saved_cell(berths[facility], 2):
				return false
			water = Vector2i(int(berths[facility][0]), int(berths[facility][1]))
			if not CARDINAL_DIRECTIONS.any(func(direction: Vector2i): return loaded_decks.has(water + direction)):
				return false
			loaded_berths[facility] = water
		if used_berths.has(water):
			return false
		used_berths[water] = true
		if loaded_decks.has(water) or loaded_buildings.has(water) or (loaded_station.built and loaded_station.site_occupied(water)):
			return false
	if data.get("sea_intake_installed", false) and (
		not loaded_decks.has(SEA_INTAKE_CELL) or loaded_buildings.has(SEA_INTAKE_CELL)
		or (loaded_station.built and loaded_station.site_occupied(SEA_INTAKE_CELL))
	):
		return false
	var construction_data: Variant = data.get("construction", {})
	var aquatic_data: Variant = data.get("aquaculture", {})
	var expedition_data: Variant = data.get("expedition", {})
	var oxygen: Variant = data.get("cabin_oxygen", 6)
	var ventilation: Variant = data.get("assisted_ventilation", false)
	var pickups: Variant = data.get("shore_pickups", {})
	var new_construction := Construction.new()
	var new_aquaculture := Aquaculture.new()
	var new_expedition := Expedition.new()
	var new_fields := Fields.new()
	var new_population := Population.new()
	if not new_population.restore(data.get("population", {})):
		return false
	if not (construction_data is Dictionary and aquatic_data is Dictionary and pickups is Dictionary):
		return false
	if not construction_data.is_empty() and not new_construction.restore(construction_data):
		return false
	if not aquatic_data.is_empty() and not new_aquaculture.restore(aquatic_data):
		return false
	if not expedition_data is Dictionary or (not expedition_data.is_empty() and not new_expedition.restore(expedition_data)):
		return false
	if not new_fields.restore(data.get("fields", {})) or not new_fields.valid_irrigation_sites(new_construction, loaded_decks, loaded_water_cells.get("tank", Vector2i(100, 100))):
		return false
	if not _is_integer(oxygen, 0, 12) or not ventilation is bool:
		return false
	for item in pickups:
		if item not in ["sand", "obsidian", "ore"] or not _is_integer(pickups[item], 0, int(data["tick"])):
			return false
	construction = new_construction
	population = new_population
	legacy_layout = furnished
	salvaged_count = int(data.get("salvaged_count", 0))
	handbook_completed = handbook
	aquaculture = new_aquaculture
	expedition = new_expedition
	fields = new_fields
	cabin_oxygen = int(oxygen)
	assisted_ventilation = ventilation
	shore_pickups.clear()
	for item in pickups:
		shore_pickups[item] = int(pickups[item])
	station = loaded_station
	industry = loaded_industry
	settlement = loaded_settlement
	pump_arrival_tick = int(data.get("pump_arrival", 0))
	pump_motor_installed = saved_motor_installed
	electric_pump_on = saved_electric_pump
	station_arrival_tick = int(data.get("station_arrival", 0))
	workshop_water = int(saved_workshop_water)
	floating_facilities = loaded_facilities
	starter_positions = loaded_starter
	floating_berths = loaded_berths
	_crew_output_credit = float(saved_crew_credit)
	steel_decks = loaded_steel
	decks = loaded_decks
	buildings = loaded_buildings
	_net_outwards = loaded_net_outwards
	_net_salvage = loaded_net_salvage
	_device_ready_ticks = loaded_ready_ticks
	debris = loaded_debris
	salvage_jobs = loaded_jobs
	wood = int(data["wood"]) + refunded_nets * int(BUILD_COSTS["net"]["wood"])
	metal = int(data["metal"]) + refunded_nets * int(BUILD_COSTS["net"]["metal"])
	source_water = int(data["source_water"])
	sea_intake_installed = data.get("sea_intake_installed", false)
	sea_intake_open = data.get("sea_intake_open", false)
	seawater_drawn = int(data.get("seawater_drawn", 0))
	raw_water = int(data["raw_water"])
	tank_water = int(data["tank_water"])
	brine_water = int(data["brine_water"])
	brine_transferred = int(data.get("brine_transferred", 0))
	freshwater_total = int(data["freshwater_total"])
	deck_feed_tick = -100
	barrel_feed_tick = -100
	ocean_feed_tick = -100
	membrane_flow_tick = -100
	worker_assigned = data["worker_assigned"]
	filter_enabled = data["filter_enabled"]
	freshwater_valve_open = data.get("freshwater_valve_open", true)
	auto_salvage = data["auto_salvage"]
	tick = int(data["tick"])
	_next_debris_id = next_id
	_spawn_index = int(data["spawn_index"])
	return true


func _closest_water_net_cell(previous: Vector2i, platform: Dictionary, equipment: Dictionary) -> Vector2i:
	# The center is always deck, so ZERO can identify saves with no available berth.
	var closest := Vector2i.ZERO
	var closest_distance := INF
	for support: Vector2i in platform:
		for direction: Vector2i in CARDINAL_DIRECTIONS:
			var candidate := support + direction
			if absi(candidate.x) > build_limit or absi(candidate.y) > build_limit:
				continue
			if platform.has(candidate) or equipment.has(candidate):
				continue
			if _find_net_outward(candidate, platform) == Vector2i.ZERO:
				continue
			var distance := candidate.distance_squared_to(previous)
			if distance < closest_distance:
				closest = candidate
				closest_distance = distance
	return closest


func _valid_saved_water(data: Dictionary, initial: int) -> bool:
	var installed: Variant = data.get("sea_intake_installed", false)
	var intake_open: Variant = data.get("sea_intake_open", false)
	var drawn: Variant = data.get("seawater_drawn", 0)
	var transferred: Variant = data.get("brine_transferred", 0)
	if not (installed is bool and intake_open is bool and _is_integer(drawn, 0) and _is_integer(transferred, 0)):
		return false
	return (
		data["source_water"] <= initial
		and data["raw_water"] <= RAW_CAPACITY
		and data["tank_water"] <= TANK_CAPACITY
		and data["tank_water"] <= data["freshwater_total"]
		and data["brine_water"] <= BRINE_CAPACITY
		and (installed or (not intake_open and drawn == 0))
		and int(transferred) % BRINE_TRANSFER_LITERS == 0
		and data["brine_water"] + transferred == data["freshwater_total"]
		and data["source_water"] + data["raw_water"] + 2 * data["freshwater_total"] == initial + drawn
	)


func _is_saved_cell(item: Variant, count: int) -> bool:
	return (
		item is Array and item.size() == count
		and _is_integer(item[0], -build_limit, build_limit)
		and _is_integer(item[1], -build_limit, build_limit)
	)


func _is_saved_debris(item: Variant, next_id: int) -> bool:
	return (
		item is Array and item.size() == 4
		and _is_integer(item[0], 1, next_id - 1) and SALVAGE_LOOT.has(item[1])
		and _is_number(item[2]) and _is_number(item[3])
		and absf(float(item[2])) <= 20.0 and absf(float(item[3])) <= 20.0
	)


func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _is_integer(value: Variant, lower: int, upper: int = 2147483647) -> bool:
	return _is_number(value) and float(value) == floorf(float(value)) and value >= lower and value <= upper
