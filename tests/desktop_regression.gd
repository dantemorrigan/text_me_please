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


func _start(number: int, saved: Dictionary = {}) -> DispatchDesktop:
	var ui := DESKTOP.instantiate() as DispatchDesktop
	ui.play_night_one = true
	ui.loaded_shift = saved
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
		ui._notifications.post(app, "qa", L10n.t("Новая заявка"), L10n.t("Проверка счётчиков панели задач"), false)
	ui._notifications.post("Dispatch", PersonalInbox.TARGET, L10n.t("Личное"), L10n.t("Проверка личного счётчика"), false)
	ui._refresh_taskbar()
	for dimensions in [Vector2(840, 630), Vector2(1008, 630), Vector2(1120, 630), Vector2(1400, 630)]:
		ui.size = dimensions
		await process_frame
		await process_frame
		var strip := ui._task_scroll.get_global_rect()
		_require(not strip.intersects(ui._stand_button.get_global_rect()), "Task strip overlaps the room button at " + str(dimensions))
		_require(not strip.intersects(ui._clock_well.get_global_rect()), "Task strip overlaps the clock at " + str(dimensions))
		_require(ui._task_scroll.clip_contents and ui.task_buttons.get_child_count() == DispatchDesktop.APP_ICONS.size(), "Every app task must be available in a clipped strip")
		for task: Button in ui.task_buttons.get_children():
			var badge_row := task.get_child(0) as BoxContainer
			for badge: Label in badge_row.get_children():
				_require(not badge.visible or task.get_global_rect().encloses(badge.get_global_rect()), "Badge clipped inside " + task.tooltip_text)
		if dimensions.x == 840:
			# Narrow taskbars switch to equal icon tiles that fit; a scrollbar is only a fallback.
			var last := ui.task_buttons.get_child(-1) as Button
			ui._task_scroll.ensure_control_visible(last)
			await process_frame
			_require(strip.encloses(last.get_global_rect()), "Last task must be reachable without covering controls")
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
	_require(not ui._office_view.close_door.visible and not ui._office_view.hold.is_visible_in_tree(),
		"A quiet closed door offers neither the close button nor the hold minigame")
	ui.android_back()
	_require(ui.modal_kind != "office_door", "Back must leave the door")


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
	var apps := ["Dispatch", "Monitoring", "Shift Log", "Police Line", "Cameras", "Shop"]
	var durations: Array[float] = []
	for index in 240:
		var start := Time.get_ticks_usec()
		ui.open_app(apps[index % apps.size()])
		ui._notifications.post("Crews", "Electric 01", L10n.t("Проверка нагрузки"), L10n.t("Сообщение %d") % index)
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
		night.stamina = {"awake": 48.0, "thirst": 34.0, "full": 82.0}
		night._tick_fatigue(ui.session.minute)
		_require(emitted.is_empty(), "Fatigue events must wait until supplies are available")
		ui.session.minute += 1
		night._tick_fatigue(ui.session.minute)
		_require(emitted.size() == 1 and ui._fatigue_audio.playing, "Every night must have a fatigue cue")
		ui.session.minute = 188
		night.stamina.awake = 28.0
		night._vision_stage = 2
		night._tick_fatigue(ui.session.minute)
		_require(ui._microsleep, "Severe fatigue must cause microsleep")
		ui._stop_fatigue()
		var coffee: int = ui.shop_account.inventory.coffee
		_require(night.use_supply(1) and ui.shop_account.inventory.coffee == coffee - 1 and night.fatigue_tier() < 2,
			"Coffee must be consumed and reduce severe fatigue")
		ui.stop_audio()
		ui.queue_free()
		await process_frame


