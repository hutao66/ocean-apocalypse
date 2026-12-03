extends RefCounted

signal changed
signal resources_returned(material: String, quantity: int)

const Geo := preload("res://Simulation/Exploration/world_geography.gd")
const SAVE_VERSION := 5
const CARGO_LIMIT_KG := 40
const TIDE_PERIOD := 3600.0
const FIELD_OXYGEN := 48.0
const FIELD_RECORDS := {
	"survivor_record": "救援签收", "city_record": "舟山泵站记录", "antarctic_archive": "南极封存档案",
	"adelaide_manifest": "阿德莱德转运舱清单", "kuroshio_log": "流灯灯塔值班簿", "malacca_log": "海峡旧关站过驳单",
	"azores_log": "断线外洋海缆站通报", "yanbu_berth_register": "盐埠浮城泊位簿", "grit_cargo_register": "白砾联城货单",
	"singapore_log": "新加坡旧港潮闸记录",
}
const ANTARCTIC_ARCHIVE := "aq.archive.peninsula.01"
const ADELAIDE := "aq.archive.adelaide.02"
const SITES := {
	"shoal": {
		"name": "白砾滩", "place": "东潮诸埠 · 低潮沙洲", "coord": Vector2(121.03, 29.19),
		"description": "沙洲北缘露出一段沉积断面。涨潮时，靠泊礁道会没入水下。",
		"seconds": 300, "tide": true, "land": true,
		"deposits": {
			"shore_grit": {"name": "混合砂砾", "stock": 24, "batch": 4, "kg": 3, "seconds": 240, "kit": "sampling"},
			"silica": {"name": "石英砂", "stock": 18, "batch": 3, "kg": 2, "seconds": 300, "kit": "sampling"},
		},
	},
	"ridge": {
		"name": "赤脊岛", "place": "东潮诸埠 · 岩脊露头", "coord": Vector2(120.49, 30.26),
		"description": "石崖上的红褐断层含铁，北坡还能采到黑曜石。高岸索道可绕过潮水，工具要从船边搬上坡。",
		"seconds": 480, "tide": false, "land": true,
		"deposits": {
			"iron_oxide": {"name": "氧化铁矿料", "stock": 27, "batch": 3, "kg": 6, "seconds": 420, "kit": "quarry"},
			"limestone": {"name": "石灰石颗粒", "stock": 18, "batch": 4, "kg": 4, "seconds": 360, "kit": "quarry"},
			"obsidian": {"name": "黑曜石", "stock": 16, "batch": 3, "kg": 5, "seconds": 360, "kit": "quarry"},
		},
	},
	"wreck": {
		"name": "浮标残骸", "place": "东潮诸埠 · 海上漂流带", "coord": Vector2(123.07, 30.48),
		"description": "海图记录了漂浮标记。靠近后先定位散开的残骸，再用钩索回收带标签的旧料。",
		"seconds": 240, "tide": false, "land": false,
		"deposits": {
			"salvage_mix": {"name": "回收混合料", "stock": 14, "batch": 3, "kg": 4, "seconds": 240, "kit": "salvage"},
			"survivor_record": {"name": "救生筏乘员", "stock": 1, "batch": 1, "kg": 8, "seconds": 90, "kit": "salvage", "field_only": true},
		},
	},
	"drowned_city": {
		"name": "石灯沉城", "place": "东潮诸埠 · 旧舟山港", "coord": Vector2(122.21, 29.99),
		"description": "沿旧舟山港的街口回波进入泵站，从淹没街区回收泵站记录或塑料。",
		"seconds": 540, "tide": false, "land": false, "field_only": true,
		"deposits": {
			"city_record": {"name": "旧城密封记录箱", "stock": 1, "batch": 1, "kg": 4, "seconds": 180, "kit": "dive"},
			"city_plastic": {"name": "海底城回收塑料", "stock": 15, "batch": 3, "kg": 2, "seconds": 100, "kit": "dive"},
			"salvage_mix": {"name": "回收混合料", "stock": 12, "batch": 3, "kg": 4, "seconds": 120, "kit": "dive"},
		},
	},
	ANTARCTIC_ARCHIVE: {
		"name": "白昼外陆架档案站", "place": "霜峡南缘 · 旧布兰斯菲尔德海峡", "coord": Vector2(-60.00, -63.10),
		"description": "从布兰斯菲尔德海峡下潜，搜寻南极半岛外陆架上的封存航路记录。",
		"seconds": 1080, "tide": false, "land": false, "field_only": true,
		"deposits": {
			"antarctic_archive": {"name": "极地封存档案舱", "stock": 1, "batch": 1, "kg": 9, "seconds": 240, "kit": "dive"},
			"salvage_mix": {"name": "回收混合料", "stock": 12, "batch": 3, "kg": 4, "seconds": 120, "kit": "dive"},
		},
	},
	ADELAIDE: {
		"name": "裂舷转运残舱", "place": "霜峡南缘 · 旧阿德莱德岛外海", "coord": Vector2(-68.05, -67.65),
		"description": "根据极地档案标注的回收线，从断裂舱体右侧绕至转运柜，取回末次交接清单。",
		"seconds": 1380, "tide": false, "land": false, "field_only": true,
		"deposits": {
			"adelaide_manifest": {"name": "转运舱密封清单", "stock": 1, "batch": 1, "kg": 8, "seconds": 220, "kit": "dive"},
			"salvage_mix": {"name": "回收混合料", "stock": 12, "batch": 3, "kg": 4, "seconds": 120, "kit": "dive"},
		},
	},
	"kuroshio_beacon": {
		"name": "流灯灯塔遗址", "place": "流灯海 · 离岛山坡", "coord": Vector2(131.02, 27.15),
		"description": "沿折断的灯塔外梯上到基座，带回最后一班记录的流速和航向。",
		"seconds": 460, "tide": false, "land": true, "home": "kuroshio",
		"deposits": {"kuroshio_log": {"name": "灯塔值班簿", "stock": 1, "batch": 1, "kg": 3, "seconds": 100, "kit": "sampling", "field_only": true}},
	},
	"malacca_customs": {
		"name": "海峡旧关站", "place": "双流潮廊 · 海上过驳线", "coord": Vector2(104.83, 1.97),
		"description": "旧关站沉没后，浮吊和过驳平台连在一起。沿外缘找到装有交接单的浮仓。",
		"seconds": 510, "tide": false, "land": false, "home": "malacca",
		"deposits": {"malacca_log": {"name": "旧关站过驳单", "stock": 1, "batch": 1, "kg": 5, "seconds": 120, "kit": "salvage", "field_only": true}},
	},
	"azores_cables": {
		"name": "断线海缆站", "place": "断线外洋 · 旧亚速尔外陆架", "coord": Vector2(-24.97, 36.45),
		"description": "顺着落在海底的海缆找检修箱，收回中断前发往各港的通报。",
		"seconds": 610, "tide": false, "land": false, "field_only": true, "home": "azores",
		"deposits": {"azores_log": {"name": "海缆站密封通报箱", "stock": 1, "batch": 1, "kg": 7, "seconds": 150, "kit": "dive"}},
	},
	"yanbu_floating_city": {
		"name": "盐埠浮城", "place": "东潮诸埠 · 海上聚居城", "coord": Vector2(122.95, 29.32),
		"description": "港务联络网沿内港浮桥布置住舱、路灯和货站。到港务柜签收泊位簿。",
		"seconds": 260, "tide": false, "land": false,
		"deposits": {"yanbu_berth_register": {"name": "泊位簿副本", "stock": 1, "batch": 1, "kg": 1, "seconds": 60, "kit": "salvage", "field_only": true}},
	},
	"grit_floating_city": {
		"name": "白砾联城", "place": "东潮诸埠 · 海上工坊群", "coord": Vector2(121.63, 29.49),
		"description": "几列工坊浮台拱卫白砾货运水道。进港后领取联城供货单副本。",
		"seconds": 330, "tide": false, "land": false,
		"deposits": {"grit_cargo_register": {"name": "联城供货单", "stock": 1, "batch": 1, "kg": 1, "seconds": 60, "kit": "salvage", "field_only": true}},
	},
	"singapore_submerged": {
		"name": "双闸沉城", "place": "双流潮廊 · 旧新加坡港", "coord": Vector2(103.85, 1.27),
		"description": "从旧新加坡港城区的街口下潜，找到潮闸值班记录和散落的港务料箱。",
		"seconds": 620, "tide": false, "land": false, "field_only": true, "home": "malacca",
		"deposits": {"singapore_log": {"name": "潮闸值班记录箱", "stock": 1, "batch": 1, "kg": 6, "seconds": 160, "kit": "dive"}},
	},
}
const KITS := {"sampling": "筛盘与样品袋", "quarry": "采石工具与搬运篮", "salvage": "钩索与回收筐", "dive": "巡检潜具"}
const KIT_KG := {"sampling": 4, "quarry": 10, "salvage": 5, "dive": 12}
const ROUTES := {"direct": "直航", "sheltered": "避风航线"}
const BOAT_QUALITY := {"wreck": 1, "shoal": 1, "ridge": 2, "kuroshio_beacon": 2, "malacca_customs": 2, "yanbu_floating_city": 1, "grit_floating_city": 1}
const MOVEMENT_PHASES := ["outbound", "returning"]
const WORK_PHASES := ["survey", "extracting"]
const SHORE_PHASES := ["arrived", "survey", "extracting", "ready"]

