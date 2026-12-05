class_name ShopAccount
extends RefCounted

signal changed
signal save_requested

const LEGACY_FIXED_WAGE := 3500
const STARTING_BALANCE := 500
const LAST_CAMPAIGN_SHIFT := 5


static func campaign_length() -> int:
	return StoryData.max_shift()
const LEGACY_STARTING_BALANCE := 12500
const DELIVERY_MINUTES := 15
const LIMIT := 99
const LOCAL_PORTIONS := 3
const LOCAL_SUPPLIES := {"coffee": ["machine", "beans"], "water": ["cooler", "jug"]}
const _PRODUCTS_RU := {
	"food": {
		"name": "Сэндвич с индейкой", "price": 225, "group": "supplies",
		"unit": "1 сэндвич", "description": "Сытный перекус, когда до конца смены ещё далеко.",
	},
	"water": {
		"name": "Питьевая вода", "price": 75, "group": "supplies",
		"unit": "1 бутылка · 500 мл", "description": "Вода на долгую ночную смену.",
	},
	"coffee": {
		"name": "Крепкий кофе", "price": 150, "group": "supplies",
		"unit": "1 стакан · 300 мл", "description": "Горячий чёрный кофе. Помогает быстро взбодриться.",
	},
	"beans": {
		"name": "Пачка зёрен", "price": 225, "group": "refills",
		"unit": "3 чашки", "description": "Для кофемашины. Доставим к началу следующей смены.",
	},
	"jug": {
		"name": "Бутыль для кулера", "price": 150, "group": "refills",
		"unit": "3 порции", "description": "Для кулера. Доставим к началу следующей смены.",
	},
	"camera": {
		"name": "Улучшенная камера", "price": 2600, "group": "equipment",
		"description": "Улучшает видимость в темноте на выбранном канале.",
		"unit": "Дополнительные расходники не нужны.",
		"targets": {
			"camera_01": "Камера 01 · Главный вход",
			"camera_02": "Камера 02 · Коридор",
			"camera_03": "Камера 03 · Служебная лестница",
		},
	},
	"lock": {
		"name": "Усиленный замок", "price": 1800, "group": "equipment",
		"description": "Заменяет штатный замок на выбранной двери.", "unit": "Крепёж входит в комплект.",
		"targets": {"street": "Наружная дверь · Вход с улицы", "office": "Внутренняя дверь · Диспетчерская"},
	},
	"cooler": {
		"name": "Кулер для питьевой воды", "price": 4200, "group": "equipment",
		"description": "До трёх порций воды за смену прямо в диспетчерской.",
		"unit": "Первая бутыль в шкафчике. Сменные бутыли доставят к следующей смене.",
	},
	"machine": {
		"name": "Кофемашина", "price": 5500, "group": "equipment",
		"description": "До трёх чашек за смену без курьера и ручного налива.",
		"unit": "Первая пачка в шкафчике. Новые зёрна доставят к следующей смене.",
	},
	"generator": {
		"name": "Резервный генератор", "price": 3200, "group": "equipment",
		"description": "При отключении света питает одну выбранную систему.", "unit": "Сокращает время перезапуска основного генератора.",
		"targets": {"cameras": "Видеонаблюдение", "doors": "Управление дверями", "terminal": "Диспетчерский терминал"},
	},
}
static var PRODUCTS: Dictionary:
	get:
		return L10n.data(&"shop_account.PRODUCTS", _PRODUCTS_RU)
const _STATUS_LABELS_RU := {
	"placed": "Оформлен", "transit": "В пути", "arrived": "У входа", "received": "Получен",
	"delayed": "Задерживается", "waiting": "Ожидает установки", "installed": "Установлено",
	"returned": "Возвращён",
}
static var STATUS_LABELS: Dictionary:
	get:
		return L10n.data(&"shop_account.STATUS_LABELS", _STATUS_LABELS_RU)
var balance := STARTING_BALANCE
var inventory := {"food": 1, "water": 2, "coffee": 1, "beans": 0, "jug": 0}
var local_used := {"coffee": 0, "water": 0}
var local_loaded := {"coffee": 0, "water": 0}
var orders: Array[Dictionary] = []
var cart: Dictionary[String, Dictionary] = {}
var shift := 0
var paid_shift := 0
var next_number := 1
## Supply orders the last shift never collected: returned to the shop and refunded when the next shift starts.
var unclaimed_returns: Array[int] = []


func snapshot() -> Dictionary:
	return {
		"balance": balance, "starting_balance": STARTING_BALANCE,
		"inventory": inventory.duplicate(), "local_used": local_used.duplicate(), "local_loaded": local_loaded.duplicate(),
		"orders": orders.duplicate(true), "cart": cart.duplicate(true),
		"shift": shift, "paid_shift": paid_shift, "next_number": next_number,
	}


