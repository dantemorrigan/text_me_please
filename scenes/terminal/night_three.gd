class_name NightThree
extends NightTwo

signal office_knocked
## The break-in at the dispatch-room door: pressure or time changed, or it began / ended.
signal siege_changed
## One blow against the dispatch-room door during a break-in.
signal door_blow

const COURIER_MINUTE := 226
const OUTAGE_APPROACH_MINUTES := 16
const CAMERA_WARNING_MINUTES := 8
const _ENTRANCE_KNOCK_RU := "Стук у входа"
static var ENTRANCE_KNOCK: String:
	get:
		return L10n.data(&"night_three.ENTRANCE_KNOCK", _ENTRANCE_KNOCK_RU)
const _ENTRANCE_VISITOR_RU := "За дверью говорят: «Доставка»."
static var ENTRANCE_VISITOR: String:
	get:
		return L10n.data(&"night_three.ENTRANCE_VISITOR", _ENTRANCE_VISITOR_RU)
const KNOCK_MINUTE := 272
const VISIT_MINUTES := 24
## Game minutes between the man entering the corridor and the first blow on the door: time to get there.
const OFFICE_MINUTES := 10
const REINFORCED_DOOR_DELAY := 7
## Length of the break-in in real seconds. Hold the door that long and he gives up.
const SIEGE_SECONDS := 12.0
## Pressure per second on a closed door nobody holds; at 1.0 the door gives way (≈ 5.5 s alone).
const SIEGE_RATE := 0.18
## How much one push (key press or tap) takes off the pressure.
const SIEGE_PUSH := 0.05
## A powered lock and a reinforced lock soak part of every blow, but never enough to skip the door.
const SIEGE_LOCKED_FACTOR := 0.7
const SIEGE_REINFORCED_FACTOR := 0.85
## The blows quicken towards the end: the last second hits this much harder than the first.
const SIEGE_FURY := 0.5
const SIEGE_BLOW_GAPS := [0.75, 0.95, 0.6, 1.0, 0.7, 0.85]
const RED_LEAK := "n3-red-leak"
const PARTY := "n3-party"
const BURNING := "n3-burning"
enum Silhouette { ABSENT, WAITING, SEEN, GONE }

const _CALLS_RU := [
	{"id": RED_LEAK, "minute": 61, "name": "Мартин Хейл", "avatar": "masculine", "address": "west-37",
		"street": "Уэст-стрит, 37", "unit": "Квартира 8", "issue": "Красная жидкость с потолка",
		"phone": true, "crew": "Plumbing 01", "police": true,
		"text": "Уэст-стрит, 37, восьмая квартира. В ванной с потолка капает что-то красное. Прямо в раковину. Сверху никого не слышно.",
		"done": "Пятно перестало расти. Сантехники сказали, что наверху опрокинули банку краски. Спасибо, что прислали их."},
	{"id": "n3-no-heat", "minute": 110, "name": "Дана Брукс", "avatar": "feminine", "address": "west-14",
		"street": "Уэст-стрит, 14", "unit": "Квартира 5", "issue": "Батареи остыли", "crew": "Plumbing 01",
		"text": "На Уэст-стрит, 14, батареи ледяные. У соседей снизу то же самое.",
		"done": "Тепло вернулось. Спасибо, что прислали людей."},
	{"id": PARTY, "minute": 140, "name": "Лорен Прайс", "avatar": "feminine", "address": "oak-25",
		"street": "Оук-роуд, 25", "unit": "Квартира 12", "issue": "Шумная вечеринка",
		"priority": "urgent", "window": 62, "any_crew": true, "police": true,
		"text": "Оук-роуд, 25, музыка из двенадцатой. Компания подростков, орут уже второй час. Они утром разойдутся, а мне через два часа вставать.",
		"expiry": "Музыка стихла. Жительница говорит, что подростки разбежались ещё до приезда помощи."},
	{"id": BURNING, "minute": 183, "name": "Мэй Фишер", "avatar": "feminine", "address": "park-8",
		"street": "Парк-авеню, 8", "unit": "Квартира 4", "issue": "Запах гари из квартиры",
		"phone": true, "voice": "female", "crew": "Electric 01", "police": true,
		"priority": "urgent", "window": 65,
		"text": "Парк-авеню, 8. От четвёртой квартиры несёт гарью. Похоже на жжёную кожу. Я стучала. Он обычно открывает сразу.",
		"expiry": "Соседи дозвонились в экстренную службу сами. Мужчину нашли погибшим в ванной."},
	{"id": "n3-hall", "minute": 290, "name": "Нил Беннет", "avatar": "masculine", "address": "birch-19",
		"street": "Бёрч-стрит, 19", "unit": "Второй этаж", "issue": "Выбивает свет на площадке", "crew": "Electric 01",
		"text": "На Бёрч-стрит, 19, свет на площадке то загорается, то гаснет. В квартирах всё в порядке.",
		"done": "Освещение починили. Больше не мигает."},
]
static var CALLS: Array:
	get:
		return L10n.data(&"night_three.CALLS", _CALLS_RU)
