extends SceneTree

const Expedition := preload("res://Simulation/Exploration/expedition_simulation.gd")
const ExpeditionPanel := preload("res://Scenes/Exploration/expedition_panel.gd")
const Industry := preload("res://Simulation/Industry/industry_simulation.gd")

var _failures := 0
var _unloads := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_voyage_and_storage()
	_check_tide_and_tools()
	_check_weather_and_reload()
	_check_equipment_progression()
	_check_world_relocation()
	_check_panel_commands()
	if _failures == 0:
		print("Expedition checks passed for routes, tide, tool selection, extraction, cargo, UI commands and saved progress.")
	quit(_failures)


func _check_voyage_and_storage() -> void:
	var voyage := Expedition.new()
	var industry := Industry.new()
	var initial: int = industry.inventory["shore_grit"]
	voyage.resources_returned.connect(_record_unload)
	_check(voyage.launch("shoal", "direct", "sampling") and voyage.phase == "outbound", "A planned expedition leaves port and reserves the ship")
	_check(not voyage.extract("shore_grit"), "Cargo cannot be obtained at departure")
	voyage.advance_seconds(294.0)
	_check(voyage.phase == "outbound" and voyage.cargo.is_empty(), "Passage takes simulation time")
	voyage.advance_seconds(6.0)
	_check(voyage.phase == "arrived" and voyage.start_survey(), "Landing starts a distinct survey")
	voyage.advance_seconds(180.0)
	_check(voyage.phase == "ready" and voyage.extract("shore_grit"), "Survey permits extraction with a compatible kit")
	voyage.advance_seconds(234.0)
	_check(voyage.cargo.is_empty(), "An unfinished extraction cannot grant its resources")
	voyage.advance_seconds(6.0)
	_check(voyage.cargo.get("shore_grit") == 4 and voyage.remaining["shoal"]["shore_grit"] == 20, "The completed batch moves four units into cargo and debits the site")
	_check(voyage.cargo_kg() == 16 and not voyage.unload("shore_grit", industry.deposit), "Tools and material have mass, and a remote vessel cannot unload to the platform")
	_check(voyage.start_return(), "Successful extraction can return to the platform")
	voyage.advance_seconds(300.0)
	_check(voyage.phase == "port" and industry.inventory["shore_grit"] == initial, "Cargo stays on the ship until unloaded")
	_check(not voyage.unload("shore_grit", _reject_cargo) and voyage.cargo.get("shore_grit") == 4 and _unloads == 0, "A warehouse refusal leaves cargo on the boat")
	_check(voyage.unload("shore_grit", industry.deposit) and voyage.cargo.is_empty() and _unloads == 4, "An accepted delivery unloads and emits one notification")
	_check(not voyage.unload("shore_grit", industry.deposit) and industry.inventory["shore_grit"] == initial + 4 and industry.mass_balance_closed(), "Repeated unload cannot duplicate items or alter the materials ledger")
	_check(voyage.launch("shoal", "direct", "sampling"), "A new trip can depart after unloading")
	voyage.advance_seconds(300.0)
	_check(voyage.phase == "ready" and voyage.remaining["shoal"]["shore_grit"] == 20, "A return visit remembers surveys and finite stocks")


func _check_tide_and_tools() -> void:
	var voyage := Expedition.new()
	voyage.advance_seconds(1200.0)
	_check(voyage.launch("shoal", "direct", "quarry"), "The wrong kit still permits surveying")
	voyage.advance_seconds(300.0)
	_check(voyage.start_survey(), "Low tide permits work in the shoal")
	voyage.advance_seconds(180.0)
	_check(not voyage.extract("shore_grit") and voyage.notice.contains("筛盘"), "Tool mismatch explains the missing gear")
	voyage.advance_seconds(120.0)
	_check(not voyage.start_return() and voyage.tide_minutes_remaining() == 30, "The boat waits for the next low-tide exit")
	voyage.advance_seconds(1800.0)
	_check(voyage.start_return(), "The same vessel can leave once its channel reopens")
	var quarry := Expedition.new()
	_check(quarry.launch("ridge", "direct", "quarry"), "A distinct terrestrial route supports mineral tools")
	quarry.advance_seconds(480.0)
	quarry.start_survey()
	quarry.advance_seconds(180.0)
	quarry.extract("iron_oxide")
	quarry.advance_seconds(420.0)
	quarry.extract("iron_oxide")
	quarry.advance_seconds(420.0)
	_check(quarry.cargo.get("iron_oxide") == 5 and quarry.cargo_kg() == 40, "A partial second batch respects the combined equipment and cargo capacity")
	_check(not quarry.extract("iron_oxide") and quarry.notice.contains("载重"), "A full ship cannot load beyond its capacity")
	var obsidian := Expedition.new()
	obsidian.launch("ridge", "direct", "quarry")
	obsidian.advance_seconds(480.0)
	obsidian.start_survey()
	obsidian.advance_seconds(180.0)
	_check(obsidian.extract("obsidian"), "The quarry also exposes a separate obsidian seam")
	obsidian.advance_seconds(360.0)
	_check(obsidian.cargo.get("obsidian") == 3, "An obsidian batch is stored as construction material cargo")
	var shoal := Expedition.new()
	shoal.advance_seconds(1200.0)
	shoal.launch("shoal", "direct", "sampling")
	shoal.advance_seconds(300.0)
	shoal.start_survey()
	shoal.advance_seconds(180.0)
	shoal.extract("silica")
	shoal.advance_seconds(180.0)
	var carried_progress := shoal.elapsed
	_check(carried_progress > 0.0 and shoal.cargo.is_empty(), "High tide pauses an already started extraction")
	shoal.advance_seconds(1800.0)
	_check(shoal.elapsed > carried_progress and shoal.phase == "extracting", "Low tide resumes the existing extraction")
	shoal.advance_seconds(180.0)
	_check(shoal.cargo.get("silica") == 3, "The interrupted operation completes with its original payout")


