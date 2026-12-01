class_name DispatchDesktop
extends Control

signal return_to_title
signal restart_night_requested
signal next_night_requested
signal shutdown_finished
signal wallpaper_changed(id: String)
signal developer_night_requested(number: int, automatic: bool, queues: Dictionary)

const APP_ICONS := {
	"Dispatch": "chat", "Crews": "crew", "Directory": "address",
	"Shift Log": "log", "Police Line": "police", "Cameras": "camera", "Shop": "shop", "End of Shift": "check",
}
const TERMINAL_OS_LOGO := preload("res://assets/terminal/branding/terminal_os.png")
const FALLSBORO_SERVICE_LOGO := preload("res://assets/terminal/branding/fallsboro_emergency_service.png")
const SOUND_PATH := "res://assets/audio/dispatch/"
const PERSONAL_AMBIENCE := preload("res://assets/audio/horror/distant_voice.wav")
const REBOOT_CUT := preload("res://assets/audio/horror/reboot_cut.wav")
const REBOOT_AMBIENCE := preload("res://assets/audio/horror/low_pressure.wav")
const FATIGUE_SOUNDS := {
	NightOne.FatigueCue.KNOCK: [preload("res://assets/audio/dispatch/office_door_knock.mp3"), -16.0],
	NightOne.FatigueCue.SCRATCH: [preload("res://assets/audio/horror/phantom_scratch.wav"), -12.0],
	NightOne.FatigueCue.BANG: [preload("res://assets/audio/horror/phantom_bang.wav"), -13.0],
	NightOne.FatigueCue.WHISPER: [PERSONAL_AMBIENCE, -19.0],
}
const EMERGENCY_DISPLAY_SECONDS := 3.0
const COMPUTER_HUM_DB := -9.0
const CEILING_LIGHT_DB := -12.0
const OUTSIDE_WIND_DB := -25.0
const CLICK := preload("res://assets/audio/sfx/mouse_click.wav")
const MOBILE_LAYOUT := preload("res://scenes/mobile_layout.gd")
const GAME_MINUTE_SECONDS := 10.0
const DESKTOP_MARGIN := 18.0
const CALL_WIDTH := 362.0
const BOSS_CALL_WIDTH := 350.0
const CALL_TOP := 70.0
const CALL_TRANSCRIPT_MAX_HEIGHT := 154.0
const TASKBAR_HEIGHT := 50.0
const TASKBAR_BUTTON_HEIGHT := 34
const STAND_BUTTON_WIDTH := 189.0
const OFFICE_STEPS := preload("res://assets/audio/activity/office_steps.wav")
const ROOM_VIEWS := ["room", "desk", "generator", "break_room", "office_door"]
const SIDE_ACTIVITIES := ROOM_VIEWS + ["snake"]
const CLOCK_WIDTH := 171.0
const DEFAULT_WALLPAPER := "fallsboro_dusk"
const WALLPAPER_DIR := "res://assets/terminal/wallpapers/"
const WALLPAPERS := {
	"fallsboro_dusk": ["Fallsboro at Dusk", "01_fallsboro_dusk.png"],
	"misty_lake": ["Misty Lake", "02_misty_lake.png"],
	"ridge_at_dusk": ["Mountains at Sunset", "03_ridge_at_dusk.png"],
	"october_aspen": ["October Aspen", "04_october_aspen.png"],
	"cat_at_the_window": ["Cat at the Window", "05_cat_at_the_window.png"],
	"winter_chickadee": ["Bird on a Snowy Branch", "06_winter_chickadee.png"],
	"lit_windows": ["Two Lit Windows", "07_lit_windows.png"],
	"old_steel_bridge": ["Old Steel Bridge", "08_old_steel_bridge.png"],
	"teal_steps": ["Teal Steps", "09_teal_steps.png"],
	"pixel_moon": ["Pixel Moon", "10_pixel_moon.png"],
	"classic": ["Classic Desktop", ""],
}

var session := DispatchSession.new()
var shop_account: ShopAccount
var play_night_one := false
var johnny_angry := false
var carried_cases: Array[Dictionary] = []
var _power_panel: PanelContainer
var _power_text: Label
var _power_tint: ColorRect
var _power_was_out := false
var _door_alarm: PanelContainer
var _door_alarm_title: Label
var _door_alarm_hint: Label
var _door_alarm_progress: ProgressBar
var _door_alarm_fill: StyleBoxFlat
var _activity_audio: AudioStreamPlayer
var _snake_game: SnakeGame
var _snake_round: Dictionary = {}
var _snake_button: Button
var _stand_button: Button
var _workspace_button: Button
var _taskbar_slots_width := 0.0
var saving_enabled := false
var loaded_shift: Dictionary = {}
var night: NightOne
var personal_inbox: PersonalInbox
var personal_carryover: Dictionary = {}
var surveillance := SurveillanceSystem.new()
var apps := DispatchApps.new(session)
var active_app := ""
var wallpaper_id := DEFAULT_WALLPAPER
var opened: Array[String] = []
var visible_apps: Array[String] = []
var modal_kind := ""
var shutting_down := false
var rebooting := false
var _reboot_recovery := false
var _developer_speed := 1
var _developer_camera_preview := false
var developer_settings: Dictionary = {}
var _developer_lab: DeveloperLab

var screen_content: Control
var wallpaper: TextureRect
var base: Control
var launcher: VBoxContainer
var window: PanelContainer
var window_title: Label
var window_icon: TextureRect
var _title_notifications: HBoxContainer
var page: MarginContainer
var camera_view: CameraMonitor
var shop_view: ShopWindow
var shop_tab := "supplies"
var shop_selected_order := 0
var shop_confirm: Button
var shop_confirmation_error: Label
var main_button: Button
var task_buttons: HBoxContainer
var _task_scroll: ScrollContainer
var _taskbar: PanelContainer
var _clock_well: PanelContainer
var call_button: Button
var clock: Label
var line_status: Label
var main_popup: PanelContainer
var handoff_button: Button
var modal: ColorRect
var _modal_center: CenterContainer
var modal_body: VBoxContainer
var modal_buttons: HBoxContainer
var previous_focus: Control
var effects: AudioStreamPlayer
var ui_click: AudioStreamPlayer
var phone: AudioStreamPlayer
var wind: AudioStreamPlayer
var _computer_hum: AudioStreamPlayer
var _ceiling_light: AudioStreamPlayer
var _consumption_audio: AudioStreamPlayer
var _hard_drive_boot: AudioStreamPlayer
var _courier_knock: AudioStreamPlayer
var _office_knock: AudioStreamPlayer
var _horror: AudioStreamPlayer
var _horror_ambience: AudioStreamPlayer
var clock_timer: Timer
var _autosave_timer: Timer
var last_call_status := ""
var _night_tip: PanelContainer
var _night_tip_text: Label
var _continue_brief: Button
var _skip_brief: Button
var _eyelids: ColorRect
var _fatigue_vision: FatigueVision
var _fatigue_audio: AudioStreamPlayer
var _sleep_motion: Tween
var _microsleep := false
var _voice: AudioStreamPlayer
var _phone_voices: Dictionary[String, AudioStream] = {}
var _notice_audio: AudioStreamPlayer
var _notifications: DispatchNotifications
var _taskbar_apps: Array[String] = []
var _offline_notified: Dictionary[int, bool] = {}
var _delivery_notified: Dictionary[int, bool] = {}
var _last_notice_channel := 0
var _guide: DispatchGuide
var _boss_history_open := false
var _call_panel: PanelContainer
var _call_body: VBoxContainer
var _call_actions: HFlowContainer
var _call_transcript: VBoxContainer
var _intercom_status: Label
var _intercom_number: Label
var _intercom_contents: Label
var _ask_number: Button
var _ask_contents: Button
var _dismiss_courier: Button
var _safe_rect: Rect2
var _office_view: OfficeDoorView
var _room_activity: ShiftActivity
var _room_view: DispatchRoomView
var _scare: AttackerScare
var _night_start: Dictionary
var _restore_call_after_room := false


func _ready() -> void:
	var restoring := not loaded_shift.is_empty()
	if restoring:
		session.restore(loaded_shift.session)
		surveillance.restore(loaded_shift.cameras)
	theme = TerminalUI.make_theme()
	clip_contents = true
	_notifications = DispatchNotifications.new()
	add_child(_notifications)
	_notifications.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	apps.notifications = _notifications
	session.ringing_reminded.connect(_show_call)
	var black := ColorRect.new()
	black.color = Color("#050908")
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	screen_content = Control.new()
	add_child(screen_content)
	screen_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_wallpaper()
	base = Control.new()
	screen_content.add_child(base)
	_build_launcher()
	_build_window()
	_build_taskbar()
	_build_door_alarm()
	_build_system_menu()
	_build_audio()
	_build_call_panel()
	# GUI hit testing follows the sibling order, independently of z_index.
	move_child(_notifications, -1)
	move_child(_call_panel, -1)
	clock_timer = Timer.new()
	clock_timer.wait_time = GAME_MINUTE_SECONDS
	add_child(clock_timer)
	clock_timer.timeout.connect(session.advance_minutes.bind(1))
	clock_timer.start()
	if shop_account == null:
		shop_account = ShopAccount.new()
		if restoring:
			shop_account.restore(loaded_shift.shop)
		else:
			shop_account.start_shift()
	personal_inbox = PersonalInbox.new()
	personal_inbox.session = session
	apps.personal_inbox = personal_inbox
	add_child(personal_inbox)
	if restoring:
		personal_inbox.restore(loaded_shift.personal)
	else:
		personal_inbox.begin_shift(maxi(1, shop_account.shift), personal_carryover)
	personal_inbox.changed.connect(func() -> void:
		if active_app == "Dispatch":
			_refresh_page()
	)
	personal_inbox.message_received.connect(_receive_personal_message)
	personal_inbox.thread_deleted.connect(_play_cue.bind("computer_power_off"))
	personal_inbox.reboot_requested.connect(_reboot_terminal)
	if play_night_one:
		_guide = DispatchGuide.new()
		add_child(_guide)
		_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if shop_account.shift >= 2:
			var second: NightTwo
			match shop_account.shift:
				3: second = NightThree.new()
				4: second = NightFour.new()
				_: second = NightTwo.new()
			second.johnny_angry = johnny_angry
			second.power_changed.connect(_on_power_changed)
			second.lock_load_changed.connect(_update_line_status)
			second.visitor_changed.connect(_on_visitor_changed)
			if second is NightThree:
				(second as NightThree).office_knocked.connect(_on_office_knocked)
			if second is NightFour:
				(second as NightFour).final_message_due.connect(personal_inbox.offer_final_blue_cat_message)
				(second as NightFour).intercom_changed.connect(_refresh_intercom)
			night = second
			session.date = "01/%02d/1999" % (16 + shop_account.shift)
			_build_power_panel()
		else:
			night = NightOne.new()
			night.debrief_blocked = func() -> bool:
				return _reboot_recovery or personal_inbox.reboot_pending()
		night.carried_cases = carried_cases
		night.automatic_story = developer_settings.get("automatic", true)
		night.session = session
		night.shop = shop_account
		night.surveillance = surveillance
		night.clock = clock_timer
		night.can_show_vision = _can_show_fatigue_vision
		apps.night = night
		add_child(night)
		if restoring:
			night.restore(loaded_shift.night)
		night.presentation_changed.connect(_refresh_night)
		night.doze.connect(_doze)
		night.misperception.connect(_play_misperception)
		night.supply_warning.connect(_post_supply_warning)
		night.supply_used.connect(_play_supply_sound)
		if night is NightTwo:
			night.personal_message_due.connect(personal_inbox.offer_crash_photo)
		else:
			night.personal_message_due.connect(personal_inbox.offer)
		session.changed.connect(_refresh_night)
		shop_account.changed.connect(_refresh_night)
	if night != null:
		var saved_start: Dictionary = loaded_shift.get("night_start", {})
		if saved_start.get("shop", {}).get("shift", 0) == shop_account.shift:
			_night_start = saved_start.duplicate(true)
		else:
			_night_start = {
				"shop": shop_account.snapshot(), "carried_cases": night.carried_cases.duplicate(true),
				"johnny_angry": (night as NightTwo).johnny_angry if night is NightTwo else false,
				"personal": personal_carryover.duplicate(true),
			}
			_night_start.shop.paid_shift = mini(_night_start.shop.paid_shift, shop_account.shift - 1)
	session.clock_changed.connect(_update_clock)
	session.clock_changed.connect(_update_shop)
	session.changed.connect(_refresh_page)
	session.shift_ended.connect(_show_handoff)
	_notifications.bind_calls(session.connect_call, session.decline_call)
	_notifications.updated.connect(_update_notification_tasks)
	_notifications.opened.connect(_open_notification)
	_notifications.chime.connect(_notice_audio.play)
	if _guide != null:
		_notifications.center_visibility_changed.connect(_refresh_guide)
	session.notice.connect(_post_notification)
	session.case_closed.connect(_clear_case_notification)
	session.call_changed.connect(_call_changed)
	session.phone_line_received.connect(_play_phone_voice)
	apps.open_application.connect(open_app)
	apps.request_modal.connect(_open_dialog)
	apps.rendered.connect(_connect_page_audio)
	if night != null:
		apps.rendered.connect(func(_page: Control) -> void: _refresh_night.call_deferred())
	apps.channel_opened.connect(_notifications.mark_read)
	var replies := DispatchReplies.new()
	replies.session = session
	replies.night = night
	apps.replies = replies
	add_child(replies)
	replies.bind()
	replies.crew_question_unlocked.connect(func(crew_id: String) -> void:
		if active_app == "Crews" and apps.selected_crew == crew_id:
			_refresh_page()
	)
	surveillance.door_actuated.connect(_on_door_actuated)
	surveillance.changed.connect(_notify_camera_faults)
	shop_account.changed.connect(_notify_deliveries)
	resized.connect(refresh_screen_layout)
	refresh_screen_layout()
	_update_clock()
	if restoring:
		_restore_desktop(loaded_shift.desktop)
	else:
		_activate_app("")
	if night != null:
		night.begin()
		if night is NightTwo:
			_power_was_out = (night as NightTwo).outage
			_refresh_power()
		_refresh_night()
	if night is NightThree and night.automatic_story:
		session.clock_changed.connect(personal_inbox.update_blue_cat)
	if _developer_available():
		_developer_lab = DeveloperLab.new()
		_developer_lab.desktop = self
		add_child(_developer_lab)
	if restoring:
		_call_changed()
		replies.restore(loaded_shift.replies)
		for index in range(SurveillanceSystem.CHANNELS.size()):
			if loaded_shift.cameras.signals[index] == SurveillanceSystem.SignalState.RESTARTING:
				_restart_camera(index)
		loaded_shift = {}
	if saving_enabled:
		_bind_autosave()
		if not restoring:
			save_automatically()


