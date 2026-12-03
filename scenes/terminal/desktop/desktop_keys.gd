extends RefCounted
## Keyboard layer of the dispatch computer. One key, one action. Keys marked * can be reassigned
## in Settings → Keys (KeyBindings); everything here asks KeyBindings at the moment of the press.
##   Esc            one step back (DispatchDesktop.escape_step): dialog or menu → minimise every window →
##                  get up into the room; door / generator / supplies → middle of the room; in the room → pause
##   1…8            open an app (launcher order, numbers never shift between nights); the app already in
##                  front is minimised. No chord needed: the game has no text fields at the desk (chats are
##                  buttons). Ctrl+1…8 is kept as a quiet alias.
##   Space*         pause, and only pause (Ник's rule). Pause/Break pauses too.
##   Tab*           open Dispatch from anywhere (from the room: sit down first). No Shift/Alt+Tab
##                  combos: the OS uses those and the game would lose focus.
##   0*, Ctrl+D     minimise every window / bring them back
##   Room buttons are tagged with their action (see `tag`): Q* / E* / R* at the door, F* holds the door,
##   F* works the generator starter and the coffee machine. A focused button never fires on Space.

const APP_ORDER: Array[String] = ["Dispatch", "Crews", "Directory", "Shift Log", "Police Line", "Cameras", "Monitoring", "Shop"]
const HOTKEY_META := &"hotkey"

var _desktop: DispatchDesktop


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


## Tags a button with its key and shows the key in the caption, e.g. "Посмотреть в глазок  [E]".
## `binding` is a KeyBindings action id (the player may reassign it) or a fixed Key such as Esc.
static func tag(button: Button, binding: Variant) -> void:
	button.set_meta(HOTKEY_META, binding)
	caption(button, button.text)


## The key a tagged button answers to right now.
static func button_key(button: BaseButton) -> Key:
	var binding: Variant = button.get_meta(HOTKEY_META, KEY_NONE)
	return KeyBindings.key(binding) if binding is String else binding as Key


## Sets a tagged button's caption and keeps its key hint after it.
static func caption(button: Button, text: String) -> void:
	if not button.has_meta(HOTKEY_META):
		button.text = text
		return
	button.set_meta(&"hotkey_caption", text)
	# Touch screens have no keys to name: the caption stays plain.
	button.text = text if TouchUI.active() else "%s  [%s]" % [text, key_name(button_key(button))]


## Re-captions every tagged button under `root` after keys were reassigned.
static func refresh_captions(root: Node) -> void:
	if root == null:
		return
	for node: Node in root.find_children("*", "Button", true, false):
		if node.has_meta(HOTKEY_META) and node.has_meta(&"hotkey_caption"):
			caption(node, node.get_meta(&"hotkey_caption"))


static func key_name(keycode: Key) -> String:
	return KeyBindings.key_name(keycode)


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
	if not key.pressed or key.echo:
		# Releasing Space must not reach a focused button either.
		return key.keycode == KEY_SPACE
	var plain := not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed)
	if plain and _press_tagged(key.keycode):
		return true
	if plain and not key.shift_pressed and key.keycode == KEY_M \
			and d.modal_kind not in ["snake", "developer"] and not is_instance_valid(d.modal):
		d.toggle_city_map()
		return true
	if plain and not key.shift_pressed and key.keycode == KeyBindings.key("dispatch") \
			and d.modal_kind not in ["snake", "developer"]:
		if d.is_city_map_open():
			d.close_city_map()
		open_dispatch()
		return true
	if plain and not key.shift_pressed and (key.keycode == KeyBindings.key("pause") or key.keycode == KEY_PAUSE) \
			and d.modal_kind not in ["snake", "developer"]:
		d.request_pause()
		return true
	if key.keycode == KEY_SPACE:
		return true
	if is_instance_valid(d.modal):
		return false
	if (plain or ctrl_only) and not (plain and key.shift_pressed) and digit(key.keycode) >= 1:
		_digit(digit(key.keycode))
		return true
	if plain and not key.shift_pressed and key.keycode == KeyBindings.key("minimise_all"):
		d.taskbar.toggle_all_windows()
		return true
	if d.main_popup.visible:
		return false
	if key.ctrl_pressed and key.keycode == KEY_D:
		d.taskbar.toggle_all_windows()
		return true
	return false


## Tab (by default): Dispatch comes to the front; from the room the operator sits down first.
## Dialogs and the call window stay as they are (their own Esc closes them).
func open_dispatch() -> void:
	var d := _desktop
	if d.shutting_down or d.session.is_ended():
		return
	if d.modal_kind in DispatchDesktop.ROOM_VIEWS:
		d.room.return_to_desk()
	elif is_instance_valid(d.modal):
		return
	if _unlocked("Dispatch"):
		d.open_app("Dispatch")


## 1…8 opens that app or, when it is already in front, minimises it (like its taskbar button);
## locked apps and 9 do nothing.
func _digit(number: int) -> void:
	var d := _desktop
	if d.shutting_down:
		return
	var index := number - 1
	if index >= APP_ORDER.size() or not _unlocked(APP_ORDER[index]):
		return
	var app := APP_ORDER[index]
	if d.active_app == app and not d.main_popup.visible:
		d.minimize_app()
	else:
		d.open_app(app)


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
		if button.has_meta(HOTKEY_META) and button_key(button) == keycode and button.is_visible_in_tree():
			# A key whose button is on screen but greyed out does nothing (Space at a busy starter
			# must not fall through to pause).
			if not button.disabled:
				_desktop.audio.click()
				button.pressed.emit()
			return true
	return false
