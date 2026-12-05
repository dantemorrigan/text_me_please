class_name NightOne
extends Node

signal presentation_changed
signal doze(deep: bool)
signal misperception(kind: FatigueCue)
signal supply_warning(need: String, title: String, detail: String)
signal supply_used(id: String)
signal personal_message_due

const REAL_SHIFT_SECONDS := 9 * 60 + 30
const CASE_PAY := 1000
const COMPLETE_SHIFT_BONUS := 500
const MINUTE_SECONDS := float(REAL_SHIFT_SECONDS) / DispatchSession.SHIFT_END
const INTRO_DELAY_SECONDS := 1.2
const CAT := "n1-cat"
const FIRST_CASE_MINUTE := 30
const POST_BRIEF_DELAY_MINUTES := 4
const CAT_GUIDE_END_MINUTE := 95
const INTRO := "n1-briefing"
const DEBRIEF := "n1-debrief"
const DEBRIEF_MINUTE := 326
const PERSONAL_MESSAGE_MINUTE := 250
const RESIDENT_RING_MINUTES := 18
const SUPPLIES_MINUTE := 180
const URGENT_CHAT_REMINDER := 22
const ROUTINE_CHAT_REMINDER := 36
const CREW_CHAT_REMINDER := 12
const CHAT_REMINDER_SPACING := 9
enum FatigueCue { KNOCK, SCRATCH, BANG, WHISPER, FLOOD, ZOMBIE }
const FATIGUE_SEQUENCE := [FatigueCue.KNOCK, FatigueCue.SCRATCH, FatigueCue.WHISPER, FatigueCue.BANG]
const FLOOD_AWAKE := 44.0
const ZOMBIE_AWAKE := 37.5
const VISION_INTERVAL := 12
const _EVENTS_RU := [
	{"id": CAT, "minute": FIRST_CASE_MINUTE, "name": "Лена Уолш", "avatar": "feminine", "address": "maple-14", "street": "Мейпл-стрит, 14", "unit": "Первый этаж",
		"issue": "Кошка под лестницей", "crew": "Plumbing 01",
		"text": "Здравствуйте. Моя кошка выскочила из квартиры и забилась под лестницу на первом этаже. Она шипит и меня не подпускает. Мейпл-стрит, 14. Можете помочь?"},
	{"id": "n1-light", "minute": CAT_GUIDE_END_MINUTE, "name": "Гарольд Прайс", "avatar": "masculine", "address": "ash-6", "street": "Эш-авеню, 6", "unit": "Квартиры 2–4",
		"issue": "Нет света на этаже", "crew": "Electric 01", "phone": true,
		"text": "На Эш-авеню, 6, на втором этаже погас свет. В квартирах всё работает. У нас пожилые соседи, лестницу совсем не видно, это может плохо закончиться.",
		"done": "Свет на площадке снова горит. Спасибо, теперь можно спуститься."},
	{"id": "n1-water", "minute": 185, "name": "Марта Кинг", "avatar": "feminine", "address": "ash-27", "street": "Эш-авеню, 27", "unit": "Квартира 3",
		"issue": "Нет холодной воды", "crew": "Plumbing 01", "priority": "routine", "phone": true, "voice": "female",
		"text": "Эш-авеню, 27, третья квартира. Из холодного крана вода не идет, а горячая есть. Поможете?",
		"done": "Холодная вода пошла. Спасибо вам!"},
]
static var EVENTS: Array:
	get:
		return L10n.data(&"night_one.EVENTS", _EVENTS_RU)
const CAMERA_FAULTS := {160: 1}
const _BRIEFING_RU := [
	{"line": "Доброй ночи. Ну что, выпросил спокойную работу? Поздравляю! Теперь у тебя самые спокойные часы – до 6 утра. Заявки приходят сюда, адрес уже в обращении. Если дом звонил раньше, его прошлые заявки будут в «Справочнике».",
		"app": "Dispatch", "label": "Диспетчерская", "steps": [
			{"target": "dispatch/queue", "tip": "Слева очередь заявок. Пока она пуста: первая заявка придёт сама после инструктажа. Цифра на строке — непрочитанные сообщения."},
			{"target": "dispatch/chat", "tip": "Когда поступит заявка, нажми на неё в очереди. Здесь откроется переписка с жильцом и вопросы к нему."},
			{"target": "dispatch/card", "tip": "Справа адрес и контакты. Здесь же твоя заметка и кнопка отправки бригады."},
		]},
	{"line": "У нас дежурят электрики и сантехники. Бригады сами добираются до адреса и возвращаются на базу. Уточнения от жильцов передавай им в чат.",
		"app": "Crews", "label": "Бригады", "steps": [
			{"target": "crews/plumber", "tip": "Слева список бригад и их статусы. Выбери «Сантехники 01», чтобы открыть карточку бригады.", "action": "select_plumber"},
			{"target": "crews/detail", "tip": "Справа заявка и чат. Здесь спрашивай о выезде и передавай детали, которые сообщил жилец."},
		]},
	{"line": "Теперь камеры. Первая смотрит на улицу, вторая в коридор. Прежде чем открыть дверь, проверь, кто за ней.",
		"app": "Cameras", "label": "Камеры", "steps": [
			{"target": "camera/1", "tip": "Вкладки переключают изображение и управление. Нажми «Камера 02», чтобы посмотреть коридор.", "action": "select_camera_02"},
			{"target": "camera/signal", "tip": "Здесь статус выбранной камеры. Если пропал сигнал, ниже есть кнопка её перезагрузки."},
			{"target": "camera/door", "tip": "Этот блок открывает и запирает дверь выбранного канала. Наружная дверь — на камере 01."},
		]},
	{"line": "И последнее. Смена длинная, следи за собой: вода, еда и сон. В каморке есть немного запасов, на эту ночь хватит. Магазин с доставкой подключу тебе завтра.",
		"app": "Dispatch", "label": "Потребности", "steps": [
			{"target": "desktop/needs", "tip": "Это твоё состояние. Кружка — бодрость, бутерброд — сытость, стакан — вода. Батарейки садятся всю смену."},
			{"target": "desktop/needs", "tip": "Жёлтая батарейка — пора сделать перерыв. Красная мигает — начнёшь засыпать и видеть то, чего нет. Наведи курсор на значки, чтобы увидеть точные шкалы.",
				"touch_tip": "Жёлтая батарейка — пора сделать перерыв. Красная мигает — начнёшь засыпать и видеть то, чего нет. Точные шкалы увидишь у столика с запасами."},
			{"target": "desktop/stand", "tip": "Нажми «Встать из-за стола» и подойди к столику с запасами. Вода — от жажды, бутерброд — от голода, кофе — от сна."},
		]},
]
static var BRIEFING: Array:
	get:
		return L10n.data(&"night_one.BRIEFING", _BRIEFING_RU)
