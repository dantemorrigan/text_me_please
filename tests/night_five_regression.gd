extends SceneTree

const MENU := preload("res://scenes/main_menu.tscn")
const PROFILE := "Fallsboro Night Five QA"

var _menu: Control
var _ui: DispatchDesktop


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "%s %d" % [PROFILE, OS.get_process_id()])
	call_deferred("_run")


func _check(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		quit(1)
		assert(condition, detail)


func _wait_for(condition: Callable, detail: String) -> void:
	var timeout := Time.get_ticks_msec() + 10000
	while not condition.call() and Time.get_ticks_msec() < timeout:
		await process_frame
	_check(condition.call(), detail)


func _desktop_ready() -> void:
	await _wait_for(func() -> bool: return is_instance_valid(_menu.desktop) and not _menu.shift_panel.visible, "Desktop did not open")
	_ui = _menu.desktop
	_ui.clock_timer.stop()
	_check(_ui.night is NightFive, "Expected the ordinary fifth-night scenario")


func _start() -> void:
	if is_instance_valid(_menu.desktop):
		_menu._return_from_desktop()
	var account := ShopAccount.new()
	account.shift = 4
	account.start_shift()
	_menu._start_shift({}, account)
	await _desktop_ready()


func _advance(minute: int) -> void:
	_ui.session.advance_minutes(minute - _ui.session.minute)


func _button(parent: Node, caption: String) -> Button:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.text == caption and button.is_visible_in_tree() and not button.disabled and not button.is_queued_for_deletion():
			return button
	return null


func _press(parent: Node, caption: String) -> void:
	var button := _button(parent, caption)
	_check(button != null, "Missing enabled button: " + caption)
	if button != null:
		button.pressed.emit()


func _camera(index: int) -> CameraMonitor:
	_ui.open_app("Cameras")
	_ui.camera_view.tabs[index].pressed.emit()
	_check(_ui.surveillance.selected == index, "Camera selection failed")
	return _ui.camera_view


func _patrol(index: int) -> void:
	var camera := _camera(index)
	_check(camera.visitor_police.is_visible_in_tree() and not camera.visitor_police.disabled, "Patrol is unavailable on camera %d" % (index + 1))
	camera.visitor_police.pressed.emit()


func _assign(source: String, crew: String) -> void:
	var id: String = _ui.session.incoming[source].case_id
	_check(_ui.session.assign_crew(id, crew), "Could not assign a crew to " + source)


func _reload(slot: String) -> void:
	_menu._return_from_desktop()
	_menu._load_shift(slot)
	await _desktop_ready()


func _save_and_reload() -> void:
	_ui._open_dialog("save_shift", {})
	_press(_ui.modal_buttons, L10n.t("Сохранить"))
	_check(ShiftSaves.read(ShiftSaves.MANUAL).session.minute == _ui.session.minute, "Manual save did not preserve the current time")
	await _reload(ShiftSaves.MANUAL)


func _reach_stairs() -> void:
	_advance(102)
	_patrol(0)
	_advance(150)
	_assign(NightFive.LENA, "Electric 01")
	_assign(NightFive.HARRY, "Plumbing 01")
	_advance(178)
	_patrol(2)
	_advance(236)
	_patrol(0)
	_advance(292)


func _stalker_and_finale() -> void:
	await _start()
	_reach_stairs()
	_patrol(2)
	var night := _ui.night as NightFive
	var arrival := night.basement_police_at
	var deadline := night.stalker_advance_at
	await _save_and_reload()
	night = _ui.night as NightFive
	_check(night.stalker_on_stairs() and night.basement_police_at == arrival, "Reload lost the in-flight patrol")
	var legacy := ShiftSaves.read(ShiftSaves.MANUAL)
	legacy.night.erase("patrol_for_stalker")
	legacy.night.basement_police_at = 292 + DispatchSession.TRAVEL_MINUTES.police
	_check(ShiftSaves.write(ShiftSaves.MANUAL, legacy) == OK, "Could not create the legacy patrol fixture")
	await _reload(ShiftSaves.MANUAL)
	night = _ui.night as NightFive
	_check(night.basement_police_at == arrival, "Legacy in-flight stalker patrol did not get the local arrival time")
	_advance(arrival - 1)
	_check(night.stalker_on_stairs(), "Calling the patrol must not immediately remove the stalker")
	_advance(deadline)
	_check(night.stalker_stage == 0 and not night.intruder_in_corridor(), "Prompt patrol did not prevent the door encounter after loading")
	_advance(348)
	night._start_outage("queue")
	_advance(360)
	_check(_ui.session.overtime and not night.summary_ready, "Power cut must hold the shift past 6:00")
	night.restart_generator()
	_advance(370)
	_check(_ui.session.minute == 368 and night.summary_ready, "Handoff did not follow power restoration")
	_press(_ui.page, L10n.t("Конец демо"))
	var finale := _ui.get_node("DemoEnd")
	var stamp := TranslationServer.translate("SESSION CLOSED · %s · SHIFT %d OF %d") % [DispatchSession.format_time(368), 5, 5]
	_check(finale.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == stamp),
		"The finale must display the real closing time and campaign position")

	await _start()
	_reach_stairs()
	_advance(301)
	_patrol(2)
	_advance(302)
	night = _ui.night as NightFive
	_check(night.intruder_in_corridor(), "A late patrol must still leave the door encounter active")
	_camera(1).door_button.pressed.emit()
	_check(night.failed() and night.summary_wage == 0, "Opening the office door must still lead to defeat")
	await _reload(ShiftSaves.AUTO)
	_check(_ui.night.failed(), "Continue must restore defeat")
	_press(_ui._scare, L10n.t("Перезапустить ночь"))
	await _desktop_ready()
	_check(_ui.session.minute == 0 and not _ui.night.failed() and _ui.session.incoming.is_empty(), "Retry must rebuild a fresh Night 5")


