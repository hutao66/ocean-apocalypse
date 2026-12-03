extends Node3D

var _snow: GPUParticles3D
var _rain: GPUParticles3D
var _ice_fog: GPUParticles3D
var _weather_environment: Environment
var _sunlight: DirectionalLight3D
var _sun_color := Color.WHITE
var _sun_energy := 1.0
var _original_fog_enabled := false
var _original_fog_density := 0.0
var _original_fog_color := Color.WHITE
var _original_fog_mode := Environment.FOG_MODE_EXPONENTIAL
var _original_fog_begin := 10.0
var _original_fog_end := 100.0
var _original_fog_curve := 1.0
var _applied_condition := ""
var _applied_visibility := -1.0
var _applied_focus_depth := -1.0
var _light_factor := 1.0


func _ready() -> void:
	var snow_mesh := SphereMesh.new()
	snow_mesh.radius = 0.052
	snow_mesh.height = 0.104
	snow_mesh.radial_segments = 5
	snow_mesh.rings = 3
	_snow = _make_particles("Snowfall", snow_mesh, Color(0.93, 0.97, 1.0, 0.82), 460, 4.6, 1.6, 2.65)
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.013, 0.20, 0.013)
	_rain = _make_particles("Rainfall", rain_mesh, Color(0.71, 0.82, 0.89, 0.34), 460, 1.15, 7.2, 11.0)
	var ice_mesh := SphereMesh.new()
	ice_mesh.radius = 0.027
	ice_mesh.height = 0.054
	ice_mesh.radial_segments = 5
	ice_mesh.rings = 3
	_ice_fog = _make_particles("IceCrystals", ice_mesh, Color(0.84, 0.93, 1.0, 0.65), 195, 3.8, 0.36, 1.0)
	_ice_fog.position.y = -6.3
	var ice_motion := _ice_fog.process_material as ParticleProcessMaterial
	ice_motion.spread = 42.0
	ice_motion.gravity = Vector3.ZERO


func bind_environment(world_environment: WorldEnvironment, sunlight: DirectionalLight3D) -> void:
	_applied_condition = ""
	_applied_visibility = -1.0
	_applied_focus_depth = -1.0
	if world_environment != null and world_environment.environment != null:
		_weather_environment = world_environment.environment.duplicate() as Environment
		world_environment.environment = _weather_environment
		_original_fog_enabled = _weather_environment.fog_enabled
		_original_fog_density = _weather_environment.fog_density
		_original_fog_color = _weather_environment.fog_light_color
		_original_fog_mode = _weather_environment.fog_mode
		_original_fog_begin = _weather_environment.fog_depth_begin
		_original_fog_end = _weather_environment.fog_depth_end
		_original_fog_curve = _weather_environment.fog_depth_curve
	_sunlight = sunlight
	if _sunlight != null:
		_sun_color = _sunlight.light_color
		_sun_energy = _sunlight.light_energy


func apply_weather(weather: RefCounted, view_center: Vector3) -> void:
	if _snow == null or _rain == null:
		return
	global_position = Vector3(view_center.x, 7.5, view_center.z)
	var current_weather: String = weather.condition
	var intensity: float = weather.precipitation_mm_per_hour
	var wind_kmh: float = weather.wind_kmh
	var visibility: float = weather.visibility_km
	var direction := Vector2.from_angle(deg_to_rad(weather.wind_degrees + 90.0))
	_update_particles(_snow, current_weather == "snow", intensity, direction * wind_kmh * 0.028)
	_update_particles(_rain, weather.is_raining(), intensity, direction * wind_kmh * 0.020)
	var icy_air: bool = current_weather == "frost" or (weather.frost_depth_mm >= 0.2 and current_weather in ["clear", "cloudy"])
	_update_particles(_ice_fog, icy_air, weather.frost_depth_mm, direction * 2.6)
	var rain_motion := _rain.process_material as ParticleProcessMaterial
	rain_motion.initial_velocity_min = 10.0 if current_weather == "typhoon" else 7.2
	rain_motion.initial_velocity_max = 17.0 if current_weather == "typhoon" else 11.0
	var camera := get_viewport().get_camera_3d()
	var focus_depth := maxf(0.0, -camera.to_local(view_center).z) if camera != null else 23.0
	if current_weather != _applied_condition or absf(visibility - _applied_visibility) >= 0.1 or absf(focus_depth - _applied_focus_depth) >= 0.2:
		_applied_condition = current_weather
		_applied_visibility = visibility
		_applied_focus_depth = focus_depth
		_update_light(current_weather, visibility, focus_depth)
	if _sunlight != null:
		var local_hour: float = weather.hour + weather.minute / 60.0
		var season := sin((float(weather.month) - 3.0) * TAU / 12.0)
		var dawn := 6.1 - season * 0.85
		var dusk := 18.5 + season * 1.25
		var height := sin(clampf((local_hour - dawn) / (dusk - dawn), 0.0, 1.0) * PI)
		var daylight := smoothstep(0.0, 0.46, height)
		var sky_tint := Color("#7baccd").lerp(Color("#efb789"), smoothstep(0.0, 0.23, height)).lerp(_sun_color, smoothstep(0.19, 0.58, height))
		_sunlight.light_energy = _sun_energy * lerpf(0.09, 1.0, daylight) * _light_factor
		_sunlight.light_color = sky_tint.lerp(Color("#c9dcf6"), 1.0 - _light_factor)


