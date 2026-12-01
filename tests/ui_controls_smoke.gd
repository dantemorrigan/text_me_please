extends SceneTree
## Smoke check for the window and keyboard controls: title menu order, taskbar toggle and
## "minimise all", the shift summary that cannot be lost, hotkeys, Space and the camera window width.
## godot --headless --path <project> --script res://tests/ui_controls_smoke.gd

const MENU := preload("res://scenes/main_menu.tscn")

var _failed := false


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "Fallsboro UI Controls %d" % OS.get_process_id())
	_run.call_deferred()


func _require(condition: bool, detail: String) -> void:
	if not condition:
		_failed = true
		push_error(detail)
		print("FAIL ", detail)


func _key(ui: Control, keycode: Key, ctrl := false, shift := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		ui.get_viewport().push_input(event)
	await process_frame


func _run() -> void:
	root.size = Vector2i(1008, 630)
	GameLocale.apply("ru")
	var menu: Control = MENU.instantiate()
	root.add_child(menu)
	await process_frame
	_require(menu.continue_button.position.y < menu.start_button.position.y, "Continue must be the top button")
	_require(menu.start_button.text == "New Game", "The new game button must say New Game")

	var account := ShopAccount.new()
	account.shift = 2
	account.start_shift()
	var carried: Array[Dictionary] = []
	menu._start_shift({}, account, false, carried, {}, {})
	await create_timer(4.0).timeout
	var ui: DispatchDesktop = menu.desktop
	ui.clock_timer.stop()
	ui.night.skip_briefing()
	await process_frame

	# Taskbar: a click on the window in front minimises it, a second click brings it back.
	ui.open_app("Dispatch")
	ui.taskbar.click_task("Dispatch")
	_require(ui.active_app.is_empty() and "Dispatch" in ui.opened, "Clicking the active task must minimise it")
	ui.taskbar.click_task("Dispatch")
	_require(ui.active_app == "Dispatch", "Clicking a minimised task must restore it")

	# Minimise all and back.
	ui.open_app("Crews")
	ui.taskbar.toggle_all_windows()
	_require(ui.active_app.is_empty() and ui.visible_apps.is_empty(), "Minimise all must hide every window")
	ui.taskbar.toggle_all_windows()
	_require(ui.active_app == "Crews" and ui.visible_apps.size() == 2, "Second press must restore the windows")

	# Hotkeys: 2 opens Crews, Tab opens Dispatch, Ctrl+D minimises all.
	ui.open_app("Dispatch")
	await _key(ui, KEY_2)
	_require(ui.active_app == "Crews", "2 must open Crews")
	await _key(ui, KEY_TAB)
	_require(ui.active_app == "Dispatch", "Tab must open Dispatch")
	await _key(ui, KEY_D, true)
	_require(ui.active_app.is_empty(), "Ctrl+D must minimise all")

	# Space never re-presses the last focused button.
	ui.open_app("Dispatch")
	var presses := [0]
	var probe := Button.new()
	probe.pressed.connect(func() -> void: presses[0] += 1)
	ui.page.add_child(probe)
	probe.grab_focus()
	await _key(ui, KEY_SPACE)
	_require(presses[0] == 0, "Space must not press the focused button")
	_require(paused and menu.pause_menu.is_open(), "Space with no action of its own must pause")
	menu.pause_menu.resume()
	await process_frame
	probe.queue_free()

	# Office door: E looks through the peephole.
	ui._open_dialog("room", {})
	await process_frame
	ui._move_in_room("office_door")
	await process_frame
	if is_instance_valid(ui._office_view):
		var looking: bool = ui._office_view.looking
		await _key(ui, KEY_E)
		_require(ui._office_view.looking != looking, "E must toggle the peephole")
		_require(ui._office_view.look.text.ends_with("[E]"), "The peephole button must show its key")
		await _key(ui, KEY_ESCAPE)
		if ui.modal_kind == "office_door":
			await _key(ui, KEY_ESCAPE)
		_require(ui.modal_kind == "room", "Esc at the door must bring the operator to the middle of the room")
		ui.room.return_to_desk()
		await process_frame
	else:
		_require(false, "Office door view did not open")

	# Camera window keeps its width with a long delivery hint.
	ui.open_app("Cameras")
	await process_frame
	ui.camera_view.delivery_hint.text = "На коробке этикетка Заказ №12 — подтверждён, курьер ждёт у входа уже очень давно"
	ui.camera_view.delivery_hint.visible = true
	ui.camera_view.delivery_button.visible = true
	ui.camera_view.verify_delivery.visible = true
	await process_frame
	await process_frame
	var slot := ui.base.size.x - 2.0 * DispatchDesktop.DESKTOP_MARGIN
	_require(ui.window.size.x <= slot + 1.0, "Camera window must not stretch (%d > %d)" % [ui.window.size.x, slot])

	# The shift summary cannot be closed away.
	ui.open_app("End of Shift")
	ui.close_app()
	_require("End of Shift" in ui.opened, "Closing the summary must keep it on the taskbar")

	print("UI CONTROLS SMOKE ", "FAILED" if _failed else "OK")
	quit(1 if _failed else 0)
