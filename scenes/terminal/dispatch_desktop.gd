class_name DispatchDesktop
extends Control

signal return_to_title
signal restart_night_requested
signal next_night_requested
signal shutdown_finished
signal wallpaper_changed(id: String)
signal developer_night_requested(number: int, automatic: bool, queues: Dictionary)
## Esc in the middle of the room (or with nothing to step back from), P, or the system menu item.
signal pause_requested

const APP_ICONS := {
	"Dispatch": "chat", "Crews": "crew", "Directory": "address",
	"Shift Log": "log", "Police Line": "police", "Cameras": "camera", "Monitoring": "gauge", "Shop": "shop", "End of Shift": "check",
}
const TERMINAL_OS_LOGO := preload("res://assets/terminal/branding/terminal_os.png")
const FALLSBORO_SERVICE_LOGO := preload("res://assets/terminal/branding/fallsboro_emergency_service.png")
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
const DesktopNight := preload("res://scenes/terminal/desktop/desktop_night.gd")
const DesktopSystem := preload("res://scenes/terminal/desktop/desktop_system.gd")
const DesktopTaskbar := preload("res://scenes/terminal/desktop/desktop_taskbar.gd")
const DesktopPages := preload("res://scenes/terminal/desktop/desktop_pages.gd")
const DesktopMonitor := preload("res://scenes/terminal/desktop/desktop_monitor.gd")
const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")
const GAME_MINUTE_SECONDS := 10.0
const DESKTOP_MARGIN := 18.0
const CALL_WIDTH := DesktopCallPanel.CALL_WIDTH
const CALL_TRANSCRIPT_MAX_HEIGHT := DesktopCallPanel.CALL_TRANSCRIPT_MAX_HEIGHT
const ROOM_VIEWS := ["room", "desk", "generator", "break_room", "office_door"]
const SIDE_ACTIVITIES := ROOM_VIEWS + ["snake"]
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
# Helpers that hold the desktop's behaviour; see scenes/terminal/desktop/.
var audio: DesktopAudio
var calls: DesktopCallPanel
var room: DesktopRoom
var notices: DesktopNotices
var fatigue: DesktopFatigue
var developer: DesktopDeveloper
var saves: DesktopSaves
var dialogs: DesktopDialogs
var forms: DesktopCaseForms
var briefing: DesktopNight
var system: DesktopSystem
var taskbar: DesktopTaskbar
var pages: DesktopPages
var monitor: DesktopMonitor
var keys: DesktopKeys
var shop_account: ShopAccount
var play_night_one := false
var johnny_angry := false
var carried_cases: Array[Dictionary] = []
var _stand_button: Button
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
var developer_settings: Dictionary = {}
var _developer_lab: DeveloperLab
var _city_map: CityMapView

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
var _fatigue_vision: FatigueVision
var _microsleep := false
var _notifications: DispatchNotifications
var _guide: DispatchGuide
var _safe_rect: Rect2
var _office_view: OfficeDoorView
var _room_activity: ShiftActivity
var _room_view: DispatchRoomView
var _scare: AttackerScare
# Read-only views of helper state, kept for the developer lab and the regression tests.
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
	briefing = DesktopNight.new(self)
	system = DesktopSystem.new(self)
	taskbar = DesktopTaskbar.new(self)
	pages = DesktopPages.new(self)
	monitor = DesktopMonitor.new(self)
	keys = DesktopKeys.new(self)


