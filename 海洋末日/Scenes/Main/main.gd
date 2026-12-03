extends Node3D

const Simulation = preload("res://Simulation/prototype_simulation.gd")
const PlatformVisuals = preload("res://Scenes/Platform/platform_visuals.gd")
const ReviewDeckVisuals = preload("res://Scenes/Platform/review_deck_visuals.gd")
const SalvageMotion = preload("res://Scenes/Platform/salvage_motion.gd")
const StationProject = preload("res://Simulation/CreationBench/station_project.gd")
const StationScene = preload("res://Scenes/FloatingStation/floating_station.tscn")
const LocalBlueprintClient = preload("res://Scenes/CreationBench/local_blueprint_client.gd")
const WeatherSimulation = preload("res://Simulation/Weather/weather_simulation.gd")
const WeatherEffects = preload("res://Scenes/Weather/weather_effects.gd")
const Mooring = preload("res://Scenes/Platform/invisible_mooring.gd")
const LiquidRoute = preload("res://Scenes/Platform/liquid_route.gd")
const Facilities = preload("res://Scenes/Facilities/workshop_facilities.gd")
const IndustryCatalog = preload("res://Data/Industry/industry_catalog.gd")
const Harbour = preload("res://Scenes/Main/harbour_gameplay.gd")
const AnchorDetail = preload("res://Scenes/Platform/anchor_detail.gd")
const ArrivalSession = preload("res://Scenes/Onboarding/arrival_session.gd")
const StarterMesh := preload("res://Scenes/Construction/three_starter_asset.gd")
const STEP_SECONDS := 0.1
const DECK_Y := 0.32
const CREW_SPEED := 1.52
const SAVE_PATH := "user://salvage_prototype.json"
const REVIEW_TEMPLATE := "res://Data/Review/harbour_review.tres"
const REVIEW_SAVE_PATH := "user://harbour_review_progress.json"
const EQUIPMENT_NAME_MS := 270
const RAIL_SPACING := 4
const INDUSTRY_MOTION_BY_RECIPE := [
	"boiler", "heat_boiler", "steam_heat_recovery", "steam_bypass", "turbine",
	"desalination", "distillation", "concentrate_brine", "wash_salvage",
]
const CREW_REST_POINT := Vector3(-1.58, DECK_Y, 0.66)

var simulation := Simulation.new()
var _anchor_details: Node3D
var weather := WeatherSimulation.new()
var _model := LocalBlueprintClient.new()
var _weather_effects := WeatherEffects.new()
var _harbour := Harbour.new()
var _accumulated := 0.0
var _speed := 1
var _build_kind := ""
var _deck_nodes: Dictionary = {}
var _batched_deck: ReviewDeckVisuals
var _rail_nodes: Dictionary = {}
var _rail_layout := Vector3i(-1, -1, -1)
var _equipment_nodes: Dictionary = {}
var _debris_nodes: Dictionary = {}
var _preview: MeshInstance3D
var _worker: Node3D
var _daytime := 0.0
var _crank_angle := 0.0
var _water_motion_time := 0.0
var _camera_target := Vector3(-1.15, 0.0, 0.90)
var _drag_button := 0
var _drag_distance := 0.0
var _drag_origin := Vector2.ZERO
var _drag_started := 0
var _touches: Dictionary[int, Vector2] = {}
var _pinching := false
var _world_held := false
var _relocation_held := false
var _name_tags: Dictionary = {}
var _names_until := 0
var _moving_salvage := Vector2i(100, 100)
var _moving_water := ""
var _active_save_path := SAVE_PATH
var _station: Node3D
var _station_mooring: RigidBody3D
var _bench: Node3D
var _bed: Node3D
var _sprouts: Array[Node3D] = []
var _snow_cap: Node3D
var _hose: Node3D
var _transfer_main: Node3D
var _gangway: MeshInstance3D
var _ship_lines: Array[Node3D] = []
var _sea_intake: Node3D
var _sea_feed_line: Node3D
var _last_hose_end := Vector3.INF
var _worker_route: Array[Vector3] = []
var _worker_order := "idle"
var _walk_cycle := 0.0
var _facilities: Dictionary = {}
var _facility_moorings: Dictionary = {}
var _arrival: Node

@export var arrival_enabled := false

@onready var _camera: Camera3D = $Camera
@onready var _ocean: Node3D = $Ocean
@onready var _hud = $HUD


func _ready() -> void:
	if _mobile_controls():
		get_window().content_scale_size = Vector2i(840, 500)
	_camera.position = _camera_target + Vector3(10.0, 13.6, 15.5)
	_camera.look_at(_camera_target)
	$Sun.position = Vector3(-0.47, 0.62, -0.62) * 14.0
	$Sun.look_at(Vector3.ZERO)
	var ship_environment: Environment = $WorldEnvironment.environment
	ship_environment.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	if "--winter" in OS.get_cmdline_user_args():
		_enter_winter_review()
	add_child(_weather_effects)
	_weather_effects.bind_environment($WorldEnvironment, $Sun)
	_hud.pump_toggled.connect(_operate_inspected)
	_hud.filter_toggled.connect(_toggle_filter)
	_hud.station_hose_requested.connect(_toggle_station_hose)
	_hud.station_service_requested.connect(_service_station)
	_hud.water_draw_requested.connect(_draw_water)
	_hud.freshwater_valve_requested.connect(_toggle_freshwater_valve)
	_hud.sea_intake_requested.connect(_toggle_sea_intake)
	_hud.pump_motor_requested.connect(_toggle_pump_motor)
	_hud.brine_transfer_requested.connect(_send_brine_to_workshop)
	_hud.warehouse_action_requested.connect(_warehouse_action)
	_hud.chart_command.connect(_harbour.command)
	_hud.blueprint_selected.connect(_harbour.choose)
	_hud.detailed_blueprint_requested.connect(_toggle_workshop)
	_hud.harbour_action_requested.connect(_harbour.on_action)
	_hud.workshop.part_selected.connect(_put_part)
	_hud.workshop.part_removed.connect(_remove_part)
	_hud.workshop.mount_selected.connect(_set_mount)
	_hud.workshop.ports_requested.connect(_test_ports)
	_hud.workshop.fabrication_requested.connect(_build_station)
	_hud.workshop.model_requested.connect(_request_model)
	add_child(_model)
	_model.suggestion_ready.connect(_receive_model)
	_model.suggestion_failed.connect(_model_failed)
	_preview = _create_preview()
	add_child(_preview)
	_worker = PlatformVisuals.create_worker()
	add_child(_worker)
	_worker.position = _crew_rest_point()
	_create_workshop_objects()
	_anchor_details = AnchorDetail.create()
	$Platform.add_child(_anchor_details)
	_create_station_hose()
	add_child(_harbour)
	_harbour.bind(self)
	_harbour.service_network.update_visuals(simulation, 0.0, {})
	_refresh_scene()
	_add_pipes()
	_arrival = ArrivalSession.new()
	add_child(_arrival)
	_arrival.bind(self)
	if "--review-save" in OS.get_cmdline_user_args():
		_load_review_game()
	elif arrival_enabled and "--no-intro" not in OS.get_cmdline_user_args():
		_arrival.open_cinematic()
	else:
		_hud.notify("轻触查看或打捞，长按打开作业菜单，双指缩放。" if _mobile_controls() else "左键查看或打捞，右键打开当前位置的作业菜单。")


func _process(delta: float) -> void:
	_daytime += delta
	_accumulated = minf(_accumulated + delta * _speed, 0.8)
	var advanced := false
	while _accumulated >= STEP_SECONDS:
		_accumulated -= STEP_SECONDS
		simulation.industry.set_ambient_temperature(weather.temperature_c)
		simulation.step()
		weather.advance_tick(simulation.tick)
		simulation.settlement.step(simulation.tick, weather, simulation.worker_assigned or simulation.station.crew_assigned or not _harbour.crew_order.is_empty())
		_harbour.tick()
		advanced = true
	if advanced:
		_refresh_scene()
	_update_floating_visuals(delta)
	_update_worker(delta * _speed)
	_update_water_line_motion(delta * _speed)
	_update_salvage_motion()
	_update_station()
	_update_facilities()
	_harbour.update_visuals()
	_weather_effects.apply_weather(weather, _camera_target)
	_ocean.apply_weather(weather, delta)
	_update_hover()
	_update_equipment_names()
	if _drag_button == MOUSE_BUTTON_LEFT and _drag_distance < 6.0 and not _world_held and not _pinching:
		if Time.get_ticks_msec() - _drag_started >= 480:
			if _harbour.begin_move(_drag_origin) or _begin_salvage_move(_drag_origin) or _begin_water_move(_drag_origin):
				_world_held = true
				_relocation_held = _harbour.moving_installation > 0 or _has_salvage_move() or not _moving_water.is_empty()
			elif _mobile_controls() or not _harbour.equipment_id.is_empty() or _has_salvage_move() or not _moving_water.is_empty():
				_world_held = true
				_handle_secondary(_drag_origin)
	_arrival.update()


func _set_speed(speed: int) -> void:
	_speed = speed
	if speed == 0:
		_accumulated = 0.0


