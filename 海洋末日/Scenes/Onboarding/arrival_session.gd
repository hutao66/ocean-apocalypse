extends Node

const Intro := preload("res://Scenes/Onboarding/arrival_intro.gd")
const Guide := preload("res://Scenes/Onboarding/arrival_guide.gd")
const LESSONS: Array[String] = ["look", "salvage"]

var _game
var _guide: CanvasLayer
var _stage := 0
var _progress := {}
var _active := false
var _status := "idle"
var _intro: CanvasLayer


func bind(game) -> void:
	_game = game
	_guide = Guide.new()
	add_child(_guide)
	_guide.skipped.connect(_skip_guide)
	bind_voyage()


func bind_voyage() -> void:
	_game.simulation.expedition.resources_returned.connect(_cargo_returned)


func open_cinematic() -> void:
	_game._set_speed(0)
	_game.set_process_input(false)
	_game.set_process_unhandled_input(false)
	_game._hud.hide()
	_game._hud._notification_box.hide()
	_intro = Intro.new()
	add_child(_intro)
	_intro.finished.connect(_finish_intro)
	_intro.play(_game._camera, _game._camera.global_transform, _game._camera.size)


func _finish_intro() -> void:
	_game._hud.show()
	_game._set_speed(1)
	_game.set_process_input(true)
	_game.set_process_unhandled_input(true)
	start()
	_intro.queue_free()


func start() -> void:
	_stage = 0
	_active = true
	_status = "active"
	_refresh()


func _skip_guide() -> void:
	_active = false
	if _status == "complete":
		_game._harbour.command("routes")
	else:
		_status = "skipped"


func blocks_world(point: Vector2) -> bool:
	return _guide.blocks_world(point)


func record(action: String) -> void:
	_progress[action] = true
	if _active:
		_refresh()


func _cargo_returned(_item: String, quantity: int) -> void:
	if quantity > 0:
		record("voyage")


func update() -> void:
	if not _active:
		return
	var sim = _game.simulation
	if sim.freshwater_total >= 3 and sim.brine_water + sim.brine_transferred > 0:
		_progress["water"] = true
	_refresh()


func snapshot() -> Dictionary:
	return {"status": _status, "stage": _stage, "progress": _progress.duplicate()}


func restore(data: Variant) -> void:
	_active = false
	_status = "idle"
	_stage = 0
	_progress.clear()
	_guide.hide()
	if not data is Dictionary:
		return
	var saved_status: String = str(data.get("status", "idle"))
	if saved_status not in ["idle", "active", "complete", "skipped"]:
		return
	_status = saved_status
	var saved_stage: Variant = data.get("stage", 0)
	if saved_stage is int or saved_stage is float:
		_stage = clampi(int(saved_stage), 0, LESSONS.size())
	if data.get("progress") is Dictionary:
		for action in ["pan", "zoom", "look", "salvage", "water", "deck", "voyage"]:
			if data["progress"].get(action, false) == true:
				_progress[action] = true
	_active = saved_status == "active"
	if _active:
		_refresh()


func _refresh() -> void:
	if _progress.has("pan") and _progress.has("zoom"):
		_progress["look"] = true
	while _stage < LESSONS.size() and _progress.has(LESSONS[_stage]):
		_stage += 1
	if _stage == LESSONS.size():
		_active = false
		_status = "complete"
		_guide.show_finished()
		return
	if _game._harbour.local_expedition_visible() or _game._harbour.companion_gallery.visible or _game._hud.warehouse.visible:
		_guide.hide()
		return

	var sim = _game.simulation
	var touch: bool = _game._mobile_controls()
	var title := ""
	var instruction := ""
	var target_point := Vector3.INF
	match LESSONS[_stage]:
		"look":
			title = "看看你的浮台"
			instruction = "单指拖动海面，再双指捏合缩放。" if touch else "按住鼠标拖动海面，再滚动滚轮缩放。"
			if _progress.has("pan"):
				instruction = "用双指捏合或拉开，缩放浮台。" if touch else "滚动鼠标滚轮，缩放浮台。"
			elif _progress.has("zoom"):
				instruction = "单指拖动海面，平移镜头。" if touch else "按住鼠标拖动海面，平移镜头。"
		"salvage":
			title = "捞回第一件物资"
			instruction = "轻触漂浮木料、木箱或金属桶，将它收进仓储。" if touch else "左键点击漂浮木料、木箱或金属桶，将它收进仓储。"
			var closest := INF
			for id: int in _game._debris_nodes:
				if sim.is_debris_claimed(id):
					continue
				var model: Node3D = _game._debris_nodes[id]
				var point := model.position + Vector3.UP * 0.22
				if _visible_target(point):
					var distance := point.distance_squared_to(_game._camera_target)
					if distance < closest:
						target_point = point
						closest = distance
	_guide.present(_stage + 1, LESSONS.size(), title, instruction)
	var visible_target := target_point.is_finite() and _visible_target(target_point)
	_guide.set_target(_game._camera.unproject_position(target_point) if visible_target else Vector2.ZERO, visible_target)


func _visible_target(point: Vector3) -> bool:
	if _game._camera.is_position_behind(point):
		return false
	var projected: Vector2 = _game._camera.unproject_position(point)
	return _game.get_viewport().get_visible_rect().grow(-22).has_point(projected) and not _game._hud.blocks_world(projected)
