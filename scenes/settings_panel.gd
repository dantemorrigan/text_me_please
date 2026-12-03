class_name SettingsPanel
extends VBoxContainer
## The settings list shared by the title screen and the pause menu: volumes (music, ambience,
## effects, voices), CRT strength, screen shake, text size, softened scares, language and the
## "Report a Problem" page, split into tabs (General, Screen, Sound, Controls, Keys) so nothing scrolls.
## Values live in GameSettings and apply at once; saving is debounced.
## Built in code; every string goes through tr() (see docs/LOCALIZATION.md).

signal back_requested
signal language_changed
## Hosts play their own UI sounds: a tick when focus moves, a click or key on press.
signal focus_sound
signal press_sound(by_mouse: bool)

const INK := Color(0.68, 0.80, 0.71, 1)
const BRIGHT := Color(0.86, 0.94, 0.80, 1)
const MUTED := Color(0.48, 0.60, 0.53, 1)
const AMBER := Color("#e8c383")
const RED := Color("#e0574f")
const SAVE_DELAY := 0.25
## Tabs of the list page: key, caption, builder. Each page fits its slot without scrolling.
const TABS := [
	["general", "General", "_build_general"],
	["screen", "Screen", "_build_screen"],
	["sound", "Sound", "_build_sound"],
	["controls", "Controls", "_build_controls"],
	["keys", "Keys", "_build_keys"],
]
## The Controls tab: [group, [[keys, action], ...]], one line per row so it fits without scrolling.
## "@id" in the keys is a KeyBindings action and shows the key set now (the Keys tab changes them).
## Keep in step with DesktopKeys, KeyBindings, DispatchDesktop.escape_step, the Cameras arrows in
## DispatchDesktop._input, SnakeGame and the menus.
const CONTROLS := [
	["At the desk", [
		["Esc", "Minimise all windows; on an empty desktop, get up"],
		["1…8", "Open a program, again to minimise it"],
		["@dispatch", "Open Dispatch from anywhere"],
		["@minimise_all", "Minimise all windows / bring them back"],
		["← / →", "Switch camera (in Cameras)"],
		["Enter", "Next tip in the tutorial"],
	]],
	["In the rooms", [
		["Esc", "Step away to the middle of the room; there, pause"],
		["@door_close / @door_look / @door_patrol", "Close the door / peephole / patrol (at the door)"],
		["@door_hold / LMB", "Hold the door during a break-in: press fast"],
		["@room_action", "Generator starter, coffee machine"],
		["Arrows / Enter", "Pick an object without the mouse"],
	]],
	["Other", [
		["@pause", "Pause"],
		["Arrows / WASD", "Snake: turn; P starts / pauses"],
		["Arrows / Enter", "Menus: choose; ← / → changes a value"],
	]],
]
## The Controls tab on a touch screen (TouchUI): gestures instead of keys; the Keys tab is hidden.
## Keep in step with DesktopTouch, DispatchDesktop.android_back and the room views.
const TOUCH_CONTROLS := [
	["At the desk", [
		["Tap", "Open a program on the desktop or the taskbar"],
		["Tap again", "A program in front on the taskbar: minimise it"],
		["Leave the desk", "Get up and look around the room"],
		["❚❚", "Pause (on the taskbar and in the rooms)"],
	]],
	["In the rooms", [
		["Tap", "Walk to the door, supplies, generator or the desk"],
		["Tap the computer", "Sit back down at the desk"],
		["Tap fast", "Hold the door during a break-in, two thumbs help"],
		["Step away", "Back to the middle of the room"],
	]],
	["Other", [
		["Back", "One step back; in the middle of the room, pause"],
		["Swipe", "Snake: turn"],
		["Leave the app", "The shift pauses and is saved"],
	]],
]
## Key captions that are words, not key names.
const KEY_WORDS := ["Space", "Arrows", "LMB"]

## Layout knobs set by the host before the panel enters the tree.
var font_size := 22
var caption_width := 230.0
var row_height := 44.0
var list_height := 380.0
var show_title := true
## Set when the panel is placed by hand (title screen): autowrapped text reports a wide minimum
## size for a frame after a page is built, so the panel snaps back to this size afterwards.
var fixed_rect := Rect2()

