extends Node3D

const Geometry := preload("res://Scenes/Platform/platform_visuals.gd")
const Surface := preload("res://Scenes/Exploration/Local/field_surface.gdshader")
const Layout := preload("res://Scenes/Exploration/Local/field_layout.gd")
const IsotopeAnalyzer := preload("res://Assets/Equipment/isotope_analyzer.glb")
const PressureHabitat := preload("res://Assets/Equipment/Three/field_antarctic_pressure_habitat.glb")
const Scrubber := preload("res://Assets/Equipment/scrubber.glb")
const SHELL := Color("#c5bb99")
const RUST := Color("#c5703c")
const FRAME := Color("#455e63")
const DARK := Color("#193c47")
const LAMP := Color("#9de8d3")


func assemble() -> void:
	name = "AntarcticArchiveStation"
	_pressure_habitat()
	_sonar_array()
	_archive_berth()
	_guideline()


func _pressure_habitat() -> void:
	var hub := Geometry._pivot(self, "PressureHabitat", Layout.ARCHIVE_HUB)
	var shell := PressureHabitat.instantiate() as Node3D
	shell.position.y = -1.45
	hub.add_child(shell)
	var sign := Label3D.new()
	sign.text = "AQ–01"
	sign.font_size = 92
	sign.pixel_size = 0.008
	sign.modulate = SHELL.lightened(0.2)
	sign.outline_size = 0
	sign.position = Vector3(0.25, 0.68, 1.31)
	hub.add_child(sign)
	var equipment := Scrubber.instantiate() as Node3D
	equipment.name = "BackupScrubber"
	equipment.position = Vector3(-0.78, -1.52, 1.64)
	equipment.rotation.y = 0.38
	equipment.scale = Vector3.ONE * 0.66
	hub.add_child(equipment)


func _sonar_array() -> void:
	var base := Vector3(-0.68, -8.45, -6.35)
	Geometry._cylinder(self, 0.54, 0.74, 0.19, base, FRAME, 22)
	_tube(self, base, base + Vector3.UP * 3.25, 0.16, FRAME)
	for x: float in [-0.66, 0.66]:
		Geometry._beam(self, base + Vector3(x, 0, -0.3), base + Vector3.UP * 2.47, 0.09, RUST)
	var mount := Geometry._pivot(self, "ParabolicSonar", base + Vector3.UP * 3.34)
	mount.rotation_degrees = Vector3(54.0, -12.0, -14.0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 7
	const SEGMENTS := 40
	const RADIUS := 1.53
	for row in range(RINGS):
		for sector in range(SEGMENTS):
			var inner := float(row) / RINGS
			var outer := float(row + 1) / RINGS
			var angle := TAU * float(sector) / SEGMENTS
			var next := TAU * float(sector + 1) / SEGMENTS
			var a := _dish_point(inner, angle, RADIUS)
			var b := _dish_point(outer, angle, RADIUS)
			var c := _dish_point(outer, next, RADIUS)
			var d := _dish_point(inner, next, RADIUS)
			for point: Vector3 in [a, c, b]:
				surface.add_vertex(point)
			if row > 0:
				for point: Vector3 in [a, d, c]:
					surface.add_vertex(point)
	surface.generate_normals()
	var reflector := MeshInstance3D.new()
	reflector.name = "SonarReflector"
	reflector.mesh = surface.commit()
	_metal(reflector, SHELL)
	mount.add_child(reflector)
	for sector in range(12):
		var angle := TAU * float(sector) / 12.0
		var origin := _dish_point(0.14, angle, RADIUS)
		var edge := _dish_point(1.0, angle, RADIUS)
		_tube(mount, origin, _dish_point(0.56, angle, RADIUS), 0.025, FRAME)
		_tube(mount, _dish_point(0.56, angle, RADIUS), edge, 0.025, FRAME)
		if sector % 4 == 0:
			_tube(mount, edge, Vector3.UP * 0.96, 0.033, RUST)
	_tube(mount, Vector3.UP * 0.89, Vector3.UP * 1.06, 0.115, DARK)
	_glow(Geometry._cylinder(mount, 0.073, 0.103, 0.09, Vector3.UP * 1.08, LAMP, 16), LAMP, 0.9)


func _dish_point(row: float, angle: float, radius: float) -> Vector3:
	return Vector3(sin(angle) * row * radius, row * row * 0.68, cos(angle) * row * radius)


func _archive_berth() -> void:
	var berth := Geometry._pivot(self, "ArchiveBerth", Vector3(4.0, -8.46, -3.79))
	var support := Vector3(-0.74, 0, -0.48)
	var opposite := Vector3(0.74, 0, -0.48)
	for foot: Vector3 in [support, opposite]:
		Geometry._cylinder(berth, 0.18, 0.31, 0.13, foot, FRAME, 16)
		Geometry._beam(berth, foot, foot + Vector3(0, 2.25, 0), 0.105, FRAME)
		Geometry._beam(berth, foot, foot + Vector3(0, 1.9, 0.36), 0.065, RUST)
	Geometry._beam(berth, support + Vector3.UP * 2.25, opposite + Vector3.UP * 2.25, 0.12, RUST)
	Geometry._beam(berth, Vector3(0, 2.25, -0.48), Vector3(0, 2.25, 0.64), 0.095, RUST)
	_tube(berth, Vector3(0, 2.29, 0.48), Vector3(0, 1.91, 0.48), 0.034, FRAME)
	_glow(Geometry._cylinder(berth, 0.103, 0.108, 0.12, Vector3(0, 2.3, 0.5), LAMP, 16), LAMP, 0.8)
	var terminal := IsotopeAnalyzer.instantiate() as Node3D
	terminal.name = "ArchiveReader"
	terminal.scale = Vector3.ONE * 0.50
	terminal.position = Vector3(0.32, 0.04, -0.36)
	terminal.rotation.y = -0.12
	berth.add_child(terminal)


func _guideline() -> void:
	var markers := [
		Vector3(-1.82, -1.70, 3.44), Layout.target(Layout.ANTARCTICA, "transponder")["pos"],
		Vector3(-1.40, -4.45, -0.56), Vector3(1.55, -5.68, -1.43), Vector3(3.34, -6.65, -2.41),
	]
	for index in range(markers.size() - 1):
		var start: Vector3 = markers[index]
		var finish: Vector3 = markers[index + 1]
		_tube(self, start, finish, 0.024, RUST)
		_glow(Geometry._cylinder(self, 0.055, 0.065, 0.25, start, LAMP, 10), LAMP, 0.55)
	_glow(Geometry._cylinder(self, 0.055, 0.065, 0.25, markers.back(), LAMP, 10), LAMP, 0.55)


func _tube(parent: Node3D, start: Vector3, finish: Vector3, radius: float, tint: Color) -> MeshInstance3D:
	var axis := finish - start
	var tube := Geometry._cylinder(parent, radius, radius, axis.length(), (start + finish) * 0.5, tint, 20)
	tube.quaternion = Quaternion(Vector3.UP, axis.normalized())
	return tube


func _metal(mesh: MeshInstance3D, tint: Color) -> void:
	var material := ShaderMaterial.new()
	material.shader = Surface
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("surface", 3)
	material.set_shader_parameter("submerged", true)
	mesh.material_override = material


func _glow(mesh: MeshInstance3D, tint: Color, energy: float) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	mesh.material_override = material
