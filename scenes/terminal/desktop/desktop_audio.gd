extends RefCounted
## Every AudioStreamPlayer of the dispatch desktop and the cues played through them.

const SOUND_PATH := "res://assets/audio/dispatch/"
const PERSONAL_AMBIENCE := preload("res://assets/audio/horror/distant_voice.wav")
const REBOOT_CUT := preload("res://assets/audio/horror/reboot_cut.wav")
const REBOOT_AMBIENCE := preload("res://assets/audio/horror/low_pressure.wav")
const CLICK := preload("res://assets/audio/sfx/mouse_click.wav")
const RELAY_TICK := preload("res://assets/audio/sfx/relay_tick.wav")
const COFFEE_SPILL := preload("res://assets/audio/activity/coffee_spill.wav")
const OFFICE_STEPS := preload("res://assets/audio/activity/office_steps.wav")
const OFFICE_KNOCK := preload("res://assets/audio/dispatch/office_door_knock.mp3")
const VOICE_PATH := "res://assets/audio/voices/"
## Event cues from tools/event_sfx.py: every kind of event has its own timbre (see assets/audio/events/README.md).
const EVENT_PATH := "res://assets/audio/events/"
const CAMERA_LOST_DB := -4.0
const CAMERA_LOST_AWAY_DB := -11.0
## Babble banks from tools/voice_babble.py: three takes of short, medium and long phrases.
const VOICE_PROFILES: Array[String] = ["boss", "police", "watchman", "male_calm", "male_nervous", "male_gruff",
	"female_warm", "female_anxious", "female_bright"]
const VOICE_SIZES: Array[String] = ["s", "m", "l"]
## Every phone character keeps one voice for the whole demo.
const _CHARACTER_VOICES_RU := {
	"Начальник": "boss", "Police Desk": "police", "Ночной сторож": "watchman",
	"Гарольд Прайс": "male_calm", "Роберт Грин": "male_calm", "Нил Беннет": "male_calm",
	"Фрэнк Миллер": "male_nervous", "Мартин Хейл": "male_nervous", "Оуэн Кларк": "male_nervous",
	"Тед Уокер": "male_nervous", "Рэй Купер": "male_gruff", "Луис Морган": "male_gruff",
	"Марта Кинг": "female_warm", "Дана Брукс": "female_warm", "Айрин Уэллс": "female_warm",
	"Эмили Рид": "female_anxious", "Мэй Фишер": "female_anxious", "Нора Белл": "female_anxious",
	"Лена Уолш": "female_anxious", "Лорен Прайс": "female_bright", "Джулия Кент": "female_bright",
}
static var CHARACTER_VOICES: Dictionary:
	get:
		return L10n.data(&"desktop_audio.CHARACTER_VOICES", _CHARACTER_VOICES_RU)
## Message chime: a full one for unread notifications, a quieter tick for a reply in the open chat.
const NOTICE_DB := -2.0
const NOTICE_SOFT_DB := -9.0
const COMPUTER_HUM_DB := -9.0
const CEILING_LIGHT_DB := -12.0
const OUTSIDE_WIND_DB := -25.0

var effects: AudioStreamPlayer
var ui_click: AudioStreamPlayer
var phone: AudioStreamPlayer
var wind: AudioStreamPlayer
var computer_hum: AudioStreamPlayer
var ceiling_light: AudioStreamPlayer
var consumption: AudioStreamPlayer
var hard_drive_boot: AudioStreamPlayer
var courier_knock: AudioStreamPlayer
var office_knock: AudioStreamPlayer
var horror: AudioStreamPlayer
var horror_ambience: AudioStreamPlayer
var voice: AudioStreamPlayer
var notice: AudioStreamPlayer
var activity: AudioStreamPlayer
var fatigue: AudioStreamPlayer
var camera_signal: AudioStreamPlayer

var _desktop: DispatchDesktop
var _phone_voices: Dictionary[String, AudioStream] = {}
var _looped_clips: Dictionary[String, AudioStreamWAV] = {}


