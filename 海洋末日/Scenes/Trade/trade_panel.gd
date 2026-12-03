extends PanelContainer

signal closed

const UI := preload("res://Scenes/Interface/ship_ui.gd")
const Trade := preload("res://Simulation/Trade/trade_simulation.gd")
const FAMILY := "stores"

var _trade: Trade
var _has_port: Callable
var _inventory: Callable
var _take: Callable
var _put: Callable
var _wallet: Label
var _headline: Label
var _status: Label
var _modes: HBoxContainer
var _content: VBoxContainer
var _mode := "encounter"
var _market := "salt"
var _item := "freshwater"
var _amount := 1
var _structure_key := ""
var _live: Array[Callable] = []


func _ready() -> void:
	theme = UI.main_theme()
	add_theme_stylebox_override("panel", UI.plaque(FAMILY, 15, 12))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	_headline = UI.label("海上交易", 26, UI.IVORY, true)
	_headline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_headline)
	var close := _button(header, "收起", "close", close_market)
	close.custom_minimum_size.y = 44.0
	_wallet = UI.label("", 13, UI.CREAM)
	body.add_child(_wallet)
	_modes = HBoxContainer.new()
	body.add_child(_modes)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	body.add_child(scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	_status = UI.label("", 13, UI.WARNING)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_status)
	get_viewport().size_changed.connect(fit_viewport)
	fit_viewport.call_deferred()
	hide()


func open(trade: Trade, has_trade_port: Callable, inventory: Callable, take: Callable, put: Callable, market_id := "") -> void:
	if _trade != trade:
		if _trade != null:
			_trade.changed.disconnect(_refresh)
		_trade = trade
		_trade.changed.connect(_refresh)
	_has_port = has_trade_port
	_inventory = inventory
	_take = take
	_put = put
	_structure_key = ""
	if Trade.MARKETS.has(market_id):
		_market = market_id
	_mode = "market" if _has_port.call() else "encounter"
	show()
	_refresh()


func close_market() -> void:
	hide()
	closed.emit()


func fit_viewport() -> void:
	var usable := get_viewport_rect().size
	var width := minf(670.0, usable.x - 20.0)
	var top := 11.0 if usable.y < 650.0 else 100.0
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2((usable.x - width) * 0.5, top)
	size = Vector2(width, minf(600.0, usable.y - top - 13.0))


func _refresh() -> void:
	if not visible or _trade == null:
		return
	var port: bool = _has_port.call()
	if not port:
		_mode = "encounter"
	_headline.text = "贸易港" if port else "海上遇商"
	_wallet.text = "结算额度 %d    ·    港口声誉 %d" % [_trade.credit, _trade.reputation]
	_wallet.visible = port
	_status.text = _trade.notice
	_status.visible = not _status.text.is_empty()
	var key := "%s/%s/%s/%s/%s" % [port, _mode, _trade.encounter_id, _trade.contract.get("deadline"), _trade.contract.get("accepted")]
	if _structure_key != key:
		_structure_key = key
		_clear(_modes)
		_clear(_content)
		_live.clear()
		_modes.visible = port
		if port:
			_button(_modes, "现货", "storage", _select_mode.bind("market"), _mode == "market")
			_button(_modes, "合同", "chart", _select_mode.bind("contract"), _mode == "contract")
			_button(_modes, "遇商", "partner", _select_mode.bind("encounter"), _mode == "encounter")
		match _mode:
			"market":
				_build_market()
			"contract":
				_build_contract()
			_:
				_build_encounter()
	for updater: Callable in _live:
		updater.call()


func _select_mode(mode: String) -> void:
	_mode = mode
	_refresh()


func _build_encounter() -> void:
	var offer := _trade.encounter()
	if offer.is_empty():
		_label("附近没有商船。", 19)
		var remaining := _label("", 14)
		_live.append(func(): remaining.text = "预计 %s 后出现下一次遇商机会。" % _time_left(_trade.next_encounter))
	else:
		_label(offer["name"], 21)
		var ask: String = offer["ask"]
		var give: String = offer["give"]
		var cost: int = offer["ask_amount"]
		var reward: int = offer["give_amount"]
		_label("交出 %d 份%s，换取 %d 份%s。" % [cost, Trade.ITEMS[ask]["name"], reward, Trade.ITEMS[give]["name"]], 15)
		var reading := _label("", 14)
		var trade := _button(_content, "以物易物", "crate", func(): _trade.barter(_inventory, _take, _put), true)
		_live.append(func():
			var aboard: int = _inventory.call(ask)
			reading.text = "船仓 %d 份%s · 商船剩 %d 单 · %s后离开" % [aboard, Trade.ITEMS[ask]["name"], _trade.encounter_left, _time_left(_trade.encounter_until)]
			trade.disabled = aboard < cost or _trade.encounter_left <= 0
		)
	if not _has_port.call():
		_label("建成贸易港后可查看定期船队的现货和合同。", 13, UI.MINT)