func refresh_screen_layout() -> void:
	_safe_rect = MOBILE_LAYOUT.safe_rect(size, get_window())
	screen_content.pivot_offset = size * 0.5
	base.position = _safe_rect.position
	base.size = _safe_rect.size
	_fit_to_safe_rect(_notifications)
	TerminalUI.place(window, DESKTOP_MARGIN, DESKTOP_MARGIN, base.size.x - 2 * DESKTOP_MARGIN,
		_taskbar_top() - DESKTOP_MARGIN - 6)
	var old_width := _taskbar_slots_width
	_layout_taskbar()
	if not is_equal_approx(old_width, _taskbar_slots_width):
		_refresh_taskbar()
	_position_system_menu()
	if is_instance_valid(_power_panel):
		_power_panel.position.x = (base.size.x - _power_panel.size.x) * 0.5
	if is_instance_valid(_modal_center):
		_fit_to_safe_rect(_modal_center)
	if modal_kind == "developer":
		_developer_lab.fit(_safe_rect.size)
	if is_instance_valid(_office_view):
		_office_view.usable_rect = _safe_rect
	if is_instance_valid(_room_activity):
		_room_activity.usable_rect = _safe_rect
	if is_instance_valid(_room_view):
		_room_view.usable_rect = _safe_rect
	_fit_call_panel()
	_layout_door_alarm()
	if _guide != null:
		_guide.usable_rect = _safe_rect
		_refresh_guide.call_deferred()


func _fit_to_safe_rect(control: Control) -> void:
	control.offset_left = _safe_rect.position.x
	control.offset_top = _safe_rect.position.y
	control.offset_right = _safe_rect.end.x - size.x
	control.offset_bottom = _safe_rect.end.y - size.y


func _restore_desktop(data: Dictionary) -> void:
	opened.assign(data.opened.filter(func(app: Variant) -> bool: return APP_ICONS.has(app)))
	visible_apps.assign(data.visible_apps.filter(func(app: Variant) -> bool: return APP_ICONS.has(app)))
	apps.selected_case = data.selected_case
	apps.transcript_case = data.transcript_case
	apps.showing_personal = data.showing_personal
	apps.selected_crew = data.selected_crew
	_notifications.restore(data.unread, data.get("notification_previews", []))
	for record: Dictionary in session.cases:
		if record.status == "Closed":
			_clear_case_notification(record.id)
	_offline_notified.assign(data.offline_notified)
	_delivery_notified.assign(data.delivery_notified)
	if session.is_ended():
		_show_handoff(false)
	else:
		_activate_app(data.active_app if APP_ICONS.has(data.active_app) else "")


func restart_checkpoint() -> Dictionary:
	return _night_start.duplicate(true)


func _save_data() -> Dictionary:
	return {
		"night_start": _night_start.duplicate(true),
		"session": session.snapshot(), "shop": shop_account.snapshot(), "night": night.snapshot(),
		"personal": personal_inbox.snapshot(), "replies": apps.replies.snapshot(), "cameras": surveillance.snapshot(),
		"desktop": {
			"active_app": active_app, "opened": opened, "visible_apps": visible_apps,
			"unread": _notifications.unread, "offline_notified": _offline_notified,
			"notification_previews": _notifications.snapshot_previews(),
			"delivery_notified": _delivery_notified, "selected_case": apps.selected_case,
			"transcript_case": apps.transcript_case, "showing_personal": apps.showing_personal,
			"selected_crew": apps.selected_crew,
		},
	}


func _bind_autosave() -> void:
	_autosave_timer = Timer.new()
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = 0.6
	_autosave_timer.timeout.connect(save_automatically)
	add_child(_autosave_timer)
	session.changed.connect(_queue_autosave)
	session.call_changed.connect(_queue_autosave)
	shop_account.changed.connect(_queue_autosave)
	surveillance.changed.connect(_queue_autosave)
	personal_inbox.changed.connect(_queue_autosave)
	session.shift_ended.connect(save_automatically)
	session.clock_changed.connect(func() -> void:
		if session.minute % 5 == 0:
			_queue_autosave()
	)


func _queue_autosave() -> void:
	if not shutting_down and is_instance_valid(_autosave_timer) and _autosave_timer.is_stopped():
		_autosave_timer.start()


func save_automatically() -> void:
	if not saving_enabled or night == null:
		return
	if is_instance_valid(_autosave_timer):
		_autosave_timer.stop()
	var error := ShiftSaves.write(ShiftSaves.AUTO, _save_data())
	if error != OK:
		push_warning("Не удалось создать автосохранение: " + error_string(error))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_instance_valid(_scare):
		return
	if shutting_down or (rebooting and modal_kind not in ROOM_VIEWS) or _microsleep:
		get_viewport().set_input_as_handled()
		return
	if not rebooting and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6 \
			and _developer_available():
		if modal_kind == "developer":
			_close_dialog()
		else:
			_open_dialog("developer", {})
		get_viewport().set_input_as_handled()
		return
	if active_app == "Cameras" and not is_instance_valid(modal) and not main_popup.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var index := int(event.keycode) - int(KEY_1)
			if index >= 0 and index < SurveillanceSystem.CHANNELS.size():
				surveillance.select(index)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("ui_cancel") and _dismiss_overlay():
		get_viewport().set_input_as_handled()


func _dismiss_overlay() -> bool:
	if _notifications.center_is_open():
		_notifications.close_center(true)
	elif modal_kind in ROOM_VIEWS:
		if modal_kind == "room":
			_return_from_room()
		elif modal_kind == "break_room":
			_room_activity.go_back()
		else:
			_move_in_room("room")
	elif is_instance_valid(modal):
		_close_dialog()
	elif main_popup.visible:
		_toggle_main()
	elif _call_panel.visible:
		_hide_call()
	else:
		return false
	return true


func android_back() -> void:
	if is_instance_valid(_scare) or shutting_down or _microsleep:
		return
	if rebooting and modal_kind not in ROOM_VIEWS:
		return
	if _dismiss_overlay():
		return
	if not active_app.is_empty() and not session.is_ended():
		_show_workspace()
	else:
		_open_dialog("title", {})


func open_app(app_name: String) -> void:
	if not APP_ICONS.has(app_name) or shutting_down:
		return
	main_popup.hide()
	if app_name not in opened:
		opened.append(app_name)
	visible_apps.erase(app_name)
	visible_apps.append(app_name)
	_activate_app(app_name)


func minimize_app() -> void:
	visible_apps.erase(active_app)
	_activate_app(visible_apps.back() if not visible_apps.is_empty() else "")


func close_app() -> void:
	opened.erase(active_app)
	minimize_app()


func _activate_app(app_name: String) -> void:
	_notifications.close_center()
	active_app = app_name
	window.visible = not active_app.is_empty()
	launcher.visible = not window.visible
	_notifications.dock_button(_title_notifications if window.visible else null)
	if window.visible:
		window_title.text = tr(active_app)
		window_icon.texture = TerminalUI.icon(APP_ICONS[active_app])
	_refresh_page()
	match app_name:
		"Dispatch":
			if apps.showing_personal:
				_notifications.mark_read("Dispatch", PersonalInbox.TARGET)
			elif not apps.selected_case.is_empty() and apps.transcript_case != apps.selected_case:
				_notifications.mark_read("Dispatch", "case/" + apps.selected_case)
		"Crews":
			_notifications.mark_read("Crews", apps.selected_crew)
		"Police Line":
			_notifications.mark_read("Police Line")
		"Cameras":
			_notifications.mark_read("Cameras", "channel/" + str(surveillance.selected))
		"Shop":
			_notifications.mark_read("Shop")
	_refresh_taskbar(true)
	if night != null:
		_refresh_night()


func _refresh_page() -> void:
	if active_app != "Cameras" and is_instance_valid(camera_view):
		page.remove_child(camera_view)
		camera_view.queue_free()
		camera_view = null
	if active_app != "Shop" and is_instance_valid(shop_view):
		shop_tab = shop_view.tab
		shop_selected_order = shop_view.selected_order
		page.remove_child(shop_view)
		shop_view.queue_free()
		shop_view = null
	match active_app:
		"Cameras":
			if not is_instance_valid(camera_view):
				TerminalUI.clear(page)
				camera_view = CameraMonitor.new()
				camera_view.system = surveillance
				camera_view.session = session
				camera_view.shop_account = shop_account
				camera_view.preview_upgrade = _developer_camera_preview
				if night is NightTwo:
					camera_view.night_two = night as NightTwo
				camera_view.restart_requested.connect(_restart_camera)
				camera_view.order_received.connect(_on_order_received)
				camera_view.intercom_requested.connect(_open_dialog.bind("delivery_intercom", {}))
				page.add_child(camera_view)
				for index in range(camera_view.tabs.size()):
					_notifications.add_badge(camera_view.tabs[index], "Cameras", "channel/" + str(index))
				_connect_page_audio(camera_view)
		"Shop":
			if not is_instance_valid(shop_view):
				TerminalUI.clear(page)
				shop_view = ShopWindow.new()
				shop_view.account = shop_account
				shop_view.session = session
				shop_view.tab = shop_tab
				shop_view.selected_order = shop_selected_order
				shop_view.selected_product = "camera" if shop_tab == "equipment" else "coffee"
				if shop_tab == "equipment":
					shop_view.target = "camera_01"
				shop_view.checkout_requested.connect(_open_dialog.bind("shop_checkout", {}))
				shop_view.cameras_requested.connect(_open_delivery_camera)
				shop_view.rendered.connect(_connect_page_audio.bind(shop_view))
				if night != null:
					shop_view.rendered.connect(_refresh_night, CONNECT_DEFERRED)
				page.add_child(shop_view)
		"":
			pass
		_:
			apps.render(active_app, page)
	if _guide != null:
		_refresh_guide.call_deferred()


func _update_shop() -> void:
	var third := night as NightThree
	if not session.is_ended() and (third == null or not third.arrival_blocked()):
		shop_account.update_deliveries(session.minute, night is NightFour)
	if modal_kind == "shop_checkout" and is_instance_valid(shop_confirm):
		var problem := shop_account.checkout_problem(session.minute)
		shop_confirm.disabled = not problem.is_empty()
		shop_confirmation_error.text = problem


func _open_delivery_camera() -> void:
	surveillance.select(0)
	open_app("Cameras")


func _on_order_received() -> void:
	_notifications.mark_read("Cameras", "channel/0")
	_play_cue("report_confirmed")


func _notification_tasks() -> Array[String]:
	var tasks := opened.duplicate()
	for app in _notifications.unread:
		if APP_ICONS.has(app) and app not in tasks:
			tasks.append(app)
	return tasks


func _update_notification_tasks() -> void:
	if _notification_tasks() != _taskbar_apps:
		_refresh_taskbar()
		if _guide != null:
			_refresh_guide.call_deferred()


func _post_notification(app: String, target: String, title: String, detail: String) -> void:
	if app == "Dispatch" and target.begins_with("case/") \
			and session.case_by_id(target.trim_prefix("case/")).get("status") == "Closed":
		return
	var reading := false
	if active_app == app and not is_instance_valid(modal) and not main_popup.visible:
		match app:
			"Dispatch":
				reading = not apps.showing_personal and target == "case/" + apps.selected_case \
					and apps.transcript_case != apps.selected_case and _at_end(target)
			"Crews":
				reading = target == apps.selected_crew and _at_end("crew/" + target)
			"Police Line":
				reading = _at_end("police")
			"Cameras":
				reading = target == "channel/" + str(surveillance.selected) and title != "Шаги в коридоре"
	var preview := detail if detail not in [":cry:", ":sad:", ":smile:"] else "Отправлен смайлик"
	_notifications.post(app, target, title, preview, reading)


func _clear_case_notification(case_id: String) -> void:
	_notifications.mark_read("Dispatch", "case/" + case_id)


func _at_end(channel: String) -> bool:
	return apps.message_positions.get(channel, {}).get("at_end", true)


func _open_notification(app: String, target: String) -> void:
	if is_instance_valid(_scare) or shutting_down or rebooting:
		return
	if is_instance_valid(modal):
		if modal_kind != "call" and modal_kind not in SIDE_ACTIVITIES:
			return
		_close_dialog(false)
	match app:
		"Dispatch":
			if target == PersonalInbox.TARGET:
				apps.show_personal()
			else:
				apps.show_case(target.trim_prefix("case/"), false)
		"Запасы":
			_notifications.mark_read(app, target)
			_open_dialog("room", {})
			return
		"Crews":
			apps.selected_crew = target
		"Cameras":
			surveillance.select(int(target.trim_prefix("channel/")))
	open_app(app)
	_notifications.mark_read(app, target)


