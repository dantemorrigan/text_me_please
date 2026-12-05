class_name NightFive
extends NightFour

signal blue_cat_n5_due(beat: int)

const N5_FIRST_REQUEST := 14
const MILES := "n5-miles"
const LENA := "n5-lena"
const HARRY := "n5-harry"
const RODEO := "n5-rodeo"
const FALSE_COURIER_MINUTES := [102, 236]
const BASEMENT_SLEEPER_MINUTE := 178
const BASEMENT_SLEEPER_DURATION := 34
const STALKER_MINUTE := 292
const STALKER_STAIRS_MINUTES := 10
const STALKER_PATROL_MINUTES := 6
const _DEFAULT_PERSONAL_MESSAGES := [
	{"minute": 122, "text": "Я не отстану. Тебе всё равно придётся вспомнить."},
	{"minute": 268, "text": "Даже не вспомнить. Сказать вслух, что именно ты сделал."},
]

const _N5_REQUESTS_RU := [
	{"id": MILES, "minute": N5_FIRST_REQUEST, "name": "Майлз Миллер", "avatar": "masculine", "address": "oak-22",
		"street": "Оук-роуд, 22", "unit": "Частный дом у парка", "issue": "Пожар в доме, абонент в панике",
		"phone": true, "voice": "male", "police": true, "no_crew": true, "priority": "urgent", "window": 70,
		"text": "Оук-роуд, 22… тут дым, всё в дыму. Нет, стоп, не надо никого. Зачем я вообще набрал… Она сказала, что выкинет её завтра. Мою дорожку.",
		"expiry": "Соседи с Оук-роуд, 22, сами вызвали пожарных и полицию. Майлз Миллер скрылся до их приезда."},
	{"id": LENA, "minute": 76, "name": "Лена Уолш", "avatar": "feminine", "address": "maple-14",
		"street": "Мейпл-стрит, 14", "unit": "Первый этаж", "issue": "Пропал свет, повреждена проводка",
		"crew": "Electric 01",
		"text": "Здравствуйте, это Лена Уолш, Мейпл-стрит, 14. Вы мне недавно помогали с кошкой. Плюша залезла за диван и перегрызла провод. Щёлкнуло, и в квартире пропал свет.",
		"done": "Заменили кусок кабеля и розетку. Свет в квартире есть."},
	{"id": HARRY, "minute": 146, "name": "Гарри", "avatar": "masculine", "address": "elm-9",
		"street": "Элм-стрит, 9", "unit": "Квартира 4", "issue": "Соседка сверху снова топит квартиру",
		"crew": "Plumbing 01",
		"text": "Элм-стрит, 9, четвёртая квартира. Гарри. Старушка сверху опять нас топит — уже который раз. По стене в кухне течёт вода. Пришлите сантехников, пусть наконец закроют это.",
		"done": "Перекрыли вентиль сверху и поменяли шланг. Вода больше не течёт."},
	{"id": RODEO, "minute": 208, "name": "Фрэнк Алмонт", "avatar": "masculine", "address": "pine-31",
		"street": "Пайн-стрит, 31", "unit": "Второй этаж, подъезд", "issue": "Разбит электрощиток на этаже",
		"phone": true, "voice": "male", "police": true, "crew": "Electric 01",
		"text": "Пайн-стрит, 31, второй этаж. Тут какой-то мужик тащил коня по лестнице к себе в квартиру. Конь дёрнулся и снёс щиток на площадке. У всего этажа нет света.",
		"done": "Щиток собрали, свет на этаже вернулся."},
]
static var N5_REQUESTS: Array:
	get:
		return L10n.data(&"night_five.N5_REQUESTS", _N5_REQUESTS_RU)