func _build_market() -> void:
	var market := _selector("供货方", Trade.MARKETS, _market)
	market.item_selected.connect(func(_index):
		_market = str(market.get_selected_metadata())
		_refresh()
	)
	var focus := _label("", 13, UI.MINT)
	var items := _selector("货品", Trade.ITEMS, _item)
	items.item_selected.connect(func(_index):
		_item = str(items.get_selected_metadata())
		_refresh()
	)
	var stock := _label("", 14)
	var count := _label("", 15)
	var quantity := HFlowContainer.new()
	quantity.add_theme_constant_override("h_separation", 6)
	_content.add_child(quantity)
	for amount: int in [1, 3, 6, 12]:
		_button(quantity, "%d 份" % amount, "crate", _select_amount.bind(amount))
	var transactions := HFlowContainer.new()
	transactions.add_theme_constant_override("h_separation", 7)
	_content.add_child(transactions)
	var buy := _button(transactions, "买入", "load", Callable(), true)
	var sell := _button(transactions, "交售", "arrow", Callable())
	buy.pressed.connect(_exchange.bind(true, buy))
	sell.pressed.connect(_exchange.bind(false, sell))
	_live.append(func():
		focus.text = Trade.MARKETS[_market]["focus"]
		stock.text = "对方现货 %d    ·    船仓 %d" % [_trade.market_stock[_market][_item], _inventory.call(_item)]
		count.text = "数量 %d 份 · 买一份 %s / 售一份 %s" % [_amount, _unit_price(true), _unit_price(false)]
		var buy_price := _trade.quote(_market, _item, _amount, true)
		var sell_price := _trade.quote(_market, _item, _amount, false)
		buy.text = "买入 · %d" % buy_price if buy_price >= 0 else "买入 · 货源不足"
		sell.text = "交售 · %d" % sell_price if sell_price >= 0 else "交售 · 对方已满"
		buy.set_meta("quote", buy_price)
		sell.set_meta("quote", sell_price)
		buy.disabled = buy_price < 0 or _trade.credit < buy_price
		sell.disabled = sell_price < 0 or _inventory.call(_item) < _amount
	)


func _build_contract() -> void:
	var item: String = _trade.contract["item"]
	_label(Trade.MARKETS[_trade.contract["market"]]["name"] + " · 到港委托", 19)
	var reading := _label("", 15)
	var timing := _label("", 13, UI.MINT)
	var deliver := _button(_content, "交付现有货物", "crate", _deliver, true)
	var accept := _button(_content, "承接合同", "chart", func(): _trade.accept_contract(_has_port.call()), true)
	_live.append(func():
		var current := _trade.contract
		var aboard: int = _inventory.call(item)
		reading.text = "%s  %d / %d 份已交 · 每份结算 %d" % [Trade.ITEMS[item]["name"], current["delivered"], current["amount"], current["payout"]]
		timing.text = "剩余 %s · 船仓 %d 份" % [_time_left(current["deadline"]), aboard]
		deliver.visible = current["accepted"]
		deliver.disabled = aboard <= 0
		accept.visible = not current["accepted"]
		accept.text = "承接合同 · 押金 %d" % _trade.contract_deposit()
		accept.disabled = _trade.credit < _trade.contract_deposit()
	)


func _time_left(until: int) -> String:
	var minutes := maxi(0, ceili(float(until - _trade.tick) / 10.0))
	if minutes < 60:
		return "%d 分钟" % minutes
	return "%d 小时 %02d 分" % [floori(minutes / 60.0), minutes % 60]


func _unit_price(buying: bool) -> String:
	var quoted := _trade.quote(_market, _item, 1, buying)
	return str(quoted) if quoted >= 0 else "—"


func _select_amount(amount: int) -> void:
	_amount = amount
	_refresh()


func _exchange(buying: bool, source: Button) -> void:
	var quote: int = source.get_meta("quote", -1)
	_trade.exchange(_has_port.call(), _market, _item, _amount, buying, quote, _inventory, _take, _put)


func _deliver() -> void:
	var item: String = _trade.contract["item"]
	var quantity := mini(_trade.contract["amount"] - _trade.contract["delivered"], _inventory.call(item))
	_trade.deliver_contract(_has_port.call(), quantity, _inventory, _take)


func _button(parent: Container, caption: String, icon: String, action: Callable, featured := false) -> Button:
	var button := UI.button(caption, false, featured, FAMILY)
	UI.label_button(button, icon)
	button.custom_minimum_size.y = 44.0
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func _selector(caption: String, choices: Dictionary, selected: String) -> OptionButton:
	var row := HBoxContainer.new()
	_content.add_child(row)
	row.add_child(UI.label(caption, 14, UI.CREAM))
	var dropdown := OptionButton.new()
	dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dropdown.custom_minimum_size.y = 44.0
	UI.skin_button(dropdown, false, false, FAMILY)
	for id: String in choices:
		dropdown.add_icon_item(UI.icon("crate"), choices[id]["name"])
		dropdown.set_item_metadata(dropdown.item_count - 1, id)
		if id == selected:
			dropdown.select(dropdown.item_count - 1)
	row.add_child(dropdown)
	return dropdown


func _label(caption: String, points: int, color := UI.IVORY) -> Label:
	var label := UI.label(caption, points, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)
	return label


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