func _receive_personal_message() -> void:
	var reading := active_app == "Dispatch" and apps.showing_personal and not is_instance_valid(modal) \
		and not main_popup.visible
	_notifications.post("Dispatch", PersonalInbox.TARGET, "Личное сообщение", personal_inbox.contact_name(), reading)
	if personal_inbox.is_blue_cat() and personal_inbox.messages.size() > 1:
		return
	_horror_ambience.stream = PERSONAL_AMBIENCE
	_horror_ambience.play()


func _post_supply_warning(need: String, title: String, detail: String) -> void:
	_notifications.post("Запасы", need, title, detail, modal_kind == "break_room")


func _build_power_panel() -> void:
	_power_tint = ColorRect.new()
	_power_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_tint.color = Color(0.55, 0.03, 0.01, 0.12)
	_power_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_power_tint.hide()
	add_child(_power_tint)
	move_child(_power_tint, _notifications.get_index())
	_power_panel = TerminalUI.panel(base, "dialog", 5, 8)
	TerminalUI.place(_power_panel, size.x * 0.5 - 158.0, 36, 316, 90)
	_power_panel.hide()
	var lines := TerminalUI.column(_power_panel, 4)
	_power_text = TerminalUI.wrapped(lines, "")
	_power_text.add_theme_color_override("font_color", TerminalUI.RED)


func _move_in_room(destination: String) -> void:
	if modal_kind not in ROOM_VIEWS or destination not in ROOM_VIEWS or destination == modal_kind or session.is_ended():
		return
	var previous := modal_kind
	_clear_room_view()
	modal_kind = destination
	_show_room_view(previous)
	if _guide != null:
		_refresh_guide.call_deferred()


func _show_room_view(previous: String = "") -> void:
	_fatigue_vision.leave_monitor()
	_activity_cue("steps")
	match modal_kind:
		"office_door":
			_build_office_view()
		"generator", "break_room":
			_build_shift_activity(modal_kind)
			if modal_kind == "break_room":
				_notifications.mark_read("Запасы")
		"room", "desk":
			_room_view = DispatchRoomView.new()
			_room_view.overhead = modal_kind == "desk"
			_room_view.session = session
			_room_view.shift_clock = clock_timer
			_room_view.shop = shop_account
			_room_view.surveillance = surveillance
			_room_view.usable_rect = _safe_rect
			_room_view.focus_destination = previous if previous in ROOM_VIEWS else "pc"
			_room_view.travel_requested.connect(_move_in_room)
			_room_view.sit_requested.connect(_return_from_room)
			modal.add_child(_room_view)
			_room_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_refresh_room_status()
	_update_door_alarm()


func _clear_room_view() -> void:
	if modal_kind == "office_door":
		surveillance.release_office_latch()
	_activity_audio.stop()
	for view: Node in modal.get_children():
		modal.remove_child(view)
		view.queue_free()
	_room_view = null
	_room_activity = null
	_office_view = null


func _refresh_room_status() -> void:
	if not is_instance_valid(_room_view):
		return
	var second := night as NightTwo
	var third := night as NightThree
	var outage := second != null and second.outage
	_room_view.update_room_status(outage, outage and second.recovery_at == -1,
		third != null and third.intruder_in_corridor(),
		third != null and third.silhouette == NightThree.Silhouette.WAITING,
		session.call.get("status", "") == "Ringing",
		second.generator_load() if second != null and not outage else 0)


func _build_shift_activity(kind: String) -> void:
	_room_activity = ShiftActivity.new()
	_room_activity.night = night
	_room_activity.generator = kind == "generator"
	_room_activity.generator_practice = _room_activity.generator and _generator_practice_active()
	_room_activity.usable_rect = _safe_rect
	_room_activity.cue.connect(_activity_cue)
	_room_activity.motion_changed.connect(_activity_motion.bind(kind))
	_room_activity.completed.connect(_complete_generator_activity)
	_room_activity.practice_advanced.connect(_refresh_guide)
	_room_activity.return_requested.connect(_move_in_room.bind("room"))
	modal.add_child(_room_activity)
	_room_activity.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _complete_generator_activity() -> void:
	var second := night as NightTwo
	if modal_kind != "generator" or session.is_ended() or second == null:
		return
	if _room_activity.generator_practice and _generator_practice_active():
		_room_activity.finish_practice()
		night.next_demo_step()
	elif second.outage and second.recovery_at == -1:
		second.restart_generator()


func _generator_practice_active() -> bool:
	if not night is NightTwo or (night as NightTwo).outage:
		return false
	var chapter := night.brief_demo()
	return not chapter.is_empty() and chapter.steps[night.demo_step].get("action") == "practice_generator"


func _return_from_room() -> void:
	_close_dialog()
	_activity_cue("steps")


func _build_office_view() -> void:
	_office_view = OfficeDoorView.new()
	_office_view.system = surveillance
	_office_view.night = night as NightTwo
	_office_view.usable_rect = _safe_rect
	_office_view.cue.connect(_activity_cue)
	_office_view.return_requested.connect(_move_in_room.bind("room"))
	if _office_view.night != null:
		_office_view.patrol_requested.connect(_office_view.night.request_sleeper_police)
	modal.add_child(_office_view)
	_office_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fatigue_vision.door_presence_changed.connect(_office_view.set_phantom_visible)
	_office_view.set_phantom_visible(_fatigue_vision.door_present)


func _activity_cue(id: String) -> void:
	match id:
		"steps":
			_activity_audio.stream = OFFICE_STEPS
			_activity_audio.play()
		"breath":
			_activity_audio.stream = _cue("operator_breath_a")
			_activity_audio.play()
		"latch":
			_play_cue("light_switch_on")
		"spill":
			effects.stream = preload("res://assets/audio/activity/coffee_spill.wav")
			effects.play()
		"relay_tick":
			effects.stream = preload("res://assets/audio/sfx/relay_tick.wav")
			effects.play()


func _activity_motion(active: bool, kind: String) -> void:
	if not active:
		_activity_audio.stop()
		return
	var filename := "generator_crank" if kind == "generator" else "coffee_stream"
	var clip := load("res://assets/audio/activity/" + filename + ".wav").duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate) - 1
	_activity_audio.stream = clip
	_activity_audio.play()


func _refresh_power() -> void:
	var second := night as NightTwo
	var emergency := second.outage and not session.is_ended()
	_power_tint.visible = emergency
	_power_panel.visible = emergency and active_app.is_empty()
	_ceiling_light.stream_paused = emergency
	_power_text.text = "АВАРИЙНЫЙ РЕЖИМ · Линия недоступна" if session.dispatch_suspended else "РЕЗЕРВНОЕ ПИТАНИЕ · Линия доступна"
	var powered := second.powered_by_reserve()
	if not powered.is_empty():
		_power_text.text += "\nНа резерве · " + powered
	if emergency:
		var cause: String = second.scene_events.get("outage_cause", "")
		match cause:
			"generator": _power_text.text += "\nГенератор потерял стабильность."
			"queue": _power_text.text += "\nЛинию перегрузили заявки без исполнителя."
			"lock": _power_text.text += "\nСработала защита электрозамка."
		_power_text.text += "\nГенератор запускается…" if second.recovery_at != -1 else "\nГенератор внизу. Встань из-за стола."


func _on_power_changed() -> void:
	_refresh_power()
	_update_line_status()
	var outage := (night as NightTwo).outage
	if outage != _power_was_out:
		_power_was_out = outage
		if outage:
			_fatigue_vision.stop()
			if not modal_kind in ROOM_VIEWS:
				_close_dialog(false)
			_hide_call()
			_play_cue("computer_power_off")
			_activate_app("")
		else:
			_play_cue("light_switch_on")
	_refresh_room_status()
	if saving_enabled:
		_queue_autosave()


func _on_visitor_changed(channel: int, present: bool) -> void:
	if present:
		_fatigue_vision.stop()
	if channel == 0 and present:
		if night is NightThree or not is_instance_valid(camera_view) or surveillance.selected != 0:
			_play_cue("courier_knock_distant")
	elif channel == 1 and present and night is NightThree and (night as NightThree).intruder_in_corridor():
		_office_knock.volume_db = -5.0
		_office_knock.play()
	elif channel == 0:
		_play_cue("crt_static_burst")
	_update_door_alarm()


func _build_door_alarm() -> void:
	_door_alarm = PanelContainer.new()
	_door_alarm.z_index = 22
	_door_alarm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door_alarm.minimum_size_changed.connect(_layout_door_alarm, CONNECT_DEFERRED)
	_title_notifications.item_rect_changed.connect(_layout_door_alarm, CONNECT_DEFERRED)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#331a17")
	plate.border_color = TerminalUI.RED
	plate.set_border_width_all(1)
	plate.border_width_left = 3
	for side in [SIDE_TOP, SIDE_LEFT, SIDE_BOTTOM, SIDE_RIGHT]:
		plate.set_content_margin(side, 7)
	_door_alarm.add_theme_stylebox_override("panel", plate)
	add_child(_door_alarm)
	var contents := TerminalUI.column(_door_alarm, 3)
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door_alarm_title = TerminalUI.wrapped(contents, "ЛОМЯТСЯ В ДВЕРЬ ДИСПЕТЧЕРСКОЙ", 15, true)
	_door_alarm_hint = TerminalUI.wrapped(contents, "", 13)
	_door_alarm_progress = ProgressBar.new()
	_door_alarm_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door_alarm_progress.show_percentage = false
	_door_alarm_progress.custom_minimum_size.y = 5
	_door_alarm_progress.max_value = NightThree.OFFICE_MINUTES
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#56352c")
	_door_alarm_fill = StyleBoxFlat.new()
	_door_alarm_progress.add_theme_stylebox_override("background", track)
	_door_alarm_progress.add_theme_stylebox_override("fill", _door_alarm_fill)
	contents.add_child(_door_alarm_progress)
	_door_alarm.hide()


func _update_door_alarm() -> void:
	var third := night as NightThree
	_door_alarm.visible = third != null and third.intruder_in_corridor() and not shutting_down
	if not _door_alarm.visible:
		return
	var door := surveillance.door_state(1)
	var locked := door == SurveillanceSystem.Door.LOCKED
	var accent := TerminalUI.AMBER if locked else TerminalUI.RED
	_door_alarm_title.add_theme_color_override("font_color", accent)
	_door_alarm_fill.bg_color = accent
	if locked:
		_door_alarm_hint.text = "Дверь заперта. Держи её закрытой."
	elif modal_kind == "office_door":
		_door_alarm_hint.text = "Закрой дверь и удерживай засов." if door == SurveillanceSystem.Door.OPEN else "Удерживай засов изнутри."
	elif modal_kind in ROOM_VIEWS:
		_door_alarm_hint.text = "Подойди к двери и удерживай засов изнутри."
	elif surveillance.can_control_door(1) and surveillance.can_engage_lock(1):
		var action := "Закрой и запри" if door == SurveillanceSystem.Door.OPEN else "Запри"
		_door_alarm_hint.text = "%s дверь на камере 02 или удерживай засов изнутри." % action
	elif door == SurveillanceSystem.Door.OPEN:
		_door_alarm_hint.text = "Подойди к двери, закрой её и удерживай засов."
	else:
		_door_alarm_hint.text = "Подойди к двери и удерживай засов изнутри."
	_door_alarm_progress.value = third.office_until - session.minute
	_layout_door_alarm()


func _layout_door_alarm() -> void:
	if not _door_alarm.visible or _safe_rect.size.x <= 24.0:
		return
	var left := _safe_rect.position.x + 12.0
	var right := _safe_rect.end.x - 12.0
	var top := _safe_rect.position.y + 10.0
	if window.visible and modal_kind not in ROOM_VIEWS:
		var title_end := window_title.global_position.x - global_position.x + window_title.get_minimum_size().x + 8.0
		var notifications_start := _title_notifications.global_position.x - global_position.x - 8.0
		if notifications_start - title_end >= 284.0:
			left = maxf(left, title_end)
			right = minf(right, notifications_start)
		else:
			top = _safe_rect.position.y + CALL_TOP
	var width := minf(414.0, right - left)
	var x := clampf(_safe_rect.get_center().x - width * 0.5, left, right - width)
	var height := _door_alarm.get_combined_minimum_size().y
	TerminalUI.place(_door_alarm, x, top, width, height)


func _on_office_knocked() -> void:
	_fatigue_vision.stop()
	_office_knock.volume_db = -10.0
	_office_knock.play()
	_queue_autosave()


func _notify_camera_faults() -> void:
	if night is NightTwo and (night as NightTwo).outage:
		return
	if _last_notice_channel != surveillance.selected:
		_last_notice_channel = surveillance.selected
		if active_app == "Cameras":
			_notifications.mark_read("Cameras", "channel/" + str(_last_notice_channel))
	for index in range(SurveillanceSystem.CHANNELS.size()):
		var state := surveillance.signal_state(index)
		if state == SurveillanceSystem.SignalState.OFFLINE and not _offline_notified.has(index):
			_offline_notified[index] = true
			_post_notification("Cameras", "channel/" + str(index), "Камера %02d без сигнала" % (index + 1),
				"Открой канал и перезагрузи камеру.")
		elif state == SurveillanceSystem.SignalState.ONLINE:
			_offline_notified.erase(index)


func _notify_deliveries() -> void:
	if night is NightFour:
		return
	var courier_arrived := false
	for order in shop_account.orders:
		var number: int = order.number
		if order.status == "arrived" and not _delivery_notified.has(number):
			_delivery_notified[number] = true
			courier_arrived = true
			if night is NightThree:
				_post_notification("Cameras", "channel/0", NightThree.ENTRANCE_KNOCK, NightThree.ENTRANCE_VISITOR)
			else:
				_post_notification("Cameras", "channel/0", shop_account.order_caption(number) + " у входа", "Курьер ждёт у наружной двери.")
	if courier_arrived:
		_courier_knock.play()