func _input(event: InputEvent) -> void:
	if _harbour.local_expedition_visible():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_track_pinch(event)
		return
	if _pinching and (event is InputEventMouseButton or event is InputEventMouseMotion):
		get_viewport().set_input_as_handled()
		if event is InputEventMouseButton and not event.pressed and _touches.is_empty():
			_pinching = false
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if event.pressed:
			if not _blocks_world(event.position):
				_drag_button = event.button_index
				_drag_distance = 0.0
				_drag_origin = event.position
				_drag_started = Time.get_ticks_msec()
				_world_held = false
				_relocation_held = false
				get_viewport().set_input_as_handled()
		elif _drag_button == event.button_index:
			if _relocation_held and event.position.distance_to(_drag_origin) >= 8.0 and not _blocks_world(event.position):
				_click_world(event.position)
			_relocation_held = false
			if _drag_button == MOUSE_BUTTON_RIGHT and _drag_distance < 4.0:
				_handle_secondary(event.position)
			if _drag_button == MOUSE_BUTTON_LEFT and _drag_distance < 5.0 and not _world_held and not _blocks_world(event.position):
				_click_world(event.position)
			_drag_button = 0
			get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and _drag_button != 0:
		if _world_held:
			return
		_drag_distance += event.relative.length()
		if _drag_button == MOUSE_BUTTON_LEFT and event.position.distance_to(_drag_origin) < 5.0 and _drag_distance < 5.0:
			get_viewport().set_input_as_handled()
			return
		var metres_per_pixel := _camera.size / get_viewport().get_visible_rect().size.y
		var forward := -_camera.global_basis.z
		forward.y = 0.0
		var shift: Vector3 = (-_camera.global_basis.x * event.relative.x + forward.normalized() * event.relative.y) * metres_per_pixel
		_camera.position += shift
		_camera_target += shift
		if _drag_distance >= 5.0 and not shift.is_zero_approx():
			_arrival.record("pan")
			_names_until = Time.get_ticks_msec() + EQUIPMENT_NAME_MS
		get_viewport().set_input_as_handled()


func _track_pinch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not _blocks_world(event.position):
			_touches[event.index] = event.position
		elif not event.pressed:
			_touches.erase(event.index)
			if _touches.is_empty():
				_end_pinch.call_deferred()
		if _touches.size() > 1:
			_pinching = true
			_drag_button = 0
			_relocation_held = false
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var previous: Vector2 = _touches[event.index]
		_touches[event.index] = event.position
		if _pinching and _touches.size() == 2:
			var fingers := _touches.keys()
			var other: Vector2 = _touches[fingers[1] if fingers[0] == event.index else fingers[0]]
			var old_distance := previous.distance_to(other)
			var new_distance: float = event.position.distance_to(other)
			if old_distance > 14.0 and new_distance > 14.0:
				_zoom((event.position + other) * 0.5, old_distance / new_distance)


func _end_pinch() -> void:
	if _touches.is_empty():
		_pinching = false


func _mobile_controls() -> bool:
	return DisplayServer.is_touchscreen_available() or "--touch-ui" in OS.get_cmdline_user_args()


func _unhandled_input(event: InputEvent) -> void:
	if _harbour.local_expedition_visible():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_B: _harbour.show_book()
			KEY_I: _hud.toggle_warehouse()
			KEY_ESCAPE:
				_cancel_water_move()
				_cancel_salvage_move()
				_harbour.cancel_placement()
				_hud.hide_dialogs()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT: _click_world(event.position)
		MOUSE_BUTTON_WHEEL_UP: _zoom(event.position, 0.84)
		MOUSE_BUTTON_WHEEL_DOWN: _zoom(event.position, 1.19)


func _zoom(screen_point: Vector2, multiplier: float) -> void:
	var next_size := clampf(_camera.size * multiplier, 2.85, 80.0 if _active_save_path == REVIEW_SAVE_PATH else 25.0)
	if is_equal_approx(next_size, _camera.size):
		return
	var before := _ray_plane_point(screen_point, DECK_Y)
	_camera.size = next_size
	var shift := before - _ray_plane_point(screen_point, DECK_Y)
	_camera.position += shift
	_camera_target += shift
	_arrival.record("zoom")
	_names_until = Time.get_ticks_msec() + EQUIPMENT_NAME_MS


func _update_equipment_names() -> void:
	for tag: Label in _name_tags.values():
		tag.hide()
	if Time.get_ticks_msec() >= _names_until or not _hud.visible or _harbour.local_expedition_visible():
		return
	var candidates := {}
	if _facilities.has("storage"):
		candidates[_facilities["storage"]] = "仓储架"
	for id: int in _harbour.models:
		var record: Dictionary = simulation.construction.installations.get(id, {})
		var definition := Harbour.Catalog.get_equipment(record.get("equipment", ""))
		if definition.get("operation", {}).get("action") == "warehouse":
			candidates[_harbour.models[id]] = definition["name"]
	for cell: Vector2i in _equipment_nodes:
		var kind: String = simulation.buildings.get(cell, "")
		var caption: String = {"pump":"人力泵", "filter":"海水滤芯", "source":"储水桶", "tank":"淡水储罐",
			"brine_tank":"盐卤储罐", "net":"浮式集捞网", "crane":"甲板打捞吊臂"}.get(kind, "")
		if not caption.is_empty():
			candidates[_equipment_nodes[cell]] = caption
	for id: int in _harbour.models:
		var record: Dictionary = simulation.construction.installations.get(id, {})
		candidates[_harbour.models[id]] = Harbour.Catalog.get_equipment(record.get("equipment", "")).get("name", "")
	for key: String in _facilities:
		if key != "storage":
			candidates[_facilities[key]] = {"medical":"医务台", "industry":"回收与动力台"}.get(key, "")
	for node: Node3D in [_bench, _bed, _station]:
		if is_instance_valid(node):
			candidates[node] = "创造台" if node == _bench else ("露天苗床" if node == _bed else "膜淡化站")
	var visible_bounds := get_viewport().get_visible_rect().grow(-7)
	var placed: Array[Rect2] = []
	for node: Node3D in candidates:
		if not is_instance_valid(node) or not node.is_visible_in_tree() or str(candidates[node]).is_empty():
			continue
		var address := node.get_instance_id()
		var anchor := node.global_position + Vector3.UP * 1.05
		if _camera.is_position_behind(anchor):
			continue
		var point := _camera.unproject_position(anchor)
		if not visible_bounds.has_point(point):
			continue
		var tag: Label = _name_tags.get(address)
		if not is_instance_valid(tag):
			tag = _hud.ShipUI.label(candidates[node], 16, _hud.ShipUI.IVORY)
			tag.add_theme_stylebox_override("normal", _hud.ShipUI.plaque("bridge", 8, 4))
			_hud._interface.add_child(tag)
			_name_tags[address] = tag
		tag.reset_size()
		var rect := Rect2(point - Vector2(tag.size.x * 0.5, tag.size.y), tag.size)
		for rise: float in [0.0, tag.size.y + 3.0]:
			var slot := Rect2(rect.position - Vector2(0, rise), rect.size)
			if not visible_bounds.encloses(slot) or _blocks_world(slot.get_center()):
				continue
			if placed.any(func(other: Rect2) -> bool: return slot.grow(3).intersects(other)):
				continue
			tag.position = slot.position
			placed.append(slot)
			tag.show()
			break
	for address: int in _name_tags.keys():
		if not is_instance_id_valid(address):
			_name_tags[address].queue_free()
			_name_tags.erase(address)


func _blocks_world(point: Vector2) -> bool:
	return _hud.blocks_world(point) or (is_instance_valid(_arrival) and _arrival.blocks_world(point))


func _refresh_scene() -> void:
	_remove_missing(_deck_nodes, simulation.decks)
	_remove_missing(_equipment_nodes, simulation.buildings)
	_remove_missing(_debris_nodes, simulation.debris)
	_sync_starter_positions()
	_anchor_details.visible = simulation.legacy_layout
	_sync_deck_visuals()
	_refresh_perimeter()
	for cell in simulation.buildings:
		var kind: String = simulation.buildings[cell]
		var model: Node3D = _equipment_nodes.get(cell)
		if model == null:
			model = _make_equipment(kind)
			if model == null:
				continue
			model.position = _position_for_cell(cell, 0.0 if kind == "net" else DECK_Y)
			$Equipment.add_child(model)
			_equipment_nodes[cell] = model
		if kind in ["net", "crane"]:
			var direction := simulation.water_edge(cell)
			if direction != Vector2i.ZERO:
				model.rotation.y = atan2(direction.x, direction.y)
	for id in simulation.debris:
		if not _debris_nodes.has(id):
			var item: Dictionary = simulation.debris[id]
			var model: Node3D = PlatformVisuals.create_debris(item["kind"])
			var marker := _create_debris_marker()
			model.add_child(marker)
			$Debris.add_child(model)
			var point: Vector2 = item["position"]
			model.position = Vector3(point.x, 0.13, point.y)
			_debris_nodes[id] = model
	var tank: Node3D = _equipment_nodes.get(simulation.water_equipment_cell("tank"))
	if tank != null:
		tank.call("set_fill_ratio", float(simulation.available_water()) / Simulation.TANK_CAPACITY)
	var brine_tank: Node3D = _equipment_nodes.get(simulation.water_equipment_cell("brine_tank"))
	if brine_tank != null:
		brine_tank.call("set_fill_ratio", float(simulation.brine_water) / Simulation.BRINE_CAPACITY)
	_sync_sea_intake()
	_sync_pump_motor()
	_refresh_station()
	_hud.refresh(simulation)
	_hud.show_weather(weather)
	_hud.show_crops(weather, simulation.settlement)
	var crop: String = simulation.settlement.crop
	if crop.is_empty() and weather.crop_stage != "empty":
		crop = "greens"
	for sprouts in _sprouts:
		sprouts.call("set_crop", crop, maxf(weather.crop_progress, simulation.settlement.growth))
	_snow_cap.visible = weather.snow_depth_cm >= 0.6 or weather.frost_depth_mm >= 0.8


func _sync_deck_visuals() -> void:
	if simulation.decks.size() >= ReviewDeckVisuals.MINIMUM_TILES:
		_remove_missing(_deck_nodes, {})
		if not is_instance_valid(_batched_deck):
			_batched_deck = ReviewDeckVisuals.new()
			$Platform.add_child(_batched_deck)
		_batched_deck.sync(simulation.decks, simulation.steel_decks)
		return
	if is_instance_valid(_batched_deck):
		$Platform.remove_child(_batched_deck)
		_batched_deck.queue_free()
		_batched_deck = null
	for cell: Vector2i in simulation.decks:
		var grating := simulation.steel_decks.has(cell)
		if _deck_nodes.has(cell) and _deck_nodes[cell].get_meta("grating", false) != grating:
			_deck_nodes[cell].queue_free()
			_deck_nodes.erase(cell)
		if not _deck_nodes.has(cell):
			var model := PlatformVisuals.create_grating_deck(cell) if grating else PlatformVisuals.create_deck(cell)
			model.set_meta("grating", grating)
			model.position = _position_for_cell(cell)
			$Platform.add_child(model)
			_deck_nodes[cell] = model