var phase := "port"
var site_id := ""
var route_id := "direct"
var kit_id := ""
var elapsed := 0.0
var duration := 0.0
var local_time := 0.0
var sea_condition := ""
var cargo: Dictionary = {}
var survey_log: Dictionary = {}
var remaining: Dictionary = {}
var operation_material := ""
var notice := ""
var field_work := false
var field_pending: Dictionary = {}
var field_position := Vector3(0.0, 0.0, 6.0)
var field_air := FIELD_OXYGEN
var discoveries: Dictionary = {}
var home_id := Geo.STARTING_HOME
var relocation_target := ""
var relocation_elapsed := 0.0
var relocation_duration := 0.0
var dispatch_travel_factor := 1.0
var _movement_factor := 1.0
var _delivering := false
var _progression: Callable


func _init() -> void:
	remaining = _make_starting_stock()


func bind_progression(provider: Callable) -> void:
	_progression = provider
	changed.emit()


func home_name() -> String:
	return Geo.HOMES[home_id]["name"]


func home_position() -> Vector2:
	var origin: Vector2 = Geo.HOMES[home_id]["coord"]
	if relocation_target.is_empty():
		return origin
	return _relocation_position(origin, Geo.HOMES[relocation_target]["coord"], relocation_elapsed / relocation_duration)


