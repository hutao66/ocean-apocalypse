extends Node3D

const Catalog := preload("res://Data/Construction/equipment_catalog.gd")
const Aqua := preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const Industry := preload("res://Simulation/Industry/industry_simulation.gd")
const Weather := preload("res://Simulation/Weather/weather_simulation.gd")
const Mooring := preload("res://Scenes/Platform/invisible_mooring.gd")
const Geometry := preload("res://Scenes/Platform/platform_visuals.gd")
const ServiceNetwork := preload("res://Scenes/Platform/service_network.gd")
const EquipmentVisual := preload("res://Scenes/Construction/installed_equipment_visual.gd")
const RodFishing := preload("res://Scenes/Fishing/rod_fishing_panel.gd")
const ExpeditionPanel := preload("res://Scenes/Exploration/expedition_panel.gd")
const AnimalCatalog := preload("res://Data/Aquaculture/animal_industry_catalog.gd")
const BreedingPlanters := preload("res://Scenes/Interface/breeding_planters.gd")
const AnchorDetail := preload("res://Scenes/Platform/anchor_detail.gd")
const FarmVisual := preload("res://Scenes/Construction/farm_visual.gd")
const LocalExpedition := preload("res://Scenes/Exploration/Local/local_expedition_view.gd")
const CompanionGallery := preload("res://Scenes/Construction/companion_gallery.gd")
const AquacultureWorktop := preload("res://Scenes/Interface/aquaculture_worktop.gd")
const FarmWorktop := preload("res://Scenes/Interface/farm_worktop.gd")
const RevivalWorktop := preload("res://Scenes/Interface/revival_worktop.gd")
const RevivalLocker := preload("res://Simulation/Companions/revival_locker.gd")
const OperatorWorktop := preload("res://Scenes/Interface/operator_worktop.gd")
const ShipUI := preload("res://Scenes/Interface/ship_ui.gd")
const MaterialCatalog := preload("res://Data/Construction/material_catalog.gd")
const Settlement := preload("res://Simulation/Settlement/settlement_simulation.gd")
const FieldCollection := preload("res://Simulation/Settlement/field_collection.gd")
const Readiness := preload("res://Simulation/Exploration/expedition_readiness.gd")
const RouteHandbook := preload("res://Scenes/Onboarding/route_handbook.gd")
const TradeSimulation := preload("res://Simulation/Trade/trade_simulation.gd")
const TradePanel := preload("res://Scenes/Trade/trade_panel.gd")
const RadioContacts := preload("res://Scenes/Residents/radio_contacts.gd")
const Canteen := preload("res://Scenes/Storage/canteen_panel.gd")
const EquipmentReview := preload("res://Scenes/Interface/equipment_review.gd")
const WorldDispatch := preload("res://Scenes/Exploration/world_dispatch.gd")
const CARE_MATERIAL_NAMES := {
	"cloth": "纤维布", "plant_scraps": "植物残料", "worn_splint": "用过的夹板", "used_blanket": "用过的保温毯",
	"bandage": "绷带", "splint": "夹板", "blanket": "保温毯",
}
const LAB_ORDERS := {
	"chemical_extractor": ["collect_nutrient_silt", "extract_nutrients", "concentrate_brine", "recover_high_brine", "recover_salt", "filter_wash_slurry", "blend_fertile_soil", "prepare_topsoil"],
	"organic_mill": ["recover_organic_supplies", "press_plant_oil", "mash_starch"],
	"fermentation_vat": ["lactic_fermentation", "neutralize_lactic", "ferment_carbon_trace"],
	"biopolymer_press": ["make_starch_polymer", "recover_starch_polymer", "remold_starch_polymer", "blend_organic_soil"],
	"isotope_analyzer": ["sample_isotope_reference", "label_process_water", "wash_with_tracer", "recover_tracer_slurry", "audit_isotope_water", "label_organic_batch", "audit_isotope_carbon", "read_water_blank", "read_carbon_blank"],
	"air_separator": ["collect_air", "separate_air", "separate_argon"],
	"gas_compressor": ["compress_oxygen", "release_oxygen", "compress_nitrogen", "release_nitrogen", "vent_nitrogen", "vent_inert_air", "vent_argon", "vent_carbon_dioxide"],
	"scrubber": ["scrub_return_air", "regenerate_scrubber", "carbonate_process_water", "strip_process_water"],
	"reactor_coolant_loop": ["make_reactor_coolant", "cool_reactor_return"],
}
const INDUSTRIAL_STOCK_ACTIONS := {
	"iron_reduction_furnace": ["板坯入建材仓", "stock_products:rolled_iron"],
	"fiber_binder_kettle": ["黏结坯入建材仓", "stock_products:fiber_binder"],
	"sealed_module_rack": ["从仓库领用备用能源匣", "receive_sealed_core"],
}
const WORKTOP_ENERGY_NAMES := {"human": "轴功", "steam": "汽能", "electric": "电能", "heat": "蓄热"}
const FISHING_DEVICES := {"fishing_raft":"rod", "shore_cast_net":"net", "shellfish_trap":"trap"}
const PEN_SPECIES := {"fish_pen":"mackerel", "eel_tank":"eel", "shrimp_pen":"shrimp", "seaweed_rack":"seaweed"}

var game
var equipment_id := ""
var install_mode := "deck"
var moving_installation := 0
var selected_instance := 0
var current_panel := ""
var models := {}
var watches := {}
var moorings := {}
var expedition_panel: Control
var local_expedition: Control
var companion_gallery: Control
var _aquaculture_top: Control
var _farm_top: Control
var _revival_top: Control
var revival := RevivalLocker.new()
var rod_panel: Control
var _rod_station := 0
var inspections := {}
var plot_plants := {}
var irrigation_lines := {}
var service_network := ServiceNetwork.new()
var _planters: Control
var _breeding_species := "greens"
var _selected_pot := 0
var _automation_owner := {}
var _automation_ticks := {}
var _dispatch_controls: Control
var _dispatch_reading: Label
var _dispatch_recipe := ""
var _operator: Control
var _operator_mode := ""
var _operator_orders: Array = []
var _operator_site := 0
var crew_order: Dictionary = {}
var trade := TradeSimulation.new()
var _trade_panel: Control
var _handbook: Control
var _radio: Control
var _canteen: Canteen
var _review_equipment: EquipmentReview
var dispatch := WorldDispatch.new()
var starter_motion_until := 0.0
var starter_motion_recipe := ""

func bind(main) -> void:
	game = main
	add_child(service_network)
	service_network.setup(game.DECK_Y, game._facilities["industry"], game.simulation.decks)
	add_child(dispatch)
	_handbook = RouteHandbook.new()
	_trade_panel = TradePanel.new()
	_radio = RadioContacts.new()
	_canteen = Canteen.new()
	_review_equipment = EquipmentReview.new()
	for panel: Control in [_handbook, _trade_panel, _radio, _canteen, _review_equipment]:
		game._hud._interface.add_child(panel)
		game._hud.extra_dialogs.append(panel)
	game._hud._place(_handbook, 0.5, 0.5, 0.5, 0.5, -460, -283, 460, 283)
	game._hud._place(_radio, 0.5, 0.5, 0.5, 0.5, -330, -204, 330, 204)
	game._hud.fit_worktop(_handbook)
	game._hud.fit_worktop(_radio)
	game._hud._place(_canteen, 0.5, 0.5, 0.5, 0.5, -352, -245, 352, 245)
	game._hud.fit_worktop(_canteen)
	_canteen.closed.connect(_canteen.hide)
	_review_equipment.focus_requested.connect(game._focus_review_equipment)
	_review_equipment.inspect_requested.connect(func(id: int):
		if id > 0:
			game._focus_review_equipment([id])
			open_installation(id)
	)
	_canteen.meal_requested.connect(func(id: String):
		var meal := _execute_order("kitchen", id, 0)
		_canteen.show_stock(game.simulation)
		_canteen.show_receipt(meal["status"])
	)
	_handbook.blueprint_requested.connect(show_book)
	_handbook.action_requested.connect(command)
	expedition_panel = ExpeditionPanel.new()
	game._hud._interface.add_child(expedition_panel)
	expedition_panel.set_cargo_receiver(_receive_expedition_cargo)
	_bind_expedition()
	expedition_panel.set_local_available(true)
	expedition_panel.local_requested.connect(_open_local_expedition)
	expedition_panel.trade_requested.connect(open_trade)
	expedition_panel.hide()
	local_expedition = LocalExpedition.new()
	game._hud._interface.add_child(local_expedition)
	local_expedition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	local_expedition.bind(game.simulation.expedition, _draw_expedition_oxygen)
	local_expedition.closed.connect(expedition_panel.show)
	local_expedition.hide()
	rod_panel = RodFishing.new()
	game._hud._interface.add_child(rod_panel)
	game._hud._place(rod_panel, 0.5, 0.5, 0.5, 0.5, -325, -230, 325, 230)
	rod_panel.catch_landed.connect(_rod_landed)
	rod_panel.closed.connect(_rod_closed)
	game._hud.extra_dialogs.append_array([expedition_panel, rod_panel, local_expedition])
	refresh_installations()
	_operator = OperatorWorktop.new()
	game._hud._interface.add_child(_operator)
	game._hud._place(_operator, 0.5, 0.5, 0.5, 0.5, -425, -228, 425, 235)
	game._hud.fit_worktop(_operator)
	_operator.operation_requested.connect(_perform_worktop_order)
	_operator.delegation_requested.connect(_delegate_operator)
	_operator.close_requested.connect(_operator.hide)
	game._hud.extra_dialogs.append(_operator)
	_operator.hide()
	companion_gallery = CompanionGallery.new()
	game._hud._interface.add_child(companion_gallery)
	game._hud._place(companion_gallery, 0.5, 0.5, 0.5, 0.5, -525, -281, 525, 311)
	game._hud.fit_worktop(companion_gallery)
	game._hud.extra_dialogs.append(companion_gallery)
	_aquaculture_top = AquacultureWorktop.new()
	_farm_top = FarmWorktop.new()
	_farm_top.delegation_requested.connect(func(action: String): _assign_crew("farm", action, selected_instance))
	for surface: Control in [_aquaculture_top, _farm_top]:
		game._hud._interface.add_child(surface)
		game._hud._place(surface, 0.5, 0.5, 0.5, 0.5, -447, -236, 447, 263)
		game._hud.fit_worktop(surface)
		game._hud.extra_dialogs.append(surface)
		surface.operation_requested.connect(on_action)
		surface.close_requested.connect(surface.hide)
	_revival_top = RevivalWorktop.new()
	_revival_top.delegation_requested.connect(func(action: String): _assign_crew("revival", action, selected_instance))
	game._hud._interface.add_child(_revival_top)
	game._hud._place(_revival_top, 0.5, 0.5, 0.5, 0.5, -418, -214, 418, 230)
	game._hud.fit_worktop(_revival_top)
	game._hud.extra_dialogs.append(_revival_top)
	companion_gallery.revival_blueprint_requested.connect(show_book.bind(Catalog.REVIVAL_CHAMBER))

