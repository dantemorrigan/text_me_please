extends SceneTree
## Smoke for message feedback: the case address is highlighted for every caller of every night
## (RU and EN, text chats and phone transcripts), the notification chime and its setting, and one
## message at a time to crews and the police desk (questions and clarifications wait for the answer).
## godot --headless --path <project> --script res://tests/messages_smoke.gd

const DESKTOP := preload("res://scenes/terminal/dispatch_desktop.tscn")
const DesktopAudio := preload("res://scenes/terminal/desktop/desktop_audio.gd")

var _failed := false


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "Fallsboro Messages QA %d" % OS.get_process_id())
	_run.call_deferred()


func _require(condition: bool, detail: String) -> void:
	if not condition:
		_failed = true
		push_error(detail)
		print("FAIL ", detail)


func _wait_until(condition: Callable, seconds: float, detail: String) -> void:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			_require(false, detail)
			return
		await process_frame


func _start() -> DispatchDesktop:
	var ui := DESKTOP.instantiate() as DispatchDesktop
	ui.play_night_one = true
	var account := ShopAccount.new()
	account.start_shift()
	ui.shop_account = account
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.size = Vector2(1008, 630)
	ui.clock_timer.stop()
	ui.night.skip_briefing()
	return ui


func _finish(ui: DispatchDesktop) -> void:
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _run() -> void:
	root.size = Vector2i(1008, 630)
	GameSettings.load_settings(true)
	_address_in_every_case()
	GameLocale.apply("ru")
	await _address_rendered()
	await _notification_sounds()
	await _resident_case_notifications()
	await _one_message_at_a_time()
	await _journal_links()
	print("MESSAGES SMOKE ", "FAILED" if _failed else "OK")
	quit(1 if _failed else 0)


## Every caller's first message names the address the way the case card shows it, so the chat can
## highlight it. A new caller whose text drifts from its "street" fails here.
func _address_in_every_case() -> void:
	for language in ["ru", "en"]:
		GameLocale.apply(language)
		var lists := {"night 1": NightOne.EVENTS, "night 2": NightTwo.CASES, "night 3": NightThree.CALLS,
			"night 3 (legacy)": NightThree.LEGACY_CALLS, "night 4": NightFour.REQUESTS}
		for night_name: String in lists:
			for event: Dictionary in lists[night_name]:
				if not event.has("street") or not event.has("text"):
					continue
				var span := TerminalUI.address_span(str(event.text), str(event.street))
				_require(span.y > 0, "%s %s (%s): address «%s» is not found in the caller's message" % [
					language, night_name, event.id, event.street])
	_require(TerminalUI.address_span("Ash Avenue, 6, second floor", "6 Ash Avenue").y > 0,
		"The address must be found with street and number swapped")
	_require(TerminalUI.address_span("Ash Avenue, 61", "6 Ash Avenue").y == 0,
		"House 61 is not house 6")


## Lena (night 1, text chat) and phone callers get the same amber address.
func _address_rendered() -> void:
	var ui := _start()
	ui.session.advance_minutes(NightOne.FIRST_CASE_MINUTE - ui.session.minute)
	await process_frame
	var case_id: String = ui.session.incoming[NightOne.CAT].case_id
	ui.apps.show_case(case_id, false)
	ui.open_app("Dispatch")
	await process_frame
	await process_frame
	var highlighted := ui.page.find_children("*", "RichTextLabel", true, false).filter(func(label: RichTextLabel) -> bool:
		return label.get_parsed_text().contains(ui.session.case_by_id(case_id).address))
	_require(not highlighted.is_empty(), "Lena's address must be highlighted in her text chat")
	await _finish(ui)


