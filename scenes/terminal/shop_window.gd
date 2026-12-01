class_name ShopWindow
extends VBoxContainer

signal checkout_requested
signal cameras_requested
signal rendered

const ASSETS := "res://assets/terminal/shop/"
const _TABS_RU := {"supplies": "Расходники", "equipment": "Оборудование", "orders": "Мои заказы"}
static var TABS: Dictionary:
	get:
		return L10n.data(&"shop_window.TABS", _TABS_RU)
const _GROUP_LABELS_RU := {
	"supplies": "Доставка этой ночью", "refills": "К началу следующей смены", "equipment": "Установка между сменами",
}
static var GROUP_LABELS: Dictionary:
	get:
		return L10n.data(&"shop_window.GROUP_LABELS", _GROUP_LABELS_RU)
var account: ShopAccount
var session: DispatchSession
var tab := "supplies"
var selected_product := "coffee"
var selected_order := 0
var quantity := 1
var target := ""
var notice := ""
var _last_problem := ""


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	account.changed.connect(_refresh)
	session.clock_changed.connect(_on_clock_changed)
	_refresh()


func show_order(number: int) -> void:
	selected_order = number
	tab = "orders"
	notice = L10n.t("Заказ оформлен")
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	var previous := get_viewport().gui_get_focus_owner()
	var focus_key: String = ""
	if is_instance_valid(previous) and is_ancestor_of(previous):
		focus_key = previous.get_meta("shop_focus", "")
	TerminalUI.clear(self)
	_last_problem = account.checkout_problem(session.minute)
	_build_header()
	match tab:
		"supplies", "equipment":
			_build_catalog()
		"cart":
			_build_cart()
		"orders":
			_build_orders()
	if not notice.is_empty():
		TerminalUI.status_label(self, notice, "Verified", 13)
	if not focus_key.is_empty():
		for button: Button in find_children("*", "Button", true, false):
			if button.get_meta("shop_focus", "") == focus_key and not button.disabled:
				button.grab_focus()
				break
	rendered.emit()


func _on_clock_changed() -> void:
	if tab == "cart" and account.checkout_problem(session.minute) != _last_problem:
		_refresh()


func _build_header() -> void:
	var row := TerminalUI.row(self, 7)
	for key: String in TABS:
		var button := TerminalUI.button(row, TABS[key], _switch_tab.bind(key), "TabButton", "", 36)
		button.custom_minimum_size.x = 132
		button.set_meta("shop_focus", key)
		button.set_meta("guide_target", "shop/" + key)
		if tab == key:
			TerminalUI.select(button, "tab")
	_spacer(row, true)
	var balance := _panel(row, "well", 5)
	var amounts := TerminalUI.row(balance, 15)
	TerminalUI.label(amounts, L10n.t("Баланс"), 14)
	_money_label(amounts, account.balance, 17)
	var cart := TerminalUI.button(row, L10n.t("Корзина · %d") % account.cart.size(), _switch_tab.bind("cart"), "TabButton",
		"cart", 36)
	cart.set_meta("shop_focus", "cart")
	cart.set_meta("guide_target", "shop/cart")
	if tab == "cart":
		TerminalUI.select(cart, "tab")