func _open_revival() -> void:
	game._hud.hide_dialogs()
	_revival_top.open(game.simulation, revival, companion_gallery.species_entries())

func show_book(focus_id := "") -> void:
	game._hud.hide_dialogs()
	var stock: Dictionary = game.simulation.construction.materials.duplicate()
	var deck_supplies := {"wood": game.simulation.wood, "metal": game.simulation.metal}
	var built: Array = game.Simulation.STARTER_PLANS.keys().filter(
		func(key: String) -> bool: return game.simulation.has_starter(key))
	game._hud.blueprint_book.open_catalogue(Catalog.equipment(), Catalog.materials(), stock, preview_model, deck_supplies, focus_id, built)

func preview_model(id: String, data: Dictionary, mode: String) -> Node3D:
	match id:
		"deck": return Geometry.create_deck(Vector2i.ZERO)
		"steel_deck": return Geometry.create_grating_deck(Vector2i.ZERO)
		"net": return Geometry.create_net()
		"crane": return Geometry.create_crane()
		"custom_desalination": return load("res://Scenes/FloatingStation/floating_station.tscn").instantiate()
	if game.Simulation.STARTER_PLANS.has(id):
		var worktop: Node3D = {"bench": game._bench, "bed": game._bed}.get(id, game._facilities.get(id))
		if worktop != null:
			var preview := worktop.duplicate() as Node3D
			preview.show()
			preview.position = Vector3.ZERO
			return preview
		return game._make_equipment(id)
	var model := EquipmentVisual.create(id, data, mode)
	if (FieldCollection.FIELD_TYPES.has(id) or not FieldCollection.seed_action_for(id).is_empty()) and FarmVisual.install_imported_crops(model, id, data["footprint"]):
		return model
	if id in ["floating_farm", "greenhouse", FieldCollection.RICE_PADDY]:
		var mount := model.get_node("EquipmentMount") as Node3D
		for child in mount.get_children():
			mount.remove_child(child)
			child.free()
		model.rotating.clear()
		model.rotors_on_x.clear()
		model.pistons.clear()
		model.needles.clear()
		model.indicator = null
		FarmVisual.build(mount, id, data["footprint"], "deck")
	return model

func choose(id: String, mode: String) -> void:
	game._hud.hide_dialogs()
	game._cancel_salvage_move()
	game._cancel_water_move()
	moving_installation = 0
	game._select_build("")
	if id in ["deck", "steel_deck", "net", "crane"] or game.Simulation.STARTER_PLANS.has(id):
		game._select_build(id)
		return
	equipment_id = id
	install_mode = mode
	var definition := Catalog.get_equipment(id)
	game._hud.set_placement_caption(definition["name"] + (" · 浮式" if mode == "floating" else " · 甲板"))

func cancel_placement() -> void:
	moving_installation = 0
	equipment_id = ""
	game._select_build("")

func begin_move(mouse: Vector2) -> bool:
	if not equipment_id.is_empty() or not game._build_kind.is_empty():
		return false
	var id := installation_at(mouse)
	if id == 0:
		return false
	if crew_order.get("site", 0) == id:
		game._hud.notify("居民正在操作。等这道工序结束再搬。")
		return true
	var record: Dictionary = game.simulation.construction.installations[id]
	game._hud.hide_dialogs()
	moving_installation = id
	equipment_id = record["equipment"]
	install_mode = record["mode"]
	game._hud.set_placement_caption("搬移 %s · 点一下放置，长按或右键取消" % Catalog.get_equipment(equipment_id)["name"])
	return true

func deck_reservations(include_station := true) -> Dictionary:
	var simulated = game.simulation
	var occupied := {}
	occupied.merge(simulated.buildings)
	if simulated.legacy_layout:
		occupied[Vector2i(2, -2)] = true
	for key: String in simulated.starter_positions:
		if simulated.floating_facilities.has(key):
			occupied[simulated.facility_water_cell(key)] = true
		else:
			for cell: Vector2i in simulated.starter_cells(key, simulated.starter_positions[key]):
				occupied[cell] = true
	if simulated.sea_intake_installed:
		occupied[simulated.SEA_INTAKE_CELL] = true
	if include_station and simulated.station.built:
		var site: Vector2i = simulated.station.site
		for x in range(-1, 2):
			for z in range(-1, 2):
				var slot := site + Vector2i(x, z)
				if simulated.station.site_occupied(slot):
					occupied[slot] = true
	return occupied

func placement_fault(cell: Vector2i) -> String:
	var simulated = game.simulation
	for tile: Vector2i in simulated.construction.cells_for(equipment_id, cell):
		if absi(tile.x) > simulated.build_limit or absi(tile.y) > simulated.build_limit:
			return "超出船体施工区。"
	return simulated.construction.placement_reason(equipment_id, install_mode, cell, simulated.decks, deck_reservations(), simulated.steel_decks, moving_installation)

func place(cell: Vector2i) -> void:
	var simulated = game.simulation
	if moving_installation > 0:
		var blockage := placement_fault(cell)
		if not blockage.is_empty():
			game._hud.notify(blockage)
			return
		var id := moving_installation
		var record: Dictionary = simulated.construction.installations[id]
		if record["cell"] != cell:
			simulated.fields.disconnect_irrigation(id, simulated)
			record["cell"] = cell
			_remove_installation_visual(id)
			refresh_installations()
			game._refresh_perimeter(true)
		cancel_placement()
		game._hud.notify("设备已搬到新位置。")
		return
	var result: String = simulated.construction.build(equipment_id, install_mode, cell, simulated.decks, deck_reservations(), simulated.steel_decks)
	if not result.is_empty():
		game._hud.notify(result)
		return
	var name_text: String = Catalog.get_equipment(equipment_id)["name"]
	cancel_placement()
	refresh_installations()
	open_installation(simulated.construction.latest_id)
	game._hud.notify("%s完工。" % name_text)

func refresh_installations() -> void:
	var simulated = game.simulation
	simulated.fields.sync(simulated.construction.installations, simulated.tick)
	var counts := {}
	var pens := {}
	_automation_owner.clear()
	for id: int in simulated.construction.installations:
		var record: Dictionary = simulated.construction.installations[id]
		var blueprint := Catalog.get_equipment(record["equipment"])
		var operation: Dictionary = blueprint["operation"]
		if operation["kind"] == "industry":
			for recipe: String in LAB_ORDERS.get(record["equipment"], [operation["action"]]):
				if not _automation_owner.has(recipe):
					_automation_owner[recipe] = id
		if operation["kind"] == "aquaculture" and operation["action"] not in ["fishing", "fishing_raft"]:
			var category: String = operation["action"]
			counts[category] = int(counts.get(category, 0)) + 1
			if PEN_SPECIES.has(category):
				pens[id] = PEN_SPECIES[category]
		if models.has(id):
			continue
		var built := preview_model(record["equipment"], blueprint, record["mode"])
		if built == null:
			continue
		var center: Vector3 = simulated.construction.world_position(id)
		if record["mode"] == "floating":
			var shore_edge := floating_shore_edge(record)
			var berth := Mooring.new()
			berth.set_meta("shore_edge", shore_edge)
			berth.rig_at(center, _shore_anchor(shore_edge, center), blueprint["mass_kg"])
			add_child(berth)
			berth.add_child(built)
			moorings[id] = berth
		else:
			built.position = center + Vector3.UP * game.DECK_Y
			add_child(built)
		models[id] = built
		service_network.add_installation(id, record["equipment"], built,
			LAB_ORDERS.get(record["equipment"], [operation["action"]]), record["mode"] == "floating")
		if simulated.fields.plots.has(id) and built.find_child("FarmAssembly", true, false) == null:
			var plants := AnchorDetail.create_crops()
			plants.name = "FieldPlants"
			plants.position.y = 0.35
			var mount := built.get_node_or_null("EquipmentMount")
			if mount == null:
				mount = built
			mount.add_child(plants)
			plot_plants[id] = plants
		watches[id] = {"cycles": record["cycles"], "active_until": 0.0}
	simulated.aquaculture.set_facilities(counts)
	simulated.aquaculture.set_pen_installations(pens)
	for recipe in ["hand_crank", "hand_generator", "heating", "sample", "screen_grit", "wash_salvage", "sort_washed_metals"]:
		if simulated.has_starter("industry") and not _automation_owner.has(recipe):
			_automation_owner[recipe] = 0
	simulated.industry.installed_automation = _automation_owner
	simulated.industry.require_installed_automation = true