func _notification_sounds() -> void:
	_require(GameSettings.notification_sounds(), "Notification sounds must be on by default")
	var ui := _start()
	await process_frame
	var heard: Array[bool] = []
	ui._notifications.chime.connect(func(soft: bool, _app: String, _target: String, _title: String) -> void: heard.append(soft))
	ui._notifications._next_chime_at = 0
	ui.session.notice.emit("Crews", "Plumbing 01", "Plumbing 01", "test")
	_require(heard == [false], "A notification must ring")
	_require(ui.audio.notice.playing, "The chime must actually play")
	_require(ui.audio.notice.stream.resource_path.ends_with("crew_radio.wav"), "A crew message must sound like the radio")
	ui.audio.notice.stop()
	var kinds := {
		"chat": DesktopAudio.notice_sound("Dispatch", "case/x", "Caller"),
		"crew": DesktopAudio.notice_sound("Crews", "Plumbing 01", "Plumbing 01"),
		"police": DesktopAudio.notice_sound("Police Line", "messages", "x"),
		"supplies": DesktopAudio.notice_sound("Запасы", "food", "x"),
		"pager": DesktopAudio.notice_sound("Dispatch", PersonalInbox.TARGET, "x"),
		"power": DesktopAudio.notice_sound("Dispatch", "generator", "x"),
		"security": DesktopAudio.notice_sound("Cameras", "channel/0", "x"),
		"lock": DesktopAudio.notice_sound("Cameras", "channel/1", L10n.t("Замок перегревается")),
	}
	var distinct := {}
	for sound: String in kinds.values():
		_require(ResourceLoader.exists(DesktopAudio.EVENT_PATH + sound + ".wav") or sound == "chat_incoming", "Missing event sound " + sound)
		distinct[sound] = true
	_require(distinct.size() == kinds.size(), "Every kind of notification must have its own sound: %s" % kinds)
	_require(DesktopAudio.notice_sound("Cameras", "channel/2", L10n.t("Камера %02d без сигнала") % 3).is_empty(),
		"A lost camera plays its static, not a second chime")
	var cameras := ui.audio.camera_signal
	ui.surveillance.set_online(2, false)
	_require(cameras.playing, "A camera going dark must crackle")
	cameras.stop()
	GameSettings.set_value("audio", "notification_sounds", false)
	ui._notifications._next_chime_at = 0
	ui.session.notice.emit("Crews", "Electric 01", "Electric 01", "test")
	_require(not ui.audio.notice.playing, "With notification sounds off the chime must stay silent")
	GameSettings.set_value("audio", "notification_sounds", true)
	await _finish(ui)



## A resident's follow-up must still notify when their open case chat is already on screen.
func _resident_case_notifications() -> void:
	var ui := _start()
	var session := ui.session
	session.advance_minutes(NightOne.FIRST_CASE_MINUTE - session.minute)
	await process_frame
	var case_id: String = session.incoming[NightOne.CAT].case_id
	ui.apps.show_case(case_id, false)
	ui.open_app("Dispatch")
	await process_frame
	ui._notifications._next_chime_at = 0
	var accepted := session.add_case_message(case_id, "Resident", "Я всё ещё жду ответа.")
	_require(accepted, "A resident follow-up must be accepted")
	_require(int(ui._notifications.unread.get("Dispatch", {}).get("case/" + case_id, 0)) == 1,
		"A resident follow-up must add an unread notification even in its open chat")
	_require(ui._notifications._previews.any(func(entry: Dictionary) -> bool:
		return entry.app == "Dispatch" and entry.target == "case/" + case_id and entry.detail == "Я всё ещё жду ответа."),
		"The notification center must show the resident's latest message")
	_require(ui.audio.notice.playing, "A resident follow-up must play the notification sound")
	# Final thank-you + emoji when a crew closes the case must remain unread with the text preview intact.
	ui._notifications.mark_read("Dispatch", "case/" + case_id)
	ui._notifications._next_chime_at = 0
	session.add_case_message(case_id, "Resident", L10n.t("Плюша со мной! Спасибо вам огромное."))
	session.add_case_message(case_id, "Resident", ":smile:")
	session.settle_case(case_id, "resolved")
	_require(int(ui._notifications.unread.get("Dispatch", {}).get("case/" + case_id, 0)) == 1,
		"Closing a resolved case must keep the resident's final message unread")
	_require(ui._notifications._previews.any(func(entry: Dictionary) -> bool:
		return entry.app == "Dispatch" and entry.target == "case/" + case_id and entry.detail == L10n.t("Плюша со мной! Спасибо вам огромное.")),
		"A trailing emoji must not overwrite the resident's final message preview")
	await _finish(ui)


