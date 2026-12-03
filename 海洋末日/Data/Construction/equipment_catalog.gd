extends RefCounted

const MaterialCatalog = preload("res://Data/Construction/material_catalog.gd")
const IndustryCatalog = preload("res://Data/Industry/industry_catalog.gd")
const REVIVAL_CHAMBER := "revival_chamber"
const POPULATION_CAPACITY := {
	"shelter_small": 2, "shelter_medium": 6, "shelter_large": 12,
	"weather_station": 2, "observatory": 3, "opera_house": 5,
}
const FLOATING_SHELTERS := ["shelter_small", "shelter_medium", "shelter_large"]
const INDUSTRIAL_CONSIGNMENTS := {
	"rolled_iron": {"id": "steel_plate", "amount": 2},
	"fiber_binder": {"id": "sealant", "amount": 2},
}
const GROUPS := {
	"chemistry": "化学与材料",
	"energy": "能源与热工",
	"agriculture": "农业与选种",
	"health": "医疗与生活",
	"aquaculture": "近海养殖和厨房",
	"companions": "动物伙伴",
	"exploration": "远征装备",
	"logistics": "建材加工与仓储",
	"decor": "甲板装饰",
	"residents": "住居与公共设施",
}
const GROUP_OPERATIONS := {
	"chemistry": "industry",
	"energy": "industry",
	"agriculture": "settlement",
	"health": "settlement",
	"aquaculture": "aquaculture",
	"companions": "revival",
	"exploration": "expedition",
	"logistics": "batch",
	"decor": "decor",
	"residents": "population",
}
const RECORDS := {
	"chemistry": """
organic_mill|有机物压榨机|2x2|146|30|press_plant_oil|steel_plate:1,roller:1,ceramic:1|有机化学,油脂
oil_clarifier|工艺油分离器|2x1|116|12|clarify_plant_oil|glass:1,pump_core:1,mesh:1|有机化学,循环分离
fiber_binder_kettle|纤维黏结混炼釜|2x2|192|13|blend_fiber_binder|steel_plate:2,roller:1,ceramic:1|有机化学,造船耗材
fermentation_vat|夹套发酵罐|2x2|181|44|lactic_fermentation|steel_plate:1,heat_media:1,valve:1|有机化学,发酵
biopolymer_press|生物聚合物压片机|2x1|152|32|make_starch_polymer|steel_plate:1,roller:1,heat_media:1|有机化学,回收
isotope_analyzer|同位素示踪分析仪|2x2|211|29|sample_isotope_reference|glass:2,board:1,gauge:1|同位素,示踪
air_separator|空气分离塔|2x2|204|26|separate_air|pump_core:1,pressure_hose:1,steel_plate:1|气体,制氧
gas_compressor|气体压缩泵|2x1|178|22|compress_oxygen|pump_core:1,gauge:1,pressure_hose:1|气体,储存
scrubber|回风洗涤塔|2x2|163|25|scrub_return_air|ceramic:1,pump_core:1,mesh:1|气体,净化
chemical_extractor|矿质营养提取器|2x2|196|28|extract_nutrients|steel_plate:2,pump_core:1,pressure_hose:1|耐腐蚀,压力选择
membrane_lab|膜分离试验台|2x1|108|17|desalination|membrane:1,plastic:2,valve:1|液体分离
vacuum_distiller|低温蒸馏器|2x2|162|20|distillation|glass_tube:2,ceramic:2,pressure_sensor:1|液体分离,热回收
brine_evaporator|盐卤蒸发台|2x1|126|18|recover_salt|heat_media:1,steel_plate:2,ceramic:1|盐回收
cascade_separator|二级盐卤分离机|2x2|173|19|concentrate_brine|pump_core:1,cartridge:1,heat_sink:1|副产物回收
salt_crystallizer|盐晶回收器|1x2|86|13|recover_high_brine|ceramic_bead:2,sorbent:1,ceramic:1|盐回收
solution_mixer|溶液混合机|2x1|81|12|salt_solution|shaft:1,impeller:1,ceramic:1|配液
solution_crystallizer|夹套析晶机|2x1|129|18|crystallize|glass:2,heat_media:1,zinc_sheet:1|回收
potable_polisher|饮用水精滤模块|2x1|85|17|polish_service_water|membrane:2,mesh:1,cable:1|淡水
wash_reclaimer|浆液分选槽|2x2|138|21|filter_wash_slurry|mesh:2,flow_restrictor:1,ceramic_bead:1|闭合回路
sorting_drum|砂砾滚筛|2x1|113|11|screen_grit|steel_wire:2,roller:1,gearbox:1|筛分
ore_washing_pit|湿式矿料洗选台|2x2|162|11|wash_iron_ore|pump_core:1,mesh:2,ceramic:1|矿料,湿选
iron_reduction_furnace|铁精矿冶炼轧制线|3x2|342|12|smelt_iron_concentrate|steel_plate:2,ceramic:2,heat_media:1,roller:1|矿料,冶炼
mill_tailings|矿料尾浆回收槽|2x1|126|10|reclaim_ore_tailings|mesh:2,pump_core:1,membrane:1|矿料,回用
carbon_recovery_cells|工艺气回收机|2x2|187|11|collect_process_carbon|cable:1,ceramic:2,steel_plate:1|气体,碳回收
salvage_wash|工艺洗料槽|2x1|112|16|wash_salvage|pump_core:1,pressure_hose:1,sealant:1|回收
manual_sorter|人工精拣台|1x2|44|9|sort_washed_metals|tray:2,shade_mesh:1,spare_magnet:1|分拣
spectrum_sorter|光谱分拣仪|2x2|147|22|spectral_sort|optics:1,photocell:2,board:1|分析
spectrum_assay|多通道矿样分析仪|2x2|193|23|spectral_assay|optics:2,load_cell:1,board:2|分析
glass_kiln|玻璃成形炉|2x2|218|27|make_glass|ceramic:3,steel_plate:2,insulator:1|热加工
glass_crusher|玻璃细料破碎机|2x1|135|22|crush_glass|cast_iron:2,shaft:1,ball_bearing:1|资源回用
alloy_bench|黄铜试片台|1x2|90|20|brass_alloy|bronze_block:1,heat_media:2,catalyst_rack:1|合金
gypsum_dryer|石膏脱水机|2x1|137|20|gypsum_drying|ceramic:2,heat_sink:1,copper_pipe:2|结合水回收
gypsum_casting_table|坯模浇铸桌|2x1|120|14|gypsum_casting|steel_angle:1,ceramic:2,linear_slide:1|成形
oxidation_cell|耐蚀观察槽|1x2|79|14|iron_oxidation|glass:2,board:1,sample_vial:1|材料实验
rock_mill|矿料细磨机|2x2|205|23|limestone_milling|cast_iron:2,roller_chain:1,tensioner:1|粉磨
carbonation_head|溶气混合头|1x2|92|16|carbonation|coupler:1,pressure_sensor:1,seal_tape:1|液气传质
gas_reclaimer|脱气回收器|2x1|101|19|degassing|copper_pipe:2,check_valve:1,gauge:1|气体回收
element_reader|元素光谱归档台|1x2|104|20|catalog_sample|optics:1,sample_tag:2,photocell:1|元素样品
sample_pump|海水采样泵|1x2|78|15|sample|pump_core:1,hose:1,sample_vial:1|取样
fertilizer_crate_bench|防潮肥料封箱台|2x1|91|15|batch:paper:1,seed_batch:1>sample_tag:3|sealant:1,tray:1,wood:1|标记,农业
sealed_lab_glass|耐盐观察管铸造台|1x2|83|16|batch:glass:2,copper_wire:1>glass_tube:2|ceramic:1,mold_rail:1,glass:1|配件,取样
ceramic_granulator|耐热陶瓷造粒台|2x1|101|16|batch:ceramic:2,sand:1>ceramic_bead:3|mesh:1,roller:1,wood:1|分离,陶瓷
shell_filtration_pack|壳砂滤床装配台|2x1|109|16|batch:shell_grit:2,mesh:1>sorbent:2|soil_tray:1,mesh:1,hinge:1|过滤,壳砂
optics_polisher|光学试片研磨台|1x2|73|18|batch:glass:1,sand:1>optics:1|linear_slide:1,glass_tube:1,steel_plate:1|光学,细磨
wash_cartridge_refill|洗料滤芯再装台|1x2|70|16|batch:ceramic_bead:1,mesh:1>cartridge:2|bracket:1,wood:1,steel_angle:1|滤芯,回用
sample_vial_mold|样品瓶压制台|1x2|77|22|batch:glass:2,sealant:1>sample_vial:3|linear_slide:1,ceramic:1,hinge:1|容器,取样
ore_assay_cradle|金属矿干选工作台|2x2|139|20|batch:ore:3>metal:2,sand:1|mesh:1,spare_magnet:1,steel_angle:1|矿物,干选
obsidian_cutter|黑曜石骨料切碎台|2x1|107|18|batch:obsidian:2>obsidian_aggregate:2|steel_plate:1,roller:1,gear:1|火山岩,骨料
abrasive_media_press|黑曜石磨料压粒台|2x1|102|17|batch:obsidian_aggregate:2,ceramic:1>ceramic_bead:2|mold_rail:1,ceramic:1,shaft:1|磨料,矿物
""",
	"energy": """
hand_power_bench|手摇储能架|1x2|62|12|hand_crank|crank:1,flywheel:1,wood:2|人力源
hand_dynamo|轴功发电机|2x1|97|9|hand_generator|coil:1,magnet:1,shaft:1|机电转换
motor_transmission|电机轴功台|2x1|104|11|electrical_motor|coil:1,terminal:1,clutch:1|机电转换
electric_boiler|电热锅炉|2x2|205|18|boiler|heat_media:1,cable:2,pressure_sensor:1|汽化
steam_turbine|冷凝汽轮机|2x2|230|17|turbine|impeller:2,shaft:1,steam_trap:1|汽电转换
waste_heat_boiler|余热汽包|2x2|185|22|heat_boiler|heat_sink:1,copper_pipe:2,ceramic:1|余热
heat_exchanger|蒸汽换热器|2x1|140|19|steam_heat_recovery|copper_pipe:2,ceramic:1,heat_sink:1|换热
steam_bypass_bank|蒸汽旁路冷凝排|2x1|151|9|steam_bypass|steam_trap:1,copper_pipe:2,valve:2|泄压
sealed_nuclear|封装式核电机组|3x2|390|44|run_sealed_reactor|stainless_sheet:4,insulator:3,heat_sink:2|封装基荷
reactor_coolant_loop|机组冷却循环柜|2x1|158|9|cool_reactor_return|heat_sink:1,copper_pipe:2,pump_core:1|闭式冷却
sealed_module_rack|能源匣封签检修架|2x1|145|10|certify_spent_modules|stainless_sheet:1,cable:1,steel_angle:1|封签检修
reactor_heat_takeoff|机组余热换热站|2x2|182|9|recover_reactor_heat|copper_pipe:2,heat_sink:1,ceramic:1|余热,冷却回水
thermal_storage|蓄热槽|2x1|110|10|heating|heat_media:2,ceramic:1,relay:1|蓄热
radiator_stack|主动散热器|2x1|93|7|cooling|heat_sink:2,thermometer:1,impeller:1|冷却
flash_evaporator|快速汽化器|1x2|102|9|evaporation|copper_pipe:2,thermometer:1,relay:1|汽化
reflux_condenser|回流冷凝器|1x2|113|10|condensation|copper_pipe:2,flow_meter:1,steam_trap:1|冷凝
ice_maker|蓄冷制冰机|2x1|146|12|freezing|ice_pack:2,sensor:1,heat_sink:1|冷藏
ice_melt_drum|融冰回热滚筒|1x2|94|10|melting|ceramic:1,insulator:1,ceramic_bead:1|回热
coil_winder|发电线圈绕线器|2x1|86|12|batch:copper_wire:2,insulator:1>coil:1|gear:1,wood:2,steel_tube:1|发电,机电
induction_parts_rack|电感支座加工台|1x2|85|19|batch:ceramic:2,sealant:1>insulator:2|roller:1,flow_meter:1,mesh:1|绝缘
generator_bus_press|发电母排压接机|2x1|112|16|batch:copper_pipe:1,steel_plate:1>copper_bus:2|shaft:1,servo:1,coil:1|联网
wire_draw_bench|铜线拉丝台|2x1|91|13|batch:copper_pipe:1,ceramic_bead:1>copper_wire:3|roller:2,ceramic:1,gear:1|导体
shielded_cable_winder|屏蔽电缆绕制机|2x1|107|21|batch:copper_wire:2,plastic:1>cable:2|steel_wire:1,roller:1,coil:1|电缆
terminal_block_press|端子台压制机|1x2|83|16|batch:copper_bus:1,insulator:1>terminal:2|clutch:1,steel_plate:1,mold_rail:1|端子
fuse_link_assembly|熔丝组件装配台|1x2|76|16|batch:glass_tube:1,copper_wire:1>fuse:2|ceramic:1,bracket:1,steel_angle:1|配电安全
control_switch_assembly|隔离开关检修架|2x1|96|18|batch:terminal:2,spring:1>switch:1|hinge:1,ceramic:1,tray:1|隔离
bearing_and_shaft|轴功联轴检修台|2x2|142|14|batch:steel_tube:1,bronze_bushing:1>shaft:2|ball_bearing:1,steel_wire:1,wood:2|轴功,检修
flywheel_balance|飞轮动平衡座|2x1|149|24|batch:cast_iron:2,shaft:1>flywheel:1|load_cell:1,linear_slide:1,fastener:1|人力储能
gear_reduction_assembly|减速齿轮配合台|2x1|99|16|batch:gear:2,bronze_bushing:1>gearbox:1|steel_plate:1,roller:1,fastener:1|传动
radiator_fin_press|换热鳍片冲压台|2x1|117|22|batch:aluminum_plate:1,copper_pipe:1>heat_sink:2|linear_slide:1,steel_angle:1,ceramic:2|换热
heat_medium_repacker|蓄热介质封装架|2x2|181|35|batch:ceramic_bead:2,ceramic:1>heat_media:2|steel_plate:1,heat_sink:1,sealant:1|蓄热
condenser_parts_lathe|凝水组件加工台|2x1|119|21|batch:copper_pipe:1,check_valve:1>steam_trap:1|lathe_guard:1,gearbox:1,shaft:1|凝水
ice_container_station|蓄冷盒合模台|2x1|86|16|batch:plastic:1,foam:1>ice_pack:2|pressure_sensor:1,mold_rail:1,wood:1|蓄冷
dynamic_drive_rig|机械离合重绕机|2x1|122|19|batch:gear:1,spring:1>clutch:1|tensioner:1,roller_chain:1,steel_plate:1|传动
spring_load_press|压簧张紧台|1x2|86|13|batch:steel_wire:2,bronze_bushing:1>spring:3|gear:1,fastener:2,hinge:1|控制
stored_cell_assembler|蓄能电芯检修台|2x2|178|27|batch:copper_bus:1,insulator:2,battery:1>cell_pack:1|cable:2,sensor:1,board:1|储能
""",
	"agriculture": """
crop_breeding_station|作物表型选育台|2x1|112|12|farm_select_greens|soil_tray:2,seed_batch:1,sample_tag:1|表型选育
rice_paddy|甲板水稻田|2x2|188|1|farm_rice|soil_bed:2,pressure_hose:1,valve:1|水稻,蓄水灌溉
mushroom_cellar|菌菇棚|2x2|124|1|farm_mushroom|wood:3,marine_canvas:2,mesh:1|菌种,遮光,菌棒
tree_planter|育林浮圃|2x2|208|1|farm_tree|wood:4,soil_bed:2,rope:2,steel_angle:1|苗木,木料,浮式
wheat_breeding_station|谷物分系选育台|2x2|162|15|farm_select_wheat|soil_tray:2,shade_mesh:1,tray:1|表型选育
potato_breeding_station|块茎留种台|2x2|156|14|farm_select_potato|soil_tray:2,cover_cloth:1,tray:1|表型选育
floating_farm|双畦露天农田|4x3|286|24|farm_greens|soil_bed:4,wood_chip:2,soil_tray:2|农田,双畦
greenhouse|通风增氧大棚|4x3|368|28|farm_greens|soil_bed:3,glass:3,steel_tube:3,oxygen_probe:1,coupler:1|大棚,增氧
fertile_bed|肥沃土苗床|2x2|149|14|farm_soil_fertile|soil_bed:2,soil_tray:1,nutrient_pellet:1|多相基质
topsoil_bed|常规土苗床|2x2|98|16|farm_soil_normal|soil_bed:2,wood_chip:1,soil_tray:1|普通基质
fertilizer_doser|矿质肥施放机|2x1|92|10|farm_fertilize|nutrient_pellet:2,tray:1,gauge:1|土壤剂量
seed_rack_wheat|谷物播种框|2x1|104|14|farm_wheat|soil_bed:2,dry_seed:1,sprinkler:1|播种
seed_rack_potato|薯块播种框|2x1|114|14|farm_potato|soil_bed:2,dry_seed:1,cover_cloth:1|播种
seed_rack_greens|叶菜播种框|2x1|101|13|farm_greens|soil_bed:1,dry_seed:1,wick:1|播种
harvest_counter|收获分级台|1x2|77|12|farm_harvest|tray:2,load_cell:1,crate:1|收获
compost_turner|滚筒堆肥器|2x2|161|15|farm_start_compost|steel_tube:1,hinge:1,wood_chip:2|物料回收
compost_doser|堆肥计量箱|1x2|89|13|farm_compost|compost:2,fastener:1,load_cell:1|土壤补充
wheat_line_sower|纯系小麦点播架|1x2|78|13|farm_selected_wheat|seed_batch:1,soil_tray:1,gauge:1|选后播种
selected_potato_planter|选育薯块定距栽植台|2x1|121|21|farm_selected_potato|soil_tray:2,steel_angle:1,soil_bed:1|选后播种
selected_greens_planter|留种叶菜移植台|2x1|105|14|farm_selected_greens|soil_bed:2,tray:1,shade_mesh:1|选后播种
capillary_irrigator|毛细渗灌器|1x2|83|21|farm_water|wick:3,hose:1,ceramic:1|淡水,覆土
raised_bed_drain|高畦排水架|2x2|136|18|farm_drain|pressure_hose:1,coupler:1,soil_tray:1|排水
loam_worktable|壤土调配台|2x1|114|18|batch:soil_bed:2,wood_chip:1>soil_tray:2|metal:1,mesh:2,crate:1|混土
mulch_shredder|苗床覆盖物切碎机|2x1|96|16|batch:wood_chip:2,cloth:1>cover_cloth:1|gearbox:1,roller:1,steel_plate:2|保温,纤维
seed_packet_press|种批防潮封装台|1x2|78|17|batch:dry_seed:2,paper:1>seed_batch:2|sealant:1,tray:1,glass:1|封装
coco_wick_loom|苗床渗灌芯编织机|1x2|79|12|batch:fiber:2,thread:1>wick:2|roller:1,cloth:1,wood:2|节水
potting_tray_press|育苗盘成形机|2x1|135|19|batch:plastic:2,rubber:1>soil_tray:2|mold_rail:1,fastener:1,steel_angle:1|育苗
sprinkler_head_assembly|细雾灌溉喷头台|1x2|88|14|batch:copper_pipe:1,flow_restrictor:1>sprinkler:2|bracket:1,valve:1,steel_wire:1|小流量
soil_mesh_loom|苗床遮阳网编机|1x2|73|17|batch:thread:2,plastic:1>shade_mesh:1|roller:1,wood:1,shaft:1|光照
agricultural_test_tray|种子标签与样盘工作台|1x2|65|10|batch:paper:1,plastic:1>sample_tag:2,tray:1|mesh:1,glass:1,sensor:1|记录
leaf_composter|叶面覆盖堆肥层|2x2|144|31|batch:wood_chip:2,shell_grit:1>compost:1|soil_tray:1,soil_bed:1,ceramic:2|基质
soil_sieve|种植基质筛|2x1|101|19|batch:soil_bed:1,mesh:1>nutrient_pellet:2|shade_mesh:1,ceramic_bead:1,gear:1|基质
windbreak_loom|苗床防风织衬机|1x2|95|20|batch:marine_canvas:1,tide_net:1>cover_cloth:2|steel_wire:1,wood:2,roller:1|防风
dry_seed_sorter|籽粒干式分级机|1x2|86|22|batch:seed_batch:2,absorbent:1>dry_seed:3|mesh:2,load_cell:1,hinge:1|分选
peat_tray_blender|基质容器搅拌台|2x1|114|15|batch:compost:1,shell_grit:1>soil_bed:1|roller:1,wood:2,soil_tray:2|配土
humidity_probe_rack|湿度探头检修台|1x2|83|19|batch:board:1,copper_wire:1>humidity_probe:1|glass:1,cable:1,thermometer:1|观测
study_seed_storage|留种隔仓架|2x1|107|14|batch:crate:1,absorbent:1>dry_seed:2|shelf_rail:1,soil_tray:1,load_cell:1|干燥,储备
""",
	"health": """
first_aid_post|包扎护理台|2x1|74|14|medical_bandage|cloth:1,med_case:1,tray:1|包扎
irritation_station|清洁护理台|2x1|87|19|medical_antiseptic|med_case:1,sample_vial:1,clean_wrap:1|护理
clinic_splint_rack|固定护理架|2x1|105|14|medical_splint|linear_slide:1,clean_wrap:1,fastener:1|固定
blanket_room|保温护理舱|2x2|128|17|medical_blanket|cold_liner:2,cover_cloth:2,wood:2|保温
crew_bunk|班组休息舱|2x2|142|21|medical_rest|cold_liner:1,cloth:2,wood:2|恢复
supply_packer|洁净包扎用品台|1x2|83|12|medical_pack|sterile_tray:1,clean_wrap:2,absorbent:1|耗材加工
textile_reclaimer|医疗布料整理台|1x2|85|22|medical_reclaim_cloth|thread:1,cloth:2,roller:1|耗材回用
splint_repair_table|夹板检修桌|2x1|105|18|medical_repair_splint|steel_angle:1,fastener:2,sterile_tray:1|维修
blanket_service|保温毯整理机|2x1|107|15|medical_prepare_wrap|cloth:2,cold_liner:1,roller:1|回用
saline_shelf|补液护理架|1x2|89|18|medical_saline|med_case:1,absorbent:1,glass:1|补液
water_break_station|班组补饮台|1x2|79|13|medical_drink|glass:1,med_case:1,wood:2|饮水
field_cleaning_cabinet|护理工具晾架|1x2|101|18|batch:sterile_tray:1,seal_tape:1>clean_wrap:2|shelf_rail:1,steel_wire:1,mesh:1|清洁
clean_wrap_press|洁净包裹压制台|1x2|80|17|batch:cloth:2,absorbent:1>clean_wrap:2|roller:1,plastic:1,metal:2|包裹
splint_frame_bench|固定支具配件台|2x1|104|16|batch:steel_angle:1,shock_pad:1>sterile_tray:2|linear_slide:1,load_cell:1,wood:1|固定架
med_case_mold|补给外壳合模台|2x2|147|23|batch:plastic:2,gasket:1>med_case:2|mold_rail:1,pressure_sensor:1,steel_plate:1|收纳
medical_glass_tray|调配观察皿成型台|1x2|77|17|batch:glass:2,sealant:1>sample_vial:2|ceramic:1,tray:1,glass_tube:1|器皿
thread_rack|缝线束卷绕台|1x2|81|15|batch:fiber:2,rope:1>thread:3|roller:1,shaft:1,wood:2|纤维
insulation_liner_press|保温衬层成形机|2x1|115|18|batch:cloth:2,foam:1>cold_liner:2|roller:1,wood:1,thermometer:1|保温
cover_cloth_table|保温布缝合桌|1x2|78|13|batch:cloth:2,thread:1>cover_cloth:2|wood:1,hinge:1,steel_tube:1|纺织
rest_bunk_padding|班组床垫衬层台|2x1|111|24|batch:foam:1,cold_liner:1>shock_pad:1|tray:1,steel_angle:1,rope:1|恢复
cot_support_press|护理床支架压制台|2x1|106|16|batch:steel_angle:1,rubber:1>bracket:2|clutch:1,shaft:1,steel_plate:1|护理架
wound_stock_bin|伤口护理备料柜|1x2|82|18|batch:cloth:1,cold_liner:1>absorbent:2|med_case:1,steel_grating:1,absorbent:1|仓储
medical_hardware_case|器械防锈盒装配架|1x2|92|17|batch:stainless_sheet:1,sealant:1>sterile_tray:2|metal:1,steel_wire:1,copper_pipe:1|收纳
measurement_scope|样品外观检测台|2x1|107|16|batch:optics:1,copper_wire:1>photocell:1|glass:1,terminal:1,board:1|仪器
label_printer|器械护理标签机|1x2|68|10|batch:paper:1,sealant:1>label_stock:4|roller:1,glass:1,shaft:1|归档
medicine_rack_repair|柜门合页整修台|1x2|79|13|batch:fastener:1,metal:1>hinge:2|crate:1,mesh:1,wood:1|检修
cot_rail_bender|护理床栏杆弯制台|2x1|120|18|batch:steel_tube:2,fastener:1>steel_angle:2|clutch:1,roller:1,hinge:1|结构
paper_stock_cutter|护理记录纸裁台|1x2|66|13|batch:wood_chip:2,cloth:1>paper:3|metal:1,steel_wire:1,shaft:1|记录
treatment_container_rack|医疗物流盘架|1x2|98|12|batch:plastic:1,steel_plate:1>tray:2|shelf_rail:1,hinge:1,wood:1|物流
wash_roll_reclaimer|冷敷衬料整理台|2x1|105|19|batch:cold_liner:1,cover_cloth:1>cloth:2|steel_plate:1,mesh:1,impeller:1|清洁,回用
hood_assembly|护理台隔离帘工位|2x1|96|22|batch:marine_canvas:1,clean_wrap:1>cold_liner:2|thread:2,linear_slide:1,steel_angle:1|遮挡,保温
""",
	"aquaculture": """
fish_pen|半开放养鱼围栏|2x2|134|18|fish_pen|mesh:2,tide_net:1,feed_bag:1|水域,投喂
shrimp_pen|浅水对虾养殖池|2x2|150|20|shrimp_pen|mesh:1,aerator:1,shell_grit:1|水域,底质
seaweed_rack|海藻培植架|2x1|99|18|seaweed_rack|rope:2,tide_net:1,shade_mesh:1|水域,藻体
eel_generator|电鳗发动机|2x2|181|21|eel_tank|mesh:1,coil:1,magnet:1,ceramic:1|水域,发电
galley|海工厨房|2x2|140|15|galley|steel_plate:1,ceramic:1,tray:2,wood:1|配餐,加工
crew_canteen|船员食堂|2x2|158|1|canteen|wood:4,glass:2,tray:2,ceramic:2|熟食暂存,配餐
fishing_raft|潮汐钓鱼台|2x1|87|20|fishing_raft|rope:2,tide_net:1,mesh:1|捕捞
shore_cast_net|绞盘围网|2x2|128|24|shore_cast_net|rope:2,mesh:1,tide_net:1|捕捞,围网
shellfish_trap|舷外诱捕笼|2x1|92|20|shellfish_trap|mesh:2,rope:1,steel_plate:1|捕捞,诱捕
puffer_oxygenator|河豚制氧机|2x2|165|27|puffer_oxygenator|glass:1,pump_core:1,mesh:1|生物设备,气体
shark_mixer|鲨鱼搅拌机|3x2|212|31|shark_mixer|steel_plate:2,mesh:1,ceramic:1|生物设备,混合
mantis_hammer|皮皮虾锤机|2x1|117|20|mantis_hammer|steel_plate:1,glass:1,coil:1|生物设备,碎解
urchin_brush|海胆刷筛机|2x2|138|24|urchin_brush|mesh:2,steel_plate:1,ceramic:1|生物设备,分离
pelican_sorter|鹈鹕拣料机|2x1|106|22|pelican_sorter|tray:2,hinge:1,rope:1|生物设备,分拣
conch_pump|海螺取水泵|2x1|114|23|conch_pump|pump_core:1,pressure_hose:1,ceramic:1|生物设备,取水
intake_screen_mending|养殖进水网补台|1x2|83|15|batch:fiber:2,steel_wire:1>mesh:2|gear:1,wood:2,roller:1|筛水
seed_net_loom|育苗软网编机|1x2|90|17|batch:mesh:1,rope:1>tide_net:2|roller:1,shaft:1,tensioner:1|网围
oyster_tray_assembly|贝类育苗托盘架|2x1|108|18|batch:plastic:2,shell_grit:1>tray:2|mesh:1,ceramic_bead:1,shelf_rail:1|育苗
shell_grit_grinder|贝壳磨料台|2x1|106|19|batch:ceramic_bead:1,sand:2>shell_grit:2|shaft:1,crank:1,wood:1|底质
net_float_service|网口浮环配重台|2x1|119|15|batch:float_shell:1,foam:1>float_kit:1|rope:1,hinge:1,anchor_eye:1|网箱
tide_line_press|潮流标线工位|1x2|77|14|batch:steel_wire:1,rope:1>anchor_eye:2|mold_rail:1,steel_grating:1,wood:1|锚固
salinity_probe_repair|虾池盐度探头台|1x2|84|18|batch:board:1,glass_tube:1>salinity_probe:1|cable:1,pressure_sensor:1,glass:1|水质
oxygen_sensor_service|围栏溶氧探头台|1x2|87|19|batch:photocell:1,glass_tube:1>oxygen_probe:1|coupler:1,terminal:1,shelf_rail:1|水质
aerator_head_maker|曝气头封装架|1x2|90|13|batch:ceramic_bead:2,plastic:1>aerator:2|feed_bag:1,mesh:1,fastener:1|曝气
seaweed_line_station|海藻挂绳分线架|2x1|100|13|batch:rope:1,fiber:2>tide_net:1,thread:1|cable:1,roller:1,wood:1|挂苗
mesh_cleaner|围栏网清洁机|2x1|93|18|batch:tide_net:1,sorbent:1>mesh:2|pump_core:1,flow_restrictor:1,ceramic:1|维护
hatchery_cloth_loom|水产保温布编织台|1x2|87|20|batch:fiber:2,cloth:1>marine_canvas:1|roller:1,rope:1,cartridge:1|保温
fish_chill_case|渔获蓄冷盒工位|1x2|86|21|batch:ice_pack:1,sealant:1>cold_liner:2|heat_sink:1,cloth:1,crate:1|冷藏
fish_stock_crating|活体物流箱成形架|2x1|97|15|batch:crate:1,gasket:1>feed_bag:2|tide_net:1,plastic:1,steel_plate:1|转运
bait_pellet_doser|鱼饵分装器|1x2|82|15|batch:feed:1,grain_flour:1>bait:3|ceramic:1,load_cell:1,clutch:1|捕捞
aquafeed_press|沉降饲料压粒器|2x2|162|23|batch:grain_flour:2,nutrient_pellet:1>feed:3|roller:2,gearbox:1,ceramic:1|投喂
feed_liner_bench|饲料袋衬料台|2x1|110|18|batch:cloth:1,sealant:1>feed_bag:2|steel_angle:1,wood:2,plastic:1|备料
kitchen_mill|海工厨房磨粉台|2x1|90|17|batch:dry_seed:2,ceramic_bead:1>grain_flour:2|roller:1,shaft:1,steel_angle:1|加工
thermal_rations_shelf|浮式干粮盒装台|1x2|87|28|batch:grain_flour:2,glass:1>dried_ration:2|heat_media:1,ceramic:1,cloth:1|备餐
smoked_stock_pack|船员口粮防潮台|2x1|118|24|batch:dried_ration:2,cover_cloth:1>clean_wrap:3|steel_angle:1,mesh:1,shaft:1|存储
prep_boats_cutting|食品分格架|1x2|93|16|batch:wood:1,steel_plate:1>tray:2|metal:1,wood:1,hinge:1|备餐
bivalve_mesh_repair|贝类盘网维修台|1x2|100|18|batch:mesh:1,plastic:1>seal_tape:2|roller:1,tray:1,tensioner:1|回用
aqua_pump_impeller|养殖增氧叶轮台|2x1|115|15|batch:steel_tube:1,plastic:1>impeller:2|gear:1,wood:1,coupler:1|增氧
buoy_hook_repair|水产挂钩维修台|1x2|92|14|batch:steel_wire:2,fastener:1>chain:2|tray:1,steel_plate:1,hinge:1|锚定
eel_support_coil_bench|养殖电气线圈维护台|2x1|108|22|batch:copper_wire:2,insulator:2>coil:2|magnet:1,ceramic:1,plastic:1|电鳗
eel_electrode_partition|电鳗发动机绝缘隔格工位|2x1|117|23|batch:plastic:2,ceramic:1>insulator:2|coil:1,copper_bus:1,ceramic:1|绝缘
""",
	"companions": """
revival_chamber|古生物复育舱|2x2|188|1|revival_chamber|steel_plate:2,glass:1,cable:1|南极档案,复育,伙伴
""",
	"logistics": """
saw_bench|船用木料台|2x1|88|14|wood_chip:2>wood:1|crank:1,wood:2,steel_plate:1|木工
fiber_twister|纤维编绳机|2x1|108|14|fiber:2>rope:1|flywheel:1,wood:2,steel_wire:1|纺织
canvas_finisher|帆布压合机|2x2|145|23|cloth:2,sealant:1>marine_canvas:1|roller:2,gasket:1,steel_plate:1|纺织
grating_press|格栅成形机|2x2|168|23|steel_angle:1,steel_wire:1>steel_grating:1|gearbox:1,tensioner:1,steel_plate:2|建材
metal_cutter|板金剪切台|2x1|103|12|metal:2>steel_plate:1|steel_tube:1,fastener:1,roller:1|建材
hinge_press|活页组合台|1x2|84|16|steel_plate:1,fastener:1>hinge:2|linear_slide:1,steel_angle:1,wood:1|五金
coupler_press|接驳件压配台|2x1|121|16|steel_tube:1,rubber:1>coupler:2|steel_plate:2,crank:1,bracket:1|管路
hose_weaver|软管编带机|2x1|94|13|rubber:2,steel_wire:1>pressure_hose:1|belt:1,roller:1,shaft:1|管路
float_assembly|舷侧浮具装配架|2x2|148|21|float_shell:1,foam:1,sealant:1>float_kit:1|hinge:1,anchor_eye:1,steel_angle:1|浮力
filter_cartridge_assembly|快换滤筒装配架|1x2|72|20|cartridge:1,sorbent:1,mesh:1>membrane:1|mesh:1,gauge:1,wood:2|过滤
sensor_assembly|环境探头装配架|1x2|73|23|board:1,glass_tube:1>oxygen_probe:1,humidity_probe:1|ph_probe:1,pressure_sensor:1,terminal:1|传感
belt_winder|传动带重绕台|1x2|93|18|plastic:1,thread:1>belt:1|roller:1,tensioner:1,steel_tube:1|机械
bearing_grinder|轴套成形台|2x1|96|21|bronze_block:1,sand:1>bronze_bushing:2|cast_iron:1,ball_bearing:1,steel_wire:1|机械
stainless_rack|零件装箱架|2x1|81|13|wood:2,steel_angle:1>crate:2|metal:1,shelf_rail:1,steel_grating:1|仓储
seed_dryer|种子低温干藏柜|1x2|79|25|seed_batch:2,cold_liner:1>dry_seed:3|timer:1,thermometer:1,shelf_rail:1|种子储备
feed_mixer|饲料分装器|2x1|96|27|grain_flour:1,shell_grit:1>feed:2|pump_core:1,impeller:1,crate:1|近海生产
rations_packer|口粮干制包装间|2x2|130|24|grain_flour:2,clean_wrap:1>dried_ration:2|heat_sink:1,cloth:1,metal:3|厨房
sample_rack|封口样品归档架|1x2|70|17|sample_vial:1,paper:1>sample_tag:2|glass:1,shelf_rail:1,load_cell:1|归档
automation_parts|自动化零件压接台|1x2|101|18|copper_wire:1,board:1,terminal:1>relay:1,timer:1|switch:1,fuse:1,cable:1|控制
battery_service|储能模块检修台|2x1|131|22|cell_pack:1,insulator:1>battery:1|load_cell:1,copper_bus:1,fuse:1|储能
pipe_rolling_bench|海工圆管滚制台|2x1|120|16|steel_plate:1,steel_wire:1>steel_tube:2|roller:2,shaft:1,cast_iron:1|管路
steel_angle_bender|角钢折弯台|2x1|112|15|steel_plate:1,fastener:1>steel_angle:2|shaft:1,gearbox:1,metal:1|承重
sheet_polymer_press|耐腐板材压机|2x1|127|16|plastic:2,foam:1>hdpe:2|roller:2,pressure_sensor:1,tray:1|板材
shock_pad_press|设备缓冲垫压机|1x2|77|15|rubber:2,cloth:1>shock_pad:2|pressure_sensor:1,mold_rail:1,wood:1|支撑
snap_latch_bench|格栅卡扣成形台|1x2|81|17|steel_wire:2,fastener:1>grating_clip:3|hinge:1,roller:1,steel_plate:1|固定
pressure_seal_bench|管路密封条工作台|1x2|84|18|rubber:1,seal_tape:1>gasket:2|steel_angle:1,linear_slide:1,tray:1|接驳
elbow_valve_shop|低压阀件组合台|2x1|121|20|steel_tube:1,gasket:1>valve:2|cast_iron:1,hinge:1,steel_plate:1|关断
nonreturn_insert|止回组件加工台|1x2|99|21|valve:1,spring:1>check_valve:1|ceramic:1,linear_slide:1,steel_wire:1|止回
float_shell_molder|浮筒壳合模架|2x2|173|22|hdpe:2,sealant:1>float_shell:2|mold_rail:1,steel_plate:2,roller:1|浮力
anchor_chain_bench|锚链节压配台|2x1|114|16|steel_wire:2,steel_angle:1>chain:2|clutch:1,shaft:1,cast_iron:1|锚固
insulated_coupler_latch|快卸接头检修台|1x2|87|18|coupler:1,gasket:2>seal_tape:2|hinge:1,metal:1,steel_tube:1|快卸
ceramic_nozzle_bench|流量限制件加工台|1x2|77|14|ceramic:1,copper_pipe:1>flow_restrictor:2|pressure_sensor:1,glass:1,linear_slide:1|流量
wood_flake_mill|回收木料切屑台|2x1|90|12|wood:2>wood_chip:3|gear:1,mesh:1,metal:1|木工,余料
""",
	"exploration": """
expedition_dock|远征起降码头|2x2|137|1|expedition_dock|wood:3,rope:2,steel_angle:1|远征,出航和返港
trade_port|贸易转运栈桥|2x2|165|1|trade_market|wood:3,crate:2,steel_angle:1|贸易,转运
survey_boat|浅海勘察艇|1x2|124|1|survey_boat|wood:3,plastic:2,marine_canvas:1|远征,一级艇,沉船和浅滩
dive_rig|水下作业供气架|1x2|132|1|dive_rig|pressure_hose:1,pump_core:1,gauge:1|远征,浅水下潜
survey_cutter|海岭测绘艇|2x3|322|1|survey_cutter|steel_plate:3,pump_core:1,shaft:1,cable:1|远征,二级艇,外海海岭
polymer_recovery_bench|水下回收塑料压制台|2x1|132|13|batch:city_plastic:2,gasket:1>sub_pressure_seal:2|steel_plate:1,roller:1,ceramic:1|远征,回收,潜航密封
survey_submarine|深潜勘察器|2x3|484|1|survey_submarine|sub_pressure_seal:2,stainless_sheet:2,optics:1,pressure_hose:1,cable:2|远征,深水下潜
""",
	"decor": """
wind_flag|风向旗|1x1|16|1|wind_flag|wood:1,cloth:1,rope:1|装饰,航海
deck_bench|甲板长凳|1x1|34|1|deck_bench|wood:2,steel_angle:1|装饰,休息
channel_light|航路灯|1x1|27|1|channel_light|glass:1,cable:1|装饰,航海
""",
	"residents": """
shelter_small|小型避难所|2x1|112|1|housing|wood:2,rope:1,plastic:1|浮式,住房
shelter_medium|中型避难所|2x2|286|1|housing|wood:6,marine_canvas:2,glass:2,steel_plate:2|浮式,住房
shelter_large|大型避难所|3x2|488|1|housing|wood:9,steel_plate:6,glass:4,cable:2,foam:4|浮式,住房
weather_station|气象站|2x2|156|1|civic|steel_tube:2,thermometer:1,sensor:1,board:1|公共设施,天气
observatory|天文台|2x2|268|1|civic|steel_plate:3,optics:2,glass:2,servo:1|公共设施,观测
opera_house|歌剧院|3x2|452|1|civic|wood:8,steel_plate:5,cloth:4,glass:3,board:2|公共设施,演出
""",
}

