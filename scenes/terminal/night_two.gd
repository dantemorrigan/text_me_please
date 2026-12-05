class_name NightTwo
extends NightOne

signal power_changed
signal lock_load_changed
signal visitor_changed(channel: int, present: bool)

const PIZZA := "n2-pizza"
const SUBSTATION := "n2-substation"
const SUBSTATION_CHECK := "n2-substation-check"
const SPARKS := "n2-sparks"
const ROOF := "n2-roof"
const FALSE_CALL := "n2-false"
const _PIZZA_RESCUED_RU := "Эмили жива. Патруль вывел её из квартиры и передал медикам. Мужчина задержан."
static var PIZZA_RESCUED: String:
	get:
		return L10n.data(&"night_two.PIZZA_RESCUED", _PIZZA_RESCUED_RU)
const _PIZZA_LOST_RU := "Сидар-стрит, 18. Наряд выехал после звонка соседей. Эмили Рид погибла. Нам понадобится запись разговора."
static var PIZZA_LOST: String:
	get:
		return L10n.data(&"night_two.PIZZA_LOST", _PIZZA_LOST_RU)
const _SUBSTATION_CLEARED_RU := "Рэй Купер в безопасности. Площадка свободна. Направьте электриков проверить генератор на Бёрч-стрит, 24."
static var SUBSTATION_CLEARED: String:
	get:
		return L10n.data(&"night_two.SUBSTATION_CLEARED", _SUBSTATION_CLEARED_RU)
const _SUBSTATION_TASK_RU := "Проверка генератора после выезда полиции"
static var SUBSTATION_TASK: String:
	get:
		return L10n.data(&"night_two.SUBSTATION_TASK", _SUBSTATION_TASK_RU)
const SERVICE_BONUS := 500
const _LEGACY_SUBSTATION_MESSAGE_RU := "Рэй Купер в безопасности. Проверьте оборудование после инцидента. Для этого обращения направьте электриков."
static var LEGACY_SUBSTATION_MESSAGE: String:
	get:
		return L10n.data(&"night_two.LEGACY_SUBSTATION_MESSAGE", _LEGACY_SUBSTATION_MESSAGE_RU)
const LOAD_MONITOR_MINUTE := 166
const OVERLOAD_GRACE_MINUTES := 9
const SCHEDULED_OUTAGE_MINUTE := 194
const GENERATOR_WARNING_MINUTE := 182
const GENERATOR_RESET_THRESHOLD := 90
const GENERATOR_RELIEF_MINUTES := 18
const GENERATOR_RECOVERY_GRACE := 24
const NORMAL_GENERATOR_LOAD := 38
const LOCK_HEAT_LIMIT := 36
const LOCK_HEAT_WARNING_MARGIN := 14
const LOCK_REINFORCEMENT_BONUS := 12
const LOCK_COOLDOWN_MINUTES := 12
const RECOVERY_BREATHER_MINUTES := 12
const STRANGER_MINUTE := 232
const SLEEPER_MINUTE := 274
const PHOTO_MINUTE := 346
const PIZZA_WINDOW := 86
const VISITOR_DIR := "res://assets/terminal/cameras/feeds/"
const _CASES_RU := [
	{"id": PIZZA, "minute": 48, "name": "Эмили Рид", "avatar": "feminine", "address": "cedar-18",
		"street": "Сидар-стрит, 18", "unit": "Квартира 2Б", "phone": true, "voice": "female",
		"issue": "Странный заказ пиццы", "priority": "urgent", "window": PIZZA_WINDOW, "police": true,
		"text": "Здравствуйте. Мне большую пепперони, пожалуйста. Сидар-стрит, 18, квартира 2Б. И побыстрее, если можно."},
	{"id": ROOF, "minute": 103, "name": "Фрэнк Миллер", "avatar": "masculine", "address": "mill-9",
		"street": "Милл-стрит, 9", "unit": "Верхний этаж", "issue": "Протекает крыша", "priority": "routine", "crew": "Plumbing 01",
		"text": "Милл-стрит, 9. С потолка на лестнице капает. Поставил ведро, но это надолго не поможет, ведь так?"},
	{"id": SUBSTATION, "minute": 145, "name": "Рэй Купер", "avatar": "masculine", "address": "birch-24",
		"street": "Бёрч-стрит, 24", "unit": "Будка за домом", "issue": "Человек в генераторной будке", "police": true,
		"text": "На Бёрч-стрит, 24, за нашим домом мигает свет. Дверь генераторной распахнута. Там женщина. Я заглянул, а она кинулась на меня. Я отошёл к подъезду."},
	{"id": FALSE_CALL, "minute": 202, "name": "Тед Уокер", "avatar": "masculine", "address": "lake-31",
		"street": "Лейк-роуд, 31", "unit": "Квартира 1", "issue": "Запрос доставки алкоголя", "success_resolution": "false_call_declined",
		"text": "Диспетчер? Мне две бутылки виски на Лейк-роуд, 31. Запишите на счёт города. Я тут постоянный клиент."},
	{"id": SPARKS, "minute": 284, "name": "Нора Белл", "avatar": "feminine", "address": "grove-12",
		"street": "Гроув-стрит, 12", "unit": "Тамбур у входа", "voice": "female",
		"issue": "Щиток искрит в тамбуре", "priority": "urgent", "window": 40, "crew": "Electric 01",
		"text": "Гроув-стрит, 12. В тамбуре искрит щиток. Я стою снаружи, в холле ещё кто-то есть. Запах гари уже дошел до улицы.",
		"done": "Искры прекратились. Электрики проверили тамбур. Из холла все вышли.",
		"expiry": "Дежурный здания вывел жильцов и закрыл вход. Аварийный выезд по этой заявке уже не нужен."},
]
static var CASES: Array:
	get:
		return L10n.data(&"night_two.CASES", _CASES_RU)