func _remove_missing(nodes: Dictionary, current: Dictionary) -> void:
	for key in nodes.keys():
		if not current.has(key):
			nodes[key].queue_free()
			nodes.erase(key)


func _refresh_perimeter(force := false) -> void:
	var layout := Vector3i(simulation.decks.size(), simulation.construction.installations.size(), simulation.buildings.size() + simulation.starter_positions.size() + int(simulation.station.built))
	if layout == _rail_layout and not force:
		return
	_rail_layout = layout
	if not simulation.legacy_layout and layout == Vector3i(9, 0, 0):
		_remove_missing(_rail_nodes, {})
		return
	var water_berths := {}
	for key: String in simulation.floating_facilities:
		water_berths[simulation.facility_water_cell(key)] = true
	var floating_cells := {}
	var mooring_edges := {}
	for id: int in simulation.construction.installations:
		var record: Dictionary = simulation.construction.installations[id]
		if record["mode"] != "floating":
			continue
		for cell: Vector2i in simulation.construction.cells_for(record["equipment"], record["cell"]):
			floating_cells[cell] = true
		var mooring: Node3D = _harbour.moorings.get(id)
		var edge: Vector4i = mooring.get_meta("shore_edge") if mooring != null else _harbour.floating_shore_edge(record)
		mooring_edges[edge] = true
	var station_berth := Vector2i(100, 100)
	if simulation.station.built and simulation.station.is_floating():
		station_berth = simulation.station.berth_deck(simulation.station.site, simulation.decks)
	var edges := {}
	for cell: Vector2i in simulation.decks:
		for side: Vector2i in Simulation.CARDINAL_DIRECTIONS:
			var neighbor := cell + side
			if simulation.decks.has(neighbor):
				continue
			var edge := Vector4i(cell.x, cell.y, side.x, side.y)
			var tangent := Vector2i(-side.y, side.x)
			var shore_contact := cell == station_berth and Vector2(simulation.station.site - cell).dot(Vector2(side)) > 0.0
			var salvage_contact: bool = simulation.buildings.get(cell) == "crane" or simulation.buildings.has(neighbor)
			var facility_contact := water_berths.has(neighbor) and simulation.water_edge(neighbor) == side
			var berth := shore_contact or salvage_contact or facility_contact or mooring_edges.has(edge)
			if not berth:
				if water_berths.has(neighbor) or floating_cells.has(neighbor):
					continue
				# Mark each convex turn once, then add occasional guards along straight edges.
				var convex_turn: bool = not simulation.decks.has(cell + tangent) and not simulation.decks.has(neighbor + tangent)
				var straight: bool = simulation.decks.has(cell + tangent) and simulation.decks.has(cell - tangent) and not simulation.decks.has(neighbor + tangent) and not simulation.decks.has(neighbor - tangent)
				var distance_along_edge := cell.x if side.x == 0 else cell.y
				if not convex_turn and not (straight and posmod(distance_along_edge, RAIL_SPACING) == 0):
					continue
			edges[edge] = true
			if _rail_nodes.has(edge) and _rail_nodes[edge].get_meta("open") != berth:
				_rail_nodes[edge].queue_free()
				_rail_nodes.erase(edge)
			if not _rail_nodes.has(edge):
				var rail := AnchorDetail.perimeter_section(cell, side, berth)
				rail.set_meta("open", berth)
				$Platform.add_child(rail)
				_rail_nodes[edge] = rail
	_remove_missing(_rail_nodes, edges)


func _make_equipment(kind: String) -> Node3D:
	match kind:
		"source": return PlatformVisuals.create_source()
		"pump": return PlatformVisuals.create_pump()
		"filter": return PlatformVisuals.create_filter()
		"tank": return PlatformVisuals.create_tank()
		"brine_tank": return PlatformVisuals.create_brine_tank()
		"net": return PlatformVisuals.create_net()
		"crane": return PlatformVisuals.create_crane()
	return null


func _update_floating_visuals(delta: float = 0.0) -> void:
	var follow := 1.0 - exp(-16.0 * delta) if delta > 0.0 else 1.0
	for id in _debris_nodes:
		var model: Node3D = _debris_nodes[id]
		var point: Vector2 = simulation.debris[id]["position"]
		model.position.x = lerpf(model.position.x, point.x, follow)
		model.position.z = lerpf(model.position.z, point.y, follow)
		model.position.y = _ocean.get_surface_height(model.position) + 0.09
		model.rotation = Vector3(0.055 * sin(_daytime * 1.5 + id), id * 1.2 + 0.16 * sin(_daytime * 0.52 + id), 0.042 * cos(_daytime * 1.78 + id))


func _update_worker(delta: float) -> void:
	var requested := "worktop" if not _harbour.crew_order.is_empty() else ("station" if simulation.station.crew_assigned and _station != null else ("pump" if simulation.worker_assigned else "idle"))
	if requested != _worker_order:
		_plan_worker_route(requested)
	var walking := not _worker_route.is_empty()
	if walking:
		var remaining := delta * CREW_SPEED
		while remaining > 0.0 and not _worker_route.is_empty():
			var target := _worker_route[0]
			var motion := target - _worker.position
			var distance := motion.length()
			if Vector2(motion.x, motion.z).length_squared() > 0.002:
				_worker.rotation.y = lerp_angle(_worker.rotation.y, atan2(motion.x, motion.z), minf(1.0, delta * 12.0))
			_worker.position = _worker.position.move_toward(target, remaining)
			if distance <= remaining:
				_worker_route.pop_front()
			remaining -= distance
	elif requested == "station" and _station != null:
		_worker.global_position = _station.to_global(Vector3(0.30, 0.26, 0.57))
		_worker.rotation.y = _station.global_rotation.y + PI
	_walk_cycle += delta * 10.5
	_animate_worker(walking)
	var pump: Node3D = _equipment_nodes.get(simulation.water_equipment_cell("pump"))
	var recent_pumping := simulation.tick - simulation.deck_feed_tick <= 3 or simulation.tick - simulation.membrane_flow_tick <= 3
	if pump != null and recent_pumping and (simulation.electric_pump_on or _worker_route.is_empty()):
		_crank_angle = fposmod(_crank_angle + delta * 8.5, TAU)
		pump.set_pump_pose(_crank_angle)
		var rotor := pump.get_node_or_null("MotorMount/PumpMotor/Rotor") as Node3D
		if rotor != null and simulation.electric_pump_on:
			rotor.rotation.x = -_crank_angle * 2.0


func _update_water_line_motion(delta: float) -> void:
	_water_motion_time += delta
	var active := simulation.electric_pump_on or (simulation.worker_assigned and simulation.settlement.work_efficiency() > 0.0)
	var flow_ticks := [simulation.barrel_feed_tick, simulation.deck_feed_tick, simulation.membrane_flow_tick, simulation.membrane_flow_tick]
	for line: Node3D in _ship_lines:
		var index: int = line.get_meta("water_stage", _ship_lines.find(line))
		var open := index < 2 or (simulation.freshwater_valve_open and simulation.filter_enabled)
		line.call("animate_flow", _water_motion_time - index * 0.24, active and open and simulation.tick - flow_ticks[index] <= 3)
	if _sea_intake != null:
		var valve := _sea_intake.get_node("ValveWheel") as Node3D
		valve.rotation.y = move_toward(valve.rotation.y, TAU * 0.42 if simulation.sea_intake_open else 0.0, delta * 5.0)
		_sea_feed_line.call("animate_flow", _water_motion_time, active and simulation.sea_intake_open and simulation.tick - simulation.ocean_feed_tick <= 3)


func _sync_sea_intake() -> void:
	if simulation.sea_intake_installed and _sea_intake == null:
		_sea_intake = PlatformVisuals.create_sea_intake()
		_sea_intake.position = _position_for_cell(Simulation.SEA_INTAKE_CELL, DECK_Y) + Vector3.RIGHT * 0.04
		$Equipment.add_child(_sea_intake)
		var outlet := _sea_intake.get_node("DeckOutlet") as Node3D
		_sea_feed_line = _pipe_route(PackedVector3Array([outlet.global_position,
			_port(simulation.water_equipment_cell("source"), "SeaFeed")]), Color("#987658"), [], 0.035)
	elif not simulation.sea_intake_installed and _sea_intake != null:
		_sea_intake.queue_free()
		_sea_feed_line.queue_free()
		_sea_intake = null
		_sea_feed_line = null


func _sync_pump_motor() -> void:
	var pump: Node3D = _equipment_nodes.get(simulation.water_equipment_cell("pump"))
	if pump == null:
		_harbour.service_network.sync_pump_motor(null)
		return
	var mount := pump.get_node("MotorMount")
	var motor := mount.get_node_or_null("PumpMotor") as Node3D
	if not simulation.pump_motor_installed:
		_harbour.service_network.sync_pump_motor(null)
		if motor != null:
			mount.remove_child(motor)
			motor.queue_free()
		return
	if motor == null:
		motor = PlatformVisuals.create_pump_motor()
		mount.add_child(motor)
	_harbour.service_network.sync_pump_motor(motor)


