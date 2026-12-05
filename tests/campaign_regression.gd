extends SceneTree
## Run with Godot's --headless --path <project> --script res://tests/campaign_regression.gd.
## The title screen and autosave use a separate user directory for this run.

const MENU := preload("res://scenes/main_menu.tscn")
const TEST_DIRECTORY := "Fallsboro Campaign QA"

var _menu: Control


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "%s %d" % [TEST_DIRECTORY, OS.get_process_id()])
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		quit(1)
		assert(condition, detail)


var _russian_left := {}
var _frames := 0


## In English mode no visible control may still show Cyrillic text.
func _scan_cyrillic(node: Node) -> void:
	if GameLocale.current() != "en":
		return
	if node is Control and node.is_visible_in_tree():
		for text: String in [node.get("text") if "text" in node else "", node.tooltip_text]:
			if L10n._has_cyrillic(text):
				_russian_left[text.substr(0, 90)] = str(node.get_path()).get_slice("/", 3)
	for child in node.get_children():
		_scan_cyrillic(child)


func _advance(ui: DispatchDesktop, minute: int) -> void:
	_require(minute >= ui.session.minute, "Test clock cannot go backwards")
	ui.session.advance_minutes(minute - ui.session.minute)
	_scan_cyrillic(root)


func _case(ui: DispatchDesktop, source: String) -> Dictionary:
	var id: String = ui.session.incoming.get(source, {}).get("case_id", "")
	var record := ui.session.case_by_id(id)
	_require(not record.is_empty(), "Expected case for " + source)
	return record


func _crew(ui: DispatchDesktop, source: String, crew: String) -> void:
	_require(ui.session.assign_crew(_case(ui, source).id, crew), "Assignment failed for " + source)


func _patrol(ui: DispatchDesktop, source: String) -> void:
	var id: String = _case(ui, source).id
	var reason := ui.night.referral_reason(id)
	_require(ui.session.send_police_report("", reason, "Urgent", id), "Police request failed for " + source)
	_require(not ui.session.send_police_report("", reason, "Urgent", id), "Duplicate patrol request must be rejected")
	var report: Dictionary = ui.session.police_reports[0]
	ui.session.deliver_police_reply(report.id, "Unit Dispatched", L10n.t("Патруль выехал."))


func _button(parent: Node, caption: String) -> Button:
	for candidate: Button in parent.find_children("*", "Button", true, false):
		if candidate.text == caption:
			return candidate
	return null


## Polls `condition` every frame instead of guessing a delay: slow frames cannot break the order checks.
func _wait_until(condition: Callable, seconds: float, detail: String) -> void:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		_require(Time.get_ticks_msec() < deadline, detail)
		await process_frame


## Night start: title card, then the boot screen, then the desktop. With `boss_call`, also waits for
## night 1's automatic boss call (about a second after the desktop appears) before skipping the briefing.
func _opening(number: int, boss_call: bool = false) -> DispatchDesktop:
	await _wait_until(func() -> bool: return _menu.night_number.is_visible_in_tree(), 10.0, "Missing title card")
	_require(_menu.night_number.text == L10n.t("Ночь %d") % number, "Wrong title card")
	await _wait_until(func() -> bool: return _menu.get_node("Shift/Boot").is_visible_in_tree(), 10.0, "Missing boot screen")
	_require(not _menu.night_number.is_visible_in_tree(), "Title card must be gone during boot")
	await _wait_until(func() -> bool: return is_instance_valid(_menu.desktop) and not _menu.shift_panel.visible, 10.0,
		"Desktop did not appear")
	var ui: DispatchDesktop = _menu.desktop
	_require(ui.shop_account.shift == number and ui.session.minute == 0, "Wrong starting shift")
	_require(ui.active_app.is_empty(), "Night must start on the desktop")
	if boss_call:
		await _wait_until(func() -> bool: return ui.session.call.get("tag", "") == NightOne.INTRO, 10.0,
			"The boss must call on his own after the onboarding")
	ui.clock_timer.stop()
	ui.night.skip_briefing()
	return ui