func _one_message_at_a_time() -> void:
	var ui := _start()
	var session := ui.session
	var replies := ui.apps.replies
	session.advance_minutes(NightOne.FIRST_CASE_MINUTE - session.minute)
	await process_frame
	var case_id: String = session.incoming[NightOne.CAT].case_id
	# Callers: a second question waits until the first one is answered (chat and quick questions).
	var asked := func() -> int:
		return session.case_by_id(case_id).messages.filter(func(message: Dictionary) -> bool: return message.role == "Dispatcher").size()
	var keys: Array = NightOne.CAT_QUESTIONS.keys()
	ui.night.ask_cat(case_id, keys[0])
	var after_question: int = asked.call()
	_require(replies.thread_busy("case/" + case_id), "Lena must be answering the first question")
	ui.night.ask_cat(case_id, keys[1])
	for text in ui.night.resident_prompts(case_id):
		ui.night.ask_resident(case_id, text)
	_require(asked.call() == after_question, "A second question to a caller must wait for the answer")
	ui.apps.show_case(case_id, false)
	ui.open_app("Dispatch")
	await process_frame
	await process_frame
	var question_buttons := ui.page.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
		return button.text == NightOne.CAT_QUESTIONS[keys[1]][0])
	_require(not question_buttons.is_empty() and question_buttons.all(func(button: Button) -> bool: return button.disabled),
		"Quick questions must wait while the caller is typing")
	await _wait_until(func() -> bool: return not replies.thread_busy("case/" + case_id), 6.0, "Lena must answer")
	await process_frame
	question_buttons = ui.page.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
		return button.text == NightOne.CAT_QUESTIONS[keys[1]][0])
	_require(not question_buttons.is_empty() and not question_buttons[0].disabled, "Quick questions come back after the answer")
	for key: String in NightOne.CAT_QUESTIONS:
		session.add_case_message(case_id, "Resident", NightOne.CAT_QUESTIONS[key][1])
	await _wait_until(func() -> bool: return not replies.thread_busy("case/" + case_id), 6.0, "Lena must finish typing")
	_require(session.assign_crew(case_id, "Plumbing 01"), "Plumbing 01 must take Lena's case")
	await process_frame
	var crew := session.crew_by_id("Plumbing 01")
	var sent := func() -> int:
		return crew.messages.filter(func(message: Dictionary) -> bool: return message.role == "Dispatcher").size()
	var updates := ui.night.crew_updates("Plumbing 01", case_id)
	_require(updates.size() >= 2, "Both clarifications must be available to forward")
	if updates.size() >= 2:
		ui.apps._forward_crew_update("Plumbing 01", case_id, updates[0][0])
		var after_first: int = sent.call()
		_require(replies.crew_busy("Plumbing 01"), "The crew must be answering the first clarification")
		ui.apps._forward_crew_update("Plumbing 01", case_id, updates[1][0])
		replies.ask_crew_question("Plumbing 01", "Какой у вас статус?")
		_require(sent.call() == after_first, "Nothing else may reach the crew before it answers")
		ui.open_app("Crews")
		ui.apps.selected_crew = "Plumbing 01"
		ui.pages.refresh()
		await process_frame
		var forward_buttons := ui.page.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
			return button.text == updates[1][2])
		_require(not forward_buttons.is_empty() and forward_buttons.all(func(button: Button) -> bool: return button.disabled),
			"The second clarification button must wait for the answer")
		await _wait_until(func() -> bool: return not replies.crew_busy("Plumbing 01"), 6.0, "The crew must answer")
		await process_frame
		forward_buttons = ui.page.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
			return button.text == updates[1][2])
		_require(not forward_buttons.is_empty() and not forward_buttons[0].disabled,
			"The clarification button must come back once the crew answered")
		ui.apps._forward_crew_update("Plumbing 01", case_id, updates[1][0])
		_require(sent.call() == after_first + 1, "The second clarification goes out after the answer")
	# Police: the second prompt waits until the desk answers the first.
	var prompts := replies.police_prompts()
	var police_sent := func() -> int:
		return session.police_messages.filter(func(message: Dictionary) -> bool: return message.role == "Dispatcher").size()
	replies.ask_police(prompts[0])
	var police_after_first: int = police_sent.call()
	_require(replies.police_busy(), "The desk must be answering")
	replies.ask_police(prompts[1])
	_require(police_sent.call() == police_after_first, "A second police question must wait for the answer")
	await _wait_until(func() -> bool: return not replies.police_busy(), 6.0, "The desk must answer")
	replies.ask_police(prompts[1])
	_require(police_sent.call() == police_after_first + 1, "The next police question goes out after the answer")
	await _finish(ui)


## Shift Log: rows carry the coloured type and case number, the details link the case, its address
## and the crew, and the links open the right app.
func _journal_links() -> void:
	var ui := _start()
	var session := ui.session
	session.advance_minutes(NightOne.FIRST_CASE_MINUTE - session.minute)
	await process_frame
	var case_id: String = session.incoming[NightOne.CAT].case_id
	_require(session.assign_crew(case_id, "Plumbing 01"), "Plumbing 01 must take Lena's case")
	var entry: Dictionary = {}
	for item in session.journal:
		if item.has("crew"):
			entry = item
			break
	_require(entry.get("crew") == "Plumbing 01", "A crew assignment must remember its crew in the log")
	ui.open_app("Shift Log")
	ui.apps._select_log(entry)
	await process_frame
	await process_frame
	var texts := ui.page.find_children("*", "RichTextLabel", true, false).map(
		func(label: RichTextLabel) -> String: return label.text)
	var joined := "\n".join(texts)
	_require(joined.contains("[url=case:%s]" % case_id), "The log entry must link its case")
	_require(joined.contains("[url=address:"), "The log entry must link the case address")
	_require(joined.contains("[url=crew:Plumbing 01]"), "The log entry must link the crew")
	_require(joined.contains("[url=log:"), "The log entry must link the rest of the case timeline")
	_require(JournalView.escape("[b]x") == "[lb]b]x", "Player-visible text must not be read as BBCode")
	ui.apps._log_link("crew:Plumbing 01")
	_require(ui.apps.selected_crew == "Plumbing 01", "A crew link must open that crew's chat")
	var address: String = session.case_by_id(case_id).address_id
	ui.apps._log_link("address:" + address)
	_require(ui.apps.selected_address == address, "An address link must open it in the directory")
	await _finish(ui)