func _plan_worker_route(order: String) -> void:
	var last_order := _worker_order
	_worker_order = order
	_worker_route.clear()
	if last_order == "station" and _station != null and simulation.station.is_floating() and _worker.position.distance_to(_station.position if _station_mooring == null else _station.global_position) < 1.3:
		_worker_route.append(_station.to_global(Vector3(0.93, 0.30, 0.0)))
		_worker_route.append(_pier_point() + Vector3.UP * 0.02)
	var target := _position_for_cell(simulation.water_equipment_cell("pump"), DECK_Y) + Vector3(0.39, 0, 0.67) if order == "pump" else _crew_rest_point()
	if order == "station" and _station != null:
		target = _pier_point() if simulation.station.is_floating() else _station.to_global(Vector3(0.30, 0.26, 0.57))
	var start := _worker.position if _worker_route.is_empty() else _worker_route[-1]
	_append_deck_path(start, target)
	if order == "station" and _station != null and simulation.station.is_floating():
		_worker_route.append(_station.to_global(Vector3(0.93, 0.30, 0.0)))
		_worker_route.append(_station.to_global(Vector3(0.30, 0.26, 0.57)))
	var length := 0.0
	start = _worker.position
	for point in _worker_route:
		length += start.distance_to(point)
		start = point
	var remaining_ticks := ceili(length / CREW_SPEED / STEP_SECONDS)
	if order == "station":
		simulation.station_arrival_tick = simulation.tick + remaining_ticks
	elif order == "pump":
		simulation.pump_arrival_tick = simulation.tick + remaining_ticks


func _route_crew_to_worktop(target: Vector3, mooring: Node3D = null) -> int:
	_worker_route.clear()
	if mooring != null:
		_append_deck_path(_worker.position, _position_for_cell(_nearest_deck_cell(target), DECK_Y))
		if _worker_route.is_empty():
			return -1
		_worker_route.append(Vector3(target.x, DECK_Y, target.z))
	else:
		var center := Vector2i(roundi(target.x), roundi(target.z))
		var spots: Array[Vector2i] = []
		for radius in range(1, 5):
			for direction: Vector2i in Simulation.CARDINAL_DIRECTIONS:
				var cell := center + direction * radius
				if simulation.decks.has(cell) and not _walk_cell_blocked(cell):
					spots.append(cell)
		for cell: Vector2i in spots:
			_append_deck_path(_worker.position, _position_for_cell(cell, DECK_Y))
			if not _worker_route.is_empty():
				break
		if _worker_route.is_empty():
			return -1
	_worker_order = "worktop"
	var length := 0.0
	var last := _worker.position
	for point: Vector3 in _worker_route:
		length += last.distance_to(point)
		last = point
	return simulation.tick + ceili(length / CREW_SPEED / STEP_SECONDS)


func _append_deck_path(start: Vector3, target: Vector3) -> void:
	var origin := _nearest_deck_cell(start)
	var goal := _nearest_deck_cell(target)
	var queue: Array[Vector2i] = [origin]
	var previous := {origin: origin}
	var read_index := 0
	while read_index < queue.size() and not previous.has(goal):
		var cell: Vector2i = queue[read_index]
		read_index += 1
		for direction: Vector2i in Simulation.CARDINAL_DIRECTIONS:
			var next := cell + direction
			if previous.has(next) or not simulation.decks.has(next):
				continue
			if next != goal and _walk_cell_blocked(next):
				continue
			previous[next] = cell
			queue.append(next)
	if previous.has(goal):
		var cursor := goal
		var path: Array[Vector2i] = []
		while cursor != origin:
			path.push_front(cursor)
			cursor = previous[cursor]
		for cell in path:
			_worker_route.append(_position_for_cell(cell, DECK_Y))
	_worker_route.append(target)


func _walk_cell_blocked(cell: Vector2i) -> bool:
	if simulation.construction.installation_at(cell) > 0:
		return true
	if simulation.buildings.has(cell):
		return true
	if simulation.sea_intake_installed and cell == Simulation.SEA_INTAKE_CELL:
		return true
	for key: String in simulation.starter_positions:
		if not simulation.floating_facilities.has(key) and cell in simulation.starter_cells(key, simulation.starter_positions[key]):
			return true
	return simulation.station.built and not simulation.station.is_floating() and simulation.station.site_occupied(cell)


func _nearest_deck_cell(point: Vector3) -> Vector2i:
	var result := Vector2i.ZERO
	var best_distance := INF
	for cell: Vector2i in simulation.decks:
		var distance := Vector2(point.x, point.z).distance_squared_to(Vector2(cell))
		if distance < best_distance:
			best_distance = distance
			result = cell
	return result


func _animate_worker(walking: bool) -> void:
	for side: int in [-1, 1]:
		var stride := sin(_walk_cycle) * float(side) if walking else 0.0
		var limb := _worker.get_node_or_null("Leg%d" % side) as Node3D
		if limb != null:
			limb.rotation.x = stride * 0.47
		var arm := _worker.get_node_or_null("Arm%d" % side) as Node3D
		if arm != null:
			arm.rotation.x = -stride * 0.42 if walking else (sin(_daytime * 7.0) * 0.24 - 0.29 if _worker_order != "idle" else 0.0)


func _update_salvage_motion() -> void:
	for cell in simulation.buildings:
		var kind: String = simulation.buildings[cell]
		if kind != "net" and kind != "crane":
			continue
		var device: Node3D = _equipment_nodes.get(cell)
		if device == null:
			continue
		if kind == "net":
			device.position.y = _ocean.get_surface_height(device.position)
		var job: Dictionary = simulation.salvage_jobs.get(cell, {})
		if job.is_empty():
			SalvageMotion.rest(device, kind)
			continue
		var target_id: int = job["target_id"]
		var cargo: Node3D = _debris_nodes.get(target_id)
		if cargo == null:
			continue
		var point: Vector2 = simulation.debris[target_id]["position"]
		var pickup := Vector3(point.x, 0.0, point.y)
		pickup.y = _ocean.get_surface_height(pickup) + 0.09
		var visual_tick := simulation.tick + _accumulated / STEP_SECONDS
		var progress := clampf((visual_tick - job["start_tick"]) / (job["end_tick"] - job["start_tick"]), 0.0, 1.0)
		SalvageMotion.animate(device, kind, progress, pickup, cargo)


func _update_hover() -> void:
	var mouse := get_viewport().get_mouse_position()
	var in_world: bool = not _blocks_world(mouse)
	var holding_blueprint := not _harbour.equipment_id.is_empty()
	var moving_salvage := _has_salvage_move()
	_preview.visible = in_world and (not _build_kind.is_empty() or holding_blueprint or moving_salvage or not _moving_water.is_empty())
	if _preview.visible:
		var moving_station := _moving_water == "station"
		var floating := _placing_over_water()
		var cell := _placement_cell(mouse)
		var height: float = _ocean.get_surface_height(_position_for_cell(cell)) + 0.045 if floating else DECK_Y + 0.022
		var footprint := Vector2i.ONE
		if holding_blueprint:
			footprint = _harbour.Catalog.get_equipment(_harbour.equipment_id)["footprint"]
		elif Simulation.STARTER_PLANS.has(_build_kind):
			footprint = Simulation.STARTER_PLANS[_build_kind].get("footprint", Vector2i.ONE)
		_preview.position = _position_for_cell(cell, height) + Vector3(footprint.x - 1, 0, footprint.y - 1) * 0.5
		if moving_station:
			footprint = Vector2i(3, 3) if floating else Vector2i(2, 2)
			_preview.position = _position_for_cell(cell, height) + (Vector3.ZERO if floating else Vector3(0.5, 0, 0.5))
		var outline := _preview.mesh as PlaneMesh
		var extent := Vector2(footprint) - Vector2(0.06, 0.06)
		if outline.size != extent:
			outline.size = extent
		var material := _preview.material_override as StandardMaterial3D
		var valid: bool = _harbour.placement_fault(cell).is_empty() if holding_blueprint else simulation.can_build(cell, _build_kind)
		if Simulation.STARTER_PLANS.has(_build_kind):
			valid = simulation.starter_placement_fault(_build_kind, cell).is_empty()
		if moving_salvage:
			valid = simulation.salvage_move_fault(_moving_salvage, cell, _harbour.deck_reservations()).is_empty()
		elif moving_station:
			valid = simulation.station.berth_fault(cell, simulation.decks, _station_reservations(), simulation.steel_decks).is_empty()
		elif simulation.starter_positions.has(_moving_water):
			if _moving_water == "bed":
				_preview.position.z += 0.5
				outline.size = Vector2(0.94, 1.94)
			valid = simulation.starter_move_fault(_moving_water, cell, _harbour.deck_reservations()).is_empty()
		elif not _moving_water.is_empty():
			valid = simulation.water_move_fault(_moving_water, cell, _harbour.deck_reservations()).is_empty()
		material.albedo_color = Color(0.40, 1.0, 0.75, 0.58) if valid else Color(1.0, 0.33, 0.25, 0.46)
	var target_id := _debris_at(mouse) if in_world and _build_kind.is_empty() and not holding_blueprint and not moving_salvage and _moving_water.is_empty() else -1
	_hud.set_world_target(target_id >= 0)
	for id in _debris_nodes:
		var marker := _debris_nodes[id].get_node("PickupMarker") as Node3D
		marker.visible = id == target_id


