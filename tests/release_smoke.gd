extends SceneTree
## Smoke check for the pre-release polish: settings, the scare warning, softened scares, problem
## reports and the demo end links. Run with
## godot --headless --path <project> --script res://tests/release_smoke.gd
## Uses a separate user directory so real saves and settings stay untouched.

const MENU := preload("res://scenes/main_menu.tscn")
const WARNING := preload("res://scenes/content_warning.tscn")
const TEST_DIRECTORY := "Fallsboro Release QA"


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "%s %d" % [TEST_DIRECTORY, OS.get_process_id()])
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		quit(1)
		assert(condition, detail)


func _run() -> void:
	_require(OS.get_user_data_dir().contains(TEST_DIRECTORY), "QA must run with isolated save data")
	GameLog.start()
	GameSettings.load_settings(true)
	TranslationServer.set_locale("ru")

	# Settings: every volume has its own bus, values apply at once and survive a reload.
	for entry in GameSettings.VOLUMES:
		_require(AudioServer.get_bus_index(entry[0]) >= 0, "Missing audio bus %s" % entry[0])
	GameSettings.set_volume("voices", 0.0)
	_require(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Voices")), "Voices at zero must mute the bus")
	GameSettings.set_volume("voices", 0.5)
	_require(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Voices")), "Voices bus must unmute")
	GameSettings.set_value("display", "text_scale", 1.3)
	_require(GameSettings.font(20) == 26, "Text size must scale terminal fonts")
	GameSettings.set_value("display", "crt", 0.25)
	GameSettings.set_value("accessibility", "soften_scares", true)
	_require(GameSettings.scare_db(-5.0) < -5.0 and GameSettings.scare_motion(1.0) < 1.0, "Softened scares must be calmer")
	_require(GameSettings.save() == OK, "Settings must save")
	GameSettings.load_settings(true)
	_require(is_equal_approx(GameSettings.crt_strength(), 0.25) and GameSettings.soften_scares()
		and is_equal_approx(GameSettings.text_scale(), 1.3), "Settings must persist")
	GameSettings.reset()
	_require(not GameSettings.soften_scares() and is_equal_approx(GameSettings.text_scale(), 1.0), "Defaults must reset")

	# Problem reports: one address, no personal data, a log tail.
	push_warning("release smoke marker")
	var report := BugReport.report_text()
	_require(report.contains("Text Me Please") and report.contains("release smoke marker"), "Report must carry the log tail")
	var scrubbed := BugReport.scrub("/Users/alice/Library/x C:\\Users\\Bob\\AppData me@example.com %s" % OS.get_user_data_dir())
	_require(not scrubbed.contains("alice") and not scrubbed.contains("Bob") and not scrubbed.contains("me@example.com")
		and not scrubbed.contains(OS.get_user_data_dir()), "Report must mask personal paths and e-mails: %s" % scrubbed)
	var mail := BugReport.mail_url("bug")
	_require(mail.begins_with("mailto:" + GameLinks.FEEDBACK_EMAIL + "?subject=") and mail.contains("&body="), "Mail link must be well formed")
	_require(not GameLog.log_path().is_empty(), "Log path must be known")

	# Scare warning: shows both choices and saves the softened mode.
	var warning := WARNING.instantiate()
	root.add_child(warning)
	await process_frame
	_require(warning.soften_button != null and warning.continue_button != null, "Warning needs both choices")
	_require(warning.continue_button.has_focus(), "Continue must be focused")
	_require(warning.soften_button.toggle_mode and warning.soften_button.text.contains("[ ]"), "Soften must be an unticked switch")
	warning.soften_button.button_pressed = true
	warning.soften_button.pressed.emit()
	_require(GameSettings.soften_scares(), "Soften choice must turn on softened scares")
	_require(warning.soften_button.text.contains("[x]"), "The switch must show its state")
	GameSettings.load_settings(true)
	_require(GameSettings.soften_scares(), "Soften choice must be saved")
	warning.queue_free()
	GameSettings.reset()
	await process_frame

	# Title settings list: all rows, language switch kept, report page opens.
	var menu: Control = MENU.instantiate()
	root.add_child(menu)
	await process_frame
	menu._open_settings()
	var panel: SettingsPanel = menu.settings_list
	for setting in ["music", "ambience", "effects", "voices", "crt", "shake", "text_scale", "soften_scares", "language", "report",
			"tab_sound", "tab_screen", "tab_general", "tab_controls", "controls", "tab_keys", "keys", "keys_reset"]:
		var found := false
		for control: Control in panel.find_children("*", "Control", true, false):
			found = found or str(control.get_meta("setting", "")) == setting
		_require(found, "Settings row missing: %s" % setting)
	_require(panel.find_children("*", "ScrollContainer", true, false).is_empty(), "Settings must use tabs, not a long scroll")
	panel.show_tab("controls")
	await process_frame
	var controls: Control = panel._pages["controls"]
	_require(controls.visible and not panel._pages["sound"].visible, "Controls tab must open alone")
	_require(controls.get_combined_minimum_size().y <= panel.list_height + 1.0, "Controls must fit without scrolling")
	_require(SettingsPanel.TABS.map(func(entry: Array) -> String: return entry[0]) == ["general", "screen", "sound", "controls", "keys"],
		"Tabs go General, Screen, Sound, Controls, Keys")
	# Keys tab: fits, a click waits for a key, Esc cancels, fixed keys are refused, clashes are flagged.
	panel.show_tab("keys")
	await process_frame
	var keys_page: Control = panel._pages["keys"]
	_require(keys_page.get_combined_minimum_size().y <= panel.list_height + 1.0, "Keys must fit without scrolling")
	var press := func(code: Key) -> void:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = true
		root.push_input(event)
	panel._start_capture("door_look")
	press.call(KEY_ESCAPE)
	await process_frame
	_require(KeyBindings.key("door_look") == KEY_E and panel.page == "list", "Esc cancels a key change and keeps the panel open")
	panel._start_capture("door_look")
	press.call(KEY_1)
	await process_frame
	_require(KeyBindings.key("door_look") == KEY_E and not panel._keys_note.is_empty(), "A fixed key is refused with a note")
	panel._start_capture("door_look")
	press.call(KEY_Q)
	await process_frame
	_require(KeyBindings.key("door_look") == KEY_Q and KeyBindings.conflicts("door_look") == ["door_close"],
		"Two door actions on Q are a conflict")
	var note: Label = panel._pages["keys"].find_children("*", "Label", true, false).filter(
		func(label: Label) -> bool: return label.get_meta("setting", "") == "keys_note")[0]
	_require(note.text.begins_with("⚠"), "The conflict is announced on the Keys tab")
	_require(KeyBindings.conflicts("room_action").is_empty(), "The same key in another room is not a conflict")
	KeyBindings.set_key("minimise_all", KEY_SPACE)
	_require(KeyBindings.conflicts("pause") == ["minimise_all"], "Pause clashes with any key at the desk")
	panel._reset_keys()
	_require(KeyBindings.key("door_look") == KEY_E and KeyBindings.key("dispatch") == KEY_TAB, "Reset keys restores the defaults")
	KeyBindings.set_key("door_patrol", KEY_T)
	GameSettings.save()
	GameSettings.load_settings(true)
	_require(KeyBindings.key("door_patrol") == KEY_T, "Reassigned keys are saved with the settings")
	GameSettings.reset()
	_require(KeyBindings.key("door_patrol") == KEY_R, "Defaults resets the keys too")
	panel.show_tab("general")
	panel.change_language(1)
	_require(GameLocale.current() == "en", "Language must switch from settings")
	_require(panel.tab == "general" and panel._pages["general"].visible, "Language switch must keep the open tab")
	panel.change_language(-1)
	_require(GameLocale.current() == "ru", "Language must switch back")
	panel._show_report()
	_require(panel.page == "report", "Report page must open")
	panel.back()
	_require(panel.page == "list", "Back must leave the report page")

	# Demo end: wishlist stub and feedback buttons.
	menu._start_shift()
	await create_timer(3.5).timeout
	var ui: DispatchDesktop = menu.desktop
	_require(ui != null, "Shift did not start")
	ui.shop_account.shift = ShopAccount.LAST_CAMPAIGN_SHIFT
	ui.night.summary_ready = true
	ui.system.show_demo_end()
	await process_frame
	var end := ui.get_node_or_null("DemoEnd")
	_require(end != null, "Demo end screen must open")
	var store: Button = end.find_child("StorePage", true, false)
	_require(store != null and end.find_child("Feedback", true, false) != null, "Demo end needs store and feedback buttons")
	_require(store.disabled != GameLinks.has_store_page(), "Store button is a stub until STORE_URL is set")
	print("RELEASE SMOKE OK")
	quit(0)
