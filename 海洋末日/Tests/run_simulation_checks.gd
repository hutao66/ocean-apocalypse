extends SceneTree

const Prototype := preload("res://Simulation/prototype_simulation.gd")

var _failures := 0


func _initialize() -> void:
	_test_water_loop()
	_test_renewable_water_loop()
	_test_electric_water_loop()
	_test_building()
	_test_net_placement()
	_test_debris_drift()
	_test_salvage()
	_test_net_capture()
	_test_round_trip()
	if _failures == 0:
		print("Prototype simulation checks passed.")
	quit(0 if _failures == 0 else 1)


func _test_water_loop() -> void:
	var simulation := Prototype.new(true)
	simulation.step()
	_check(simulation.source_water == Prototype.START_SOURCE_WATER, "Unassigned pump leaves the source unchanged")
	simulation.set_worker_assigned(true)
	simulation.set_filter_enabled(false)
	_step_many(simulation, 25)
	_check(simulation.raw_water == Prototype.RAW_CAPACITY, "Unfiltered seawater fills only the raw buffer")
	_check(simulation.tank_water == 0 and simulation.brine_water == 0, "Turning off the membrane never produces drinking water")
	_check(simulation.source_water == Prototype.START_SOURCE_WATER - Prototype.RAW_CAPACITY, "A full raw buffer stops the pump")
	simulation.set_filter_enabled(true)
	_step_many(simulation, 150)
	_check(simulation.tank_water == Prototype.TANK_CAPACITY, "Filter stops when the drinking-water tank reaches capacity")
	_check(simulation.brine_water == Prototype.TANK_CAPACITY, "Desalination accounts for the rejected brine")
	var delivered: int = simulation.take_water(Prototype.TANK_CAPACITY)
	_step_many(simulation, 100)
	_check(simulation.source_water == 0 and simulation.raw_water == 0, "Finite seawater feed empties and the remaining raw water is processed")
	_check(delivered + simulation.tank_water + simulation.brine_water == Prototype.START_SOURCE_WATER, "Both output streams and delivered water conserve total water")
	var freshwater_before: int = simulation.tank_water
	_step_many(simulation, 10)
	_check(simulation.tank_water == freshwater_before, "Dry feed prevents any further output")


func _test_building() -> void:
	var simulation := Prototype.new(true)
	_check(simulation.decks.size() == 25, "The starter deck has 5 by 5 cells")
	_check(simulation.buildings[Prototype.FILTER_CELL] == "filter", "The filter is a distinct machine on the deck")
	_check(not simulation.build(Vector2i(3, 3), "deck"), "A detached diagonal deck is rejected")
	_check(not simulation.build(Vector2i(0, 0), "net"), "A net cannot be placed inland or on another machine")
	_check(not simulation.build(Vector2i(1, 2), "crane"), "Cannot build a crane without enough metal")
	_check(simulation.wood == Prototype.START_WOOD and simulation.metal == Prototype.START_METAL, "Rejected builds leave inventory unchanged")
	_check(simulation.build(Vector2i(0, 3), "deck"), "Can extend the edge of the deck")
	_check(simulation.decks.has(Vector2i(0, 3)), "New deck joins the grid")
	_check(simulation.build(Vector2i(0, 4), "net"), "Can install a net in water next to a newly built shore edge")
	_check(simulation.wood == Prototype.START_WOOD - 6 and simulation.metal == Prototype.START_METAL - 1, "Construction debits exact costs once")


func _test_renewable_water_loop() -> void:
	var simulation := Prototype.new(true)
	_check(simulation.toggle_sea_intake().is_empty(), "Sea intake installs with starting salvage")
	_check(simulation.sea_intake_open and simulation.wood == Prototype.START_WOOD - 2 and simulation.metal == Prototype.START_METAL - 1, "Installing the intake debits its cost exactly once")
	simulation.set_worker_assigned(true)
	simulation.set_freshwater_valve(false)
	_step_many(simulation, 20)
	_check(simulation.raw_water == Prototype.RAW_CAPACITY and simulation.available_water() == 0, "A closed valve admits raw water but never fills the fresh tank")
	simulation.set_freshwater_valve(true)
	_step_many(simulation, 90)
	_check(simulation.take_water(Prototype.TANK_CAPACITY) == Prototype.TANK_CAPACITY, "An open valve resumes supplying the tank")
	_step_many(simulation, 100)
	_check(simulation.source_water == 0 and simulation.seawater_drawn > 0, "Sea intake replaces the finite reserve after it runs dry")
	_check(simulation.freshwater_total > 100 and simulation.brine_water == Prototype.BRINE_CAPACITY, "Extended operation stops at independent brine storage capacity")
	var brine_before := int(simulation.industry.inventory["brine"])
	_check(simulation.send_brine_to_workshop(), "A full brine storage can transfer a measured lot")
	_check(simulation.industry.inventory["brine"] == brine_before + 1 and simulation.brine_transferred == Prototype.BRINE_TRANSFER_LITERS, "Brine transfer credits industrial inventory once")
	_step_many(simulation, 5)
	_check(simulation.brine_water == Prototype.BRINE_CAPACITY and simulation.freshwater_total == Prototype.BRINE_CAPACITY + Prototype.BRINE_TRANSFER_LITERS, "Brine clearance resumes production and preserves its ledger")
	_check(simulation.toggle_sea_intake().is_empty() and not simulation.sea_intake_open, "The fitted intake can be isolated without another construction cost")
	var restored := Prototype.new()
	_check(restored.restore(simulation.snapshot()) and restored.sea_intake_installed and not restored.sea_intake_open and restored.seawater_drawn == simulation.seawater_drawn, "Saved seawater totals and valve state round-trip")


