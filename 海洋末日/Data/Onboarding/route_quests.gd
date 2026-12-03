extends RefCounted

const Readiness := preload("res://Simulation/Exploration/expedition_readiness.gd")
const Life := preload("res://Data/Onboarding/route_quests_life.gd")
const Industry := preload("res://Data/Onboarding/route_quests_industry.gd")

const CHAPTER_INFO := {
	"raft": {"title": "木筏", "icon": "build", "family": "water", "quests": [
		"salvage", "extend_deck", "intake", "hand_pump", "tanks", "first_water", "sorter", "workbench",
	]},
	"settlement": {"title": "聚落", "icon": "person", "family": "stores", "quests": [
		"small_shelter", "new_resident", "medium_shelter", "large_shelter", "forecast", "stars", "stage", "first_specialist",
	]},
	"planting": {"title": "种植", "icon": "seed", "family": "growth", "quests": [
		"field", "rice", "greenhouse", "seed_selection", "mushroom", "tree",
	]},
	"cuisine": {"title": "美食", "icon": "bowl", "family": "kitchen", "quests": [
		"fishing", "fish_pen", "galley", "canteen",
	]},
	"power": {"title": "能源", "icon": "power", "family": "stores", "quests": [
		"hand_power", "dynamo", "steam_loop", "sealed_power",
	]},
	"chemistry": {"title": "化学", "icon": "air", "family": "chemistry", "quests": [
		"ore", "foundry", "organic", "oxygen",
	]},
	"expedition": {"title": "探险", "icon": "chart", "family": "chart", "quests": [
		"dock", "boat", "voyage", "dive", "submarine", "archives",
	]},
	"trade": {"title": "交易", "icon": "crate", "family": "stores", "quests": ["port", "trade"]},
}