func _couriers() -> void:
	await _start()
	_ui._open_dialog("developer", {})
	var scheduled: CheckBox = _ui.modal.find_children("*", "CheckBox", true, false).filter(func(box: CheckBox) -> bool:
		return box.text == L10n.t("События по расписанию"))[0]
	scheduled.button_pressed = true
	var launch: Button = _ui.modal.find_child("DeveloperLaunch", true, false)
	launch.pressed.emit()
	await _desktop_ready()
	var night := _ui.night as NightFive
	_check(night.automatic_story and not _ui.saving_enabled, "Expected isolated developer night with scheduled events")
	_ui.developer._advance_to(101)
	_ui._open_dialog("developer", {})
	_check(_ui._developer_lab._visitor_action("courier", "coat", night, night).is_empty(), "Manual courier did not start")
	_ui._close_dialog()
	_patrol(0)
	_ui.developer._advance_to(102)
	_check(night.courier_at_door() and night._false_courier_count == 0, "Manual courier consumed the first scheduled visit")
	_ui.developer._advance_to(126)
	_check(night.courier_at_door() and night._false_courier_count == 1, "Scheduled courier must wait for the door to clear, then appear")
	_patrol(0)

	await _start()
	night = _ui.night as NightFive
	var warnings: Array[int] = []
	_ui.session.notice.connect(func(_app, _target, title, _detail) -> void:
		if title == L10n.t("Ломятся во входную дверь"):
			warnings.append(_ui.session.minute))
	_advance(131)
	_camera(0).lock_button.pressed.emit()
	_advance(150)
	_check(warnings == [132], "First courier must warn exactly once while testing the lock")
	_camera(0).lock_button.pressed.emit()
	_assign(NightFive.LENA, "Electric 01")
	_assign(NightFive.HARRY, "Plumbing 01")
	_advance(178)
	_patrol(2)
	_advance(265)
	_camera(0).lock_button.pressed.emit()
	_advance(271)
	_check(night.courier_at_door() and warnings == [132, 266], "Each courier must emit a separate warning without repeating it every minute")


