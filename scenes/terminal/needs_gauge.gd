class_name NeedsGauge
extends Control
## Taskbar tray readout of the operator's needs: a mug (awake), a sandwich (full) and a glass (thirst),
## drawn in colour, each beside a small four-cell battery like a 1999 laptop power meter.

const NEEDS := ["awake", "full", "thirst"]
const ICONS := {
	"awake": preload("res://assets/terminal/icons/need_coffee_24.png"),
	"full": preload("res://assets/terminal/icons/need_food_24.png"),
	"thirst": preload("res://assets/terminal/icons/need_water_24.png"),
}
const WARNING := 45.0
const CRITICAL := 18.0
const CELLS := 4
const ICON := 24.0
const BATTERY := Vector2(10.0, 22.0)
const GAP := 3.0
const NORMAL := Color("#b8d8b7")
const HOLLOW := Color("#17241f")
const EMPTY_CELL := Color("#2c3d35")

var values := {"awake": 100.0, "full": 100.0, "thirst": 100.0}
var _blink_on := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	return TerminalUI.AMBER if value <= WARNING else NORMAL


static func lit_cells(value: float) -> int:
	return clampi(ceili(value / (100.0 / CELLS)), 0, CELLS)


func _blink() -> void:
	_blink_on = not _blink_on
	if critical():
		queue_redraw()


func _draw() -> void:
	var item := ICON + GAP + BATTERY.x
	var spacing := (size.x - item * NEEDS.size()) / (NEEDS.size() + 1)
	for index in range(NEEDS.size()):
		var need: String = NEEDS[index]
		var value: float = values[need]
		var color := level_color(value)
		if value <= CRITICAL and not _blink_on:
			color.a = 0.35
		var x := roundf(spacing + index * (item + spacing))
		var tint := Color(1, 1, 1, color.a)
		draw_texture_rect(ICONS[need], Rect2(x, roundf((size.y - ICON) * 0.5), ICON, ICON), false, tint)
		_draw_battery(Vector2(x + ICON + GAP, roundf((size.y - BATTERY.y) * 0.5)), color, lit_cells(value))


func _draw_battery(at: Vector2, color: Color, lit: int) -> void:
	draw_rect(Rect2(at + Vector2(3, 0), Vector2(4, 2)), color)
	draw_rect(Rect2(at + Vector2(0, 2), Vector2(BATTERY.x, BATTERY.y - 2)), color)
	draw_rect(Rect2(at + Vector2(2, 4), Vector2(BATTERY.x - 4, BATTERY.y - 6)), HOLLOW)
	for cell in range(CELLS):
		var top := at.y + BATTERY.y - 4.0 - (cell + 1) * 4.0
		draw_rect(Rect2(at.x + 3, top + 1, BATTERY.x - 6, 3), color if cell < lit else EMPTY_CELL)
