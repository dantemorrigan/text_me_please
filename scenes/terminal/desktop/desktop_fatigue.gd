extends RefCounted
## Tired-operator effects on the desktop: heavy eyelids, microsleep and misperceived sounds or visions.

const FATIGUE_SOUNDS := {
	NightOne.FatigueCue.KNOCK: [preload("res://assets/audio/dispatch/office_door_knock.mp3"), -16.0],
	NightOne.FatigueCue.SCRATCH: [preload("res://assets/audio/horror/phantom_scratch.wav"), -12.0],
	NightOne.FatigueCue.BANG: [preload("res://assets/audio/horror/phantom_bang.wav"), -13.0],
	NightOne.FatigueCue.WHISPER: [preload("res://assets/audio/horror/distant_voice.wav"), -19.0],
}

const MICRO_STATIC := preload("res://assets/audio/horror/static_burst.wav")
const MICRO_PRESSURE := preload("res://assets/audio/horror/low_pressure.wav")
const MICRO_SQUELCH := preload("res://assets/audio/dispatch/radio_squelch.wav")
const BLUE_CAT_SIT := preload("res://assets/terminal/cameras/feeds/cam_03_blue_cat.jpg")
const BLUE_CAT_LUNGE := preload("res://assets/terminal/cameras/feeds/cam_03_blue_cat_lunge.jpg")
const SCARE_SHADER := preload("res://scenes/terminal/scare_effect.gdshader")
const CAT_STING := preload("res://assets/audio/horror/door_breach_scare.wav")
const CAT_CUT := preload("res://assets/audio/horror/reboot_cut.wav")
const CAT_POWER_OFF := preload("res://assets/audio/dispatch/computer_power_off.wav")
const CLOCK_GLITCHES := [
	"??/??/1999  03:33",
	"01/17/1999  --:--",
	"НЕ ОБОРАЧИВАЙСЯ",
]
const TITLE_GLITCHES := [
	"ОН У ДВЕРИ",
	"СМОТРИ НАЗАД",
	"КТО-ТО СМОТРИТ",
]

var _desktop: DispatchDesktop
var _eyelids: ColorRect
var _sleep_motion: Tween
var _anomaly_tween: Tween
var _next_os_anomaly := 115
var _anomaly_index := 0
var blue_cat_active := false
var _blue_cat_rolled := false
var _blue_cat_until := -1
var _blue_cat_overlay: ColorRect
var _blue_cat_tween: Tween


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func build() -> void:
	var d := _desktop
	_eyelids = ColorRect.new()
	_eyelids.color = Color(0.005, 0.008, 0.006, 0.0)
	_eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelids.z_index = 21
	_eyelids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(_eyelids)
	d._fatigue_vision = FatigueVision.new()
	d.add_child(d._fatigue_vision)
	d._fatigue_vision.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func doze(deep: bool) -> void:
	var d := _desktop
	if d.shutting_down or d.rebooting or d._microsleep or d._fatigue_vision.active():
		return
	_eyelids.show()
	d._microsleep = deep
	if deep and d.modal_kind == "snake":
		d._close_dialog(false)
	_sleep_motion = d.create_tween()
	_sleep_motion.tween_property(_eyelids, "color:a", 1.0 if deep else 0.80, 0.30)
	if deep:
		_sleep_motion.tween_interval(1.55)
	_sleep_motion.tween_property(_eyelids, "color:a", 0.0, 0.50)
	_sleep_motion.tween_callback(func() -> void: d._microsleep = false)


func can_show_vision(kind: NightOne.FatigueCue) -> bool:
	var d := _desktop
	if kind == NightOne.FatigueCue.ZOMBIE and is_instance_valid(d._office_view) and d._office_view.looking:
		return false
	return not d.shutting_down and not d.rebooting and not d._microsleep \
		and not d.audio.office_knock.playing and not d.audio.courier_knock.playing and not d._fatigue_vision.active() \
		and (kind != NightOne.FatigueCue.FLOOD or d.modal_kind not in DispatchDesktop.ROOM_VIEWS)