func _ready() -> void:
	var restoring := not loaded_shift.is_empty()
	if restoring:
		session.restore(loaded_shift.session)
		surveillance.restore(loaded_shift.cameras)
	theme = TerminalUI.make_theme()
	add_to_group(GameSettings.DISPLAY_GROUP)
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
	taskbar.build()
	room.build_door_alarm()
	taskbar.build_system_menu()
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
			pages.refresh()
	)
	personal_inbox.message_received.connect(notices.receive_personal_message)
	personal_inbox.thread_deleted.connect(audio.play_cue.bind("computer_power_off"))
	personal_inbox.reboot_requested.connect(system.reboot_terminal)
	if play_night_one:
		briefing.create_night(restoring)
	if night != null:
		saves.capture_night_start(loaded_shift)
	session.clock_changed.connect(taskbar.update_clock)
	session.clock_changed.connect(pages.update_shop)
	session.clock_changed.connect(monitor.record)
	session.changed.connect(pages.refresh)
	session.shift_ended.connect(system.show_handoff)
	_notifications.bind_calls(session.connect_call, session.decline_call)
	_notifications.updated.connect(taskbar.update_notification_tasks)
	_notifications.opened.connect(notices.open)
	_notifications.chime.connect(audio.play_notice)
	if _guide != null:
		_notifications.center_visibility_changed.connect(briefing.refresh_guide)
	session.notice.connect(notices.post)
	session.resident_message_received.connect(notices.receive_resident_message)
	session.case_closed.connect(notices.clear_case)
	session.call_changed.connect(calls.call_changed)
	session.phone_line_received.connect(audio.play_phone_voice)
	apps.open_application.connect(open_app)
	apps.request_modal.connect(_open_dialog)
	apps.map_requested.connect(open_city_map)
	apps.rendered.connect(_connect_page_audio)
	if night != null:
		apps.rendered.connect(func(_page: Control) -> void: briefing.refresh_night.call_deferred())
	apps.channel_opened.connect(_notifications.mark_read)
	var replies := DispatchReplies.new()
	replies.session = session
	replies.night = night
	if night != null:
		night.resident_busy = replies.thread_busy
	apps.replies = replies
	add_child(replies)
	replies.bind()
	replies.busy_changed.connect(_on_reply_busy_changed)
	surveillance.door_actuated.connect(room.on_door_actuated)
	surveillance.changed.connect(notices.notify_camera_faults)
	shop_account.changed.connect(notices.notify_deliveries)
	resized.connect(refresh_screen_layout)
	refresh_screen_layout()
	taskbar.update_clock()
	if restoring:
		_restore_desktop(loaded_shift.desktop)
	else:
		_activate_app("")
	if night != null:
		night.begin()
		room.begin_night()
		briefing.refresh_night()
	_build_city_map()
	var returned := shop_account.unclaimed_notice()
	if not restoring and not returned.is_empty():
		notices.post("Shop", "orders", returned.title, returned.detail)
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
	taskbar.layout()
	if is_instance_valid(_modal_center):
		_fit_to_safe_rect(_modal_center)
	if modal_kind == "developer":
		_developer_lab.fit(_safe_rect.size)
	room.set_usable_rect(_safe_rect)
	calls.fit()
	room.layout_door_alarm()
	if _guide != null:
		_guide.usable_rect = _safe_rect
		briefing.queue_guide_refresh()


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
		if record.status == "Closed" and record.get("resolution", "") not in ["resolved", "failed", "expired"]:
			notices.clear_case(record.id)
	notices.restore(data)
	if session.is_ended():
		system.show_handoff(false)
	else:
		_activate_app(data.active_app if APP_ICONS.has(data.active_app) else "")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_instance_valid(_scare):
		return
	var locked := shutting_down or (rebooting and modal_kind not in ROOM_VIEWS) or _microsleep
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if locked or not escape_step():
			request_pause()
		return
	if locked:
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
	if keys.handle(event):
		get_viewport().set_input_as_handled()
		return
	# Digits belong to the apps now, so the Cameras window switches feeds with ← / →.
	if active_app == "Cameras" and not is_instance_valid(modal) and not main_popup.visible:
		if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT] \
				and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			var count := SurveillanceSystem.CHANNELS.size()
			surveillance.select(posmod(surveillance.selected + (1 if event.keycode == KEY_RIGHT else -1), count))
			get_viewport().set_input_as_handled()
			return


## Pausing is refused only while the jump scare plays or the computer shuts down for good.
func can_pause() -> bool:
	return is_visible_in_tree() and not shutting_down and not is_instance_valid(_scare)


func request_pause() -> void:
	if can_pause():
		main_popup.hide()
		pause_requested.emit()


## Re-reads translated captions after the language was switched from the pause menu.
## Text size changed in Settings (GameSettings.DISPLAY_GROUP): new base font, open pages rebuilt.
func apply_display_settings() -> void:
	theme.default_font_size = GameSettings.font(15)
	refresh_language()
	# Keys may have been reassigned (KeyBindings): buttons in the room and the hints follow.
	DesktopKeys.refresh_captions(modal)
	room.update_door_alarm()


## A crew or police chat started or finished waiting for its answer: redraw the page or the
## phone panel whose send buttons depend on it (DispatchReplies.thread_busy).
func _on_reply_busy_changed(thread: String) -> void:
	if thread.begins_with("phone/") or thread.begins_with("resident-call/"):
		if _call_panel.visible:
			calls.call_changed()
	elif (thread == "police" and active_app == "Police Line") \
			or (thread == "crew/" + apps.selected_crew and active_app == "Crews") \
			or (thread == "case/" + apps.selected_case and active_app == "Dispatch"):
		pages.refresh()


func refresh_language() -> void:
	if not active_app.is_empty():
		window_title.text = tr(active_app)
	taskbar.update_clock()
	taskbar.refresh_taskbar()
	pages.refresh()


