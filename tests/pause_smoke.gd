extends SceneTree
## Smoke check for the pause menu. Run with
## godot --headless --path <project> --script res://tests/pause_smoke.gd
## Uses a separate user directory so real saves stay untouched.

const MENU := preload("res://scenes/main_menu.tscn")
const TEST_DIRECTORY := "Fallsboro Pause QA"

var _menu: Control


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "%s %d" % [TEST_DIRECTORY, OS.get_process_id()])
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		quit(1)
		assert(condition, detail)


func _escape() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	root.push_input(event)
	var release := InputEventAction.new()
	release.action = &"ui_cancel"
	root.push_input(release)


func _run() -> void:
	_require(OS.get_user_data_dir().contains(TEST_DIRECTORY), "QA must run with isolated save data")
	GameLocale.apply(OS.get_environment("GAME_LOCALE") if not OS.get_environment("GAME_LOCALE").is_empty() else "ru")
	_menu = MENU.instantiate()
	root.add_child(_menu)
	var pause: PauseMenu = _menu.pause_menu
	_require(not _menu.open_pause(), "Title screen must not pause")
	_menu._start_shift()
	await create_timer(0.5).timeout
	_require(not _menu.open_pause(), "Night intro must not pause")
	await create_timer(3.0).timeout
	var ui: DispatchDesktop = _menu.desktop
	_require(ui != null, "Shift did not start")
	ui.night.skip_briefing()
	await process_frame

	# Esc on the bare desktop gets up into the room; Esc in the middle of the room pauses;
	# time, timers and input stand still.
	ui.clock_timer.start(DispatchDesktop.GAME_MINUTE_SECONDS)
	ui.taskbar.minimise_all()
	_escape()
	await process_frame
	_require(ui.modal_kind == "room" and not paused, "Esc on the empty desktop must get up into the room")
	_escape()
	await process_frame
	_require(pause.is_open() and paused, "Esc must open the pause menu and pause the tree")
	_require(not ui.can_process(), "Desktop must stop processing while paused")
	var left := ui.clock_timer.time_left
	var minute := ui.session.minute
	await create_timer(1.2).timeout
	_require(is_equal_approx(ui.clock_timer.time_left, left) and ui.session.minute == minute,
		"Shift clock must not run while paused")
	_require(ui.audio.computer_hum.stream_paused, "Ambient audio must be held while paused")

	# Settings page and language switch inside the pause menu.
	pause._show_settings()
	_require(pause.page == "settings", "Settings page must open")
	pause._change_language(1)
	_require(GameLocale.current() == "en", "Language must switch from the pause menu")
	pause._change_language(-1)
	_require(GameLocale.current() == "ru", "Language must switch back")
	_escape()
	await process_frame
	_require(pause.page == "main" and pause.is_open(), "Esc in settings goes back to the pause page")

	# Esc again resumes; the clock runs on and held sounds come back as they were.
	_escape()
	await process_frame
	_require(not pause.is_open() and not paused, "Esc must resume")
	_require(not ui.audio.computer_hum.stream_paused, "Ambient audio must resume")
	await create_timer(0.5).timeout
	_require(ui.clock_timer.time_left < left - 0.3, "Shift clock must run again after resume")

	# Esc closes an overlay first instead of pausing.
	ui.room.return_to_desk()
	await process_frame
	ui._open_dialog("wallpaper", {})
	_escape()
	await process_frame
	_require(not pause.is_open() and not is_instance_valid(ui.modal), "Esc must close a dialog before pausing")

	# A blackout reboot freezes mid-way and finishes only after resume.
	ui._reboot_terminal()
	await process_frame
	_require(ui.rebooting and _menu.open_pause(), "Pause must be available during the reboot blackout")
	await create_timer(2.5).timeout
	_require(ui.rebooting, "Reboot sequence must wait while paused")
	pause.resume()
	await create_timer(2.5).timeout
	_require(not ui.rebooting, "Reboot sequence must finish after resume")

	# System menu entry + manual save inside the pause menu.
	ui.request_pause()
	_require(pause.is_open(), "System menu pause must open the pause menu")
	pause._save_shift()
	_require(ShiftSaves.exists(ShiftSaves.MANUAL), "Pause menu Save shift must write the manual save slot")
	pause.resume()

	# No pause during a shutdown.
	ui.shutting_down = true
	_require(not _menu.open_pause(), "Shutdown must not pause")
	ui.shutting_down = false

	# Return to title from the pause menu saves the shift.
	_require(_menu.open_pause(), "Pause must reopen")
	pause._show_title_confirm()
	pause._confirm_title()
	await process_frame
	_require(not paused and _menu.desktop == null, "Return to title must leave the shift unpaused")
	_require(ShiftSaves.exists(ShiftSaves.AUTO), "Return to title must autosave")
	print("PAUSE SMOKE OK")
	quit(0)
