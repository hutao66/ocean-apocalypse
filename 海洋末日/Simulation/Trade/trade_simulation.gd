extends RefCounted

signal changed

const HOUR := 600
const INDUSTRY_ITEMS := ["freshwater", "shore_grit", "silica", "limestone"]
const ITEMS := {
	"freshwater": {"name": "工艺淡水", "price": 6, "stock": 14},
	"shore_grit": {"name": "混合砂砾", "price": 4, "stock": 18},
	"silica": {"name": "石英砂", "price": 7, "stock": 14},
	"limestone": {"name": "石灰石颗粒", "price": 7, "stock": 16},
	"cartridge": {"name": "滤芯", "price": 14, "stock": 8},
	"glass": {"name": "玻璃坯", "price": 12, "stock": 8},
	"gasket": {"name": "密封垫", "price": 15, "stock": 6},
	"rope": {"name": "船用绳索", "price": 10, "stock": 9},
}
const MARKETS := {
	"salt": {"name": "盐埠交换驳", "focus": "滤芯 · 密封垫 · 绳索", "surplus": ["cartridge", "gasket", "rope"], "demand": ["freshwater", "silica"]},
	"grit": {"name": "白砾港供货驳", "focus": "砂砾 · 石英砂 · 石灰石", "surplus": ["shore_grit", "silica", "limestone"], "demand": ["cartridge", "glass"]},
}
const ENCOUNTERS := [
	{"name": "修帆小艇", "give": "rope", "give_amount": 1, "ask": "freshwater", "ask_amount": 3},
	{"name": "白砾采砂舟", "give": "silica", "give_amount": 2, "ask": "freshwater", "ask_amount": 2},
	{"name": "盐埠滤材驳", "give": "cartridge", "give_amount": 1, "ask": "shore_grit", "ask_amount": 3},
	{"name": "玻璃灯工驳", "give": "glass", "give_amount": 1, "ask": "silica", "ask_amount": 2},
]
const CONTRACTS := [
	{"market": "salt", "item": "freshwater", "amount": 6, "payout": 8},
	{"market": "grit", "item": "cartridge", "amount": 3, "payout": 22},
	{"market": "salt", "item": "silica", "amount": 9, "payout": 12},
	{"market": "grit", "item": "glass", "amount": 5, "payout": 18},
]
const STARTING_CREDIT := 42
const MAX_CREDIT := 1_000_000_000
const STOCK_LIMIT := 80
const MAX_ORDER := 12
const CONTRACT_HOURS := 16
const ENCOUNTER_DURATION := 3 * HOUR

var credit := STARTING_CREDIT
var reputation := 0
var event_totals: Dictionary = {}
var tick := 0
var market_stock: Dictionary = {}
var contract: Dictionary = {}
var notice := ""
var next_encounter := HOUR
var encounter_id := -1
var encounter_until := 0
var encounter_left := 0
var _encounter_seed := randi_range(1, 1_000_000_000)
var _encounter_number := 0
var _contract_number := 0
var _busy := false


func _init() -> void:
	for market: String in MARKETS:
		market_stock[market] = {}
		for item: String in ITEMS:
			market_stock[market][item] = _target(market, item)
	_publish_contract()


func step(world_tick: int) -> void:
	if world_tick <= tick:
		return
	var hours := _hour(world_tick) - _hour(tick)
	tick = world_tick
	var updated := false
	if hours > 0:
		for market: String in MARKETS:
			for item: String in ITEMS:
				var target := _target(market, item)
				var in_stock: int = market_stock[market][item]
				market_stock[market][item] = int(move_toward(in_stock, target, hours))
		updated = true
	if encounter_id >= 0 and tick >= encounter_until:
		encounter_id = -1
		encounter_left = 0
		next_encounter = tick + (3 + _merchant_roll("wait", 6)) * HOUR
		updated = true
	if encounter_id < 0 and tick >= next_encounter:
		encounter_id = _merchant_roll("offer", ENCOUNTERS.size())
		_encounter_number += 1
		encounter_until = tick + ENCOUNTER_DURATION
		encounter_left = 2
		updated = true
	if tick >= int(contract["deadline"]):
		if contract["accepted"]:
			reputation = maxi(-5, reputation - 1)
			notice = "合同到期。已交货款保留，未交部分的押金扣除，港口声誉下降。"
		_publish_contract()
		updated = true
	if updated:
		changed.emit()


func encounter() -> Dictionary:
	return ENCOUNTERS[encounter_id] if encounter_id >= 0 else {}


func _merchant_roll(key: String, count: int) -> int:
	return posmod(hash("%s-%d-%d" % [key, _encounter_seed, _encounter_number]), count)


