extends SceneTree

const Game := preload("res://Scenes/Main/main.tscn")
const World := preload("res://Simulation/prototype_simulation.gd")
const Catalog := preload("res://Data/Construction/equipment_catalog.gd")
const AnimalTools := preload("res://Data/Aquaculture/animal_industry_catalog.gd")
const Routes := preload("res://Simulation/Exploration/expedition_simulation.gd")
const DISTRICTS := {
	"chemistry": Rect2i(-26, -24, 17, 23),
	"energy": Rect2i(-26, 2, 17, 18),
	"agriculture": Rect2i(10, -22, 17, 19),
	"aquaculture": Rect2i(10, 4, 17, 20),
	"health": Rect2i(-8, 11, 17, 13),
	"logistics": Rect2i(-8, -24, 17, 15),
	"companions": Rect2i(4, 4, 3, 3),
	"decor": Rect2i(-7, 5, 8, 2),
}
const HARBOUR_EQUIPMENT := {
	"expedition_dock": Vector2i(-8, -4),
	"trade_port": Vector2i(-6, -4),
	"survey_boat": Vector2i(-3, -4),
	"survey_cutter": Vector2i(-1, -5),
	"dive_rig": Vector2i(2, -4),
	"survey_submarine": Vector2i(3, -5),
	"polymer_recovery_bench": Vector2i(-6, -1),
}
const RESIDENT_WHARF := Rect2i(-8, 24, 17, 2)
const RESIDENT_BUILDINGS := {
	"weather_station": ["deck", Vector2i(-8, 24)],
	"observatory": ["deck", Vector2i(-4, 24)],
	"opera_house": ["deck", Vector2i(3, 24)],
	"shelter_small": ["floating", Vector2i(-7, 26)],
	"shelter_medium": ["floating", Vector2i(-2, 26)],
	"shelter_large": ["floating", Vector2i(4, 26)],
}
const TREE_PLANTER_SITE := Vector2i(27, -13)

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = Game.instantiate()
	game.simulation = World.new(true)
	root.add_child(game)
	game.set_process(false)
	game._set_speed(0)
	var world: World = game.simulation
	world.build_limit = world.Construction.MAX_GRID
	world.wood = 5000
	world.metal = 5000
	_prepare_stocks(world)
	game.weather.set_start_date(2026, 5, 17, 8)
	for part: String in ["intake_screen", "pump_rotary", "filter_cartridge", "outlet", "drive_belt", "connection_set"]:
		world.station.put_part(part)
	_expect(world.station.test_ports() and world.build_station().is_empty(), "The main deck has a working membrane station.")
	world.station.connected = world.station.built
	_build_walkways(world)
	_expect(world.build(Vector2i(6, 3), "crane"), "Harbour deck crane")
	_expect(world.build(Vector2i(28, 2), "net"), "East perimeter collection net")

	var occupied: Dictionary = game._harbour.deck_reservations()
	var placed := {}
	for group: String in DISTRICTS:
		_place_district(world, group, DISTRICTS[group], occupied, placed)
	_place(world, "tree_planter", "floating", TREE_PLANTER_SITE, occupied, placed)
	for id: String in HARBOUR_EQUIPMENT:
		_place(world, id, "deck" if id == "polymer_recovery_bench" else "floating", HARBOUR_EQUIPMENT[id], occupied, placed)
	for id: String in RESIDENT_BUILDINGS:
		var placement: Array = RESIDENT_BUILDINGS[id]
		_place(world, id, placement[0], placement[1], occupied, placed)
	_expect(placed.size() == Catalog.equipment().size(), "Each blueprint has a physical installation.")
	if failed:
		quit(1)
		return

	world.fields.sync(world.construction.installations, world.tick)
	var paddy: int = placed["rice_paddy"]
	_expect(world.fields.connect_irrigation(paddy, world), "Paddy irrigation")
	_expect(world.fields.action(paddy, "farm_rice", world.settlement, game.weather), "Paddy planted")
	_expect(world.fields.action(paddy, "farm_water", world.settlement, game.weather), "Paddy valve")
	_expect(world.fields.action(placed["mushroom_cellar"], "farm_mushroom", world.settlement, game.weather, 0, world.industry, world), "Mushroom cellar inoculated")
	_expect(world.fields.action(placed["tree_planter"], "farm_tree", world.settlement, game.weather, 0, world.industry, world), "Tree planter sown")
	var pens := {}
	for entry in [["mackerel", "fish_pen"], ["shrimp", "shrimp_pen"], ["eel", "eel_generator"], ["seaweed", "seaweed_rack"]]:
		pens[placed[entry[1]]] = entry[0]
	world.aquaculture.set_pen_installations(pens)
	world.aquaculture.set_facilities({"fish_pen":1, "shrimp_pen":1, "eel_tank":1, "seaweed_rack":1, "galley":1, "fishing":1})
	for instance: int in pens:
		var species: String = pens[instance]
		var supply: String = world.Aquaculture.Catalog.PENS[species]["juvenile"]
		world.aquaculture.inventory[supply] = 3
		_expect(world.aquaculture.action("stock_" + species, world.tick, 18.0, world.industry, world.settlement, Callable(), Callable(), instance), "Stocked " + species)
	for record: String in Routes.FIELD_RECORDS:
		world.expedition.discoveries[record] = 1
	game._harbour.trade.credit = 650
	game._harbour.trade.reputation = 1
	_expect(world.population.restore({"ordinary": 6}), "The review district starts with six ordinary residents.")
	for id in ["xia_he", "zhu_hui"]:
		_expect(world.population.recruit(id, world, game._harbour.trade), "Review resident joined: " + id)
	_expect(world.population.contact_status("lin_che", world, game._harbour.trade)["state"] == "ready", "Lin Che can be recruited during review.")
	_expect(world.population.contact_status("qin_yan", world, game._harbour.trade)["state"] == "locked", "Qin Yan shows a locked recruitment during review.")
	game._arrival._status = "complete"
	var saved := JSON.new()
	saved.data = JSON.parse_string(JSON.stringify(game._game_snapshot()))
	_expect(game._restore_game(saved.data), "The full checkpoint loads through gameplay.")
	_expect(game._harbour.models.size() == placed.size(), "Every installed item loads a world model.")
	if not failed:
		_expect(ResourceSaver.save(saved, game.REVIEW_TEMPLATE) == OK, "Checkpoint file")
		print("Installed %d devices in %d districts across %d deck cells." % [placed.size(), Catalog.GROUPS.size(), world.decks.size()])
	quit(int(failed))


