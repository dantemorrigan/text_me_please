class_name AttackerScare
extends ColorRect

signal retry_requested
signal title_requested
signal preview_closed

const ATTACK_FRAMES := {
	"courier": preload("res://assets/terminal/room/scare_courier.jpg"),
	"coat": preload("res://assets/terminal/room/scare_coat.jpg"),
}
const SCARE_SHADER := preload("res://scenes/terminal/scare_effect.gdshader")
const STING := preload("res://assets/audio/horror/door_breach_scare.wav")
const PRESSURE := preload("res://assets/audio/horror/low_pressure.wav")
const HORROR_STATIC := preload("res://assets/audio/horror/static_burst.wav")
const REBOOT_CUT := preload("res://assets/audio/horror/reboot_cut.wav")
const MUFFLED_SCREAM := preload("res://assets/audio/horror/dispatcher_muffled_scream.wav")
const STATIC_BURST := preload("res://assets/audio/dispatch/crt_static_burst.wav")
const CRT_OFF := preload("res://assets/audio/dispatch/crt_shutdown.wav")
const POWER_OFF := preload("res://assets/audio/dispatch/computer_power_off.wav")

var outfit := "courier"
var animate := true
var preview := false
var picture: TextureRect
var _effect := ShaderMaterial.new()
var _sting: AudioStreamPlayer
var _leaving := false
var _shake := 0.0
var _shake_time := 0.0
var _base_offset := Vector2.ZERO


func _ready() -> void:
	color = Color.BLACK
	z_index = 60
	clip_contents = true
	set_process(false)
	if not animate:
		_show_defeat()
		return
	var tex: Texture2D = ATTACK_FRAMES.get(outfit, ATTACK_FRAMES.courier)
	picture = TextureRect.new()
	picture.texture = tex
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_effect.shader = SCARE_SHADER
	var tex_size := tex.get_size() if tex != null else Vector2(16, 10)
	_effect.set_shader_parameter("source_aspect", tex_size.x / maxf(tex_size.y, 1.0))
	_effect.set_shader_parameter("darkness", 0.96)
	_effect.set_shader_parameter("vignette", 1.35)
	_effect.set_shader_parameter("flash_amount", 0.0)
	_effect.set_shader_parameter("aberration", 0.004)
	_effect.set_shader_parameter("glitch_intensity", 0.06)
	_effect.set_shader_parameter("static_noise", 0.08)
	_effect.set_shader_parameter("lunge_blur", 0.0)
	_effect.set_shader_parameter("collapse", 0.0)
	_effect.set_shader_parameter("anim_alive", 0.0)
	_effect.set_shader_parameter("focal_point", Vector2(0.50, 0.40) if outfit == "coat" else Vector2(0.50, 0.44))
	picture.material = _effect
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_picture)
	_fit_picture()
	_play_attack()


func _process(delta: float) -> void:
	if not is_instance_valid(picture) or _shake <= 0.001:
		return
	_shake_time += delta * 58.0
	var amp := _shake * minf(size.x, size.y) * 0.032
	picture.position = _base_offset + Vector2(
		sin(_shake_time * 1.13) * amp + cos(_shake_time * 2.71) * amp * 0.45,
		cos(_shake_time * 1.47) * amp * 0.75 + sin(_shake_time * 3.19) * amp * 0.35
	)
	picture.rotation = sin(_shake_time * 0.91) * 0.048 * _shake