func _test_net_placement() -> void:
	for side: Vector2i in Prototype.CARDINAL_DIRECTIONS:
		var simulation := Prototype.new(true)
		var shoreline := side * 2
		var water := side * 3
		_check(not simulation.build(shoreline, "net"), "Nets do not occupy deck cells")
		_check(not simulation.build(water + side, "net"), "Nets require a directly adjacent deck")
		_check(simulation.can_build(water, "net") and simulation.water_edge(water) == side, "Preview finds the shoreline bearing on every side")
		_check(simulation.build(water, "net") and simulation.water_edge(water) == side and not simulation.decks.has(water), "Built nets stay outside the raft on all four sides")
		_check(not simulation.build(water, "deck"), "Extensions must not cover installed nets")
		_check(not simulation.build_failure_reason(water + side, "deck").is_empty(), "Extensions preserve an open water tile in front of each net")

	var channel := Prototype.new(true)
	channel.wood = 25
	_check(channel.build(Vector2i(0, 3), "net"), "A net can work from a berth that opens to sea")
	for cell: Vector2i in [Vector2i(1, 3), Vector2i(1, 4), Vector2i(1, 5), Vector2i(-1, 3), Vector2i(-1, 4)]:
		_check(channel.build(cell, "deck"), "Deck extensions can leave an open channel beside a net")
	_check(not channel.build(Vector2i(0, 5), "deck"), "Deck extensions cannot close the end of a net's water channel")


func _test_electric_water_loop() -> void:
	var simulation := Prototype.new(true)
	simulation.set_worker_assigned(true)
	_check(simulation.toggle_pump_motor().is_empty() and not simulation.worker_assigned, "Electric drive frees the pump's worker")
	simulation.set_worker_assigned(true)
	_check(not simulation.worker_assigned, "A connected motor keeps the manual pump disengaged")
	var charge := int(simulation.industry.energy["electric"])
	_step_many(simulation, Prototype.PUMP_MOTOR_CYCLE * (charge + 3))
	_check(simulation.available_water() == charge and simulation.industry.energy["electric"] == 0, "Each powered batch consumes one unit and outages stop production")
	_check(simulation.industry.electric_delivered == charge and simulation.industry.energy_balance_closed(), "The electric load is accounted outside of conversion losses")
	var restored := Prototype.new()
	_check(restored.restore(simulation.snapshot()) and restored.electric_pump_on and restored.industry.electric_delivered == charge, "Powered pumps and their ledger survive a save")
	_check(restored.toggle_pump_motor().is_empty() and not restored.electric_pump_on, "The installed drive can be disengaged without another build")
	restored.set_worker_assigned(true)
	_step_many(restored, 4)
	_check(restored.available_water() > charge, "The pump can resume from human power during an outage")


func _test_debris_drift() -> void:
	var simulation := Prototype.new(true)
	_check(simulation.debris.size() == 3, "Only a few irregularly placed debris items start in the stream")
	var first_position: Vector2 = simulation.debris[1]["position"]
	_check(simulation.build(Vector2i(-3, 1), "deck"), "The expanded shore can be built in the current's path")
	_step_many(simulation, 10)
	var drifted_position: Vector2 = simulation.debris[1]["position"]
	_check(drifted_position.x - first_position.x > 0.35, "Debris follows the current across fixed steps")
	_step_many(simulation, 16)
	var arrival: Vector2 = simulation.debris[4]["position"]
	_check(arrival.x < -9.0, "A new item enters from the upstream side")
	var run_stayed_clear := true
	var passed_platform := false
	for _step in range(580):
		simulation.step()
		for item: Dictionary in simulation.debris.values():
			var position: Vector2 = item["position"]
			if simulation.decks.has(Vector2i(roundi(position.x), roundi(position.y))):
				run_stayed_clear = false
				break
		if simulation.debris.has(1) and simulation.debris[1]["position"].x > 3.0:
			passed_platform = true
	_check(run_stayed_clear and passed_platform, "Debris flows around added deck cells and then continues downstream")
	_check(not simulation.debris.has(1) and simulation.debris.size() > 0, "Old debris leaves the pass while new items keep coming")
	_check(simulation.wood == Prototype.START_WOOD - 2 and simulation.metal == Prototype.START_METAL, "Uncollected debris earns no salvage")


