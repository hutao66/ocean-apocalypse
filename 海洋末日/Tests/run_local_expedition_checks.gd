extends SceneTree

const Expedition := preload("res://Simulation/Exploration/expedition_simulation.gd")
const Layout := preload("res://Scenes/Exploration/Local/field_layout.gd")
const Local := preload("res://Scenes/Exploration/Local/local_expedition_view.gd")
const Geo := preload("res://Scenes/Exploration/expedition_chart.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1100, 700)
	var local := Local.new()
	root.add_child(local)
	local.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var chart := Geo.new()
	root.add_child(chart)
	await process_frame
	_check(chart._coastlines.size() >= 110, "Offline Earth overview has indexed coastline rings")
	chart.hide()
	_play(local, "wreck", "salvage", "crate", "salvage_mix")
	_play(local, "wreck", "salvage", "raft", "survivor_record")
	_play(local, "shoal", "sampling", "grit_bank", "shore_grit")
	_play(local, "ridge", "quarry", "rust_cut", "iron_oxide")
	_play(local, "drowned_city", "dive", "station", "city_record")
	_play(local, "drowned_city", "dive", "plastic", "city_plastic")
	_play(local, Layout.ANTARCTICA, "dive", "archive", "antarctic_archive")
	_play(local, Layout.ADELAIDE, "dive", "manifest", "adelaide_manifest")
	_play(local, "yanbu_floating_city", "salvage", "city_ledger", "yanbu_berth_register")
	_play(local, "grit_floating_city", "salvage", "cargo_invoice", "grit_cargo_register")
	_play(local, "kuroshio_beacon", "sampling", "ledger", "kuroshio_log")
	_play(local, "malacca_customs", "salvage", "barge_log", "malacca_log")
	_play(local, "singapore_submerged", "dive", "tidal_gate", "singapore_log")
	_play(local, "azores_cables", "dive", "bulletin", "azores_log")
	await _check_polar_touch(local)
	_check_legacy()
	if failures == 0:
		print("Local expedition checks passed for all surface, island and underwater sites, touch navigation, oxygen, cargo and JSON saves.")
	quit(failures)

func _play(local, site: String, kit: String, id: String, material: String) -> void:
	var voyage := Expedition.new()
	local.bind(voyage)
	if site == Layout.ADELAIDE:
		_check(not voyage.launch(site, "direct", kit), "Adelaide is gated by the recovered Antarctic station record")
		voyage.discoveries["antarctic_archive"] = 1
	var region: String = Expedition.SITES[site].get("home", "")
	if not region.is_empty():
		_check(voyage.relocate(region), "Start relocating the float for " + site)
		voyage.advance_seconds(voyage.relocation_duration)
		_check(voyage.home_id == region, "Arrive at the new anchorage for " + site)
	_check(voyage.launch(site, "direct", kit), "Launch " + site)
	voyage.advance_seconds(voyage.travel_seconds(site, "direct"))
	local.open_site()
	_check(local.visible and local._stage.actor != null and local._stage.marks.has(id), "Enter actual 3D scene " + site)
	var destination: Vector3 = Layout.target(site, id)["pos"]
	if site in Layout.DIVE_SITES:
		_move(local, destination)
		local.interact()
		_check(voyage.phase == "arrived", "Diving must survey the known echo before removing cargo")
		_move(local, Layout.targets(site)[0]["pos"])
		local.interact()
		_check(voyage.phase == "ready", "Record the echo in the local 3D scene")
	else:
		_move(local, destination)
		local.interact()
		_check(voyage.phase == "ready", "Survey the local target " + id)
	_move(local, destination)
	local.interact()
	_check(voyage.field_work, "Start field work " + id)
	voyage.advance_seconds(voyage.duration)
	_check(voyage.field_pending.get(material, 0) > 0 and voyage.cargo.is_empty(), "Completed operation waits for actual transport " + id)
	_check(not voyage.start_return(), "Cannot leave before field cargo is carried to the boat")
	var clone := Expedition.new()
	_check(clone.restore(JSON.parse_string(JSON.stringify(voyage.snapshot()))) and clone.snapshot() == voyage.snapshot(), "Field position, target resource and oxygen survive JSON load at " + id)
	if site in Layout.DIVE_SITES:
		_check(voyage.field_air < Expedition.FIELD_OXYGEN, "Diving consumes oxygen while submerged")
	_move(local, Layout.HOME)
	local.interact()
	_check(voyage.field_pending.is_empty() and voyage.cargo.has(material), "Field object is loaded through the scene interaction " + id)
	if site in Layout.DIVE_SITES:
		var gas := [1]
		local.bind(voyage, func(amount: int) -> bool:
			gas[0] -= amount
			return true
		)
		local.interact()
		_check(voyage.field_air == Expedition.FIELD_OXYGEN and gas[0] == 0, "Refill uses registered ship oxygen")
	local._start_return()
	_check(not local.visible and voyage.phase == "returning", "Close local scene and return from berth " + id)
	voyage.advance_seconds(voyage.travel_seconds(site, "direct"))
	var cargo := {}
	_check(voyage.unload(material, func(resource: String, quantity: int) -> bool:
		cargo[resource] = quantity
		return true
	), "Unload at actual base " + id)
	if Expedition.FIELD_RECORDS.has(material):
		_check(voyage.discoveries.get(material) == 1, "Record registers once in voyage log")
	else:
		_check(cargo.get(material, 0) > 0, "Normal resource reaches external inventory")

func _check_polar_touch(local) -> void:
	root.size = Vector2i(850, 500)
	var voyage := Expedition.new()
	local.bind(voyage)
	_check(voyage.launch(Layout.ANTARCTICA, "direct", "dive"), "Touch test launches Antarctica")
	voyage.advance_seconds(voyage.travel_seconds(Layout.ANTARCTICA, "direct"))
	local.open_site()
	local.set_process(false)
	local._touch_controls.show()
	await process_frame
	var station: Node3D = local._stage.get_node_or_null("AntarcticArchiveStation")
	_check(station != null and station.has_node("PressureHabitat") and station.has_node("ParabolicSonar/SonarReflector"), "Antarctica displays the original pressure hull and sonar reflector")
	_check(Layout.route_obstructed(Layout.ANTARCTICA, Layout.ARCHIVE_HUB), "Submersible cannot pass through the pressure vessel")
	_check(not Layout.route_obstructed(Layout.ANTARCTICA, Layout.target(Layout.ANTARCTICA, "archive")["pos"]), "Recovery point remains accessible")
	var home := voyage.field_position
	var stick: Control = local._stick
	var depth: Control = local._dive_down
	var thumb := stick.get_global_rect().get_center() + Vector2.RIGHT * 30.0
	var dive := depth.get_global_rect().get_center()
	_touch(0, thumb, true)
	_touch(1, dive, true)
	local._process(0.20)
	var moved := voyage.field_position
	_check(moved.y < home.y and Vector2(moved.x, moved.z).distance_to(Vector2(home.x, home.z)) > 0.1, "Two fingers can steer and descend simultaneously")
	_touch(1, dive, false)
	_touch(0, thumb, false)
	local._process(0.20)
	_check(voyage.field_position == moved, "Releasing both touch controls stops movement")
	var recovery: Vector3 = Layout.target(Layout.ANTARCTICA, "transponder")["pos"]
	var tap_position: Vector2 = local._pane.get_global_rect().position + local._stage.camera.unproject_position(recovery + Vector3.UP * 0.35)
	_touch(0, tap_position, true)
	_touch(0, tap_position, false)
	_check(local._target == recovery, "Touching a world marker sets the same destination as mouse navigation")
	local.close_site()

func _touch(finger: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)

func _check_legacy() -> void:
	var fresh := Expedition.new()
	var old := fresh.snapshot()
	old["version"] = 1
	old["stock"].erase("drowned_city")
	old["stock"].erase("aq.archive.peninsula.01")
	old["stock"].erase(Layout.ADELAIDE)
	old["stock"]["wreck"].erase("survivor_record")
	for field: String in ["field_work", "field_pending", "air", "position", "discoveries"]:
		old.erase(field)
	var saved := Expedition.new()
	_check(saved.restore(old) and saved.remaining.has(Layout.ADELAIDE) and saved.remaining.has("drowned_city") and saved.remaining["wreck"].has("survivor_record"), "Version 1 voyage saves retain compatible sites and acquire new sites")

func _move(local, destination: Vector3) -> void:
	local._target = destination
	for step in 240:
		local._process(0.033)
		if local._expedition.field_position.distance_to(destination) < 1.20:
			return

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

