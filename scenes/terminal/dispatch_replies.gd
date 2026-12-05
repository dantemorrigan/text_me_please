class_name DispatchReplies
extends Node

signal typing_changed(thread: String, speaker: String)
## A crew, police or caller chat started or stopped waiting for an answer (see thread_busy).
signal busy_changed(thread: String)

const POLICE_TAG := "police-desk"
const _POLICE_PROMPTS_RU := ["Как запросить выезд?", "Какой статус рапорта?"]
static var POLICE_PROMPTS: Array:
	get:
		return L10n.data(&"dispatch_replies.POLICE_PROMPTS", _POLICE_PROMPTS_RU)
const P := preload("res://scenes/terminal/dispatch_language.gd")

var session: DispatchSession
var night: NightOne
var _dialing := -1
var _asked_police_prompts: Array[String] = []
var _police_needs_location: Dictionary[String, bool] = {}
var _chat_queues: Dictionary[String, Array] = {}
var _crew_questions: Dictionary[String, Dictionary] = {}


func bind() -> void:
	session.player_message.connect(_on_message)
	session.crew_detail_forwarded.connect(_acknowledge_crew_details)
	session.call_changed.connect(_on_call)
	session.changed.connect(_cancel_closed_threads)
	session.police_reply_requested.connect(_queue_police_report_reply)


func snapshot() -> Dictionary:
	return {"asked_police": _asked_police_prompts, "police_needs_location": _police_needs_location, "pending": _chat_queues}


func restore(data: Dictionary) -> void:
	_asked_police_prompts.assign(data.asked_police)
	_police_needs_location.assign(data.police_needs_location)
	_chat_queues.assign(data.pending)
	_cancel_closed_threads()
	for thread in _chat_queues:
		_type_chat(thread)
	_on_call()


func typing_speaker(thread: String) -> String:
	var pending: Array = _chat_queues.get(thread, [])
	return "" if pending.is_empty() else pending[0].speaker


## One message at a time: while a crew or the police desk is answering, nothing else can be sent
## to them (questions, clarifications, police prompts), so every answer follows its own question.
## Police report receipts don't count: a report is a form, not a question, and the status question
## about it may follow at once (its answer still waits in line behind the receipt).
func thread_busy(thread: String) -> bool:
	return _chat_queues.get(thread, []).any(func(item: Dictionary) -> bool: return not item.route.has("report"))


func crew_busy(crew_id: String) -> bool:
	return thread_busy("crew/" + crew_id)


## The police desk in chat, or on the phone line when phone is true.
func police_busy(phone: bool = false) -> bool:
	return thread_busy("phone/" + str(session.call.get("serial", "")) if phone else "police")


## One status question per crew state: once the crew has answered, the button stays locked until
## their status or assignment changes, so the chat never fills with the same question and answer.
func crew_question_locked(crew_id: String, _text: String = "") -> bool:
	if crew_busy(crew_id):
		return true
	var asked: Dictionary = _crew_questions.get(crew_id, {})
	return not asked.is_empty() and asked.get("state", "") == _crew_state(crew_id)


func crew_question_hint(crew_id: String) -> String:
	if crew_busy(crew_id):
		return L10n.t("Бригада отвечает.")
	return L10n.t("Бригада уже ответила. Спроси снова, когда изменится их статус.")


func ask_crew_question(crew_id: String, text: String) -> void:
	if session.is_ended() or session.crew_by_id(crew_id).is_empty() or crew_question_locked(crew_id, text):
		return
	_crew_questions[crew_id] = {"state": _crew_state(crew_id)}
	session.add_crew_message(crew_id, "Dispatcher", text)


func _crew_state(crew_id: String) -> String:
	var crew := session.crew_by_id(crew_id)
	return "%s/%s" % [crew.get("status", ""), session.crew_case_context(crew_id)]


func police_prompts() -> Array[String]:
	var available: Array[String] = []
	if not session.is_ended():
		for text in POLICE_PROMPTS:
			if text not in _asked_police_prompts:
				available.append(text)
	return available


func ask_police(text: String, phone: bool = false) -> void:
	if text not in police_prompts() or police_busy(phone):
		return
	if phone and (session.call.get("tag") != POLICE_TAG or session.call.get("status") != "Connected"):
		return
	_asked_police_prompts.append(text)
	if phone:
		session.add_call_line("Dispatcher", text)
	else:
		var case_id: String = session.police_reports[0].case_id if text == POLICE_PROMPTS[1] and not session.police_reports.is_empty() else ""
		session.add_police_message("Dispatcher", text, case_id)


