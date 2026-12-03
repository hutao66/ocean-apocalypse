extends RefCounted

# The world clock advances six in-game seconds per fixed tick.
const SECONDS_PER_TICK := 6
const TICKS_PER_HOUR := 600
const SECONDS_PER_HOUR := 3600
const SECONDS_PER_DAY := 86400
const LOCAL_OFFSET_SECONDS := 8 * SECONDS_PER_HOUR
const SAVE_VERSION := 2
const SOLAR_TERMS := [
	"春分", "清明", "谷雨", "立夏", "小满", "芒种", "夏至", "小暑", "大暑", "立秋", "处暑", "白露",
	"秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒", "立春", "雨水", "惊蛰",
]
const WEATHER_LABELS := {
	"clear": "晴", "cloudy": "多云", "fog": "海雾", "haze": "霾", "rain": "雨", "snow": "雪",
	"frost": "霜冻", "typhoon": "台风雨",
}
const TYPHOON_LABELS := {"none": "无", "watch": "台风预报", "approaching": "台风接近", "peak": "台风影响最强", "departing": "台风减弱离开"}
const STAGES := ["empty", "growing", "ready"]

var date_label := ""
var solar_term := ""
var next_solar_term := ""
var condition := "clear"
var temperature_c := 0.0
var wind_kmh := 0.0
var wind_degrees := 0.0
var humidity := 0
var precipitation_mm_per_hour := 0.0
var snow_depth_cm := 0.0
var frost_depth_mm := 0.0
var surface_temperature_c := 0.0
var visibility_km := 18.0
var significant_wave_m := 0.25
var typhoon_stage := "none"
var crop_stage := "empty"
var crop_progress := 0.0
var harvested_food := 0
var year := 2026
var month := 3
var day := 18
var hour := 8
var minute := 0

var _start_unix := 0
var _last_tick := 0
var _dispatch_wind := 0.0


func _init() -> void:
	set_start_date(2026, 3, 18, 8)


func set_start_date(start_year: int, start_month: int, start_day: int, start_hour: int = 8) -> bool:
	if start_year < 1900 or start_year > 2400 or start_month < 1 or start_month > 12:
		return false
	if start_day < 1 or start_day > 31 or start_hour < 0 or start_hour > 23:
		return false
	var local_unix := int(Time.get_unix_time_from_datetime_dict({
		"year": start_year, "month": start_month, "day": start_day, "hour": start_hour, "minute": 0, "second": 0,
	}))
	var round_trip := Time.get_datetime_dict_from_unix_time(local_unix)
	if int(round_trip["month"]) != start_month or int(round_trip["day"]) != start_day:
		return false
	_start_unix = local_unix - LOCAL_OFFSET_SECONDS
	_last_tick = 0
	snow_depth_cm = 0.0
	frost_depth_mm = 0.0
	crop_stage = "empty"
	crop_progress = 0.0
	harvested_food = 0
	_update_calendar()
	_update_conditions(_start_unix)
	return true


func advance_tick(tick: int) -> void:
	if tick <= _last_tick:
		return
	var last_hour := floori(float(_last_tick) / TICKS_PER_HOUR)
	var current_hour := floori(float(tick) / TICKS_PER_HOUR)
	var previous_minute := floori(float(_last_tick) / (TICKS_PER_HOUR / 60.0))
	_last_tick = tick
	for hour_index in range(last_hour + 1, current_hour + 1):
		var instant := _start_unix + hour_index * SECONDS_PER_HOUR
		_update_conditions(instant)
		_update_ground_and_crop(instant)
	if previous_minute != floori(float(_last_tick) / (TICKS_PER_HOUR / 60.0)):
		_update_calendar()


func weather_label() -> String:
	return str(WEATHER_LABELS.get(condition, "晴"))


func set_dispatch_wind(offset_kmh: float) -> void:
	_dispatch_wind = clampf(offset_kmh, -3.0, 4.0)
	var hour_index := floori(float(_last_tick) / TICKS_PER_HOUR)
	_update_conditions(_start_unix + hour_index * SECONDS_PER_HOUR)