const _QUESTIONS_RU := {
	SPARKS: [
		["Вы видите дым или огонь?", "Огня нет. Пахнет горелым, искрит только в тамбуре.",
			"Передать обстановку у щитка", "Открытого огня не видно, искрит щиток у входа.", true],
		["Оставайтесь снаружи. Кто ещё в здании?", "Я на улице. Позвонила соседям, они уже выходят через второй вход.",
			"Передать, где жильцы", "Заявительница снаружи, соседи выходят через второй вход."],
	],
	PIZZA: [
		["Вы понимаете, куда позвонили?", "Да. Большую пепперони, пожалуйста. Одну."],
		["Рядом с вами кто-нибудь есть?", "Пицца на двоих, но заказ заберу я."],
		["Вам нужна помощь прямо сейчас?", "А сколько ехать? Если можно, поставьте мой заказ первым. ОЧЕНЬ нужна пицца."],
	],
	SUBSTATION: [
		["Она всё ещё внутри?", "Да. Дверь открыта, но к будке я больше не подхожу."],
		["Кто-нибудь пострадал?", "Я успел отойти. Других рядом не вижу."],
	],
	ROOF: [
		["Откуда капает вода?", "С потолка у выхода на технический этаж. Капает прямо на лестницу.",
			"Передать, откуда течёт вода", "Вода капает с потолка у выхода на технический этаж.", true],
		["Сможете встретить бригаду?", "Я подожду у подъезда. Покажу, где выход на технический этаж.",
			"Передать, где ждёт Фрэнк", "Фрэнк ждёт у подъезда и покажет выход на технический этаж."],
	],
	FALSE_CALL: [
		["У вас авария или кому-то нужна помощь?", "Нет. Я просто хочу виски. Ну так что?"],
	],
}
static var QUESTIONS: Dictionary:
	get:
		return L10n.data(&"night_two.QUESTIONS", _QUESTIONS_RU)
const _TRAINING_RU := [
	{"line": "И снова привет. Сегодня у тебя ещё и линия полиции. Если есть угроза людям, связывайся с ними: укажи адрес и объясни, что происходит.",
		"app": "Police Line", "label": "Линия полиции", "steps": [
			{"target": "police/chat", "tip": "Здесь переписка с дежурным. Он ответит на вопросы и скажет, какие детали нужны."},
			{"target": "police/line", "tip": "Справа звонок дежурному, отправка рапорта и статус последнего запроса."},
		]},
	{"line": "По ночам всякие идиоты бродят и дёргают ручки. Им всё равно, в какую каморку вломиться. Проверяй, кто пришёл, и запирай двери, пока кто-то у входа.",
		"app": "Cameras", "label": "Камеры", "steps": [
			{"target": "camera/0", "tip": "Камера 01 смотрит на наружную дверь.", "action": "select_camera_01"},
			{"target": "camera/lock", "tip": "Нажми «Запереть». Отпирай, когда у входа никого не останется.", "action": "lock_street"},
		]},
	{"line": "Теперь магазин доступен прямо во время смены. Еду, воду и кофе привезёт курьер — встречай его через первую камеру. Оборудование со второй ночи ставится сразу.",
		"app": "Shop", "label": "Магазин", "steps": [
			{"target": "shop/orders", "tip": "«Мои заказы» показывают, что в пути и что уже ждёт у двери. Когда курьер у входа, открой наружную дверь и забери заказ.", "action": "show_orders"},
			{"target": "shop/equipment", "tip": "Открой «Оборудование». Покупка для упражнения не нужна.", "action": "show_equipment"},
			{"target": "shop/install_target", "tip": "У камеры, замка и резервного генератора можно выбрать канал, дверь или систему."},
		]},
	{"line": "Коммутатор и генератор у нас сидят на одной линии. Это старая ошибка проводки, район про неё давно знает и не чинит. Пока заявки висят без бригад, генератор тянет сильнее. Следи за ним в «Мониторинге».",
		"app": "Monitoring", "label": "Мониторинг", "steps": [
			{"target": "desktop/monitoring", "tip": "Значок молнии внизу открывает «Мониторинг». Жёлтый — внимание, красный — пора действовать."},
		]},
	{"line": "На перегруженной линии иногда выбивает питание. От девяноста процентов можно спуститься к генератору и вручную сбросить нагрузку. Если заявок всё ещё много, разбери очередь, пока нагрузка снова не выросла. Когда питание уже выбило, запускай генератор на месте. Резервный генератор держит одну систему, которую ты сам выберешь в магазине.",
		"app": "", "label": "Генератор", "steps": [
			{"target": "desktop/stand", "tip": "Спустись к генератору и попробуй сброс нагрузки и ручной запуск.", "action": "practice_generator"},
		]},
]
static var TRAINING: Array:
	get:
		return L10n.data(&"night_two.TRAINING", _TRAINING_RU)