func _click_world(mouse: Vector2) -> void:
	if _moving_water == "station":
		var cell := _placement_cell(mouse)
		var fault := simulation.station.berth_fault(cell, simulation.decks, _station_reservations(), simulation.steel_decks)
		if not fault.is_empty():
			_hud.notify(fault)
			return
		if simulation.station.move_berth(cell, simulation.decks, _station_reservations(), simulation.steel_decks):
			_clear_station_visual()
			_cancel_water_move()
			_refresh_scene()
			_refresh_perimeter(true)
			_hud.notify("淡化站已移到新的系泊位，接驳状态保留。")
		return
	if simulation.starter_positions.has(_moving_water):
		var cell := _placement_cell(mouse)
		var fault := simulation.starter_move_fault(_moving_water, cell, _harbour.deck_reservations())
		if not fault.is_empty():
			_hud.notify(fault)
			return
		simulation.move_starter(_moving_water, cell, _harbour.deck_reservations())
		_cancel_water_move()
		_sync_starter_positions()
		_sync_facilities()
		_refresh_perimeter(true)
		_hud.notify("工位已移到新位置。")
		return
	if not _moving_water.is_empty():
		var cell := _cell_at(mouse)
		var flag := simulation.water_move_fault(_moving_water, cell, _harbour.deck_reservations())
		if not flag.is_empty():
			_hud.notify(flag)
			return
		if simulation.move_water_equipment(_moving_water, cell, _harbour.deck_reservations()):
			_harbour.clear_irrigation_visuals()
			_cancel_water_move()
			_refresh_scene()
			_rebuild_water_routes()
			_hud.notify("供水设备已移位，船上回路重新接好。")
		return
	if _has_salvage_move():
		var to := _placement_cell(mouse)
		var blocked := simulation.salvage_move_fault(_moving_salvage, to, _harbour.deck_reservations())
		if blocked.is_empty() and simulation.move_salvage_device(_moving_salvage, to, _harbour.deck_reservations()):
			_cancel_salvage_move()
			_refresh_perimeter(true)
			_refresh_scene()
			_hud.notify("打捞设备已移位。")
		else:
			_hud.notify(blocked)
		return
	if not _harbour.equipment_id.is_empty():
		_harbour.place(_placement_cell(mouse))
		return
	var cell := _cell_at(mouse)
	if not _build_kind.is_empty():
		cell = _placement_cell(mouse)
		if Simulation.STARTER_PLANS.has(_build_kind):
			var fault := simulation.starter_placement_fault(_build_kind, cell)
			if not fault.is_empty():
				_hud.notify(fault)
				return
			if simulation.build_starter(_build_kind, cell):
				_hud.notify("%s已安装。" % Simulation.STARTER_PLANS[_build_kind]["name"])
				_select_build("")
				_refresh_scene()
				_rebuild_water_routes()
			return
		if simulation.build(cell, _build_kind):
			_hud.notify("%s已建成。" % _hud.build_title(_build_kind))
			_refresh_scene()
			if _build_kind in ["deck", "steel_deck"]:
				_arrival.record("deck")
		else:
			_hud.notify(simulation.build_failure_reason(cell, _build_kind))
		return
	if _hud.close_chart():
		return
	var installation := _harbour.installation_at(mouse)
	if installation > 0:
		_harbour.open_installation(installation)
		return
	var station_radius := clampf(680.0 / _camera.size, 34.0, 145.0)
	if _station != null and _world_near(mouse, _station.global_position + Vector3(0.0, 0.52, 0.0), station_radius):
		_hud.show_equipment("station", simulation)
		return
	var facility_radius := clampf(260.0 / _camera.size, 18.0, 85.0)
	if _bench.visible and _world_near(mouse, _bench.global_position + Vector3(0.0, 0.46, 0.0), facility_radius):
		_harbour.show_book()
		return
	if _bed.visible and _world_near(mouse, _bed.global_position + Vector3.UP * 0.23, facility_radius * 1.22):
		_harbour.command("farm")
		return
	for key in _facilities:
		var facility: Node3D = _facilities[key]
		if facility.visible and _world_near(mouse, facility.global_position + Vector3.UP * 0.48, facility_radius):
			_open_facility(key)
			return
	var id := _debris_at(mouse)
	if id >= 0:
		var old_wood: int = simulation.wood
		var old_metal: int = simulation.metal
		if simulation.salvage(id):
			_hud.notify("已打捞   木料 +%d    金属 +%d" % [simulation.wood - old_wood, simulation.metal - old_metal])
			_refresh_scene()
			_arrival.record("salvage")
		return
	match simulation.buildings.get(cell, ""):
		"pump", "filter", "crane", "source", "tank", "brine_tank":
			_hud.show_equipment(simulation.buildings[cell], simulation)
		_:
			var water_cell := _cell_at(mouse, 0.0)
			if simulation.buildings.get(water_cell) == "net":
				_hud.show_equipment("net", simulation, water_cell)


func _world_near(mouse: Vector2, point: Vector3, radius: float) -> bool:
	return not _camera.is_position_behind(point) and _camera.unproject_position(point).distance_to(mouse) < radius


func _has_salvage_move() -> bool:
	return _moving_salvage != Vector2i(100, 100)


func _begin_salvage_move(mouse: Vector2) -> bool:
	if _has_salvage_move() or not _build_kind.is_empty() or not _harbour.equipment_id.is_empty():
		return false
	var cell := _cell_at(mouse)
	if simulation.buildings.get(cell) != "crane":
		cell = _cell_at(mouse, 0.0)
		if simulation.buildings.get(cell) != "net":
			return false
	if simulation.salvage_jobs.has(cell):
		_hud.notify("等打捞设备收完这件货再搬。")
		return true
	_moving_salvage = cell
	_hud.hide_dialogs()
	_hud.set_placement_caption("搬移 %s · 点一下放置，长按或右键取消" % _hud.build_title(simulation.buildings[cell]))
	return true


func _handle_secondary(point: Vector2) -> void:
	if not _moving_water.is_empty():
		_cancel_water_move()
		return
	if _has_salvage_move():
		_cancel_salvage_move()
		return
	_harbour.on_secondary(point)


func _cancel_salvage_move() -> void:
	if _has_salvage_move():
		_moving_salvage = Vector2i(100, 100)
		_hud.set_placement_caption("")


func _begin_water_move(mouse: Vector2) -> bool:
	if not _moving_water.is_empty() or not _build_kind.is_empty() or not _harbour.equipment_id.is_empty():
		return false
	var targets := _facilities.duplicate()
	targets["bench"] = _bench
	targets["bed"] = _bed
	if is_instance_valid(_station):
		targets["station"] = _station
	for cell: Vector2i in _equipment_nodes:
		var kind: String = simulation.buildings[cell]
		if kind in Simulation.START_BUILDINGS.values():
			targets[kind] = _equipment_nodes[cell]
	var selected := ""
	var best := INF
	for key: String in targets:
		if not targets[key].visible:
			continue
		var point: Vector3 = targets[key].global_position + Vector3.UP * 0.43
		var radius := clampf(500.0 / _camera.size, 30.0, 96.0) if key == "station" else clampf(260.0 / _camera.size, 22.0, 64.0)
		if _camera.is_position_behind(point):
			continue
		var distance := mouse.distance_to(_camera.unproject_position(point))
		if distance < minf(best, radius):
			selected = key
			best = distance
	if selected.is_empty():
		return false
	if not _harbour.crew_order.is_empty() and _harbour.crew_order.get("site", -1) == 0 and selected in ["bed", "medical", "industry"]:
		_hud.notify("等居民结束这道工序再移动工位。")
		return true
	_moving_water = selected
	_hud.hide_dialogs()
	_hud.set_placement_caption("搬移设备 · 点一下放置，长按或右键取消")
	return true


func _cancel_water_move() -> void:
	if not _moving_water.is_empty():
		_moving_water = ""
		_hud.set_placement_caption("")


func _debris_at(mouse: Vector2) -> int:
	var nearest := -1
	var nearest_distance := 30.0
	for id in _debris_nodes:
		if simulation.is_debris_claimed(id):
			continue
		var model: Node3D = _debris_nodes[id]
		var target := model.position + Vector3(0, 0.22, 0)
		if _camera.is_position_behind(target):
			continue
		var distance := _camera.unproject_position(target).distance_to(mouse)
		if distance < nearest_distance:
			nearest = id
			nearest_distance = distance
	return nearest


func _placement_cell(screen_position: Vector2) -> Vector2i:
	return _cell_at(screen_position, 0.0 if _placing_over_water() else DECK_Y)


func _placing_over_water() -> bool:
	return _build_kind == "net" or simulation.buildings.get(_moving_salvage) == "net" \
		or (not _harbour.equipment_id.is_empty() and _harbour.install_mode == "floating") \
		or (_moving_water == "station" and simulation.station.is_floating()) \
		or simulation.floating_facilities.has(_moving_water)


func _cell_at(screen_position: Vector2, height: float = DECK_Y) -> Vector2i:
	var point := _ray_plane_point(screen_position, height)
	return Vector2i(roundi(point.x), roundi(point.z))


func _ray_plane_point(screen_position: Vector2, height: float) -> Vector3:
	var ray_origin := _camera.project_ray_origin(screen_position)
	var ray_direction := _camera.project_ray_normal(screen_position)
	var distance := (height - ray_origin.y) / ray_direction.y
	return ray_origin + ray_direction * distance


func _position_for_cell(cell: Vector2i, height: float = 0.0) -> Vector3:
	return Vector3(cell.x, height, cell.y)


func _select_build(kind: String) -> void:
	_harbour.equipment_id = ""
	_build_kind = kind
	_hud.set_build_selection(kind)
	if Simulation.STARTER_PLANS.has(kind):
		_hud.set_placement_caption(Simulation.STARTER_PLANS[kind]["name"])


func _crew_rest_point() -> Vector3:
	return CREW_REST_POINT if simulation.legacy_layout else Vector3.UP * DECK_Y


func _toggle_pump() -> void:
	if simulation.electric_pump_on:
		return
	simulation.set_worker_assigned(not simulation.worker_assigned)
	if simulation.worker_assigned:
		simulation.station.crew_assigned = false
		_plan_worker_route("pump")
	else:
		_plan_worker_route("idle")
	_hud.notify("已派工。工人抵达泵位后开始供水。" if simulation.worker_assigned else "已取消手摇排班。")
	_hud.refresh(simulation)


func _operate_inspected() -> void:
	match _hud.inspection_target():
		"station":
			simulation.station.crew_assigned = not simulation.station.crew_assigned
			if simulation.station.crew_assigned:
				simulation.set_worker_assigned(false)
				_plan_worker_route("station")
			else:
				_plan_worker_route("idle")
		"crane": _toggle_auto()
		"net":
			var cell: Vector2i = _hud.inspection_cell
			var enable_net := not simulation.net_salvage_enabled(cell)
			simulation.set_net_salvage(cell, enable_net)
			_hud.notify("网口已展开，等漂流物经过。" if enable_net else "打捞网已暂停。")
		_: _toggle_pump()
	_hud.refresh(simulation)


