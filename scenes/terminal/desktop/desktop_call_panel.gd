extends RefCounted
## The floating phone panel: resident, police and boss calls, plus the reaction to call state changes.

const CALL_WIDTH := 362.0
const BOSS_CALL_WIDTH := 350.0
const CALL_TOP := 70.0
const CALL_TRANSCRIPT_MAX_HEIGHT := 154.0

var panel: PanelContainer
var actions: HFlowContainer
var transcript: VBoxContainer
var last_status := ""

var _desktop: DispatchDesktop
var _body: VBoxContainer
var _boss_history_open := false


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func build() -> void:
	panel = TerminalUI.panel(_desktop, "dialog", 8, 9)
	panel.z_index = 18
	panel.custom_minimum_size.x = CALL_WIDTH
	panel.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	var layout := TerminalUI.column(panel, 5)
	_body = TerminalUI.column(layout, 5)
	actions = HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 5)
	actions.add_theme_constant_override("v_separation", 5)
	actions.alignment = FlowContainer.ALIGNMENT_END
	layout.add_child(actions)
	layout.sort_children.connect(fit, CONNECT_DEFERRED)
	panel.hide()


func show() -> void:
	var d := _desktop
	var session := d.session
	if d.shutting_down or d.rebooting or session.call.is_empty() or d.modal_kind in DispatchDesktop.ROOM_VIEWS \
			or is_instance_valid(d._scare):
		return
	if session.call.direction == "Incoming" and session.call.status == "Ringing":
		d._notifications.incoming_call(session.call_party_label(), session.call.get("ring_reminded", false))
		return
	panel.show()
	var width := BOSS_CALL_WIDTH if d.night != null and d.night.is_boss_call() else CALL_WIDTH
	panel.custom_minimum_size.x = width
	d._notifications.call_panel_open(width)
	_render()


func hide() -> void:
	panel.hide()
	_desktop._notifications.call_panel_open()
	_desktop.briefing.queue_guide_refresh()


func fit() -> void:
	if not panel.visible:
		return
	var safe_rect := _desktop._safe_rect
	# Wrapped labels and the button flow update their minimum size after layout.
	var minimum := panel.get_combined_minimum_size()
	if is_instance_valid(transcript):
		var transcript_scroll := transcript.get_parent() as ScrollContainer
		var chrome_height := minimum.y - transcript_scroll.get_combined_minimum_size().y
		var available_height := _desktop.taskbar.taskbar_top() - CALL_TOP - chrome_height - 6.0
		var limit := clampf(available_height, 26.0, CALL_TRANSCRIPT_MAX_HEIGHT)
		transcript_scroll.custom_minimum_size.y = minf(transcript.get_combined_minimum_size().y, limit)
		minimum = panel.get_combined_minimum_size()
	panel.size = minimum
	panel.position = Vector2(safe_rect.end.x - panel.size.x - 22, safe_rect.position.y + CALL_TOP)


## Reacts to DispatchSession.call_changed.
func call_changed() -> void:
	var d := _desktop
	var state := d.session.call
	d.room.refresh_status()
	d.call_button.visible = not state.is_empty()
	d.taskbar.update_line_status()
	if is_instance_valid(d._scare) and not d._scare.preview:
		return
	if state.is_empty():
		_boss_history_open = false
		d._notifications.incoming_call()
		hide()
		d.audio.phone.stop()
		d.audio.voice.stop()
		last_status = ""
		d.audio.play_cue("phone_hangup")
	elif last_status != state.status:
		last_status = state.status
		if state.status == "Connected":
			if d.modal_kind in DispatchDesktop.SIDE_ACTIVITIES:
				d._close_dialog(false)
			d._notifications.incoming_call()
			d.audio.phone.stop()
			d.audio.play_cue("phone_pickup")
			show()
		elif state.direction == "Incoming":
			d.dialogs.pause_snake()
			d._notifications.incoming_call(d.session.call_party_label(), state.get("ring_reminded", false))
			d.audio.phone.stream = d.audio.cue("phone_incoming_loop")
			d.audio.phone.play()
		else:
			d.audio.phone.stream = d.audio.cue("phone_ringback_loop")
			d.audio.phone.play()
			show()
	elif panel.visible:
		_render()
	d.briefing.queue_guide_refresh()
	d.pages.refresh()


func _render() -> void:
	transcript = null
	TerminalUI.clear(_body)
	TerminalUI.clear(actions)
	_phone_dialog()
	fit.call_deferred()
	_desktop.briefing.queue_guide_refresh()