const _CAT_QUESTIONS_RU := {
	"looks": ["Как выглядит кошка?", "Чёрная, на груди белое пятнышко. Зовут Плюша. На голос отзывается, если тихо позвать.",
		"Передать приметы кошки", "Кошка чёрная с белым пятном на груди. Тихо позовите её по кличке Плюша.", true],
	"stay": ["Останьтесь у лестницы до приезда бригады.", "Хорошо, я подожду на первом этаже. Возьму её переноску и не буду лезть под лестницу.",
		"Передать, где ждёт Лена", "Лена ждёт у лестницы на первом этаже. У неё переноска."],
}
static var CAT_QUESTIONS: Dictionary:
	get:
		return L10n.data(&"night_one.CAT_QUESTIONS", _CAT_QUESTIONS_RU)
const _RESIDENT_QUESTIONS_RU := {
	"n1-light": [
		["Где именно темно?", "На площадке второго этажа. В квартирах свет есть.",
			"Передать, где пропал свет", "Света нет на площадке второго этажа. В квартирах электропитание есть.", true],
		["Можете встретить электриков?", "Да, подожду бригаду у входа с фонариком.",
			"Передать, где ждёт Гарольд", "Гарольд ждёт у входа с фонариком."],
	],
	"n1-water": [
		["У соседей тоже нет воды?", "У соседки на площадке тоже. Горячая у обеих идёт как обычно.",
			"Передать, где нет воды", "Холодной воды нет в двух квартирах на площадке. Горячая идёт как обычно.", true],
		["Можете встретить сантехников?", "Могу. Спущусь к двери и покажу, где моя квартира.",
			"Передать, где ждёт Марта", "Марта встретит вас у двери и покажет, где её квартира."],
	],
}
static var RESIDENT_QUESTIONS: Dictionary:
	get:
		return L10n.data(&"night_one.RESIDENT_QUESTIONS", _RESIDENT_QUESTIONS_RU)
const _NEED_WARNINGS_RU := {
	"thirst": ["Хочется пить", "Сильная жажда", "Пересохло горло. В «Запасах» можно выпить воды."],
	"full": ["Голод", "Сильный голод", "Пора перекусить. Проверь еду в «Запасах»."],
	"awake": ["Клонит в сон", "Почти засыпаешь", "Тяжелеют веки. Кофе из «Запасов» поможет взбодриться."],
}
static var NEED_WARNINGS: Dictionary:
	get:
		return L10n.data(&"night_one.NEED_WARNINGS", _NEED_WARNINGS_RU)
const _SUPPLIES_RU := [
	{"id": "water", "label": "Выпить воду", "need": "thirst", "gain": 42.0},
	{"id": "coffee", "label": "Выпить кофе", "need": "awake", "gain": 54.0},
	{"id": "food", "label": "Съесть сэндвич", "need": "full", "gain": 44.0},
]
static var SUPPLIES: Array:
	get:
		return L10n.data(&"night_one.SUPPLIES", _SUPPLIES_RU)
