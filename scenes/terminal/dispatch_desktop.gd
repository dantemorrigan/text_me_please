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
const EMERGENCY_DISPLAY_SECONDS := 3.0
const MOBILE_LAYOUT := preload("res://scenes/mobile_layout.gd")
const DesktopAudio := preload("res://scenes/terminal/desktop/desktop_audio.gd")
const DesktopCallPanel := preload("res://scenes/terminal/desktop/desktop_call_panel.gd")
const DesktopRoom := preload("res://scenes/terminal/desktop/desktop_room.gd")
const DesktopNotices := preload("res://scenes/terminal/desktop/desktop_notices.gd")
const DesktopFatigue := preload("res://scenes/terminal/desktop/desktop_fatigue.gd")
const DesktopDeveloper := preload("res://scenes/terminal/desktop/desktop_developer.gd")
const DesktopSaves := preload("res://scenes/terminal/desktop/desktop_saves.gd")
const DesktopDialogs := preload("res://scenes/terminal/desktop/desktop_dialogs.gd")
const DesktopCaseForms := preload("res://scenes/terminal/desktop/desktop_case_forms.gd")
const GAME_MINUTE_SECONDS := 10.0
const DESKTOP_MARGIN := 18.0
const CALL_WIDTH := DesktopCallPanel.CALL_WIDTH
const CALL_TRANSCRIPT_MAX_HEIGHT := DesktopCallPanel.CALL_TRANSCRIPT_MAX_HEIGHT
const TASKBAR_HEIGHT := 50.0
const TASKBAR_BUTTON_HEIGHT := 34
const STAND_BUTTON_WIDTH := 189.0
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
var audio: DesktopAudio
var calls: DesktopCallPanel
var room: DesktopRoom
var notices: DesktopNotices
var fatigue: DesktopFatigue
var developer: DesktopDeveloper
var saves: DesktopSaves
var dialogs: DesktopDialogs
var forms: DesktopCaseForms
var shop_account: ShopAccount
var play_night_one := false
var johnny_angry := false
var carried_cases: Array[Dictionary] = []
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
var clock_timer: Timer
var _night_tip: PanelContainer
var _night_tip_text: Label
var _continue_brief: Button
var _skip_brief: Button
var _fatigue_vision: FatigueVision
var _microsleep := false
var _notifications: DispatchNotifications
var _taskbar_apps: Array[String] = []
var _guide: DispatchGuide
var _safe_rect: Rect2
var _office_knock: AudioStreamPlayer:
	get: return audio.office_knock
var _fatigue_audio: AudioStreamPlayer:
	get: return audio.fatigue
var _call_panel: PanelContainer:
	get: return calls.panel
var _call_actions: HFlowContainer:
	get: return calls.actions
var _call_transcript: VBoxContainer:
	get: return calls.transcript
var _door_alarm: PanelContainer:
	get: return room.door_alarm
var _door_alarm_hint: Label:
	get: return room.door_alarm_hint
var _door_alarm_progress: ProgressBar:
	get: return room.door_alarm_progress
var _guide_refresh_queued := false


func _init() -> void:
	audio = DesktopAudio.new(self)
	calls = DesktopCallPanel.new(self)
	room = DesktopRoom.new(self)
	notices = DesktopNotices.new(self)
	fatigue = DesktopFatigue.new(self)
	developer = DesktopDeveloper.new(self)
	saves = DesktopSaves.new(self)
	dialogs = DesktopDialogs.new(self)
	forms = DesktopCaseForms.new(self)