const _N5_QUESTIONS_RU := {
	MILES: [
		["Кто ещё в доме? Кто-то пострадал?", "Жена. Она не встала. Я просто толкнул её, она ударилась об угол, и всё… Я разлил канистру в коридоре, так будет чище. Мне пора."],
		["Вы сейчас внутри? Выйдите на улицу.", "Я уже в машине. Не вызывай полицию. Вызовешь — я запомнил, куда звонил."],
	],
	LENA: [
		["Кошка не пострадала?", "Сидит под кроватью, усы опалила, но живая. А вот от розетки за диваном пахнет гарью.",
			"Передать место повреждения", "Кошка перегрызла провод за диваном, пахнет гарью, автомат выбило.", true],
		["Автомат на щитке выбило?", "Да, один рычаг упал. Я его не трогаю."],
	],
	HARRY: [
		["Она открывает дверь?", "Говорит, у неё сухо, и хлопает дверью. А у меня с потолка капает.",
			"Передать про соседку сверху", "Течёт из квартиры сверху по кухонному стояку, хозяйка соседа не пускает.", true],
		["Вода холодная или горячая?", "Холодная, идёт хорошо. Подставил два таза."],
	],
	RODEO: [
		["Вы знаете этого мужчину?", "Фермер какой-то, снимает здесь квартиру, приезжает раз в месяц отдохнуть от семьи. Сейчас пьяный в стельку, орёт на коня в коридоре.",
			"Передать про мужчину с конём", "Пьяный жилец привёл коня в подъезд и разбил щиток на втором этаже.", true],
		["Щиток искрит?", "Нет, всё вырубилось. Только темно в подъезде и конь стоит поперёк лестницы."],
	],
}
static var N5_QUESTIONS: Dictionary:
	get:
		return L10n.data(&"night_five.N5_QUESTIONS", _N5_QUESTIONS_RU)

const _FIFTH_BRIEF_RU := [
	{"line": "Пятая смена. Сегодня будет неспокойно: по камерам следи особенно внимательно — с лестницы и из подвала могут зайти без стука. Если заметишь кого-то на третьей камере, сразу вызывай патруль, иначе и до генератора, и до твоей двери доберутся.",
		"app": "Cameras", "label": "Камеры", "steps": [
			{"target": "camera/2", "tip": "Камера 03 показывает служебную лестницу и подвал. Если там посторонний — вызывай патруль сразу, пока он не дошёл до генератора или коридора."},
		]},
]
static var FIFTH_BRIEF: Array:
	get:
		return L10n.data(&"night_five.FIFTH_BRIEF", _FIFTH_BRIEF_RU)

var basement_sleeper_until := -1
var basement_police_at := -1
var _patrol_for_stalker := false
var stalker_stage := 0
var stalker_advance_at := -1
var _false_courier_count := 0
var _blue_cat_n5_sent := 0


func briefing() -> Array:
	if StoryData.has_override(5):
		return StoryData.briefing_for(5)
	return []


func has_boss_debrief() -> bool:
	return bool(_event_settings("debrief").get("enabled", false))


func debrief_minute() -> int:
	return int(_event_settings("debrief").get("minute", super.debrief_minute()))


func first_case_minute() -> int:
	if StoryData.has_override(5):
		var list := StoryData.incidents_for(5)
		return int(list[0].get("minute", N5_FIRST_REQUEST)) if not list.is_empty() else N5_FIRST_REQUEST
	return N5_FIRST_REQUEST


func incidents() -> Array:
	if StoryData.has_override(5):
		return StoryData.incidents_for(5) + carried_cases
	return N5_REQUESTS + carried_cases


func resident_questions(source_id: String) -> Array:
	if StoryData.has_override(5):
		var qs := StoryData.questions_for(5)
		if qs.has(source_id):
			return qs[source_id]
	return N5_QUESTIONS.get(source_id, super.resident_questions(source_id))


func referral_reason(case_id: String) -> String:
	match session.case_by_id(case_id).get("source_id", ""):
		MILES:
			return L10n.t("Пожар в частном доме, заявитель в панике, внутри может быть пострадавший. Нужен патруль.")
		RODEO:
			return L10n.t("Пьяный мужчина привёл коня в подъезд и разбил электрощиток на втором этаже. Нужен патруль.")
	return super.referral_reason(case_id)