var carried_cases: Array[Dictionary] = []
var session: DispatchSession
var shop: ShopAccount
var surveillance: SurveillanceSystem
var clock: Timer
var brief_step := -1
var demo_viewed := false
var demo_step := 0
var summary_ready := false
var summary_wage := 0
var score := 0
var stamina := {"awake": 100.0, "thirst": 100.0, "full": 100.0}
var outcomes: Dictionary[String, bool] = {}
var _offered: Dictionary[String, bool] = {}
var _cat_asked: Dictionary[String, bool] = {}
var _warning_levels: Dictionary[String, int] = {}
var _finished_briefing := false
var _paused_brief_step := -1
var _manual_briefing := false
var _debrief_due := false
var _last_minute := 0
var _next_doze := 188
var _next_misperception := SUPPLIES_MINUTE
var _next_chat_reminder := 0
var _vision_stage := 0
var _next_vision := SUPPLIES_MINUTE
var can_show_vision: Callable
## (thread) -> bool: the caller is still typing an answer, so the next question has to wait.
var resident_busy: Callable
var _fatigue_cue := 0
var _boss_callback := ""
var debrief_blocked: Callable
var _intro_due := false
var _intro_timer: Timer
var _intro_delay := INTRO_DELAY_SECONDS
var _first_case_due := -1
var automatic_story := true


func briefing() -> Array:
	if StoryData.has_override(1):
		return StoryData.briefing_for(1)
	return BRIEFING


func incidents() -> Array:
	if StoryData.has_override(1):
		return StoryData.incidents_for(1) + carried_cases
	return EVENTS + carried_cases


func caller_avatar(source_id: String) -> String:
	if source_id in [INTRO + "-chat", DEBRIEF + "-chat"]:
		return "masculine"
	for event: Dictionary in incidents():
		if event.id == source_id:
			return event.get("avatar", "neutral")
	return "neutral"


func first_case_minute() -> int:
	if StoryData.has_override(1):
		var list := StoryData.incidents_for(1)
		return int(list[0].get("minute", FIRST_CASE_MINUTE)) if not list.is_empty() else FIRST_CASE_MINUTE
	return FIRST_CASE_MINUTE


func resident_questions(source_id: String) -> Array:
	if source_id == CAT:
		return []
	if StoryData.has_override(1):
		var qs := StoryData.questions_for(1)
		if qs.has(source_id):
			return qs[source_id]
	return RESIDENT_QUESTIONS.get(source_id, [])


func _cat_questions() -> Dictionary:
	if StoryData.has_override(1):
		var raw: Array = StoryData.questions_for(1).get(CAT, [])
		var mapped: Dictionary = {}
		var names: Array[String] = ["looks", "stay"]
		for i in range(raw.size()):
			var key: String = names[i] if i < names.size() else "q%d" % i
			mapped[key] = raw[i]
		return mapped
	return CAT_QUESTIONS


func handoff_cases() -> Array[Dictionary]:
	var queued: Array[Dictionary] = []
	for event: Dictionary in incidents():
		if event.get("priority") != "routine":
			continue
		var id: String = session.incoming.get(event.id, {}).get("case_id", "")
		var record := session.case_by_id(id)
		if not record.is_empty() and (record.status != "Closed" or record.get("resolution") == "handoff"):
			var carry := event.duplicate(true)
			carry.minute = 65 + queued.size() * 15
			carry.phone = false
			carry.carried = true
			carry.note = record.issue
			queued.append(carry)
	return queued


func _set_case_priority(event: Dictionary) -> void:
	var source: Dictionary = session.incoming.get(event.id, {})
	var record := session.case_by_id(source.get("case_id", ""))
	if record.is_empty() or not str(record.get("priority", "")).is_empty():
		return
	record.priority = event.get("priority", "shift")
	record.carried = event.get("carried", false)
	if event.get("no_crew", false):
		record.no_crew = true
	var response_window: int = event.get("window", 0)
	record.deadline = mini(DispatchSession.SHIFT_END, int(source.minute) + response_window) if response_window > 0 else 0


func _expire_urgent(now: int) -> void:
	for event: Dictionary in incidents():
		if not event.has("expiry") or outcomes.has(event.id):
			continue
		var id: String = session.incoming.get(event.id, {}).get("case_id", "")
		var record := session.case_by_id(id)
		if record.is_empty() or record.status == "Closed" or now < int(record.get("deadline", DispatchSession.SHIFT_END)):
			continue
		if event.get("police", false) and session.has_active_police_report(id):
			continue
		var responding := session.dispatch_actions.any(func(action: Dictionary) -> bool:
			return (action.service == "crew" and action.case_id == id and action.destination == "correct"
				and action.state in ["en_route", "on_site"]
				and (event.get("any_crew", false) or action.responder == event.get("crew")))
		)
		if responding:
			continue
		outcomes[event.id] = false
		session.add_case_message(id, "System", event.expiry)
		session.settle_case(id, "expired")


func referral_reason(case_id: String) -> String:
	return incident_reason(case_id)


func checkpoints() -> Dictionary:
	return {160: L10n.t("Поломка камеры 02"), PERSONAL_MESSAGE_MINUTE: L10n.t("Сообщение Джонни")}


func _scenario_tick(now: int) -> void:
	if not automatic_story:
		return
	if now == PERSONAL_MESSAGE_MINUTE:
		personal_message_due.emit()
	for minute in CAMERA_FAULTS:
		if _last_minute < minute and now >= minute:
			surveillance.set_online(CAMERA_FAULTS[minute], false)