func floating_shore_edge(record: Dictionary) -> Vector4i:
	var placement = game.simulation.construction
	for cell: Vector2i in placement.cells_for(record["equipment"], record["cell"]):
		for offset: Vector2i in placement.CARDINAL:
			var deck := cell + offset
			if game.simulation.decks.has(deck):
				return Vector4i(deck.x, deck.y, -offset.x, -offset.y)
	return Vector4i.ZERO


func _shore_anchor(edge: Vector4i, center: Vector3) -> Vector3:
	if edge == Vector4i.ZERO:
		return Vector3(center.x, game.DECK_Y, center.z)
	return Vector3(edge.x, game.DECK_Y, edge.y).lerp(center, 0.22)

func clear_installations() -> void:
	for id: int in models.keys():
		_remove_installation_visual(id)
	service_network.use_decks(game.simulation.decks)
	current_panel = ""
	inspections.clear()
	_automation_ticks.clear()
	starter_motion_until = 0.0
	starter_motion_recipe = ""
	_rod_station = 0
	_bind_expedition()
	local_expedition.bind(game.simulation.expedition, _draw_expedition_oxygen)
	refresh_installations()

func _remove_installation_visual(id: int) -> void:
	service_network.remove_installation(id)
	var model: Node3D = moorings.get(id, models.get(id))
	if is_instance_valid(model):
		model.queue_free()
	if irrigation_lines.has(id):
		irrigation_lines[id].queue_free()
		irrigation_lines.erase(id)
	models.erase(id)
	moorings.erase(id)
	watches.erase(id)
	plot_plants.erase(id)

func clear_irrigation_visuals() -> void:
	for line: Node3D in irrigation_lines.values():
		line.queue_free()
	irrigation_lines.clear()

func _bind_expedition() -> void:
	game.simulation.expedition.bind_progression(expedition_readiness)
	expedition_panel.bind(game.simulation.expedition)
	_update_home_caption()

func expedition_readiness() -> Dictionary:
	return Readiness.level(game.simulation.construction)

func tick() -> void:
	var simulated = game.simulation
	revival.step(simulated, game.weather)
	trade.step(simulated.tick)
	_step_crew_order()
	simulated.construction.step(simulated.tick, simulated.industry, simulated.settlement, game.weather)
	simulated.fields.step(simulated.tick, game.weather, simulated.industry, simulated)
	simulated.aquaculture.step(simulated.tick, marine_temperature(), game.weather.sea_state() != "calm", simulated.industry)
	simulated.expedition.advance_seconds(6.0, game.weather.sea_state())
	_update_home_caption()
	dispatch.observe(simulated, game.weather)
	if expedition_panel.visible:
		expedition_panel.set_advisories(dispatch.weather_notice, dispatch.voyage_notice)
	for recipe: String in simulated.industry.automation_history:
		var completed: int = simulated.industry.automation_history[recipe]["tick"]
		if _automation_ticks.get(recipe, -1) != completed:
			_automation_ticks[recipe] = completed
			if completed == simulated.tick:
				var station_id: int = _automation_owner.get(recipe, 0)
				if station_id == 0:
					_animate_starter(recipe)
				else:
					_pulse(station_id)
	if simulated.tick % 600 == 0:
		_step_oxygen()
	if simulated.tick % 10 == 0:
		record_handbook_progress()


func _handbook_milestones() -> Dictionary:
	var milestones: Dictionary = game._arrival.snapshot()["progress"] if is_instance_valid(game._arrival) else {}
	milestones["trade"] = int(trade.event_totals.get("contracts", 0)) > 0 or trade.reputation > 0
	milestones["trade_event"] = trade.event_totals
	milestones["reputation"] = trade.reputation
	milestones["revived"] = revival.individuals.size()
	return milestones


func record_handbook_progress() -> void:
	RouteHandbook.Routes.evaluate(game.simulation, expedition_readiness, _handbook_milestones())

func _update_home_caption() -> void:
	var voyage = game.simulation.expedition
	game._hud.set_location(voyage.home_name() + (" · 迁航中" if not voyage.relocation_target.is_empty() else " · 锚泊"))

func _receive_expedition_cargo(material_id: String, amount: int) -> bool:
	var data = game.simulation
	return data.construction.import_material(material_id, amount) if material_id in ["obsidian", "ore", "city_plastic"] else data.industry.deposit(material_id, amount)

func _draw_expedition_oxygen(amount: int) -> bool:
	return game.simulation.industry.withdraw("oxygen_gas", amount)

func _open_local_expedition() -> void:
	expedition_panel.hide()
	local_expedition.open_site()
	if not local_expedition.visible:
		expedition_panel.show()

func local_expedition_visible() -> bool:
	return is_instance_valid(local_expedition) and local_expedition.visible

func _rod_closed() -> void:
	if _rod_station > 0:
		var id := _rod_station
		_rod_station = 0
		open_installation(id)

func _rod_landed(target: String) -> void:
	var data = game.simulation
	if data.aquaculture.land_fishing_catch("rod", target, data.tick, _rod_station):
		_pulse(_rod_station, 2.8)
	game._hud.notify(data.aquaculture.status)

func _pulse(id: int, seconds := 2.2) -> void:
	if watches.has(id):
		watches[id]["active_until"] = game._daytime + seconds

func _animate_starter(recipe: String) -> void:
	starter_motion_recipe = recipe
	starter_motion_until = game._daytime + 2.3

func update_visuals() -> void:
	var simulated = game.simulation
	for id: int in models:
		if moorings.has(id):
			var berth: RigidBody3D = moorings[id]
			berth.set("surface_height", game._ocean.get_surface_height(berth.get("rest")) * 0.65)
		var model: Node3D = models[id]
		if not model.has_method("set_activity"):
			continue
		var item: Dictionary = simulated.construction.installations[id]
		var metadata: Dictionary = Catalog.get_equipment(item["equipment"])["operation"]
		var timing: Dictionary = watches[id]
		if timing["cycles"] != item["cycles"]:
			timing["cycles"] = item["cycles"]
			timing["active_until"] = game._daytime + 2.2
		var area: String = metadata["action"]
		var active: bool = game._daytime < timing["active_until"]
		if area == Catalog.REVIVAL_CHAMBER:
			active = revival.is_running(simulated.tick)
		if AnimalCatalog.DEVICES.has(item["equipment"]):
			var animal_key := "%s:%d" % [item["equipment"], id]
			model.call("set_live_stock", 1 if simulated.aquaculture.animal_industry.stations.has(animal_key) else 0)
		if plot_plants.has(id) and simulated.fields.plots.has(id):
			var plot: Dictionary = simulated.fields.plots[id]
			plot_plants[id].call("set_crop", plot["crop"], plot["growth"])
		elif simulated.fields.plots.has(id):
			FarmVisual.update(model, simulated.fields.plots.get(id, {}))
			if item["equipment"] == FieldCollection.RICE_PADDY and not irrigation_lines.has(id):
				var pipe_path: Array[Vector2i] = simulated.fields.irrigation_path(id)
				if pipe_path.size() >= 2:
					var outlet: Vector3 = game._port(simulated.water_equipment_cell("tank"), "IrrigationOutlet")
					var inlet := model.find_child("PaddyInlet", true, false) as Node3D
					var line := FarmVisual.irrigation_line(pipe_path, game.DECK_Y, outlet, inlet.global_position if inlet != null else Vector3.INF)
					if line != null:
						add_child(line)
						irrigation_lines[id] = line
		var species: String = PEN_SPECIES.get(area, "")
		if not species.is_empty() and model.has_method("set_live_stock"):
			var pen: Dictionary = simulated.aquaculture.pen_state(species, id)
			model.call("set_live_stock", int(pen.get("count", 0)))
		if area == "eel_tank":
			var pen: Dictionary = simulated.aquaculture.pen_state("eel", id)
			active = pen.get("generator_on", false) and not pen.get("grid_waiting", false) and int(pen.get("growth", 0)) >= Aqua.PENS["eel"]["growth_cycles"] and int(pen.get("count", 0)) > 0 and int(pen.get("wellbeing", 0)) >= 65 and int(pen.get("rations", 0)) > 0
		model.call("set_activity", active, area)
	service_network.update_visuals(simulated, game._daytime, watches)
	if game._hud.harbour_panel.visible or _farm_top.visible or _aquaculture_top.visible:
		_refresh_panel()
	if _operator.visible and game.simulation.tick % 3 == 0:
		_refresh_operator()
	if _revival_top.visible:
		_revival_top.refresh()

func installation_at(mouse: Vector2) -> int:
	var nearest := 0
	var revival_hit := 0
	var best := clampf(300.0 / game._camera.size, 22.0, 75.0)
	for id: int in models:
		var model: Node3D = models[id]
		var hit: Vector2 = game._camera.unproject_position(model.global_position + Vector3.UP * 0.55)
		var distance := hit.distance_to(mouse)
		if distance < best:
			nearest = id
			best = distance
		if game.simulation.construction.installations[id]["equipment"] == Catalog.REVIVAL_CHAMBER:
			var inverse := model.global_transform.affine_inverse()
			var origin: Vector3 = inverse * game._camera.project_ray_origin(mouse)
			var direction: Vector3 = inverse.basis * game._camera.project_ray_normal(mouse)
			if EquipmentVisual.REVIVAL_PICK_BOUNDS.intersects_ray(origin, direction) != null:
				revival_hit = id
	return nearest if nearest > 0 else revival_hit

