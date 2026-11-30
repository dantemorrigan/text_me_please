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

@onready var header: Control = %Header
@onready var main_panel: Control = %Main
@onready var settings_panel: Control = %Settings
@onready var shift_panel: Control = %Shift
@onready var start_button: Button = %Start
@onready var settings_button: Button = %OpenSettings
@onready var exit_button: Button = %Exit
@onready var settings_back: Button = %SettingsBack
@onready var music_slider: HSlider = %MusicVolume
@onready var ambience_slider: HSlider = %AmbienceVolume
@onready var effects_slider: HSlider = %EffectsVolume
@onready var settings_save_timer: Timer = %SettingsSaveTimer
@onready var cursor: TextureRect = %Cursor
@onready var music: AudioStreamPlayer = $Music
@onready var focus_feedback: AudioStreamPlayer = %FocusFeedback
@onready var feedback: AudioStreamPlayer = %Feedback
@onready var terminal_feedback: AudioStreamPlayer = %TerminalFeedback

var settings_file := ConfigFile.new()
var shop_account := ShopAccount.new()
var quitting := false
var desktop: DispatchDesktop
var music_fade: Tween


func _ready() -> void:
	TranslationServer.set_locale("ru")
	get_tree().auto_accept_quit = false
	_load_settings()
	shop_account.restore(settings_file.get_value("shop", "account", {}))
	shop_account.save_requested.connect(_save_shop_account)
	_start_audio_loops()
	music_slider.value_changed.connect(_on_volume_changed.bind(&"Music", "music"))
	ambience_slider.value_changed.connect(_on_volume_changed.bind(&"Ambience", "ambience"))
	effects_slider.value_changed.connect(_on_volume_changed.bind(&"Effects", "effects"))
	settings_save_timer.timeout.connect(_save_settings)

	start_button.pressed.connect(_start_shift)
	settings_button.pressed.connect(_open_settings)
	exit_button.pressed.connect(_exit_game)
	settings_back.pressed.connect(_show_main.bind(settings_button))
	_show_main(start_button)

	for button in [start_button, settings_button, exit_button, settings_back]:
		button.mouse_entered.connect(button.grab_focus)
		button.gui_input.connect(_on_button_input)
	for control in [start_button, settings_button, exit_button, settings_back,
			music_slider, ambience_slider, effects_slider]:
		control.focus_entered.connect(focus_feedback.play)
	for slider in [music_slider, ambience_slider, effects_slider]:
		slider.gui_input.connect(_on_slider_input.bind(slider))
	get_viewport().gui_focus_changed.connect(_move_cursor)


func _start_audio_loops() -> void:
	focus_feedback.stream = FOCUS_SOUND
	(music.stream as AudioStreamOggVorbis).loop = true
	_play_menu_music()
	for player: AudioStreamPlayer in [$ServerHum, $TapeHiss]:
		var sound := player.stream as AudioStreamWAV
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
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


func _exit_game() -> void:
	if quitting:
		return
	quitting = true
	if is_instance_valid(desktop):
		desktop.stop_audio()
	if not settings_save_timer.is_stopped():
		settings_save_timer.stop()
		_save_settings()
	exit_button.disabled = true
	await get_tree().create_timer(0.1).timeout
	_stop_menu_music()
	for player: AudioStreamPlayer in [
		$ServerHum, $TapeHiss, feedback, focus_feedback, terminal_feedback,
	]:
		player.stop()
	await get_tree().create_timer(0.08).timeout
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and settings_panel.visible:
		get_viewport().set_input_as_handled()
		_show_main(settings_button)

func _show_main(focus_button: Button) -> void:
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


func _start_shift() -> void:
	main_panel.hide()
	header.hide()
	shift_panel.show()
	_stop_menu_music()
	terminal_feedback.play()
	await get_tree().create_timer(0.42).timeout
	if quitting:
		return
	shift_panel.hide()
	shop_account.start_shift()
	desktop = DESKTOP.instantiate() as DispatchDesktop
	desktop.shop_account = shop_account
	desktop.return_to_title.connect(_return_from_desktop)
	desktop.shutdown_finished.connect(_exit_game)
	desktop.wallpaper_id = str(settings_file.get_value("display", "wallpaper", DispatchDesktop.DEFAULT_WALLPAPER))
	desktop.wallpaper_changed.connect(_on_wallpaper_changed)
	_show_gameplay(true)
	$Gameplay.add_child(desktop)
	$Gameplay.move_child(desktop, 0)


func _show_gameplay(active: bool) -> void:
	$Gameplay.visible = active
	$Screen.visible = not active
	$Bezel.visible = not active
	$Glass.visible = not active
	%VHS.visible = not active


func _return_from_desktop() -> void:
	desktop.hide()
	desktop.queue_free()
	desktop = null
	_show_gameplay(false)
	_play_menu_music()
	_show_main(start_button)

func _move_cursor(control: Control) -> void:
	cursor.visible = control.get_parent() == main_panel and control is Button
	if cursor.visible:
		cursor.position = control.position + Vector2(17, 18)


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


func _save_shop_account() -> void:
	settings_file.set_value("shop", "account", shop_account.snapshot())
	_save_settings()


func _save_settings() -> void:
	var error := settings_file.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save menu settings: %s" % error_string(error))