func snapshot() -> Dictionary:
	return {
		"carried_cases": carried_cases, "brief_step": brief_step, "demo_viewed": demo_viewed, "demo_step": demo_step,
		"summary_ready": summary_ready, "summary_wage": summary_wage, "score": score,
		"stamina": stamina, "outcomes": outcomes, "offered": _offered, "cat_asked": _cat_asked,
		"warning_levels": _warning_levels, "finished_briefing": _finished_briefing,
		"debrief_due": _debrief_due, "next_doze": _next_doze, "boss_callback": _boss_callback,
		"next_misperception": _next_misperception, "fatigue_cue": _fatigue_cue,
		"next_chat_reminder": _next_chat_reminder,
		"vision_stage": _vision_stage, "next_vision": _next_vision,
		"intro_due": _intro_due, "intro_delay": _intro_timer.time_left if is_instance_valid(_intro_timer) else 0.0,
		"first_case_due": _first_case_due,
	}


func restore(data: Dictionary) -> void:
	carried_cases.assign(data.get("carried_cases", []))
	for event in carried_cases:
		event.text = event.text.trim_prefix(DispatchSession.LEGACY_HANDOFF_PREFIX)
	brief_step = data.brief_step
	demo_viewed = data.demo_viewed
	demo_step = data.demo_step
	summary_ready = data.summary_ready
	summary_wage = data.summary_wage
	score = data.score
	stamina = data.stamina
	outcomes.assign(data.outcomes)
	_offered.assign(data.offered)
	_cat_asked.assign(data.cat_asked)
	_warning_levels.assign(data.warning_levels)
	_finished_briefing = data.finished_briefing
	_debrief_due = data.debrief_due
	_last_minute = session.minute
	_next_doze = data.next_doze
	_next_misperception = data.get("next_misperception", SUPPLIES_MINUTE)
	_next_chat_reminder = data.get("next_chat_reminder", 0)
	_vision_stage = data.get("vision_stage", 0)
	_next_vision = data.get("next_vision", SUPPLIES_MINUTE)
	_fatigue_cue = data.get("fatigue_cue", 0)
	_boss_callback = data.boss_callback
	_intro_due = data.intro_due
	_intro_delay = data.intro_delay
	_first_case_due = int(data.get("first_case_due", -1))
	for event: Dictionary in incidents():
		_set_case_priority(event)
	for action in session.dispatch_actions:
		if action.service == "crew" and action.state == "finished" and outcomes.has(action.source_id):
			var record := session.case_by_id(action.case_id)
			if record.get("status") == "Closed" and not record.has("resolution"):
				record.resolution = "resolved" if outcomes[action.source_id] else "failed"


func begin() -> void:
	session.crew_assignment_review = _crew_assignment_refusal
	session.shift_end_hold = shift_end_hold
	clock.stop()
	clock.wait_time = MINUTE_SECONDS
	session.clock_changed.connect(_tick)
	session.dispatch_resolved.connect(_dispatch_arrived)
	session.call_changed.connect(_call_changed)
	session.call_declined.connect(_call_declined)
	session.case_declined.connect(_skip_declined_briefing)
	surveillance.changed.connect(func() -> void: presentation_changed.emit())
	if not session.is_ended():
		if (not GameSettings.tutorial_enabled() or briefing().is_empty()) and not _finished_briefing:
			_finished_briefing = true
		if automatic_story and _intro_delay > 0.0 and not _finished_briefing:
			_intro_timer = Timer.new()
			_intro_timer.one_shot = true
			add_child(_intro_timer)
			_intro_timer.timeout.connect(func() -> void:
				# A briefing skipped during the delay must not still ring.
				_intro_due = not _finished_briefing
				try_scheduled_call()
				_intro_timer.queue_free()
			)
			_intro_timer.start(_intro_delay)
		clock.start()
		_call_changed()


func try_scheduled_call() -> void:
	if not session.call.is_empty() or session.is_ended():
		return
	if _debrief_due:
		if debrief_blocked.is_valid() and debrief_blocked.call():
			return
		_debrief_due = false
		_boss_call(DEBRIEF)
	elif _intro_due and session.minute < first_case_minute():
		_intro_due = false
		_boss_call(INTRO)


func _boss_call(tag: String) -> void:
	session.start_call("Incoming", L10n.t("Начальник"), false, tag, {"internal": true, "voice": "boss"})


func can_resume_briefing() -> bool:
	return not briefing().is_empty() and not session.is_ended() and session.call.is_empty()


func resume_briefing() -> bool:
	if not can_resume_briefing():
		return false
	var chapter := _paused_brief_step if _paused_brief_step >= 0 and _paused_brief_step < briefing().size() else 0
	_paused_brief_step = -1
	_manual_briefing = true
	developer_briefing(chapter, false)
	session.connect_call()
	presentation_changed.emit()
	return true


func is_briefing_active() -> bool:
	return not _finished_briefing and brief_step >= 0 and brief_step < briefing().size() \
		and session.call.get("tag") == INTRO and session.call.get("status") == "Connected"


func developer_briefing(chapter: int, debrief: bool = false) -> void:
	_intro_due = false
	_debrief_due = false
	if is_instance_valid(_intro_timer):
		_intro_timer.stop()
	if not debrief:
		_finished_briefing = false
		brief_step = chapter
	_boss_call(DEBRIEF if debrief else INTRO)


func developer_offer(event: Dictionary) -> bool:
	if session.incoming.has(event.id) or (event.get("phone", false) and not session.call.is_empty()):
		return false
	_offer(event)
	_set_case_priority(event)
	presentation_changed.emit()
	return session.incoming.has(event.id)