func is_frozen() -> bool:
	return condition in ["snow", "frost"] or surface_temperature_c <= 0.0 or snow_depth_cm > 0.35 or frost_depth_mm >= 0.3


func is_raining() -> bool:
	return condition in ["rain", "typhoon"]


func sea_state() -> String:
	if wind_kmh >= 62.0 or significant_wave_m >= 3.0:
		return "storm"
	if wind_kmh >= 24.0 or significant_wave_m >= 1.2 or visibility_km < 2.0:
		return "rough"
	return "calm"


func warnings() -> PackedStringArray:
	var advisories := PackedStringArray()
	if typhoon_stage != "none":
		advisories.append("%s，提前收紧缆绳并检查返航储备。" % TYPHOON_LABELS[typhoon_stage])
	var sea := sea_state()
	if sea == "storm":
		advisories.append("风浪危险，暂停无遮蔽的海上作业。")
	elif sea == "rough" and visibility_km >= 2.0:
		advisories.append("海况转差，可改走避风航线。")
	if visibility_km < 2.0:
		advisories.append("能见度低于 2 千米，避开礁区和直航。")
	if is_frozen():
		advisories.append("甲板或苗床冻结，露天种植暂停。")
	return advisories


func can_sow() -> bool:
	return crop_stage == "empty" and temperature_c >= 3.0 and not is_frozen()


func sow() -> bool:
	if not can_sow():
		return false
	crop_stage = "growing"
	crop_progress = 0.0
	return true


func harvest() -> int:
	if crop_stage != "ready" or is_frozen():
		return 0
	var yield_units := 3
	harvested_food += yield_units
	crop_progress = 0.0
	crop_stage = "empty"
	return yield_units


func crop_status() -> String:
	if is_frozen():
		return "结冻或积雪 · 露天种植暂停"
	if crop_stage == "ready":
		return "可以收获"
	if crop_stage == "growing":
		return "生长中 %d%%" % roundi(crop_progress * 100.0)
	return "可以播种" if can_sow() else "气温不足 · 露天种植暂停"


func snapshot() -> Dictionary:
	return {
		"version": SAVE_VERSION, "start_unix": _start_unix, "tick": _last_tick,
		"snow_depth_cm": snow_depth_cm, "frost_depth_mm": frost_depth_mm, "crop_stage": crop_stage,
		"crop_progress": crop_progress, "harvested_food": harvested_food,
	}


func restore(saved: Dictionary) -> bool:
	for key: String in ["version", "start_unix", "tick", "snow_depth_cm", "crop_progress", "harvested_food"]:
		var value: Variant = saved.get(key)
		if not (value is int or value is float) or not is_finite(float(value)):
			return false
	var stage: Variant = saved.get("crop_stage")
	if not stage is String or not stage in STAGES:
		return false
	var version := int(saved["version"])
	if float(saved["version"]) != float(version) or version not in [1, SAVE_VERSION] or float(saved["tick"]) < 0.0:
		return false
	if float(saved["snow_depth_cm"]) < 0.0 or float(saved["crop_progress"]) < 0.0 or float(saved["crop_progress"]) > 1.0:
		return false
	if float(saved["harvested_food"]) < 0.0:
		return false
	var frost: Variant = saved.get("frost_depth_mm", 0.0 if version == 1 else -1.0)
	if not (frost is int or frost is float) or not is_finite(float(frost)) or float(frost) < 0.0 or float(frost) > 5.0:
		return false
	_start_unix = int(saved["start_unix"])
	_last_tick = int(saved["tick"])
	snow_depth_cm = float(saved["snow_depth_cm"])
	frost_depth_mm = float(frost)
	crop_stage = stage
	crop_progress = float(saved["crop_progress"])
	harvested_food = int(saved["harvested_food"])
	_update_calendar()
	_update_conditions(_start_unix + floori(float(_last_tick) / TICKS_PER_HOUR) * SECONDS_PER_HOUR)
	return true