func _restart_camera(index: int) -> void:
	if night is NightTwo and not (night as NightTwo).can_restart_camera():
		return
	var generation := surveillance.begin_restart(index)
	if generation < 0:
		return
	_play_cue("crt_static_burst")
	await get_tree().create_timer(1.85).timeout
	if not shutting_down:
		surveillance.finish_restart(index, generation, true)


func _on_door_actuated(_door: StringName, _state: SurveillanceSystem.Door) -> void:
	effects.stream = preload("res://assets/audio/sfx/relay_tick.wav")
	effects.play()


func _build_wallpaper() -> void:
	if not WALLPAPERS.has(wallpaper_id):
		wallpaper_id = DEFAULT_WALLPAPER
	wallpaper = TextureRect.new()
	wallpaper.texture = _wallpaper_texture(wallpaper_id)
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_content.add_child(wallpaper)
	wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _wallpaper_texture(id: String) -> Texture2D:
	var filename: String = WALLPAPERS[id][1]
	if not filename.is_empty():
		return load(WALLPAPER_DIR + filename) as Texture2D
	var field := AtlasTexture.new()
	field.atlas = TerminalUI.image("desktop_field")
	field.region = Rect2(20, 20, 760, 560)
	field.filter_clip = true
	return field


func _build_launcher() -> void:
	var service_logo := TextureRect.new()
	service_logo.texture = FALLSBORO_SERVICE_LOGO
	service_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	service_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	service_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(service_logo)
	TerminalUI.place(service_logo, 22, 22, 88, 59)
	var heading := TerminalUI.label(base, tr("FALLSBORO"), 24, true)
	TerminalUI.place(heading, 114, 24, 310, 33)
	var caption := TerminalUI.label(base, tr("Municipal Emergency Services"), 15)
	caption.modulate = TerminalUI.SOFT
	TerminalUI.place(caption, 115, 57, 400, 25)
	launcher = TerminalUI.column(base, 15)
	TerminalUI.place(launcher, 34, 108, 218, 325)
	for app: String in APP_ICONS:
		if app == "End of Shift":
			continue
		var shortcut := _button(launcher, tr(app), open_app.bind(app), "", APP_ICONS[app], 49, 24)
		shortcut.alignment = HORIZONTAL_ALIGNMENT_LEFT
		shortcut.add_theme_font_override("font", TerminalUI.BOLD)
		_notifications.add_badge(shortcut, app)


func _build_window() -> void:
	window = TerminalUI.panel(base, "window", 8, 6)
	window.clip_contents = true
	var layout := TerminalUI.column(window, 5)
	var title_bar := TerminalUI.panel(layout, "titlebar", 6, 3)
	title_bar.add_theme_stylebox_override("panel", TerminalUI.window_chrome())
	var title_content := TerminalUI.row(title_bar, 5)
	window_icon = TextureRect.new()
	window_icon.custom_minimum_size = Vector2(19, 19)
	window_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	title_content.add_child(window_icon)
	window_title = TerminalUI.label(title_content, "", 17, true)
	window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	window_title.add_theme_color_override("font_color", Color("#e4f0f2"))
	_title_notifications = TerminalUI.row(title_content)
	var minimize := _button(title_content, "", minimize_app, "MinimizeButton", "minimize", 34, 24)
	minimize.custom_minimum_size.x = 36
	minimize.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimize.tooltip_text = tr("Minimize")
	var close := _button(title_content, "", close_app, "CloseButton", "close", 34, 24)
	close.custom_minimum_size.x = 36
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.tooltip_text = tr("Close window")
	if play_night_one:
		_night_tip = TerminalUI.panel(layout, "section_header", 6, 4)
		var tip_row := TerminalUI.row(_night_tip, 8)
		_night_tip_text = TerminalUI.wrapped(tip_row, "", 13)
		_night_tip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_night_tip_text.add_theme_color_override("font_color", TerminalUI.AMBER)
		_continue_brief = _button(tip_row, "Дальше", _continue_demo)
		TerminalUI.emphasis(_continue_brief)
		_skip_brief = _button(tip_row, "Пропустить обучение", _finish_briefing)
		_night_tip.hide()
	page = MarginContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.clip_contents = true
	layout.add_child(page)
	var footer := TerminalUI.row(TerminalUI.panel(layout, "status_bar", 5, 3))
	var service := TerminalUI.label(footer, tr("Fallsboro Emergency Services"), 13)
	service.add_theme_font_override("font", TerminalUI.MONO)
	service.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_status = TerminalUI.label(footer, tr("LINE 1 READY"), 13)
	line_status.add_theme_font_override("font", TerminalUI.MONO)


func _taskbar_top() -> float:
	return base.size.y - DESKTOP_MARGIN - TASKBAR_HEIGHT


func _build_taskbar() -> void:
	_taskbar = TerminalUI.panel(base, "taskbar", 8, 0)
	_taskbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_button = _button(base, tr("Main"), _toggle_main, "TaskButton", "", TASKBAR_BUTTON_HEIGHT)
	main_button.icon = TERMINAL_OS_LOGO
	main_button.add_theme_constant_override("icon_max_width", 18)
	main_button.add_theme_constant_override("h_separation", 4)
	main_button.add_theme_font_override("font", TerminalUI.BOLD)
	_task_scroll = ScrollContainer.new()
	_task_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_task_scroll.follow_focus = true
	base.add_child(_task_scroll)
	task_buttons = TerminalUI.row(_task_scroll, 4)
	call_button = _button(base, "", _open_dialog.bind("call", {}), "TaskButton", "phone", TASKBAR_BUTTON_HEIGHT)
	call_button.tooltip_text = tr("Open call")
	call_button.hide()
	if play_night_one:
		_stand_button = _button(base, "Встать из-за стола", _open_dialog.bind("room", {}), "TaskButton", "", TASKBAR_BUTTON_HEIGHT)
		_stand_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_stand_button.tooltip_text = "Встать из-за стола и осмотреть каморку"
		_notifications.add_badge(_stand_button, "Запасы")
		_stand_button.set_meta("guide_target", "desktop/stand")
		_eyelids = ColorRect.new()
		_eyelids.color = Color(0.005, 0.008, 0.006, 0.0)
		_eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_eyelids.z_index = 21
		_eyelids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_eyelids)
		_fatigue_vision = FatigueVision.new()
		add_child(_fatigue_vision)
		_fatigue_vision.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clock_well = TerminalUI.panel(base, "clock_well", 6, 3)
	clock = TerminalUI.label(_clock_well, "", 13)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_theme_font_override("font", TerminalUI.MONO)


func _layout_taskbar() -> void:
	var top := _taskbar_top()
	var button_y := top + (TASKBAR_HEIGHT - TASKBAR_BUTTON_HEIGHT) * 0.5
	var clock_left := base.size.x - DESKTOP_MARGIN - 8.0 - CLOCK_WIDTH
	var call_left := clock_left - 34.0
	TerminalUI.place(_taskbar, DESKTOP_MARGIN, top, base.size.x - 2 * DESKTOP_MARGIN, TASKBAR_HEIGHT)
	TerminalUI.place(main_button, DESKTOP_MARGIN + 8, button_y, 92, TASKBAR_BUTTON_HEIGHT)
	TerminalUI.place(call_button, call_left, button_y, 29, TASKBAR_BUTTON_HEIGHT)
	TerminalUI.place(_clock_well, clock_left, button_y, CLOCK_WIDTH, 33)
	var task_left := main_button.position.x + main_button.size.x + 7.0
	var task_right := call_left - 4.0
	if play_night_one:
		var stand_left := call_left - STAND_BUTTON_WIDTH - 5.0
		TerminalUI.place(_stand_button, stand_left, button_y, STAND_BUTTON_WIDTH, TASKBAR_BUTTON_HEIGHT)
		task_right = stand_left - 3.0
	_taskbar_slots_width = task_right - task_left
	TerminalUI.place(_task_scroll, task_left, button_y, _taskbar_slots_width, _taskbar.position.y + TASKBAR_HEIGHT - button_y - 1.0)


func _build_system_menu() -> void:
	main_popup = TerminalUI.panel(base, "system_menu", 8, 6)
	var items := TerminalUI.column(main_popup, 3)
	_workspace_button = _button(items, "Рабочий стол", _show_workspace, "", "desktop", 29)
	_workspace_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_workspace_button.hide()
	var wallpaper_button := _button(items, tr("Wallpaper…"), _open_dialog.bind("wallpaper", {}), "", "wallpaper")
	wallpaper_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_snake_button = _button(items, "Змейка", _open_dialog.bind("snake", {}), "", "snake", 29)
	_snake_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_snake_button.visible = play_night_one
	handoff_button = _button(items, tr("End of Shift"), open_app.bind("End of Shift"), "", "check")
	handoff_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	handoff_button.hide()
	if _developer_available():
		var developer := _button(items, "Режим разработчика…", _open_dialog.bind("developer", {}), "", "developer")
		developer.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if saving_enabled:
		var save := _button(items, "Сохранить смену…", _open_dialog.bind("save_shift", {}), "", "log")
		save.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var title := _button(items, tr("Return to Title…"), _open_dialog.bind("title", {}), "", "home")
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var off := _button(items, tr("Shut Down…"), _open_dialog.bind("shutdown", {}), "", "power")
	off.alignment = HORIZONTAL_ALIGNMENT_LEFT
	main_popup.minimum_size_changed.connect(_position_system_menu, CONNECT_DEFERRED)
	_position_system_menu()
	main_popup.hide()


func _refresh_taskbar(focus_active: bool = false) -> void:
	TerminalUI.clear(task_buttons)
	_taskbar_apps = _notification_tasks()
	var focus: Control = main_button
	var available_width := _taskbar_slots_width - 4.0 * maxi(0, _taskbar_apps.size() - 1)
	var preferred_widths: Array[float] = []
	var total_width := 0.0
	for app in _taskbar_apps:
		var font := TerminalUI.BOLD if app == active_app else TerminalUI.SANS
		var label_width := font.get_string_size(tr(app), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var width := maxf(72, ceilf(label_width) + 20.0) + DispatchNotifications.BADGE_WIDTH
		if app == "Dispatch":
			width += DispatchNotifications.BADGE_WIDTH + DispatchNotifications.BADGE_GAP
		preferred_widths.append(width)
		total_width += width
	var compact := total_width > available_width
	for index in range(_taskbar_apps.size()):
		var app := _taskbar_apps[index]
		var caption := tr(app)
		var task := _button(task_buttons, "" if compact else caption, open_app.bind(app), "TaskButton",
			APP_ICONS[app] if compact else "", TASKBAR_BUTTON_HEIGHT)
		if app == "Dispatch":
			task.set_meta("guide_target", "dispatch")
		if compact:
			task.add_theme_constant_override("icon_max_width", 12)
			task.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		task.custom_minimum_size.x = (76.0 if app == "Dispatch" else 48.0) if compact else preferred_widths[index]
		task.tooltip_text = caption
		task.accessibility_name = caption
		_notifications.add_badge(task, app, "", true, compact)
		if app == active_app:
			TerminalUI.select(task, "task_button")
			focus = task
	if focus_active and not is_instance_valid(modal) and not rebooting and not is_instance_valid(_scare):
		focus.grab_focus()


func _show_workspace() -> void:
	main_popup.hide()
	_activate_app("")


func _position_system_menu() -> void:
	var height := main_popup.get_combined_minimum_size().y
	TerminalUI.place(main_popup, main_button.position.x, _taskbar_top() - height - 4.0, 216, height)


func _show_handoff(animate_failure: bool = true) -> void:
	if night != null and night.failed():
		_show_attacker((night as NightThree).attacker_outfit, animate_failure, false)
		return
	if night is NightTwo:
		_refresh_power()
	_close_dialog(false)
	_notifications.close_center()
	_stop_fatigue()
	handoff_button.show()
	_snake_button.hide()
	_position_system_menu()
	open_app("End of Shift")


func _show_attacker(outfit: String, animate: bool, preview: bool) -> void:
	if is_instance_valid(_scare):
		return
	_close_dialog(false)
	_notifications.close_center()
	_notifications.hide()
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var was_paused := clock_timer.paused
	var show_phone := _call_panel.visible
	_hide_call()
	clock_timer.paused = true
	if not preview:
		_stop_fatigue()
		stop_audio()
	_scare = AttackerScare.new()
	_scare.outfit = outfit
	_scare.animate = animate
	_scare.preview = preview
	_scare.retry_requested.connect(restart_night_requested.emit)
	_scare.title_requested.connect(_return_title)
	_scare.preview_closed.connect(func() -> void:
		remove_child(_scare)
		_scare.queue_free()
		_scare = null
		clock_timer.paused = was_paused
		base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_notifications.show()
		_open_dialog("developer", {})
		if show_phone:
			_show_call()
	)
	_scare.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scare)


func _update_clock() -> void:
	clock.text = "%s  %s" % [session.date, session.time_label()]
	_update_line_status()


