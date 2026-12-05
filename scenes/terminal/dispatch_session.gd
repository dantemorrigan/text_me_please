class_name DispatchSession
extends RefCounted

signal changed
signal clock_changed
signal shift_ended
signal notice(app: String, target: String, title: String, detail: String)
signal resident_message_received(case_id: String, text: String)
signal call_changed
signal call_declined(call_data: Dictionary)
signal ringing_reminded
signal case_closed(case_id: String)
signal case_declined(case_id: String)
signal player_message(channel: String, target: String, text: String)
signal crew_detail_forwarded(crew_id: String, case_id: String, reveals_specialty: bool)
signal phone_line_received
signal police_reply_requested(report_id: String, status: String, text: String)
signal dispatch_resolved(action: Dictionary)

const DATE := "01/17/1999"
const _HANDOFF_LABEL_RU := "Из прошлой смены"
static var HANDOFF_LABEL: String:
	get:
		return L10n.data(&"dispatch_session.HANDOFF_LABEL", _HANDOFF_LABEL_RU)
const LEGACY_HANDOFF_PREFIX := _HANDOFF_LABEL_RU + ": "
const SHIFT_END := 360
## The shift cannot be handed over in the middle of an emergency: the clock runs into overtime
## until it is dealt with, but never longer than this, so the night always ends.
const OVERTIME_LIMIT := 45
const TRAVEL_MINUTES := {"crew": 24, "police": 24}
const CREW_WORK_MINUTES := 12
const CREW_RETURN_MINUTES := 18
const RING_REMINDER_MINUTES := 9
const CALL_REMINDER_MINUTES := 13

var minute := 0
var date := DATE
var dispatch_suspended := false
var cases: Array[Dictionary] = []
var journal: Array[Dictionary] = []
var police_messages: Array[Dictionary] = []
var police_reports: Array[Dictionary] = []
var directory := DispatchDirectory.new()
var incoming: Dictionary[String, Dictionary] = {}
var dispatch_actions: Array[Dictionary] = []
var crew_assignment_review: Callable
## Returns {} when the shift may end, or {app, target, title, detail} naming the emergency that holds it open.
var shift_end_hold: Callable
var overtime := false
var _hold_title := ""
var call: Dictionary = {}
var _next_call := 1
var _call_serial := 0
var _crew_return_due: Dictionary[String, int] = {}
var crews: Array[Dictionary] = [
	{"id": "Electric 01", "role": "Electrician", "status": "Available", "case_id": "", "messages": []},
	{"id": "Plumbing 01", "role": "Plumber", "status": "Available", "case_id": "", "messages": []},
]


func snapshot() -> Dictionary:
	return {
		"minute": minute, "date": date, "dispatch_suspended": dispatch_suspended, "cases": cases, "journal": journal, "incoming": incoming,
		"addresses": directory.entries, "crews": crews, "crew_return_due": _crew_return_due,
		"dispatch_actions": dispatch_actions, "call": call, "call_serial": _call_serial,
		"next_call": _next_call, "police_messages": police_messages, "police_reports": police_reports,
		"overtime": overtime,
	}


func restore(data: Dictionary) -> void:
	minute = clampi(int(data.minute), 0, SHIFT_END + OVERTIME_LIMIT)
	overtime = bool(data.get("overtime", false)) and minute >= SHIFT_END and minute < SHIFT_END + OVERTIME_LIMIT
	if minute > SHIFT_END and not overtime:
		minute = SHIFT_END
	date = data.get("date", DATE)
	dispatch_suspended = data.get("dispatch_suspended", false)
	cases.assign(data.cases)
	journal.assign(data.journal)
	incoming.assign(data.incoming)
	directory.entries.assign(data.addresses)
	crews.assign(data.crews)
	_crew_return_due.assign(data.crew_return_due)
	dispatch_actions.assign(data.dispatch_actions)
	call = data.call
	_call_serial = data.call_serial
	_next_call = data.next_call
	police_messages.assign(data.police_messages)
	police_reports.assign(data.police_reports)
	for report in police_reports:
		if report.status == "On Site" and case_by_id(report.case_id).get("status") == "Closed":
			report.status = "Closed"
	_restore_service_threads()
	_restore_police_links()
	var carried_ids := {}
	for record in cases:
		if not record.get("carried", false):
			continue
		carried_ids[record.id] = true
		var source: Dictionary = incoming.get(record.source_id, {})
		for history in [record.messages, source.get("messages", [])]:
			for entry: Dictionary in history:
				if entry.role == "Resident":
					entry.text = entry.text.trim_prefix(LEGACY_HANDOFF_PREFIX)
	for entry in journal:
		if carried_ids.has(entry.case_id) and entry.title == "Входящее сообщение":
			entry.detail = entry.detail.trim_prefix(LEGACY_HANDOFF_PREFIX)


