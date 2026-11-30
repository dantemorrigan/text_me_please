class_name OfficeDoorView
extends VBoxContainer

signal cue(id: String)
signal patrol_requested

const CHANNEL := 1
const ROOM_ASSETS := "res://assets/terminal/room/"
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


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_wide = load(ROOM_ASSETS + "office_door.jpg") as Texture2D
	_empty = load(ROOM_ASSETS + "peephole_empty.jpg") as Texture2D
	_occupied = load(ROOM_ASSETS + "peephole_occupied.jpg") as Texture2D
	_lens.shader = LENS
	var frame := TerminalUI.panel(self, "text_well", 6, 6)
	frame.custom_minimum_size = Vector2(640, 332)
	var center := CenterContainer.new()
	frame.add_child(center)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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
	_refresh()
	look.grab_focus()
	frame.modulate.a = 0.25
	var arrival := create_tween()
	arrival.tween_property(frame, "modulate:a", 1.0, 0.43).set_trans(Tween.TRANS_SINE)


func _refresh() -> void:
	var state := system.door_state(CHANNEL)
	var open := state == SurveillanceSystem.Door.OPEN
	var locked := state == SurveillanceSystem.Door.LOCKED
	var visitor := night != null and night.sleeper_until > night.session.minute
	var pending := night != null and night.sleeper_police_at != -1
	var dark := night != null and night.outage
	if open:
		looking = false
	picture.custom_minimum_size = Vector2(318, 318) if looking else Vector2(624, 320)
	picture.material = _lens if looking else null
	picture.texture = (_occupied if visitor else _empty) if looking else _wide
	picture.self_modulate = Color(0.48, 0.49, 0.47) if dark and not looking else Color.WHITE
	_lens.set_shader_parameter("dimmed", dark)
	look.text = "Отойти от глазка" if looking else "Посмотреть в глазок"
	look.disabled = open
	picture.mouse_default_cursor_shape = Control.CURSOR_ARROW if open else Control.CURSOR_POINTING_HAND
	picture.tooltip_text = "" if open else look.text
	latch.text = "Закрыть дверь" if open else ("Отпереть изнутри" if locked else "Запереть изнутри")
	status.text = "Дверь открыта · закрой её для осмотра в глазок." if open \
		else ("Дверь заперта" if locked else "Дверь закрыта, но не заперта")
	if looking:
		status.text += " · " + ("У стены кто-то лежит." if visitor else "У двери никого.")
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
	if looking:
		cue.emit("breath")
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
