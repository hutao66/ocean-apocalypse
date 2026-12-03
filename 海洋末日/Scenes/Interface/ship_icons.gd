extends RefCounted

const PATHS := {
	"back": "M14 5 7 12l7 7M7 12h13",
	"chart": "m3 6 6-3 6 3 6-3v15l-6 3-6-3-6 3zM9 3v15M15 6v15",
	"storage": "M4 8h16v12H4zM3 4h18v4H3zM9 12h6",
	"build": "m4 13 8-9 8 9-8 8zM8 14l4-4 4 4",
	"partner": "M5 14c.5-4 4.2-7 9-7 3 0 5 1 7 3-2 2-4 3-6 3l-3 4-1-4c-2 1-4 2-6 1zM5 14l-2-6 4 2",
	"water": "M12 3c3 5 6 8 6 12a6 6 0 0 1-12 0c0-4 3-7 6-12zM9 16c0 2 1 3 3 3",
	"valve": "M3 12h5m8 0h5M12 5v4m-5-4h10M8 9l8 6V9l-8 6z",
	"inspect": "M3 12s4-6 9-6 9 6 9 6-4 6-9 6-9-6-9-6zM10 12a2 2 0 1 1 4 0 2 2 0 0 1-4 0z",
	"add": "M12 5v14M5 12h14",
	"play": "m8 5 12 7-12 7z",
	"pause": "M8 5v14m8-14v14",
	"repair": "M15 4a5 5 0 0 0-5 6L4 16a2 2 0 0 0 3 3l6-6a5 5 0 0 0 6-5l-4 2-2-2z",
	"seed": "M12 20v-7m0 2c0-6-3-8-8-8 0 5 3 7 8 8zm0-2c0-5 3-7 8-8 0 5-3 8-8 8z",
	"fire": "M13 3c.6 4-1.5 5-1.8 8-1-1-2-2-2-4-3 3-5 6-4 9a7 7 0 0 0 14 0c0-4-2-6-6-13z",
	"tools": "M5 4l7 7m-2 3 7 7 4-4-7-7m2-4 3-2 2 2-2 3M4 18l3 3 5-5",
	"close": "m6 6 12 12M18 6 6 18",
	"medical": "M9 4h6v5h5v6h-5v5H9v-5H4V9h5z",
	"fish": "M3 12c4-5 8-6 12-3l5-3v12l-5-3c-4 3-8 2-12-3zm4 0h.7",
	"settings": "M5 4v16m7-16v16m7-16v16M3 8h4m3 8h4m3-6h4",
	"hand": "M8 13V7a2 2 0 0 1 4 0v4-2a2 2 0 0 1 3 0v2a2 2 0 0 1 3 1v3c0 3-2 5-5 5h-1c-2 0-3-1-4-2l-4-4a2 2 0 0 1 3-2z",
	"bowl": "M3 12h18c-1 5-4 7-9 7s-8-2-9-7zM8 9c-2-2 2-3 0-5m5 5c-2-2 2-3 0-5",
	"save": "M4 4h14l2 2v14H4zM8 4v6h8V4m-8 16v-6h8v6",
	"load": "M3 7h7l2 2h9l-2 10H3zM12 11v5m-2-2 2 2 2-2",
	"weather": "M5 15h13a3 3 0 0 0 0-6h-1a5 5 0 0 0-9-2 4 4 0 1 0-3 8zm3 3-1 2m6-2-1 2m6-2-1 2",
	"power": "m13 3-7 11h6l-1 7 7-11h-6z",
	"air": "M3 8h12c4 0 4-5 1-5M3 12h16c4 0 4 5 1 5M3 16h10c3 0 3 4 1 4",
	"radio": "M4 9h16v11H4zM6 9l12-5M7 13h6m-6 3h6m3.5-1.5a1.5 1.5 0 1 0 3 0 1.5 1.5 0 1 0-3 0z",
	"crate": "m4 8 8-4 8 4v9l-8 4-8-4zm0 0 8 4 8-4M12 12v9m-4-15 8 4",
	"gear": "M12 3v3m0 12v3M3 12h3m12 0h3M5 5l2 2m10 10 2 2M5 19l2-2m10-10 2-2m-13 5a6 6 0 1 1 12 0 6 6 0 0 1-12 0z",
	"stop": "M6 6h12v12H6z",
	"arrow": "M4 12h15m-6-6 6 6-6 6",
	"time": "M4 12a8 8 0 1 1 16 0 8 8 0 0 1-16 0zm8-5v5l4 2",
	"pin": "M12 21s-6-6-6-11a6 6 0 0 1 12 0c0 5-6 11-6 11zm-2-11a2 2 0 1 1 4 0 2 2 0 1 1-4 0z",
	"person": "M9 8a3 3 0 1 1 6 0 3 3 0 1 1-6 0zM5 20v-2a7 7 0 0 1 14 0v2z",
}
const CAPTIONS := {
	"close": ["关闭", "合上", "收起", "离开", "跳过", "清除"],
	"back": ["返回", "回到", "回海图", "回航簿", "退回"],
	"save": ["保存"], "load": ["载入", "装到船", "卸下", "打开仓"],
	"chart": ["海图", "造船册", "航簿", "航线", "航点", "测绘"],
	"weather": ["天气", "海况", "节气"],
	"radio": ["电台", "发报"],
	"partner": ["伙伴", "恐龙", "海兽", "翼龙", "物种"],
	"storage": ["仓储", "储罐", "材料柜", "托盘", "库存"],
	"water": ["浇水", "灌溉", "淡水", "淡化", "原水", "排涝"],
	"valve": ["阀", "旋钮", "锁扣", "模框", "摇泵"],
	"medical": ["绷带", "医", "药", "照护", "休息"],
	"seed": ["种", "苗", "肥", "样品夹"],
	"fire": ["炉", "烤", "热", "火"],
	"bowl": ["餐", "装盘", "搅拌", "烹", "试菜"],
	"power": ["配电", "电机", "充电", "船电"],
	"air": ["氧", "通风", "进气", "气路"],
	"repair": ["检修", "翻修", "维修", "修理"],
	"pause": ["暂停"], "stop": ["停止", "取消", "停机"],
	"fish": ["钓", "鱼", "渔获", "放生", "抛竿", "提竿", "收线"],
	"crate": ["打捞", "回收", "收网", "货物", "投料"],
	"build": ["甲板", "施工", "蓝图", "安装", "装配"],
	"time": ["倍", "航时", "计时"],
	"settings": ["设置", "选择", "筛选", "调度", "分类", "调节"],
	"play": ["启用", "开动", "开启", "运行", "开始", "出航", "启航"],
	"gear": ["背带", "航标", "装备", "装具", "挂件"],
	"inspect": ["查看", "读数", "观测", "检查", "登记", "检验"],
	"add": ["放入", "接入", "添加", "分派", "送往"],
}

static var _textures: Dictionary[String, Texture2D] = {}


static func for_caption(caption: String) -> String:
	for kind: String in CAPTIONS:
		for word: String in CAPTIONS[kind]:
			if caption.contains(word):
				return kind
	return "hand"


static func texture(kind: String) -> Texture2D:
	var key := kind if PATHS.has(kind) else "hand"
	if not _textures.has(key):
		var source := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="white" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>' % PATHS[key]
		var glyph := Image.new()
		if glyph.load_svg_from_string(source, 2.0) == OK:
			_textures[key] = ImageTexture.create_from_image(glyph)
	return _textures.get(key)