func time_label() -> String:
	return format_time(minute)


func _restore_service_threads() -> void:
	for record in cases:
		var conversation: Array = []
		for message: Dictionary in record.messages:
			if message.role == "Crew":
				_restore_case_crew_message(record.id, message)
			elif message.role != "Police Desk":
				conversation.append(message)
		record.messages = conversation
	for crew in crews:
		var caption := tr(crew.id)
		for message: Dictionary in crew.messages:
			if message.has("case_id"):
				continue
			for entry in journal:
				if entry.kind == "Messages" and not str(entry.case_id).is_empty() and entry.time == message.time \
						and entry.detail == message.text and (str(entry.title).begins_with(caption) or str(entry.title).begins_with(crew.id)):
					message.case_id = entry.case_id
					break


func _restore_case_crew_message(case_id: String, message: Dictionary) -> void:
	for crew in crews:
		for existing: Dictionary in crew.messages:
			if existing.role == "Crew" and existing.time == message.time and existing.text == message.text \
					and existing.get("case_id", case_id) == case_id:
				existing.case_id = case_id
				return
	var sent: Dictionary = {}
	var at := message_minute(message.time)
	for action in dispatch_actions:
		if action.service == "crew" and action.case_id == case_id and action.minute <= at \
				and (sent.is_empty() or action.minute >= sent.minute):
			sent = action
	if sent.is_empty():
		return
	var crew := crew_by_id(sent.responder)
	if crew.is_empty():
		return
	var position: int = crew.messages.size()
	for index in crew.messages.size():
		if message_minute(crew.messages[index].time) > at:
			position = index
			break
	var moved := message.duplicate()
	moved.case_id = case_id
	crew.messages.insert(position, moved)


func _restore_police_links() -> void:
	var cases_by_report := {}
	for report in police_reports:
		if not str(report.case_id).is_empty():
			cases_by_report[report.id] = report.case_id
			cases_by_report[report.case_id] = report.case_id
	for message in police_messages:
		if message.has("case_id"):
			continue
		var line: String = message.text
		var report_id := line.get_slice(" · ", 0)
		if line.begins_with(L10n.t("Рапорт ")):
			report_id = line.get_slice(".", 0).trim_prefix(L10n.t("Рапорт "))
		if cases_by_report.has(report_id):
			message.case_id = cases_by_report[report_id]


static func message_minute(stamp: String) -> int:
	return stamp.get_slice(":", 0).to_int() % 12 * 60 + stamp.get_slice(":", 1).to_int()


static func format_time(at: int) -> String:
	return "%d:%02d AM" % [12 if at < 60 else floori(at / 60.0), at % 60]


static func last_crew_departure(record: Dictionary) -> int:
	var before_shift_end := SHIFT_END - int(TRAVEL_MINUTES.crew) - CREW_WORK_MINUTES
	var deadline: int = record.get("deadline", 0)
	return mini(before_shift_end, deadline) if deadline > 0 else before_shift_end


static func display_deadline(record: Dictionary) -> int:
	var deadline: int = record.get("deadline", 0)
	if deadline <= 0:
		return 0
	return deadline if record.get("no_crew", false) else last_crew_departure(record)


func advance_minutes(amount: int) -> void:
	var target := mini(minute + maxi(0, amount), SHIFT_END + OVERTIME_LIMIT)
	while minute < target and not is_ended():
		minute += 1
		var ending := minute >= SHIFT_END and not _hold_shift_open()
		overtime = minute >= SHIFT_END and not ending
		_resolve_travel()
		clock_changed.emit()
		if ending:
			_emit_shift_end()


