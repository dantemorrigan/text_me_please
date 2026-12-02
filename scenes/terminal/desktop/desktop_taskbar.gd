extends RefCounted
## Desktop chrome: wallpaper, launcher icons, the application window frame, the taskbar with its
## clock and line status, and the system ("Main") menu.

const DesktopDialogs := preload("res://scenes/terminal/desktop/desktop_dialogs.gd")
const DesktopDeveloper := preload("res://scenes/terminal/desktop/desktop_developer.gd")
const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")
const TASKBAR_HEIGHT := 50.0
const TASKBAR_BUTTON_HEIGHT := 34
const TOUCH_TRAY_EXTRA := 12.0
## Touch screens (TouchUI) get a taller taskbar so every button takes a fingertip.
const TOUCH_TASKBAR_HEIGHT := 56.0
const TOUCH_BUTTON_HEIGHT := 44
const TOUCH_PAUSE_SIZE := Vector2(52, 46)
const STAND_BUTTON_MIN_WIDTH := 150.0
const STAND_BUTTON_MAX_WIDTH := 214.0
const MIN_TILE_WIDTH := 22.0
const MAX_TILE_WIDTH := 44.0
const CLOCK_WIDTH := 171.0
const SHOW_DESKTOP_WIDTH := 30.0
const NEEDS_WIDTH := 136.0
const MARGIN := DispatchDesktop.DESKTOP_MARGIN

var snake_button: Button
var needs_tray: Button
## Launcher shortcuts by app, so a night can hide apps it has not introduced yet.
var shortcuts: Dictionary[String, Button] = {}
## The night each app is introduced in. Apps not listed are there from the first night.
const APP_FIRST_NIGHT := {"Police Line": 2, "Shop": 2, "Monitoring": 2}
var needs_gauge: NeedsGauge

var _desktop: DispatchDesktop
var _workspace_button: Button
var _slots_width := 0.0
var _apps: Array[String] = []
## "Show desktop" at the right end of the taskbar; remembers what it hid so a second press restores it.
var show_desktop_button: Button
var _hidden_windows: Array[String] = []
var _hidden_active := ""
## One line of keyboard help above the taskbar, shown with the launcher.
var keys_hint: Label
## Touch screens only: ❚❚ on the taskbar at the desk; over a room view it floats in the top-right
## corner of the safe area (the rooms cover the taskbar). Esc / Space do this on a keyboard.
var touch_pause: Button


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


static func bar_height() -> float:
	return TOUCH_TASKBAR_HEIGHT if TouchUI.active() else TASKBAR_HEIGHT


static func button_height() -> int:
	return TOUCH_BUTTON_HEIGHT if TouchUI.active() else TASKBAR_BUTTON_HEIGHT


static func show_desktop_width() -> float:
	return SHOW_DESKTOP_WIDTH + (TOUCH_TRAY_EXTRA if TouchUI.active() else 0.0)


func build() -> void:
	_build_wallpaper()
	var d := _desktop
	d.base = Control.new()
	d.screen_content.add_child(d.base)
	_build_launcher()
	_build_window()
	_build_taskbar()


## Places the window and taskbar for the current safe area.
func layout() -> void:
	var d := _desktop
	TerminalUI.place(d.window, MARGIN, MARGIN, d.base.size.x - 2 * MARGIN, taskbar_top() - MARGIN - 6)
	var old_width := _slots_width
	_layout_taskbar()
	if not is_equal_approx(old_width, _slots_width):
		refresh_taskbar()
	position_system_menu()
	place_touch_pause()
	TerminalUI.place(keys_hint, MARGIN + 16.0, taskbar_top() - 24.0, d.base.size.x - 2.0 * MARGIN - 32.0, 20.0)