var johnny_angry := false
var outage := false
var overload_since := -1
var recovery_at := -1
var fallback_at := -1
var stranger_until := -1
var sleeper_until := -1
var sleeper_police_at := -1
var scene_events: Dictionary = {}
var substation_safe := false
var _stranger_breached := false
var _paused_feeds: Array[int] = []
var _active_reserve := ""
var _lock_heat: Array[int] = [0, 0]
var _lock_cool_until: Array[int] = [-1, -1]
var _developer_load := -1
## Cases waiting for a crew on the last tick. An old wiring fault puts the call switchboard, the door locks
## and the generator on one line, so a long queue loads the generator and heats the locks.
var line_waiting := 0


func briefing() -> Array:
	if StoryData.has_override(2):
		return StoryData.briefing_for(2)
	return TRAINING


func incidents() -> Array:
	if StoryData.has_override(2):
		return StoryData.incidents_for(2) + carried_cases
	return CASES + carried_cases


func first_case_minute() -> int:
	if StoryData.has_override(2):
		var list := StoryData.incidents_for(2)
		return int(list[0].get("minute", 48)) if not list.is_empty() else 48
	return 48


func resident_questions(source_id: String) -> Array:
	if StoryData.has_override(2):
		var qs := StoryData.questions_for(2)
		if qs.has(source_id):
			return qs[source_id]
	return QUESTIONS.get(source_id, super.resident_questions(source_id))


func referral_reason(case_id: String) -> String:
	match session.case_by_id(case_id).get("source_id", ""):
		PIZZA:
			return L10n.t("Звонок в аварийную службу с заказом пиццы. Заявительница просит как можно скорее приехать к её квартире.")
		SUBSTATION:
			return L10n.t("Посторонний в работающей генераторной будке. Свидетель сообщает о попытке нападения.")
	return super.referral_reason(case_id)


func incident_reason(case_id: String) -> String:
	if session.case_by_id(case_id).get("source_id") == SUBSTATION_CHECK:
		return L10n.t("Проверка генератора после выезда полиции")
	return super.incident_reason(case_id)


func settle_shift_cases() -> void:
	var check := _record_for(SUBSTATION_CHECK)
	if check.get("status") == "Open":
		session.settle_case(check.id, "missed")
	super.settle_shift_cases()


func _resolve_developer_followups() -> void:
	var ray := _record_for(SUBSTATION)
	if not ray.is_empty() and _record_for(SUBSTATION_CHECK).is_empty():
		substation_safe = true
		_finish_substation_police(ray.id)
	var check := _record_for(SUBSTATION_CHECK)
	if not check.is_empty():
		session.resolve_case_for_developer(check.id, "resolved")


func service_bonus() -> int:
	return SERVICE_BONUS if _record_for(SUBSTATION_CHECK).get("resolution") == "resolved" else 0


func _shift_pay() -> int:
	return super._shift_pay() + service_bonus()


func checkpoints() -> Dictionary:
	return {STRANGER_MINUTE: L10n.t("Стук в наружную дверь"), SCHEDULED_OUTAGE_MINUTE: L10n.t("Сбой питания"),
		SLEEPER_MINUTE: L10n.t("Человек в коридоре"), PHOTO_MINUTE: L10n.t("Личное вложение")}


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.merge({"johnny_angry": johnny_angry, "outage": outage, "recovery_at": recovery_at, "fallback_at": fallback_at,
		"overload_since": overload_since,
		"stranger_until": stranger_until, "sleeper_until": sleeper_until,
		"sleeper_police_at": sleeper_police_at, "scene_events": scene_events,
		"lock_heat": _lock_heat.duplicate(), "lock_cool_until": _lock_cool_until.duplicate(),
		"substation_safe": substation_safe, "stranger_breached": _stranger_breached,
		"paused_feeds": _paused_feeds, "active_reserve": _active_reserve})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	johnny_angry = data.get("johnny_angry", false)
	outage = data.get("outage", false)
	overload_since = data.get("overload_since", -1)
	recovery_at = data.get("recovery_at", -1)
	fallback_at = data.get("fallback_at", -1)
	stranger_until = data.get("stranger_until", -1)
	sleeper_until = data.get("sleeper_until", -1)
	sleeper_police_at = data.get("sleeper_police_at", -1)
	scene_events = data.get("scene_events", {})
	substation_safe = data.get("substation_safe", false)
	_stranger_breached = data.get("stranger_breached", false)
	_paused_feeds.assign(data.get("paused_feeds", []))
	_active_reserve = data.get("active_reserve", _reserve_target())
	var saved_heat: Variant = data.get("lock_heat")
	var saved_cool_until: Variant = data.get("lock_cool_until")
	if saved_heat is Array and saved_heat.size() == _lock_heat.size():
		_lock_heat.assign(saved_heat)
	if saved_cool_until is Array and saved_cool_until.size() == _lock_cool_until.size():
		_lock_cool_until.assign(saved_cool_until)
	_restore_substation_task()
	_restore_story_police_links()