func _fatigue_visions() -> void:
	var ui := _start(1)
	var night := ui.night
	var vision := ui._fatigue_vision
	ui.session.minute = 300
	night.stamina.awake = NightOne.FLOOD_AWAKE + 1.0
	night._tick_fatigue(ui.session.minute)
	_require(not vision.active(), "Neither vision fires before the corresponding alertness threshold")
	night.stamina.awake = NightOne.FLOOD_AWAKE
	ui._stand_button.pressed.emit()
	night._tick_fatigue(ui.session.minute)
	_require(not vision.active(), "The flooded monitor waits until the dispatcher sits down")
	ui._return_from_room()
	night._tick_fatigue(ui.session.minute)
	_require(vision._flood.visible and night.snapshot().vision_stage == 1, "First exhaustion stage floods the monitor")
	await create_timer(2.7).timeout
	_require(vision._flood_material.get_shader_parameter("elapsed") > 2.0, "The flood animation advances")
	ui._stand_button.pressed.emit()
	_require(not vision._flood.visible and not vision.active(), "Standing up ends the vision of the monitor")
	ui.session.minute += NightOne.VISION_INTERVAL
	night.stamina.awake = NightOne.ZOMBIE_AWAKE
	var inner_door := ui.surveillance.door_state(OfficeDoorView.CHANNEL)
	ui._move_in_room("office_door")
	ui._office_view.look.pressed.emit()
	night._tick_fatigue(ui.session.minute)
	_require(not vision.door_present, "The zombie must wait until the dispatcher has looked away")
	ui._office_view.look.pressed.emit()
	night._tick_fatigue(ui.session.minute)
	ui._office_view.look.pressed.emit()
	_require(ui._office_view._lens.get_shader_parameter("phantom_visible")
		and vision._bed.stream == FatigueVision.BREATH_IN, "The zombie must already be at the door on the first look during the visit")
	await create_timer(2.6).timeout
	var lens := ui._office_view._lens
	_require(vision.door_present and lens.get_shader_parameter("phantom_visible")
		and ui._office_view._phantom_time > 0.0, "The animated zombie is visible through the peephole")
	_require(vision._visitor.stream == FatigueVision.SCRATCHES and vision._bed.stream == FatigueVision.GROWL
		and vision._visitor.playing and vision._bed.playing, "Scratches and growl play together")
	_require(ui.surveillance.door_state(OfficeDoorView.CHANNEL) == inner_door and not ui._office_view.patrol.visible,
		"A hallucination must not change locks or create a police action")
	await create_timer(3.6).timeout
	_require(not vision._bed.playing and not vision._visitor.playing, "A quiet interval follows the scratches and growl")
	await create_timer(0.65).timeout
	_require(vision._bed.stream == FatigueVision.BREATH_OUT and vision._bed.playing
		and not lens.get_shader_parameter("phantom_visible"), "The distant breath lingers after the zombie disappears")
	ui.session.advance_minutes(DispatchSession.SHIFT_END)
	_require(not vision.active() and not vision.door_present and not vision._bed.playing,
		"The end of the shift must stop the vision and its audio")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _generator_reset() -> void:
	var ui := _start(2)
	var power := ui.night as NightTwo
	ui.session.advance_minutes(NightTwo.LOAD_MONITOR_MINUTE - 1)
	for record in ui.session.cases:
		ui.session.settle_case(record.id, "test_resolved")
	ui.session.advance_minutes(NightTwo.GENERATOR_WARNING_MINUTE - ui.session.minute - 1)
	ui._stand_button.pressed.emit()
	_require(not ui._room_view._status.text.contains(L10n.t("Генератор")), "No critical generator warning below 90%")
	ui._move_in_room("generator")
	var panel := ui._room_activity
	_require(panel._load_bar.value < 90 and panel._load_reset.disabled and not power.reset_generator_load(),
		"Reset must be gated below the threshold")
	ui.session.advance_minutes(1)
	_require(panel._load_bar.value == 90 and not panel._load_reset.disabled and not panel._action.visible,
		"Panel must unlock a preventive reset at exactly 90%")
	for dimensions in [Vector2(640, 400), Vector2(1008, 630), Vector2(1400, 630)]:
		ui.size = dimensions
		await process_frame
		await process_frame
		_require(ui._safe_rect.encloses(panel._load_panel.get_global_rect())
			and panel._load_panel.get_global_rect().encloses(panel._load_reset.get_global_rect())
			and not panel._back.get_global_rect().intersects(panel._load_panel.get_global_rect()),
			"Generator controls must fit at " + str(dimensions))
	panel._load_reset.pressed.emit()
	_require(panel._load_bar.value == NightTwo.NORMAL_GENERATOR_LOAD and panel._load_reset.disabled
		and not ui.session.dispatch_suspended and not power.reset_generator_load(), "Reset must lower load without cutting power")
	var saved := ui._save_data().duplicate(true)
	ui.stop_audio()
	ui.queue_free()
	await process_frame
	ui = _start(2, saved)
	power = ui.night as NightTwo
	_require(power.generator_load() == NightTwo.NORMAL_GENERATOR_LOAD
		and power.generator_relief_remaining() == NightTwo.GENERATOR_RELIEF_MINUTES, "Reset must survive a save reload")
	ui.session.advance_minutes(NightTwo.SCHEDULED_OUTAGE_MINUTE - ui.session.minute + 10)
	_require(not power.outage and not ui.session.dispatch_suspended, "Preventive reset must avert the scheduled outage")
	ui.stop_audio()
	ui.queue_free()
	await process_frame

	for reset in [false, true]:
		ui = _start(2)
		power = ui.night as NightTwo
		ui.session.advance_minutes(NightTwo.LOAD_MONITOR_MINUTE)
		_require(power.generator_load() == 90 and power.can_reset_generator_load(), "A backed-up queue must trigger critical load")
		if reset:
			_require(power.reset_generator_load(), "A queue overload can also be reset")
			ui.session.advance_minutes(NightTwo.GENERATOR_RELIEF_MINUTES)
			_require(not power.outage and power.generator_load() == 90, "An unresolved queue must build pressure again")
			_require(not power.reset_generator_load(), "Repeating the reset on the same unresolved queue must fail")
		ui.session.advance_minutes(NightTwo.OVERLOAD_GRACE_MINUTES)
		_require(power.outage and power.generator_load() == 100 and ui.session.dispatch_suspended
			and not power.reset_generator_load(), "At 100% existing outage rules and starter must take over")
		ui._stand_button.pressed.emit()
		ui._move_in_room("generator")
		_require(ui._room_activity._load_reset.disabled and ui._room_activity._action.visible,
			"Outage panel must offer the starter instead of the preventive reset")
		ui.stop_audio()
		ui.queue_free()
		await process_frame


