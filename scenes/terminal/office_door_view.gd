class_name OfficeDoorView
extends VBoxContainer

signal cue(id: String)
signal patrol_requested

const CHANNEL := 1
const ROOM_ASSETS := "res://assets/terminal/room/"
const FIGURE_LAYER := preload("res://assets/terminal/room/peephole_figure_layer.png")
const FIGURE_CYCLE_SECONDS := 8.0
const LENS := preload("res://scenes/terminal/peephole.gdshader")
var system: SurveillanceSystem
var night: NightTwo
var looking := false
var picture: TextureRect
var look: Button
var latch: Button
var patrol: Button
var confront: Button
var status: Label
var _wide: Texture2D
var _empty: Texture2D
var _occupied: Texture2D
var _lens := ShaderMaterial.new()
var _figure_time := 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_wide = load(ROOM_ASSETS + "office_door.jpg") as Texture2D
	_empty = load(ROOM_ASSETS + "peephole_empty.jpg") as Texture2D
	_occupied = load(ROOM_ASSETS + "peephole_occupied.jpg") as Texture2D
	_lens.shader = LENS
	_lens.set_shader_parameter("figure_layer", FIGURE_LAYER)
	var frame := TerminalUI.panel(self, "text_well", 6, 6)
	frame.custom_minimum_size = Vector2(640, 332)
	var center := CenterContainer.new()
	frame.add_child(center)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.material = _lens
	picture.gui_input.connect(_look_from_picture)
	picture.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(picture)
	status = TerminalUI.wrapped(self, "", 14, true)
	status.custom_minimum_size.y = 24
	var controls := HFlowContainer.new()
	controls.add_theme_constant_override("h_separation", 7)
	add_child(controls)
	look = TerminalUI.button(controls, "", _toggle_look)
	TerminalUI.emphasis(look)
	latch = TerminalUI.button(controls, "", _operate_latch)
	patrol = TerminalUI.button(controls, "Вызвать патруль", patrol_requested.emit, "", "phone")
	confront = TerminalUI.button(controls, "Выйти в коридор", _confront)
	confront.tooltip_text = "Уйдёт 38 пунктов бодрости."
	system.changed.connect(_refresh)
	if night != null:
		night.visitor_changed.connect(_refresh.unbind(2))
		night.power_changed.connect(_refresh)
		night.session.changed.connect(_refresh)
	var third := night as NightThree
	if third != null:
		third.office_knocked.connect(_show_knock)
	_refresh()
	look.grab_focus()
	frame.modulate.a = 0.25
	var arrival := create_tween()
	arrival.tween_property(frame, "modulate:a", 1.0, 0.43).set_trans(Tween.TRANS_SINE)


func _exit_tree() -> void:
	if looking and is_instance_valid(night) and night is NightThree:
		(night as NightThree).look_away_from_silhouette()


func _process(delta: float) -> void:
	_figure_time = fmod(_figure_time + delta, FIGURE_CYCLE_SECONDS)
	_lens.set_shader_parameter("figure_time", _figure_time)


func _refresh() -> void:
	var state := system.door_state(CHANNEL)
	var open := state == SurveillanceSystem.Door.OPEN
	var locked := state == SurveillanceSystem.Door.LOCKED
	var visitor := night != null and night.sleeper_until > night.session.minute
	var third := night as NightThree
	var intruder := third != null and third.intruder_in_corridor()
	var pending := night != null and night.sleeper_police_at != -1
	var dark := night != null and night.outage
	if open:
		if looking and third != null:
			third.look_away_from_silhouette()
		looking = false
	var seen := looking and third != null and third.silhouette == NightThree.Silhouette.SEEN
	picture.custom_minimum_size = Vector2(318, 318) if looking else Vector2(624, 320)
	picture.texture = (_occupied if visitor else _empty) if looking else _wide
	if seen and not is_processing():
		_figure_time = 0.0
		_lens.set_shader_parameter("figure_time", 0.0)
	set_process(seen)
	_lens.set_shader_parameter("figure_visible", seen)
	_lens.set_shader_parameter("peephole", looking)
	_lens.set_shader_parameter("occupied", looking and visitor)
	_lens.set_shader_parameter("dimmed", dark)
	look.text = "Отойти от глазка" if looking else "Посмотреть в глазок"
	look.disabled = open
	picture.mouse_default_cursor_shape = Control.CURSOR_ARROW if open else Control.CURSOR_POINTING_HAND
	picture.tooltip_text = "" if open else look.text
	latch.text = "Закрыть дверь" if open else ("Отпереть изнутри" if locked else "Запереть изнутри")
	status.text = "Дверь открыта · закрой её для осмотра в глазок." if open \
		else ("Дверь заперта" if locked else "Дверь закрыта, но не заперта")
	if looking and not seen:
		status.text += " · " + ("У стены кто-то лежит." if visitor else "У двери никого.")
	if intruder:
		status.text = "Шаги прямо за дверью. " + ("Дверь заперта." if locked else "Запри дверь изнутри.")
	status.add_theme_color_override("font_color", TerminalUI.RED if intruder and not locked else TerminalUI.INK)
	if pending:
		status.text += " · Патруль в пути."
	patrol.visible = looking and visitor
	patrol.disabled = pending or (night != null and night.session.dispatch_suspended)
	confront.visible = looking and visitor
	confront.disabled = pending


func _toggle_look() -> void:
	if look.disabled:
		return
	looking = not looking
	var third := night as NightThree
	if looking:
		cue.emit("breath")
		if third != null:
			third.peek_at_silhouette()
	elif third != null:
		third.look_away_from_silhouette()
	_refresh()


func _show_knock() -> void:
	if looking:
		(night as NightThree).peek_at_silhouette()
	_refresh()


func _look_from_picture(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_toggle_look()


func _operate_latch() -> void:
	if system.door_state(CHANNEL) == SurveillanceSystem.Door.OPEN:
		system.close_office_from_inside()
	else:
		system.toggle_office_lock_from_inside()


func _confront() -> void:
	if night != null and not confront.disabled and confront.visible:
		cue.emit("steps")
		night.confront_sleeper()