func begin() -> void:
	surveillance.door_actuated.connect(_door_changed)
	surveillance.lock_is_cooling = is_lock_cooling
	shop.changed.connect(_update_active_reserve)
	session.case_declined.connect(_score_false_call)
	var ted := _record_for(FALSE_CALL)
	if not summary_ready and ted.get("status") == "Closed" and not ted.has("resolution"):
		_score_false_call(ted.id)
	if stranger_until > session.minute:
		_visitor_feed(0, "cam_01_stranger")
	if sleeper_until > session.minute:
		_visitor_feed(1, "cam_02_sleeper")
	_update_door_power()
	lock_load_changed.emit()
	super.begin()
	var ray := _record_for(SUBSTATION)
	if substation_safe and not ray.is_empty() and ray.status != "Closed":
		outcomes[SUBSTATION] = true
		_finish_substation_police(ray.id)


func _scenario_tick(now: int) -> void:
	var pizza := _record_for(PIZZA)
	if not pizza.is_empty() and not outcomes.has(PIZZA):
		var elapsed: int = now - int(session.incoming[PIZZA].minute)
		if elapsed == 24 and session.call.get("source_id") == PIZZA:
			session.add_call_line("Resident", L10n.t("Мне надо положить трубку. Адрес вы записали?"))
			session.end_call()
		var police_requested := session.has_active_police_report(pizza.id)
		if (elapsed >= PIZZA_WINDOW and not police_requested) or (pizza.status == "Closed" and elapsed >= 35):
			outcomes[PIZZA] = false
			session.add_police_message("Police Desk", PIZZA_LOST, pizza.id)
			session.settle_case(pizza.id, "expired")
	if automatic_story and now == 304:
		var sparks := _record_for(SPARKS)
		if sparks.get("status") == "Open":
			session.receive_chat(SPARKS, {}, L10n.t("Я обошла дом и постучала соседям в окна. Они выходят через задний подъезд. У главного всё ещё искрит."))
	_check_line_load(now)
	if (recovery_at != -1 and now >= recovery_at) or (fallback_at != -1 and now >= fallback_at):
		_restore_power()
	var stranger_at := maxi(STRANGER_MINUTE, int(scene_events.get("power_restored_at", 0)) + RECOVERY_BREATHER_MINUTES)
	if automatic_story and now >= stranger_at and not scene_events.has("stranger") and not outage:
		_start_stranger(now)
	elif stranger_until > now and not _stranger_breached and surveillance.door_state(0) == SurveillanceSystem.Door.LOCKED:
		if now == stranger_until - 13:
			session.notice.emit("Cameras", "channel/0", L10n.t("Ломятся во входную дверь"), L10n.t("Человек у входа дёргает ручку. Замок держит."))
	elif stranger_until > now and not _stranger_breached and surveillance.door_state(0) != SurveillanceSystem.Door.LOCKED:
		if now == stranger_until - 13 and _reinforced_lock("street") and surveillance.door_state(0) == SurveillanceSystem.Door.CLOSED:
			session.notice.emit("Cameras", "channel/0", L10n.t("Замок выдержал"), L10n.t("Усиленная защёлка удержала наружную дверь. Лучше запереться."))
		elif now == stranger_until - (5 if _reinforced_lock("street") else 13):
			if surveillance.door_state(0) == SurveillanceSystem.Door.OPEN:
				_door_changed(&"street", SurveillanceSystem.Door.OPEN)
			else:
				surveillance.force_door(0, SurveillanceSystem.Door.OPEN)
	elif stranger_until != -1 and now >= stranger_until:
		stranger_until = -1
		surveillance.set_feed(0, null)
		surveillance.set_online(0, false)
		visitor_changed.emit(0, false)
	if automatic_story and now >= SLEEPER_MINUTE and not scene_events.has("sleeper") and not outage and stranger_until == -1:
		_start_sleeper(now)
	if sleeper_police_at != -1 and now >= sleeper_police_at:
		sleeper_police_at = -1
		if sleeper_until != -1:
			_clear_sleeper("")
			session.add_police_message("Police Desk", L10n.t("Патруль разбудил мужчину и предложил отвезти его в ночлежку. Коридор свободен."))
		else:
			session.add_police_message("Police Desk", L10n.t("Патруль осмотрел коридор. К нашему приезду он уже был пуст."))
	elif sleeper_until != -1 and now >= sleeper_until:
		_clear_sleeper(L10n.t("Человек в коридоре ушёл."))
	if automatic_story and now == PHOTO_MINUTE - 2 and session.call.get("tag") == DEBRIEF:
		if session.call.status == "Ringing":
			session.decline_call()
		else:
			session.end_call()
	if automatic_story and now == PHOTO_MINUTE and johnny_angry:
		personal_message_due.emit()