## Esc goes one step back and returns false when there is nowhere left to go (then it pauses):
## notifications / dialog / menu / call → every window minimised → up from the desk into the room;
## at the door, generator, supplies or the desk top → back to the middle of the room (the peephole,
## cupboard or a mug in hand is put away first); in the middle of the room → pause.
func escape_step() -> bool:
	if _notifications.center_is_open():
		_notifications.close_center(true)
	elif modal_kind in ROOM_VIEWS:
		match modal_kind:
			"room":
				return false
			"office_door":
				if is_instance_valid(_office_view):
					_office_view.step_back()
			"generator", "break_room":
				if is_instance_valid(_room_activity):
					_room_activity.go_back()
			_:
				room.move_to("room")
	elif is_city_map_open():
		close_city_map()
	elif is_instance_valid(modal):
		_close_dialog()
	elif main_popup.visible:
		taskbar.toggle_main()
	elif _call_panel.visible:
		calls.hide()
	elif not active_app.is_empty():
		taskbar.minimise_all()
	elif _can_stand_up():
		_open_dialog("room", {})
	else:
		return false
	return true


## Esc on the empty desktop gets up only where the "Leave the desk" button would.
func _can_stand_up() -> bool:
	return is_instance_valid(_stand_button) and _stand_button.is_visible_in_tree() and not _stand_button.disabled \
		and not session.is_ended() and not rebooting


func android_back() -> void:
	if is_instance_valid(_scare) or shutting_down:
		return
	if _microsleep or (rebooting and modal_kind not in ROOM_VIEWS):
		request_pause()
		return
	if not escape_step():
		request_pause()


func open_app(app_name: String) -> void:
	if not APP_ICONS.has(app_name) or shutting_down:
		return
	if is_city_map_open():
		close_city_map()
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
	# The shift summary holds the way to the next night: closing it only minimises it, so its
	# taskbar button stays.
	if active_app != "End of Shift":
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
	pages.refresh()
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
	taskbar.refresh_taskbar(true)
	if night != null:
		briefing.refresh_night()


func _build_city_map() -> void:
	_city_map = CityMapView.new()
	_city_map.session = session
	_city_map.night = night
	_city_map.clock_timer = clock_timer
	_city_map.notifications = _notifications
	_city_map.reboot_recovery_check = func() -> bool: return system.reboot_recovery
	_city_map.z_index = 18
	_city_map.close_requested.connect(close_city_map)
	_city_map.open_case_requested.connect(func(case_id: String) -> void:
		apps.show_case(case_id, false)
		open_app("Dispatch")
		_notifications.mark_read("Dispatch", "case/" + case_id)
	)
	_city_map.answer_call_requested.connect(session.connect_call)
	_city_map.open_crew_requested.connect(func(crew_id: String) -> void:
		apps.selected_crew = crew_id
		open_app("Crews")
		_notifications.mark_read("Crews", crew_id)
	)
	_city_map.open_police_requested.connect(open_app.bind("Police Line"))
	add_child(_city_map)
	_city_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(_city_map, _notifications.get_index())


func is_city_map_open() -> bool:
	return is_instance_valid(_city_map) and _city_map.visible


func open_city_map() -> void:
	if shutting_down or rebooting or _microsleep or is_instance_valid(_scare) or is_instance_valid(modal) or not is_instance_valid(_city_map):
		return
	_notifications.close_center()
	main_popup.hide()
	_city_map.open_map()
	briefing.refresh_guide()
	audio.click()


func close_city_map() -> void:
	if not is_city_map_open():
		return
	_city_map.close_map()
	briefing.queue_guide_refresh()
	audio.click()


func toggle_city_map() -> void:
	if is_city_map_open():
		close_city_map()
	else:
		open_city_map()


# --- Delegates kept for main_menu.gd, developer_lab.gd and tests ------------------------------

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


func _show_brief_app(app: String) -> void:
	briefing.show_brief_app(app)


func _show_attacker(outfit: String, animate: bool, preview: bool) -> void:
	system.show_attacker(outfit, animate, preview)


func _reboot_terminal() -> void:
	system.reboot_terminal()


func _refresh_taskbar(focus_active: bool = false) -> void:
	taskbar.refresh_taskbar(focus_active)


func _show_workspace() -> void:
	taskbar.show_workspace()


func _move_in_room(destination: String) -> void:
	room.move_to(destination)


func _return_from_room() -> void:
	room.return_to_desk()


func _restart_camera(index: int) -> void:
	room.restart_camera(index)


func _open_notification(app: String, target: String) -> void:
	notices.open(app, target)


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

