extends RefCounted

const STOCK := {
	"anchovy": 0, "mackerel_juvenile": 0, "eel_juvenile": 0,
	"shrimp_juvenile": 0, "seaweed_seed": 0, "mackerel": 0,
	"shrimp": 0, "seaweed": 0, "fish_soup": 0, "fish_plate": 0,
}
const ITEM_NAMES := {
	"anchovy": "鳀鱼", "mackerel_juvenile": "鲭鱼苗", "eel_juvenile": "电鳗幼体",
	"shrimp_juvenile": "海虾苗", "seaweed_seed": "海带苗", "mackerel": "鲭鱼",
	"shrimp": "海虾", "seaweed": "海带", "fish_soup": "海鲜汤", "fish_plate": "鱼薯拼盘",
	"grain": "谷物", "greens": "叶菜", "potato": "马铃薯", "mushroom": "平菇",
}
const PENS := {
	"mackerel": {"facility": "fish_pen", "name": "鲭鱼", "juvenile": "mackerel_juvenile", "capacity": 3, "minimum": 7.0, "maximum": 29.0, "growth_cycles": 5, "feed": 1, "yield": 2},
	"eel": {"facility": "eel_tank", "name": "电鳗", "juvenile": "eel_juvenile", "capacity": 1, "minimum": 9.0, "maximum": 34.0, "growth_cycles": 4, "feed": 1, "yield": 0},
	"shrimp": {"facility": "shrimp_pen", "name": "海虾", "juvenile": "shrimp_juvenile", "capacity": 4, "minimum": 5.0, "maximum": 27.0, "growth_cycles": 4, "feed": 1, "yield": 2},
	"seaweed": {"facility": "seaweed_rack", "name": "海带", "juvenile": "seaweed_seed", "capacity": 4, "minimum": 1.0, "maximum": 24.0, "growth_cycles": 4, "feed": 0, "yield": 2},
}
const CATCHES := {
	"catch_anchovy": {"item": "anchovy", "amount": 3, "delay": 45},
	"catch_mackerel": {"item": "mackerel_juvenile", "amount": 1, "delay": 95},
	"catch_eel": {"item": "eel_juvenile", "amount": 1, "delay": 140},
	"catch_shrimp": {"item": "shrimp_juvenile", "amount": 1, "delay": 85},
	"gather_seaweed": {"item": "seaweed_seed", "amount": 1, "delay": 80},
}
const FISHING_TARGETS := {
	"anchovy": {"name": "鳀鱼", "food": "anchovy", "stock": "", "pull": 0.72},
	"mackerel": {"name": "鲭鱼", "food": "mackerel", "stock": "mackerel_juvenile", "pull": 0.92},
	"shrimp": {"name": "海虾", "food": "shrimp", "stock": "shrimp_juvenile", "pull": 0.68},
	"eel": {"name": "电鳗", "food": "", "stock": "eel_juvenile", "pull": 1.08},
}
const FISHING_METHODS := {
	"rod": {"name": "竿钓", "delay": 30, "limit": 12, "targets": {"anchovy": 1, "mackerel": 1, "shrimp": 1, "eel": 1}},
	"net": {"name": "围网", "delay": 120, "limit": 12, "targets": {"anchovy": 3, "mackerel": 2}},
	"trap": {"name": "诱捕笼", "delay": 180, "limit": 9, "targets": {"shrimp": 2, "eel": 1}},
}
const RECIPES := {
	"fish_soup": {"name": "海鲜汤", "ingredients": [{"mackerel": 1, "shrimp": 1}, {"greens": 1, "seaweed": 1}], "heat": 3, "nutrition": 32, "thirst": 12},
	"fish_plate": {"name": "鱼薯拼盘", "ingredients": [{"mackerel": 1}, {"potato": 1}], "heat": 4, "nutrition": 44},
	"kelp_broth": {"name": "海带清汤", "ingredients": [{"seaweed": 1}], "heat": 1, "nutrition": 14, "thirst": 16},
	"anchovy_toast": {"name": "鳀鱼烤饼", "ingredients": [{"anchovy": 1}, {"grain": 1}], "heat": 2, "nutrition": 33},
	"mackerel_greens": {"name": "青菜煎鲭鱼", "ingredients": [{"mackerel": 1}, {"greens": 1}], "heat": 2, "nutrition": 34, "thirst": 2},
	"shrimp_porridge": {"name": "海虾麦粥", "ingredients": [{"shrimp": 1}, {"grain": 1}], "heat": 3, "nutrition": 35, "fatigue": 8},
	"shrimp_potato_stew": {"name": "虾仁炖土豆", "ingredients": [{"shrimp": 1}, {"potato": 1}], "heat": 4, "nutrition": 39, "thirst": 8, "cold": 12},
	"kelp_potato_mash": {"name": "海带薯泥", "ingredients": [{"seaweed": 1}, {"potato": 1}], "heat": 3, "nutrition": 34, "fatigue": 7},
	"greens_gruel": {"name": "青菜麦粥", "ingredients": [{"greens": 1}, {"grain": 1}], "heat": 2, "nutrition": 30, "thirst": 19},
	"deckhand_hash": {"name": "鳀鱼炒薯丁", "ingredients": [{"anchovy": 2}, {"greens": 1}, {"potato": 1}], "heat": 3, "nutrition": 45, "fatigue": 10},
	"watchkeeper_porridge": {"name": "夜班稠麦粥", "ingredients": [{"grain": 2}, {"potato": 1}], "heat": 4, "nutrition": 46, "cold": 6, "fatigue": 14},
	"mixed_seafood_stew": {"name": "鱼虾浓炖", "ingredients": [{"mackerel": 1}, {"shrimp": 1}, {"potato": 1, "seaweed": 1}], "heat": 6, "nutrition": 59, "thirst": 16, "cold": 18},
	"mushroom_kelp_soup": {"name": "平菇海带汤", "ingredients": [{"mushroom": 2}, {"seaweed": 1}], "heat": 3, "nutrition": 28, "thirst": 19, "cold": 8},
}
const MEAL_EFFECT_LABELS := {"thirst": "缺水", "cold": "寒冷", "fatigue": "疲劳"}
const AQUACULTURE_ACTIONS := {
	"catch_anchovy": {"name": "捕捞鳀鱼", "area": "fishing", "hint": "每次收获 3 份鳀鱼，可作为养殖饲料。"},
	"catch_mackerel": {"name": "捕捞鲭鱼苗", "area": "fishing", "hint": "每次捕捞 1 尾鲭鱼苗，可放入鲭鱼网箱。"},
	"catch_eel": {"name": "捕捞电鳗幼体", "area": "fishing", "hint": "每次捕捞 1 尾电鳗幼体，可放入电鳗水槽。"},
	"catch_shrimp": {"name": "捕捞海虾苗", "area": "fishing", "hint": "每次捕捞 1 份海虾苗，可放入海虾网箱。"},
	"gather_seaweed": {"name": "采集海带苗", "area": "fishing", "hint": "采集 1 份海带苗，供海带架培育。"},
	"stock_mackerel": {"name": "放入鲭鱼苗", "area": "fish_pen", "species": "mackerel", "hint": "开启新一批鲭鱼养殖。"},
	"feed_fish": {"name": "投喂鲭鱼", "area": "fish_pen", "species": "mackerel", "hint": "投喂 1 份鳀鱼，为后续生长补充 3 次饲料。"},
	"refresh_fish_water": {"name": "冲洗鲭鱼网箱", "area": "fish_pen", "species": "mackerel", "hint": "用流动海水恢复网箱水质。"},
	"harvest_mackerel": {"name": "采收鲭鱼", "area": "fish_pen", "species": "mackerel", "hint": "每尾成熟鲭鱼产出 2 份海鲜。"},
	"stock_eel": {"name": "放入电鳗幼体", "area": "eel_tank", "species": "eel", "hint": "养成后可通过水槽装置供电。"},
	"feed_eel": {"name": "投喂电鳗", "area": "eel_tank", "species": "eel", "hint": "投喂 1 份鳀鱼，为后续生长或供电补充 3 次饲料。"},
	"refresh_eel_water": {"name": "更换电鳗水槽用水", "area": "eel_tank", "species": "eel", "hint": "每次需 3 L 淡水，恢复电鳗槽水质。"},
	"toggle_eel_generator": {"name": "切换电鳗发动机", "area": "eel_tank", "species": "eel", "hint": "健康成鳗在有饲料和储电空间时，每轮输出 4 单位电力。"},
	"stock_shrimp": {"name": "放入海虾苗", "area": "shrimp_pen", "species": "shrimp", "hint": "开启新一批海虾养殖。"},
	"feed_shrimp": {"name": "投喂海虾", "area": "shrimp_pen", "species": "shrimp", "hint": "投喂 1 份鳀鱼，为后续生长补充 3 次饲料。"},
	"refresh_shrimp_water": {"name": "冲洗海虾网箱", "area": "shrimp_pen", "species": "shrimp", "hint": "用流动海水恢复网箱水质。"},
	"harvest_shrimp": {"name": "采收海虾", "area": "shrimp_pen", "species": "shrimp", "hint": "每份成熟海虾苗产出 2 份海鲜。"},
	"stock_seaweed": {"name": "挂上海带苗", "area": "seaweed_rack", "species": "seaweed", "hint": "冷水海带靠海流生长，无需投喂。"},
	"harvest_seaweed": {"name": "采收海带", "area": "seaweed_rack", "species": "seaweed", "hint": "每株成熟海带产出 2 份食材。"},
}

static var ACTIONS: Dictionary = _make_actions()


static func _make_actions() -> Dictionary:
	var actions := AQUACULTURE_ACTIONS.duplicate()
	for id: String in RECIPES:
		var recipe: Dictionary = RECIPES[id]
		var groups := PackedStringArray()
		for choice: Dictionary in recipe["ingredients"]:
			var names := PackedStringArray()
			for item: String in choice:
				var amount: int = choice[item]
				names.append(ITEM_NAMES[item] if amount == 1 else "%s ×%d" % [ITEM_NAMES[item], amount])
			groups.append("或".join(names))
		actions["cook_" + id] = {
			"name": "烹制" + recipe["name"], "area": "galley",
			"hint": "需要%s，消耗 %d 热量。" % ["、".join(groups), recipe["heat"]],
		}
		var effects := PackedStringArray(["饱食 +%d" % recipe["nutrition"]])
		for effect: String in MEAL_EFFECT_LABELS:
			if recipe.has(effect):
				effects.append("%s −%d" % [MEAL_EFFECT_LABELS[effect], recipe[effect]])
		actions["eat_" + id] = {
			"name": "食用" + recipe["name"], "area": "galley",
			"hint": " · ".join(effects),
		}
	return actions