func bulletin_context() -> Dictionary:
	return {
		"region": Geo.HOMES[home_id]["area"], "home": home_name(), "home_position": home_position(),
		"sea_condition": sea_condition, "phase": phase, "site": site_id,
		"site_name": SITES.get(site_id, {}).get("name", ""), "relocation": relocation_target,
		"relocation_name": Geo.HOMES.get(relocation_target, {}).get("name", ""),
		"discoveries": discoveries.keys(),
	}


func bulletin() -> String:
	var anchor := home_name()
	if not relocation_target.is_empty():
		anchor += "，正在迁往%s" % Geo.HOMES[relocation_target]["name"]
	var reports := PackedStringArray()
	for record: String in discoveries:
		reports.append(FIELD_RECORDS[record])
	var fleet := "探索艇靠泊" if phase == "port" else "探索艇在%s航次中" % SITES[site_id]["name"]
	var sea: String = {"storm": "风暴", "rough": "风浪", "calm": "平稳"}.get(sea_condition, "待报")
	return "浮台 %s。海况%s。%s。已归档 %s。" % [anchor, sea, fleet, "无" if reports.is_empty() else "、".join(reports)]


func _relocation_position(origin: Vector2, destination: Vector2, progress: float) -> Vector2:
	var longitude := origin.x + wrapf(destination.x - origin.x, -180.0, 180.0) * progress
	return Vector2(wrapf(longitude, -180.0, 180.0), lerpf(origin.y, destination.y, progress))


func relocation_fault(destination: String) -> String:
	if not Geo.HOMES.has(destination) or destination == home_id:
		return "请选择另一处外泊地。"
	if not relocation_target.is_empty():
		return "浮台正在迁航。"
	if phase != "port" or not cargo.is_empty():
		return "先召回探索船并卸货，再迁航。"
	if sea_condition == "storm":
		return "风暴期间暂停迁航。"
	if _progression.is_valid():
		var access: Dictionary = _progression.call()
		if not access.get("dock", false) or int(access.get("boat_quality", 0)) < 2:
			return "迁航需要探索船坞和二级测绘艇先行领航。"
	return ""


func relocation_seconds(destination: String, origin: String = "") -> float:
	if origin.is_empty():
		origin = home_id
	var distance := Geo.distance_km(Geo.HOMES[origin]["coord"], Geo.HOMES[destination]["coord"])
	return ceilf((420.0 + distance * 0.20) / 6.0) * 6.0