func checkpoints() -> Dictionary:
	var points := {}
	var minutes := _courier_minutes()
	for index in range(minutes.size()):
		var label := L10n.t("Первый ложный курьер") if index == 0 else L10n.t("Второй ложный курьер")
		points[minutes[index]] = label if index < 2 else L10n.t("Ложная доставка")
	if bool(_event_settings("basement_sleeper").get("enabled", true)):
		points[int(_event_settings("basement_sleeper").get("minute", BASEMENT_SLEEPER_MINUTE))] = L10n.t("Бездомный в подвале")
	if bool(_event_settings("stalker").get("enabled", true)):
		points[int(_event_settings("stalker").get("minute", STALKER_MINUTE))] = L10n.t("Незваный гость на лестнице")
	if bool(_event_settings("outage").get("enabled", false)):
		points[int(_event_settings("outage").get("minute", SCHEDULED_OUTAGE_MINUTE))] = L10n.t("Сбой питания")
	if knock_minute() < DispatchSession.SHIFT_END:
		points[knock_minute()] = L10n.t("Стук в дверь диспетчерской")
	return points


func _night_events() -> Dictionary:
	var events: Variant = StoryData.night_data(5).get("events", {}) if StoryData.has_override(5) else {}
	return events if events is Dictionary else {}


func _event_settings(event: String) -> Dictionary:
	var settings: Variant = _night_events().get(event, {})
	return settings if settings is Dictionary else {}


func _courier_minutes() -> Array[int]:
	var raw: Variant = _night_events().get("false_couriers", FALSE_COURIER_MINUTES)
	var minutes: Array[int] = []
	if raw is Array:
		for minute in raw:
			minutes.append(int(minute))
	minutes.sort()
	return minutes


static func personal_messages() -> Array:
	if StoryData.has_override(5) and StoryData.night_data(5).has("personal_messages"):
		return StoryData.personal_messages_for(5, true)
	return L10n.data(&"night_five.personal_messages", _DEFAULT_PERSONAL_MESSAGES)


func courier_minute() -> int:
	var minutes := _courier_minutes()
	return minutes[_false_courier_count] if _false_courier_count < minutes.size() else 999


func knock_minute() -> int:
	var settings := _event_settings("silhouette_knock")
	return int(settings.get("minute", KNOCK_MINUTE)) if bool(settings.get("enabled", false)) else 999


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.merge({
		"basement_sleeper_until": basement_sleeper_until,
		"basement_police_at": basement_police_at,
		"patrol_for_stalker": _patrol_for_stalker,
		"stalker_stage": stalker_stage,
		"stalker_advance_at": stalker_advance_at,
		"false_courier_count": _false_courier_count,
		"blue_cat_n5_sent": _blue_cat_n5_sent,
	})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	basement_sleeper_until = data.get("basement_sleeper_until", -1)
	basement_police_at = data.get("basement_police_at", -1)
	stalker_stage = data.get("stalker_stage", 0)
	stalker_advance_at = data.get("stalker_advance_at", -1)
	_patrol_for_stalker = data.get("patrol_for_stalker", stalker_stage != 0)
	if not data.has("patrol_for_stalker") and _patrol_for_stalker and stalker_stage == 1 and basement_police_at != -1:
		basement_police_at += basement_patrol_travel_minutes() - DispatchSession.TRAVEL_MINUTES.police
	_false_courier_count = data.get("false_courier_count", 0)
	_blue_cat_n5_sent = data.get("blue_cat_n5_sent", 0)


func begin() -> void:
	# Night 5's generator threat is the basement intruder on Camera 03 (plus queue/lock overloads),
	# so skip Night 2's scripted 3:16 AM outage.
	if not scene_events.has("generator_reset_at"):
		scene_events.generator_reset_at = -999
	super.begin()
	session.case_declined.connect(_on_case_declined_n5)


func can_start_false_delivery(now: int) -> bool:
	var target_minute := courier_minute()
	if now < target_minute or now >= DispatchSession.SHIFT_END:
		return false
	return not courier_at_door() and not intruder_in_corridor() and stalker_stage == 0 \
		and (shop.entrance_order().is_empty() or now >= target_minute + ENTRANCE_GRACE_MINUTES)


func _start_scheduled_courier(now: int) -> void:
	_false_courier_count += 1
	super._start_scheduled_courier(now)


func basement_sleeper_active() -> bool:
	return basement_sleeper_until != -1 and session.minute < basement_sleeper_until and not session.is_ended()


func stalker_on_stairs() -> bool:
	return stalker_stage == 1 and not session.is_ended()


func can_call_basement_patrol() -> bool:
	return basement_police_at == -1 and not session.dispatch_suspended and not session.is_ended() \
		and (basement_sleeper_active() or stalker_on_stairs())


