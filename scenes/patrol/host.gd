extends SubViewportContainer

var patrol
var old_mouse
var active=false

func start(desktop,state):
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var screen=SubViewport.new()
	screen.own_world_3d=true
	screen.audio_listener_enable_3d=true
	screen.handle_input_locally=false
	add_child(screen)
	patrol=preload("res://scenes/patrol/patrol.tscn").instantiate()
	patrol.d=desktop
	patrol.state=state
	screen.add_child(patrol)
	old_mouse=Input.mouse_mode
	active=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _notification(what):
	if not active: return
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif what in [NOTIFICATION_UNPAUSED,NOTIFICATION_APPLICATION_FOCUS_IN] and not get_tree().paused:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _exit_tree():
	if active:
		active=false
		Input.mouse_mode=old_mouse

func _input(event):
	if not active or not is_visible_in_tree() or patrol.d.shutting_down or is_instance_valid(patrol.d._scare): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode in [KEY_PAUSE,KeyBindings.key("pause")]):
		return
	if event is InputEventKey or event is InputEventMouse:
		get_viewport().set_input_as_handled()
		if not patrol.d._microsleep: patrol.control(event)
