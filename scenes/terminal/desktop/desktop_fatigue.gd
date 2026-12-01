extends RefCounted
## Tired-operator effects on the desktop: heavy eyelids, microsleep and misperceived sounds or visions.

const FATIGUE_SOUNDS := {
	NightOne.FatigueCue.KNOCK: [preload("res://assets/audio/dispatch/office_door_knock.mp3"), -16.0],
	NightOne.FatigueCue.SCRATCH: [preload("res://assets/audio/horror/phantom_scratch.wav"), -12.0],
	NightOne.FatigueCue.BANG: [preload("res://assets/audio/horror/phantom_bang.wav"), -13.0],
	NightOne.FatigueCue.WHISPER: [preload("res://assets/audio/horror/distant_voice.wav"), -19.0],
}

var _desktop: DispatchDesktop
var _eyelids: ColorRect
var _sleep_motion: Tween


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


func stop() -> void:
	var d := _desktop
	if _sleep_motion != null:
		_sleep_motion.kill()
	d._microsleep = false
	if _eyelids != null:
		_eyelids.color.a = 0.0
		_eyelids.hide()
	if d._fatigue_vision != null:
		d._fatigue_vision.stop()
	if d.audio.fatigue != null:
		d.audio.fatigue.stop()