## No courier shows up while the stranger stands at the outer door, so he is never mistaken for one.
func arrival_blocked() -> bool:
	return stranger_until > session.minute and not session.is_ended()


func _start_stranger(now: int) -> void:
	var waiting_order := shop.entrance_order()
	if not waiting_order.is_empty():
		shop.requeue_entrance_order(waiting_order.number, now + 26)
	scene_events.stranger = true
	_stranger_breached = false
	stranger_until = now + 24
	_visitor_feed(0, "cam_01_stranger")
	visitor_changed.emit(0, true)
	session.notice.emit("Cameras", "channel/0", L10n.t("Стук у входа"), L10n.t("Кто-то стоит у наружной двери. Проверь камеру 01 и замок."))


func _start_sleeper(now: int) -> void:
	scene_events.sleeper = true
	sleeper_until = now + 64
	_visitor_feed(1, "cam_02_sleeper")
	visitor_changed.emit(1, true)
	session.notice.emit("Cameras", "channel/1", L10n.t("Движение в коридоре"), L10n.t("На камере 02."))


func developer_set_generator_load(value: int) -> void:
	_developer_load = value
	scene_events.erase("generator_queue_unresolved")
	scene_events.erase("generator_reset_at")
	overload_since = -1
	presentation_changed.emit()
	session.changed.emit()


func _check_line_load(now: int) -> void:
	var dispatched_cases := {}
	for report in session.police_reports:
		if report.status in ["Sent", "Unit Dispatched", "On Site"]:
			dispatched_cases[report.case_id] = true
	var waiting := 0
	var waiting_case := ""
	for record in session.cases:
		if record.status == "Open" and not str(record.address_id).is_empty() and str(record.crew).is_empty() and not dispatched_cases.has(record.id):
			waiting += 1
			waiting_case = record.id
	line_waiting = waiting
	_update_lock_load(now, waiting >= 2)
	# No new overload in overtime: only the emergency already under way holds the shift open.
	if now < LOAD_MONITOR_MINUTE or outage or now >= DispatchSession.SHIFT_END:
		return
	if waiting < 2:
		overload_since = -1
		scene_events.erase("generator_queue_unresolved")
		if automatic_story and not scene_events.has("outage") and not scene_events.has("generator_reset_at"):
			if now == GENERATOR_WARNING_MINUTE:
				session.notice.emit("Dispatch", "generator", L10n.t("Генератор теряет стабильность"), L10n.t("Нагрузка достигла 90% при свободной линии. Сброс доступен в «Мониторинге»."))
			elif now >= SCHEDULED_OUTAGE_MINUTE:
				_start_outage("generator")
		return
	if generator_relief_remaining() > 0 or now < int(scene_events.get("power_restored_at", -GENERATOR_RECOVERY_GRACE)) + GENERATOR_RECOVERY_GRACE:
		return
	if overload_since == -1:
		overload_since = now
		session.notice.emit("Dispatch", "case/" + waiting_case, L10n.t("Линия перегружена"),
			L10n.t("Две заявки ждут назначения. Разбери очередь или сбрось нагрузку у генератора."))
	elif now >= overload_since + OVERLOAD_GRACE_MINUTES:
		_start_outage("queue")


func shift_end_hold() -> Dictionary:
	if outage:
		return {"app": "Dispatch", "target": "generator", "title": L10n.t("Смену нельзя сдать без света"),
			"detail": L10n.t("Генератор отключён. Утренняя смена не примет пост, пока питание не восстановлено. Перезапусти генератор в «Мониторинге».")}
	if stranger_until > session.minute:
		return _door_hold()
	return super.shift_end_hold()


func _door_hold() -> Dictionary:
	return {"app": "Cameras", "target": "channel/0", "title": L10n.t("Смену нельзя сдать: у входа посторонний"),
		"detail": L10n.t("Пока он у двери, пост не сдать. Держи дверь запертой и дождись, пока он уйдёт, или вызови патруль.")}


func generator_relief_remaining() -> int:
	if not scene_events.has("generator_reset_at"):
		return 0
	return maxi(0, int(scene_events.generator_reset_at) + GENERATOR_RELIEF_MINUTES - session.minute)


func generator_load() -> int:
	if outage:
		return 100
	if overload_since != -1:
		return clampi(GENERATOR_RESET_THRESHOLD + session.minute - overload_since, GENERATOR_RESET_THRESHOLD, 99)
	if _developer_load >= 0:
		return _developer_load
	if not automatic_story or scene_events.has("outage") or scene_events.has("generator_reset_at"):
		return NORMAL_GENERATOR_LOAD
	if session.minute >= GENERATOR_WARNING_MINUTE:
		return mini(99, GENERATOR_RESET_THRESHOLD + session.minute - GENERATOR_WARNING_MINUTE)
	var ramp := inverse_lerp(LOAD_MONITOR_MINUTE, GENERATOR_WARNING_MINUTE, session.minute)
	return roundi(lerpf(NORMAL_GENERATOR_LOAD, GENERATOR_RESET_THRESHOLD, clampf(ramp, 0.0, 1.0)))


