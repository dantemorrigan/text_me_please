extends Control

const SETTINGS_PATH := "user://menu_settings.cfg"
const DEFAULT_MUSIC := 0.32
const MUSIC_FADE_SECONDS := 1.8
const DEFAULT_AMBIENCE := 0.13
const DEFAULT_EFFECTS := 0.38

const FOCUS_SOUND := preload("res://assets/audio/sfx/relay_tick.wav")
const MOUSE_SOUND := preload("res://assets/audio/sfx/mouse_click.wav")
const KEY_SOUND := preload("res://assets/audio/sfx/key_enter.wav")
const DESKTOP := preload("res://scenes/terminal/dispatch_desktop.tscn")
const MOBILE_LAYOUT := preload("res://scenes/mobile_layout.gd")

@onready var header: Control = %Header
@onready var main_panel: Control = %Main
@onready var settings_panel: Control = %Settings
@onready var shift_panel: Control = %Shift
@onready var night_number: Label = %NightNumber
@onready var boot_progress: ProgressBar = %BootProgress
@onready var start_button: Button = %Start
@onready var continue_button: Button = %Continue
@onready var no_save: Label = %NoSave
@onready var settings_button: Button = %OpenSettings
@onready var exit_button: Button = %Exit
@onready var reset_settings_button: Button = %ResetSettings
@onready var settings_back: Button = %SettingsBack
@onready var music_slider: HSlider = %MusicVolume
@onready var ambience_slider: HSlider = %AmbienceVolume
@onready var effects_slider: HSlider = %EffectsVolume
@onready var language_button: Button = %LanguageSelect
@onready var settings_save_timer: Timer = %SettingsSaveTimer
@onready var cursor: TextureRect = %Cursor
@onready var music: AudioStreamPlayer = $Music
@onready var focus_feedback: AudioStreamPlayer = %FocusFeedback
@onready var feedback: AudioStreamPlayer = %Feedback
@onready var terminal_feedback: AudioStreamPlayer = %TerminalFeedback
@onready var hard_drive_boot: AudioStreamPlayer = %HardDriveBoot

var settings_file := ConfigFile.new()
var quitting := false
var _starting_shift := false
var desktop: DispatchDesktop
var music_fade: Tween
var save_panel: VBoxContainer
var pause_menu: PauseMenu
var _language_switched := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if OS.has_feature("android"):
		get_tree().quit_on_go_back = false
	if MOBILE_LAYOUT.is_expanded(get_window()):
		$Screen.clip_contents = false
		$Screen/Surface.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		$VHS.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		$VHS.material.set_shader_parameter("use_screen_mask", false)
		$Glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		$Bezel.hide()
		resized.connect(_layout_expanded_menu)
		_layout_expanded_menu()
	_load_settings()
	_start_audio_loops()
	music_slider.value_changed.connect(_on_volume_changed.bind(&"Music", "music"))
	ambience_slider.value_changed.connect(_on_volume_changed.bind(&"Ambience", "ambience"))
	effects_slider.value_changed.connect(_on_volume_changed.bind(&"Effects", "effects"))
	settings_save_timer.timeout.connect(_save_settings)
	settings_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_build_pause_menu()
	_setup_language_button()

	_build_save_panel()
	start_button.pressed.connect(_request_new_shift)
	continue_button.pressed.connect(_show_saves)
	settings_button.pressed.connect(_open_settings)
	exit_button.pressed.connect(_exit_game)
	reset_settings_button.pressed.connect(_reset_settings)
	settings_back.pressed.connect(_show_main.bind(settings_button))
	_show_main(start_button)

	for button in [start_button, continue_button, settings_button, exit_button, reset_settings_button, settings_back, language_button]:
		if not OS.has_feature("android"):
			button.mouse_entered.connect(button.grab_focus)
		button.gui_input.connect(_on_button_input)
	for control in [start_button, continue_button, settings_button, exit_button, reset_settings_button, settings_back,
			language_button, music_slider, ambience_slider, effects_slider]:
		control.focus_entered.connect(focus_feedback.play)
	for slider in [music_slider, ambience_slider, effects_slider]:
		slider.gui_input.connect(_on_slider_input.bind(slider))
	get_viewport().gui_focus_changed.connect(_move_cursor)
	_blink_logo()


func _blink_logo() -> void:
	var logo: TextureRect = $Screen/Header/DispatchLogo
	var on: Texture2D = load("res://assets/menu/ui/logo_pager_on.png")
	var off: Texture2D = load("res://assets/menu/ui/logo_pager_off.png")
	var blink := create_tween().set_loops()
	blink.tween_callback(func(): logo.texture = off).set_delay(0.55)
	blink.tween_callback(func(): logo.texture = on).set_delay(0.55)