func _phone_dialog() -> void:
	var d := _desktop
	var session := d.session
	var night := d.night
	var state := session.call
	if night != null and night.is_boss_call():
		_boss_phone_dialog(state)
		return
	var source: Dictionary = session.incoming.get(state.source_id, {})
	var record := session.case_by_id(source.get("case_id", state.get("context_case", "")))
	var heading := TerminalUI.column(TerminalUI.panel(_body, "section_header", 5, 6), 2)
	var title := TerminalUI.row(heading, 6)
	var caller := TerminalUI.label(title, session.call_party_label(), 18, true)
	caller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caller.add_theme_color_override("font_color", TerminalUI.BLUE)
	caller.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var status := TerminalUI.label(title, L10n.t("На связи") if state.status == "Connected" else d.tr(state.status), 12, true)
	status.add_theme_color_override("font_color", TerminalUI.status_color(state.status))
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var minimize := d._button(title, "−", hide, "MinimizeButton", "", 26)
	minimize.custom_minimum_size.x = 31
	minimize.tooltip_text = L10n.t("Свернуть звонок")
	minimize.accessibility_name = minimize.tooltip_text
	var address: String = record.get("address", "")
	if not address.is_empty():
		TerminalUI.wrapped(heading, address + (" · " + str(record.unit) if not str(record.unit).is_empty() else ""), 13, true) \
			.add_theme_color_override("font_color", TerminalUI.AMBER)
	var call_deadline := DispatchSession.display_deadline(record)
	if record.get("priority") == "urgent" and call_deadline > 0:
		TerminalUI.label(heading, L10n.t("Срочная · до ") + DispatchSession.format_time(call_deadline), 12, true) \
			.add_theme_color_override("font_color", TerminalUI.RED)
	var list := TerminalUI.scrolling(_body)
	transcript = list
	list.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	if state.messages.is_empty():
		TerminalUI.muted(list, L10n.t("Ожидаем собеседника…"))
	for message: Dictionary in state.messages:
		TerminalUI.phone_entry(list, message, session.call_party_label(), address, true)
	if state.status == "Connected" and d.apps.replies != null:
		var phone_thread := ""
		if state.tag == DispatchReplies.POLICE_TAG:
			phone_thread = "phone/" + str(state.serial)
		elif not source.is_empty():
			phone_thread = "resident-call/" + str(state.serial)
		if not phone_thread.is_empty():
			var speaking := DispatchTypingIndicator.new()
			speaking.thread = phone_thread
			speaking.speaking = true
			_body.add_child(speaking)
			speaking.visibility_changed.connect(fit, CONNECT_DEFERRED)
			d.apps.replies.typing_changed.connect(speaking.update_thread)
			speaking.update_thread(phone_thread, d.apps.replies.typing_speaker(phone_thread))
	if state.status == "Connected":
		if not source.is_empty():
			if night != null:
				var prompts := night.resident_prompts(source.case_id)
				if not prompts.is_empty():
					var choices := TerminalUI.column(_body, 3)
					for text in prompts:
						var question := d._button(choices, text, night.ask_resident.bind(source.case_id, text, true), "CallButton", "", 28)
						question.alignment = HORIZONTAL_ALIGNMENT_LEFT
						if night.resident_waiting(source.case_id, true):
							question.disabled = true
							question.tooltip_text = L10n.t("Дождись ответа на прошлый вопрос.")
			var accept := d._button(actions, L10n.t("Принять заявку"), _accept_call_case.bind(source.case_id), "CallButton", "check", 29)
			accept.disabled = session.dispatch_suspended
			TerminalUI.emphasis(accept)
		elif state.tag == DispatchReplies.POLICE_TAG:
			var context_case: String = state.get("context_case", "")
			if not context_case.is_empty() and session.case_by_id(context_case).get("status") != "Closed":
				var refer := d._button(_body, L10n.t("Объяснить ситуацию и запросить патруль"),
					_refer_from_phone.bind(context_case), "CallButton", "", 32)
				refer.disabled = session.dispatch_suspended
				TerminalUI.emphasis(refer, TerminalUI.BLUE)
	d._button(actions, d.tr("End Call"), session.end_call, "CallButton", "", 29)
	_scroll_to_latest_line(list.get_parent() as ScrollContainer)


func _scroll_to_latest_line(scroll: ScrollContainer) -> void:
	var tree := _desktop.get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(scroll) and not scroll.is_queued_for_deletion():
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


