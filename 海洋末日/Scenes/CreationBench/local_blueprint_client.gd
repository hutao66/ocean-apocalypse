extends Node

signal suggestion_ready(parts: Array[String], explanation: String)
signal suggestion_failed(reason: String)

const LocalAI := preload("res://Scenes/CreationBench/local_ai_connection.gd")
const MAX_PROMPT_LENGTH := 360
const SKIP_PART := "none"
const Catalog = preload("res://Data/CreationBench/station_parts.gd")
const StationProject = preload("res://Simulation/CreationBench/station_project.gd")
const PART_ALIASES := {
	"intake_wide": "大通径进水",
	"filter_pressure": "高压多级膜",
	"connection_rigid": "不锈钢硬管",
}
const NEGATIVE_PREFIXES := ["不要", "不用", "不需要", "无需", "别用", "排除", "拒绝"]

var _active_request: HTTPRequest


func is_busy() -> bool:
	return _active_request != null


func request_suggestion(text: String, mount_mode: String = "floating") -> bool:
	var instruction := text.strip_edges()
	if instruction.is_empty():
		suggestion_failed.emit("请先填写设计需求。")
		return false
	if instruction.length() > MAX_PROMPT_LENGTH:
		suggestion_failed.emit("设计需求限 %d 字。" % MAX_PROMPT_LENGTH)
		return false
	if is_busy():
		suggestion_failed.emit("本地模型正在处理一份建议。")
		return false
	if not is_inside_tree():
		suggestion_failed.emit("创造台的模型连接尚未就绪。")
		return false
	if mount_mode not in ["floating", "deck"]:
		suggestion_failed.emit("请先选择安装形态。")
		return false
	var choices := _slot_options(mount_mode)
	var constraint_error := _apply_named_choices(instruction, choices)
	if not constraint_error.is_empty():
		suggestion_failed.emit(constraint_error)
		return false
	if LocalAI.disabled():
		suggestion_failed.emit("本地模型未启动。可继续手动装配。")
		return false

	var request := HTTPRequest.new()
	request.timeout = 20.0
	request.max_redirects = 0
	request.body_size_limit = 65536
	add_child(request)
	request.request_completed.connect(_on_request_completed.bind(request, mount_mode, choices), CONNECT_ONE_SHOT)
	_active_request = request

	var payload := JSON.stringify({
		"model": "bench-local",
		"messages": [
			{"role": "system", "content": _system_prompt(mount_mode, choices)},
			{"role": "user", "content": instruction}
		],
		"response_format": _response_format(choices),
		"temperature": 0.0,
		"max_tokens": 320,
		"stream": false
	})
	var error := request.request(
		LocalAI.endpoint(),
		LocalAI.headers(),
		HTTPClient.METHOD_POST,
		payload
	)
	if error != OK:
		cancel()
		suggestion_failed.emit("本地模型连接未启动，可继续使用创造台手动装配。")
		return false
	return true


func _slot_options(mount_mode: String) -> Dictionary:
	var choices := {}
	for slot: String in Catalog.REQUIRED_SOCKETS + Catalog.OPTIONAL_SOCKETS:
		choices[slot] = []
	for part_id: String in Catalog.PARTS:
		var part: Dictionary = Catalog.PARTS[part_id]
		if mount_mode == "floating" and "rigid" in part["tags"] and part["socket"] == "connection_set":
			continue
		choices[part["socket"]].append(part_id)
	for slot: String in Catalog.OPTIONAL_SOCKETS:
		choices[slot].append(SKIP_PART)
	return choices


func _apply_named_choices(instruction: String, choices: Dictionary) -> String:
	var named_by_slot := {}
	var excluded_parts := {}
	var exact_id := RegEx.create_from_string("(?<![a-z0-9_])[a-z][a-z0-9_]*(?![a-z0-9_])")
	var mentions: Array[Dictionary] = []
	for match_result in exact_id.search_all(instruction.to_lower()):
		var part_id := match_result.get_string()
		if Catalog.PARTS.has(part_id):
			mentions.append({"id": part_id, "start": match_result.get_start(), "end": match_result.get_end()})
	for part_id: String in Catalog.PARTS:
		_collect_mentions(mentions, instruction, Catalog.PARTS[part_id]["name"], part_id)
		_collect_mentions(mentions, instruction, PART_ALIASES.get(part_id, ""), part_id)
	for mention: Dictionary in mentions:
		if _contained_mention(mention, mentions):
			continue
		var part_id: String = mention["id"]
		if _follows_negative(instruction, mention["start"]):
			excluded_parts[part_id] = true
			continue
		var part: Dictionary = Catalog.PARTS[part_id]
		var socket: String = part["socket"]
		if not named_by_slot.has(socket):
			named_by_slot[socket] = []
		if part_id not in named_by_slot[socket]:
			named_by_slot[socket].append(part_id)
	for socket: String in choices:
		var named: Array = named_by_slot.get(socket, [])
		var available: Array = choices[socket].filter(
			func(part_id: String) -> bool: return not excluded_parts.has(part_id) and (named.is_empty() or part_id in named)
		)
		if available.is_empty():
			if "connection_rigid" in named and "connection_rigid" not in choices[socket]:
				return "浮式安装需要柔性接驳。可选软管，或切换到甲板安装。"
			return "%s槽没有符合所填条件的零件。" % Catalog.SLOT_NAMES[socket]
		choices[socket] = available
	if choices["filter"] == ["filter_pressure"]:
		var pressure_pumps: Array = choices["pump"].filter(
			func(part_id: String) -> bool: return "high_pressure" in Catalog.PARTS[part_id]["tags"]
		)
		if pressure_pumps.is_empty():
			return "高压多级膜架需要双缸往复泵或三柱塞高压泵。"
		choices["pump"] = pressure_pumps
	return ""


