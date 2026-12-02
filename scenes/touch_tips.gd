class_name TouchTips
extends CanvasLayer
## Touch screens have no hover, so tooltips never open there. A tap on something that does nothing
## else (a greyed-out button, a readout with a tooltip) shows its tooltip in a small bubble near the
## finger instead; the next touch or a few seconds close it. Added by MainMenu when TouchUI.active().

const SHOW_SECONDS := 4.0
const TAP_SLOP := 14.0
const MAX_WIDTH := 340.0
const INK := Color("#e3dbca")

var _bubble: PanelContainer
var _label: Label
var _hide_timer: Timer
var _press_at := Vector2.ZERO
var _moved := false
var _tip_at := Vector2.ZERO


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bubble = PanelContainer.new()
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.07, 0.96)
	style.border_color = Color("#e8c383")
	style.set_border_width_all(1)
	style.set_content_margin_all(9)
	_bubble.add_theme_stylebox_override("panel", style)
	add_child(_bubble)
	_label = Label.new()
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", INK)
	_bubble.add_child(_label)
	_bubble.hide()
	_hide_timer = Timer.new()
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_bubble.hide)
	add_child(_hide_timer)


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null and touch.index == 0:
		if touch.pressed:
			_bubble.hide()
			_press_at = touch.position
			_moved = false
		elif not _moved:
			# After the release the GUI has already handled the tap: look at what was under it.
			_after_tap.call_deferred(_press_at)
		return
	var drag := event as InputEventScreenDrag
	if drag != null and drag.index == 0 and drag.position.distance_to(_press_at) > TAP_SLOP:
		_moved = true


func _after_tap(at: Vector2) -> void:
	var control := tip_source(pick(get_tree().root, at))
	if control != null:
		show_tip(control.tooltip_text, at)


## The topmost visible control under `at` that takes the pointer (canvas coordinates, root canvas).
static func pick(node: Node, at: Vector2) -> Control:
	for index in range(node.get_child_count() - 1, -1, -1):
		var child := node.get_child(index)
		if child is CanvasLayer or child is Viewport or (child is CanvasItem and not (child as CanvasItem).visible):
			continue
		var hit := pick(child, at)
		if hit != null:
			return hit
	var control := node as Control
	if control == null or control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return null
	var local := control.get_global_transform().affine_inverse() * at
	var inside: bool = control.call("_has_point", local) if control.has_method("_has_point") \
		else Rect2(Vector2.ZERO, control.size).has_point(local)
	return control if inside else null


## The control whose tooltip a tap should show, or null when the tap did something by itself.
static func tip_source(control: Control) -> Control:
	var hops := 0
	while control != null and hops < 4:
		if control is BaseButton and not (control as BaseButton).disabled:
			return null
		if not control.tooltip_text.strip_edges().is_empty():
			return control
		control = control.get_parent() as Control
		hops += 1
	return null


func show_tip(text: String, at: Vector2) -> void:
	_label.text = text
	var width := minf(MAX_WIDTH, _label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 2.0)
	_label.custom_minimum_size.x = width
	# A line that fits needs no wrapping; an autowrapped label measured before it knows its width
	# reports one word per line, which stretched the bubble tall.
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if width >= MAX_WIDTH else TextServer.AUTOWRAP_OFF
	_tip_at = at
	_bubble.show()
	_fit()
	_fit.call_deferred()
	_hide_timer.start(SHOW_SECONDS)


## Shrinks the bubble to its text and keeps it on screen, above the finger when there is room.
func _fit() -> void:
	_bubble.size = Vector2.ZERO
	var size := _bubble.get_combined_minimum_size()
	_bubble.size = size
	var canvas := get_viewport().get_visible_rect().size
	var spot := _tip_at + Vector2(-size.x * 0.5, -size.y - 22.0)
	if spot.y < 8.0:
		spot.y = _tip_at.y + 26.0
	_bubble.position = spot.clamp(Vector2(8, 8), canvas - size - Vector2(8, 8))


func is_showing() -> bool:
	return _bubble.visible


func shown_text() -> String:
	return _label.text if _bubble.visible else ""