func on_secondary(mouse: Vector2) -> void:
	if not equipment_id.is_empty() or not game._build_kind.is_empty():
		cancel_placement()
		return
	if game._hud.close_chart():
		return
	var id := installation_at(mouse)
	if id > 0:
		open_installation(id)
		return
	var cell: Vector2i = game._cell_at(mouse)
	var on_deck: bool = game.simulation.decks.has(cell)
	var options := [["打开造船册", "blueprints"], ["翻阅仓储", "warehouse"]]
	if on_deck:
		options.append_array([["铺木甲板", "build:deck"], ["铺钢格栅", "build:steel_deck"], ["安装打捞吊臂", "build:crane"], ["照料苗床", "farm"]])
	else:
		options.append_array([["查看渔获", "fishing"], ["布置浮式打捞网", "build:net"], ["展开航海图", "expedition"]])
	game._hud.open_context(mouse + Vector2(9, 10), "甲板作业" if on_deck else "舷外水域", options)

func command(action: String) -> void:
	match action:
		"blueprints": show_book()
		"warehouse": game._hud.toggle_warehouse()
		"save": game._save_game()
		"load": game._load_game()
		"load_regular": game._load_regular_game()
		"load_review": game._load_review_game()
		"equipment_review":
			game._hud.hide_dialogs()
			_review_equipment.open(game.simulation.construction.installations)
		"log", "time_controls": game._hud.show_voyage_log(game._speed, game._active_save_path == game.REVIEW_SAVE_PATH, action == "time_controls")
		"tutorial":
			game._hud.hide_dialogs()
			game._arrival.start()
		"companions":
			game._hud.hide_dialogs()
			companion_gallery.open()
		"routes":
			game._hud.hide_dialogs()
			_handbook.open(game.simulation, expedition_readiness, _handbook_milestones)
		"trade": open_trade()
		"canteen": open_canteen()
		"residents":
			open_resident()
		"fishing": _open_panel("fish_landing", "渔获分流", _routing_actions())
		"farm":
			selected_instance = 0
			open_farm()
		"almanac": open_almanac()
		"expedition":
			_rod_station = 0
			game._hud.hide_dialogs()
			expedition_panel.show()
		"oxygen": open_oxygen()
		"industry": open_industry_equipment()
		_:
			if action.begins_with("build:"):
				choose(action.trim_prefix("build:"), "deck")
			elif action.begins_with("speed:"):
				game._set_speed(int(action.trim_prefix("speed:")))
			elif action.begins_with("residents:"):
				open_resident(action.trim_prefix("residents:"))


func open_resident(id := "") -> void:
	game._hud.hide_dialogs()
	var population = game.simulation.population
	_radio.open(_radio_facts, id, population.contact_status.bind(game.simulation, trade), _recruit_resident)

func _recruit_resident(id: String) -> bool:
	if not game.simulation.population.recruit(id, game.simulation, trade):
		return false
	game._hud.refresh(game.simulation)
	return true

func open_canteen() -> void:
	if not game.simulation.construction.has_equipment("crew_canteen"):
		show_book("crew_canteen")
		return
	game._hud.hide_dialogs()
	_canteen.show_stock(game.simulation)

func open_installation(id: int) -> void:
	var item: Dictionary = game.simulation.construction.installations.get(id, {})
	if item.is_empty():
		return
	if item["equipment"] == "crew_canteen":
		open_canteen()
		return
	selected_instance = id
	var name_text: String = Catalog.get_equipment(item["equipment"])["name"]
	var op: Dictionary = Catalog.get_equipment(item["equipment"])["operation"]
	var device: String = item["equipment"]
	if op["kind"] == "population":
		_open_panel("population", name_text, [["打开船上电台", "residents"]])
		return
	if op["kind"] == "decor":
		_open_panel("decoration", name_text, [])
		return
	if op["kind"] == "trade":
		open_trade()
		return
	if op["kind"] == "expedition":
		open_expedition_station(name_text)
		return
	if device == Catalog.REVIVAL_CHAMBER:
		_open_revival()
		return
	if FISHING_DEVICES.has(device):
		open_fishing_station(FISHING_DEVICES[device], name_text)
		return
	if AnimalCatalog.DEVICES.has(device):
		var config: Dictionary = AnimalCatalog.DEVICES[device]
		var animal_actions := [
			["让%s进入工位" % config["animal"], "animal:welcome"], ["投喂", "animal:feed"],
			[config["activity"], "animal:work"], ["放归", "animal:release"],
		]
		_open_panel("animal", name_text, animal_actions)
		game._hud.harbour_panel.add_delegation_menu([animal_actions[1], animal_actions[2]], func(action: String): _assign_crew("animal", action, id))
		return
	if op["kind"] == "aquaculture":
		open_aqua(op["action"], name_text)
		return
	if LAB_ORDERS.has(device):
		open_lab(device, name_text)
		return
	if device in ["crop_breeding_station", "wheat_breeding_station", "potato_breeding_station"]:
		_breeding_species = {"crop_breeding_station":"greens", "wheat_breeding_station":"wheat", "potato_breeding_station":"potato"}[device]
		_open_panel("breeding", name_text, [])
		_planters = BreedingPlanters.new()
		_planters.pot_pressed.connect(_select_breeding_pot)
		_planters.tool_used.connect(_apply_breeding_tool)
		game._hud.harbour_panel.add_feature(_planters)
		_selected_pot = 1
		_planters.set_active(1)
		_refresh_planters()
		game._hud.harbour_panel.add_delegation_menu([["放置样品", "sample"], ["播种试验盆", "seed"], ["浇灌试验盆", "water"]],
			func(action: String): _assign_crew("breeding", _breeding_species + ":" + action, id))
		return
	if game.simulation.fields.plots.has(id):
		open_farm(name_text, device == "greenhouse", FieldCollection.seed_action_for(device), device == FieldCollection.RICE_PADDY)
		return
	if op["kind"] == "batch":
		_open_material_batch(device, name_text, op)
		return
	if op["action"] == "medical_pack" or Settlement.CARE_JOBS.has(op["action"]):
		_open_operator("medical", name_text, [op["action"]], device)
		return
	if op["kind"] == "industry":
		open_lab(device, name_text, [op["action"]])
		return
	var buttons := [[_action_label(op), "work"]]
	_open_panel("installation", name_text, buttons)
	game._hud.harbour_panel.add_delegation_menu(buttons, func(action: String): _assign_crew("installation", action, id))

func open_aqua(area: String, title_text: String) -> void:
	var buttons := []
	if area == "galley":
		_open_operator("kitchen", title_text, [])
		return
	for id: String in Aqua.ACTIONS:
		var entry: Dictionary = Aqua.ACTIONS[id]
		if entry["area"] == area:
			buttons.append([entry["name"], id, entry["hint"]])
	if area == "seaweed_rack":
		buttons.push_front(["采集浮游海带苗", "gather_seaweed", "从架边流经的海藻中收集苗种。"])
	elif area in ["fish_pen", "eel_tank", "shrimp_pen"]:
		buttons.append(["接入低压氧气增氧", "oxygen:pen", "水质下降时将一份总管氧气送入这座设施。"])
	if PEN_SPECIES.has(area):
		game._hud.hide_dialogs()
		current_panel = area
		_aquaculture_top.configure(area, title_text, buttons)
		_aquaculture_top.set_delegation(func(action: String): _assign_crew("aquaculture", action, selected_instance))
		_aquaculture_top.show()
		_refresh_panel()
	else:
		_open_panel(area, title_text, buttons)

func open_farm(title_text := "露天苗床", greenhouse := false, planting_action := "", paddy := false) -> void:
	if not game.simulation.fields.plots.has(selected_instance) and not game.simulation.has_starter("bed"):
		show_book("bed")
		return
	var actions := [
		["改用肥沃土", "farm_soil_fertile"], ["换回普通土", "farm_soil_normal"], ["施用矿质肥", "farm_fertilize"],
		["补充饼粕基质", "farm_organic_amendment"],
		["播种小麦", "farm_wheat"], ["播种马铃薯", "farm_potato"], ["播种叶菜", "farm_greens"],
		["灌溉", "farm_water"], ["排涝", "farm_drain"], ["施堆肥", "farm_compost"], ["采收留种", "farm_harvest"],
		["播选育小麦", "farm_selected_wheat"], ["播选育马铃薯", "farm_selected_potato"], ["播选育叶菜", "farm_selected_greens"],
	]
	if paddy:
		actions = [["播种水稻", "farm_rice"], ["布设淡水管", "farm_connect_pipe"], ["开关进水阀", "farm_water"], ["采收留种", "farm_harvest"]]
	elif planting_action == "farm_mushroom":
		actions = [["播种平菇菌种", "farm_mushroom"], ["喷雾补湿", "farm_water"], ["排出积水", "farm_drain"], ["采菇留菌种", "farm_harvest"]]
	elif planting_action == "farm_tree":
		actions = [["播种海岸杨", "farm_tree"], ["浇灌幼苗", "farm_water"], ["排涝", "farm_drain"], ["施堆肥", "farm_compost"], ["收木材与幼苗", "farm_harvest"]]
	elif not planting_action.is_empty():
		actions = actions.filter(func(entry: Array) -> bool:
			var id: String = entry[1]
			var crop := id.trim_prefix("farm_selected_") if id.begins_with("farm_selected_") else id.trim_prefix("farm_")
			return not Settlement.CROPS.has(crop) or id == planting_action
		)
	if greenhouse:
		actions.push_front(["转动天窗手柄", "farm_toggle_vents"])
		actions.push_front(["开关根区增氧阀", "farm_toggle_aeration"])
	game._hud.hide_dialogs()
	current_panel = "farm"
	_farm_top.configure(title_text, greenhouse, actions)
	_farm_top.show()
	_refresh_panel()

func _select_breeding_pot(index: int) -> void:
	_selected_pot = index
	_refresh_panel()

