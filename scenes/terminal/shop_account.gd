class_name ShopAccount
extends RefCounted

signal changed
signal save_requested

const LEGACY_FIXED_WAGE := 3500
const STARTING_BALANCE := 500
const LAST_CAMPAIGN_SHIFT := 4
const LEGACY_STARTING_BALANCE := 12500
const DELIVERY_MINUTES := 15
const LIMIT := 99
const LOCAL_PORTIONS := 3
const LOCAL_SUPPLIES := {"coffee": ["machine", "beans"], "water": ["cooler", "jug"]}
const PRODUCTS := {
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
		"name": "Кулер для питьевой воды", "price": 6400, "group": "equipment",
		"description": "До трёх порций воды за смену прямо в диспетчерской.", "unit": "Сменные бутыли продаются в расходниках.",
	},
	"machine": {
		"name": "Кофемашина", "price": 8900, "group": "equipment",
		"description": "До трёх чашек за смену без курьера и ручного налива.",
		"unit": "Пачки зёрен продаются в расходниках.",
	},
	"generator": {
		"name": "Резервный генератор", "price": 3200, "group": "equipment",
		"description": "При отключении света питает одну выбранную систему.", "unit": "Сокращает время перезапуска основного генератора.",
		"targets": {"cameras": "Видеонаблюдение", "doors": "Управление дверями", "terminal": "Диспетчерский терминал"},
	},
}
const STATUS_LABELS := {
	"placed": "Оформлен", "transit": "В пути", "arrived": "У входа", "received": "Получен",
	"delayed": "Задерживается", "waiting": "Ожидает установки", "installed": "Установлено",
	"returned": "Возвращён",
}

var balance := STARTING_BALANCE
var inventory := {"food": 1, "water": 2, "coffee": 1, "beans": 0, "jug": 0}
var local_used := {"coffee": 0, "water": 0}
var orders: Array[Dictionary] = []
var cart: Dictionary[String, Dictionary] = {}
var shift := 0
var paid_shift := 0
var next_number := 1


func snapshot() -> Dictionary:
	return {
		"balance": balance, "starting_balance": STARTING_BALANCE,
		"inventory": inventory.duplicate(), "local_used": local_used.duplicate(),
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
	cart.assign(data.get("cart", {}))
	var saved_inventory: Variant = data.get("inventory")
	if saved_inventory is Dictionary:
		for id in inventory:
			inventory[id] = maxi(0, int(saved_inventory.get(id, inventory[id])))
	var saved_usage: Dictionary = data.get("local_used", {})
	for id in local_used:
		local_used[id] = clampi(int(saved_usage.get(id, 0)), 0, LOCAL_PORTIONS)
	var saved_orders: Variant = data.get("orders")
	if saved_orders is Array:
		for entry in saved_orders:
			if entry is Dictionary and entry.get("lines") is Array and STATUS_LABELS.has(entry.get("status")):
				orders.append(entry.duplicate(true))
				next_number = maxi(next_number, int(entry.number) + 1)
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
	cart.clear()
	for id in local_used:
		local_used[id] = 0
	for order in orders:
		if order.group == "refills" and order.status == "waiting" and order.delivery_shift <= shift:
			for line: Dictionary in order.lines:
				inventory[line.id] += int(line.quantity) * LOCAL_PORTIONS
			order.status = "received"
		elif order.group == "equipment" and order.status == "waiting":
			order.status = "installed"
		elif order.group == "supplies" and order.status not in ["received", "returned"]:
			order.status = "placed"
			order.delivery_shift = shift
			order.arrival = DELIVERY_MINUTES
			order.departure = 5
	_update(true)


func finish_shift(earned: int) -> void:
	if shift > paid_shift:
		paid_shift = shift
		balance += maxi(0, earned)
		_update(true)


func money(cents: int) -> String:
	var absolute := absi(cents)
	return "%s$%d.%02d" % ["−" if cents < 0 else "", absolute / 100, absolute % 100]


func order_caption(number: int) -> String:
	return "Заказ № %03d" % number


func time_label(minute: int) -> String:
	return "%02d:%02d AM" % [12 if minute < 60 else minute / 60, minute % 60]


func time_window(order: Dictionary) -> String:
	if order.group == "refills":
		return "Получен" if order.status == "received" else "К началу смены %d" % order.delivery_shift
	if order.group == "equipment":
		return "Уже установлено" if order.status == "installed" else "Между сменами"
	return "%s – %s" % [time_label(order.arrival), time_label(mini(order.arrival + 15, DispatchSession.SHIFT_END))]


func equipment_purchase(id: String) -> Dictionary:
	for order in orders:
		if order.group == "equipment":
			for line: Dictionary in order.lines:
				if line.id == id:
					return {"status": order.status, "target": line.target}
	return {}


func equipment_status(id: String) -> String:
	return equipment_purchase(id).get("status", "")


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
		if cart.has(id) or not equipment_status(id).is_empty():
			return false
		var targets: Dictionary = item.get("targets", {})
		if not targets.is_empty() and not targets.has(target):
			return false
		cart[id] = {"id": id, "quantity": 1, "target": target}
	else:
		var previous: Dictionary = cart.get(id, {})
		cart[id] = {"id": id, "quantity": mini(LIMIT, int(previous.get("quantity", 0)) + quantity), "target": ""}
	changed.emit()
	return true


func change_quantity(id: String, step: int) -> void:
	if cart.has(id) and PRODUCTS[id].group != "equipment":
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
		return "Корзина пуста."
	if minute >= DispatchSession.SHIFT_END and shift >= LAST_CAMPAIGN_SHIFT:
		return "Смена завершена."
	if total() > balance:
		return "Не хватает %s." % money(total() - balance)
	for id in cart:
		if PRODUCTS[id].group == "supplies" and minute + DELIVERY_MINUTES >= DispatchSession.SHIFT_END:
			return "Доставка на эту смену закрыта. Уберите из корзины еду, кофе и питьевую воду."
		if PRODUCTS[id].group == "refills" and shift >= LAST_CAMPAIGN_SHIFT:
			return "Доставка к следующей смене недоступна. Уберите из корзины зёрна и бутыли."
	return ""


func checkout(minute: int) -> Array[int]:
	var numbers: Array[int] = []
	if not checkout_problem(minute).is_empty():
		return numbers
	balance -= total()
	for group in ["supplies", "refills", "equipment"]:
		var lines: Array[Dictionary] = []
		var sum := 0
		for id in cart:
			if PRODUCTS[id].group == group:
				lines.append(cart[id].duplicate())
				sum += int(PRODUCTS[id].price) * int(cart[id].quantity)
		if lines.is_empty():
			continue
		var number := next_number
		next_number += 1
		numbers.append(number)
		var status := "placed"
		if group == "equipment":
			status = "installed" if shift >= 2 and minute < DispatchSession.SHIFT_END else "waiting"
		elif group == "refills":
			status = "waiting"
		orders.push_front({
			"number": number, "group": group, "lines": lines, "total": sum,
			"status": status,
			"placed": minute, "ordered_shift": shift, "delivery_shift": shift + int(group == "refills"),
			"departure": minute + 5, "arrival": minute + DELIVERY_MINUTES,
		})
	cart.clear()
	_update(true)
	return numbers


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
	return mini(int(inventory[setup[1]]), LOCAL_PORTIONS - int(local_used[id]))


func consume_local(id: String) -> bool:
	if local_available(id) <= 0:
		return false
	inventory[LOCAL_SUPPLIES[id][1]] -= 1
	local_used[id] += 1
	_update(true)
	return true


func _update(save: bool) -> void:
	if save:
		save_requested.emit()
	changed.emit()