func is_boss_call() -> bool:
	return session.call.get("tag", "") in [INTRO, DEBRIEF]


func _call_declined(call_data: Dictionary) -> void:
	if call_data.tag not in [INTRO, DEBRIEF]:
		return
	if call_data.tag == INTRO:
		skip_briefing()
	presentation_changed.emit()


func can_call_boss(case_id: String) -> bool:
	return not _boss_callback.is_empty() and session.call.is_empty() \
		and session.case_by_id(case_id).get("source_id") == _boss_callback + "-chat"


func call_boss() -> void:
	if _boss_callback.is_empty() or not session.call.is_empty():
		return
	var tag := _boss_callback
	if session.start_call("Outgoing", L10n.t("Начальник"), false, tag, {"internal": true, "voice": "boss"}):
		_boss_callback = ""
		session.connect_call()


func _call_changed() -> void:
	if (_intro_due or _debrief_due) and session.call.is_empty():
		try_scheduled_call.call_deferred()
	if session.call.get("status") != "Connected" or not session.call.messages.is_empty():
		return
	_on_connected.call_deferred(session.call.get("tag", ""))


func _on_connected(tag: String) -> void:
	if session.call.get("tag") != tag or session.call.get("status") != "Connected" or not session.call.messages.is_empty():
		return
	match tag:
		INTRO:
			_show_brief(maxi(0, brief_step))
		DEBRIEF:
			var completed := _count_successes()
			var line := L10n.t("Хорошая работа. К этому часу ты обработал все заявки.")
			if completed < incidents().size():
				line = L10n.t("К этому часу успешно отработано %d из %d вызовов. Оставшиеся заявки попадут в журнал.") % [completed, incidents().size()]
			_say(line + L10n.t(" Дорабатывай до шести. Итоги и выплата откроются автоматически."))
		_:
			for event: Dictionary in incidents():
				if event.id == tag and event.get("phone", false):
					session.add_call_line("Resident", event.text)
					break


func _say(line: String) -> void:
	session.add_call_line(L10n.t("Начальник"), line)


func _show_brief(step: int) -> void:
	if step >= briefing().size():
		_paused_brief_step = -1
		brief_step = -1
		skip_briefing()
		return
	brief_step = step
	demo_viewed = false
	demo_step = 0
	_say(briefing()[step].line)
	presentation_changed.emit()


func brief_demo() -> Dictionary:
	if (demo_viewed and brief_step >= 0 and brief_step < briefing().size()
			and session.call.get("tag") == INTRO and session.call.get("status") == "Connected"):
		return briefing()[brief_step]
	return {}


func next_demo_step() -> void:
	var chapter := brief_demo()
	if chapter.is_empty():
		return
	if demo_step + 1 == chapter.steps.size():
		finish_brief_step()
	else:
		demo_step += 1
		presentation_changed.emit()


func finish_brief_step() -> void:
	if session.call.get("status") == "Connected" and session.call.get("tag") == INTRO:
		_show_brief(brief_step + 1)


func skip_briefing() -> void:
	if _finished_briefing:
		return
	if brief_step >= 0 and brief_step < briefing().size() and _paused_brief_step < 0:
		_paused_brief_step = brief_step
	_finished_briefing = true
	_manual_briefing = false
	_intro_due = false
	if is_instance_valid(_intro_timer):
		_intro_timer.stop()
	demo_viewed = false
	if _boss_callback == INTRO:
		_boss_callback = ""
	if session.call.get("tag") == INTRO:
		session.end_call()
	if automatic_story and session.minute < first_case_minute():
		_first_case_due = mini(first_case_minute(), session.minute + POST_BRIEF_DELAY_MINUTES)
	presentation_changed.emit()


func _skip_declined_briefing(case_id: String) -> void:
	if session.case_by_id(case_id).get("source_id") == INTRO + "-chat":
		skip_briefing()


func failed() -> bool:
	return false


## An emergency that keeps the shift open past 6:00; see DispatchSession.shift_end_hold.
func shift_end_hold() -> Dictionary:
	return {}


func _offer(event: Dictionary, allow_call: bool = true) -> void:
	var id: String = event.id
	if _offered.has(id):
		return
	var details := {"name": event.name, "unit": event.unit, "voice": event.get("voice", "male"), "fallback": event.text,
		"missed_after_minutes": RESIDENT_RING_MINUTES,
		"priority": event.get("priority", "shift"), "window": event.get("window", 0), "carried": event.get("carried", false),
		"police": event.get("police", false), "no_crew": event.get("no_crew", false),
		"reported_address_id": event.address, "reported_address": event.street, "target_address_id": event.address}
	var sent := false
	if allow_call and event.get("phone", false) and session.call.is_empty():
		sent = session.start_call("Incoming", event.name, false, id, details)
	if not sent:
		sent = session.receive_chat(id, details, event.text)
	if sent:
		_offered[id] = true
		if not str(event.get("note", "")).is_empty():
			session.set_case_note(session.incoming[id].case_id, event.note)


