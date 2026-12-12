extends RefCounted
## The physical dispatch room: walking between room views, the generator and emergency power,
## the office door alarm and the cameras' doors.

const CallPanel := preload("res://scenes/terminal/desktop/desktop_call_panel.gd")
const ROOM_VIEWS := DispatchDesktop.ROOM_VIEWS
const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")
const SIEGE_STEP := 0.05

var door_alarm: PanelContainer
var door_alarm_hint: Label
var door_alarm_progress: ProgressBar
var power_tint: ColorRect

var _desktop: DispatchDesktop
var _power_panel: PanelContainer
var _power_text: Label
var _power_was_out := false
var _door_alarm_title: Label
var _door_alarm_fill: StyleBoxFlat
var _restore_call := false
var _pantry: PantryView
var first_person := DisplayServer.get_name() != "headless" and not TouchUI.active()
var patrol_state := {}


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func bind_night(second: NightTwo) -> void:
	second.power_changed.connect(_on_power_changed)
	second.visitor_changed.connect(_on_visitor_changed)
	if second is NightThree:
		var third := second as NightThree
		third.office_knocked.connect(_on_office_knocked)
		third.siege_changed.connect(_on_siege_changed)
		third.door_blow.connect(_on_door_blow)
		_start_siege_clock()
	_build_power_panel()


func begin_night() -> void:
	ensure_pantry()
	var second := _desktop.night as NightTwo
	if second != null:
		_power_was_out = second.outage
		refresh_power()


func ensure_pantry() -> PantryView:
	if not is_instance_valid(_pantry):
		_pantry = PantryView.new()
		_desktop.add_child(_pantry)
	return _pantry


# --- Room views ---------------------------------------------------------------------------

## Called by the dialog code once the dark room modal exists.
func enter() -> void:
	_restore_call = _desktop._call_panel.visible
	_desktop.calls.hide()
	_desktop._notifications.hide()
	_show_view()


## Called by the dialog code after the room modal is gone.
func after_leave() -> void:
	if _restore_call:
		_desktop.calls.show()
	_restore_call = false
	update_door_alarm()


func move_to(destination: String) -> void:
	var d := _desktop
	if d.modal_kind not in ROOM_VIEWS or destination not in ROOM_VIEWS or destination == d.modal_kind or d.session.is_ended():
		return
	var previous := d.modal_kind
	clear_view()
	d.modal_kind = destination
	_show_view(previous)
	d.briefing.queue_guide_refresh()


func return_to_desk() -> void:
	_desktop._close_dialog()
	_desktop.audio.activity_cue("steps")


func clear_view() -> void:
	var d := _desktop
	d.audio.activity.stop()
	if is_instance_valid(_pantry):
		_pantry.stop_animations()
	for view: Node in d.modal.get_children():
		d.modal.remove_child(view)
		view.queue_free()
	d._room_view = null
	d._room_activity = null
	d._office_view = null


func refresh_status() -> void:
	var d := _desktop
	if not is_instance_valid(d._room_view):
		return
	var second := d.night as NightTwo
	var third := d.night as NightThree
	var outage := second != null and second.outage
	d._room_view.update_room_status(outage, outage and second.recovery_at == -1,
		third != null and third.intruder_in_corridor(),
		third != null and third.silhouette == NightThree.Silhouette.WAITING,
		d.session.call.get("status", "") == "Ringing",
		second.generator_load() if second != null and not outage else 0)


func generator_practice_active() -> bool:
	var night := _desktop.night
	if not night is NightTwo or (night as NightTwo).outage:
		return false
	var chapter := night.brief_demo()
	return not chapter.is_empty() and chapter.steps[night.demo_step].get("action") == "practice_generator"


func set_usable_rect(rect: Rect2) -> void:
	var d := _desktop
	if is_instance_valid(_power_panel):
		_power_panel.position.x = (d.base.size.x - _power_panel.size.x) * 0.5
	if is_instance_valid(d._office_view):
		d._office_view.usable_rect = rect
	if is_instance_valid(d._room_activity):
		d._room_activity.usable_rect = rect
	if is_instance_valid(d._room_view):
		d._room_view.usable_rect = rect


