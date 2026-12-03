extends RefCounted

const Weather := preload("res://Simulation/Weather/weather_simulation.gd")
const Equipment := preload("res://Data/Construction/equipment_catalog.gd")
const Expedition := preload("res://Simulation/Exploration/expedition_simulation.gd")
const STAGES := ["archive", "insulation", "provisions", "latch", "running", "care"]
const ARCHIVE_STATUS := "从海图找到对应谱系的档案，带回浮台后卸货入册。"
const SPECIES_ARCHIVES := {
	"triceratops": "antarctic_archive", "tyrannosaurus": "antarctic_archive",
	"stegosaurus": "adelaide_manifest", "ankylosaurus": "adelaide_manifest",
	"microraptor": "kuroshio_log", "velociraptor": "kuroshio_log", "therizinosaurus": "kuroshio_log",
	"oviraptor": "malacca_log", "parasaurolophus": "malacca_log",
	"spinosaurus": "singapore_log", "plesiosaurus": "singapore_log",
	"brachiosaurus": "azores_log", "mosasaurus": "azores_log", "quetzalcoatlus": "azores_log",
}
const CYCLE_STEPS := 6
const TICKS_PER_CYCLE := Weather.TICKS_PER_HOUR
const POWER_PER_CYCLE := 2
const WATER_PER_ORDER := 2
const MIN_HABITAT_TILES := 25
const MAX_COUNT := 2147483647

var status := ARCHIVE_STATUS
var stage := "archive"
var selected := ""
var individuals: Dictionary = {}

var _allowed: Array[String] = []
var _cycles := 0
var _next_tick := 0
var _next_id := 1


func configure_species(ids: Array[String]) -> void:
	_allowed.clear()
	for id: String in ids:
		if _valid_species_id(id) and id not in _allowed:
			_allowed.append(id)
	_update_idle_species()


func set_species(id: String) -> bool:
	if id not in _allowed:
		return _blocked("这份物种记录尚未在复育舱登记。")
	if stage != "archive" and selected != id:
		return _blocked("当前工单已锁定物种，请先完成交接。")
	selected = id
	return true


func operate(tool: String, world) -> bool:
	if not world.construction.has_equipment(Equipment.REVIVAL_CHAMBER):
		return _blocked("请在甲板安装古生物复育舱。")
	if tool != stage or stage == "running":
		return _blocked("当前工单步骤为%s。" % _stage_label())
	match tool:
		"archive":
			if selected not in _allowed:
				return _blocked("请先选择已登记的物种。")
			if not world.expedition.discoveries.has(archive_for(selected)):
				return _blocked("缺少%s。请从海图标注的航点带回，在浮台卸货入册。" % Expedition.FIELD_RECORDS[archive_for(selected)])
			stage = "insulation"
			status = "档案卡已就位。请安装 1 份保温内衬。"
		"insulation":
			if int(world.construction.materials.get("cold_liner", 0)) < 1:
				return _blocked("建材仓缺少 1 份保温内衬。")
			world.construction.materials["cold_liner"] -= 1
			stage = "provisions"
			status = "保温内衬已装好。请交接 1 份谷物和 2 L 淡水。"
		"provisions":
			if int(world.settlement.inventory.get("grain", 0)) < 1 or world.available_water() < WATER_PER_ORDER:
				return _blocked("请备齐 1 份谷物和 2 L 船用淡水。")
			world.take_water(WATER_PER_ORDER)
			world.settlement.inventory["grain"] -= 1
			stage = "latch"
			status = "备用口粮与淡水已归入舱旁照料位。现在可以锁紧舱门。"
		"latch":
			if not _has_habitat(world):
				return _blocked("照料位已满。可增加甲板上的照料空间。")
			if int(world.industry.energy.get("electric", 0)) < POWER_PER_CYCLE:
				return _blocked("配电库存不足，启动前需要至少 %d 份电力。" % POWER_PER_CYCLE)
			stage = "running"
			_next_tick = int(world.tick) + TICKS_PER_CYCLE
			status = "舱门已锁定。复育装置开始计时。"
		"care":
			if not _has_habitat(world):
				return _blocked("照料位已满。腾出栖地后才能交接。")
			var individual_id := "revived_%06d" % _next_id
			individuals[individual_id] = {"id": individual_id, "species": selected, "arrival_tick": int(world.tick), "stage": "care"}
			_next_id += 1
			stage = "archive"
			_cycles = 0
			_next_tick = 0
			status = "新个体已完成照料交接，档案编号 %s。" % individual_id
			_update_idle_species()
	return true


static func archive_for(species: String) -> String:
	return SPECIES_ARCHIVES.get(species, "antarctic_archive")


