extends RefCounted

const GROUP_NAMES := {"structure": "结构材料", "seal": "密封与管路", "machine": "动力、机构与仪表", "supply": "耗材及补给"}

const RECORDS := {
	"structure": """
wood|浮木|wood
metal|通用板金|metal
steel_plate|船用钢板|metal
steel_angle|角钢|metal
steel_grating|钢格栅|metal
steel_tube|钢圆管|metal
stainless_sheet|不锈钢板|metal
aluminum_plate|铝合金板|metal
bronze_block|青铜坯|metal
cast_iron|铸铁坯|metal
copper_pipe|铜管|metal
copper_wire|铜导线|metal
copper_bus|铜母排|metal
zinc_sheet|锌板|metal
titanium_rod|耐蚀拉杆|metal
nickel_strip|镍合金带|metal
steel_wire|钢丝绳|metal
fastener|防松紧固件|metal
anchor_eye|锚眼|metal
beam|船用抗弯梁|metal
hinge|耐蚀合页|metal
chain|锚链节|metal
spring|机械弹簧|metal
bracket|固定支座|metal
heat_sink|换热鳍片|metal
grating_clip|格栅卡扣|metal
ball_bearing|滚珠轴承|metal
bronze_bushing|青铜轴套|metal
linear_slide|滑轨|metal
mold_rail|模架导轨|metal
lathe_guard|传动护罩|metal
""",
	"seal": """
rope|编织缆绳|fiber
fiber|回收纤维|fiber
marine_canvas|防水帆布|fiber
mesh|过滤网片|fiber
plastic|塑料料坯|polymer
city_plastic|海底城回收塑料|polymer
sub_pressure_seal|潜航器耐压密封件|polymer
hdpe|高密度板材|polymer
rubber|橡胶料|polymer
gasket|密封垫|polymer
sealant|海工密封衬|polymer
foam|闭孔浮力芯|polymer
float_shell|浮筒外壳|polymer
float_kit|舷侧浮具|polymer
hose|编织软管|polymer
pressure_hose|耐压软管|polymer
coupler|快卸接头|metal
valve|关断阀|metal
check_valve|止回阀|metal
flow_restrictor|流量限制件|metal
ceramic|耐热陶瓷|mineral
ceramic_bead|陶瓷滤珠|mineral
glass|玻璃坯|mineral
glass_tube|观察玻璃管|mineral
silica|石英料|mineral
sand|粗砂|mineral
ore|混合金属矿|mineral
obsidian|黑曜石|mineral
obsidian_aggregate|黑曜石骨料|mineral
charcoal|木炭过滤料|mineral
sorbent|吸附滤材|mineral
membrane|膜组件|polymer
cartridge|快换耗材筒|polymer
""",
	"machine": """
gear|传动齿轮|metal
gearbox|减速器|metal
shaft|联轴转杆|metal
crank|曲柄|metal
belt|传动带|polymer
pulley|皮带轮|metal
flywheel|飞轮|metal
roller|托辊|metal
roller_chain|链传动件|metal
clutch|机械离合器|metal
tensioner|张紧轮|metal
pump_core|泵芯|metal
impeller|叶轮|metal
servo|伺服驱动件|electric
battery|储能块|electric
cell_pack|电芯组|electric
insulator|绝缘座|electric
coil|发电线圈|electric
magnet|磁体|electric
switch|开关|electric
fuse|熔断器|electric
terminal|端子座|electric
board|控制板|electric
cable|屏蔽电缆|electric
sealed_core|封签备用能源匣|electric
sensor|通用传感芯|electric
photocell|光敏单元|electric
timer|继电时序器|electric
relay|继电器|electric
flow_meter|流量表|electric
pressure_sensor|压力计|electric
thermometer|温度计|electric
humidity_probe|湿度探头|electric
oxygen_probe|含氧探头|electric
salinity_probe|盐度探头|electric
ph_probe|酸碱度探头|electric
load_cell|称重元件|electric
gauge|机械仪表块|metal
optics|镜片组|mineral
sample_vial|封口样品瓶|mineral
catalyst_rack|工艺载体架|mineral
heat_media|封闭蓄热介质|mineral
ice_pack|蓄冷盒|polymer
steam_trap|凝水收集件|metal
""",
	"supply": """
cloth|纤维布|fiber
thread|缝线|fiber
paper|记录纸|fiber
label_stock|防水标签|fiber
wood_chip|碎木屑|wood
soil_bed|种植基质|organic
soil_tray|苗床盘|organic
nutrient_pellet|矿质营养颗粒|mineral
compost|堆肥|organic
seed_batch|种子批次|organic
dry_seed|干种|organic
cover_cloth|苗床保温覆盖|fiber
shade_mesh|遮阳网|fiber
sprinkler|灌溉喷头|metal
wick|渗灌芯|fiber
feed|养殖饲料|organic
feed_bag|饲料袋|fiber
seal_tape|防水密封带|polymer
bait|游戏诱饵|organic
tide_net|汐流网|fiber
aerator|曝气头|polymer
shell_grit|贝壳碎料|mineral
grain_flour|粗粮粉|organic
dried_ration|干制口粮|organic
clean_wrap|洁净包裹|fiber
sterile_tray|洁净器械盘|metal
cold_liner|保温内衬|fiber
med_case|医疗外壳|polymer
sample_tag|样品签|fiber
crate|物料箱|wood
tray|配件托盘|metal
shelf_rail|货架滑杆|metal
absorbent|吸水垫|fiber
spare_magnet|磁选配件|electric
shock_pad|减震垫|polymer
""",
}