func request_basement_police() -> void:
	if not can_call_basement_patrol():
		return
	_patrol_for_stalker = stalker_on_stairs()
	basement_police_at = session.minute + basement_patrol_travel_minutes()
	var msg := L10n.t("На служебной лестнице у диспетчерской посторонний. Срочно пришлите патруль.") if _patrol_for_stalker \
		else L10n.t("В подвале у служебной лестницы бездомный. Пришлите патруль, пока он не добрался до генератора.")
	session.add_police_message("Dispatcher", msg)
	presentation_changed.emit()
	session.changed.emit()


func basement_patrol_travel_minutes() -> int:
	# A local intercept has a reaction window even with the editor's shortest threat durations.
	if _patrol_for_stalker:
		return mini(STALKER_PATROL_MINUTES, _stalker_duration() - 2)
	return mini(DispatchSession.TRAVEL_MINUTES.police, _basement_duration() - 2)


func _basement_duration() -> int:
	return maxi(10, int(_event_settings("basement_sleeper").get("duration", BASEMENT_SLEEPER_DURATION)))


func _stalker_duration() -> int:
	return maxi(4, int(_event_settings("stalker").get("stairs_minutes", STALKER_STAIRS_MINUTES)))


func _start_basement_sleeper(now: int) -> void:
	scene_events.basement_sleeper = true
	basement_sleeper_until = now + _basement_duration()
	visitor_changed.emit(2, true)
	session.notice.emit("Cameras", "channel/2", L10n.t("Бездомный в подвале"),
		L10n.t("На камере 03 человек возле генератора. Вызови патруль, иначе он повредит оборудование."))


func _clear_basement_sleeper(damaged: bool) -> void:
	basement_sleeper_until = -1
	surveillance.set_feed(2, null)
	visitor_changed.emit(2, false)
	if damaged and not outage:
		session.notice.emit("Cameras", "channel/2", L10n.t("Генератор повреждён"),
			L10n.t("Бездомный в подвале задел проводку генератора. Питание выбило — спустись и запусти его вручную."))
		_start_outage("basement_intruder")


func _start_stalker(now: int) -> void:
	scene_events.stalker_started = true
	stalker_stage = 1
	stalker_advance_at = now + _stalker_duration()
	visitor_changed.emit(2, true)
	session.notice.emit("Cameras", "channel/2", L10n.t("Движение на служебной лестнице"),
		L10n.t("На камере 03 силуэт. Он поднимается к коридору — вызови патруль или приготовься держать дверь."))


func _advance_stalker() -> void:
	if stalker_stage == 1:
		stalker_stage = 2
		stalker_advance_at = -1
		visitor_changed.emit(2, false)
		attacker_outfit = "coat"
		office_until = session.minute + OFFICE_MINUTES
		visitor_changed.emit(1, true)
		session.notice.emit("Cameras", "channel/1", L10n.t("Шаги в коридоре"),
			L10n.t("Кто-то вышел с лестницы в коридор и идёт к диспетчерской. Встань из-за стола и иди держать дверь."))


func _basement_patrol_arrived() -> void:
	basement_police_at = -1
	var for_stalker := _patrol_for_stalker
	_patrol_for_stalker = false
	if not for_stalker and basement_sleeper_active():
		_clear_basement_sleeper(false)
		session.add_police_message("Police Desk", L10n.t("Патруль вывел бездомного из подвала. Генератор не пострадал."))
	elif for_stalker and stalker_on_stairs():
		stalker_stage = 0
		stalker_advance_at = -1
		visitor_changed.emit(2, false)
		session.add_police_message("Police Desk", L10n.t("Патруль проверил служебную лестницу и прогнал постороннего."))
	else:
		session.add_police_message("Police Desk", L10n.t("Патруль осмотрел подвал и лестницу. Никого не обнаружено."))
	presentation_changed.emit()
	session.changed.emit()


func _entrance_patrol_arrived() -> void:
	if stalker_stage == 2 and intruder_in_corridor():
		stalker_stage = 0
		stalker_advance_at = -1
	super._entrance_patrol_arrived()


func _stop_siege() -> void:
	if stalker_stage >= 2:
		stalker_stage = 0
		stalker_advance_at = -1
	super._stop_siege()


