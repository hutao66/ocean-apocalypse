extends Node3D

const PlatformVisuals := preload("res://Scenes/Platform/platform_visuals.gd")
const MINIMUM_TILES := 256
const CHUNK_SIZE := 8
const GRATING := 3

class DeckPart:
	var mesh: Mesh
	var material: Material
	var transform: Transform3D
	var shadow: GeometryInstance3D.ShadowCastingSetting

var _parts: Dictionary = {}
var _decks: Dictionary = {}
var _steel_decks: Dictionary = {}
var _tile_count := -1
var _steel_count := -1


func sync(decks: Dictionary, steel_decks: Dictionary) -> void:
	# Building only adds tiles or upgrades them to steel. Loading replaces the dictionaries.
	if is_same(decks, _decks) and is_same(steel_decks, _steel_decks) and decks.size() == _tile_count and steel_decks.size() == _steel_count:
		return
	_decks = decks
	_steel_decks = steel_decks
	_tile_count = decks.size()
	_steel_count = steel_decks.size()
	for old_chunk: Node in get_children():
		remove_child(old_chunk)
		old_chunk.queue_free()

	var chunks: Dictionary = {}
	for cell: Vector2i in decks:
		var chunk := Vector2i(floori(float(cell.x) / CHUNK_SIZE), floori(float(cell.y) / CHUNK_SIZE))
		if not chunks.has(chunk):
			chunks[chunk] = {}
		var variant := GRATING if steel_decks.has(cell) else posmod(cell.x + 2 * cell.y, GRATING)
		var groups: Dictionary = chunks[chunk]
		if not groups.has(variant):
			groups[variant] = []
		groups[variant].append(cell - chunk * CHUNK_SIZE)

	for coord: Vector2i in chunks:
		var origin := coord * CHUNK_SIZE
		var chunk := Node3D.new()
		chunk.position = Vector3(origin.x, 0.0, origin.y)
		var groups: Dictionary = chunks[coord]
		for variant: int in groups:
			for part: DeckPart in _deck_parts(variant):
				chunk.add_child(_batch(part, groups[variant]))
		add_child(chunk)


func _deck_parts(variant: int) -> Array:
	if not _parts.has(variant):
		var template := PlatformVisuals.create_grating_deck(Vector2i.ZERO) if variant == GRATING else PlatformVisuals.create_deck(Vector2i(variant, 0))
		var parts: Array[DeckPart] = []
		_collect_parts(template, Transform3D.IDENTITY, parts)
		_parts[variant] = parts
		template.free()
	return _parts[variant]


func _collect_parts(parent: Node3D, base: Transform3D, parts: Array[DeckPart]) -> void:
	for child in parent.get_children():
		if child is not Node3D or not child.visible:
			continue
		var local: Transform3D = base * child.transform
		if child is MeshInstance3D and child.mesh != null:
			var part := DeckPart.new()
			part.mesh = child.mesh
			part.material = child.material_override
			part.transform = local
			part.shadow = child.cast_shadow
			parts.append(part)
		_collect_parts(child, local, parts)


func _batch(part: DeckPart, cells: Array) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = part.mesh
	batch.instance_count = cells.size()
	var tile_bounds := part.transform * part.mesh.get_aabb()
	var bounds := tile_bounds
	for index in range(cells.size()):
		var cell: Vector2i = cells[index]
		var offset := Vector3(cell.x, 0.0, cell.y)
		batch.set_instance_transform(index, part.transform.translated(offset))
		var translated := AABB(tile_bounds.position + offset, tile_bounds.size)
		bounds = translated if index == 0 else bounds.merge(translated)
	batch.custom_aabb = bounds
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.material_override = part.material
	instance.cast_shadow = part.shadow
	return instance