func restore(data: Variant) -> void:
	if not data is Dictionary or data.is_empty():
		return
	balance = maxi(0, int(data.get("balance", balance)))
	shift = maxi(0, int(data.get("shift", 0)))
	paid_shift = clampi(int(data.get("paid_shift", 0)), 0, shift)
	next_number = maxi(1, int(data.get("next_number", 1)))
	cart.clear()
	for line: Dictionary in data.get("cart", {}).values():
		var target: String = line.get("target", "")
		cart[cart_key(line.id, target)] = {"id": line.id, "quantity": line.quantity, "target": target}
	var saved_inventory: Variant = data.get("inventory")
	if saved_inventory is Dictionary:
		for id in inventory:
			inventory[id] = maxi(0, int(saved_inventory.get(id, inventory[id])))
	var saved_usage: Dictionary = data.get("local_used", {})
	var saved_load: Dictionary = data.get("local_loaded", {})
	for id in local_used:
		local_used[id] = clampi(int(saved_usage.get(id, 0)), 0, LOCAL_PORTIONS)
		local_loaded[id] = clampi(int(saved_load.get(id, 0)), 0, LOCAL_PORTIONS)
	var saved_orders: Variant = data.get("orders")
	if saved_orders is Array:
		for entry in saved_orders:
			if entry is Dictionary and entry.get("lines") is Array and STATUS_LABELS.has(entry.get("status")):
				orders.append(entry.duplicate(true))
				next_number = maxi(next_number, int(entry.number) + 1)
	if not data.has("local_loaded"):
		for id in LOCAL_SUPPLIES:
			var setup: Array = LOCAL_SUPPLIES[id]
			if equipment_status(setup[0]) == "installed" and inventory[setup[1]] == 0:
				inventory[setup[1]] = LOCAL_PORTIONS
	if not data.has("starting_balance"):
		_migrate_legacy_balance()


func _migrate_legacy_balance() -> void:
	var gross := balance
	for order in orders:
		gross += maxi(0, int(order.get("total", 0)))
	# Older accounts received a fixed wage for every finished shift.
	if gross >= LEGACY_STARTING_BALANCE and (gross - LEGACY_STARTING_BALANCE) % LEGACY_FIXED_WAGE == 0:
		if paid_shift == 0:
			balance = STARTING_BALANCE
		else:
			balance = maxi(0, balance - LEGACY_STARTING_BALANCE + STARTING_BALANCE)


func start_shift() -> void:
	shift += 1
	unclaimed_returns.clear()
	cart.clear()
	for id in local_used:
		local_used[id] = 0
	for order in orders:
		if order.group == "refills" and order.status == "waiting" and order.delivery_shift <= shift:
			for line: Dictionary in order.lines:
				inventory[line.id] += int(line.quantity) * LOCAL_PORTIONS
			order.status = "received"
		elif order.group == "equipment" and order.status == "waiting":
			_install_equipment(order)
		elif order.group == "supplies" and order.status not in ["received", "returned"]:
			# Couriers do not wait through the day: the shop takes the box back and refunds it, so
			# nobody knocks at the start of the next night with an order the dispatcher has forgotten.
			order.status = "returned"
			order.unclaimed = true
			balance += int(order.total)
			unclaimed_returns.append(int(order.number))
	_update(true)


## The notice about uncollected orders, shown once at the start of the next shift.
func unclaimed_notice() -> Dictionary:
	if unclaimed_returns.is_empty():
		return {}
	var numbers := PackedStringArray()
	var refund := 0
	for number in unclaimed_returns:
		numbers.append(order_caption(number))
		refund += int(order_by_number(number).get("total", 0))
	unclaimed_returns.clear()
	var title := L10n.t("Заказ вернули в магазин") if numbers.size() == 1 else L10n.t("Заказы вернули в магазин")
	var detail := L10n.t("%s не забрали до конца смены. Курьер увёз его обратно, %s вернулись на счёт.") if numbers.size() == 1 \
		else L10n.t("%s не забрали до конца смены. Курьер увёз их обратно, %s вернулись на счёт.")
	return {"title": title, "detail": detail % [", ".join(numbers), money(refund)]}


func _install_equipment(order: Dictionary) -> void:
	order.status = "installed"
	for line: Dictionary in order.lines:
		match line.id:
			"machine": inventory.beans += LOCAL_PORTIONS
			"cooler": inventory.jug += LOCAL_PORTIONS


func finish_shift(earned: int) -> void:
	if shift > paid_shift:
		paid_shift = shift
		balance += maxi(0, earned)
		_update(true)


func money(cents: int) -> String:
	var absolute := absi(cents)
	return "%s$%d.%02d" % ["−" if cents < 0 else "", absolute / 100, absolute % 100]


func order_caption(number: int) -> String:
	return L10n.t("Заказ № %03d") % number


