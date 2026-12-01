class_name NeedsMeter
extends Control
## Break-room readout of the operator's needs: one draining bar per need with the same icons and
## colours as the taskbar tray (NeedsGauge). A full bar is fine; amber or red says what to take.

const ROW := 26.0
const ICON := 20.0
const NAME_WIDTH := 92.0
const BAR := Vector2(132.0, 10.0)
const PAD := 10.0
const BG := Color(0.055, 0.07, 0.06, 0.82)
const FRAME := Color("#5d6f63")
const TRACK := Color("#22302a")

var values := {"awake": 100.0, "full": 100.0, "thirst": 100.0}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(PAD * 2 + ICON + 6 + NAME_WIDTH + BAR.x + 8 + _hint_width(), PAD * 2 + ROW * 3)
	size = custom_minimum_size


func set_values(stamina: Dictionary) -> void:
	for need: String in NeedsGauge.NEEDS:
		values[need] = clampf(float(stamina.get(need, 100.0)), 0.0, 100.0)
	queue_redraw()


static func need_name(need: String) -> String:
	match need:
		"awake": return TranslationServer.translate("Alertness")
		"full": return TranslationServer.translate("Fullness")
	return TranslationServer.translate("Water")


## What the operator should take for this need at this level; empty while the need is fine.
static func need_hint(need: String, value: float) -> String:
	if value > NeedsGauge.WARNING:
		return ""
	match need:
		"awake": return TranslationServer.translate("Drink coffee")
		"full": return TranslationServer.translate("Have a bite")
	return TranslationServer.translate("Drink water")


## Short tray wording: fine, low (with what to take) or nearly empty.
static func need_state(need: String, value: float) -> String:
	if value > NeedsGauge.WARNING:
		return TranslationServer.translate("fine")
	var level := TranslationServer.translate("nearly empty") if value <= NeedsGauge.CRITICAL else TranslationServer.translate("low")
	return "%s · %s" % [level, need_hint(need, value).to_lower()]


func _hint_width() -> float:
	var font := get_theme_default_font()
	var widest := 0.0
	for need: String in NeedsGauge.NEEDS:
		widest = maxf(widest, font.get_string_size(need_hint(need, 0.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	return widest + 4.0


func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	draw_rect(Rect2(Vector2.ZERO, size), FRAME, false, 1.0)
	for index in range(NeedsGauge.NEEDS.size()):
		var need: String = NeedsGauge.NEEDS[index]
		var value: float = values[need]
		var color := NeedsGauge.level_color(value)
		var top := PAD + index * ROW
		var middle := top + ROW * 0.5
		draw_texture_rect(NeedsGauge.ICONS[need], Rect2(PAD, middle - ICON * 0.5, ICON, ICON), false)
		var x := PAD + ICON + 6.0
		draw_string(font, Vector2(x, middle + 5.0), need_name(need), HORIZONTAL_ALIGNMENT_LEFT, NAME_WIDTH, 14,
			color if value <= NeedsGauge.WARNING else NeedsGauge.NORMAL)
		x += NAME_WIDTH
		var bar := Rect2(x, middle - BAR.y * 0.5, BAR.x, BAR.y)
		draw_rect(bar, TRACK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * value / 100.0, bar.size.y)), color)
		for mark: float in [NeedsGauge.WARNING, NeedsGauge.CRITICAL]:
			var mx := roundf(bar.position.x + bar.size.x * mark / 100.0)
			draw_line(Vector2(mx, bar.position.y - 2.0), Vector2(mx, bar.end.y + 2.0), Color(0.04, 0.05, 0.04), 2.0)
		draw_rect(bar, FRAME, false, 1.0)
		var hint := need_hint(need, value)
		if not hint.is_empty():
			draw_string(font, Vector2(bar.end.x + 8.0, middle + 5.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)