func _refer_from_phone(case_id: String) -> void:
	var d := _desktop
	var address: String = d.session.case_by_id(case_id).get("address_id", "")
	if d.session.send_police_report(address, d._referral_reason(case_id), "Urgent", case_id):
		hide()
		d.open_app("Police Line")
		d.audio.play_event("police_sent")


func _accept_call_case(id: String) -> void:
	if _desktop.session.accept_resident_call(id):
		_desktop.apps.show_case(id)
		_desktop.open_app("Dispatch")


func _boss_phone_dialog(state: Dictionary) -> void:
	var night := _desktop.night
	var ringing: bool = state.status == "Ringing"
	var accent := TerminalUI.AMBER if ringing else TerminalUI.GREEN
	var caller := TerminalUI.row(TerminalUI.panel(_body, "section_header", 6, 6), 8)
	var icon := TextureRect.new()
	icon.texture = TerminalUI.icon("phone")
	icon.modulate = accent
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(20, 20)
	caller.add_child(icon)
	var caller_text := TerminalUI.label(caller, L10n.t("Начальник"), 18, true)
	caller_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status := TerminalUI.label(caller, L10n.t("●  Входящий") if ringing else L10n.t("●  На связи"), 12, true)
	status.add_theme_color_override("font_color", accent)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not ringing:
		var speech := TerminalUI.column(TerminalUI.panel(_body, "text_well", 6, 7), 4)
		var heading := L10n.t("Итоги смены") if state.tag == NightOne.DEBRIEF else L10n.t("Инструктаж")
		var briefing_size := night.briefing().size()
		if state.tag == NightOne.INTRO and night.brief_step >= 0 and night.brief_step < briefing_size:
			heading = "%s  ·  %d/%d" % [heading, night.brief_step + 1, briefing_size]
		var caption := TerminalUI.label(speech, heading, 13, true)
		caption.add_theme_color_override("font_color", TerminalUI.BLUE)
		var latest: String = state.messages.back().text if not state.messages.is_empty() else L10n.t("Соединение…")
		var current := TerminalUI.scrolling(speech)
		(current.get_parent() as ScrollContainer).custom_minimum_size.y = 64
		TerminalUI.wrapped(current, latest, 15)
		if state.messages.size() > 1:
			var history := TerminalUI.button(actions, L10n.t("Скрыть") if _boss_history_open else L10n.t("История"),
				_toggle_boss_history, "", "log", 26)
			history.tooltip_text = L10n.t("Скрыть историю звонка") if _boss_history_open else L10n.t("История звонка")
			if _boss_history_open:
				var previous := TerminalUI.scrolling(_body)
				(previous.get_parent() as ScrollContainer).custom_minimum_size.y = 68
				for message: Dictionary in state.messages.slice(0, state.messages.size() - 1):
					TerminalUI.wrapped(previous, message.text, 14)
		if state.tag == NightOne.INTRO and night.brief_step < briefing_size:
			_desktop._button(actions, L10n.t("Пропустить обучение"), _desktop.briefing.finish_briefing, "", "", 26)
	_boss_phone_controls(state)


func _toggle_boss_history() -> void:
	_boss_history_open = not _boss_history_open
	show()


func _boss_phone_controls(state: Dictionary) -> void:
	var d := _desktop
	var night := d.night
	if state.status == "Ringing":
		_focus_boss_button(d._button(actions, L10n.t("Ответить"), d.session.connect_call), L10n.t("Прими звонок начальника."))
	elif state.tag == NightOne.DEBRIEF:
		if not state.messages.is_empty():
			var finish := d._button(actions, L10n.t("Завершить"), d.session.end_call, "", "", 28)
			finish.tooltip_text = L10n.t("Закончить разговор")
			_focus_boss_button(finish, L10n.t("В шесть утра итоги откроются сами."))
	elif night.brief_step >= 0:
		var step: Dictionary = night.briefing()[night.brief_step]
		if night.demo_viewed:
			_focus_boss_button(d._button(actions, L10n.t("К упражнению"), d.briefing.show_brief_app.bind(step.app)),
				L10n.t("Вернись к подсказке в приложении."))
		else:
			_focus_boss_button(d._button(actions, L10n.t("Открыть «%s»") % step.label, d.briefing.show_brief_app.bind(step.app)),
				L10n.t("Открой приложение, о котором говорит начальник."))
	d._button(actions, L10n.t("Свернуть"), hide)


## Marks the boss call's main action for the tutorial pointer; each caller states its own hint.
func _focus_boss_button(button: Button, hint: String) -> void:
	button.set_meta("guide_target", "boss")
	button.set_meta("guide_caption", hint)
	TerminalUI.emphasis(button)