func relocate(destination: String) -> bool:
	var fault := relocation_fault(destination)
	if not fault.is_empty():
		return _fault(fault)
	relocation_target = destination
	relocation_elapsed = 0.0
	relocation_duration = relocation_seconds(destination)
	notice = "浮台开始迁往%s。" % Geo.HOMES[destination]["name"]
	changed.emit()
	return true


func _advance_relocation(quantum: float) -> void:
	if relocation_target.is_empty() or sea_condition == "storm":
		return
	var rate := 0.5 if sea_condition == "rough" else 1.0
	relocation_elapsed = minf(relocation_duration, relocation_elapsed + quantum * rate)
	if relocation_elapsed < relocation_duration:
		return
	home_id = relocation_target
	relocation_target = ""
	relocation_elapsed = 0.0
	relocation_duration = 0.0
	notice = "浮台已抵达%s。" % home_name()
	changed.emit()


func progression_fault(destination: String) -> String:
	var required_home: String = SITES.get(destination, {}).get("home", "")
	if not required_home.is_empty() and required_home != home_id:
		return "先把浮台移到%s。" % Geo.HOMES[required_home]["name"]
	if destination == ADELAIDE and not discoveries.has("antarctic_archive"):
		return "先把南极档案站的封存航路记录带回浮台归档。"
	if not _progression.is_valid():
		return ""
	var access: Dictionary = _progression.call()
	if destination in ["drowned_city", "azores_cables", "singapore_submerged"]:
		return "需要建成水下探险装置。" if not access.get("underwater_rig", false) else ""
	if destination in [ANTARCTIC_ARCHIVE, ADELAIDE]:
		if not access.get("dock", false):
			return "需要建成探险码头，再升级潜艇。"
		return "需要在探险码头升级潜艇。" if not access.get("upgraded_submarine", false) else ""
	if BOAT_QUALITY.has(destination):
		if not access.get("dock", false):
			return "需要建成探险码头。"
		if int(access.get("boat_quality", 0)) < int(BOAT_QUALITY[destination]):
			return "当前船只无法抵达。需要 %d 级探险船。" % BOAT_QUALITY[destination]
	return ""


func _make_starting_stock() -> Dictionary:
	var starting := {}
	for id: String in SITES:
		var deposits: Dictionary = SITES[id]["deposits"]
		var stock: Dictionary = {}
		for material: String in deposits:
			stock[material] = deposits[material]["stock"]
		starting[id] = stock
	return starting


func launch(destination: String, route: String, kit: String) -> bool:
	var fault := launch_fault(destination, route, kit)
	if not fault.is_empty():
		return _fault(fault)
	site_id = destination
	route_id = route
	kit_id = kit
	field_position = Vector3(0.0, 0.0, 6.0)
	field_air = FIELD_OXYGEN
	_start("outbound", travel_seconds(destination, route), "离开浮台，正在驶向%s。" % SITES[destination]["name"])
	return true


func launch_fault(destination: String, route: String, kit: String) -> String:
	if not relocation_target.is_empty():
		return "浮台正在迁航，抵达后才能派船。"
	if phase != "port" or not cargo.is_empty():
		return "先完成当前航次并卸下货物。"
	if not SITES.has(destination) or not ROUTES.has(route) or not KITS.has(kit):
		return "请选航点、航线和随船工具。"
	var progression_block := progression_fault(destination)
	if not progression_block.is_empty():
		return progression_block
	if SITES[destination].get("field_only", false) and kit != "dive":
		return "下潜航点需要巡检潜具。"
	if sea_condition == "storm":
		return "风暴期间港口封航，风浪减弱后可出发。"
	if route == "direct" and sea_condition == "rough":
		return "当前风浪封锁直航，可改走避风航线。"
	return ""


func start_survey() -> bool:
	if phase != "arrived":
		return _fault("先抵达并完成靠泊。")
	if not shore_access_open():
		return _fault("潮位过高，等待礁道露出。")
	var land: bool = SITES[site_id]["land"]
	_start("survey", 180.0 if land else 120.0, "正在测定滩头和露头位置。" if land else "正在定位漂浮残骸。")
	return true


func field_survey() -> bool:
	if phase != "arrived":
		return false
	if not shore_access_open() or sea_condition == "storm":
		return _fault("潮位或海况暂时不允许现场测绘。")
	survey_log[site_id] = true
	_start("ready", 0.0, "现场已测绘，可开始作业。")
	return true


