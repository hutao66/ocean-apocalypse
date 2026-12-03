extends Node3D

const RING_SIZE := 16
const ELBOW_STEPS := 6

var _pipe: MeshInstance3D
var _flow: MeshInstance3D
var _tube: StandardMaterial3D
var _collar: StandardMaterial3D
var _path := PackedVector3Array()
var _distances := PackedFloat32Array()
var _length := 0.0
var _radius := 0.041


func configure(tint: Color, radius: float) -> void:
	_radius = radius
	_tube = _finish(tint, 0.49)
	_collar = _finish(Color("#39494b"), 0.56)
	_pipe = MeshInstance3D.new()
	add_child(_pipe)
	_flow = MeshInstance3D.new()
	var band := CylinderMesh.new()
	band.top_radius = radius * 1.08
	band.bottom_radius = band.top_radius
	band.height = 0.028
	band.radial_segments = RING_SIZE
	_flow.mesh = band
	var tracer := _finish(tint.lightened(0.55), 0.12)
	tracer.emission_enabled = true
	tracer.emission = tint.lightened(0.36)
	tracer.emission_energy_multiplier = 0.4
	_flow.material_override = tracer
	_flow.hide()
	add_child(_flow)


func set_route(points: PackedVector3Array, soft: bool = false) -> void:
	_path = points if soft else _rounded_path(points)
	_length = 0.0
	_distances = PackedFloat32Array([0.0])
	if _path.size() < 2:
		_pipe.mesh = null
		return
	var vertices: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var previous_tangent := Vector3.ZERO
	var side := Vector3.ZERO
	for index in range(_path.size()):
		var ahead := _path[mini(index + 1, _path.size() - 1)]
		var behind := _path[maxi(index - 1, 0)]
		var tangent := (ahead - behind).normalized()
		if index == 0:
			var reference := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
			side = tangent.cross(reference).normalized()
		else:
			side = Quaternion(previous_tangent, tangent) * side
		previous_tangent = tangent
		var up := side.cross(tangent).normalized()
		var ring := PackedVector3Array()
		var radial := PackedVector3Array()
		for section in range(RING_SIZE):
			var angle := float(section) * TAU / RING_SIZE
			var outward := side * cos(angle) + up * sin(angle)
			ring.append(_path[index] + outward * _radius)
			radial.append(outward)
		vertices.append(ring)
		normals.append(radial)
		if index > 0:
			_length += _path[index].distance_to(_path[index - 1])
			_distances.append(_length)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(vertices.size()):
		for column in range(RING_SIZE):
			surface.set_normal(normals[row][column])
			surface.add_vertex(vertices[row][column])
	for row in range(vertices.size() - 1):
		for column in range(RING_SIZE):
			var next := (column + 1) % RING_SIZE
			var a := row * RING_SIZE
			var b := a + RING_SIZE
			for corner in [a + column, b + next, b + column, a + column, a + next, b + next]:
				surface.add_index(corner)
	_pipe.mesh = surface.commit()
	_pipe.material_override = _tube


func add_fittings(support_points: Array[Vector3] = []) -> void:
	if _path.size() < 2:
		return
	_flange(_path[0], _path[1] - _path[0])
	_flange(_path[-1], _path[-2] - _path[-1])
	for point in support_points:
		point = _nearest_path_point(point)
		var clamp_base := point.y - 0.32
		if clamp_base > 0.03:
			_cylinder(point - Vector3.UP * clamp_base * 0.5, Vector3.UP, 0.016, clamp_base, _collar)
			_cylinder(Vector3(point.x, 0.329, point.z), Vector3.UP, 0.064, 0.016, _collar)


func _nearest_path_point(hint: Vector3) -> Vector3:
	var best := _path[0]
	var best_distance := INF
	for index in range(_path.size() - 1):
		var a := _path[index]
		var line := _path[index + 1] - a
		var interpolation := clampf((hint - a).dot(line) / maxf(line.length_squared(), 0.00001), 0.0, 1.0)
		var candidate := a + line * interpolation
		var distance := hint.distance_squared_to(candidate)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


func animate_flow(elapsed: float, flowing: bool) -> void:
	_flow.visible = flowing and _length > 0.0
	if not _flow.visible:
		return
	var distance := fposmod(elapsed * 0.92, _length)
	for index in range(1, _distances.size()):
		if distance <= _distances[index]:
			var span := _distances[index] - _distances[index - 1]
			var segment := _path[index] - _path[index - 1]
			_flow.position = _path[index - 1].lerp(_path[index], (distance - _distances[index - 1]) / maxf(span, 0.001))
			_flow.quaternion = Quaternion(Vector3.UP, segment.normalized())
			return


func _flange(at: Vector3, tangent: Vector3) -> void:
	_cylinder(at, tangent, _radius * 1.47, 0.055, _collar)
	_cylinder(at + tangent.normalized() * 0.027, tangent, _radius * 1.22, 0.018, _tube)


func _cylinder(at: Vector3, direction: Vector3, radius: float, height: float, material: Material) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 14
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material
	instance.position = at
	instance.quaternion = Quaternion(Vector3.UP, direction.normalized())
	add_child(instance)


func _finish(color: Color, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.44
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _rounded_path(points: PackedVector3Array) -> PackedVector3Array:
	if points.size() < 3:
		return points
	var result := PackedVector3Array([points[0]])
	for index in range(1, points.size() - 1):
		var corner := points[index]
		var incoming := points[index - 1] - corner
		var outgoing := points[index + 1] - corner
		var offset := minf(0.16, minf(incoming.length(), outgoing.length()) * 0.43)
		var start := corner + incoming.normalized() * offset
		var finish := corner + outgoing.normalized() * offset
		for division in range(ELBOW_STEPS + 1):
			var t := float(division) / ELBOW_STEPS
			result.append(start.lerp(corner, t).lerp(corner.lerp(finish, t), t))
	result.append(points[-1])
	return result