func step(world, weather) -> void:
	var tick := int(world.tick)
	if stage != "running" or tick < _next_tick:
		return
	if not world.construction.has_equipment(Equipment.REVIVAL_CHAMBER):
		status = "设备待机。请在甲板安装古生物复育舱。"
		return
	if not _has_habitat(world):
		status = "设备待机。照料位已满，腾出空间后可继续。"
		return
	# A built-in, fictional chamber controller extends the ambient operating range.
	if weather.temperature_c < -15.0 or weather.temperature_c > 44.0:
		status = "设备待机。外界温度超出保温舱运行范围。"
		return
	if not world.industry.supply_electric_load(POWER_PER_CYCLE):
		status = "设备待机。配电不足，已有进度保留。"
		return
	_cycles += 1
	_next_tick = tick + TICKS_PER_CYCLE
	if _cycles == CYCLE_STEPS:
		stage = "care"
		_next_tick = 0
		status = "装置完成。请把照料工具放到舱门，登记新个体。"
	else:
		status = "复育装置运行中 · 已完成 %d / %d 有效游戏小时。" % [_cycles, CYCLE_STEPS]


func is_running(tick: int) -> bool:
	return stage == "running" and tick < _next_tick


func report() -> String:
	return "%s · %d / %d 有效游戏小时 · 已登记个体 %d\n%s" % [_stage_label(), _cycles, CYCLE_STEPS, individuals.size(), status]


func _stage_label() -> String:
	const LABELS := {"archive": "装入档案", "insulation": "安装保温内衬", "provisions": "交接照料物资", "latch": "锁紧舱门", "running": "复育运行", "care": "照料交接"}
	return LABELS[stage]


func _has_habitat(world) -> bool:
	@warning_ignore("integer_division")
	var capacity: int = world.decks.size() / MIN_HABITAT_TILES
	return individuals.size() < capacity


func _blocked(reason: String) -> bool:
	status = reason
	return false


func snapshot() -> Dictionary:
	return {"version": 1, "stage": stage, "selected": selected, "status": status, "individuals": individuals.duplicate(true),
		"cycles": _cycles, "next_tick": _next_tick, "next_id": _next_id}


func restore(data: Variant, world_tick: int = -1) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		stage = "archive"
		selected = ""
		status = ARCHIVE_STATUS
		individuals.clear()
		_cycles = 0
		_next_tick = 0
		_next_id = 1
		_update_idle_species()
		return true
	var saved_stage: Variant = data.get("stage")
	var saved_selected: Variant = data.get("selected")
	var saved_status: Variant = data.get("status")
	var saved_individuals: Variant = data.get("individuals")
	var cycles: Variant = data.get("cycles")
	var next_tick: Variant = data.get("next_tick")
	var next_id: Variant = data.get("next_id")
	if data.get("version") != 1 or saved_stage not in STAGES or not saved_status is String or not saved_individuals is Dictionary:
		return false
	if not saved_selected is String or (saved_selected.is_empty() and saved_stage != "archive") or (not saved_selected.is_empty() and not _valid_species_id(saved_selected)):
		return false
	if not _is_count(cycles, CYCLE_STEPS) or not _is_count(next_tick, MAX_COUNT + TICKS_PER_CYCLE) or not _is_count(next_id, MAX_COUNT) or int(next_id) <= 0:
		return false
	if not _valid_progress(saved_stage, int(cycles), int(next_tick)):
		return false
	if world_tick >= 0 and int(next_tick) > world_tick + TICKS_PER_CYCLE:
		return false
	var last_arrival_tick := world_tick if world_tick >= 0 else MAX_COUNT
	var parsed: Dictionary = {}
	for individual_id: Variant in saved_individuals:
		var individual: Variant = saved_individuals[individual_id]
		if not individual_id is String or not individual_id.begins_with("revived_") or not individual is Dictionary:
			return false
		var index: String = individual_id.trim_prefix("revived_")
		if not index.is_valid_int() or int(index) <= 0 or int(index) >= int(next_id) or ("revived_%06d" % int(index)) != individual_id:
			return false
		if individual.get("id") != individual_id or individual.get("stage") != "care" or not _valid_species_id(individual.get("species")) or not _is_count(individual.get("arrival_tick"), last_arrival_tick):
			return false
		parsed[individual_id] = {"id": individual_id, "species": individual["species"], "arrival_tick": int(individual["arrival_tick"]), "stage": "care"}
	stage = saved_stage
	selected = saved_selected
	status = saved_status
	individuals = parsed
	_cycles = int(cycles)
	_next_tick = int(next_tick)
	_next_id = int(next_id)
	_update_idle_species()
	return true


func _update_idle_species() -> void:
	if stage == "archive" and not _allowed.is_empty() and selected not in _allowed:
		selected = _allowed[0]


func _valid_progress(saved_stage: String, cycles: int, next_tick: int) -> bool:
	if saved_stage == "running":
		return cycles < CYCLE_STEPS and next_tick > 0
	return next_tick == 0 and (cycles == CYCLE_STEPS if saved_stage == "care" else cycles == 0)


func _valid_species_id(value: Variant) -> bool:
	return value is String and not value.is_empty() and value.length() <= 64 and value.is_valid_identifier()


func _is_count(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == floorf(float(value)) and value >= 0 and value <= maximum
