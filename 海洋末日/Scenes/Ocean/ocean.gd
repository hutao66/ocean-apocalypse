@tool
extends Node3D

const WEATHER_LOOKS := {
	"clear": [Vector3(1.0, 1.0, 1.0), Vector3(0.27, 0.42, 0.46), Vector4(1.0, 1.0, 0.0, 0.10)],
	"cloudy": [Vector3(1.0, 0.98, 0.96), Vector3(0.26, 0.34, 0.39), Vector4(0.93, 0.72, 0.0, 0.14)],
	"fog": [Vector3(0.93, 1.05, 1.03), Vector3(0.36, 0.46, 0.48), Vector4(0.68, 0.25, 0.0, 0.08)],
	"haze": [Vector3(1.12, 1.04, 0.93), Vector3(0.40, 0.38, 0.34), Vector4(0.83, 0.46, 0.0, 0.09)],
	"rain": [Vector3(0.86, 0.90, 0.96), Vector3(0.23, 0.31, 0.38), Vector4(1.15, 0.42, 1.0, 0.29)],
	"snow": [Vector3(0.93, 1.04, 1.18), Vector3(0.39, 0.48, 0.57), Vector4(0.81, 0.52, 0.0, 0.14)],
	"frost": [Vector3(0.91, 1.04, 1.13), Vector3(0.31, 0.44, 0.54), Vector4(0.76, 0.76, 0.0, 0.08)],
	"typhoon": [Vector3(0.78, 0.72, 0.71), Vector3(0.17, 0.24, 0.30), Vector4(1.62, 0.12, 1.0, 0.93)],
}

@export var sunlight_direction := Vector3(-0.47, 0.62, -0.62)

@onready var _surface: MeshInstance3D = $Surface
var _wave_time: float = 0.0
var wave_scale := 1.0
var _water_tint: Vector3 = WEATHER_LOOKS["clear"][0]
var _sky_reflection: Vector3 = WEATHER_LOOKS["clear"][1]
var _water_motion: Vector4 = WEATHER_LOOKS["clear"][2]


func apply_weather(weather: RefCounted, delta: float) -> void:
	var look: Array = WEATHER_LOOKS.get(weather.condition, WEATHER_LOOKS["clear"])
	var blend := 1.0 - exp(-maxf(0.0, delta) * 2.8)
	var parameters: Vector4 = look[2]
	parameters.z *= clampf(float(weather.precipitation_mm_per_hour) / 9.0, 0.0, 1.0)
	parameters.w = maxf(parameters.w, smoothstep(1.1, 4.2, float(weather.significant_wave_m)) * 0.86)
	var target_scale := clampf(0.85 + float(weather.significant_wave_m) * 0.53, 0.90, 3.25)
	wave_scale = lerpf(wave_scale, target_scale, blend)
	_water_tint = _water_tint.lerp(look[0], blend)
	_sky_reflection = _sky_reflection.lerp(look[1], blend)
	_water_motion = _water_motion.lerp(parameters, blend)


func _process(delta: float) -> void:
	_wave_time = fmod(_wave_time + delta, 512.0 * TAU)
	_surface.set_instance_shader_parameter("wave_time", _wave_time)
	_surface.set_instance_shader_parameter("sunlight_direction", sunlight_direction)
	_surface.set_instance_shader_parameter("wave_scale", wave_scale)
	_surface.set_instance_shader_parameter("water_tint", _water_tint)
	_surface.set_instance_shader_parameter("sky_reflection", _sky_reflection)
	_surface.set_instance_shader_parameter("water_motion", _water_motion)


func get_surface_height(world_position: Vector3) -> float:
	# Match the surface shader's three displacement waves for floating objects.
	var broad_swell: float = sin(world_position.x * 0.375 + world_position.z * 0.125 + _wave_time * 0.75) * 0.066
	var cross_swell: float = sin(world_position.x * -0.25 + world_position.z * 0.625 - _wave_time) * 0.036
	var surface_swell: float = sin(world_position.x * 0.875 + world_position.z * 0.375 + _wave_time * 1.25) * 0.019
	return global_position.y + (broad_swell + cross_swell + surface_swell) * wave_scale
