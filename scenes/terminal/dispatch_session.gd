class_name DispatchSession
extends RefCounted

signal changed
signal clock_changed
signal shift_ended
signal message_received
signal call_changed

const DATE := "01/17/1999"
const SHIFT_END := 360

var minute := 0
var cases: Array[Dictionary] = []
var journal: Array[Dictionary] = []
var police_messages: Array[Dictionary] = []
var police_reports: Array[Dictionary] = []
var address_book: Array[String] = []
var call: Dictionary = {}
var crews: Array[Dictionary] = [
	{"id": "Electric 01", "role": "Electrician", "status": "Available", "case_id": "", "messages": []},
	{"id": "Plumbing 01", "role": "Plumber", "status": "Available", "case_id": "", "messages": []},
]


func time_label() -> String:
	return "%d:%02d AM" % [12 if minute < 60 else floori(minute / 60.0), minute % 60]


func advance_minutes(amount: int) -> void:
	var previous := minute
	minute = clampi(minute + maxi(0, amount), 0, SHIFT_END)
	if minute != previous:
		clock_changed.emit()
	if previous < SHIFT_END and minute == SHIFT_END:
		shift_ended.emit()
		changed.emit()


func is_ended() -> bool:
	return minute >= SHIFT_END


func case_by_id(case_id: String) -> Dictionary:
	for record in cases:
		if record.id == case_id:
			return record
	return {}


func create_case(fields: Dictionary) -> String:
	if is_ended() or str(fields.get("issue", "")).strip_edges().is_empty():
		return ""
	var id := "FD-%03d" % (cases.size() + 1)
	cases.push_front({
		"id": id, "name": str(fields.get("name", "")).strip_edges(),
		"phone": str(fields.get("phone", "")).strip_edges(),
		"address": str(fields.get("address", "")).strip_edges(),
		"unit": str(fields.get("unit", "")).strip_edges(),
		"issue": str(fields.issue).strip_edges(),
		"time": time_label(), "verified": false, "status": "Open", "crew": "",
		"messages": [],
	})
	_record("Dispatches", id, tr("Case opened"))
	changed.emit()
	return id


func edit_case(id: String, fields: Dictionary) -> bool:
	var record := case_by_id(id)
	var issue := str(fields.get("issue", "")).strip_edges()
	if not _editable(record) or issue.is_empty():
		return false
	var address := str(fields.get("address", "")).strip_edges()
	if address != record.address:
		if not record.crew.is_empty():
			return false
		record.verified = false
		record.address = address
	for key in ["name", "phone", "unit"]:
		record[key] = str(fields.get(key, "")).strip_edges()
	record.issue = issue
	_record("Dispatches", id, tr("Case updated"))
	changed.emit()
	return true


func verify_address(id: String) -> void:
	var record := case_by_id(id)
	if not _editable(record) or record.address.is_empty() or record.verified:
		return
	record.verified = true
	_record("Dispatches", id, tr("Address verified"))
	changed.emit()


func close_case(id: String) -> void:
	var record := case_by_id(id)
	if not _editable(record):
		return
	var crew := crew_by_id(record.crew)
	if not crew.is_empty() and crew.case_id == id:
		crew.case_id = ""
		crew.status = "Returning"
	record.status = "Closed"
	_record("Dispatches", id, tr("Case closed"))
	changed.emit()


func add_case_message(id: String, role: String, text: String) -> bool:
	var record := case_by_id(id)
	if not _editable(record) or text.strip_edges().is_empty():
		return false
	_add_message(record.messages, role, text)
	_record("Messages", id, tr("%s message") % tr(role), text.strip_edges())
	changed.emit()
	if role != "Dispatcher":
		message_received.emit()
	return true


func crew_caption(crew: Dictionary) -> String:
	return tr("%s — %s") % [tr(crew.id), tr(crew.status)]


func crew_by_id(id: String) -> Dictionary:
	for crew in crews:
		if crew.id == id:
			return crew
	return {}


func assign_crew(case_id: String, crew_id: String) -> bool:
	var record := case_by_id(case_id)
	var crew := crew_by_id(crew_id)
	if not _editable(record) or not record.verified or not record.crew.is_empty():
		return false
	if crew.is_empty() or crew.status != "Available":
		return false
	crew.case_id = case_id
	crew.status = "En Route"
	record.crew = crew_id
	_record("Dispatches", case_id, tr("%s assigned") % tr(crew_id))
	changed.emit()
	return true