func finish_shift() -> void:
	if is_ended():
		return
	overtime = false
	minute = maxi(minute, SHIFT_END)
	clock_changed.emit()
	_emit_shift_end()


## Keeps the shift open past 6:00 while an emergency is unresolved, and tells the dispatcher why.
func _hold_shift_open() -> bool:
	if minute >= SHIFT_END + OVERTIME_LIMIT or not shift_end_hold.is_valid():
		return false
	var hold: Dictionary = shift_end_hold.call()
	if hold.is_empty():
		_hold_title = ""
		return false
	if hold.title != _hold_title:
		_hold_title = hold.title
		_record("Messages", "", "Смена продлена", hold.detail)
		notice.emit(hold.app, hold.target, hold.title, hold.detail)
	return true


func _emit_shift_end() -> void:
	shift_ended.emit()
	changed.emit()


func is_ended() -> bool:
	return minute >= SHIFT_END and not overtime


func case_by_id(case_id: String) -> Dictionary:
	for record in cases:
		if record.id == case_id:
			return record
	return {}


func _create_incoming_case(source_id: String) -> void:
	var source := incoming[source_id]
	var id := "FD-%03d" % (cases.size() + 1)
	cases.push_front({
		"id": id, "name": source.name, "phone": source.phone, "unit": source.unit,
		"address_id": source.reported_address_id, "address": directory.address(source.reported_address_id),
		"source_id": source_id, "issue": "", "time": source.time,
		"status": "Open", "crew": "", "messages": [], "call_transcript": [],
		"priority": source.priority, "carried": source.carried, "deadline": source.deadline,
	})
	source.case_id = id
	_record("Dispatches", id, tr("Case opened"), "", {"tone": "Open"})


func set_case_note(id: String, text: String) -> bool:
	var record := case_by_id(id)
	if is_ended() or record.is_empty():
		return false
	record.issue = text.strip_edges()
	changed.emit()
	return true


func close_case(id: String) -> void:
	var record := case_by_id(id)
	if not _editable(record) or not str(record.crew).is_empty():
		return
	_mark_case_closed(record)
	case_declined.emit(id)
	changed.emit()


func settle_case(id: String, resolution: String) -> void:
	var record := case_by_id(id)
	if record.is_empty() or record.has("resolution"):
		return
	record.resolution = resolution
	if record.status != "Closed":
		if not str(record.crew).is_empty():
			return_crew(record.crew)
		_mark_case_closed(record)
		changed.emit()


func resolve_case_for_developer(id: String, resolution: String) -> void:
	var record := case_by_id(id)
	if is_ended() or record.is_empty() or record.get("resolution") == resolution:
		return
	var was_closed: bool = record.status == "Closed"
	record.erase("resolution")
	_add_message(record.messages, "System", L10n.t("Заявка зачтена в режиме разработчика."))
	_record("Dispatches", id, L10n.t("Зачтено в режиме разработчика"), "", {"tone": "Verified"})
	settle_case(id, resolution)
	if was_closed:
		changed.emit()


func _mark_case_closed(record: Dictionary) -> void:
	record.status = "Closed"
	_record("Dispatches", record.id, tr("Case closed"), "", {"tone": "Closed"})
	for report in police_reports:
		if report.case_id != record.id:
			continue
		if report.status == "On Site":
			report.status = "Closed"
			continue
		if report.status not in ["Sent", "Unit Dispatched"]:
			continue
		report.status = "Cancelled"
		for action in dispatch_actions:
			if action.service == "police" and action.responder == report.id and action.state == "en_route":
				action.state = "cancelled"
		var text := L10n.t("%s · Заявка закрыта. Запрос на выезд отменён.") % record.id
		_add_message(police_messages, "System", text, record.id)
		_record("Dispatches", record.id, L10n.t("Выезд полиции отменён"), text, {"tone": "Cancelled"})
		notice.emit("Police Line", report.id, L10n.t("Выезд полиции отменён"), text)
	if not str(record.source_id).is_empty() and call.get("source_id") == record.source_id:
		end_call()
	case_closed.emit(record.id)