func _on_call() -> void:
	_cancel_closed_threads()
	var state := session.call
	if state.get("tag") != POLICE_TAG or state.get("status") != "Ringing" or state.serial == _dialing:
		return
	_dialing = state.serial
	var serial := _dialing
	await get_tree().create_timer(0.9, false).timeout
	if session.call.get("serial", -1) != serial or session.call.get("status") != "Ringing":
		return
	_police_needs_location.erase("phone")
	session.connect_call()
	_queue_police_phone_reply(str(serial), L10n.t("Дежурный Фоллсборо. Слушаю вас. Что случилось?"))


func _on_message(channel: String, target: String, text: String) -> void:
	var line := P.normalize(text)
	match channel:
		"case":
			_reply_to_case(target, line)
		"crew":
			if crew_busy(target):
				return
			_queue_chat("crew/" + target, tr(target), "Crew", _crew_reply(target, line),
				{"reference_case": session.crew_case_context(target), "status_reply": true})
		"police":
			var case_id: String = _referenced_case(line).get("id", target)
			_queue_chat("police", tr("Police Desk"), "Police Desk", _police_reply(line), {"reference_case": case_id})
		"phone":
			_reply_on_phone(target, line)


func _reply_to_case(id: String, line: String) -> void:
	var record := session.case_by_id(id)
	var source_id: String = record.get("source_id", "")
	var speaker: String = record.name if not str(record.name).is_empty() else tr("Resident")
	if source_id == NightOne.CAT and night != null:
		var answers := PackedStringArray()
		for key in P.cat_questions(line):
			var answer := night.cat_answer(id, key)
			if not answer.is_empty():
				answers.append(answer)
		if not answers.is_empty():
			_queue_chat("case/" + id, speaker, "Resident", " ".join(answers))
			return
	var role := L10n.t("Начальник") if source_id.ends_with("-chat") and source_id.begins_with("n1-") else "Resident"
	_queue_chat("case/" + id, speaker, role, _resident_reply(record, line))


func _acknowledge_crew_details(crew_id: String, case_id: String, reveals_specialty: bool) -> void:
	var thread := "crew/" + crew_id
	var action := session.active_crew_dispatch(crew_id, case_id)
	if action.is_empty():
		return
	var specialist := night.specialist_for_case(case_id) if reveals_specialty and night != null else ""
	var text := L10n.t("Приняли. Учтём на месте.")
	var route := {"crew_case": case_id}
	if specialist == crew_id:
		text = L10n.t("Приняли. Это по нашей части. Учтём детали на месте.")
	elif not specialist.is_empty():
		var departure := L10n.t("Разворачиваемся.") if action.state == "en_route" else L10n.t("Возвращаемся на базу.")
		text = L10n.t("По уточнению вижу, что это не по нашей части. Нужна бригада «%s». %s") % [tr(specialist), departure]
		route.wrong_crew = true
		action.crew_review_pending = true
	if not specialist.is_empty():
		for pending: Dictionary in _chat_queues.get(thread, []):
			if pending.merge_key == case_id:
				pending.text = text
				pending.route = route
				return
	_queue_chat(thread, tr(crew_id), "Crew", text, route, case_id)


func _queue_chat(thread: String, speaker: String, role: String, text: String,
		route: Dictionary = {}, merge_key: String = "") -> void:
	var reply := {"speaker": speaker, "role": role, "text": text, "route": route, "merge_key": merge_key}
	if _chat_queues.has(thread):
		var pending: Array = _chat_queues[thread]
		if merge_key.is_empty() or not pending.any(func(item: Dictionary) -> bool: return item.merge_key == merge_key):
			pending.append(reply)
		return
	_chat_queues[thread] = [reply]
	typing_changed.emit(thread, speaker)
	busy_changed.emit(thread)
	_type_chat(thread)


func _type_chat(thread: String) -> void:
	while _chat_queues.has(thread):
		var reply: Dictionary = _chat_queues[thread][0]
		var duration := clampf(0.72 + str(reply.text).length() * 0.016, 1.1, 2.85)
		await get_tree().create_timer(float(reply.route.get("delay", duration)), false).timeout
		if not _chat_queues.has(thread):
			return
		var pending := _chat_queues[thread]
		pending.pop_front()
		if pending.is_empty():
			_chat_queues.erase(thread)
		_deliver_chat(thread, reply)
		typing_changed.emit(thread, typing_speaker(thread))
		busy_changed.emit(thread)