## Новая игра → onboarding (who the player is) → night 1 title card. It waits for the player and
## ignores the very key press that started the game.
func _onboarding() -> void:
	_require(not ShiftSaves.exists(ShiftSaves.AUTO), "Fixture: a fresh profile has no autosave")
	_menu._request_new_shift()
	await process_frame
	var card: OnboardingCard = _menu.onboarding
	_require(card != null and card.is_visible_in_tree(), "New game must open the onboarding screen")
	_require(card.continue_button.has_focus(), "Continue must have focus on the onboarding screen")
	_require(not _menu.night_number.is_visible_in_tree() and not is_instance_valid(_menu.desktop),
		"Onboarding comes before the night title and the shift")
	_require(not _menu.open_pause(), "Onboarding must not pause")
	var heading: Label = card.find_child("Heading", true, false)
	var expected := "Fallsboro, January 1999" if GameLocale.current() == "en" else "Фоллсборо, январь 1999"
	_require(heading != null and heading.text == expected, "Onboarding heading must be translated: " + heading.text)
	for index in OnboardingCard.LINES.size():
		var line: RichTextLabel = card.find_child("Line%d" % index, true, false)
		_require(line != null and line.get_parsed_text() == TranslationServer.translate(OnboardingCard.LINES[index]),
			"Onboarding line %d must be shown translated" % index)
	_press(KEY_ENTER)
	await process_frame
	_require(_menu.onboarding == card and not card._done, "The key that started the game must not skip the onboarding")
	await _wait_until(card.ready_for_input, 5.0, "Onboarding never accepted input")
	await create_timer(3.0).timeout
	_require(_menu.onboarding == card and not is_instance_valid(_menu.desktop), "Onboarding must wait for the player")
	_press(KEY_SPACE)
	await process_frame
	_require(_menu.onboarding == card, "Space is only pause: it must not close the onboarding")
	_press(KEY_ENTER)
	await _wait_until(func() -> bool: return _menu.onboarding == null, 5.0, "Enter must close the onboarding")