func _test_salvage() -> void:
	var simulation := Prototype.new(true)
	_check(simulation.salvage(3), "Can retrieve a visible floating metal item")
	_check(not simulation.salvage(3) and simulation.metal == Prototype.START_METAL + 3, "The same wreck cannot be credited twice")
	_check(simulation.build(Vector2i(-2, 2), "crane"), "Manual salvage supplies construction materials for a crane")
	var wood_before: int = simulation.wood
	_step_many(simulation, 3)
	_check(simulation.wood == wood_before, "Installed devices leave debris untouched with automation disabled")
	simulation.set_auto_salvage(true)
	_step_many(simulation, 3)
	var crane_cell := Vector2i(-2, 2)
	_check(simulation.salvage_jobs.has(crane_cell), "A crane starts an observable timed collection job")
	var target: int = simulation.salvage_jobs[crane_cell]["target_id"]
	_check(simulation.debris.has(target) and simulation.wood == wood_before, "The inventory stays unchanged while the crane is working")
	_check(not simulation.salvage(target), "Manual salvage cannot claim the crane's load")
	simulation.set_auto_salvage(false)
	var steps_remaining: int = simulation.salvage_jobs[crane_cell]["end_tick"] - simulation.tick
	_step_many(simulation, steps_remaining - 1)
	_check(simulation.debris.has(target) and simulation.wood == wood_before, "The crane retains the item until the final tick")
	simulation.step()
	_check(simulation.wood > wood_before, "A crane collects a nearby item into the same inventory as manual salvage")
	_check(not simulation.debris.has(target) and not simulation.salvage_jobs.has(crane_cell), "Disabling automation lets in-progress work complete")
	var net_simulation := Prototype.new(true)
	var net_cell := Vector2i(-2, 3)
	_check(net_simulation.build(net_cell, "net"), "Can install an edge net in the water")
	var before_net: int = net_simulation.debris.size()
	net_simulation.step()
	_check(net_simulation.debris.size() == before_net and net_simulation.is_debris_claimed(3), "A newly installed net captures floating cargo without enabling the crane")
	var net_steps: int = net_simulation.salvage_jobs[net_cell]["end_tick"] - net_simulation.tick
	_step_many(net_simulation, net_steps)
	_check(net_simulation.debris.size() == before_net - 1 and not net_simulation.salvage(3), "A net commits its claim once at the end of the operation")

	var overlap := Prototype.new(true)
	overlap.salvage(3)
	overlap.debris[2]["position"] = Vector2(-2.10, 3.25)
	overlap.build(net_cell, "net")
	overlap.build(crane_cell, "crane")
	overlap.set_auto_salvage(true)
	overlap.step()
	_check(overlap.salvage_jobs.size() == 2, "Both devices can work in overlapping water")
	_check(overlap.salvage_jobs[net_cell]["target_id"] != overlap.salvage_jobs[crane_cell]["target_id"], "Two devices cannot claim one piece")


