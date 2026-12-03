extends Node3D

const Layout := preload("res://Scenes/Exploration/Local/field_layout.gd")
const OceanScene := preload("res://Scenes/Ocean/ocean.tscn")
const PlatformModels := preload("res://Scenes/Platform/platform_visuals.gd")
const FieldSurface := preload("res://Scenes/Exploration/Local/field_surface.gdshader")
const GasCompressor := preload("res://Assets/Equipment/gas_compressor.glb")
const AdelaideBow := preload("res://Assets/Equipment/Three/field_adelaide_hull_bow.glb")
const AdelaideStern := preload("res://Assets/Equipment/Three/field_adelaide_hull_stern.glb")
const AdelaideManifest := preload("res://Assets/Equipment/Three/field_adelaide_manifest_case.glb")
const PolarStation := preload("res://Scenes/Exploration/Local/antarctic_archive_station.gd")
const Scrubber := preload("res://Assets/Equipment/scrubber.glb")
const IsotopeAnalyzer := preload("res://Assets/Equipment/isotope_analyzer.glb")

var camera: Camera3D
var actor: Node3D
var marks: Dictionary = {}
var _ocean: Node3D


func assemble(site: String) -> void:
	var submerged := site in Layout.DIVE_SITES
	var land := site in Layout.LAND_SITES
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#071e29") if submerged else Color("#506d78")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#83aaba") if submerged else Color("#bdd0cd")
	env.environment.ambient_light_energy = 0.58 if submerged else 0.77
	env.environment.fog_enabled = submerged
	env.environment.fog_light_color = Color("#214f5b")
	env.environment.fog_density = 0.016 if site == "drowned_city" else 0.014
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -35, 0) if submerged else Vector3(-45, -26, 0)
	sun.light_energy = 1.70 if submerged else 1.6
	sun.light_color = Color("#afe0e0") if submerged else Color("#fff1c8")
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 16.0
	camera.position = Vector3(11, 15, 14)
	add_child(camera)
	camera.look_at(Vector3(0, -1.4 if submerged else 0.0, -1))
	camera.make_current()
	if submerged:
		_seabed(site)
	else:
		_ocean = OceanScene.instantiate()
		add_child(_ocean)
		if land:
			_island(site)
			if site == "kuroshio_beacon":
				_lighthouse()
		elif site == "malacca_customs":
			_customs_platform()
		elif site in ["yanbu_floating_city", "grit_floating_city"]:
			_floating_city(site == "grit_floating_city")
		else:
			_flotilla()
	_home(submerged, land)
	for target: Dictionary in Layout.targets(site):
		_mark(target, submerged, land)
	actor = _polar_vehicle() if site in [Layout.ANTARCTICA, Layout.ADELAIDE] else _vehicle(submerged, land, false)
	add_child(actor)


func update_water(point: Vector3, sea_condition: String) -> void:
	if _ocean == null:
		return
	_ocean.wave_scale = 2.6 if sea_condition == "storm" else (1.55 if sea_condition == "rough" else 1.0)
	var surface_height: float = _ocean.get_surface_height(point)
	actor.position.y = surface_height
	for mark: Node3D in marks.values():
		var position_on_water := mark.position
		mark.position.y = _ocean.get_surface_height(position_on_water)


func _island(site: String) -> void:
	var base := Color("#9b7961") if site == "ridge" else Color("#b3a087")
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-9, 5):
		var north := float(z)
		var south := north + 1.0
		for column in range(-8, 8):
			var west := float(column) / 8.0
			var east := float(column + 1) / 8.0
			var a := _shore_point(site, north, west)
			var b := _shore_point(site, north, east)
			var c := _shore_point(site, south, west)
			var d := _shore_point(site, south, east)
			var tint := base.lerp(Color("#6d4131"), smoothstep(0.0, 3.2, a.y) * 0.4)
			tint = tint.lightened(float(posmod(column * 13 + z * 17, 9)) * 0.009)
			_terrain_triangle(ground, [a, b, c, b, d, c], tint)
		for edge: float in [-1.0, 1.0]:
			var a := _shore_point(site, north, edge)
			var b := _shore_point(site, south, edge)
			var foot_a := Vector3(a.x + edge * 0.4, -0.7, a.z)
			var foot_b := Vector3(b.x + edge * 0.4, -0.7, b.z)
			_terrain_triangle(ground, [a, b, foot_a, b, foot_b, foot_a], base.darkened(0.32))
	ground.generate_normals()
	var shore := MeshInstance3D.new()
	shore.mesh = ground.commit()
	shore.material_override = _field_material(Color.WHITE, 1, false, true)
	add_child(shore)
	for n in 19:
		var x := float((n * 11) % 13) - 6.0
		var z := -7.0 + float((n * 7) % 11)
		var height := Layout.surface(site, Vector3(x, 0, z))
		var stone := _rock(Vector3(x + 0.22, height + 0.13, z), Vector3(0.64, 0.36 + float(n % 4) * 0.10, 0.58), base.darkened(0.35))
		stone.material_override = _field_material(base.darkened(0.35), 1, false)
		stone.rotation.y = float(n) * 0.48
	var staging := Vector3(2.88, Layout.surface(site, Vector3(2.88, 0, 1.6)), 1.6)
	_deck_fixture(staging)
	_add_asset(GasCompressor, staging + Vector3(0, 0.15, 0), 0.80, -PI * 0.45, "SurveyPump")
	for n in 7:
		_box(self, Vector3(5.0, 0.095, 0.35), Vector3(0, 0.26, 3.0 + float(n) * 0.48), Color("#4e382b"))