var page := "list"
## The open tab of the list page; kept when the page is rebuilt (language, defaults).
var tab := "general"
var _list: VBoxContainer
var _pages := {}
var _tab_buttons := {}
var _status: Label
var _save_timer: Timer
var _first_focus: Control
## Keys tab: the action waiting for its new key ("" when none) and the last message under the list.
var _capture := ""
var _keys_note := ""
var _developer_armed := false
var _developer_warning: Label


func _init() -> void:
	name = "SettingsPanel"
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY
	_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer.timeout.connect(GameSettings.save)
	add_child(_save_timer, false, Node.INTERNAL_MODE_FRONT)
	tree_exiting.connect(flush)
	show_list()


## Saves right away when a change is still waiting for the debounce timer.
func flush() -> void:
	if is_instance_valid(_save_timer) and not _save_timer.is_stopped():
		_save_timer.stop()
		GameSettings.save()


func focus_first() -> void:
	if is_instance_valid(_first_focus):
		_first_focus.grab_focus()


## Esc / Android back: leaves the report page first, then asks the host to close the panel.
func back() -> void:
	if page == "report":
		show_list()
		_focus_button_with_meta("report")
	else:
		flush()
		back_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		press_sound.emit(false)
		back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and fixed_rect.has_area() and not size.is_equal_approx(fixed_rect.size):
		_pin_rect.call_deferred()


func _pin_rect() -> void:
	if fixed_rect.has_area():
		position = fixed_rect.position
		size = fixed_rect.size


func _clear() -> void:
	_pin_rect.call_deferred()
	_status = null
	_first_focus = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


# --- Main list ----------------------------------------------------------------------------------

func show_list() -> void:
	page = "list"
	_clear()
	if show_title:
		_title(tr("Settings"))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	add_child(bar)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = list_height
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var stack := MarginContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("margin_right", 4)
	scroll.add_child(stack)
	_tab_buttons.clear()
	_pages.clear()
	for entry in tabs():
		var button := _tab_button(bar, tr(entry[1]), entry[0])
		_tab_buttons[entry[0]] = button
		_list = VBoxContainer.new()
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_theme_constant_override("separation", 5)
		stack.add_child(_list)
		_pages[entry[0]] = _list
		call(entry[2])

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	add_child(footer)
	var defaults := _button(footer, tr("Defaults"), _reset)
	defaults.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back_button := _button(footer, tr("Back"), back)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.set_meta("setting", "back")
	show_tab(tab)
	_first_focus = _tab_buttons[tab]


## The tabs shown here: touch screens have no keys to reassign, so they skip "keys".
static func tabs() -> Array:
	return TABS.filter(func(entry: Array) -> bool: return entry[0] != "keys" or not TouchUI.active())


## Switches the visible tab: "general", "screen", "sound", "controls" or "keys".
func show_tab(key: String) -> void:
	if not _pages.has(key):
		key = TABS[0][0]
	tab = key
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focus != null and focus != _tab_buttons[key] and _tab_buttons.values().has(focus):
		(_tab_buttons[key] as Button).grab_focus()
	for name: String in _pages:
		(_pages[name] as Control).visible = name == key
		var button: Button = _tab_buttons[name]
		button.set_pressed_no_signal(name == key)
		_paint_tab(button, name == key)


func _build_sound() -> void:
	_section(tr("Sound"))
	for entry in GameSettings.VOLUMES:
		var slider := _slider(tr(entry[2]), GameSettings.volume(entry[1]))
		slider.value_changed.connect(_on_volume.bind(entry[1]))
		slider.set_meta("setting", entry[1])
	var chime := _choice(tr("Message chime"), _on_off(GameSettings.notification_sounds()), _toggle_notification_sounds)
	chime.set_meta("setting", "notification_sounds")
	_paint_toggle(chime, GameSettings.notification_sounds())
	_hint(tr("A short chime when a new message or notification arrives."))


func _build_screen() -> void:
	_section(tr("Screen"))
	var crt := _slider(tr("CRT effect"), GameSettings.crt_strength())
	crt.value_changed.connect(_on_display.bind("crt"))
	crt.set_meta("setting", "crt")
	var shake := _slider(tr("Screen shake"), GameSettings.shake_strength())
	shake.value_changed.connect(_on_display.bind("shake"))
	shake.set_meta("setting", "shake")
	var text_size := _choice(tr("Text size"), _text_scale_name(), _cycle_text_scale)
	text_size.set_meta("setting", "text_scale")