func extract(material: String, from_field := false) -> bool:
	var fault := extraction_fault(material)
	if not fault.is_empty():
		return _fault(fault)
	var deposit: Dictionary = SITES[site_id]["deposits"][material]
	if not from_field and (SITES[site_id].get("field_only", false) or deposit.get("field_only", false)):
		return _fault("这批货须在现场收取。")
	if from_field and (sea_condition == "storm" or not field_pending.is_empty()):
		return _fault("请把手头一批交回船上，或等待海况好转。")
	field_work = from_field
	operation_material = material
	_start("extracting", float(deposit["seconds"]), "正在采集并装筐。")
	return true


func extraction_fault(material: String) -> String:
	if phase != "ready":
		return "先完成踏勘或定位。"
	var deposit: Dictionary = SITES[site_id]["deposits"].get(material, {})
	if deposit.is_empty():
		return "此处没有该样品。"
	if deposit["kit"] != kit_id:
		return "下次出航请带%s。" % KITS[deposit["kit"]]
	if int(remaining[site_id][material]) <= 0:
		return "已登记的可采料位耗尽。"
	if cargo_kg() + int(deposit["kg"]) > CARGO_LIMIT_KG:
		return "船舱已无足够载重，先返航卸货。"
	if not shore_access_open():
		return "潮位过高，等待礁道露出。"
	return ""


func start_return() -> bool:
	var fault := return_fault()
	if not fault.is_empty():
		return _fault(fault)
	_start("returning", travel_seconds(site_id, route_id), "离开航点，正在返航。")
	return true


func return_fault() -> String:
	if phase not in ["arrived", "ready"]:
		return "结束作业后才可离泊。"
	if not field_pending.is_empty():
		return "现场有待装船物件，先把它交回船上。"
	if not at_field_home():
		return "先回到现场的船边。"
	if sea_condition == "storm":
		return "风暴期间先稳固泊位，风浪减弱后可离泊。"
	if not shore_access_open():
		return "礁道被涨潮封住，等低潮后离泊。"
	return ""


func cancel_work() -> bool:
	if phase not in WORK_PHASES:
		return false
	var next := "arrived" if phase == "survey" else "ready"
	operation_material = ""
	field_work = false
	_start(next, 0.0, "已收起工具，可继续等候或返航。")
	return true


func unload(material: String, receive: Callable) -> bool:
	if phase != "port" or _delivering or not cargo.has(material) or (not FIELD_RECORDS.has(material) and not receive.is_valid()):
		return false
	var amount: int = cargo[material]
	_delivering = true
	var accepted: bool = FIELD_RECORDS.has(material) or receive.call(material, amount) == true
	_delivering = false
	if not accepted:
		return _fault("仓位暂时装不下整批货，货物留在船上。")
	cargo.erase(material)
	if FIELD_RECORDS.has(material):
		discoveries[material] = 1
	resources_returned.emit(material, amount)
	notice = "已登记%s。" % FIELD_RECORDS[material] if FIELD_RECORDS.has(material) else "已卸货 %d 份。" % amount
	changed.emit()
	return true


func advance_seconds(game_seconds: float, condition: String = "") -> void:
	if not is_finite(game_seconds) or game_seconds <= 0.0:
		return
	var previous_clock := floori(local_time / 60.0)
	var previous_condition := sea_condition
	sea_condition = condition
	var available := game_seconds
	while available > 0.0:
		var quantum := minf(available, 6.0)
		local_time += quantum
		_advance_operation(quantum)
		_advance_relocation(quantum)
		_advance_diving(quantum)
		available -= quantum
	if previous_clock != floori(local_time / 60.0) or previous_condition != sea_condition:
		changed.emit()


func _advance_operation(quantum: float) -> void:
	if duration <= 0.0:
		return
	if phase in WORK_PHASES and not shore_access_open():
		return
	if field_work and sea_condition == "storm":
		return
	var rate := movement_rate() if phase in MOVEMENT_PHASES else 1.0
	elapsed = minf(duration, elapsed + quantum * rate)
	if elapsed >= duration:
		_complete_phase()