func can_reset_generator_load() -> bool:
	return not outage and not session.is_ended() and generator_relief_remaining() == 0 \
		and not scene_events.has("generator_queue_unresolved") and generator_load() >= GENERATOR_RESET_THRESHOLD


func reset_generator_load() -> bool:
	if not can_reset_generator_load():
		return false
	_developer_load = -1
	scene_events.generator_reset_at = session.minute
	if overload_since != -1:
		scene_events.generator_queue_unresolved = true
	overload_since = -1
	presentation_changed.emit()
	session.changed.emit()
	return true


func is_lock_cooling(index: int) -> bool:
	return index < _lock_cool_until.size() and _lock_cool_until[index] != -1


func is_lock_hot(index: int) -> bool:
	return index < _lock_heat.size() and _lock_heat[index] >= _lock_limit(index) - LOCK_HEAT_WARNING_MARGIN


## Share of the lock's heat limit, 0..1, for the monitoring panel.
func lock_heat_ratio(index: int) -> float:
	if index >= _lock_heat.size():
		return 0.0
	return clampf(float(_lock_heat[index]) / _lock_limit(index), 0.0, 1.0)


func lock_warning_ratio(index: int) -> float:
	return float(_lock_limit(index) - LOCK_HEAT_WARNING_MARGIN) / _lock_limit(index)


func lock_cooldown_remaining(index: int) -> int:
	return maxi(0, _lock_cool_until[index] - session.minute) if is_lock_cooling(index) else 0


func reinforced_lock(index: int) -> bool:
	return _reinforced_lock(surveillance.channel(index).door)


## Minutes until the queue overload cuts the power, or -1 while the line is not overloaded.
func overload_remaining() -> int:
	return maxi(0, overload_since + OVERLOAD_GRACE_MINUTES - session.minute) if overload_since != -1 and not outage else -1


func installed_reserve() -> String:
	return _reserve_target()


func lock_load_hint(index: int) -> String:
	if is_lock_cooling(index):
		return tr("Protection tripped. The lock is cooling down.")
	if is_lock_hot(index):
		return tr("The lock is heating up. Unlock the door when it is safe.") if surveillance.powered_lock_engaged(index) else tr("The lock is still hot. Let it cool down.")
	return ""


func _lock_limit(index: int) -> int:
	return LOCK_HEAT_LIMIT + (LOCK_REINFORCEMENT_BONUS if _reinforced_lock(surveillance.channel(index).door) else 0)


## Lock overheating is taught on night three; the second night keeps the locks cool.
func locks_overheat() -> bool:
	return false


func _update_lock_load(now: int, busy: bool) -> void:
	if not locks_overheat():
		return
	var tripped := false
	var changed := false
	for index in _lock_heat.size():
		if is_lock_cooling(index):
			if now >= _lock_cool_until[index]:
				_lock_cool_until[index] = -1
				changed = true
			continue
		var was_hot := is_lock_hot(index)
		if surveillance.powered_lock_engaged(index):
			_lock_heat[index] += 2 if busy else 1
		else:
			_lock_heat[index] = maxi(0, _lock_heat[index] - 2)
		var channel := "channel/%d" % index
		var door := L10n.t("Наружная дверь") if index == 0 else L10n.t("Дверь диспетчерской")
		if _lock_heat[index] >= _lock_limit(index):
			_lock_heat[index] = 0
			_lock_cool_until[index] = now + LOCK_COOLDOWN_MINUTES
			surveillance.force_door(index, SurveillanceSystem.Door.CLOSED)
			session.notice.emit("Cameras", channel, L10n.t("Сработала защита замка"), door + L10n.t(" теперь закрыта, но не заперта."))
			tripped = true
			changed = true
		elif is_lock_hot(index) != was_hot:
			changed = true
			if not was_hot:
				session.notice.emit("Cameras", channel, L10n.t("Замок перегревается"), door + L10n.t(" может отпереться. Сними блокировку, когда будет безопасно."))
	if tripped and not outage:
		_start_outage("lock")
	if changed:
		lock_load_changed.emit()
		session.changed.emit()


func _fatigue_can_interrupt() -> bool:
	return not outage and stranger_until == -1 and sleeper_until == -1 and super._fatigue_can_interrupt()