func _build_general() -> void:
	_section(tr("Comfort"))
	var soften := _choice(tr("Soften scares"), _on_off(GameSettings.soften_scares()), _toggle_soften)
	soften.set_meta("setting", "soften_scares")
	_paint_toggle(soften, GameSettings.soften_scares())
	_hint(tr("Quieter scare sounds, fewer flashes and calmer jump scares. The story stays the same."))
	var tutorial := _choice(L10n.t("Обучение"), _on_off(GameSettings.tutorial_enabled()), _toggle_tutorial)
	tutorial.set_meta("setting", "tutorial")
	_paint_toggle(tutorial, GameSettings.tutorial_enabled())
	_hint(L10n.t("Показывать пошаговое обучение в начале смены. Вернуться к нему можно в любой момент через меню «Пуск»."))
	var language := GameLocale.info(GameLocale.current())
	var language_button := _choice(tr("Language"), language.name, _change_language)
	language_button.icon = language.flag
	language_button.expand_icon = false
	language_button.add_theme_constant_override("h_separation", 12)
	language_button.set_meta("setting", "language")
	language_button.accessibility_name = "%s: %s" % [tr("Language"), language.name]
	_section(tr("Support"))
	var report := _choice(tr("Found a bug?"), tr("Report a Problem"), _show_report)
	report.set_meta("setting", "report")
	_section(tr("Developer"))
	var developer := _choice(tr("Developer mode"), _on_off(GameSettings.developer_mode()), _toggle_developer)
	developer.set_meta("setting", "developer_mode")
	_paint_developer(developer, GameSettings.developer_mode())
	_developer_warning = _hint(tr("Strongly not recommended. Developer tools let you skip and rewind the story and will ruin the game for a normal player. Takes effect from the next shift."))
	_developer_warning.add_theme_color_override("font_color", RED)


## Every PC key and mouse action, read off DesktopKeys, the room views, the guide and the snake.
func _build_controls() -> void:
	_list.set_meta("setting", "controls")
	_list.add_theme_constant_override("separation", 3)
	var size := maxi(13, font_size - 7)
	var touch := TouchUI.active()
	for group: Array in (TOUCH_CONTROLS if touch else CONTROLS):
		_section(tr(group[0]))
		for row: Array in group[1]:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			_list.add_child(line)
			var key := _text(line, tr(row[0]) if touch else _key_text(row[0]), size, AMBER)
			key.custom_minimum_size.x = size * 10.5
			var what := _text(line, tr(row[1]), size, INK)
			what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Key captions: plain names stay as they are, words such as "Space" or "Arrows" are translated,
## "@id" shows the key KeyBindings has for that action now.
func _key_text(keys: String) -> String:
	var parts := PackedStringArray()
	for part in keys.split(" / "):
		if part.begins_with("@"):
			parts.append(KeyBindings.key_name(KeyBindings.key(part.substr(1))))
		else:
			parts.append(tr(part) if part in KEY_WORDS else part)
	return " / ".join(parts)


