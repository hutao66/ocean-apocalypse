extends SceneTree

const Weather := preload("res://Simulation/Weather/weather_simulation.gd")
const WeatherEffects := preload("res://Scenes/Weather/weather_effects.gd")
const OceanScene := preload("res://Scenes/Ocean/ocean.tscn")
const DAY_TICKS := 24 * Weather.TICKS_PER_HOUR

var _failures := 0


func _initialize() -> void:
	var calendar := Weather.new()
	_check(calendar.date_label == "2026-03-18  08:00" and calendar.solar_term == "惊蛰", "The default calendar begins at the configured local time during Jingzhe")
	_check(calendar.can_sow(), "The starting spring conditions permit planting")
	_check(calendar.set_start_date(2026, 3, 21) and calendar.solar_term == "春分", "The March equinox changes the solar term")
	_check(calendar.set_start_date(2026, 6, 22) and calendar.solar_term == "夏至", "The June solstice changes the solar term")
	_check(calendar.set_start_date(2026, 12, 23) and calendar.solar_term == "冬至", "The December solstice changes the solar term")
	calendar.set_start_date(2026, 12, 31, 23)
	calendar.advance_tick(Weather.TICKS_PER_HOUR)
	_check(calendar.date_label == "2027-01-01  00:00", "The world clock rolls the Gregorian calendar into the next year")

	var winter := Weather.new()
	winter.set_start_date(2026, 1, 3)
	var snow_hours := 0
	for hour in range(1, 16 * 24):
		winter.advance_tick(hour * Weather.TICKS_PER_HOUR)
		if winter.condition == "snow":
			snow_hours += 1
			_check(not winter.can_sow(), "Outdoor sowing is blocked during snowfall")
	_check(snow_hours > 0 and winter.snow_depth_cm > 0.0, "A repeating cold-season front produces snowfall and accumulated snow")
	var falling_snow := Weather.new()
	falling_snow.condition = "snow"
	falling_snow.crop_stage = "ready"
	_check(falling_snow.harvest() == 0, "Snowfall itself blocks field work before snow accumulates")

	var summer := Weather.new()
	summer.set_start_date(2026, 6, 22)
	_check(summer.sow(), "A warm outdoor plot accepts seeds")
	summer.advance_tick(2 * DAY_TICKS)
	_check(summer.crop_stage == "growing" and summer.crop_progress > 0.0, "Growth advances with multiple daylight hours")
	var restored := Weather.new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(summer.snapshot()))), "Saved weather and crop state restore from JSON")
	summer.advance_tick(12 * DAY_TICKS)
	restored.advance_tick(12 * DAY_TICKS)
	_check(restored.snapshot() == summer.snapshot(), "Reloaded weather and crops resolve deterministically")
	_check(summer.crop_stage == "ready" and summer.harvest() == 3 and summer.harvested_food == 3, "A mature warm-season crop can be harvested once")
	_check(summer.harvest() == 0, "An empty plot cannot duplicate food")
	_check_weather_progression()
	_check_weather_effects.call_deferred()


func _check_weather_progression() -> void:
	var storm := Weather.new()
	storm.set_start_date(2026, 7, 15)
	var stages := []
	var peak_wind := 0.0
	var starting_wind := 0.0
	var departing_wind := 0.0
	var strongest_wave := 0.0
	var same_at_peak := false
	var previous_stage := "none"
	for hour in range(1, 45 * 24):
		storm.advance_tick(hour * Weather.TICKS_PER_HOUR)
		if storm.typhoon_stage != "none" and storm.typhoon_stage != previous_stage:
			stages.append(storm.typhoon_stage)
			if storm.typhoon_stage == "watch":
				starting_wind = storm.wind_kmh
				_check(not storm.warnings().is_empty() and storm.sea_state() != "storm", "The watch stage provides a navigable lead time")
		if storm.typhoon_stage == "peak":
			peak_wind = maxf(peak_wind, storm.wind_kmh)
			strongest_wave = maxf(strongest_wave, storm.significant_wave_m)
			if not same_at_peak:
				var reload := Weather.new()
				same_at_peak = reload.restore(JSON.parse_string(JSON.stringify(storm.snapshot()))) and reload.typhoon_stage == "peak" and reload.wind_kmh == storm.wind_kmh
			_check(storm.condition == "typhoon" and storm.is_raining() and storm.sea_state() == "storm", "The typhoon peak creates rain and a dangerous sea state")
		if storm.typhoon_stage == "departing":
			departing_wind = storm.wind_kmh
		previous_stage = storm.typhoon_stage
	_check(stages == ["watch", "approaching", "peak", "departing"], "The seasonal storm exposes all four stages in order")
	_check(peak_wind > 100.0 and peak_wind > starting_wind and peak_wind > departing_wind and strongest_wave > 3.0, "Wind and swell build, peak, and subside")
	_check(same_at_peak, "Typhoon conditions at a saved instant restore deterministically")

	var winter := Weather.new()
	winter.set_start_date(2026, 1, 1)
	var saw_frost := false
	var saw_haze := false
	for hour in range(1, 70 * 24):
		winter.advance_tick(hour * Weather.TICKS_PER_HOUR)
		if winter.condition == "frost":
			saw_frost = winter.frost_depth_mm > 0.0 and winter.is_frozen() and winter.precipitation_mm_per_hour == 0.0
		if winter.condition == "haze":
			saw_haze = winter.visibility_km < 9.0 and winter.precipitation_mm_per_hour == 0.0
	_check(saw_frost and saw_haze, "Cold weather can deposit frost and dry haze reduces visibility without precipitation")
	var older := winter.snapshot()
	older["version"] = 1
	older.erase("frost_depth_mm")
	var restored := Weather.new()
	_check(restored.restore(older) and restored.frost_depth_mm == 0.0, "Earlier saves remain usable with an initially empty frost surface")