func _update_line_status() -> void:
	var power := night as NightTwo
	if session.dispatch_suspended and not session.is_ended():
		line_status.text = "АВАРИЙНЫЙ РЕЖИМ"
		line_status.add_theme_color_override("font_color", TerminalUI.RED)
	elif not session.is_ended() and power != null and (power.is_lock_hot(0) or power.is_lock_hot(1)):
		line_status.text = "ПЕРЕГРЕВ ЗАМКА"
		line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif not session.is_ended() and power != null and not power.outage and power.generator_load() >= NightTwo.GENERATOR_RESET_THRESHOLD:
		line_status.text = "ГЕНЕРАТОР · %d%%" % power.generator_load()
		line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif not session.call.is_empty():
		line_status.text = tr("LINE IN USE")
		line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif session.is_ended():
		line_status.text = tr("SHIFT ENDED")
		line_status.add_theme_color_override("font_color", TerminalUI.SOFT)
	else:
		line_status.text = tr("LINE 1 READY")
		line_status.add_theme_color_override("font_color", TerminalUI.GREEN)


func _toggle_main() -> void:
	_notifications.close_center()
	_workspace_button.visible = not active_app.is_empty()
	_snake_button.disabled = _call_panel.visible
	_snake_button.tooltip_text = "Сверни окно звонка, чтобы открыть игру." if _snake_button.disabled else ""
	_position_system_menu()
	main_popup.visible = not main_popup.visible
	if main_popup.visible:
		for item: Control in main_popup.get_child(0).get_children():
			if item.visible:
				item.grab_focus()
				break
	else:
		main_button.grab_focus()


func _open_dialog(kind: String, context: Dictionary) -> void:
	if is_instance_valid(_scare):
		return
	_notifications.close_center()
	if kind == "next_night":
		if night != null and night.summary_ready and not night.failed() and shop_account.shift < ShopAccount.LAST_CAMPAIGN_SHIFT:
			save_automatically()
			next_night_requested.emit()
		return
	if kind == "call":
		_show_call()
		return
	if kind == "night_return" and night != null and night.summary_ready:
		_return_title()
		return
	if shutting_down or (kind == "developer" and _developer_lab == null) \
			or (kind == "save_shift" and not developer_settings.is_empty()):
		return
	if kind in SIDE_ACTIVITIES and (night == null or session.is_ended()):
		return
	if kind == "snake" and _call_panel.visible:
		return
	if kind == "delivery_intercom" and (not night is NightFour or not (night as NightFour).intercom_available()):
		return
	if kind in ROOM_VIEWS and kind != "room":
		return
	var kept_focus := previous_focus if is_instance_valid(modal) else get_viewport().gui_get_focus_owner()
	_close_dialog(false)
	if main_popup.visible:
		main_popup.hide()
		kept_focus = main_button
	previous_focus = kept_focus
	modal_kind = kind
	_notifications.set_button_visible(false)
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = ColorRect.new()
	modal.set_meta("case_context", context.get("id", ""))
	modal.color = Color(0.012, 0.023, 0.018, 0.76)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	if kind == "developer":
		modal.z_index = 21
	else:
		move_child(modal, _notifications.get_index())
	if kind in ROOM_VIEWS:
		modal.color = Color("#030404")
		modal.z_index = 19
		_restore_call_after_room = _call_panel.visible
		_hide_call()
		_notifications.hide()
		_show_room_view()
		if _guide != null:
			_refresh_guide()
		return
	_modal_center = CenterContainer.new()
	modal.add_child(_modal_center)
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fit_to_safe_rect(_modal_center)
	var panel := TerminalUI.panel(_modal_center, "dialog", 8, 12)
	panel.custom_minimum_size.x = 455 if kind != "developer" else 0
	var layout := TerminalUI.column(panel, 9)
	var heading := TerminalUI.panel(layout, "titlebar", 6, 5)
	var captions := {
		"shutdown": "Shut Down", "title": "Return to Title", "note": "Заметка диспетчера",
		"assign": "Send Crew", "report": "Police Report",
		"close_case": "Close Case", "wallpaper": "Desktop Wallpaper",
		"shop_checkout": "Confirm Shop Order",
		"delivery_intercom": "Домофон · наружная дверь",
		"snake": "Змейка",
		"developer": "Режим разработчика",
		"save_shift": "Ручное сохранение",
	}
	TerminalUI.label(heading, tr(captions[kind]), 17, true)
	modal_body = TerminalUI.column(layout, 6)
	modal_buttons = TerminalUI.row(layout, 8)
	modal_buttons.alignment = BoxContainer.ALIGNMENT_END
	match kind:
		"shutdown":
			TerminalUI.label(modal_body, tr("Shut down this computer?"), 19, true)
			TerminalUI.muted(modal_body, tr("The current shift will end."))
			TerminalUI.emphasis(_button(modal_buttons, tr("Shut Down"), _shutdown, "", "power"), TerminalUI.RED)
			_cancel_button().grab_focus()
		"title":
			TerminalUI.muted(modal_body, "Тестовая смена завершится." if not developer_settings.is_empty() \
				else "Смена сохранится. Продолжить можно из главного меню.")
			_button(modal_buttons, tr("Return to Title"), _return_title)
			_cancel_button().grab_focus()
		"note":
			_case_note(context.get("id", ""))
		"assign":
			_assignment_form(context)
		"report":
			_report_form(context)
		"close_case":
			_case_close_confirmation(context)
		"wallpaper":
			_wallpaper_dialog()
		"shop_checkout":
			_shop_checkout_dialog()
		"delivery_intercom":
			_build_delivery_intercom()
		"snake":
			_snake_game = SnakeGame.new()
			_snake_game.initial_round = _snake_round
			_snake_game.food_collected.connect(_play_cue.bind("report_confirmed"))
			modal_body.add_child(_snake_game)
			_button(modal_buttons, "К работе", _close_dialog)
		"developer":
			_developer_dialog()
		"save_shift":
			_save_shift_dialog()
	if _guide != null:
		_refresh_guide.call_deferred()


func _developer_available() -> bool:
	return OS.is_debug_build() or OS.get_cmdline_user_args().has("--dev")


func _save_shift_dialog() -> void:
	TerminalUI.label(modal_body, "Ночь %d · %s" % [shop_account.shift, session.time_label()], 17, true)
	if ShiftSaves.exists(ShiftSaves.MANUAL):
		TerminalUI.muted(modal_body, "Это заменит предыдущее ручное сохранение.")
	var result := TerminalUI.label(modal_body, "", 14)
	TerminalUI.emphasis(_button(modal_buttons, "Сохранить", func() -> void:
		var error := ShiftSaves.write(ShiftSaves.MANUAL, _save_data())
		result.text = "Сохранено." if error == OK else "Не удалось сохранить смену."
		result.add_theme_color_override("font_color", TerminalUI.GREEN if error == OK else TerminalUI.AMBER)
	))
	_button(modal_buttons, "Закрыть", _close_dialog).grab_focus()


func _developer_dialog() -> void:
	_developer_lab.build(modal_body, modal_buttons)
	_developer_lab.fit(_safe_rect.size)


func _developer_clock_tools(body: VBoxContainer) -> void:
	var finish := _button(body, "Завершить ночь со всеми заявками", _developer_finish_shift, "", "check")
	finish.name = "DeveloperFinishShift"
	finish.disabled = not _can_developer_finish_shift()
	finish.tooltip_text = "Сразу зачтёт все заявки и откроет итоги с максимальной выплатой."
	TerminalUI.emphasis(finish)

	var speed_row := TerminalUI.row(body, 10)
	TerminalUI.label(speed_row, "Ход смены", 14, true)
	var speed := OptionButton.new()
	speed_row.add_child(speed)
	for factor: int in [0, 1, 4, 10]:
		speed.add_item("Пауза" if factor == 0 else "×%d" % factor, factor)
	speed.select(speed.get_item_index(_developer_speed))
	speed.disabled = session.is_ended()
	speed.item_selected.connect(func(index: int) -> void: _set_developer_speed(speed.get_item_id(index)))

	var checkpoints := {DispatchSession.SHIFT_END: "Итоги смены"}
	if night != null:
		for event: Dictionary in night.incidents():
			checkpoints[event.minute] = event.issue
		checkpoints.merge(night.checkpoints())
		checkpoints[NightOne.DEBRIEF_MINUTE] = "Звонок начальника перед концом смены"
	var minutes := checkpoints.keys()
	minutes.sort()
	var jump_row := TerminalUI.row(body, 8)
	var jump := OptionButton.new()
	jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jump_row.add_child(jump)
	for minute: int in minutes:
		if minute > session.minute:
			jump.add_item(checkpoints[minute], minute)
	jump.clip_text = true
	jump.fit_to_longest_item = false
	if jump.item_count == 0:
		jump.add_item("Смена завершена")
		jump.disabled = true
	var go := _button(jump_row, "Перейти", func() -> void: _developer_advance_to(jump.get_selected_id()))
	go.disabled = jump.disabled
	_button(jump_row, "+15 мин", func() -> void: _developer_advance_to(session.minute + 15)).disabled = session.is_ended()

	var preview := CheckBox.new()
	preview.text = "Предпросмотр улучшенной камеры"
	preview.button_pressed = _developer_camera_preview
	preview.toggled.connect(func(value: bool) -> void:
		_developer_camera_preview = value
		if is_instance_valid(camera_view):
			camera_view.preview_upgrade = value
	)
	body.add_child(preview)
	var scare_row := TerminalUI.row(body, 8)
	var attacker := OptionButton.new()
	attacker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attacker.add_item("Ложный курьер")
	attacker.add_item("Посетитель в плаще")
	scare_row.add_child(attacker)
	_button(scare_row, "Проверить скример", func() -> void:
		_show_attacker("coat" if attacker.selected == 1 else "courier", true, true)
	)

func _set_developer_speed(factor: int) -> void:
	if session.is_ended():
		return
	_developer_speed = factor
	if factor == 0:
		clock_timer.stop()
	else:
		var normal_step := NightOne.MINUTE_SECONDS if night != null else GAME_MINUTE_SECONDS
		clock_timer.start(normal_step / float(factor))


func _developer_advance_to(minute: int) -> void:
	_close_dialog(false)
	session.advance_minutes(minute - session.minute)


func _can_developer_finish_shift() -> bool:
	return _developer_available() and night != null and not session.is_ended() and not night.failed() \
		and not shutting_down and not rebooting and not is_instance_valid(_scare)


func _developer_finish_shift() -> void:
	if _can_developer_finish_shift():
		night.finish_shift_with_all_cases()


func _shop_checkout_dialog() -> void:
	for group in ShopWindow.GROUP_LABELS:
		var shown := false
		for line in shop_account.cart.values():
			var product: Dictionary = ShopAccount.PRODUCTS[line.id]
			if product.group != group:
				continue
			if not shown:
				TerminalUI.status_label(modal_body, ShopWindow.group_label(group, shop_account.shift, session.is_ended()), "Open", 13)
				shown = true
			var target_label: String = product.get("targets", {}).get(line.target, "")
			var caption: String = product.name if target_label.is_empty() else "%s · %s" % [product.name, target_label]
			TerminalUI.wrapped(modal_body, "%s ×%d" % [caption, line.quantity], 14)
	var total := shop_account.total()
	TerminalUI.status_label(modal_body, "К оплате: " + shop_account.money(total), "Verified", 18)
	TerminalUI.muted(modal_body, "Баланс после покупки: " + shop_account.money(shop_account.balance - total))
	shop_confirmation_error = TerminalUI.status_label(modal_body, "", "Urgent")
	shop_confirm = _button(modal_buttons, "Оформить заказ", _confirm_shop_order, "", "check", 38)
	TerminalUI.emphasis(shop_confirm)
	_update_shop()
	_cancel_button().grab_focus()


func _confirm_shop_order() -> void:
	var numbers := shop_account.checkout(session.minute)
	if numbers.is_empty():
		_update_shop()
		return
	_close_dialog()
	shop_view.show_order(numbers[0])
	_play_cue("report_confirmed")


func _wallpaper_dialog() -> void:
	var row := TerminalUI.row(modal_body, 12)
	var choices := TerminalUI.scrolling(row)
	var list := choices.get_parent() as ScrollContainer
	list.custom_minimum_size = Vector2(230, 246)
	var viewer := TerminalUI.panel(row, "text_well", 6, 5)
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.custom_minimum_size = Vector2(384, 240)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(preview)
	var apply := _button(modal_buttons, tr("Apply Wallpaper"), _apply_wallpaper.bind(preview))
	TerminalUI.emphasis(apply)
	_cancel_button()
	var group := ButtonGroup.new()
	for id: String in WALLPAPERS:
		var choice := _button(choices, tr(WALLPAPERS[id][0]), _preview_wallpaper.bind(id, preview, apply),
			"QueueButton", "", 34)
		choice.toggle_mode = true
		choice.button_group = group
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == wallpaper_id:
			choice.set_pressed_no_signal(true)
			choice.grab_focus.call_deferred()
	_preview_wallpaper(wallpaper_id, preview, apply)


func _preview_wallpaper(id: String, preview: TextureRect, apply: Button) -> void:
	preview.texture = _wallpaper_texture(id)
	preview.set_meta("wallpaper_id", id)
	apply.disabled = id == wallpaper_id or preview.texture == null


func _apply_wallpaper(preview: TextureRect) -> void:
	if preview.texture == null:
		return
	wallpaper_id = preview.get_meta("wallpaper_id")
	wallpaper.texture = preview.texture
	wallpaper_changed.emit(wallpaper_id)
	_close_dialog(false)
	visible_apps.clear()
	_activate_app("")


func _case_note(case_id: String) -> void:
	var record := session.case_by_id(case_id)
	var address: String = record.get("address", "")
	if not address.is_empty():
		var caption := TerminalUI.label(modal_body, address, 15, true)
		caption.add_theme_color_override("font_color", TerminalUI.BLUE)
	TerminalUI.label(modal_body, "Причина вызова", 13, true)
	var note := OptionButton.new()
	note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	modal_body.add_child(note)
	var incident := _incident_reason(case_id)
	var saved: String = record.get("issue", "")
	var options := PackedStringArray([incident, "Нужно уточнить причину", ""])
	if not saved.is_empty() and saved not in options:
		options.append(saved)
	for text in options:
		note.add_item(text if not text.is_empty() else "Без заметки")
		note.set_item_metadata(note.item_count - 1, text)
	note.select(0 if saved.is_empty() else options.find(saved))
	var save := _button(modal_buttons, "Сохранить заметку", _save_note.bind(case_id, note))
	save.set_meta("guide_target", "save_note")
	TerminalUI.emphasis(save)
	_cancel_button()
	note.grab_focus()