func _shore_point(site: String, depth: float, column: float) -> Vector3:
	var point := Vector3(column * Layout.shore_width(depth), 0, depth)
	point.y = Layout.surface(site, point)
	return point


func _terrain_triangle(mesh: SurfaceTool, points: Array, tint: Color) -> void:
	for point: Vector3 in points:
		mesh.set_color(tint)
		mesh.add_vertex(point)


func _flotilla() -> void:
	for n in 8:
		var kind: String = ["wood", "metal", "wood", "crate"][n % 4]
		var crate := PlatformModels.create_debris(kind)
		crate.position = Vector3(-6.8 + float(n) * 1.96, 0.01, -4.5 + sin(float(n) * 2.75) * 3.5)
		crate.scale = Vector3.ONE * 0.76
		crate.rotation.y = n * 0.9
		add_child(crate)
	_box(self, Vector3(1.35, 0.22, 2.5), Vector3(6.4, 0.12, -7.0), Color("#71644f"))
	for n in 4:
		_box(self, Vector3(0.14, 0.8, 0.14), Vector3(5.95 + float(n % 2) * 0.9, 0.51, -7.8 + float(n / 2) * 0.88), Color("#bdb597"))


func _seabed(site: String) -> void:
	if site == "singapore_submerged":
		_polar_seabed()
		_tidal_gate_city()
		return
	if site == "azores_cables":
		_polar_seabed()
		_cable_station()
		return
	if site == Layout.ADELAIDE:
		_polar_seabed()
		_transfer_wreck()
		return
	if site == Layout.ANTARCTICA:
		_polar_seabed()
		_research_station()
		return
	var sediment := Color("#455b56") if site == "drowned_city" else Color("#384e59")
	_box(self, Vector3(68, 1.3, 72), Vector3(0, -9.32, 0), sediment).material_override = _field_material(sediment, 1, true)
	for n in 21:
		var x := float((n * 11) % 21) - 10.0
		var z := float((n * 19) % 19) - 9.0 + cos(n * 7.1) * 4.0
		var tint := sediment.darkened(0.24 + 0.11 * sin(n * 1.1))
		var rock := _rock(Vector3(x, -8.58, z), Vector3(0.84, 0.21 + 0.55 * absf(sin(n * 1.8)), 0.63), tint)
		rock.material_override = _field_material(tint, 1, true)
		rock.rotation.y = n * 0.63
	_add_rock_shelves(sediment, site == "drowned_city")
	_add_silt()
	_drowned_neighborhood()


func _lighthouse() -> void:
	var at := Vector3(-0.8, 0, -5.3)
	at.y = Layout.surface("kuroshio_beacon", at)
	var stone := Color("#bfb69e")
	_box(self, Vector3(2.26, 0.22, 2.0), at + Vector3.UP * 0.04, stone.darkened(0.31))
	_cylinder(self, 0.68, 2.8, at + Vector3.UP * 1.45, stone)
	_cylinder(self, 0.73, 0.32, at + Vector3.UP * 2.88, Color("#a0553a"))
	_cylinder(self, 0.47, 0.49, at + Vector3.UP * 3.20, Color("#334b50"))
	for angle in range(6):
		var rim := Vector3(cos(angle * TAU / 6.0), 0, sin(angle * TAU / 6.0)) * 0.48
		_tube(self, at + rim + Vector3.UP * 3.01, at + rim + Vector3.UP * 3.48, 0.035, Color("#a37552"))
	_cylinder(self, 0.55, 0.1, at + Vector3.UP * 3.51, stone.darkened(0.23))
	for step in range(8):
		var y := float(step) * 0.18
		_box(self, Vector3(0.53, 0.044, 0.08), at + Vector3(0.29, 0.15 + y, 0.76), Color("#946848"))


