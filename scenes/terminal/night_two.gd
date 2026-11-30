class_name NightTwo
extends NightOne

signal power_changed
signal visitor_changed(channel: int, present: bool)

const PIZZA := "n2-pizza"
const SUBSTATION := "n2-substation"
const SUBSTATION_CHECK := "n2-substation-check"
const SPARKS := "n2-sparks"
const ROOF := "n2-roof"
const FALSE_CALL := "n2-false"
const STRANGER_MINUTE := 216
const SLEEPER_MINUTE := 274
const PHOTO_MINUTE := 346
const PIZZA_WINDOW := 86
const VISITOR_DIR := "res://assets/terminal/cameras/feeds/"
const CASES := [
	{"id": PIZZA, "minute": 48, "name": "Эмили Рид", "address": "cedar-18",
		"street": "Сидар-стрит, 18", "unit": "Квартира 2Б", "phone": true, "voice": "female",
		"issue": "Странный заказ пиццы", "priority": "urgent", "window": PIZZA_WINDOW,
		"text": "Здравствуйте. Мне большую пепперони. Сидар-стрит, 18, квартира 2Б. Пожалуйста, приезжайте побыстрее."},
	{"id": ROOF, "minute": 103, "name": "Фрэнк Миллер", "address": "mill-9",
		"street": "Милл-стрит, 9", "unit": "Верхний этаж", "issue": "Протекает крыша", "priority": "routine", "crew": "Plumbing 01",
		"text": "Милл-стрит, 9. С потолка на лестнице капает. Поставил ведро. Там над нами технический этаж."},
	{"id": SUBSTATION, "minute": 145, "name": "Рэй Купер", "address": "birch-24",
		"street": "Бёрч-стрит, 24", "unit": "Будка за домом", "issue": "Человек в генераторной будке",
		"text": "На Бёрч-стрит, 24, за нашим домом мигает свет. Дверь генераторной распахнута. Там женщина. Я заглянул, а она кинулась на меня. Я отошёл к подъезду."},
	{"id": FALSE_CALL, "minute": 202, "name": "Тед Уокер", "address": "lake-31",
		"street": "Лейк-роуд, 31", "unit": "Квартира 1", "issue": "Запрос доставки алкоголя",
		"text": "Диспетчер? Мне две бутылки виски на Лейк-роуд, 31. Запишите на счёт города. Я тут постоянный клиент."},
	{"id": SPARKS, "minute": 304, "name": "Нора Белл", "address": "grove-12",
		"street": "Гроув-стрит, 12", "unit": "Тамбур у входа", "voice": "female",
		"issue": "Щиток искрит в тамбуре", "priority": "urgent", "window": 39, "crew": "Electric 01",
		"text": "Гроув-стрит, 12. В тамбуре искрит щиток. Я стою снаружи, в холле ещё кто-то есть. Запах гари уже на улице.",
		"done": "Искры прекратились. Электрики проверили тамбур. Из холла все вышли.",
		"expiry": "Дежурный здания вывел жильцов и закрыл вход. Аварийный выезд по этой заявке уже не нужен."},
]
const QUESTIONS := {
	SPARKS: [
		["Вы видите дым или огонь?", "Огня нет. Пахнет горелым, искрит только в тамбуре.",
			"Передать обстановку у щитка", "Открытого огня не видно, искрит щиток у входа.", true],
		["Оставайтесь снаружи. Кто ещё в здании?", "Я на улице. Позвонила соседям, они уже выходят через второй вход.",
			"Передать, где жильцы", "Заявительница снаружи, соседи выходят через второй вход."],
	],
	PIZZA: [
		["Вы понимаете, куда позвонили?", "Да. Я знаю, что это за номер. Мне всё равно нужна пицца."],
		["Рядом с вами кто-нибудь есть?", "Да. Он рядом. Мы не можем выйти за заказом."],
		["Вам нужна помощь прямо сейчас?", "Да. Только, пожалуйста, не говорите ему, почему приехали."],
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
const TRAINING := [
	{"line": "Снова ты. Давай про двери. Первая камера смотрит на улицу, вторая — в коридор. Если у входа незнакомый человек, посмотри, что он делает, и проверь замок.",
		"app": "Cameras", "label": "Камеры", "steps": [
			{"target": "camera/1", "tip": "Переключись на камеру 02. Она показывает коридор.", "action": "select_camera_02"},
			{"target": "camera/0", "tip": "Вернись на камеру 01. Здесь наружная дверь.", "action": "select_camera_01"},
			{"target": "camera/lock", "tip": "Нажми «Запереть». Так дверь останется закрытой, даже если кто-то снаружи дёрнет ручку.", "action": "lock_street"},
			{"target": "camera/restart", "tip": "Если пропал сигнал, эта кнопка перезагрузит выбранную камеру."},
		]},
	{"line": "Через магазин можно поставить камеру получше или усилить один из замков. С хорошей камерой проще разглядеть, кто стоит под фонарём. Посмотри, куда ставится оборудование.",
		"app": "Shop", "label": "Магазин", "steps": [
			{"target": "shop/equipment", "tip": "Открой «Оборудование». Покупка для упражнения не нужна.", "action": "show_equipment"},
			{"target": "shop/install_target", "tip": "У камеры, замка и резервного генератора можно выбрать канал, дверь или систему."},
		]},
	{"line": "На перегруженной линии иногда выбивает питание. Пока терминал в аварийном режиме, входящие и команды бригадам ждут восстановления. Кнопка «Перезапустить генератор» откроет панель запуска. Резерв держит одну систему, которую выберешь в магазине.",
		"app": "", "label": "Рабочий стол", "steps": [
			{"target": "desktop/power", "tip": "При сбое кнопка генератора появится на рабочем столе. Дальше следуй шагам на панели запуска."},
		]},
]

var johnny_angry := false
var outage := false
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


func briefing() -> Array:
	return TRAINING


func incidents() -> Array:
	return CASES + carried_cases


func first_case_minute() -> int:
	return 48


func resident_questions(source_id: String) -> Array:
	return QUESTIONS.get(source_id, super.resident_questions(source_id))


func referral_reason(case_id: String) -> String:
	match session.case_by_id(case_id).get("source_id", ""):
		PIZZA:
			return "Странный звонок с просьбой о доставке. Возможная угроза жильцу, который не может говорить свободно."
		SUBSTATION:
			return "Посторонний в работающей генераторной будке. Свидетель сообщает о попытке нападения."
	return super.referral_reason(case_id)


func incident_reason(case_id: String) -> String:
	if session.case_by_id(case_id).get("source_id") == SUBSTATION_CHECK:
		return "Проверка генератора после выезда полиции"
	return super.incident_reason(case_id)


func settle_shift_cases() -> void:
	var check := _record_for(SUBSTATION_CHECK)
	if check.get("status") == "Open":
		session.settle_case(check.id, "missed")
	super.settle_shift_cases()


func checkpoints() -> Dictionary:
	return {STRANGER_MINUTE: "Стук в наружную дверь", 194: "Перегрузка питания",
		SLEEPER_MINUTE: "Человек в коридоре", PHOTO_MINUTE: "Личное вложение"}


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.merge({"johnny_angry": johnny_angry, "outage": outage, "recovery_at": recovery_at, "fallback_at": fallback_at,
		"stranger_until": stranger_until, "sleeper_until": sleeper_until,
		"sleeper_police_at": sleeper_police_at, "scene_events": scene_events,
		"substation_safe": substation_safe, "stranger_breached": _stranger_breached,
		"paused_feeds": _paused_feeds, "active_reserve": _active_reserve})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	johnny_angry = data.get("johnny_angry", false)
	outage = data.get("outage", false)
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


func begin() -> void:
	surveillance.door_actuated.connect(_door_changed)
	shop.changed.connect(_update_active_reserve)
	if stranger_until > session.minute:
		_visitor_feed(0, "cam_01_stranger")
	if sleeper_until > session.minute:
		_visitor_feed(1, "cam_02_sleeper")
	_update_door_power()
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
			session.add_call_line("Resident", "Мне надо положить трубку. Адрес вы записали?")
			session.end_call()
		var patrol_en_route := session.dispatch_actions.any(func(action: Dictionary) -> bool:
			return action.case_id == pizza.id and action.service == "police" and action.state == "en_route"
		)
		if (elapsed >= PIZZA_WINDOW and not patrol_en_route) or (pizza.status == "Closed" and elapsed >= 35):
			outcomes[PIZZA] = false
			session.add_police_message("Police Desk", "Сидар-стрит, 18. Наряд выехал после звонка соседей. Эмили Рид погибла. Нам понадобится запись разговора.")
			session.settle_case(pizza.id, "expired")
	var unrelated := _record_for(FALSE_CALL)
	if unrelated.get("status") == "Closed" and not outcomes.has(FALSE_CALL):
		outcomes[FALSE_CALL] = not session.dispatch_actions.any(func(action: Dictionary) -> bool:
			return action.source_id == FALSE_CALL
		) and not session.police_reports.any(func(report: Dictionary) -> bool:
			return report.case_id == unrelated.id
		)
	if now == 318:
		var sparks := _record_for(SPARKS)
		if sparks.get("status") == "Open":
			session.receive_chat(SPARKS, {}, "Я обошла дом и постучала соседям в окна. Они выходят через задний подъезд. У главного всё ещё искрит.")
	var backlog := session.cases.filter(func(item: Dictionary) -> bool: return item.status != "Closed").size()
	if not scene_events.has("outage") and (now == 194 or (now >= 166 and backlog >= 2)):
		_start_outage()
	if (recovery_at != -1 and now >= recovery_at) or (fallback_at != -1 and now >= fallback_at):
		_restore_power()
	if now >= STRANGER_MINUTE and not scene_events.has("stranger") and not outage:
		scene_events.stranger = true
		stranger_until = now + 24
		_visitor_feed(0, "cam_01_stranger")
		visitor_changed.emit(0, true)
		session.notice.emit("Cameras", "channel/0", "Стук у входа", "Кто-то стоит у наружной двери. Проверь камеру 01 и замок.")
	elif stranger_until > now and not _stranger_breached and surveillance.door_state(0) != SurveillanceSystem.Door.LOCKED:
		var lock := shop.equipment_purchase("lock")
		var reinforced: bool = lock.get("status") == "installed" and lock.get("target") == "street"
		if now == stranger_until - (5 if reinforced else 13):
			if surveillance.door_state(0) == SurveillanceSystem.Door.OPEN:
				_door_changed(&"street", SurveillanceSystem.Door.OPEN)
			else:
				surveillance.toggle_door(0)
	elif stranger_until != -1 and now >= stranger_until:
		stranger_until = -1
		surveillance.set_feed(0, null)
		surveillance.set_online(0, false)
		visitor_changed.emit(0, false)
	if now >= SLEEPER_MINUTE and not scene_events.has("sleeper") and not outage and stranger_until == -1:
		scene_events.sleeper = true
		sleeper_until = now + 64
		_visitor_feed(1, "cam_02_sleeper")
		visitor_changed.emit(1, true)
		session.notice.emit("Cameras", "channel/1", "Движение в коридоре", "На камере 02 виден человек у стены.")
	if sleeper_police_at != -1 and now >= sleeper_police_at:
		sleeper_police_at = -1
		if sleeper_until != -1:
			_clear_sleeper("")
			session.add_police_message("Police Desk", "Патруль разбудил мужчину и предложил отвезти его в ночлежку. Коридор свободен.")
		else:
			session.add_police_message("Police Desk", "Патруль осмотрел коридор. К нашему приезду он уже был пуст.")
	elif sleeper_until != -1 and now >= sleeper_until:
		_clear_sleeper("Человек в коридоре ушёл.")
	if now == PHOTO_MINUTE - 2 and session.call.get("tag") == DEBRIEF:
		if session.call.status == "Ringing":
			session.decline_call()
		else:
			session.end_call()
	if now == PHOTO_MINUTE and johnny_angry:
		personal_message_due.emit()


func _start_outage() -> void:
	scene_events.outage = true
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
			session.add_case_message(case_id, "System", "Звонок прерван при перегрузке линии.")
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
	_active_reserve = reserve
	fallback_at = mini(fallback_at, session.minute + 18)
	if recovery_at != -1:
		recovery_at = mini(recovery_at, session.minute + 3)
	session.dispatch_suspended = reserve != "terminal"
	if reserve == "cameras":
		_restore_feeds()
	_update_door_power()
	power_changed.emit()
	session.changed.emit()


func can_restart_camera() -> bool:
	return not outage or _active_reserve == "cameras"


func _reserve_target() -> String:
	var generator := shop.equipment_purchase("generator")
	return str(generator.target) if generator.get("status") == "installed" else ""


func _update_door_power() -> void:
	surveillance.emergency_doors = outage and _active_reserve == "doors"
	surveillance.doors_without_power = outage and not surveillance.emergency_doors


func _door_changed(door: StringName, state: SurveillanceSystem.Door) -> void:
	if door != &"street" or state != SurveillanceSystem.Door.OPEN or stranger_until == -1 or _stranger_breached:
		return
	_stranger_breached = true
	surveillance.toggle_door(0)
	stamina.awake = maxf(0.0, stamina.awake - 20.0)
	stranger_until = mini(stranger_until, session.minute + 5)
	session.notice.emit("Cameras", "channel/0", "Рывок у двери", "Дверь захлопнулась. Снаружи на лестнице снова шаги.")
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
	session.add_police_message("Dispatcher", "У диспетчерской в коридоре спит человек. Можете прислать патруль?")


func confront_sleeper() -> void:
	if sleeper_until <= session.minute or sleeper_police_at != -1 or session.is_ended():
		return
	stamina.awake = maxf(0.0, stamina.awake - 38.0)
	_update_supply_warnings()
	_clear_sleeper("Ты разбудил его и проводил до выхода. Коридор свободен.")


func _clear_sleeper(text: String) -> void:
	sleeper_until = -1
	surveillance.set_feed(1, null)
	visitor_changed.emit(1, false)
	if not text.is_empty():
		session.notice.emit("Cameras", "channel/1", "Коридор свободен", text)


func _record_for(source_id: String) -> Dictionary:
	return session.case_by_id(session.incoming.get(source_id, {}).get("case_id", ""))


func _dispatch_arrived(action: Dictionary) -> void:
	var id: String = action.source_id
	if action.destination != "correct":
		return
	if action.service == "police":
		if id == PIZZA and not outcomes.has(PIZZA):
			outcomes[PIZZA] = true
			session.add_police_message("Police Desk", "Эмили жива. Патруль вывел её из квартиры и передал медикам. Мужчина задержан.")
			session.settle_case(action.case_id, "resolved")
		elif id == SUBSTATION:
			substation_safe = true
			outcomes[SUBSTATION] = true
			_finish_substation_police(action.case_id)
		return
	match id:
		PIZZA:
			if not outcomes.has(PIZZA):
				session.add_case_message(action.case_id, "Crew", "Дверь открыл мужчина и сказал, что всё нормально. Девушку мы не видели. Тут нужен патруль. Возвращаемся.")
				session.settle_case(action.case_id, "wrong_crew")
		SUBSTATION:
			if action.responder == "Electric 01":
				session.add_case_message(action.case_id, "Crew", "Женщина набросилась на нас. Один из наших пострадал. Уходим с площадки, нужен патруль.")
				session.return_crew(action.responder, 34)
			else:
				_fail_crew_dispatch(action, "У будки агрессивный человек. Сначала нужен патруль, после него — электрики.")
		SUBSTATION_CHECK:
			if action.responder == "Electric 01":
				session.add_case_message(action.case_id, "Crew", "Будку проверили. Генератор снова держит нагрузку.")
			else:
				_fail_crew_dispatch(action, "Площадка свободна. Для проверки генератора нужны электрики. Возвращаемся на базу.")
		ROOF:
			if action.responder == "Plumbing 01":
				outcomes[id] = true
				session.add_case_message(action.case_id, "Resident", "Течь перекрыли на техническом этаже. Ведро больше не наполняется. Спасибо.")
			else:
				_fail_crew_dispatch(action, "Свет работает. Протечка на техническом этаже, сюда нужны сантехники. Возвращаемся на базу.")
		FALSE_CALL:
			_fail_crew_dispatch(action, "Аварии нет. Заявитель требует привезти алкоголь. Бригада на этот вызов не нужна.")
		_:
			super._dispatch_arrived(action)


func _finish_substation_police(case_id: String) -> void:
	session.add_case_message(case_id, "Police Desk", "Площадка свободна. Угроза устранена.")
	session.settle_case(case_id, "resolved")
	if session.is_ended():
		return
	var details := {"name": "Линия полиции", "unit": "Будка за домом", "priority": "shift",
		"reported_address_id": "birch-24", "reported_address": "Бёрч-стрит, 24", "target_address_id": "birch-24"}
	if not session.incoming.has(SUBSTATION_CHECK):
		session.receive_chat(SUBSTATION_CHECK, details,
			"Рэй Купер в безопасности. Проверьте оборудование после инцидента. Для этого обращения направьте электриков.")
		session.set_case_note(_record_for(SUBSTATION_CHECK).id, "Проверка генератора после выезда полиции")
