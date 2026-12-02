extends SceneTree
## UI sweep for text fit: opens every app and dialog on each night, measures text against its
## control and (with a real renderer) saves screenshots.
## GAME_LOCALE=en|ru  SWEEP_SIZE=1008x630  SWEEP_SHOTS=/dir  SWEEP_TOUCH=1  godot --path . --script tests/ui_sweep.gd
## SWEEP_TOUCH=1 lays the game out as on a phone (TouchUI): bigger targets, no key hints.
## Run under xvfb with the default renderer to get screenshots; headless still measures.

const MENU := preload("res://scenes/main_menu.tscn")
const APPS := ["Dispatch", "Crews", "Police Line", "Directory", "Shift Log", "Cameras", "Monitoring", "Shop", "End of Shift"]
const DIALOGS := ["room", "wallpaper", "snake", "save_shift", "title", "shutdown"]

var _menu: Control
var _issues := {}
var _shots := ""
var _tag := ""
var _failed := false


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "Fallsboro UI Sweep %d" % OS.get_process_id())
	_run.call_deferred()


func _run() -> void:
	var size_text := OS.get_environment("SWEEP_SIZE")
	if size_text.is_empty():
		size_text = "1008x630"
	var parts := size_text.split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	if OS.get_environment("SWEEP_TOUCH") == "1":
		TouchUI.forced = 1
	_shots = OS.get_environment("SWEEP_SHOTS")
	if not _shots.is_empty():
		DirAccess.make_dir_recursive_absolute(_shots)
	
	GameLocale.apply(OS.get_environment("GAME_LOCALE") if not OS.get_environment("GAME_LOCALE").is_empty() else "ru")
	_tag = "%s_%s%s" % [GameLocale.current(), size_text, "_touch" if TouchUI.active() else ""]
	await process_frame
	print("canvas ", root.get_visible_rect().size)
	for night in range(1, 5):
		await _night(night)
		if _failed:
			quit(1)
			return
	var names := _issues.keys()
	names.sort()
	for issue in names:
		print("ISSUE ", issue)
	print("SWEEP %s: %d issue(s)" % [_tag, names.size()])
	quit(0)


func _night(number: int) -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
		await process_frame
	_menu = MENU.instantiate()
	root.add_child(_menu)
	var account := ShopAccount.new()
	account.shift = number - 1
	account.start_shift()
	var carried: Array[Dictionary] = []
	if number == 1:
		# A new game opens on the onboarding screen first; its text must fit too.
		_menu._start_new_game()
		await _look(_menu, "n1_onboarding")
		_menu.onboarding.confirm()
		await _menu.onboarding.finished
	else:
		_menu._start_shift({}, account, false, carried, {}, {})
	var desktop_deadline := Time.get_ticks_msec() + 20000
	while not is_instance_valid(_menu.desktop) or _menu.shift_panel.visible:
		if Time.get_ticks_msec() >= desktop_deadline:
			_failed = true
			push_error("UI sweep timed out waiting for night %d desktop (desktop_valid=%s, shift_panel_visible=%s)" % [number, str(is_instance_valid(_menu.desktop)), str(_menu.shift_panel.visible)])
			return
		await process_frame
	var ui: DispatchDesktop = _menu.desktop
	ui.clock_timer.stop()
	ui.night.skip_briefing()
	ui.shop_account.balance = 900
	for minute in [60, 130, 200, 260, 320]:
		if minute > ui.session.minute:
			ui.session.advance_minutes(minute - ui.session.minute)
		await process_frame
	await _look(ui, "n%d_desktop" % number)
	for app in APPS:
		ui.open_app(app)
		await _look(ui, "n%d_%s" % [number, app])
	await _deep(ui, number)
	# every app minimised at once: the taskbar must stay tidy
	for count in [2, 4, 6, 9]:
		ui.opened.clear()
		ui.visible_apps.clear()
		for app in APPS.slice(0, count):
			ui.open_app(app)
		ui.taskbar.show_workspace()
		await _look(ui, "n%d_taskbar_%d" % [number, count])
	for kind in DIALOGS:
		ui._open_dialog(kind, {})
		await _look(ui, "n%d_dlg_%s" % [number, kind])
		ui._close_dialog(false)
		await process_frame
	_menu.open_pause()
	await _look(ui, "n%d_pause" % number)
	_menu.pause_menu._show_settings()
	var settings: SettingsPanel = _menu.pause_menu._settings
	for entry in SettingsPanel.tabs():
		settings.show_tab(entry[0])
		await _look(ui, "n%d_pause_settings_%s" % [number, entry[0]])
		# Tabs replace the long scroll: a page taller than its slot pushes the footer down.
		var page: Control = settings._pages[entry[0]]
		if page.get_combined_minimum_size().y > settings.list_height + 1.0:
			_note(page, "n%d_pause_settings" % number, "settings tab too tall", "%s %d > %d" % [entry[0], page.get_combined_minimum_size().y, settings.list_height])
	_menu.pause_menu._show_title_confirm()
	await _look(ui, "n%d_pause_title" % number)
	_menu.pause_menu.resume()
	await process_frame