## The Keys tab: one compact row per KeyBindings action. Click a key, press the new one (Esc
## cancels). A key used twice where both are live at once turns both rows red with a warning.
func _build_keys() -> void:
	_list.set_meta("setting", "keys")
	_list.add_theme_constant_override("separation", 3)
	var size := maxi(13, font_size - 6)
	var height := roundf(row_height * 0.72)
	var clashes := PackedStringArray()
	for action: Array in KeyBindings.ACTIONS:
		var id: String = action[0]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		_list.add_child(line)
		var conflict := KeyBindings.conflicts(id)
		var what := _text(line, tr(action[3]), size, Color("#ff8071") if not conflict.is_empty() else INK)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		what.clip_text = true
		var caption := tr("Press a key… (Esc: cancel)") if _capture == id else KeyBindings.key_name(KeyBindings.key(id))
		var key := _button(line, caption, _start_capture.bind(id))
		key.custom_minimum_size = Vector2(size * 9.0, height)
		key.add_theme_font_size_override("font_size", size)
		key.alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.set_meta("setting", "key_" + id)
		key.accessibility_name = "%s: %s" % [tr(action[3]), caption]
		for state in ["font_color", "font_focus_color", "font_hover_color"]:
			key.add_theme_color_override(state, Color("#ff8071") if not conflict.is_empty() else AMBER)
		if not conflict.is_empty():
			var names := PackedStringArray()
			for other in conflict:
				names.append(tr(KeyBindings.info(other)[3]))
			clashes.append(tr("%s: also %s") % [KeyBindings.key_name(KeyBindings.key(id)), ", ".join(names)])
	var note := _text(_list, "", maxi(12, font_size - 8), Color("#ff8071"))
	note.set_meta("setting", "keys_note")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not _keys_note.is_empty():
		note.text = _keys_note
	elif not clashes.is_empty():
		note.text = "⚠ " + tr("Key conflict, both actions fire on one key. %s") % clashes[0]
	else:
		note.text = tr("Esc, Enter, 1…8 and the arrows are fixed.")
		note.add_theme_color_override("font_color", MUTED)
	var reset := _button(_list, tr("Reset keys"), _reset_keys)
	reset.custom_minimum_size.y = height
	reset.add_theme_font_size_override("font_size", size)
	reset.set_meta("setting", "keys_reset")


func _start_capture(action: String) -> void:
	_capture = action
	_keys_note = ""
	_rebuild_keys("key_" + action)


func _reset_keys() -> void:
	_capture = ""
	_keys_note = ""
	KeyBindings.reset()
	_queue_save()
	_rebuild_keys("keys_reset")


## Rebuilds the Keys and Controls pages in place and puts the focus back on `focus_setting`.
func _rebuild_keys(focus_setting: String) -> void:
	for key: String in ["keys", "controls"]:
		var page_node: VBoxContainer = _pages.get(key)
		if page_node == null:
			continue
		for child in page_node.get_children():
			page_node.remove_child(child)
			child.queue_free()
		_list = page_node
		call(TABS.filter(func(entry: Array) -> bool: return entry[0] == key)[0][2])
	show_tab(tab)
	_focus_button_with_meta(focus_setting)


## While a key waits for its new value every key press goes here, not to the menus or the game.
func _input(event: InputEvent) -> void:
	if _capture.is_empty() or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo:
		return
	var action := _capture
	var code := key.physical_keycode if key.keycode == KEY_NONE else key.keycode
	_capture = ""
	if code == KEY_ESCAPE:
		_keys_note = ""
	elif KeyBindings.reserved(code):
		_keys_note = "⚠ " + tr("%s is fixed in the game. Pick another key.") % KeyBindings.key_name(code)
	else:
		_keys_note = ""
		KeyBindings.set_key(action, code)
		_queue_save()
	press_sound.emit(false)
	_rebuild_keys("key_" + action)


func _tab_button(parent: Node, text: String, key: String) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.toggle_mode = true
	TerminalUI.feedback(button)
	button.custom_minimum_size.y = row_height - 4
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", maxi(14, font_size - 3))
	# Tabs share the row by caption width, so a long one («Управление») is not cut on a narrow panel.
	var caption := button.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(14, font_size - 3)).x
	button.size_flags_stretch_ratio = maxf(1.0, caption + 24.0)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.clip_text = true
	button.set_meta("setting", "tab_" + key)
	button.accessibility_name = text
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(state, "Button")
		if style != null:
			style = style.duplicate() as StyleBox
			style.content_margin_left = 6.0
			style.content_margin_right = 6.0
			button.add_theme_stylebox_override(state, style)
	parent.add_child(button)
	button.pressed.connect(show_tab.bind(key))
	# Arrow keys walk the tabs and open each one; the mouse opens a tab only on click.
	button.focus_entered.connect(func() -> void:
		focus_sound.emit()
		if not button.is_hovered():
			show_tab(key))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			press_sound.emit(true))
	return button


func _paint_tab(button: Button, active: bool) -> void:
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		if active:
			button.add_theme_color_override(state, AMBER)
		else:
			button.remove_theme_color_override(state)