func _refresh_planters() -> void:
	if not is_instance_valid(_planters):
		return
	var farm = game.simulation.settlement
	var plant: String = farm.CROPS[_breeding_species]["name"]
	var grading: bool = farm.selection_station_id == selected_instance and farm.selection_hours > 0
	var preparation: Dictionary = farm.selection_preparation(selected_instance, _breeding_species)
	var stage: String = preparation.get("stage", "")
	var detail: String = {"sample": "已放样品 · 待放种", "seed": "已放种 · 待浇水"}.get(stage, "空盆 · 待放样品")
	var progress := 0.0
	if grading:
		detail = "培育中 · 剩余 %d 小时" % farm.selection_hours
		progress = 1.0 - float(farm.selection_hours) / float(farm.SELECTION_HOURS)
	_planters.set_pot(0, "对照盆", plant + " · 标准株", 0.76, true)
	_planters.set_pot(1, "试验盆", detail, progress, grading or stage == "seed")
	_planters.set_next_tool("" if grading else {"": "sample", "sample": "seed", "seed": "water"}.get(stage, ""))

func _apply_breeding_tool(index: int, tool: String) -> void:
	if current_panel != "breeding":
		return
	_selected_pot = index
	if index != 1:
		game._hud.notify("对照盆保留标准株，请把工具用于试验盆。")
		_refresh_panel()
		return
	var farm = game.simulation.settlement
	if farm.prepare_seed_selection(selected_instance, _breeding_species, tool, _exchange_water):
		_pulse(selected_instance)
	game._hud.notify(farm.status)
	_refresh_panel()

func open_almanac() -> void:
	_open_panel("almanac", "潮汐与节气", [])

func open_expedition_station(title_text: String) -> void:
	_open_panel("voyage_station", title_text, [
		["打开世界海图", "open_expedition_map"], ["探索船坞蓝图", "voyage_blueprint:" + Readiness.DOCK],
		["一级勘察艇蓝图", "voyage_blueprint:" + Readiness.BOAT], ["二级测绘艇蓝图", "voyage_blueprint:" + Readiness.CUTTER],
		["水下探索装置蓝图", "voyage_blueprint:" + Readiness.RIG], ["极地潜艇蓝图", "voyage_blueprint:" + Readiness.SUBMARINE],
	])

func open_trade(market_id := "") -> void:
	game._hud.hide_dialogs()
	_trade_panel.open(trade, func(): return game.simulation.construction.has_equipment("trade_port"),
		_trade_quantity, _trade_take, _trade_put, market_id)

func _trade_quantity(id: String) -> int:
	return game.simulation.industry.inventory.get(id, 0) if id in TradeSimulation.INDUSTRY_ITEMS else game.simulation.construction.materials.get(id, 0)

func _trade_take(id: String, amount: int) -> bool:
	if id in TradeSimulation.INDUSTRY_ITEMS:
		return game.simulation.industry.withdraw(id, amount)
	if _trade_quantity(id) < amount:
		return false
	game.simulation.construction.materials[id] -= amount
	return true

func _trade_put(id: String, amount: int) -> bool:
	return game.simulation.industry.deposit(id, amount) if id in TradeSimulation.INDUSTRY_ITEMS else game.simulation.construction.import_material(id, amount)

func _radio_facts() -> String:
	var fleet := expedition_readiness()
	var world = game.simulation
	return "盐埠第一代浮台，淡水 %d L，船电 %d，天气%s，探索船 %d 级，贸易港%s。" % [
		world.available_water(), world.industry.energy["electric"], game.weather.weather_label(), fleet["boat_quality"],
		"已建成" if world.construction.has_equipment("trade_port") else "未建成",
	]

func open_fishing_station(method: String, title: String) -> void:
	var actions := []
	for target: String in Aqua.FISHING_METHODS[method]["targets"]:
		var species: Dictionary = Aqua.FISHING_TARGETS[target]
		var verb: String = {"rod":"开始竿钓", "net":"起网", "trap":"提笼"}[method]
		actions.append(["%s · %s" % [verb, species["name"]], "gear:%s:%s" % [method, target]])
	actions.append_array(_routing_actions())
	_open_panel("fish_landing", title, actions)
	game._hud.harbour_panel.add_delegation_menu(actions.filter(func(entry: Array) -> bool: return entry.size() >= 2 and entry[1].begins_with("gear:")),
		func(action: String): _assign_crew("fishing", action, selected_instance))

func _routing_actions() -> Array:
	var actions := [["暂养桶分流"]]
	for target: String in Aqua.FISHING_TARGETS:
		var species: Dictionary = Aqua.FISHING_TARGETS[target]
		if not species["stock"].is_empty():
			actions.append(["%s进入种苗库" % species["name"], "route:%s:stock" % target])
		if not species["food"].is_empty():
			actions.append(["%s送入食材仓" % species["name"], "route:%s:food" % target])
	return actions

func open_lab(device: String, title: String, processes: Array = []) -> void:
	var actions := []
	if processes.is_empty():
		processes = LAB_ORDERS.get(device, [])
	var recipes := Industry.recipe_catalog()
	for recipe: String in processes:
		if recipes.has(recipe):
			actions.append([recipes[recipe]["name"], "recipe:" + recipe, _recipe_hint(recipe)])
			if Industry.AUTOMATION_TARGETS.has(recipe):
				actions.append(["调度 · " + recipes[recipe]["name"], "dispatch:" + recipe])
	if device == "organic_mill":
		actions.append_array([["交接谷物", "feedstock:grain"], ["交接马铃薯", "feedstock:potato"]])
	if INDUSTRIAL_STOCK_ACTIONS.has(device):
		actions.append(INDUSTRIAL_STOCK_ACTIONS[device])
	if Catalog.get_equipment(device).get("category") in ["chemistry", "energy"]:
		_open_operator("chemistry", title, processes, device)
		if INDUSTRIAL_STOCK_ACTIONS.has(device):
			var consignment: Array = INDUSTRIAL_STOCK_ACTIONS[device]
			var delivery := ShipUI.button(consignment[0])
			delivery.pressed.connect(func(): _apply_industrial_stock_action(consignment[1]))
			_operator.add_footer_action(delivery)
		var menu := ShipUI.button("工位设置")
		menu.pressed.connect(func():
			_operator.hide()
			var settings := []
			for action in actions:
				if not action[1].begins_with("recipe:"):
					settings.append(action)
			_open_panel("lab:" + device, title, settings)
			var reopen := ShipUI.button("返回工作台")
			reopen.pressed.connect(func(): open_lab(device, title, processes))
			game._hud.harbour_panel.add_feature(reopen)
		)
		_operator.add_footer_action(menu)
	else:
		_open_panel("lab:" + device, title, actions)


func _apply_industrial_stock_action(action: String) -> String:
	var data = game.simulation
	var success := false
	var message := ""
	if action == "receive_sealed_core":
		success = data.construction.supply_sealed_core(data.industry)
		message = "已从建材仓领用一份封签备用能源匣。" if success else "仓库缺少封签备用能源匣，或工位货格已满。"
	else:
		var product := action.trim_prefix("stock_products:")
		var output: Dictionary = Catalog.INDUSTRIAL_CONSIGNMENTS.get(product, {})
		if output.is_empty():
			return "未知调拨工单。"
		success = data.construction.receive_industrial_product(data.industry, product)
		message = (
			"已入建材仓 · %s × %d" % [MaterialCatalog.name_for(output["id"]), output["amount"]]
			if success else "工艺料不足或建材仓无空位。"
		)
	if _operator.visible:
		_operator.finish(success, message)
		_refresh_operator()
	return message


func _open_operator(mode: String, title: String, recipes: Array, device := "") -> void:
	game._hud.hide_dialogs()
	_operator_site = selected_instance
	_operator_mode = mode
	_operator_orders = recipes
	_operator.configure(mode, title, _make_operator_orders(), device)
	_operator.show()
	_refresh_operator()

func open_medical_station() -> void:
	selected_instance = 0
	var jobs: Array = ["medical_pack"]
	jobs.append_array(Settlement.CARE_JOBS.keys())
	_open_operator("medical", "医务台", jobs, "medical_workbench")


func _open_material_batch(device: String, title: String, order: Dictionary) -> void:
	_open_operator("batch", title, [order["action"]], device)
	var switch := ShipUI.button("连续生产")
	var installation: Dictionary = game.simulation.construction.installations[_operator_site]
	switch.toggle_mode = true
	switch.set_pressed_no_signal(installation["active"])
	switch.toggled.connect(func(enabled: bool) -> void:
		game.simulation.construction.set_enabled(_operator_site, enabled)
		_refresh_operator()
	)
	_operator.add_footer_action(switch)


func _refresh_operator() -> void:
	_operator.refresh_orders(_make_operator_orders())
	var reason := _crew_failure()
	_operator.set_delegation_available(reason.is_empty(), reason)

