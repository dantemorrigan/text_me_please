class_name PauseMenu
extends Control
## Pause overlay for a running shift. Opening it pauses the whole scene tree, so the shift clock,
## every Timer, node-bound Tween, SceneTreeTimer created with process_always = false, video and
## AudioStreamPlayer of the shift stand still and the desktop gets no input. Only this overlay keeps
## processing (PROCESS_MODE_ALWAYS). Strings go through tr(); see docs/LOCALIZATION.md.
##
## Settings come from the shared SettingsPanel (GameSettings). The host (main_menu.gd) listens to
## title_requested and gets note_language_changed() after a language switch.

signal title_requested
signal resumed

const MOUSE_SOUND := preload("res://assets/audio/sfx/mouse_click.wav")
const KEY_SOUND := preload("res://assets/audio/sfx/key_enter.wav")
const FOCUS_SOUND := preload("res://assets/audio/sfx/relay_tick.wav")
const INK := Color(0.68, 0.80, 0.71, 1)
const BRIGHT := Color(0.86, 0.94, 0.80, 1)
const AMBER := Color("#e8c383")

var host: Node
var page := ""
var testing_shift := false
var can_save := false
var _body: VBoxContainer
var _save_status: Label
var _previous_focus: Control
var _stream_states: Dictionary = {}
var _feedback: AudioStreamPlayer
var _focus_feedback: AudioStreamPlayer
var _blink: Tween
var _frame: PanelContainer
var _settings: SettingsPanel


func _init() -> void:
	name = "PauseMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.016, 0.012, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.035, 0.96)
	style.border_color = Color(0.42, 0.62, 0.48, 1)
	style.set_border_width_all(2)
	style.set_content_margin_all(26)
	frame.add_theme_stylebox_override("panel", style)
	frame.custom_minimum_size = Vector2(460, 0)
	center.add_child(frame)
	_frame = frame
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	frame.add_child(_body)
	_feedback = AudioStreamPlayer.new()
	_feedback.bus = &"Effects"
	add_child(_feedback)
	_focus_feedback = AudioStreamPlayer.new()
	_focus_feedback.bus = &"Effects"
	_focus_feedback.stream = FOCUS_SOUND
	add_child(_focus_feedback)


func is_open() -> bool:
	return visible


## Freezes the game and shows the main page. Returns false when already open.
func open() -> bool:
	if visible:
		return false
	_previous_focus = get_viewport().gui_get_focus_owner()
	_stream_states.clear()
	for player in _audio_players(get_tree().root):
		_stream_states[player] = player.stream_paused
	get_tree().paused = true
	show()
	_show_main()
	return true


## Unfreezes the game. Sounds that were already held (reboot, hidden menu loops) stay held.
func resume() -> void:
	if not visible:
		return
	hide()
	_stop_blink()
	page = ""
	get_tree().paused = false
	for player: Node in _stream_states:
		if is_instance_valid(player):
			player.stream_paused = _stream_states[player]
	_stream_states.clear()
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	resumed.emit()


## Esc / Android back: one step back, or resume from the main page.
func back() -> void:
	if not visible:
		return
	_play(KEY_SOUND)
	if page == "main":
		resume()
	elif page == "settings" and is_instance_valid(_settings):
		_settings.back()
	else:
		_show_main()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


func _audio_players(node: Node) -> Array[Node]:
	var result: Array[Node] = []
	for child in node.find_children("*", "", true, false):
		if (child is AudioStreamPlayer or child is AudioStreamPlayer2D or child is AudioStreamPlayer3D) \
				and not is_ancestor_of(child):
			result.append(child)
	return result


func _clear() -> void:
	_stop_blink()
	_frame.custom_minimum_size.x = 460
	if is_instance_valid(_settings):
		_settings.flush()
	_settings = null
	_save_status = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _heading(text: String) -> Label:
	var label := _label(text, 30, BRIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _label(text: String, size: int = 20, color: Color = INK) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 46)
	button.add_theme_font_size_override("font_size", 22)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	button.gui_input.connect(_on_button_input)
	TerminalUI.feedback(button)
	button.focus_entered.connect(_focus_feedback.play)
	if not TouchUI.active():
		button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	return button


func _show_main() -> void:
	page = "main"
	_clear()
	var title := _heading(tr("PAUSED"))
	_blink = create_tween().set_loops()
	_blink.tween_property(title, "modulate:a", 0.35, 0.6).set_delay(0.5)
	_blink.tween_property(title, "modulate:a", 1.0, 0.15)
	_label(tr("The shift clock is stopped."), 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var resume_button := _button(_body, "> " + tr("Continue"), resume)
	if can_save and not testing_shift:
		_button(_body, "> " + tr("Save shift…").trim_suffix("…"), _save_shift)
	_button(_body, "> " + tr("Settings"), _show_settings)
	_button(_body, "> " + tr("Return to Title"), _show_title_confirm)
	if can_save and not testing_shift:
		_save_status = _label("", 15, Color(0.55, 0.85, 0.62, 1))
		_save_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_save_status.hide()
	if resume_button.is_inside_tree():
		resume_button.grab_focus()


func _save_shift() -> void:
	if host == null or not host.has_method("save_shift_manually"):
		return
	var err: Error = host.save_shift_manually()
	if is_instance_valid(_save_status):
		_save_status.text = L10n.t("Сохранено.") if err == OK else L10n.t("Не удалось сохранить смену.")
		_save_status.add_theme_color_override("font_color", Color(0.55, 0.85, 0.62, 1) if err == OK else AMBER)
		_save_status.show()


func _show_settings() -> void:
	page = "settings"
	_clear()
	_frame.custom_minimum_size.x = minf(620.0, get_viewport_rect().size.x - 40.0)
	_settings = SettingsPanel.new()
	_settings.font_size = 20
	_settings.caption_width = 220
	_settings.row_height = 38
	_settings.list_height = clampf(get_viewport_rect().size.y - 280.0, 180.0, 360.0)
	_settings.back_requested.connect(_show_main)
	_settings.language_changed.connect(func() -> void:
		if host != null and host.has_method("note_language_changed"):
			host.note_language_changed())
	_settings.focus_sound.connect(_focus_feedback.play)
	_settings.press_sound.connect(func(by_mouse: bool) -> void: _play(MOUSE_SOUND if by_mouse else KEY_SOUND))
	_body.add_child(_settings)
	_settings.focus_first()


func _change_language(step: int) -> void:
	if page != "settings" or not is_instance_valid(_settings):
		_show_settings()
	_settings.change_language(step)


func _show_title_confirm() -> void:
	page = "title"
	_clear()
	_heading(tr("Return to Title"))
	if testing_shift:
		_label(tr("The test shift will end."), 18, AMBER)
	else:
		_label(tr("The shift will be saved. You can continue it from the title screen."), 18)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_body.add_child(actions)
	_button(actions, tr("Return to Title"), _confirm_title)
	_button(actions, tr("Cancel"), _show_main).grab_focus()


func _confirm_title() -> void:
	_previous_focus = null
	resume()
	title_requested.emit()


func _stop_blink() -> void:
	if _blink != null:
		_blink.kill()
		_blink = null


func _on_button_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_play(MOUSE_SOUND)
	elif event.is_action_pressed("ui_accept"):
		_play(KEY_SOUND)


func _play(sound: AudioStream) -> void:
	_feedback.stream = sound
	_feedback.play()
