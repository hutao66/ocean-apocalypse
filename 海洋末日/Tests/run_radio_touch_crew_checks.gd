extends SceneTree

const World := preload("res://Simulation/prototype_simulation.gd")

const GAME := preload("res://Scenes/Main/main.tscn")
const FALLBACK := "（本地模型未回报"
const CREW_SAVE := "res://.godot/crew_worktop_check.json"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(840, 500) if "--touch-ui" in OS.get_cmdline_user_args() else Vector2i(1280, 800)
	var game = GAME.instantiate()
	game.simulation = World.new(true)
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false)
	await _check_deck(game)
	await _check_crew(game)
	await _check_radio(game)
	if failures == 0:
		print("Radio, touch deck and crew delegation checks passed.")
	quit(failures)


func _check_deck(game) -> void:
	var screen := root.get_visible_rect().size
	var origin := Vector2(screen.x * 0.48, screen.y * 0.64)
	var target := origin + Vector2(39, 13)
	_expect(not game._blocks_world(origin), "Touch gesture starts in the exposed world.")
	var starting: Vector3 = game._camera_target
	_touch(0, origin, true)
	_drag(0, target, target - origin)
	_touch(0, target, false)
	await process_frame
	_expect(starting.distance_to(game._camera_target) > 0.1, "A single screen drag pans the deck camera.")
	var size_before: float = game._camera.size
	_touch(0, origin - Vector2(40, 0), true)
	_touch(1, origin + Vector2(40, 0), true)
	_drag(1, origin + Vector2(70, 0), Vector2(30, 0))
	_touch(1, origin + Vector2(70, 0), false)
	_touch(0, origin - Vector2(40, 0), false)
	await process_frame
	_expect(game._camera.size < size_before, "Spreading two fingers zooms the deck camera.")
	game._update_equipment_names()
	var captions := PackedStringArray()
	for tag: Label in game._name_tags.values():
		if tag.visible:
			captions.append(tag.text)
	_expect(captions.has("人力泵") or captions.has("淡水储罐") or captions.has("海水滤芯"), "Gestures reveal existing starter equipment names.")
	game._names_until = 0
	game._update_equipment_names()
	for tag: Label in game._name_tags.values():
		_expect(not tag.visible, "Equipment labels fade away after the gesture timer.")


func _check_crew(game) -> void:
	var harbour = game._harbour
	var data = game.simulation
	harbour.open_medical_station()
	var workstation = harbour._operator
	workstation.select_order("medical_pack")
	await process_frame
	var bandages: int = data.settlement.inventory["bandage"]
	var cloth: int = data.settlement.inventory["cloth"]
	_expect(not workstation._delegate.disabled, "An available resident can be delegated through the worktop.")
	workstation._delegate.pressed.emit()
	_expect(not harbour.crew_order.is_empty(), "Delegating queues the current worktop order.")
	if harbour.crew_order.is_empty():
		return
	var deadline: int = harbour.crew_order["end"]
	_expect(deadline > data.tick and not game._worker_route.is_empty(), "Resident has a walkable route and work time.")
	_expect(data.settlement.inventory["bandage"] == bandages and data.settlement.inventory["cloth"] == cloth, "Assigning work does not yield output or spend materials immediately.")
	_expect(harbour._assign_crew("medical", "medical_pack", 0).contains("值班"), "An already assigned resident rejects a second order.")
	_expect(game._save_game(CREW_SAVE) and game._load_game(CREW_SAVE), "An active work order can be saved and loaded.")
	_expect(harbour.crew_order.get("action") == "medical_pack" and not game._worker_route.is_empty(), "Reload recreates the route for the saved resident order.")
	if FileAccess.file_exists(CREW_SAVE):
		DirAccess.remove_absolute(CREW_SAVE)
	if harbour.crew_order.is_empty():
		return
	data = game.simulation
	deadline = harbour.crew_order["end"]
	data.tick = deadline - 1
	harbour._step_crew_order()
	_expect(not harbour.crew_order.is_empty() and data.settlement.inventory["bandage"] == bandages, "The queued task waits until crew arrives and finishes.")
	data.tick = deadline
	harbour._step_crew_order()
	var after: int = data.settlement.inventory["bandage"]
	_expect(harbour.crew_order.is_empty() and after == bandages + 2 and data.settlement.inventory["cloth"] == cloth - 1, "The resident produces bandages from one unit of cloth.")
	harbour._step_crew_order()
	_expect(data.settlement.inventory["bandage"] == after, "Completing an empty queue cannot duplicate work.")