func _customs_platform() -> void:
	var origin := Vector3(4.2, 0.08, -3.10)
	var dock := PlatformModels.create_grating_deck(Vector2i.ZERO)
	dock.position = origin
	dock.scale = Vector3(3.4, 1.0, 2.7)
	add_child(dock)
	var steel := Color("#627d78")
	for x: float in [-1.4, 1.4]:
		_tube(self, origin + Vector3(x, 0, -0.72), origin + Vector3(x, 1.83, -0.72), 0.07, steel)
	_tube(self, origin + Vector3(-1.4, 1.83, -0.72), origin + Vector3(1.4, 1.83, -0.72), 0.065, steel)
	_tube(self, origin + Vector3(-1.4, 1.83, -0.72), origin + Vector3(-0.7, 1.83, 1.01), 0.035, Color("#aa784c"))
	var float_hull := PlatformModels.create_debris("barrel")
	float_hull.position = origin + Vector3(-1.0, 0.04, 0.84)
	add_child(float_hull)


func _cable_station() -> void:
	var housing := Color("#456566")
	_box(self, Vector3(2.87, 1.05, 2.24), Vector3(2.7, -7.58, -5.8), housing).material_override = _field_material(housing, 2, true)
	for x: float in [1.65, 2.45, 3.25]:
		_box(self, Vector3(0.47, 0.29, 0.05), Vector3(x, -7.49, -4.665), Color("#111f28"))
	for index in range(12):
		var start := Vector3(-2.2 + index * 0.41, -8.48, 0.8 - index * 0.56)
		var finish := start + Vector3(0.41, 0.0, -0.56)
		_tube(self, start, finish, 0.13, Color("#6f5751"))
		if index % 3 == 0:
			_tube(self, start, start + Vector3.UP * 0.38, 0.066, Color("#c7a868"))
	_diving_fill(Vector3(3.2, -6.1, -4.15), Color("#91c6bd"), 5.6)


func _floating_city(workshops: bool) -> void:
	var roof := Color("#ad7652") if workshops else Color("#507b80")
	var wood := Color("#9d8265")
	for side: float in [-1.0, 1.0]:
		for index in range(3):
			var module := Vector3(side * 5.18, 0.05, -1.3 - index * 2.83)
			_box(self, Vector3(3.1, 0.52, 2.65), module, wood.darkened(0.25))
			for rail: float in [-1.2, 1.2]:
				_box(self, Vector3(0.3, 0.38, 2.46), module + Vector3(rail, -0.19, 0), Color("#303f45"))
			var cabin_height := (1.20 if workshops else 1.38) + 0.12 * index
			_box(self, Vector3(2.26, cabin_height, 1.76), module + Vector3(0.1, 0.28 + cabin_height / 2, -0.26), wood.lightened(0.18))
			var canopy := _box(self, Vector3(2.48, 0.12, 1.96), module + Vector3(0.1, 0.3 + cabin_height, -0.26), roof)
			canopy.rotation.x = 0.08
			for aperture in range(3):
				var window := module + Vector3((aperture - 1) * 0.65, 0.56 + cabin_height * 0.36, 0.63)
				_box(self, Vector3(0.42, 0.27, 0.055), window, Color("#334854"))
			if workshops:
				_add_asset(GasCompressor, module + Vector3(-0.94, 0.36, 0.90), 0.36, 0.5, "WorkshopEquipment")
			else:
				var lamp := module + Vector3(-1.2, 0.30, 0.94)
				_tube(self, lamp, lamp + Vector3.UP * 1.65, 0.032, Color("#45595b"))
				_box(self, Vector3(0.19, 0.11, 0.13), lamp + Vector3.UP * 1.67, Color("#e1b971"))
			if index == 1:
				_box(self, Vector3(0.84, 0.14, 4.94), module + Vector3(-side * 1.14, 0.24, -1.38), wood)


