extends Control

## The photosensitivity / jump scare warning comes once on the very first launch, then skips straight to the title menu.
const NEXT := preload("res://scenes/content_warning.tscn")
const MENU := preload("res://scenes/main_menu.tscn")
const MOBILE_LAYOUT := preload("res://scenes/mobile_layout.gd")
var _transitioning := false


func _ready() -> void:
	GameLog.start()
	GameSettings.load_settings()
	GameSettings.track_crt($VHS)
	if MOBILE_LAYOUT.is_expanded(get_window()):
		$Bezel.hide()
		$Glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		$VHS.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(_layout_intro)
		_layout_intro()
	var reveal := create_tween()
	reveal.tween_property($Logo, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	reveal.tween_interval(1.25)
	reveal.tween_property($Logo, "modulate:a", 0.0, 0.33).set_trans(Tween.TRANS_SINE)
	reveal.tween_callback(_open_menu)


func _layout_intro() -> void:
	$Logo.position = (MOBILE_LAYOUT.safe_rect(size, get_window()).get_center() - $Logo.size * 0.5).round()
	$VHS.material.set_shader_parameter("use_screen_mask", false)
	$VHS.material.set_shader_parameter("raster_size", size)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		get_viewport().set_input_as_handled()
		_open_menu()


func _open_menu() -> void:
	if _transitioning:
		return
	_transitioning = true
	var seen := bool(GameSettings.file.get_value("accessibility", "warning_seen", false))
	get_tree().change_scene_to_packed(MENU if seen else NEXT)