func _toggle_filter() -> void:
	simulation.set_filter_enabled(not simulation.filter_enabled)
	_hud.notify("淡化器开启。" if simulation.filter_enabled else "淡化器停用，海水仅进入原水缓冲。")
	_hud.refresh(simulation)


func _toggle_freshwater_valve() -> void:
	simulation.set_freshwater_valve(not simulation.freshwater_valve_open)
	_hud.refresh(simulation)


func _toggle_sea_intake() -> void:
	var fault := simulation.toggle_sea_intake()
	_hud.notify(fault if not fault.is_empty() else ("船底取水阀已打开。" if simulation.sea_intake_open else "船底取水阀已关闭。"))
	_refresh_scene()


func _toggle_pump_motor() -> void:
	var fault := simulation.toggle_pump_motor()
	if fault.is_empty() and _worker_order == "pump" and simulation.electric_pump_on:
		_plan_worker_route("idle")
	_hud.notify(fault if not fault.is_empty() else ("供水泵已接入配电母线。" if simulation.electric_pump_on else "电机已断开，可重新分派手摇工人。"))
	_refresh_scene()


func _send_brine_to_workshop() -> void:
	var moved := simulation.send_brine_to_workshop()
	_hud.notify("浓盐水已送入工艺仓，可用于回收结晶盐。" if moved else "需要 5 L 浓盐水和 1 份工艺仓空位。")
	_refresh_scene()


func _toggle_auto() -> void:
	simulation.set_auto_salvage(not simulation.auto_salvage)
	_hud.notify("设备会打捞经过作业范围的漂流物。" if simulation.auto_salvage else "当前打捞完成后停机。")
	_hud.refresh(simulation)


func _save_game(path: String = "") -> bool:
	if path.is_empty():
		path = _active_save_path
	var temporary_path := path + ".tmp"
	var output := FileAccess.open(temporary_path, FileAccess.WRITE)
	if output == null:
		_hud.notify("存档写入失败。")
		return false
	output.store_string(JSON.stringify(_game_snapshot()))
	output.flush()
	var result := output.get_error()
	output.close()
	if result != OK or DirAccess.rename_absolute(temporary_path, path) != OK:
		_hud.notify("存档写入失败，请检查存储空间。")
		return false
	_hud.notify("浮台存档已保存。")
	return true


func _game_snapshot() -> Dictionary:
	_harbour.record_handbook_progress()
	var snapshot := simulation.snapshot()
	snapshot["weather"] = weather.snapshot()
	snapshot["crew_position"] = [_worker.position.x, _worker.position.y, _worker.position.z]
	snapshot["crew_order"] = _harbour.crew_order.duplicate()
	snapshot["onboarding"] = _arrival.snapshot()
	snapshot["revival"] = _harbour.revival.snapshot()
	snapshot["trade"] = _harbour.trade.snapshot()
	snapshot["world_dispatch"] = _harbour.dispatch.snapshot()
	return snapshot


func _load_review_game() -> void:
	var checkpoint: JSON = load(REVIEW_TEMPLATE)
	if checkpoint != null and _restore_game(checkpoint.data):
		_active_save_path = REVIEW_SAVE_PATH
		_hud.set_review_navigation(true)
		_set_speed(0)
		_focus_review_equipment([])
		_hud.notify("已载入全设备验收浮台。左侧可打开设备验收册，航簿可恢复航时。")


func _focus_review_equipment(ids: Array) -> void:
	_hud.hide_dialogs()
	var center := Vector3.ZERO
	var span := 15.0
	if not ids.is_empty():
		var bounds := AABB(simulation.construction.world_position(ids[0]), Vector3.ZERO)
		for id: int in ids:
			bounds = bounds.expand(simulation.construction.world_position(id))
		center = bounds.get_center()
		span = 5.4 if ids.size() == 1 else clampf(bounds.size.length() + 4.0, 8.0, 80.0)
	_camera_target = center
	_camera.position = center + Vector3(10.0, 13.6, 15.5).normalized() * maxf(22.5, span * 1.45)
	_camera.look_at(_camera_target)
	_camera.far = maxf(140, span * 2.5)
	_camera.size = span


func _load_regular_game() -> void:
	var leaving_review := _active_save_path == REVIEW_SAVE_PATH
	if _load_game(SAVE_PATH):
		_active_save_path = SAVE_PATH
		_hud.set_review_navigation(false)
		if leaving_review:
			_set_speed(1)
			_focus_review_equipment([])


func _load_game(path: String = "") -> bool:
	if path.is_empty():
		path = _active_save_path
	if not FileAccess.file_exists(path):
		_hud.notify("还没有浮台存档。")
		return false
	var loaded := _restore_game(JSON.parse_string(FileAccess.get_file_as_string(path)))
	if loaded and path == REVIEW_SAVE_PATH:
		_set_speed(0)
		_focus_review_equipment([])
	return loaded


func _restore_game(data: Variant) -> bool:
	var restored := Simulation.new()
	if not data is Dictionary or not restored.restore(data):
		_hud.notify("无法载入这个存档。")
		return false
	var restored_weather := WeatherSimulation.new()
	if data.has("weather"):
		if not data["weather"] is Dictionary or not restored_weather.restore(data["weather"]):
			_hud.notify("无法载入气候和种植记录。")
			return false
	else:
		restored_weather.advance_tick(restored.tick)
	var saved_crew: Variant = data.get("crew_position", [])
	var restored_trade := Harbour.TradeSimulation.new()
	if data.has("trade") and not restored_trade.restore(data["trade"]):
		_hud.notify("无法载入贸易记录。")
		return false
	if not _harbour.revival.restore(data.get("revival", {}), restored.tick):
		_hud.notify("无法载入古生物复育记录。")
		return false
	simulation = restored
	weather = restored_weather
	_harbour.dispatch.restore(data.get("world_dispatch", {}), weather, simulation.expedition)
	_harbour.trade = restored_trade
	_harbour.crew_order.clear()
	_arrival.bind_voyage()
	_harbour.clear_installations()
	_hud.hide_dialogs()
	_sync_facilities()
	_cancel_model()
	_clear_station_visual()
	_worker_route.clear()
	_worker_order = "idle"
	_worker.position = _saved_crew_position(saved_crew)
	for nodes in [_deck_nodes, _equipment_nodes, _debris_nodes]:
		_remove_missing(nodes, {})
	_rail_layout = Vector3i(-1, -1, -1)
	_refresh_scene()
	_rebuild_water_routes()
	if simulation.station.crew_assigned:
		_plan_worker_route("station")
	elif simulation.worker_assigned:
		_plan_worker_route("pump")
	else:
		_harbour.restore_crew_order(data.get("crew_order", {}))
	_cancel_salvage_move()
	_cancel_water_move()
	_harbour.cancel_placement()
	_arrival.restore(data.get("onboarding"))
	_hud.notify("浮台存档已载入，生产继续。")
	return true


func _saved_crew_position(saved: Variant) -> Vector3:
	if not saved is Array or saved.size() != 3:
		return _crew_rest_point()
	for value in saved:
		if not (value is int or value is float) or not is_finite(float(value)) or absf(float(value)) > maxf(20.0, simulation.build_limit + 2.0):
			return _crew_rest_point()
	return Vector3(float(saved[0]), float(saved[1]), float(saved[2]))


func _toggle_workshop() -> void:
	if not simulation.has_starter("bench"):
		_hud.notify("先在造船册建造创造台。")
		return
	var open: bool = not _hud.workshop.visible
	_hud.hide_dialogs()
	_hud.workshop.visible = open


func _put_part(part_id: String) -> void:
	if simulation.station.put_part(part_id):
		_cancel_model()
		_hud.workshop.set_report("")
		_hud.refresh(simulation)


func _remove_part(socket: String) -> void:
	if simulation.station.remove_part(socket):
		_cancel_model()
		_hud.workshop.set_report("")
		_hud.refresh(simulation)


func _set_mount(mode: String) -> void:
	if simulation.station.set_mount_mode(mode):
		_hud.workshop.set_report("")
		_hud.refresh(simulation)


func _test_ports() -> void:
	if simulation.station.test_ports():
		_hud.workshop.set_report("端口试接合格。轴功、海水、淡水和盐水已分路。")
	else:
		_hud.workshop.set_report(simulation.station.compatibility_reason())
	_hud.refresh(simulation)


func _build_station() -> void:
	var fault := simulation.build_station()
	if fault.is_empty():
		_cancel_model()
		_hud.workshop.hide()
		_hud.show_equipment("station", simulation)
		_hud.notify("淡化站已浮系。接好软管后安排工人。" if simulation.station.is_floating() else "淡化站已固定在甲板上。接管后安排工人。")
	else:
		_hud.workshop.set_report(fault)
	_refresh_scene()


func _request_model(prompt: String) -> void:
	if simulation.station.built or _model.is_busy():
		return
	_hud.workshop.set_model_busy(true)
	_model.request_suggestion(prompt, simulation.station.mount_mode)


func _receive_model(parts: Array[String], explanation: String) -> void:
	_hud.workshop.set_model_busy(false)
	if simulation.station.built:
		return
	if simulation.station.apply_suggestion(parts):
		_hud.workshop.set_report("本机建议已写入草案。请试接端口后制作。")
		_hud.workshop.tooltip_text = explanation
	else:
		_hud.workshop.set_report("本机建议缺少可用部件，当前草案已保留。")
	_hud.refresh(simulation)


func _model_failed(reason: String) -> void:
	_hud.workshop.set_model_busy(false)
	_hud.workshop.set_report("本机助手暂不可用。可继续手动装配。")
	_hud.workshop.tooltip_text = reason
	_hud.refresh(simulation)


func _cancel_model() -> void:
	_model.cancel()
	_hud.workshop.set_model_busy(false)


