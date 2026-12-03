extends Node

const LocalAI := preload("res://Scenes/CreationBench/local_ai_connection.gd")
const WEATHER_INTERVAL := 3600
const WEATHER := {
	"wind_slack": [-3.0, "外海风带稍松，甲板风速预计回落。"],
	"wind_even": [0.0, "附近浮标读数接近，保持现行海况估计。"],
	"wind_rise": [4.0, "外海浮标风速上升，检查吊机和浮具。"],
}
const EVENTS := {
	"current_favor": [0.88, 0.0, "观测到顺流。现场作业照常，返航预估稍短。"],
	"current_against": [1.12, 0.0, "横流正往外顶。返航预估稍长，给航路留些余量。"],
	"dive_drift": [1.0, 3.0, "潜具旁出现回流。检查压力表，备用气量比预计少 3 L。"],
	"quiet_water": [1.0, 0.0, "浮标读数稳定，可以按原计划作业。"],
}

var weather_notice := ""
var voyage_notice := ""
var last_model_choice := ""
var _wind := "wind_even"
var _factor := 1.0
var _weather_stamp := -1
var _last_phase := ""
var _request: HTTPRequest
var _failed_until := 0
var _pending_survey := ""
var _pending_weather := false


func observe(world, weather) -> void:
	var expedition = world.expedition
	var phase: String = expedition.phase
	if phase == "arrived" and _last_phase == "outbound":
		_pending_survey = expedition.site_id
	_last_phase = phase
	var stamp := floori(float(world.tick) / WEATHER_INTERVAL)
	if stamp != _weather_stamp:
		_weather_stamp = stamp
		_pending_weather = true
	if is_instance_valid(_request):
		return
	var context: Dictionary = expedition.bulletin_context()
	if not _pending_survey.is_empty():
		var survey := _pending_survey
		_pending_survey = ""
		if phase == "arrived" and expedition.site_id == survey:
			var options := PackedStringArray(["current_favor", "current_against", "quiet_water"])
			if expedition.kit_id == "dive":
				options.append("dive_drift")
			_select("field", context, options, _apply_field.bind(expedition, survey))
		return
	if _pending_weather:
		_pending_weather = false
		context["temperature_c"] = weather.temperature_c
		context["wind_kmh"] = weather.wind_kmh
		context["solar_term"] = weather.solar_term
		_select("weather", context, PackedStringArray(WEATHER.keys()), _apply_weather.bind(weather, expedition))


func _select(kind: String, context: Dictionary, options: PackedStringArray, apply: Callable) -> void:
	var fallback := options[absi(("%s:%d:%s:%s" % [kind, _weather_stamp, context["home"], context["site"]]).hash()) % options.size()]
	if LocalAI.disabled() or Time.get_ticks_msec() < _failed_until:
		apply.call(fallback)
		return
	var task := HTTPRequest.new()
	task.timeout = 7
	task.max_redirects = 0
	task.body_size_limit = 8192
	add_child(task)
	_request = task
	task.request_completed.connect(_completed.bind(task, options, apply, fallback), CONNECT_ONE_SHOT)
	var choices := {}
	for id: String in options:
		choices[id] = WEATHER[id][1] if kind == "weather" else EVENTS[id][2]
	var payload := {
		"model": "bench-local", "temperature": 0.35, "max_tokens": 64, "stream": false,
		"messages": [
			{"role": "system", "content": "选择一个符合当前游戏环境的海况或航行事件。只返回符合格式的JSON。choice必须是给定选项之一。"},
			{"role": "user", "content": JSON.stringify({"kind": kind, "state": context, "choices": choices})},
		],
		"response_format": {"type": "json_schema", "json_schema": {"name": "dispatch", "strict": true, "schema": {
			"type": "object", "properties": {"choice": {"type": "string", "enum": Array(options)}},
			"required": ["choice"], "additionalProperties": false,
		}}},
	}
	if task.request(LocalAI.endpoint(), LocalAI.headers(), HTTPClient.METHOD_POST, JSON.stringify(payload)) != OK:
		_completed(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), task, options, apply, fallback)


func _completed(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray, task: HTTPRequest, options: PackedStringArray, apply: Callable, fallback: String) -> void:
	task.queue_free()
	_request = null
	var selection := fallback
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var envelope: Variant = JSON.parse_string(raw.get_string_from_utf8())
		if envelope is Dictionary:
			var choices: Variant = envelope.get("choices", [])
			if choices is Array and not choices.is_empty() and choices[0] is Dictionary:
				var message: Variant = choices[0].get("message", {})
				if message is Dictionary:
					var answer: Variant = JSON.parse_string(str(message.get("content", "")))
					if answer is Dictionary and options.has(str(answer.get("choice", ""))):
						selection = str(answer["choice"])
						last_model_choice = selection
	else:
		_failed_until = Time.get_ticks_msec() + 15_000
	apply.call(selection)


func _apply_weather(choice: String, weather, expedition) -> void:
	_wind = choice
	weather.set_dispatch_wind(WEATHER[choice][0])
	weather_notice = WEATHER[choice][1]
	if expedition.phase == "port":
		_factor = 1.0 + float(WEATHER[choice][0]) * 0.014
		expedition.dispatch_travel_factor = _factor


func _apply_field(choice: String, expedition, site: String) -> void:
	if expedition.site_id != site or expedition.phase not in ["arrived", "survey", "extracting", "ready"]:
		return
	var event: Array = EVENTS[choice]
	_factor = event[0]
	expedition.dispatch_travel_factor = _factor
	if event[1] > 0:
		expedition.consume_field_air(event[1])
	voyage_notice = event[2]


func snapshot() -> Dictionary:
	return {"wind": _wind, "factor": _factor, "stamp": _weather_stamp, "voyage": voyage_notice}


func restore(data: Variant, weather, expedition) -> void:
	if is_instance_valid(_request):
		_request.cancel_request()
		_request.queue_free()
		_request = null
	var saved: Dictionary = data if data is Dictionary else {}
	_wind = str(saved.get("wind", "wind_even"))
	if not WEATHER.has(_wind):
		_wind = "wind_even"
	_factor = clampf(float(saved.get("factor", 1.0)), 0.88, 1.12)
	_weather_stamp = int(saved.get("stamp", -1))
	weather_notice = WEATHER[_wind][1]
	voyage_notice = str(saved.get("voyage", "")).left(140)
	weather.set_dispatch_wind(WEATHER[_wind][0])
	expedition.dispatch_travel_factor = _factor
	_last_phase = expedition.phase
	_pending_weather = false
	_pending_survey = ""
	last_model_choice = ""