func _tidal_gate_city() -> void:
	var concrete := Color("#718982")
	var steel := Color("#415f68")
	_box(self, Vector3(12.0, 0.27, 4.2), Vector3(-1.2, -8.48, -5.75), concrete)
	for index in range(3):
		var district := Vector3(-5.05 + index * 0.98, -8.25, -3.94)
		var block := Node3D.new()
		block.position = district
		block.scale = Vector3(0.58, 0.94, 0.79)
		add_child(block)
		_old_building(block, 2.35 + index * 0.76, index, concrete, steel, Color("#223f49"))
	var gate := Vector3(4.0, -8.20, -5.73)
	for side: float in [-1.0, 1.0]:
		_box(self, Vector3(0.22, 2.04, 0.24), gate + Vector3(side * 1.15, 0.92, 0), steel)
	_box(self, Vector3(2.60, 0.22, 0.28), gate + Vector3(0, 1.94, 0), steel)
	for slat in range(7):
		_box(self, Vector3(2.09, 0.11, 0.20), gate + Vector3(0, 0.20 + slat * 0.163, 0), concrete.darkened(0.27))
	_diving_fill(Vector3(4.2, -5.3, -5.4), Color("#84c6bc"), 5.4)


func _transfer_wreck() -> void:
	var frame := Color("#647a79")
	var red := Color("#aa6345")
	var split := Layout.ADELAIDE_WRECK_HULL
	var bow := Vector3(split.position.x + 1.40, -8.30, -1.80)
	var stern := Vector3(split.end.x - 1.57, -8.38, -1.80)
	_add_asset(AdelaideBow, bow, 1.0, 0.06, "BrokenTransferBow")
	_add_asset(AdelaideStern, stern, 1.0, -0.05, "BrokenTransferStern")
	var corridor := Color("#bc965e")
	for index in range(8):
		var at := Vector3(3.75, -8.40 + sin(index * 0.9) * 0.11, 2.7 - index * 1.12)
		_tube(self, at, at + Vector3(0, 0.55, 0), 0.054, corridor)
		_box(self, Vector3(0.34, 0.09, 0.18), at + Vector3.UP * 0.49, corridor)
		if index < 7:
			_tube(self, at + Vector3.UP * 0.11, at + Vector3(0, 0.11, -1.12), 0.028, red)
	for index in range(10):
		var at := Vector3(-6.6 + index * 1.35, -8.37, -5.7 + cos(index * 1.92) * 0.37)
		var piece := _box(self, Vector3(0.63, 0.14, 0.51), at, frame)
		piece.rotation = Vector3(0.1, index * 0.88, -0.11)
	_diving_fill(Vector3(4.4, -6.15, -5.0), Color("#89d7d0"), 5.5)


func _polar_seabed() -> void:
	var floor_mesh := SurfaceTool.new()
	floor_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEDIMENT := Color("#526a69")
	for row in range(-30, 31):
		for column in range(-31, 32):
			var a := _polar_floor_point(column, row)
			var b := _polar_floor_point(column + 1, row)
			var c := _polar_floor_point(column, row + 1)
			var d := _polar_floor_point(column + 1, row + 1)
			var shaded := SEDIMENT.lerp(Color("#2a4b56"), (0.5 + 0.5 * sin(a.x * 0.64 - a.z * 0.41)) * 0.64)
			shaded = shaded.lightened(0.095 * smoothstep(-8.66, -8.32, a.y))
			_terrain_triangle(floor_mesh, [a, b, c, b, d, c], shaded)
	floor_mesh.generate_normals()
	var floor_view := MeshInstance3D.new()
	floor_view.mesh = floor_mesh.commit()
	floor_view.material_override = _field_material(Color.WHITE, 1, true, true)
	add_child(floor_view)
	_add_rock_shelves(SEDIMENT, false)
	for index in range(12):
		var z := -9.0 + float(index) * 1.71
		var x := -7.48 + 0.53 * sin(float(index) * 4.21)
		if index % 2 == 0:
			x = -x
		var stone := _rock(Vector3(x, -8.65, z), Vector3(1.22, 0.46, 0.75), SEDIMENT.darkened(0.38))
		stone.rotation = Vector3(0.22, float(index) * 0.74, 0.2)
		stone.material_override = _field_material(SEDIMENT.darkened(0.29), 1, true)
	_add_silt()


func _polar_floor_point(column: int, row: int) -> Vector3:
	var x := float(column) * 1.65
	var z := float(row) * 1.65
	var basin := 0.24 * sin(z * 0.46 - x * 0.34) - 0.19 * cos(z * 0.87 + x * 0.28)
	var shelf := pow(smoothstep(6.5, 17.0, absf(x - 1.34 * sin(z * 0.15))), 1.45) * 2.1
	return Vector3(x, -8.83 + basin + shelf, z)


