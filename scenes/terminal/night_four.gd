class_name NightFour
extends NightThree

signal final_message_due
signal intercom_changed

const FIRST_REQUEST := 48
const FINAL_MESSAGE_MINUTE := 342
const DITCH := "n4-ditch"
const DITCH_MINUTE := 258
const DELIVERY_WAIT_MINUTES := 44
const ENTRANCE_GRACE_MINUTES := 8

const _REQUESTS_RU := [
	{"id": "n4-entrance", "minute": FIRST_REQUEST, "name": "Джулия Кент", "avatar": "feminine", "address": "cedar-43",
		"street": "Сидар-стрит, 43", "unit": "Второй подъезд", "issue": "Нет света у входа",
		"crew": "Electric 01",
		"text": "Сидар-стрит, 43, второй подъезд. Фонарь над дверью погас, а ступеньки обледенели. В самом подъезде свет есть.",
		"done": "Фонарь снова горит. Теперь со двора видно, где начинаются ступеньки."},
	{"id": "n4-hot-water", "minute": 107, "name": "Айрин Уэллс", "avatar": "feminine", "address": "park-31",
		"street": "Парк-авеню, 31", "unit": "Квартира 6", "issue": "Нет горячей воды",
		"crew": "Plumbing 01", "phone": true, "voice": "female",
		"text": "Парк-авеню, 31, шестая квартира. Горячая вода утром ещё была, а теперь из крана идёт только холодная. У соседей снизу то же самое.",
		"done": "Сантехники проверили стояк. Горячая вода снова пошла."},
	{"id": "n4-water-meter", "minute": 163, "name": "Роберт Грин", "avatar": "masculine", "address": "mill-17",
		"street": "Милл-стрит, 17", "unit": "Подвал", "issue": "Вода поднимается в подвале",
		"crew": "Plumbing 01", "priority": "urgent", "window": 62,
		"text": "У нас на Милл-стрит, 17, течёт перед счётчиком в подвале. Вода уже у ножек стеллажа. Ключ от подвала у меня.",
		"done": "Протечку перекрыли до того, как вода дошла до лестницы.",
		"expiry": "Аварийная служба здания перекрыла воду. Подвал успело затопить."},
	{"id": "n4-flicker", "minute": 179, "name": "Луис Морган", "avatar": "masculine", "address": "grove-29",
		"street": "Гроув-стрит, 29", "unit": "Подъезд", "issue": "Мигает свет в подъезде",
		"crew": "Electric 01",
		"text": "Гроув-стрит, 29. На первом этаже гаснут лампы, хотя в квартирах свет есть. Запаха гари нет.",
		"done": "Электрики нашли неисправность в линии подъезда. Свет больше не гаснет."},
	{"id": DITCH, "minute": DITCH_MINUTE, "name": "Ночной сторож", "avatar": "masculine", "address": "lake-58",
		"street": "Лейк-роуд, 58", "unit": "Поворот за остановкой", "issue": "Фары светят из кювета",
		"phone": true, "police": true, "priority": "urgent", "window": 57,
		"text": "Лейк-роуд, 58, за остановкой. Из кювета светят фары. С дороги машины не видно. Мне спуститься посмотреть?",
		"expiry": "Сторож вызвал патруль напрямую. Ждать бригаду он больше не будет."},
]
static var REQUESTS: Array:
	get:
		return L10n.data(&"night_four.REQUESTS", _REQUESTS_RU)
const _REQUEST_QUESTIONS_RU := {
	"n4-entrance": [
		["Что ещё перестало работать?", "Только наружный фонарь. Домофон и лампы внутри работают.",
			"Передать, какой свет пропал", "Погас наружный фонарь. Домофон и лампы внутри работают.", true],
	],
	"n4-hot-water": [
		["Горячая вода пропала во всём доме?", "Знаю только про наш стояк. У соседки с другой стороны горячая есть.",
			"Передать сведения о стояке", "Горячей воды нет на одном стояке. Холодная есть.", true],
		["Кто встретит бригаду?", "Я спущусь в холл. На мне синий халат."],
	],
	"n4-water-meter": [
		["Где именно течёт?", "Из трубы до счётчика. Я вышел из подвала и закрыл дверь.",
			"Передать место протечки", "Течёт труба до счётчика в подвале. Ключ у жильца.", true],
	],
	"n4-flicker": [
		["В квартирах тоже мигает?", "Нет. У меня работает всё, даже обогреватель.",
			"Передать, где мигает свет", "Лампы гаснут только на первом этаже подъезда.", true],
	],
	DITCH: [
		["Оставайтесь на дороге. Кто-нибудь отзывается?", "Никто. Только одна фара мигает. Вторая всё время горит."],
		["Вы видели, как машина съехала?", "Нет. Я вышел на крыльцо, когда услышал, как кто-то позвал. Имени я не разобрал."],
	],
}
static var REQUEST_QUESTIONS: Dictionary:
	get:
		return L10n.data(&"night_four.REQUEST_QUESTIONS", _REQUEST_QUESTIONS_RU)