func _make_operator_orders() -> Array:
	var data = game.simulation
	var orders := []
	if _operator_mode == "medical":
		return _medical_orders(data.settlement)
	if _operator_mode == "batch":
		return _material_batch_order(data)
	if _operator_mode == "chemistry":
		for recipe_id: String in _operator_orders:
			var recipe: Dictionary = Industry.recipe_catalog().get(recipe_id, {})
			if recipe.is_empty():
				continue
			var inputs := []
			for material: String in recipe["input"]:
				inputs.append({"id":material, "name":Industry.item_name(material), "amount":recipe["input"][material],
					"available":data.industry.inventory.get(material, 0), "kind":data.industry.material_properties(material).get("phase", "solid")})
			var output := PackedStringArray()
			for material: String in recipe["output"]:
				output.append("%s ×%d" % [Industry.item_name(material), recipe["output"][material]])
			for channel: String in recipe["energy_out"]:
				output.append("%s +%d" % [WORKTOP_ENERGY_NAMES[channel], recipe["energy_out"][channel]])
			var energy_cost := PackedStringArray()
			for channel: String in recipe["energy_in"]:
				energy_cost.append("%s %d" % [WORKTOP_ENERGY_NAMES[channel], recipe["energy_in"][channel]])
			var note: String = "每批消耗 " + "、".join(energy_cost) if not energy_cost.is_empty() else ""
			var needs_heat := int(recipe["energy_in"].get("heat", 0))
			orders.append({"id":recipe_id,"name":recipe["name"],"input":inputs,"output":"、".join(output),
				"blocked":data.industry.failure_reason(recipe_id),"heat":"low" if needs_heat > 0 else "none","note":note})
	else:
		var stock: Dictionary = data.settlement.inventory.merged(data.aquaculture.inventory, true)
		for id: String in Aqua.RECIPES:
			var recipe: Dictionary = Aqua.RECIPES[id]
			var picked: Dictionary = data.aquaculture._pick_ingredients(recipe["ingredients"], data.settlement.inventory)
			var inputs := []
			var counts: Dictionary = picked.duplicate()
			if counts.is_empty():
				for group: Dictionary in recipe["ingredients"]:
					var item: String = group.keys()[0]
					counts[item] = int(counts.get(item, 0)) + int(group[item])
			for item: String in counts:
				inputs.append({"id":item,"name":Aqua.ITEM_NAMES.get(item,item),"amount":counts[item],"available":stock.get(item,0),"kind":"solid"})
			var heat: int = recipe["heat"]
			var blocker := ""
			if picked.is_empty():
				blocker = "备料不足。"
			elif int(data.industry.energy["heat"]) < heat:
				blocker = "工艺热量不足。"
			orders.append({"id":"cook_" + id,"name":recipe["name"],"input":inputs,"output":recipe["name"],
				"note":"用热 %d · 饱食 +%d" % [heat, recipe["nutrition"]],"blocked":blocker,
				"heat":"low" if heat <= 2 else ("medium" if heat <= 4 else "high")})
	return orders

func _medical_orders(settlement) -> Array:
	var orders := []
	var jobs := Settlement.CARE_JOBS.duplicate()
	jobs["medical_pack"] = {"name": "制作绷带", "input": {"cloth": 1}, "output": "bandage", "hours": 0}
	for id: String in _operator_orders:
		var job: Dictionary = jobs[id]
		var inputs := []
		var pack := id == "medical_pack"
		var blocked: String = settlement.care_job_status() if not pack and not settlement.care_job.is_empty() else ""
		for material: String in job["input"]:
			var needed: int = job["input"][material]
			var available: int = settlement.inventory.get(material, 0)
			var label: String = CARE_MATERIAL_NAMES[material]
			inputs.append({"id": material, "name": label, "amount": needed, "available": available, "kind": "solid"})
			if available < needed and blocked.is_empty():
				blocked = "%s库存不足。" % label
		orders.append({"id": id, "name": job["name"], "input": inputs, "blocked": blocked, "heat": "none",
			"output": "%s ×%d" % [CARE_MATERIAL_NAMES[job["output"]], 2 if pack else 1],
			"note": "当班完成" if pack else "%d 小时后入库" % job["hours"]})
	return orders


func _material_batch_order(data) -> Array:
	var installation: Dictionary = data.construction.installations.get(_operator_site, {})
	if installation.is_empty():
		return []
	var definition := Catalog.get_equipment(installation["equipment"])
	var order: Dictionary = definition["operation"]
	var inputs := []
	var outputs := PackedStringArray()
	var blocked := "设备仍在工序间歇。" if data.tick < int(installation["next_tick"]) else ""
	for material: String in order["input"]:
		var amount: int = order["input"][material]
		var available: int = data.construction.materials.get(material, 0)
		var label := MaterialCatalog.name_for(material)
		inputs.append({"id": material, "name": label, "amount": amount, "available": available,
			"kind": data.industry.material_properties(material).get("phase", "solid")})
		if available < amount and blocked.is_empty():
			blocked = "%s库存不足。" % label
	for material: String in order["output"]:
		outputs.append("%s ×%d" % [MaterialCatalog.name_for(material), order["output"][material]])
	var power: int = order["power"]
	var note := "累计完成 %d 批" % installation["cycles"]
	if power > 0:
		note += " · 每批用电 %d" % power
	return [{"id": order["action"], "name": "加工一批", "input": inputs, "output": "、".join(outputs),
		"blocked": blocked, "heat": "none", "note": note}]


func _perform_worktop_order(order_id: String) -> void:
	if _operator_mode != "kitchen" and order_id not in _operator_orders:
		return
	var result := _execute_order(_operator_mode, order_id, _operator_site)
	_operator.finish(result["success"], result["status"])
	_refresh_operator()

func _execute_order(mode: String, order_id: String, site: int) -> Dictionary:
	var data = game.simulation
	var success := false
	var feedback := ""
	if mode == "chemistry":
		success = data.industry.execute(order_id)
		feedback = data.industry.status
		if success and site == 0:
			_animate_starter(order_id)
	elif mode == "medical" and site == 0:
		success = data.settlement.action(order_id, game.weather, data.available_water(), data.industry)
		feedback = data.settlement.status
	elif mode in ["medical", "batch"]:
		var fault: String = data.construction.action(site, data.industry, data.settlement, game.weather, data.available_water())
		success = fault.is_empty()
		feedback = data.construction.installations[site]["status"] if success else fault
	elif mode == "kitchen" and Aqua.ACTIONS.has(order_id):
		success = data.aquaculture.action(order_id, data.tick, marine_temperature(), data.industry, data.settlement,
			Callable(), _exchange_water, site)
		feedback = data.aquaculture.status
	if success:
		_pulse(site, 2.8)
	return {"success": success, "status": feedback}

func _crew_failure() -> String:
	if not crew_order.is_empty() or game.simulation.worker_assigned or game.simulation.station.crew_assigned:
		return "居民正在值班。"
	if game.simulation.settlement.work_efficiency() <= 0.0:
		return "居民需要休息或补给。"
	return ""

func _delegate_operator(action: String) -> void:
	var reason := _assign_crew(_operator_mode, action, _operator_site)
	_operator.finish(reason.is_empty(), "已派居民前往这处工位。" if reason.is_empty() else reason)
	_refresh_operator()

func _assign_crew(mode: String, action: String, site: int) -> String:
	var reason := _crew_failure()
	if not reason.is_empty():
		game._hud.notify(reason)
		return reason
	var target := _crew_target(mode, site)
	if target == null:
		reason = "工位尚未安装。"
		game._hud.notify(reason)
		return reason
	var arrival: int = game._route_crew_to_worktop(target.global_position, moorings.get(site))
	if arrival < 0:
		reason = "居民无法沿甲板抵达工位。"
		game._hud.notify(reason)
		return reason
	crew_order = {"mode": mode, "action": action, "site": site, "arrival": arrival, "end": arrival + 12}
	game._hud.notify("居民已离开休息位，前往工位。")
	return ""

func _crew_target(mode: String, site: int) -> Node3D:
	if site > 0:
		return models.get(site)
	return game._bed if mode == "farm" else game._facilities.get("medical" if mode == "medical" else "industry")

func restore_crew_order(saved: Variant) -> void:
	if not saved is Dictionary or saved.is_empty() or not _crew_failure().is_empty():
		return
	var mode: Variant = saved.get("mode")
	var action: Variant = saved.get("action")
	var numeric_site: Variant = saved.get("site")
	var prior_arrival: Variant = saved.get("arrival")
	var prior_end: Variant = saved.get("end")
	if not mode is String or not action is String or not (numeric_site is float or numeric_site is int):
		return
	if not (prior_arrival is float or prior_arrival is int) or not (prior_end is float or prior_end is int):
		return
	var site := int(numeric_site)
	var now: int = game.simulation.tick
	if mode not in ["farm", "aquaculture", "installation", "animal", "fishing", "revival", "breeding", "chemistry", "medical", "batch", "kitchen"] or action.length() > 100 or int(prior_end) <= now:
		return
	var target := _crew_target(mode, site)
	if target == null:
		return
	var arrival := now
	if int(prior_arrival) > now:
		arrival = game._route_crew_to_worktop(target.global_position, moorings.get(site))
		if arrival < 0:
			return
	else:
		game._worker_order = "worktop"
	var duration := clampi(int(prior_end) - maxi(now, int(prior_arrival)), 1, 12)
	crew_order = {"mode": mode, "action": action, "site": site, "arrival": arrival, "end": arrival + duration}

func _step_crew_order() -> void:
	if crew_order.is_empty() or game.simulation.tick < int(crew_order["end"]):
		return
	var order := crew_order
	crew_order = {}
	var site: int = order["site"]
	var mode: String = order["mode"]
	var action: String = order["action"]
	if mode == "fishing":
		var parts := action.split(":")
		var aqua = game.simulation.aquaculture
		if parts.size() == 3 and aqua.land_fishing_catch(parts[1], parts[2], game.simulation.tick, site):
			_pulse(site)
		game._hud.notify(aqua.status)
		return
	if mode == "revival":
		revival.operate(action, game.simulation)
		game._hud.notify(revival.status)
		return
	if mode == "breeding":
		var parts := action.split(":")
		var settlement = game.simulation.settlement
		if parts.size() == 2 and settlement.prepare_seed_selection(site, parts[0], parts[1], _exchange_water):
			_pulse(site)
		game._hud.notify(settlement.status)
		return
	if mode in ["farm", "aquaculture", "installation", "animal", "fishing"]:
		var previous := selected_instance
		selected_instance = site
		on_action(action)
		selected_instance = previous
		_refresh_panel()
	else:
		var result := _execute_order(mode, action, site)
		game._hud.notify(str(result["status"]))