func _drowned_neighborhood() -> void:
	var concrete := Color("#8e9386")
	var steel := Color("#3f5b5c")
	var glass := Color("#24434a")
	_box(self, Vector3(3.84, 0.20, 20), Vector3(0, -8.54, -0.8), Color("#3a4b50")).material_override = _field_material(Color("#3a4b50"), 2, true)
	for side: float in [-1.0, 1.0]:
		var curb_x := side * 2.26
		_box(self, Vector3(0.63, 0.19, 20), Vector3(curb_x, -8.48, -0.8), concrete.darkened(0.14))
		_box(self, Vector3(0.07, 0.08, 20), Vector3(side * 1.92, -8.37, -0.8), concrete)
	for n in 8:
		_box(self, Vector3(0.16, 0.018, 1.1), Vector3(0, -8.429, float(n) * 2.1 - 7), Color("#c6b990"))
	for n in 6:
		_box(self, Vector3(2.98, 0.028, 0.19), Vector3(0, -8.425, 3.31 + float(n) * 0.32), Color("#c4c5a7"))
	for n in 6:
		var row := floori(float(n) / 2.0)
		var height := 2.1 + float(n % 4) * 0.62
		var origin := Vector3(-6.9 if n % 2 == 0 else 6.9, -8.8, -6.9 + float(row) * 4.5)
		var block := Node3D.new()
		block.position = origin
		add_child(block)
		_old_building(block, height, n, concrete, steel, glass)
	_add_asset(Scrubber, Vector3(3.05, -8.51, -5.25), 0.73, -PI * 0.20, "SunkenPumpSkid")
	for n in 4:
		var base := Vector3(-2.32, -8.35, float(n) * 3.9 - 7.4)
		var top := base + Vector3(0.10, 2.44, 0)
		_tube(self, base, top, 0.047, steel)
		_tube(self, top, top + Vector3(0.48, 0.10, 0), 0.038, steel)
		_box(self, Vector3(0.28, 0.08, 0.16), top + Vector3(0.51, 0.09, 0), Color("#b2b396"))
	var shelter := Vector3(3.4, -8.6, -5.2)
	_box(self, Vector3(1.0, 0.11, 2.3), shelter + Vector3(0, 0.1, 0), concrete)
	_box(self, Vector3(0.96, 0.18, 2.18), shelter + Vector3(0, 1.05, 0.02), steel.lightened(0.3))
	_box(self, Vector3(0.045, 0.86, 1.84), shelter + Vector3(0.44, 0.55, 0), glass.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		_tube(self, shelter + Vector3(0.42, 0.16, side * 0.91), shelter + Vector3(0.42, 1.05, side * 0.91), 0.047, steel)
	_diving_fill(Vector3(-2.2, -3.3, -4.0), Color("#8abccf"), 3.8)


func _old_building(block: Node3D, height: float, variant: int, stone: Color, steel: Color, glass: Color) -> void:
	var facade := stone.lerp(Color("#607475"), float(variant % 3) * 0.24)
	var stories := floori(height / 0.69)
	_box(block, Vector3(2.67, 0.24, 2.70), Vector3(0, 0.12, 0), stone.darkened(0.27))
	_box(block, Vector3(2.48, height - 0.2, 2.48), Vector3(0, height * 0.5, 0), facade).material_override = _field_material(facade, 2, true)
	for floor_index in stories:
		var floor_y := 0.49 + float(floor_index) * 0.62
		for axis in 2:
			var panel := Node3D.new()
			panel.rotation.y = float(axis) * PI * 0.5
			block.add_child(panel)
			_box(panel, Vector3(2.25, 0.31, 0.08), Vector3(0, floor_y, 1.245), glass)
			_box(panel, Vector3(2.63, 0.10, 0.14), Vector3(0, floor_y - 0.18, 1.31), stone.lightened(0.15))
			for post: float in [-0.82, 0.0, 0.82]:
				_box(panel, Vector3(0.085, 0.38, 0.09), Vector3(post, floor_y, 1.30), facade)
	_box(block, Vector3(2.73, 0.15, 2.73), Vector3(0, height - 0.13, 0), stone.lightened(0.13))
	_box(block, Vector3(2.38, 0.035, 2.38), Vector3(0, height - 0.035, 0), facade).material_override = _field_material(facade.darkened(0.26), 2, true)
	if variant % 2 == 0:
		_box(block, Vector3(0.96, 0.25, 0.88), Vector3(-0.46, height + 0.04, -0.28), steel)
	else:
		_tube(block, Vector3(-0.8, height + 0.04, -0.64), Vector3(1.02, height + 0.35, -0.64), 0.095, steel)
		_box(block, Vector3(0.7, 0.40, 0.71), Vector3(-0.67, height + 0.11, 0.40), stone)
	for ledge: float in [-1.24, 1.24]:
		_box(block, Vector3(2.68, 0.15, 0.10), Vector3(0, height + 0.045, ledge), stone)
		_box(block, Vector3(0.10, 0.15, 2.68), Vector3(ledge, height + 0.045, 0), stone)


func _research_station() -> void:
	var station := PolarStation.new()
	add_child(station)
	station.assemble()
	_diving_fill(Vector3(2.6, -4.7, -2.3), Color("#9fdbd1"), 6.0)

func _add_rock_shelves(tint: Color, city: bool) -> void:
	for index in 15:
		var shore := -1.0 if index % 2 == 0 else 1.0
		var z := -13.4 + float(index / 2) * 3.26
		var x := shore * (11.1 if city else 9.55) + sin(float(index) * 2.16) * 0.79
		var point := Vector3(x, -8.88, z)
		var scale_factor := 1.0 + 0.28 * sin(float(index) * 3.1)
		var rock := _rock(point, Vector3(2.9, 1.22, 2.51) * scale_factor, tint)
		rock.rotation = Vector3(0.17 * sin(index), index * 0.57, 0.22 * cos(index))
		rock.material_override = _field_material(tint.darkened(0.25), 1, true)


func _deck_fixture(position: Vector3) -> void:
	var slab := PlatformModels.create_grating_deck(Vector2i(0, 1))
	slab.position = position - Vector3.UP * 0.30
	slab.scale = Vector3(1.54, 0.74, 1.30)
	add_child(slab)


func _add_asset(scene: PackedScene, position: Vector3, size: float, yaw: float, name_text: String) -> void:
	var item := scene.instantiate() as Node3D
	item.name = name_text
	item.position = position
	item.scale = Vector3.ONE * size
	item.rotation.y = yaw
	add_child(item)


func _field_material(tint: Color, surface: int, submerged: bool, use_vertex_color := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FieldSurface
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("surface", surface)
	material.set_shader_parameter("submerged", submerged)
	material.set_shader_parameter("use_vertex_color", use_vertex_color)
	return material


func _diving_fill(position: Vector3, tint: Color, distance: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = position
	lamp.light_color = tint
	lamp.light_energy = 2.4
	lamp.omni_range = distance
	add_child(lamp)


func _add_silt() -> void:
	var flake := SphereMesh.new()
	flake.radius = 0.024
	flake.height = 0.048
	flake.radial_segments = 5
	flake.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#709596")
	flake.material = material
	var motes := MultiMeshInstance3D.new()
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.multimesh = MultiMesh.new()
	motes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	motes.multimesh.mesh = flake
	motes.multimesh.instance_count = 88
	for n in motes.multimesh.instance_count:
		var point := Vector3(sin(n * 8.21) * 10.7, -7.5 + fposmod(n * 0.73, 6.6), cos(n * 2.12) * 10.5)
		motes.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, point))
	add_child(motes)


func _rock(position: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var stone := SphereMesh.new()
	stone.radial_segments = 5
	stone.rings = 3
	var model := _place_mesh(self, stone, position, tint)
	model.scale = dimensions
	return model


func _tube(parent: Node3D, start: Vector3, finish: Vector3, radius: float, tint: Color) -> MeshInstance3D:
	var span := finish - start
	var tube := _cylinder(parent, radius, span.length(), (start + finish) * 0.5, tint)
	tube.quaternion = Quaternion(Vector3.UP, span.normalized())
	return tube


func _home(submerged: bool, land: bool) -> void:
	if submerged:
		var recovery_skid := Layout.HOME + Vector3(0.89, -0.20, 0)
		var frame := PlatformModels.create_grating_deck(Vector2i(0, 1))
		frame.position = recovery_skid
		frame.scale = Vector3(1.7, 0.65, 1.42)
		add_child(frame)
		for x in [-1.0, 1.0]:
			var brace := recovery_skid + Vector3(x * 0.61, 0.06, 0.55)
			_tube(self, brace, brace + Vector3(0, -1.56, -0.12), 0.043, Color("#a58a50"))
			_tube(self, brace, brace + Vector3(0, 0.05, -1.12), 0.052, Color("#ba8f50"))
		var beacon := recovery_skid + Vector3(0.61, 0.25, -0.45)
		_tube(self, beacon, beacon + Vector3.UP * 0.18, 0.078, Color("#c5dbc1"))
	else:
		var dock := _vehicle(false, false, true)
		dock.position = Layout.HOME + Vector3(-1.6 if land else 1.8, 0, 0)
		add_child(dock)


func _vehicle(submerged: bool, land: bool, large: bool) -> Node3D:
	var model := Node3D.new()
	if land:
		_cylinder(model, 0.24, 0.62, Vector3(0, 0.47, 0), Color("#4e725d"))
		_cylinder(model, 0.16, 0.18, Vector3(0, 0.86, 0), Color("#e8b765"))
		_box(model, Vector3(0.24, 0.33, 0.16), Vector3(0, 0.56, 0.19), Color("#6b4f39"))
	else:
		_box(model, Vector3(0.85, 0.27, 1.48), Vector3(0, 0.044, 0), Color("#bd6c3e") if submerged else Color("#da6b33"))
		_box(model, Vector3(0.62, 0.17, 1.04), Vector3(0, 0.22, 0.03), Color("#778985"))
		_box(model, Vector3(0.28, 0.24, 0.40), Vector3(0, 0.37, 0.32), Color("#3f5757"))
		if submerged:
			for x in [-0.49, 0.49]:
				_box(model, Vector3(0.16, 0.16, 1.16), Vector3(x, 0.02, 0), Color("#c09667"))
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("#a0e3ec")
			lamp.light_energy = 3.0
			lamp.omni_range = 3.8
			lamp.position = Vector3(0, 0.5, -0.72)
			model.add_child(lamp)
		if large:
			model.scale = Vector3(1.2, 1.0, 1.3)
	return model


func _polar_vehicle() -> Node3D:
	var model := Node3D.new()
	model.name = "PolarSubmersible"
	var orange := Color("#d97d4e")
	var rubber := Color("#3d555d")
	var hull := CapsuleMesh.new()
	hull.radius = 0.405
	hull.height = 1.76
	hull.radial_segments = 24
	hull.rings = 7
	var body := _place_mesh(model, hull, Vector3.UP * 0.22, orange)
	body.rotation.x = PI * 0.5
	body.scale.y = 1.13
	body.scale.z = 0.73
	var canopy := SphereMesh.new()
	canopy.radius = 0.31
	canopy.height = 0.62
	canopy.radial_segments = 20
	canopy.rings = 7
	var glass := _place_mesh(model, canopy, Vector3(0, 0.42, -0.20), Color("#497881"))
	glass.scale = Vector3(0.89, 0.77, 1.28)
	for side: float in [-1.0, 1.0]:
		var axis := Vector3(side * 0.38, 0.12, 0)
		_tube(model, axis + Vector3(0, 0, -0.59), axis + Vector3(0, 0, 0.55), 0.094, rubber)
		_tube(model, axis + Vector3(0, 0, 0.38), axis + Vector3(0, 0, 0.69), 0.118, orange)
		_tube(model, axis + Vector3(0, 0, -0.60), axis + Vector3(0, 0, -0.64), 0.061, Color("#d1f5e4"))
		PlatformModels._pipe(model, axis + Vector3(0, -0.23, -0.48), axis + Vector3(0, -0.23, 0.49), 0.030, rubber)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color("#b5ede4")
	lamp.light_energy = 1.9
	lamp.spot_range = 5.8
	lamp.spot_angle = 42.0
	lamp.position = Vector3(0, 0.22, -0.83)
	lamp.rotation.x = -0.21
	model.add_child(lamp)
	return model


func _mark(record: Dictionary, submerged: bool, land: bool) -> void:
	var group := Node3D.new()
	add_child(group)
	group.position = record["pos"]
	var tint := Color("#d0a468") if record["material"] != "" else Color("#8bd5bc")
	var dimensions := Vector3(0.7, 0.56, 0.64)
	if land:
		var stone := _box(group, Vector3(1.25, 0.35, 1.1), Vector3(0, 0.12, 0), Color("#6c5145"))
		stone.rotation.y = 0.54
		dimensions = Vector3(0.8, 0.37, 0.62)
	if record["material"] == "survivor_record":
		_box(group, Vector3(1.36, 0.24, 1.38), Vector3(0, 0.08, 0), Color("#f09f55"))
		_cylinder(group, 0.15, 0.52, Vector3(0, 0.49, 0), Color("#56796a"))
	match record["material"]:
		"", "city_record":
			_sealed_object(group, record["material"], tint)
		"kuroshio_log", "malacca_log", "azores_log", "yanbu_berth_register", "grit_cargo_register", "singapore_log":
			_sealed_object(group, record["material"], tint)
		"antarctic_archive":
			_polar_archive_canister(group)
		"adelaide_manifest":
			var cabinet := AdelaideManifest.instantiate() as Node3D
			cabinet.name = "TransferManifestCase"
			group.add_child(cabinet)
		"salvage_mix":
			var recovery_crate := PlatformModels.create_debris("crate")
			recovery_crate.scale = Vector3.ONE * 1.34
			group.add_child(recovery_crate)
			_box(group, Vector3(0.30, 0.035, 0.21), Vector3(0, 0.41, 0), tint)
		"city_plastic":
			_plastic_salvage(group)
		"survivor_record":
			for side: float in [-1.0, 1.0]:
				_tube(group, Vector3(side * 0.52, 0.15, -0.56), Vector3(side * 0.52, 0.15, 0.56), 0.14, tint)
		_:
			_box(group, dimensions, Vector3(0, 0.28, 0), tint.darkened(0.13))
	marks[record["id"]] = group


func _polar_archive_canister(group: Node3D) -> void:
	var canister := PlatformModels._pivot(group, "PressureCanister", Vector3.UP * 0.19)
	canister.rotation.y = -0.26
	var brass := Color("#c7a664")
	var steel := Color("#698588")
	_tube(canister, Vector3.LEFT * 0.37, Vector3.RIGHT * 0.37, 0.21, steel)
	for x: float in [-0.37, -0.19, 0.19, 0.37]:
		_tube(canister, Vector3(x - 0.038, 0, 0), Vector3(x + 0.038, 0, 0), 0.227, brass)
	_tube(canister, Vector3(0.405, 0, 0), Vector3(0.448, 0, 0), 0.17, Color("#547477"))
	for side: float in [-0.18, 0.18]:
		PlatformModels._pipe(canister, Vector3(side, 0.17, 0), Vector3(side, 0.31, 0), 0.031, brass)
	PlatformModels._pipe(canister, Vector3(-0.18, 0.31, 0), Vector3(0.18, 0.31, 0), 0.032, brass)


func _plastic_salvage(group: Node3D) -> void:
	var polymer := Color("#72a2a5")
	var bundle := PlatformModels._pivot(group, "RecoveredPlasticSheets", Vector3.UP * 0.24)
	bundle.rotation_degrees = Vector3(-9.0, 22.0, 16.0)
	for index in range(3):
		var height := float(index) * 0.075
		PlatformModels._box(bundle, Vector3(1.09, 0.045, 0.65), Vector3(float(index) * 0.04, height, 0), polymer.darkened(0.11 * index))
	for side: float in [-0.36, 0.36]:
		PlatformModels._box(bundle, Vector3(0.09, 0.225, 0.69), Vector3(side, 0.065, 0), Color("#61574b"))
		_tube(group, Vector3(side, -1.32, 0), Vector3(side, 0.22, 0), 0.022, Color("#746b50"))
	var float_chamber := _tube(group, Vector3(-0.29, 0.68, -0.13), Vector3(0.29, 0.68, -0.13), 0.095, Color("#c8a974"))
	float_chamber.name = "BuoyantRecoveryMarker"


func _sealed_object(group: Node3D, material: String, tint: Color) -> void:
	if material.is_empty():
		_tube(group, Vector3(0, 0.03, 0), Vector3(0, 0.61, 0), 0.12, tint)
		for height: float in [0.12, 0.44]:
			_tube(group, Vector3(0, height, 0), Vector3(0, height + 0.08, 0), 0.19, Color("#3d6662"))
		_tube(group, Vector3(0, 0.64, 0), Vector3(0, 0.86, 0), 0.024, Color("#b7d4bd"))
		return
	var housing := Color("#3c655d")
	_box(group, Vector3(0.87, 0.52, 0.67), Vector3(0, 0.31, 0), housing).material_override = _field_material(housing, 3, true)
	_box(group, Vector3(0.94, 0.10, 0.72), Vector3(0, 0.56, 0), housing.lightened(0.18))
	_box(group, Vector3(0.35, 0.12, 0.03), Vector3(0.02, 0.41, 0.34), tint)
	for side: float in [-1.0, 1.0]:
		_box(group, Vector3(0.085, 0.22, 0.06), Vector3(side * 0.29, 0.43, 0.35), Color("#73898d"))


func _box(parent: Node3D, size: Vector3, position: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _place_mesh(parent, mesh, position, tint)


func _cylinder(parent: Node3D, radius: float, height: float, position: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	return _place_mesh(parent, mesh, position, tint)


func _place_mesh(parent: Node3D, mesh: PrimitiveMesh, position: Vector3, tint: Color) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.73
	model.material_override = material
	model.position = position
	parent.add_child(model)
	return model

