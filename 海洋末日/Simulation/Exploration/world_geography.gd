extends RefCounted

const STARTING_HOME := "yanbu"
const OCEAN_NAMES := [
	["曙风诸流", "镜北外洋", "镜北外洋", "长昼横海", "浮冰北廊"],
	["盐星外海", "断线外洋", "双流潮廊", "流灯海", "雾索远洋"],
	["西脊沉海", "残岸暖洋", "金雨长湾", "赤珊海", "暮潮大洋"],
	["霜峡南缘", "玻璃浪带", "风鲸深洋", "灰羽涌海", "南环横渡"],
	["白昼冰环", "白昼冰环", "白昼冰环", "白昼冰环", "白昼冰环"],
]
const OCEAN_LABELS := {
	"曙风诸流": Vector2(-140, 62), "镜北外洋": Vector2(-67, 65), "长昼横海": Vector2(68, 65), "浮冰北廊": Vector2(146, 67),
	"盐星外海": Vector2(-142, 27), "断线外洋": Vector2(-37, 27), "双流潮廊": Vector2(65, 14), "流灯海": Vector2(139, 17), "雾索远洋": Vector2(-103, 9),
	"西脊沉海": Vector2(-102, -19), "残岸暖洋": Vector2(-38, -19), "金雨长湾": Vector2(34, -19), "赤珊海": Vector2(108, -19), "暮潮大洋": Vector2(159, -20),
	"霜峡南缘": Vector2(-76, -50), "玻璃浪带": Vector2(-14, -50), "风鲸深洋": Vector2(50, -49), "灰羽涌海": Vector2(101, -48), "南环横渡": Vector2(152, -48),
	"白昼冰环": Vector2(16, -73),
}
const HOMES := {
	"yanbu": {"name": "盐埠近海", "coord": Vector2(122.54, 29.66), "area": "东潮诸埠", "historical": "旧华东近海"},
	"kuroshio": {"name": "流灯外泊地", "coord": Vector2(130.7, 26.8), "area": "流灯海", "historical": "旧西太平洋岛弧"},
	"malacca": {"name": "双流外泊地", "coord": Vector2(105.2, 1.4), "area": "双流潮廊", "historical": "旧马六甲东口"},
	"azores": {"name": "断线外泊地", "coord": Vector2(-24.4, 36.8), "area": "断线外洋", "historical": "旧北大西洋亚速尔水域"},
	"drake": {"name": "霜峡外泊地", "coord": Vector2(-63.1, -55.7), "area": "霜峡南缘", "historical": "旧德雷克海峡北侧"},
}
const PLACES := {
	"salt_port": {"name": "盐埠交换驳", "coord": Vector2(122.72, 29.14), "organization": "港务联络网", "description": "系在盐埠浮城东侧的交换驳。受理施工耗材与船用备件。", "market": "salt"},
	"grit_port": {"name": "白砾港供货驳", "coord": Vector2(121.48, 29.16), "organization": "岛工合作社", "description": "停靠白砾联城外侧的供货驳。接驳石英砂、砂砾和石灰石。", "market": "grit"},
	"relief_barge": {"name": "联队诊疗驳", "coord": Vector2(104.1, 2.7), "organization": "海上急救联队", "description": "南侧航线的伤员转运点，登记保温资源和临时铺位。"},
	"cultivation_buoy": {"name": "黑潮育养联络浮标", "coord": Vector2(132.3, 26.04), "organization": "沿岸养殖合作会", "description": "通报暖流、网箱与养殖物资，并交换附近的作业消息。"},
	"south_relay": {"name": "南方中转驳", "coord": Vector2(-65.1, -54.9), "organization": "港务联络网", "description": "通报德雷克海峡天气、南行浮台补给和回港安排。"},
}


static func distance_km(first: Vector2, second: Vector2) -> float:
	var lat1 := deg_to_rad(first.y)
	var lat2 := deg_to_rad(second.y)
	var dlat := lat2 - lat1
	var dlon := deg_to_rad(second.x - first.x)
	var half_arc := pow(sin(dlat * 0.5), 2.0) + cos(lat1) * cos(lat2) * pow(sin(dlon * 0.5), 2.0)
	return 2.0 * 6371.0 * asin(sqrt(clampf(half_arc, 0.0, 1.0)))


static func sea_name_at(point: Vector2) -> String:
	var row := 0 if point.y >= 45 else (1 if point.y >= 0 else (2 if point.y >= -35 else (3 if point.y >= -62 else 4)))
	var column := clampi(floori((wrapf(point.x, -180.0, 180.0) + 180.0) / 72.0), 0, 4)
	return OCEAN_NAMES[row][column]