func add_case_message(id: String, role: String, text: String) -> bool:
	var record := case_by_id(id)
	if role in ["Crew", "Police Desk"] or not _editable(record) or text.strip_edges().is_empty():
		return false
	_add_message(record.messages, role, text)
	_record("Messages", id, tr("%s message") % tr(role), text.strip_edges())
	changed.emit()
	if role == "Resident":
		resident_message_received.emit(id, text.strip_edges())
	elif role != "Dispatcher":
		var sender: String = tr(role)
		notice.emit("Dispatch", "case/" + id, sender, text)
	else:
		player_message.emit("case", id, text.strip_edges())
	return true


func crew_caption(crew: Dictionary) -> String:
	return tr("%s — %s") % [tr(crew.id), crew_status_label(crew.status)]


func crew_status_label(status: String) -> String:
	return tr("Available", "crew") if status == "Available" else tr(status)


func crew_by_id(id: String) -> Dictionary:
	for crew in crews:
		if crew.id == id:
			return crew
	return {}


func crew_return_due(crew_id: String) -> int:
	return int(_crew_return_due.get(crew_id, -1))


func can_assign_case(record: Dictionary) -> bool:
	var no_crew: bool = record.get("no_crew", false) or incoming.get(record.get("source_id", ""), {}).get("no_crew", false)
	return not dispatch_suspended and _editable(record) and record.crew.is_empty() \
		and not no_crew and not directory.address(record.address_id).is_empty()


func crew_assignment_refusal(case_id: String, crew_id: String) -> String:
	if crew_assignment_review.is_valid() and can_assign_case(case_by_id(case_id)) \
			and crew_by_id(crew_id).get("status") == "Available":
		return crew_assignment_review.call(case_id, crew_id)
	return ""


func assign_crew(case_id: String, crew_id: String) -> bool:
	var record := case_by_id(case_id)
	var crew := crew_by_id(crew_id)
	if not can_assign_case(record):
		return false
	if crew.is_empty() or crew.status != "Available":
		return false
	var refusal := crew_assignment_refusal(case_id, crew_id)
	if not refusal.is_empty():
		add_crew_message(crew_id, "Crew", refusal, case_id)
		return false
	crew.case_id = case_id
	crew.status = "En Route"
	record.crew = crew_id
	_add_dispatch("crew", crew_id, record, record.address_id)
	_record("Dispatches", case_id, tr("%s assigned") % tr(crew_id), "", {"crew": crew_id, "tone": "Available"})
	accept_resident_call(case_id)
	changed.emit()
	return true


func return_crew(id: String, recovery_minutes: int = 0) -> void:
	var crew := crew_by_id(id)
	if crew.is_empty() or crew.status not in ["On Site", "En Route"]:
		return
	var case_id: String = crew.case_id
	for action in dispatch_actions:
		if (action.case_id == case_id and action.service == "crew" and action.responder == id
				and action.state in ["en_route", "on_site"]):
			action.state = "cancelled"
			action.erase("crew_review_pending")
	var record := case_by_id(case_id)
	if not record.is_empty():
		record.crew = ""
	crew.case_id = ""
	crew.return_case_id = case_id
	crew.status = "Returning"
	_crew_return_due[id] = minute + CREW_RETURN_MINUTES + recovery_minutes
	_record("Dispatches", case_id, "%s · %s" % [tr(id), tr("Returning")], "", {"crew": id, "tone": "Returning"})
	changed.emit()


func crew_case_context(id: String) -> String:
	var crew := crew_by_id(id)
	return crew.get("return_case_id", "") if crew.get("status") == "Returning" else crew.get("case_id", "")


func add_crew_message(id: String, role: String, text: String, related_case: Variant = null,
		reveals_specialty: bool = false) -> bool:
	var crew := crew_by_id(id)
	if is_ended() or crew.is_empty() or text.strip_edges().is_empty():
		return false
	var case_id := crew_case_context(id) if related_case == null else str(related_case)
	_add_message(crew.messages, role, text, case_id)
	_record("Messages", case_id, tr("%s / %s") % [tr(id), tr(role)], text.strip_edges(), {"crew": id})
	changed.emit()
	if role != "Dispatcher":
		notice.emit("Crews", id, tr(id), text)
	elif related_case != null and not case_id.is_empty():
		crew_detail_forwarded.emit(id, case_id, reveals_specialty)
	else:
		player_message.emit("crew", id, text.strip_edges())
	return true