func _show_view(previous: String = "") -> void:
	var d := _desktop
	d._fatigue_vision.leave_monitor()
	d.audio.activity_cue("steps")
	match d.modal_kind:
		"office_door":
			_build_office_view()
		"generator", "break_room":
			_build_shift_activity(d.modal_kind)
			if d.modal_kind == "break_room":
				d._notifications.mark_read(L10n.t("Запасы"))
			elif d.modal_kind == "generator":
				d._notifications.mark_read("Dispatch", "generator")
		"room", "desk":
			if d.modal_kind == "room" and first_person:
				var host := preload("res://scenes/patrol/host.gd").new()
				d.modal.add_child(host)
				host.start(d, patrol_state)
				update_door_alarm()
				return
			var view := DispatchRoomView.new()
			d._room_view = view
			view.overhead = d.modal_kind == "desk"
			if not view.overhead:
				view.pantry = ensure_pantry()
			view.session = d.session
			view.shift_clock = d.clock_timer
			view.shop = d.shop_account
			view.surveillance = d.surveillance
			view.usable_rect = d._safe_rect
			view.focus_destination = previous if previous in ROOM_VIEWS else "pc"
			view.travel_requested.connect(move_to)
			view.sit_requested.connect(return_to_desk)
			d.modal.add_child(view)
			view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			refresh_status()
	update_door_alarm()


func _build_shift_activity(kind: String) -> void:
	var d := _desktop
	var activity := ShiftActivity.new()
	d._room_activity = activity
	activity.night = d.night
	activity.generator = kind == "generator"
	if not activity.generator:
		activity.pantry = ensure_pantry()
	activity.generator_practice = activity.generator and generator_practice_active()
	activity.usable_rect = d._safe_rect
	activity.cue.connect(d.audio.activity_cue)
	activity.motion_changed.connect(d.audio.activity_motion.bind(kind))
	activity.completed.connect(_complete_generator_activity)
	activity.practice_advanced.connect(d.briefing.refresh_guide)
	activity.return_requested.connect(move_to.bind("room"))
	d.modal.add_child(activity)
	activity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _complete_generator_activity() -> void:
	var d := _desktop
	var second := d.night as NightTwo
	if d.modal_kind != "generator" or d.session.is_ended() or second == null:
		return
	if d._room_activity.generator_practice and generator_practice_active():
		d._room_activity.finish_practice()
		d.night.next_demo_step()
	elif second.outage and second.recovery_at == -1:
		second.restart_generator()


func _build_office_view() -> void:
	var d := _desktop
	var view := OfficeDoorView.new()
	d._office_view = view
	view.system = d.surveillance
	view.night = d.night as NightTwo
	view.usable_rect = d._safe_rect
	view.cue.connect(d.audio.activity_cue)
	view.return_requested.connect(move_to.bind("room"))
	if view.night != null:
		view.patrol_requested.connect(view.night.request_sleeper_police)
	d.modal.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d._fatigue_vision.door_presence_changed.connect(view.set_phantom_visible)
	d._fatigue_vision.door_dissolve_changed.connect(view.set_phantom_dissolve)
	view.set_phantom_visible(d._fatigue_vision.door_present)
	view.set_phantom_dissolve(d._fatigue_vision.door_dissolve)


# --- Emergency power ----------------------------------------------------------------------

func _build_power_panel() -> void:
	var d := _desktop
	power_tint = ColorRect.new()
	power_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_tint.color = Color(0.55, 0.03, 0.01, 0.12)
	power_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	power_tint.hide()
	d.add_child(power_tint)
	d.move_child(power_tint, d._notifications.get_index())
	_power_panel = TerminalUI.panel(d.base, "dialog", 5, 8)
	TerminalUI.place(_power_panel, d.size.x * 0.5 - 158.0, 36, 316, 90)
	_power_panel.hide()
	var lines := TerminalUI.column(_power_panel, 4)
	_power_text = TerminalUI.wrapped(lines, "")
	_power_text.add_theme_color_override("font_color", TerminalUI.RED)


