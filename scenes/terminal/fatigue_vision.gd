class_name FatigueVision
extends Control

signal door_presence_changed(present: bool)
signal door_dissolve_changed(amount: float)

const FLOOD_SHADER := preload("res://scenes/terminal/fatigue_flood.gdshader")
const WHALE := preload("res://assets/terminal/hallucinations/underwater_whale.webp")
const PRESSURE := preload("res://assets/audio/horror/low_pressure.wav")
const BREATH_IN := preload("res://assets/audio/horror/phantom_zombie_breath_in.wav")
const BREATH_OUT := preload("res://assets/audio/horror/phantom_zombie_breath_out.wav")
const SCRATCHES := preload("res://assets/audio/horror/phantom_zombie_scratches.wav")
const GROWL := preload("res://assets/audio/horror/phantom_zombie_growl.wav")

var door_present := false
var door_dissolve := 0.0
var _flood: ColorRect
var _flood_material: ShaderMaterial
var _sequence: Tween
var _bed: AudioStreamPlayer
var _visitor: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20
	_bed = _audio_player()
	_visitor = _audio_player()
	_flood = ColorRect.new()
	_flood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flood_material = ShaderMaterial.new()
	_flood_material.shader = FLOOD_SHADER
	_flood_material.set_shader_parameter("whale", WHALE)
	_flood.material = _flood_material
	add_child(_flood)
	_flood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flood.hide()


func _audio_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"Effects"
	add_child(player)
	return player


func active() -> bool:
	return _sequence != null and _sequence.is_running()


func play_flood() -> void:
	stop()
	_flood_material.set_shader_parameter("elapsed", 0.0)
	_flood.show()
	_play(_bed, PRESSURE, -22.0, 0.72)
	_sequence = create_tween()
	_sequence.tween_property(_flood_material, "shader_parameter/elapsed", 6.2, 6.2)
	_sequence.parallel().tween_property(_bed, "volume_db", -55.0, 1.1).set_delay(5.1)
	_sequence.tween_callback(stop)


func play_door_visit() -> void:
	stop()
	_set_dissolve(0.0)
	_set_presence(true)
	_play(_bed, BREATH_IN, -24.0)
	_sequence = create_tween()
	_sequence.tween_interval(1.40)
	_sequence.tween_callback(_play.bind(_visitor, SCRATCHES, -12.0))
	_sequence.tween_interval(0.80)
	_sequence.tween_callback(_play.bind(_bed, GROWL, -13.0))
	_sequence.tween_interval(3.05)
	_sequence.tween_method(_set_dissolve, 0.0, 1.0, 1.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_sequence.tween_callback(_set_presence.bind(false))
	_sequence.tween_callback(_set_dissolve.bind(0.0))
	_sequence.tween_callback(_play.bind(_bed, BREATH_OUT, -25.0))
	_sequence.tween_interval(3.15)
	_sequence.tween_callback(stop)


func leave_monitor() -> void:
	if _flood.visible:
		stop()


func _set_presence(present: bool) -> void:
	if door_present == present:
		return
	door_present = present
	door_presence_changed.emit(present)


func _set_dissolve(amount: float) -> void:
	var clamped := clampf(amount, 0.0, 1.0)
	if is_equal_approx(door_dissolve, clamped):
		return
	door_dissolve = clamped
	door_dissolve_changed.emit(door_dissolve)


func _play(player: AudioStreamPlayer, clip: AudioStream, level: float, pitch: float = 1.0) -> void:
	player.stream = clip
	player.volume_db = GameSettings.scare_db(level)
	player.pitch_scale = pitch
	player.play()


func stop() -> void:
	if _sequence != null:
		_sequence.kill()
		_sequence = null
	_flood.hide()
	_bed.stop()
	_visitor.stop()
	_set_dissolve(0.0)
	_set_presence(false)