func active_crew_dispatch(crew_id: String, case_id: String) -> Dictionary:
	for action in dispatch_actions:
		if action.service == "crew" and action.responder == crew_id and action.case_id == case_id \
				and action.state in ["en_route", "on_site"]:
			return action
	return {}


func forward_crew_detail(crew_id: String, case_id: String, question: String, text: String,
		reveals_specialty: bool = false) -> void:
	if not _editable(case_by_id(case_id)):
		return
	var action := active_crew_dispatch(crew_id, case_id)
	if action.is_empty() or action.details.has(question):
		return
	action.details[question] = true
	add_crew_message(crew_id, "Dispatcher", L10n.t("Уточнение. %s") % text, case_id, reveals_specialty)


func report_label(report: Dictionary) -> String:
	var case_id: String = str(report.get("case_id", ""))
	if not case_id.is_empty():
		return case_id
	var address: String = str(report.get("address", ""))
	return address if not address.is_empty() else str(report.get("id", ""))


func send_police_report(address_id: String, reason: String, priority: String, case_id: String = "") -> bool:
	var record := case_by_id(case_id)
	if not str(record.get("address_id", "")).is_empty():
		address_id = record.address_id
	var address := directory.address(address_id)
	if dispatch_suspended or not _editable(record) or address.is_empty() or reason.strip_edges().is_empty() \
			or priority not in ["Routine", "Urgent"]:
		return false
	if has_active_police_report(case_id):
		return false
	var text := tr("%s | %s\n%s") % [tr(priority), address, reason.strip_edges()]
	police_reports.push_front({
		"id": "PL-%03d" % (police_reports.size() + 1), "case_id": case_id,
		"address_id": address_id, "address": address, "priority": priority, "status": "Sent",
	})
	var refusal := DispatchLanguage.police_refusal(reason, record.get("source_id", ""), police_case(record))
	var report_id: String = police_reports[0].id
	var ref := report_label(police_reports[0])
	_add_message(police_messages, "Dispatcher", "%s · %s" % [ref, text], case_id)
	_record("Dispatches", case_id, tr("Report sent to Police Line"), text, {"tone": "Sent"})
	if not accept_resident_call(case_id) and call.get("tag") == "police-desk" and call.get("status") == "Connected":
		_add_message(call.messages, "Dispatcher", L10n.t("Передал рапорт %s по линии полиции.") % ref)
		end_call()
	changed.emit()
	if refusal.is_empty():
		police_reply_requested.emit(report_id, "Unit Dispatched", L10n.t("Рапорт принят. Патруль направлен по адресу %s.") % address)
	else:
		police_reply_requested.emit(report_id, "Declined", refusal)
	return true


## Story cases where a patrol is a valid answer: keywords in the report never turn the police away.
func police_case(record: Dictionary) -> bool:
	return bool(incoming.get(record.get("source_id", ""), {}).get("police", false))


func has_active_police_report(case_id: String) -> bool:
	return police_reports.any(func(report: Dictionary) -> bool:
		return report.case_id == case_id and report.status in ["Sent", "Unit Dispatched", "On Site"]
	)


## True when an open case has no crew or active police dispatch and has been sitting untouched.
func case_awaiting_response(record: Dictionary) -> bool:
	if record.is_empty() or record.get("status") == "Closed":
		return false
	var source_id: String = str(record.get("source_id", ""))
	if source_id.ends_with("-chat"):
		return false
	if not str(record.get("crew", "")).is_empty() or has_active_police_report(str(record.get("id", ""))):
		return false
	var last_at := message_minute(str(record.get("time", "12:00 AM")))
	var history: Array = record.get("messages", [])
	if not history.is_empty():
		last_at = maxi(last_at, message_minute(str(history.back().get("time", "12:00 AM"))))
	return minute - last_at >= 8


