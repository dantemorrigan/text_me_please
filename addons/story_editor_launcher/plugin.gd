@tool
extends EditorPlugin

const EDITOR_URL := "http://127.0.0.1:8765"

var _button: Button
var _pid := -1


func _enter_tree() -> void:
	_button = Button.new()
	_button.text = "Редактор ночей"
	_button.tooltip_text = "Открыть визуальный конструктор ночей, персонажей и событий (Text Me Please Studio)"
	_button.flat = true
	_button.pressed.connect(_open_editor)
	add_control_to_container(CONTAINER_TOOLBAR, _button)


func _exit_tree() -> void:
	if is_instance_valid(_button):
		remove_control_from_container(CONTAINER_TOOLBAR, _button)
		_button.queue_free()
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _open_editor() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.shell_open(EDITOR_URL)
		return
	var root := ProjectSettings.globalize_path("res://")
	var script_path := root.path_join("tools/story_editor/server.py")
	if not FileAccess.file_exists(script_path):
		push_warning("Story Editor not found: %s" % script_path)
		return
	var python := "python3" if OS.get_name() != "Windows" else "python"
	_pid = OS.create_process(python, [script_path])
	if _pid <= 0:
		push_warning("Failed to start Story Editor via %s" % python)
