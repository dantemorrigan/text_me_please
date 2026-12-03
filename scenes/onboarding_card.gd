class_name OnboardingCard
extends Control
## The first screen of a new game: who the player is and what the night is about, in a few lines.
## Shown by the title menu between «Новая игра» and the night 1 title card; never on Continue/load.
## Continue, Enter or a click on the empty screen emit `finished` (after MIN_SHOW, so the
## key press that started the game cannot skip it).

signal finished

const MOBILE_LAYOUT := preload("res://scenes/mobile_layout.gd")
const MONO := preload("res://assets/terminal/fonts/SourceSans3-Regular.ttf")
const FONT_BOLD := preload("res://assets/terminal/fonts/SourceSans3-Bold.ttf")
const FONT_ITALIC := preload("res://assets/terminal/fonts/SourceSans3-Italic.ttf")
const TICK := preload("res://assets/audio/sfx/relay_tick.wav")
const KEY := preload("res://assets/audio/sfx/key_enter.wav")
const MIN_SHOW := 0.6
const INK := Color(0.68, 0.80, 0.71, 1)
const BRIGHT := Color(0.86, 0.94, 0.80, 1)
const MUTED := Color(0.42, 0.54, 0.47, 1)
const AMBER := Color("#e8c383")
const PANEL := Color(0.02, 0.05, 0.035, 1)
## Source (English) msgids; translations/terminal.ru.po holds the Russian text.
const HEADING := "Fallsboro, January 1999"
const LINES := [
	"You're the night dispatcher for the Fallsboro emergency service. Your shift starts at midnight, and until morning there's no one else in the dispatch room.",
	"People call and text when the power goes out, a pipe bursts or something worse happens. Hear them out, figure out what's going on and send the right crew before it's too late.",
	"Someone may knock on the door at night. Check the cameras before you open it: not everyone who knocks has come for help.",
	"Your boss will call any minute to show you how things work here.",
]

var continue_button: Button
var _layout: VBoxContainer
var _shown_at := 0.0
var _done := false
var _sound: AudioStreamPlayer


func _ready() -> void:
	name = "Onboarding"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Effects"
	_sound.volume_db = -6.0
	add_child(_sound)
	_build()
	resized.connect(_on_resized)
	_on_resized()
	_layout.modulate.a = 0.0
	create_tween().tween_property(_layout, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	_shown_at = _now()
	continue_button.grab_focus()


func _build() -> void:
	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", 14)
	center.add_child(_layout)
	var heading := _label(tr(HEADING), 24, AMBER)
	heading.add_theme_font_override("font", FONT_BOLD)
	heading.name = "Heading"
	var rule := ColorRect.new()
	rule.color = Color("#e8c383", 0.45)
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(rule)
	for index in LINES.size():
		var rich := _rich_line(index, tr(LINES[index]), 19 if index == 0 else 16, BRIGHT if index == 0 else INK)
		rich.name = "Line%d" % index
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	continue_button.text = tr("Continue")
	continue_button.custom_minimum_size = Vector2(0, 48)
	continue_button.add_theme_font_override("font", MONO)
	continue_button.add_theme_font_size_override("font_size", 18)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL if state == "normal" else Color(0.05, 0.11, 0.075, 1)
		style.border_color = Color(0.29, 0.42, 0.34, 1) if state == "normal" else AMBER
		style.set_border_width_all(1 if state != "focus" else 2)
		style.draw_center = state != "focus"
		style.set_content_margin_all(10)
		continue_button.add_theme_stylebox_override(state, style)
	continue_button.add_theme_color_override("font_color", INK)
	for state in ["font_focus_color", "font_hover_color", "font_pressed_color"]:
		continue_button.add_theme_color_override(state, BRIGHT)
	continue_button.pressed.connect(confirm)
	if not TouchUI.active():
		continue_button.mouse_entered.connect(func() -> void:
			if not continue_button.has_focus():
				continue_button.grab_focus()
				_play(TICK))
	_layout.add_child(continue_button)
	_label(TouchUI.pick(tr("Enter: continue"), tr("Tap Continue when ready")), 13, MUTED).name = "Hint"


func _rich_line(index: int, plain: String, font_size: int, color: Color) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.selection_enabled = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_override("normal_font", MONO)
	rtl.add_theme_font_override("bold_font", FONT_BOLD)
	rtl.add_theme_font_override("italics_font", FONT_ITALIC)
	rtl.add_theme_font_override("bold_italics_font", FONT_BOLD)
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	rtl.add_theme_font_size_override("italics_font_size", font_size)
	rtl.add_theme_font_size_override("bold_italics_font_size", font_size)
	rtl.add_theme_color_override("default_color", color)
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.text = _format_line(index, plain)
	if index == 2:
		var box := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.14, 0.04, 0.04, 0.32)
		st.border_color = Color("#d96464", 0.78)
		st.border_width_left = 3
		st.content_margin_left = 12
		st.content_margin_right = 10
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		box.add_theme_stylebox_override("panel", st)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(rtl)
		_layout.add_child(box)
	else:
		_layout.add_child(rtl)
	return rtl


