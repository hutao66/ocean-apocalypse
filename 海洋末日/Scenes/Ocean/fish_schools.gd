@tool
extends MultiMeshInstance3D

const FISH_SHADER := preload("res://Scenes/Ocean/ocean_fish.gdshader")
const FISH_PER_SCHOOL := [7, 6, 5]
const ORBITS := [
	Vector4(-2.6, 1.7, 4.7, 6.3),
	Vector4(4.6, -2.3, 6.8, 3.2),
	Vector4(-6.1, -1.1, 3.6, 7.0),
]
const START_ANGLES := [0.68, 3.27, 0.98]
const ORBIT_SPEEDS := [0.16, -0.12, 0.19]
const BODY_RINGS := [
	Vector3(0.007, 0.012, -0.24),
	Vector3(0.028, 0.039, -0.14),
	Vector3(0.060, 0.076, -0.015),
	Vector3(0.055, 0.071, 0.112),
	Vector3(0.029, 0.041, 0.218),
	Vector3(0.005, 0.011, 0.247),
]
const RING_SEGMENTS := 8

var _swim_time := 0.0


func _ready() -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = _make_fish_mesh()
	instances.instance_count = FISH_PER_SCHOOL[0] + FISH_PER_SCHOOL[1] + FISH_PER_SCHOOL[2]
	instances.custom_aabb = AABB(Vector3(-16.0, -2.5, -11.0), Vector3(32.0, 3.0, 23.0))
	multimesh = instances
	for instance_index in range(instances.instance_count):
		var phase := float(instance_index) * 0.61803398875
		instances.set_instance_custom_data(instance_index, Color(fposmod(phase, 1.0), fposmod(phase * 1.9, 1.0), 0.0, 1.0))
	_update_schools()


func _process(delta: float) -> void:
	_swim_time += delta
	_update_schools()


func _update_schools() -> void:
	var instance_index := 0
	for school_index in range(ORBITS.size()):
		var orbit: Vector4 = ORBITS[school_index]
		var speed: float = ORBIT_SPEEDS[school_index]
		for fish_index in range(FISH_PER_SCHOOL[school_index]):
			var variation := float(fish_index)
			var angle: float = START_ANGLES[school_index] + speed * _swim_time - signf(speed) * variation * 0.10
			var phase := variation * 1.91 + float(school_index)
			var spread := 0.36 * sin(phase) + 0.16 * sin(_swim_time * 0.94 + phase)
			var depth := -0.62 - float(school_index) * 0.27 + 0.18 * sin(_swim_time * 0.72 + phase)
			var position_on_orbit := Vector3(
				orbit.x + cos(angle) * (orbit.z + spread),
				depth,
				orbit.y + sin(angle) * (orbit.w + spread)
			)
			var forward := Vector3(-sin(angle) * orbit.z * speed, 0.0, cos(angle) * orbit.w * speed).normalized()
			var right := Vector3.UP.cross(forward)
			var body_size := 0.77 + 0.23 * (0.5 + 0.5 * cos(phase))
			var orientation := Basis(right, Vector3.UP, forward).scaled(Vector3.ONE * body_size)
			multimesh.set_instance_transform(instance_index, Transform3D(orientation, position_on_orbit))
			instance_index += 1


func _make_fish_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring_index in range(BODY_RINGS.size() - 1):
		for segment in range(RING_SEGMENTS):
			var angle := TAU * float(segment) / RING_SEGMENTS
			var next_angle := TAU * float(segment + 1) / RING_SEGMENTS
			var rear_ring: Vector3 = BODY_RINGS[ring_index]
			var front_ring: Vector3 = BODY_RINGS[ring_index + 1]
			_add_body_vertex(surface, rear_ring, angle)
			_add_body_vertex(surface, front_ring, next_angle)
			_add_body_vertex(surface, front_ring, angle)
			_add_body_vertex(surface, rear_ring, angle)
			_add_body_vertex(surface, rear_ring, next_angle)
			_add_body_vertex(surface, front_ring, next_angle)
	_add_fins(surface)
	var material := ShaderMaterial.new()
	material.shader = FISH_SHADER
	surface.set_material(material)
	return surface.commit()


func _add_body_vertex(surface: SurfaceTool, ring: Vector3, angle: float) -> void:
	var radial := Vector3(cos(angle), sin(angle), 0.0)
	surface.set_normal(radial)
	surface.add_vertex(Vector3(radial.x * ring.x, radial.y * ring.y, ring.z))


func _add_fins(surface: SurfaceTool) -> void:
	var root := Vector3(0.0, 0.0, -0.225)
	var notch := Vector3(0.0, 0.0, -0.320)
	_add_triangle(surface, Vector3.RIGHT, root, Vector3(0.0, 0.093, -0.407), notch)
	_add_triangle(surface, Vector3.RIGHT, root, notch, Vector3(0.0, -0.071, -0.398))
	_add_triangle(surface, Vector3.RIGHT, Vector3(0.0, 0.065, 0.080), Vector3(0.0, 0.122, -0.032), Vector3(0.0, 0.056, -0.088))


func _add_triangle(surface: SurfaceTool, normal: Vector3, first: Vector3, second: Vector3, third: Vector3) -> void:
	for point in [first, second, third]:
		surface.set_normal(normal)
		surface.add_vertex(point)