func questions(case_id: String) -> Dictionary:
	if session.case_by_id(case_id).get("source_id", "") != CAT or outcomes.has(CAT):
		return {}
	var available := _cat_questions().duplicate()
	for key in _cat_asked:
		available.erase(key)
	# A question already sent is gone at once, even while the answer is still being typed.
	for message: Dictionary in session.case_by_id(case_id).get("messages", []):
		if message.role == "Dispatcher":
			for key in available.keys():
				if available[key][0] == message.text:
					available.erase(key)
	return available


func ask_cat(case_id: String, key: String) -> void:
	var table := _cat_questions()
	if not questions(case_id).has(key) or resident_waiting(case_id):
		return
	var lines: Array = table[key]
	session.add_case_message(case_id, "Dispatcher", lines[0])


func cat_answer(case_id: String, key: String) -> String:
	var table := _cat_questions()
	if session.case_by_id(case_id).get("source_id", "") != CAT or outcomes.has(CAT) \
			or not table.has(key) or _cat_asked.has(key):
		return ""
	_cat_asked[key] = true
	return table[key][1]


func incident_reason(case_id: String) -> String:
	var source_id: String = session.case_by_id(case_id).get("source_id", "")
	for event: Dictionary in incidents():
		if event.id == source_id:
			return event.issue
	return L10n.t("Обращение жильца")


func resident_prompts(case_id: String) -> Array[String]:
	var record := session.case_by_id(case_id)
	var prompts: Array[String] = []
	if record.is_empty() or record.status == "Closed" or session.is_ended():
		return prompts
	var used := PackedStringArray()
	for history in [record.call_transcript, record.messages]:
		for message: Dictionary in history:
			if message.role == "Dispatcher":
				used.append(message.text)
	for entry: Array in resident_questions(record.source_id):
		if entry[0] not in used:
			prompts.append(entry[0])
	return prompts


## One question at a time: the caller answers the last one before the next can be sent.
func resident_waiting(case_id: String, phone: bool = false) -> bool:
	if not resident_busy.is_valid():
		return false
	var thread := "resident-call/" + str(session.call.get("serial", "")) if phone else "case/" + case_id
	return bool(resident_busy.call(thread))


func ask_resident(case_id: String, text: String, phone: bool = false) -> void:
	if text not in resident_prompts(case_id) or resident_waiting(case_id, phone):
		return
	if not phone:
		session.add_case_message(case_id, "Dispatcher", text)
	elif session.call.get("source_id", "") == session.case_by_id(case_id).source_id:
		session.add_call_line("Dispatcher", text)


func resident_answer(case_id: String, line: String) -> String:
	var source_id: String = session.case_by_id(case_id).get("source_id", "")
	for entry: Array in resident_questions(source_id):
		if line == DispatchLanguage.normalize(entry[0]):
			return entry[1]
	return ""


func crew_updates(crew_id: String, case_id: String) -> Array[Array]:
	var action := session.active_crew_dispatch(crew_id, case_id)
	var updates: Array[Array] = []
	var record := session.case_by_id(case_id)
	if action.is_empty() or record.get("status") == "Closed" or session.is_ended():
		return updates
	for entry in _known_crew_details(record):
		if not action.details.has(entry[0]):
			updates.append(entry)
	return updates


func _known_crew_details(record: Dictionary) -> Array[Array]:
	var updates: Array[Array] = []
	var entries: Array = _cat_questions().values() if record.source_id == CAT else resident_questions(record.source_id)
	for entry: Array in entries:
		if entry.size() < 4:
			continue
		for history in [record.messages, record.call_transcript]:
			if history.any(func(message: Dictionary) -> bool:
				return message.role == "Resident" and str(message.text).contains(entry[1])
			):
				updates.append(entry)
				break
	return updates


func _crew_assignment_refusal(case_id: String, crew_id: String) -> String:
	var specialist := specialist_for_case(case_id)
	if specialist.is_empty() or specialist == crew_id:
		return ""
	for entry in _known_crew_details(session.case_by_id(case_id)):
		if entry.size() > 4 and entry[4]:
			return L10n.t("По уточнению это не по нашей части. Мы остаёмся на базе. Назначьте бригаду «%s».") % tr(specialist)
	return ""


func forward_crew_update(crew_id: String, case_id: String, question: String) -> void:
	for entry in crew_updates(crew_id, case_id):
		if entry[0] == question:
			session.forward_crew_detail(crew_id, case_id, question, entry[3], entry.size() > 4 and entry[4])
			return


func specialist_for_case(case_id: String) -> String:
	var source_id: String = session.case_by_id(case_id).get("source_id", "")
	for event: Dictionary in incidents():
		if event.id == source_id:
			return event.get("crew", "")
	return ""


func reject_crew_update(crew_id: String, case_id: String, explanation: String) -> void:
	var action := session.active_crew_dispatch(crew_id, case_id)
	if not action.is_empty() and action.get("crew_review_pending", false):
		action.erase("crew_review_pending")
		_fail_crew_dispatch(action, explanation)


