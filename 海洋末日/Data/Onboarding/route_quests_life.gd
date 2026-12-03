extends RefCounted

const PAGES := {
	"raft": [
		{"title": "九格木板", "quests": ["salvage", "extend_deck", "intake", "hand_pump", "tanks", "first_water"]},
		{"title": "靠舷施工", "quests": ["steel_walkway", "workbench", "sorter", "swing_crane", "build_stores", "salvage_worktop"]},
		{"title": "我的第一座浮站", "quests": ["diy_float_station", "station_connected", "station_production"]},
	],
	"settlement": [
		{"title": "有空铺就报一声", "quests": ["small_shelter", "new_resident", "medium_shelter", "large_shelter", "first_specialist", "two_specialists"]},
		{"title": "下班以后", "quests": ["clinic_watch", "crew_rest", "forecast", "stars", "stage", "civic_capacity"]},
	],
	"planting": [
		{"title": "土和水", "quests": ["field", "first_sowing", "first_harvest", "fertile_soil", "rice", "paddy_waterline"]},
		{"title": "育种、菌棒和树苗", "quests": ["greenhouse", "seed_selection", "floating_rows", "mushroom", "mushroom_pick", "tree"]},
	],
	"cuisine": [
		{"title": "海里有什么", "quests": ["fishing", "first_catch", "fish_pen", "live_mackerel", "shrimp_hatchery", "kelp_lines"]},
		{"title": "锅里有什么", "quests": ["galley", "canteen", "fish_supper", "mushroom_supper", "seafood_supper"]},
	],
}