func _recipe_hint(recipe: String) -> String:
	var data = game.simulation.industry
	var definition: Dictionary = Industry.recipe_catalog()[recipe]
	var inputs := PackedStringArray()
	var products := PackedStringArray()
	for id: String in definition["input"]:
		inputs.append("%s ×%d" % [Industry.item_name(id), definition["input"][id]])
	for id: String in definition["output"]:
		products.append("%s ×%d" % [Industry.item_name(id), definition["output"][id]])
	var flow := "%s → %s" % ["、".join(inputs) if not inputs.is_empty() else "进料口", "、".join(products) if not products.is_empty() else "总管"]
	var reason: String = data.failure_reason(recipe)
	return definition["description"] + "\n" + flow + ("\n" + reason if not reason.is_empty() else "")

func open_industry_equipment() -> void:
	if not game.simulation.has_starter("industry"):
		show_book("industry")
		return
	selected_instance = 0
	open_lab("legacy", "甲板回收与动力台", ["hand_crank", "hand_generator", "heating", "sample", "screen_grit", "wash_salvage", "sort_washed_metals"])

func open_oxygen() -> void:
	_open_panel("oxygen", "生活舱通风", [["切换供氧模式", "oxygen:toggle"], ["放送备用氧", "oxygen:reserve"]])

func _step_oxygen() -> void:
	var data = game.simulation
	if not data.assisted_ventilation and game.weather.sea_state() != "storm":
		if data.cabin_oxygen < 6:
			data.cabin_oxygen += 1
		else:
			data.cabin_oxygen -= 1 if data.cabin_oxygen > 6 else 0
		return
	data.cabin_oxygen = maxi(0, data.cabin_oxygen - 1)
	if data.assisted_ventilation and data.cabin_oxygen <= 9:
		if data.industry.exchange_with_settlement({"oxygen_gas":1, "nitrogen_gas":3}, {"return_air":1}):
			data.cabin_oxygen += 3
	if data.cabin_oxygen == 0:
		data.settlement.fatigue = minf(100.0, data.settlement.fatigue + 6.0)

func _show_dispatch(recipe: String) -> void:
	if is_instance_valid(_dispatch_controls) and _dispatch_controls.get_parent() != null:
		_dispatch_controls.get_parent().remove_child(_dispatch_controls)
		_dispatch_controls.queue_free()
	var industry = game.simulation.industry
	var rule: Dictionary = industry.automation_state(recipe)
	var card := VBoxContainer.new()
	card.add_child(ShipUI.label(Industry.recipe_catalog()[recipe]["name"] + " · 库存调度", 15, ShipUI.BRASS))
	var target: Array = Industry.AUTOMATION_TARGETS[recipe]
	var capacity: int = Industry.ENERGY_CAPACITY[target[1]] if target[0] == "energy" else industry.inventory_capacity(target[1])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var caption := ShipUI.label("目标库存", 14)
	row.add_child(caption)
	var stock_goal := SpinBox.new()
	stock_goal.min_value = 1
	stock_goal.max_value = capacity
	stock_goal.value = mini(int(rule["high"]), capacity)
	stock_goal.custom_minimum_size.x = 92
	row.add_child(stock_goal)
	var enabled := CheckButton.new()
	enabled.text = "不足时补货"
	ShipUI.label_button(enabled, "crate")
	enabled.button_pressed = rule["state"] != "unconfigured" and rule["enabled"]
	row.add_child(enabled)
	_dispatch_reading = ShipUI.label("", 14, ShipUI.MINT)
	card.add_child(_dispatch_reading)
	var confirm := ShipUI.button("应用", false, true)
	confirm.pressed.connect(func():
		var goal := int(stock_goal.value)
		if industry.set_automation_band(recipe, goal - 1, goal):
			industry.set_automation_dispatch(recipe, enabled.button_pressed, int(rule.get("priority", 3)), int(rule.get("electric_reserve", 0)))
			if enabled.button_pressed:
				industry.set_automation(true)
		_refresh_dispatch()
		game._hud.notify(industry.status)
	)
	row.add_child(confirm)
	_dispatch_controls = card
	_dispatch_recipe = recipe
	game._hud.harbour_panel.add_feature(card)
	_refresh_dispatch()

func _refresh_dispatch() -> void:
	if not is_instance_valid(_dispatch_reading) or not _dispatch_reading.is_inside_tree():
		return
	var current: Dictionary = game.simulation.industry.automation_state(_dispatch_recipe)
	_dispatch_reading.text = "当前 %d · %s" % [current["amount"], current["reason"]]

func _action_label(op: Dictionary) -> String:
	var action: String = op["action"]
	return {
		"farm_water":"浇灌", "farm_drain":"排水", "farm_fertilize":"施矿质肥", "farm_compost":"施堆肥",
		"farm_harvest":"采收", "medical_rest":"安排休息", "medical_drink":"补饮淡水",
	}.get(action, "加工一批" if op["kind"] == "batch" else "开始作业")

func _open_panel(panel: String, title_text: String, buttons: Array) -> void:
	game._hud.hide_dialogs()
	current_panel = panel
	var family := "bridge"
	match panel:
		"almanac": family = "chart"
		"farm", "breeding", "seaweed_rack": family = "growth"
		"oxygen", "fish_landing", "fish_pen", "eel_tank", "shrimp_pen", "animal": family = "water"
		_:
			if panel.begins_with("lab:"):
				family = "chemistry"
			elif panel == "installation":
				var record: Dictionary = game.simulation.construction.installations.get(selected_instance, {})
				var category: String = Catalog.get_equipment(record.get("equipment", "")).get("category", "")
				family = {"health": "medical", "agriculture": "growth", "chemistry": "chemistry", "aquaculture": "water"}.get(category, "bridge")
	game._hud.harbour_panel.set_family(family)
	var panel_size := Vector2(740, 380) if panel == "breeding" else Vector2(832, 550)
	var extent := panel_size * 0.5
	game._hud._place(game._hud.harbour_panel, 0.5, 0.5, 0.5, 0.5, -extent.x, -extent.y, extent.x, extent.y)
	game._hud.harbour_panel.display(title_text, "", buttons)
	_refresh_panel()

func _refresh_panel() -> void:
	var data = game.simulation
	_refresh_dispatch()
	var caption := ""
	var note := ""
	match current_panel:
		"population":
			var record: Dictionary = data.construction.installations.get(selected_instance, {})
			var definition := Catalog.get_equipment(record.get("equipment", ""))
			caption = "%s\n本设施提供 %d 个席位 · 船上人口 %d / %d" % [
				definition.get("description", ""), definition.get("population_capacity", 0),
				data.population.total(), data.population.capacity(data.construction)]
			note = data.population.intake_status(data.tick, data.construction)
		"decoration":
			var record: Dictionary = data.construction.installations.get(selected_instance, {})
			caption = Catalog.get_equipment(record.get("equipment", "")).get("description", "")
		"almanac":
			var climate = game.weather
			var wind_names := ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
			var direction: String = wind_names[roundi(climate.wind_degrees / 45.0) % 8]
			caption = "%s\n%s转%s · %s\n气温 %.1f°C · 水温 %.1f°C\n%s风 %.1f km/h · 相对湿度 %d%%\n降水 %.1f mm/h · 积雪 %.1f cm" % [
				climate.date_label, climate.solar_term, climate.next_solar_term, climate.weather_label(), climate.temperature_c,
				marine_temperature(), direction, climate.wind_kmh, climate.humidity, climate.precipitation_mm_per_hour, climate.snow_depth_cm]
			caption += "\n能见度 %.1f km · 有效波高 %.1f m\n霜厚 %.1f mm" % [climate.visibility_km, climate.significant_wave_m, climate.frost_depth_mm]
			note = "\n".join(climate.warnings())
			if not dispatch.weather_notice.is_empty():
				note = (note + "\n" + dispatch.weather_notice).strip_edges()
		"farm":
			var has_field: bool = data.fields.plots.has(selected_instance)
			caption = data.fields.crop_status(selected_instance, game.weather) if has_field else data.settlement.crop_status(game.weather)
			note = data.fields.status(selected_instance) if has_field else data.settlement.status
			_farm_top.update_reading(caption, note, data.fields.plots[selected_instance] if has_field else {
				"crop": data.settlement.crop, "growth": data.settlement.growth,
				"soil_kind": data.settlement.soil_kind, "moisture": data.settlement.moisture,
			})
			return
		"voyage_station":
			var gear := expedition_readiness()
			caption = "%s · 探索船 %d 级\n水下探索装置%s · 极地潜艇%s" % [
				"探索船坞已建成" if gear["dock"] else "探索船坞待建", gear["boat_quality"],
				"已接入" if gear["underwater_rig"] else "待安装", "已入列" if gear["upgraded_submarine"] else "待安装",
			]
		"breeding":
			_refresh_planters()
			var farm = data.settlement
			var crop: Dictionary = farm.CROPS[_breeding_species]
			caption = "%s样品 %d · 普通种子 %d · 留种 %d · 淡水 %d L" % [
				crop["name"], farm.inventory[crop["food"]], farm.inventory[crop["seed"]],
				farm.selected_seed_stock(_breeding_species), data.available_water(),
			]
			if _selected_pot == 0:
				note = "对照盆保留标准株。工具可拖到试验盆，也可拿起工具后点试验盆。"
			elif farm.selection_station_id == selected_instance:
				note = farm.selection_label(_breeding_species)
			elif farm.selection_preparation(selected_instance, _breeding_species).is_empty():
				note = farm.selection_label(_breeding_species) + "。依次放入样品、种子，再浇 2 L 淡水。"
		"animal":
			var item: Dictionary = data.construction.installations.get(selected_instance, {})
			var device: String = item.get("equipment", "")
			caption = AnimalCatalog.DEVICES.get(device, {}).get("description", "")
			note = data.aquaculture.animal_device_status(device, data.tick, selected_instance)
		"fish_landing":
			caption = data.aquaculture.fishing_summary(data.tick) + "\n" + data.aquaculture.pantry_summary()
			note = data.aquaculture.status
		"oxygen":
			caption = "%s\n舱内通风储备 %d / 12\n氧气 %d · 氮气 %d · 回风 %d" % [
				"管路辅助供氧" if data.assisted_ventilation else "开启舱口自然通风",
				data.cabin_oxygen, data.industry.inventory.get("oxygen_gas", 0), data.industry.inventory.get("nitrogen_gas", 0), data.industry.inventory.get("return_air", 0)]
			note = "管路停供且储备耗尽时，船员疲劳增加。"
		"installation":
			var item: Dictionary = data.construction.installations.get(selected_instance, {})
			var operation: Dictionary = Catalog.get_equipment(item.get("equipment", "" )).get("operation", {})
			var label: String = str(operation.get("action", ""))
			if operation.get("kind") == "industry":
				label = Industry.recipe_catalog().get(label, {}).get("name", label)
			if operation.get("kind") == "batch":
				label = "%s → %s" % [_material_line(operation["input"]), _material_line(operation["output"])]
			caption = "%s\n%s · 累计完成 %d 批" % [label, "舷侧浮式" if item.get("mode") == "floating" else "甲板固定", item.get("cycles", 0)]
			note = item.get("status", "")
		_:
			if current_panel.begins_with("lab:"):
				var identifier := current_panel.trim_prefix("lab:")
				if identifier == "isotope_analyzer":
					caption = data.industry.isotope_summary()
				elif identifier in ["air_separator", "gas_compressor", "scrubber"]:
					caption = _gas_summary(data.industry)
				var job: Dictionary = inspections.get(selected_instance, {})
				note = job.get("status", "")
				game._hud.harbour_panel.update_reading(caption, note)
				return
			var state = data.aquaculture
			var species: String = {"fish_pen":"mackerel", "eel_tank":"eel", "shrimp_pen":"shrimp", "seaweed_rack":"seaweed"}.get(current_panel, "")
			caption = state.pen_status(species, selected_instance)
			if not species.is_empty() and _aquaculture_top.visible:
				_aquaculture_top.update_reading(caption, state.status)
				_aquaculture_top.set_pen_state(state.pen_state(species, selected_instance))
				return
			if current_panel == "galley":
				caption = "可用热量 %d\n%s\n%s" % [data.industry.energy["heat"], state.pantry_summary(data.settlement.inventory), state.menu_summary()]
			note = state.status
	game._hud.harbour_panel.update_reading(caption, note)

