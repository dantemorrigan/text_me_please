class_name DispatchApps
extends RefCounted

signal request_modal(kind: String, context: Dictionary)
signal open_application(app: String)
signal rendered(page: Control)

var session: DispatchSession
var selected_case := ""
var selected_crew := "Electric 01"
var directory_query := ""
var selected_address := ""
var log_filter := "All"
var selected_log: Dictionary = {}
var drafts := {}
var message_positions := {}
var _page: Control
var _rendered_app := ""


func _init(state: DispatchSession) -> void:
	session = state


func render(app: String, page: Control) -> void:
	var prior_focus := page.get_viewport().gui_get_focus_owner()
	var focus_key := ""
	if app == _rendered_app and is_instance_valid(prior_focus) and page.is_ancestor_of(prior_focus):
		focus_key = str(prior_focus.get_meta("focus_key", ""))
	_rendered_app = app
	_page = page
	TerminalUI.clear(_page)
	match app:
		"Dispatch":
			_dispatch()
		"Crews":
			_crews()
		"Directory":
			_directory()
		"Shift Log":
			_log()
		"Police Line":
			_police()
		"End of Shift":
			_end_of_shift()
	if not focus_key.is_empty():
		for node in page.find_children("*", "Control", true, false):
			if node.get_meta("focus_key", "") == focus_key:
				node.grab_focus()
				break
	rendered.emit(page)


func _dispatch() -> void:
	var row := TerminalUI.row(_page)
	var queue := _section(row, tr("Case Queue"), 190)
	var conversation := _section(row, tr("Conversation"), 0)
	var card := _section(row, tr("Applicant Record"), 208)
	var queue_list := TerminalUI.scrolling(queue)
	if session.cases.is_empty():
		TerminalUI.muted(queue_list, tr("No requests"))
	for record in session.cases:
		var case_id: String = record.id
		var name := _caller(record)
		var caption := "%s, %s, %s, %s" % [name, record.issue, tr(record.status), record.time]
		var item := TerminalUI.button(queue_list, "", _select_case.bind(case_id), "QueueButton", "", 76)
		var lines := TerminalUI.column(TerminalUI.button_content(item, caption), 2)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var caller := TerminalUI.label(lines, name, 15, true)
		caller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var issue := TerminalUI.label(lines, record.issue, 14)
		issue.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var metadata := TerminalUI.row(lines)
		metadata.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var status := TerminalUI.status_label(metadata, tr(record.status), record.status, 13)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TerminalUI.timestamp(metadata, record.time)
		item.set_meta("focus_key", "case/" + case_id)
		_selected(item, "queue_row", case_id == selected_case)
	var actions := TerminalUI.row(queue, 4)
	var new_case := TerminalUI.button(actions, tr("New Case"), _modal.bind("new_case", {}), "", "new")
	TerminalUI.emphasis(new_case)
	new_case.disabled = session.is_ended()
	new_case.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var record := session.case_by_id(selected_case)
	var edit := TerminalUI.button(actions, tr("Edit"), _modal.bind("edit_case", {"id": selected_case}))
	edit.disabled = session.is_ended() or record.is_empty() or record.status == "Closed"
	if record.is_empty():
		TerminalUI.muted(conversation, tr("Select a request to open the conversation."))
		TerminalUI.muted(card, tr("No active record"))
		return
	var editable: bool = not session.is_ended() and record.status != "Closed"
	_messages(conversation, "case/" + record.id, record.messages, tr("No messages"))
	_compose(conversation, "case/" + record.id, tr("Write a reply"), tr("Send"),
		_send_case.bind(record.id), editable)
	var fields := TerminalUI.scrolling(card)
	_field(fields, tr("Caller name"), _caller(record))
	_field(fields, tr("Contact number"), record.phone)
	_field(fields, tr("Reported address"), record.address)
	var address_status := "Verified" if record.verified else "Unverified"
	TerminalUI.status_label(fields, tr("Confirmed by dispatcher") if record.verified else tr("Address unconfirmed"), address_status, 13)
	_field(fields, tr("Unit / entrance"), record.unit)
	_field(fields, tr("Reported issue"), record.issue)
	_field(fields, tr("Case ID / Received"), "%s · %s" % [record.id, record.time])
	_field(fields, tr("Case status"), tr(record.status), record.status)
	_field(fields, tr("Assigned crew"), tr(record.crew) if not record.crew.is_empty() else tr("Unassigned"))
	var verify := TerminalUI.button(card, tr("Verify Address"), _modal.bind("verify", {"id": record.id}))
	verify.disabled = not editable or record.address.is_empty() or record.verified
	var assign := TerminalUI.button(card, tr("Send Crew"), _modal.bind("assign", {"id": record.id}))
	TerminalUI.emphasis(assign)
	assign.disabled = not editable or not record.verified or not record.crew.is_empty()
	if editable and not record.verified:
		var hint := TerminalUI.muted(card, tr("Confirm the address first."), 12)
		hint.add_theme_color_override("font_color", TerminalUI.AMBER)
	var police := TerminalUI.button(card, tr("Contact Police"), _modal.bind("report", {"id": record.id}))
	TerminalUI.emphasis(police, TerminalUI.BLUE)
	police.disabled = not editable
	var close := TerminalUI.button(card, tr("Close Case"), _modal.bind("close_case", {"id": record.id}))
	close.disabled = not editable


