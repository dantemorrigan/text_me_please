class_name AttackerScare
extends ColorRect

signal retry_requested
signal title_requested
signal preview_closed

const ATTACK_FRAMES := {
	"courier": preload("res://assets/terminal/room/scare_courier.jpg"),
	"coat": preload("res://assets/terminal/room/scare_coat.jpg"),
}
const VHS := preload("res://scenes/terminal/peephole.gdshader")
const STING := preload("res://assets/audio/horror/door_breach_scare.wav")
const PRESSURE := preload("res://assets/audio/horror/low_pressure.wav")

var outfit := "courier"
var animate := true
var preview := false
var picture: TextureRect
var _lens := ShaderMaterial.new()
var _sting: AudioStreamPlayer
var _leaving := false


func _ready() -> void:
	color = Color.BLACK
	z_index = 60
	clip_contents = true
	if not animate:
		_show_defeat()
		return
	picture = TextureRect.new()
	picture.texture = ATTACK_FRAMES.get(outfit, ATTACK_FRAMES.courier)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lens.shader = VHS
	_lens.set_shader_parameter("peephole", false)
	_lens.set_shader_parameter("signal_tear", 0.12)
	picture.material = _lens
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_picture)
	_fit_picture()
	_play_attack()


func _play_attack() -> void:
	var in_coat := outfit == "coat"
	var side := -1.0 if in_coat else 1.0
	var approach := 0.49 if in_coat else 0.41
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.56)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Softened scares (GameSettings) keep the scene but play it quieter, with less lunge and tear;
	# the screen shake setting scales the sideways jolt.
	var calm := GameSettings.scare_motion(1.0)
	var jolt := calm * GameSettings.shake_strength()
	var lunge := 1.0 + 0.74 * calm
	var pressure := _sound(PRESSURE, GameSettings.scare_db(-26.0))
	_sting = _sound(STING, GameSettings.scare_db(-5.0), 0.87 if in_coat else 1.0)
	pressure.play()

	var sequence := create_tween()
	sequence.tween_property(shadow, "color:a", 0.28, approach).set_trans(Tween.TRANS_SINE)
	sequence.parallel().tween_property(picture, "scale", Vector2.ONE * 1.08, approach)
	sequence.parallel().tween_property(pressure, "volume_db", GameSettings.scare_db(-17.0), approach)
	sequence.tween_callback(_sting.play)
	sequence.tween_property(picture, "scale", Vector2.ONE * lunge, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	sequence.parallel().tween_property(picture, "rotation", side * 0.057 * jolt, 0.18)
	sequence.parallel().tween_property(picture, "position:x", side * size.x * 0.045 * jolt, 0.18)
	sequence.parallel().tween_property(_lens, "shader_parameter/signal_tear", 0.12 + 0.86 * calm, 0.14)
	sequence.parallel().tween_property(shadow, "color:a", 0.08 + 0.32 * (1.0 - calm), 0.18)
	sequence.parallel().tween_property(pressure, "volume_db", -32.0, 0.18)
	sequence.tween_property(picture, "position:x", -side * size.x * 0.021 * jolt, 0.09)
	sequence.parallel().tween_property(_lens, "shader_parameter/signal_tear", 0.12 + 0.32 * calm, 0.09)
	sequence.tween_property(picture, "position:x", 0.0, 0.19).set_trans(Tween.TRANS_SINE)
	sequence.parallel().tween_property(picture, "scale", Vector2.ONE * (lunge + 0.09), 0.30)
	sequence.parallel().tween_property(shadow, "color:a", 0.40, 0.30)
	sequence.tween_property(shadow, "color:a", 1.0, 0.12)
	sequence.parallel().tween_property(pressure, "volume_db", -60.0, 0.12)
	sequence.tween_callback(pressure.stop)
	sequence.tween_interval(0.14)
	sequence.tween_callback(_show_defeat)


func _sound(stream: AudioStream, level: float, pitch: float = 1.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"Effects"
	player.volume_db = level
	player.pitch_scale = pitch
	add_child(player)
	return player


func _fit_picture() -> void:
	picture.pivot_offset = picture.size * 0.5
	_lens.set_shader_parameter("output_aspect", size.x / maxf(size.y, 1.0))


func _leave(action: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	if not is_instance_valid(_sting) or not _sting.playing:
		action.call()
		return
	var fade := create_tween()
	fade.tween_property(_sting, "volume_db", -60.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fade.tween_callback(action)


func _show_defeat() -> void:
	if is_instance_valid(picture):
		picture.hide()
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := TerminalUI.column(center, 13)
	var caption := TerminalUI.label(content, L10n.t("ДИСПЕТЧЕР ПОГИБ"), 34, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", Color("#e35455"))
	var primary: Button
	if preview:
		primary = TerminalUI.button(content, L10n.t("Вернуться в режим разработчика"), _leave.bind(preview_closed.emit))
	else:
		primary = TerminalUI.button(content, L10n.t("Перезапустить ночь"), _leave.bind(retry_requested.emit))
		TerminalUI.button(content, L10n.t("В главное меню"), _leave.bind(title_requested.emit))
	TerminalUI.emphasis(primary, TerminalUI.AMBER)
	primary.grab_focus()
