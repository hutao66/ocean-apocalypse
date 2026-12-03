extends RefCounted

const Elements = preload("res://Data/Industry/element_catalog.gd")

# Inventories use integer packets. These formulae are accounting identities,
# not physical masses or real process specifications.
# A water packet stands for 45 H₂O in the stoichiometric ledger. One salt unit
# in two water packets models normal seawater near 35 parts per thousand.
const MATERIALS := {
	"seawater": {"name": "海水", "tags": ["liquid", "saline"], "formula": {"H": 180, "O": 90, "Na": 1, "Cl": 1}},
	"freshwater": {"name": "淡水", "tags": ["liquid", "water"], "formula": {"H": 90, "O": 45}},
	"brine": {"name": "盐卤", "tags": ["liquid", "saline", "byproduct"], "formula": {"H": 90, "O": 45, "Na": 1, "Cl": 1}},
	"salt_solution": {"name": "盐水溶液", "tags": ["liquid", "saline"], "formula": {"Na": 1, "Cl": 1, "H": 90, "O": 45}},
	"service_water": {"name": "工艺回用水", "tags": ["liquid", "water", "process_grade"], "formula": {"H": 60, "O": 30}},
	"high_brine": {"name": "高浓盐卤", "tags": ["liquid", "saline", "byproduct"], "formula": {"H": 30, "O": 15, "Na": 1, "Cl": 1}},
	"wash_slurry": {"name": "洗料浆液", "tags": ["liquid", "suspension", "byproduct"], "formula": {"H": 60, "O": 32, "Si": 1}},
	"steam": {"name": "水蒸气", "tags": ["gas", "water", "thermal"], "formula": {"H": 90, "O": 45}},
	"ice": {"name": "蓄冷冰", "tags": ["solid", "water", "thermal"], "formula": {"H": 90, "O": 45}},
	"salt": {"name": "工业结晶盐", "tags": ["solid", "salt", "material"], "formula": {"Na": 1, "Cl": 1}},
	"silica": {"name": "石英砂", "tags": ["solid", "mineral", "material"], "formula": {"Si": 1, "O": 2}},
	"glass": {"name": "玻璃坯料", "tags": ["solid", "silica", "material"], "formula": {"Si": 1, "O": 2}},
	"iron_oxide": {"name": "氧化铁", "tags": ["solid", "mineral", "material"], "formula": {"Fe": 2, "O": 3}},
	"brass": {"name": "黄铜试片", "tags": ["solid", "alloy", "material"], "formula": {"Cu": 2, "Zn": 1}},
	"gypsum": {"name": "石膏样块", "tags": ["solid", "mineral"], "formula": {"Ca": 45, "S": 45, "O": 270, "H": 180}},
	"dry_gypsum": {"name": "脱水石膏样块", "tags": ["solid", "mineral", "material"], "formula": {"Ca": 45, "S": 45, "O": 180}},
	"shore_grit": {"name": "混合砂砾", "tags": ["solid", "mixed", "mineral"], "formula": {"Si": 2, "O": 4, "Fe": 1}},
	"salvage_mix": {"name": "回收混合料", "tags": ["solid", "mixed", "salvage"], "formula": {"Cu": 3, "Zn": 1, "Si": 1, "O": 2}},
	"washed_metals": {"name": "洗净金属混料", "tags": ["solid", "mixed", "salvage"], "formula": {"Cu": 3, "Zn": 1}},
	"chromatic_rubble": {"name": "彩色碎矿", "tags": ["solid", "mixed", "mineral"], "formula": {"Fe": 2, "O": 5, "Si": 1}},
	"limestone": {"name": "石灰石颗粒", "tags": ["solid", "mineral", "coarse"], "formula": {"Ca": 1, "C": 1, "O": 3}},
	"limestone_dust": {"name": "石灰石粉", "tags": ["solid", "mineral", "fine", "material"], "formula": {"Ca": 1, "C": 1, "O": 3}},
	"nutrient_silt": {"name": "含矿沉积物", "tags": ["solid", "mineral", "mixed"], "formula": {"Si": 1, "O": 9, "K": 1, "P": 1, "Ca": 1, "C": 1}},
	"mineral_fertilizer": {"name": "矿物肥料", "tags": ["solid", "nutrient", "agriculture"], "formula": {"K": 1, "P": 1, "O": 4}},
	"spent_mineral": {"name": "提取残砂", "tags": ["solid", "mineral", "byproduct"], "formula": {"Si": 1, "O": 5, "Ca": 1, "C": 1}},
	"topsoil": {"name": "普通种植土", "tags": ["solid", "soil", "agriculture"], "formula": {"Si": 1, "O": 5, "Ca": 1, "C": 1}},
	"fertile_soil_mix": {"name": "肥沃种植土", "tags": ["solid", "soil", "nutrient", "agriculture"], "formula": {"Si": 1, "O": 9, "Ca": 1, "C": 1, "K": 1, "P": 1}},
	"bound_gypsum": {"name": "石膏坯料", "tags": ["solid", "mineral", "material"], "formula": {"Ca": 45, "S": 45, "O": 270, "H": 180}},
	"carbon_dioxide": {"name": "二氧化碳", "tags": ["gas", "compound"], "formula": {"C": 1, "O": 2}},
	"carbonated_water": {"name": "碳酸水", "tags": ["liquid", "compound"], "formula": {"H": 360, "C": 1, "O": 182}},
	"carbonated_process_water": {"name": "含碳工艺水", "tags": ["liquid", "process_grade", "compound"], "formula": {"C": 7, "H": 60, "O": 44}},
	"raw_air": {"name": "环境空气", "tags": ["gas", "mixture", "atmosphere"], "formula": {"O": 42, "N": 156, "Ar": 1}},
	"oxygen_gas": {"name": "氧气", "tags": ["gas", "life_support", "oxidizer"], "formula": {"O": 14}},
	"nitrogen_gas": {"name": "氮气", "tags": ["gas", "inert"], "formula": {"N": 26}},
	"inert_air": {"name": "富氮余气", "tags": ["gas", "mixture", "inert", "byproduct"], "formula": {"N": 78, "Ar": 1}},
	"argon_gas": {"name": "氩气", "tags": ["gas", "inert"], "formula": {"Ar": 1}},
	"return_air": {"name": "含二氧化碳的回风", "tags": ["gas", "mixture", "byproduct"], "formula": {"N": 78, "C": 7, "O": 14}},
	"scrubber_solution": {"name": "吸收塔待再生液", "tags": ["liquid", "process_grade", "byproduct"], "formula": {"H": 60, "C": 7, "O": 44}},
	"compressed_oxygen": {"name": "压缩氧气", "tags": ["gas", "compressed", "life_support", "oxidizer"], "formula": {"O": 28}},
	"compressed_nitrogen": {"name": "压缩氮气", "tags": ["gas", "compressed", "inert"], "formula": {"N": 52}},
	"oilseed_feedstock": {"name": "含油谷物料", "tags": ["solid", "organic", "crop"], "formula": {"C": 63, "H": 114, "O": 11}},
	"plant_oil": {"name": "粗榨植物油", "tags": ["liquid", "organic", "material"], "formula": {"C": 57, "H": 104, "O": 6}},
	"press_cake": {"name": "榨油饼粕", "tags": ["solid", "organic", "byproduct"], "formula": {"C": 6, "H": 10, "O": 5}},
	"clarified_plant_oil": {"name": "澄清工艺油", "tags": ["liquid", "organic", "material"], "formula": {"C": 51, "H": 94, "O": 1}},
	"fiber_binder": {"name": "纤维黏结坯", "tags": ["solid", "organic", "polymer", "material"], "formula": {"C": 57, "H": 104, "O": 6}},
	"starch_feedstock": {"name": "薯类粗淀粉", "tags": ["solid", "organic", "crop"], "formula": {"C": 270, "H": 450, "O": 225}},
	"sugar_mash": {"name": "糖化液", "tags": ["liquid", "organic", "fermentation"], "formula": {"C": 270, "H": 540, "O": 270}},
	"lactic_broth": {"name": "乳酸发酵液", "tags": ["liquid", "organic", "acidic"], "formula": {"C": 270, "H": 540, "O": 270}},
	"neutralized_broth": {"name": "乳酸钙回收液", "tags": ["liquid", "organic", "mineral"], "formula": {"C": 270, "H": 540, "O": 271, "Ca": 1}},
	"starch_polymer": {"name": "淀粉基护衬", "tags": ["solid", "organic", "polymer", "material"], "formula": {"C": 327, "H": 554, "O": 231}},
	"starch_polymer_scrap": {"name": "磨损的淀粉基护衬", "tags": ["solid", "organic", "polymer", "byproduct"], "formula": {"C": 327, "H": 554, "O": 231}},
	"organic_soil_mix": {"name": "饼粕混合种植土", "tags": ["solid", "organic", "soil", "agriculture"], "formula": {"Si": 1, "O": 10, "Ca": 1, "C": 7, "H": 10}},
	"oxygen_reference": {"name": "氧-18 水标准样", "tags": ["liquid", "isotope", "sealed"], "formula": {"H": 2, "18O": 1}},
	"carbon_reference": {"name": "碳-13 糖标准样", "tags": ["solid", "isotope", "sealed"], "formula": {"C": 5, "13C": 1, "H": 12, "O": 6}},
	"tracer_water": {"name": "氧-18 示踪工艺水", "tags": ["liquid", "isotope", "process_grade"], "formula": {"H": 62, "O": 30, "18O": 1}},
	"tracer_slurry": {"name": "氧-18 示踪洗料浆", "tags": ["liquid", "isotope", "suspension", "byproduct"], "formula": {"H": 62, "O": 32, "18O": 1, "Si": 1}},
	"tracer_sugar_mash": {"name": "碳-13 示踪糖化液", "tags": ["liquid", "isotope", "organic", "fermentation"], "formula": {"C": 275, "13C": 1, "H": 552, "O": 276}},
	"tracer_lactic_broth": {"name": "碳-13 示踪乳酸液", "tags": ["liquid", "isotope", "organic", "acidic"], "formula": {"C": 275, "13C": 1, "H": 552, "O": 276}},
	"sealed_charge": {"name": "密封电源模块", "tags": ["solid", "sealed", "energy"]},
	"spent_charge": {"name": "待返修电源模块", "tags": ["solid", "sealed", "byproduct"]},
	"sealed_core": {"name": "封签备用能源匣", "tags": ["solid", "sealed", "energy"]},
	"reactor_coolant": {"name": "净循环冷却介质", "tags": ["liquid", "thermal", "process_grade"], "formula": {"H": 60, "O": 30}},
	"reactor_coolant_return": {"name": "热循环回水", "tags": ["liquid", "thermal", "byproduct"], "formula": {"H": 60, "O": 30}},
	"ore_concentrate": {"name": "清洗铁精矿", "tags": ["solid", "mineral", "material"], "formula": {"Fe": 2, "O": 3}},
	"ore_tailings": {"name": "含砂洗矿尾浆", "tags": ["liquid", "mineral", "suspension", "byproduct"], "formula": {"H": 60, "O": 32, "Si": 1}},
	"rolled_iron": {"name": "船用钢板坯", "tags": ["solid", "mineral", "alloy", "material"], "formula": {"Fe": 4, "C": 1}},
}