func deliver_police_reply(id: String, status: String, text: String) -> void:
	if is_ended():
		return
	for report in police_reports:
		if report.id != id:
			continue
		if not str(report.case_id).is_empty() and not _editable(case_by_id(report.case_id)):
			return
		var allowed := {"Sent": ["Declined", "Unit Dispatched"], "Unit Dispatched": ["On Site"]}
		if status not in allowed.get(report.status, []):
			return
		report.status = status
		if status == "Unit Dispatched":
			_add_dispatch("police", id, case_by_id(report.case_id), report.address_id)
		var ref := report_label(report)
		_add_message(police_messages, "Police Desk", "%s · %s" % [ref, text], report.case_id)
		_record("Dispatches", report.case_id, "%s · %s" % [ref, tr(status)], text, {"tone": status})
		changed.emit()
		notice.emit("Police Line", id, L10n.t("Ответ полиции"), text)
		return


func finish_police_visit(id: String, text: String) -> void:
	for report in police_reports:
		if report.id == id and report.status == "On Site":
			report.status = "Closed"
			add_police_message("Police Desk", "%s · %s" % [report_label(report), text], report.case_id)
			return


func _add_dispatch(service: String, responder: String, record: Dictionary, address_id: String) -> void:
	var source_id: String = record.get("source_id", "")
	var source: Dictionary = incoming.get(source_id, {})
	var expected: String = source.get("target_address_id", "")
	dispatch_actions.append({
		"service": service, "responder": responder, "case_id": record.get("id", ""),
		"source_id": source_id, "address_id": address_id, "minute": minute,
		"reaction_minutes": -1 if source.is_empty() else minute - int(source.minute),
		"arrival_minute": minute + int(TRAVEL_MINUTES[service]), "arrived_minute": -1,
		"destination": "unknown" if expected.is_empty() else ("correct" if expected == address_id else "wrong"),
		"state": "en_route", "details": {},
	})


func _resolve_travel() -> void:
	for action in dispatch_actions:
		if action.get("crew_review_pending", false):
			continue
		if action.state == "en_route" and minute >= action.arrival_minute:
			_arrive_at_address(action)
		if action.state == "on_site" and minute >= action.arrived_minute + CREW_WORK_MINUTES:
			_finish_crew_work(action)
	for id in _crew_return_due.keys():
		if minute >= _crew_return_due[id]:
			_crew_return_due.erase(id)
			var crew := crew_by_id(id)
			crew.status = "Available"
			crew.erase("return_case_id")
			_add_message(crew.messages, "Crew", L10n.t("На базе. Готовы к следующему выезду."))
			_record("Dispatches", "", "%s · %s" % [tr(id), crew_status_label(crew.status)], "", {"crew": id, "tone": "Available"})
			changed.emit()
			notice.emit("Crews", id, tr(id), L10n.t("Бригада вернулась на базу."))


func _arrive_at_address(action: Dictionary) -> void:
	action.arrived_minute = action.arrival_minute
	var address := directory.address(action.address_id)
	var message := (L10n.t("%s. По этому адресу вызов не подтвердился.") if action.destination == "wrong"
		else L10n.t("Прибыли по адресу %s.")) % address
	if action.service == "crew":
		var crew := crew_by_id(action.responder)
		crew.status = "On Site"
		action.state = "on_site"
		_add_message(crew.messages, "Crew", message, action.case_id)
		_record("Messages", action.case_id, "%s · %s" % [tr(crew.id), tr("On Site")], message, {"crew": crew.id})
		changed.emit()
		notice.emit("Crews", action.responder, tr(action.responder), message)
		return
	action.state = "arrived"
	changed.emit()
	if police_case(case_by_id(action.case_id)) or action.source_id.begins_with("n2-") \
			or action.source_id.begins_with("n3-") or action.source_id.begins_with("n4-"):
		deliver_police_reply(action.responder, "On Site", message)
	else:
		police_reply_requested.emit(action.responder, "On Site", message)
	dispatch_resolved.emit(action.duplicate())


func _finish_crew_work(action: Dictionary) -> void:
	action.state = "finished"
	dispatch_resolved.emit(action.duplicate())
	var crew := crew_by_id(action.responder)
	if crew.status != "On Site":
		return
	if action.destination != "wrong":
		var record := case_by_id(action.case_id)
		if record.status != "Closed":
			record.resolution = "resolved"
			_mark_case_closed(record)
		var message := L10n.t("Работа завершена. Возвращаемся на базу.")
		_add_message(crew.messages, "Crew", message, action.case_id)
		notice.emit("Crews", action.responder, tr(action.responder), message)
	return_crew(action.responder)