func _check_weather_effects() -> void:
	var effects := WeatherEffects.new()
	var world_environment := WorldEnvironment.new()
	world_environment.environment = Environment.new()
	var sunlight := DirectionalLight3D.new()
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 0.0, 23.0)
	root.add_child(camera)
	camera.make_current()
	root.add_child(world_environment)
	root.add_child(sunlight)
	root.add_child(effects)
	effects.bind_environment(world_environment, sunlight)
	var weather := Weather.new()
	weather.condition = "snow"
	weather.precipitation_mm_per_hour = 3.0
	effects.apply_weather(weather, Vector3(3.0, 0.0, 5.0))
	var snow := effects.get_node("Snowfall") as GPUParticles3D
	var rain := effects.get_node("Rainfall") as GPUParticles3D
	var ice := effects.get_node("IceCrystals") as GPUParticles3D
	_check(snow.emitting and not rain.emitting, "Snow uses only the snow emitter")
	_check(effects.global_position == Vector3(3.0, 7.5, 5.0), "Weather follows the active area")
	weather.condition = "rain"
	effects.apply_weather(weather, Vector3.ZERO)
	var rain_speed: float = rain.process_material.initial_velocity_max
	_check(rain.emitting and not snow.emitting and not ice.emitting and rain_speed > snow.process_material.initial_velocity_max, "Rain uses fast streaks while snow falls slowly")
	weather.condition = "typhoon"
	weather.precipitation_mm_per_hour = 22.0
	weather.wind_kmh = 110.0
	weather.visibility_km = 1.0
	effects.apply_weather(weather, Vector3.ZERO)
	var environment := world_environment.environment
	_check(rain.emitting and rain.process_material.initial_velocity_max > rain_speed and environment.fog_enabled, "Typhoon rain is wind-driven with much lower visibility")
	_check(environment.fog_mode == Environment.FOG_MODE_DEPTH and environment.fog_depth_begin >= 29.0 and environment.fog_depth_end < 65.0, "Typhoon fog starts beyond the camera focus and builds toward distant water")
	weather.condition = "haze"
	weather.visibility_km = 5.0
	effects.apply_weather(weather, Vector3.ZERO)
	_check(not rain.emitting and not snow.emitting and world_environment.environment.fog_light_color.r > world_environment.environment.fog_light_color.b, "Haze uses warm atmospheric scattering without emitters")
	weather.condition = "frost"
	effects.apply_weather(weather, Vector3.ZERO)
	_check(ice.emitting and not rain.emitting and not snow.emitting, "Frost uses low ice crystals instead of snowfall")
	weather.condition = "clear"
	effects.apply_weather(weather, Vector3.ZERO)
	_check(not snow.emitting and not world_environment.environment.fog_enabled, "Clear weather restores sky visibility")
	root.remove_child(effects)
	effects.free()
	root.remove_child(world_environment)
	world_environment.free()
	root.remove_child(sunlight)
	sunlight.free()
	camera.free()
	_check_ocean_weather()
	if _failures == 0:
		print("Seasonal weather and agriculture checks passed.")
	quit(1 if _failures else 0)


func _check_ocean_weather() -> void:
	var ocean := OceanScene.instantiate()
	root.add_child(ocean)
	var surface := ocean.get_node("Surface") as MeshInstance3D
	var weather := Weather.new()
	weather.condition = "rain"
	weather.precipitation_mm_per_hour = 7.0
	weather.significant_wave_m = 0.9
	ocean.apply_weather(weather, 3.0)
	ocean._process(0.0)
	var rain: Vector4 = surface.get_instance_shader_parameter("water_motion")
	var wet_reflection: Vector3 = surface.get_instance_shader_parameter("sky_reflection")
	weather.condition = "snow"
	ocean.apply_weather(weather, 3.0)
	ocean._process(0.0)
	var snow: Vector4 = surface.get_instance_shader_parameter("water_motion")
	var cold_reflection: Vector3 = surface.get_instance_shader_parameter("sky_reflection")
	_check(rain.z > 0.7 and snow.z < 0.01 and cold_reflection.z > wet_reflection.z, "Rain adds rings and snowfall cools the reflection")
	weather.condition = "typhoon"
	weather.precipitation_mm_per_hour = 22.0
	weather.significant_wave_m = 4.7
	ocean.apply_weather(weather, 3.0)
	ocean._process(0.0)
	var storm: Vector4 = surface.get_instance_shader_parameter("water_motion")
	_check(ocean.wave_scale > 3.0 and storm.w > 0.85 and storm.y < rain.y, "Typhoon seas increase displacement and foam with subdued reflections")
	_check(is_equal_approx(surface.get_instance_shader_parameter("wave_scale"), ocean.wave_scale), "GPU waves use the height-query displacement scale")
	ocean.free()


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures += 1
		push_error(description)
