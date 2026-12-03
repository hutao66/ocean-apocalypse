extends RefCounted

const DEVICES := {
	"puffer_oxygenator": {
		"name": "河豚制氧机", "animal": "河豚", "activity": "开动泡泡阀",
		"description": "河豚游过浮子，浮子推动分离泵。氧气、氮气和富氮余气各自入罐。",
		"diet": "shrimp", "recipe": "aerate_with_puffer", "cooldown": 40, "effort": 15,
	},
	"shark_mixer": {
		"name": "鲨鱼搅拌机", "animal": "小型鲨鱼", "activity": "搅拌种植土",
		"description": "鲨鱼在外环巡游，水流转动独立叶轮，将基质和矿质肥混成种植土。",
		"diet": "mackerel", "recipe": "blend_fertile_soil", "cooldown": 54, "effort": 18,
	},
	"mantis_hammer": {
		"name": "皮皮虾锤机", "animal": "皮皮虾", "activity": "碎解旧玻璃",
		"description": "皮皮虾敲响洞口的传动片，隔壁的弹簧锤敲碎玻璃，砂粒落回石英料盘。",
		"diet": "shrimp", "recipe": "crush_glass", "cooldown": 36, "effort": 12,
	},
	"urchin_brush": {
		"name": "海胆刷筛机", "animal": "海胆", "activity": "刷开洗料筛",
		"description": "海胆慢慢攀过浮盘，带动刷轮扫开筛孔，分流洗料浆中的工艺水和砂粒。",
		"diet": "seaweed", "recipe": "filter_wash_slurry", "cooldown": 46, "effort": 12,
	},
	"pelican_sorter": {
		"name": "鹈鹕拣料机", "animal": "鹈鹕", "activity": "分拨回收金属",
		"description": "鹈鹕落脚时压下分料板，清洗过的铜锌混料按不同重量滑进两只槽。",
		"diet": "anchovy", "recipe": "sort_washed_metals", "cooldown": 44, "effort": 16,
	},
	"conch_pump": {
		"name": "海螺取水泵", "animal": "海螺", "activity": "采集海水",
		"description": "海螺爬过配重盘，拨动蓄力泵的启闭浮子，外部海水按实际入罐量记账。",
		"diet": "seaweed", "recipe": "sample", "cooldown": 34, "effort": 12,
	},
}