func _update_calendar() -> void:
	var instant := _start_unix + _last_tick * SECONDS_PER_TICK
	var local := Time.get_datetime_dict_from_unix_time(instant + LOCAL_OFFSET_SECONDS)
	year = int(local["year"])
	month = int(local["month"])
	day = int(local["day"])
	hour = int(local["hour"])
	minute = int(local["minute"])
	date_label = "%04d-%02d-%02d  %02d:%02d" % [year, month, day, hour, minute]
	var term_index := floori(_sun_apparent_longitude(instant) / 15.0)
	solar_term = SOLAR_TERMS[term_index]
	next_solar_term = SOLAR_TERMS[(term_index + 1) % SOLAR_TERMS.size()]


func _update_conditions(instant: int) -> void:
	var local_instant := instant + LOCAL_OFFSET_SECONDS
	var local := Time.get_datetime_dict_from_unix_time(local_instant)
	var local_hour := float(local["hour"])
	var january := Time.get_unix_time_from_datetime_dict({"year": local["year"], "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0})
	var year_day := (float(local_instant) - january) / SECONDS_PER_DAY
	var absolute_day := float(instant) / SECONDS_PER_DAY
	var marine_season := cos(TAU * (year_day - 200.0) / 365.2422)
	var warm_front := sin(absolute_day * 0.74 + 1.1) + 0.55 * sin(absolute_day * 1.38 + 3.2)
	var rainy_front := 0.54 * sin(absolute_day * 1.08 + 0.5) + 0.32 * sin(absolute_day * 2.23 - 2.7)
	var daylight_warmth := 2.4 * cos(TAU * (local_hour - 15.0) / 24.0)
	temperature_c = snappedf(11.4 + 14.1 * marine_season + 2.4 * warm_front + daylight_warmth, 0.1)
	humidity = clampi(roundi(72.0 + rainy_front * 23.0 - daylight_warmth * 2.3), 40, 100)
	wind_kmh = snappedf(12.0 + 16.0 * absf(rainy_front) + 4.0 * sin(absolute_day * 3.1) + _dispatch_wind, 0.1)
	wind_degrees = fposmod(190.0 + rainy_front * 64.0 + warm_front * 28.0, 360.0)
	precipitation_mm_per_hour = 0.0
	var wet_bulb := temperature_c - (100.0 - float(humidity)) * 0.044
	var daylight := maxf(0.0, sin(PI * (local_hour - 6.0) / 12.0))
	var night_sky := 1.0 - daylight
	var sky_cover := clampf((rainy_front + 0.3) / 0.8, 0.0, 1.0)
	surface_temperature_c = snappedf(temperature_c - night_sky * (1.0 - sky_cover) * clampf((27.0 - wind_kmh) / 5.0, 0.0, 2.8), 0.1)
	visibility_km = 18.0
	if rainy_front > 0.45:
		condition = "snow" if wet_bulb <= 0.2 else "rain"
		precipitation_mm_per_hour = snappedf(0.6 + 12.0 * (rainy_front - 0.45), 0.1)
		visibility_km = maxf(2.0, 12.0 - precipitation_mm_per_hour * (2.8 if condition == "snow" else 1.7))
	elif humidity >= 86 and wind_kmh < 17.0:
		condition = "fog"
		visibility_km = snappedf(clampf(1.7 - (float(humidity) - 86.0) * 0.075, 0.25, 1.7), 0.1)
	elif surface_temperature_c <= 0.0 and humidity >= 66 and night_sky > 0.5 and sky_cover < 0.63:
		condition = "frost"
	elif humidity < 82 and wind_kmh < 18.0 and rainy_front > -0.38 and sin(absolute_day * 0.31 - 1.0) > 0.38:
		condition = "haze"
		visibility_km = snappedf(clampf(5.2 + rainy_front * 4.0, 2.5, 7.2), 0.1)
	elif rainy_front > -0.12:
		condition = "cloudy"
	else:
		condition = "clear"
	_update_typhoon(year_day, int(local["year"]), marine_season)
	var wave_wind := maxf(0.0, wind_kmh - 8.0)
	significant_wave_m = snappedf(0.18 + 0.011 * wave_wind + wave_wind * wave_wind * 0.00039, 0.01)
	if typhoon_stage == "departing":
		significant_wave_m += 0.52


func _update_typhoon(year_day: float, local_year: int, marine_season: float) -> void:
	typhoon_stage = "none"
	# A repeatable seasonal template, with year-specific dates and strength for this region.
	var first_peak := 216.0 + fposmod(float(local_year * 47), 13.0) - 6.0
	var second_peak := 260.0 + fposmod(float(local_year * 79), 13.0) - 6.0
	var peak_day := first_peak if absf(first_peak - year_day) < absf(second_peak - year_day) else second_peak
	var hours := (year_day - peak_day) * 24.0
	if hours < -48.0 or hours >= 32.0:
		return
	if hours < -24.0:
		typhoon_stage = "watch"
		return
	if hours < -6.0:
		typhoon_stage = "approaching"
	elif hours < 6.0:
		typhoon_stage = "peak"
	else:
		typhoon_stage = "departing"
	var strength := smoothstep(-24.0, -6.0, hours) * (1.0 - smoothstep(6.0, 32.0, hours))
	var peak_speed := 101.0 + marine_season * 15.0 + fposmod(float(local_year * 11), 8.0)
	wind_kmh = snappedf(lerpf(wind_kmh, peak_speed, strength), 0.1)
	wind_degrees = fposmod(wind_degrees + 148.0 * smoothstep(-24.0, 32.0, hours), 360.0)
	if strength < 0.10:
		return
	condition = "typhoon"
	precipitation_mm_per_hour = snappedf(maxf(precipitation_mm_per_hour, 2.0 + strength * 22.0), 0.1)
	visibility_km = minf(visibility_km, snappedf(5.4 - strength * 4.45, 0.1))
	humidity = maxi(humidity, roundi(77.0 + strength * 18.0))


func _update_ground_and_crop(instant: int) -> void:
	if condition == "snow":
		var snow_ratio := clampf(0.65 - surface_temperature_c * 0.08, 0.35, 1.35)
		if surface_temperature_c <= 1.0:
			snow_depth_cm = minf(28.0, snow_depth_cm + precipitation_mm_per_hour * snow_ratio)
	elif surface_temperature_c > 0.0:
		snow_depth_cm = maxf(0.0, snow_depth_cm - surface_temperature_c * (0.18 if is_raining() else 0.09))
	if condition == "frost":
		frost_depth_mm = minf(5.0, frost_depth_mm + clampf(-surface_temperature_c * 0.12, 0.02, 0.40))
	elif surface_temperature_c > 0.0:
		frost_depth_mm = maxf(0.0, frost_depth_mm - surface_temperature_c * (0.42 if is_raining() else 0.17))
	if crop_stage != "growing" or is_frozen() or temperature_c < 3.0:
		return
	var local := Time.get_datetime_dict_from_unix_time(instant + LOCAL_OFFSET_SECONDS)
	var local_hour := int(local["hour"])
	var seasonal_light := sin(deg_to_rad(_sun_apparent_longitude(instant)))
	var daylight_hours := 12.0 + 3.1 * seasonal_light
	if absf(float(local_hour) - 12.0) > daylight_hours * 0.5:
		return
	var warmth := clampf((temperature_c - 2.0) / 18.0, 0.0, 1.0)
	var light := 1.0 if condition == "clear" else 0.76
	crop_progress = minf(1.0, crop_progress + warmth * light / 44.0)
	if crop_progress >= 1.0:
		crop_stage = "ready"


func _sun_apparent_longitude(instant: int) -> float:
	# Low-precision apparent geocentric longitude. Terms are for the game calendar.
	var julian_date := float(instant) / SECONDS_PER_DAY + 2440587.5
	var century := (julian_date - 2451545.0) / 36525.0
	var mean_longitude := 280.46646 + century * (36000.76983 + 0.0003032 * century)
	var anomaly_rad := deg_to_rad(357.52911 + century * (35999.05029 - 0.0001537 * century))
	var equation_of_center := (1.914602 - century * (0.004817 + 0.000014 * century)) * sin(anomaly_rad)
	equation_of_center += (0.019993 - 0.000101 * century) * sin(2.0 * anomaly_rad) + 0.000289 * sin(3.0 * anomaly_rad)
	var ascending_node := deg_to_rad(125.04 - 1934.136 * century)
	return fposmod(mean_longitude + equation_of_center - 0.00569 - 0.00478 * sin(ascending_node), 360.0)