func _save_note(case_id: String, note: OptionButton) -> void:
	if session.set_case_note(case_id, note.get_selected_metadata()):
		_close_dialog()


func _incident_reason(case_id: String) -> String:
	return night.incident_reason(case_id) if night != null else "Обращение жильца"


func _referral_reason(case_id: String) -> String:
	return night.referral_reason(case_id) if night != null else _incident_reason(case_id)


func _assignment_form(context: Dictionary) -> void:
	var record_picker := OptionButton.new()
	record_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var crew_picker := OptionButton.new()
	crew_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	crew_picker.set_meta("guide_target", "crew_picker")
	TerminalUI.label(modal_body, "Заявка с адресом", 13, true)
	modal_body.add_child(record_picker)
	TerminalUI.label(modal_body, tr("Available crew"), 13, true)
	modal_body.add_child(crew_picker)
	for record in session.cases:
		if session.can_assign_case(record):
			if not context.has("id") or context.id == record.id:
				record_picker.add_item(tr("%s · %s") % [record.id, record.address])
				record_picker.set_item_metadata(record_picker.item_count - 1, record.id)
	for crew in session.crews:
		if crew.status == "Available" and (not context.has("crew") or context.crew == crew.id):
			crew_picker.add_item(session.crew_caption(crew))
			crew_picker.set_item_metadata(crew_picker.item_count - 1, crew.id)
	record_picker.fit_to_longest_item = false
	crew_picker.fit_to_longest_item = false
	if record_picker.item_count == 0:
		record_picker.add_item("Нет свободных заявок с адресом")
		record_picker.disabled = true
	if crew_picker.item_count == 0:
		crew_picker.add_item(tr("No crews available"))
		crew_picker.disabled = true
	if not record_picker.disabled and not crew_picker.disabled:
		var forecast := TerminalUI.wrapped(modal_body, "", 14)
		var update_forecast := func() -> void:
			var record := session.case_by_id(str(record_picker.get_selected_metadata()))
			var limit := DispatchSession.last_crew_departure(record)
			var late: bool = session.minute > limit or record.get("status") == "Closed"
			var finish := session.minute + int(DispatchSession.TRAVEL_MINUTES.crew) + DispatchSession.CREW_WORK_MINUTES
			forecast.text = "Выехать до %s. Работы закончатся около %s." % [
				DispatchSession.format_time(limit), DispatchSession.format_time(finish)] if not late else \
				"Для завершения заявки нужно было выехать до %s." % DispatchSession.format_time(limit)
			forecast.add_theme_color_override("font_color", TerminalUI.AMBER if late else TerminalUI.GREEN)
		update_forecast.call()
		record_picker.item_selected.connect(func(_index: int) -> void: update_forecast.call())
		session.clock_changed.connect(update_forecast)
		forecast.tree_exiting.connect(func() -> void: session.clock_changed.disconnect(update_forecast), CONNECT_ONE_SHOT)
	var error := TerminalUI.muted(modal_body, "")
	error.add_theme_color_override("font_color", TerminalUI.AMBER)
	error.hide()
	var send := _button(modal_buttons, tr("Assign"), _assign.bind(record_picker, crew_picker, error))
	send.set_meta("guide_target", "send_crew")
	if _guide != null:
		crew_picker.item_selected.connect(func(_index: int) -> void: _refresh_guide())
	send.disabled = session.dispatch_suspended or record_picker.disabled or crew_picker.disabled or session.is_ended()
	_cancel_button().grab_focus()


func _assign(record: OptionButton, crew: OptionButton, error: Label) -> void:
	var case_id := str(record.get_selected_metadata())
	var crew_id := str(crew.get_selected_metadata())
	if session.assign_crew(case_id, crew_id):
		_close_dialog()
		_play_cue("report_confirmed")
	else:
		var refusal := session.crew_assignment_refusal(case_id, crew_id)
		error.text = refusal if not refusal.is_empty() else "Назначение недоступно. Проверьте статус заявки и бригады."
		error.show()


func _report_form(context: Dictionary) -> void:
	var picker := OptionButton.new()
	picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	picker.fit_to_longest_item = false
	TerminalUI.label(modal_body, "Открытая заявка", 13, true)
	modal_body.add_child(picker)
	for record in session.cases:
		if record.status != "Closed" and not str(record.address_id).is_empty():
			if not context.has("id") or context.id == record.id:
				picker.add_item("%s · %s" % [record.id, record.address])
				picker.set_item_metadata(picker.item_count - 1, record.id)
	if picker.item_count == 0:
		TerminalUI.muted(modal_body, "Нет открытых заявок с адресом.")
		_cancel_button().grab_focus()
		return
	TerminalUI.label(modal_body, tr("Reason for referral"), 13, true)
	var reason := TerminalUI.wrapped(modal_body, _referral_reason(picker.get_selected_metadata()))
	picker.item_selected.connect(func(_index: int) -> void:
		reason.text = _referral_reason(picker.get_selected_metadata())
	)
	TerminalUI.label(modal_body, tr("Priority"), 13, true)
	var priority := OptionButton.new()
	priority.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for level in ["Routine", "Urgent"]:
		priority.add_item(tr(level))
		priority.set_item_metadata(priority.item_count - 1, level)
	modal_body.add_child(priority)
	var error := TerminalUI.muted(modal_body, "")
	error.add_theme_color_override("font_color", TerminalUI.AMBER)
	error.hide()
	var send := _button(modal_buttons, tr("Send Report"), _send_report.bind(picker, priority, error))
	send.disabled = session.dispatch_suspended or session.is_ended()
	_cancel_button()
	picker.grab_focus()


func _send_report(picker: OptionButton, priority: OptionButton, error: Label) -> void:
	var case_id: String = picker.get_selected_metadata()
	var record := session.case_by_id(case_id)
	if session.send_police_report(record.get("address_id", ""), _referral_reason(case_id), priority.get_selected_metadata(), case_id):
		_close_dialog(false)
		open_app("Police Line")
		_play_cue("report_confirmed")
	else:
		error.text = "Нет связи, заявка закрыта или рапорт по ней уже отправлен."
		error.show()


func _case_close_confirmation(context: Dictionary) -> void:
	var id: String = context.get("id", "")
	if night != null and session.case_by_id(id).get("source_id") == NightOne.INTRO + "-chat":
		TerminalUI.muted(modal_body, "Закрыть чат с начальником и пропустить инструктаж?")
	else:
		TerminalUI.muted(modal_body, tr("Close %s and keep its messages in the shift log?") % id)
	_button(modal_buttons, tr("Close Case"), _close_case.bind(id))
	_cancel_button().grab_focus()


func _close_case(case_id: String) -> void:
	session.close_case(case_id)
	_close_dialog()


func _build_call_panel() -> void:
	_call_panel = TerminalUI.panel(self, "dialog", 8, 9)
	_call_panel.z_index = 18
	_call_panel.custom_minimum_size.x = CALL_WIDTH
	_call_panel.minimum_size_changed.connect(_fit_call_panel, CONNECT_DEFERRED)
	var layout := TerminalUI.column(_call_panel, 5)
	_call_body = TerminalUI.column(layout, 5)
	_call_actions = HFlowContainer.new()
	_call_actions.add_theme_constant_override("h_separation", 5)
	_call_actions.add_theme_constant_override("v_separation", 5)
	_call_actions.alignment = FlowContainer.ALIGNMENT_END
	layout.add_child(_call_actions)
	layout.sort_children.connect(_fit_call_panel, CONNECT_DEFERRED)
	_call_panel.hide()


func _show_call() -> void:
	if shutting_down or rebooting or session.call.is_empty() or modal_kind in ROOM_VIEWS or is_instance_valid(_scare):
		return
	if session.call.direction == "Incoming" and session.call.status == "Ringing":
		_notifications.incoming_call(session.call_party_label(), session.call.get("ring_reminded", false))
		return
	_call_panel.show()
	var width := BOSS_CALL_WIDTH if night != null and night.is_boss_call() else CALL_WIDTH
	_call_panel.custom_minimum_size.x = width
	_notifications.call_panel_open(width)
	_render_call()


func _hide_call() -> void:
	_call_panel.hide()
	_notifications.call_panel_open()
	if _guide != null:
		_refresh_guide.call_deferred()


func _render_call() -> void:
	_call_transcript = null
	TerminalUI.clear(_call_body)
	TerminalUI.clear(_call_actions)
	_phone_dialog()
	_fit_call_panel.call_deferred()
	if _guide != null:
		_refresh_guide.call_deferred()


func _fit_call_panel() -> void:
	if not _call_panel.visible:
		return
	# Wrapped labels and the button flow update their minimum size after layout.
	var minimum := _call_panel.get_combined_minimum_size()
	if is_instance_valid(_call_transcript):
		var transcript_scroll := _call_transcript.get_parent() as ScrollContainer
		var chrome_height := minimum.y - transcript_scroll.get_combined_minimum_size().y
		var available_height := _taskbar_top() - CALL_TOP - chrome_height - 6.0
		var limit := clampf(available_height, 26.0, CALL_TRANSCRIPT_MAX_HEIGHT)
		transcript_scroll.custom_minimum_size.y = minf(_call_transcript.get_combined_minimum_size().y, limit)
		minimum = _call_panel.get_combined_minimum_size()
	_call_panel.size = minimum
	_call_panel.position = Vector2(_safe_rect.end.x - _call_panel.size.x - 22, _safe_rect.position.y + CALL_TOP)


func _phone_dialog() -> void:
	var state := session.call
	if night != null and night.is_boss_call():
		_boss_phone_dialog(state)
		return
	var source: Dictionary = session.incoming.get(state.source_id, {})
	var record := session.case_by_id(source.get("case_id", state.get("context_case", "")))
	var heading := TerminalUI.column(TerminalUI.panel(_call_body, "section_header", 5, 6), 2)
	var title := TerminalUI.row(heading, 6)
	var caller := TerminalUI.label(title, session.call_party_label(), 18, true)
	caller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caller.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caller.add_theme_color_override("font_color", TerminalUI.BLUE)
	caller.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var status := TerminalUI.label(title, "На связи" if state.status == "Connected" else tr(state.status), 12, true)
	status.add_theme_color_override("font_color", TerminalUI.status_color(state.status))
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var minimize := _button(title, "−", _hide_call, "MinimizeButton", "", 26)
	minimize.custom_minimum_size.x = 31
	minimize.tooltip_text = "Свернуть звонок"
	minimize.accessibility_name = minimize.tooltip_text
	var address: String = record.get("address", "")
	if not address.is_empty():
		TerminalUI.wrapped(heading, address + (" · " + str(record.unit) if not str(record.unit).is_empty() else ""), 13, true) \
			.add_theme_color_override("font_color", TerminalUI.AMBER)
	if record.get("priority") == "urgent" and int(record.get("deadline", 0)) > 0:
		TerminalUI.label(heading, "Срочная · до " + DispatchSession.format_time(record.deadline), 12, true) \
			.add_theme_color_override("font_color", TerminalUI.RED)
	var list := TerminalUI.scrolling(_call_body)
	_call_transcript = list
	list.minimum_size_changed.connect(_fit_call_panel, CONNECT_DEFERRED)
	if state.messages.is_empty():
		TerminalUI.muted(list, "Ожидаем собеседника…")
	for message: Dictionary in state.messages:
		TerminalUI.phone_entry(list, message, session.call_party_label(), address, true)
	if state.status == "Connected":
		if not source.is_empty():
			if night != null:
				var prompts := night.resident_prompts(source.case_id)
				if not prompts.is_empty():
					var choices := TerminalUI.column(_call_body, 3)
					for text in prompts:
						var question := _button(choices, text, night.ask_resident.bind(source.case_id, text, true), "CallButton", "", 28)
						question.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var accept := _button(_call_actions, "Принять заявку", _accept_call_case.bind(source.case_id), "CallButton", "check", 29)
			accept.disabled = session.dispatch_suspended
			TerminalUI.emphasis(accept)
		elif state.tag == DispatchReplies.POLICE_TAG:
			var context_case: String = state.get("context_case", "")
			if not context_case.is_empty() and session.case_by_id(context_case).get("status") != "Closed":
				var refer := _button(_call_body, "Объяснить ситуацию и запросить патруль",
					_refer_from_phone.bind(context_case), "CallButton", "", 32)
				refer.disabled = session.dispatch_suspended
				TerminalUI.emphasis(refer, TerminalUI.BLUE)
			for text in apps.replies.police_prompts():
				var question := _button(_call_body, text, apps.replies.ask_police.bind(text, true), "CallButton", "", 28)
				question.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button(_call_actions, tr("End Call"), session.end_call, "CallButton", "", 29)
	_scroll_to_latest_call_line(list.get_parent() as ScrollContainer)


func _scroll_to_latest_call_line(scroll: ScrollContainer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll) and not scroll.is_queued_for_deletion():
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


func _refer_from_phone(case_id: String) -> void:
	var address: String = session.case_by_id(case_id).get("address_id", "")
	if session.send_police_report(address, _referral_reason(case_id), "Urgent", case_id):
		_hide_call()
		open_app("Police Line")
		_play_cue("report_confirmed")