func _layout_expanded_menu() -> void:
	$Screen.position = (MOBILE_LAYOUT.safe_rect(size, get_window()).get_center() - $Screen.size * 0.5).round()
	$Screen/Surface.position = -$Screen.position
	$Screen/Surface.size = size
	$VHS.material.set_shader_parameter("raster_size", size)
	$Gameplay/VHS.material.set_shader_parameter("raster_size", size)


func _start_audio_loops() -> void:
	focus_feedback.stream = FOCUS_SOUND
	(music.stream as AudioStreamOggVorbis).loop = true
	_play_menu_music()
	for player: AudioStreamPlayer in [$ServerHum, $TapeHiss]:
		var sound := player.stream as AudioStreamWAV
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = roundi(sound.get_length() * sound.mix_rate) - 1
		player.play()


func _play_menu_music() -> void:
	_stop_menu_music()
	_set_music_fade_level(0.0)
	music.play()
	music_fade = create_tween()
	music_fade.tween_method(_set_music_fade_level, 0.0, 1.0, MUSIC_FADE_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_music_fade_level(level: float) -> void:
	music.volume_db = linear_to_db(maxf(level, 0.001))


func _stop_menu_music() -> void:
	if music_fade != null:
		music_fade.kill()
		music_fade = null
	music.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_exit_game()
	elif OS.has_feature("android") and is_node_ready():
		match what:
			NOTIFICATION_WM_GO_BACK_REQUEST:
				_android_back()
			NOTIFICATION_APPLICATION_PAUSED:
				if is_instance_valid(desktop):
					desktop.save_automatically()
				if not settings_save_timer.is_stopped():
					settings_save_timer.stop()
					_save_settings()
				# Leaving the app mid-shift lands on the pause menu when the player comes back.
				if not open_pause():
					get_tree().paused = true
			NOTIFICATION_APPLICATION_RESUMED:
				if not pause_menu.is_open():
					get_tree().paused = false
				if MOBILE_LAYOUT.is_expanded(get_window()):
					_layout_expanded_menu.call_deferred()
					if is_instance_valid(desktop):
						desktop.refresh_screen_layout.call_deferred()


func _android_back() -> void:
	if quitting:
		return
	if pause_menu.is_open():
		pause_menu.back()
	elif is_instance_valid(desktop):
		desktop.android_back()
	elif settings_panel.visible or save_panel.visible:
		_show_main(settings_button)
	elif main_panel.visible:
		_exit_game()


func _exit_game() -> void:
	if quitting:
		return
	quitting = true
	pause_menu.resume()
	if is_instance_valid(desktop):
		desktop.save_automatically()
		desktop.stop_audio()
	if not settings_save_timer.is_stopped():
		settings_save_timer.stop()
		_save_settings()
	exit_button.disabled = true
	await get_tree().create_timer(0.1).timeout
	_stop_menu_music()
	for player: AudioStreamPlayer in [
		$ServerHum, $TapeHiss, feedback, focus_feedback, terminal_feedback, hard_drive_boot,
	]:
		player.stop()
	await get_tree().create_timer(0.08).timeout
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (settings_panel.visible or save_panel.visible):
		get_viewport().set_input_as_handled()
		_show_main(settings_button)

func _show_main(focus_button: Button) -> void:
	_refresh_save_button()
	save_panel.hide()
	settings_panel.hide()
	shift_panel.hide()
	header.show()
	main_panel.show()
	focus_button.grab_focus()
	_move_cursor(focus_button)


func _open_settings() -> void:
	main_panel.hide()
	settings_panel.show()
	music_slider.grab_focus()


func _request_new_shift() -> void:
	if not ShiftSaves.exists(ShiftSaves.AUTO):
		_start_shift()
	else:
		_confirm_save_action(tr("A new shift will replace the autosave."), tr("Start Shift"),
			_start_shift, _show_main.bind(start_button))


func _start_shift(data: Dictionary = {}, carried_account: ShopAccount = null, angry: bool = false,
		carryover: Array[Dictionary] = [], personal_carryover: Dictionary = {}, lab_settings: Dictionary = {}) -> void:
	if quitting or _starting_shift or is_instance_valid(desktop):
		return
	_starting_shift = true
	main_panel.hide()
	save_panel.hide()
	header.hide()
	_stop_menu_music()
	_show_gameplay(true)
	await _play_shift_intro(1 if carried_account == null else carried_account.shift, data.is_empty())
	if quitting:
		return
	desktop = DESKTOP.instantiate() as DispatchDesktop
	desktop.play_night_one = true
	desktop.saving_enabled = lab_settings.is_empty()
	desktop.developer_settings = lab_settings
	desktop.shop_account = carried_account
	desktop.johnny_angry = angry
	desktop.carried_cases = carryover
	desktop.personal_carryover = personal_carryover
	desktop.loaded_shift = data
	desktop.return_to_title.connect(_return_from_desktop)
	desktop.next_night_requested.connect(_start_next_night)
	desktop.restart_night_requested.connect(_restart_night)
	desktop.developer_night_requested.connect(_start_developer_night)
	desktop.shutdown_finished.connect(_exit_game)
	desktop.wallpaper_id = str(settings_file.get_value("display", "wallpaper", DispatchDesktop.DEFAULT_WALLPAPER))
	desktop.wallpaper_changed.connect(_on_wallpaper_changed)
	desktop.pause_requested.connect(open_pause)
	pause_menu.testing_shift = not lab_settings.is_empty()
	$Gameplay.add_child(desktop)
	$Gameplay.move_child(desktop, 0)
	var reveal := create_tween()
	reveal.tween_property(shift_panel, "modulate:a", 0.0, 0.26)
	await reveal.finished
	shift_panel.hide()
	_starting_shift = false


func _play_shift_intro(number: int, new_night: bool) -> void:
	var card: Control = $Shift/NightCard
	var line: ColorRect = $Shift/Phosphor
	var boot: Control = $Shift/Boot
	shift_panel.modulate.a = 1.0
	shift_panel.show()
	boot.hide()
	line.hide()
	card.visible = new_night
	if new_night:
		night_number.text = tr("Night %d") % number
		card.modulate.a = 0.0
		var title := create_tween().set_trans(Tween.TRANS_SINE)
		title.tween_property(card, "modulate:a", 1.0, 0.18)
		title.tween_interval(1.05)
		title.tween_property(card, "modulate:a", 0.0, 0.22)
		await title.finished
		card.hide()
	if quitting:
		return
	terminal_feedback.play()
	line.modulate.a = 1.0
	line.show()
	var turn_on := create_tween()
	turn_on.tween_property(line, "modulate:a", 0.0, 0.20)
	await turn_on.finished
	line.hide()
	if quitting:
		return
	hard_drive_boot.play()
	boot.modulate.a = 0.0
	boot.pivot_offset = boot.size * 0.5
	boot.scale.y = 0.015
	boot_progress.value = 0
	boot.show()
	var booting := create_tween().set_parallel(true)
	booting.tween_property(boot, "modulate:a", 1.0, 0.18)
	booting.tween_property(boot, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	booting.tween_property(boot_progress, "value", 100.0, 0.83).set_trans(Tween.TRANS_QUAD)
	await booting.finished


func _start_next_night() -> void:
	if (_starting_shift or not is_instance_valid(desktop) or not desktop.night.summary_ready or desktop.night.failed()
			or desktop.shop_account.shift >= ShopAccount.LAST_CAMPAIGN_SHIFT):
		return
	var account := desktop.shop_account
	var angry := desktop.personal_inbox.answered_angry()
	var carryover := desktop.night.handoff_cases()
	var personal_carryover := desktop.personal_inbox.blue_cat_state()
	var lab_settings := desktop.developer_settings
	_discard_desktop()
	account.start_shift()
	_start_shift({}, account, angry, carryover, personal_carryover, lab_settings)


func _restart_night() -> void:
	if _starting_shift or not is_instance_valid(desktop) or not desktop.night.failed():
		return
	var checkpoint := desktop.restart_checkpoint()
	var account := ShopAccount.new()
	account.restore(checkpoint.shop)
	var carryover: Array[Dictionary] = []
	carryover.assign(checkpoint.carried_cases)
	var lab_settings := desktop.developer_settings
	_discard_desktop()
	_start_shift({}, account, checkpoint.johnny_angry, carryover, checkpoint.personal, lab_settings)


func _start_developer_night(number: int, automatic: bool, queues: Dictionary) -> void:
	if _starting_shift or not is_instance_valid(desktop) or not desktop._developer_available() \
			or number < 1 or number > ShopAccount.LAST_CAMPAIGN_SHIFT:
		return
	desktop.save_automatically()
	_discard_desktop()
	var account := ShopAccount.new()
	account.shift = number - 1
	account.start_shift()
	_start_shift({}, account, false, [], {}, {"automatic": automatic, "queues": queues})


func _discard_desktop() -> void:
	pause_menu.resume()
	desktop.saving_enabled = false
	desktop.stop_audio()
	desktop.hide()
	desktop.queue_free()
	desktop = null


func _show_gameplay(active: bool) -> void:
	$Gameplay.visible = active
	$Screen.visible = not active
	$Bezel.visible = not active and not MOBILE_LAYOUT.is_expanded(get_window())
	$Glass.visible = not active
	%VHS.visible = not active
	$ServerHum.stream_paused = active
	$TapeHiss.stream_paused = active


func _return_from_desktop() -> void:
	pause_menu.resume()
	hard_drive_boot.stop()
	desktop.hide()
	desktop.queue_free()
	desktop = null
	_show_gameplay(false)
	_play_menu_music()
	_show_main(start_button)

# --- Pause --------------------------------------------------------------------------------------

func _build_pause_menu() -> void:
	pause_menu = PauseMenu.new()
	pause_menu.host = self
	$Gameplay.add_child(pause_menu)
	pause_menu.title_requested.connect(_return_to_title_from_pause)
	pause_menu.resumed.connect(_after_pause)


## Opens the pause menu over a running shift. Returns false when there is nothing to pause
## (title screen, night intro) or the shift cannot be paused right now (jump scare, shutdown).
func open_pause() -> bool:
	if quitting or _starting_shift or not is_instance_valid(desktop) or not desktop.can_pause():
		return false
	return pause_menu.open()


func _after_pause() -> void:
	if _language_switched and is_instance_valid(desktop):
		desktop.refresh_language()
	_language_switched = false


func _return_to_title_from_pause() -> void:
	if is_instance_valid(desktop) and not quitting:
		desktop.system.return_title()


func volume(key: String) -> float:
	var defaults := {"music": DEFAULT_MUSIC, "ambience": DEFAULT_AMBIENCE, "effects": DEFAULT_EFFECTS}
	return float(settings_file.get_value("audio", key, defaults[key]))


func set_volume(key: String, value: float) -> void:
	var slider: HSlider = {"music": music_slider, "ambience": ambience_slider, "effects": effects_slider}[key]
	slider.value = value


func language_info() -> Dictionary:
	return GameLocale.info(GameLocale.current())


func change_language(step: int) -> void:
	_change_language(step)
	_language_switched = true


func _move_cursor(control: Control) -> void:
	cursor.visible = is_instance_valid(control) and control.get_parent() == main_panel and control is Button
	if cursor.visible:
		cursor.position = control.position + Vector2(17, 18)


func _build_save_panel() -> void:
	save_panel = TerminalUI.column($Screen, 12)
	save_panel.theme = TerminalUI.make_theme()
	save_panel.theme.default_font_size = 17
	TerminalUI.place(save_panel, 128, 212, 544, 250)
	save_panel.hide()


func _refresh_save_button() -> void:
	continue_button.disabled = not ShiftSaves.exists(ShiftSaves.AUTO) and not ShiftSaves.exists(ShiftSaves.MANUAL)
	no_save.visible = continue_button.disabled
	start_button.focus_neighbor_bottom = NodePath("../OpenSettings" if continue_button.disabled else "../Continue")
	settings_button.focus_neighbor_top = NodePath("../Start" if continue_button.disabled else "../Continue")


func _show_saves() -> void:
	main_panel.hide()
	save_panel.show()
	TerminalUI.clear(save_panel)
	TerminalUI.label(save_panel, tr("Saves"), 24, true)
	var first: Button
	for slot: String in [ShiftSaves.AUTO, ShiftSaves.MANUAL]:
		var data := ShiftSaves.read(slot)
		var row := TerminalUI.row(TerminalUI.panel(save_panel, "dialog", 8, 10), 8)
		var labels := TerminalUI.column(row, 4)
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := tr("Autosave") if slot == ShiftSaves.AUTO else tr("Manual save")
		TerminalUI.label(labels, title, 16, true)
		if data.is_empty():
			if ShiftSaves.exists(slot):
				TerminalUI.muted(labels, tr("Could not read"))
				TerminalUI.button(row, tr("Delete"), _confirm_delete_save.bind(slot, title))
			else:
				TerminalUI.muted(labels, tr("Empty"))
			continue
		var minute: int = data.session.minute
		var time := "%d:%02d AM" % [12 if minute < 60 else floori(minute / 60.0), minute % 60]
		TerminalUI.muted(labels, tr("Night %d · %s") % [data.shop.shift,
			tr("Shift complete") if data.night.summary_ready else time])
		var load_button := TerminalUI.button(row, tr("Load"), _load_shift.bind(slot), "", "log")
		TerminalUI.emphasis(load_button)
		TerminalUI.button(row, tr("Delete"), _confirm_delete_save.bind(slot, title))
		if first == null:
			first = load_button
	var back := TerminalUI.button(save_panel, tr("Back"), _show_main.bind(start_button))
	(first if first != null else back).grab_focus()


func _load_shift(slot: String) -> void:
	var data := ShiftSaves.read(slot)
	if data.is_empty():
		_show_saves()
	else:
		_start_shift(data)


func _confirm_delete_save(slot: String, title: String) -> void:
	_confirm_save_action(tr("Delete save “%s”?") % title, tr("Delete"),
		_delete_save.bind(slot), _show_saves)


func _delete_save(slot: String) -> void:
	var error := ShiftSaves.remove(slot)
	_show_saves()
	if error != OK:
		TerminalUI.label(save_panel, tr("Could not delete the save."), 14).modulate = TerminalUI.AMBER


func _confirm_save_action(text: String, label: String, confirm: Callable, cancel: Callable) -> void:
	main_panel.hide()
	save_panel.show()
	TerminalUI.clear(save_panel)
	var layout := TerminalUI.column(TerminalUI.panel(save_panel, "dialog", 8, 12), 12)
	TerminalUI.label(layout, text, 17, true)
	var actions := TerminalUI.row(layout, 8)
	TerminalUI.emphasis(TerminalUI.button(actions, label, confirm), TerminalUI.AMBER)
	TerminalUI.button(actions, tr("Cancel"), cancel).grab_focus()


func _on_button_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_play_feedback(MOUSE_SOUND)
	elif event.is_action_pressed("ui_accept"):
		_play_feedback(KEY_SOUND)


func _play_feedback(sound: AudioStream) -> void:
	feedback.stream = sound
	feedback.play()


func _load_settings() -> void:
	settings_file.load(SETTINGS_PATH)
	GameLocale.load_from(settings_file)
	_apply_audio_settings()


func _setup_language_button() -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := language_button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = 16.0
		language_button.add_theme_stylebox_override(state, style)
	language_button.add_theme_constant_override("h_separation", 14)
	language_button.pressed.connect(_change_language.bind(1))
	language_button.gui_input.connect(_on_language_input)
	_show_language()


func _show_language() -> void:
	var language := GameLocale.info(GameLocale.current())
	language_button.text = language.name
	language_button.icon = language.flag
	language_button.accessibility_name = "%s: %s" % [tr("Language"), language.name]


func _change_language(step: int) -> void:
	var code := GameLocale.cycle(GameLocale.current(), step)
	GameLocale.apply(code)
	settings_file.set_value(GameLocale.SECTION, GameLocale.KEY, code)
	_show_language()
	settings_save_timer.stop()
	_save_settings()


func _on_language_input(event: InputEvent) -> void:
	for direction: Array in [["ui_left", -1], ["ui_right", 1]]:
		if event.is_action_pressed(direction[0]):
			_play_feedback(KEY_SOUND)
			_change_language(direction[1])
			language_button.accept_event()
			return


func _reset_settings() -> void:
	settings_file.set_value("audio", "music", DEFAULT_MUSIC)
	settings_file.set_value("audio", "ambience", DEFAULT_AMBIENCE)
	settings_file.set_value("audio", "effects", DEFAULT_EFFECTS)
	_apply_audio_settings()
	settings_save_timer.stop()
	_save_settings()


func _apply_audio_settings() -> void:
	music_slider.set_value_no_signal(float(settings_file.get_value("audio", "music", DEFAULT_MUSIC)))
	ambience_slider.set_value_no_signal(float(settings_file.get_value("audio", "ambience", DEFAULT_AMBIENCE)))
	effects_slider.set_value_no_signal(float(settings_file.get_value("audio", "effects", DEFAULT_EFFECTS)))
	_set_bus_volume(&"Music", music_slider.value)
	_set_bus_volume(&"Ambience", ambience_slider.value)
	_set_bus_volume(&"Effects", effects_slider.value)


func _on_volume_changed(value: float, bus_name: StringName, key: String) -> void:
	_set_bus_volume(bus_name, value)
	settings_file.set_value("audio", key, value)
	settings_save_timer.start()


func _set_bus_volume(bus_name: StringName, value: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(bus, is_zero_approx(value))
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.001)))


func _on_slider_input(event: InputEvent, slider: HSlider) -> void:
	if event is InputEventPanGesture:
		slider.value -= event.delta.y * 0.02
		slider.accept_event()


func _on_wallpaper_changed(id: String) -> void:
	settings_file.set_value("display", "wallpaper", id)
	_save_settings()


func _save_settings() -> void:
	var error := settings_file.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save menu settings: %s" % error_string(error))