func barter(inventory: Callable, take: Callable, put: Callable) -> bool:
	var offer := encounter()
	if _busy or offer.is_empty() or encounter_left <= 0:
		return _fail("这艘船已离开或没有剩余货物。")
	var want: String = offer["ask"]
	var give: String = offer["give"]
	var cost: int = offer["ask_amount"]
	var quantity: int = offer["give_amount"]
	if inventory.call(want) < cost:
		return _fail("船仓没有足够的%s。" % ITEMS[want]["name"])
	_busy = true
	if not put.call(give, quantity):
		_busy = false
		return _fail("船仓没有足够空间。")
	if not take.call(want, cost):
		take.call(give, quantity)
		_busy = false
		return _fail("要交换的货物已经变动。")
	encounter_left -= 1
	_busy = false
	_record_event("barter")
	return _succeed("已用 %d 份%s换取 %d 份%s。" % [cost, ITEMS[want]["name"], quantity, ITEMS[give]["name"]])


func quote(market: String, item: String, amount: int, buying: bool) -> int:
	if not MARKETS.has(market) or not ITEMS.has(item) or amount < 1 or amount > MAX_ORDER:
		return -1
	var stock: int = market_stock[market][item]
	if (buying and amount > stock) or (not buying and stock + amount > STOCK_LIMIT):
		return -1
	var total := 0
	for index in range(amount):
		var level := stock - index if buying else stock + index + 1
		var ratio := float(level) / float(_target(market, item))
		var factor := clampf(1.5 - 0.5 * ratio, 0.72, 1.65)
		var region := 0.94 if item in MARKETS[market]["surplus"] else (1.07 if item in MARKETS[market]["demand"] else 1.0)
		var base := float(ITEMS[item]["price"]) * factor * region
		total += ceili(base * 1.18 + 1.0) if buying else maxi(1, floori(base * 0.84 - 1.0))
	return total


func exchange(port: bool, market: String, item: String, amount: int, buying: bool, quoted: int, inventory: Callable, take: Callable, put: Callable) -> bool:
	if _busy or not port:
		return _fail("需要建成贸易港才能进行现货交易。")
	var price := quote(market, item, amount, buying)
	if price < 0 or price != quoted:
		return _fail("本次报价已变动，请检查可用数量和最新价格。")
	if buying and credit < price:
		return _fail("结算额度不足。")
	if not buying and (inventory.call(item) < amount or credit > MAX_CREDIT - price):
		return _fail("船仓货物或可用结算空间不足。")
	_busy = true
	var transferred: bool = put.call(item, amount) if buying else take.call(item, amount)
	_busy = false
	if not transferred:
		return _fail("船仓无法完成转运，成交未记账。")
	var delta := 1 if buying else -1
	credit -= delta * price
	market_stock[market][item] -= delta * amount
	_record_event("%s_%s" % ["buy" if buying else "sell", market])
	return _succeed("已%s %d 份%s，结算 %d。" % ["购入" if buying else "交售", amount, ITEMS[item]["name"], price])


func contract_deposit() -> int:
	return clampi(7 - reputation, 2, 14)


func accept_contract(port: bool) -> bool:
	if _busy or not port or contract["accepted"] or tick >= contract["deadline"]:
		return _fail("合同当前无法承接。请核对港口和期限。")
	var deposit := contract_deposit()
	if credit < deposit:
		return _fail("额度不足，无法缴纳合同押金。")
	credit -= deposit
	contract["deposit"] = deposit
	contract["accepted"] = true
	return _succeed("已承接合同，押金 %d。可以分批交付。" % deposit)


func deliver_contract(port: bool, quantity: int, inventory: Callable, take: Callable) -> bool:
	if _busy or not port or not contract["accepted"] or tick >= contract["deadline"]:
		return _fail("此合同当前不能交付。")
	var item: String = contract["item"]
	var needed: int = int(contract["amount"]) - int(contract["delivered"])
	if quantity < 1 or quantity > needed:
		return _fail("请检查剩余委托量和船仓库存。")
	var payment: int = quantity * int(contract["payout"])
	var complete := quantity == needed
	var returned: int = int(contract["deposit"]) if complete else 0
	var market: String = contract["market"]
	if int(market_stock[market][item]) + quantity > STOCK_LIMIT:
		return _fail("对方货仓已满，请择日分批交付。")
	if inventory.call(item) < quantity or credit > MAX_CREDIT - payment - returned:
		return _fail("请检查剩余委托量、船仓库存和结算空间。")
	_busy = true
	var transferred: bool = take.call(item, quantity)
	_busy = false
	if not transferred:
		return _fail("船仓货物已经变动。")
	contract["delivered"] += quantity
	credit += payment + returned
	market_stock[market][item] += quantity
	if complete:
		reputation = mini(20, reputation + 1)
		_record_event("contracts")
		_publish_contract()
		return _succeed("合同完成。入账 %d，退回押金 %d，港口声誉上升。" % [payment, returned])
	_record_event("partial_delivery")
	return _succeed("已交付 %d 份%s，入账 %d。" % [quantity, ITEMS[item]["name"], payment])