# Keep already registered cases from earlier builds playable in saved shifts.
const _LEGACY_CALLS_RU := [
	{"id": "n3-dark-entry", "minute": 150, "name": "Оуэн Кларк", "avatar": "masculine", "address": "oak-42",
		"street": "Оук-роуд, 42", "unit": "Подъезд", "issue": "Нет света у входа", "crew": "Electric 01",
		"text": "На Оук-роуд, 42, не горит ничего у входа. В квартирах свет есть.",
		"done": "У входа снова светло. Теперь видно ступеньки."},
	{"id": "n3-water", "minute": 198, "name": "Мэй Фишер", "avatar": "feminine", "address": "park-8",
		"street": "Парк-авеню, 8", "unit": "Подвал", "issue": "Вода льётся в подвале", "crew": "Plumbing 01",
		"priority": "urgent", "window": 49,
		"text": "На Парк-авеню, 8, под дверью подвала течёт вода. Она уже дошла до первой ступеньки.",
		"done": "Воду перекрыли. Сосед остался у двери, чтобы никто не пошёл вниз.",
		"expiry": "Воду перекрыла городская аварийная бригада. Подвал затопило."},
]
static var LEGACY_CALLS: Array:
	get:
		return L10n.data(&"night_three.LEGACY_CALLS", _LEGACY_CALLS_RU)
const _QUESTIONS_NIGHT_THREE_RU := {
	RED_LEAK: [
		["Вода течёт постоянно?", "Капает с одного шва над раковиной. Вода в кране прозрачная.",
			"Передать, откуда течёт", "Жидкость капает из шва над раковиной, водопроводная вода прозрачная.", true],
		["Что-то слышно у соседей сверху?", "Нет. У них недавно был ремонт. Я не знаю, дома ли они."],
	],
	PARTY: [
		["Есть пострадавшие?", "Я не видела. В подъезд вышел парень, его шатало. Друзья затащили его обратно."],
		["Откуда точно идёт шум?", "Из двенадцатой. Дверь напротив лестницы."],
	],
	BURNING: [
		["Видны дым или огонь?", "Дыма нет. Из-под двери свет. В ванной слышна вода.",
			"Передать, что слышно из квартиры", "Дыма не видно, в квартире горит свет и слышна вода."],
		["Отойдите от двери. Кто-нибудь отзывается?", "Я отошла на лестницу. За дверью никто не ответил."],
	],
}
static var QUESTIONS_NIGHT_THREE: Dictionary:
	get:
		return L10n.data(&"night_three.QUESTIONS_NIGHT_THREE", _QUESTIONS_NIGHT_THREE_RU)
const _SAFETY_BRIEF_RU := [
	{"line": "Про замки. Электрозамок греется, пока заперт, а когда заявки висят без бригад, вдвое быстрее: та же старая проводка. Перегреется, сработает защита: дверь закроется, но будет не заперта, и может выбить питание. Отпирай, когда у двери никого нет.",
		"app": "Monitoring", "label": "Нагрев замков", "steps": [
			{"target": "desktop/monitoring", "tip": "В «Мониторинге» у каждого замка шкала нагрева. Черта на шкале — порог, после которого он начинает перегреваться."},
		]},
	{"line": "Ещё про доставку. Вчера кто-то ходил по району с коробкой и выдавал себя за курьера. Сверь заказ, прежде чем открывать. Прогнать такого сам не сможешь: запри дверь и вызови патруль или жди, пока уйдёт. Если он уже в коридоре, беги к двери диспетчерской и держи её, пока он не уйдёт. Руками, без всякого света.",
		"app": "Cameras", "label": "Проверка доставки", "steps": [
			{"target": "camera/0", "tip": "Первая камера смотрит на наружную дверь. «Сверить заказ» проверит любого курьера по «Моим заказам»."},
			{"target": "camera/1", "tip": "Вторая камера смотрит в коридор. Когда в дверь ломятся, встань из-за стола, подойди к двери и держи её, пока удары не стихнут."},
		]},
]
static var SAFETY_BRIEF: Array:
	get:
		return L10n.data(&"night_three.SAFETY_BRIEF", _SAFETY_BRIEF_RU)