# Each objective specifies a live world counter, its source, its threshold and the label shown in the book.
const BASE_QUESTS := {
	"salvage": {
		"title": "海面送来了快递", "label": "打捞", "icon": "crate", "at": Vector2(0.13, 0.30),
		"needs": [], "goals": [["salvage", "", 1, "收回漂浮物"]],
		"note": "轻触海面上的漂木、箱子或桶，物资会入仓。拖动海面找漂流带，双指捏合或滚轮可以缩放。第一块木料先留给扩建。",
	},
	"extend_deck": {
		"title": "给脚后跟留一格", "label": "扩甲板", "icon": "build", "at": Vector2(0.36, 0.30),
		"needs": ["salvage"], "goals": [["deck", "", 10, "甲板格"]],
		"note": "木筏起步只有九格。打开木甲板蓝图，把新木板铺到紧邻木筏的空水格。电脑也可右键点甲板，手机长按甲板。先往木筏左前侧扩一格，留给船底取水口。",
		"blueprints": ["deck"],
	},
	"intake": {
		"title": "先问海要一桶", "label": "取原水", "icon": "water", "at": Vector2(0.63, 0.30),
		"needs": ["extend_deck"], "goals": [["starter", "source", 1, "原水进水桶"], ["intake", "", 1, "船底取水口"]],
		"note": "把原水进水桶装在左前侧扩建位的内侧。在桶的面板装好并打开船底取水口，需另备 2 木料、1 金属。里面的原海水经淡化后才能喝。",
		"blueprints": ["source"],
	},
	"hand_pump": {
		"title": "肌肉是第一台电机", "label": "手摇送水", "icon": "hand", "at": Vector2(0.87, 0.30),
		"needs": ["intake"], "goals": [["starter", "pump", 1, "手摇泵"]],
		"note": "让泵贴着取水桶，给出水侧的膜滤器留位。把工位上的分工手柄向下扳，水手会走到泵旁作业。",
		"blueprints": ["pump"],
	},
	"sorter": {
		"title": "潮水也能上夜班", "label": "集捞网", "icon": "crate", "at": Vector2(0.13, 0.72),
		"needs": ["salvage", "extend_deck"], "goals": [["net", "", 1, "临水集捞网"]],
		"note": "在甲板边缘的水格安装集捞网，选漂流物常经过的一边。网会截住进网的物资，离得太远就伸手捞。",
		"blueprints": ["net"],
	},
	"workbench": {
		"title": "螺丝别掉海里", "label": "创造台", "icon": "tools", "at": Vector2(0.36, 0.72),
		"needs": ["extend_deck"], "goals": [["starter", "bench", 1, "创造台"]],
		"note": "在甲板装一张创造台。准备复合蓝图时，按槽位要求放入有对应标签的泵芯、滤膜或支架，再把装好的整机带上船。",
		"blueprints": ["bench"],
	},
	"tanks": {
		"title": "两只罐各有各的命", "label": "排卤留淡", "icon": "valve", "at": Vector2(0.87, 0.72),
		"needs": ["hand_pump"],
		"goals": [["starter", "filter", 1, "膜滤器"], ["starter", "tank", 1, "淡水罐"], ["starter", "brine_tank", 1, "盐卤罐"]],
		"note": "膜滤器贴着手摇泵，淡水罐和盐卤罐分接两路。透明罐能看水位，留意开阀和液体种类。",
		"blueprints": ["filter", "tank", "brine_tank"],
	},
	"first_water": {
		"title": "给值班水手的第一壶", "label": "第一壶水", "icon": "water", "at": Vector2(0.63, 0.72),
		"needs": ["tanks"], "goals": [["freshwater", "", 3, "累计产出淡水（升）"]],
		"note": "打开原水桶的船底取水口，确认滤芯和淡水阀已开启，再分派一人摇泵。看淡水罐水位升起，边上的盐卤罐也该见水。",
	},
	"small_shelter": {
		"title": "晚上轮流听雨", "label": "小避难所", "icon": "build", "at": Vector2(0.14, 0.28),
		"needs": ["extend_deck"], "goals": [["equipment", "shelter_small", 1, "小型避难所"]],
		"note": "选小型避难所蓝图，在毗邻船体的空水面安放。独立浮体节省甲板，舱位可以留给新来的居民。",
		"blueprints": ["shelter_small"],
	},
	"new_resident": {
		"title": "添一双筷子", "label": "接收居民", "icon": "person", "at": Vector2(0.38, 0.28),
		"needs": ["small_shelter"], "goals": [["population", "", 3, "普通居民"]],
		"note": "建好避难所后给来船留舱位。一游戏小时后会有居民自动登船，上方人口会更新。船上仍有未招募的联系人时，记得最后一个舱位预留给电台招募。",
		"blueprints": ["shelter_small"],
	},
	"medium_shelter": {
		"title": "终于有门牌了", "label": "中避难所", "icon": "build", "at": Vector2(0.63, 0.28),
		"needs": ["small_shelter"], "goals": [["equipment", "shelter_medium", 1, "中型避难所"]],
		"note": "挑一片连着甲板的空水域造中型避难所。开工前先规划船坞、进水口和居民舱的伸展方向。",
		"blueprints": ["shelter_medium"],
	},
	"large_shelter": {
		"title": "名单需要翻面了", "label": "大避难所", "icon": "build", "at": Vector2(0.87, 0.28),
		"needs": ["medium_shelter"], "goals": [["equipment", "shelter_large", 1, "大型避难所"]],
		"note": "大型避难所需要成片空水域和一侧系泊位。把浮体放在能通往船上工位的一侧，再拿长期产水与口粮配额接新人。",
		"blueprints": ["shelter_large"],
	},
	"first_specialist": {
		"title": "频道里有人答了", "label": "招专业船员", "icon": "radio", "at": Vector2(0.14, 0.72),
		"needs": ["small_shelter"], "goals": [["specialists", "", 1, "已招募特殊船员"]],
		"note": "拨到船上电台，翻阅每位联系人的来历和登船条件。满足他或她的条件，并留一个空舱位，就能发出招募邀请。",
		"action": ["residents", "打开船上电台", "radio"],
	},
	"forecast": {
		"title": "今天的雨有名字", "label": "气象站", "icon": "weather", "at": Vector2(0.38, 0.72),
		"needs": ["new_resident"], "goals": [["equipment", "weather_station", 1, "气象站"]],
		"note": "给风向标和雨量筒留出空场。气象站为据点增加人口容量，出航与播种前可再从节气界面查风浪和低温。",
		"blueprints": ["weather_station"],
	},
	"stars": {
		"title": "看得比桅杆高一点", "label": "天文台", "icon": "inspect", "at": Vector2(0.63, 0.72),
		"needs": ["new_resident"], "goals": [["equipment", "observatory", 1, "天文台"]],
		"note": "搭出瞭望星空的观测舱，为航路与夜间观测留个值班岗位。建好后据点能容纳更多人。",
		"blueprints": ["observatory"],
	},
	"stage": {
		"title": "谢幕也得看潮表", "label": "歌剧院", "icon": "person", "at": Vector2(0.87, 0.72),
		"needs": ["new_resident"], "goals": [["equipment", "opera_house", 1, "歌剧院"]],
		"note": "在平台边规划一座能让水手们下班见面的剧场。设施建成后会提高人口容量。",
		"blueprints": ["opera_house"],
	},
	"field": {
		"title": "给蔬菜发一张船票", "label": "苗床", "icon": "seed", "at": Vector2(0.19, 0.44),
		"needs": ["first_water"], "goals": [["equipment", "topsoil_bed", 1, "常规土苗床"]],
		"note": "先拣够普通土壤和种子。到苗床挑一个空畦播种，再看种子的耐盐条件和苗床墒情。雨后要排水，霜冻时等回暖或搬进大棚。",
		"blueprints": ["topsoil_bed"],
	},
	"rice": {
		"title": "稻田只认那根淡水管", "label": "水稻田", "icon": "water", "at": Vector2(0.46, 0.18),
		"needs": ["field"], "goals": [["equipment", "rice_paddy", 1, "甲板水稻田"]],
		"note": "把淡水罐和稻田接到同一条液体管道，再开田间进水阀。先留足船员饮水，水层稳定后下秧。",
		"blueprints": ["rice_paddy"],
	},
	"greenhouse": {
		"title": "给春天装一扇窗", "label": "大棚", "icon": "air", "at": Vector2(0.78, 0.32),
		"needs": ["field", "oxygen"], "goals": [["equipment", "greenhouse", 1, "通风增氧大棚"]],
		"note": "低温和霜冻里把育苗移进大棚。检查回路的氧气储备，接入气管后开通风，随天气调节保温。",
		"blueprints": ["greenhouse"],
	},
	"seed_selection": {
		"title": "两盆菜的擂台", "label": "作物选育", "icon": "seed", "at": Vector2(0.46, 0.44),
		"needs": ["field"], "goals": [["equipment", "crop_breeding_station", 1, "作物表型选育台"]],
		"note": "在两只盆里分别放入样本。保持培养条件，观察表现差异，再从适合船上环境的盆里留种。",
		"blueprints": ["crop_breeding_station"],
	},
	"mushroom": {
		"title": "见不得阳光的晚餐", "label": "菌菇棚", "icon": "seed", "at": Vector2(0.36, 0.74),
		"needs": ["field"], "goals": [["equipment", "mushroom_cellar", 1, "菌菇棚"]],
		"note": "给菌床留遮光和湿润的基质，播下菌种。收成可以从种植工位送进食品仓，再到厨房查菜单。",
		"blueprints": ["mushroom_cellar"],
	},
	"tree": {
		"title": "把明年的船板种下去", "label": "育林浮圃", "icon": "seed", "at": Vector2(0.76, 0.74),
		"needs": ["field"], "goals": [["equipment", "tree_planter", 1, "育林浮圃"]],
		"note": "在浮圃蓄土育苗，持续供给淡水。收获的木料能进建材仓，补充扩船与工位施工。",
		"blueprints": ["tree_planter"],
	},
	"fishing": {
		"title": "晚饭需要一点耐心", "label": "钓鱼台", "icon": "fish", "at": Vector2(0.19, 0.29),
		"needs": ["extend_deck"], "goals": [["equipment", "fishing_raft", 1, "钓鱼台"]],
		"note": "到钓鱼台抛竿，等咬钩再稳住线，鱼上船后从分拣处选下锅、入仓或送去同类养殖栏。",
		"blueprints": ["fishing_raft"],
	},
	"fish_pen": {
		"title": "留一尾给下个星期", "label": "养鱼", "icon": "fish", "at": Vector2(0.45, 0.29),
		"needs": ["fishing"], "goals": [["equipment", "fish_pen", 1, "半开放养鱼围栏"]],
		"note": "把同种的活鱼苗分到养殖围栏，投喂后检查水质。成熟的鱼收上船，继续在渔获分拣处安排去向。",
		"blueprints": ["fish_pen"],
	},
	"galley": {
		"title": "先把锅热起来", "label": "厨房", "icon": "bowl", "at": Vector2(0.62, 0.68),
		"needs": ["first_water"], "goals": [["equipment", "galley", 1, "海工厨房"]],
		"note": "在厨房领食谱，准备淡水、食材和热能，把新鲜渔获或园里摘的菜做成一份饭。",
		"blueprints": ["galley"],
	},
	"canteen": {
		"title": "今晚先给夜班打饭", "label": "食堂", "icon": "bowl", "at": Vector2(0.87, 0.68),
		"needs": ["galley"], "goals": [["equipment", "crew_canteen", 1, "船员食堂"]],
		"note": "成品菜进食堂的配餐柜。留种进种子匣，未加工的菜和粮进农产冰箱。",
		"blueprints": ["crew_canteen"],
	},
	"hand_power": {
		"title": "摇一班，蓄一班", "label": "手摇储能", "icon": "hand", "at": Vector2(0.15, 0.51),
		"needs": ["workbench"], "goals": [["equipment", "hand_power_bench", 1, "手摇储能架"]],
		"note": "把摇柄和飞轮装到储能架上。工位上的人力可以存一阵，给机械换档或发电。",
		"blueprints": ["hand_power_bench"],
	},
	"dynamo": {
		"title": "胳膊换来第一束灯", "label": "轴功发电", "icon": "power", "at": Vector2(0.41, 0.51),
		"needs": ["hand_power"], "goals": [["equipment", "hand_dynamo", 1, "轴功发电机"]],
		"note": "把手摇储下的轴功换成电。在接线前决定先供水泵、气体设备，还是先让电热回路上电。",
		"blueprints": ["hand_dynamo"],
	},
	"steam_loop": {
		"title": "锅炉和汽轮机别挨饿", "label": "汽电回路", "icon": "fire", "at": Vector2(0.74, 0.27),
		"needs": ["first_water"], "any_needs": ["dynamo", "eel_current"],
		"goals": [["equipment", "electric_boiler", 1, "电热锅炉"], ["equipment", "steam_turbine", 1, "冷凝汽轮机"]],
		"note": "锅炉消耗电和淡水。把蒸汽送给汽轮机或换热器，回收凝水。决定先开哪台前，看看各路储能和下游负载。",
		"blueprints": ["electric_boiler", "steam_turbine"],
	},
	"sealed_power": {
		"title": "封签完好，冷却到位", "label": "封装核电", "icon": "power", "at": Vector2(0.74, 0.72),
		"needs": ["dynamo"],
		"goals": [["equipment", "sealed_nuclear", 1, "封装式核电机组"], ["equipment", "reactor_coolant_loop", 1, "机组冷却循环柜"]],
		"note": "整组能源匣交接后给回水和储能留容量，确认冷却回路畅通再开机。机组的余热能供保温和工位用热。",
		"blueprints": ["sealed_nuclear", "reactor_coolant_loop"],
	},
	"ore": {
		"title": "矿石先洗个澡", "label": "洗矿", "icon": "crate", "at": Vector2(0.19, 0.27),
		"needs": ["voyage"], "goals": [["equipment", "ore_washing_pit", 1, "湿式矿料洗选台"]],
		"note": "从海岛装回的矿先用淡水洗选。给洗矿后的尾浆留容器，净下来的精矿再送炉线。",
		"blueprints": ["ore_washing_pit"],
	},
	"foundry": {
		"title": "船上的铁终于自己做", "label": "冶炼", "icon": "fire", "at": Vector2(0.48, 0.27),
		"needs": ["ore"], "goals": [["equipment", "iron_reduction_furnace", 1, "铁精矿冶炼轧制线"]],
		"note": "洗好的精矿入炉，保证热量和冷却水。合格铁料转入建材库，下一条船梁就有着落。",
		"blueprints": ["iron_reduction_furnace"],
	},
	"organic": {
		"title": "菜籽进车间", "label": "有机工艺", "icon": "seed", "at": Vector2(0.32, 0.72),
		"needs": ["field"],
		"goals": [["equipment", "organic_mill", 1, "有机物压榨机"], ["equipment", "fermentation_vat", 1, "夹套发酵罐"]],
		"note": "把多余的粮料分出一批给压榨和发酵，安排产物进食品或材料库。设备占用的热和淡水同时记账。",
		"blueprints": ["organic_mill", "fermentation_vat"],
	},
	"oxygen": {
		"title": "有气的瓶也贴标签", "label": "氧气工艺", "icon": "air", "at": Vector2(0.72, 0.72),
		"needs": ["dynamo"], "goals": [["equipment", "air_separator", 1, "空气分离塔"]],
		"note": "空气分离后，给不同气体设缓冲位，供氧接到大棚和水下作业端。离船前先算返程用掉的氧气。",
		"blueprints": ["air_separator"],
	},
	"dock": {
		"title": "海鸥没有出港证", "label": "造船坞", "icon": "build", "at": Vector2(0.13, 0.27),
		"needs": ["extend_deck"], "goals": [["fleet", "dock", 1, "探索船坞"]],
		"note": "在浮台边接出探索船坞，给起降、货物交接和据点迁航留入口。先从近海收集下一艘船的材料。",
		"blueprints": ["expedition_dock"],
	},
	"boat": {
		"title": "别让勘察艇空着回", "label": "备勘察艇", "icon": "chart", "at": Vector2(0.38, 0.27),
		"needs": ["dock"], "goals": [["fleet", "boat_quality", 1, "勘察艇最低等级"]],
		"note": "浅海勘察艇可去近海残骸；打造海岭测绘艇能到更远的浮岛和水上城。远征前按去程和返程一起算水、氧和货舱。",
		"blueprints": ["survey_boat", "survey_cutter"],
	},
	"voyage": {
		"title": "把第一船货放进仓", "label": "首航卸货", "icon": "crate", "at": Vector2(0.63, 0.27),
		"needs": ["boat"], "goals": [["arrival", "voyage", 1, "远征货物卸仓"]],
		"note": "在世界海图选近海残骸，抵达后进入现场测绘并搬运货物。载着货返航，回到船坞后从海图卸货。",
		"action": ["expedition", "打开世界海图", "chart"],
	},
	"port": {
		"title": "靠港先系缆再讲话", "label": "贸易港", "icon": "build", "at": Vector2(0.88, 0.27),
		"needs": ["extend_deck"], "goals": [["equipment", "trade_port", 1, "贸易转运栈桥"]],
		"note": "没设港口时先同经过船只交换物资。港口建成后，海图会显示当地市场、收货报价和可接订单。",
		"blueprints": ["trade_port"],
	},
	"trade": {
		"title": "风浪也要算进运费", "label": "开贸易航线", "icon": "chart", "at": Vector2(0.88, 0.72),
		"needs": ["port"], "goals": [["arrival", "trade", 1, "交付贸易合同"]],
		"note": "打开海图看港口报价。签合同时盘点货物、航时和保鲜，优先交快到期的合同。目标以实际交货为准。",
		"action": ["expedition", "查看区域港口", "chart"],
	},
	"dive": {
		"title": "沉城里还有没拆的管", "label": "下潜装具", "icon": "air", "at": Vector2(0.13, 0.72),
		"needs": ["boat"], "any_needs": ["oxygen", "puffer_air"],
		"goals": [["fleet", "underwater_rig", 1, "水下作业供气架"]],
		"note": "装好供气架，检查潜水装备和氧气余额。沉城有旧塑料和建材，离开水面前算好回船距离。",
		"blueprints": ["dive_rig"],
	},
	"submarine": {
		"title": "收到来自海床的坐标", "label": "深潜船", "icon": "gear", "at": Vector2(0.38, 0.72),
		"needs": ["dive"], "goals": [["fleet", "upgraded_submarine", 1, "深潜远征潜艇"]],
		"note": "在船坞装配潜艇后，海图中具备深潜条件的考察点可以安排航次。各洋域有不同档案与可打捞物，先翻现场目录。",
		"blueprints": ["survey_submarine"],
	},
	"archives": {
		"title": "这只不能用鱼箱接", "label": "伙伴复育", "icon": "partner", "at": Vector2(0.63, 0.72),
		"needs": ["first_water"], "any_needs": ["submarine", "open_ocean"],
		"goals": [["equipment", "revival_chamber", 1, "古生物复育舱"]],
		"note": "从远征点带回虚构谱系档案。复育舱需要舱内保温、船电、淡水和谷物。幼体出舱后到伙伴栏继续照料。",
		"blueprints": ["revival_chamber"],
	},
}

