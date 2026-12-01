extends RefCounted
## Case dialogs of the dispatch desktop: dispatcher notes, crew assignment, police reports, closing cases.

var _desktop: DispatchDesktop


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func note_dialog(case_id: String) -> void:
	var d := _desktop
	var record := d.session.case_by_id(case_id)
	var address: String = record.get("address", "")
	if not address.is_empty():
		var caption := TerminalUI.label(d.modal_body, address, 15, true)
		caption.add_theme_color_override("font_color", TerminalUI.BLUE)
	TerminalUI.label(d.modal_body, L10n.t("Причина вызова"), 13, true)
	var note := OptionButton.new()
	note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	d.modal_body.add_child(note)
	var incident := incident_reason(case_id)
	var saved: String = record.get("issue", "")
	var options := PackedStringArray([incident, L10n.t("Нужно уточнить причину"), ""])
	if not saved.is_empty() and saved not in options:
		options.append(saved)
	for text in options:
		note.add_item(text if not text.is_empty() else L10n.t("Без заметки"))
		note.set_item_metadata(note.item_count - 1, text)
	note.select(0 if saved.is_empty() else options.find(saved))
	var save := d._button(d.modal_buttons, L10n.t("Сохранить заметку"), _save_note.bind(case_id, note))
	save.set_meta("guide_target", "save_note")
	TerminalUI.emphasis(save)
	d.dialogs.cancel_button()
	note.grab_focus()


func _save_note(case_id: String, note: OptionButton) -> void:
	var d := _desktop
	if d.session.set_case_note(case_id, note.get_selected_metadata()):
		d._close_dialog()


func incident_reason(case_id: String) -> String:
	var d := _desktop
	return d.night.incident_reason(case_id) if d.night != null else L10n.t("Обращение жильца")


func referral_reason(case_id: String) -> String:
	var d := _desktop
	return d.night.referral_reason(case_id) if d.night != null else incident_reason(case_id)


func assignment_dialog(context: Dictionary) -> void:
	var d := _desktop
	var record_picker := OptionButton.new()
	record_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var crew_picker := OptionButton.new()
	crew_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	crew_picker.set_meta("guide_target", "crew_picker")
	TerminalUI.label(d.modal_body, L10n.t("Заявка с адресом"), 13, true)
	d.modal_body.add_child(record_picker)
	TerminalUI.label(d.modal_body, d.tr("Available crew"), 13, true)
	d.modal_body.add_child(crew_picker)
	for record in d.session.cases:
		if d.session.can_assign_case(record):
			if not context.has("id") or context.id == record.id:
				record_picker.add_item(d.tr("%s · %s") % [record.id, record.address])
				record_picker.set_item_metadata(record_picker.item_count - 1, record.id)
	for crew in d.session.crews:
		if crew.status == "Available" and (not context.has("crew") or context.crew == crew.id):
			crew_picker.add_item(d.session.crew_caption(crew))
			crew_picker.set_item_metadata(crew_picker.item_count - 1, crew.id)
	record_picker.fit_to_longest_item = false
	crew_picker.fit_to_longest_item = false
	if record_picker.item_count == 0:
		record_picker.add_item(L10n.t("Нет свободных заявок с адресом"))
		record_picker.disabled = true
	if crew_picker.item_count == 0:
		crew_picker.add_item(d.tr("No crews available"))
		crew_picker.disabled = true
	if not record_picker.disabled and not crew_picker.disabled:
		var forecast := TerminalUI.wrapped(d.modal_body, "", 14)
		var update_forecast := func() -> void:
			var record := d.session.case_by_id(str(record_picker.get_selected_metadata()))
			var limit := DispatchSession.last_crew_departure(record)
			var late: bool = d.session.minute > limit or record.get("status") == "Closed"
			var finish := d.session.minute + int(DispatchSession.TRAVEL_MINUTES.crew) + DispatchSession.CREW_WORK_MINUTES
			forecast.text = L10n.t("Выехать до %s. Работы закончатся около %s.") % [
				DispatchSession.format_time(limit), DispatchSession.format_time(finish)] if not late else \
				L10n.t("Для завершения заявки нужно было выехать до %s.") % DispatchSession.format_time(limit)
			forecast.add_theme_color_override("font_color", TerminalUI.AMBER if late else TerminalUI.GREEN)
		update_forecast.call()
		record_picker.item_selected.connect(func(_index: int) -> void: update_forecast.call())
		d.session.clock_changed.connect(update_forecast)
		forecast.tree_exiting.connect(func() -> void: d.session.clock_changed.disconnect(update_forecast), CONNECT_ONE_SHOT)
	var error := TerminalUI.muted(d.modal_body, "")
	error.add_theme_color_override("font_color", TerminalUI.AMBER)
	error.hide()
	var send := d._button(d.modal_buttons, d.tr("Assign"), _assign.bind(record_picker, crew_picker, error))
	send.set_meta("guide_target", "send_crew")
	if d._guide != null:
		crew_picker.item_selected.connect(func(_index: int) -> void: d.briefing.refresh_guide())
	send.disabled = d.session.dispatch_suspended or record_picker.disabled or crew_picker.disabled or d.session.is_ended()
	d.dialogs.cancel_button().grab_focus()