const _FOURTH_BRIEF_RU := [
	{"line": "Привет. Если заявки пойдут одновременно, начни с тех, где есть срок.",
		"app": "Dispatch", "label": "Очередь заявок", "steps": [
			{"target": "dispatch/queue", "tip": "У срочных заявок указан срок. Если помощь нужна сразу, разбери их в первую очередь."},
		]},
	{"line": "Курьеров теперь можно проверить через домофон на первой камере. Спроси номер и состав, потом сверь их в магазине. Настоящий заказ там будет со статусом «У входа». Курьеры иногда путаются в мелочах, но не во всём сразу. Дверь запирай, пока кто-то у входа. Утром заберу журнал.",
		"app": "Cameras", "label": "Домофон", "steps": [
			{"target": "camera/0", "tip": "Когда у входа кто-то есть, здесь появится «Домофон». Ответы сверяй в «Моих заказах». Если сомневаешься, вызови патруль."},
		]},
]
static var FOURTH_BRIEF: Array:
	get:
		return L10n.data(&"night_four.FOURTH_BRIEF", _FOURTH_BRIEF_RU)
var _entry_visit: Dictionary = {}


func briefing() -> Array:
	if StoryData.has_override(4):
		return StoryData.briefing_for(4)
	return FOURTH_BRIEF


func first_case_minute() -> int:
	if StoryData.has_override(4):
		var list := StoryData.incidents_for(4)
		return int(list[0].get("minute", FIRST_REQUEST)) if not list.is_empty() else FIRST_REQUEST
	return FIRST_REQUEST


func incidents() -> Array:
	if StoryData.has_override(4):
		return StoryData.incidents_for(4) + carried_cases
	return REQUESTS + carried_cases


func resident_questions(source_id: String) -> Array:
	if StoryData.has_override(4):
		var qs := StoryData.questions_for(4)
		if qs.has(source_id):
			return qs[source_id]
	return REQUEST_QUESTIONS.get(source_id, super.resident_questions(source_id))


func checkpoints() -> Dictionary:
	var points := super.checkpoints()
	points[SCHEDULED_OUTAGE_MINUTE] = L10n.t("Сбой питания")
	points[FINAL_MESSAGE_MINUTE] = L10n.t("Сообщение Мистера Синего Кота")
	return points


func courier_minute() -> int:
	return 218


func knock_minute() -> int:
	# Well after the false courier and the ditch call, so the three scares never stack.
	return 310


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.entry_visit = _entry_visit.duplicate(true)
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	_entry_visit = data.get("entry_visit", {})
	if not data.has("entry_visit") and session.minute >= courier_minute():
		scene_events.false_courier = true


func begin() -> void:
	if _entry_visit.is_empty() and courier_at_door():
		_prepare_entry_visit({}, session.minute)
	if int(_entry_visit.get("order", 0)) > 0:
		_visitor_feed(0, courier_feed_name())
	super.begin()


func can_start_false_delivery(now: int) -> bool:
	return now >= courier_minute() and now < DITCH_MINUTE and not scene_events.has("false_courier") \
		and (shop.entrance_order().is_empty() or now >= courier_minute() + ENTRANCE_GRACE_MINUTES)


func arrival_blocked() -> bool:
	return super.arrival_blocked() or (automatic_story and can_start_false_delivery(session.minute))


func courier_feed_name() -> String:
	return _entry_visit.get("feed", "cam_01_courier")


func courier_wait_minutes() -> int:
	return 48


func courier_try_delay() -> int:
	return 30


func _start_courier(now: int, test_appearance: String = "") -> void:
	scene_events.false_courier = true
	var waiting_order := shop.entrance_order()
	if not waiting_order.is_empty():
		shop.requeue_entrance_order(waiting_order.number, now + 1)
	_prepare_entry_visit({}, now, "impostor" if not test_appearance.is_empty() else "", test_appearance)
	super._start_courier(now)
	intercom_changed.emit()


func _clear_courier() -> void:
	_entry_visit.clear()
	super._clear_courier()
	intercom_changed.emit()


func _scenario_tick(now: int) -> void:
	_update_real_delivery(now)
	super._scenario_tick(now)
	if automatic_story and now >= FINAL_MESSAGE_MINUTE and not scene_events.has("final_message"):
		scene_events.final_message = true
		final_message_due.emit()


func delivery_at_entrance() -> bool:
	return not _entry_visit.is_empty() and not session.is_ended()


func intercom_available() -> bool:
	return delivery_at_entrance() and (not outage or surveillance.emergency_doors)


func intercom_answer(question: String) -> String:
	return str(_entry_visit.get(question, "")) if _entry_visit.get(question + "_asked", false) else ""


