extends RefCounted

const REQUIRED_SOCKETS := ["intake", "pump", "filter", "outlet", "connection_set", "drive"]
const SOCKETS := REQUIRED_SOCKETS
const OPTIONAL_SOCKETS := ["instrument", "brace"]
const SLOT_NAMES := {
	"intake": "进水", "pump": "泵组", "filter": "淡化", "outlet": "出水",
	"connection_set": "接驳", "drive": "传动", "instrument": "监测", "brace": "支撑",
}
const SLOT_TAGS := {
	"intake": ["intake", "saltwater"], "pump": ["pump", "shaft"],
	"filter": ["filter", "membrane"], "outlet": ["outlet", "liquid"],
	"connection_set": ["coupling", "freshwater"], "drive": ["drive", "shaft"],
	"instrument": ["instrument"], "brace": ["brace"],
}
const TAG_NAMES := {
	"intake": "进水", "saltwater": "耐海水", "pump": "液泵", "shaft": "轴功接口",
	"filter": "过滤", "membrane": "膜组件", "outlet": "分流", "liquid": "液体",
	"coupling": "接驳", "freshwater": "淡水", "drive": "传动", "instrument": "仪表",
	"brace": "支撑", "light": "轻型", "flow": "高流量", "pressure": "增压",
	"high_pressure": "高压", "resistant": "耐蚀", "precise": "精密",
	"service": "便于维护", "flex": "柔性", "rigid": "硬管",
}
# Mass is dry kilograms. Flow and maintenance values are per fixed-step recipe.
const PARTS := {
	"intake": {"name": "海水进水头", "socket": "intake", "tags": ["intake", "saltwater"], "wood": 0, "metal": 1, "kg": 18, "flow": 2},
	"intake_screen": {"name": "双层筛网进水", "socket": "intake", "tags": ["intake", "saltwater", "service"], "wood": 1, "metal": 1, "kg": 23, "flow": 3, "service": 7},
	"intake_wide": {"name": "大通径进水钟口", "socket": "intake", "tags": ["intake", "saltwater", "flow"], "wood": 0, "metal": 3, "kg": 41, "flow": 6},
	"intake_polymer": {"name": "轻质防腐进水管", "socket": "intake", "tags": ["intake", "saltwater", "light", "resistant"], "wood": 2, "metal": 0, "kg": 10, "flow": 3, "service": 5},

	"pump": {"name": "往复泵", "socket": "pump", "tags": ["pump", "shaft", "pressure"], "wood": 0, "metal": 2, "kg": 47, "flow": 2},
	"pump_rotary": {"name": "旋片泵", "socket": "pump", "tags": ["pump", "shaft", "flow", "light"], "wood": 1, "metal": 2, "kg": 33, "flow": 4},
	"pump_twin": {"name": "双缸往复泵", "socket": "pump", "tags": ["pump", "shaft", "pressure", "high_pressure"], "wood": 0, "metal": 4, "kg": 73, "flow": 4, "cadence": 1},
	"pump_triplex": {"name": "三柱塞高压泵", "socket": "pump", "tags": ["pump", "shaft", "pressure", "high_pressure", "flow"], "wood": 0, "metal": 6, "kg": 118, "flow": 6, "service": 8},

	"filter": {"name": "膜淡化组件", "socket": "filter", "tags": ["filter", "membrane"], "wood": 0, "metal": 1, "kg": 40, "flow": 2},
	"filter_cartridge": {"name": "轻型快换膜筒", "socket": "filter", "tags": ["filter", "membrane", "light", "service"], "wood": 1, "metal": 1, "kg": 24, "flow": 3, "service": 4},
	"filter_parallel": {"name": "并联低压膜组", "socket": "filter", "tags": ["filter", "membrane", "flow"], "wood": 0, "metal": 3, "kg": 68, "flow": 4, "service": 11},
	"filter_pressure": {"name": "高压多级膜架", "socket": "filter", "tags": ["filter", "membrane", "high_pressure", "flow"], "wood": 0, "metal": 5, "kg": 102, "flow": 6, "service": 20, "needs_pump": "high_pressure"},

	"outlet": {"name": "淡水和盐水分流阀", "socket": "outlet", "tags": ["outlet", "liquid", "freshwater"], "wood": 0, "metal": 1, "kg": 22, "flow": 2},
	"outlet_drain": {"name": "双通道检修分流阀", "socket": "outlet", "tags": ["outlet", "liquid", "freshwater", "service"], "wood": 0, "metal": 2, "kg": 29, "flow": 4, "service": 8},
	"outlet_nonreturn": {"name": "止回分流总管", "socket": "outlet", "tags": ["outlet", "liquid", "freshwater", "resistant"], "wood": 0, "metal": 3, "kg": 37, "flow": 5, "service": 6},
	"outlet_manifold": {"name": "多口汇流排", "socket": "outlet", "tags": ["outlet", "liquid", "freshwater", "flow"], "wood": 1, "metal": 4, "kg": 54, "flow": 6},

	"connection_set": {"name": "海工软管与接头", "socket": "connection_set", "tags": ["coupling", "freshwater", "flex"], "wood": 1, "metal": 1, "kg": 15, "flow": 2},
	"connection_reinforced": {"name": "耐压编织软管", "socket": "connection_set", "tags": ["coupling", "freshwater", "flex", "pressure"], "wood": 1, "metal": 2, "kg": 23, "flow": 4, "service": 4},
	"connection_rigid": {"name": "甲板不锈钢硬管", "socket": "connection_set", "tags": ["coupling", "freshwater", "rigid", "flow"], "wood": 0, "metal": 3, "kg": 31, "flow": 6, "service": 9},
	"connection_quick": {"name": "浮台快卸接驳", "socket": "connection_set", "tags": ["coupling", "freshwater", "flex", "service"], "wood": 0, "metal": 4, "kg": 27, "flow": 6, "service": 12},

	"drive": {"name": "手摇直驱", "socket": "drive", "tags": ["drive", "shaft", "light"], "wood": 1, "metal": 0, "kg": 29, "cadence": 2},
	"drive_reduction": {"name": "减速齿轮组", "socket": "drive", "tags": ["drive", "shaft", "pressure"], "wood": 0, "metal": 2, "kg": 58, "cadence": 1},
	"drive_belt": {"name": "带轮增速组", "socket": "drive", "tags": ["drive", "shaft", "flow", "light"], "wood": 1, "metal": 2, "kg": 39, "cadence": 1, "service": -4},
	"drive_flywheel": {"name": "联轴飞轮组", "socket": "drive", "tags": ["drive", "shaft", "service"], "wood": 0, "metal": 4, "kg": 85, "cadence": 2, "service": 15},

	"instrument_gauge": {"name": "压力表与取样口", "socket": "instrument", "tags": ["instrument", "precise"], "wood": 0, "metal": 1, "kg": 8, "service": 5},
	"instrument_meter": {"name": "机械流量计", "socket": "instrument", "tags": ["instrument", "precise", "liquid"], "wood": 0, "metal": 2, "kg": 12, "service": 8},
	"instrument_level": {"name": "液位报警器", "socket": "instrument", "tags": ["instrument", "service", "liquid"], "wood": 0, "metal": 2, "kg": 11, "service": 11},

	"brace_rubber": {"name": "橡胶隔振底座", "socket": "brace", "tags": ["brace", "light", "service"], "wood": 1, "metal": 1, "kg": 14, "service": 8},
	"brace_cross": {"name": "交叉加强梁", "socket": "brace", "tags": ["brace", "rigid", "pressure"], "wood": 0, "metal": 2, "kg": 29, "service": 13},
	"brace_skid": {"name": "可拆检修滑架", "socket": "brace", "tags": ["brace", "service", "rigid"], "wood": 1, "metal": 3, "kg": 37, "service": 19},
}
const LINKS := [
	{"from": "intake.sea_out", "to": "pump.sea_in", "medium": "seawater"},
	{"from": "pump.pressure_out", "to": "filter.pressure_in", "medium": "seawater"},
	{"from": "drive.shaft_out", "to": "pump.shaft_in", "medium": "shaft"},
	{"from": "filter.fresh_out", "to": "outlet.fresh_in", "medium": "freshwater"},
	{"from": "filter.brine_out", "to": "outlet.brine_in", "medium": "brine"},
	{"from": "outlet.fresh_out", "to": "connection_set.hose_in", "medium": "freshwater"},
]
const FRAME_WOOD := 3
const DECK_FRAME_WOOD := 2
const FLOAT_FRAME_MASS := 68
const DECK_FRAME_MASS := 37
const WOOD_TILE_CAPACITY := 95
const STEEL_TILE_CAPACITY := 180