enum Status { LOCKED, AVAILABLE, DONE }

static var PAGES: Dictionary = Life.PAGES.merged(Industry.PAGES)
static var QUESTS: Dictionary = BASE_QUESTS.merged(Life.QUESTS).merged(Industry.QUESTS)
static var CHAPTERS: Dictionary = _chapter_index()
static var LOCATIONS: Dictionary = _quest_index()


static func _chapter_index() -> Dictionary:
	var chapters := CHAPTER_INFO.duplicate(true)
	for id: String in chapters:
		var quests: Array[String] = []
		for page: Dictionary in PAGES.get(id, []):
			quests.append_array(page["quests"])
		chapters[id]["quests"] = quests
	return chapters


static func _quest_index() -> Dictionary:
	var locations := {}
	for chapter: String in PAGES:
		for page: int in PAGES[chapter].size():
			for quest: String in PAGES[chapter][page]["quests"]:
				locations[quest] = {"chapter": chapter, "page": page}
	return locations


static func evaluate(world, readiness: Callable, milestones: Dictionary) -> Dictionary:
	var fleet: Dictionary = readiness.call() if readiness.is_valid() else Readiness.level(world.construction)
	var result := {}
	for id: String in QUESTS:
		_evaluate_quest(id, world, fleet, milestones, result)
	return result