func _crews() -> void:
	var row := TerminalUI.row(_page)
	var roster := _section(row, tr("On-duty crews"), 300)
	var list := TerminalUI.scrolling(roster)
	var detail := _section(row, tr("Crew record"))
	for crew in session.crews:
		var entry := TerminalUI.button(list, "", _select_crew.bind(crew.id), "QueueButton", "", 43)
		_crew_line(TerminalUI.button_content(entry, session.crew_caption(crew)), crew, 15, true)
		entry.set_meta("focus_key", "crew/" + str(crew.id))
		_selected(entry, "queue_row", crew.id == selected_crew)
	var crew := session.crew_by_id(selected_crew)
	if crew.is_empty():
		TerminalUI.muted(detail, tr("No crew selected"))
		return
	_crew_line(detail, crew, 21)
	var record := session.case_by_id(crew.case_id)
	if not record.is_empty():
		_field(detail, tr("Current assignment"), "%s · %s" % [record.id, record.address])
	else:
		TerminalUI.muted(detail, tr("No active assignment"))
	_messages(detail, "crew/" + crew.id, crew.messages, tr("No crew messages"))
	_compose(detail, "crew/" + crew.id, tr("Message crew"), tr("Send"), _send_crew.bind(crew.id), not session.is_ended())
	var controls := TerminalUI.row(detail)
	var assign := TerminalUI.button(controls, tr("Assign"), _modal.bind("assign", {"crew": crew.id}))
	TerminalUI.emphasis(assign)
	assign.disabled = session.is_ended() or crew.status != "Available"
	var next_status: String = {"En Route": "On Site", "Returning": "Available"}.get(crew.status, "")
	if not next_status.is_empty():
		var next := TerminalUI.button(controls, tr("Set %s") % tr(next_status), session.set_crew_status.bind(crew.id, next_status))
		next.disabled = session.is_ended()
	var recall := TerminalUI.button(controls, tr("Recall"), session.set_crew_status.bind(crew.id, "Returning"))
	TerminalUI.emphasis(recall, TerminalUI.AMBER)
	recall.disabled = session.is_ended() or crew.status not in ["En Route", "On Site"]


