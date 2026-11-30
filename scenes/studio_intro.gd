extends Control

const MENU := preload("res://scenes/main_menu.tscn")
var _transitioning := false


func _ready() -> void:
	var reveal := create_tween()
	reveal.tween_property($Logo, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	reveal.tween_interval(1.25)
	reveal.tween_property($Logo, "modulate:a", 0.0, 0.33).set_trans(Tween.TRANS_SINE)
	reveal.tween_callback(_open_menu)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		get_viewport().set_input_as_handled()
		_open_menu()


func _open_menu() -> void:
	if _transitioning:
		return
	_transitioning = true
	get_tree().change_scene_to_packed(MENU)