func _deliver_chat(thread: String, reply: Dictionary) -> void:
	var route: Dictionary = reply.route
	if route.has("report"):
		session.deliver_police_reply(route.report, route.status, reply.text)
	elif route.has("serial"):
		if str(session.call.get("serial", "")) == route.serial:
			session.add_call_line(reply.role, reply.text)
		elif route.has("case_id") and session.case_by_id(route.case_id).get("status") != "Closed":
			_queue_chat("case/" + str(route.case_id), reply.speaker, reply.role, reply.text)
	elif thread.begins_with("case/"):
		session.add_case_message(thread.trim_prefix("case/"), reply.role, reply.text)
	elif thread.begins_with("crew/"):
		var crew_id := thread.trim_prefix("crew/")
		if route.has("crew_case") and session.active_crew_dispatch(crew_id, route.crew_case).is_empty():
			return
		if route.get("wrong_crew", false) and night != null:
			night.reject_crew_update(crew_id, route.crew_case, reply.text)
		else:
			session.add_crew_message(crew_id, reply.role, reply.text, route.get("crew_case", route.get("reference_case")))
	else:
		session.add_police_message(reply.role, reply.text, route.get("reference_case", ""))


func _cancel_closed_threads() -> void:
	for thread in _chat_queues.keys():
		var closed: bool = thread.begins_with("case/") and session.case_by_id(thread.trim_prefix("case/")).get("status") == "Closed"
		var hung_up: bool = thread.begins_with("phone/") and thread != "phone/" + str(session.call.get("serial", ""))
		if session.is_ended() or closed or hung_up:
			_chat_queues.erase(thread)
			typing_changed.emit(thread, "")
			busy_changed.emit(thread)


func _reply_on_phone(serial: String, line: String) -> void:
	if str(session.call.get("serial", "")) != serial:
		return
	if session.call.tag == POLICE_TAG:
		_queue_police_phone_reply(serial, _police_reply(line, "phone"))
		return
	var source: Dictionary = session.incoming.get(session.call.source_id, {})
	if source.is_empty():
		return
	var record := session.case_by_id(source.case_id)
	_queue_chat("resident-call/" + serial, record.name, "Resident", _resident_reply(record, line),
		{"serial": serial, "case_id": record.id})


func _queue_police_report_reply(id: String, status: String, text: String) -> void:
	_queue_chat("police", tr("Police Desk"), "Police Desk", text, {"report": id, "status": status})


func _queue_police_phone_reply(serial: String, text: String) -> void:
	_queue_chat("phone/" + serial, tr("Police Desk"), "Police Desk", text, {"serial": serial})


func _resident_reply(record: Dictionary, line: String) -> String:
	var source_id: String = record.get("source_id", "")
	var address: String = record.get("address", "")
	var unit: String = record.get("unit", "")
	if source_id in ["n1-briefing-chat", "n1-debrief-chat"]:
		return L10n.t("Я у телефона. Нажми «Перезвонить начальнику», чтобы мы договорили.")
	if P.has(line, P.THANKS):
		return L10n.t("Спасибо, что ответили. Я на связи.")
	if source_id == NightOne.CAT:
		var keys := P.cat_questions(line)
		if not keys.is_empty():
			var table: Dictionary = night._cat_questions() if night != null else NightOne.CAT_QUESTIONS
			if table.has(keys[0]):
				return table[keys[0]][1]
	if night != null:
		var answer := night.resident_answer(record.id, line)
		if not answer.is_empty():
			return answer
	if P.has(line, P.LOCATION) and not address.is_empty():
		return "%s. %s." % [address, unit] if not unit.is_empty() else L10n.t("Адрес: %s.") % address
	if P.has(line, P.ETA):
		var crew_id: String = record.get("crew", "")
		if not crew_id.is_empty():
			return L10n.t("Я жду у указанного места. Напишите, если бригада не сможет меня найти.")
		return L10n.t("Я пока никого не вижу. Скажите, когда отправите бригаду.")
	if P.has(line, P.WAIT):
		return L10n.t("Хорошо, останусь на месте и встречу бригаду.")
	if P.has(line, P.UTILITY):
		match source_id:
			"n1-light": return L10n.t("Свет пропал на площадке второго этажа. В квартирах он есть.")
			"n1-entrance": return L10n.t("Мигает фонарь снаружи, у входа во второй подъезд.")
			"n1-leak": return L10n.t("Течёт из трубы под раковиной в прачечной. Пока подставила ведро.")
			"n1-water": return L10n.t("Горячая вода есть, холодной нет и у меня, и у соседки.")
			"n1-breaker": return L10n.t("Обогреватель отключил. Автомат больше не трогаю.")
	if P.has(line, P.GREETING):
		return L10n.t("Здравствуйте. Я на связи. Что уточнить?")
	if source_id == NightOne.CAT:
		return L10n.t("Я у лестницы, Плюша всё ещё под ней. Что вам уточнить?")
	return L10n.t("Я на связи. Можете спросить конкретнее про место или про саму неисправность?")


