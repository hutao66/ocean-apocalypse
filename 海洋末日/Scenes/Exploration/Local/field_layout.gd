extends RefCounted

const HOME := Vector3(0.0, 0.0, 6.0)
const ANTARCTICA := "aq.archive.peninsula.01"
const ADELAIDE := "aq.archive.adelaide.02"
const ARCHIVE_HUB := Vector3(2.3, -7.02, -5.36)
const SITES := {
	"shoal": [
		{"id":"grit_bank","name":"北侧砾滩","pos":Vector3(-4, 0, -1),"material":"shore_grit"},
		{"id":"quartz_bank","name":"石英质沙脊","pos":Vector3(4, 0, -5),"material":"silica"},
	],
	"ridge": [
		{"id":"rust_cut","name":"铁矿露头","pos":Vector3(-4, 1.4, 0),"material":"iron_oxide"},
		{"id":"lime_cut","name":"层状石灰岩","pos":Vector3(4, 1.4, -2),"material":"limestone"},
		{"id":"black_cut","name":"黑曜石坡","pos":Vector3(1, 2.2, -7),"material":"obsidian"},
	],
	"wreck": [
		{"id":"crate","name":"漂流设备箱","pos":Vector3(-4, 0, -2),"material":"salvage_mix"},
		{"id":"raft","name":"救生筏","pos":Vector3(4, 0, -5),"material":"survivor_record"},
	],
	"drowned_city": [
		{"id":"hydrophone","name":"街口回波","pos":Vector3(-3, -2.5, 1),"material":""},
		{"id":"plastic","name":"漂浮的塑料板","pos":Vector3(1.55, -2.35, 2.60),"material":"city_plastic"},
		{"id":"station","name":"沉没泵站柜","pos":Vector3(3, -5.4, -5),"material":"city_record"},
		{"id":"metal","name":"沉积物中的设备件","pos":Vector3(-5, -4.0, -6),"material":"salvage_mix"},
	],
	ANTARCTICA: [
		{"id":"transponder","name":"外陆架回波","pos":Vector3(-3, -3.4, 1),"material":""},
		{"id":"archive","name":"档案站封存舱","pos":Vector3(4, -6.8, -2.95),"material":"antarctic_archive"},
		{"id":"metal","name":"水下接驳组件","pos":Vector3(-5, -5.2, -6),"material":"salvage_mix"},
	],
	ADELAIDE: [
		{"id":"transponder","name":"转运船定位浮标","pos":Vector3(3.5, -3.9, 2.1),"material":""},
		{"id":"manifest","name":"隔水转运柜","pos":Vector3(4.65, -6.6, -4.75),"material":"adelaide_manifest"},
		{"id":"metal","name":"散落的检修货篮","pos":Vector3(0.7, -6.4, -6.7),"material":"salvage_mix"},
	],
	"kuroshio_beacon": [
		{"id":"ledger","name":"灯塔铁柜","pos":Vector3(2.9, 1.4, -4.3),"material":"kuroshio_log"},
	],
	"malacca_customs": [
		{"id":"barge_log","name":"过驳单档案浮仓","pos":Vector3(4.1, 0, -3.2),"material":"malacca_log"},
	],
	"azores_cables": [
		{"id":"cable_echo","name":"海缆标记浮标","pos":Vector3(-2.2, -3.1, 0.8),"material":""},
		{"id":"bulletin","name":"海缆检修密封箱","pos":Vector3(3.2, -6.2, -5.1),"material":"azores_log"},
	],
	"yanbu_floating_city": [
		{"id":"city_ledger","name":"港务柜 · 泊位簿","pos":Vector3(1.8, 0, -3.4),"material":"yanbu_berth_register"},
	],
	"grit_floating_city": [
		{"id":"cargo_invoice","name":"联城调度柜 · 供货单","pos":Vector3(2.4, 0, -4.9),"material":"grit_cargo_register"},
	],
	"singapore_submerged": [
		{"id":"harbor_echo","name":"旧港街口声标","pos":Vector3(-2.7, -2.9, 0.9),"material":""},
		{"id":"tidal_gate","name":"潮闸值班室","pos":Vector3(4.0, -6.2, -5.4),"material":"singapore_log"},
	],
}
const LAND_SITES := ["shoal","ridge", "kuroshio_beacon"]
const DIVE_SITES := ["drowned_city", ANTARCTICA, ADELAIDE, "azores_cables", "singapore_submerged"]
const ADELAIDE_WRECK_HULL := AABB(Vector3(-5.7, -8.9, -4.3), Vector3(8.4, 4.8, 5.0))


static func targets(site: String) -> Array:
	return SITES.get(site, [])


static func target(site: String, point: String) -> Dictionary:
	for item: Dictionary in targets(site):
		if item["id"] == point:
			return item
	return {}


static func surface(site: String, point: Vector3) -> float:
	if site in ["ridge", "kuroshio_beacon"]:
		return clampf((3.5 - point.z) * 0.22, 0.0, 2.35) + sin(point.x * 0.41 + point.z * 0.19) * 0.16
	if site == "shoal":
		return 0.24
	return 0.0


static func shore_width(depth: float) -> float:
	return 6.7 + sin((depth + 8.2) * 0.35) * 1.15 - maxf(0.0, depth - 1.0) * 0.52


static func route_obstructed(site: String, point: Vector3) -> bool:
	if site == "singapore_submerged":
		return AABB(Vector3(-5.7, -9.0, -5.3), Vector3(4.3, 4.9, 3.2)).has_point(point)
	if site == "azores_cables":
		return AABB(Vector3(1.25, -8.18, -6.92), Vector3(2.87, 1.2, 2.24)).has_point(point)
	if site == "kuroshio_beacon":
		return Vector2(point.x + 0.8, point.z + 5.3).length_squared() < 0.65
	if site in ["yanbu_floating_city", "grit_floating_city"]:
		return absf(point.x) > 3.5 and point.z < -2.2
	if site == ADELAIDE:
		return ADELAIDE_WRECK_HULL.has_point(point)
	if site == ANTARCTICA:
		var offset := point - ARCHIVE_HUB
		return offset.y > -1.56 and offset.y < 1.56 and Vector2(offset.x, offset.z).length_squared() < 3.07
	if site == "drowned_city":
		for building in 6:
			var x := -6.9 if building % 2 == 0 else 6.9
			var z := -6.9 + float(building / 2) * 4.5
			var height := 2.1 + float(building % 4) * 0.62
			if AABB(Vector3(x - 1.55, -9.0, z - 1.55), Vector3(3.1, height + 0.4, 3.1)).has_point(point):
				return true
	return false


static func in_range(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) <= 1.45


static func point_within_limits(point: Vector3) -> bool:
	return absf(point.x) <= 8.0 and point.z >= -9.0 and point.z <= 7.5 and point.y >= -9.0 and point.y <= 2.5