func add_police_message(role: String, text: String, case_id: String = "") -> void:
	if is_ended() or text.strip_edges().is_empty():
		return
	_add_message(police_messages, role, text, case_id)
	_record("Messages", case_id, tr("Police Line / %s") % tr(role), text.strip_edges())
	changed.emit()
	if role != "Dispatcher":
		notice.emit("Police Line", "messages", L10n.t("Сообщение из полиции"), text)
	else:
		player_message.emit("police", case_id, text.strip_edges())


func _register_incoming(id: String, channel: String, details: Dictionary) -> bool:
	if is_ended() or id.is_empty() or incoming.has(id):
		return false
	var reported_address_id := str(details.get("reported_address_id", ""))
	var response_window := int(details.get("window", 0))
	if not directory.learn(reported_address_id, str(details.get("reported_address", "")).strip_edges()):
		return false
	incoming[id] = {
		"channel": channel, "case_id": "", "time": time_label(), "minute": minute, "messages": [],
		"name": str(details.get("name", "")), "phone": str(details.get("phone", "")),
		"priority": str(details.get("priority", "")), "carried": bool(details.get("carried", false)),
		"deadline": mini(SHIFT_END, minute + response_window) if response_window > 0 else 0,
		"unit": str(details.get("unit", "")), "police": bool(details.get("police", false)),
		"no_crew": bool(details.get("no_crew", false)),
		"reported_address_id": reported_address_id,
		"target_address_id": str(details.get("target_address_id", "")),
	}
	_create_incoming_case(id)
	return true


func receive_chat(event_id: String, details: Dictionary, text: String) -> bool:
	if is_ended() or text.strip_edges().is_empty():
		return false
	if incoming.has(event_id):
		if incoming[event_id].channel != "chat":
			return false
	elif not _register_incoming(event_id, "chat", details):
		return false
	_append_incoming_line(event_id, "Resident", text)
	var source := incoming[event_id]
	_record("Messages", source.case_id, "Входящее сообщение", text.strip_edges())
	changed.emit()
	var target := "case/" + str(source.case_id)
	var title := str(source.name) if not str(source.name).is_empty() else "Входящее сообщение"
	notice.emit("Dispatch", target, title, text)
	return true


func open_service_case(event_id: String, details: Dictionary, issue: String) -> bool:
	if not _register_incoming(event_id, "service", details):
		return false
	return set_case_note(incoming[event_id].case_id, issue)


func _append_incoming_line(id: String, role: String, text: String) -> void:
	var source := incoming[id]
	_add_message(source.messages, role, text)
	var record := case_by_id(source.case_id)
	if not record.is_empty():
		_add_message(record.messages, role, text)


func start_call(direction: String, party: String, system_party: bool = false,
		event_id: String = "", details: Dictionary = {}) -> bool:
	if is_ended() or not call.is_empty() or direction not in ["Incoming", "Outgoing"] \
			or (dispatch_suspended and event_id == "police-desk"):
		return false
	var incoming_case := direction == "Incoming" and not bool(details.get("internal", false))
	if incoming_case:
		if event_id.is_empty():
			while incoming.has("call-%d" % _next_call):
				_next_call += 1
			event_id = "call-%d" % _next_call
			_next_call += 1
		var known := details.duplicate()
		if not known.has("name"):
			known.name = tr(party) if system_party else party
		if not _register_incoming(event_id, "call", known):
			return false
	_call_serial += 1
	var ring_limit := int(details.get("missed_after_minutes", 0))
	call = {"direction": direction, "party": party, "system_party": system_party, "serial": _call_serial,
		"source_id": event_id if incoming_case else "", "tag": event_id, "status": "Ringing", "messages": [],
		"context_case": str(details.get("context_case", "")),
		"voice": str(details.get("voice", "male")), "fallback": str(details.get("fallback", "")),
		"started_minute": minute, "expires_minute": minute + ring_limit if ring_limit > 0 else 0}
	call_changed.emit()
	return true