func _crew_reply(id: String, line: String) -> String:
	var crew := session.crew_by_id(id)
	var address: String = session.case_by_id(crew.case_id).get("address", "")
	match crew.status:
		"En Route":
			for action in session.dispatch_actions:
				if action.responder == id and action.service == "crew" and action.state == "en_route":
					if P.has(line, P.ETA):
						return L10n.t("Едем на %s. Осталось примерно %d мин.") % [address, maxi(1, action.arrival_minute - session.minute)]
					break
			if P.has(line, P.LOCATION):
				return L10n.t("Едем по адресу %s.") % address
			return L10n.t("Приняли. Сейчас в пути, сообщим по прибытии.")
		"On Site":
			return L10n.t("Мы на месте, %s. Осматриваемся, результат сообщим в чат.") % address
		"Returning":
			return L10n.t("Возвращаемся на базу. Сообщим, когда освободимся.")
	return L10n.t("Мы на базе и свободны. Если нужен выезд, назначьте заявку.")


func _police_reply(line: String, channel: String = "chat") -> String:
	var due := session.minute + DispatchSession.TRAVEL_MINUTES.police
	var second := night as NightTwo
	var third := night as NightThree
	var fifth := night as NightFive
	if (second != null and second.sleeper_police_at == due) \
			or (third != null and third.entrance_police_at == due) \
			or (fifth != null and fifth.basement_police_at == session.minute + fifth.basement_patrol_travel_minutes()):
		return L10n.t("Принято. Патруль уже направлен к зданию диспетчерской.")
	if line == P.normalize(POLICE_PROMPTS[0]):
		return L10n.t("Откройте «Передать вызов» на линии полиции. Выберите заявку с адресом и укажите срочность.")
	var record := _referenced_case(line)
	if record.get("status") == "Closed":
		_police_needs_location.erase(channel)
		return L10n.t("Заявка %s уже закрыта. Запрос на выезд по ней не принимаю.") % record.id
	if P.has(line, P.POLICE_STATUS) or P.WHERE_PATROL.any(func(phrase: String) -> bool: return line.contains(phrase)):
		if not session.police_reports.is_empty():
			var report := session.police_reports[0]
			if not record.is_empty():
				for entry in session.police_reports:
					if entry.case_id == record.id:
						report = entry
						break
				if report.case_id != record.id:
					return L10n.t("По заявке %s рапорта ещё нет.") % record.id
			return L10n.t("Рапорт %s. Статус: %s.") % [session.report_label(report), tr(report.status)]
		return L10n.t("На линии пока нет рапортов.")
	var refusal := P.police_refusal(line, record.get("source_id", ""), session.police_case(record))
	if not refusal.is_empty():
		_police_needs_location.erase(channel)
		return refusal
	if P.danger(line):
		var missing_address := not _has_house_number(line) and str(record.get("address", "")).is_empty()
		_police_needs_location[channel] = missing_address
		if missing_address:
			return L10n.t("Понял, есть угроза. Назовите улицу, номер дома и где именно это происходит.")
		return L10n.t("Адрес есть. Передайте срочный рапорт с адресом и что происходит, чтобы я мог направить патруль.")
	if _police_needs_location.get(channel, false) and _has_house_number(line):
		_police_needs_location.erase(channel)
		return L10n.t("Номер дома записал. Укажите улицу и детали в срочном рапорте, чтобы направить патруль.")
	if P.has(line, P.THANKS):
		return L10n.t("Принято. Дежурный на связи.")
	if channel == "phone":
		return L10n.t("Слушаю вас. Что нужно передать дежурному?")
	return L10n.t("Дежурный Фоллсборо. Назовите адрес и объясните, что произошло и нужна ли помощь полиции.")


func _referenced_case(line: String) -> Dictionary:
	var phrase := " " + line + " "
	for record in session.cases:
		var name := P.normalize(record.name)
		if phrase.contains(" " + P.normalize(record.id) + " ") or (not name.is_empty() and phrase.contains(" " + name + " ")):
			return record
	if session.incoming.has(NightOne.CAT) and P.has(line, P.CAT_OWNER):
		return session.case_by_id(session.incoming[NightOne.CAT].case_id)
	return {}


func _has_house_number(line: String) -> bool:
	for word in line.split(" ", false):
		if word.is_valid_int():
			return true
	return false