func _record_event(key: String) -> void:
	event_totals[key] = mini(int(event_totals.get(key, 0)) + 1, 2_000_000_000)


func _publish_contract() -> void:
	contract = CONTRACTS[_contract_number % CONTRACTS.size()].duplicate()
	_contract_number += 1
	contract.merge({"deadline": tick + CONTRACT_HOURS * HOUR, "accepted": false, "deposit": 0, "delivered": 0})


func _target(market: String, item: String) -> int:
	var size: int = ITEMS[item]["stock"]
	return size + 6 if item in MARKETS[market]["surplus"] else (size - 4 if item in MARKETS[market]["demand"] else size)


func _hour(at: int) -> int:
	@warning_ignore("integer_division")
	var hour := at / HOUR
	return hour


func _fail(message: String) -> bool:
	notice = message
	changed.emit()
	return false


func _succeed(message: String) -> bool:
	notice = message
	changed.emit()
	return true


func snapshot() -> Dictionary:
	return {
		"version": 1, "credit": credit, "reputation": reputation, "tick": tick, "events": event_totals.duplicate(),
		"market_stock": market_stock.duplicate(true), "contract": contract.duplicate(),
		"next_encounter": next_encounter, "encounter_id": encounter_id, "encounter_until": encounter_until,
		"encounter_left": encounter_left, "encounter_seed": _encounter_seed, "encounter_number": _encounter_number, "contract_number": _contract_number,
	}


func restore(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if data.get("version") != 1 or not _count(data.get("credit"), 0, MAX_CREDIT) or not _count(data.get("reputation"), -5, 20):
		return false
	for key: String in ["tick", "next_encounter", "encounter_until", "encounter_number", "contract_number"]:
		if not _count(data.get(key), 0, 2_000_000_000):
			return false
	if not _count(data.get("encounter_id"), -1, ENCOUNTERS.size() - 1) or not _count(data.get("encounter_left"), 0, 2):
		return false
	if not _count(data.get("encounter_seed", 1), 1, 1_000_000_000):
		return false
	if int(data["contract_number"]) == 0 or not _valid_contract(data["contract_number"], data.get("contract"), data["tick"]):
		return false
	var stock: Variant = data.get("market_stock")
	if not stock is Dictionary:
		return false
	var events: Variant = data.get("events", {})
	if not events is Dictionary:
		return false
	var allowed := ["barter", "contracts", "partial_delivery"]
	for market: String in MARKETS:
		allowed.append("buy_" + market)
		allowed.append("sell_" + market)
	var loaded_events := {}
	for event: Variant in events:
		if event not in allowed or not _count(events[event], 1, 2_000_000_000):
			return false
		loaded_events[event] = int(events[event])
	var normalized := {}
	for market: String in MARKETS:
		if not stock.get(market) is Dictionary:
			return false
		normalized[market] = {}
		for item: String in ITEMS:
			if not _count(stock[market].get(item), 0, STOCK_LIMIT):
				return false
			normalized[market][item] = int(stock[market][item])
	credit = int(data["credit"])
	reputation = int(data["reputation"])
	event_totals = loaded_events
	tick = int(data["tick"])
	market_stock = normalized
	contract = data["contract"].duplicate()
	for key: String in ["deadline", "deposit", "delivered", "amount", "payout"]:
		contract[key] = int(contract[key])
	next_encounter = int(data["next_encounter"])
	encounter_id = int(data["encounter_id"])
	encounter_until = int(data["encounter_until"])
	encounter_left = int(data["encounter_left"])
	_encounter_seed = int(data.get("encounter_seed", 1))
	_encounter_number = int(data["encounter_number"])
	_contract_number = int(data["contract_number"])
	notice = ""
	return true


func _valid_contract(serial: int, saved: Variant, now: int) -> bool:
	if not saved is Dictionary or not saved.get("accepted") is bool:
		return false
	var expected: Dictionary = CONTRACTS[(serial - 1) % CONTRACTS.size()]
	for key: String in expected:
		if saved.get(key) != expected[key]:
			return false
	if not _count(saved.get("deadline"), now + 1, now + CONTRACT_HOURS * HOUR):
		return false
	if saved["accepted"]:
		return _count(saved.get("deposit"), 2, 14) and _count(saved.get("delivered"), 0, int(expected["amount"]) - 1)
	return saved.get("deposit") == 0 and saved.get("delivered") == 0


func _count(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and float(value) == floorf(float(value))