func _complete_phase() -> void:
	match phase:
		"outbound":
			var surveyed := survey_log.has(site_id)
			_start("ready" if surveyed else "arrived", 0.0, "抵达%s。" % SITES[site_id]["name"])
		"survey":
			survey_log[site_id] = true
			_start("ready", 0.0, "样品、露头与料位已登记。")
		"extracting":
			var material := operation_material
			var deposit: Dictionary = SITES[site_id]["deposits"][material]
			var available := floori(float(CARGO_LIMIT_KG - cargo_kg()) / float(deposit["kg"]))
			var quantity := mini(int(remaining[site_id][material]), mini(int(deposit["batch"]), available))
			if field_work:
				field_pending[material] = quantity
			else:
				cargo[material] = int(cargo.get(material, 0)) + quantity
			remaining[site_id][material] -= quantity
			operation_material = ""
			var destination := "已取到%s %d 份，请带回船边。" if field_work else "已装入%s %d 份。"
			field_work = false
			_start("ready", 0.0, destination % [deposit["name"], quantity])
		"returning":
			_start("port", 0.0, "已回到浮台。可将船上货物移入仓库。" if not cargo.is_empty() else "已回到浮台。")


func travel_seconds(destination: String, route: String) -> float:
	return _travel_from(destination, route, home_id, dispatch_travel_factor)


func _travel_from(destination: String, route: String, origin: String, factor := 1.0) -> float:
	var direct := float(SITES[destination]["seconds"])
	if origin != Geo.STARTING_HOME:
		var location: Vector2 = SITES[destination]["coord"]
		var extra := Geo.distance_km(Geo.HOMES[origin]["coord"], location) * 0.12
		direct += roundf(extra / 6.0) * 6.0
	return snappedf((direct + (180.0 if route == "sheltered" else 0.0)) * factor, 1.0)


func shore_access_open() -> bool:
	return site_id.is_empty() or not bool(SITES[site_id]["tide"]) or is_low_tide()


func is_low_tide() -> bool:
	return fposmod(local_time, TIDE_PERIOD) < TIDE_PERIOD * 0.5


func tide_minutes_remaining() -> int:
	return ceili((TIDE_PERIOD * 0.5 - fposmod(local_time, TIDE_PERIOD * 0.5)) / 60.0)


func cargo_kg() -> int:
	if site_id.is_empty():
		return 0
	var total: int = KIT_KG[kit_id] if phase != "port" else 0
	for material: String in cargo:
		total += int(cargo[material]) * int(SITES[site_id]["deposits"][material]["kg"])
	for material: String in field_pending:
		total += int(field_pending[material]) * int(SITES[site_id]["deposits"][material]["kg"])
	return total


func load_field_cargo() -> bool:
	if phase != "ready" or field_pending.is_empty():
		return false
	for material: String in field_pending:
		cargo[material] = int(cargo.get(material, 0)) + int(field_pending[material])
	field_pending.clear()
	notice = "现场回收物已装船，返航后可卸货。"
	changed.emit()
	return true


func consume_field_air(amount: float) -> void:
	field_air = maxf(0.0, field_air - amount)


func at_field_home() -> bool:
	return field_position.distance_to(Vector3(0.0, 0.0, 6.0)) <= 1.45


func _advance_diving(quantum: float) -> void:
	if field_position.y >= -0.25 or not SITES.get(site_id, {}).get("field_only", false) or phase not in ["arrived", "ready", "extracting"]:
		return
	var depth_extra := maxf(0.0, -field_position.y - 3.0) * 0.005
	consume_field_air(quantum * (0.034 + depth_extra))
	if field_air > 0.0:
		return
	if field_work:
		cancel_work()
	field_position = Vector3(0.0, 0.0, 6.0)
	notice = "应急缆已收回潜具。潜舱氧气用尽，补给后可重新下潜。"
	changed.emit()


func refill_field_air(supply: Callable) -> bool:
	if not SITES.get(site_id, {}).get("field_only", false) or not at_field_home() or field_air >= FIELD_OXYGEN - 0.1:
		return false
	if supply.is_valid() and supply.call(1) == true:
		field_air = FIELD_OXYGEN
		notice = "已消耗一份船用氧气，重新充满潜具。"
	else:
		field_air = maxf(field_air, FIELD_OXYGEN * 0.72)
		notice = "利用潜具备用循环获得有限作业余量。"
	changed.emit()
	return true


func progress() -> float:
	return elapsed / duration if duration > 0.0 else 0.0


func movement_rate() -> float:
	if sea_condition == "storm":
		return 0.0 if route_id == "direct" else 0.5
	if sea_condition == "rough" and route_id == "direct":
		return 0.5
	return 1.0


func minutes_remaining() -> int:
	var speed := movement_rate() if phase in MOVEMENT_PHASES else 1.0
	if speed == 0.0:
		return -1
	return ceili((duration - elapsed) / (speed * 60.0))


func _start(next: String, seconds: float, message: String) -> void:
	_movement_factor = dispatch_travel_factor if next in MOVEMENT_PHASES else 1.0
	phase = next
	elapsed = 0.0
	duration = seconds
	notice = message
	changed.emit()