var courier_until := -1
var entrance_police_at := -1
var courier_try_at := -1
var office_until := -1
var death_minute := -1
var attacker_outfit := "courier"
var silhouette := Silhouette.ABSENT
var _courier_pried_street := false
var siege_active := false
## 0..1, how far the door has given way.
var siege_pressure := 0.0
## Real seconds of break-in left.
var siege_left := 0.0
var _blow_in := 0.0
var _blow_index := 0


func briefing() -> Array:
	if StoryData.has_override(3):
		return StoryData.briefing_for(3)
	return SAFETY_BRIEF


func locks_overheat() -> bool:
	return true


func first_case_minute() -> int:
	if StoryData.has_override(3):
		var list := StoryData.incidents_for(3)
		return int(list[0].get("minute", 61)) if not list.is_empty() else 61
	return 61


func incidents() -> Array:
	var events := (StoryData.incidents_for(3) if StoryData.has_override(3) else CALLS) + carried_cases
	for event: Dictionary in LEGACY_CALLS:
		if session.incoming.has(event.id):
			events.append(event)
	return events


func resident_questions(source_id: String) -> Array:
	if StoryData.has_override(3):
		var qs := StoryData.questions_for(3)
		if qs.has(source_id):
			return qs[source_id]
	return QUESTIONS_NIGHT_THREE.get(source_id, super.resident_questions(source_id))


func checkpoints() -> Dictionary:
	return {courier_minute(): L10n.t("Ложная доставка"), knock_minute(): L10n.t("Стук в дверь диспетчерской")}


func courier_minute() -> int:
	return COURIER_MINUTE


func knock_minute() -> int:
	return KNOCK_MINUTE


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.merge({"courier_until": courier_until, "courier_try_at": courier_try_at,
		"office_until": office_until, "death_minute": death_minute, "silhouette": silhouette,
		"entrance_police_at": entrance_police_at,
		"attacker_outfit": attacker_outfit,
		"courier_pried_street": _courier_pried_street})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	courier_until = data.get("courier_until", -1)
	courier_try_at = data.get("courier_try_at", -1)
	office_until = data.get("office_until", -1)
	entrance_police_at = data.get("entrance_police_at", -1)
	death_minute = data.get("death_minute", -1)
	attacker_outfit = data.get("attacker_outfit", "courier")
	silhouette = data.get("silhouette", Silhouette.ABSENT)
	_courier_pried_street = data.get("courier_pried_street", false)
	# A break-in is not saved: after a load it starts again from the first blow.
	_stop_siege()
	if silhouette == Silhouette.SEEN:
		silhouette = Silhouette.GONE


func begin() -> void:
	if courier_at_door():
		_visitor_feed(0, courier_feed_name())
	super.begin()


func courier_at_door() -> bool:
	return courier_until > session.minute


func intruder_in_corridor() -> bool:
	return office_until != -1 and not session.is_ended()


## Game minutes until the break-in starts, 0 once it is under way.
func minutes_to_siege() -> int:
	return maxi(0, office_until - session.minute) if office_until != -1 else 0


func visitor_at_office_door() -> bool:
	return not session.is_ended() and (intruder_in_corridor() or silhouette in [Silhouette.WAITING, Silhouette.SEEN])


func _scenario_tick(now: int) -> void:
	_tick_night_three(now)


