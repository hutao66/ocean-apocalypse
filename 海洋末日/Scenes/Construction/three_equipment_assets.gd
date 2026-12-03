extends RefCounted

const MANIFESTS := [
	"res://Assets/Equipment/Three/industrial_manifest.json",
	"res://Assets/Equipment/Three/life_support_manifest.json",
	"res://Assets/Equipment/Three/marine_health_manifest.json",
	"res://Assets/Equipment/Three/residents_manifest.json",
]
const INDIVIDUAL_MODELS := {
	"crew_canteen": {"asset": "res://Assets/Equipment/Three/starter/crew_canteen.glb", "footprint": [2, 2]},
	"wind_flag": {"asset": "res://Assets/Equipment/Three/decor/wind_flag.glb", "footprint": [1, 1]},
	"deck_bench": {"asset": "res://Assets/Equipment/Three/decor/deck_bench.glb", "footprint": [1, 1]},
	"channel_light": {"asset": "res://Assets/Equipment/Three/decor/channel_light.glb", "footprint": [1, 1]},
}

static var _assets: Dictionary = {}
static var _loaded := false


static func record(id: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		_assets.merge(INDIVIDUAL_MODELS)
		for path: String in MANIFESTS:
			if not FileAccess.file_exists(path):
				continue
			var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if manifest is Dictionary:
				_assets.merge(manifest.get("equipment", manifest), true)
	return _assets.get(id, {})


static func install(id: String, root: Node3D, model = null) -> Node3D:
	var data := record(id)
	var path: String = data.get("asset", "")
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		return null
	var asset := ResourceLoader.load(path, "PackedScene") as PackedScene
	if asset == null:
		return null
	var instance := asset.instantiate() as Node3D
	instance.name = "ThreeModel"
	root.add_child(instance)
	if model == null:
		return instance
	for motion: Dictionary in data.get("motion", []):
		var node := instance.find_child(motion["node"], true, false) as Node3D
		if node == null:
			continue
		var raw: Variant = motion.get("axis", [0, 1, 0])
		var axis := Vector3.UP
		if raw is Array and raw.size() == 3:
			axis = Vector3(float(raw[0]), float(raw[1]), float(raw[2])).normalized()
		elif raw is String:
			axis = {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}.get(raw.to_lower(), Vector3.UP)
		var amount: float = motion.get("amount", 1.0)
		match motion.get("kind", "spin"):
			"spin": model.drive(node, axis, amount)
			"ambient": model.ambient_spin(node, axis, amount)
			"slide": model.oscillate(node, axis, amount)
			"swing": model.oscillate(node, axis, amount, true)
			"needle": model.needles.append(node)
	var lamp_name: String = data.get("lamp", "")
	var lamp := instance.find_child(lamp_name, true, false) if not lamp_name.is_empty() else null
	if lamp != null and not lamp is MeshInstance3D:
		var meshes := lamp.find_children("*", "MeshInstance3D", true, false)
		lamp = meshes[0] if not meshes.is_empty() else null
	if lamp is MeshInstance3D and lamp.mesh != null and lamp.mesh.get_surface_count() > 0:
		var material := lamp.get_active_material(0) as StandardMaterial3D
		if material != null:
			model.indicator = material.duplicate() as StandardMaterial3D
			model.indicator.emission_enabled = true
			lamp.set_surface_override_material(0, model.indicator)
	return instance