## Cases with chats and forms, crews, directory, shop tabs, notification centre.
func _deep(ui: DispatchDesktop, number: int) -> void:
	var cases: Array = ui.session.cases
	ui.open_app("Dispatch")
	for index in range(mini(3, cases.size())):
		ui.apps.show_case(cases[index].id)
		await _look(ui, "n%d_case%d" % [number, index])
		for kind in ["note", "assign"]:
			ui._open_dialog(kind, {"case_id": cases[index].id})
			await _look(ui, "n%d_case%d_%s" % [number, index, kind])
			ui._close_dialog(false)
			await process_frame
	ui.open_app("Shop")
	for tab in ["equipment", "orders", "supplies"]:
		ui.shop_view._switch_tab(tab)
		await _look(ui, "n%d_shop_%s" % [number, tab])
	ui.open_app("Directory")
	if not ui.session.cases.is_empty():
		ui.apps._select_address(str(ui.session.cases[0].address))
		await _look(ui, "n%d_directory_entry" % number)
	ui._notifications._toggle_center()
	await _look(ui, "n%d_notifications" % number)
	ui._notifications.close_center()
	await process_frame


func _look(ui: Control, name: String) -> void:
	await process_frame
	await process_frame
	_measure(root, name)
	# A window whose content asks for more room than its slot grows past the screen edge.
	var desktop := ui as DispatchDesktop
	if desktop != null and desktop.window.visible:
		var slot := desktop.base.size.x - 2.0 * DispatchDesktop.DESKTOP_MARGIN
		if desktop.window.size.x > slot + 1.0 or desktop.window.get_combined_minimum_size().x > slot + 1.0:
			_note(desktop.window, name, "window stretched", "%s %d > %d" % [desktop.active_app, desktop.window.get_combined_minimum_size().x, slot])
	if not _shots.is_empty() and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_shots, _tag, name])


func _measure(node: Node, where: String) -> void:
	if node is Control and node.is_visible_in_tree():
		_check(node as Control, where)
	for child in node.get_children():
		_measure(child, where)


func _scrolls(control: Control) -> bool:
	var parent := control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _note(control: Control, where: String, reason: String, text: String) -> void:
	var path := str(control.get_path()).replace("/root/", "")
	_issues["%s | %s | %s | %s" % [where.get_slice("_", 0), reason, text.substr(0, 60).replace("\n", " "), path.substr(max(0, path.length() - 70))]] = true


func _check(control: Control, where: String) -> void:
	var text := ""
	if control is Label or control is BaseButton and "text" in control:
		text = str(control.get("text"))
	if GameLocale.current() != "ru":
		for shown: String in [text, control.tooltip_text]:
			if L10n._has_cyrillic(shown):
				_note(control, where, "RUSSIAN TEXT IN EN", shown)
	if _scrolls(control):
		return
	if text.is_empty() and not (control is RichTextLabel):
		return
	var font := control.get_theme_font("font")
	var font_size := control.get_theme_font_size("font_size")
	if control is Label:
		var label := control as Label
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if label.get_line_count() > label.get_visible_line_count() and label.get_visible_line_count() >= 0 and label.max_lines_visible < 0:
				_note(control, where, "wrapped text cut off", text)
			return
		var need := 0.0
		for line in text.split("\n"):
			need = maxf(need, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		if need > label.size.x + 1.0 and label.size.x > 0.0:
			var trimmed := label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING or label.clip_text
			_note(control, where, "label trimmed" if trimmed else "label overflows", text)
	elif control is Button:
		var button := control as Button
		var style := button.get_theme_stylebox("normal")
		var need := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if button.icon != null:
			need += minf(button.icon.get_width(), float(button.get_theme_constant("icon_max_width")) if button.get_theme_constant("icon_max_width") > 0 else 99999.0) + 4.0
		var available := button.size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT)
		if need > available + 1.0 and button.size.x > 0.0:
			_note(control, where, "button text too wide", button.text)
		var parent := button.get_parent() as Control
		if parent != null and parent.get_global_rect().size.x > 0.0 and not (parent is Container):
			if button.get_global_rect().end.x > parent.get_global_rect().end.x + 1.0:
				_note(control, where, "button leaves its frame", button.text)
	var viewport_rect := root.get_visible_rect()
	if control.get_global_rect().end.x > viewport_rect.end.x + 1.0 or control.get_global_rect().end.y > viewport_rect.end.y + 1.0:
		_note(control, where, "outside the screen", text)