static func _evaluate_quest(id: String, world, fleet: Dictionary, milestones: Dictionary, result: Dictionary) -> void:
	if result.has(id):
		return
	var quest: Dictionary = QUESTS[id]
	var counts: Array[int] = []
	if world.handbook_completed.has(id):
		for goal: Array in quest["goals"]:
			counts.append(goal[2])
		result[id] = {"status": Status.DONE, "counts": counts, "met": counts.size()}
		return
	var available := true
	for dependency: String in quest["needs"]:
		_evaluate_quest(dependency, world, fleet, milestones, result)
		available = available and result[dependency]["status"] == Status.DONE
	var alternatives: Array = quest.get("any_needs", [])
	var alternative_met := alternatives.is_empty()
	for dependency: String in alternatives:
		_evaluate_quest(dependency, world, fleet, milestones, result)
		alternative_met = alternative_met or result[dependency]["status"] == Status.DONE
	available = available and alternative_met
	var met := 0
	for goal: Array in quest["goals"]:
		var count := _read_goal(world, fleet, milestones, goal[0], goal[1])
		counts.append(count)
		if count >= goal[2]:
			met += 1
	var status := Status.LOCKED
	if available:
		status = Status.DONE if met == counts.size() else Status.AVAILABLE
	if status == Status.DONE:
		world.handbook_completed[id] = true
	result[id] = {"status": status, "counts": counts, "met": met}


