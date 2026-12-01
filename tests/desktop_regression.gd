extends SceneTree
## Run headless for gameplay checks or in a window to also exercise rendering.

const DESKTOP := preload("res://scenes/terminal/dispatch_desktop.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		quit(1)
		assert(condition, detail)


func _start(number: int) -> DispatchDesktop:
	var ui := DESKTOP.instantiate() as DispatchDesktop
	ui.play_night_one = true
	ui.shop_account = ShopAccount.new()
	for unused in number:
		ui.shop_account.start_shift()
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.size = Vector2(1008, 630)
	ui.clock_timer.stop()
	ui.night.skip_briefing()
	return ui


func _layout(ui: DispatchDesktop) -> void:
	ui.opened.assign(DispatchDesktop.APP_ICONS.keys())
	for app: String in ui.opened:
		ui._notifications.post(app, "qa", "Новая заявка", "Проверка счётчиков панели задач", false)
	ui._notifications.post("Dispatch", PersonalInbox.TARGET, "Личное", "Проверка личного счётчика", false)
	ui._refresh_taskbar()
	for dimensions in [Vector2(840, 630), Vector2(1008, 630), Vector2(1120, 630), Vector2(1400, 630)]:
		ui.size = dimensions
		await process_frame
		await process_frame
		var strip := ui._task_scroll.get_global_rect()
		_require(not strip.intersects(ui._stand_button.get_global_rect()), "Task strip overlaps the room button at " + str(dimensions))
		_require(not strip.intersects(ui._clock_well.get_global_rect()), "Task strip overlaps the clock at " + str(dimensions))
		_require(ui._task_scroll.clip_contents and ui.task_buttons.get_child_count() == 8, "All eight tasks must be available in a clipped strip")
		for task: Button in ui.task_buttons.get_children():
			var badge_row := task.get_child(0) as HBoxContainer
			for badge: Label in badge_row.get_children():
				_require(not badge.visible or task.get_global_rect().encloses(badge.get_global_rect()), "Badge clipped inside " + task.tooltip_text)
		if dimensions.x == 840:
			_require(ui._task_scroll.get_h_scroll_bar().visible, "Overflow must expose a horizontal scrollbar")
			var last := ui.task_buttons.get_child(-1) as Button
			ui._task_scroll.ensure_control_visible(last)
			await process_frame
			_require(ui._task_scroll.scroll_horizontal > 0 and strip.encloses(last.get_global_rect()), "Last task must be reachable without covering controls")
	ui.size = Vector2(1008, 630)


func _room(ui: DispatchDesktop) -> void:
	ui._stand_button.pressed.emit()
	_require(ui.modal_kind == "room", "Physical room entry")
	var room := ui._room_view
	var normal: Vector4 = room._lens.get_shader_parameter("room_light")
	_require(normal.z > 0.0 and not room._lens.get_shader_parameter("dimmed"), "Room lighting must have a normal light source")
	if DisplayServer.get_name() != "headless":
		await _check_light_rendering(room._lens, normal)
	var photo := room._picture.texture
	var before: Vector2i = room._lens.get_shader_parameter("visible_stock")
	_require(before.x > 0 and ui.shop_account.consume("water"), "Room initially displays bottled water")
	_require(room._lens.get_shader_parameter("visible_stock").x == before.x - 1, "Room must update stock immediately after consumption")
	ui._move_in_room("break_room")
	_require(ui.modal_kind == "break_room" and ui._room_activity._surface.get_shader_parameter("visible_stock").x == before.x - 1,
		"Supplies close-up must use the same count")
	ui._move_in_room("room")
	var second := ui.night as NightTwo
	second._start_outage()
	_require(ui.modal_kind == "room" and ui._room_view._picture.texture == photo, "Outage must retain the current room")
	_require(ui._room_view._lens.get_shader_parameter("dimmed"), "Power cut must disable the normal lamp")
	ui._move_in_room("generator")
	_require(ui._room_activity._surface.get_shader_parameter("emergency_light").z > 0.0, "Generator must expose a status light")
	ui._move_in_room("office_door")
	ui._office_view.latch.pressed.emit()
	_require(ui.surveillance.holding_office_latch, "Manual latch is available in a blackout")
	ui.session.advance_minutes(37)
	_require(ui.surveillance.holding_office_latch and not second.is_lock_hot(1), "Manual latch must not accumulate heat")
	ui.android_back()
	_require(ui.modal_kind == "room" and not ui.surveillance.holding_office_latch, "Leaving the door must release the latch")


func _check_light_rendering(material: ShaderMaterial, beam: Vector4) -> void:
	material.set_shader_parameter("preview_time", 0.25)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var lit := root.get_texture().get_image()
	material.set_shader_parameter("room_light", Vector4.ZERO)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var without_lamp := root.get_texture().get_image()
	material.set_shader_parameter("room_light", beam)
	material.set_shader_parameter("preview_time", -1.0)
	var dimmed_points := 0
	for y in range(0, lit.get_height(), 8):
		for x in range(0, lit.get_width(), 8):
			if without_lamp.get_pixel(x, y).get_luminance() - lit.get_pixel(x, y).get_luminance() > 0.008:
				dimmed_points += 1
	_require(dimmed_points > 30, "The lamp must visibly dim part of the room during its flicker")


func _stress(ui: DispatchDesktop) -> void:
	ui._notifications._mark_all_read()
	var apps := ["Dispatch", "Directory", "Shift Log", "Police Line", "Cameras", "Shop"]
	var durations: Array[float] = []
	for index in 240:
		var start := Time.get_ticks_usec()
		ui.open_app(apps[index % apps.size()])
		ui._notifications.post("Crews", "Electric 01", "Проверка нагрузки", "Сообщение %d" % index)
		await process_frame
		durations.append((Time.get_ticks_usec() - start) / 1000.0)
	durations.sort()
	_require(ui._notifications.snapshot_previews().size() == 1, "Burst must retain one preview per conversation")
	_require(ui._notifications.unread.Crews["Electric 01"] == 240, "Burst must retain the complete unread count")
	_require(ui.task_buttons.get_child_count() == ui.opened.size(), "Rapid switches must not duplicate task buttons")
	ui._notifications._toggle_center()
	await process_frame
	await process_frame
	_require(ui._notifications._notice_list.get_child_count() == 1, "Notification window must handle the burst")
	ui._notifications.close_center()
	print("STRESS: 240 app switches and 240 notifications, p95 %.2f ms" % durations[227])


func _death_and_delivery() -> void:
	var ui := _start(4)
	var night := ui.night as NightFour
	ui.session.advance_minutes(night.courier_minute())
	_require(night.courier_at_door(), "Death path must start with an actual intruder")
	_require(ui.shop_account.add("water", 1), "Water can be ordered during the shift")
	var orders := ui.shop_account.checkout(ui.session.minute)
	_require(orders.size() == 1, "Delivery must be in transit")
	var cash := ui.shop_account.balance
	ui.surveillance.force_door(0, SurveillanceSystem.Door.OPEN)
	_require(night.intruder_in_corridor(), "Opening the street door admits the intruder")
	ui.surveillance.force_door(1, SurveillanceSystem.Door.OPEN)
	_require(night.failed() and is_instance_valid(ui._scare), "Opening the office door kills the dispatcher")
	_require(ui.shop_account.order_by_number(orders[0]).status == "placed" and not night.delivery_at_entrance(),
		"Death must not accelerate deliveries by jumping the clock")
	var progressed := [false]
	ui.next_night_requested.connect(func() -> void: progressed[0] = true)
	ui._open_dialog("next_night", {})
	ui._open_notification("Shop", "qa")
	ui.android_back()
	_require(not progressed[0] and ui.shop_account.balance == cash and ui.night.summary_wage == 0,
		"Death must block progression and payout")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _dispatch_abuse() -> void:
	var ui := _start(1)
	var session := ui.session
	session.advance_minutes(45)
	var cat_id: String = session.incoming[NightOne.CAT].case_id
	_require(not session.assign_crew("unknown", "Electric 01"), "Unknown case must be rejected")
	_require(session.assign_crew(cat_id, "Electric 01"), "Without evidence, the wrong crew must leave")
	session.close_case(cat_id)
	_require(session.case_by_id(cat_id).status != "Closed", "Active dispatch cannot be closed to hide a mistake")
	session.advance_minutes(DispatchSession.TRAVEL_MINUTES.crew + DispatchSession.CREW_WORK_MINUTES)
	var record := session.case_by_id(cat_id)
	var electrician := session.crew_by_id("Electric 01")
	_require(record.get("resolution") == "wrong_crew" and electrician.messages.back().get("case_id") == cat_id,
		"Wrong crew must fail the case and explain it in its linked chat")
	_require(not session.assign_crew(cat_id, "Plumbing 01"), "Failed case must not be possible to dispatch again")
	session.advance_minutes(DispatchSession.SHIFT_END)
	_require(ui.night.summary_wage == 0 and ui.shop_account.balance == 500, "A shift with no resolved calls must pay zero")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _fatigue() -> void:
	for shift in range(1, 5):
		var ui := _start(shift)
		var night := ui.night
		var emitted: Array[int] = []
		night.misperception.connect(func(kind: NightOne.FatigueCue) -> void: emitted.append(kind))
		ui.session.minute = NightOne.SUPPLIES_MINUTE - 1
		night.stamina = {"awake": 44.0, "thirst": 82.0, "full": 82.0}
		night._tick_fatigue(ui.session.minute)
		_require(emitted.is_empty(), "Fatigue events must wait until supplies are available")
		ui.session.minute += 1
		night._tick_fatigue(ui.session.minute)
		_require(emitted.size() == 1 and ui._fatigue_audio.playing, "Every night must have a fatigue cue")
		ui.session.minute = 188
		night.stamina.awake = 28.0
		night._tick_fatigue(ui.session.minute)
		_require(ui._microsleep, "Severe fatigue must cause microsleep")
		ui._stop_fatigue()
		var coffee: int = ui.shop_account.inventory.coffee
		_require(night.use_supply(1) and ui.shop_account.inventory.coffee == coffee - 1 and night.fatigue_tier() < 2,
			"Coffee must be consumed and reduce severe fatigue")
		ui.stop_audio()
		ui.queue_free()
		await process_frame


func _run() -> void:
	TranslationServer.set_locale("ru")
	seed(37)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1008, 630)
	root.content_scale_size = Vector2i.ZERO
	var ui := _start(2)
	await _layout(ui)
	await _stress(ui)
	await _room(ui)
	ui.stop_audio()
	ui.queue_free()
	await process_frame
	await _death_and_delivery()
	await _dispatch_abuse()
	await _fatigue()
	# Allow the mixer to release the audio players freed by the last fixture.
	await create_timer(0.35).timeout
	print("PASS: responsive UI, room stock, lighting, latch, fatal entry, delivery and dispatch abuse")
	quit()