func _check_weather_and_reload() -> void:
	var crossing := Expedition.new()
	crossing.advance_seconds(6.0, "storm")
	_check(not crossing.launch("wreck", "sheltered", "salvage"), "A storm stops new departures even along sheltered routes")
	crossing.advance_seconds(6.0, "calm")
	crossing.launch("wreck", "direct", "salvage")
	crossing.advance_seconds(60.0, "storm")
	_check(crossing.elapsed == 0.0 and crossing.minutes_remaining() == -1, "An exposed vessel holds position in a storm")
	var resumed_crossing := Expedition.new()
	var archived_crossing: Dictionary = JSON.parse_string(JSON.stringify(crossing.snapshot()))
	_check(resumed_crossing.restore(archived_crossing) and resumed_crossing.snapshot() == crossing.snapshot(), "A suspended departure restores to its canonical in-memory snapshot")
	_check(resumed_crossing.remaining["ridge"]["iron_oxide"] is int, "Site reserves are restored as integer quantities")
	crossing.advance_seconds(240.0, "calm")
	_check(crossing.phase == "arrived", "The stopped vessel resumes passage once the storm passes")
	var voyage := Expedition.new()
	voyage.advance_seconds(6.0, "rough")
	_check(not voyage.launch("wreck", "direct", "salvage"), "Rough weather closes direct departure")
	_check(voyage.launch("wreck", "sheltered", "salvage"), "Sheltered sea travel remains available")
	voyage.advance_seconds(420.0, "rough")
	_check(voyage.start_survey(), "Marine exploration locates its own debris field")
	voyage.advance_seconds(120.0, "rough")
	_check(voyage.extract("salvage_mix"), "A salvage kit supports a separate source of material")
	voyage.advance_seconds(108.0, "rough")
	var reloaded := Expedition.new()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(voyage.snapshot()))
	_check(reloaded.restore(saved) and reloaded.phase == "extracting" and is_equal_approx(reloaded.elapsed, 108.0), "A JSON round trip retains active work progress")
	var damaged := saved.duplicate(true)
	damaged["operation"] = "iron_oxide"
	_check(not reloaded.restore(damaged), "Incompatible archived operations are rejected")
	reloaded.advance_seconds(132.0, "rough")
	_check(reloaded.cargo.get("salvage_mix") == 3 and reloaded.start_return(), "Resumed work pays once and allows departure")
	reloaded.advance_seconds(420.0, "rough")
	var docked := Expedition.new()
	var archived_cargo: Dictionary = JSON.parse_string(JSON.stringify(reloaded.snapshot()))
	_check(docked.restore(archived_cargo) and docked.snapshot() == reloaded.snapshot(), "Returning cargo survives a JSON save before unloading")
	_check(docked.cargo.get("salvage_mix") is int and docked.remaining["wreck"]["salvage_mix"] is int, "Cargo and depleted reserves retain their integer quantities")
	var industry := Industry.new()
	_check(docked.unload("salvage_mix", industry.deposit) and docked.cargo.is_empty(), "The recovered cargo can unload into the regular inventory")