func _toggle_station_hose() -> void:
	if not simulation.has_starter("tank"):
		_hud.notify("先安装淡水储罐，才能接入浮式淡化站。")
		return
	if simulation.station.built:
		simulation.station.connected = not simulation.station.connected
		if simulation.station.connected and _transfer_main == null:
			_install_station_manifold()
		_hud.refresh(simulation)


func _service_station() -> void:
	if simulation.service_station():
		_hud.notify("膜组件已检修，消耗 1 金属。")
	_hud.refresh(simulation)


func _draw_water() -> void:
	var amount := simulation.take_water(10)
	_hud.notify("已取用 %d L 淡水。" % amount if amount > 0 else "储罐尚无可取用淡水。")
	_hud.refresh(simulation)


func _harvest() -> void:
	if simulation.settlement.crop.is_empty() and weather.crop_stage != "empty":
		var legacy_food: int = weather.harvest()
		if legacy_food > 0:
			simulation.settlement.inventory["greens"] += legacy_food
			_hud.notify("苗床的旧批次已收获。")
			return
	_warehouse_action("farm_harvest")


func _warehouse_action(action_id: String) -> void:
	if action_id.begins_with("farm_") or action_id.begins_with("medical_"):
		var applied := simulation.settlement.action(action_id, weather, simulation.available_water(), simulation.industry)
		if applied and action_id in ["farm_water", "medical_drink"]:
			simulation.take_water(2 if action_id == "medical_drink" else 5)
		_hud.notify(simulation.settlement.status)
	elif action_id == "share_industrial_water":
		var moved := simulation.receive_workshop_water()
		_hud.notify("工艺水已送入淡水罐，入库 5 L。" if moved else "需要一份合格工艺淡水和 5 L 储罐余量。")
	elif action_id == "share_industrial_metal":
		var moved := simulation.receive_workshop_metal()
		_hud.notify("金属料已转至建造库存。" if moved else "工艺仓需要两份铁料。")
	elif action_id.begins_with("mount_facility:"):
		var facility := action_id.trim_prefix("mount_facility:")
		var fault := simulation.change_facility_mount(facility)
		if fault.is_empty():
			_sync_facilities()
			_hud.notify("工位已改为浮式系泊。" if simulation.floating_facilities.has(facility) else "工位已移回甲板。")
		else:
			_hud.notify(fault)
	elif action_id == "toggle_automatic":
		simulation.industry.set_automation(not simulation.industry.automatic)
		_hud.notify("工业自动化已启动。" if simulation.industry.automatic else "工业自动化已暂停。")
	elif action_id.begins_with("catalog_sample:"):
		simulation.industry.archive_element(action_id.trim_prefix("catalog_sample:"))
		_hud.notify(simulation.industry.status)
	elif action_id.begins_with("automation_band:"):
		var fields := action_id.split(":")
		if fields.size() == 4:
			simulation.industry.set_automation_band(fields[1], int(fields[2]), int(fields[3]))
			_hud.notify(simulation.industry.status)
	elif action_id.begins_with("auto_dispatch:"):
		var fields := action_id.split(":")
		if fields.size() == 5:
			simulation.industry.set_automation_dispatch(fields[1], fields[2] == "1", int(fields[3]), int(fields[4]))
			_hud.notify(simulation.industry.status)
	elif action_id.begins_with("auto_clear:"):
		simulation.industry.clear_automation_rule(action_id.trim_prefix("auto_clear:"))
		_hud.notify(simulation.industry.status)
	_refresh_scene()


func _enter_winter_review() -> void:
	weather.set_start_date(2026, 1, 3)
	for hour in range(1, 16 * 24):
		simulation.tick = hour * WeatherSimulation.TICKS_PER_HOUR
		weather.advance_tick(simulation.tick)
		if weather.condition == "snow" and weather.snow_depth_cm >= 0.6:
			break


func _refresh_station() -> void:
	if simulation.station.built and _station == null:
		_station = StationScene.instantiate()
		var center := simulation.station.world_position()
		if simulation.station.is_floating():
			var toward_deck := (_pier_point() - center).slide(Vector3.UP).normalized()
			_station.rotation.y = atan2(-toward_deck.z, toward_deck.x)
			var mooring := Mooring.new()
			mooring.rig_at(center, _pier_point(), simulation.station.installation_mass())
			$Equipment.add_child(mooring)
			mooring.add_child(_station)
			_station_mooring = mooring
		else:
			_station.position = center + Vector3.UP * DECK_Y
			$Equipment.add_child(_station)
		_station.call("set_mount_mode", simulation.station.mount_mode)
		if _station.has_method("set_components"):
			_station.call("set_components", simulation.station.station_parts.values())
		if simulation.has_starter("tank"):
			_install_station_manifold()


func _station_reservations() -> Dictionary:
	var occupied := _harbour.deck_reservations(false)
	for item: Dictionary in simulation.construction.installations.values():
		for cell: Vector2i in simulation.construction.cells_for(item["equipment"], item["cell"]):
			occupied[cell] = true
	return occupied


func _clear_station_visual() -> void:
	if _station_mooring != null:
		_station_mooring.queue_free()
		_station_mooring = null
	elif _station != null:
		_station.queue_free()
	_station = null
	if _transfer_main != null:
		_transfer_main.queue_free()
		_transfer_main = null


func _update_station() -> void:
	if _station == null:
		_hose.hide()
		_gangway.hide()
		return
	var station = simulation.station
	if _station_mooring != null:
		_station_mooring.set("surface_height", _ocean.get_surface_height(station.world_position()) * 0.62)
	_station.call("set_installed", station.connected)
	var flowing: bool = simulation.tick >= simulation.station_arrival_tick and simulation.settlement.work_efficiency() > 0.0 and station.status(Simulation.TANK_CAPACITY - simulation.available_water()) == "淡化运行中"
	_station.call("set_running", flowing)
	_station.call("set_fill_ratio", float(station.freshwater) / Simulation.TANK_CAPACITY)
	_gangway.visible = station.is_floating()
	if _gangway.visible:
		_update_gangway(_pier_point(), _station.to_global(Vector3(0.96, 0.31, 0.0)))
	_hose.visible = station.connected
	if station.connected:
		var connection := _station.get_node("DeckConnection") as Node3D
		var deck_end := _transfer_port_point()
		if _last_hose_end.distance_squared_to(connection.global_position) > 0.000025:
			_draw_station_hose(deck_end, connection.global_position)
			_last_hose_end = connection.global_position
		_hose.call("animate_flow", _daytime, flowing)
	if _transfer_main != null:
		_transfer_main.call("animate_flow", _daytime, flowing)


func _pier_point() -> Vector3:
	var center := simulation.station.world_position()
	var deck := simulation.station.berth_deck(simulation.station.site, simulation.decks)
	if deck == Vector2i(100, 100):
		return center.normalized() * 2.395 + Vector3.UP * DECK_Y
	var tile := _position_for_cell(deck)
	var outward := center - tile
	return tile + outward / maxf(absf(outward.x), absf(outward.z)) * 0.395 + Vector3.UP * DECK_Y


func _transfer_port_point() -> Vector3:
	if simulation.station.is_floating():
		var radial := (simulation.station.world_position() - _pier_point()).slide(Vector3.UP).normalized()
		return _pier_point() + Vector3(-radial.z, 0.0, radial.x) * 0.23 + Vector3.UP * 0.13
	return _station.to_global(Vector3(1.39, 0.32, 0.0))


func _update_gangway(from: Vector3, to: Vector3) -> void:
	var board := _gangway.mesh as BoxMesh
	board.size = Vector3(0.34, 0.065, from.distance_to(to) + 0.14)
	_gangway.position = (from + to) * 0.5
	_gangway.look_at(to)


func _create_workshop_objects() -> void:
	_bench = Node3D.new()
	_bench.position = Vector3(-1.12, DECK_Y, -1.22)
	$Equipment.add_child(_bench)
	StarterMesh.attach("creation_bench", _bench)
	_bed = Node3D.new()
	_bed.position = Vector3(2, DECK_Y, 0.5)
	$Equipment.add_child(_bed)
	_snow_cap = Node3D.new()
	_bed.add_child(_snow_cap)
	for row: float in [-0.5, 0.5]:
		var trough := Node3D.new()
		trough.position.z = row
		trough.scale = Vector3(1.12, 1.0, 2.1)
		_bed.add_child(trough)
		StarterMesh.attach("starter_bed", trough)
		_prop(_snow_cap, Vector3(0.66, 0.04, 0.58), Vector3(0, 0.195, row), Color("#cfdee0"))
		for offset: float in [-0.18, 0.18]:
			var sprouts := AnchorDetail.create_crops()
			sprouts.position = Vector3(0, 0.18, row + offset)
			_bed.add_child(sprouts)
			_sprouts.append(sprouts)
	_add_facility("industry", Facilities.create_industry(), Vector3(0.0, DECK_Y, -2.0))
	_add_facility("medical", Facilities.create_medical(), Vector3(-2.0, DECK_Y, 0.0))
	_add_facility("storage", Facilities.create_storage(), Vector3(1.0, DECK_Y, -2.0))


func _add_facility(kind: String, facility: Node3D, where: Vector3) -> void:
	facility.position = where
	$Equipment.add_child(facility)
	_facilities[kind] = facility