func _crew_line(parent: Node, crew: Dictionary, font_size: int, use_icon: bool = false) -> void:
	var line := TerminalUI.row(parent, 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_icon:
		var icon := TextureRect.new()
		icon.texture = TerminalUI.icon("crew")
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(icon)
	var name := TerminalUI.label(line, tr(crew.id), font_size, true)
	if use_icon:
		var name_width := TerminalUI.BOLD.get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		name.custom_minimum_size.x = minf(ceilf(name_width), 138.0)
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	TerminalUI.label(line, "—", font_size)
	var status := TerminalUI.status_label(line, tr(crew.status), crew.status, font_size)
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _directory() -> void:
	var layout := TerminalUI.column(_page)
	var toolbar := TerminalUI.row(layout)
	var query := TerminalUI.field(toolbar, tr("Search street or address"), 140)
	query.text = directory_query
	var results := TerminalUI.row(layout)
	results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var matches := _section(results, tr("Search Results"), 280)
	var result_list := TerminalUI.scrolling(matches)
	var history := _section(results, tr("Address History"))
	var history_list := TerminalUI.scrolling(history)
	query.text_changed.connect(_update_directory.bind(result_list, history_list))
	query.text_submitted.connect(func(_text: String) -> void:
		var first := result_list.get_child(0)
		if first is Button:
			first.grab_focus()
	)
	TerminalUI.button(toolbar, tr("Clear"), func() -> void:
		query.clear()
		_update_directory("", result_list, history_list)
		query.grab_focus()
	)
	_update_directory(directory_query, result_list, history_list)


func _update_directory(query: String, matches: VBoxContainer, history: VBoxContainer) -> void:
	directory_query = query
	TerminalUI.clear(matches)
	var addresses: Array[String] = session.address_book.duplicate()
	for record in session.cases:
		if not str(record.address).is_empty() and record.address not in addresses:
			addresses.append(record.address)
	addresses.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var shown: Array[String] = []
	for address in addresses:
		if address.containsn(query.strip_edges()):
			shown.append(address)
			var button := TerminalUI.button(matches, address, _select_address.bind(address, matches, history), "QueueButton", "address")
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.tooltip_text = address
			_selected(button, "queue_row", address == selected_address)
	if shown.is_empty():
		TerminalUI.muted(matches, tr("Directory is empty.") if addresses.is_empty() else tr("No matching addresses."))
	if selected_address not in shown:
		selected_address = ""
	_address_history(history)


func _address_history(history: VBoxContainer) -> void:
	TerminalUI.clear(history)
	if selected_address.is_empty():
		TerminalUI.muted(history, tr("Select an address to view its cases."))
		return
	TerminalUI.wrapped(history, selected_address, 18, true)
	var count := 0
	for record in session.cases:
		if str(record.address).nocasecmp_to(selected_address) != 0:
			continue
		var text := "%s · %s\n%s" % [record.id, tr(record.status), record.issue]
		var button := TerminalUI.button(history, text, _open_case.bind(record.id), "QueueButton", "", 51)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		count += 1
	if count == 0:
		TerminalUI.muted(history, tr("No cases at this address."))


func _log() -> void:
	var layout := TerminalUI.column(_page)
	var toolbar := TerminalUI.row(layout)
	for filter in ["All", "Calls", "Messages", "Dispatches"]:
		var tab := TerminalUI.button(toolbar, tr(filter), _select_filter.bind(filter), "TabButton")
		tab.set_meta("focus_key", "tab/" + filter)
		_selected(tab, "tab", log_filter == filter)
	var split := TerminalUI.row(layout)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var entries := _section(split, tr("Activity"), 310)
	var detail := _section(split, tr("Entry Details"))
	var list := TerminalUI.scrolling(entries)
	var count := 0
	for index in range(session.journal.size()):
		var entry := session.journal[index]
		if log_filter != "All" and entry.kind != log_filter:
			continue
		var button := TerminalUI.button(list, tr("%s · %s\n%s") % [entry.time, tr(entry.kind), entry.title],
			_select_log.bind(entry), "QueueButton", "", 51)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.set_meta("focus_key", "log/%d" % index)
		_selected(button, "queue_row", entry == selected_log)
		count += 1
	if count == 0:
		TerminalUI.muted(list, tr("No entries."))
	var selected := selected_log
	if selected.is_empty() or (log_filter != "All" and selected.kind != log_filter):
		TerminalUI.muted(detail, tr("Select an entry."))
		return
	var body := TerminalUI.scrolling(detail)
	TerminalUI.wrapped(body, selected.title, 17, true)
	TerminalUI.muted(body, tr("%s · %s") % [selected.time, tr(selected.kind)])
	if not str(selected.detail).is_empty():
		TerminalUI.wrapped(body, selected.detail)
	if not str(selected.case_id).is_empty():
		TerminalUI.button(body, tr("Open %s") % selected.case_id, _open_case.bind(selected.case_id))


func _police() -> void:
	var row := TerminalUI.row(_page)
	var messages := _section(row, tr("Police Desk"))
	var line := _section(row, tr("Police Line"), 228)
	_messages(messages, "police", session.police_messages, tr("No messages"))
	_compose(messages, "police", tr("Message the desk"), tr("Send"), _send_police, not session.is_ended())
	var available := session.call.is_empty()
	TerminalUI.status_label(line, tr("Line ready") if available else tr("Call in progress"),
		"Available" if available else "Ringing")
	var call := TerminalUI.button(line, tr("Call Desk"), _call_police, "", "phone")
	call.disabled = session.is_ended() or not session.call.is_empty()
	var report := TerminalUI.button(line, tr("Send Report"), _modal.bind("report", {}))
	TerminalUI.emphasis(report, TerminalUI.BLUE)
	report.disabled = session.is_ended()
	if not session.police_reports.is_empty():
		var latest := session.police_reports[0]
		_field(line, tr("Latest report"), str(latest.id))
		_field(line, tr("Status"), tr(latest.status), latest.status)
		_field(line, tr("Incident address"), str(latest.address))


func _end_of_shift() -> void:
	var layout := _section(_page, tr("Shift Handoff"))
	TerminalUI.label(layout, tr("06:00 AM"), 22, true)
	var body := TerminalUI.scrolling(layout)
	var count := 0
	for record in session.cases:
		if record.status != "Closed":
			TerminalUI.button(body, tr("%s · %s") % [record.id, record.issue], _open_case.bind(record.id))
			count += 1
	if count == 0:
		TerminalUI.muted(body, tr("No open cases."))
	var actions := TerminalUI.row(layout)
	TerminalUI.button(actions, tr("View Shift Log"), _open_app.bind("Shift Log"), "", "log")
	TerminalUI.button(actions, tr("Shut Down"), _modal.bind("shutdown", {}), "", "power")


func _section(parent: Node, name: String, width: int = 0) -> VBoxContainer:
	var panel := TerminalUI.panel(parent, "panel", 8, 7)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if width > 0:
		panel.custom_minimum_size.x = width
	else:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := TerminalUI.column(panel, 6)
	var heading := TerminalUI.panel(body, "section_header", 6, 3)
	TerminalUI.label(heading, name, 15, true)
	return body


func _messages(parent: Node, channel: String, entries: Array, empty_text: String) -> void:
	var well := TerminalUI.panel(parent, "text_well", 6, 6)
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var layout := TerminalUI.column(well)
	var list := TerminalUI.scrolling(layout)
	if entries.is_empty():
		TerminalUI.muted(list, empty_text)
	for message: Dictionary in entries:
		var asset: String = {
			"Resident": "message_resident", "Dispatcher": "message_dispatcher",
			"Crew": "message_crew",
		}.get(message.role, "message_system")
		var block := TerminalUI.column(TerminalUI.panel(list, asset, 6, 6), 2)
		var metadata := TerminalUI.row(block)
		var role := TerminalUI.label(metadata, tr(message.role), 13, true)
		role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var role_color: Color = {
			"Resident": TerminalUI.BLUE, "Crew": TerminalUI.BLUE,
			"Dispatcher": TerminalUI.GREEN, "System": TerminalUI.AMBER,
		}.get(message.role, TerminalUI.INK)
		role.add_theme_color_override("font_color", role_color)
		TerminalUI.timestamp(metadata, message.time)
		var line := TerminalUI.wrapped(block, message.text, 15)
		line.add_theme_font_override("font", TerminalUI.MONO)
	var scroll := list.get_parent() as ScrollContainer
	var previous: Dictionary = message_positions.get(channel, {"offset": 0, "at_end": true, "seen": 0})
	var jump := TerminalUI.button(layout, tr("New messages below"), Callable(), "TabButton", "down")
	jump.visible = not previous.at_end and previous.seen < entries.size()
	_restore_message_scroll(scroll, jump, channel, previous, entries.size())


func _restore_message_scroll(scroll: ScrollContainer, jump: Button, channel: String,
		previous: Dictionary, count: int) -> void:
	await scroll.get_tree().process_frame
	if not is_instance_valid(scroll) or scroll.is_queued_for_deletion():
		return
	var bar := scroll.get_v_scroll_bar()
	var at_end := func() -> bool: return bar.value >= bar.max_value - bar.page - 2
	bar.value = bar.max_value if previous.at_end else previous.offset
	var remember := func(_value: float) -> void:
		var bottom: bool = at_end.call()
		var last_seen := count if bottom else int(message_positions.get(channel, previous).seen)
		message_positions[channel] = {"offset": bar.value, "at_end": bottom, "seen": last_seen}
		if bottom:
			jump.hide()
	remember.call(bar.value)
	bar.value_changed.connect(remember)
	jump.pressed.connect(func() -> void: bar.value = bar.max_value)


func _compose(parent: Node, key: String, hint: String, caption: String, submit: Callable, editable: bool) -> void:
	var toolbar := TerminalUI.row(parent)
	var input := TerminalUI.field(toolbar, hint)
	input.text = drafts.get(key, "")
	input.set_meta("focus_key", "compose/" + key)
	input.editable = editable
	var send := TerminalUI.button(toolbar, caption, Callable())
	TerminalUI.emphasis(send)
	send.disabled = not editable or input.text.strip_edges().is_empty()
	input.text_changed.connect(func(value: String) -> void:
		drafts[key] = value
		send.disabled = not editable or value.strip_edges().is_empty()
	)
	send.pressed.connect(_submit.bind(input, key, submit))
	input.text_submitted.connect(func(_text: String) -> void: _submit(input, key, submit))


func _submit(input: LineEdit, key: String, handler: Callable) -> void:
	var text := input.text.strip_edges()
	if not input.editable or text.is_empty():
		return
	drafts.erase(key)
	if not handler.call(text):
		drafts[key] = text


func _field(parent: Node, title: String, value: String, status: String = "") -> void:
	var group := TerminalUI.column(parent, 1)
	TerminalUI.wrapped(group, title, 13, true)
	if status.is_empty():
		TerminalUI.wrapped(group, value if not value.is_empty() else "—", 14)
	else:
		TerminalUI.status_label(group, value, status)


func _caller(record: Dictionary) -> String:
	return record.name if not str(record.name).is_empty() else tr("Unknown caller")


func _selected(button: Button, skin: String, active: bool) -> void:
	if active:
		TerminalUI.select(button, skin)


func _select_case(id: String) -> void:
	selected_case = id
	render("Dispatch", _page)


func _select_crew(id: String) -> void:
	selected_crew = id
	render("Crews", _page)


func _select_address(address: String, matches: VBoxContainer, history: VBoxContainer) -> void:
	selected_address = address
	_update_directory(directory_query, matches, history)


func _select_filter(filter: String) -> void:
	log_filter = filter
	selected_log = {}
	render("Shift Log", _page)


func _select_log(entry: Dictionary) -> void:
	selected_log = entry
	render("Shift Log", _page)


func _open_case(id: String) -> void:
	selected_case = id
	_open_app("Dispatch")


func _open_app(app: String) -> void:
	open_application.emit(app)


func _modal(kind: String, context: Dictionary) -> void:
	request_modal.emit(kind, context)


func _send_case(text: String, id: String) -> bool:
	return session.add_case_message(id, "Dispatcher", text)


func _send_crew(text: String, id: String) -> bool:
	return session.add_crew_message(id, "Dispatcher", text)


func _send_police(text: String) -> bool:
	session.add_police_message("Dispatcher", text)
	return true


func _call_police() -> void:
	session.start_call("Outgoing", "Police Desk", true)
