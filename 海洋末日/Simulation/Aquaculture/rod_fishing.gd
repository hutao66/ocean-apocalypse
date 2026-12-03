extends RefCounted

const Catalog = preload("res://Data/Aquaculture/aquaculture_catalog.gd")
const STRIKE_WINDOW := 1.25
const FIGHT_LIMIT := 16.0
const SAFE_LOW := 0.22
const SAFE_HIGH := 0.73

enum Phase { READY, WAITING, BITE, FIGHT, LANDED, LOST }

var target := ""
var phase: Phase = Phase.READY
var tension := 0.0
var progress := 0.0
var time_left := 0.0
var feedback := ""

var _rng := RandomNumberGenerator.new()
var _fight_elapsed := 0.0
var _pull_offset := 0.0
var _slack_duration := 0.0


func setup(target_id: String, seed_value: int) -> bool:
	if not Catalog.FISHING_TARGETS.has(target_id):
		return false
	target = target_id
	_rng.seed = seed_value
	_reset_attempt()
	return true


func primary() -> void:
	match phase:
		Phase.READY:
			phase = Phase.WAITING
			time_left = _rng.randf_range(1.4, 3.1)
			feedback = "浮标已入水，等它下沉再提竿。"
		Phase.WAITING:
			feedback = "还没咬钩。等浮标下沉。"
		Phase.BITE:
			phase = Phase.FIGHT
			tension = 0.39
			time_left = FIGHT_LIMIT
			_pull_offset = _rng.randf_range(0.0, TAU)
			feedback = "已咬钩。按住收线，张力过高时松手。"
		Phase.LOST:
			_reset_attempt()
			primary()


func advance(delta: float, reeling: bool) -> void:
	if delta <= 0.0:
		return
	match phase:
		Phase.WAITING:
			time_left = maxf(0.0, time_left - delta)
			if time_left == 0.0:
				phase = Phase.BITE
				time_left = STRIKE_WINDOW
				feedback = "浮标下沉了。现在提竿！"
		Phase.BITE:
			time_left = maxf(0.0, time_left - delta)
			if time_left == 0.0:
				_lose("错过提竿时机，鱼已脱钩。")
		Phase.FIGHT:
			_advance_fight(delta, reeling)


func _advance_fight(delta: float, reeling: bool) -> void:
	var pull := float(Catalog.FISHING_TARGETS[target]["pull"])
	_fight_elapsed += delta
	time_left = maxf(0.0, time_left - delta)
	var surge := 0.5 + 0.5 * sin(_fight_elapsed * 2.4 + _pull_offset)
	var tension_change := (0.19 + 0.18 * surge) * pull if reeling else -0.35 + 0.10 * surge * pull
	tension = clampf(tension + tension_change * delta, 0.0, 1.0)
	if tension >= 1.0:
		_lose("张力过高，鱼线绷断了。")
		return
	if tension <= 0.08:
		_slack_duration += delta
	else:
		_slack_duration = 0.0
	if _slack_duration >= 0.7:
		_lose("鱼线松弛太久，鱼已脱钩。")
		return
	if reeling and tension <= SAFE_HIGH:
		progress = minf(1.0, progress + delta * 0.37 / pull)
	if progress >= 1.0:
		phase = Phase.LANDED
		feedback = "鱼获已上船。"
		return
	if time_left <= 0.0:
		_lose("鱼游出作业范围，收线后可以再试。")
		return
	if tension > SAFE_HIGH:
		feedback = "张力过高 · 松手放线"
	elif tension < SAFE_LOW:
		feedback = "鱼线变松 · 按住收线"
	else:
		feedback = "张力适中 · 收线并留意鱼的挣扎"


func _reset_attempt() -> void:
	phase = Phase.READY
	tension = 0.0
	progress = 0.0
	time_left = 0.0
	_fight_elapsed = 0.0
	_slack_duration = 0.0
	feedback = "准备好后抛竿。"


func _lose(reason: String) -> void:
	phase = Phase.LOST
	feedback = reason