func _collect_mentions(mentions: Array[Dictionary], instruction: String, phrase: String, part_id: String) -> void:
	if phrase.is_empty():
		return
	var start := instruction.find(phrase)
	while start >= 0:
		mentions.append({"id": part_id, "start": start, "end": start + phrase.length()})
		start = instruction.find(phrase, start + phrase.length())


func _contained_mention(mention: Dictionary, mentions: Array[Dictionary]) -> bool:
	for other: Dictionary in mentions:
		if other["start"] <= mention["start"] and other["end"] >= mention["end"] and other["end"] - other["start"] > mention["end"] - mention["start"]:
			return true
	return false


func _follows_negative(instruction: String, at: int) -> bool:
	var preceding := instruction.substr(0, at).strip_edges()
	for prefix: String in NEGATIVE_PREFIXES:
		if preceding.ends_with(prefix) or preceding.ends_with(prefix + "使用"):
			return true
	return false


func _system_prompt(mount_mode: String, choices: Dictionary) -> String:
	var location := "浮式" if mount_mode == "floating" else "甲板"
	var lines := PackedStringArray([
		"为《海洋末日》的%s淡化站选零件。按用户要求，每槽只能选表中一项。无特殊需求时用基础件。" % location,
		"可选槽 instrument、brace 不需要就填 none。filter_pressure 必须搭配 pump_twin 或 pump_triplex。",
		"通量由最小值决定。只填写槽位与选中的零件 ID。",
		"表内数字顺序为 木料/金属/重量kg/通量L/检修增量L。- 表示无独立通量。",
	])
	for slot: String in choices:
		var parts := PackedStringArray()
		for part_id: String in choices[slot]:
			if part_id == SKIP_PART:
				continue
			var part: Dictionary = Catalog.PARTS[part_id]
			parts.append("%s %s %d/%d/%d/%s/%d" % [
				part_id, part["name"], part["wood"], part["metal"], part["kg"], str(part.get("flow", "-")), part.get("service", 0),
			])
		lines.append("%s: %s" % [slot, " | ".join(parts)])
	return "\n".join(lines)


func _response_format(choices: Dictionary) -> Dictionary:
	var properties := {}
	for slot: String in choices:
		properties[slot] = {"type": "string", "enum": choices[slot]}
	return {
		"type": "json_schema",
		"json_schema": {
			"name": "blueprint_suggestion",
			"strict": true,
			"schema": {
				"type": "object",
				"additionalProperties": false,
				"required": properties.keys(),
				"properties": properties,
			},
		},
	}


func cancel() -> void:
	if _active_request == null:
		return
	var request := _active_request
	_active_request = null
	request.cancel_request()
	request.queue_free()


func _on_request_completed(
	result: int, status_code: int, _headers: PackedStringArray, body: PackedByteArray,
	request: HTTPRequest, mount_mode: String, requested_choices: Dictionary
) -> void:
	if _active_request != request:
		return
	_active_request = null
	request.queue_free()
	if result == HTTPRequest.RESULT_TIMEOUT:
		suggestion_failed.emit("本地模型回应超时。可重试或继续手动装配。")
		return
	if result != HTTPRequest.RESULT_SUCCESS or status_code != 200:
		suggestion_failed.emit("无法取得本地模型回应。请确认本机模型服务已启动。")
		return
	var proposal := _read_proposal(body.get_string_from_utf8(), mount_mode, requested_choices)
	if proposal.is_empty():
		suggestion_failed.emit("本地模型的零件建议未通过检查。可重试或继续手动装配。")
		return
	var parts: Array[String] = []
	parts.assign(proposal["parts"])
	suggestion_ready.emit(parts, proposal["explanation"])


func _read_proposal(response_text: String, mount_mode: String = "floating", requested_choices: Dictionary = {}) -> Dictionary:
	var response: Variant = _parse_json(response_text)
	if not response is Dictionary:
		return {}
	var choices: Variant = response.get("choices")
	if not choices is Array or choices.is_empty() or not choices[0] is Dictionary:
		return {}
	var message: Variant = choices[0].get("message")
	if not message is Dictionary:
		return {}
	var content: Variant = message.get("content")
	if not content is String:
		return {}
	var proposal: Variant = _parse_json(content)
	if not proposal is Dictionary:
		return {}
	var options := _slot_options(mount_mode) if requested_choices.is_empty() else requested_choices
	if proposal.size() != options.size():
		return {}
	var parts: Array[String] = []
	for slot: String in options:
		var part: Variant = proposal.get(slot)
		if not part is String or part not in options[slot]:
			return {}
		if part != SKIP_PART:
			parts.append(part)
	if StationProject.validated_suggestion(parts, mount_mode).is_empty():
		return {}
	var names := PackedStringArray()
	for part_id in parts:
		names.append(Catalog.PARTS[part_id]["name"])
	return {"parts": parts, "explanation": "、".join(names)}


func _parse_json(content: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(content) != OK:
		return null
	return parser.data