func _build_wallpaper() -> void:
	var d := _desktop
	if not DispatchDesktop.WALLPAPERS.has(d.wallpaper_id):
		d.wallpaper_id = DispatchDesktop.DEFAULT_WALLPAPER
	d.wallpaper = TextureRect.new()
	d.wallpaper.texture = DesktopDialogs.wallpaper_texture(d.wallpaper_id)
	d.wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d.wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	d.wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.screen_content.add_child(d.wallpaper)
	d.wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_launcher() -> void:
	var d := _desktop
	var service_logo := TextureRect.new()
	service_logo.texture = DispatchDesktop.FALLSBORO_SERVICE_LOGO
	service_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	service_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	service_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.base.add_child(service_logo)
	TerminalUI.place(service_logo, 22, 22, 88, 59)
	var heading := TerminalUI.label(d.base, d.tr("FALLSBORO"), 24, true)
	TerminalUI.place(heading, 114, 24, 310, 33)
	var caption := TerminalUI.label(d.base, d.tr("Municipal Emergency Services"), 15)
	caption.modulate = TerminalUI.SOFT
	TerminalUI.place(caption, 115, 57, 400, 25)
	d.launcher = TerminalUI.column(d.base, 8)
	TerminalUI.place(d.launcher, 34, 104, 218, 325)
	for app: String in DispatchDesktop.APP_ICONS:
		if app == "End of Shift":
			continue
		var shortcut := d._button(d.launcher, d.tr(app), d.open_app.bind(app), "", DispatchDesktop.APP_ICONS[app], 46, 24)
		shortcut.alignment = HORIZONTAL_ALIGNMENT_LEFT
		shortcut.add_theme_font_override("font", TerminalUI.BOLD)
		d._notifications.add_badge(shortcut, app)
		shortcut.tooltip_text = "%s (%s)" % [d.tr(app), DesktopKeys.app_shortcut(app)]
		shortcuts[app] = shortcut
	keys_hint = TerminalUI.label(d.base, "", 13)
	keys_hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	keys_hint.modulate = TerminalUI.SOFT
	keys_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	keys_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	keys_hint.add_theme_constant_override("shadow_offset_y", 1)
	d.launcher.visibility_changed.connect(func() -> void: keys_hint.visible = d.launcher.visible and not TouchUI.active())
	keys_hint.visible = not TouchUI.active()


static func app_unlocked(app: String, night: int) -> bool:
	return night >= int(APP_FIRST_NIGHT.get(app, 1))


## Shows only the apps the current night has introduced; the developer lab sees everything.
func apply_unlocks() -> void:
	var d := _desktop
	var night := d.shop_account.shift if d.night == null or d.night.automatic_story else ShopAccount.LAST_CAMPAIGN_SHIFT
	for app: String in shortcuts:
		shortcuts[app].visible = app_unlocked(app, night)
	if d.monitor != null and is_instance_valid(d.monitor.tray):
		d.monitor.tray.visible = app_unlocked("Monitoring", night)


func _build_window() -> void:
	var d := _desktop
	d.window = TerminalUI.panel(d.base, "window", 8, 6)
	d.window.clip_contents = true
	var layout := TerminalUI.column(d.window, 5)
	var title_bar := TerminalUI.panel(layout, "titlebar", 6, 3)
	title_bar.add_theme_stylebox_override("panel", TerminalUI.window_chrome())
	var title_content := TerminalUI.row(title_bar, 5)
	d.window_icon = TextureRect.new()
	d.window_icon.custom_minimum_size = Vector2(19, 19)
	d.window_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	title_content.add_child(d.window_icon)
	d.window_title = TerminalUI.label(title_content, "", 17, true)
	d.window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.window_title.add_theme_color_override("font_color", Color("#e4f0f2"))
	# Line status sits in the title bar: the window has no separate status footer.
	d.line_status = TerminalUI.label(title_content, d.tr("LINE 1 READY"), 14)
	d.line_status.add_theme_font_override("font", TerminalUI.MONO)
	d._title_notifications = TerminalUI.row(title_content)
	# Window buttons grow on touch screens: a fingertip is wider than a mouse pointer.
	var chrome := Vector2(48, 40) if TouchUI.active() else Vector2(36, 34)
	var minimize := d._button(title_content, "", d.minimize_app, "MinimizeButton", "minimize", int(chrome.y), 24)
	minimize.custom_minimum_size.x = chrome.x
	minimize.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimize.tooltip_text = d.tr("Minimize")
	var close := d._button(title_content, "", d.close_app, "CloseButton", "close", int(chrome.y), 24)
	close.custom_minimum_size.x = chrome.x
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.tooltip_text = d.tr("Close window")
	if d.play_night_one:
		d.briefing.build_tip(layout)
	d.page = MarginContainer.new()
	d.page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.page.clip_contents = true
	layout.add_child(d.page)


