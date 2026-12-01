class_name KeyBindings
extends RefCounted
## Keys the player can reassign in Settings → Keys. Saved in GameSettings section "keys"
## (action id → keycode). Everything that shows or checks one of these keys asks `key()` at that
## moment, so a change applies at once; GameSettings.apply_display() tells open screens to redraw.
## Esc, Enter, the digits 1…8 and the arrows are fixed (RESERVED): menus and the desk rely on them.

## [id, context, default key, English label]. Context groups keys that are live at the same time:
## a key used twice in one context is a conflict ("any" clashes with every context).
const ACTIONS: Array[Array] = [
	["pause", "any", KEY_SPACE, "Pause"],
	["dispatch", "any", KEY_TAB, "Open Dispatch (from anywhere)"],
	["minimise_all", "desk", KEY_0, "Minimise all windows / bring them back"],
	["door_close", "door", KEY_Q, "Close the door"],
	["door_look", "door", KEY_E, "Peephole"],
	["door_patrol", "door", KEY_R, "Call the patrol"],
	["door_hold", "door", KEY_F, "Hold the door (press fast)"],
	["room_action", "room", KEY_F, "Generator starter, coffee machine"],
]
const RESERVED: Array[Key] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5,
	KEY_6, KEY_7, KEY_8, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META,
	KEY_CAPSLOCK]
const SECTION := "keys"


static func defaults() -> Dictionary:
	var result := {}
	for action: Array in ACTIONS:
		result[action[0]] = int(action[2])
	return result


static func key(action: String) -> Key:
	var fallback := int(defaults().get(action, KEY_NONE))
	return GameSettings.file.get_value(SECTION, action, fallback) as Key


static func set_key(action: String, keycode: Key) -> void:
	GameSettings.set_value(SECTION, action, int(keycode))
	GameSettings.apply_display()


static func reset() -> void:
	for action: Array in ACTIONS:
		GameSettings.file.set_value(SECTION, action[0], int(action[2]))
	GameSettings.apply_display()


static func info(action: String) -> Array:
	for entry: Array in ACTIONS:
		if entry[0] == action:
			return entry
	return []


static func reserved(keycode: Key) -> bool:
	return keycode in RESERVED or keycode == KEY_NONE


## Actions sharing `action`'s key where both are live at once.
static func conflicts(action: String) -> Array[String]:
	var result: Array[String] = []
	var mine := info(action)
	if mine.is_empty():
		return result
	for other: Array in ACTIONS:
		if other[0] == action or key(other[0]) != key(action):
			continue
		if _clash(mine[1], other[1]):
			result.append(other[0])
	return result


static func _clash(a: String, b: String) -> bool:
	return a == "any" or b == "any" or a == b


static func key_name(keycode: Key) -> String:
	match keycode:
		KEY_SPACE:
			return TranslationServer.translate("Space")
		KEY_ESCAPE:
			return "Esc"
		KEY_NONE:
			return "—"
	return OS.get_keycode_string(keycode)