const RECIPES := {
	"hand_crank": {"name": "手摇充能", "group": "energy", "input": {}, "output": {}, "energy_in": {}, "energy_out": {"human": 7}, "source": true, "description": "一班工为传动蓄能，须等轮班恢复。"},
	"hand_generator": {"name": "轴功发电", "group": "energy", "input": {}, "output": {}, "energy_in": {"human": 6}, "energy_out": {"electric": 4}, "description": "轴功进入发电机，差额记入热损耗。"},
	"electrical_motor": {"name": "电机驱动", "group": "energy", "input": {}, "output": {}, "energy_in": {"electric": 6}, "energy_out": {"human": 4}, "description": "电机给机械总线供能，差额记入损耗。"},
	"boiler": {"name": "电锅炉", "group": "energy", "input": {"freshwater": 2}, "output": {"steam": 2}, "energy_in": {"electric": 12}, "energy_out": {"steam": 8}, "description": "液体质量转入蒸汽罐，电能变为可用汽能与散热。"},
	"turbine": {"name": "汽轮机", "group": "energy", "input": {"steam": 2}, "output": {"freshwater": 2}, "energy_in": {"steam": 8}, "energy_out": {"electric": 5}, "min_steam_pressure": 1.1, "description": "蒸汽总管达到最低压力后发电，冷凝水入罐。"},
	"heat_boiler": {"name": "余热锅炉", "group": "energy", "input": {"freshwater": 2}, "output": {"steam": 2}, "energy_in": {"heat": 11}, "energy_out": {"steam": 8}, "description": "将已有工艺蓄热转入蒸汽总管，保留回收循环中的热损耗。"},
	"steam_heat_recovery": {"name": "总管换热回收", "group": "energy", "input": {"steam": 2}, "output": {"freshwater": 2}, "energy_in": {"steam": 8}, "energy_out": {"heat": 6}, "min_steam_pressure": 1.7, "description": "蒸汽总管有稳定压力时，回收较多蓄热并归还冷凝水。"},
	"steam_bypass": {"name": "蒸汽旁路冷凝", "group": "energy", "input": {"steam": 3}, "output": {"freshwater": 3}, "energy_in": {"steam": 12}, "energy_out": {}, "description": "快速降低总管压力。冷凝水入罐，热量排向环境。"},
	"reactor": {"name": "密封核电机组", "group": "energy", "input": {"sealed_charge": 1}, "output": {"spent_charge": 1}, "energy_in": {}, "energy_out": {"electric": 28}, "source": true, "description": "消耗一枚虚构密封电源模块，返修件入库。"},
	"run_sealed_reactor": {"name": "并网发电", "group": "energy", "input": {"sealed_charge": 1, "reactor_coolant": 1}, "output": {"spent_charge": 1, "reactor_coolant_return": 1}, "energy_in": {}, "energy_out": {"electric": 24}, "source": true, "description": "封装机组分批向电力总线送电。冷却介质随工况回到热回水罐，退役模块送去封签检修。"},
	"make_reactor_coolant": {"name": "灌装循环冷却介质", "group": "energy", "input": {"service_water": 1}, "output": {"reactor_coolant": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "以工艺水建立独立的冷却循环。"},
	"cool_reactor_return": {"name": "散热并补回循环", "group": "energy", "input": {"reactor_coolant_return": 1}, "output": {"reactor_coolant": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "让换热器向环境散热，将冷却介质送回循环罐。"},
	"recover_reactor_heat": {"name": "回收机组余热", "group": "energy", "input": {"reactor_coolant_return": 1}, "output": {"reactor_coolant": 1}, "energy_in": {}, "energy_out": {"heat": 4}, "source": true, "description": "将机组余热送入工艺蓄热槽，冷却介质回到循环罐。蓄热空间不足时可用散热旁路。"},
	"certify_spent_modules": {"name": "更换封签能源匣", "group": "energy", "input": {"spent_charge": 1, "sealed_core": 1}, "output": {"sealed_charge": 1}, "energy_in": {"electric": 3}, "energy_out": {}, "description": "用回收的备用能源匣和检修件组成一份封签电源模块。"},
	"heating": {"name": "加热槽", "group": "phase", "input": {}, "output": {}, "energy_in": {"electric": 5}, "energy_out": {"heat": 4}, "description": "升高工艺槽温度并记录蓄热。"},
	"cooling": {"name": "工艺槽散热", "group": "phase", "input": {}, "output": {}, "energy_in": {"heat": 1}, "energy_out": {}, "description": "把蓄热排向环境，工艺槽温度随之降低。"},
	"evaporation": {"name": "汽化淡水", "group": "phase", "input": {"freshwater": 1}, "output": {"steam": 1}, "energy_in": {"electric": 6}, "energy_out": {"steam": 4}, "description": "淡水转入蒸汽罐，携带固定额定汽能。"},
	"condensation": {"name": "回收冷凝水", "group": "phase", "input": {"steam": 1}, "output": {"freshwater": 1}, "energy_in": {"steam": 4}, "energy_out": {"heat": 2}, "description": "蒸汽质量回到淡水罐，并部分回收热量。"},
	"freezing": {"name": "制作蓄冷冰", "group": "phase", "input": {"freshwater": 1}, "output": {"ice": 1}, "energy_in": {"electric": 5}, "energy_out": {}, "description": "冷柜消耗电能并把水质量存入蓄冷冰。"},
	"melting": {"name": "融化蓄冷冰", "group": "phase", "input": {"ice": 1}, "output": {"freshwater": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "description": "用蓄热融化冰，淡水质量入罐。"},
	"desalination": {"name": "膜法淡化", "group": "chemistry", "input": {"seawater": 1}, "output": {"freshwater": 1, "brine": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "海水拆成淡水与盐卤，水与盐均有去向。"},
	"distillation": {"name": "低温蒸馏淡化", "group": "chemistry", "input": {"seawater": 1}, "output": {"freshwater": 1, "brine": 1}, "energy_in": {"heat": 3}, "energy_out": {}, "min_temperature": 34.0, "description": "密闭低压设备占用工艺槽的可用蓄热，分别回收淡水与盐卤。"},
	"salt_solution": {"name": "配制盐水", "group": "chemistry", "input": {"salt": 1, "freshwater": 1}, "output": {"salt_solution": 1}, "energy_in": {"human": 1}, "energy_out": {}, "description": "结晶盐与淡水合并成一份物质守恒的溶液。"},
	"recover_salt": {"name": "回收盐卤", "group": "chemistry", "input": {"brine": 1}, "output": {"salt": 1, "freshwater": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "description": "盐卤的盐与水分别回收，处理需要蓄热。"},
	"concentrate_brine": {"name": "盐卤二级浓缩", "group": "chemistry", "input": {"brine": 1}, "output": {"high_brine": 1, "service_water": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "description": "普通盐卤进入二级回收，生成可供清洗的工艺水和浓度更高的盐卤。"},
	"recover_high_brine": {"name": "高浓盐卤结晶", "group": "chemistry", "input": {"high_brine": 3}, "output": {"salt": 3, "freshwater": 1}, "energy_in": {"heat": 4}, "energy_out": {}, "description": "合批处理高浓盐卤，固盐与残余水分别入库。"},
	"polish_service_water": {"name": "工艺水饮用级精滤", "group": "chemistry", "input": {"service_water": 3}, "output": {"freshwater": 2}, "energy_in": {"electric": 4}, "energy_out": {}, "description": "处理和检验工艺回用水，合格成品转入饮用水罐。物料按同一份水质量折算。"},
	"crystallize": {"name": "溶液析晶", "group": "chemistry", "input": {"salt_solution": 1}, "output": {"salt": 1, "freshwater": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "description": "回收溶液中的盐晶与水。"},
	"iron_oxidation": {"name": "观察铁的氧化", "group": "chemistry", "input": {"Fe": 2, "O": 3}, "output": {"iron_oxide": 1}, "energy_in": {"electric": 1}, "energy_out": {}, "description": "铁与氧的样品或等效料包转为氧化铁，原子数量不变。"},
	"make_glass": {"name": "烧结玻璃坯", "group": "materials", "input": {"silica": 2}, "output": {"glass": 2}, "energy_in": {"electric": 6}, "energy_out": {}, "description": "石英料进入成形工位，成分保留。"},
	"crush_glass": {"name": "回收玻璃坯", "group": "materials", "input": {"glass": 1}, "output": {"silica": 1}, "energy_in": {"human": 1}, "energy_out": {}, "description": "将破损玻璃坯按同成分返回细砂料位。"},
	"brass_alloy": {"name": "制作黄铜试片", "group": "materials", "input": {"Cu": 2, "Zn": 1}, "output": {"brass": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "description": "铜和锌的料包进入同一块合金样件。"},
	"gypsum_drying": {"name": "石膏脱水试验", "group": "materials", "input": {"gypsum": 1}, "output": {"dry_gypsum": 1, "freshwater": 2}, "energy_in": {"heat": 3}, "energy_out": {}, "description": "把矿物中的结合水转入独立回收罐。"},
	"gypsum_casting": {"name": "成形石膏坯料", "group": "materials", "input": {"dry_gypsum": 1, "freshwater": 2}, "output": {"bound_gypsum": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "脱水样块重新结合水分，按同一份成分账制作坯件。"},
	"screen_grit": {"name": "筛分混合砂砾", "group": "materials", "input": {"shore_grit": 1}, "output": {"silica": 2, "Fe": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "按颗粒与磁性差异拆出石英砂和金属份。"},
	"wash_iron_ore": {"name": "洗选含铁矿料", "group": "materials", "input": {"iron_oxide": 1, "silica": 1, "service_water": 1}, "output": {"ore_concentrate": 1, "ore_tailings": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "把岛上氧化铁矿料送入湿式洗选工位。筛下砂与工艺水组成尾浆，精矿入料斗。"},
	"smelt_iron_concentrate": {"name": "冶炼并轧制铁精矿", "group": "materials", "input": {"ore_concentrate": 2, "C": 4}, "output": {"rolled_iron": 1, "carbon_dioxide": 3}, "energy_in": {"heat": 6, "electric": 3}, "energy_out": {}, "min_temperature": 37.0, "description": "游戏冶炼线用蓄热和动力把精矿炼成板坯。碳料分别计入合金和副产气，副产气需预留罐容。"},
	"reclaim_ore_tailings": {"name": "筛滤洗矿尾浆", "group": "materials", "input": {"ore_tailings": 1}, "output": {"service_water": 1, "silica": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "把洗矿后的工艺水送回洗选台，石英砂可以回用于洗矿或玻璃生产。"},
	"collect_process_carbon": {"name": "回收工艺碳", "group": "materials", "input": {"carbon_dioxide": 7}, "output": {"C": 7, "oxygen_gas": 1}, "energy_in": {"electric": 9}, "energy_out": {}, "description": "耗电处理积存的工艺气，碳料回库，氧气进入低压总管。"},
	"wash_salvage": {"name": "用工艺水洗料", "group": "materials", "input": {"service_water": 1, "salvage_mix": 1}, "output": {"washed_metals": 1, "wash_slurry": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "工艺水带走混料中的石英砂，回收金属和洗料浆液。"},
	"filter_wash_slurry": {"name": "洗料浆液筛滤", "group": "materials", "input": {"wash_slurry": 1}, "output": {"service_water": 1, "silica": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "回收磨料，并把清洗用水送回工艺水罐。"},
	"sort_washed_metals": {"name": "分拣洗净金属", "group": "materials", "input": {"washed_metals": 1}, "output": {"Cu": 3, "Zn": 1}, "energy_in": {"human": 3}, "energy_out": {}, "description": "手工分拣已经除去石英砂的回收铜锌料。"},
	"spectral_sort": {"name": "光谱分拣回收料", "group": "materials", "input": {"salvage_mix": 1}, "output": {"Cu": 3, "Zn": 1, "silica": 1}, "energy_in": {"electric": 3}, "energy_out": {}, "min_analysis": 4, "description": "归档 4 种元素后可校准分拣仪，分离混料中带标记的铜、锌和石英。"},
	"spectral_assay": {"name": "光谱分拣碎矿", "group": "materials", "input": {"chromatic_rubble": 1}, "output": {"iron_oxide": 1, "silica": 1}, "energy_in": {"electric": 3}, "energy_out": {}, "min_analysis": 8, "description": "归档 8 种元素后校准分拣仪，核销颜色相近的两种矿物料。"},
	"limestone_milling": {"name": "磨细石灰石", "group": "materials", "input": {"limestone": 1}, "output": {"limestone_dust": 1}, "energy_in": {"electric": 4}, "energy_out": {}, "description": "粉磨改变粒度及货位，保留石灰石的元素组成。"},
	"carbonation": {"name": "制备碳酸水", "group": "chemistry", "input": {"freshwater": 4, "carbon_dioxide": 1}, "output": {"carbonated_water": 1}, "energy_in": {"human": 1}, "energy_out": {}, "description": "回收二氧化碳进入液体，二者在成分账中保留。"},
	"degassing": {"name": "碳酸水脱气", "group": "chemistry", "input": {"carbonated_water": 1}, "output": {"freshwater": 4, "carbon_dioxide": 1}, "energy_in": {"heat": 1}, "energy_out": {}, "description": "把溶液中的气体退回集气罐。"},
	"carbonate_process_water": {"name": "配制含碳工艺水", "group": "gas", "input": {"service_water": 1, "carbon_dioxide": 7}, "output": {"carbonated_process_water": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "将回风回收的二氧化碳合批充入工艺水，转入独立液罐。"},
	"strip_process_water": {"name": "含碳工艺水脱气", "group": "gas", "input": {"carbonated_process_water": 1}, "output": {"service_water": 1, "carbon_dioxide": 7}, "energy_in": {"heat": 3}, "energy_out": {}, "description": "将含碳水中的气体取回集气罐，余下工艺水重新入罐。"},
	"sample": {"name": "补充海水样品", "group": "research", "input": {}, "output": {"seawater": 3}, "energy_in": {"human": 1}, "energy_out": {}, "external": true, "description": "划入外部海水质量账，启用固定容量的取水口。"},
	"collect_nutrient_silt": {"name": "收集含矿沉积物", "group": "research", "input": {}, "output": {"nutrient_silt": 1}, "energy_in": {"human": 3}, "energy_out": {}, "external": true, "description": "从基地滤泥篮回收一份含矿料包，登记到工业物料账。"},
	"extract_nutrients": {"name": "提取矿物肥料", "group": "chemistry", "input": {"service_water": 1, "nutrient_silt": 1}, "output": {"service_water": 1, "mineral_fertilizer": 1, "spent_mineral": 1}, "energy_in": {"heat": 3}, "energy_out": {}, "description": "提取器用回用水分出游戏养分包和残砂，回用水送回原罐。"},
	"prepare_topsoil": {"name": "制备普通种植土", "group": "materials", "input": {"spent_mineral": 1}, "output": {"topsoil": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "筛除残砂中的结块，得到排水快、缓冲容量较小的种植基质。"},
	"blend_fertile_soil": {"name": "混合肥沃种植土", "group": "materials", "input": {"topsoil": 1, "mineral_fertilizer": 1}, "output": {"fertile_soil_mix": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "将筛好的基质与一份养分包混合，适合耗肥量大的作物。"},
	"recover_organic_supplies": {"name": "开封回收原料箱", "group": "organic", "input": {}, "output": {"oilseed_feedstock": 3, "starch_feedstock": 4, "starch_polymer_scrap": 1}, "energy_in": {"human": 1}, "energy_out": {}, "external": true, "once": true, "description": "开封基地旧货柜里的谷料、淀粉和磨损护衬。每局有一箱。"},
	"press_plant_oil": {"name": "压榨植物油", "group": "organic", "input": {"oilseed_feedstock": 1}, "output": {"plant_oil": 1, "press_cake": 1}, "energy_in": {"human": 3}, "energy_out": {}, "description": "粗榨油入罐，饼粕进固体料箱。可分批处理作物以留出种植口粮。"},
	"clarify_plant_oil": {"name": "澄清粗榨油", "group": "organic", "input": {"plant_oil": 1, "freshwater": 1}, "output": {"clarified_plant_oil": 1, "press_cake": 1, "freshwater": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "油脂沉降分成澄清料与可作种植基质的固体。界面显示循环用水原量返回。"},
	"blend_fiber_binder": {"name": "混炼纤维黏结坯", "group": "organic", "input": {"clarified_plant_oil": 1, "press_cake": 1}, "output": {"fiber_binder": 1}, "energy_in": {"heat": 2, "human": 1}, "energy_out": {}, "description": "将澄清油与纤维状饼粕混炼为造船料。可转运至建材货位，作为密封衬。"},
	"mash_starch": {"name": "淀粉糖化", "group": "organic", "input": {"starch_feedstock": 1, "freshwater": 1}, "output": {"sugar_mash": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "description": "把一份淀粉和淡水转为糖化液。淀粉可保留供护衬工位使用。"},
	"lactic_fermentation": {"name": "乳酸发酵", "group": "organic", "input": {"sugar_mash": 1}, "output": {"lactic_broth": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "min_temperature": 20.0, "max_temperature": 42.0, "description": "游戏发酵窗口为 20–42 °C，消耗保温用热，糖化液转入乳酸液货位。"},
	"neutralize_lactic": {"name": "回收乳酸钙", "group": "organic", "input": {"lactic_broth": 1, "limestone_dust": 1}, "output": {"neutralized_broth": 1, "carbon_dioxide": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "粉料中和发酵液，盐类留在回收液内。释放的二氧化碳单独入罐，可供碳酸水工位使用。"},
	"make_starch_polymer": {"name": "压制淀粉基护衬", "group": "organic", "input": {"starch_feedstock": 1, "plant_oil": 1}, "output": {"starch_polymer": 1}, "energy_in": {"heat": 4, "human": 2}, "energy_out": {}, "description": "用淀粉与植物油热压成游戏护衬。物料进入同一固体货位，可用来组装部件。"},
	"recover_starch_polymer": {"name": "拆解磨损护衬", "group": "organic", "input": {"starch_polymer_scrap": 1}, "output": {"starch_feedstock": 1, "plant_oil": 1}, "energy_in": {"electric": 5}, "energy_out": {}, "description": "拆解回收件，将游戏料包分回淀粉与植物油。原料可改给其他工位。"},
	"remold_starch_polymer": {"name": "重压磨损护衬", "group": "organic", "input": {"starch_polymer_scrap": 1}, "output": {"starch_polymer": 1}, "energy_in": {"heat": 2, "human": 1}, "energy_out": {}, "description": "回收料仍可成形时就地重压，节省全新护衬所需的原料和工时。"},
	"blend_organic_soil": {"name": "调配饼粕种植土", "group": "organic", "input": {"topsoil": 1, "press_cake": 1}, "output": {"organic_soil_mix": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "榨油后保留的饼粕混进普通种植土，转入独立的有机基质货位。"},
	"sample_isotope_reference": {"name": "领用稳定同位素标准样", "group": "isotope", "input": {}, "output": {"oxygen_reference": 1, "carbon_reference": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "external": true, "description": "从封存的标准样柜领用两种已经制备好的示踪料。"},
	"label_process_water": {"name": "配制氧-18 示踪工艺水", "group": "isotope", "input": {"oxygen_reference": 1, "service_water": 1}, "output": {"tracer_water": 1}, "energy_in": {"electric": 1}, "energy_out": {}, "description": "把已标记的标准样混入工艺水，保留氧-18 质量账。"},
	"wash_with_tracer": {"name": "用示踪工艺水洗料", "group": "isotope", "input": {"tracer_water": 1, "salvage_mix": 1}, "output": {"tracer_slurry": 1, "washed_metals": 1}, "energy_in": {"human": 2}, "energy_out": {}, "description": "洗掉混料里的石英，氧-18 随水进入洗料浆。"},
	"recover_tracer_slurry": {"name": "回收示踪洗料水", "group": "isotope", "input": {"tracer_slurry": 1}, "output": {"tracer_water": 1, "silica": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "筛出石英，把含氧-18 的工艺水送回示踪罐。"},
	"audit_isotope_water": {"name": "读取氧-18 回路读数", "group": "isotope", "input": {"tracer_water": 1}, "output": {"tracer_water": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "assay": "water_trace", "description": "记录示踪工艺水的氧-18 占比，取样后归还原罐。"},
	"label_organic_batch": {"name": "配制碳-13 示踪糖化液", "group": "isotope", "input": {"sugar_mash": 1, "carbon_reference": 1}, "output": {"tracer_sugar_mash": 1}, "energy_in": {"electric": 1}, "energy_out": {}, "description": "把已标记标准糖样混入糖化液，沿发酵管线追踪碳。"},
	"ferment_carbon_trace": {"name": "发酵碳-13 示踪批次", "group": "organic", "input": {"tracer_sugar_mash": 1}, "output": {"tracer_lactic_broth": 1}, "energy_in": {"heat": 2}, "energy_out": {}, "min_temperature": 20.0, "max_temperature": 42.0, "description": "游戏发酵窗口为 20–42 °C，原料中的碳-13 随产物进入乳酸液。"},
	"audit_isotope_carbon": {"name": "读取发酵液碳-13 读数", "group": "isotope", "input": {"tracer_lactic_broth": 1}, "output": {"tracer_lactic_broth": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "assay": "carbon_trace", "description": "记录示踪乳酸液的碳-13 占比，取样后归还原罐。"},
	"read_water_blank": {"name": "读取工艺水空白对照", "group": "isotope", "input": {"service_water": 1}, "output": {"service_water": 1}, "energy_in": {"electric": 1}, "energy_out": {}, "assay": "water_blank", "description": "读取普通工艺水对照件，与氧-18 示踪批次并列记录。"},
	"read_carbon_blank": {"name": "读取发酵液空白对照", "group": "isotope", "input": {"lactic_broth": 1}, "output": {"lactic_broth": 1}, "energy_in": {"electric": 1}, "energy_out": {}, "assay": "carbon_blank", "description": "读取普通乳酸液对照件，与碳-13 示踪批次并列记录。"},
	"collect_air": {"name": "进气采集", "group": "gas", "input": {}, "output": {"raw_air": 2}, "energy_in": {"electric": 1}, "energy_out": {}, "external": true, "description": "进气口采集环境空气，氮、氧、氩计入工业物料账。"},
	"separate_air": {"name": "分离空气", "group": "gas", "input": {"raw_air": 1}, "output": {"oxygen_gas": 3, "nitrogen_gas": 3, "inert_air": 1}, "energy_in": {"electric": 3}, "energy_out": {}, "description": "气流进入两道分离工位，氧气、氮气与富氮余气分别入罐。"},
	"separate_argon": {"name": "精分富氮余气", "group": "gas", "input": {"inert_air": 1}, "output": {"nitrogen_gas": 3, "argon_gas": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "回收余气里剩余的氮和氩，腾出分离器的余气罐。"},
	"compress_oxygen": {"name": "压存氧气", "group": "gas", "input": {"oxygen_gas": 2}, "output": {"compressed_oxygen": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "将两份低压氧气转入高压罐，可作为班组呼吸备用。"},
	"release_oxygen": {"name": "放送备用氧气", "group": "gas", "input": {"compressed_oxygen": 1}, "output": {"oxygen_gas": 2}, "energy_in": {}, "energy_out": {}, "description": "经减压阀补充低压总管。高压罐里的气体按原量转出。"},
	"compress_nitrogen": {"name": "压存氮气", "group": "gas", "input": {"nitrogen_gas": 2}, "output": {"compressed_nitrogen": 1}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "将两份低压氮气转入高压罐，为分离器和回风净化腾出空间。"},
	"release_nitrogen": {"name": "放送备用氮气", "group": "gas", "input": {"compressed_nitrogen": 1}, "output": {"nitrogen_gas": 2}, "energy_in": {}, "energy_out": {}, "description": "经减压阀将备用氮气送回低压罐。"},
	"scrub_return_air": {"name": "净化含碳回风", "group": "gas", "input": {"return_air": 1, "service_water": 1}, "output": {"scrubber_solution": 1, "nitrogen_gas": 3}, "energy_in": {"electric": 2}, "energy_out": {}, "description": "游戏吸收塔将二氧化碳送入回收液，并让氮气回到低压气罐。"},
	"regenerate_scrubber": {"name": "再生回风吸收液", "group": "gas", "input": {"scrubber_solution": 1}, "output": {"carbon_dioxide": 7, "service_water": 1}, "energy_in": {"heat": 3}, "energy_out": {}, "description": "放出回风里的二氧化碳并回收工艺水，两路产物需有可用罐容。"},
	"aerate_with_puffer": {"name": "启动河豚助力供氧", "group": "gas", "input": {"raw_air": 1}, "output": {"oxygen_gas": 3, "nitrogen_gas": 3, "inert_air": 1}, "energy_in": {"human": 1}, "energy_out": {}, "description": "河豚活动带动游戏浮子分离泵，从环境气流分出氧气，氮气和余气一并入罐。"},
	"vent_nitrogen": {"name": "室外排放余氮", "group": "gas", "input": {"nitrogen_gas": 6}, "output": {}, "energy_in": {}, "energy_out": {}, "export": true, "description": "从室外总管排出一批多余氮气，腾出气罐。"},
	"vent_inert_air": {"name": "室外排放富氮余气", "group": "gas", "input": {"inert_air": 2}, "output": {}, "energy_in": {}, "energy_out": {}, "export": true, "description": "排掉积存的富氮余气，也会失去其中可回收的氩。"},
	"vent_argon": {"name": "室外排放余氩", "group": "gas", "input": {"argon_gas": 3}, "output": {}, "energy_in": {}, "energy_out": {}, "export": true, "description": "从室外总管清理气罐中多余的氩。"},
	"vent_carbon_dioxide": {"name": "室外排放农工余碳", "group": "gas", "input": {"carbon_dioxide": 7}, "output": {}, "energy_in": {}, "energy_out": {}, "export": true, "description": "把没有其他用途的二氧化碳排往外部总管，腾出集气罐。"},
	"catalog_sample": {"name": "光谱归档", "group": "research", "input": {}, "output": {}, "energy_in": {"electric": 1}, "energy_out": {}, "description": "登记一个仓库内未分析的元素。样本积累可解锁两种光谱分拣工序。"},
}

const ISOTOPE_ELEMENTS := {"13C": "C", "18O": "O"}
const GAS_PARTICLES := {
	"raw_air": {"N₂": 78, "O₂": 21, "Ar": 1},
	"oxygen_gas": {"O₂": 7}, "nitrogen_gas": {"N₂": 13},
	"inert_air": {"N₂": 39, "Ar": 1}, "argon_gas": {"Ar": 1},
	"return_air": {"N₂": 39, "CO₂": 7}, "carbon_dioxide": {"CO₂": 1},
	"compressed_oxygen": {"O₂": 14}, "compressed_nitrogen": {"N₂": 26},
	"steam": {"H₂O": 45},
}
const ISOTOPE_ASSAYS := {
	"water_blank": {"item": "service_water", "isotope": "18O", "label": "工艺水对照"},
	"water_trace": {"item": "tracer_water", "isotope": "18O", "label": "示踪工艺水"},
	"carbon_blank": {"item": "lactic_broth", "isotope": "13C", "label": "发酵液对照"},
	"carbon_trace": {"item": "tracer_lactic_broth", "isotope": "13C", "label": "示踪发酵液"},
}


static func item_name(id: String) -> String:
	if MATERIALS.has(id):
		return MATERIALS[id]["name"]
	var element := Elements.by_symbol(id)
	return element.get("name", id)


static func item_tags(id: String) -> Array:
	if MATERIALS.has(id):
		return MATERIALS[id]["tags"].duplicate()
	var element := Elements.by_symbol(id)
	return element.get("tags", [])


static func formula(id: String) -> Dictionary:
	if MATERIALS.has(id):
		return MATERIALS[id].get("formula", {})
	return {} if Elements.by_symbol(id).is_empty() else {id: 1}


static func salinity_ppt(id: String) -> float:
	if not item_tags(id).has("saline"):
		return 0.0
	var composition := formula(id)
	var water_mass := float(composition["H"]) * 0.5 * 18.015
	var salt_mass := float(composition["Na"]) * 58.44
	return 1000.0 * salt_mass / (water_mass + salt_mass)


static func phase(id: String) -> String:
	var tags := item_tags(id)
	if tags.has("solid"):
		return "solid"
	if tags.has("liquid"):
		return "liquid"
	if tags.has("gas"):
		return "gas"
	return "sample"


static func isotope_fraction(item_id: String, isotope: String) -> float:
	var element: String = ISOTOPE_ELEMENTS.get(isotope, "")
	var composition := formula(item_id)
	var labeled := int(composition.get(isotope, 0))
	var total := labeled + int(composition.get(element, 0))
	return float(labeled) / total if total > 0 else 0.0


static func gas_composition(id: String) -> Dictionary:
	var particles: Dictionary = GAS_PARTICLES.get(id, {})
	var total := 0
	for species: String in particles:
		total += int(particles[species])
	var proportions := {}
	for species: String in particles:
		proportions[species] = float(particles[species]) * 100.0 / total
	return proportions
