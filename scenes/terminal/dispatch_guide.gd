class_name DispatchGuide
extends Control
## Tutorial pointer: outlines one control and shows a bubble with what to do there. An explanatory
## step carries its own large «Next» button inside the bubble, so the player never has to look
## for it elsewhere; an action step says plainly that the action itself moves the briefing on.

const ACCENT := Color("#f1d489")
const WIDTH := 300.0
const GAP := 20.0
## Targets taller than this share of the screen get the bubble beside them, not above/below.
const TALL := 0.4

var usable_rect: Rect2
var _target: Control
var _bubble: PanelContainer
var _counter: Label
var _caption: Label
var _hint: Label
var _next: Button
var _next_action := Callable()
var _outline := Rect2()
var _side := false
var _above := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30
	_bubble = TerminalUI.panel(self, "dialog", 8, 10)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.custom_minimum_size.x = WIDTH
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#17221c")
	skin.border_color = ACCENT
	skin.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		skin.set_content_margin(side, 10)
	_bubble.add_theme_stylebox_override("panel", skin)
	var column := TerminalUI.column(_bubble, 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter = TerminalUI.label(column, "", 12)
	_counter.add_theme_color_override("font_color", TerminalUI.AMBER)
	_caption = TerminalUI.wrapped(column, "", 14, true)
	_caption.custom_minimum_size.x = WIDTH - 20.0
	_caption.add_theme_color_override("font_color", ACCENT)
	_hint = TerminalUI.wrapped(column, "", 12)
	_hint.custom_minimum_size.x = WIDTH - 20.0
	_hint.add_theme_color_override("font_color", TerminalUI.AMBER)
	_next = TerminalUI.button(column, tr("Next  ▶"), _press_next)
	_next.custom_minimum_size = Vector2(WIDTH - 20.0, 34.0)
	_next.mouse_filter = Control.MOUSE_FILTER_STOP
	_next.set_meta("guide_next", true)
	TerminalUI.emphasis(_next)
	hide()
	set_process(false)


## Points at target. With next set, the bubble shows a big «Next» button that calls it;
## counter is a short «Step 1 of 3» line; hint is a small line under the caption.
func point_to(target: Control, caption: String = "", next: Callable = Callable(),
		counter: String = "", hint: String = "") -> void:
	if (target == _target and caption == _caption.text and visible and counter == _counter.text
			and hint == _hint.text and next.is_valid() == _next.visible):
		_next_action = next
		return
	_target = target
	_caption.text = caption
	_counter.text = counter
	_counter.visible = not counter.is_empty()
	_hint.text = hint
	_hint.visible = not hint.is_empty()
	_next_action = next
	_next.visible = next.is_valid()
	var active := is_instance_valid(target) and not caption.is_empty()
	visible = active
	set_process(active)
	if active:
		_bubble.reset_size()
		_process(0.0)


func has_next() -> bool:
	return visible and _next.visible and _next_action.is_valid()


## The bubble's own «Next»; also used by keyboard shortcuts and tests.
func press_next() -> void:
	_press_next()


func _press_next() -> void:
	if _next_action.is_valid():
		_next_action.call()


func _unhandled_key_input(event: InputEvent) -> void:
	if has_next() and event.is_pressed() and not event.is_echo() \
			and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_press_next()


func _process(_delta: float) -> void:
	if not is_instance_valid(_target) or not _target.is_visible_in_tree():
		hide()
		set_process(false)
		return
	_outline = _target.get_global_rect()
	_outline.position -= get_global_position()
	var box_size := Vector2(WIDTH, _bubble.get_combined_minimum_size().y)
	var bounds := (usable_rect if usable_rect.has_area() else Rect2(Vector2.ZERO, size)).grow(-12.0)
	_side = _outline.size.y > bounds.size.y * TALL
	var at := Vector2.ZERO
	if _side:
		var right := _outline.end.x + GAP
		var left := _outline.position.x - GAP - WIDTH
		var fits_right := right + WIDTH <= bounds.end.x
		_above = not fits_right and left >= bounds.position.x
		var x := right if fits_right else (left if _above else _outline.end.x - WIDTH - GAP)
		at = Vector2(x, _outline.position.y + 40.0)
	else:
		_above = _outline.end.y + GAP + box_size.y > bounds.end.y
		var y := _outline.position.y - box_size.y - GAP if _above else _outline.end.y + GAP
		at = Vector2(_outline.get_center().x - WIDTH * 0.5, y)
	_bubble.position = Vector2(
		clampf(at.x, bounds.position.x, bounds.end.x - WIDTH),
		clampf(at.y, bounds.position.y, bounds.end.y - box_size.y)
	)
	_bubble.size = box_size
	queue_redraw()


func _draw() -> void:
	var border := _outline.grow(3.0)
	draw_rect(border.grow(2.0), Color(0.04, 0.04, 0.025, 0.9), false, 4.0)
	draw_rect(border, ACCENT, false, 2.0)
	var tip: Vector2
	var start: Vector2
	if _side:
		var y := clampf(_bubble.position.y + 18.0, border.position.y + 8.0, border.end.y - 8.0)
		var on_right := _bubble.position.x >= border.end.x
		var on_left := _bubble.position.x + WIDTH <= border.position.x
		if not on_right and not on_left:
			return
		tip = Vector2(border.end.x + 1.0 if on_right else border.position.x - 1.0, y)
		start = Vector2(_bubble.position.x if on_right else _bubble.position.x + WIDTH, _bubble.position.y + 18.0)
	else:
		var x := border.get_center().x
		tip = Vector2(x, border.position.y - 1.0 if _above else border.end.y + 1.0)
		start = Vector2(clampf(x, _bubble.position.x + 12.0, _bubble.position.x + WIDTH - 12.0),
			_bubble.position.y if not _above else _bubble.position.y + _bubble.size.y)
	if start.distance_to(tip) < 4.0:
		return
	draw_line(start, tip, ACCENT, 2.0, true)
	var direction := (tip - start).normalized()
	var wing := direction.orthogonal() * 4.0
	draw_colored_polygon(PackedVector2Array([tip, tip - direction * 7.0 + wing, tip - direction * 7.0 - wing]), ACCENT)