static var _entries: Dictionary = {}

const EQUIPMENT_NOTES := {
	"eel_generator": "这台机器的值班员会游泳。先安置电鳗，养到健康成体，再合上并网闸。",
	"puffer_oxygenator": "氧气表要看读数，河豚只看心情。照料在位后，气体送进船上的氧气总线。",
	"rice_paddy": "咸水稻先放回故事书。接到淡水罐，留出饮水配额，再开进水阀。",
	"mushroom_cellar": "给菌丝一份木屑，给锅里一把平菇。棚内全天长菇，用淡水补湿。",
	"tree_planter": "捞木头看运气，种木头看天气。幼苗需淡水和沃土，成材后可收木料与新苗。",
	"crop_breeding_station": "两只盆各写一张名牌。栽下样本，照料并比较表型，最后从胜出的盆里留种。",
	"greenhouse": "天窗可以帮忙，气瓶也可以。低温时检查保温和大棚进气，再播下这班的种子。",
	"floating_farm": "海上也能有两畦地。分别栽种和照料，暴雨后先摸土、再决定要不要浇水。",
	"fishing_raft": "竿尖弯下去才轮到你。抛竿、看漂、收线，随后在分拣槽决定渔获去处。",
	"galley": "今天什么鱼上桌，由你上一网决定。把成熟渔获与粮菜从仓里领出，再用热量烹调。",
	"crew_canteen": "长桌上可以抢座，配餐窗口得排队。查熟食存量，端一盘饭给值班船员。",
	"expedition_dock": "海鸥免票，测绘艇要验装。船坞提供出航、回收、卸货和据点迁航入口。",
	"trade_port": "运单别拿去垫货，交货时要用。启用区域现货、订单和分批交付。",
	"revival_chamber": "这只用鱼箱接不住。备好对应谱系档案、保温内衬、淡水、谷物与稳定船电。",
	"sealed_nuclear": "先看回水温度，再看发了多少电。为循环冷却介质与储能留出空间。",
	"air_separator": "风能进来，瓶子得对。空气分流后把氧气、氮气和副产气送往各自的缓冲位。",
	"ore_washing_pit": "你捞到的是矿，加了一袋盐。湿式洗选去掉夹杂，把精矿留给炉线。",
	"wind_flag": "帆布长旗挂在耐蚀桅杆上，可作为甲板的航海标记。",
	"deck_bench": "带排水缝的木质长凳，给露天甲板留一处坐席。",
	"channel_light": "带防浪罩的琥珀航灯，用来标记舷边或常走的通道。",
	"shelter_small": "这只救生舱有两张吊床。舷侧就位后，留意电台的投靠广播。",
	"shelter_medium": "蓝顶联排一共六张床。筒舱之间有带雨檐的连廊，夜里串门也不用踩水。",
	"shelter_large": "十二张床，楼上楼下。底舱水密，上层阳台可以晾全船的袜子。",
	"weather_station": "报潮、报风、记气压。有人愿意搬来，只为洗好的衣服赶在暴雨前收回来。",
	"observatory": "圆顶里留着一架寻星镜。海面没了路牌，夜班居民就拿星星认路。",
	"opera_house": "木槌打过铆钉，也能敲上鼓。帐顶下有舞台与席位，让漂泊的人有地方聚一聚。",
}


