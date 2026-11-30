class_name ShiftActivity
extends VBoxContainer

signal completed
signal cue(id: String)
signal motion_changed(active: bool)

const COFFEE_LOW := 0.67
const COFFEE_HIGH := 0.87
const GENERATOR_LOW := 0.40
const GENERATOR_HIGH := 0.73

class CoffeeCup extends Control:
	var fill := 0.0
	var pouring := false

	func _draw() -> void:
		var cup := Rect2(size.x * 0.5 - 51.0, 20.0, 102.0, 104.0)
		draw_arc(Vector2(cup.end.x, 70), 24, -PI * 0.5, PI * 0.5, 22, Color("#adb9ac"), 6.0, true)
		draw_rect(cup, Color("#bac4b4"))
		var inner := cup.grow(-6.0)
		draw_rect(inner, Color("#292d25"))
		var liquid := Rect2(inner.position.x, inner.end.y - inner.size.y * fill, inner.size.x, inner.size.y * fill)
		draw_rect(liquid, Color("#784e31"))
		if fill > 0.0:
			draw_line(liquid.position, liquid.position + Vector2(liquid.size.x, 0), Color("#c29661"), 2)
		var target_y := inner.end.y - inner.size.y * ShiftActivity.COFFEE_LOW
		draw_line(Vector2(cup.position.x - 11.0, target_y), Vector2(cup.position.x - 3.0, target_y), TerminalUI.GREEN, 2)
		if pouring:
			draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, liquid.position.y + 2), Color("#ba8757"), 3, true)

var generator := false
var level := 0.0
var phase := 0
var moving := false
var done := false
var action: Button
var accept: Button
var gauge: ProgressBar
var status: Label
var _target: ColorRect
var _cup: CoffeeCup


func _ready() -> void:
	set_process(false)
	add_theme_constant_override("separation", 10)
	var instrument := TerminalUI.panel(self, "text_well", 8, 12)
	var row := TerminalUI.column(instrument, 8)
	if not generator:
		_cup = CoffeeCup.new()
		_cup.custom_minimum_size.y = 128
		_cup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_cup)
	TerminalUI.label(row, "Обороты стартера" if generator else "Уровень кофе", 15, true)
	gauge = ProgressBar.new()
	gauge.show_percentage = false
	gauge.max_value = 1.0
	gauge.step = 0.0
	gauge.custom_minimum_size.y = 34
	gauge.add_theme_stylebox_override("background", _meter_style(Color("#202a24")))
	gauge.add_theme_stylebox_override("fill", _meter_style(TerminalUI.AMBER))
	row.add_child(gauge)
	_target = ColorRect.new()
	_target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target.color = Color(0.50, 0.95, 0.65, 0.26)
	gauge.add_child(_target)
	_target.anchor_left = GENERATOR_LOW if generator else COFFEE_LOW
	_target.anchor_right = GENERATOR_HIGH if generator else COFFEE_HIGH
	_target.anchor_bottom = 1.0
	TerminalUI.muted(row, "Зелёная зона · рабочие обороты" if generator else "Зелёная зона · до края кружки", 13)
	status = TerminalUI.wrapped(self, "", 15)
	status.custom_minimum_size.y = 48
	var buttons := TerminalUI.row(self, 8)
	action = TerminalUI.button(buttons, "", _act)
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TerminalUI.emphasis(action)
	accept = TerminalUI.button(buttons, "Выпить", _finish)
	if not generator:
		TerminalUI.emphasis(accept, TerminalUI.BLUE)
	_render()
	action.grab_focus()


func _meter_style(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Color("#687971")
	box.set_border_width_all(1)
	return box


func _act() -> void:
	if done:
		return
	if generator:
		match phase:
			0:
				phase = 1
				cue.emit("relay_tick")
			1:
				if not moving:
					level = 0.0
					_set_motion(true)
				else:
					_set_motion(false)
					if _in_target():
						phase = 2
						cue.emit("latch")
					else:
						status.text = "Обороты вне рабочего диапазона. Нажми «Пуск» и попробуй снова."
						action.text = "Пуск"
						return
			2:
				cue.emit("relay_tick")
				_finish()
				return
	else:
		if phase == 1:
			level = 0.0
			phase = 0
		else:
			_set_motion(not moving)
	_render()
	if not generator and not accept.disabled:
		accept.grab_focus()


func _process(delta: float) -> void:
	if generator:
		level = fposmod(level + delta * 0.52, 1.0)
	else:
		level = minf(1.0, level + delta * 0.32)
		if is_equal_approx(level, 1.0):
			phase = 1
			_set_motion(false)
			cue.emit("spill")
	_render()


func _set_motion(value: bool) -> void:
	moving = value
	set_process(value)
	motion_changed.emit(value)


func _in_target() -> bool:
	return level >= (GENERATOR_LOW if generator else COFFEE_LOW) \
		and level <= (GENERATOR_HIGH if generator else COFFEE_HIGH)


func _render() -> void:
	gauge.value = level
	if _cup != null:
		_cup.fill = level
		_cup.pouring = moving
		_cup.queue_redraw()
	var fill := gauge.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = TerminalUI.GREEN if _in_target() else TerminalUI.AMBER
	accept.visible = not generator
	accept.disabled = moving or not _in_target()
	action.disabled = not generator and not accept.disabled
	if generator:
		match phase:
			0:
				status.text = "1/3  Отключи нагрузку перед запуском."
				action.text = "Отключить нагрузку"
			1:
				status.text = "2/3  Зафиксируй обороты, когда шкала войдёт в зелёную зону." if moving \
					else "2/3  Нажми «Пуск», чтобы раскрутить стартер."
				action.text = "Зафиксировать" if moving else "Пуск"
			2:
				status.text = "3/3  Обороты стабилизированы. Верни нагрузку."
				action.text = "Вернуть нагрузку"
		return
	if phase == 1 or (not moving and level > COFFEE_HIGH):
		status.text = "Кофе перелился." if phase == 1 else "Кружка слишком полная."
		action.text = "Взять чистую кружку"
		phase = 1
	elif moving:
		status.text = "Останови струю, когда уровень дойдёт до зелёной зоны."
		action.text = "Остановить"
	else:
		status.text = "Кофе готов. Можно выпить." if _in_target() else "Налей кофе до отметки на кружке."
		action.text = "Кофе налит" if _in_target() else "Налить кофе"


func _finish() -> void:
	if done or moving or (phase != 2 if generator else not _in_target()):
		return
	done = true
	completed.emit()