func ask_intercom(question: String) -> void:
	if not intercom_available() or question not in ["number", "contents"] or _entry_visit.get(question + "_asked", false):
		return
	_entry_visit[question + "_asked"] = true
	intercom_changed.emit()
	session.changed.emit()


func delivery_visitor_at_entrance() -> bool:
	return delivery_at_entrance()


## The false courier does not leave when told to: only a patrol or his own patience gets rid of him.
func intercom_refused() -> bool:
	return _entry_visit.get("refused", false)


func dismiss_delivery() -> void:
	if not intercom_available():
		return
	if courier_at_door():
		_entry_visit.refused = true
		intercom_changed.emit()
	else:
		_send_real_delivery_away()
	session.changed.emit()


func collect_delivery() -> bool:
	var number := int(_entry_visit.get("order", 0))
	if not delivery_at_entrance() or number <= 0 or surveillance.door_state(0) != SurveillanceSystem.Door.OPEN:
		return false
	if not shop.collect_order(number):
		return false
	_clear_real_delivery()
	return true


func _update_real_delivery(now: int, test_variant: String = "") -> void:
	if courier_at_door() or intruder_in_corridor():
		return
	var order := shop.entrance_order()
	if order.is_empty():
		if int(_entry_visit.get("order", 0)) > 0:
			_clear_real_delivery()
		return
	if _entry_visit.is_empty():
		_prepare_entry_visit(order, now, test_variant)
		_visitor_feed(0, courier_feed_name())
		visitor_changed.emit(0, true)
		session.notice.emit("Cameras", "channel/0", ENTRANCE_KNOCK, ENTRANCE_VISITOR)
		intercom_changed.emit()
	elif now >= int(_entry_visit.until):
		_send_real_delivery_away()


func _send_real_delivery_away() -> void:
	if shop.send_delivery_away(int(_entry_visit.get("order", 0)), session.minute):
		_clear_real_delivery()


func _clear_real_delivery() -> void:
	_entry_visit.clear()
	surveillance.set_feed(0, null)
	visitor_changed.emit(0, false)
	intercom_changed.emit()


func _prepare_entry_visit(order: Dictionary, now: int, test_variant: String = "", test_appearance: String = "") -> void:
	var real := not order.is_empty()
	var actual_number := int(order.get("number", 0))
	var stated_number := actual_number
	var items := PackedStringArray()
	if real:
		var error: int = {"exact": 2, "number": 0, "contents": 1}.get(test_variant, -1)
		if error == -1:
			error = randi_range(0, 7)
		if error == 0:
			stated_number += 1
		for line: Dictionary in order.lines:
			var quantity := int(line.quantity) + int(error == 1 and items.is_empty())
			items.append("%s ×%d" % [ShopAccount.PRODUCTS[line.id].name, quantity])
	elif test_variant == "impostor":
		stated_number = shop.next_number + 1
		items.append("%s ×2" % ShopAccount.PRODUCTS.coffee.name)
	else:
		stated_number = shop.next_number + 1
		var expected_order: Dictionary = {}
		for expected in shop.orders:
			if expected.group == "supplies" and expected.status in ["placed", "transit", "delayed"]:
				expected_order = expected
				break
		if expected_order.is_empty():
			var guessed_item: String = ["coffee", "water", "food"].pick_random()
			items.append("%s ×%d" % [ShopAccount.PRODUCTS[guessed_item].name, randi_range(1, 2)])
		else:
			# He guesses from the courier's route sheet: the number is never right and the contents are off,
			# so he always fails both checks, while a real courier slips on one at most.
			stated_number = int(expected_order.number) + randi_range(1, 2)
			for line: Dictionary in expected_order.lines:
				items.append("%s ×%d" % [ShopAccount.PRODUCTS[line.id].name, int(line.quantity) + int(items.is_empty())])
	var coat := randi_range(0, 2) < (1 if real else 2) if test_variant.is_empty() else test_appearance == "coat"
	_entry_visit = {"order": actual_number, "number": shop.order_caption(stated_number), "contents": ", ".join(items),
		"feed": "cam_01_stranger" if coat else "cam_01_courier", "until": now + DELIVERY_WAIT_MINUTES}


func _dispatch_arrived(action: Dictionary) -> void:
	if action.source_id != DITCH:
		super._dispatch_arrived(action)
		return
	if action.destination != "correct" or outcomes.has(DITCH):
		return
	if action.service == "police":
		outcomes[DITCH] = true
		_finish_police_visit(action, L10n.t("По адресу машины нет. Нашли старое ограждение и отражатель. Сторож говорит, что вы попросили его вернуться к дороге. Он уверен, что с вами уже говорил прошлой зимой."))
		session.settle_case(action.case_id, "resolved")
	else:
		_fail_crew_dispatch(action, L10n.t("Мы не видим машину с дороги. Если там пострадавшие, нужен патруль. Возвращаемся."))