func set_crew_status(id: String, status: String) -> void:
	var crew := crew_by_id(id)
	if crew.is_empty() or is_ended():
		return
	var allowed: Dictionary = {
		"En Route": ["On Site", "Returning"], "On Site": ["Returning"],
		"Returning": ["Available"], "Available": [],
	}
	if status not in allowed[crew.status]:
		return
	var case_id: String = crew.case_id
	if status == "Returning":
		var record := case_by_id(case_id)
		if _editable(record):
			record.crew = ""
		crew.case_id = ""
	crew.status = status
	_record("Dispatches", case_id, tr("%s: %s") % [tr(id), tr(status)])
	changed.emit()


func add_crew_message(id: String, role: String, text: String) -> bool:
	var crew := crew_by_id(id)
	if is_ended() or crew.is_empty() or text.strip_edges().is_empty():
		return false
	_add_message(crew.messages, role, text)
	_record("Messages", crew.case_id, tr("%s / %s") % [tr(id), tr(role)], text.strip_edges())
	changed.emit()
	if role != "Dispatcher":
		message_received.emit()
	return true


func send_police_report(address: String, reason: String, priority: String, case_id: String = "") -> bool:
	if is_ended() or address.strip_edges().is_empty() or reason.strip_edges().is_empty():
		return false
	var text := tr("%s | %s\n%s") % [tr(priority), address.strip_edges(), reason.strip_edges()]
	police_reports.push_front({
		"id": "PL-%03d" % (police_reports.size() + 1), "case_id": case_id,
		"address": address.strip_edges(), "priority": priority, "status": "Sent",
	})
	_add_message(police_messages, "Dispatcher", "%s · %s" % [police_reports[0].id, text])
	_record("Dispatches", case_id, tr("Report sent to Police Line"), text)
	changed.emit()
	return true


func set_police_report_status(id: String, status: String) -> bool:
	for report in police_reports:
		if report.id != id:
			continue
		var allowed: Dictionary = {"Sent": "Acknowledged", "Acknowledged": "Unit Dispatched"}
		if allowed.get(report.status) != status:
			return false
		report.status = status
		_add_message(police_messages, "System", "%s · %s" % [tr(id), tr(status)])
		_record("Dispatches", report.case_id, "%s · %s" % [tr(id), tr(status)])
		changed.emit()
		message_received.emit()
		return true
	return false


func add_police_message(role: String, text: String) -> void:
	if is_ended() or text.strip_edges().is_empty():
		return
	_add_message(police_messages, role, text)
	_record("Messages", "", tr("Police Line / %s") % tr(role), text.strip_edges())
	changed.emit()
	if role != "Dispatcher":
		message_received.emit()


func add_address(address: String) -> void:
	address = address.strip_edges()
	if not address.is_empty() and address not in address_book:
		address_book.append(address)
		changed.emit()


func start_call(direction: String, party: String, system_party: bool = false) -> bool:
	if is_ended() or not call.is_empty() or direction not in ["Incoming", "Outgoing"]:
		return false
	call = {"direction": direction, "party": party, "system_party": system_party, "status": "Ringing", "messages": []}
	call_changed.emit()
	return true


func call_party_label() -> String:
	if call.is_empty():
		return ""
	return tr(call.party) if call.system_party else call.party


func connect_call() -> void:
	if call.is_empty() or call.status != "Ringing":
		return
	call.status = "Connected"
	call_changed.emit()


func add_call_line(role: String, text: String) -> void:
	if call.is_empty() or call.status != "Connected" or text.strip_edges().is_empty():
		return
	_add_message(call.messages, role, text)
	call_changed.emit()


func end_call() -> void:
	if call.is_empty():
		return
	var lines := PackedStringArray()
	for message: Dictionary in call.messages:
		lines.append("%s  %s: %s" % [message.time, tr(message.role), message.text])
	_record("Calls", "", tr("%s call / %s (%s)") % [
		tr(call.direction), call_party_label(), tr("ended") if call.status == "Connected" else tr("not connected"),
	], "\n".join(lines))
	call.clear()
	call_changed.emit()
	changed.emit()


func _editable(record: Dictionary) -> bool:
	return not is_ended() and not record.is_empty() and record.status != "Closed"


func _add_message(list: Array, role: String, text: String) -> void:
	list.append({"time": time_label(), "role": role, "text": text.strip_edges()})


func _record(kind: String, id: String, title: String, detail: String = "") -> void:
	journal.push_front({"time": time_label(), "kind": kind, "case_id": id, "title": title, "detail": detail})