func play_misperception(kind: NightOne.FatigueCue) -> void:
	if not can_show_vision(kind):
		return
	_notify_door_noise(kind)
	var player := _desktop.audio.fatigue
	if kind == NightOne.FatigueCue.FLOOD:
		player.stop()
		_desktop._fatigue_vision.play_flood()
		return
	if kind == NightOne.FatigueCue.ZOMBIE:
		player.stop()
		_desktop._fatigue_vision.play_door_visit()
		return
	var sound: Array = FATIGUE_SOUNDS[kind]
	player.stream = sound[0]
	player.pitch_scale = 1.0
	player.volume_db = sound[1] if kind == NightOne.FatigueCue.KNOCK else GameSettings.scare_db(sound[1])
	player.play()


## A tired operator hears it as a real noise at the door, so it is announced like one; only the
## camera or the peephole shows that nobody is there.
func _notify_door_noise(kind: NightOne.FatigueCue) -> void:
	var noise := ""
	var detail := ""
	match kind:
		NightOne.FatigueCue.KNOCK:
			noise = L10n.t("Стук в дверь диспетчерской")
			detail = L10n.t("Кто-то стучит. Проверь камеру 02 или глазок.")
		NightOne.FatigueCue.SCRATCH, NightOne.FatigueCue.ZOMBIE:
			noise = L10n.t("Скребутся в дверь диспетчерской")
			detail = L10n.t("За дверью что-то скребётся. Проверь камеру 02 или глазок.")
		NightOne.FatigueCue.BANG:
			noise = L10n.t("Удар в дверь диспетчерской")
			detail = L10n.t("В дверь чем-то ударили. Проверь камеру 02 или глазок.")
	if not noise.is_empty():
		_desktop.notices.post("Cameras", "channel/1", noise, detail)


## Subtle, non-screamer diegetic OS anomalies during late hours or tiredness:
## fleeting shadow on cameras 02/03, cold wallpaper dim on the bare desktop, or a brief clock/title glitch.
func maybe_trigger_os_anomaly() -> void:
	var d := _desktop
	if d.night == null or not d.night.automatic_story or not d.night._finished_briefing or d.session.is_ended():
		return
	if d.shutting_down or d.rebooting or d._microsleep or d._fatigue_vision.active() or is_instance_valid(d.modal):
		return
	if _anomaly_tween != null and _anomaly_tween.is_valid():
		return
	var now := d.session.minute
	if blue_cat_active and _blue_cat_until > 0 and now >= _blue_cat_until:
		clear_blue_cat()
	if not _blue_cat_rolled and not blue_cat_active and now >= 105 \
			and d.surveillance.signal_state(2) == SurveillanceSystem.SignalState.ONLINE:
		_blue_cat_rolled = true
		if randf() < 0.22:
			spawn_blue_cat(now + 30)
	var eligible: bool = (d.night is NightTwo and now >= _next_os_anomaly) \
		or (now >= 170 and float(d.night.stamina.awake) < 68.0 and now >= _next_os_anomaly)
	if not eligible:
		return
	_next_os_anomaly = now + 42
	_anomaly_index += 1
	if d.active_app == "Cameras" and is_instance_valid(d.camera_view):
		if d.camera_view.trigger_phantom_flicker():
			_play_micro_cue(FATIGUE_SOUNDS[NightOne.FatigueCue.WHISPER][0], -21.0, 0.92)
			return
	if d.active_app.is_empty():
		_play_wallpaper_chill()
	elif _anomaly_index % 2 == 0 and is_instance_valid(d.window_title):
		_play_title_glitch()
	elif is_instance_valid(d.clock):
		_play_clock_glitch()


func trigger_anomaly(kind: String) -> void:
	var d := _desktop
	if _anomaly_tween != null and _anomaly_tween.is_valid():
		_anomaly_tween.kill()
		_anomaly_tween = null
	_anomaly_index += 1
	match kind:
		"camera":
			d.surveillance.select(1)
			d.open_app("Cameras")
			if is_instance_valid(d.camera_view) and d.camera_view.trigger_phantom_flicker():
				_play_micro_cue(FATIGUE_SOUNDS[NightOne.FatigueCue.WHISPER][0], -21.0, 0.92)
		"wallpaper":
			d.taskbar.minimise_all()
			_play_wallpaper_chill()
		"clock":
			_play_clock_glitch()
		"title":
			if d.active_app.is_empty():
				d.open_app("Dispatch")
			if is_instance_valid(d.window_title):
				_play_title_glitch()
		"snake":
			d._open_dialog("snake", {})
			if is_instance_valid(d.dialogs._snake_game):
				d.dialogs._snake_game.trigger_whisper()
		"blue_cat":
			spawn_blue_cat(d.session.minute + 45)
			d.surveillance.set_online(2, true)
			d.surveillance.select(2)
			d.open_app("Cameras")