const STARTING := {
	"wood": 28, "metal": 22, "fastener": 14, "rope": 10, "fiber": 8, "plastic": 9, "rubber": 8,
	"float_kit": 5, "coupler": 8, "hose": 7, "steel_plate": 10, "glass": 8, "seed_batch": 6,
	"soil_bed": 10, "mesh": 8, "cable": 8, "cloth": 6, "crate": 7, "pump_core": 5, "membrane": 4,
	"coil": 4, "magnet": 4, "copper_pipe": 7, "switch": 6, "sensor": 6, "feed": 9, "ceramic": 7,
	"sample_vial": 4, "heat_media": 4, "hinge": 6, "tray": 8, "gauge": 3, "dry_seed": 4,
	"nutrient_pellet": 5, "marine_canvas": 6, "tide_net": 4, "gear": 5,
	"pressure_hose": 3, "soil_tray": 4, "sample_tag": 4, "feed_bag": 4, "aerator": 2,
	"shell_grit": 3, "shade_mesh": 5, "wood_chip": 6, "grain_flour": 3, "crank": 3,
	"roller": 5, "shaft": 4, "steel_wire": 5, "steel_angle": 5, "steel_tube": 5,
	"cast_iron": 3,
}

const SALVAGE_MANIFESTS := [
	{"steel_wire": 2, "steel_angle": 2, "linear_slide": 1, "shelf_rail": 1, "fastener": 2},
	{"shaft": 2, "roller": 2, "gearbox": 1, "clutch": 1, "roller_chain": 1, "tensioner": 1},
	{"steel_tube": 2, "copper_wire": 2, "valve": 1, "check_valve": 1, "flow_restrictor": 1, "seal_tape": 2},
	{"thermometer": 1, "pressure_sensor": 1, "load_cell": 1, "flow_meter": 1, "board": 2, "photocell": 1},
	{"ceramic_bead": 2, "sorbent": 1, "mesh": 2, "cartridge": 1, "glass_tube": 2},
	{"cover_cloth": 2, "absorbent": 2, "thread": 2, "clean_wrap": 1, "cold_liner": 2, "sterile_tray": 1},
	{"heat_sink": 2, "steam_trap": 1, "ice_pack": 1, "heat_media": 1, "membrane": 1, "insulator": 2, "sealed_core": 1},
	{"plastic": 2, "foam": 2, "float_shell": 1, "coupler": 1, "gasket": 2, "sealant": 2},
	{"metal": 2, "bronze_block": 1, "stainless_sheet": 2, "aluminum_plate": 2, "zinc_sheet": 1, "cast_iron": 1},
	{"magnet": 1, "copper_bus": 2, "terminal": 1, "relay": 1, "fuse": 1, "servo": 1, "cell_pack": 1},
	{"impeller": 1, "ball_bearing": 1, "flywheel": 1, "mold_rail": 1, "lathe_guard": 1, "bracket": 1},
	{"sample_vial": 2, "paper": 2, "optics": 1, "catalyst_rack": 1, "spare_magnet": 1, "sensor": 1},
	{"rope": 2, "steel_grating": 1, "anchor_eye": 1, "spring": 2, "belt": 1, "med_case": 2},
	{"nutrient_pellet": 2, "wick": 2, "sprinkler": 1, "soil_tray": 2, "ph_probe": 1, "timer": 1},
	{"clean_wrap": 2, "shock_pad": 1, "cold_liner": 1, "grain_flour": 2, "shell_grit": 2, "sand": 3},
]

static var _entries: Dictionary = {}


static func materials() -> Dictionary:
	if _entries.is_empty():
		_load()
	return _entries


static func name_for(id: String) -> String:
	return materials().get(id, {}).get("name", id)


static func _load() -> void:
	for group: String in RECORDS:
		for row in String(RECORDS[group]).strip_edges().split("\n"):
			var columns := row.split("|")
			_entries[columns[0]] = {
				"id": columns[0], "name": columns[1], "group": group, "tags": [group, columns[2]],
			}