func _test_net_capture() -> void:
	var approaching := Prototype.new(true)
	var approaching_cell := Vector2i(0, -3)
	_check(approaching.build(approaching_cell, "net"), "A north-facing net can be built alongside the current")
	approaching.debris[1]["position"] = Vector2(-0.54, -3.25)
	approaching.step()
	_check(approaching.is_debris_claimed(1), "The regular drift update catches an object as it reaches the deployed opening")

	var simulation := Prototype.new(true)
	var net_cell := Vector2i(0, -3)
	var second_cell := Vector2i(1, -3)
	_check(simulation.build(net_cell, "net") and simulation.build(second_cell, "net"), "The two nets mount facing north")
	_check(simulation.net_salvage_enabled(net_cell) and simulation.net_salvage_enabled(second_cell), "New nets start enabled even while the crane is disabled")
	_check(simulation.set_net_salvage(second_cell, false) and not simulation.set_net_salvage(Vector2i.ZERO, true), "An individual net control refuses a non-net cell")
	simulation.debris[1]["position"] = Vector2(0.85, -3.27)
	simulation.debris[2]["position"] = Vector2(0.85, -3.81)
	simulation.debris[3]["position"] = Vector2(1.1, -3.16)
	simulation.tick += 1
	var origins: Dictionary[int, Vector2] = {
		1: Vector2(-0.85, -3.27), 2: Vector2(-0.85, -3.81), 3: Vector2(0.9, -3.16),
	}
	simulation._step_salvage_devices(origins)
	_check(simulation.is_debris_claimed(1) and simulation.debris[1]["position"].x < 0.0, "Swept capture retains a fast object at contact even when both endpoints miss the opening")
	_check(not simulation.is_debris_claimed(2), "A parallel track past the seaward rail remains outside the capture volume")
	_check(not simulation.is_debris_claimed(3), "Disabling one net leaves cargo in its aperture untouched")
	_check(simulation.set_net_salvage(net_cell, false), "A net can pause while carrying a reserved object")
	var clone := Prototype.new()
	_check(clone.restore(JSON.parse_string(JSON.stringify(simulation.snapshot()))), "An in-flight swept claim survives JSON restore")
	_check(not clone.net_salvage_enabled(net_cell) and not clone.net_salvage_enabled(second_cell), "Each net retains its independent setting")
	var before := clone.wood
	_step_many(clone, Prototype.SALVAGE_DEVICES["net"]["duration"])
	_check(clone.wood == before + 3 and not clone.salvage(1), "A paused loaded net finishes its saved operation and pays once")
	var legacy := simulation.snapshot()
	legacy["version"] = 8
	legacy["auto_salvage"] = true
	legacy.erase("net_salvage")
	_check(clone.restore(legacy) and clone.net_salvage_enabled(net_cell) and clone.net_salvage_enabled(second_cell), "An existing save keeps the previous shared enable setting")
	legacy["auto_salvage"] = false
	_check(clone.restore(legacy) and not clone.net_salvage_enabled(net_cell) and not clone.net_salvage_enabled(second_cell), "Disabled nets from an existing save stay disabled")


func _test_round_trip() -> void:
	var simulation := Prototype.new(true)
	simulation.set_worker_assigned(true)
	simulation.set_filter_enabled(false)
	simulation.salvage(3)
	simulation.build(Vector2i(-2, 2), "crane")
	simulation.set_auto_salvage(true)
	_step_many(simulation, 4)
	var encoded := JSON.stringify(simulation.snapshot(), "", false, true)
	var loaded := Prototype.new()
	_check(loaded.restore(JSON.parse_string(encoded)), "JSON save restores water, deck, debris, and jobs")
	_check(loaded.raw_water == simulation.raw_water and not loaded.filter_enabled, "Save restores separate raw water and filter state")
	_check(loaded.auto_salvage and loaded.worker_assigned, "Save restores the worker and automation controls")
	_check(not loaded.salvage_jobs.is_empty() and loaded.salvage_jobs == simulation.salvage_jobs, "In-progress jobs retain claims and timers after loading")
	simulation.set_filter_enabled(true)
	loaded.set_filter_enabled(true)
	_step_many(simulation, 80)
	_step_many(loaded, 80)
	_check(loaded.snapshot() == simulation.snapshot(), "Original and loaded simulation evolve identically")
	var before: Dictionary = loaded.snapshot()
	var broken: Dictionary = before.duplicate(true)
	broken["raw_water"] = Prototype.RAW_CAPACITY + 1
	_check(not loaded.restore(broken) and loaded.snapshot() == before, "A rejected save does not mutate the game")

	var old_save: Dictionary = Prototype.new(true).snapshot()
	old_save["version"] = 1
	old_save.erase("salvage_jobs")
	for old_building: Array in old_save["buildings"]:
		old_building.pop_back()
	old_save["buildings"].append([2, 2, "net", 1])
	old_save["wood"] -= 4
	old_save["metal"] -= 1
	old_save["debris"] = [[1, "wood", -3.4, 1.5], [2, "crate", -1.6, 3.5], [3, "metal", 1.5, 3.6]]
	_check(loaded.restore(old_save), "Saves with static debris still load")
	_check(loaded.buildings.get(Vector2i(2, 3)) == "net" and not loaded.buildings.has(Vector2i(2, 2)), "An old deck-mounted net moves to adjacent water")
	_check(loaded.water_edge(Vector2i(2, 3)) == Vector2i(0, 1) and loaded.wood == old_save["wood"], "Legacy net migration preserves its correct cost and waterward bearing")
	var old_position: Vector2 = loaded.debris[1]["position"]
	loaded.step()
	_check(loaded.debris[1]["position"] != old_position, "Debris from an old save joins the current")


func _step_many(simulation: RefCounted, count: int) -> void:
	for _index in range(count):
		simulation.step()


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		printerr(description)