func _format_line(index: int, plain: String) -> String:
	var styled := plain
	match index:
		0:
			styled = _accent(styled, ["ночной диспетчер", "night dispatcher"], "[color=#e8c383][b]%s[/b][/color]")
			styled = _accent(styled, ["в полночь", "at midnight"], "[u]%s[/u]")
			styled = _accent(styled, ["больше никого не будет", "no one else in the dispatch room"], "[color=#e6968a][i]%s[/i][/color]")
		1:
			styled = _accent(styled, ["гаснет свет, прорывает трубу", "power goes out, a pipe bursts"], "[i]%s[/i]")
			styled = _accent(styled, ["отправь нужную бригаду", "send the right crew"], "[color=#7ee0a8][b][u]%s[/u][/b][/color]")
			styled = _accent(styled, ["пока не стало поздно", "before it's too late"], "[color=#e8c383][i]%s[/i][/color]")
		2:
			styled = _accent(styled, ["постучать", "knock on the door"], "[color=#e8c383][b]%s[/b][/color]")
			styled = _accent(styled, ["посмотри в камеры", "Check the cameras"], "[color=#86d9e8][b][u]%s[/u][/b][/color]")
			styled = _accent(styled, ["не каждый, кто стучит, пришёл за помощью", "not everyone who knocks has come for help"], "[color=#eb7575][i]%s[/i][/color]")
		3:
			styled = "[i]" + _accent(styled, ["начальник", "Your boss"], "[color=#e8c383][b]%s[/b][/color]") + "[/i]"
	return styled


func _accent(text: String, phrases: Array[String], pattern: String) -> String:
	for phrase in phrases:
		if text.contains(phrase):
			return text.replace(phrase, pattern % phrase)
	return text


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", MONO)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(label)
	return label


func _on_resized() -> void:
	var canvas := get_viewport_rect().size
	_layout.custom_minimum_size.x = clampf(MOBILE_LAYOUT.safe_rect(canvas, get_window()).size.x - 64.0, 320.0, 660.0)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func ready_for_input() -> bool:
	return not _done and _now() - _shown_at >= MIN_SHOW


## Enter continues whichever control has focus; a click on the empty screen does too.
func _input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key != null and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		# Space is the pause key in the game, so here it is only swallowed, never a "continue".
		get_viewport().set_input_as_handled()
		if key.keycode != KEY_SPACE and key.pressed and not key.echo and ready_for_input():
			confirm()
	elif event.is_action_pressed("ui_cancel"):
		# Esc must not slip through to the title menu underneath.
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and ready_for_input():
		accept_event()
		confirm()


func confirm() -> void:
	if _done:
		return
	_done = true
	_play(KEY)
	continue_button.disabled = true
	var fade := create_tween()
	fade.tween_property(_layout, "modulate:a", 0.0, 0.25)
	fade.tween_callback(finished.emit)


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()
