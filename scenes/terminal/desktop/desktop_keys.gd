extends RefCounted
## Keyboard layer of the dispatch computer. One key, one action:
##   Esc            one step back (DispatchDesktop.escape_step): dialog or menu → minimise every window →
##                  get up into the room; door / generator / supplies → middle of the room; in the room → pause
##   1…8            open an app (launcher order, numbers never shift between nights); the app already in
##                  front is minimised. No chord needed: the game has no text fields at the desk (chats are
##                  buttons). Ctrl+1…8 is kept as a quiet alias for old habits.
##   0, Ctrl+D      minimise every window / bring them back
##   Space, P       pause from anywhere at the desk or in the room (not while typing; Space only where
##                  no button is tagged with it, see `handle`)
##   Tab, Shift+Tab next / previous open window (not while typing)
##   Space and letters press the button tagged with that key (see `tag`), never "the last button clicked",
##   so a focused peephole button no longer fires again; untagged Space pauses.

const APP_ORDER: Array[String] = ["Dispatch", "Crews", "Directory", "Shift Log", "Police Line", "Cameras", "Monitoring", "Shop"]
const HOTKEY_META := &"hotkey"
const SPACE_PAUSE_GRACE_MS := 1200

var _desktop: DispatchDesktop
var _space_action_at := -100000


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


## Tags a button with its key and shows the key in the caption, e.g. "Посмотреть в глазок  [E]".
static func tag(button: Button, keycode: Key) -> void:
	button.set_meta(HOTKEY_META, keycode)
	button.set_meta(&"hotkey_caption", button.text)
	caption(button, button.text)


## Sets a tagged button's caption and keeps its key hint after it.
static func caption(button: Button, text: String) -> void:
	if not button.has_meta(HOTKEY_META):
		button.text = text
		return
	button.text = "%s  [%s]" % [text, key_name(button.get_meta(HOTKEY_META))]


static func key_name(keycode: Key) -> String:
	if keycode == KEY_SPACE:
		return TranslationServer.translate("Space")
	if keycode == KEY_ESCAPE:
		return "Esc"
	return OS.get_keycode_string(keycode)


static func app_shortcut(app: String) -> String:
	var index := APP_ORDER.find(app)
	return "" if index < 0 else str(index + 1)


## 0…9 on the main row or the keypad, otherwise -1.
static func digit(keycode: Key) -> int:
	if keycode >= KEY_0 and keycode <= KEY_9:
		return int(keycode) - int(KEY_0)
	if keycode >= KEY_KP_0 and keycode <= KEY_KP_9:
		return int(keycode) - int(KEY_KP_0)
	return -1


## Returns true when the event was used. Called from DispatchDesktop._input after Esc and locks.
func handle(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null:
		return false
	var d := _desktop
	var ctrl_only := key.ctrl_pressed and not (key.alt_pressed or key.meta_pressed or key.shift_pressed)
	if _typing():
		# Ctrl+digit is the one shortcut that reaches past a focused text field: plain digits type.
		if ctrl_only and key.pressed and not key.echo and digit(key.keycode) >= 0 \
				and not is_instance_valid(d.modal):
			_digit(digit(key.keycode))
			return true
		return false
	if not key.pressed:
		# Releasing Space must not reach a focused button either.
		return key.keycode == KEY_SPACE
	if key.echo:
		return key.keycode == KEY_SPACE
	var plain := not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed)
	if plain and _press_tagged(key.keycode):
		if key.keycode == KEY_SPACE:
			_space_action_at = Time.get_ticks_msec()
		return true
	if plain and not key.shift_pressed and key.keycode in [KEY_SPACE, KEY_P, KEY_PAUSE] \
			and d.modal_kind not in ["snake", "developer"]:
		# Space pauses only where it has no button of its own (generator starter, coffee, holding the
		# door), and not right after one: mashing Space at the door must not pause when the siege ends.
		if key.keycode != KEY_SPACE or Time.get_ticks_msec() - _space_action_at > SPACE_PAUSE_GRACE_MS:
			d.request_pause()
		return true
	if key.keycode == KEY_SPACE:
		return true
	if is_instance_valid(d.modal):
		return false
	if (plain or ctrl_only) and not (plain and key.shift_pressed) and digit(key.keycode) >= 0:
		_digit(digit(key.keycode))
		return true
	if d.main_popup.visible:
		return false
	if key.ctrl_pressed and key.keycode == KEY_D:
		d.taskbar.toggle_all_windows()
		return true
	if key.keycode == KEY_TAB and not key.ctrl_pressed and not key.alt_pressed:
		cycle(-1 if key.shift_pressed else 1)
		return true
	return false


## 1…8 opens that app or, when it is already in front, minimises it (like its taskbar button);
## 0 minimises every window and brings them back. Locked apps and 9 do nothing.
func _digit(number: int) -> void:
	var d := _desktop
	if d.shutting_down:
		return
	if number == 0:
		d.taskbar.toggle_all_windows()
		return
	var index := number - 1
	if index >= APP_ORDER.size() or not _unlocked(APP_ORDER[index]):
		return
	var app := APP_ORDER[index]
	if d.active_app == app and not d.main_popup.visible:
		d.minimize_app()
	else:
		d.open_app(app)


## Brings the next (or previous) open window to the front.
func cycle(step: int) -> void:
	var d := _desktop
	var windows := d.opened.duplicate()
	if windows.is_empty():
		return
	var index := windows.find(d.active_app)
	index = 0 if index < 0 and step > 0 else posmod(index + step, windows.size())
	d.open_app(windows[index])


func _unlocked(app: String) -> bool:
	var shortcut: Button = _desktop.taskbar.shortcuts.get(app)
	return shortcut == null or shortcut.visible


func _typing() -> bool:
	var focus := _desktop.get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


## The room view, dialog or app page currently in front decides what a key presses.
func _press_tagged(keycode: Key) -> bool:
	var d := _desktop
	var scope: Node = d.modal if is_instance_valid(d.modal) else d.page
	if scope == null:
		return false
	for node: Node in scope.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.get_meta(HOTKEY_META, KEY_NONE) == keycode and button.is_visible_in_tree():
			# A key whose button is on screen but greyed out does nothing (Space at a busy starter
			# must not fall through to pause).
			if not button.disabled:
				_desktop.audio.click()
				button.pressed.emit()
			return true
	return false