func spawn_blue_cat(until_minute: int = -1) -> void:
	blue_cat_active = true
	_blue_cat_until = until_minute
	_desktop.surveillance.set_feed(2, BLUE_CAT_SIT, null)


func clear_blue_cat() -> void:
	if not blue_cat_active:
		return
	blue_cat_active = false
	_blue_cat_until = -1
	_desktop.surveillance.set_feed(2, null, null)


## Triggered if the player clicks directly on the eerie Blue Cat sitting on Camera 03:
## lunges into the lens with a sharp jumpscare, knocks Camera 03 offline and cuts the generator/power.
func trigger_blue_cat_lunge() -> void:
	var d := _desktop
	if d.shutting_down or d.rebooting or is_instance_valid(_blue_cat_overlay):
		return
	clear_blue_cat()
	var calm := GameSettings.scare_motion(1.0)
	var softened := GameSettings.soften_scares()
	var overlay := ColorRect.new()
	overlay.color = Color.BLACK
	overlay.z_index = 58
	overlay.clip_contents = true
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.add_child(overlay)
	_blue_cat_overlay = overlay

	var pic := TextureRect.new()
	pic.texture = BLUE_CAT_LUNGE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SCARE_SHADER
	mat.set_shader_parameter("source_aspect", 4.0 / 3.0)
	mat.set_shader_parameter("output_aspect", d.size.x / maxf(d.size.y, 1.0))
	mat.set_shader_parameter("darkness", 0.36 if softened else 0.05)
	mat.set_shader_parameter("vignette", 1.25 if softened else 1.10)
	mat.set_shader_parameter("flash_amount", 0.0 if softened else 0.42)
	mat.set_shader_parameter("aberration", 0.002 if softened else 0.004 + 0.008 * calm)
	mat.set_shader_parameter("glitch_intensity", 0.05 if softened else 0.12 + 0.30 * calm)
	mat.set_shader_parameter("static_noise", 0.05 if softened else 0.06)
	mat.set_shader_parameter("lunge_blur", 0.04 if softened else 0.26 * calm)
	mat.set_shader_parameter("collapse", 0.0)
	pic.material = mat
	overlay.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.pivot_offset = d.size * 0.5
	pic.scale = Vector2.ONE * (0.98 if softened else 0.92)

	var sting := _spawn_scare_sfx(overlay, CAT_STING, GameSettings.scare_db(-8.0 if softened else -4.0), 1.02 if softened else 1.24)
	var burst := _spawn_scare_sfx(overlay, MICRO_STATIC, GameSettings.scare_db(-9.0 if softened else -6.0), 1.08)
	var cut := _spawn_scare_sfx(overlay, CAT_CUT, GameSettings.scare_db(-5.0), 1.0)
	var power_off := _spawn_scare_sfx(overlay, CAT_POWER_OFF, GameSettings.scare_db(-6.0), 1.0)
	sting.play()
	burst.play()

	var target_scale := 1.12 if softened else (1.0 + 0.46 * calm)
	var lunge_duration := 0.28 if softened else 0.16
	_blue_cat_tween = d.create_tween()
	_blue_cat_tween.tween_property(pic, "scale", Vector2.ONE * target_scale, lunge_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if softened:
		_blue_cat_tween.parallel().tween_property(mat, "shader_parameter/darkness", 0.22, lunge_duration).set_trans(Tween.TRANS_SINE)
	else:
		_blue_cat_tween.parallel().tween_property(mat, "shader_parameter/flash_amount", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blue_cat_tween.tween_interval(0.26)
	_blue_cat_tween.tween_callback(func() -> void:
		cut.play()
		power_off.play()
	)
	_blue_cat_tween.tween_property(mat, "shader_parameter/static_noise", 0.26 if softened else 0.80, 0.14)
	if not softened:
		_blue_cat_tween.parallel().tween_property(mat, "shader_parameter/collapse", 1.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_blue_cat_tween.parallel().tween_property(mat, "shader_parameter/darkness", 1.0, 0.30 if softened else 0.24)
	_blue_cat_tween.tween_callback(_finish_blue_cat_lunge)


func _spawn_scare_sfx(parent: Node, stream: AudioStream, db: float, pitch: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"Effects"
	p.volume_db = db
	p.pitch_scale = pitch
	parent.add_child(p)
	return p


func _finish_blue_cat_lunge() -> void:
	var d := _desktop
	if is_instance_valid(_blue_cat_overlay):
		_blue_cat_overlay.queue_free()
	_blue_cat_overlay = null
	_blue_cat_tween = null
	d.surveillance.set_online(2, false)
	if d.night is NightTwo and not (d.night as NightTwo).outage:
		(d.night as NightTwo)._start_outage("generator")
	elif not d.rebooting:
		d._reboot_terminal()


func play_snake_whisper_cue() -> void:
	_play_micro_cue(MICRO_SQUELCH, -19.0, 0.78)


func _play_micro_cue(stream: AudioStream, db: float, pitch: float = 1.0) -> void:
	var player := _desktop.audio.fatigue
	if not is_instance_valid(player) or player.playing:
		return
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = GameSettings.scare_db(db)
	player.play()


func _play_wallpaper_chill() -> void:
	var d := _desktop
	if not is_instance_valid(d.wallpaper):
		return
	_play_micro_cue(MICRO_PRESSURE, -22.0, 0.90)
	_anomaly_tween = d.create_tween()
	_anomaly_tween.tween_property(d.wallpaper, "modulate", Color(0.42, 0.50, 0.56, 1.0), 0.35).set_trans(Tween.TRANS_SINE)
	_anomaly_tween.tween_interval(0.95)
	_anomaly_tween.tween_property(d.wallpaper, "modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE)


func _play_clock_glitch() -> void:
	var d := _desktop
	_play_micro_cue(MICRO_SQUELCH, -20.0, 0.85)
	var raw: String = CLOCK_GLITCHES[_anomaly_index % CLOCK_GLITCHES.size()]
	var text := L10n.t(raw) if raw == "НЕ ОБОРАЧИВАЙСЯ" else raw
	d.clock.text = text
	d.clock.add_theme_color_override("font_color", Color("#d97c75"))
	_anomaly_tween = d.create_tween()
	_anomaly_tween.tween_interval(0.95)
	_anomaly_tween.tween_callback(func() -> void:
		if is_instance_valid(d.clock):
			d.clock.remove_theme_color_override("font_color")
			d.taskbar.update_clock()
	)


func _play_title_glitch() -> void:
	var d := _desktop
	_play_micro_cue(MICRO_STATIC, -19.0, 0.82)
	var saved_app := d.active_app
	d.window_title.text = L10n.t(TITLE_GLITCHES[_anomaly_index % TITLE_GLITCHES.size()])
	d.window_title.add_theme_color_override("font_color", TerminalUI.AMBER)
	_anomaly_tween = d.create_tween()
	_anomaly_tween.tween_interval(0.85)
	_anomaly_tween.tween_callback(func() -> void:
		if is_instance_valid(d.window_title):
			d.window_title.remove_theme_color_override("font_color")
			if d.active_app == saved_app and not saved_app.is_empty():
				d.window_title.text = d.tr(saved_app)
	)


func stop() -> void:
	var d := _desktop
	if _sleep_motion != null:
		_sleep_motion.kill()
	if _anomaly_tween != null:
		_anomaly_tween.kill()
		_anomaly_tween = null
	if _blue_cat_tween != null:
		_blue_cat_tween.kill()
		_blue_cat_tween = null
	if is_instance_valid(_blue_cat_overlay):
		_blue_cat_overlay.queue_free()
		_blue_cat_overlay = null
	clear_blue_cat()
	if is_instance_valid(d.wallpaper):
		d.wallpaper.modulate = Color.WHITE
	if is_instance_valid(d.clock):
		d.clock.remove_theme_color_override("font_color")
	if is_instance_valid(d.window_title):
		d.window_title.remove_theme_color_override("font_color")
	d._microsleep = false
	if _eyelids != null:
		_eyelids.color.a = 0.0
		_eyelids.hide()
	if d._fatigue_vision != null:
		d._fatigue_vision.stop()
	if d.audio.fatigue != null:
		d.audio.fatigue.stop()