func call_party_label() -> String:
	if call.is_empty():
		return ""
	return tr(call.party) if call.system_party else call.party


func connect_call() -> void:
	if call.is_empty() or call.status != "Ringing" or (dispatch_suspended and not str(call.source_id).is_empty()):
		return
	call.status = "Connected"
	call_changed.emit()


func add_call_line(role: String, text: String) -> void:
	if call.is_empty() or call.status != "Connected" or text.strip_edges().is_empty():
		return
	_add_message(call.messages, role, text)
	if not str(call.source_id).is_empty():
		var record := case_by_id(incoming[call.source_id].case_id)
		_add_message(record.call_transcript, role, text)
		changed.emit()
	call_changed.emit()
	if role != "Dispatcher":
		phone_line_received.emit()
	else:
		player_message.emit("phone", str(call.serial), text.strip_edges())


func remind_waiting_caller() -> bool:
	if is_ended() or dispatch_suspended or call.is_empty():
		return false
	if call.status == "Ringing" and call.direction == "Incoming":
		var source: Dictionary = incoming.get(call.source_id, {})
		var started: int = call.get("started_minute", source.get("minute", minute))
		if not call.get("ring_reminded", false) and minute - started >= RING_REMINDER_MINUTES:
			call.ring_reminded = true
			ringing_reminded.emit()
			changed.emit()
			return true
	elif call.status == "Connected" and not call.get("silence_reminded", false) and not call.messages.is_empty():
		var latest: Dictionary = call.messages.back()
		if latest.role in ["Resident", "Police Desk"] and minute - message_minute(latest.time) >= CALL_REMINDER_MINUTES:
			call.silence_reminded = true
			add_call_line(latest.role, L10n.t("Алло? Вы ещё на линии?"))
			return true
	return false


func accept_resident_call(case_id: String, accepted: bool = true) -> bool:
	if dispatch_suspended and accepted:
		return false
	var source_id: String = call.get("source_id", "")
	if source_id.is_empty() or call.get("status") != "Connected" or incoming[source_id].case_id != case_id:
		return false
	if accepted:
		var text := L10n.t("Заявку принял. Спасибо, что позвонили.")
		_add_message(call.messages, "Dispatcher", text)
		_add_message(case_by_id(case_id).call_transcript, "Dispatcher", text)
	end_call()
	return true


func decline_call() -> void:
	if call.get("direction") != "Incoming" or call.get("status") != "Ringing":
		return
	var declined := call.duplicate()
	end_call()
	var source_id: String = declined.source_id
	if not source_id.is_empty():
		incoming[source_id].channel = "chat"
		var text: String = declined.fallback
		if text.is_empty():
			text = L10n.t("Не смог дозвониться. Можно продолжить здесь?")
		receive_chat(source_id, {}, text)
	call_declined.emit(declined)


func end_call() -> void:
	if call.is_empty():
		return
	var lines := PackedStringArray()
	for message: Dictionary in call.messages:
		lines.append("%s  %s: %s" % [message.time, tr(message.role), message.text])
	var source: Dictionary = incoming.get(call.source_id, {})
	_record("Calls", source.get("case_id", ""), tr("%s call / %s (%s)") % [
		tr(call.direction), call_party_label(), tr("ended") if call.status == "Connected" else tr("not connected"),
	], "\n".join(lines), {} if call.status == "Connected" else {"tone": "Declined"})
	call.clear()
	call_changed.emit()
	changed.emit()


func _editable(record: Dictionary) -> bool:
	return not is_ended() and not record.is_empty() and record.status != "Closed"


func _add_message(list: Array, role: String, text: String, case_id: String = "") -> void:
	var entry := {"time": time_label(), "role": role, "text": text.strip_edges()}
	if not case_id.is_empty():
		entry.case_id = case_id
	list.append(entry)


## One Shift Log line. `extra` may carry "crew" (crew id, linked in the log) and "tone" (a status
## name from TerminalUI.status_color that colours the entry's title).
func _record(kind: String, id: String, title: String, detail: String = "", extra: Dictionary = {}) -> void:
	var entry := {"time": time_label(), "kind": kind, "case_id": id, "title": title, "detail": detail}
	entry.merge(extra)
	journal.push_front(entry)