func _title(text: String) -> Label:
	var label := _text(self, text, font_size + 6, BRIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _section(text: String) -> void:
	var label := _text(_list, text.to_upper(), maxi(12, font_size - 8), MUTED)
	label.custom_minimum_size.y = 22
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _hint(text: String) -> Label:
	var label := _text(_list, text, maxi(12, font_size - 8), MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _text(parent: Node, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _line(caption: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	line.custom_minimum_size.y = row_height
	_list.add_child(line)
	var label := _text(line, caption, font_size, INK)
	label.custom_minimum_size.x = caption_width
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	return line


func _slider(caption: String, current: float) -> HSlider:
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.01
	slider.set_value_no_signal(current)
	slider.focus_mode = Control.FOCUS_ALL
	slider.custom_minimum_size = Vector2(180, row_height)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.accessibility_name = caption
	slider.focus_entered.connect(focus_sound.emit)
	slider.gui_input.connect(_on_slider_input.bind(slider))
	_line(caption).add_child(slider)
	return slider


func _choice(caption: String, value: String, action: Callable) -> Button:
	var button := _button(_line(caption), value, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.accessibility_name = "%s: %s" % [caption, value]
	return button


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	TerminalUI.feedback(button)
	button.custom_minimum_size.y = row_height
	button.add_theme_font_size_override("font_size", font_size)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.clip_text = true
	parent.add_child(button)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(state, "Button")
		if style != null:
			style = style.duplicate() as StyleBox
			style.content_margin_left = 16.0
			button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	button.focus_entered.connect(focus_sound.emit)
	button.gui_input.connect(_on_button_input.bind(button))
	if not TouchUI.active():
		button.mouse_entered.connect(button.grab_focus)
	return button


func _on_button_input(event: InputEvent, button: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		press_sound.emit(true)
	elif event.is_action_pressed("ui_accept"):
		press_sound.emit(false)
	var setting := str(button.get_meta("setting", ""))
	if setting not in ["text_scale", "language", "soften_scares", "tutorial", "notification_sounds"]:
		return
	for direction: Array in [["ui_left", -1], ["ui_right", 1]]:
		if event.is_action_pressed(direction[0]):
			button.accept_event()
			press_sound.emit(false)
			match setting:
				"text_scale":
					_cycle_text_scale(direction[1])
				"language":
					_change_language(direction[1])
				"soften_scares":
					_toggle_soften()
				"tutorial":
					_toggle_tutorial()
				"notification_sounds":
					_toggle_notification_sounds()
			return


func _on_slider_input(event: InputEvent, slider: HSlider) -> void:
	if event is InputEventPanGesture:
		slider.value -= event.delta.y * 0.02
		slider.accept_event()


func _focus_button_with_meta(setting: String) -> void:
	for control: Control in find_children("*", "Control", true, false):
		if str(control.get_meta("setting", "")) == setting:
			control.grab_focus()
			return


func _queue_save() -> void:
	if is_instance_valid(_save_timer):
		_save_timer.start()


# --- Actions ------------------------------------------------------------------------------------

func _on_volume(value: float, key: String) -> void:
	GameSettings.set_volume(key, value)
	_queue_save()


func _on_display(value: float, key: String) -> void:
	GameSettings.set_value("display", key, value)
	_queue_save()


func _text_scale_name() -> String:
	return tr(GameSettings.TEXT_SCALES[GameSettings.text_scale_index()][1])


func _on_off(on: bool) -> String:
	return tr("On") if on else tr("Off")


func _paint_toggle(button: Button, on: bool) -> void:
	for state in ["font_color", "font_focus_color", "font_hover_color"]:
		if on:
			button.add_theme_color_override(state, AMBER)
		else:
			button.remove_theme_color_override(state)


func _cycle_text_scale(step: int = 1) -> void:
	var steps := GameSettings.TEXT_SCALES.size()
	var index := posmod(GameSettings.text_scale_index() + step, steps)
	GameSettings.set_value("display", "text_scale", GameSettings.TEXT_SCALES[index][0])
	_queue_save()
	_refresh_choice("text_scale", _text_scale_name())


func set_soften_scares(on: bool) -> void:
	GameSettings.set_value("accessibility", "soften_scares", on)
	_queue_save()


func set_notification_sounds(on: bool) -> void:
	GameSettings.set_value("audio", "notification_sounds", on)
	_queue_save()


func _toggle_notification_sounds() -> void:
	set_notification_sounds(not GameSettings.notification_sounds())
	var button := _refresh_choice("notification_sounds", _on_off(GameSettings.notification_sounds()))
	if button != null:
		_paint_toggle(button, GameSettings.notification_sounds())


## Turning developer mode on takes a second press while the button asks to confirm it.
func _toggle_developer() -> void:
	if not GameSettings.developer_mode() and not _developer_armed:
		_developer_armed = true
		_paint_developer(_refresh_choice("developer_mode", tr("Press again to turn on")), true)
		return
	_developer_armed = false
	set_developer_mode(not GameSettings.developer_mode())
	_paint_developer(_refresh_choice("developer_mode", _on_off(GameSettings.developer_mode())), GameSettings.developer_mode())


func _paint_developer(button: Button, red: bool) -> void:
	if button == null:
		return
	for state in ["font_color", "font_focus_color", "font_hover_color"]:
		if red:
			button.add_theme_color_override(state, RED)
		else:
			button.remove_theme_color_override(state)


func set_developer_mode(on: bool) -> void:
	GameSettings.set_value("developer", "mode", on)
	_queue_save()


func _toggle_soften() -> void:
	set_soften_scares(not GameSettings.soften_scares())
	var button := _refresh_choice("soften_scares", _on_off(GameSettings.soften_scares()))
	if button != null:
		_paint_toggle(button, GameSettings.soften_scares())


func _toggle_tutorial() -> void:
	var on := not GameSettings.tutorial_enabled()
	GameSettings.set_value("accessibility", "tutorial", on)
	var button := _refresh_choice("tutorial", _on_off(on))
	if button != null:
		_paint_toggle(button, on)


func change_language(step: int = 1) -> void:
	_change_language(step)


func _change_language(step: int = 1) -> void:
	var code := GameLocale.cycle(GameLocale.current(), step)
	GameLocale.apply(code)
	GameSettings.file.set_value(GameLocale.SECTION, GameLocale.KEY, code)
	flush()
	GameSettings.save()
	show_list()
	_focus_button_with_meta("language")
	language_changed.emit()


func _refresh_choice(setting: String, value: String) -> Button:
	for button: Button in find_children("*", "Button", true, false):
		if str(button.get_meta("setting", "")) == setting:
			button.text = value
			return button
	return null


func _reset() -> void:
	_capture = ""
	_keys_note = ""
	GameSettings.reset()
	GameSettings.apply_display()
	_queue_save()
	show_list()
	_focus_button_with_meta("back")


# --- Report a problem ---------------------------------------------------------------------------

func _show_report() -> void:
	page = "report"
	_clear()
	_title(tr("Report a Problem"))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var intro := _text(body, tr("Found a bug? Send us a short report: game version, system, language and the last lines of the log. No personal data."),
		maxi(14, font_size - 4), INK)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var send := _button(body, "> " + tr("Send by e-mail"), _send_mail)
	_first_focus = send
	_button(body, "> " + tr("Copy report"), _copy_report)
	if BugReport.can_open_log_folder():
		_button(body, "> " + tr("Open log folder"), _open_logs)
	var path := _text(body, "%s\n%s" % [tr("Log file:"), GameLog.log_path()], maxi(12, font_size - 9), MUTED)
	path.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_status = _text(body, "", maxi(13, font_size - 7), AMBER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(body, "< " + tr("Back"), back)
	send.grab_focus()


func _send_mail() -> void:
	var error := BugReport.open_mail("bug")
	if error == OK:
		_say(tr("Your mail app should open with the report. Add a few words about what happened."))
	else:
		BugReport.copy_report()
		_say(tr("Could not open a mail app. The report is copied: send it to %s.") % GameLinks.FEEDBACK_EMAIL)


func _copy_report() -> void:
	BugReport.copy_report()
	_say(tr("Report copied. Send it to %s.") % GameLinks.FEEDBACK_EMAIL)


func _open_logs() -> void:
	if BugReport.open_log_folder() != OK:
		_say(tr("Could not open the folder. The path is shown above."))


func _say(text: String) -> void:
	if is_instance_valid(_status):
		_status.text = text