func _tick_night_three(now: int) -> void:
	_check_line_load(now)
	if (recovery_at != -1 and now >= recovery_at) or (fallback_at != -1 and now >= fallback_at):
		_restore_power()
	if automatic_story and now == courier_minute() - CAMERA_WARNING_MINUTES and surveillance.signal_state(2) == SurveillanceSystem.SignalState.ONLINE \
			and shop.equipment_status("camera", "camera_03") == "installed":
		_stairs_warning()
	if automatic_story and can_start_false_delivery(now) and courier_until == -1 and office_until == -1:
		_start_scheduled_courier(now)
	if automatic_story and now >= knock_minute() and silhouette == Silhouette.ABSENT:
		_start_silhouette()
	if entrance_police_at != -1 and now >= entrance_police_at:
		_entrance_patrol_arrived()
	if courier_until != -1:
		if now >= courier_until:
			_clear_courier()
		elif now >= courier_try_at:
			var street := surveillance.door_state(0)
			if street == SurveillanceSystem.Door.CLOSED and _reinforced_lock("street") and not _courier_pried_street:
				_courier_pried_street = true
				courier_try_at = now + REINFORCED_DOOR_DELAY
				session.notice.emit("Cameras", "channel/0", L10n.t("Защёлка выдержала"), L10n.t("Человек дёрнул ручку и остался у входа."))
			elif street != SurveillanceSystem.Door.LOCKED:
				surveillance.force_door(0, SurveillanceSystem.Door.OPEN)
				if courier_at_door():
					_enter_corridor()
			elif not scene_events.has("courier_tried_locked"):
				scene_events.courier_tried_locked = true
				session.notice.emit("Cameras", "channel/0", L10n.t("Ломятся во входную дверь"), L10n.t("Человек у входа дёргает ручку. Замок держит."))
	if office_until != -1 and not siege_active and now >= office_until:
		_start_siege()


func shift_end_hold() -> Dictionary:
	if intruder_in_corridor():
		return {"app": "Cameras", "target": "channel/1", "title": L10n.t("Смену нельзя сдать: в коридоре посторонний"),
			"detail": L10n.t("Подойди к двери диспетчерской и держи её, пока он не уйдёт. Пост сдашь, когда коридор будет свободен.")}
	var hold := super.shift_end_hold()
	if hold.is_empty() and courier_at_door():
		return _door_hold()
	return hold


func arrival_blocked() -> bool:
	return (automatic_story and session.minute == courier_minute()) or courier_at_door() or intruder_in_corridor()


func _start_silhouette() -> void:
	silhouette = Silhouette.WAITING
	visitor_changed.emit(1, true)
	office_knocked.emit()
	session.notice.emit("Cameras", "channel/1", L10n.t("Стук в дверь диспетчерской"), L10n.t("Кто-то стучит. Проверь камеру 02 или глазок."))


## FNAF-style early warning: before a threat reaches the entrance or corridor, a figure appears on Camera 03.
func stairs_threat_active() -> bool:
	if not automatic_story or session.is_ended() or courier_until != -1 or office_until != -1:
		return false
	var target := courier_minute()
	return target < DispatchSession.SHIFT_END and session.minute >= target - 6 and session.minute < target


func _stairs_warning() -> void:
	visitor_changed.emit(2, true)
	session.notice.emit("Cameras", "channel/2", L10n.t("Движение на служебной лестнице"), L10n.t("Кто-то спускается к наружному входу. Проверь камеру 01."))


func can_start_false_delivery(now: int) -> bool:
	return now == courier_minute()


func courier_feed_name() -> String:
	return "cam_01_courier"


func courier_wait_minutes() -> int:
	return VISIT_MINUTES


func courier_try_delay() -> int:
	return 10


func _fatigue_can_interrupt() -> bool:
	return not arrival_blocked() and absi(session.minute - knock_minute()) > 4 and super._fatigue_can_interrupt()


func peek_at_silhouette() -> void:
	if silhouette == Silhouette.WAITING and not session.is_ended():
		silhouette = Silhouette.SEEN


func look_away_from_silhouette() -> void:
	if silhouette == Silhouette.SEEN:
		silhouette = Silhouette.GONE
		visitor_changed.emit(1, intruder_in_corridor())
		presentation_changed.emit()