## Puts the touch ❚❚ where it belongs now: on the taskbar at the desk, in the top-right corner of
## the safe area over the room views (and Snake), hidden where pausing is not offered.
func place_touch_pause() -> void:
	var d := _desktop
	if not is_instance_valid(touch_pause):
		return
	var over_room := d.modal_kind in DispatchDesktop.SIDE_ACTIVITIES
	touch_pause.visible = d.can_pause() and d.modal_kind != "developer"
	var safe := Rect2(d.base.position, d.base.size)
	if over_room:
		touch_pause.position = Vector2(safe.end.x - TOUCH_PAUSE_SIZE.x - 12.0, safe.position.y + 12.0)
	else:
		touch_pause.position = d.base.position + Vector2(show_desktop_button.position.x - TOUCH_PAUSE_SIZE.x - 4.0,
			show_desktop_button.position.y)
	touch_pause.size = Vector2(TOUCH_PAUSE_SIZE.x, TOUCH_PAUSE_SIZE.y if over_room else float(button_height()))
	# Room views are later children with their own z_index: stay in front of them for taps too.
	d.move_child(touch_pause, -1)


func taskbar_top() -> float:
	var d := _desktop
	return d.base.size.y - MARGIN - bar_height()


func _build_taskbar() -> void:
	var d := _desktop
	d._taskbar = TerminalUI.panel(d.base, "taskbar", 8, 0)
	d._taskbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.main_button = d._button(d.base, d.tr("Main"), toggle_main, "TaskButton", "", button_height())
	d.main_button.icon = DispatchDesktop.TERMINAL_OS_LOGO
	d.main_button.add_theme_constant_override("icon_max_width", 18)
	d.main_button.add_theme_constant_override("h_separation", 4)
	d.main_button.add_theme_font_override("font", TerminalUI.BOLD)
	d._task_scroll = ScrollContainer.new()
	d._task_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d._task_scroll.follow_focus = true
	d._task_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	d.base.add_child(d._task_scroll)
	d.task_buttons = TerminalUI.row(d._task_scroll, 4)
	d.call_button = d._button(d.base, "", d._open_dialog.bind("call", {}), "TaskButton", "phone", button_height())
	d.call_button.tooltip_text = d.tr("Open call")
	d.call_button.hide()
	if d.play_night_one:
		d._stand_button = d._button(d.base, d.tr("Leave the desk"), d._open_dialog.bind("room", {}), "TaskButton", "", button_height())
		d._stand_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d._stand_button.tooltip_text = d.tr("Get up from the desk and look around the room")
		d._notifications.add_badge(d._stand_button, L10n.t("Запасы"))
		d._stand_button.set_meta("guide_target", "desktop/stand")
		needs_tray = d._button(d.base, "", open_supplies, "TaskButton", "", button_height())
		needs_tray.set_meta("guide_target", "desktop/needs")
		needs_gauge = NeedsGauge.new()
		needs_tray.add_child(needs_gauge)
		needs_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		d.monitor.build_tray(d.base)
		d.fatigue.build()
	show_desktop_button = d._button(d.base, "", toggle_all_windows, "TaskButton", "desktop", button_height())
	show_desktop_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if TouchUI.active():
		# Parented to the desktop itself, not the base: it must also float over the room views.
		touch_pause = d._button(d, "", d.request_pause, "TaskButton", "pause", button_height())
		touch_pause.expand_icon = true
		touch_pause.add_theme_constant_override("icon_max_width", 22)
		touch_pause.name = "TouchPause"
		touch_pause.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		touch_pause.accessibility_name = d.tr("Pause")
		touch_pause.focus_mode = Control.FOCUS_NONE
		touch_pause.z_index = 20

	show_desktop_button.accessibility_name = d.tr("Minimise all windows")
	d._clock_well = TerminalUI.panel(d.base, "clock_well", 6, 3)
	d.clock = TerminalUI.label(d._clock_well, "", 13)
	d.clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.clock.add_theme_font_override("font", TerminalUI.MONO)