func _start_outage(cause: String = "generator") -> void:
	_developer_load = -1
	scene_events.outage = true
	scene_events.outage_cause = cause
	scene_events.outage_started_at = session.minute
	overload_since = -1
	outage = true
	_active_reserve = _reserve_target()
	var reserve := _active_reserve
	fallback_at = session.minute + (18 if not reserve.is_empty() else 39)
	session.dispatch_suspended = reserve != "terminal"
	if reserve != "cameras":
		for index in range(SurveillanceSystem.CHANNELS.size()):
			if surveillance.signal_state(index) != SurveillanceSystem.SignalState.OFFLINE:
				_paused_feeds.append(index)
				surveillance.set_online(index, false)
	_update_door_power()
	if not session.call.is_empty() and not str(session.call.source_id).is_empty() and session.dispatch_suspended:
		var case_id: String = session.incoming[session.call.source_id].case_id
		if session.call.status == "Ringing":
			session.decline_call()
		else:
			session.end_call()
			session.add_case_message(case_id, "System", L10n.t("Звонок прерван из-за сбоя питания."))
	power_changed.emit()
	session.changed.emit()


func restart_generator() -> void:
	if not outage or recovery_at != -1 or session.is_ended():
		return
	recovery_at = session.minute + (3 if not _reserve_target().is_empty() else 7)
	power_changed.emit()


func _restore_power() -> void:
	_restore_feeds()
	outage = false
	scene_events.power_restored_at = session.minute
	scene_events.erase("generator_queue_unresolved")
	recovery_at = -1
	fallback_at = -1
	session.dispatch_suspended = false
	_update_door_power()
	power_changed.emit()
	session.changed.emit()


func _restore_feeds() -> void:
	for index in _paused_feeds:
		surveillance.set_online(index, true)
	_paused_feeds.clear()


func _update_active_reserve() -> void:
	var reserve := _reserve_target()
	if not outage or reserve.is_empty() or reserve == _active_reserve:
		return
	var previous := _active_reserve
	_active_reserve = reserve
	fallback_at = mini(fallback_at, session.minute + 18)
	if recovery_at != -1:
		recovery_at = mini(recovery_at, session.minute + 3)
	session.dispatch_suspended = reserve != "terminal"
	if reserve == "cameras":
		_restore_feeds()
	elif previous == "cameras":
		for index in range(SurveillanceSystem.CHANNELS.size()):
			if surveillance.signal_state(index) != SurveillanceSystem.SignalState.OFFLINE:
				_paused_feeds.append(index)
				surveillance.set_online(index, false)
	_update_door_power()
	power_changed.emit()
	session.changed.emit()


func can_restart_camera() -> bool:
	return not outage or _active_reserve == "cameras"


func powered_by_reserve() -> String:
	return str(ShopAccount.PRODUCTS.generator.targets.get(_active_reserve, "")) if outage else ""


func _reserve_target() -> String:
	var generator := shop.equipment_purchase("generator")
	return str(generator.target) if generator.get("status") == "installed" else ""


func _update_door_power() -> void:
	var next_emergency := outage and _active_reserve == "doors"
	var next_without_power := outage and not next_emergency
	var changed := surveillance.emergency_doors != next_emergency or surveillance.doors_without_power != next_without_power
	surveillance.emergency_doors = next_emergency
	surveillance.doors_without_power = next_without_power
	if changed:
		surveillance.changed.emit()


func _reinforced_lock(door: String) -> bool:
	var lock := shop.equipment_purchase("lock")
	return lock.get("status") == "installed" and lock.get("target") == door


func _door_changed(door: StringName, state: SurveillanceSystem.Door) -> void:
	if door != &"street" or state != SurveillanceSystem.Door.OPEN or stranger_until == -1 or _stranger_breached:
		return
	_stranger_breached = true
	surveillance.force_door(0, SurveillanceSystem.Door.CLOSED)
	stamina.awake = maxf(0.0, stamina.awake - 20.0)
	stranger_until = mini(stranger_until, session.minute + 5)
	session.notice.emit("Cameras", "channel/0", L10n.t("Рывок у двери"), L10n.t("Дверь захлопнулась. Снаружи на лестнице чьи-то шаги."))
	visitor_changed.emit(0, true)


func _visitor_feed(index: int, file: String) -> void:
	var path := VISITOR_DIR + file + ".png"
	if ResourceLoader.exists(path):
		var clip := path.get_basename() + ".ogv"
		var video := load(clip) as VideoStream if ResourceLoader.exists(clip) else null
		surveillance.set_feed(index, load(path) as Texture2D, video)


func request_sleeper_police() -> void:
	if sleeper_until <= session.minute or sleeper_police_at != -1 or session.dispatch_suspended or session.is_ended():
		return
	sleeper_police_at = session.minute + DispatchSession.TRAVEL_MINUTES.police
	session.add_police_message("Dispatcher", L10n.t("У диспетчерской в коридоре спит человек. Можете прислать патруль?"))


func confront_sleeper() -> void:
	if sleeper_until <= session.minute or sleeper_police_at != -1 or session.is_ended():
		return
	stamina.awake = maxf(0.0, stamina.awake - 38.0)
	_update_supply_warnings()
	_clear_sleeper(L10n.t("Ты разбудил его и проводил до выхода. Коридор свободен."))


func _clear_sleeper(text: String) -> void:
	sleeper_until = -1
	surveillance.set_feed(1, null)
	visitor_changed.emit(1, false)
	if not text.is_empty():
		session.notice.emit("Cameras", "channel/1", L10n.t("Коридор свободен"), text)