func _make_particles(node_name: String, mesh: PrimitiveMesh, color: Color, count: int, lifetime: float, minimum_speed: float, maximum_speed: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.emitting = false
	particles.amount = count
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-27.0, -16.0, -27.0), Vector3(54.0, 20.0, 54.0))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	mesh.material = material
	particles.draw_pass_1 = mesh
	var movement := ParticleProcessMaterial.new()
	movement.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	movement.emission_box_extents = Vector3(14.0, 0.3, 12.0)
	movement.direction = Vector3.DOWN
	movement.spread = 13.0
	movement.gravity = Vector3(0.0, -0.08, 0.0)
	movement.initial_velocity_min = minimum_speed
	movement.initial_velocity_max = maximum_speed
	movement.scale_min = 0.45
	movement.scale_max = 1.1
	movement.set_particle_flag(ParticleProcessMaterial.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	particles.process_material = movement
	add_child(particles)
	return particles


func _update_particles(particles: GPUParticles3D, active: bool, intensity: float, drift: Vector2) -> void:
	particles.emitting = active
	if active:
		particles.amount_ratio = clampf(0.22 + intensity * 0.20, 0.22, 1.0)
		var movement := particles.process_material as ParticleProcessMaterial
		movement.direction = Vector3(drift.x, -1.0, drift.y).normalized()


func _update_light(current_weather: String, visibility: float, focus_depth: float) -> void:
	var fog_density := 0.0
	var light_factor := 1.0
	var fog_color := Color("#adc6d1")
	var fog_start := 17.0
	var fog_range := 100.0
	match current_weather:
		"fog":
			fog_density = 0.64
			fog_start = 7.0
			fog_range = lerpf(24.0, 52.0, clampf(visibility / 2.0, 0.0, 1.0))
			light_factor = 0.77
		"haze":
			fog_density = 0.18
			fog_start = 12.0
			fog_range = lerpf(55.0, 100.0, clampf(visibility / 10.0, 0.0, 1.0))
			light_factor = 0.90
			fog_color = Color("#bcb0a0")
		"snow":
			fog_density = 0.13
			light_factor = 0.79
			fog_color = Color("#c8dbeb")
		"frost":
			fog_density = 0.08
			light_factor = 0.91
			fog_color = Color("#b9d7e9")
		"rain":
			fog_density = 0.10
			light_factor = 0.78
		"typhoon":
			var distance_factor := clampf(visibility / 6.0, 0.0, 1.0)
			fog_density = 0.74
			fog_start = 6.0
			fog_range = lerpf(28.0, 58.0, distance_factor)
			light_factor = lerpf(0.62, 0.79, distance_factor)
			fog_color = Color("#678494")
		"cloudy":
			light_factor = 0.90
	if _weather_environment != null:
		_weather_environment.fog_enabled = _original_fog_enabled or fog_density > 0.0
		if fog_density > 0.0:
			_weather_environment.fog_mode = Environment.FOG_MODE_DEPTH
			_weather_environment.fog_depth_begin = focus_depth + fog_start
			_weather_environment.fog_depth_end = focus_depth + fog_range
			_weather_environment.fog_depth_curve = 1.28
			_weather_environment.fog_density = fog_density
			_weather_environment.fog_light_color = fog_color
		else:
			_weather_environment.fog_mode = _original_fog_mode
			_weather_environment.fog_depth_begin = _original_fog_begin
			_weather_environment.fog_depth_end = _original_fog_end
			_weather_environment.fog_depth_curve = _original_fog_curve
			_weather_environment.fog_density = _original_fog_density
			_weather_environment.fog_light_color = _original_fog_color
	_light_factor = light_factor