func _dispatch_arrived(action: Dictionary) -> void:
	if action.service != "crew" or outcomes.has(action.source_id):
		return
	for event: Dictionary in incidents():
		if event.id != action.source_id:
			continue
		var case_id: String = action.case_id
		var crew_id: String = action.responder
		if action.destination != "correct" or crew_id != event.crew:
			if action.destination == "correct":
				_fail_crew_dispatch(action, L10n.t("Это не по нашей части. Сюда нужна бригада «%s». Возвращаемся на базу.") % tr(event.crew))
			else:
				session.add_crew_message(crew_id, "Crew", L10n.t("По этому адресу вызов не подтвердился. Возвращаемся."), case_id)
				session.return_crew(crew_id)
			return
		if event.id == CAT:
			var cat_q := _cat_questions()
			var prepared: bool = (not cat_q.has("looks") or action.details.has(cat_q.looks[0])) \
				and (not cat_q.has("stay") or action.details.has(cat_q.stay[0]))
			outcomes[CAT] = prepared
			if prepared:
				session.add_crew_message(crew_id, "Crew", L10n.t("Нашли Плюшу по белому пятну, посадили в переноску и передали хозяйке."), case_id)
				session.add_case_message(case_id, "Resident", L10n.t("Плюша со мной! Спасибо вам огромное."))
				session.add_case_message(case_id, "Resident", ":smile:")
			else:
				session.add_crew_message(crew_id, "Crew", L10n.t("Кошка расцарапала одному из нас лицо и выскочила в открытую дверь. На улице её уже не видно."), case_id)
				session.add_case_message(case_id, "Resident", L10n.t("Плюша убежала на улицу…"))
				session.add_case_message(case_id, "Resident", ":cry:")
				session.settle_case(case_id, "failed")
		else:
			outcomes[event.id] = true
			session.add_case_message(case_id, "Resident", event.done)
		return


func _fail_crew_dispatch(action: Dictionary, explanation: String) -> void:
	session.add_crew_message(action.responder, "Crew", explanation, action.case_id)
	if session.has_active_police_report(action.case_id):
		for event: Dictionary in incidents():
			if event.id == action.source_id and event.get("police", false):
				session.return_crew(action.responder)
				return
	outcomes[action.source_id] = false
	session.settle_case(action.case_id, "wrong_crew")


func has_boss_debrief() -> bool:
	return true


func debrief_minute() -> int:
	return DEBRIEF_MINUTE


func _tick() -> void:
	var now := session.minute
	if session.is_ended():
		_end_shift()
		return
	if automatic_story and now >= first_case_minute() and not _finished_briefing and not _manual_briefing:
		_paused_brief_step = maxi(0, brief_step)
		skip_briefing()
	var expires: int = session.call.get("expires_minute", 0)
	if expires > 0 and now >= expires and session.call.get("status") == "Ringing":
		session.decline_call()
	var delta := now - _last_minute
	stamina.thirst = maxf(0.0, stamina.thirst - delta * 0.20)
	stamina.full = maxf(0.0, stamina.full - delta * 0.17)
	stamina.awake = maxf(0.0, stamina.awake - delta * (0.18 + (0.05 if stamina.thirst < 30.0 or stamina.full < 30.0 else 0.0)))
	if automatic_story:
		for event: Dictionary in incidents():
			var due: int = _first_case_due if _first_case_due >= 0 and event.id == CAT else int(event.minute)
			if now >= due and not session.dispatch_suspended:
				_offer(event)
	_expire_urgent(now)
	_scenario_tick(now)
	if automatic_story and has_boss_debrief() and now == debrief_minute():
		_debrief_due = true
		try_scheduled_call()
	if not session.remind_waiting_caller():
		_remind_waiting_chats(now)
	_update_supply_warnings()
	_tick_fatigue(now)
	_last_minute = now
	presentation_changed.emit()


func _remind_waiting_chats(now: int) -> void:
	if session.is_ended() or session.dispatch_suspended or now < _next_chat_reminder:
		return
	for record in session.cases:
		if record.status != "Open" or session.has_active_police_report(record.id):
			continue
		if record.source_id == session.call.get("source_id") or record.id == session.call.get("context_case"):
			continue
		if _remind_case_contact(record, now):
			_next_chat_reminder = now + CHAT_REMINDER_SPACING
			return


func _remind_case_contact(record: Dictionary, now: int) -> bool:
	if not str(record.crew).is_empty():
		var trip := session.active_crew_dispatch(record.crew, record.id)
		if trip.is_empty() or trip.get("details_reminded", false) or now - int(trip.minute) < CREW_CHAT_REMINDER:
			return false
		if crew_updates(record.crew, record.id).is_empty():
			return false
		trip.details_reminded = true
		return session.add_crew_message(record.crew, "Crew", L10n.t("Есть уточнения по заявке? Если узнали что-то ещё, передайте нам."), record.id)
	if record.get("contact_reminded", false):
		return false
	var source: Dictionary = session.incoming.get(record.source_id, {})
	var delay := URGENT_CHAT_REMINDER if record.get("priority") == "urgent" else ROUTINE_CHAT_REMINDER
	if source.get("channel") == "service" and now - int(source.minute) >= delay:
		record.contact_reminded = true
		session.add_police_message("Police Desk", L10n.t("Уточните, кто займётся этой заявкой. Мы уже освободили площадку."), record.id)
		return true
	if str(record.address_id).is_empty():
		return false
	var conversation: Array = record.messages if not record.messages.is_empty() else record.call_transcript
	if conversation.is_empty():
		return false
	var latest: Dictionary = conversation.back()
	if latest.role != "Resident" or now - DispatchSession.message_minute(latest.time) < delay:
		return false
	record.contact_reminded = true
	return session.add_case_message(record.id, "Resident", L10n.t("Вы ещё на связи? Мне ждать?"))