func _init(desktop: DispatchDesktop) -> void:
	_desktop = desktop


func build() -> void:
	voice = _player(&"Voices")
	for profile in VOICE_PROFILES:
		for size in VOICE_SIZES:
			_phone_voices[profile + "_" + size] = _voice_bank(profile, size)
	notice = _player(&"Effects", NOTICE_DB)
	notice.stream = cue("chat_incoming")
	effects = _player(&"Effects")
	activity = _player(&"Effects", -9.0)
	consumption = _player(&"Effects", -5.0)
	hard_drive_boot = _player(&"Effects", -10.0)
	hard_drive_boot.stream = cue("hard_drive_boot")
	courier_knock = _player(&"Effects", -10.0)
	courier_knock.stream = cue("courier_knock_distant")
	office_knock = _player(&"Effects", -10.0)
	office_knock.stream = OFFICE_KNOCK
	fatigue = _player(&"Effects", -16.0)
	camera_signal = _player(&"Effects", CAMERA_LOST_DB)
	camera_signal.stream = _camera_lost_bank()
	horror = _player(&"Effects", -2.0)
	horror_ambience = _player(&"Ambience", -5.0)
	ui_click = _player(&"Effects", -3.0)
	ui_click.stream = CLICK
	phone = _player(&"Effects", -3.0)
	wind = _player(&"Ambience", OUTSIDE_WIND_DB)
	wind.stream = cue("winter_wind_loop")
	wind.play()
	computer_hum = _player(&"Ambience", -32.0)
	computer_hum.stream = cue("computer_running_loop")
	computer_hum.play()
	ceiling_light = _player(&"Ambience", -42.0)
	ceiling_light.stream = cue("ceiling_light_loop")
	ceiling_light.play()
	var room_fade := _desktop.create_tween().set_parallel()
	room_fade.tween_property(computer_hum, "volume_db", COMPUTER_HUM_DB, 0.9)
	room_fade.tween_property(ceiling_light, "volume_db", CEILING_LIGHT_DB, 0.9)


func stop_all() -> void:
	for player in [effects, ui_click, phone, wind, computer_hum, ceiling_light, consumption,
			hard_drive_boot, courier_knock, office_knock, voice, notice, horror, horror_ambience, activity, camera_signal]:
		player.stop()


static var _sound_cache: Dictionary = {}


static func cue(filename: String) -> AudioStream:
	var path := SOUND_PATH + filename + ".wav"
	if not _sound_cache.has(path):
		_sound_cache[path] = load(path) as AudioStream
	return _sound_cache[path]


func play_cue(filename: String) -> void:
	_play_effect(cue(filename))


static func event(filename: String) -> AudioStream:
	var path := EVENT_PATH + filename + ".wav"
	if not _sound_cache.has(path):
		_sound_cache[path] = load(path) as AudioStream
	return _sound_cache[path]


func play_event(filename: String) -> void:
	_play_effect(event(filename))


## Notification sound, picked by what happened; silent when the player turned notification sounds off in Settings.
func play_notice(soft: bool = false, app: String = "Dispatch", target: String = "", title: String = "") -> void:
	if not GameSettings.notification_sounds():
		return
	var sound := notice_sound(app, target, title)
	if sound.is_empty():
		return
	notice.stream = event(sound) if sound != "chat_incoming" else cue(sound)
	notice.volume_db = NOTICE_SOFT_DB if soft else NOTICE_DB
	notice.play()


## Event → sound map. Empty means the event already has its own cue (camera loss).
static func notice_sound(app: String, target: String, title: String) -> String:
	if app == "Запасы" or app == L10n.t("Запасы"):
		return "supplies_low"
	match app:
		"Crews":
			return "crew_radio"
		"Police Line":
			return "police_notice"
		"Cameras":
			if title in [L10n.t("Замок перегревается"), L10n.t("Сработала защита замка")]:
				return "lock_overheat"
			if target.begins_with("channel/") \
					and title == L10n.t("Камера %02d без сигнала") % (target.trim_prefix("channel/").to_int() + 1):
				return ""
			return "security_alert"
		"Dispatch":
			if target == "generator" or title == L10n.t("Линия перегружена"):
				return "power_warning"
			if target == PersonalInbox.TARGET:
				return "pager_beep"
	return "chat_incoming"