func _assign(record: OptionButton, crew: OptionButton, error: Label) -> void:
	var d := _desktop
	var case_id := str(record.get_selected_metadata())
	var crew_id := str(crew.get_selected_metadata())
	if d.session.assign_crew(case_id, crew_id):
		d._close_dialog()
		d.audio.play_cue("report_confirmed")
	else:
		var refusal := d.session.crew_assignment_refusal(case_id, crew_id)
		error.text = refusal if not refusal.is_empty() else L10n.t("Назначение недоступно. Проверьте статус заявки и бригады.")
		error.show()


func report_dialog(context: Dictionary) -> void:
	var d := _desktop
	var picker := OptionButton.new()
	picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	picker.fit_to_longest_item = false
	TerminalUI.label(d.modal_body, L10n.t("Открытая заявка"), 13, true)
	d.modal_body.add_child(picker)
	for record in d.session.cases:
		if record.status != "Closed" and not str(record.address_id).is_empty():
			if not context.has("id") or context.id == record.id:
				picker.add_item("%s · %s" % [record.id, record.address])
				picker.set_item_metadata(picker.item_count - 1, record.id)
	if picker.item_count == 0:
		TerminalUI.muted(d.modal_body, L10n.t("Нет открытых заявок с адресом."))
		d.dialogs.cancel_button().grab_focus()
		return
	TerminalUI.label(d.modal_body, d.tr("Reason for referral"), 13, true)
	var reason := TerminalUI.wrapped(d.modal_body, referral_reason(picker.get_selected_metadata()))
	picker.item_selected.connect(func(_index: int) -> void:
		reason.text = referral_reason(picker.get_selected_metadata())
	)
	TerminalUI.label(d.modal_body, d.tr("Priority"), 13, true)
	var priority := OptionButton.new()
	priority.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for level in ["Routine", "Urgent"]:
		priority.add_item(d.tr(level))
		priority.set_item_metadata(priority.item_count - 1, level)
	d.modal_body.add_child(priority)
	var error := TerminalUI.muted(d.modal_body, "")
	error.add_theme_color_override("font_color", TerminalUI.AMBER)
	error.hide()
	var send := d._button(d.modal_buttons, d.tr("Send Report"), _send_report.bind(picker, priority, error))
	send.disabled = d.session.dispatch_suspended or d.session.is_ended()
	d.dialogs.cancel_button()
	picker.grab_focus()


func _send_report(picker: OptionButton, priority: OptionButton, error: Label) -> void:
	var d := _desktop
	var case_id: String = picker.get_selected_metadata()
	var record := d.session.case_by_id(case_id)
	if d.session.send_police_report(record.get("address_id", ""), referral_reason(case_id), priority.get_selected_metadata(), case_id):
		d._close_dialog(false)
		d.open_app("Police Line")
		d.audio.play_cue("report_confirmed")
	else:
		error.text = L10n.t("Нет связи, заявка закрыта или рапорт по ней уже отправлен.")
		error.show()


func close_case_dialog(context: Dictionary) -> void:
	var d := _desktop
	var id: String = context.get("id", "")
	if d.night != null and d.session.case_by_id(id).get("source_id") == NightOne.INTRO + "-chat":
		TerminalUI.muted(d.modal_body, L10n.t("Закрыть чат с начальником и пропустить инструктаж?"))
	else:
		TerminalUI.muted(d.modal_body, d.tr("Close %s and keep its messages in the shift log?") % id)
	d._button(d.modal_buttons, d.tr("Close Case"), _close_case.bind(id))
	d.dialogs.cancel_button().grab_focus()


func _close_case(case_id: String) -> void:
	var d := _desktop
	d.session.close_case(case_id)
	d._close_dialog()