static func _read_goal(world, fleet: Dictionary, milestones: Dictionary, kind: String, id: String) -> int:
	match kind:
		"salvage": return maxi(world.salvaged_count, int(milestones.get("salvage", false)))
		"deck": return world.decks.size()
		"net": return int(world.buildings.values().has("net"))
		"starter": return int(world.has_starter(id))
		"intake": return int(world.sea_intake_installed)
		"equipment": return int(world.construction.has_equipment(id))
		"freshwater": return world.freshwater_total
		"population": return world.population.ordinary
		"specialists": return world.population.recruited_count()
		"fleet": return int(fleet.get(id, 0))
		"arrival": return int(milestones.get(id, false))
		"steel_deck": return world.steel_decks.size()
		"buildable": return world.buildings.values().count(id)
		"beds": return world.population.beds(world.construction)
		"capacity": return world.population.capacity(world.construction)
		"construction_stock": return int(world.construction.materials.get(id, 0))
		"settlement_stock": return int(world.settlement.inventory.get(id, 0))
		"aqua_stock": return int(world.aquaculture.inventory.get(id, 0))
		"selected_seeds": return world.settlement.selected_seed_stock(id)
		"plot_crop":
			var count := int(world.settlement.crop == id)
			for plot: Dictionary in world.fields.plots.values():
				count += int(plot["crop"] == id)
			return count
		"paddy_pipe", "paddy_water":
			var count := 0
			for plot: Dictionary in world.fields.plots.values():
				if kind == "paddy_pipe":
					count += int(not plot.get("irrigation_path", []).is_empty())
				else:
					var water := maxi(int(plot.get("irrigation_used", 0)), int(plot.get("standing_water", 0)))
					count = maxi(count, water)
			return count
		"stocked": return world.aquaculture.total_stocked(id)
		"fishing_catch": return world.aquaculture.landed_total
		"industry_stock": return int(world.industry.inventory.get(id, 0))
		"energy": return int(world.industry.energy.get(id, 0))
		"industry_recipe": return int(world.industry.recipe_history.get(id, 0))
		"analysis": return world.industry.analysis_points
		"isotope_assay": return int(world.industry.isotope_assays.has(id))
		"electric_delivered": return world.industry.electric_delivered
		"eel_electricity": return world.aquaculture.electric_generated
		"survey": return int(world.expedition.survey_log.has(id))
		"discovery": return int(world.expedition.discoveries.has(id))
		"home": return int(world.expedition.home_id == id)
		"reputation", "revived": return int(milestones.get(kind, 0))
		"trade_event": return int(milestones.get("trade_event", {}).get(id, 0))
		"station":
			match id:
				"floating": return int(world.station.built and world.station.is_floating())
				"connected": return int(world.station.built and world.station.connected)
				"liters": return world.station.freshwater + world.station.delivered_total
	return 0


static func chapter_for(quest_id: String) -> String:
	return LOCATIONS.get(quest_id, {}).get("chapter", "")


static func page_for(quest_id: String) -> int:
	return int(LOCATIONS.get(quest_id, {}).get("page", 0))