func _fault(message: String) -> bool:
	notice = message
	changed.emit()
	return false


func snapshot() -> Dictionary:
	return {
		"version": SAVE_VERSION, "phase": phase, "site": site_id, "route": route_id, "kit": kit_id,
		"elapsed": elapsed, "duration": duration, "clock": local_time, "condition": sea_condition,
		"operation": operation_material, "cargo": cargo.duplicate(), "survey": survey_log.duplicate(),
		"stock": remaining.duplicate(true), "notice": notice,
		"field_work": field_work, "field_pending": field_pending.duplicate(), "air": snappedf(field_air, 0.000001),
		"position": [field_position.x, field_position.y, field_position.z], "discoveries": discoveries.duplicate(), "movement_factor": _movement_factor,
		"home": home_id, "relocation": relocation_target, "relocation_elapsed": relocation_elapsed,
	}


func restore(data: Dictionary) -> bool:
	var saved_phase: Variant = data.get("phase")
	var site: Variant = data.get("site")
	var route: Variant = data.get("route")
	var kit: Variant = data.get("kit")
	var operation: Variant = data.get("operation")
	var saved_home: Variant = data.get("home", Geo.STARTING_HOME)
	var next_home: Variant = data.get("relocation", "")
	var relocation_time: Variant = data.get("relocation_elapsed", 0.0)
	if not _count(data.get("version"), 1, SAVE_VERSION) or saved_phase not in ["port", "outbound", "arrived", "survey", "ready", "extracting", "returning"]:
		return false
	if not (site is String and kit is String and operation is String) or not ROUTES.has(route):
		return false
	if not saved_home is String or not Geo.HOMES.has(saved_home) or not next_home is String or not _number(relocation_time):
		return false
	if site.is_empty() and (saved_phase != "port" or not kit.is_empty()) or not site.is_empty() and (not SITES.has(site) or not KITS.has(kit)):
		return false
	var saved_cargo: Variant = data.get("cargo")
	var saved_stock: Variant = data.get("stock")
	var saved_survey: Variant = data.get("survey")
	if not (saved_cargo is Dictionary and saved_stock is Dictionary and saved_survey is Dictionary):
		return false
	if int(data["version"]) == 1:
		var migrated_stock: Dictionary = _make_starting_stock()
		for old_site: String in saved_stock:
			if not migrated_stock.has(old_site) or not saved_stock[old_site] is Dictionary:
				return false
			migrated_stock[old_site].merge(saved_stock[old_site], true)
		saved_stock = migrated_stock
	elif int(data["version"]) < SAVE_VERSION:
		saved_stock = saved_stock.duplicate(true)
		if int(data["version"]) == 2 and saved_stock.get("drowned_city") is Dictionary and not saved_stock["drowned_city"].has("city_plastic"):
			saved_stock["drowned_city"]["city_plastic"] = SITES["drowned_city"]["deposits"]["city_plastic"]["stock"]
		if not saved_stock.has(ADELAIDE):
			saved_stock[ADELAIDE] = _make_starting_stock()[ADELAIDE]
		for new_site: String in ["kuroshio_beacon", "malacca_customs", "azores_cables", "yanbu_floating_city", "grit_floating_city", "singapore_submerged"]:
			if not saved_stock.has(new_site):
				saved_stock[new_site] = _make_starting_stock()[new_site]
	if not _valid_stock(saved_stock, saved_survey):
		return false
	var deposits: Dictionary = SITES[site]["deposits"] if SITES.has(site) else {}
	var mass: int = int(KIT_KG.get(kit, 0))
	var restored_cargo: Dictionary = {}
	var pending: Variant = data.get("field_pending", {})
	var working: Variant = data.get("field_work", false)
	var position_data: Variant = data.get("position", [0.0, 0.0, 6.0])
	var air: Variant = data.get("air", FIELD_OXYGEN)
	var saved_discoveries: Variant = data.get("discoveries", {})
	if not pending is Dictionary or pending.size() > 1 or (not pending.is_empty() and saved_phase != "ready"):
		return false
	if not working is bool or (working and saved_phase != "extracting") or not _number(air) or air < 0 or air > FIELD_OXYGEN:
		return false
	if not position_data is Array or position_data.size() != 3 or not saved_discoveries is Dictionary:
		return false
	for coordinate: Variant in position_data:
		if not _number(coordinate) or absf(float(coordinate)) > 12.0:
			return false
	var restored_discoveries: Dictionary = {}
	for key: Variant in saved_discoveries:
		if not FIELD_RECORDS.has(key) or not _count(saved_discoveries[key], 1, 1):
			return false
		restored_discoveries[key] = 1
	for material: Variant in saved_cargo:
		if not deposits.has(material) or not _count(saved_cargo[material], 1, int(deposits[material]["stock"]) - int(saved_stock[site][material])):
			return false
		var quantity := int(saved_cargo[material])
		restored_cargo[material] = quantity
		mass += quantity * int(deposits[material]["kg"])
	var restored_pending: Dictionary = {}
	for material: Variant in pending:
		if not deposits.has(material) or not _count(pending[material], 1, int(deposits[material]["stock"]) - int(saved_stock[site][material]) - int(restored_cargo.get(material, 0))):
			return false
		restored_pending[material] = int(pending[material])
		mass += restored_pending[material] * int(deposits[material]["kg"])
	if mass > CARGO_LIMIT_KG:
		return false
	var relocation_total := 0.0
	if not next_home.is_empty():
		if not Geo.HOMES.has(next_home) or next_home == saved_home or saved_phase != "port" or not restored_cargo.is_empty():
			return false
		relocation_total = relocation_seconds(next_home, saved_home)
		if relocation_time < 0.0 or relocation_time >= relocation_total:
			return false
	elif relocation_time != 0.0:
		return false
	var expected_duration := 0.0
	var voyage_factor: Variant = data.get("movement_factor", 1.0)
	if not _number(voyage_factor) or float(voyage_factor) < 0.88 or float(voyage_factor) > 1.12:
		return false
	if saved_phase in MOVEMENT_PHASES:
		expected_duration = _travel_from(site, route, saved_home, float(voyage_factor))
	elif saved_phase == "survey":
		expected_duration = 180.0 if bool(SITES[site]["land"]) else 120.0
	elif saved_phase == "extracting":
		if not deposits.has(operation) or int(saved_stock[site][operation]) <= 0 or deposits[operation]["kit"] != kit or mass + int(deposits[operation]["kg"]) > CARGO_LIMIT_KG:
			return false
		expected_duration = float(deposits[operation]["seconds"])
	if (saved_phase != "extracting" and not operation.is_empty()) or (saved_phase in ["ready", "extracting"] and not saved_survey.has(site)):
		return false
	var saved_elapsed: Variant = data.get("elapsed")
	var clock: Variant = data.get("clock")
	if data.get("duration") != expected_duration or not _number(saved_elapsed) or float(saved_elapsed) < 0.0 or float(saved_elapsed) > expected_duration or not _number(clock) or float(clock) < 0.0:
		return false
	phase = saved_phase
	_movement_factor = float(voyage_factor)
	home_id = saved_home
	relocation_target = next_home
	relocation_elapsed = float(relocation_time)
	relocation_duration = relocation_total
	site_id = site
	route_id = route
	kit_id = kit
	operation_material = operation
	cargo = restored_cargo
	remaining = _normalize_stock(saved_stock)
	field_work = working
	field_pending = restored_pending
	field_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	field_air = float(air)
	discoveries = restored_discoveries
	survey_log = saved_survey.duplicate()
	duration = expected_duration
	elapsed = float(saved_elapsed)
	local_time = float(clock)
	sea_condition = str(data.get("condition", ""))
	notice = str(data.get("notice", ""))
	changed.emit()
	return true


func _valid_stock(saved_stock: Dictionary, saved_survey: Dictionary) -> bool:
	if saved_stock.size() != SITES.size():
		return false
	for surveyed: Variant in saved_survey:
		if not SITES.has(surveyed) or saved_survey[surveyed] != true:
			return false
	for id: String in SITES:
		var deposits: Dictionary = SITES[id]["deposits"]
		var stock: Variant = saved_stock.get(id)
		if not stock is Dictionary or stock.size() != deposits.size():
			return false
		for material: String in deposits:
			if not _count(stock.get(material), 0, int(deposits[material]["stock"])):
				return false
	return true


func _normalize_stock(saved_stock: Dictionary) -> Dictionary:
	var restored_stock := saved_stock.duplicate(true)
	for id: String in restored_stock:
		var deposits: Dictionary = restored_stock[id]
		for material: String in deposits:
			deposits[material] = int(deposits[material])
	return restored_stock


func _count(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value) and float(value) == floorf(float(value)) and value >= minimum and value <= maximum


func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