func _room_hotspots() -> void:
	var ui := _start(1)
	ui._stand_button.pressed.emit()
	var room := ui._room_view
	# Pointer events only reach controls inside the window. Headless, the root window keeps the
	# project's 1008×630, so the right part of the 1400 px layout would get no hover at all:
	# size the window to the widest layout so every hotspot is reachable with or without a display.
	var window_size := root.size
	root.size = Vector2i(1400, 630)
	await process_frame
	var targets := {"pc": Vector2(0.411, 0.505), "desk": Vector2(0.22, 0.61),
		"office_door": Vector2(0.85, 0.74), "break_room": Vector2(0.80, 0.74), "generator": Vector2(0.12, 0.47)}
	for dimensions: Vector2 in [Vector2(840, 630), Vector2(1008, 630), Vector2(1400, 630)]:
		ui.size = dimensions
		await process_frame
		await process_frame
		var aspect := dimensions.x / dimensions.y
		var crop := Vector2(minf(aspect / 1.6, 1.0), minf(1.6 / aspect, 1.0))
		for name in targets:
			var uv: Vector2 = targets[name]
			var point := ((uv - Vector2(0.5, 0.5)) / crop + Vector2(0.5, 0.5)) * dimensions
			var hotspot: Button = room.actions[name]
			_require(hotspot.text.is_empty() and not hotspot.accessibility_name.is_empty()
				and ui._safe_rect.encloses(hotspot.get_global_rect()), "Hotspot should fit and keep its accessible name")
			var move := InputEventMouseMotion.new()
			move.position = point
			root.push_input(move, true)
			await process_frame
			_require(hotspot.is_hovered(), "The pointer should target the object " + name)
			_require(room.lit_object == name and room._lens.get_shader_parameter("hover_mask") != null,
				"Hovering must light the silhouette of " + name)
		var blank := InputEventMouseMotion.new()
		blank.position = dimensions * Vector2(0.43, 0.13)
		root.push_input(blank, true)
		await process_frame
		_require(not room.actions.values().any(func(hotspot: Button) -> bool: return hotspot.is_hovered()),
			"The blank wall must not activate any hotspot")
		_require(room.lit_object.is_empty(), "The blank wall must not light any object")
	# A phone notch shrinks the safe area: the hit area must stay inside it.
	ui.size = Vector2(1386, 630)
	await process_frame
	room.usable_rect = Rect2(48, 0, 1386 - 96, 630)
	await process_frame
	var basement: DispatchRoomView.Hotspot = room.actions.generator
	_require(basement.position.x >= 48.0, "The doorway hit area must stay inside the safe area")
	room.usable_rect = Rect2()
	ui.size = Vector2(1008, 630)
	await process_frame
	var pointer := InputEventMouseButton.new()
	pointer.button_index = MOUSE_BUTTON_LEFT
	pointer.position = ui.size * targets.desk
	pointer.pressed = true
	root.push_input(pointer, true)
	pointer = pointer.duplicate()
	pointer.pressed = false
	root.push_input(pointer, true)
	await process_frame
	_require(ui.modal_kind == "desk", "Clicking the tabletop must open the overhead view")
	ui.stop_audio()
	ui.queue_free()
	root.size = window_size
	await process_frame