## Picture tears on a camera: loud when its channel is on screen, muffled when it drops somewhere else.
func play_camera_lost(on_screen: bool) -> void:
	camera_signal.volume_db = CAMERA_LOST_DB if on_screen else CAMERA_LOST_AWAY_DB
	camera_signal.play()


func click() -> void:
	ui_click.play()


func play_phone_voice() -> void:
	var call := _desktop.session.call
	var text := ""
	if not call.get("messages", []).is_empty():
		text = str(call.messages.back().get("text", ""))
	voice.stream = _phone_voices[voice_profile(call) + "_" + voice_size(text)]
	voice.play()


static func voice_profile(call: Dictionary) -> String:
	var party := str(call.get("party", ""))
	if CHARACTER_VOICES.has(party):
		return CHARACTER_VOICES[party]
	match str(call.get("voice", "male")):
		"boss":
			return "boss"
		"female":
			return ["female_warm", "female_anxious", "female_bright"][absi(party.hash()) % 3]
	return ["male_calm", "male_nervous", "male_gruff"][absi(party.hash()) % 3]


## Short babble for short lines, so a reply never outlasts its text by much.
static func voice_size(text: String) -> String:
	if text.length() < 45:
		return "s"
	return "m" if text.length() < 110 else "l"


func play_personal_ambience() -> void:
	horror_ambience.stream = PERSONAL_AMBIENCE
	horror_ambience.play()


func play_office_knock(volume: float) -> void:
	office_knock.volume_db = volume
	office_knock.play()


func play_supply_sound(id: String) -> void:
	consumption.stream = cue("food_bite" if id == "food" else "drink_sip")
	consumption.play()


func activity_cue(id: String) -> void:
	match id:
		"steps":
			activity.stream = OFFICE_STEPS
			activity.play()
		"breath":
			activity.stream = cue("operator_breath_a")
			activity.play()
		"latch":
			play_cue("light_switch_on")
		"spill":
			_play_effect(COFFEE_SPILL)
		"relay_tick":
			_play_effect(RELAY_TICK)


func activity_motion(active: bool, kind: String) -> void:
	if not active:
		activity.stop()
		return
	activity.stream = _looped_clip("generator_crank" if kind == "generator" else "coffee_stream")
	activity.play()


## Stops looping activity sounds, but lets the footsteps of leaving the room finish.
func stop_activity_loop() -> void:
	if is_instance_valid(activity) and activity.stream != OFFICE_STEPS:
		activity.stop()


func _looped_clip(filename: String) -> AudioStreamWAV:
	if not _looped_clips.has(filename):
		var clip := load("res://assets/audio/activity/" + filename + ".wav").duplicate() as AudioStreamWAV
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = roundi(clip.get_length() * clip.mix_rate) - 1
		_looped_clips[filename] = clip
	return _looped_clips[filename]


func _play_effect(stream: AudioStream) -> void:
	effects.stream = stream
	effects.play()


func _voice_bank(profile: String, size: String) -> AudioStreamRandomizer:
	var bank := AudioStreamRandomizer.new()
	bank.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	bank.random_pitch = 1.04
	for take in range(1, 4):
		bank.add_stream(-1, load("%s%s_%s%d.wav" % [VOICE_PATH, profile, size, take]) as AudioStream)
	return bank


func _camera_lost_bank() -> AudioStreamRandomizer:
	var bank := AudioStreamRandomizer.new()
	bank.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	bank.random_pitch = 1.06
	for take in range(1, 4):
		bank.add_stream(-1, event("camera_lost_%d" % take))
	return bank


func _player(bus: StringName, volume: float = 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = volume
	_desktop.add_child(player)
	return player