func time_label(minute: int) -> String:
	return "%02d:%02d AM" % [12 if minute < 60 else minute / 60, minute % 60]


func time_window(order: Dictionary) -> String:
	if order.group == "refills":
		return L10n.t("Получен") if order.status == "received" else L10n.t("К началу смены %d") % order.delivery_shift
	if order.group == "equipment":
		return L10n.t("Уже установлено") if order.status == "installed" else L10n.t("Между сменами")
	var estimate: int = order.get("quoted_arrival", order.arrival)
	return "%s – %s" % [time_label(estimate), time_label(mini(estimate + 15, DispatchSession.SHIFT_END))]


static func cart_key(id: String, target: String = "") -> String:
	return "camera/" + target if id == "camera" else id


func equipment_purchase(id: String, target: String = "") -> Dictionary:
	for order in orders:
		if order.group == "equipment":
			for line: Dictionary in order.lines:
				if line.id == id and (target.is_empty() or line.target == target):
					return {"status": order.status, "target": line.target}
	return {}


func equipment_status(id: String, target: String = "") -> String:
	return equipment_purchase(id, target).get("status", "")


func order_by_number(number: int) -> Dictionary:
	for order in orders:
		if order.number == number:
			return order
	return {}


func add(id: String, quantity: int, target: String = "") -> bool:
	if not PRODUCTS.has(id) or quantity < 1:
		return false
	var item: Dictionary = PRODUCTS[id]
	if item.group == "refills" and shift >= LAST_CAMPAIGN_SHIFT:
		return false
	if item.group == "equipment":
		var targets: Dictionary = item.get("targets", {})
		if not targets.is_empty() and not targets.has(target):
			return false
		var key := cart_key(id, target)
		if cart.has(key) or not equipment_status(id, target if id == "camera" else "").is_empty():
			return false
		cart[key] = {"id": id, "quantity": 1, "target": target}
	else:
		var previous: Dictionary = cart.get(id, {})
		cart[id] = {"id": id, "quantity": mini(LIMIT, int(previous.get("quantity", 0)) + quantity), "target": ""}
	changed.emit()
	return true


func change_quantity(id: String, step: int) -> void:
	if cart.has(id) and PRODUCTS[cart[id].id].group != "equipment":
		cart[id].quantity = clampi(cart[id].quantity + step, 1, LIMIT)
		changed.emit()


func remove(id: String) -> void:
	if cart.erase(id):
		changed.emit()


func total() -> int:
	var amount := 0
	for line in cart.values():
		amount += int(PRODUCTS[line.id].price) * int(line.quantity)
	return amount


func checkout_problem(minute: int) -> String:
	if cart.is_empty():
		return L10n.t("Корзина пуста.")
	if minute >= DispatchSession.SHIFT_END and shift >= LAST_CAMPAIGN_SHIFT:
		return L10n.t("Смена завершена.")
	if total() > balance:
		return L10n.t("Не хватает %s.") % money(total() - balance)
	for line in cart.values():
		if PRODUCTS[line.id].group == "supplies" and minute + DELIVERY_MINUTES >= DispatchSession.SHIFT_END:
			return L10n.t("Доставка на эту смену закрыта. Уберите из корзины еду, кофе и питьевую воду.")
		if PRODUCTS[line.id].group == "refills" and shift >= LAST_CAMPAIGN_SHIFT:
			return L10n.t("Доставка к следующей смене недоступна. Уберите из корзины зёрна и бутыли.")
	return ""


func checkout(minute: int) -> Array[int]:
	var numbers: Array[int] = []
	if not checkout_problem(minute).is_empty():
		return numbers
	balance -= total()
	for group in ["supplies", "refills", "equipment"]:
		var lines: Array[Dictionary] = []
		var sum := 0
		for line in cart.values():
			if PRODUCTS[line.id].group == group:
				lines.append(line.duplicate())
				sum += int(PRODUCTS[line.id].price) * int(line.quantity)
		if lines.is_empty():
			continue
		var order := _place_order(group, lines, sum, minute)
		numbers.append(order.number)
		if group == "equipment" and shift >= 2 and minute < DispatchSession.SHIFT_END:
			_install_equipment(order)
	cart.clear()
	_update(true)
	return numbers


func _place_order(group: String, lines: Array[Dictionary], total_price: int, minute: int) -> Dictionary:
	var order := {
		"number": next_number, "group": group, "lines": lines, "total": total_price,
		"status": "placed" if group == "supplies" else "waiting",
		"placed": minute, "ordered_shift": shift, "delivery_shift": shift + int(group == "refills"),
		"departure": minute + 5, "arrival": minute + DELIVERY_MINUTES,
	}
	next_number += 1
	orders.push_front(order)
	return order