var _office_view: OfficeDoorView
var _room_activity: ShiftActivity
var _room_view: DispatchRoomView
var _scare: AttackerScare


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
	session.ringing_reminded.connect(calls.show)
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
	room.build_door_alarm()
	_build_system_menu()
	audio.build()
	calls.build()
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
	personal_inbox.message_received.connect(notices.receive_personal_message)
	personal_inbox.thread_deleted.connect(audio.play_cue.bind("computer_power_off"))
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
			second.lock_load_changed.connect(_update_line_status)
			if second is NightFour:
				(second as NightFour).final_message_due.connect(personal_inbox.offer_final_blue_cat_message)
				(second as NightFour).intercom_changed.connect(dialogs.refresh_intercom)
			night = second
			session.date = "01/%02d/1999" % (16 + shop_account.shift)
			room.bind_night(second)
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
		night.can_show_vision = fatigue.can_show_vision
		apps.night = night
		add_child(night)
		if restoring:
			night.restore(loaded_shift.night)
		night.presentation_changed.connect(_refresh_night)
		night.doze.connect(fatigue.doze)
		night.misperception.connect(fatigue.play_misperception)
		night.supply_warning.connect(notices.post_supply_warning)
		night.supply_used.connect(audio.play_supply_sound)
		if night is NightTwo:
			night.personal_message_due.connect(personal_inbox.offer_crash_photo)
		else:
			night.personal_message_due.connect(personal_inbox.offer)
		session.changed.connect(_refresh_night)
		shop_account.changed.connect(_refresh_night)
	if night != null:
		saves.capture_night_start(loaded_shift)
	session.clock_changed.connect(_update_clock)
	session.clock_changed.connect(_update_shop)
	session.changed.connect(_refresh_page)
	session.shift_ended.connect(_show_handoff)
	_notifications.bind_calls(session.connect_call, session.decline_call)
	_notifications.updated.connect(_update_notification_tasks)
	_notifications.opened.connect(notices.open)
	_notifications.chime.connect(audio.notice.play)
	if _guide != null:
		_notifications.center_visibility_changed.connect(_refresh_guide)
	session.notice.connect(notices.post)
	session.case_closed.connect(notices.clear_case)
	session.call_changed.connect(calls.call_changed)
	session.phone_line_received.connect(audio.play_phone_voice)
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
	surveillance.door_actuated.connect(room.on_door_actuated)
	surveillance.changed.connect(notices.notify_camera_faults)
	shop_account.changed.connect(notices.notify_deliveries)
	resized.connect(refresh_screen_layout)
	refresh_screen_layout()
	_update_clock()
	if restoring:
		_restore_desktop(loaded_shift.desktop)
	else:
		_activate_app("")
	if night != null:
		night.begin()
		room.begin_night()
		_refresh_night()
	if night is NightThree and night.automatic_story:
		session.clock_changed.connect(personal_inbox.update_blue_cat)
	if DesktopDeveloper.available():
		_developer_lab = DeveloperLab.new()
		_developer_lab.desktop = self
		add_child(_developer_lab)
	if restoring:
		calls.call_changed()
		replies.restore(loaded_shift.replies)
		for index in range(SurveillanceSystem.CHANNELS.size()):
			if loaded_shift.cameras.signals[index] == SurveillanceSystem.SignalState.RESTARTING:
				room.restart_camera(index)
		loaded_shift = {}
	if saving_enabled:
		saves.bind_autosave()
		if not restoring:
			saves.save_automatically()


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
	if is_instance_valid(_modal_center):
		_fit_to_safe_rect(_modal_center)
	if modal_kind == "developer":
		_developer_lab.fit(_safe_rect.size)
	room.set_usable_rect(_safe_rect)
	calls.fit()
	room.layout_door_alarm()
	if _guide != null:
		_guide.usable_rect = _safe_rect
		queue_guide_refresh()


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
			notices.clear_case(record.id)
	notices.restore(data)
	if session.is_ended():
		_show_handoff(false)
	else:
		_activate_app(data.active_app if APP_ICONS.has(data.active_app) else "")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_instance_valid(_scare):
		return
	if shutting_down or (rebooting and modal_kind not in ROOM_VIEWS) or _microsleep:
		get_viewport().set_input_as_handled()
		return
	if not rebooting and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6 \
			and DesktopDeveloper.available():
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
			room.return_to_desk()
		elif modal_kind == "break_room":
			_room_activity.go_back()
		else:
			room.move_to("room")
	elif is_instance_valid(modal):
		_close_dialog()
	elif main_popup.visible:
		_toggle_main()
	elif _call_panel.visible:
		calls.hide()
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


func save_automatically() -> void:
	saves.save_automatically()


func restart_checkpoint() -> Dictionary:
	return saves.night_start.duplicate(true)


func _save_data() -> Dictionary:
	return saves.save_data()


func _developer_available() -> bool:
	return DesktopDeveloper.available()


func _developer_clock_tools(body: VBoxContainer) -> void:
	developer.clock_tools(body)


func _developer_finish_shift() -> void:
	developer.finish_shift()


func _doze(deep: bool) -> void:
	fatigue.doze(deep)


func _can_show_fatigue_vision(kind: NightOne.FatigueCue) -> bool:
	return fatigue.can_show_vision(kind)


func _play_misperception(kind: NightOne.FatigueCue) -> void:
	fatigue.play_misperception(kind)


func _stop_fatigue() -> void:
	fatigue.stop()


func _open_dialog(kind: String, context: Dictionary) -> void:
	dialogs.open(kind, context)


func _close_dialog(restore_focus: bool = true) -> void:
	dialogs.close(restore_focus)


func _referral_reason(case_id: String) -> String:
	return forms.referral_reason(case_id)


func _move_in_room(destination: String) -> void:
	room.move_to(destination)


func _return_from_room() -> void:
	room.return_to_desk()


func _restart_camera(index: int) -> void:
	room.restart_camera(index)


func _open_notification(app: String, target: String) -> void:
	notices.open(app, target)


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
				camera_view.preview_upgrade = developer.camera_preview
				if night is NightTwo:
					camera_view.night_two = night as NightTwo
				camera_view.restart_requested.connect(room.restart_camera)
				camera_view.order_received.connect(notices.on_order_received)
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
				shop_view.cameras_requested.connect(notices.open_delivery_camera)
				shop_view.rendered.connect(_connect_page_audio.bind(shop_view))
				if night != null:
					shop_view.rendered.connect(_refresh_night, CONNECT_DEFERRED)
				page.add_child(shop_view)
		"":
			pass
		_:
			apps.render(active_app, page)
	queue_guide_refresh()