func _police_links() -> void:
	var ui := _start(2)
	var session := ui.session
	var ids: Array[String] = []
	for number in [17, 19]:
		var source := "qa-police-%d" % number
		_require(session.receive_chat(source, {"name": source, "reported_address_id": source,
			"reported_address": L10n.t("Эш-авеню, %d") % number}, L10n.t("Мне угрожают.")), "Fixture must create a caller case")
		var case_id: String = session.incoming[source].case_id
		ids.append(case_id)
		_require(session.send_police_report("", L10n.t("Угрожают ножом."), "Urgent", case_id), "Police report must be accepted")
		if number == 17:
			ui.apps.replies.ask_police(DispatchReplies.POLICE_PROMPTS[1])
	var speed := Engine.time_scale
	Engine.time_scale = 6.0
	await create_timer(8.4).timeout
	Engine.time_scale = speed
	var expected_status := L10n.t("Рапорт %s. Статус: %s.") % [ids[0], TranslationServer.translate("Sent")]
	var status_reply := session.police_messages.filter(func(message: Dictionary) -> bool:
		return message.text == expected_status
	)
	_require(status_reply.size() == 1 and status_reply[0].get("case_id") == ids[0],
		"A queued status answer must keep its earlier case when a second report arrives")
	ui.open_app("Police Line")
	var link: LinkButton
	for item: LinkButton in ui.page.find_children("*", "LinkButton", true, false):
		if item.text == ids[1]:
			link = item
			break
	_require(link != null, "The current report must have a clickable case number")
	link.pressed.emit()
	_require(ui.active_app == "Dispatch" and ui.apps.selected_case == ids[1], "The number must open exactly its own case")
	var saved := ui._save_data().duplicate(true)
	for message: Dictionary in saved.session.police_messages:
		message.erase("case_id")
	var restored := DispatchSession.new()
	restored.restore(saved.session)
	var legacy_reply := restored.police_messages.filter(func(message: Dictionary) -> bool: return message.text.begins_with(ids[1] + " ·"))
	_require(not legacy_reply.is_empty() and legacy_reply.all(func(message: Dictionary) -> bool: return message.get("case_id") == ids[1]),
		"Reports and replies in older saves must recover links from the stored report ID")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _call_layout_and_reminders() -> void:
	var ui := _start(3)
	var session := ui.session
	session.advance_minutes(61 + DispatchSession.RING_REMINDER_MINUTES)
	_require(session.call.get("ring_reminded", false) and ui._notifications._call_heading.text == L10n.t("Абонент ждёт ответа"),
		"An unanswered incoming call must remind the player before it expires")
	ui._notifications.answer_button.pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	var transcript := ui._call_transcript.get_parent() as ScrollContainer
	_require(ui._call_panel.size.x <= DispatchDesktop.CALL_WIDTH + 1.0 and ui._call_panel.size.y < 300.0
		and transcript.size.y < DispatchDesktop.CALL_TRANSCRIPT_MAX_HEIGHT,
		"A short call must fit the text and buttons without a fixed gap")
	session.advance_minutes(DispatchSession.CALL_REMINDER_MINUTES)
	_require(session.call.messages.back().text == L10n.t("Алло? Вы ещё на линии?"), "A caller must speak again after unanswered silence")
	session.advance_minutes(DispatchSession.CALL_REMINDER_MINUTES)
	_require(session.call.messages.size() == 2, "Unanswered call reminder should not repeat")
	for line in 6:
		session.add_call_line("Resident", L10n.t("Дополнительные сведения %d. Протечку заметили несколько жильцов, я жду у подъезда.") % line)
	ui.size = Vector2(640, 400)
	await process_frame
	await process_frame
	await process_frame
	transcript = ui._call_transcript.get_parent() as ScrollContainer
	_require(ui._safe_rect.encloses(ui._call_panel.get_global_rect())
		and ui._call_actions.get_global_rect().end.y < ui._taskbar.get_global_rect().position.y
		and transcript.get_v_scroll_bar().visible, "Long transcripts must scroll without hiding call controls")
	ui._open_dialog("developer", {})
	await process_frame
	await process_frame
	var finish := ui.modal.find_child("DeveloperFinishShift", true, false) as Button
	_require(finish != null and ui._safe_rect.encloses(finish.get_global_rect()), "The completion control must fit the narrow developer menu")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = finish.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	_require(ui.night.summary_ready and session.call.is_empty(), "An active call must not block selecting developer completion")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _personal_scroll() -> void:
	var ui := _start(3)
	var inbox := ui.personal_inbox
	ui.session.advance_minutes(PersonalInbox.BLUE_CAT_MINUTES[0])
	for line in 14:
		inbox._append(L10n.t("Предыдущая реплика %d. Когда вспоминаешь прошлое, детали меняются.") % line)
	ui.apps.show_personal()
	ui.open_app("Dispatch")
	await process_frame
	await process_frame
	await process_frame
	var log := ui.apps._personal_log
	var scroll := log.get_parent() as ScrollContainer
	var bottom := scroll.scroll_vertical
	_require(bottom > 0, "The test thread must have scrollable history")
	inbox.ask_blue_cat(inbox.blue_cat_choices()[0])
	_require(ui.apps._personal_log == log and scroll.scroll_vertical == bottom, "Sending an answer must keep the existing scroll")
	await create_timer(0.95).timeout
	await process_frame
	await process_frame
	_require(scroll.scroll_vertical >= bottom and log.get_child_count() == inbox.messages.size(),
		"Both the reply and Blue Cat's answer must stay in the same thread at its latest messages")
	scroll.scroll_vertical = 24
	inbox._append(L10n.t("Можешь дочитать предыдущие сообщения."))
	await process_frame
	await process_frame
	_require(scroll.scroll_vertical == 24, "A new message must not interrupt someone reading older messages")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _camera_upgrades_and_door_alarm() -> void:
	var ui := _start(3)
	var shop := ui.shop_account
	shop.balance = 10_000
	_require(shop.add("camera", 1, "camera_01") and not shop.checkout(0).is_empty(), "First camera must upgrade on its own")
	ui.open_app("Cameras")
	ui.surveillance.select(1)
	_require(not ui.camera_view._has_camera_upgrade(), "Upgrading Camera 01 must not upgrade Camera 02")
	ui.open_app("Shop")
	ui.shop_view._switch_tab("equipment")
	var picker := ui.shop_view.find_children("*", "OptionButton", true, false)[0] as OptionButton
	_require(not picker.disabled, "An installed Camera 01 must leave the other installation targets available")
	picker.item_selected.emit(1)
	ui.shop_view._add()
	picker = ui.shop_view.find_children("*", "OptionButton", true, false)[0] as OptionButton
	picker.item_selected.emit(2)
	ui.shop_view._add()
	_require(shop.cart.size() == 2 and not shop.add("camera", 1, "camera_02"),
		"Different channels must coexist in the cart while a duplicate is rejected")
	_require(ShiftSaves._valid_stock(shop.snapshot()), "The camera-specific cart must pass save validation")
	ui._open_dialog("shop_checkout", {})
	ui.shop_confirm.pressed.emit()
	_require(shop.balance == 2200 and shop.cart.is_empty(), "Checkout must charge once per upgraded camera")
	ui.open_app("Cameras")
	for index in range(SurveillanceSystem.CHANNELS.size()):
		ui.surveillance.select(index)
		_require(ui.camera_view._has_camera_upgrade(), "Each purchased channel must show its own upgrade")
	var legacy := ShopAccount.new()
	legacy.restore({"cart": {"camera": {"id": "camera", "quantity": 1, "target": "camera_03"}}})
	_require(legacy.cart.has(ShopAccount.cart_key("camera", "camera_03")) and legacy.add("camera", 1, "camera_01"),
		"An older camera cart must keep its target and support another purchase")

	var night := ui.night as NightThree
	ui.surveillance.select(1)
	ui._fatigue_vision.play_door_visit()
	_require(not ui.camera_view._feed_material.get_shader_parameter("corridor_figure_visible"),
		"A hallucination must stay outside the camera feed")
	ui.session.minute = night.knock_minute() - 1
	ui.session.advance_minutes(1)
	_require(ui.camera_view._feed_material.get_shader_parameter("corridor_figure_visible") and not ui._door_alarm.visible,
		"The real silhouette must appear on Camera 02 without sounding the break-in alarm")
	ui._stand_button.pressed.emit()
	ui._move_in_room("office_door")
	ui._office_view.look.pressed.emit()
	ui._office_view.look.pressed.emit()
	_require(not ui.camera_view._feed_material.get_shader_parameter("corridor_figure_visible"),
		"The camera must clear at the same moment as the peephole")
	ui._return_from_room()
	night._start_courier(ui.session.minute)
	ui.surveillance.force_door(0, SurveillanceSystem.Door.OPEN)
	_require(ui._door_alarm.visible and ui._door_alarm_progress.value == 100.0
		and ui._office_knock.playing, "A real intruder should give the player a prominent warning and a reaction window")
	for dimensions: Vector2 in [Vector2(640, 400), Vector2(840, 630), Vector2(1008, 630)]:
		ui.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		var warning := ui._door_alarm.get_global_rect()
		_require(ui._safe_rect.encloses(warning) and warning.size.y < 100.0
			and not warning.intersects(ui._notifications._center_button.get_global_rect())
			and not warning.intersects(ui.camera_view.lock_button.get_global_rect()),
			"The warning must fit without covering the notifications or Camera 02 lock at " + str(dimensions))
	var lock_click := InputEventMouseButton.new()
	lock_click.button_index = MOUSE_BUTTON_LEFT
	lock_click.position = ui.camera_view.lock_button.get_global_rect().get_center()
	lock_click.pressed = true
	root.push_input(lock_click, true)
	lock_click = lock_click.duplicate()
	lock_click.pressed = false
	root.push_input(lock_click, true)
	_require(ui.surveillance.door_state(1) == SurveillanceSystem.Door.LOCKED
		and ui._door_alarm_hint.text == L10n.t("Он идёт к диспетчерской. Встань из-за стола и иди к двери."),
		"The camera lock must remain clickable while the warning is visible, and still send the player to the door")
	ui.camera_view.lock_button.pressed.emit()
	night._start_outage()
	_require(not ui._door_alarm_hint.text.contains(L10n.t("камере")), "A blackout must direct the player to the door")
	ui.session.advance_minutes(2)
	_require(is_equal_approx(ui._door_alarm_progress.value, 100.0 * (NightThree.OFFICE_MINUTES - 2) / NightThree.OFFICE_MINUTES),
		"The warning bar must show the remaining reaction time")
	ui._stand_button.pressed.emit()
	ui._move_in_room("office_door")
	_require(ui._door_alarm_hint.text == L10n.t("Жди у двери: если начнут ломиться, держи её."), "Alarm should tell the player to wait at the door")
	ui.session.advance_minutes(NightThree.OFFICE_MINUTES - 2)
	var hold_hint := L10n.t("Держи дверь: тапай как можно чаще.") if TouchUI.active() \
		else L10n.t("Держи дверь: жми %s или тапай.") % DispatchDesktop.DesktopKeys.key_name(KeyBindings.key("door_hold"))
	_require(night.siege_active and ui._office_view.hold.is_visible_in_tree() and ui._door_alarm_hint.text == hold_hint,
		"The break-in must start the hold minigame at the door")
	var steps := 0
	while night.siege_active and steps < 1000:
		night.advance_siege(0.05)
		if steps % 3 == 0:
			ui._office_view.hold.pressed.emit()
		steps += 1
	_require(not night.failed() and not ui._door_alarm.visible, "The alarm must clear when the intruder gives up")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _generator_practice_and_chat_reminders() -> void:
	var ui := _start(2)
	var night := ui.night as NightTwo
	var session := ui.session
	night._finished_briefing = false
	session.start_call("Incoming", L10n.t("Начальник"), false, NightOne.INTRO, {"internal": true})
	session.connect_call()
	night._show_brief(NightTwo.TRAINING.size() - 1)
	ui._show_brief_app("")
	ui._stand_button.pressed.emit()
	ui._room_view.actions.generator.pressed.emit()
	var activity := ui._room_activity
	_require(activity.generator_practice and activity._load_bar.value == 93 and not activity._load_reset.disabled,
		"The second-night tutorial must start a hands-on generator exercise")
	activity._load_reset.pressed.emit()
	_require(activity.practice_load_reset and activity._action.visible and not night.outage, "Practice must enable the starter without a real power cut")
	activity._action.pressed.emit()
	activity._action.pressed.emit()
	activity._process(1.0)
	activity._action.pressed.emit()
	_require(activity._starter_stage == 2, "Practice must use the same illuminated starter range")
	activity._action.pressed.emit()
	_require(night._finished_briefing and not activity.generator_practice and not night.scene_events.has("outage"),
		"Completing the exercise must end the tutorial and leave the real outage available")
	var service := "qa-service"
	session.open_service_case(service, {"name": L10n.t("Проверка"), "reported_address_id": "birch-24",
		"reported_address": L10n.t("Бёрч-стрит, 24")}, L10n.t("Проверка генератора"))
	var service_id: String = session.incoming[service].case_id
	session.advance_minutes(NightOne.ROUTINE_CHAT_REMINDER)
	_require(session.police_messages.back().get("case_id") == service_id, "A waiting police follow-up should remind with a link")
	ui.stop_audio()
	ui.queue_free()
	await process_frame

	ui = _start(1)
	session = ui.session
	var source := "qa-waiting-caller"
	session.receive_chat(source, {"name": L10n.t("Жилец"), "reported_address_id": "maple-14", "reported_address": L10n.t("Мейпл-стрит, 14"),
		"priority": "urgent"}, L10n.t("Нужна помощь."))
	var record := session.case_by_id(session.incoming[source].case_id)
	ui.personal_inbox.offer()
	session.advance_minutes(NightOne.URGENT_CHAT_REMINDER)
	_require(record.messages.size() == 2 and ui.personal_inbox.messages.size() == 2, "Waiting resident and personal chats must both send a reminder")
	session.advance_minutes(15)
	_require(record.messages.size() == 2 and ui.personal_inbox.messages.size() == 2, "Ignored reminders must not repeat")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _pantry_equipment_and_delivery_balance() -> void:
	var ui := _start(3)
	var shop := ui.shop_account
	shop.balance = 10_000
	_require(shop.add("machine", 1) and shop.add("cooler", 1) and not shop.checkout(0).is_empty(),
		"The two pantry appliances must both fit the proposed mid-campaign budget")
	_require(shop.spare_refills("water") == 1 and shop.spare_refills("coffee") == 1
		and shop.local_available("water") == 0 and shop.local_available("coffee") == 0,
		"Starter supplies should wait in the cupboard for manual loading")
	ui._stand_button.pressed.emit()
	_require(ui._room_view._lens.get_shader_parameter("pantry_replace_thermos"), "The machine must replace the thermos in the room overview")
	ui._move_in_room("break_room")
	var pantry := ui._room_activity
	_require(not pantry._choices[0].visible and pantry._choices[1].visible and pantry._ready_coffee.visible,
		"An installed machine must replace the old pour while preserving ready-made coffee")
	pantry._cupboard_button.pressed.emit()
	_require(pantry._in_cupboard and pantry._reload_water.visible and pantry._reload_coffee.visible,
		"Both kinds of refills must be accessible in the physical cupboard")
	pantry._reload_coffee.pressed.emit()
	pantry._cupboard_button.pressed.emit()
	pantry._reload_water.pressed.emit()
	_require(shop.local_available("water") == 3 and shop.local_available("coffee") == 3
		and shop.inventory.jug == 0 and shop.inventory.beans == 0 and not shop.refill_local("water"),
		"Loading must move containers out of stock once")
	_require(pantry._pantry._bottle != null, "The supplied bottle must be a separate prop on the cooler")
	ui.night.stamina.awake = 30.0
	pantry._choices[1].pressed.emit()
	pantry._action.pressed.emit()
	var models := pantry._pantry
	var carafe := models._carafe as MeshInstance3D
	_require(carafe != null and pantry._action.disabled, "The supplied machine must use its own movable carafe for the entire brewing cycle")
	_require(carafe.get_aabb().end.y < 0.40, "The boiler plate above the carafe must remain part of the machine")
	var carafe_vertices: PackedVector3Array = carafe.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in carafe_vertices:
		_require(vertex.y > 0.002 or Vector2(vertex.x, vertex.z).length() < 0.19,
			"The wide hot plate beneath the carafe must stay on the coffee machine")
	for progress: float in [0.76, 0.84, 0.90]:
		models.update_brew(progress)
		var moving_bounds := carafe.transform * carafe.get_aabb()
		_require(moving_bounds.position.z > 0.61, "The elevated carafe must clear the front of the machine")
	models.update_brew(0.85)
	var lip := carafe.transform * PantryView.CARAFE_LIP
	var stream_top := models._stream.transform * Vector3(0, (models._stream.mesh as CylinderMesh).height * 0.5, 0)
	_require(models._stream.visible and lip.is_equal_approx(stream_top)
		and (carafe.basis * Vector3.FORWARD).y < -0.5
		and Vector2(lip.x, lip.z).is_equal_approx(Vector2(models._mug.position.x, models._mug.position.z)),
		"The spout must tilt down toward the mug and the stream must start at its lip")
	pantry._process(ShiftActivity.MACHINE_FILL / ShiftActivity.MACHINE_BREW_RATE + 0.5)
	_require(carafe.position.is_equal_approx(models._carafe_rest) and models._mug_coffee.visible,
		"The carafe must return to the hot plate and leave the mug filled")
	pantry._drink.pressed.emit()
	_require(shop.local_loaded.coffee == 2 and shop.inventory.coffee == 1 and ui.night.stamina.awake == 84.0,
		"Drinking from the machine must use a serving from the hopper")
	var saved := shop.snapshot()
	var restored := ShopAccount.new()
	_require(ShiftSaves._valid_stock(saved), "Loaded appliances must pass save validation")
	restored.restore(saved)
	for index in 3:
		_require(restored.consume_local("water"), "The loaded bottle must provide three servings")
	_require(restored.local_loaded.coffee == 2 and restored.local_loaded.water == 0 and not restored.consume_local("water"),
		"Loading and consumption must survive a save without duplicating a serving")
	restored.balance = 500
	_require(restored.add("jug", 1) and not restored.checkout(50).is_empty() and restored.spare_refills("water") == 0,
		"Replacement bottles must arrive next shift")
	restored.start_shift()
	_require(restored.spare_refills("water") == 1 and restored.refill_local("water"), "A delivered replacement must be installed manually")
	ui.stop_audio()
	ui.queue_free()
	await process_frame

	ui = _start(4)
	shop = ui.shop_account
	var fourth := ui.night as NightFour
	var notices: Array = []
	ui.session.notice.connect(func(app: String, target: String, title: String, detail: String) -> void:
		if app == "Cameras" and target == "channel/0" and title == NightThree.ENTRANCE_KNOCK:
			notices.append(detail)
	)
	ui.session.advance_minutes(fourth.courier_minute() - ShopAccount.DELIVERY_MINUTES - 1)
	shop.add("water", 1)
	var number: int = shop.checkout(ui.session.minute)[0]
	ui.session.advance_minutes(ShopAccount.DELIVERY_MINUTES)
	_require(not shop.entrance_order().is_empty(), "The fixture must place a genuine delivery at the entrance")
	var limit := fourth.courier_minute() + NightFour.ENTRANCE_GRACE_MINUTES
	ui.session.advance_minutes(limit - ui.session.minute)
	_require(fourth.courier_at_door() and shop.order_by_number(number).status == "delayed"
		and notices == [NightThree.ENTRANCE_VISITOR, NightThree.ENTRANCE_VISITOR],
		"A genuine order must yield to the impostor and both visits must use identical notices")
	if fourth.outage:
		fourth._restore_power()
	fourth.dismiss_delivery()
	_require(fourth.courier_at_door(), "The impostor must ignore being told to leave")
	ui.surveillance.force_door(0, SurveillanceSystem.Door.LOCKED)
	fourth.request_entrance_police()
	ui.session.advance_minutes(DispatchSession.TRAVEL_MINUTES.police + 2)
	_require(shop.order_by_number(number).status == "arrived" and not fourth.courier_at_door(),
		"The displaced genuine delivery must resume without another purchase")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _balance_reaction_windows() -> void:
	var ui := _start(2)
	var power := ui.night as NightTwo
	var session := ui.session
	session.advance_minutes(NightTwo.LOAD_MONITOR_MINUTE + NightTwo.OVERLOAD_GRACE_MINUTES)
	_require(power.outage and power.scene_events.outage_cause == "queue", "A backed-up line must report the cause of its outage")
	power.restart_generator()
	session.advance_minutes(power.recovery_at - session.minute)
	session.advance_minutes(NightTwo.GENERATOR_RECOVERY_GRACE - 1)
	_require(not power.outage and power.overload_since == -1, "A restored generator must give the player time to clear the backlog")
	session.advance_minutes(1 + NightTwo.OVERLOAD_GRACE_MINUTES)
	_require(power.outage and power.scene_events.outage_cause == "queue", "A persistent backlog must be able to trip the recovered power again")
	_require(DispatchSession.last_crew_departure({"deadline": 343}) == 324,
		"The assignment forecast must account for travel and work before 6 AM")
	ui.stop_audio()
	ui.queue_free()
	await process_frame

	ui = _start(3)
	var night := ui.night as NightThree
	session = ui.session
	ui.shop_account.balance = 2600
	_require(ui.shop_account.add("camera", 1, "camera_03") and not ui.shop_account.checkout(0).is_empty(),
		"Camera 03 must be available as a separate equipment purchase")
	var warnings := [0]
	session.notice.connect(func(app: String, target: String, _title: String, _detail: String) -> void:
		if app == "Cameras" and target == "channel/2":
			warnings[0] += 1
	)
	session.minute = night.courier_minute() - NightThree.CAMERA_WARNING_MINUTES - 1
	session.advance_minutes(1)
	_require(warnings[0] == 1, "The upgraded service-stair camera must give an early warning")
	night._start_outage()
	night._start_courier(session.minute)
	session.advance_minutes(NightThree.OUTAGE_APPROACH_MINUTES - 1)
	_require(not night.intruder_in_corridor(), "A coinciding blackout must grant time to reach the door")
	session.advance_minutes(1)
	_require(night.intruder_in_corridor() and ui._door_alarm.visible, "The attack must still occur after the reaction window")
	ui.stop_audio()
	ui.queue_free()
	await process_frame


func _run() -> void:
	GameLocale.apply(OS.get_environment("GAME_LOCALE") if not OS.get_environment("GAME_LOCALE").is_empty() else "ru")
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
	await _generator_reset()
	await _fatigue_visions()
	await _room_hotspots()
	await _police_links()
	await _call_layout_and_reminders()
	await _personal_scroll()
	await _camera_upgrades_and_door_alarm()
	await _generator_practice_and_chat_reminders()
	await _pantry_equipment_and_delivery_balance()
	await _balance_reaction_windows()
	# Allow the mixer to release the audio players freed by the last fixture.
	await create_timer(0.35).timeout
	print("PASS: responsive UI, room hotspots, police links, call sizing and reminders, personal scrolling, generator, fatigue and dispatch")
	quit()
