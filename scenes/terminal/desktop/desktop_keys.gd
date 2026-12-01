extends RefCounted
## Keyboard layer of the dispatch computer. One key, one action:
##   Esc            closes the topmost thing (dialog, menu, room view straight back to the desk), then pauses
##   Ctrl+1…8       opens an app (launcher order, numbers never shift between nights)
##   Tab, Shift+Tab next / previous open window (not while typing)
##   Ctrl+D         minimise every window / bring them back
##   Space and letters press the button tagged with that key (see `tag`), never "the last button clicked":
##   Space is swallowed everywhere else, so a focused latch or peephole button no longer fires again.

const APP_ORDER: Array[String] = ["Dispatch", "Crews", "Directory", "Shift Log", "Police Line", "Cameras", "Monitoring", "Shop"]
const HOTKEY_META := &"hotkey"

var _desktop: DispatchDesktop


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
	return "" if index < 0 else "Ctrl+%d" % (index + 1)


## Returns true when the event was used. Called from DispatchDesktop._input after Esc and locks.
func handle(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null:
		return false
	if _typing():
		return false
	var d := _desktop
	if not key.pressed:
		# Releasing Space must not reach a focused button either.
		return key.keycode == KEY_SPACE
	if key.echo:
		return key.keycode == KEY_SPACE
	var plain := not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed)
	if plain and _press_tagged(key.keycode):
		return true
	if key.keycode == KEY_SPACE:
		return true
	if is_instance_valid(d.modal) or d.main_popup.visible:
		return false
	if key.ctrl_pressed and not key.alt_pressed and key.keycode >= KEY_1 and key.keycode <= KEY_9:
		var index := int(key.keycode) - int(KEY_1)
		if index < APP_ORDER.size() and _unlocked(APP_ORDER[index]):
			d.open_app(APP_ORDER[index])
		return true
	if key.ctrl_pressed and key.keycode == KEY_D:
		d.taskbar.toggle_all_windows()
		return true
	if key.keycode == KEY_TAB and not key.ctrl_pressed and not key.alt_pressed:
		cycle(-1 if key.shift_pressed else 1)
		return true
	return false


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
		if button.get_meta(HOTKEY_META, KEY_NONE) == keycode and button.is_visible_in_tree() and not button.disabled:
			_desktop.audio.click()
			button.pressed.emit()
			return true
	return false
