extends Control
## Photosensitivity and jump scare warning: a black terminal screen between the studio logo and
## the title menu. A switch softens scares (GameSettings.soften_scares), Continue goes on;
## Enter, Esc, a click on the empty screen or AUTO_CONTINUE seconds lead to the menu.

const MENU_PATH := "res://scenes/main_menu.tscn"
const MOBILE_LAYOUT := preload("res://scenes/mobile_layout.gd")
const MONO := preload("res://assets/menu/fonts/DejaVuSansMono.ttf")
const TICK := preload("res://assets/audio/sfx/relay_tick.wav")
const KEY := preload("res://assets/audio/sfx/key_enter.wav")
const AUTO_CONTINUE := 12.0
const MIN_SHOW := 0.6
const INK := Color(0.68, 0.80, 0.71, 1)
const BRIGHT := Color(0.86, 0.94, 0.80, 1)
const MUTED := Color(0.42, 0.54, 0.47, 1)
const AMBER := Color("#e8c383")
const PANEL := Color(0.02, 0.05, 0.035, 1)

var soften_button: Button
var continue_button: Button
var _countdown: ColorRect
var _countdown_tween: Tween
var _layout: VBoxContainer
var _shown_at := 0.0
var _leaving := false
var _sound: AudioStreamPlayer


func _ready() -> void:
	GameLog.start()
	GameSettings.load_settings()
	GameLocale.load_from(GameSettings.file)
	GameSettings.track_crt($VHS)
	$VHS.material.set_shader_parameter("raster_size", size)
	resized.connect(_on_resized)
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Effects"
	_sound.volume_db = -6.0
	add_child(_sound)
	_build()
	_on_resized()
	_reveal()


func _build() -> void:
	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	move_child(center, $VHS.get_index())
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout = VBoxContainer.new()
	_layout.custom_minimum_size.x = _card_width()
	_layout.add_theme_constant_override("separation", 14)
	center.add_child(_layout)
	var heading := _label("[!] " + tr("WARNING"), 22, AMBER)
	heading.name = "Heading"
	var rule := ColorRect.new()
	rule.color = Color(0.29, 0.42, 0.34, 0.8)
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(rule)
	_label(tr("This game contains sudden jump scares, loud sounds, flashing lights and screen interference."), 19, BRIGHT)
	_label(tr("If you are sensitive to flashes or loud sounds, turn on softened scares. You can change this later in Settings."), 16, INK)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	_layout.add_child(actions)
	# A switch that shows its state, and one way on: the choice is never hidden in a button caption.
	soften_button = _button(actions, "", _toggle_soften)
	soften_button.toggle_mode = true
	soften_button.button_pressed = GameSettings.soften_scares()
	continue_button = _button(actions, tr("Continue"), _confirm)
	soften_button.focus_neighbor_right = continue_button.get_path()
	continue_button.focus_neighbor_left = soften_button.get_path()
	_refresh_soften()
	var hint := _label(tr("Tap the screen to continue") if OS.has_feature("mobile") else tr("Enter: continue · F: switch"), 13, MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track := Control.new()
	track.custom_minimum_size.y = 2
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(track)
	_countdown = ColorRect.new()
	_countdown.color = Color(0.38, 0.53, 0.40, 0.7)
	_countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_countdown)
	_countdown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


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


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", MONO)
	button.add_theme_font_size_override("font_size", 18)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL if state == "normal" else Color(0.05, 0.11, 0.075, 1)
		style.border_color = Color(0.29, 0.42, 0.34, 1) if state == "normal" else AMBER
		style.set_border_width_all(1 if state != "focus" else 2)
		style.draw_center = state != "focus"
		style.set_content_margin_all(10)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", INK)
	for state in ["font_focus_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, BRIGHT)
	button.pressed.connect(action)
	button.focus_entered.connect(_on_focus)
	if not OS.has_feature("mobile"):
		button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	return button


func _card_width() -> float:
	var canvas := get_viewport_rect().size
	return clampf(MOBILE_LAYOUT.safe_rect(canvas, get_window()).size.x - 64.0, 320.0, 660.0)


func _on_resized() -> void:
	_layout.custom_minimum_size.x = _card_width()
	$VHS.material.set_shader_parameter("raster_size", size)


func _reveal() -> void:
	_layout.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_layout, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	var heading: Label = _layout.get_node("Heading")
	var blink := create_tween().set_loops(3)
	blink.tween_property(heading, "modulate:a", 0.3, 0.25).set_delay(0.35)
	blink.tween_property(heading, "modulate:a", 1.0, 0.1)
	_shown_at = Time.get_ticks_msec() / 1000.0
	continue_button.grab_focus()
	_countdown_tween = create_tween()
	_countdown_tween.tween_property(_countdown, "anchor_right", 0.0, AUTO_CONTINUE)
	_countdown_tween.tween_callback(_open_menu)


func _on_focus() -> void:
	if Time.get_ticks_msec() / 1000.0 - _shown_at > 0.1:
		_play(TICK)


## The player is choosing: the timer stops so the menu never jumps in mid-decision.
func _hold_countdown() -> void:
	if _countdown_tween != null and _countdown_tween.is_valid():
		_countdown_tween.kill()
		_countdown.hide()


## F always flips the switch, whichever button has focus (Space is only ever pause in this game,
## so here it is swallowed); Enter keeps confirming the focused one.
func _input(event: InputEvent) -> void:
	if not _leaving and event is InputEventKey and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		return
	if _leaving or not (event is InputEventKey and event.keycode == KEY_F):
		return
	get_viewport().set_input_as_handled()
	if event.pressed and not event.echo and Time.get_ticks_msec() / 1000.0 - _shown_at >= MIN_SHOW:
		soften_button.button_pressed = not soften_button.button_pressed
		_toggle_soften()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or Time.get_ticks_msec() / 1000.0 - _shown_at < MIN_SHOW:
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") \
			or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		_hold_countdown()
	elif event.is_action_pressed("ui_cancel") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_confirm()



func _toggle_soften() -> void:
	if _leaving:
		return
	_hold_countdown()
	_play(KEY)
	GameSettings.set_value("accessibility", "soften_scares", soften_button.button_pressed)
	GameSettings.save()
	_refresh_soften()


func _refresh_soften() -> void:
	var on := soften_button.button_pressed
	soften_button.text = "[%s] %s" % ["x" if on else " ", tr("Soften scares")]
	soften_button.add_theme_color_override("font_color", AMBER if on else INK)
	soften_button.add_theme_color_override("font_focus_color", AMBER if on else BRIGHT)
	soften_button.add_theme_color_override("font_hover_color", AMBER if on else BRIGHT)
	soften_button.add_theme_color_override("font_pressed_color", AMBER if on else BRIGHT)


func _confirm() -> void:
	if _leaving:
		return
	_play(KEY)
	_open_menu()


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()


func _open_menu() -> void:
	if _leaving:
		return
	_leaving = true
	_hold_countdown()
	var fade := create_tween()
	fade.tween_property(_layout, "modulate:a", 0.0, 0.25)
	fade.tween_callback(func() -> void: get_tree().change_scene_to_file(MENU_PATH))