func fatigue_tier() -> int:
	var physical := minf(stamina.thirst, stamina.full)
	if stamina.awake <= 30.0 or physical <= 22.0 or (stamina.awake <= 43.0 and physical <= 38.0):
		return 2
	return int(stamina.awake <= 45.0 or physical <= 35.0)


func _fatigue_can_interrupt() -> bool:
	return session.call.get("status") != "Connected" and not session.is_ended()


func _tick_fatigue(now: int) -> void:
	if now < SUPPLIES_MINUTE or not _fatigue_can_interrupt():
		return
	if now >= _next_vision and _vision_stage < 2:
		if _vision_stage == 0 and stamina.awake <= FLOOD_AWAKE and _vision_available(FatigueCue.FLOOD):
			_start_vision(FatigueCue.FLOOD, now)
			return
		if stamina.awake <= ZOMBIE_AWAKE and _vision_available(FatigueCue.ZOMBIE):
			_start_vision(FatigueCue.ZOMBIE, now)
			return
	var tier := fatigue_tier()
	if tier == 0:
		return
	if now >= _next_doze and (tier == 2 or stamina.awake < 43.0):
		_next_doze = now + (25 if tier == 2 else 36)
		_next_misperception = maxi(_next_misperception, now + 5)
		doze.emit(tier == 2)
	elif now >= _next_misperception:
		var first_cue := (shop.shift - 1) * 2
		var cue: FatigueCue = FATIGUE_SEQUENCE[posmod(first_cue + _fatigue_cue, FATIGUE_SEQUENCE.size())]
		_fatigue_cue = (_fatigue_cue + 1) % FATIGUE_SEQUENCE.size()
		_next_misperception = now + (12 if tier == 2 else 19) + 2 * _fatigue_cue
		misperception.emit(cue)


func _vision_available(cue: FatigueCue) -> bool:
	return not can_show_vision.is_valid() or can_show_vision.call(cue)


func _start_vision(cue: FatigueCue, now: int) -> void:
	_vision_stage = 1 if cue == FatigueCue.FLOOD else 2
	_next_vision = now + VISION_INTERVAL
	_next_misperception = maxi(_next_misperception, _next_vision)
	_next_doze = maxi(_next_doze, _next_vision)
	misperception.emit(cue)


func use_supply(index: int, local: bool = false) -> bool:
	var supply: Dictionary = SUPPLIES[index]
	var available: int = shop.local_available(supply.id) if local else shop.inventory[supply.id]
	if session.is_ended() or stamina[supply.need] >= 100.0 or available <= 0:
		return false
	stamina[supply.need] = minf(100.0, float(stamina[supply.need]) + float(supply.gain))
	if local:
		shop.consume_local(supply.id)
	else:
		shop.consume(supply.id)
	supply_used.emit(supply.id)
	_update_supply_warnings()
	presentation_changed.emit()

	return true

func _update_supply_warnings() -> void:
	for need in NEED_WARNINGS:
		var value: float = stamina[need]
		var previous: int = _warning_levels.get(need, 0)
		var level := 2 if value <= 18.0 else (1 if value <= 45.0 else 0)
		if level > previous:
			_warning_levels[need] = level
			var warning: Array = NEED_WARNINGS[need]
			supply_warning.emit(need, warning[level - 1], warning[2])
		elif value >= 58.0:
			_warning_levels.erase(need)
		elif previous == 2 and value >= 29.0:
			_warning_levels[need] = 1


func _count_successes() -> int:
	var completed := 0
	for successful in outcomes.values():
		completed += int(successful)
	return completed


func finish_shift_with_all_cases() -> void:
	skip_briefing()
	var events := incidents()
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.minute < b.minute)
	for event: Dictionary in events:
		if not session.incoming.has(event.id):
			_offer(event, false)
		var source: Dictionary = session.incoming.get(event.id, {})
		if source.is_empty():
			continue
		outcomes[event.id] = true
		session.resolve_case_for_developer(source.case_id, event.get("success_resolution", "resolved"))
	_resolve_developer_followups()
	session.finish_shift()


func _resolve_developer_followups() -> void:
	pass


func settle_shift_cases() -> void:
	for event: Dictionary in incidents():
		var record := session.case_by_id(session.incoming.get(event.id, {}).get("case_id", ""))
		if not record.is_empty() and record.status != "Closed":
			var resolution := "handoff" if event.get("priority") == "routine" else "missed"
			session.settle_case(record.id, resolution)


func _end_shift() -> void:
	if summary_ready:
		return
	clock.stop()
	settle_shift_cases()
	_debrief_due = false
	_boss_callback = ""
	score = _count_successes()
	summary_wage = _shift_pay() if shop.shift > shop.paid_shift else 0
	summary_ready = true
	shop.finish_shift(summary_wage)
	session.end_call()
	presentation_changed.emit()


func _shift_pay() -> int:
	var earned := CASE_PAY * score
	if score == incidents().size():
		earned += COMPLETE_SHIFT_BONUS
	return earned