func install_for_developer(id: String, target: String, minute: int) -> void:
	var existing := equipment_purchase(id, target if id == "camera" else "")
	if existing.get("target") == target and existing.status == "installed":
		return
	for index in range(orders.size() - 1, -1, -1):
		var order := orders[index]
		if order.group != "equipment":
			continue
		var lines: Array = order.lines
		for line: Dictionary in lines.duplicate():
			if line.id == id and (id != "camera" or line.target == target):
				lines.erase(line)
		if lines.is_empty():
			orders.remove_at(index)
	var lines: Array[Dictionary] = [{"id": id, "quantity": 1, "target": target}]
	_install_equipment(_place_order("equipment", lines, 0, minute))
	_update(false)


func developer_delivery(minute: int) -> void:
	var lines: Array[Dictionary] = [
		{"id": "coffee", "quantity": 1, "target": ""},
		{"id": "water", "quantity": 2, "target": ""},
		{"id": "food", "quantity": 1, "target": ""},
	]
	var order := _place_order("supplies", lines, 0, minute)
	order.arrival = minute
	order.departure = minute
	update_deliveries(minute, true)


func update_deliveries(minute: int, one_at_a_time: bool = false) -> void:
	var updated := false
	var entrance_occupied := one_at_a_time and not entrance_order().is_empty()
	for index in range(orders.size() - 1, -1, -1):
		var order := orders[index]
		if order.group != "supplies" or order.delivery_shift != shift:
			continue
		if order.status not in ["placed", "transit", "delayed"]:
			continue
		var next: String = order.status
		if minute >= order.arrival and not entrance_occupied:
			next = "arrived"
			entrance_occupied = one_at_a_time
		elif order.status == "placed" and minute >= order.departure:
			next = "transit"
		if next != order.status:
			order.status = next
			updated = true
	if updated:
		_update(true)


func delay_delivery(number: int, minutes: int, current_minute: int) -> bool:
	var order := order_by_number(number)
	if order.is_empty() or minutes <= 0 or order.delivery_shift != shift 		or order.status not in ["placed", "transit", "delayed"]:
		return false
	order.arrival = maxi(int(order.arrival), current_minute) + minutes
	order.status = "delayed"
	_update(true)
	return true


func entrance_order() -> Dictionary:
	for index in range(orders.size() - 1, -1, -1):
		var order := orders[index]
		if order.status == "arrived":
			return order
	return {}


func requeue_entrance_order(number: int, next_minute: int) -> void:
	var order := order_by_number(number)
	if order.get("status") == "arrived" and order.delivery_shift == shift:
		order.quoted_arrival = order.get("quoted_arrival", order.arrival)
		order.arrival = next_minute
		order.status = "delayed"
		_update(true)


func collect_order(number: int) -> bool:
	var order := order_by_number(number)
	if order.is_empty() or order.status != "arrived":
		return false
	for line: Dictionary in order.lines:
		inventory[line.id] += line.quantity
	order.status = "received"
	_update(true)
	return true


func send_delivery_away(number: int, minute: int) -> bool:
	var order := order_by_number(number)
	if order.is_empty() or order.status != "arrived":
		return false
	order.attempts = int(order.get("attempts", 0)) + 1
	if order.attempts >= 2 or minute + 30 >= DispatchSession.SHIFT_END:
		order.status = "returned"
		balance += int(order.total)
	else:
		order.status = "delayed"
		order.arrival = minute + 30
	_update(true)
	return true


func consume(id: String) -> bool:
	if int(inventory.get(id, 0)) <= 0:
		return false
	inventory[id] -= 1
	_update(true)
	return true


func local_available(id: String) -> int:
	var setup: Array = LOCAL_SUPPLIES[id]
	if equipment_status(setup[0]) != "installed":
		return 0
	return mini(int(local_loaded[id]), LOCAL_PORTIONS - int(local_used[id]))


func spare_refills(id: String) -> int:
	return ceili(float(inventory[LOCAL_SUPPLIES[id][1]]) / LOCAL_PORTIONS)


func can_refill_local(id: String) -> bool:
	var setup: Array = LOCAL_SUPPLIES[id]
	return equipment_status(setup[0]) == "installed" and local_loaded[id] == 0 and inventory[setup[1]] > 0


func refill_local(id: String) -> bool:
	if not can_refill_local(id):
		return false
	var stock: String = LOCAL_SUPPLIES[id][1]
	var amount := mini(LOCAL_PORTIONS, int(inventory[stock]))
	inventory[stock] -= amount
	local_loaded[id] = amount
	_update(true)
	return true


func consume_local(id: String) -> bool:
	if local_available(id) <= 0:
		return false
	local_loaded[id] -= 1
	local_used[id] += 1
	_update(true)
	return true


func _update(save: bool) -> void:
	if save:
		save_requested.emit()
	changed.emit()