func _sync_facilities() -> void:
	for key in _facilities:
		var facility: Node3D = _facilities[key]
		if not simulation.has_starter(key):
			if _facility_moorings.has(key):
				facility.reparent($Equipment, false)
				_facility_moorings[key].queue_free()
				_facility_moorings.erase(key)
			continue
		var layout: Dictionary = Simulation.FACILITIES[key]
		var deck: Vector2i = simulation.starter_positions[key]
		var water := simulation.facility_water_cell(key)
		var mooring: RigidBody3D = _facility_moorings.get(key)
		if mooring != null and mooring.get_meta("berth", water) != water:
			facility.reparent($Equipment, false)
			mooring.queue_free()
			_facility_moorings.erase(key)
			mooring = null
		if simulation.floating_facilities.has(key) and mooring == null:
			var facing := simulation.water_edge(water)
			if facing == Vector2i.ZERO:
				facing = water - deck
			var outward := _position_for_cell(facing)
			var origin := _position_for_cell(water - facing)
			var tether := Mooring.new()
			tether.set_meta("berth", water)
			tether.rig_at(origin + outward * 1.14, origin + outward * 0.48 + Vector3.UP * DECK_Y, float(layout["mass"]) + 38.0)
			$Equipment.add_child(tether)
			var pontoon := Facilities.create_floating_platform()
			pontoon.rotation.y = atan2(outward.z, -outward.x)
			tether.add_child(pontoon)
			facility.reparent(pontoon.get_node("FacilityMount"), false)
			facility.position = Vector3.ZERO
			facility.rotation.y = 0.0
			_facility_moorings[key] = tether
		elif not simulation.floating_facilities.has(key) and mooring != null:
			facility.reparent($Equipment, false)
			facility.position = _position_for_cell(deck, DECK_Y)
			facility.rotation.y = 0.0
			mooring.queue_free()
			_facility_moorings.erase(key)


func _sync_starter_positions() -> void:
	if _bench == null:
		return
	_bench.visible = simulation.has_starter("bench")
	_bed.visible = simulation.has_starter("bed")
	if _bench.visible:
		_bench.position = _position_for_cell(simulation.starter_positions["bench"], DECK_Y) + Vector3(-0.12, 0.0, -0.22)
	if _bed.visible:
		_bed.position = _position_for_cell(simulation.starter_positions["bed"], DECK_Y) + Vector3.BACK * 0.5
	for key: String in _facilities:
		_facilities[key].visible = simulation.has_starter(key)
		if _facilities[key].visible and not simulation.floating_facilities.has(key):
			_facilities[key].position = _position_for_cell(simulation.starter_positions[key], DECK_Y)


func _open_facility(kind: String) -> void:
	if kind == "industry":
		_harbour.open_industry_equipment()
		return
	if kind == "medical":
		_harbour.open_medical_station()
		return
	_hud.hide_dialogs()
	_hud.warehouse.open_tab(0)
	_hud.refresh(simulation)


func _update_facilities() -> void:
	for tether in _facility_moorings.values():
		tether.set("surface_height", _ocean.get_surface_height(tether.get("rest")) * 0.62)
	var recipe := _harbour.starter_motion_recipe
	var group: String = IndustryCatalog.RECIPES.get(recipe, {}).get("group", "")
	var motion := recipe if recipe in INDUSTRY_MOTION_BY_RECIPE else group
	var workbench: Node3D = _facilities["industry"]
	workbench.call("set_process_kind", motion, simulation.industry.steam_pressure_bar())
	workbench.call("set_active", _daytime < _harbour.starter_motion_until)
	_facilities["medical"].call("set_open", _harbour._operator.visible and _harbour._operator_mode == "medical" and _harbour._operator_site == 0)
	_facilities["storage"].call("set_open", _hud.warehouse.visible and _hud.warehouse.active_tab() in [0, 2, 4])


func _prop(parent: Node3D, size: Vector3, local_offset: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = local_offset
	parent.add_child(instance)


func _create_station_hose() -> void:
	_hose = LiquidRoute.new()
	add_child(_hose)
	_hose.call("configure", Color("#6ca793"), 0.044)
	_hose.visible = false
	_gangway = MeshInstance3D.new()
	var grating := BoxMesh.new()
	grating.size = Vector3(0.34, 0.065, 1.0)
	_gangway.mesh = grating
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#657777")
	metal.metallic = 0.68
	metal.roughness = 0.47
	_gangway.material_override = metal
	_gangway.hide()
	add_child(_gangway)


func _draw_station_hose(deck_end: Vector3, station_end: Vector3) -> void:
	var points := PackedVector3Array()
	for segment in range(13):
		var weight := float(segment) / 12.0
		var point := deck_end.lerp(station_end, weight)
		point.y -= sin(weight * PI) * (0.065 if simulation.station.is_floating() else 0.018)
		points.append(point)
	_hose.call("set_route", points, true)


func _install_station_manifold() -> void:
	if not simulation.has_starter("tank"):
		return
	_last_hose_end = Vector3.INF
	var inlet := _transfer_port_point()
	var tank_inlet := _port(simulation.water_equipment_cell("tank"), "TransferInlet")
	var parallel_axis := Vector3(inlet.x, 0.46, 1.91)
	var turn := Vector3(1.67, 0.46, 1.91)
	_transfer_main = _pipe_route(PackedVector3Array([inlet, Vector3(inlet.x, 0.46, inlet.z), parallel_axis, turn, Vector3(1.67, 0.46, tank_inlet.z), Vector3(1.59, tank_inlet.y, tank_inlet.z), tank_inlet]), Color("#749d91"), [turn], 0.037)


func _create_preview() -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.94, 0.94)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var preview := MeshInstance3D.new()
	preview.mesh = mesh
	preview.material_override = material
	preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview.visible = false
	return preview


func _create_debris_marker() -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.43
	ring.outer_radius = 0.47
	ring.rings = 8
	ring.ring_segments = 28
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#e5d48f")
	var marker := MeshInstance3D.new()
	marker.name = "PickupMarker"
	marker.mesh = ring
	marker.material_override = material
	marker.position.y = 0.07
	marker.visible = false
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return marker


func _add_pipes() -> void:
	var source := simulation.water_equipment_cell("source")
	var pump := simulation.water_equipment_cell("pump")
	var filter := simulation.water_equipment_cell("filter")
	var tank := simulation.water_equipment_cell("tank")
	var brine := simulation.water_equipment_cell("brine_tank")
	if source != Simulation.SOURCE_CELL or pump != Simulation.PUMP_CELL or filter != Simulation.FILTER_CELL or tank != Simulation.TANK_CELL or brine != Simulation.BRINE_CELL:
		var links := [[source, "RawOutlet", pump, "RawInlet", Color("#aa784e")],
			[pump, "PressureOutlet", filter, "PressureInlet", Color("#ad7950")],
			[filter, "FreshOutlet", tank, "FreshInlet", Color("#6eab98")],
			[filter, "BrineOutlet", brine, "BrineInlet", Color("#aa8156")]]
		for index: int in range(links.size()):
			var link: Array = links[index]
			if not _equipment_nodes.has(link[0]) or not _equipment_nodes.has(link[2]):
				continue
			var inlet := _port(link[0], link[1])
			var outlet := _port(link[2], link[3])
			var points := PackedVector3Array([Vector3(inlet.x, 0.41, inlet.z), Vector3(outlet.x, 0.41, inlet.z), Vector3(outlet.x, 0.41, outlet.z)])
			var unique := PackedVector3Array([inlet])
			for point in points:
				if unique[-1].distance_squared_to(point) > 0.0005 and outlet.distance_squared_to(point) > 0.0005:
					unique.append(point)
			unique.append(outlet)
			var route := _pipe_route(unique, link[4], [], 0.032)
			route.set_meta("water_stage", index)
			_ship_lines.append(route)
		return
	_ship_lines.append(_pipe_route(PackedVector3Array([
		_port(Simulation.SOURCE_CELL, "RawOutlet"), Vector3(-1.0, 0.418, 1.60),
		Vector3(-0.55, 0.418, 1.60), Vector3(-0.55, 0.417, 1.0),
		_port(Simulation.PUMP_CELL, "RawInlet"),
	]), Color("#aa784e"), [Vector3(-0.74, 0.418, 1.60)]))
	_ship_lines.append(_pipe_route(PackedVector3Array([
		_port(Simulation.PUMP_CELL, "PressureOutlet"), Vector3(0.0, 0.397, 1.57),
		Vector3(0.54, 0.397, 1.57), Vector3(0.54, 0.469, 0.53),
		Vector3(0.29, 0.51, 0.53), _port(Simulation.FILTER_CELL, "PressureInlet"),
	]), Color("#ad7950"), [Vector3(0.63, 0.46, 1.54)]))
	_ship_lines.append(_pipe_route(PackedVector3Array([
		_port(Simulation.FILTER_CELL, "FreshOutlet"), Vector3(-0.24, 0.55, -0.53),
		Vector3(1.55, 0.52, -0.53), Vector3(1.55, 0.49, 0.85),
		Vector3(1.52, 0.415, 0.85), _port(Simulation.TANK_CELL, "FreshInlet"),
	]), Color("#6eab98"), [Vector3(0.66, 0.535, -0.53), Vector3(1.55, 0.49, 0.55)]))
	_ship_lines.append(_pipe_route(PackedVector3Array([
		_port(Simulation.FILTER_CELL, "BrineOutlet"), _port(Simulation.BRINE_CELL, "BrineInlet"),
	]), Color("#aa8156"), [], 0.033))


func _rebuild_water_routes() -> void:
	for route: Node3D in _ship_lines:
		route.queue_free()
	_ship_lines.clear()
	_add_pipes()
	if _sea_feed_line != null:
		var outlet := _sea_intake.get_node("DeckOutlet") as Node3D
		_sea_feed_line.call("set_route", PackedVector3Array([outlet.global_position,
			_port(simulation.water_equipment_cell("source"), "SeaFeed")]))
	if _station != null and simulation.station.connected:
		if _transfer_main != null:
			_transfer_main.queue_free()
		_install_station_manifold()


func _pipe_route(path: PackedVector3Array, tint: Color, supports: Array[Vector3], radius: float = 0.041) -> Node3D:
	var route := LiquidRoute.new()
	$Platform.add_child(route)
	route.configure(tint, radius)
	route.set_route(path)
	route.add_fittings(supports)
	return route


func _port(cell: Vector2i, marker: String) -> Vector3:
	var equipment: Node3D = _equipment_nodes[cell]
	return equipment.get_node(marker).global_position