## The "Leave the desk" button is as wide as its caption plus the supplies badge, in either language.
func stand_button_width() -> float:
	var d := _desktop
	var caption_width := TerminalUI.BOLD.get_string_size(d._stand_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		d._stand_button.get_theme_font_size("font_size")).x
	return clampf(ceilf(caption_width) + 20.0 + DispatchNotifications.BADGE_WIDTH + DispatchNotifications.BADGE_GAP + 8.0,
		STAND_BUTTON_MIN_WIDTH, STAND_BUTTON_MAX_WIDTH)


func _layout_taskbar() -> void:
	var d := _desktop
	var top := taskbar_top()
	var button_y := top + (bar_height() - button_height()) * 0.5
	var desktop_left := d.base.size.x - MARGIN - 6.0 - show_desktop_width()
	# Touch: ❚❚ sits between the clock and "show desktop" (place_touch_pause puts it there).
	var clock_right := desktop_left - (TOUCH_PAUSE_SIZE.x + 4.0 if is_instance_valid(touch_pause) else 0.0)
	var clock_left := clock_right - 4.0 - CLOCK_WIDTH
	# Touch screens get wider tray buttons: the call and ⚡ buttons are too narrow for a finger.
	var touch_extra := TOUCH_TRAY_EXTRA if TouchUI.active() else 0.0
	var call_left := clock_left - 34.0 - touch_extra
	TerminalUI.place(d._taskbar, MARGIN, top, d.base.size.x - 2 * MARGIN, bar_height())
	TerminalUI.place(d.main_button, MARGIN + 8, button_y, 92, button_height())
	TerminalUI.place(d.call_button, call_left, button_y, 29 + touch_extra, button_height())
	TerminalUI.place(d._clock_well, clock_left, button_y, CLOCK_WIDTH, button_height() - 1)
	TerminalUI.place(show_desktop_button, desktop_left, button_y, show_desktop_width(), button_height())
	var task_left := d.main_button.position.x + d.main_button.size.x + 7.0
	var task_right := call_left - 4.0
	if d.play_night_one:
		var needs_left := call_left - NEEDS_WIDTH - 5.0
		var power_width: float = d.monitor.TRAY_WIDTH + touch_extra
		var power_left := needs_left - power_width - 4.0
		var stand_width := stand_button_width()
		var stand_left := power_left - stand_width - 4.0
		TerminalUI.place(needs_tray, needs_left, button_y, NEEDS_WIDTH, button_height())
		TerminalUI.place(d.monitor.tray, power_left, button_y, power_width, button_height())
		TerminalUI.place(d._stand_button, stand_left, button_y, stand_width, button_height())
		task_right = stand_left - 3.0
	_slots_width = task_right - task_left
	TerminalUI.place(d._task_scroll, task_left, button_y, _slots_width, d._taskbar.position.y + bar_height() - button_y - 1.0)


func build_system_menu() -> void:
	var d := _desktop
	d.main_popup = TerminalUI.panel(d.base, "system_menu", 8, 6)
	var items := TerminalUI.column(d.main_popup, 3)
	var pause := d._button(items, d.tr("Pause"), d.request_pause, "", "pause", 29)
	pause.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_workspace_button = d._button(items, d.tr("Desktop"), show_workspace, "", "desktop", 29)
	_workspace_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_workspace_button.hide()
	var wallpaper_button := d._button(items, d.tr("Wallpaper…"), d._open_dialog.bind("wallpaper", {}), "", "wallpaper")
	wallpaper_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	snake_button = d._button(items, d.tr("Snake"), d._open_dialog.bind("snake", {}), "", "snake", 29)
	snake_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	snake_button.visible = d.play_night_one
	d.handoff_button = d._button(items, d.tr("End of Shift"), d.open_app.bind("End of Shift"), "", "check")
	d.handoff_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	d.handoff_button.hide()
	if DesktopDeveloper.available():
		var developer_item := d._button(items, d.tr("Developer mode…"), d._open_dialog.bind("developer", {}), "", "developer")
		developer_item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if d.saving_enabled:
		var save := d._button(items, d.tr("Save shift…"), d._open_dialog.bind("save_shift", {}), "", "log")
		save.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var title := d._button(items, d.tr("Return to Title…"), d._open_dialog.bind("title", {}), "", "home")
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var off := d._button(items, d.tr("Shut Down…"), d._open_dialog.bind("shutdown", {}), "", "power")
	off.alignment = HORIZONTAL_ALIGNMENT_LEFT
	d.main_popup.minimum_size_changed.connect(position_system_menu, CONNECT_DEFERRED)
	d.main_popup.visibility_changed.connect(func() -> void:
		if d.briefing != null:
			d.briefing.queue_guide_refresh())
	position_system_menu()
	d.main_popup.hide()


