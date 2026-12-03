extends SceneTree
## Regression for the playtest fixes: overtime past 6:00, the night-four ditch patrol, door alerts
## during hallucinations, the crew status question, uncollected orders, the title menu, window and
## keyboard controls, the tutorial bubble (Next, Enter), the needs lesson and the break-room bars.
## godot --headless --path <project> --script res://tests/playtest_regression.gd

const MENU := preload("res://scenes/main_menu.tscn")
const DESKTOP := preload("res://scenes/terminal/dispatch_desktop.tscn")

var _failed := false


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "Fallsboro Playtest QA %d" % OS.get_process_id())
	_run.call_deferred()


func _require(condition: bool, detail: String) -> void:
	if not condition:
		_failed = true
		push_error(detail)
		print("FAIL ", detail)


func _start(number: int, skip_brief := true, account: ShopAccount = null) -> DispatchDesktop:
	var ui := DESKTOP.instantiate() as DispatchDesktop
	ui.play_night_one = true
	if account == null:
		account = ShopAccount.new()
		for unused in number:
			account.start_shift()
	ui.shop_account = account
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.size = Vector2(1008, 630)
	ui.clock_timer.stop()
	if skip_brief:
		ui.night.skip_briefing()
	return ui


func _finish(ui: DispatchDesktop) -> void:
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _key(ui: Control, keycode: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		ui.get_viewport().push_input(event)
	await process_frame


func _has_notice(ui: DispatchDesktop, app: String, target: String, title: String) -> bool:
	return ui._notifications._previews.any(func(entry: Dictionary) -> bool:
		return entry.app == app and entry.target == target and entry.title == title)


func _run() -> void:
	root.size = Vector2i(1008, 630)
	GameLocale.apply("ru")
	await _menu_order()
	await _overtime()
	await _ditch_patrol()
	await _door_noise_alerts()
	await _door_hold_minigame()
	await _crew_question()
	await _uncollected_orders()
	await _controls()
	await _tutorial()
	await _city_map_sync_and_outage()
	await _needs_bars()
	print("PLAYTEST REGRESSION ", "FAILED" if _failed else "OK")
	quit(1 if _failed else 0)


func _menu_order() -> void:
	var menu: Control = MENU.instantiate()
	root.add_child(menu)
	await process_frame
	var buttons := (menu.continue_button.get_parent() as Node).get_children().filter(func(node: Node) -> bool:
		return node is Button and node.visible)
	buttons.sort_custom(func(a: Button, b: Button) -> bool: return a.position.y < b.position.y)
	_require(not buttons.is_empty() and buttons[0] == menu.continue_button, "Continue must be the first title button")
	_require(buttons.size() > 1 and buttons[1] == menu.start_button, "New Game must follow Continue")
	_require(menu.tr(menu.start_button.text) == "Новая игра", "New Game must read «Новая игра» in Russian")
	menu.queue_free()
	await process_frame


## The shift runs past 6:00 while the generator is down, announces it once and stops at 45 minutes.
func _overtime() -> void:
	_require(DispatchSession.OVERTIME_LIMIT == 45, "Overtime is capped at 45 minutes")
	var ui := _start(2)
	var second := ui.night as NightTwo
	ui.session.minute = DispatchSession.SHIFT_END - 1
	second._start_outage()
	ui.session.advance_minutes(3)
	_require(ui.session.overtime and not ui.session.is_ended(), "A blackout at 6:00 must hold the shift open")
	_require(_has_notice(ui, "Dispatch", "generator", L10n.t("Смену нельзя сдать без света")), "Overtime must say why the shift is held")
	ui.session.advance_minutes(5)
	var held := ui._notifications._previews.filter(func(entry: Dictionary) -> bool:
		return entry.title == L10n.t("Смену нельзя сдать без света"))
	_require(held.size() == 1 and int(ui._notifications.unread.get("Dispatch", {}).get("generator", 0)) == 1,
		"The overtime notice must not repeat every minute")
	second._restore_power()
	ui.session.advance_minutes(1)
	_require(ui.session.is_ended() and not ui.session.overtime, "The shift must end once power is back")
	await _finish(ui)

	ui = _start(2)
	ui.session.minute = DispatchSession.SHIFT_END - 1
	second = ui.night as NightTwo
	second._start_outage()
	second.fallback_at = -1  # a generator nobody restarts and no reserve that kicks in
	ui.session.advance_minutes(500)
	_require(ui.session.is_ended() and ui.session.minute == DispatchSession.SHIFT_END + DispatchSession.OVERTIME_LIMIT,
		"Overtime must stop at 6:45 even if the emergency is still on")
	var saved := ui.session.snapshot()
	_require(int(saved.minute) == DispatchSession.SHIFT_END + DispatchSession.OVERTIME_LIMIT, "Overtime minute must be saved")
	await _finish(ui)


## Night four: the watchman's ditch report is a police case; the patrol is sent, not refused.
func _ditch_patrol() -> void:
	var ui := _start(4)
	var night := ui.night as NightFour
	var event: Dictionary = {}
	for request: Dictionary in NightFour.REQUESTS:
		if request.id == NightFour.DITCH:
			event = request
	night._offer(event, false)
	var case_id: String = ui.session.incoming.get(NightFour.DITCH, {}).get("case_id", "")
	_require(not case_id.is_empty(), "The ditch request must open a case")
	var replies: Array = []
	ui.session.police_reply_requested.connect(func(id: String, status: String, text: String) -> void:
		replies.append([id, status, text]))
	for reason in ["Из кювета светят фары, машины с дороги не видно", "Headlights shining from the ditch"]:
		replies.clear()
		for report in ui.session.police_reports:
			report.status = "Closed"
		var sent := ui.session.send_police_report("lake-58", reason, "Urgent", case_id)
		_require(sent and not replies.is_empty() and replies[0][1] == "Unit Dispatched",
			"The ditch report must get a patrol: " + reason + " → " + str(replies))
	await _finish(ui)


## Hallucinated knocks, scratches and blows are diegetic audio only and must not trigger camera alerts.
func _door_noise_alerts() -> void:
	var ui := _start(3)
	for cue: NightOne.FatigueCue in [NightOne.FatigueCue.KNOCK, NightOne.FatigueCue.SCRATCH, NightOne.FatigueCue.BANG]:
		ui.audio.fatigue.stop()
		ui.audio.office_knock.stop()
		ui._notifications._previews.clear()
		ui.fatigue.play_misperception(cue)
		_require(ui.audio.fatigue.playing, "Hallucinated door noise must still play its sound: " + str(cue))
		_require(ui._notifications._previews.is_empty(), "Hallucinated door noise must not raise a camera notification: " + str(cue))
	ui.audio.fatigue.stop()
	await _finish(ui)


## A break-in at the dispatch-room door: run there and mash Space / tap until the blows stop.
func _door_hold_minigame() -> void:
	var ui := _start(3)
	var night := ui.night as NightThree
	night._enter_corridor()
	ui.session.advance_minutes(NightThree.OFFICE_MINUTES - 1)
	_require(night.intruder_in_corridor() and not night.siege_active and ui._door_alarm.visible,
		"The approach must give a warning before the break-in starts")
	ui._stand_button.pressed.emit()
	ui._move_in_room("office_door")
	var view := ui._office_view
	_require(not view.hold.is_visible_in_tree(), "The hold minigame waits for the first blow")
	ui._notifications._previews.clear()
	ui.session.advance_minutes(1)
	_require(night.siege_active and view.hold.is_visible_in_tree() and not view.look.visible,
		"The break-in shows the hold minigame instead of the peephole")
	_require(_has_notice(ui, "Cameras", "channel/1", L10n.t("Ломятся в дверь диспетчерской")), "The break-in keeps its alert")
	night.advance_siege(1.0)
	var before := night.siege_pressure
	_require(before > 0.0, "Blows must push the door in")
	await _key(ui, KeyBindings.key("door_hold"))
	_require(night.siege_pressure < before, "F pushes the door back")
	before = night.siege_pressure
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	view._gui_input(tap)
	_require(night.siege_pressure < before, "A tap anywhere on the door pushes it back")
	var locked := night.siege_blow_strength(1.0)
	ui.surveillance.force_door(1, SurveillanceSystem.Door.LOCKED)
	_require(night.siege_blow_strength(1.0) < locked, "A powered lock soaks part of every blow")
	var steps := 0
	while night.siege_active and steps < 1000:
		night.advance_siege(0.05)
		if steps % 3 == 0:
			view.hold.pressed.emit()
		steps += 1
	_require(not night.failed() and not night.intruder_in_corridor() and not ui._door_alarm.visible,
		"Holding the door until the blows stop sends the intruder away")
	_require(_has_notice(ui, "Cameras", "channel/1", L10n.t("Шаги стихли")), "The end of the break-in is announced")
	_require(is_instance_valid(view) and not view.hold.is_visible_in_tree() and view.look.visible, "The door calms down after the break-in")
	await _finish(ui)
	# Nobody at the door, even with the powered lock on: the door gives way before the blows stop.
	ui = _start(3)
	night = ui.night as NightThree
	night._enter_corridor()
	ui.surveillance.force_door(1, SurveillanceSystem.Door.LOCKED)
	ui.session.advance_minutes(NightThree.OFFICE_MINUTES)
	_require(night.siege_active, "The break-in starts on a locked door too")
	var seconds := 0.0
	while night.siege_active and seconds < NightThree.SIEGE_SECONDS + 1.0:
		night.advance_siege(0.05)
		seconds += 0.05
	_require(night.failed() and seconds < NightThree.SIEGE_SECONDS, "An unheld door must give way before the break-in ends")
	await _finish(ui)


## A crew answers its status question once; the button locks until their status changes.
func _crew_question() -> void:
	var ui := _start(1)
	var replies := ui.apps.replies
	var crew: Dictionary = ui.session.crews[0]
	var crew_id: String = crew.id
	var prompt := "Какой у вас статус?"
	var count_questions := func() -> int:
		return crew.get("messages", []).filter(func(message: Dictionary) -> bool: return message.role == "Dispatcher").size()
	_require(not replies.crew_question_locked(crew_id), "A fresh crew question must be available")
	replies.ask_crew_question(crew_id, prompt)
	var after_first: int = count_questions.call()
	_require(after_first >= 1 and replies.crew_question_locked(crew_id), "The question must lock right after it is asked")
	for unused in 5:
		replies.ask_crew_question(crew_id, prompt)
	_require(count_questions.call() == after_first, "Repeated status questions must not reach the chat")
	_require(not replies.crew_question_hint(crew_id).is_empty(), "A locked question must explain why")
	crew.status = "On Break" if crew.get("status") != "On Break" else "Available"
	_require(not replies.crew_question_locked(crew_id) or replies.crew_busy(crew_id),
		"A new status must allow the question again once answered")
	await _finish(ui)


## Supplies that were never taken in are refunded when the next shift starts and announced once.
func _uncollected_orders() -> void:
	var account := ShopAccount.new()
	account.start_shift()
	account.start_shift()
	var before := account.balance
	var lines: Array[Dictionary] = [{"id": "coffee", "quantity": 1, "target": ""}]
	var first := account._place_order("supplies", lines, 150, 100)
	account.balance -= 150
	var second := account._place_order("supplies", lines, 90, 300)
	account.balance -= 90
	account.update_deliveries(200)
	account.start_shift()
	_require(first.status == "returned" and second.status == "returned" and account.balance == before,
		"Both uncollected orders must be refunded at the next shift")
	var ui := _start(3, true, account)
	_require(_has_notice(ui, "Shop", "orders", L10n.t("Заказы вернули в магазин")), "The refund must be announced in the Shop")
	_require(account.unclaimed_notice().is_empty(), "The refund notice is shown only once")
	_require(account.entrance_order().is_empty(), "Nobody may knock with a returned order")
	await _finish(ui)


func _controls() -> void:
	var ui := _start(4)
	await process_frame
	# 1…8 open the apps in launcher order; the app in front is minimised by its own digit.
	for index in range(DispatchDesktop.DesktopKeys.APP_ORDER.size()):
		var app: String = DispatchDesktop.DesktopKeys.APP_ORDER[index]
		await _key(ui, KEY_1 + index)
		_require(ui.active_app == app, "%d must open %s (got %s)" % [index + 1, app, ui.active_app])
	var last: String = DispatchDesktop.DesktopKeys.APP_ORDER.back()
	await _key(ui, KEY_1 + DispatchDesktop.DesktopKeys.APP_ORDER.size() - 1)
	_require(ui.active_app != last and last in ui.opened, "The digit of the app in front minimises it")
	await _key(ui, KEY_KP_2)
	_require(ui.active_app == "Crews", "Keypad digits open apps too")
	await _key(ui, KEY_3, true)
	_require(ui.active_app == "Directory", "Ctrl+digit still opens an app")
	# Tab always brings Dispatch to the front, also from an empty desktop.
	await _key(ui, KEY_TAB)
	_require(ui.active_app == "Dispatch", "Tab opens Dispatch")
	await _key(ui, KEY_TAB)
	_require(ui.active_app == "Dispatch", "Tab again keeps Dispatch in front")
	ui.taskbar.minimise_all()
	await _key(ui, KEY_TAB)
	_require(ui.active_app == "Dispatch", "Tab on the empty desktop opens Dispatch")
	# Digits typed into a text field stay text; Ctrl+digit still switches.
	ui.open_app("Dispatch")
	var field := LineEdit.new()
	ui.page.add_child(field)
	field.grab_focus()
	await _key(ui, KEY_2)
	_require(ui.active_app == "Dispatch", "A plain digit typed into a text field must not switch apps")
	await _key(ui, KEY_P)
	_require(not ui.get_tree().paused, "P typed into a text field must not pause")
	await _key(ui, KEY_2, true)
	_require(ui.active_app == "Crews", "Ctrl+digit switches apps even while typing")
	if is_instance_valid(field):
		field.queue_free()
	await process_frame
	# Cameras: ← / → switch feeds, digits stay with the apps.
	ui.open_app("Cameras")
	ui.surveillance.select(0)
	await _key(ui, KEY_RIGHT)
	_require(ui.surveillance.selected == 1, "→ switches to the next camera")
	await _key(ui, KEY_LEFT)
	await _key(ui, KEY_LEFT)
	_require(ui.surveillance.selected == SurveillanceSystem.CHANNELS.size() - 1, "← wraps to the last camera")
	await _key(ui, KEY_2)
	_require(ui.active_app == "Crews", "2 opens Crews even from the Cameras window")
	# Taskbar: active task minimises, Ctrl+D / 0 hide everything and bring it back.
	var front := ui.active_app
	ui.taskbar.click_task(front)
	_require(ui.active_app != front and front in ui.opened and front not in ui.visible_apps, "Clicking the active task minimises it")
	ui.taskbar.click_task(front)
	await _key(ui, KEY_D, true)
	_require(ui.active_app.is_empty() and ui.visible_apps.is_empty(), "Ctrl+D minimises every window")
	await _key(ui, KEY_0)
	_require(ui.active_app == front, "0 restores the windows")
	# Esc: system menu first, then every window minimised, then up into the room, then pause there.
	var pauses := [0]
	ui.pause_requested.connect(func() -> void: pauses[0] += 1)
	ui.taskbar.toggle_main()
	await _key(ui, KEY_ESCAPE)
	_require(not ui.main_popup.visible and pauses[0] == 0 and ui.active_app == front, "Esc closes the system menu only")
	await _key(ui, KEY_ESCAPE)
	_require(ui.active_app.is_empty() and ui.visible_apps.is_empty() and front in ui.opened and pauses[0] == 0,
		"Esc with windows open minimises all of them")
	await _key(ui, KEY_ESCAPE)
	_require(ui.modal_kind == "room" and pauses[0] == 0, "Esc on the empty desktop gets up into the room")
	await _key(ui, KEY_ESCAPE)
	_require(ui.modal_kind == "room" and pauses[0] == 1, "Esc in the middle of the room pauses")
	await _key(ui, KEY_SPACE)
	_require(pauses[0] == 2, "Space pauses")
	await _key(ui, KEY_PAUSE)
	_require(pauses[0] == 3, "Pause/Break pauses")
	# Tab from the room: sit down at the computer with Dispatch open, then get up again.
	await _key(ui, KEY_TAB)
	_require(ui.modal_kind.is_empty() and ui.active_app == "Dispatch", "Tab from the room sits down and opens Dispatch")
	ui._open_dialog("room", {})
	await process_frame
	# The office door: Q / E / R left to right, E toggles the peephole, Esc steps away from it,
	# the next Esc goes back to the middle of the room.
	ui._move_in_room("office_door")
	await process_frame
	_require(is_instance_valid(ui._office_view), "The office door view opens")
	if is_instance_valid(ui._office_view):
		var door: OfficeDoorView = ui._office_view
		_require(door.close_door.text.ends_with("[Q]") and door.look.text.ends_with("[E]"), "Door keys follow the screen: Q left, E right")
		# Reassigning a key re-captions the button and the button answers the new key.
		KeyBindings.set_key("door_look", KEY_G)
		_require(door.look.text.ends_with("[G]"), "A reassigned key shows on its button at once")
		await _key(ui, KEY_G)
		_require(door.looking, "The reassigned key works")
		await _key(ui, KEY_G)
		KeyBindings.reset()
		_require(door.look.text.ends_with("[E]"), "Reset brings the default key back")
		_require(door._back.text.begins_with(L10n.t("Отойти")), "The way back from the door reads «Отойти»")
		var looking: bool = door.looking
		await _key(ui, KEY_E)
		_require(door.looking != looking, "E toggles the peephole")
		if door.looking:
			await _key(ui, KEY_ESCAPE)
			_require(not door.looking and ui.modal_kind == "office_door", "Esc steps away from the peephole first")
		await _key(ui, KEY_ESCAPE)
		_require(ui.modal_kind == "room" and pauses[0] == 3, "Esc at the door goes back to the middle of the room")
	# The generator and the supplies: Esc goes back to the middle of the room too.
	for spot in ["generator", "break_room"]:
		ui._move_in_room(spot)
		await process_frame
		var before: int = pauses[0]
		if spot == "generator":
			await _key(ui, KEY_SPACE)
			_require(pauses[0] == before + 1, "Space at the generator only pauses")
			before += 1
		await _key(ui, KEY_ESCAPE)
		_require(ui.modal_kind == "room" and pauses[0] == before, "Esc at %s goes back to the middle of the room" % spot)
	ui.room.return_to_desk()
	await process_frame
	# The shift summary: closing only minimises it, so the way to the next night stays on the taskbar.
	ui.open_app("End of Shift")
	ui.close_app()
	_require("End of Shift" in ui.opened and ui.active_app != "End of Shift", "The summary can only be minimised")
	ui.taskbar.refresh_taskbar()
	_require(ui.task_buttons.get_children().any(func(task: Button) -> bool: return task.tooltip_text.begins_with(ui.tr("End of Shift"))),
		"The minimised summary keeps its taskbar button")
	await _finish(ui)


## Every explanatory step has «Next» inside the bubble, and Enter presses it.
func _tutorial() -> void:
	var ui := _start(1, false)
	var night := ui.night
	night._finished_briefing = false
	ui.session.start_call("Incoming", L10n.t("Начальник"), false, NightOne.INTRO, {"internal": true})
	ui.session.connect_call()
	night._show_brief(0)
	var needs_steps := 0
	var enter_used := 0
	var guard := 0
	while not night._finished_briefing and guard < 80:
		guard += 1
		var chapter := night.brief_demo()
		if chapter.is_empty():
			ui.briefing.show_brief_app(night.briefing()[night.brief_step].app)
			await process_frame
			continue
		if ui.active_app != chapter.app:
			ui.briefing.continue_demo()
			await process_frame
			continue
		await process_frame
		var tip: Dictionary = chapter.steps[night.demo_step]
		if str(tip.target) in ["desktop/needs", "desktop/stand"]:
			needs_steps += 1
		match tip.get("action", ""):
			"select_plumber": ui.apps.selected_crew = "Plumbing 01"
			"select_camera_02": ui.surveillance.selected = 1
			"select_camera_01": ui.surveillance.selected = 0
		ui.briefing.refresh_night()
		ui.briefing.refresh_guide()
		var before := [night.brief_step, night.demo_step]
		if ui._guide.has_next():
			await _key(ui, KEY_ENTER)
			enter_used += 1
		else:
			_require(tip.has("action"), "An explanatory step lacks «Next»: " + str(tip.tip))
			ui.briefing.continue_demo()
			await process_frame
		if [night.brief_step, night.demo_step] == before and not night._finished_briefing:
			_require(false, "Enter did not move the briefing on: " + str(tip.tip))
			night.next_demo_step()
	_require(night._finished_briefing, "Night one briefing must be finished with Enter")
	_require(enter_used > 5, "Enter must press the bubble's Next (%d)" % enter_used)
	_require(needs_steps == 3, "The needs lesson has three steps (got %d)" % needs_steps)
	await _finish(ui)


## Break room: one bar per need that drains with the need and says what to take when it is low.
func _needs_bars() -> void:
	_require(NeedsMeter.need_hint("thirst", 100.0).is_empty(), "A full need needs no hint")
	_require(NeedsMeter.need_hint("thirst", NeedsGauge.WARNING) == TranslationServer.translate("Drink water"), "Low water says drink water")
	_require(NeedsMeter.need_hint("awake", 5.0) == TranslationServer.translate("Drink coffee"), "Low alertness says coffee")
	_require(NeedsMeter.need_hint("full", 5.0) == TranslationServer.translate("Have a bite"), "Low fullness says eat")
	_require(NeedsMeter.need_state("full", 5.0).begins_with(TranslationServer.translate("nearly empty")), "Critical state reads nearly empty")
	var ui := _start(1)
	ui.night.stamina = {"awake": 90.0, "thirst": 20.0, "full": 55.0}
	ui._open_dialog("room", {})
	await process_frame
	ui._move_in_room("break_room")
	await process_frame
	await process_frame
	var meter := ui._room_activity._needs as NeedsMeter if is_instance_valid(ui._room_activity) else null
	_require(meter != null and meter.is_visible_in_tree(), "The break room shows the needs bars")
	if meter != null:
		meter.set_values(ui.night.stamina)
		_require(is_equal_approx(meter.values.thirst, 20.0) and is_equal_approx(meter.values.awake, 90.0), "Bars follow the stamina values")
		_require(ui._safe_rect.encloses(meter.get_global_rect()), "The bars fit on screen")
	await _finish(ui)


## 3D City Map: M hotkey opens/closes, syncs active cases & moving crews, and blacks out during power outage.
func _city_map_sync_and_outage() -> void:
	var ui := _start(2)
	var night := ui.night as NightTwo
	await _key(ui, KEY_M)
	_require(ui.is_city_map_open(), "M key must open the 3D city map")
	await process_frame
	# Advance to a case and assign a crew so both pin and 3D moving unit appear
	ui.session.advance_minutes(105 - ui.session.minute)
	var case_id := ""
	for record: Dictionary in ui.session.cases:
		if record.status != "Closed" and CityMapView.ADDRESS_LAYOUT.has(str(record.get("address_id", ""))):
			case_id = str(record.id)
			break
	if not case_id.is_empty():
		ui.session.assign_crew(case_id, "Plumbing 01")
		await process_frame
		await process_frame
		_require(ui._city_map._pin_buttons.has("case:" + case_id), "City map must show a live pin for active cases")
		_require(ui._city_map._unit_nodes.has("crew:Plumbing 01"), "City map must spawn a 3D moving unit for dispatched crews")
	# Power outage must blur and disable the map
	night._start_outage("generator")
	await process_frame
	_require(ui._city_map._outage_overlay.visible and not ui._city_map._hud.visible,
		"Power outage must block the city map HUD and show the outage interference overlay")
	await _key(ui, KEY_M)
	_require(not ui.is_city_map_open(), "M key must close the 3D city map")
	await _finish(ui)