func refresh_power() -> void:
	var d := _desktop
	var second := d.night as NightTwo
	var emergency := second.outage and not d.session.is_ended()
	power_tint.visible = emergency
	_power_panel.visible = emergency and d.active_app.is_empty()
	d.audio.ceiling_light.stream_paused = emergency
	var text := L10n.t("АВАРИЙНЫЙ РЕЖИМ · Линия недоступна") if d.session.dispatch_suspended else L10n.t("РЕЗЕРВНОЕ ПИТАНИЕ · Линия доступна")
	var powered := second.powered_by_reserve()
	if not powered.is_empty():
		text += L10n.t("\nНа резерве · ") + powered
	if emergency:
		var cause: String = second.scene_events.get("outage_cause", "")
		match cause:
			"generator": text += L10n.t("\nГенератор потерял стабильность.")
			"queue": text += L10n.t("\nЛинию перегрузили заявки без исполнителя.")
			"lock": text += L10n.t("\nСработала защита электрозамка.")
		text += L10n.t("\nГенератор запускается…") if second.recovery_at != -1 else L10n.t("\nГенератор внизу. Встань из-за стола.")
	_power_text.text = text


func _on_power_changed() -> void:
	var d := _desktop
	refresh_power()
	d.taskbar.update_line_status()
	var outage := (d.night as NightTwo).outage
	if outage != _power_was_out:
		_power_was_out = outage
		if outage:
			d._fatigue_vision.stop()
			if not d.modal_kind in ROOM_VIEWS:
				d._close_dialog(false)
			d.calls.hide()
			d.audio.play_cue("computer_power_off")
			d._activate_app("")
		else:
			d.audio.play_cue("light_switch_on")
	refresh_status()
	if d.saving_enabled:
		d.saves.queue_autosave()


func _on_visitor_changed(channel: int, present: bool) -> void:
	var d := _desktop
	var night := d.night
	if present:
		d._fatigue_vision.stop()
	if channel == 0 and present:
		if night is NightThree or not is_instance_valid(d.camera_view) or d.surveillance.selected != 0:
			d.audio.play_cue("courier_knock_distant")
	elif channel == 1 and present and night is NightThree and (night as NightThree).intruder_in_corridor():
		d.audio.play_office_knock(-5.0)
	elif channel == 0:
		d.audio.play_cue("crt_static_burst")
	update_door_alarm()


func _on_office_knocked() -> void:
	_desktop._fatigue_vision.stop()
	_desktop.audio.play_office_knock(-10.0)
	_desktop.saves.queue_autosave()


# --- Office door alarm --------------------------------------------------------------------

func build_door_alarm() -> void:
	var d := _desktop
	door_alarm = PanelContainer.new()
	door_alarm.z_index = 22
	door_alarm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	door_alarm.minimum_size_changed.connect(layout_door_alarm, CONNECT_DEFERRED)
	d._title_notifications.item_rect_changed.connect(layout_door_alarm, CONNECT_DEFERRED)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#331a17")
	plate.border_color = TerminalUI.RED
	plate.set_border_width_all(1)
	plate.border_width_left = 3
	for side in [SIDE_TOP, SIDE_LEFT, SIDE_BOTTOM, SIDE_RIGHT]:
		plate.set_content_margin(side, 7)
	door_alarm.add_theme_stylebox_override("panel", plate)
	d.add_child(door_alarm)
	var contents := TerminalUI.column(door_alarm, 3)
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door_alarm_title = TerminalUI.wrapped(contents, L10n.t("ЛОМЯТСЯ В ДВЕРЬ ДИСПЕТЧЕРСКОЙ"), 15, true)
	door_alarm_hint = TerminalUI.wrapped(contents, "", 13)
	door_alarm_progress = ProgressBar.new()
	door_alarm_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	door_alarm_progress.show_percentage = false
	door_alarm_progress.custom_minimum_size.y = 5
	door_alarm_progress.max_value = 100.0
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#56352c")
	_door_alarm_fill = StyleBoxFlat.new()
	door_alarm_progress.add_theme_stylebox_override("background", track)
	door_alarm_progress.add_theme_stylebox_override("fill", _door_alarm_fill)
	contents.add_child(door_alarm_progress)
	door_alarm.hide()