func _check_equipment_progression() -> void:
	var voyage := Expedition.new()
	var equipment := {"dock": false, "boat_quality": 0, "underwater_rig": false, "upgraded_submarine": false}
	voyage.bind_progression(func() -> Dictionary: return equipment)
	_check(not voyage.launch("wreck", "direct", "salvage") and voyage.notice.contains("探险码头"), "Surface exploration requires a built dock")
	_check(not voyage.launch("drowned_city", "direct", "dive") and voyage.notice.contains("水下探险装置"), "Submerged Zhoushan requires its underwater rig")
	equipment["dock"] = true
	_check(not voyage.launch("shoal", "direct", "sampling") and voyage.notice.contains("1 级"), "A dock alone does not provide a usable boat")
	equipment["boat_quality"] = 1
	_check(voyage.launch_fault("shoal", "direct", "sampling").is_empty() and voyage.launch_fault("ridge", "direct", "quarry").contains("2 级"), "A coastal boat cannot reach a distant island")
	equipment["boat_quality"] = 2
	_check(voyage.launch_fault("ridge", "direct", "quarry").is_empty(), "The ocean-going boat unlocks the distant island")
	_check(not voyage.launch(Expedition.ANTARCTIC_ARCHIVE, "direct", "dive") and voyage.notice.contains("升级潜艇"), "Antarctic trips require a submarine upgrade")
	equipment["underwater_rig"] = true
	_check(voyage.launch("drowned_city", "direct", "dive"), "A shallow dive uses the existing rig without a submarine")
	var legacy := voyage.snapshot()
	legacy["version"] = 2
	legacy["stock"]["drowned_city"].erase("city_plastic")
	var restored := Expedition.new()
	_check(restored.restore(legacy) and restored.remaining["drowned_city"]["city_plastic"] == 15, "Old expedition saves gain the new recovery point")
	restored.bind_progression(func() -> Dictionary: return equipment)
	equipment["dock"] = false
	equipment["underwater_rig"] = false
	restored.advance_seconds(540.0)
	_check(restored.start_return(), "An active voyage can still return after equipment becomes unavailable")
	restored.advance_seconds(540.0)
	equipment["upgraded_submarine"] = true
	_check(not restored.launch(Expedition.ANTARCTIC_ARCHIVE, "direct", "dive"), "The polar submarine requires its dock")
	equipment["dock"] = true
	_check(restored.launch(Expedition.ANTARCTIC_ARCHIVE, "direct", "dive"), "The upgraded submarine and dock permit departure")


func _check_world_relocation() -> void:
	var voyage := Expedition.new()
	var equipment := {"dock": true, "boat_quality": 1}
	voyage.bind_progression(func() -> Dictionary: return equipment)
	_check(not voyage.relocate("malacca"), "Relocation needs a second-grade survey cutter")
	equipment["boat_quality"] = 2
	var origin := voyage.home_position()
	var old_trip := voyage.travel_seconds("shoal", "direct")
	_check(voyage.relocate("malacca"), "A survey cutter can start platform relocation")
	voyage.advance_seconds(96.0, "storm")
	_check(voyage.home_position() == origin and voyage.relocation_elapsed == 0.0, "A storm stops platform movement")
	voyage.advance_seconds(96.0, "rough")
	_check(voyage.relocation_elapsed == 48.0 and voyage.home_position() != origin, "Rough seas still move the platform at reduced speed")
	_check(not voyage.launch("shoal", "direct", "sampling"), "The expedition boat stays aboard during relocation")
	var payload: Dictionary = JSON.parse_string(JSON.stringify(voyage.snapshot()))
	var restored := Expedition.new()
	_check(restored.restore(payload) and restored.home_position().is_equal_approx(voyage.home_position()), "JSON preserves the exact position and elapsed portion of relocation")
	restored.advance_seconds(restored.relocation_duration - restored.relocation_elapsed, "calm")
	_check(restored.home_id == "malacca" and restored.relocation_target.is_empty(), "Relocation updates the home anchorage on arrival")
	_check(restored.travel_seconds("shoal", "direct") > old_trip, "Regional position changes later expedition travel time")
	_check(restored.bulletin_context()["region"] == "双流潮廊" and restored.bulletin().contains("双流外泊地"), "Bulletin names the new region and anchorage")
	_check(restored.launch("malacca_customs", "direct", "salvage"), "An unlocked regional site launches from the relocated platform")
	_check(Expedition.new().restore(restored.snapshot()), "An outbound voyage launched after relocation restores its own duration")


func _check_panel_commands() -> void:
	var voyage := Expedition.new()
	var panel := ExpeditionPanel.new()
	var close_events := []
	panel.closed.connect(func() -> void: close_events.append(true))
	root.add_child(panel)
	panel.bind(voyage)
	panel.show()
	var chosen_market := [""]
	panel.trade_requested.connect(func(market: String): chosen_market[0] = market)
	panel._set_place("grit_port")
	_check(_click_button(panel, "查看港市报价") and chosen_market[0] == "grit", "Chart opens the marketplace at the selected trade port")
	panel._set_destination("shoal")
	_check(_click_button(panel, "出航") and voyage.phase == "outbound", "The chart's launch button sends the expedition command")
	voyage.advance_seconds(300.0)
	_check(_click_button(panel, "登岸踏勘") and voyage.phase == "survey", "The chart exposes land surveying after passage")
	voyage.advance_seconds(180.0)
	_check(_click_button(panel, "混合砂砾") and voyage.phase == "extracting", "The chart starts extraction from the surveyed result")
	_check(_click_button(panel, "合上") and not panel.visible and close_events.size() == 1 and voyage.phase == "extracting", "Closing the chart notifies its host and leaves the expedition running")
	panel.close_chart()
	_check(close_events.size() == 1, "An already closed chart does not notify its host again")
	panel.queue_free()


func _click_button(node: Node, caption: String) -> bool:
	if node is Button and node.text.begins_with(caption) and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _click_button(child, caption):
			return true
	return false


func _reject_cargo(_material: String, _quantity: int) -> bool:
	return false


func _record_unload(_material: String, amount: int) -> void:
	_unloads += amount


func _check(valid: bool, caption: String) -> void:
	if not valid:
		_failures += 1
		push_error(caption)