func _check_radio(game) -> void:
	game._hud.hide_dialogs()
	var navigation: Array[Node] = game._hud._navigation.find_children("*", "Button", true, false)
	navigation = navigation.filter(func(button: Button): return button.visible)
	var entries := navigation.filter(func(button: Button): return button.text == "船上电台")
	_expect(navigation.size() == 7 and entries.size() == 1, "Six bridge controls and one radio entry occupy the left navigation.")
	if entries.size() != 1:
		return
	var entry: Button = entries[0]
	_expect(entry.icon != null and entry.size.y >= 44, "The radio entry has a labelled icon and touch-sized hit area.")
	var radio_position := entry.get_global_rect().get_center()
	_touch(0, radio_position, true)
	_touch(0, radio_position, false)
	await process_frame
	var radio = game._harbour._radio
	_expect(radio.visible and radio._selector.item_count == 6, "Tapping the radio opens all six contacts.")
	var selector_position: Vector2 = radio._selector.get_global_rect().get_center()
	_touch(0, selector_position, true)
	_touch(0, selector_position, false)
	await process_frame
	var contacts: PopupMenu = radio._selector.get_popup()
	_expect(contacts.visible, "The contact list can be opened by touch.")
	var last_contact := Vector2(contacts.position) + Vector2(contacts.size.x * 0.5, contacts.size.y * 11.0 / 12.0)
	_touch(0, last_contact, true)
	_touch(0, last_contact, false)
	await process_frame
	_expect(not contacts.visible and radio._portrait.selected_id == "lin_che", "Tapping the last station connects to the navigator.")
	game._harbour.command("residents:qin_yan")
	_expect(radio.visible and radio._portrait.selected_id == "qin_yan", "The direct contact command opens the requested conversation.")
	var viewport: SubViewport = radio._portrait._viewport
	for index in range(radio.CONTACT_APPEARANCE.size()):
		radio._selector.select(index)
		radio._selector.item_selected.emit(index)
		var id: String = radio.CONTACT_APPEARANCE[index][0]
		_expect(radio._portrait.selected_id == id and radio._trait.text == radio.CONTACT_APPEARANCE[index][1], "The selected contact has their own 3D bust and matching supplies.")
		_expect(radio._portrait._viewport == viewport and radio._portrait._pivot.get_child_count() == 1, "Changing contact reuses the one viewport and clears the old model.")
	radio._selector.select(0)
	radio._selector.item_selected.emit(0)
	var water: int = game.simulation.available_water()
	var electric: int = game.simulation.industry.energy["electric"]
	var docked: bool = game.simulation.construction.has_equipment("trade_port")
	var received := []
	radio._request.request_completed.connect(func(result, code, _headers, _body): received.append([result, code]), CONNECT_ONE_SHOT)
	radio._message.text = "我需要安排明早卸货，你会先核对什么？请用一句中文回答。"
	radio._send.pressed.emit()
	_expect(radio._send.disabled, "Radio enters a waiting state after sending.")
	var until := Time.get_ticks_msec() + 65_000
	while radio._send.disabled and Time.get_ticks_msec() < until:
		await create_timer(0.05).timeout
	await process_frame
	var transcript: String = radio._history.get_parsed_text()
	if "--live-radio" in OS.get_cmdline_user_args():
		_expect(not received.is_empty() and received[0] == [HTTPRequest.RESULT_SUCCESS, 200], "The launched Godot UI reaches real LocalAI at its loopback HTTP endpoint.")
		_expect(not transcript.contains(FALLBACK), "A real LocalAI answer displays as the selected contact.")
	_expect(not radio._send.disabled and transcript.count("夏荷：") >= 2 and transcript.contains("安排明早卸货"), "The player question and contact response both reach the transcript.")
	_expect(game.simulation.available_water() == water and game.simulation.industry.energy["electric"] == electric and game.simulation.construction.has_equipment("trade_port") == docked, "The answer does not mutate simulated stores or facilities.")
	radio._selector.select(1)
	radio._selector.item_selected.emit(1)
	await process_frame
	_expect(not radio._history.get_parsed_text().contains("安排明早卸货"), "Another contact starts with its own transcript.")
	radio._selector.select(0)
	radio._selector.item_selected.emit(0)
	await process_frame
	_expect(radio._history.get_parsed_text() == transcript, "Returning to a contact preserves their session transcript.")
	radio._message.text = "码头收到这份回报吗？"
	radio._send.pressed.emit()
	if radio._send.disabled:
		radio.hide()
		_expect(radio._pending_contact == -1 and not radio._send.disabled, "Closing the radio cancels an incomplete request.")
		game._harbour.command("residents")
		_expect(radio._history.get_parsed_text().contains("已收线"), "The canceled turn remains visible after reopening.")


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(index: int, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)