func _record_for(source_id: String) -> Dictionary:
	return session.case_by_id(session.incoming.get(source_id, {}).get("case_id", ""))


func _dispatch_arrived(action: Dictionary) -> void:
	var id: String = action.source_id
	if action.destination != "correct":
		return
	if action.service == "police":
		if id == PIZZA and not outcomes.has(PIZZA):
			outcomes[PIZZA] = true
			session.add_police_message("Police Desk", PIZZA_RESCUED, action.case_id)
			session.settle_case(action.case_id, "resolved")
		elif id == SUBSTATION:
			substation_safe = true
			outcomes[SUBSTATION] = true
			_finish_substation_police(action.case_id)
		return
	match id:
		PIZZA:
			if not outcomes.has(PIZZA):
				session.add_crew_message(action.responder, "Crew", L10n.t("Дверь открыл мужчина и сказал, что всё нормально. Девушку мы не видели. Тут нужен патруль. Возвращаемся."), action.case_id)
				if session.has_active_police_report(action.case_id):
					session.return_crew(action.responder)
				else:
					session.settle_case(action.case_id, "wrong_crew")
		SUBSTATION:
			if action.responder == "Electric 01":
				session.add_crew_message(action.responder, "Crew", L10n.t("Женщина набросилась на нас. Один из наших пострадал. Уходим с площадки, нужен патруль."), action.case_id)
				session.return_crew(action.responder, 34)
			else:
				_fail_crew_dispatch(action, L10n.t("У будки агрессивный человек. Сначала нужен патруль."))
		SUBSTATION_CHECK:
			if action.responder == "Electric 01":
				session.add_crew_message(action.responder, "Crew", L10n.t("Будку проверили. Генератор в порядке."), action.case_id)
				session.settle_case(action.case_id, "resolved")
			else:
				_fail_crew_dispatch(action, L10n.t("Площадка свободна. Для проверки генератора нужны электрики. Возвращаемся на базу."))
		ROOF:
			if action.responder == "Plumbing 01":
				outcomes[id] = true
				session.add_case_message(action.case_id, "Resident", L10n.t("Течь перекрыли на техническом этаже. Ведро больше не наполняется. Спасибо."))
			else:
				_fail_crew_dispatch(action, L10n.t("Свет работает. Протечка на техническом этаже, сюда нужны сантехники. Возвращаемся на базу."))
		FALSE_CALL:
			_fail_crew_dispatch(action, L10n.t("Аварии нет. Заявитель требует привезти алкоголь. Бригада на этот вызов не нужна."))
		_:
			super._dispatch_arrived(action)


func _score_false_call(case_id: String) -> void:
	if session.case_by_id(case_id).get("source_id") != FALSE_CALL:
		return
	var sent := session.dispatch_actions.any(func(action: Dictionary) -> bool: return action.source_id == FALSE_CALL)
	outcomes[FALSE_CALL] = not sent
	if not sent:
		session.settle_case(case_id, "false_call_declined")


func _finish_substation_police(case_id: String) -> void:
	session.settle_case(case_id, "resolved")
	var details := {"name": L10n.t("Служебная проверка"), "unit": L10n.t("Будка за домом"), "priority": "shift",
		"reported_address_id": "birch-24", "target_address_id": "birch-24"}
	if session.open_service_case(SUBSTATION_CHECK, details, SUBSTATION_TASK):
		var check_id: String = session.incoming[SUBSTATION_CHECK].case_id
		session.add_case_message(check_id, "System", L10n.t("Полиция освободила генераторную на Бёрч-стрит, 24 (Рэй Купер в безопасности). Направьте бригаду «Электрики 01» для проверки оборудования — за выезд положен бонус."))
		session.add_police_message("Police Desk", SUBSTATION_CLEARED, check_id)


func _restore_story_police_links() -> void:
	var sources := {PIZZA_RESCUED: PIZZA, PIZZA_LOST: PIZZA, SUBSTATION_CLEARED: SUBSTATION_CHECK}
	for message in session.police_messages:
		if message.has("case_id") or not sources.has(message.text):
			continue
		var source: Dictionary = session.incoming.get(sources[message.text], {})
		if not source.is_empty():
			message.case_id = source.case_id


func _restore_substation_task() -> void:
	var source: Dictionary = session.incoming.get(SUBSTATION_CHECK, {})
	if source.get("channel") != "chat":
		return
	var record := session.case_by_id(source.case_id)
	if record.is_empty():
		return
	var report: Dictionary = {}
	for message: Dictionary in record.messages:
		if message.role == "Resident" and message.text == LEGACY_SUBSTATION_MESSAGE:
			report = message.duplicate()
			break
	if not report.is_empty():
		report.role = "Police Desk"
		report.text = SUBSTATION_CLEARED
		session.police_messages.append(report)
	for entry in [source, record]:
		entry.name = L10n.t("Служебная проверка")
		entry.messages = entry.messages.filter(func(message: Dictionary) -> bool: return message.text != LEGACY_SUBSTATION_MESSAGE)
	source.channel = "service"