func _update_shop() -> void:
	var third := night as NightThree
	if not session.is_ended() and (third == null or not third.arrival_blocked()):
		shop_account.update_deliveries(session.minute, night is NightFour)
	if modal_kind == "shop_checkout" and is_instance_valid(shop_confirm):
		var problem := shop_account.checkout_problem(session.minute)
		shop_confirm.disabled = not problem.is_empty()
		shop_confirmation_error.text = problem


func _notification_tasks() -> Array[String]:
	var tasks := opened.duplicate()
	for app in _notifications.unread:
		if APP_ICONS.has(app) and app not in tasks:
			tasks.append(app)
	return tasks


func _update_notification_tasks() -> void:
	if _notification_tasks() != _taskbar_apps:
		_refresh_taskbar()
		queue_guide_refresh()


func _build_wallpaper() -> void:
	if not WALLPAPERS.has(wallpaper_id):
		wallpaper_id = DEFAULT_WALLPAPER
	wallpaper = TextureRect.new()
	wallpaper.texture = DesktopDialogs.wallpaper_texture(wallpaper_id)
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_content.add_child(wallpaper)
	wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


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
		fatigue.build()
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
	if DesktopDeveloper.available():
		var developer_item := _button(items, "Режим разработчика…", _open_dialog.bind("developer", {}), "", "developer")
		developer_item.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
		room.refresh_power()
	_close_dialog(false)
	_notifications.close_center()
	fatigue.stop()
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
	calls.hide()
	clock_timer.paused = true
	if not preview:
		fatigue.stop()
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
			calls.show()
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


func _show_brief_app(app: String) -> void:
	night.demo_viewed = true
	calls.hide()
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
		calls.show()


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
	if is_instance_valid(_room_activity) and _room_activity.generator_practice and not room.generator_practice_active():
		_room_activity.finish_practice()
	if night is NightTwo:
		room.refresh_power()
		_update_line_status()
	_stand_button.disabled = session.is_ended()
	room.refresh_status()
	room.update_door_alarm()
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
	queue_guide_refresh()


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
				elif room.generator_practice_active():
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


## Refreshes the tutorial pointer once at the end of the frame, however many changes asked for it.
func queue_guide_refresh() -> void:
	if _guide == null or _guide_refresh_queued:
		return
	_guide_refresh_queued = true
	_flush_guide_refresh.call_deferred()


func _flush_guide_refresh() -> void:
	_guide_refresh_queued = false
	_refresh_guide()


func _guide_target(parent: Node, key: String) -> Control:
	for item: Control in parent.find_children("*", "Control", true, false):
		if item.get_meta("guide_target", "") == key and item.is_visible_in_tree():
			if item is BaseButton and item.disabled:
				continue
			return item
	return null


func _return_title() -> void:
	_close_dialog(false)
	saves.save_automatically()
	stop_audio()
	return_to_title.emit()


func _reboot_terminal() -> void:
	if rebooting or shutting_down:
		return
	rebooting = true
	_reboot_recovery = true
	_notifications.close_center()
	fatigue.stop()
	if modal_kind not in ROOM_VIEWS:
		_close_dialog(false)
	main_popup.hide()
	base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	audio.phone.stream_paused = true
	audio.voice.stream_paused = true
	audio.computer_hum.stop()
	audio.horror.stream = DesktopAudio.REBOOT_CUT
	audio.horror.play()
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
	audio.horror_ambience.stream = DesktopAudio.REBOOT_AMBIENCE
	audio.horror_ambience.play()
	audio.hard_drive_boot.play()
	await get_tree().create_timer(1.0).timeout
	if modal_kind not in ROOM_VIEWS:
		base.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if not session.is_ended():
		opened.clear()
		visible_apps.clear()
		_activate_app("")
	_show_emergency_mode()
	audio.computer_hum.volume_db = -32.0
	audio.computer_hum.play()
	create_tween().tween_property(audio.computer_hum, "volume_db", DesktopAudio.COMPUTER_HUM_DB, 0.65)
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
		audio.phone.stream_paused = false
		audio.voice.stream_paused = false
		if night != null:
			night.try_scheduled_call()
	)


func _shutdown() -> void:
	if shutting_down:
		return
	shutting_down = true
	clock_timer.stop()
	saves.save_automatically()
	audio.phone.stop()
	audio.voice.stop()
	fatigue.stop()
	var interface := [base, _notifications, _call_panel, _door_alarm, _guide, modal, room.power_tint,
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
	audio.play_cue("computer_power_off")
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


func stop_audio() -> void:
	fatigue.stop()
	audio.stop_all()


func _button(parent: Node, caption: String, action: Callable, kind: String = "",
		pictogram: String = "", height: int = 32, icon_size: int = 16) -> Button:
	var result := TerminalUI.button(parent, caption, action, kind, pictogram, height, icon_size)
	result.button_down.connect(audio.click)
	return result


func _connect_page_audio(app_page: Control) -> void:
	for button: Button in app_page.find_children("*", "Button", true, false):
		if not button.button_down.is_connected(audio.click):
			button.button_down.connect(audio.click)