func _build_catalog() -> void:
	var split := _split()
	var left := _section(split, TABS[tab], 323)
	var list := TerminalUI.scrolling(left)
	for id: String in ShopAccount.PRODUCTS:
		var item: Dictionary = ShopAccount.PRODUCTS[id]
		if item.group != tab and not (tab == "supplies" and item.group == "refills"):
			continue
		var entry := TerminalUI.button(list, "", _select_product.bind(id), "QueueButton", "", 65)
		entry.set_meta("shop_focus", "product/" + id)
		var caption := "%s · %s" % [item.name, account.money(item.price)]
		var content := TerminalUI.row(TerminalUI.button_content(entry, caption), 8)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_product_icon(content, id)
		var text := TerminalUI.column(content, 1)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name := TerminalUI.label(text, item.name, 15, true)
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var status := "" if id == "camera" else account.equipment_status(id)
		if status.is_empty():
			_money_label(text, item.price, 14)
		else:
			_status(text, status)
		if id == selected_product:
			TerminalUI.select(entry, "queue_row")
	var detail := _section(split, L10n.t("Карточка товара"))
	var item: Dictionary = ShopAccount.PRODUCTS[selected_product]
	var card := TerminalUI.column(_panel(detail, "card", 12), 10)
	var title := TerminalUI.row(card, 10)
	_product_icon(title, selected_product)
	var name := TerminalUI.wrapped(title, item.name, 22, true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_label(title, item.price, 21)
	TerminalUI.muted(card, item.description, 16)
	if tab == "supplies":
		var stock_label := L10n.t("Порций в запасе") if item.group == "refills" else L10n.t("У героя")
		TerminalUI.label(card, "%s · %d" % [stock_label, account.inventory[selected_product]], 15, true)
		TerminalUI.label(card, L10n.t("Упаковка: ") + str(item.unit))
	else:
		TerminalUI.muted(card, item.unit)
		var targets: Dictionary = item.get("targets", {})
		if not targets.is_empty():
			TerminalUI.label(card, L10n.t("Место установки"), 13, true)
			var picker := OptionButton.new()
			picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			picker.custom_minimum_size.y = 34
			picker.fit_to_longest_item = false
			picker.set_meta("guide_target", "shop/install_target")
			card.add_child(picker)
			if selected_product != "camera":
				target = account.cart.get(selected_product, {}).get("target",
					account.equipment_purchase(selected_product).get("target", target))
			if not targets.has(target):
				target = targets.keys()[0]
			for key: String in targets:
				picker.add_item(targets[key])
				picker.set_item_metadata(picker.item_count - 1, key)
				if key == target:
					picker.select(picker.item_count - 1)
			picker.set_meta("shop_focus", "install_target")
			picker.item_selected.connect(func(index: int) -> void:
				target = picker.get_item_metadata(index)
				if selected_product == "camera":
					_refresh()
			)
			picker.disabled = selected_product != "camera" and (account.cart.has(selected_product)
				or not account.equipment_status(selected_product).is_empty())
		if selected_product == "camera":
			_camera_sample(detail)
			if target == "camera_03":
				TerminalUI.muted(detail, L10n.t("Предупреждает о движении на лестнице до стука у входа."))
	_spacer(detail)
	var status := account.equipment_status(selected_product, target if selected_product == "camera" else "")
	var in_cart := account.cart.has(ShopAccount.cart_key(selected_product, target))
	if not status.is_empty():
		_status(detail, status)
	elif tab == "equipment" and in_cart:
		TerminalUI.muted(detail, L10n.t("Уже в корзине. Чтобы изменить место установки, удалите позицию."))
	var actions := TerminalUI.row(detail, 7)
	if tab == "supplies":
		_stepper(actions, quantity, _change_preview_quantity, account.LIMIT, "preview")
	_spacer(actions, true)
	_money_label(actions, int(item.price) * quantity, 18)
	var add := TerminalUI.button(actions, L10n.t("В корзину"), _add, "", "cart", 36)
	TerminalUI.emphasis(add)
	var no_refill_delivery: bool = item.group == "refills" and account.shift >= ShopAccount.LAST_CAMPAIGN_SHIFT
	add.disabled = no_refill_delivery or (session.is_ended() and (account.shift >= ShopAccount.LAST_CAMPAIGN_SHIFT or item.group == "supplies")) \
		or not status.is_empty() or (tab == "equipment" and in_cart)
	if no_refill_delivery:
		TerminalUI.status_label(detail, L10n.t("Доставка к следующей смене недоступна"), "Urgent")
	else:
		TerminalUI.status_label(detail, group_label(item.group, account.shift, session.is_ended()), "Open")


func _build_cart() -> void:
	var split := _split()
	var items := _section(split, L10n.t("Корзина"))
	var list := TerminalUI.scrolling(items)
	if account.cart.is_empty():
		TerminalUI.muted(list, L10n.t("Корзина пуста."))
	for group in GROUP_LABELS:
		var heading_added := false
		for key: String in account.cart:
			var line: Dictionary = account.cart[key]
			var product: Dictionary = ShopAccount.PRODUCTS[line.id]
			if product.group != group:
				continue
			if not heading_added:
				TerminalUI.status_label(list, group_label(group, account.shift, session.is_ended()), "Open", 16)
				heading_added = true
			var item := TerminalUI.column(_panel(list, "cart_row", 7), 4)
			var title := TerminalUI.row(item, 8)
			_product_icon(title, line.id)
			var name := TerminalUI.wrapped(title, product.name, 16, true)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_money_label(title, int(product.price) * int(line.quantity), 16)
			var actions := TerminalUI.row(item, 6)
			if group != "equipment":
				_stepper(actions, line.quantity, _change_cart_quantity.bind(key), account.LIMIT, key)
				_spacer(actions, true)
			else:
				var destination := TerminalUI.muted(actions, _target_name(line))
				destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var remove := TerminalUI.button(actions, L10n.t("Удалить"), account.remove.bind(key), "", "", 29)
			remove.set_meta("shop_focus", "remove/" + key)
	var totals := _section(split, L10n.t("Итого"), 338)
	_build_totals(totals)
	_spacer(totals)
	var checkout := TerminalUI.button(totals, L10n.t("К подтверждению"), _request_checkout, "", "", 40)
	checkout.set_meta("shop_focus", "checkout")
	TerminalUI.emphasis(checkout)
	checkout.disabled = not _last_problem.is_empty()
	TerminalUI.button(totals, L10n.t("К покупкам"), _switch_tab.bind("supplies"), "", "", 36)


func _camera_sample(parent: Node) -> void:
	var comparison := TerminalUI.row(parent, 10)
	var image := TextureRect.new()
	var index := target.get_slice("_", 1).to_int() - 1
	image.texture = load(SurveillanceSystem.FEED_PATH + SurveillanceSystem.CHANNELS[index].feed) as Texture2D
	image.custom_minimum_size = Vector2(160, 85)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var filter := ShaderMaterial.new()
	filter.shader = CameraMonitor.FEED_SHADER
	image.material = filter
	comparison.add_child(image)
	var controls := TerminalUI.column(comparison, 3)
	var toggle := TerminalUI.button(controls, L10n.t("Сравнить изображение"), Callable(), "", "", 30)
	toggle.toggle_mode = true
	var quality := TerminalUI.label(controls, L10n.t("Базовая камера"), 13, true)
	toggle.toggled.connect(func(upgraded: bool) -> void:
		filter.set_shader_parameter("upgraded", upgraded)
		quality.text = L10n.t("Улучшенная камера") if upgraded else L10n.t("Базовая камера")
	)


func _build_totals(parent: Node) -> void:
	_total_row(parent, L10n.t("К оплате"), account.total(), 22, TerminalUI.GREEN)
	_total_row(parent, L10n.t("Текущий баланс"), account.balance, 15, TerminalUI.INK)
	var after := account.balance - account.total()
	_total_row(parent, L10n.t("Баланс после покупки"), after, 17, TerminalUI.RED if after < 0 else TerminalUI.GREEN)
	if not _last_problem.is_empty() and not account.cart.is_empty():
		TerminalUI.status_label(parent, _last_problem, "Urgent", 15)
	elif not account.cart.is_empty():
		TerminalUI.muted(parent, L10n.t("Деньги спишутся при оформлении заказа."))


func _build_orders() -> void:
	var split := _split()
	var left := _section(split, L10n.t("История заказов"), 323)
	var detail := _section(split, L10n.t("Детали заказа"))
	if account.orders.is_empty():
		TerminalUI.muted(left, L10n.t("Заказов пока нет."))
		return
	var list := TerminalUI.scrolling(left)
	if account.order_by_number(selected_order).is_empty():
		selected_order = account.orders[0].number
	for order in account.orders:
		var number: int = order.number
		var entry := TerminalUI.button(list, "", _select_order.bind(number), "QueueButton", "", 70)
		entry.set_meta("shop_focus", "order/%d" % number)
		var status := _order_status_label(order)
		var wrapper := TerminalUI.column(TerminalUI.button_content(entry, "%s · %s" % [account.order_caption(number), status]), 2)
		wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var heading := TerminalUI.row(wrapper)
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name := TerminalUI.label(heading, account.order_caption(number), 15, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_money_label(heading, order.total, 13)
		_status(wrapper, order.status, status)
		TerminalUI.timestamp(wrapper, account.time_window(order))
		if number == selected_order:
			TerminalUI.select(entry, "queue_row")
	var order := account.order_by_number(selected_order)
	_total_row(detail, account.order_caption(order.number), order.total, 21, TerminalUI.GREEN)
	_status(detail, order.status, _order_status_label(order))
	TerminalUI.muted(detail, L10n.t("Смена %d · оформлен в %s") % [order.ordered_shift, account.time_label(order.placed)])
	TerminalUI.muted(detail, account.time_window(order))
	TerminalUI.label(detail, L10n.t("Состав"), 15, true)
	var contents := TerminalUI.scrolling(detail)
	for line: Dictionary in order.lines:
		var row := TerminalUI.row(contents, 8)
		_product_icon(row, line.id)
		var description: String = ShopAccount.PRODUCTS[line.id].name
		var destination := _target_name(line)
		if not destination.is_empty():
			description += " · " + destination
		var name := TerminalUI.wrapped(row, description)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TerminalUI.label(row, "×%d" % line.quantity, 15, true)
	if order.status == "arrived" or (account.shift >= 4 and order.group == "supplies" and order.status in ["placed", "transit", "delayed"]):
		TerminalUI.muted(detail, L10n.t("Сверь номер и состав заказа через домофон.") if account.shift >= 4 else L10n.t("Заказ ждёт у главного входа."))
		var cameras := TerminalUI.button(detail, L10n.t("Открыть камеры"), _open_cameras, "", "camera", 40)
		TerminalUI.emphasis(cameras, TerminalUI.BLUE)


func _split() -> HBoxContainer:
	var row := TerminalUI.row(self, 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return row


func _section(parent: Node, title: String, width: int = 0) -> VBoxContainer:
	var panel := _panel(parent, "panel", 8)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if width > 0:
		panel.custom_minimum_size.x = width
	else:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := TerminalUI.column(panel, 7)
	var heading := TerminalUI.panel(column, "section_header", 6, 4)
	TerminalUI.label(heading, title, 15, true)
	return column


func _panel(parent: Node, texture_name: String, inset: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxTexture.new()
	style.texture = load(ASSETS + "components/" + texture_name + ".png") as Texture2D
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 8)
		style.set_content_margin(side, inset)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _product_icon(parent: Node, id: String) -> void:
	var icon := TextureRect.new()
	icon.texture = load(ASSETS + "icons/" + id + "_24.png") as Texture2D
	icon.custom_minimum_size = Vector2(24, 24)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)


func _order_status_label(order: Dictionary) -> String:
	if account.shift >= 4 and order.group == "supplies" and order.status in ["placed", "transit", "delayed", "arrived"]:
		return "Доставка ожидается"
	return ShopAccount.STATUS_LABELS[order.status]


func _status(parent: Node, key: String, caption: String = "") -> void:
	var accent: String = {
		"placed": "Sent", "transit": "Returning", "arrived": "Verified", "received": "Verified",
		"delayed": "Urgent", "waiting": "Sent", "installed": "Verified", "returned": "Declined",
	}.get(key, "")
	if caption == "Доставка ожидается":
		accent = "Returning"
	TerminalUI.status_label(parent, ShopAccount.STATUS_LABELS[key] if caption.is_empty() else caption, accent)


func _money_label(parent: Node, cents: int, size: int, color: Color = TerminalUI.GREEN) -> Label:
	var label := TerminalUI.label(parent, account.money(cents), size, true)
	label.add_theme_font_override("font", TerminalUI.MONO)
	label.add_theme_color_override("font_color", color)
	return label


func _total_row(parent: Node, caption: String, cents: int, size: int, color: Color) -> void:
	var row := TerminalUI.row(parent, 8)
	var label := TerminalUI.wrapped(row, caption, 15, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_label(row, cents, size, color)


func _stepper(parent: Node, count: int, action: Callable, maximum: int, key: String) -> void:
	var minus := TerminalUI.button(parent, "−", action.bind(-1), "", "", 30)
	minus.tooltip_text = L10n.t("Уменьшить количество")
	minus.set_meta("shop_focus", key + "/minus")
	minus.disabled = count <= 1
	var value := TerminalUI.label(parent, str(count), 14, true)
	value.custom_minimum_size.x = 18
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := TerminalUI.button(parent, "+", action.bind(1), "", "", 30)
	plus.tooltip_text = L10n.t("Увеличить количество")
	plus.set_meta("shop_focus", key + "/plus")
	plus.disabled = count >= maximum


func _spacer(parent: Node, horizontal: bool = false) -> void:
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if horizontal:
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)


func _target_name(line: Dictionary) -> String:
	var targets: Dictionary = ShopAccount.PRODUCTS[line.id].get("targets", {})
	return targets.get(line.target, "")


static func group_label(group: String, shift: int, ended: bool) -> String:
	if group == "equipment" and shift >= 2 and not ended:
		return L10n.t("Установка сразу после покупки")
	return GROUP_LABELS[group]


func _switch_tab(next: String) -> void:
	tab = next
	notice = ""
	var group: String = ShopAccount.PRODUCTS[selected_product].group
	if next in ["supplies", "equipment"] and group != next and not (next == "supplies" and group == "refills"):
		selected_product = "coffee" if next == "supplies" else "camera"
		_select_product(selected_product)
	else:
		_refresh()


func _select_product(id: String) -> void:
	selected_product = id
	quantity = 1
	var targets: Dictionary = ShopAccount.PRODUCTS[id].get("targets", {})
	target = "" if targets.is_empty() else targets.keys()[0]
	if account.cart.has(id):
		target = account.cart[id].target
	notice = ""
	_refresh()


func _select_order(number: int) -> void:
	selected_order = number
	_refresh()


func _change_preview_quantity(step: int) -> void:
	quantity = clampi(quantity + step, 1, account.LIMIT)
	_refresh()


func _change_cart_quantity(step: int, id: String) -> void:
	account.change_quantity(id, step)


func _add() -> void:
	notice = L10n.t("Добавлено в корзину")
	if not account.add(selected_product, quantity, target):
		notice = ""
		_refresh()


func _request_checkout() -> void:
	if account.checkout_problem(session.minute).is_empty():
		checkout_requested.emit()


func _open_cameras() -> void:
	cameras_requested.emit()