static func equipment() -> Dictionary:
	if _entries.is_empty():
		_load()
	return _entries


static func materials() -> Dictionary:
	return MaterialCatalog.materials()


static func get_equipment(id: String) -> Dictionary:
	return equipment().get(id, {})


static func _load() -> void:
	for category: String in RECORDS:
		for row in String(RECORDS[category]).strip_edges().split("\n"):
			var fields := row.split("|")
			var dims := fields[2].split("x")
			var footprint := Vector2i(int(dims[0]), int(dims[1]))
			var recipe := _amounts(fields[6])
			recipe["metal"] = maxi(1, footprint.x)
			recipe["fastener"] = int(recipe.get("fastener", 0)) + 1
			var floating_cost := {
				"float_kit": footprint.x,
				"rope": footprint.y,
				"coupler": 1,
				"wood": footprint.x + footprint.y,
			}
			var operation := {
				"kind": "batch" if fields[5].begins_with("batch:") else GROUP_OPERATIONS[category],
				"action": fields[5],
				"interval_ticks": maxi(1, int(fields[4])),
				"worker_count": 1,
				"input": {},
				"output": {},
				"power": 0,
			}
			if operation["kind"] == "batch":
				var batches := fields[5].trim_prefix("batch:").split(">")
				operation["action"] = fields[0] + "_cycle"
				operation["input"] = _amounts(batches[0])
				operation["output"] = _amounts(batches[1])
				operation["power"] = 2 if category in ["chemistry", "energy"] else (1 if footprint.x * footprint.y > 2 else 0)
			elif operation["kind"] == "industry":
				var industry_recipe: Dictionary = IndustryCatalog.RECIPES.get(operation["action"], {})
				operation["input"] = industry_recipe.get("input", {})
				operation["output"] = industry_recipe.get("output", {})
				operation["energy_in"] = industry_recipe.get("energy_in", {})
				operation["energy_out"] = industry_recipe.get("energy_out", {})
			var tags := Array(fields[7].split(","))
			tags.push_front(category)
			_entries[fields[0]] = {
				"id": fields[0], "name": fields[1], "category": category, "footprint": footprint,
				"mass_kg": int(fields[3]), "cost": recipe, "float_cost": floating_cost,
				"operation": operation, "tags": tags, "visual": category,
				"description": _description(fields[0], fields[1], tags.slice(1), operation),
				"mounts": ["deck", "floating"],
			}
	var chamber: Dictionary = _entries[REVIVAL_CHAMBER]
	chamber["deck_only"] = true
	chamber["mounts"] = ["deck"]
	chamber["single_instance"] = true
	chamber["float_cost"] = {}
	for gear_id: String in ["expedition_dock", "survey_boat", "dive_rig", "survey_cutter", "survey_submarine"]:
		_entries[gear_id]["single_instance"] = true
	_entries["trade_port"]["operation"]["kind"] = "trade"
	_entries["trade_port"]["single_instance"] = true
	_entries["rice_paddy"]["deck_only"] = true
	_entries["rice_paddy"]["mounts"] = ["deck"]
	_entries["rice_paddy"]["float_cost"] = {}
	for id: String in POPULATION_CAPACITY:
		var site: Dictionary = _entries[id]
		var is_shelter := id in FLOATING_SHELTERS
		site["population_capacity"] = POPULATION_CAPACITY[id]
		site["population_housing"] = is_shelter
		site["operation"]["worker_count"] = 0
		if is_shelter:
			site["floating_only"] = true
			site["mounts"] = ["floating"]
	# Salvaged drums and rope are sufficient for the first emergency berth.
	_entries["shelter_small"]["float_cost"] = {"float_shell": 1, "foam": 2, "rope": 1}
	_entries["tree_planter"]["floating_only"] = true
	_entries["tree_planter"]["mounts"] = ["floating"]


static func _description(id: String, caption: String, tags: Array, operation: Dictionary) -> String:
	if EQUIPMENT_NOTES.has(id):
		return EQUIPMENT_NOTES[id]
	var use := "、".join(PackedStringArray(tags))
	var feed: Dictionary = operation["input"]
	var output: Dictionary = operation["output"]
	if not feed.is_empty() and not output.is_empty():
		return "本班交接写清楚。%s以%s作进料，产物%s。用途是%s。" % [caption, _stock_description(feed), _stock_description(output), use]
	return "%s负责%s。把本班的材料和动力备齐，临开工再到设备面板确认。" % [caption, use]


static func _stock_description(stock: Dictionary) -> String:
	var names := PackedStringArray()
	for id: String in stock:
		var name_text := MaterialCatalog.name_for(id)
		if name_text == id:
			name_text = IndustryCatalog.item_name(id)
		names.append("%s ×%d" % [name_text, stock[id]])
	return "、".join(names)


static func _amounts(raw: String) -> Dictionary:
	var recipe := {}
	for token in raw.split(","):
		var split := token.strip_edges().split(":")
		recipe[split[0].strip_edges()] = int(split[1])
	return recipe
