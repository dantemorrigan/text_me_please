class_name NightThree
extends NightTwo

signal office_knocked

const COURIER_MINUTE := 194
const KNOCK_MINUTE := 272
const VISIT_MINUTES := 24
const OFFICE_MINUTES := 10
const RED_LEAK := "n3-red-leak"
const PARTY := "n3-party"
const BURNING := "n3-burning"
enum Silhouette { ABSENT, WAITING, SEEN, GONE }

const CALLS := [
	{"id": RED_LEAK, "minute": 61, "name": "Мартин Хейл", "address": "west-37",
		"street": "Уэст-стрит, 37", "unit": "Квартира 8", "issue": "Красная жидкость с потолка",
		"phone": true, "crew": "Plumbing 01", "police": true,
		"text": "Уэст-стрит, 37, восьмая квартира. В ванной с потолка капает что-то красное. Прямо в раковину. Сверху никого не слышно.",
		"done": "Пятно перестало расти. Сантехники сказали, что наверху опрокинули банку краски. Спасибо, что прислали их."},
	{"id": "n3-no-heat", "minute": 110, "name": "Дана Брукс", "address": "west-14",
		"street": "Уэст-стрит, 14", "unit": "Квартира 5", "issue": "Батареи остыли", "crew": "Plumbing 01",
		"text": "На Уэст-стрит, 14, батареи ледяные. У соседей снизу то же самое.",
		"done": "Тепло вернулось. Спасибо, что прислали людей."},
	{"id": PARTY, "minute": 140, "name": "Лорен Прайс", "address": "oak-25",
		"street": "Оук-роуд, 25", "unit": "Квартира 12", "issue": "Шумная вечеринка",
		"priority": "urgent", "window": 62, "any_crew": true, "police": true,
		"text": "Оук-роуд, 25, музыка из двенадцатой. Компания подростков, орут уже второй час. Они утром разойдутся, а мне через два часа вставать.",
		"expiry": "Музыка стихла. Жительница говорит, что подростки разбежались ещё до приезда помощи."},
	{"id": BURNING, "minute": 198, "name": "Мэй Фишер", "address": "park-8",
		"street": "Парк-авеню, 8", "unit": "Квартира 4", "issue": "Запах гари из квартиры",
		"phone": true, "voice": "female", "crew": "Electric 01", "police": true,
		"priority": "urgent", "window": 53,
		"text": "Парк-авеню, 8. От четвёртой квартиры несёт гарью. Похоже на жжёную кожу. Я стучала. Он обычно открывает сразу.",
		"expiry": "Соседи дозвонились в экстренную службу сами. Мужчину нашли погибшим в ванной."},
	{"id": "n3-hall", "minute": 301, "name": "Нил Беннет", "address": "birch-19",
		"street": "Бёрч-стрит, 19", "unit": "Второй этаж", "issue": "Выбивает свет на площадке", "crew": "Electric 01",
		"text": "На Бёрч-стрит, 19, свет на площадке то загорается, то гаснет. В квартирах всё в порядке.",
		"done": "Освещение починили. Больше не мигает."},
]
# Keep already registered cases from earlier builds playable in saved shifts.
const LEGACY_CALLS := [
	{"id": "n3-dark-entry", "minute": 150, "name": "Оуэн Кларк", "address": "oak-42",
		"street": "Оук-роуд, 42", "unit": "Подъезд", "issue": "Нет света у входа", "crew": "Electric 01",
		"text": "На Оук-роуд, 42, не горит ничего у входа. В квартирах свет есть.",
		"done": "У входа снова светло. Теперь видно ступеньки."},
	{"id": "n3-water", "minute": 198, "name": "Мэй Фишер", "address": "park-8",
		"street": "Парк-авеню, 8", "unit": "Подвал", "issue": "Вода льётся в подвале", "crew": "Plumbing 01",
		"priority": "urgent", "window": 49,
		"text": "На Парк-авеню, 8, под дверью подвала течёт вода. Она уже дошла до первой ступеньки.",
		"done": "Воду перекрыли. Сосед остался у двери, чтобы никто не пошёл вниз.",
		"expiry": "Воду перекрыла городская аварийная бригада. Подвал затопило."},
]
const QUESTIONS_NIGHT_THREE := {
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
const SAFETY_BRIEF := [
	{"line": "Ещё про доставку. Вчера кто-то ходил по району с коробкой и выдавал себя за курьера. Сначала сверь заказ в магазине, потом решай, открывать ли. Если он уже в коридоре, запри внутреннюю дверь. Изнутри замок работает и без света.",
		"app": "Cameras", "label": "Проверка доставки", "steps": [
			{"target": "camera/0", "tip": "Первая камера смотрит на наружную дверь. Когда заказ действительно доставлен, его номер появится в «Камерах» и «Моих заказах»."},
			{"target": "camera/1", "tip": "Вторая камера смотрит в коридор. Кнопка «К двери» на панели задач позволяет запереть её вручную."},
		]},
]

var courier_until := -1
var courier_try_at := -1
var office_until := -1
var death_minute := -1
var silhouette := Silhouette.ABSENT


func briefing() -> Array:
	return SAFETY_BRIEF


func first_case_minute() -> int:
	return 61


func incidents() -> Array:
	var events := CALLS + carried_cases
	for event: Dictionary in LEGACY_CALLS:
		if session.incoming.has(event.id):
			events.append(event)
	return events


func resident_questions(source_id: String) -> Array:
	return QUESTIONS_NIGHT_THREE.get(source_id, super.resident_questions(source_id))


func checkpoints() -> Dictionary:
	return {courier_minute(): "Ложная доставка", knock_minute(): "Стук в дверь диспетчерской"}


func courier_minute() -> int:
	return COURIER_MINUTE


func knock_minute() -> int:
	return KNOCK_MINUTE


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.merge({"courier_until": courier_until, "courier_try_at": courier_try_at,
		"office_until": office_until, "death_minute": death_minute, "silhouette": silhouette})
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	courier_until = data.get("courier_until", -1)
	courier_try_at = data.get("courier_try_at", -1)
	office_until = data.get("office_until", -1)
	death_minute = data.get("death_minute", -1)
	silhouette = data.get("silhouette", Silhouette.ABSENT)
	if silhouette == Silhouette.SEEN:
		silhouette = Silhouette.GONE


func begin() -> void:
	if courier_at_door():
		_visitor_feed(0, "cam_01_courier")
	super.begin()


func courier_at_door() -> bool:
	return courier_until > session.minute


func intruder_in_corridor() -> bool:
	return office_until > session.minute and not session.is_ended()


func _scenario_tick(now: int) -> void:
	_check_line_load(now)
	if (recovery_at != -1 and now >= recovery_at) or (fallback_at != -1 and now >= fallback_at):
		_restore_power()
	if now == courier_minute() and courier_until == -1 and office_until == -1:
		_start_courier(now)
	if now >= knock_minute() and silhouette == Silhouette.ABSENT:
		silhouette = Silhouette.WAITING
		office_knocked.emit()
	if courier_until != -1:
		if now >= courier_until:
			_clear_courier()
		elif now >= courier_try_at:
			var street := surveillance.door_state(0)
			if street == SurveillanceSystem.Door.OPEN or (street == SurveillanceSystem.Door.CLOSED and not _reinforced_lock("street")):
				surveillance.force_door(0, SurveillanceSystem.Door.OPEN)
				if courier_at_door():
					_enter_corridor()
			elif now == courier_try_at and street == SurveillanceSystem.Door.CLOSED:
				session.notice.emit("Cameras", "channel/0", "Защёлка выдержала", "Человек дёрнул ручку. Усиленный замок держит.")
	if office_until != -1 and now >= office_until:
		office_until = -1
		var office := surveillance.door_state(1)
		if office == SurveillanceSystem.Door.LOCKED or (office == SurveillanceSystem.Door.CLOSED and _reinforced_lock("office")):
			visitor_changed.emit(1, false)
			session.notice.emit("Cameras", "channel/1", "Шаги стихли", "Дверь диспетчерской выдержала. Человек уходит.")
		else:
			_die()


func arrival_blocked() -> bool:
	return session.minute == courier_minute() or courier_at_door() or intruder_in_corridor()


func _fatigue_can_interrupt() -> bool:
	return not arrival_blocked() and absi(session.minute - knock_minute()) > 4 and super._fatigue_can_interrupt()


func peek_at_silhouette() -> void:
	if silhouette == Silhouette.WAITING and not session.is_ended():
		silhouette = Silhouette.SEEN


func look_away_from_silhouette() -> void:
	if silhouette == Silhouette.SEEN:
		silhouette = Silhouette.GONE
		presentation_changed.emit()


func _dispatch_arrived(action: Dictionary) -> void:
	if action.source_id not in [RED_LEAK, PARTY, BURNING]:
		super._dispatch_arrived(action)
		return
	if action.destination != "correct" or session.case_by_id(action.case_id).get("status") == "Closed":
		return
	var police: bool = action.service == "police"
	var speaker := "Police Desk" if police else "Crew"
	if action.source_id == RED_LEAK:
		if not police:
			if action.responder == "Plumbing 01":
				session.add_crew_message(action.responder, "Crew", "Нашли источник. Сосед сверху пролил красную краску. Протечку остановили.")
			super._dispatch_arrived(action)
			return
		_finish_police_visit(action, "Ложный вызов для патруля. Следов преступления нет. По поводу протечки направьте сантехников.")
		return
	var text: String
	if action.source_id == PARTY:
		text = "Когда мы постучали, подростки вылезли через окно и разбежались. В квартире нашли пакетики и остатки наркотиков. Музыку выключили."
	elif police or action.responder == "Electric 01":
		text = "Жилец погиб в ванной. В воде нашли фен. Причина смерти — поражение током."
		text += " Квартиру опечатали." if police else " Вызвали полицию."
	else:
		_fail_crew_dispatch(action, "Здесь нужна полиция или электрики. Запах идёт из квартиры, трубы в порядке. Возвращаемся.")
		return
	outcomes[action.source_id] = true
	if police:
		_finish_police_visit(action, text)
	else:
		session.add_case_message(action.case_id, speaker, text)
		session.add_crew_message(action.responder, "Crew", text)
	session.settle_case(action.case_id, "resolved")


func _finish_police_visit(action: Dictionary, text: String) -> void:
	session.add_case_message(action.case_id, "Police Desk", text)
	session.finish_police_visit(action.responder, text)


func _start_courier(now: int) -> void:
	courier_until = now + VISIT_MINUTES
	courier_try_at = now + 10
	_visitor_feed(0, "cam_01_courier")
	visitor_changed.emit(0, true)
	session.notice.emit("Cameras", "channel/0", "Стук у входа", "За дверью говорят: «Доставка». Сверь номер заказа, прежде чем открывать.")
	if surveillance.door_state(0) == SurveillanceSystem.Door.OPEN:
		_enter_corridor()


func _clear_courier() -> void:
	courier_until = -1
	courier_try_at = -1
	surveillance.set_feed(0, null)
	visitor_changed.emit(0, false)


func _enter_corridor() -> void:
	office_until = session.minute + OFFICE_MINUTES
	_clear_courier()
	surveillance.force_door(0, SurveillanceSystem.Door.CLOSED)
	visitor_changed.emit(1, true)
	session.notice.emit("Cameras", "channel/1", "Шаги в коридоре", "Человек вошёл с улицы и идёт к диспетчерской. Запри внутреннюю дверь.")


func _door_changed(door: StringName, state: SurveillanceSystem.Door) -> void:
	if state == SurveillanceSystem.Door.OPEN:
		if door == &"street" and courier_at_door():
			_enter_corridor()
		elif door == &"office" and intruder_in_corridor():
			_die()


func _die() -> void:
	death_minute = session.minute
	office_until = -1
	visitor_changed.emit(1, false)
	session.finish_shift()


func _shift_pay() -> int:
	return 0 if death_minute != -1 else super._shift_pay()