func _play_attack() -> void:
	var in_coat := outfit == "coat"
	var side := -1.0 if in_coat else 1.0
	var calm := GameSettings.scare_motion(1.0)
	var softened := GameSettings.soften_scares()
	var jolt := 0.0 if softened else calm * GameSettings.shake_strength()
	var flash_peak := 0.0 if softened else 0.36
	var lunge := 1.0 + (0.14 if softened else 0.52 * calm)
	var lunge_time := 0.30 if softened else 0.17
	var collapse_noise := 0.24 if softened else 0.72

	var pressure := _sound(PRESSURE, GameSettings.scare_db(-22.0))
	_sting = _sound(STING, GameSettings.scare_db(-7.0 if softened else -4.0), 0.88 if in_coat else 1.0)
	var horror_static := _sound(HORROR_STATIC, GameSettings.scare_db(-7.0), 0.96 if in_coat else 1.04)
	var static_sfx := _sound(STATIC_BURST, GameSettings.scare_db(-6.0), 0.92 if in_coat else 1.05)
	var scream_sfx := _sound(MUFFLED_SCREAM, GameSettings.scare_db(-11.0), 0.95 if in_coat else 1.02)
	var cut_sfx := _sound(REBOOT_CUT, GameSettings.scare_db(-5.0))
	var crt_off_sfx := _sound(CRT_OFF, GameSettings.scare_db(-6.0))
	var power_off_sfx := _sound(POWER_OFF, GameSettings.scare_db(-6.0))
	pressure.play()
	set_process(true)

	var seq := create_tween()

	# Beat 0: Pitch-black dread & barely visible silhouette creeping forward (0.00 - 0.30s)
	var dread := 0.34 if in_coat else 0.28
	seq.tween_property(_effect, "shader_parameter/darkness", 0.68, dread).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	seq.parallel().tween_property(picture, "scale", Vector2.ONE * (1.03 if softened else 1.07), dread).set_trans(Tween.TRANS_SINE)
	seq.parallel().tween_property(_effect, "shader_parameter/static_noise", 0.05, dread)
	seq.parallel().tween_property(pressure, "volume_db", GameSettings.scare_db(-12.0), dread)

	# Beat 1: Harsh flash + violent lunge + crisp VHS tear + static burst + procedural shake (0.30 - 0.48s)
	seq.tween_callback(func() -> void:
		_sting.play()
		horror_static.play()
		static_sfx.play()
		_shake = 1.0 * jolt
		_base_offset = Vector2(side * size.x * 0.018 * jolt, -size.y * 0.012 * jolt)
	)
	seq.tween_property(_effect, "shader_parameter/flash_amount", flash_peak, 0.045).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	seq.parallel().tween_property(_effect, "shader_parameter/darkness", 0.24 if softened else 0.02 + 0.20 * (1.0 - calm), 0.14 if softened else 0.06)
	seq.parallel().tween_property(_effect, "shader_parameter/vignette", 1.18 if softened else 1.05, 0.06)
	seq.parallel().tween_property(picture, "scale", Vector2.ONE * lunge, lunge_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	seq.parallel().tween_property(_effect, "shader_parameter/lunge_blur", 0.04 if softened else 0.24 * calm, 0.09)
	seq.parallel().tween_property(_effect, "shader_parameter/anim_alive", 0.28 if softened else 1.0, 0.08)
	seq.parallel().tween_property(_effect, "shader_parameter/aberration", 0.002 if softened else 0.002 + 0.005 * calm, 0.07)
	seq.parallel().tween_property(_effect, "shader_parameter/glitch_intensity", 0.05 if softened else 0.06 + 0.24 * calm, 0.08)
	seq.parallel().tween_property(_effect, "shader_parameter/static_noise", 0.04 + 0.05 * calm, 0.08)

	# Beat 2: Living cursed-GIF close-up hold with pulsing lunges + distant muffled dispatcher scream
	seq.tween_callback(scream_sfx.play)
	seq.tween_property(_effect, "shader_parameter/flash_amount", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	seq.parallel().tween_property(_effect, "shader_parameter/lunge_blur", 0.02 if softened else 0.04 * calm, 0.14)
	seq.parallel().tween_property(_effect, "shader_parameter/aberration", 0.002 if softened else 0.007 * calm, 0.16)
	seq.parallel().tween_property(_effect, "shader_parameter/glitch_intensity", 0.04 if softened else 0.14 * calm, 0.18)
	seq.parallel().tween_property(self, "_shake", 0.45 * jolt, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	seq.parallel().tween_property(picture, "scale", Vector2.ONE * (lunge + (0.05 if softened else 0.18 * calm)), 0.52).set_trans(Tween.TRANS_SINE)
	seq.parallel().tween_property(pressure, "volume_db", -28.0, 0.44)

	# Beat 3: Heavy static + power-down + CRT tube collapse into blackout (0.94 - 1.38s)
	seq.tween_callback(func() -> void:
		cut_sfx.play()
		power_off_sfx.play()
		crt_off_sfx.play()
		static_sfx.play()
		_shake = 0.25 * jolt
	)
	seq.tween_property(_effect, "shader_parameter/static_noise", collapse_noise, 0.14)
	seq.parallel().tween_property(_effect, "shader_parameter/glitch_intensity", 0.08 if softened else 0.75 * calm, 0.14)
	if not softened:
		seq.parallel().tween_property(_effect, "shader_parameter/collapse", 1.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	seq.parallel().tween_property(_effect, "shader_parameter/darkness", 1.0, 0.30 if softened else 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	seq.parallel().tween_property(self, "_shake", 0.0, 0.20)
	seq.parallel().tween_property(pressure, "volume_db", -60.0, 0.22)
	seq.parallel().tween_property(scream_sfx, "volume_db", -34.0, 0.30)
	seq.tween_callback(func() -> void:
		set_process(false)
		pressure.stop()
	)
	seq.tween_interval(0.22)
	seq.tween_callback(_show_defeat)


func _sound(stream: AudioStream, level: float, pitch: float = 1.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"Effects"
	player.volume_db = level
	player.pitch_scale = pitch
	add_child(player)
	return player


func _fit_picture() -> void:
	if not is_instance_valid(picture):
		return
	picture.pivot_offset = picture.size * 0.5
	_effect.set_shader_parameter("output_aspect", size.x / maxf(size.y, 1.0))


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
	set_process(false)
	if is_instance_valid(picture):
		picture.hide()
	color = Color("#060203")

	# Subtle dark crimson CRT static backdrop
	var backdrop := ColorRect.new()
	backdrop.color = Color("#120506")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_mat := ShaderMaterial.new()
	bg_mat.shader = SCARE_SHADER
	bg_mat.set_shader_parameter("darkness", 0.58)
	bg_mat.set_shader_parameter("vignette", 1.55)
	bg_mat.set_shader_parameter("static_noise", 0.14)
	bg_mat.set_shader_parameter("glitch_intensity", 0.03)
	bg_mat.set_shader_parameter("aberration", 0.003)
	backdrop.material = bg_mat
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.035, 0.012, 0.015, 0.88)
	frame.border_color = Color("#6e2426")
	frame.set_border_width_all(1)
	frame.border_width_top = 2
	frame.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", frame)
	card.custom_minimum_size = Vector2(440, 0)
	center.add_child(card)

	var content := TerminalUI.column(card, 16)
	var caption := TerminalUI.label(content, L10n.t("Связь потеряна"), 36, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", Color("#e8484a"))
	caption.add_theme_color_override("font_shadow_color", Color(0.55, 0.04, 0.06, 0.75))
	caption.add_theme_constant_override("shadow_offset_y", 2)

	var rule := ColorRect.new()
	rule.color = Color("#4d1b1d")
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(rule)

	var primary: Button
	if preview:
		primary = TerminalUI.button(content, L10n.t("Вернуться в режим разработчика"), _leave.bind(preview_closed.emit), "", "", 42)
	else:
		primary = TerminalUI.button(content, L10n.t("Перезапустить ночь"), _leave.bind(retry_requested.emit), "", "", 42)
		TerminalUI.button(content, L10n.t("В главное меню"), _leave.bind(title_requested.emit), "", "", 40)
	TerminalUI.emphasis(primary, TerminalUI.RED)

	if animate:
		card.modulate.a = 0.0
		var reveal := create_tween()
		reveal.tween_property(card, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
		var pulse := create_tween().set_loops()
		pulse.tween_property(caption, "modulate:a", 0.68, 0.9).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(caption, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)

	if primary.is_inside_tree():
		primary.grab_focus()