func _material_line(items: Dictionary) -> String:
	var captions := PackedStringArray()
	for id: String in items:
		captions.append("%s ×%d" % [Catalog.materials().get(id, {}).get("name", id), items[id]])
	return "、".join(captions)

func on_action(action: String) -> void:
	var data = game.simulation
	var result := ""
	if action == "open_expedition_map":
		command("expedition")
		return
	if action.begins_with("voyage_blueprint:"):
		show_book(action.trim_prefix("voyage_blueprint:"))
		return
	if Aqua.ACTIONS.has(action):
		var worked: bool = data.aquaculture.action(action, data.tick, marine_temperature(), data.industry, data.settlement, Callable(), _exchange_water, selected_instance)
		if worked and watches.has(selected_instance) and action.begins_with("cook_"):
			watches[selected_instance]["active_until"] = game._daytime + 2.3
		result = data.aquaculture.status
	elif action.begins_with("farm_"):
		if data.fields.plots.has(selected_instance):
			if action == "farm_connect_pipe":
				data.fields.connect_irrigation(selected_instance, data)
			elif data.fields.action(selected_instance, action, data.settlement, game.weather, data.available_water(), data.industry, data):
				if action == "farm_water":
					data.take_water(data.fields.water_cost(selected_instance))
				_pulse(selected_instance)
			result = data.fields.status(selected_instance)
		elif action == "farm_harvest":
			game._harvest()
		else:
			game._warehouse_action(action)
	elif action.begins_with("recipe:"):
		var recipe := action.trim_prefix("recipe:")
		var item: Dictionary = data.construction.installations.get(selected_instance, {})
		var definition := Catalog.get_equipment(item.get("equipment", ""))
		var allowed: Array = LAB_ORDERS.get(item.get("equipment", ""), [definition.get("operation", {}).get("action", "")])
		if current_panel == "lab:legacy":
			allowed = ["hand_crank", "hand_generator", "heating", "sample", "screen_grit", "wash_salvage", "sort_washed_metals"]
		if recipe in allowed and recipe != "aerate_with_puffer":
			var success: bool = data.industry.execute(recipe)
			if success:
				if selected_instance == 0:
					_animate_starter(recipe)
				else:
					_pulse(selected_instance)
			result = data.industry.status
			inspections[selected_instance] = {"status": result}
	elif action.begins_with("dispatch:"):
		_show_dispatch(action.trim_prefix("dispatch:"))
	elif action.begins_with("stock_products:") or action == "receive_sealed_core":
		result = _apply_industrial_stock_action(action)
	elif action.begins_with("feedstock:"):
		var crop := action.trim_prefix("feedstock:")
		var stock: String = {"grain":"oilseed_feedstock", "potato":"starch_feedstock"}.get(crop, "")
		if not stock.is_empty() and int(data.settlement.inventory.get(crop, 0)) > 0 and data.industry.exchange_with_settlement({}, {stock:1}):
			data.settlement.inventory[crop] -= 1
			result = "已交接一份原料。"
		else:
			result = "农产库存不足或工艺料仓已满。"
	elif action.begins_with("animal:"):
		var item: Dictionary = data.construction.installations.get(selected_instance, {})
		var device: String = item.get("equipment", "")
		var control := action.trim_prefix("animal:")
		if data.aquaculture.animal_device_action(device, control, data.tick, data.industry, data.settlement, selected_instance) and control == "work":
			_pulse(selected_instance, 2.8)
		result = data.aquaculture.animal_device_status(device, data.tick, selected_instance)
	elif action.begins_with("gear:"):
		var fields := action.split(":")
		if fields.size() == 3:
			_start_fishing(fields[1], fields[2])
	elif action.begins_with("route:"):
		var fields := action.split(":")
		if fields.size() == 3:
			data.aquaculture.route_fishing_catch(fields[1], fields[2])
			result = data.aquaculture.status
	elif action == "oxygen:toggle":
		data.assisted_ventilation = not data.assisted_ventilation
	elif action == "oxygen:reserve":
		data.industry.execute("release_oxygen")
		result = data.industry.status
	elif action == "oxygen:pen":
		var pen_installation: Dictionary = data.construction.installations.get(selected_instance, {})
		var device := Catalog.get_equipment(pen_installation.get("equipment", ""))
		var area: String = device.get("operation", {}).get("action", current_panel)
		var species: String = PEN_SPECIES.get(area, "")
		var pen: Dictionary = data.aquaculture.pen_state(species, selected_instance)
		if not pen.is_empty() and int(pen["count"]) > 0 and int(pen["quality"]) < 92 and data.industry.withdraw("oxygen_gas", 1):
			pen["quality"] = mini(100, int(pen["quality"]) + 18)
			_pulse(selected_instance)
			result = "已补充一份氧气。"
		else:
			result = "增氧需要有活体、水质下降及一份低压氧气。"
	elif action == "work":
		var installation: Dictionary = data.construction.installations[selected_instance]
		var process: String = Catalog.get_equipment(installation["equipment"])["operation"]["action"]
		var fault: String = data.construction.action(selected_instance, data.industry, data.settlement, game.weather, data.available_water())
		if fault.is_empty() and process in ["farm_water", "medical_drink"]:
			data.take_water(5 if process == "farm_water" else 2)
		result = data.construction.installations[selected_instance]["status"]
	elif action == "auto_work":
		var item: Dictionary = data.construction.installations[selected_instance]
		data.construction.set_enabled(selected_instance, not item["active"])
		result = item["status"]
	if not result.is_empty():
		game._hud.notify(result)
	_refresh_panel()

func _exchange_water(amount: int) -> int:
	if game.simulation.available_water() < amount:
		return 0
	return game.simulation.take_water(amount)

func marine_temperature() -> float:
	return clampf(11.5 + game.weather.temperature_c * 0.45, 2.0, 30.0)

func _gas_summary(industry) -> String:
	var notes := PackedStringArray()
	for id in ["raw_air", "oxygen_gas", "nitrogen_gas", "compressed_oxygen", "return_air", "carbon_dioxide"]:
		var values: Dictionary = industry.material_properties(id)
		if not values.is_empty():
			var components := PackedStringArray()
			for symbol: String in values.get("composition_percent", {}):
				components.append("%s %d%%" % [symbol, values["composition_percent"][symbol]])
			notes.append("%s  %d / %d 份 · %.1f bar" % [Industry.item_name(id), values.get("amount", 0), values.get("capacity", 0), values.get("pressure_bar", 0)])
			if id in ["raw_air", "return_air"] and not components.is_empty():
				notes.append(" ".join(components))
	return "\n".join(notes)

func _start_fishing(method: String, target: String) -> void:
	var data = game.simulation
	var item: Dictionary = data.construction.installations.get(selected_instance, {})
	if FISHING_DEVICES.get(item.get("equipment", "")) != method:
		return
	if game.weather.sea_state() == "storm":
		game._hud.notify("风浪过大，收起钓具。")
		return
	var fault: String = data.aquaculture.fishing_fault(method, target, data.tick, selected_instance)
	if not fault.is_empty():
		game._hud.notify(fault)
	elif method == "rod":
		game._hud.harbour_panel.hide()
		_rod_station = selected_instance
		rod_panel.open_fishing(target, data.tick + selected_instance)
	elif data.aquaculture.land_fishing_catch(method, target, data.tick, selected_instance):
		_pulse(selected_instance, 2.6)
		game._hud.notify(data.aquaculture.status)