func update_door_alarm() -> void:
	var d := _desktop
	var surveillance := d.surveillance
	var third := d.night as NightThree
	door_alarm.visible = third != null and third.intruder_in_corridor() and not d.shutting_down
	if not door_alarm.visible:
		return
	var door := surveillance.door_state(1)
	var at_door := d.modal_kind == "office_door"
	var accent := TerminalUI.RED if third.siege_active or door == SurveillanceSystem.Door.OPEN else TerminalUI.AMBER
	_door_alarm_title.add_theme_color_override("font_color", accent)
	_door_alarm_fill.bg_color = accent
	_door_alarm_title.text = L10n.t("ЛОМЯТСЯ В ДВЕРЬ ДИСПЕТЧЕРСКОЙ") if third.siege_active else L10n.t("ПОСТОРОННИЙ В КОРИДОРЕ")
	if third.siege_active:
		if not at_door:
			door_alarm_hint.text = L10n.t("Беги к двери и держи её! Дверь поддаётся.")
		elif TouchUI.active():
			door_alarm_hint.text = L10n.t("Держи дверь: тапай как можно чаще.")
		else:
			door_alarm_hint.text = L10n.t("Держи дверь: жми %s или тапай.") % DesktopKeys.key_name(KeyBindings.key("door_hold"))
		door_alarm_progress.value = third.siege_pressure * 100.0
	else:
		if door == SurveillanceSystem.Door.OPEN:
			door_alarm_hint.text = L10n.t("Закрой дверь, пока он не дошёл.") if at_door else L10n.t("Дверь открыта! Закрой её на камере 02 или у двери.")
		elif at_door:
			door_alarm_hint.text = L10n.t("Жди у двери: если начнут ломиться, держи её.")
		else:
			door_alarm_hint.text = L10n.t("Он идёт к диспетчерской. Встань из-за стола и иди к двери.")
		door_alarm_progress.value = 100.0 * third.minutes_to_siege() / NightThree.OFFICE_MINUTES
	layout_door_alarm()


# --- Break-in at the dispatch-room door -------------------------------------------------------

## The break-in runs in real seconds, not game minutes. A Timer stops with the pause menu.
func _start_siege_clock() -> void:
	if _desktop.has_node("SiegeClock"):
		return
	var clock := Timer.new()
	clock.name = "SiegeClock"
	clock.wait_time = SIEGE_STEP
	_desktop.add_child(clock)
	clock.timeout.connect(_tick_siege)
	clock.start()


func _tick_siege() -> void:
	var third := _desktop.night as NightThree
	if third != null and third.siege_active:
		third.advance_siege(SIEGE_STEP)


func _on_siege_changed() -> void:
	update_door_alarm()


func _on_door_blow() -> void:
	var d := _desktop
	# Louder when you are standing right behind the door.
	d.audio.play_office_knock(0.0 if d.modal_kind == "office_door" else -6.0)


func layout_door_alarm() -> void:
	var d := _desktop
	var safe_rect := d._safe_rect
	if not door_alarm.visible or safe_rect.size.x <= 24.0:
		return
	var left := safe_rect.position.x + 12.0
	var right := safe_rect.end.x - 12.0
	var top := safe_rect.position.y + 10.0
	if d.window.visible and d.modal_kind not in ROOM_VIEWS:
		var title_end := d.window_title.global_position.x - d.global_position.x + d.window_title.get_minimum_size().x + 8.0
		var notifications_start := d._title_notifications.global_position.x - d.global_position.x - 8.0
		if notifications_start - title_end >= 284.0:
			left = maxf(left, title_end)
			right = minf(right, notifications_start)
		else:
			top = safe_rect.position.y + CallPanel.CALL_TOP
	var width := minf(414.0, right - left)
	var x := clampf(safe_rect.get_center().x - width * 0.5, left, right - width)
	var height := door_alarm.get_combined_minimum_size().y
	TerminalUI.place(door_alarm, x, top, width, height)


# --- Cameras ------------------------------------------------------------------------------

func restart_camera(index: int) -> void:
	var d := _desktop
	if d.night is NightTwo and not (d.night as NightTwo).can_restart_camera():
		return
	var generation := d.surveillance.begin_restart(index)
	if generation < 0:
		return
	d.audio.play_cue("crt_static_burst")
	await d.get_tree().create_timer(1.85, false).timeout
	if is_instance_valid(d) and not d.shutting_down:
		d.surveillance.finish_restart(index, generation, true)
		if d.surveillance.signal_state(index) == SurveillanceSystem.SignalState.ONLINE:
			d.audio.play_event("camera_online")


func on_door_actuated(_door: StringName, _state: SurveillanceSystem.Door) -> void:
	_desktop.audio.play_event("door_bolt")