## The hint above the taskbar and the "minimise all" tooltip name the keys as they are set now.
func update_key_hints() -> void:
	var d := _desktop
	if is_instance_valid(keys_hint):
		keys_hint.text = d.tr("1…8: apps · %s: Dispatch · Esc: minimise all, again to get up · %s: pause") \
			% [KeyBindings.key_name(KeyBindings.key("dispatch")), KeyBindings.key_name(KeyBindings.key("pause"))]
	if is_instance_valid(show_desktop_button):
		show_desktop_button.tooltip_text = d.tr("Minimise all windows (Esc / %s)") % KeyBindings.key_name(KeyBindings.key("minimise_all"))


func refresh_taskbar(focus_active: bool = false) -> void:
	var d := _desktop
	update_key_hints()
	TerminalUI.clear(d.task_buttons)
	_apps = _notification_tasks()
	var focus: Control = d.main_button
	var available_width := _slots_width - 4.0 * maxi(0, _apps.size() - 1)
	var preferred_widths: Array[float] = []
	var total_width := 0.0
	for app in _apps:
		var font := TerminalUI.BOLD if app == d.active_app else TerminalUI.SANS
		var label_width := font.get_string_size(d.tr(app), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var width := maxf(72, ceilf(label_width) + 20.0) + DispatchNotifications.BADGE_WIDTH
		preferred_widths.append(width)
		total_width += width
	# Few apps: full names. Too many for the slot: equal-width icon tiles that always fit.
	var compact := total_width > available_width
	var tile := clampf(floorf(available_width / maxf(1.0, _apps.size())), MIN_TILE_WIDTH, MAX_TILE_WIDTH)
	for index in range(_apps.size()):
		var app := _apps[index]
		var caption := d.tr(app)
		var task := d._button(d.task_buttons, "" if compact else caption, click_task.bind(app), "TaskButton",
			DispatchDesktop.APP_ICONS[app] if compact else "", button_height())
		if app == "Dispatch":
			task.set_meta("guide_target", "dispatch")
		if compact:
			task.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			task.expand_icon = false
			task.custom_minimum_size.x = tile
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				var box := task.get_theme_stylebox(state).duplicate() as StyleBox
				box.content_margin_left = 2.0
				box.content_margin_right = 2.0
				task.add_theme_stylebox_override(state, box)
		else:
			task.custom_minimum_size.x = preferred_widths[index]
		var shortcut := DesktopKeys.app_shortcut(app)
		task.tooltip_text = caption if shortcut.is_empty() else "%s (%s)" % [caption, shortcut]
		task.accessibility_name = caption
		if compact:
			d._notifications.add_corner_badge(task, app)
		else:
			d._notifications.add_badge(task, app, "", true, false)
		if app == d.active_app:
			TerminalUI.select(task, "task_button")
			if compact:
				task.add_theme_constant_override("h_separation", 0)
			focus = task
	if focus_active and not is_instance_valid(d.modal) and not d.rebooting and not is_instance_valid(d._scare):
		focus.grab_focus()


## A click on the window in front minimises it; any other task button brings its window forward.
func click_task(app: String) -> void:
	var d := _desktop
	if app == d.active_app and not is_instance_valid(d.modal):
		d.minimize_app()
	else:
		d.open_app(app)


## Minimises every window at once; pressed again (with nothing opened since) brings them back.
func toggle_all_windows() -> void:
	var d := _desktop
	d.main_popup.hide()
	if d.visible_apps.is_empty() and d.active_app.is_empty():
		var restore := _hidden_windows.filter(func(app: String) -> bool: return app in d.opened)
		_hidden_windows.clear()
		if restore.is_empty():
			return
		d.visible_apps.assign(restore)
		var front := _hidden_active if _hidden_active in restore else str(restore.back())
		d.open_app(front)
		return
	minimise_all()


## Esc / 0 / Ctrl+D: every window goes to the taskbar; a second 0 or Ctrl+D brings them back.
func minimise_all() -> void:
	var d := _desktop
	d.main_popup.hide()
	if d.visible_apps.is_empty() and d.active_app.is_empty():
		return
	_hidden_windows = d.visible_apps.duplicate()
	_hidden_active = d.active_app
	d.visible_apps.clear()
	d._activate_app("")


func show_workspace() -> void:
	var d := _desktop
	d.main_popup.hide()
	d._activate_app("")


func position_system_menu() -> void:
	var d := _desktop
	var height := d.main_popup.get_combined_minimum_size().y
	TerminalUI.place(d.main_popup, d.main_button.position.x, taskbar_top() - height - 4.0, 216, height)


## Mirrors the operator's needs in the tray beside the clock.
func refresh_needs() -> void:
	var d := _desktop
	if needs_tray == null or d.night == null:
		return
	var stamina: Dictionary = d.night.stamina
	needs_gauge.set_values(stamina)
	needs_tray.disabled = d.session.is_ended()
	var lines := PackedStringArray()
	for need: String in NeedsGauge.NEEDS:
		var value := float(stamina.get(need, 100.0))
		lines.append(d.tr("%s: %s") % [NeedsMeter.need_name(need), NeedsMeter.need_state(need, value)])
	var summary := "\n".join(lines)
	needs_tray.tooltip_text = summary + "\n" + d.tr("Walk over to the supplies table.")
	needs_tray.accessibility_name = summary


## Walks the operator straight to the supplies table in the break room.
func open_supplies() -> void:
	var d := _desktop
	if d.session.is_ended():
		return
	if d.modal_kind not in DispatchDesktop.ROOM_VIEWS:
		d._open_dialog("room", {})
	d._move_in_room("break_room")


func update_clock() -> void:
	var d := _desktop
	d.clock.text = "%s  %s" % [d.session.date, d.session.time_label()]
	update_line_status()


func update_line_status() -> void:
	var d := _desktop
	var power := d.night as NightTwo
	if d.session.dispatch_suspended and not d.session.is_ended():
		d.line_status.text = d.tr("EMERGENCY MODE")
		d.line_status.add_theme_color_override("font_color", TerminalUI.RED)
	elif not d.session.is_ended() and power != null and (power.is_lock_hot(0) or power.is_lock_hot(1)):
		d.line_status.text = d.tr("LOCK OVERHEAT")
		d.line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif not d.session.is_ended() and power != null and not power.outage and power.generator_load() >= NightTwo.GENERATOR_RESET_THRESHOLD:
		d.line_status.text = d.tr("GENERATOR · %d%%") % power.generator_load()
		d.line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif not d.session.call.is_empty():
		d.line_status.text = d.tr("LINE IN USE")
		d.line_status.add_theme_color_override("font_color", TerminalUI.AMBER)
	elif d.session.is_ended():
		d.line_status.text = d.tr("SHIFT ENDED")
		d.line_status.add_theme_color_override("font_color", TerminalUI.SOFT)
	else:
		d.line_status.text = d.tr("LINE 1 READY")
		d.line_status.add_theme_color_override("font_color", TerminalUI.GREEN)


func toggle_main() -> void:
	var d := _desktop
	d._notifications.close_center()
	_workspace_button.visible = not d.active_app.is_empty()
	snake_button.disabled = d._call_panel.visible
	snake_button.tooltip_text = d.tr("Minimize the call window to open the game.") if snake_button.disabled else ""
	position_system_menu()
	d.main_popup.visible = not d.main_popup.visible
	if d.main_popup.visible:
		for item: Control in d.main_popup.get_child(0).get_children():
			if item.visible:
				item.grab_focus()
				break
	else:
		d.main_button.grab_focus()


func _notification_tasks() -> Array[String]:
	var d := _desktop
	var tasks := d.opened.duplicate()
	for app in d._notifications.unread:
		if DispatchDesktop.APP_ICONS.has(app) and app not in tasks:
			tasks.append(app)
	return tasks


func update_notification_tasks() -> void:
	var d := _desktop
	if _notification_tasks() != _apps:
		refresh_taskbar()
		d.briefing.queue_guide_refresh()
