extends RefCounted

# Atomic number, symbol, Chinese name, group and period. The two detached series
# (57–71 and 89–103) are omitted from this storage system.
const ROWS := [
	[1, "H", "氢", 1, 1], [2, "He", "氦", 18, 1],
	[3, "Li", "锂", 1, 2], [4, "Be", "铍", 2, 2], [5, "B", "硼", 13, 2],
	[6, "C", "碳", 14, 2], [7, "N", "氮", 15, 2], [8, "O", "氧", 16, 2],
	[9, "F", "氟", 17, 2], [10, "Ne", "氖", 18, 2],
	[11, "Na", "钠", 1, 3], [12, "Mg", "镁", 2, 3], [13, "Al", "铝", 13, 3],
	[14, "Si", "硅", 14, 3], [15, "P", "磷", 15, 3], [16, "S", "硫", 16, 3],
	[17, "Cl", "氯", 17, 3], [18, "Ar", "氩", 18, 3],
	[19, "K", "钾", 1, 4], [20, "Ca", "钙", 2, 4], [21, "Sc", "钪", 3, 4],
	[22, "Ti", "钛", 4, 4], [23, "V", "钒", 5, 4], [24, "Cr", "铬", 6, 4],
	[25, "Mn", "锰", 7, 4], [26, "Fe", "铁", 8, 4], [27, "Co", "钴", 9, 4],
	[28, "Ni", "镍", 10, 4], [29, "Cu", "铜", 11, 4], [30, "Zn", "锌", 12, 4],
	[31, "Ga", "镓", 13, 4], [32, "Ge", "锗", 14, 4], [33, "As", "砷", 15, 4],
	[34, "Se", "硒", 16, 4], [35, "Br", "溴", 17, 4], [36, "Kr", "氪", 18, 4],
	[37, "Rb", "铷", 1, 5], [38, "Sr", "锶", 2, 5], [39, "Y", "钇", 3, 5],
	[40, "Zr", "锆", 4, 5], [41, "Nb", "铌", 5, 5], [42, "Mo", "钼", 6, 5],
	[43, "Tc", "锝", 7, 5], [44, "Ru", "钌", 8, 5], [45, "Rh", "铑", 9, 5],
	[46, "Pd", "钯", 10, 5], [47, "Ag", "银", 11, 5], [48, "Cd", "镉", 12, 5],
	[49, "In", "铟", 13, 5], [50, "Sn", "锡", 14, 5], [51, "Sb", "锑", 15, 5],
	[52, "Te", "碲", 16, 5], [53, "I", "碘", 17, 5], [54, "Xe", "氙", 18, 5],
	[55, "Cs", "铯", 1, 6], [56, "Ba", "钡", 2, 6], [72, "Hf", "铪", 4, 6],
	[73, "Ta", "钽", 5, 6], [74, "W", "钨", 6, 6], [75, "Re", "铼", 7, 6],
	[76, "Os", "锇", 8, 6], [77, "Ir", "铱", 9, 6], [78, "Pt", "铂", 10, 6],
	[79, "Au", "金", 11, 6], [80, "Hg", "汞", 12, 6], [81, "Tl", "铊", 13, 6],
	[82, "Pb", "铅", 14, 6], [83, "Bi", "铋", 15, 6], [84, "Po", "钋", 16, 6],
	[85, "At", "砹", 17, 6], [86, "Rn", "氡", 18, 6],
	[87, "Fr", "钫", 1, 7], [88, "Ra", "镭", 2, 7], [104, "Rf", "𬬻", 4, 7],
	[105, "Db", "𬭊", 5, 7], [106, "Sg", "𬭳", 6, 7], [107, "Bh", "𬭛", 7, 7],
	[108, "Hs", "𬭶", 8, 7], [109, "Mt", "鿏", 9, 7], [110, "Ds", "𫟼", 10, 7],
	[111, "Rg", "𬬭", 11, 7], [112, "Cn", "鿔", 12, 7], [113, "Nh", "鿭", 13, 7],
	[114, "Fl", "𫓧", 14, 7], [115, "Mc", "镆", 15, 7], [116, "Lv", "鉝", 16, 7],
	[117, "Ts", "鿬", 17, 7], [118, "Og", "鿫", 18, 7],
]

const SEALED_ATOMIC_NUMBERS := [43, 84, 85, 86, 87, 88]
const SERIES_LABELS := {
	1: "碱金属", 2: "碱土金属", 13: "硼族", 14: "碳族", 15: "氮族",
	16: "氧族", 17: "卤素", 18: "稀有气体",
}
const MATERIAL_USES := {
	"C": "碳酸盐质量账与储备样品", "O": "腐蚀材料的成分账",
	"Fe": "防腐与氧化铁批次", "Cu": "合金样件与电气元件目录",
	"Zn": "合金样件与镀件目录", "Si": "玻璃及石英类的成分账",
	"Al": "轻质结构材料目录", "Ca": "石灰石及石膏类的成分账",
	"Na": "盐卤与淡化的成分账", "Cl": "盐卤与淡化的成分账",
	"H": "水、蒸汽、蓄冰的成分账",
}


static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Array in ROWS:
		result.append(_entry(row))
	return result


static func by_symbol(symbol: String) -> Dictionary:
	for row: Array in ROWS:
		if row[1] == symbol:
			return _entry(row)
	return {}


static func _entry(row: Array) -> Dictionary:
	var number: int = row[0]
	var symbol: String = row[1]
	var group: int = row[3]
	var family: String = "氢" if number == 1 else SERIES_LABELS.get(group, "过渡金属")
	var archive_only := number > 103 or number in SEALED_ATOMIC_NUMBERS
	var tags: Array[String] = ["element", "spectroscopy", "group_%d" % group]
	if archive_only:
		tags.append("sealed_reference")
	var use: String = MATERIAL_USES.get(symbol, "%s的工业光谱校准" % family)
	if archive_only:
		use = "密封谱卡归档与仪器校准"
	return {
		"number": number, "symbol": symbol, "name": row[2], "group": group,
		"period": row[4], "category": family, "family": family, "tags": tags, "use": use,
	}
