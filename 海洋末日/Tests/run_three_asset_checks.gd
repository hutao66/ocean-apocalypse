extends SceneTree

const Catalog := preload("res://Data/Construction/equipment_catalog.gd")
const Visual := preload("res://Scenes/Construction/installed_equipment_visual.gd")
const Assets := preload("res://Scenes/Construction/three_equipment_assets.gd")
const Platform := preload("res://Scenes/Platform/platform_visuals.gd")
const Facilities := preload("res://Scenes/Facilities/workshop_facilities.gd")
const Construction := preload("res://Simulation/Construction/construction_state.gd")
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var counted := 0
	for id: String in Catalog.equipment():
		var entry := Assets.record(id)
		_expect(not entry.is_empty(), "%s has a Three.js asset record." % id)
		var data: Dictionary = Catalog.get_equipment(id)
		var visual := Visual.create(id, data, data["mounts"][0])
		var asset := visual.find_child("ThreeGenerator" if id == "eel_generator" else "ThreeModel", true, false)
		_expect(asset != null, "%s has a Three.js runtime model." % id)
		if asset != null:
			_expect(not asset.find_children("*", "MeshInstance3D", true, false).is_empty(), "%s has mounted renderable geometry." % id)
			for motion: Dictionary in entry.get("motion", []):
				_expect(asset.find_child(motion["node"], true, false) != null, "%s exposes %s." % [id, motion["node"]])
		visual.free()
		counted += 1
	_check_integrated_floats()
	for specimen in [
		["net", Platform.create_net(), "NetLift"], ["crane", Platform.create_crane(), "BoomYaw/BoomPitch/Hook/GrabPoint"],
		["pump", Platform.create_pump(), "Crank"], ["filter", Platform.create_filter(), "FreshOutlet"],
		["tank", Platform.create_tank(), "IrrigationOutlet"], ["brine_tank", Platform.create_brine_tank(), "BrineInlet"],
		["source", Platform.create_source(), "RawOutlet"], ["sea_intake", Platform.create_sea_intake(), "ValveWheel"],
		["motor", Platform.create_pump_motor(), "Rotor"],
	]:
		var node: Node3D = specimen[1]
		_expect(node.get_meta("three_asset", "") == specimen[0] and node.has_node(specimen[2]), "%s keeps its original gameplay anchor." % specimen[0])
		node.free()
	for facility: Node3D in [Facilities.create_industry(), Facilities.create_medical(), Facilities.create_storage()]:
		_expect(facility.has_node("ThreeModel"), "%s mounts the Three.js visual." % facility.name)
		facility.free()
	var worker := Platform.create_worker()
	_expect(worker.get_meta("three_asset", "") == "deck_worker" and worker.has_node("Leg-1") and worker.has_node("Arm1"), "The deck worker uses the detailed model and retains its procedural animation joints.")
	worker.free()
	var animal := load("res://Assets/Companions/triceratops.glb") as PackedScene
	var triceratops := animal.instantiate()
	var skeleton := triceratops.find_child("*", true, false) as Node3D
	var bones := triceratops.find_children("*", "Skeleton3D", true, false)
	if not bones.is_empty():
		skeleton = bones[0]
	_expect(skeleton is Skeleton3D and skeleton.get_bone_count() == 20, "The exported Triceratops retains its 20-bone armature.")
	var player := triceratops.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_expect(player != null and player.has_animation(&"Idle") and player.has_animation(&"Survey"), "The companion retains both animations.")
	_expect(triceratops.find_child("WearableHarness", true, false) != null, "The fitted harness is an independently selectable attachment.")
	triceratops.free()
	for id: String in ["bottlenose_dolphin", "humpback_whale"]:
		var pack := load("res://Assets/Companions/%s.glb" % id) as PackedScene
		var model := pack.instantiate()
		var installed_skeletons := model.find_children("*", "Skeleton3D", true, false)
		var marine_motion := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_expect(not installed_skeletons.is_empty() and installed_skeletons[0].get_bone_count() == 9, "%s has its Blender armature." % id)
		_expect(marine_motion != null and marine_motion.has_animation(&"Swim"), "%s has a swimming animation." % id)
		_expect(model.find_child("SocketBack", true, false) != null and model.find_child("WearableBeacon", true, false) != null, "%s has a removable beacon." % id)
		model.free()
	if _failures == 0:
		print("Three.js assets checked for %d catalogue entries, nine starter mechanisms, three cabin facilities and three companion rigs." % counted)
	quit(_failures)

func _check_integrated_floats() -> void:
	for id: String in ["weather_station", "observatory", "opera_house", "mushroom_cellar"]:
		var data := Catalog.get_equipment(id)
		var afloat := Visual.create(id, data, "floating")
		_expect(afloat.find_child("FloatingTie", true, false) != null and Assets.record(id + "_floating").get("integrated_floats", false), "%s has integrated pontoons in the floating variant." % id)
		afloat.free()
	for id: String in Catalog.FLOATING_SHELTERS + ["tree_planter"]:
		var yard := Construction.new()
		var decks := {Vector2i(0, 0): true, Vector2i(1, 0): true, Vector2i(0, 1): true, Vector2i(1, 1): true, Vector2i(2, 0): true, Vector2i(2, 1): true}
		for item: String in yard.total_cost(id, "floating"):
			yard.import_material(item, 20)
		var fault := yard.build(id, "deck", Vector2i.ZERO, decks, {}, decks)
		_expect(not fault.is_empty() and yard.latest_id == 0 and yard.total_cost(id, "deck").is_empty(), "%s cannot be mounted to steel decking." % id)
		_expect(yard.build(id, "floating", Vector2i(0, 2), decks).is_empty(), "%s can be built beside the deck." % id)
		var saved := yard.snapshot()
		_expect(Construction.new().restore(saved), "%s floating placement survives reload." % id)
		if not saved["installations"].is_empty():
			saved["installations"][0]["mode"] = "deck"
			_expect(not Construction.new().restore(saved), "%s rejects a forged deck mount on reload." % id)

func _expect(condition: bool, explanation: String) -> void:
	if not condition:
		_failures += 1
		push_error(explanation)
