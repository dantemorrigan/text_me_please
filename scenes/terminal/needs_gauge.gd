class_name NeedsGauge
extends Control
## Taskbar tray readout of the operator's needs: a mug (awake), a sandwich (full) and a glass (thirst),
## each with a four-segment meter in the style of a 1999 laptop battery indicator.

const NEEDS := ["awake", "full", "thirst"]
const WARNING := 45.0
const CRITICAL := 18.0
const SEGMENTS := 4
const EMPTY := Color(0.88, 0.91, 0.84, 0.16)
const SCALE := 1.35
const SLOT := 27.0

var values := {"awake": 100.0, "full": 100.0, "thirst": 100.0}
var _blink_on := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(_blink)


func set_values(stamina: Dictionary) -> void:
	for need: String in NEEDS:
		values[need] = clampf(float(stamina.get(need, 100.0)), 0.0, 100.0)
	queue_redraw()


func critical() -> bool:
	return values.values().min() <= CRITICAL


static func level_color(value: float) -> Color:
	if value <= CRITICAL:
		return TerminalUI.RED
	return TerminalUI.AMBER if value <= WARNING else TerminalUI.INK


static func lit_segments(value: float) -> int:
	return clampi(ceili(value / (100.0 / SEGMENTS)), 0, SEGMENTS)


func _blink() -> void:
	_blink_on = not _blink_on
	if critical():
		queue_redraw()


func _draw() -> void:
	var slot := size.x / NEEDS.size() / SCALE
	draw_set_transform(Vector2(0.0, (size.y - 14.0 * SCALE) * 0.5), 0.0, Vector2(SCALE, SCALE))
	for index in range(NEEDS.size()):
		var value: float = values[NEEDS[index]]
		var color := level_color(value)
		if value <= CRITICAL and not _blink_on:
			color.a = 0.45
		var origin := Vector2(index * slot + (slot - SLOT) * 0.5, 0.0)
		match NEEDS[index]:
			"awake": _draw_mug(origin, color)
			"full": _draw_sandwich(origin, color)
			"thirst": _draw_glass(origin, color, value)
		var lit := lit_segments(value)
		for segment in range(SEGMENTS):
			var bar := Rect2(origin + Vector2(17.0 + segment * 2.75, 2.0), Vector2(1.9, 11.0))
			draw_rect(bar, color if segment < lit else EMPTY)


func _draw_mug(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at + Vector2(1, 5), Vector2(8, 8.5)), color, false, 1.3)
	draw_arc(at + Vector2(9.5, 9.0), 2.4, -PI * 0.5, PI * 0.5, 8, color, 1.2)
	draw_line(at + Vector2(3.5, 1.0), at + Vector2(3.5, 3.5), color, 1.0)
	draw_line(at + Vector2(6.5, 0.5), at + Vector2(6.5, 3.5), color, 1.0)


func _draw_sandwich(at: Vector2, color: Color) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(0.5, 12.5), at + Vector2(13.5, 12.5),
		at + Vector2(3.0, 2.0), at + Vector2(0.5, 12.5)]), color, 1.3)
	draw_line(at + Vector2(1.8, 9.5), at + Vector2(10.4, 9.5), color, 1.6)


func _draw_glass(at: Vector2, color: Color, value: float) -> void:
	var top := 2.0 + 10.5 * (1.0 - value / 100.0)
	var fill := color
	fill.a *= 0.55
	if value > 0.0:
		draw_colored_polygon(PackedVector2Array([at + Vector2(2.0 + top * 0.12, top), at + Vector2(12.0 - top * 0.12, top),
			at + Vector2(10.6, 13.0), at + Vector2(3.4, 13.0)]), fill)
	draw_polyline(PackedVector2Array([at + Vector2(1.0, 1.0), at + Vector2(13.0, 1.0),
		at + Vector2(11.0, 13.5), at + Vector2(3.0, 13.5), at + Vector2(1.0, 1.0)]), color, 1.3)