func _press(keycode: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.pressed = pressed
		root.push_input(key)


func _finish(ui: DispatchDesktop, next: int) -> void:
	_advance(ui, DispatchSession.SHIFT_END)
	await process_frame
	_require(ui.active_app == "End of Shift" and ui.night.summary_ready, "Shift must reach a successful handoff")
	var balance := ui.shop_account.balance
	_require(ui.night.summary_wage > 0 and ui.shop_account.paid_shift == ui.shop_account.shift, "Pay must reflect completed work")
	ui.session.finish_shift()
	_require(ui.shop_account.balance == balance, "Shift must pay only once")
	if next > ShopAccount.LAST_CAMPAIGN_SHIFT:
		_require(_button(ui.page, L10n.t("Начать ночь %d") % next) == null, "The demo must end after the fifth shift")
		return
	var button := _button(ui.page, L10n.t("Начать ночь %d") % next)
	_require(button != null and button.get_global_rect().size.y >= 48, "Missing primary next-night button")
	button.pressed.emit()


func _night_one(ui: DispatchDesktop) -> void:
	_require(ui.shop_account.balance == 500, "New campaign starting balance")
	_advance(ui, 45)
	var cat := _case(ui, NightOne.CAT)
	for entry: Array in ui.night._cat_questions().values():
		ui.session.add_case_message(cat.id, "Resident", entry[1])
	_require(not ui.session.assign_crew(cat.id, "Electric 01"), "Known mismatch must be rejected before departure")
	_require(ui.session.crew_by_id("Electric 01").messages.back().case_id == cat.id, "Refusal must link the case in the crew chat")
	_crew(ui, NightOne.CAT, "Plumbing 01")
	_require(not ui.session.assign_crew(cat.id, "Electric 01"), "Duplicate crew assignment must be rejected")
	for entry: Array in ui.night._cat_questions().values():
		ui.night.forward_crew_update("Plumbing 01", cat.id, entry[0])
	_advance(ui, 100)
	_require(ui.night.outcomes.get(NightOne.CAT, false), "Crew must rescue Lena's cat after both tips")
	_require(not cat.messages.any(func(message: Dictionary) -> bool: return message.role == "Crew"), "Crew chat leaked into applicant history")
	_advance(ui, 135)
	_crew(ui, "n1-light", "Electric 01")
	_advance(ui, 225)
	_crew(ui, "n1-water", "Plumbing 01")
	_advance(ui, NightOne.PERSONAL_MESSAGE_MINUTE)
	_require(ui.personal_inbox.contact_name() == L10n.t("Джонни"), "Johnny must appear near shift end")
	ui.personal_inbox.answer(true)
	ui._stand_button.pressed.emit()
	ui._move_in_room("office_door")
	await create_timer(4.6).timeout
	_require(ui.personal_inbox.answered_angry() and ui.rebooting, "Angry reply must reboot the PC")
	_require(ui.modal_kind == "office_door", "PC reboot must leave the player at the door")
	await create_timer(1.9).timeout
	_require(not ui.rebooting and ui.modal_kind == "office_door", "PC recovery must leave the physical scene open")
	ui.android_back()
	_require(ui.modal_kind == "room", "Back from the door must lead to the middle of the room")
	await _finish(ui, 2)


func _night_two(ui: DispatchDesktop) -> void:
	var night := ui.night as NightTwo
	_advance(ui, 48)
	_patrol(ui, NightTwo.PIZZA)
	_advance(ui, 71)
	_require(not night.outcomes.has(NightTwo.PIZZA), "Police must spend time travelling")
	_advance(ui, 103)
	_require(night.outcomes.get(NightTwo.PIZZA, false), "Patrol must rescue Emily")
	_crew(ui, NightTwo.ROOF, "Plumbing 01")
	_advance(ui, 145)
	_patrol(ui, NightTwo.SUBSTATION)
	_advance(ui, 170)
	var success := [L10n.t("Выполнено"), TerminalUI.GREEN]
	_require(TerminalUI.case_marker(_case(ui, NightTwo.ROOF)) == success
		and TerminalUI.case_marker(_case(ui, NightTwo.PIZZA)) == success,
		"Successful crew and police calls must share the same result in the queue")
	_require(_case(ui, NightTwo.SUBSTATION).resolution == "resolved", "Patrol must close Ray's original case")
	var generator_case := _case(ui, NightTwo.SUBSTATION_CHECK)
	_require(ui.session.police_messages.any(func(message: Dictionary) -> bool:
		return message.text == NightTwo.SUBSTATION_CLEARED and message.get("case_id") == generator_case.id
	), "Police follow-up must link to the new generator case")
	_crew(ui, NightTwo.SUBSTATION_CHECK, "Electric 01")
	_advance(ui, NightTwo.SCHEDULED_OUTAGE_MINUTE)
	_require(night.outage and ui.session.dispatch_suspended, "Overload must suspend dispatch")
	night.restart_generator()
	_advance(ui, 207)
	_require(not night.outage, "Generator must restore power")
	_advance(ui, 235)
	ui.session.close_case(_case(ui, NightTwo.FALSE_CALL).id)
	_require(_case(ui, NightTwo.FALSE_CALL).resolution == "false_call_declined", "Correct whiskey refusal must not count as a failure")
	_require(TerminalUI.case_marker(_case(ui, NightTwo.FALSE_CALL)) == [L10n.t("Отклонён"), TerminalUI.RED]
		and night.outcomes.get(NightTwo.FALSE_CALL, false), "Whiskey refusal gets a short red label and counts toward pay")
	_advance(ui, 274)
	night.request_sleeper_police()
	_advance(ui, NightTwo.PHOTO_MINUTE)
	_require(night.sleeper_until == -1 and ui.personal_inbox.contact_name() != L10n.t("Джонни"), "Sleeper patrol and crash-photo branch")
	_require(ui.personal_inbox.messages.size() == 1, "Angry Johnny branch must unlock the crash photo")
	ui.personal_inbox.open_photo()
	_require(ui.personal_inbox.photo_opened, "Crash photo must be viewable")
	await _finish(ui, 3)


func _night_three(ui: DispatchDesktop) -> void:
	var night := ui.night as NightThree
	_advance(ui, 61)
	_crew(ui, NightThree.RED_LEAK, "Plumbing 01")
	_advance(ui, 126)
	_require(_case(ui, NightThree.RED_LEAK).status == "Closed", "Martin's case must resolve")
	_crew(ui, "n3-no-heat", "Plumbing 01")
	_advance(ui, 140)
	_patrol(ui, NightThree.PARTY)
	_advance(ui, 190)
	_require(not _case(ui, NightThree.PARTY).messages.any(func(message: Dictionary) -> bool: return message.role == "Police Desk"),
		"Police follow-up must stay in the police channel")
	var party_case := _case(ui, NightThree.PARTY)
	_require(ui.session.police_messages.any(func(message: Dictionary) -> bool:
		return message.text.contains("teenagers" if GameLocale.current() == "en" else "подростки") and message.get("case_id") == party_case.id
	), "Police follow-up must link to the party case")
	_require(ui.personal_inbox.is_blue_cat(), "Blue Cat must appear in Personal")
	ui._stand_button.pressed.emit()
	ui._move_in_room("office_door")
	_advance(ui, NightThree.COURIER_MINUTE + 1)
	_require(night.courier_at_door() and night.outage, "False courier must appear even during a power outage")
	while not night.intruder_in_corridor() and ui.session.minute < NightThree.COURIER_MINUTE + NightThree.VISIT_MINUTES:
		_advance(ui, ui.session.minute + 1)
	_require(night.intruder_in_corridor(), "The false courier must get into the corridor during the outage")
	_advance(ui, night.office_until)
	_require(night.siege_active and ui._office_view.hold.is_visible_in_tree(), "The break-in must start the hold minigame at the door")
	var steps := 0
	while night.siege_active and steps < 1000:
		night.advance_siege(0.05)
		if steps % 3 == 0:
			ui._office_view.hold.pressed.emit()
		steps += 1
	_advance(ui, NightThree.COURIER_MINUTE + NightThree.VISIT_MINUTES + 1)
	_require(not night.failed() and not night.intruder_in_corridor(), "Holding the door must repel an intruder during the outage")
	ui.android_back()
	ui.android_back()
	_advance(ui, NightThree.KNOCK_MINUTE)
	night.peek_at_silhouette()
	_require(night.silhouette == NightThree.Silhouette.SEEN, "Silhouette must be visible on the first look")
	night.look_away_from_silhouette()
	night.peek_at_silhouette()
	_require(night.silhouette == NightThree.Silhouette.GONE, "Silhouette must disappear after looking away")
	_advance(ui, 301)
	_crew(ui, "n3-hall", "Electric 01")
	await _finish(ui, 4)


func _night_four(ui: DispatchDesktop) -> void:
	var night := ui.night as NightFour
	_require(ui.personal_inbox.is_blue_cat(), "Blue Cat must persist across the night transition")
	_require(ui.shop_account.add("water", 1), "Water is available")
	var orders := ui.shop_account.checkout(0)
	_require(orders.size() == 1, "Checkout must produce one order")
	_advance(ui, 15)
	_require(night.intercom_available() and night.intercom_answer("number").is_empty(), "Genuine courier must answer on request")
	night.ask_intercom("number")
	night.ask_intercom("contents")
	_require(night.intercom_answer("number").contains("%03d" % orders[0]), "Courier must know the order number")
	_require(not night.collect_delivery(), "Collection through a closed door must fail")
	ui.surveillance.force_door(0, SurveillanceSystem.Door.OPEN)
	var water: int = ui.shop_account.inventory.water
	_require(night.collect_delivery() and not night.collect_delivery() and ui.shop_account.inventory.water == water + 1, "Delivery must be collected exactly once")
	ui.surveillance.force_door(0, SurveillanceSystem.Door.CLOSED)
	_advance(ui, 48)
	_crew(ui, "n4-entrance", "Electric 01")
	_advance(ui, 107)
	_crew(ui, "n4-hot-water", "Plumbing 01")
	_advance(ui, 179)
	_crew(ui, "n4-flicker", "Electric 01")
	_advance(ui, 195)
	if night.outage:
		night.restart_generator()
	_advance(ui, night.courier_minute())
	_require(night.courier_at_door() and night.intercom_available(), "False courier at the intercom")
	night.dismiss_delivery()
	_require(night.courier_at_door() and night.intercom_refused(), "The false courier refuses to leave when told to")
	ui.surveillance.force_door(0, SurveillanceSystem.Door.LOCKED)
	_require(night.can_call_entrance_patrol(), "A patrol can be called to the entrance")
	night.request_entrance_police()
	_advance(ui, night.courier_minute() + DispatchSession.TRAVEL_MINUTES.police)
	_require(not night.courier_at_door() and not night.intruder_in_corridor(), "Only a patrol removes the false courier")
	ui.surveillance.force_door(0, SurveillanceSystem.Door.CLOSED)
	var water_case := _case(ui, "n4-water-meter")
	if water_case.get("priority") == "urgent":
		_advance(ui, maxi(ui.session.minute, int(water_case.get("deadline", 225))))
		_require(water_case.get("resolution", "") == "expired", "Unanswered urgent call must expire")
	_advance(ui, NightFour.DITCH_MINUTE)
	_patrol(ui, NightFour.DITCH)
	_advance(ui, NightFour.FINAL_MESSAGE_MINUTE)
	var ditch_case := _case(ui, NightFour.DITCH)
	_require(night.outcomes.get(NightFour.DITCH, false) and night.scene_events.has("final_message"), "Ditch call and final story beat")
	var patrol_result := ui.session.police_messages.any(func(message: Dictionary) -> bool:
		return message.text.contains("barrier" if GameLocale.current() == "en" else "ограждение") and message.get("case_id") == ditch_case.id
	)
	_require(ui.session.police_reports[0].status == "Closed" and patrol_result,
		"The fourth-night result must arrive before the case closes and link to the case from the police chat")
	await _finish(ui, 5)


func _night_five(ui: DispatchDesktop) -> void:
	var night: NightFive = ui.night as NightFive
	_require(night != null, "Night 5 must run with NightFive")
	_advance(ui, NightFive.N5_FIRST_REQUEST)
	if not ui.session.call.is_empty():
		ui.session.connect_call()
		ui.session.accept_resident_call(_case(ui, NightFive.MILES).id)
	var miles := _case(ui, NightFive.MILES)
	_require(not miles.is_empty() and not ui.session.can_assign_case(miles), "Miles Miller case must forbid crew assignment")
	if GameLocale.current() == "en":
		_require(miles.name == "Miles Miller" and miles.address == "22 Oak Road"
			and night.resident_prompts(miles.id).has("Please calm down. What happened?"),
			"Night 5 must localize names, addresses and questions loaded from JSON")
	_patrol(ui, NightFive.MILES)
	_advance(ui, 76)
	_crew(ui, NightFive.LENA, "Electric 01")
	_advance(ui, NightFive.FALSE_COURIER_MINUTES[0])
	_require(night.courier_at_door(), "First false courier must arrive in Night 5")
	night.request_entrance_police()
	_advance(ui, 146)
	_crew(ui, NightFive.HARRY, "Plumbing 01")
	_advance(ui, NightFive.BASEMENT_SLEEPER_MINUTE)
	_require(night.basement_sleeper_active(), "Homeless man must appear in basement on Camera 03")
	night.request_basement_police()
	_advance(ui, NightFive.BASEMENT_SLEEPER_MINUTE + DispatchSession.TRAVEL_MINUTES.police)
	_require(not night.basement_sleeper_active() and not night.outage, "Basement patrol must remove sleeper before generator damage")
	_advance(ui, 208)
	if not ui.session.call.is_empty():
		ui.session.connect_call()
		ui.session.accept_resident_call(_case(ui, NightFive.RODEO).id)
	_patrol(ui, NightFive.RODEO)
	_advance(ui, NightFive.FALSE_COURIER_MINUTES[1])
	_require(night.courier_at_door(), "Second false courier must arrive in Night 5")
	night.request_entrance_police()
	_advance(ui, NightFive.STALKER_MINUTE)
	_require(night.stalker_on_stairs(), "FNAF stalker must appear on Camera 03 first")
	night.request_basement_police()
	_require(night.basement_police_at > ui.session.minute and night.basement_police_at < night.stalker_advance_at,
		"A prompt dispatch from Camera 03 must give a patrol time to reach the stairs")
	_advance(ui, night.stalker_advance_at)
	_require(night.stalker_stage == 0 and not night.intruder_in_corridor(), "Patrol must intercept the stalker before he reaches the door")
	for source: String in [NightFive.MILES, NightFive.RODEO]:
		var id: String = _case(ui, source).id
		var reports := ui.session.police_reports.filter(func(report: Dictionary) -> bool: return report.case_id == id)
		_require(reports.size() == 1 and reports[0].status == "Closed", "Successful patrol must close the report: " + source)
		var result := L10n.t("Дом выгорел, внутри нашли тело женщины. Подозреваемый Майлз Миллер скрылся до приезда патруля.") if source == NightFive.MILES \
			else L10n.t("Мужчина был пьян. Выписали штраф за пьянство в общественном месте, коня забрали. Щиток обесточили.")
		var messages := ui.session.police_messages.filter(func(message: Dictionary) -> bool:
			return message.get("case_id") == id and message.text.ends_with(result))
		_require(messages.size() == 1, "A successful report must include the case result exactly once: " + source)
	_require(night.scene_events.get("miles_police_called", false), "Miles police call must be recorded for Night 6")
	_require(night.scene_events.get("rodeo_outcome", "") == "police" and not night.scene_events.get("rodeo_repeat", true),
		"Police on Rodeo must confiscate horse and prevent Night 7 repeat")
	await _finish(ui, 6)


func _developer_completion(ui: DispatchDesktop) -> void:
	var shift := ui.shop_account.shift
	var balance := ui.shop_account.balance
	ui._open_dialog("developer", {})
	var complete := _button(ui.modal_body, L10n.t("Завершить ночь со всеми заявками"))
	_require(complete != null and not complete.disabled, "A running campaign night must offer developer completion")
	complete.pressed.emit()
	await process_frame
	var events := ui.night.incidents()
	var full_pay := NightOne.CASE_PAY * events.size() + NightOne.COMPLETE_SHIFT_BONUS
	if shift == 2:
		full_pay += NightTwo.SERVICE_BONUS
	_require(ui.active_app == "End of Shift" and ui.night.summary_ready and not ui.night.failed()
		and ui.session.call.is_empty() and ui.clock_timer.is_stopped(), "Developer completion must reach the ordinary successful handoff")
	_require(ui.night.score == events.size() and ui.night.summary_wage == full_pay
		and ui.shop_account.balance == balance + full_pay, "Developer completion must pay the full wage and bonus")
	for event: Dictionary in events:
		var record := _case(ui, event.id)
		_require(record.status == "Closed" and record.resolution == event.get("success_resolution", "resolved"),
			"Developer completion must close each case with its successful result: " + event.id)
	if shift == 2:
		_require(_case(ui, NightTwo.SUBSTATION_CHECK).resolution == "resolved",
			"Developer completion must also handle Ray's follow-up case")
	_require(ui.night.handoff_cases().is_empty(), "Completed routine cases must not carry over")
	var saved := ShiftSaves.read(ShiftSaves.AUTO)
	_require(saved.night.score == events.size() and saved.shop.balance == balance + full_pay,
		"Autosave must capture the completed score and balance")
	ui._open_dialog("developer", {})
	_require(_button(ui.modal_body, L10n.t("Завершить ночь со всеми заявками")).disabled,
		"A finished night must disable developer completion")
	ui._developer_finish_shift()
	_require(ui.shop_account.balance == balance + full_pay, "Developer completion must not pay twice")
	ui._close_dialog()
	var next := _button(ui.page, L10n.t("Начать ночь %d") % (shift + 1))
	if shift < ShopAccount.LAST_CAMPAIGN_SHIFT:
		_require(next != null, "Developer completion must unlock the next night")
		next.pressed.emit()
	else:
		_require(next == null, "Developer completion must retain the demo ending")
		var finale := _button(ui.page, L10n.t("Конец демо"))
		_require(finale != null, "The fifth night's summary must offer the demo ending")
		finale.pressed.emit()
		var ending := ui.get_node_or_null("DemoEnd")
		_require(ending != null and _button(ending, TranslationServer.translate("Main Menu")) != null, "The demo ending must lead back to the title")
		_button(ending, TranslationServer.translate("Shift Summary")).pressed.emit()


func _run() -> void:
	_require(OS.get_user_data_dir().contains(TEST_DIRECTORY), "QA must run with isolated save data")
	GameLocale.apply(OS.get_environment("GAME_LOCALE") if not OS.get_environment("GAME_LOCALE").is_empty() else "ru")
	seed(31)
	process_frame.connect(func() -> void:
		_frames += 1
		if _frames % 20 == 0:
			_scan_cyrillic(root))
	Engine.time_scale = 3.0
	_menu = MENU.instantiate()
	root.add_child(_menu)
	await _onboarding()
	await _night_one(await _opening(1, true))
	await _night_two(await _opening(2))
	await _night_three(await _opening(3))
	await _night_four(await _opening(4))
	await _night_five(await _opening(5))
	_menu.desktop.save_automatically()
	var saved := ShiftSaves.read(ShiftSaves.AUTO)
	_require(saved.shop.shift == 5 and saved.session.minute == DispatchSession.SHIFT_END, "Final autosave must preserve the completed demo")
	var ui: DispatchDesktop = _menu.desktop
	ui._open_dialog("save_shift", {})
	_require(_button(ui.modal_buttons, L10n.t("Сохранить")) != null, "Manual save button is available")
	_require(ui.modal_body.get_child(0).text.begins_with(L10n.t("Ночь %d") % 5), "Manual save must show the actual night")
	_button(ui.modal_buttons, L10n.t("Сохранить")).pressed.emit()
	_require(ShiftSaves.read(ShiftSaves.MANUAL).shop.shift == 5, "Manual save must preserve the completed demo")
	_menu._return_from_desktop()
	_menu._load_shift(ShiftSaves.MANUAL)
	await create_timer(2.0).timeout
	_require(_menu.desktop.active_app == "End of Shift" and _menu.desktop.shop_account.balance == saved.shop.balance,
		"Reloading a completed night must keep the summary and paid balance")
	_menu._return_from_desktop()
	_menu._delete_save(ShiftSaves.MANUAL)
	_require(not ShiftSaves.exists(ShiftSaves.MANUAL) and ShiftSaves.exists(ShiftSaves.AUTO), "Deleting the manual save must preserve autosave")
	_menu._start_shift()
	await _developer_completion(await _opening(1))
	var second := await _opening(2)
	_advance(second, NightTwo.SCHEDULED_OUTAGE_MINUTE)
	_require((second.night as NightTwo).outage and _case(second, NightTwo.PIZZA).resolution == "expired",
		"Fixture must reach a blackout with an earlier failed case")
	await _developer_completion(second)
	var third := await _opening(3)
	var carry: Dictionary = NightOne.EVENTS[2].duplicate(true)
	carry.minute = 65
	carry.carried = true
	third.night.carried_cases.append(carry)
	var third_night := third.night as NightThree
	_advance(third, third_night.courier_minute() + third_night.courier_try_delay())
	_require(third_night.intruder_in_corridor(), "Fixture must reach a live break-in")
	await _developer_completion(third)
	await _developer_completion(await _opening(4))
	await _developer_completion(await _opening(5))
	_menu._return_from_desktop()
	_menu._delete_save(ShiftSaves.AUTO)
	_menu.queue_free()
	await create_timer(4.0).timeout
	for text: String in _russian_left:
		print("RUSSIAN LEFT [", _russian_left[text], "]: ", text)
	_require(_russian_left.is_empty(), "English mode must not show Russian text")
	print("PASS: five consecutive playable nights, branching story, dispatch, deliveries, survival, payout, autosave and developer completion")
	quit()