func _edited_scenario() -> void:
	var story := StoryData.night_data(5)
	story.events.merge({
		"outage": {"enabled": true, "minute": 30},
		"false_couriers": [112],
		"silhouette_knock": {"enabled": true, "minute": 60},
		"basement_sleeper": {"enabled": true, "minute": 182, "duration": 40},
		"stalker": {"enabled": false, "minute": 280},
		"camera_faults": [{"minute": 32, "camera": 1}, {"minute": 32, "camera": 2}],
		"debrief": {"enabled": true, "minute": 280},
	}, true)
	story.personal_messages = [
		{"minute": 124, "sender": "QA", "text": "Later message", "replies": []},
		{"minute": 89, "sender": "QA", "text": "First message", "replies": [{"prompt": "Test question", "answer": "Test answer"}]},
		{"minute": 89, "sender": "QA", "text": "Second message", "replies": []},
	]
	await _start()
	var night := _ui.night as NightFive
	_advance(29)
	_check(not night.outage, "Edited outage started early")
	_advance(30)
	_check(night.outage, "Edited outage did not start")
	night.restart_generator()
	_advance(38)
	_check(not night.outage and _ui.surveillance.signal_state(1) == SurveillanceSystem.SignalState.OFFLINE
		and _ui.surveillance.signal_state(2) == SurveillanceSystem.SignalState.OFFLINE, "Simultaneous configured camera faults must survive power restoration")
	_advance(60)
	_check(night.silhouette == NightThree.Silhouette.WAITING, "Enabled knock did not run at its edited minute")
	_advance(88)
	_check(_ui.personal_inbox.blue_cat_choices().is_empty(), "Edited reply unlocked early")
	_advance(89)
	_check(_ui.personal_inbox.messages[-2].text == "QA: First message" and _ui.personal_inbox.messages[-1].text == "QA: Second message",
		"Messages scheduled for the same minute must arrive in editor order")
	_ui.apps.show_personal()
	_ui.open_app("Dispatch")
	_press(_ui.page, "Test question")
	await _save_and_reload()
	night = _ui.night as NightFive
	await _wait_for(func() -> bool: return not _ui.personal_inbox.typing, "Edited reply did not finish after loading")
	_check(_ui.personal_inbox.messages[-1].text == "Test answer" and _ui.personal_inbox.blue_cat_choices().is_empty(),
		"Edited reply must survive loading and remain spent")
	_advance(102)
	_check(not night.courier_at_door(), "Unedited courier schedule was still used")
	_advance(112)
	_check(night.courier_at_door(), "Edited courier did not start")
	_patrol(0)
	_advance(150)
	_assign(NightFive.LENA, "Electric 01")
	_assign(NightFive.HARRY, "Plumbing 01")
	_advance(178)
	_check(not night.basement_sleeper_active(), "Unedited basement schedule was still used")
	_advance(182)
	_check(night.basement_sleeper_until == 222, "Edited basement arrival and duration were not used")
	_advance(265)
	_check(night._false_courier_count == 1, "Deleted second courier still arrived")
	_advance(280)
	_check(_ui.session.call.get("tag") == NightOne.DEBRIEF, "Edited debrief did not ring on time")
	_advance(310)
	_check(not night.scene_events.has("stalker_started"), "Disabled stalker still appeared")
	_check(_ui.personal_inbox.messages.count({"text": "QA: First message", "outgoing": false, "time": "1:29 AM"}) == 1,
		"An already delivered message repeated after loading")
	story.events.outage.enabled = false
	story.events.false_couriers = []
	story.events.camera_faults = []
	story.events.basement_sleeper.enabled = false
	story.events.stalker = {"enabled": true, "minute": 280, "stairs_minutes": 4}
	await _start()
	night = _ui.night as NightFive
	_advance(150)
	_assign(NightFive.LENA, "Electric 01")
	_assign(NightFive.HARRY, "Plumbing 01")
	_advance(279)
	_check(not night.outage and not night.scene_events.has("basement_sleeper") and night._false_courier_count == 0
		and not night.stalker_on_stairs(), "Disabled events or unedited stalker timing leaked into the shift")
	_advance(280)
	_check(night.stalker_on_stairs() and night.stalker_advance_at == 284, "Edited stalker timing was not applied")
	_patrol(2)
	_advance(284)
	_check(night.stalker_stage == 0 and not night.intruder_in_corridor(), "The shortest edited stairs window must still allow prompt interception")
	StoryData.reload()


func _run() -> void:
	_check(OS.get_user_data_dir().contains(PROFILE), "Night 5 regression must use an isolated profile")
	Engine.time_scale = 3.0
	seed(31)
	_menu = MENU.instantiate()
	root.add_child(_menu)
	await _stalker_and_finale()
	await _couriers()
	await _edited_scenario()
	_menu._return_from_desktop()
	_menu.queue_free()
	await process_frame
	print("PASS: Night 5 patrol timing, saves, defeat, restart, overtime, recurring couriers and scenario editor settings")
	quit()
