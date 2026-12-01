class_name NightFour
extends NightThree

signal final_message_due

const FIRST_REQUEST := 48
const FINAL_MESSAGE_MINUTE := 342
const DITCH := "n4-ditch"

const REQUESTS := [
	{"id": "n4-entrance", "minute": FIRST_REQUEST, "name": "Джулия Кент", "address": "cedar-43",
		"street": "Сидар-стрит, 43", "unit": "Второй подъезд", "issue": "Нет света у входа",
		"crew": "Electric 01",
		"text": "Сидар-стрит, 43, второй подъезд. Фонарь над дверью погас, а ступеньки обледенели. В самом подъезде свет есть.",
		"done": "Фонарь снова горит. Теперь со двора видно, где начинаются ступеньки."},
	{"id": "n4-hot-water", "minute": 107, "name": "Айрин Уэллс", "address": "park-31",
		"street": "Парк-авеню, 31", "unit": "Квартира 6", "issue": "Нет горячей воды",
		"crew": "Plumbing 01", "phone": true, "voice": "female",
		"text": "Парк-авеню, 31, шестая квартира. Горячая вода утром ещё была, а теперь из крана идёт только холодная. У соседей снизу то же самое.",
		"done": "Сантехники проверили стояк. Горячая вода снова пошла."},
	{"id": "n4-water-meter", "minute": 163, "name": "Роберт Грин", "address": "mill-17",
		"street": "Милл-стрит, 17", "unit": "Подвал", "issue": "Вода поднимается в подвале",
		"crew": "Plumbing 01", "priority": "urgent", "window": 51,
		"text": "У нас на Милл-стрит, 17, течёт перед счётчиком в подвале. Вода уже у ножек стеллажа. Ключ от подвала у меня.",
		"done": "Протечку перекрыли до того, как вода дошла до лестницы.",
		"expiry": "Аварийная служба здания перекрыла воду. Подвал успело затопить."},
	{"id": "n4-flicker", "minute": 179, "name": "Луис Морган", "address": "grove-29",
		"street": "Гроув-стрит, 29", "unit": "Подъезд", "issue": "Мигает свет в подъезде",
		"crew": "Electric 01",
		"text": "Гроув-стрит, 29. На первом этаже гаснут лампы, хотя в квартирах свет есть. Запаха гари нет.",
		"done": "Электрики нашли неисправность в линии подъезда. Свет больше не гаснет."},
	{"id": DITCH, "minute": 273, "name": "Ночной сторож", "address": "lake-58",
		"street": "Лейк-роуд, 58", "unit": "Поворот за остановкой", "issue": "Фары светят из кювета",
		"phone": true, "police": true, "priority": "urgent", "window": 57,
		"text": "Лейк-роуд, 58, за остановкой. Из кювета светят фары. С дороги машины не видно. Мне спуститься посмотреть?",
		"expiry": "Сторож вызвал патруль напрямую. Ждать бригаду он больше не будет."},
]

const REQUEST_QUESTIONS := {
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

const FOURTH_BRIEF := [
	{"line": "Привет. Вчера жаловались на свет в двух домах. Если заявки пойдут одновременно, начни с тех, где есть срок. И держи наружную дверь на замке. Утром заберу журнал.",
		"app": "Dispatch", "label": "Очередь заявок", "steps": [
			{"target": "dispatch/queue", "tip": "У срочных заявок указан срок. Если помощь нужна сразу, разбери их в первую очередь."},
		]},
]


func briefing() -> Array:
	return FOURTH_BRIEF


func first_case_minute() -> int:
	return FIRST_REQUEST


func incidents() -> Array:
	return REQUESTS + carried_cases


func resident_questions(source_id: String) -> Array:
	return REQUEST_QUESTIONS.get(source_id, super.resident_questions(source_id))


func checkpoints() -> Dictionary:
	var points := super.checkpoints()
	points[SCHEDULED_OUTAGE_MINUTE] = "Сбой питания"
	points[FINAL_MESSAGE_MINUTE] = "Сообщение Мистера Синего Кота"
	return points


func courier_minute() -> int:
	return 218


func knock_minute() -> int:
	return 251


func _scenario_tick(now: int) -> void:
	super._scenario_tick(now)
	if now >= FINAL_MESSAGE_MINUTE and not scene_events.has("final_message"):
		scene_events.final_message = true
		final_message_due.emit()


func _dispatch_arrived(action: Dictionary) -> void:
	if action.source_id != DITCH:
		super._dispatch_arrived(action)
		return
	if action.destination != "correct" or outcomes.has(DITCH):
		return
	if action.service == "police":
		outcomes[DITCH] = true
		_finish_police_visit(action, "По адресу машины нет. Нашли старое ограждение и отражатель. Сторож говорит, что вы попросили его вернуться к дороге. Он уверен, что с вами уже говорил прошлой зимой.")
		session.settle_case(action.case_id, "resolved")
	else:
		_fail_crew_dispatch(action, "Мы не видим машину с дороги. Если там пострадавшие, нужен патруль. Возвращаемся.")