func _prepare_stocks(world: World) -> void:
	for id: int in world.debris.keys():
		world.salvage(id)
	for item: String in Catalog.materials():
		world.construction.import_material(item, 750)
	for item: String in world.industry.inventory:
		if item == "mixed_ore":
			continue
		var count := int(world.industry.inventory[item])
		var supply := mini(12, world.industry.inventory_capacity(item)) - count
		if supply > 0:
			world.industry.deposit(item, supply)
	for item: String in world.settlement.inventory:
		world.settlement.inventory[item] = maxi(12, world.settlement.inventory[item])
	for item: String in world.aquaculture.inventory:
		if item in world.Aquaculture.Catalog.RECIPES:
			world.aquaculture.inventory[item] = 2
	for device: Dictionary in AnimalTools.DEVICES.values():
		var diet: String = device["diet"]
		if world.aquaculture.inventory.has(diet):
			world.aquaculture.inventory[diet] = 12
	world.settlement.nutrition = 64.0
	world.industry.accept_electric_generation(62)
	world.tank_water = 68
	world.brine_water = 68
	world.freshwater_total = 68
	world.source_water = world.START_SOURCE_WATER - 2 * world.freshwater_total
	world.toggle_sea_intake()
	world.toggle_pump_motor()
	world.toggle_pump_motor()


func _build_walkways(world: World) -> void:
	var pending := {}
	var walks := DISTRICTS.values()
	walks.append(RESIDENT_WHARF)
	for district: Rect2i in walks:
		for x in range(district.position.x, district.end.x):
			for z in range(district.position.y, district.end.y):
				pending[Vector2i(x, z)] = true
	for x in range(-27, 28):
		for z in [1, 2]:
			pending[Vector2i(x, z)] = true
	for x in [0, 1]:
		for z in range(-2, 25):
			pending[Vector2i(x, z)] = true
	for x in range(-8, 7):
		for z in range(-2, 4):
			pending[Vector2i(x, z)] = true
	for x: int in [-10, 9]:
		for z in range(-24, 25):
			pending[Vector2i(x, z)] = true
	for x in [-9, 8]:
		pending[Vector2i(x, -14)] = true
	for cell: Vector2i in pending.keys():
		if world.station.site_occupied(cell):
			pending.erase(cell)
	var queue: Array[Vector2i] = []
	queue.assign(world.decks.keys())
	var index := 0
	while index < queue.size():
		var here := queue[index]
		index += 1
		for side: Vector2i in world.CARDINAL_DIRECTIONS:
			var next := here + side
			if not pending.has(next):
				continue
			pending.erase(next)
			if not world.decks.has(next):
				if world.build(next, "steel_deck"):
					queue.append(next)
				elif not world.station.site_occupied(next):
					_expect(false, "Build steel deck at %s: %s" % [next, world.build_failure_reason(next, "steel_deck")])
	_expect(pending.is_empty(), "Unconnected floor tiles: " + str(pending.keys().slice(0, 8)))


func _place_district(world: World, group: String, district: Rect2i, occupied: Dictionary, placed: Dictionary) -> void:
	var ids: Array[String] = []
	for id: String in Catalog.equipment():
		var blueprint := Catalog.get_equipment(id)
		if blueprint["category"] == group and not blueprint.get("floating_only", false):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var first: Vector2i = Catalog.get_equipment(a)["footprint"]
		var second: Vector2i = Catalog.get_equipment(b)["footprint"]
		return first.y > second.y if first.y != second.y else first.x > second.x
	)
	var cursor := district.position
	var row_depth := 0
	for id in ids:
		var size: Vector2i = Catalog.get_equipment(id)["footprint"]
		if cursor.x + size.x > district.end.x:
			cursor = Vector2i(district.position.x, cursor.y + row_depth + 1)
			row_depth = 0
		_expect(cursor.y + size.y <= district.end.y, "District space for " + id)
		_place(world, id, "deck", cursor, occupied, placed)
		cursor.x += size.x + 1
		row_depth = maxi(row_depth, size.y)


func _place(world: World, id: String, mode: String, cell: Vector2i, occupied: Dictionary, placed: Dictionary) -> void:
	var fault := world.construction.build(id, mode, cell, world.decks, occupied, world.steel_decks)
	_expect(fault.is_empty(), "%s at %s: %s" % [id, cell, fault])
	if fault.is_empty():
		placed[id] = world.construction.latest_id


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)