func _scenario_tick(now: int) -> void:
	super._scenario_tick(now)
	if automatic_story:
		_tick_scheduled_events(now)
	if basement_police_at != -1 and now >= basement_police_at:
		_basement_patrol_arrived()
	if basement_sleeper_until != -1 and now >= basement_sleeper_until:
		_clear_basement_sleeper(true)
	var stalker := _event_settings("stalker")
	if automatic_story and bool(stalker.get("enabled", true)) and now >= int(stalker.get("minute", STALKER_MINUTE)) \
			and not scene_events.has("stalker_started") \
			and not courier_at_door() and not intruder_in_corridor() and not basement_sleeper_active():
		_start_stalker(now)
	if stalker_stage == 1 and stalker_advance_at != -1 and now >= stalker_advance_at:
		_advance_stalker()


func _tick_scheduled_events(now: int) -> void:
	var outage_settings := _event_settings("outage")
	if bool(outage_settings.get("enabled", false)) and now >= int(outage_settings.get("minute", SCHEDULED_OUTAGE_MINUTE)) \
			and not outage and not scene_events.has("n5_scheduled_outage") and now < DispatchSession.SHIFT_END:
		scene_events.n5_scheduled_outage = true
		_start_outage()
	var faults: Variant = _night_events().get("camera_faults", [])
	if faults is Array:
		for fault in faults:
			if fault is Dictionary and int(fault.get("minute", 160)) == now:
				var index := clampi(int(fault.get("camera", 1)), 0, SurveillanceSystem.CHANNELS.size() - 1)
				_paused_feeds.erase(index)
				surveillance.set_online(index, false)
	var messages := personal_messages()
	while _blue_cat_n5_sent < messages.size() and now >= int(messages[_blue_cat_n5_sent].get("minute", 120)):
		var beat := _blue_cat_n5_sent
		_blue_cat_n5_sent += 1
		blue_cat_n5_due.emit(beat)
	var sleeper := _event_settings("basement_sleeper")
	if bool(sleeper.get("enabled", true)) and now >= int(sleeper.get("minute", BASEMENT_SLEEPER_MINUTE)) \
			and not scene_events.has("basement_sleeper") and stalker_stage == 0:
		_start_basement_sleeper(now)


func _on_case_declined_n5(case_id: String) -> void:
	var record := session.case_by_id(case_id)
	if record.get("source_id") == RODEO:
		scene_events.rodeo_outcome = "declined"
		scene_events.rodeo_repeat = true


func _dispatch_arrived(action: Dictionary) -> void:
	if action.source_id not in [MILES, RODEO]:
		super._dispatch_arrived(action)
		return
	if action.destination != "correct" or session.case_by_id(action.case_id).get("status") == "Closed":
		return
	var police: bool = action.service == "police"
	if action.source_id == MILES:
		if police:
			outcomes[MILES] = true
			scene_events.miles_police_called = true
			_finish_police_visit(action, L10n.t("Дом выгорел, внутри нашли тело женщины. Подозреваемый Майлз Миллер скрылся до приезда патруля."))
			session.settle_case(action.case_id, "resolved")
		return
	if action.source_id == RODEO:
		if police:
			outcomes[RODEO] = true
			scene_events.rodeo_outcome = "police"
			scene_events.rodeo_repeat = false
			_finish_police_visit(action, L10n.t("Мужчина был пьян. Выписали штраф за пьянство в общественном месте, коня забрали. Щиток обесточили."))
			session.settle_case(action.case_id, "resolved")
		elif action.responder == "Electric 01":
			outcomes[RODEO] = true
			scene_events.rodeo_outcome = "crew"
			scene_events.rodeo_repeat = true
			session.add_crew_message(action.responder, "Crew", L10n.t("Щиток собрали, свет на этаже вернулся. Хозяин коня остался в квартире — думаю, он ещё вернётся к этой идее."), action.case_id)
			session.settle_case(action.case_id, "resolved")
		else:
			_fail_crew_dispatch(action, L10n.t("Тут разбит электрощиток, трубы целы. Нужны электрики или полиция. Возвращаемся."))


func _end_shift() -> void:
	var rodeo_case := _record_for(RODEO)
	if not rodeo_case.is_empty() and not scene_events.has("rodeo_outcome"):
		scene_events.rodeo_repeat = true
	super._end_shift()
