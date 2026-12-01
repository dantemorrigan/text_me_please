class_name DispatchGuide
extends Control

const ACCENT := Color("#f1d489")
const WIDTH := 268.0
const GAP := 20.0

var usable_rect: Rect2
var _target: Control
var _bubble: PanelContainer
var _caption: Label
var _outline := Rect2()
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
	skin.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		skin.set_content_margin(side, 10)
	_bubble.add_theme_stylebox_override("panel", skin)
	_caption = TerminalUI.wrapped(_bubble, "", 14, true)
	_caption.custom_minimum_size.x = WIDTH - 20.0
	_caption.add_theme_color_override("font_color", ACCENT)
	hide()
	set_process(false)


func point_to(target: Control, caption: String = "") -> void:
	if target == _target and caption == _caption.text and visible:
		return
	_target = target
	_caption.text = caption
	var active := is_instance_valid(target) and not caption.is_empty()
	visible = active
	set_process(active)
	if active:
		_process(0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_target) or not _target.is_visible_in_tree():
		hide()
		set_process(false)
		return
	_outline = _target.get_global_rect()
	_outline.position -= get_global_position()
	var box_size := Vector2(WIDTH, _bubble.get_combined_minimum_size().y)
	var bounds := (usable_rect if usable_rect.has_area() else Rect2(Vector2.ZERO, size)).grow(-12.0)
	_above = _outline.end.y + GAP + box_size.y > bounds.end.y
	var y := _outline.position.y - box_size.y - GAP if _above else _outline.end.y + GAP
	_bubble.position = Vector2(
		clampf(_outline.get_center().x - WIDTH * 0.5, bounds.position.x, bounds.end.x - WIDTH),
		clampf(y, bounds.position.y, bounds.end.y - box_size.y)
	)
	_bubble.size = box_size
	queue_redraw()


func _draw() -> void:
	var border := _outline.grow(3.0)
	draw_rect(border.grow(2.0), Color(0.04, 0.04, 0.025, 0.9), false, 4.0)
	draw_rect(border, ACCENT, false, 2.0)
	var x := border.get_center().x
	var tip := Vector2(x, border.position.y - 1.0 if _above else border.end.y + 1.0)
	var start := Vector2(clampf(x, _bubble.position.x + 12.0, _bubble.position.x + WIDTH - 12.0),
		_bubble.position.y if not _above else _bubble.position.y + _bubble.size.y)
	draw_line(start, tip, ACCENT, 2.0, true)
	var direction := (tip - start).normalized()
	var wing := direction.orthogonal() * 4.0
	draw_colored_polygon(PackedVector2Array([tip, tip - direction * 7.0 + wing, tip - direction * 7.0 - wing]), ACCENT)
