extends RefCounted

const BASE := "res://Assets/Equipment/Three/starter/"


static func attach(id: String, target: Node3D) -> bool:
	var path := BASE + id + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	if scene == null:
		return false
	var imported := scene.instantiate() as Node3D
	var assembly := imported.get_node_or_null("Assembly") as Node3D
	if assembly == null:
		imported.free()
		return false
	for part in assembly.get_children():
		_clear_owner(part)
		assembly.remove_child(part)
		target.add_child(part)
	imported.free()
	target.set_meta("three_asset", id)
	return true

static func _clear_owner(node: Node) -> void:
	node.owner = null
	for child: Node in node.get_children():
		_clear_owner(child)