func _boss_phone_dialog(state: Dictionary) -> void:
	var ringing: bool = state.status == "Ringing"
	var accent := TerminalUI.AMBER if ringing else TerminalUI.GREEN
	var caller := TerminalUI.row(TerminalUI.panel(_call_body, "section_header", 6, 6), 8)
	var icon := TextureRect.new()
	icon.texture = TerminalUI.icon("phone")
	icon.modulate = accent
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(20, 20)
	caller.add_child(icon)
	var caller_text := TerminalUI.label(caller, "Начальник", 18, true)
	caller_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status := TerminalUI.label(caller, "●  Входящий" if ringing else "●  На связи", 12, true)
	status.add_theme_color_override("font_color", accent)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not ringing:
		var speech := TerminalUI.column(TerminalUI.panel(_call_body, "text_well", 6, 7), 4)
		var heading := "Итоги смены" if state.tag == NightOne.DEBRIEF else "Инструктаж"
		if state.tag == NightOne.INTRO and night.brief_step >= 0 and night.brief_step < night.briefing().size():
			heading = "%s  ·  %d/%d" % [heading, night.brief_step + 1, night.briefing().size()]
		var caption := TerminalUI.label(speech, heading, 13, true)
		caption.add_theme_color_override("font_color", TerminalUI.BLUE)
		var latest: String = state.messages.back().text if not state.messages.is_empty() else "Соединение…"
		var current := TerminalUI.scrolling(speech)
		(current.get_parent() as ScrollContainer).custom_minimum_size.y = 64
		TerminalUI.wrapped(current, latest, 15)
		if state.messages.size() > 1:
			var history := TerminalUI.button(_call_actions, "Скрыть" if _boss_history_open else "История",
				_toggle_boss_history, "", "log", 26)
			history.tooltip_text = "Скрыть историю звонка" if _boss_history_open else "История звонка"
			if _boss_history_open:
				var previous := TerminalUI.scrolling(_call_body)
				(previous.get_parent() as ScrollContainer).custom_minimum_size.y = 68
				for message: Dictionary in state.messages.slice(0, state.messages.size() - 1):
					TerminalUI.wrapped(previous, message.text, 14)
		if state.tag == NightOne.INTRO and night.brief_step < night.briefing().size():
			_button(_call_actions, "Пропустить обучение", _finish_briefing, "", "", 26)
	_boss_phone_controls(state)


func _toggle_boss_history() -> void:
	_boss_history_open = not _boss_history_open
	_show_call()


func _boss_phone_controls(state: Dictionary) -> void:
	if state.status == "Ringing":
		_focus_boss_button(_button(_call_actions, "Ответить", session.connect_call))
	elif state.tag == NightOne.DEBRIEF:
		if not state.messages.is_empty():
			var finish := _button(_call_actions, "Завершить", session.end_call, "", "", 28)
			finish.tooltip_text = "Закончить разговор"
			_focus_boss_button(finish)
	elif night.brief_step >= 0:
		var step: Dictionary = night.briefing()[night.brief_step]
		if night.demo_viewed:
			_focus_boss_button(_button(_call_actions, "К упражнению", _show_brief_app.bind(step.app)))
		else:
			_focus_boss_button(_button(_call_actions, "Открыть «%s»" % step.label, _show_brief_app.bind(step.app)))
	_button(_call_actions, "Свернуть", _hide_call)


func _focus_boss_button(button: Button) -> void:
	button.set_meta("guide_target", "boss")
	var hint := "Открой приложение, о котором говорит начальник."
	match button.text:
		"Ответить":
			hint = "Прими звонок начальника."
		"К упражнению":
			hint = "Вернись к подсказке в приложении."
		"Закончить разговор":
			hint = "В шесть утра итоги откроются сами."
	button.set_meta("guide_caption", hint)
	TerminalUI.emphasis(button)


func _show_brief_app(app: String) -> void:
	night.demo_viewed = true
	_hide_call()
	if app.is_empty():
		_activate_app("")
	else:
		open_app(app)


func _finish_briefing() -> void:
	night.skip_briefing()
	open_app("Dispatch")


func _continue_demo() -> void:
	var chapter := night.brief_demo()
	if chapter.is_empty():
		return
	if active_app != chapter.app:
		_show_brief_app(chapter.app)
		return
	var tip: Dictionary = chapter.steps[night.demo_step]
	if tip.has("action") and not _demo_action_done(tip.action):
		return
	var previous := night.brief_step
	night.next_demo_step()
	if night.brief_step != previous:
		_show_call()


func _demo_action_done(action: String) -> bool:
	match action:
		"select_plumber":
			return apps.selected_crew == "Plumbing 01"
		"select_camera_02":
			return surveillance.selected == 1
		"select_camera_01":
			return surveillance.selected == 0
		"lock_street":
			return surveillance.door_state(0) == SurveillanceSystem.Door.LOCKED
		"show_equipment":
			return is_instance_valid(shop_view) and shop_view.tab == "equipment"
		"show_orders":
			return is_instance_valid(shop_view) and shop_view.tab == "orders"
	return false


func _complete_demo_action(chapter_index: int, step_index: int) -> void:
	if (night.brief_step != chapter_index or night.demo_step != step_index
			or _call_panel.visible or is_instance_valid(modal)):
		return
	var chapter := night.brief_demo()
	if not chapter.is_empty() and active_app == chapter.app:
		_continue_demo()


func _refresh_night() -> void:
	if is_instance_valid(_room_activity) and _room_activity.generator_practice and not _generator_practice_active():
		_room_activity.finish_practice()
	if night is NightTwo:
		_refresh_power()
		_update_line_status()
	_stand_button.disabled = session.is_ended()
	_refresh_room_status()
	_update_door_alarm()
	var chapter := night.brief_demo()
	var demo := not chapter.is_empty()
	var third := night as NightThree
	var at_office_door := third != null and third.intruder_in_corridor()
	var knocked := third != null and third.silhouette == NightThree.Silhouette.WAITING and not session.is_ended()
	_continue_brief.visible = demo
	_skip_brief.visible = demo
	var alert := ""
	if demo:
		var tip: Dictionary = chapter.steps[night.demo_step]
		var here: bool = active_app == chapter.app
		alert = "Инструктаж · %s · %d/%d" % [chapter.label, night.demo_step + 1, chapter.steps.size()]
		_continue_brief.text = "Дальше" if here else "К упражнению"
		_continue_brief.disabled = here and tip.has("action") and not _demo_action_done(tip.action)
		if here and tip.has("action") and not _continue_brief.disabled:
			_complete_demo_action.call_deferred(night.brief_step, night.demo_step)
	elif not session.is_ended() and not (night is NightTwo and (night as NightTwo).outage) and session.minute >= NightOne.SUPPLIES_MINUTE and night.stamina.values().min() < 46.0:
		alert = "Тяжелеют веки. Встань из-за стола и подойди к запасам."
		if night.stamina.awake >= 46.0:
			alert = "Встань из-за стола, чтобы попить воды или перекусить."
	if not demo and not session.is_ended():
		var offline := PackedStringArray()
		for index in range(SurveillanceSystem.CHANNELS.size()):
			if surveillance.signal_state(index) == SurveillanceSystem.SignalState.OFFLINE:
				offline.append("%02d" % (index + 1))
		if not offline.is_empty():
			alert = "Камера без сигнала: %s. Выберите канал и перезагрузите его." % ", ".join(offline)
	if knocked:
		alert = "Стук в дверь диспетчерской."
	var power_out := night is NightTwo and (night as NightTwo).outage
	var attention: bool = knocked or power_out or night.stamina.values().min() < 47.0
	TerminalUI.emphasis(_stand_button, TerminalUI.RED if at_office_door else (TerminalUI.AMBER if attention else TerminalUI.INK))
	_night_tip.visible = not at_office_door and (knocked or (not alert.is_empty() and not (active_app == "Dispatch" and apps.showing_personal)))
	_night_tip_text.text = alert
	_refresh_guide.call_deferred()


func _refresh_guide() -> void:
	if shutting_down or night == null or _notifications.center_is_open():
		_guide.point_to(null)
		return
	var cat_source: Dictionary = session.incoming.get(NightOne.CAT, {})
	var case_id: String = cat_source.get("case_id", "")
	if is_instance_valid(modal):
		_guide.point_to(null)
		match modal_kind:
			"room":
				if night is NightTwo and (night as NightTwo).outage and (night as NightTwo).recovery_at == -1:
					_guide.point_to(_guide_target(modal, "room/generator"), "Спустись к генератору, чтобы восстановить питание.")
				elif _generator_practice_active():
					_guide.point_to(_guide_target(modal, "room/generator"), "Нажми на лестницу, чтобы спуститься к генератору.")
			"generator":
				if _room_activity.generator_practice and not _room_activity.practice_load_reset:
					_guide.point_to(_guide_target(modal, "generator/reset"), "Сбрось нагрузку на учебной панели.")
			"note":
				if not case_id.is_empty() and modal.get_meta("case_context", "") == case_id:
					_guide.point_to(_guide_target(modal, "save_note"), "Выбери причину вызова из списка и сохрани заметку.")
			"assign":
				if not case_id.is_empty() and modal.get_meta("case_context", "") == case_id:
					var picker := _guide_target(modal, "crew_picker") as OptionButton
					if picker != null and not picker.disabled and picker.get_selected_metadata() != "Plumbing 01":
						_guide.point_to(picker, "Открой список и выбери бригаду сантехников.")
					else:
						_guide.point_to(_guide_target(modal, "send_crew"), "Отправь бригаду на адрес.")
		return
	if night.is_boss_call() and (not night is NightTwo or session.call.tag == NightOne.INTRO):
		if session.call.status == "Ringing" and session.call.direction == "Incoming":
			_guide.point_to(_notifications.answer_button, "Прими звонок начальника.")
		elif _call_panel.visible:
			var action := _guide_target(_call_panel, "boss") as Button
			if action != null:
				_guide.point_to(action, action.get_meta("guide_caption"))
		else:
			var chapter := night.brief_demo()
			if chapter.is_empty():
				_guide.point_to(call_button, "Открой звонок начальника.")
			elif active_app != chapter.app:
				_guide.point_to(_continue_brief, "Вернись в «%s», чтобы продолжить." % chapter.label)
			else:
				var tip: Dictionary = chapter.steps[night.demo_step]
				var root := base if str(tip.target).begins_with("desktop/") else page
				_guide.point_to(_guide_target(root, tip.target), tip.tip)
		return
	_guide.point_to(null)
	if night is NightTwo and (night as NightTwo).outage and (night as NightTwo).recovery_at == -1:
		_guide.point_to(_stand_button, "Встань из-за стола и спустись к генератору.")
		return
	if cat_source.is_empty() or night.outcomes.has(NightOne.CAT) or session.is_ended():
		return
	if session.minute >= NightOne.CAT_GUIDE_END_MINUTE and apps.selected_case != case_id:
		return
	var record := session.case_by_id(case_id)
	if record.get("status", "") == "Closed":
		return
	var crew_id: String = record.get("crew", "")
	if not crew_id.is_empty():
		if not night.crew_updates(crew_id, case_id).is_empty():
			if active_app == "Dispatch" and apps.selected_case == case_id:
				_guide.point_to(_guide_target(page, "crew_chat"), "Открой чат бригады, чтобы передать ответы Лены.")
			elif active_app == "Crews" and apps.selected_crew == crew_id:
				_guide.point_to(_guide_target(page, "crew/forward"), "Передай бригаде то, что узнал у Лены.")
		return
	if active_app != "Dispatch":
		_guide.point_to(_guide_target(task_buttons, "dispatch"), "Вернись в диспетчерскую к заявке Лены.")
	elif apps.showing_personal:
		_guide.point_to(_guide_target(page, "dispatch/work"), "Открой вкладку «Заявки».")
	elif apps.selected_case != case_id:
		_guide.point_to(_guide_target(page, "case/" + case_id), "Открой заявку о кошке.")
	else:
		var question := _guide_target(page, "question/looks")
		if question == null:
			question = _guide_target(page, "question/stay")
		if question != null:
			_guide.point_to(question, "Можно уточнить детали у Лены перед выездом.")
		else:
			_guide.point_to(_guide_target(page, "assign"), "Отправь сантехников на вызов.")


func _guide_target(parent: Node, key: String) -> Control:
	for item: Control in parent.find_children("*", "Control", true, false):
		if item.get_meta("guide_target", "") == key and item.is_visible_in_tree():
			if item is BaseButton and item.disabled:
				continue
			return item
	return null


func _build_delivery_intercom() -> void:
	var fourth := night as NightFour
	_intercom_status = TerminalUI.muted(modal_body, "")
	var number_row := TerminalUI.row(modal_body, 8)
	_ask_number = _button(number_row, "Спросить номер", _ask_courier.bind("number"), "", "phone", 30)
	_intercom_number = TerminalUI.wrapped(number_row, "", 15, true)
	_intercom_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ask_contents = _button(modal_body, "Спросить состав заказа", _ask_courier.bind("contents"), "", "phone", 30)
	_ask_contents.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_intercom_contents = TerminalUI.wrapped(modal_body, "", 15)
	_dismiss_courier = _button(modal_buttons, "Прогнать", fourth.dismiss_delivery, "", "", 30)
	TerminalUI.emphasis(_dismiss_courier, TerminalUI.RED)
	_button(modal_buttons, "Мои заказы", _open_orders_from_intercom, "", "cart", 30)
	_button(modal_buttons, "К камере", _close_dialog, "", "", 30)
	_refresh_intercom()
	_ask_number.grab_focus()


func _ask_courier(question: String) -> void:
	var fourth := night as NightFour
	if fourth.intercom_available():
		_play_cue("phone_pickup")
		fourth.ask_intercom(question)


