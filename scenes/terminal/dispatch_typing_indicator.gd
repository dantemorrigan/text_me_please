class_name DispatchTypingIndicator
extends PanelContainer

var thread: String
var _label: Label
var _dots: Control
var _elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_theme_stylebox_override("panel", TerminalUI.box("message_resident", 6, 6))
	var row := TerminalUI.row(self, 9)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = TerminalUI.label(row, "", 13)
	_label.add_theme_color_override("font_color", TerminalUI.BLUE)
	_dots = Control.new()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.custom_minimum_size = Vector2(29, 16)
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dots.draw.connect(_draw_dots)
	row.add_child(_dots)
	hide()
	set_process(false)


func update_thread(id: String, speaker: String) -> void:
	if id != thread:
		return
	if speaker.is_empty():
		hide()
		set_process(false)
		return
	if not visible:
		_elapsed = 0.0
	_label.text = L10n.t("%s печатает") % speaker
	show()
	set_process(true)


func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, 1.2)
	_dots.queue_redraw()


func _draw_dots() -> void:
	for index in range(3):
		var phase := fposmod(_elapsed - index * 0.13, 1.2)
		var pulse := sin(PI * minf(phase / 0.52, 1.0))
		var color := TerminalUI.BLUE
		color.a = 0.38 + 0.62 * pulse
		_dots.draw_circle(Vector2(5 + index * 9, 9 - 2.4 * pulse), 2.2, color, true, -1, true)