func _dispatch_arrived(action: Dictionary) -> void:
	if action.source_id not in [RED_LEAK, PARTY, BURNING]:
		super._dispatch_arrived(action)
		return
	if action.destination != "correct" or session.case_by_id(action.case_id).get("status") == "Closed":
		return
	var police: bool = action.service == "police"
	if action.source_id == RED_LEAK:
		if not police:
			if action.responder == "Plumbing 01":
				session.add_crew_message(action.responder, "Crew", L10n.t("Нашли источник. Сосед сверху пролил красную краску. Протечку остановили."), action.case_id)
			super._dispatch_arrived(action)
			return
		_finish_police_visit(action, L10n.t("Ложный вызов для патруля. Следов преступления нет. По поводу протечки направьте сантехников."))
		return
	var text: String
	if action.source_id == PARTY:
		text = L10n.t("Когда мы постучали, подростки вылезли через окно и разбежались. В квартире нашли пакетики и остатки наркотиков. Музыку выключили.")
	elif police or action.responder == "Electric 01":
		text = L10n.t("Жилец погиб в ванной. В воде нашли фен. Причина смерти — поражение током.")
		text += L10n.t(" Квартиру опечатали.") if police else L10n.t(" Вызвали полицию.")
	else:
		_fail_crew_dispatch(action, L10n.t("Здесь нужна полиция или электрики. Запах идёт из квартиры, трубы в порядке. Возвращаемся."))
		return
	outcomes[action.source_id] = true
	if police:
		_finish_police_visit(action, text)
	else:
		session.add_crew_message(action.responder, "Crew", text, action.case_id)
	session.settle_case(action.case_id, "resolved")


func _finish_police_visit(action: Dictionary, text: String) -> void:
	session.finish_police_visit(action.responder, text)


## A visitor at the outer door who claims to be a courier, real or not.
func delivery_visitor_at_entrance() -> bool:
	return not session.is_ended() and (courier_at_door() or not shop.entrance_order().is_empty())


## The dispatcher cannot chase the false courier off alone: only a patrol removes him, or he leaves on his own.
func can_call_entrance_patrol() -> bool:
	return entrance_police_at == -1 and not session.dispatch_suspended and not session.is_ended() \
		and (delivery_visitor_at_entrance() or intruder_in_corridor())


func request_entrance_police() -> void:
	if not can_call_entrance_patrol():
		return
	entrance_police_at = session.minute + DispatchSession.TRAVEL_MINUTES.police
	var place := L10n.t("в коридоре у диспетчерской посторонний") if intruder_in_corridor() else L10n.t("у входа в диспетчерскую человек называет себя курьером")
	session.add_police_message("Dispatcher", L10n.t("Пришлите патруль: %s.") % place)
	presentation_changed.emit()
	session.changed.emit()


func _entrance_patrol_arrived() -> void:
	entrance_police_at = -1
	var text := L10n.t("Патруль осмотрел вход и коридор. Посторонних нет.")
	if intruder_in_corridor():
		office_until = -1
		_stop_siege()
		visitor_changed.emit(1, false)
		text = L10n.t("Патруль вывел из коридора мужчину с пустой коробкой. Он не назвал ни имени, ни службы доставки.")
	elif courier_at_door():
		_clear_courier()
		text = L10n.t("У входа задержали мужчину с пустой коробкой. Накладной у него нет.")
	elif not shop.entrance_order().is_empty():
		text = L10n.t("У входа настоящий курьер, накладная в порядке. Патруль уехал.")
	session.add_police_message("Police Desk", text)
	presentation_changed.emit()
	session.changed.emit()


## What «Сверить заказ» finds for the man at the door: he never matches a real order.
func false_delivery_verdict() -> String:
	for order in shop.orders:
		if order.group == "supplies" and order.delivery_shift == shop.shift and order.status in ["placed", "transit", "delayed"]:
			return L10n.t("Не совпадает: %s ещё в пути") % shop.order_caption(int(order.number))
	return L10n.t("Заказов в пути нет")


func _start_scheduled_courier(now: int) -> void:
	_start_courier(now)


func _start_courier(now: int, _test_appearance: String = "") -> void:
	scene_events.erase("courier_tried_locked")
	_courier_pried_street = false
	# Only one man stands at the door: a real courier already waiting is sent around the block.
	var waiting_order := shop.entrance_order()
	if not waiting_order.is_empty():
		shop.requeue_entrance_order(waiting_order.number, now + 1)
	courier_until = now + courier_wait_minutes()
	courier_try_at = now + courier_try_delay()
	if outage and scene_events.has("outage_started_at"):
		courier_try_at = maxi(courier_try_at, int(scene_events.outage_started_at) + OUTAGE_APPROACH_MINUTES)
		courier_until = maxi(courier_until, courier_try_at + 4)
	_visitor_feed(0, courier_feed_name())
	visitor_changed.emit(0, true)
	session.notice.emit("Cameras", "channel/0", ENTRANCE_KNOCK, ENTRANCE_VISITOR)
	if surveillance.door_state(0) == SurveillanceSystem.Door.OPEN and not outage:
		_enter_corridor()