func _refresh_intercom() -> void:
	if modal_kind != "delivery_intercom":
		return
	var fourth := night as NightFour
	var available := fourth.intercom_available()
	_intercom_status.text = "Посетитель у входа. Сверь его ответы с заказом в магазине." if available else "Связь с посетителем прервалась."
	var number := fourth.intercom_answer("number")
	var contents := fourth.intercom_answer("contents")
	_intercom_number.text = number if not number.is_empty() else "—"
	_intercom_contents.text = contents if not contents.is_empty() else "—"
	_ask_number.disabled = not available or not number.is_empty()
	_ask_contents.disabled = not available or not contents.is_empty()
	_dismiss_courier.disabled = not available


func _open_orders_from_intercom() -> void:
	_close_dialog(false)
	shop_tab = "orders"
	open_app("Shop")


func _play_supply_sound(id: String) -> void:
	_consumption_audio.stream = _cue("food_bite" if id == "food" else "drink_sip")
	_consumption_audio.play()


func _doze(deep: bool) -> void:
	if shutting_down or rebooting or _microsleep or _fatigue_vision.active():
		return
	_eyelids.show()
	_microsleep = deep
	if deep and modal_kind == "snake":
		_close_dialog(false)
	_sleep_motion = create_tween()
	_sleep_motion.tween_property(_eyelids, "color:a", 1.0 if deep else 0.80, 0.30)
	if deep:
		_sleep_motion.tween_interval(1.55)
	_sleep_motion.tween_property(_eyelids, "color:a", 0.0, 0.50)
	_sleep_motion.tween_callback(func() -> void: _microsleep = false)


func _can_show_fatigue_vision(kind: NightOne.FatigueCue) -> bool:
	if kind == NightOne.FatigueCue.ZOMBIE and is_instance_valid(_office_view) and _office_view.looking:
		return false
	return not shutting_down and not rebooting and not _microsleep \
		and not _office_knock.playing and not _courier_knock.playing and not _fatigue_vision.active() \
		and (kind != NightOne.FatigueCue.FLOOD or modal_kind not in ROOM_VIEWS)


func _play_misperception(kind: NightOne.FatigueCue) -> void:
	if not _can_show_fatigue_vision(kind):
		return
	if kind == NightOne.FatigueCue.FLOOD:
		_fatigue_audio.stop()
		_fatigue_vision.play_flood()
		return
	if kind == NightOne.FatigueCue.ZOMBIE:
		_fatigue_audio.stop()
		_fatigue_vision.play_door_visit()
		return
	var sound: Array = FATIGUE_SOUNDS[kind]
	_fatigue_audio.stream = sound[0]
	_fatigue_audio.volume_db = sound[1]
	_fatigue_audio.play()


func _stop_fatigue() -> void:
	if _sleep_motion != null:
		_sleep_motion.kill()
	_microsleep = false
	if _eyelids != null:
		_eyelids.color.a = 0.0
		_eyelids.hide()
	if _fatigue_vision != null:
		_fatigue_vision.stop()
	if _fatigue_audio != null:
		_fatigue_audio.stop()


func _call_changed() -> void:
	var state := session.call
	_refresh_room_status()
	call_button.visible = not state.is_empty()
	_update_line_status()
	if is_instance_valid(_scare) and not _scare.preview:
		return
	if state.is_empty():
		_boss_history_open = false
		_notifications.incoming_call()
		_hide_call()
		phone.stop()
		_voice.stop()
		last_call_status = ""
		_play_cue("phone_hangup")
	elif last_call_status != state.status:
		last_call_status = state.status
		if state.status == "Connected":
			if modal_kind in SIDE_ACTIVITIES:
				_close_dialog(false)
			_notifications.incoming_call()
			phone.stop()
			_play_cue("phone_pickup")
			_show_call()
		elif state.direction == "Incoming":
			if is_instance_valid(_snake_game):
				_snake_game.pause_round()
			_notifications.incoming_call(session.call_party_label(), state.get("ring_reminded", false))
			phone.stream = _cue("phone_incoming_loop")
			phone.play()
		else:
			phone.stream = _cue("phone_ringback_loop")
			phone.play()
			_show_call()
	elif _call_panel.visible:
		_render_call()
	if _guide != null:
		_refresh_guide.call_deferred()
	_refresh_page()


func _accept_call_case(id: String) -> void:
	if session.accept_resident_call(id):
		apps.show_case(id)
		open_app("Dispatch")


func _cancel_button() -> Button:
	return _button(modal_buttons, tr("Cancel"), _close_dialog)


func _close_dialog(restore_focus: bool = true) -> void:
	var leaving_room := modal_kind in ROOM_VIEWS
	if leaving_room:
		_clear_room_view()
		_notifications.show()
	if is_instance_valid(_snake_game):
		_snake_round = _snake_game.snapshot_round()
		_snake_game = null
	if (modal_kind in SIDE_ACTIVITIES and is_instance_valid(_activity_audio)
			and _activity_audio.stream != OFFICE_STEPS):
		_activity_audio.stop()
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal = null
	_modal_center = null
	modal_kind = ""
	_notifications.set_button_visible(true)
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if rebooting else Control.FOCUS_BEHAVIOR_INHERITED
	if restore_focus and not rebooting:
		if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree() and not previous_focus.is_queued_for_deletion():
			previous_focus.grab_focus()
		else:
			_refresh_taskbar(true)
	previous_focus = null
	if leaving_room:
		if _restore_call_after_room:
			_show_call()
		_restore_call_after_room = false
		_update_door_alarm()
	if _guide != null:
		_refresh_guide.call_deferred()


func _return_title() -> void:
	_close_dialog(false)
	save_automatically()
	stop_audio()
	return_to_title.emit()


func _reboot_terminal() -> void:
	if rebooting or shutting_down:
		return
	rebooting = true
	_reboot_recovery = true
	_notifications.close_center()
	_stop_fatigue()
	if modal_kind not in ROOM_VIEWS:
		_close_dialog(false)
	main_popup.hide()
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	phone.stream_paused = true
	_voice.stream_paused = true
	_computer_hum.stop()
	_horror.stream = REBOOT_CUT
	_horror.play()
	var screen := ColorRect.new()
	screen.color = Color("#713e38")
	screen.z_index = 18
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	await get_tree().create_timer(0.085).timeout
	screen.color = Color("#070908")
	await get_tree().create_timer(0.58).timeout
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var boot := TerminalUI.column(center, 13)
	var logo := TextureRect.new()
	logo.texture = TERMINAL_OS_LOGO
	logo.custom_minimum_size.y = 48
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boot.add_child(logo)
	var status := TerminalUI.timestamp(boot, "ВОССТАНОВЛЕНИЕ СЕАНСА…")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color("#eaaa9d"))
	_horror_ambience.stream = REBOOT_AMBIENCE
	_horror_ambience.play()
	_hard_drive_boot.play()
	await get_tree().create_timer(1.0).timeout
	if modal_kind not in ROOM_VIEWS:
		base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if not session.is_ended():
		opened.clear()
		visible_apps.clear()
		_activate_app("")
	_show_emergency_mode()
	_computer_hum.volume_db = -32.0
	_computer_hum.play()
	create_tween().tween_property(_computer_hum, "volume_db", COMPUTER_HUM_DB, 0.65)
	screen.queue_free()
	rebooting = false


func _show_emergency_mode() -> void:
	var wash := ColorRect.new()
	wash.name = "EmergencyDisplay"
	wash.color = Color(0.56, 0.025, 0.015, 0.34)
	wash.z_index = 12
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_content.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#321715")
	plate.border_color = Color("#d97060")
	plate.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		plate.set_content_margin(side, 6)
	banner.add_theme_stylebox_override("panel", plate)
	wash.add_child(banner)
	TerminalUI.place(banner, (size.x - 236.0) * 0.5, 21, 236, 32)
	var label := TerminalUI.timestamp(banner, "АВАРИЙНЫЙ РЕЖИМ")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("#ffc4b8"))

	var fade := create_tween()
	fade.tween_interval(EMERGENCY_DISPLAY_SECONDS)
	fade.tween_property(wash, "modulate:a", 0.0, 0.45)
	fade.tween_callback(func() -> void:
		wash.hide()
		wash.queue_free()
		_reboot_recovery = false
		if shutting_down:
			return
		phone.stream_paused = false
		_voice.stream_paused = false
		if night != null:
			night.try_scheduled_call()
	)


func _shutdown() -> void:
	if shutting_down:
		return
	shutting_down = true
	clock_timer.stop()
	save_automatically()
	phone.stop()
	_voice.stop()
	_stop_fatigue()
	var interface := [base, _notifications, _call_panel, _door_alarm, _guide, modal, _power_tint,
		screen_content.get_node_or_null("EmergencyDisplay")]
	var fade := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for layer: CanvasItem in interface:
		if is_instance_valid(layer) and layer.visible:
			fade.tween_property(layer, "modulate:a", 0.0, 0.32)
	await fade.finished
	for layer: CanvasItem in interface:
		if is_instance_valid(layer):
			layer.hide()
	_close_dialog(false)
	_play_cue("computer_power_off")
	var tween := create_tween()
	tween.tween_property(screen_content, "modulate", Color(0.44, 0.62, 0.51), 0.26)
	tween.tween_property(screen_content, "scale:y", 0.004, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(_shutdown_line)
	tween.tween_interval(0.73)
	await tween.finished
	stop_audio()
	shutdown_finished.emit()


func _shutdown_line() -> void:
	screen_content.hide()
	var line := ColorRect.new()
	line.color = Color("#c3e8bd")
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	TerminalUI.place(line, size.x * 0.0875, size.y * 0.5 - 1.0, size.x * 0.825, 2)
	var fade := create_tween()
	fade.tween_property(line, "modulate:a", 0.0, 0.19)
	fade.tween_callback(line.queue_free)


func _build_audio() -> void:
	_voice = _player(&"Effects")
	_phone_voices["boss"] = _voice_variants([
		preload("res://assets/audio/dispatch/phone_murmur_boss_a.wav"),
		preload("res://assets/audio/dispatch/phone_murmur_boss_b.wav"),
	])
	_phone_voices["male"] = preload("res://assets/audio/dispatch/phone_murmur_male.wav")
	_phone_voices["female"] = _voice_variants([
		preload("res://assets/audio/dispatch/phone_murmur_female_a.wav"),
		preload("res://assets/audio/dispatch/phone_murmur_female_b.wav"),
	])
	_notice_audio = _player(&"Effects", -2.0)
	_notice_audio.stream = _cue("chat_incoming")
	effects = _player(&"Effects")
	_activity_audio = _player(&"Effects", -9.0)
	_consumption_audio = _player(&"Effects", -5.0)
	_hard_drive_boot = _player(&"Effects", -10.0)
	_hard_drive_boot.stream = _cue("hard_drive_boot")
	_courier_knock = _player(&"Effects", -10.0)
	_courier_knock.stream = _cue("courier_knock_distant")
	_office_knock = _player(&"Effects", -10.0)
	_office_knock.stream = preload("res://assets/audio/dispatch/office_door_knock.mp3")
	_fatigue_audio = _player(&"Effects", -16.0)
	_horror = _player(&"Effects", -2.0)
	_horror_ambience = _player(&"Ambience", -5.0)
	ui_click = _player(&"Effects", -3.0)
	ui_click.stream = CLICK
	phone = _player(&"Effects", -3.0)
	wind = _player(&"Ambience", OUTSIDE_WIND_DB)
	wind.stream = _cue("winter_wind_loop")
	wind.play()
	_computer_hum = _player(&"Ambience", -32.0)
	_computer_hum.stream = _cue("computer_running_loop")
	_computer_hum.play()
	_ceiling_light = _player(&"Ambience", -42.0)
	_ceiling_light.stream = _cue("ceiling_light_loop")
	_ceiling_light.play()
	var room_fade := create_tween().set_parallel()
	room_fade.tween_property(_computer_hum, "volume_db", COMPUTER_HUM_DB, 0.9)
	room_fade.tween_property(_ceiling_light, "volume_db", CEILING_LIGHT_DB, 0.9)


func _voice_variants(clips: Array[AudioStream]) -> AudioStreamRandomizer:
	var murmurs := AudioStreamRandomizer.new()
	murmurs.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	for index in range(clips.size()):
		murmurs.add_stream(index, clips[index])
	return murmurs


func _play_phone_voice() -> void:
	var clip: AudioStream = _phone_voices.get(session.call.get("voice", "male"), _phone_voices["male"])
	if _voice.stream != clip or not _voice.playing:
		_voice.stream = clip
	_voice.play()


func stop_audio() -> void:
	_stop_fatigue()
	for player in [effects, ui_click, phone, wind, _computer_hum, _ceiling_light, _consumption_audio,
			_hard_drive_boot, _courier_knock, _office_knock, _voice, _notice_audio, _horror, _horror_ambience, _activity_audio]:
		player.stop()


func _player(bus: StringName, volume: float = 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = volume
	add_child(player)
	return player


func _button(parent: Node, caption: String, action: Callable, kind: String = "",
		pictogram: String = "", height: int = 32, icon_size: int = 16) -> Button:
	var result := TerminalUI.button(parent, caption, action, kind, pictogram, height, icon_size)
	result.button_down.connect(_click)
	return result


func _connect_page_audio(app_page: Control) -> void:
	for button: Button in app_page.find_children("*", "Button", true, false):
		if not button.button_down.is_connected(_click):
			button.button_down.connect(_click)


func _click() -> void:
	ui_click.play()


func _cue(filename: String) -> AudioStream:
	return load(SOUND_PATH + filename + ".wav") as AudioStream


func _play_cue(filename: String) -> void:
	effects.stream = _cue(filename)
	effects.play()
