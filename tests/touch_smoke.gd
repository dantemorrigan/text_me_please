extends SceneTree
## Touch-screen smoke check (TouchUI forced on, as on Android). Run with
## godot --headless --path <project> --script res://tests/touch_smoke.gd
## Checks: no key hints on buttons, the touch Controls tab without the Keys tab, the ❚❚ button on
## the taskbar and over the rooms (a simulated finger tap pauses), Android Back as one step back,
## leaving the app pauses, bigger tap areas and tap-to-read tooltips.

const MENU := preload("res://scenes/main_menu.tscn")
const TEST_DIRECTORY := "Fallsboro Touch QA"
const DesktopKeys := preload("res://scenes/terminal/desktop/desktop_keys.gd")

var _menu: Control


func _initialize() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "%s %d" % [TEST_DIRECTORY, OS.get_process_id()])
	TouchUI.forced = 1
	call_deferred("_run")


func _require(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		quit(1)
		assert(condition, detail)


## A finger tap at a canvas point: touch down and up, as Android sends it (mouse emulated by Input).
func _tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		# Input takes window pixels and maps them through the stretch transform onto the canvas.
		touch.position = root.get_final_transform() * at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
		await process_frame


func _no_key_hints(scope: Node, where: String) -> void:
	for node: Node in scope.find_children("*", "Button", true, false):
		var button := node as Button
		if button.has_meta(DesktopKeys.HOTKEY_META):
			_require(not button.text.contains("["), "%s: key hint on a touch screen: %s" % [where, button.text])


## Every row of `scroll` lets a finger drag reach the list. Godot 4.7 scrolls a ScrollContainer
## from the touch-emulated mouse, so the press and motion must bubble up from whatever row the
## finger lands on; one control with mouse_filter STOP on the way swallows the swipe. (Headless
## runs have no touch screen, so the scroll itself is checked on the device.)
func _check_list(scroll: ScrollContainer, where: String) -> void:
	await process_frame
	await process_frame
	_require(scroll.scroll_deadzone >= TouchScroll.DEADZONE, "%s: lists need a finger dead zone" % where)
	var rows := 0
	for node: Node in scroll.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or TouchScroll.keeps_drag(control):
			continue
		_require(control.mouse_filter != Control.MOUSE_FILTER_STOP,
			"%s: %s '%s' swallows the finger swipe" % [where, control.get_class(), control.name])
		if control is Button:
			rows += 1
	_require(rows > 0, "%s: no rows to check" % where)

func _run() -> void:
	_require(OS.get_user_data_dir().contains(TEST_DIRECTORY), "QA must run with isolated save data")
	GameLocale.apply("ru")
	root.size = Vector2i(2400, 1080)
	await process_frame
	_require(TouchUI.active(), "TouchUI must be forced on")
	_require(SettingsPanel.tabs().map(func(entry: Array) -> String: return entry[0]) == ["general", "screen", "sound", "controls"],
		"Touch settings must hide the Keys tab")
	_menu = MENU.instantiate()
	root.add_child(_menu)
	_require(_menu.find_children("*", "TouchTips", false, false).size() == 1, "Touch screens get tap-to-read tooltips")

	# Settings: the Controls tab lists gestures, not keys.
	_menu._open_settings()
	await process_frame
	var settings: SettingsPanel = _menu.settings_list
	_require(not settings._pages.has("keys"), "No Keys page on touch")
	settings.show_tab("controls")
	var controls_text := ""
	for label: Node in settings._pages["controls"].find_children("*", "Label", true, false):
		controls_text += (label as Label).text + "\n"
	_require(controls_text.contains(tr("Swipe")) and not controls_text.contains("Esc"), "Controls tab must show the touch scheme")
	settings.back()
	await process_frame

	_menu._start_shift()
	await create_timer(3.5).timeout
	var ui: DispatchDesktop = _menu.desktop
	_require(ui != null, "Shift did not start")
	ui.night.skip_briefing()
	await process_frame
	var pause: PauseMenu = _menu.pause_menu

	# Bigger targets: the taskbar and window buttons, and every TerminalUI button reaches further.
	_require(ui.main_button.size.y >= 44.0, "Taskbar buttons must be finger-sized, got %s" % ui.main_button.size)
	_require(ui.main_button is TouchButton, "TerminalUI buttons must be TouchButtons on touch")
	var reach := TouchButton.hit_rect(Vector2(30, 30))
	_require(reach.size.x >= 30.0 + 2.0 * TouchButton.MAX_REACH - 0.1 and reach.position.x < 0.0, "Small buttons must grow their tap area")
	_require(not ui.taskbar.keys_hint.visible, "The keyboard hint line must stay hidden on touch")

	# ❚❚ on the taskbar, between the clock and "show desktop"; a finger tap pauses.
	var touch_pause: Button = ui.taskbar.touch_pause
	_require(is_instance_valid(touch_pause) and touch_pause.is_visible_in_tree(), "Touch pause button must be on the desktop")
	var clock_end := ui._clock_well.get_global_rect().end.x
	_require(touch_pause.get_global_rect().position.x >= clock_end - 0.5, "❚❚ must not cover the clock")
	await _tap(touch_pause.get_global_rect().get_center())
	_require(pause.is_open() and paused, "A tap on ❚❚ must pause")
	pause.resume()
	await process_frame
	_require(not paused, "Resume must unpause")

	# Rooms: ❚❚ floats top-right over the view; door buttons carry no key hints.
	ui.taskbar.minimise_all()
	ui._open_dialog("room", {})
	await process_frame
	_require(ui.modal_kind == "room", "Room did not open")
	_require(touch_pause.is_visible_in_tree() and touch_pause.get_index() == ui.get_child_count() - 1,
		"❚❚ must stay in front of the room view")
	var safe_end := ui.base.get_global_rect().end.x
	_require(touch_pause.get_global_rect().end.x <= safe_end + 0.5 and touch_pause.get_global_rect().position.y < 80.0,
		"❚❚ must float in the top-right corner of the safe area")
	ui.room.move_to("office_door")
	await create_timer(0.6).timeout
	_require(ui.modal_kind == "office_door", "Door view did not open, got %s" % ui.modal_kind)
	_no_key_hints(ui.modal, "door")

	# Android Back: one step back like Esc, then pause in the middle of the room.
	_menu._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await create_timer(0.6).timeout
	_require(ui.modal_kind == "room", "Back at the door must step away to the room, got %s" % ui.modal_kind)
	_menu._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	_require(pause.is_open() and paused, "Back in the middle of the room must pause")
	_menu._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	_require(not pause.is_open() and not paused, "Back on the pause menu must resume")

	# Leaving the app pauses and stays paused on return.
	_menu._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await process_frame
	_require(pause.is_open() and paused, "Going to the background must pause")
	_menu._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await process_frame
	_require(pause.is_open() and paused, "Coming back must land on the pause menu")
	pause.resume()
	await process_frame

	# Lists scroll with a finger even when the swipe starts on a button: developer menu, wallpapers.
	ui._open_dialog("developer", {})
	await process_frame
	var categories := ui.modal.find_child("DeveloperCategory", true, false) as OptionButton
	categories.select(1)
	categories.item_selected.emit(1)
	await process_frame
	await _check_list(ui.modal.find_child("DeveloperContent", true, false) as ScrollContainer, "developer menu")
	ui._close_dialog()
	await process_frame
	ui._open_dialog("wallpaper", {})
	await process_frame
	await _check_list(ui.modal.find_children("*", "ScrollContainer", true, false)[0], "wallpaper list")
	ui._close_dialog()
	await process_frame

	# Tooltips: a tap on a greyed-out button reads its tooltip; an active button just acts.
	var disabled := Button.new()
	disabled.disabled = true
	disabled.tooltip_text = "why"
	var enabled := Button.new()
	enabled.tooltip_text = "acts"
	_require(TouchTips.tip_source(disabled) == disabled and TouchTips.tip_source(enabled) == null,
		"Only taps that do nothing else show a tooltip")
	enabled.free()
	disabled.position = Vector2(400, 300)
	disabled.size = Vector2(120, 40)
	ui.add_child(disabled)
	await _tap(Vector2(460, 320))
	await process_frame
	var tips: TouchTips = _menu.find_children("*", "TouchTips", false, false)[0]
	_require(tips.shown_text() == "why", "A tap on a greyed-out button must show its tooltip, got '%s'" % tips.shown_text())
	disabled.queue_free()

	print("touch smoke: OK")
	quit(0)