func _start_outage(cause: String = "generator") -> void:
	if courier_at_door():
		courier_try_at = maxi(courier_try_at, session.minute + OUTAGE_APPROACH_MINUTES)
		courier_until = maxi(courier_until, courier_try_at + 4)
	super._start_outage(cause)


func _clear_courier() -> void:
	courier_until = -1
	courier_try_at = -1
	surveillance.set_feed(0, null)
	visitor_changed.emit(0, false)


func _enter_corridor() -> void:
	attacker_outfit = "coat" if courier_feed_name() == "cam_01_stranger" else "courier"
	office_until = session.minute + OFFICE_MINUTES
	_clear_courier()
	surveillance.force_door(0, SurveillanceSystem.Door.CLOSED)
	visitor_changed.emit(1, true)
	session.notice.emit("Cameras", "channel/1", L10n.t("Шаги в коридоре"), L10n.t("Человек вошёл с улицы и идёт к диспетчерской. Встань из-за стола и иди держать дверь."))


func _door_changed(door: StringName, state: SurveillanceSystem.Door) -> void:
	if state == SurveillanceSystem.Door.OPEN:
		if door == &"street" and courier_at_door():
			_enter_corridor()
		elif door == &"office" and intruder_in_corridor():
			_die()


func _die() -> void:
	if failed():
		return
	death_minute = session.minute
	office_until = -1
	_stop_siege()
	visitor_changed.emit(1, false)
	session.finish_shift()


func failed() -> bool:
	return death_minute != -1


func _shift_pay() -> int:
	return 0 if failed() else super._shift_pay()


# --- Break-in: hold the dispatch-room door ---------------------------------------------------

## The man is at the door and starts to break it. An open door lets him straight in.
func _start_siege() -> void:
	if surveillance.door_state(1) == SurveillanceSystem.Door.OPEN:
		_die()
		return
	siege_active = true
	siege_pressure = 0.0
	siege_left = SIEGE_SECONDS
	_blow_index = 0
	_blow_in = 0.3
	session.notice.emit("Cameras", "channel/1", L10n.t("Ломятся в дверь диспетчерской"),
		L10n.t("Беги к двери и держи её, пока он не уйдёт."))
	siege_changed.emit()


## Pressure one blow adds right now, after the locks soak their share.
func siege_blow_strength(gap: float) -> float:
	var factor := 1.0
	if surveillance.door_state(1) == SurveillanceSystem.Door.LOCKED:
		factor *= SIEGE_LOCKED_FACTOR
	if _reinforced_lock("office"):
		factor *= SIEGE_REINFORCED_FACTOR
	var elapsed := 1.0 - clampf(siege_left / SIEGE_SECONDS, 0.0, 1.0)
	return SIEGE_RATE * gap * factor * (1.0 + SIEGE_FURY * elapsed)


## Runs the break-in in real time; the desktop calls it every frame the game is not paused.
func advance_siege(delta: float) -> void:
	if not siege_active:
		return
	if session.is_ended():
		_stop_siege()
		return
	siege_left -= delta
	_blow_in -= delta
	while _blow_in <= 0.0 and siege_active:
		var gap: float = SIEGE_BLOW_GAPS[_blow_index % SIEGE_BLOW_GAPS.size()]
		_blow_index += 1
		_blow_in += gap
		siege_pressure = minf(1.0, siege_pressure + siege_blow_strength(gap))
		door_blow.emit()
		if siege_pressure >= 1.0:
			_break_in()
			return
	if siege_left <= 0.0:
		_repel()
		return
	siege_changed.emit()


## One push against the door from inside. Returns false when nothing is breaking it.
func push_door() -> bool:
	if not siege_active or session.is_ended():
		return false
	siege_pressure = maxf(0.0, siege_pressure - SIEGE_PUSH)
	siege_changed.emit()
	return true


func _repel() -> void:
	_stop_siege()
	office_until = -1
	visitor_changed.emit(1, false)
	session.notice.emit("Cameras", "channel/1", L10n.t("Шаги стихли"), L10n.t("Дверь диспетчерской выдержала. Человек уходит."))
	session.changed.emit()


func _break_in() -> void:
	_stop_siege()
	_die()


func _stop_siege() -> void:
	if not siege_active and siege_pressure == 0.0:
		return
	siege_active = false
	siege_pressure = 0.0
	siege_left = 0.0
	siege_changed.emit()