const QUESTS := {
	"diy_float_station": {
		"title": "搭个不用跟人抢甲板的工位", "label": "装配浮站", "icon": "tools",
		"needs": ["workbench"], "goals": [["station", "floating", 1, "已下水的定制膜淡化站"]],
		"note": "在创造台依次选择泵芯、膜组、传动和接驳件。切换独立浮式底座，在工位试接端口，再找一片靠船的空水面安装。",
		"blueprints": ["custom_desalination"], "links": ["steel_walkway", "first_water"],
	},
	"station_connected": {
		"title": "软管那头要有罐", "label": "浮站接管", "icon": "valve",
		"needs": ["diy_float_station", "tanks"], "goals": [["station", "connected", 1, "淡化站已接入淡水总管"]],
		"note": "在浮式淡化站的面板扳动接管手柄。先确认甲板淡水罐和入水口已就位，再沿软管查看两端接头。",
	},
	"station_production": {
		"title": "今天挑水的人可以休息了", "label": "验收产水", "icon": "water",
		"needs": ["station_connected"], "goals": [["station", "liters", 5, "浮式淡化站累计淡水"]],
		"note": "分派船员，等他走过栈桥到泵位。淡水升到标线后检查过滤组件磨损，留一份金属供检修。",
		"links": ["paddy_waterline", "galley", "steam_loop"],
	},
	"steel_walkway": {
		"title": "木板开始哼哼了", "label": "铺钢格栅", "icon": "build",
		"needs": ["extend_deck"], "goals": [["steel_deck", "", 1, "已铺设钢格栅"]],
		"note": "扩出一格钢格栅，给回收与动力台留位。每格钢格栅承重 180 kg，木板承重 95 kg。先查蓝图占几格，再决定铺钢格栅还是把设备移到水上。",
		"blueprints": ["steel_deck"], "links": ["hand_power", "small_shelter"],
	},
	"swing_crane": {
		"title": "臂长赶不上浪就转个向", "label": "打捞吊臂", "icon": "tools",
		"needs": ["extend_deck"], "goals": [["buildable", "crane", 1, "甲板打捞吊臂"]],
		"note": "挑一格临水甲板装吊臂。网擅长守候由潮水送来的浮物，吊臂能照顾近处经过的箱子和金属桶。把常来的漂木留给集捞网就省些吊取时间。",
		"blueprints": ["crane"], "links": ["sorter"],
	},
	"build_stores": {
		"title": "箱子里套箱子", "label": "仓储架", "icon": "storage",
		"needs": ["steel_walkway"], "goals": [["starter", "storage", 1, "仓储架"]],
		"note": "把仓储架安在空置的钢格栅。刚捞来的紧固件和接头先查建材柜，种苗查种子匣，收成查农产冰箱。找不到一份材料时，先看蓝图标的是哪种库存。",
		"blueprints": ["storage"], "action": ["warehouse", "打开仓储", "storage"], "links": ["first_harvest", "canteen"],
	},
	"salvage_worktop": {
		"title": "大概还能拆出点东西", "label": "回收动力台", "icon": "repair",
		"needs": ["steel_walkway"], "goals": [["starter", "industry", 1, "回收与动力台"]],
		"note": "在另一格钢格栅上装回收与动力台。用摇柄攒人力，箱子里混着的砂砾与废料可以筛洗分选。回收工序与发电设备会争用轴功，先做手边缺料的那一项。",
		"blueprints": ["industry"], "links": ["ore", "hand_power"],
	},
	"two_specialists": {
		"title": "无线电终于有两个呼号", "label": "两名专业船员", "icon": "radio",
		"needs": ["first_specialist"], "goals": [["specialists", "", 2, "已招募的特殊船员"]],
		"note": "回电台再找一名擅长你缺的工序的人。鱼箱有活鱼、船上有过实际用电，或已和区域港口交过货，分别给不同联系人提供登船的理由。",
		"action": ["residents", "翻看联系人的条件", "radio"], "links": ["live_mackerel", "dynamo", "trade"],
	},
	"clinic_watch": {
		"title": "别拿抹布糊弄擦伤", "label": "医务台", "icon": "medical",
		"needs": ["small_shelter"], "goals": [["starter", "medical", 1, "医务台"]],
		"note": "腾出一格甲板建医务台。穿过潮湿甲板后有伤口就先护理，备好纤维布可制作绷带。医务箱可以从仓储面板查看。",
		"blueprints": ["medical"], "links": ["build_stores", "first_water"],
	},
	"crew_rest": {
		"title": "留一个真正能睡的班次", "label": "班组休息舱", "icon": "person",
		"needs": ["clinic_watch", "new_resident"], "goals": [["equipment", "crew_bunk", 1, "班组休息舱"]],
		"note": "在避难所之外备个班组休息舱。把疲劳船员从手摇泵或其他岗位撤下来休息三小时。要赶着供水就先积一罐水，也可以让已经接线的水泵电机代班。",
		"blueprints": ["crew_bunk"], "links": ["first_water", "dynamo", "canteen"],
	},
	"civic_capacity": {
		"title": "算得过来的座位", "label": "容下十人", "icon": "person",
		"needs": ["new_resident"], "any_needs": ["forecast", "stars", "stage"],
		"goals": [["capacity", "", 10, "据点人口上限"], ["beds", "", 6, "避难所床位"]],
		"note": "气象站、天文台和歌剧院各能增加人口上限，安顿新人还要留床。打开任一居民设施查名额，再决定是加住舱还是扩公共区。",
		"blueprints": ["shelter_medium", "weather_station", "observatory", "opera_house"], "links": ["canteen"],
	},
	"first_sowing": {
		"title": "泡了海水的先挑出去", "label": "播下叶菜", "icon": "seed",
		"needs": ["field"], "goals": [["plot_crop", "greens", 1, "正在生长的叶菜畦"]],
		"note": "从漂流箱找叶菜种，打开苗床，把播种选项换成叶菜。幼苗出土后留意土壤含水和盐分，打开节气页提前看霜冻与雨天。",
		"action": ["almanac", "查看潮汐与节气", "weather"], "links": ["forecast", "first_water"],
	},
	"first_harvest": {
		"title": "开饭前先记得留种", "label": "首批鲜菜", "icon": "seed",
		"needs": ["field"], "goals": [["settlement_stock", "greens", 1, "农产冰箱里的叶菜"]],
		"note": "在苗床进度满后采收。成品叶菜进农产冰箱，种子回种子匣。叶菜能给鱼汤添料，手里没热量时还能直接补给船员。",
		"action": ["warehouse", "查看农产冰箱", "storage"], "links": ["first_sowing", "galley"],
	},
	"fertile_soil": {
		"title": "捞上来的土还得配一配", "label": "肥沃土", "icon": "seed",
		"needs": ["field"], "goals": [["equipment", "fertile_bed", 1, "肥沃土苗床"]],
		"note": "肥沃土苗床的保肥和保水更强，适合马铃薯。普通苗床可用工业仓的肥沃种植土换土。矿物肥能提高肥力，也会抬高盐分，已经施过的畦先看工位读数。",
		"blueprints": ["fertile_bed", "chemical_extractor"], "links": ["organic"],
	},
	"paddy_waterline": {
		"title": "一畦稻子在等供水", "label": "开田间阀", "icon": "valve",
		"needs": ["rice"], "goals": [["paddy_pipe", "", 1, "连通淡水罐的稻田"], ["paddy_water", "", 4, "田面水量（升）"]],
		"note": "让稻田和淡水罐间有相连的甲板，再在稻田面板选布设淡水管。留出铜管和接头。开阀后水会按小时流入，淡水罐保留 8 L 给全船。",
		"links": ["tanks", "first_water"],
	},
	"floating_rows": {
		"title": "一锄头下去两畦都等着", "label": "双畦露天农田", "icon": "build",
		"needs": ["field"], "goals": [["equipment", "floating_farm", 1, "双畦露天农田"]],
		"note": "挑一片临船空水面就能把两畦都安在浮具上。每次播两份同一类种子，采双份，浇水也要准备 10 L。预报有暴雨时先看两畦的排水。",
		"blueprints": ["floating_farm"], "links": ["forecast", "first_water"],
	},
	"mushroom_pick": {
		"title": "这回夜班在长菜", "label": "采收平菇", "icon": "seed",
		"needs": ["mushroom"], "goals": [["settlement_stock", "mushroom", 2, "冰箱里的平菇"]],
		"note": "备漂流箱里的平菇菌种和一份碎木屑，选接种菌棒。棚内湿度偏低就喷淡水，菌棒在夜里也长。采下两份平菇就能配一份海带煮汤。",
		"blueprints": ["wood_flake_mill"], "links": ["mushroom_supper", "first_water"],
	},
	"first_catch": {
		"title": "先让它进抄网", "label": "第一尾渔获", "icon": "fish",
		"needs": ["fishing"], "goals": [["fishing_catch", "", 1, "已起竿的渔获"]],
		"note": "选择钓种、抛竿，看浮标动了再起竿。把鱼的拉力维持在安全区，累积收线进度。鱼上来后可交给渔获分拣，养殖鱼苗和当天食材各有去处。",
		"action": ["fishing", "查看渔获分拣", "fish"], "links": ["live_mackerel", "fish_supper"],
	},
	"live_mackerel": {
		"title": "鲭鱼还在喘气", "label": "投放鲭鱼苗", "icon": "fish",
		"needs": ["fish_pen"], "goals": [["stocked", "mackerel", 1, "养鱼围栏中的鲭鱼"]],
		"note": "钓到鲭鱼后把渔获送作鱼苗，再到围栏投放。投喂可用小鱼，海况偏差时检查水质与水温。成熟后再决定收鱼还是继续养。",
		"action": ["fishing", "把渔获分给养殖", "fish"], "links": ["first_catch", "first_specialist"],
	},
	"shrimp_hatchery": {
		"title": "今晚点名数虾", "label": "养一批海虾", "icon": "fish",
		"needs": ["fishing"], "goals": [["equipment", "shrimp_pen", 1, "浅水对虾养殖池"], ["stocked", "shrimp", 1, "养殖池里的海虾"]],
		"note": "钓台或诱捕笼取得的海虾可以分作虾苗。移入浅水池后保持投喂并巡检，收获的海虾可与土豆同炖，也可加入浓汤。",
		"blueprints": ["shrimp_pen", "shellfish_trap"], "links": ["seafood_supper"],
	},
	"kelp_lines": {
		"title": "桌上这盘绿叶来自水下", "label": "挂上海带苗", "icon": "seed",
		"needs": ["fishing"], "goals": [["equipment", "seaweed_rack", 1, "海藻培植架"], ["stocked", "seaweed", 1, "已上架的海带苗"]],
		"note": "海藻架可以收集经过的海带苗。把苗挂到培植绳上，等其长成后收下。留一份做清汤或拌薯泥，剩下的可和菇房交换食材。",
		"blueprints": ["seaweed_rack"], "links": ["mushroom_pick", "mushroom_supper"],
	},
	"fish_supper": {
		"title": "汤里找得到鱼", "label": "煮一份海鲜汤", "icon": "bowl",
		"needs": ["galley"], "goals": [["aqua_stock", "fish_soup", 1, "已煮好的海鲜汤"]],
		"note": "准备一份鲭鱼或海虾，再配一份叶菜或海带。厨房需要 3 单位热量。做好的海鲜汤到食堂配餐窗口领用。",
		"action": ["canteen", "查看熟食配餐", "bowl"], "links": ["first_harvest", "first_catch", "canteen", "dynamo"],
	},
	"mushroom_supper": {
		"title": "菌菇棚和海藻架碰了杯", "label": "平菇海带汤", "icon": "bowl",
		"needs": ["galley", "mushroom", "kelp_lines"], "goals": [["aqua_stock", "mushroom_kelp_soup", 1, "已煮好的平菇海带汤"]],
		"note": "两份平菇、一份海带和 3 单位热量进厨房。菜进配餐柜后，可给缺水或受凉的船员打一份热汤。",
		"action": ["canteen", "查看熟食配餐", "bowl"], "links": ["mushroom_pick", "canteen"],
	},
	"seafood_supper": {
		"title": "今天的锅底值得刮一遍", "label": "鱼虾浓炖", "icon": "bowl",
		"needs": ["galley"], "goals": [["aqua_stock", "mixed_seafood_stew", 1, "已煮好的鱼虾浓炖"]],
		"note": "鲭鱼、海虾各一份，再加一份马铃薯或海带。从热能回路拨 6 单位热量，留给冷天回港或工作后需要补给的船员。",
		"action": ["canteen", "查看熟食配餐", "bowl"], "links": ["live_mackerel", "shrimp_hatchery", "fertile_soil", "steam_loop"],
	},
}
